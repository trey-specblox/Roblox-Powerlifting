--!strict
--[[
	TomorrowNote
	Client / UI

	COME BACK TOMORROW (user's overnight list, 2026-12-28): when a player opens the Roblox menu, which is how they leave, a small
	banner at the top says what the next daily reward is, with its picture. Has today's not been claimed yet, it says that
	instead. It goes when the menu closes.

	The Roblox menu covers the middle of the screen (nearly all of a phone's), so the banner stands in the free strip beside
	Roblox's own round buttons (ScreenInsets.TopbarSafeInsets).
	Display only: what is shown comes from the Daily Rewards screen's own answer from the server.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local DailyRewardsMenu = require(script.Parent:WaitForChild("DailyRewardsMenu"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local TomorrowNote = {}

local HEIGHT, WIDTH, GAP = 48, 420, 5
local PICTURE = 40

local started = false

function TomorrowNote.start()
	if started then
		return
	end
	started = true
	local make = UIFancy.make
	local player = Players.LocalPlayer
	local gui = make("ScreenGui", { Name = "TomorrowNote", ResetOnSpawn = false, DisplayOrder = 250, Enabled = false,
		ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui") })
	local card = make("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, GAP),
		Size = UDim2.new(1, -16, 0, HEIGHT), BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Parent = gui })
	make("UISizeConstraint", { MaxSize = Vector2.new(WIDTH, HEIGHT), Parent = card })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(24, 34, 78), Color3.fromRGB(10, 14, 36)), Parent = card })
	UIFancy.corner(card, UDim.new(0, 12))
	UIFancy.outline(card, 2.5, UIStyle.Colours.yellow)
	local pictures = make("Frame", { Name = "Pictures", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 0),
		Size = UDim2.new(0, PICTURE, 1, 0), Parent = card })
	local head = UIFancy.words(card, "Head", UDim2.fromOffset(0, 4), UDim2.fromOffset(100, 18), 14, 1.5, UIStyle.Colours.yellow)
	local words = UIFancy.words(card, "Words", UDim2.fromOffset(0, 23), UDim2.fromOffset(100, 21), 16, 1.5)
	head.TextXAlignment, words.TextXAlignment = Enum.TextXAlignment.Left, Enum.TextXAlignment.Left
	words.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 16, MinTextSize = 10, Parent = words })
	local tick = make("Sound", { Name = "Shown", SoundId = GearStatsConfig.Sounds.Tick, Volume = 0.35, Parent = gui })

	GuiService.MenuOpened:Connect(function()
		local reward = DailyRewardsMenu.upcoming()
		-- (not over the loading screen or in the opening dream)
		if reward == nil or player:GetAttribute("LoadingScreen") == true or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil then
			return
		end
		pictures:ClearAllChildren()
		local wide = DailyRewardsMenu.pictures(pictures, reward.grants, PICTURE)
		pictures.Size = UDim2.new(0, wide, 1, 0)
		for _, label in ipairs({ head, words }) do
			label.Position = UDim2.fromOffset(wide + 16, label.Position.Y.Offset)
			label.Size = UDim2.new(1, -wide - 26, 0, label.Size.Y.Offset)
		end
		head.Text = if reward.today then "WAIT! YOU DIDN'T CLAIM TODAY'S REWARD" else "COME BACK TOMORROW AND GET"
		words.Text = reward.text
		card.Position = UDim2.new(0.5, 0, 0, -HEIGHT - 8)
		gui.Enabled = true
		tick:Play()
		TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = UDim2.new(0.5, 0, 0, GAP) }):Play()
	end)
	GuiService.MenuClosed:Connect(function()
		gui.Enabled = false
	end)
end

return TomorrowNote
