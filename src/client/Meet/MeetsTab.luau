--!strict
--[[
	MeetsTab
	Client / Meet

	The MEETS tab on the left edge (user 2026-11-06: "I should be able to sign up, go do
	something else, then be automatically teleports to compete in my meet"), above the
	coins, outside the venue. It opens the same MEETS list the venue shows, and once
	signed up it counts down to the meet. In a Local meet's hall, between meets, the same
	button is NEXT MEET and goes to the meet room (user 2027-01-01). Asks nothing of the server itself: LocalMeetController owns it.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))

local RoadConfig = require(Shared:WaitForChild("Config"):WaitForChild("RoadConfig"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local MenuKeys = require(UIFolder:WaitForChild("MenuKeys"))
local HudBar = require(UIFolder:WaitForChild("HudBar"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local MeetsTab = {}

local OPEN_KEY = Enum.KeyCode.M

-- The line over the button in a meet hall, and how full its bar is.
export type Hall = { line: string?, share: number }

export type Tab = {
	setVisible: (visible: boolean) -> (),
	-- "MEET 3  0:45" while signed up; nil for just MEETS.
	setCountdown: (text: string?) -> (),
	-- In a meet hall: the same button says NEXT MEET, with the State points over it (nil: not shown there).
	setHall: (hall: Hall?) -> (),
}

function MeetsTab.build(onToggle: () -> (), isOpen: (() -> boolean)?): Tab
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeetsTab"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	UIStyle.fitToScreen(gui)

	local tab = Instance.new("TextButton")
	tab.Name = "Tab"
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.new(0, 0, 0.5, LocalMeetConfig.MeetsTabOffsetY)
	tab.Size = UDim2.fromOffset(150, 44)
	tab.BackgroundColor3 = C.ink
	tab.BorderSizePixel = 0
	tab.AutoButtonColor = true
	tab.Text = ""
	tab.Parent = gui
	UIStyle.stroke(tab, C.yellow, 2)
	local label = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -20, 1, 0), SIZES.body, C.white, UIStyle.heading())
	label.Text = "MEET"
	local keyHint = UIStyle.text(tab, "Key", UDim2.new(0, 10, 1, 2), UDim2.fromOffset(100, 16), SIZES.small, C.muted)
	keyHint.Text = "[" .. OPEN_KEY.Name .. "]"
	keyHint.Visible = not UIStyle.isTouchOnly()

	tab.Activated:Connect(onToggle)
	-- (the button is on the bottom menu bar now: HudBar, user 2026-11-29)
	-- MEET: bigger, in the MIDDLE of the bar (user 2026-12-11, GAME_DESIGN §46: three buttons each side), opening the
	-- full-screen meet picker (MeetPicker).
	HudBar.add(tab, { id = "Meets", label = "MEET", key = OPEN_KEY, order = 4.5, accent = Color3.fromRGB(226, 46, 56),
		onPress = onToggle, isOpen = isOpen, big = true })
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gui.Enabled and tab.Visible and MenuKeys.allowed(gameProcessed) and input.KeyCode == OPEN_KEY then
			onToggle()
		end
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local outside, hall, countdown = true, nil :: Hall?, nil :: string?
	local function draw()
		tab.Visible = outside or hall ~= nil
		HudBar.setLabel("Meets", countdown or (if hall then RoadConfig.Words.NextMeet else nil), if countdown then C.yellow else nil)
		HudBar.setTally("Meets", if hall then hall.line else nil, if hall then hall.share else nil)
	end
	return {
		setVisible = function(visible: boolean)
			outside = visible
			draw()
		end,
		setCountdown = function(text: string?)
			countdown = text
			label.Text = text or "MEET"
			label.TextColor3 = if text then C.yellow else C.white
			draw()
		end,
		setHall = function(now: Hall?)
			hall = now
			draw()
		end,
	}
end

return MeetsTab
