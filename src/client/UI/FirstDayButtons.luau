--!strict
--[[
	FirstDayButtons
	Client / UI

	A brand-new player's screen fills up one button at a time, each one as the Gym Owner comes to it, instead of 11 at once from
	the first second (play test 2026-12-29). Which button comes with which step: TutorialConfig.ButtonsFrom; what is not named
	there (RANKS, PASS, STORE, REWARDS) comes when the first day is over. Nobody else notices anything.
	OFF until the user says yes (TutorialConfig.ButtonsOneByOne; in Studio also the workspace attribute StudioOneByOne).

	The bottom bar leaves its buttons out by itself (HudBar.hold). The buttons on the left wait in a hidden frame of their own
	screen, so whatever shows and hides them goes on as always and they simply never draw.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("TutorialConfig"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))

local FirstDayButtons = {}

local LEFT = {
	{ id = "Rewards", screen = "DailyRewards", piece = "Tab" },
	{ id = "Rewards", screen = "DailyRewards", piece = "BoostNote" },
	{ id = "Quests", screen = "Quests", piece = "Tab" },
	{ id = "Invite", screen = "InviteFriends", piece = "Tab" },
	{ id = "Store", screen = "Store", piece = "Tab" },
}

local started = false
local homes: { [GuiObject]: Instance } = {}

local function on(): boolean
	return TutorialConfig.ButtonsOneByOne or (RunService:IsStudio() and Workspace:GetAttribute("StudioOneByOne") == true)
end

local function stashOf(screen: Instance): Instance
	local stash = screen:FindFirstChild("FirstDayHidden")
	if stash == nil then
		local made = Instance.new("Frame")
		made.Name = "FirstDayHidden"
		made.BackgroundTransparency = 1
		made.Size = UDim2.fromScale(1, 1)
		made.Visible = false
		made.Parent = screen
		stash = made
	end
	return stash :: Instance
end

local function pop(piece: GuiObject)
	local scale = piece:FindFirstChildOfClass("UIScale")
	if scale then
		local full = scale.Scale
		scale.Scale = full * 0.4
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = full }):Play()
	end
end

local function update()
	local player = Players.LocalPlayer
	local index = TutorialConfig.indexOf(player:GetAttribute(TutorialConfig.StepAttribute) :: string?)
	local holding = index ~= nil and on()
	local function waits(id: string): boolean
		local from = TutorialConfig.indexOf(TutorialConfig.ButtonsFrom[id])
		return holding and (from == nil or (index :: number) < from)
	end
	HudBar.hold(if holding then waits else nil)
	local screens = player:WaitForChild("PlayerGui")
	for _, at in ipairs(LEFT) do
		local screen = screens:FindFirstChild(at.screen)
		local piece = screen and screen:FindFirstChild(at.piece, true)
		if screen == nil or piece == nil or not piece:IsA("GuiObject") then
			continue
		end
		local home = homes[piece]
		if waits(at.id) then
			if home == nil and piece.Parent then
				homes[piece] = piece.Parent
				piece.Parent = stashOf(screen)
			end
		elseif home then
			homes[piece] = nil
			piece.Parent = home
			pop(piece)
		end
	end
end

function FirstDayButtons.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	player:GetAttributeChangedSignal(TutorialConfig.StepAttribute):Connect(update)
	update()
	-- (the screens are made one after another as the game starts: whatever comes later is put away too)
	player:WaitForChild("PlayerGui").ChildAdded:Connect(function()
		task.defer(update)
	end)
	task.spawn(function()
		for _ = 1, 20 do
			task.wait(1)
			if player:GetAttribute(TutorialConfig.StepAttribute) ~= nil then
				update()
			end
		end
	end)
end

return FirstDayButtons
