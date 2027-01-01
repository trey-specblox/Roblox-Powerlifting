--!strict
--[[
	MockMeetController
	Client / Meet

	The Mock Meet on the player's screen (GAME_DESIGN.md §29.10). While the
	server has the player in their private meet room (the player attribute
	MockMeetConfig.SlotAttribute) it shows MockMeetUI and draws the server's
	meet state (MockMeetRemotes.STATE).

	It only ASKS: Leave, the chosen attempt weight (typed, or nudged with the
	buttons; Enter or CONFIRM) and LIFT go to the server, which checks and
	decides everything. The weight box explains what the server would refuse
	(the range, 2.5 kg steps, AttemptRules shared with the server) as a
	convenience only. Notices (a refused choice, the cooldown) show under
	the title, also outside a meet.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MockMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("MockMeetConfig"))
local MeetFolder = Shared:WaitForChild("Meet")
local MockMeetRemotes = require(MeetFolder:WaitForChild("MockMeetRemotes"))
local AttemptRules = require(MeetFolder:WaitForChild("AttemptRules"))
local CoinRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("CoinRemotes"))

local MockMeetUI = require(script.Parent:WaitForChild("MockMeetUI"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))

local MockMeetController = {}

-- The remotes a meet screen needs: the Mock Meet's, or the Local meet's (LocalMeetRemotes) with the same meaning.
export type ScreenRemotes = {
	leave: RemoteEvent,
	choose: RemoteEvent,
	ready: RemoteEvent,
	state: RemoteEvent,
	notice: RemoteEvent,
}

local started = false

