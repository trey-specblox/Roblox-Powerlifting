--!strict
--[[
	HerculesHoldController
	Client / World

	The holder's side of the Hercules Hold (GAME_DESIGN §45; server HerculesHold.luau).

	THE CHAIN OF CHECKS: the server sends each check ahead (Next). The moment a check is hit, the next one starts in
	the same frame: NO pause and NO "good lift" screen between them (user 2026-12-07, who saw that pause in the coach
	trial and does not want it here). Each press goes to the server, which judges it and keeps the time; this screen
	only guesses "hit" to start the next check at once, and the server's Result is what counts.

	ON SCREEN (the UI kit's look: outlined FredokaOne words, a dark glowing pill; UIFancy): a timer pill at the top
	("HERCULES HOLD", the time counting up, the number of checks held), the usual timing check in the middle
	(SkillCheckUI, the same one every lift uses), and at the end a result card under the timer: the server's time,
	"NEW BEST!" with turning rays when it is one, your best and your place on the board. Side menus and E prompts step
	aside for the whole hold (MenuKeys.setOnTurn, PromptController.hide); Space, a click or a tap presses.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local HerculesHoldRemotes = require(Shared:WaitForChild("World"):WaitForChild("HerculesHoldRemotes"))
local SkillCheckGrade = require(Shared:WaitForChild("Lifting"):WaitForChild("SkillCheckGrade"))

local ClientRoot = script.Parent.Parent
local SkillCheckUI = require(ClientRoot:WaitForChild("Lifting"):WaitForChild("SkillCheckUI"))
local LiftTap = require(ClientRoot:WaitForChild("Lifting"):WaitForChild("LiftTap"))
local UIFolder = ClientRoot:WaitForChild("UI")
local UIFancy = require(UIFolder:WaitForChild("UIFancy"))
local UIMotion = require(UIFolder:WaitForChild("UIMotion"))
local MenuKeys = require(UIFolder:WaitForChild("MenuKeys"))
local PromptController = require(UIFolder:WaitForChild("PromptController"))

local HerculesHoldController = {}

local PRESS_ACTION = "RpfHerculesHoldPress"
local YELLOW = Color3.fromRGB(250, 206, 36)
local DARK = Color3.fromRGB(14, 16, 26)

local remotes: HerculesHoldRemotes.RemoteSet
local gui: ScreenGui
local timerText: TextLabel
local pill: Frame
local countText: TextLabel
local card: Frame
local cardTime: TextLabel
local cardBest: TextLabel
local cardNew: TextLabel
local cardRays: Frame?

type Active = {
	runId: number,
	queue: { [number]: any },
	current: number, -- the check running or waiting to run
	running: boolean,
	holdStart: number?, -- os.clock() at the first check (display only)
	held: number, -- checks hit (display only)
	over: boolean,
}
local active: Active? = nil
local stopTap: (() -> ())? = nil

local function formatTime(seconds: number): string
	local tenths = math.max(0, math.floor(seconds * 10 + 0.5))
	local whole = tenths // 10
	return string.format("%d:%02d.%d", whole // 60, whole % 60, tenths % 10)
end

local function build()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = UIFancy.make("ScreenGui", {
		Name = "HerculesHold", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 30, Enabled = false,
		Parent = playerGui,
	})
	-- The timer pill, top middle (clear of the check in the middle of the screen).
	pill = UIFancy.make("Frame", {
		Name = "Timer", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 58),
		Size = UDim2.fromOffset(300, 92), BackgroundColor3 = DARK, BackgroundTransparency = 0.12, Parent = gui,
	})
	UIFancy.corner(pill, UDim.new(0, 22))
	UIFancy.outline(pill, 3, YELLOW)
	UIFancy.glow(pill, YELLOW, 18, 0.7)
	local title = UIFancy.words(pill, "Title", UDim2.new(0, 0, 0, 6), UDim2.new(1, 0, 0, 20), 18, 2, YELLOW)
	title.Text = "HERCULES HOLD"
	timerText = UIFancy.words(pill, "Time", UDim2.new(0, 0, 0, 24), UDim2.new(1, 0, 0, 46), 44, 3)
	timerText.Text = "0:00.0"
	countText = UIFancy.words(pill, "Count", UDim2.new(0, 0, 1, -22), UDim2.new(1, 0, 0, 18), 15, 2,
		Color3.fromRGB(200, 205, 220), UIFancy.BodyFont)
	countText.Text = "ONE MISS ENDS IT"

	-- The result card, under the timer.
	card = UIFancy.make("Frame", {
		Name = "Result", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 176),
		Size = UDim2.fromOffset(360, 176), BackgroundColor3 = DARK, BackgroundTransparency = 0.08, Visible = false,
		Parent = gui,
	})
	UIFancy.corner(card, UDim.new(0, 24))
	UIFancy.outline(card, 3, Color3.new(1, 1, 1))
	UIFancy.glow(card, YELLOW, 26, 0.55)
	-- (everything inside the card: nothing pokes out over the timer pill above it)
	local held = UIFancy.words(card, "Held", UDim2.new(0, 0, 0, 40), UDim2.new(1, 0, 0, 24), 22, 2, YELLOW)
	held.Text = "YOU HELD IT FOR"
	cardTime = UIFancy.words(card, "Time", UDim2.new(0, 0, 0, 62), UDim2.new(1, 0, 0, 58), 56, 4)
	cardBest = UIFancy.words(card, "Best", UDim2.new(0, 0, 1, -40), UDim2.new(1, 0, 0, 26), 20, 2,
		Color3.fromRGB(220, 224, 236), UIFancy.BodyFont)
	cardNew = UIFancy.words(card, "NewBest", UDim2.new(0.5, 0, 0, 6), UDim2.fromOffset(220, 34), 30, 3, YELLOW)
	cardNew.AnchorPoint = Vector2.new(0.5, 0)
	cardNew.Text = "NEW BEST!"
	cardNew.Rotation = -4
	cardNew.Visible = false
end

local function pressNow()
	SkillCheckUI.pressNow()
end

local function bindPress()
	ContextActionService:BindActionAtPriority(PRESS_ACTION, function(_name, state)
		if state == Enum.UserInputState.Begin then
			pressNow()
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Space)
	stopTap = LiftTap.listen(pressNow, nil, 0.2)
end

local function unbindPress()
	ContextActionService:UnbindAction(PRESS_ACTION)
	local stop = stopTap
	stopTap = nil
	if stop then
		stop()
	end
end

local runCheck: (run: Active, index: number) -> ()
local finish: () -> ()

function runCheck(run: Active, index: number)
	local challenge = run.queue[index]
	if challenge == nil then
		run.running = false -- (the next check has not arrived yet: it starts the moment it does)
		return
	end
	run.running = true
	run.current = index
	if run.holdStart == nil then
		run.holdStart = os.clock()
		pill.Visible = false
	end
	challenge.detailText = string.format("HELD %s   -   %d CHECKS", formatTime(os.clock() - (run.holdStart :: number)),
		run.held)
	-- Studio test switch (workspace attributes, Studio only): StudioHerculesAutoPress presses each check in the middle of
	-- its zone; StudioHerculesAutoMissAfter = n stops pressing after n checks, so the run ends.
	if RunService:IsStudio() and workspace:GetAttribute("StudioHerculesAutoPress") then
		local missAfter = workspace:GetAttribute("StudioHerculesAutoMissAfter")
		if typeof(missAfter) ~= "number" or run.held < missAfter then
			local centre = (challenge.targetStartDeg + challenge.targetArcDeg / 2) / challenge.needleSpeedDegPerSec
			task.delay(centre, function()
				if active == run and run.current == index and not run.over then
					SkillCheckUI.pressNow()
				end
			end)
		end
	end
	SkillCheckUI.run(challenge, function(pressTime: number?)
		if active ~= run or run.over then
			return
		end
		remotes.press:FireServer(run.runId, index, pressTime)
		run.queue[index] = nil
		local guess = SkillCheckGrade.evaluate(challenge, pressTime)
		if guess.passed then
			run.held += 1
			-- Straight into the next one: no pause, no verdict screen.
			runCheck(run, index + 1)
		else
			run.over = true
			run.running = false
			SkillCheckUI.showVerdict("DROPPED!", false)
			-- (the server's Result normally follows at once; never leave the screen up if it does not)
			task.delay(8, function()
				if active == run then
					finish()
				end
			end)
		end
	end)
end

function finish()
	active = nil
	unbindPress()
	SkillCheckUI.hide()
	gui.Enabled = false
	card.Visible = false
	if cardRays then
		cardRays:Destroy()
		cardRays = nil
	end
	MenuKeys.setOnTurn(false)
	PromptController.hide("HerculesHold", false)
end

local function onBegin(info: any)
	if typeof(info) ~= "table" or typeof(info.runId) ~= "number" then
		return
	end
	active = { runId = info.runId, queue = {}, current = 1, running = false, holdStart = nil, held = 0, over = false }
	MenuKeys.setOnTurn(true)
	PromptController.hide("HerculesHold", true)
	card.Visible = false
	pill.Visible = true
	timerText.Text = "0:00.0"
	countText.Text = "ONE MISS ENDS IT"
	gui.Enabled = true
	UIMotion.pop(timerText.Parent :: GuiObject)
	bindPress()
end

local function onNext(runId: any, index: any, challenge: any)
	local run = active
	if run == nil or runId ~= run.runId or typeof(index) ~= "number" or typeof(challenge) ~= "table" then
		return
	end
	run.queue[index] = challenge
	if not run.running and not run.over and index == run.current then
		runCheck(run, index)
	end
end

local function onResult(runId: any, seconds: any, best: any, rank: any)
	local run = active
	if run == nil or runId ~= run.runId or typeof(seconds) ~= "number" then
		return
	end
	run.over = true
	unbindPress()
	SkillCheckUI.hide()
	timerText.Text = formatTime(seconds)
	countText.Text = string.format("%d CHECKS HELD", run.held)
	pill.Visible = true
	local isBest = typeof(best) == "number" and seconds >= best - 0.05 and seconds >= 1
	cardTime.Text = formatTime(seconds)
	local bits = {}
	if typeof(best) == "number" then
		table.insert(bits, "BEST " .. formatTime(best))
	end
	if typeof(rank) == "number" then
		table.insert(bits, "#" .. rank .. " ON THE BOARD")
	end
	cardBest.Text = table.concat(bits, "   ")
	cardNew.Visible = isBest
	card.Visible = true
	UIMotion.pop(card)
	if isBest then
		-- (the rays turn inside the card only: clipped, so they never reach over the timer)
		local clip = UIFancy.make("Frame", {
			Name = "RaysClip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true,
			ZIndex = 0, Parent = card,
		})
		UIFancy.corner(clip, UDim.new(0, 24))
		UIFancy.rays(clip, UDim2.fromScale(0.5, 0.45), 420, 10, YELLOW)
		cardRays = clip
		UIMotion.sparkle(card, UDim2.fromScale(0.5, 0.4), 14, YELLOW)
	end
	task.delay(3.2, function()
		if active == run then
			finish()
		end
	end)
end

function HerculesHoldController.start()
	remotes = HerculesHoldRemotes.waitOnClient(ReplicatedStorage)
	build()
	remotes.begin.OnClientEvent:Connect(onBegin)
	remotes.next.OnClientEvent:Connect(onNext)
	remotes.result.OnClientEvent:Connect(onResult)
	RunService.RenderStepped:Connect(function()
		local run = active
		if run == nil or run.over then
			return
		end
		if run.holdStart then
			-- (during the checks the time lives on the check panel's own bottom line; the top pill is hidden so
			-- nothing overlaps the panel)
			SkillCheckUI.setDetail(string.format("HELD %s   -   %d CHECKS", formatTime(os.clock() - run.holdStart),
				run.held))
		end
	end)
	-- A respawn mid-hold: the server ends it; tidy up here.
	Players.LocalPlayer.CharacterAdded:Connect(function()
		if active then
			finish()
		end
	end)
end

return HerculesHoldController