--[[
	Runs one meet screen: shown while the player attribute `attribute` is set,
	drawing `remotes.state`, sending the choice, LIFT and LEAVE. The Mock Meet
	and the Local meet (LocalMeetController) each run one. Returns the screen, so the
	Local meet can give it everyone's standings.
]]
function MockMeetController.attach(remotes: ScreenRemotes, attribute: string, options: MockMeetUI.Options?): MockMeetUI.Ui
	local player = Players.LocalPlayer

	local state: MockMeetRemotes.MeetState? = nil
	local chosenKg: number? = nil
	local deadline: number? = nil

	-- What is wrong with `kg` for the lift being chosen (range, steps, attempt rules), or nil when it is fine.
	-- The same checks the server makes; the server's answer is the one that counts.
	local function problemWith(kg: number): string?
		local current = state
		if current == nil or current.lift == nil then
			return nil
		end
		if current.minKg and kg < current.minKg - 1e-6 or current.maxKg and kg > current.maxKg + 1e-6 then
			return string.format("Choose between %s and %s kg.", tostring(current.minKg), tostring(current.maxKg))
		end
		local step = MockMeetConfig.WeightStepKg
		if math.abs(kg / step - math.floor(kg / step + 0.5)) > 1e-6 then
			return string.format("Weights go in %s kg steps.", tostring(step))
		end
		local history: AttemptRules.AttemptHistory = {}
		for _, attempt in ipairs(current.attempts[current.lift] or {}) do
			if attempt.result == "GoodLift" or attempt.result == "NoLift" then
				local result: AttemptRules.AttemptResult = if attempt.result == "GoodLift" then "GoodLift" else "NoLift"
				table.insert(history, { weightKg = attempt.weightKg, result = result })
			end
		end
		local ok, rejection = AttemptRules.validate(history, kg)
		if not ok then
			return if rejection then rejection.message else "That weight is not allowed."
		end
		return nil
	end

	local ui: MockMeetUI.Ui
	local function redraw()
		local kg = chosenKg
		local problem: string? = nil
		if state and state.phase == "Choose" then
			problem = if kg then problemWith(kg) else "Type a weight in kg."
		end
		ui.draw(state, kg, problem)
	end

	local function confirm()
		local current = state
		local kg = chosenKg
		-- Nothing to send while the hint shows a problem (the server would refuse it anyway).
		if current == nil or current.phase ~= "Choose" or kg == nil or problemWith(kg) then
			return
		end
		remotes.choose:FireServer(kg)
	end

	ui = MockMeetUI.build({
		leave = function()
			remotes.leave:FireServer()
		end,
		set = function(kg: number)
			local current = state
			if current == nil or current.phase ~= "Choose" then
				return
			end
			-- A QUICK PICK weight (already on the step grid and inside the allowed range); the server checks it again.
			chosenKg = kg
			redraw()
		end,
		typed = function(text: string, submit: boolean)
			if state == nil or state.phase ~= "Choose" then
				return
			end
			-- Digits and one decimal point only ("142,5" is read as 142.5).
			local withPoint = string.gsub(text, ",", ".")
			local cleaned = string.gsub(withPoint, "[^%d%.]", "")
			chosenKg = tonumber(cleaned)
			redraw()
			if submit then
				confirm()
			end
		end,
		confirm = confirm,
		lift = function()
			if state and state.phase == "Ready" then
				remotes.ready:FireServer()
			end
		end,
	}, options)
	ui.gui.Parent = player:WaitForChild("PlayerGui")

	remotes.state.OnClientEvent:Connect(function(newState: MockMeetRemotes.MeetState)
		local previous = state
		state = newState
		-- A fresh choice starts from the server's default.
		if newState.phase == "Choose" and (previous == nil or previous.phase ~= "Choose"
			or previous.lift ~= newState.lift or previous.attemptNumber ~= newState.attemptNumber) then
			chosenKg = newState.suggestedKg
		end
		deadline = if newState.secondsLeft then os.clock() + newState.secondsLeft else nil
		redraw()
	end)
	remotes.notice.OnClientEvent:Connect(function(message: string)
		ui.notice(message)
		if not ui.gui.Enabled then
			-- Outside a meet (the cooldown): show just the notice for a moment.
			ui.gui.Enabled = true
			task.delay(4, function()
				if player:GetAttribute(attribute) == nil then
					ui.gui.Enabled = false
				end
			end)
		end
	end)

	local function refresh()
		local inMeet = player:GetAttribute(attribute) ~= nil
		ui.gui.Enabled = inMeet
		if not inMeet then
			state, chosenKg, deadline = nil, nil, nil
			ui.draw(nil)
			ui.setStandings(nil)
		end
		-- Out of a meet nothing of it stays; in one, each piece shows and hides by the state (MockMeetUI.draw). LEAVE shows
		-- at once, before the first state.
		for _, name in ipairs({ "Strip", "Action", "Leave" }) do
			local child = ui.gui:FindFirstChild(name)
			if child and child:IsA("GuiObject") then
				if not inMeet then
					child.Visible = false
				elseif state == nil then
					child.Visible = name == "Leave" and child:GetAttribute("HiddenOnPhone") ~= true
				end
			end
		end
		-- The coin counter and REWARDS stay away while a meet is on (user 2026-12-20: too much on the screen).
		MenuKeys.setInMeet(options and options.guiName or "MockMeet", inMeet)
	end
	player:GetAttributeChangedSignal(attribute):Connect(refresh)
	refresh()

	RunService.Heartbeat:Connect(function()
		if ui.gui.Enabled then
			ui.setTimer(if deadline then deadline - os.clock() else nil)
		end
	end)
	-- Coins earned during the meet show beside the strip: the counter's own pop-up is off the screen.
	task.spawn(function()
		CoinRemotes.waitForClient(ReplicatedStorage).OnClientEvent:Connect(function(news: CoinRemotes.CoinChange)
			if player:GetAttribute(attribute) ~= nil and typeof(news) == "table"
				and typeof(news.change) == "number" and typeof(news.reason) == "string" then
				ui.coins(news.change, news.reason)
			end
		end)
	end)
	return ui
end

-- (the rooms stand in a row from Origin on: how far off its first one still counts as in it)
local ROOM_REACH = 150

function MockMeetController.start()
	if started then
		return
	end
	started = true
	MockMeetController.attach(MockMeetRemotes.waitForClient(ReplicatedStorage), MockMeetConfig.SlotAttribute, nil)
	-- (the room was met looking sideways at a wall, play test 2027-01-01: the camera turns to where the lifter looks)
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(MockMeetConfig.SlotAttribute):Connect(function()
		if player:GetAttribute(MockMeetConfig.SlotAttribute) ~= nil then
			ArrivalView.whenIn(function(at: Vector3): boolean
				return at.X > MockMeetConfig.Origin.X - ROOM_REACH and math.abs(at.Y - MockMeetConfig.Origin.Y) < ROOM_REACH
			end)
		end
	end)
end

return MockMeetController
