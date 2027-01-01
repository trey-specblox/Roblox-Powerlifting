--!strict
--[[
	SkipWarning
	Client / UI

	SKIP in the tutorial asks first (user 2026-12-27): a warning sound, a shaking warning sign, and every reward the player
	would miss, added up (TutorialConfig.giftsLeft), each with its picture, its number and what it is good for. KEEP GOING is
	the big button; SKIP ANYWAY is right beside it and works at once.

	Used by the first day's card (UI/Tutorial) and the dream (World/DreamScene). It decides nothing: the button calls the
	screen that asked, and the server ends the step as before.

	PERFORMANCE: built when SKIP is pressed, gone when it closes; the only loop is the sign's tween.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local DailyRewardConfig = require(Config:WaitForChild("DailyRewardConfig"))
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local SkipWarning = {}

local make = UIFancy.make
local C = UIStyle.Colours
local W = TutorialConfig.SkipWarning
local SCENE = "SkipWarning"
local BOX = Vector2.new(820, 482)
local TILE = Vector2.new(182, 190)
local GAP = 14
local EDGE = 12 -- (between the box and the screen's edge)
local RED_TOP, RED_BOTTOM = Color3.fromRGB(255, 96, 84), Color3.fromRGB(188, 32, 36)

local gui: ScreenGui? = nil

function SkipWarning.isOpen(): boolean
	return gui ~= nil
end

function SkipWarning.close()
	local was = gui
	gui = nil
	if was then
		was:Destroy()
		MenuKeys.setScene(SCENE, false)
	end
end

local function commas(number: number): string
	local text = tostring(math.floor(number))
	local before = ""
	while text ~= before do
		before = text
		text = string.gsub(text, "^(%d+)(%d%d%d)", "%1,%2")
	end
	return text
end

type Tile = { amount: string, name: string, why: string, image: string }
local function tilesFor(left: TutorialConfig.Gift): { Tile }
	local tiles: { Tile } = {}
	local coins, food, spins = left.coins or 0, (left.steak or 0) + (left.meal or 0), left.spins or 0
	if coins > 0 then
		table.insert(tiles, { amount = commas(coins), name = "COINS", why = W.Coins, image = BattlePassConfig.Icons.Coins })
	end
	if left.crate then
		table.insert(tiles, { amount = "1", name = "FREE CRATE", why = W.Crate, image = BattlePassConfig.Icons.GearCrate })
	end
	if food > 0 then
		table.insert(tiles, { amount = commas(food), name = "MEALS & STEAKS", why = W.Food, image = BattlePassConfig.Icons.CookSkip }) -- (the drawn steak)
	end
	if spins > 0 then
		table.insert(tiles, { amount = commas(spins), name = "LUCK SPINS", why = W.Spins, image = DailyRewardConfig.Icons.LuckWheel })
	end
	return tiles
end

-- Asks. `kind`: whose words ("Day" or "Dream"); `step`: the step they are on. `onSkip` is called when they skip after all.
function SkipWarning.open(kind: string, step: string?, onSkip: () -> ())
	if gui then
		return
	end
	local tiles = tilesFor(TutorialConfig.giftsLeft(step, Players.LocalPlayer:GetAttribute(TutorialConfig.AgainAttribute) :: number?,
		Players.LocalPlayer:GetAttribute(TutorialConfig.PaidAttribute)))
	local words = if #tiles == 0 then (if kind == "Dream" then W.AgainDream else W.Again) elseif kind == "Dream" then W.Dream else W.Day
	local high = if #tiles == 0 then BOX.Y - TILE.Y - 8 else BOX.Y -- (a replay with nothing left to miss)
	local screen = make("ScreenGui", { Name = SCENE, ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 220 }) :: ScreenGui -- (over a lesson and any menu)
	screen:SetAttribute("StaysInScenes", true)
	gui = screen
	local dim = make("Frame", { Name = "Dim", BackgroundColor3 = C.navyDeep, BackgroundTransparency = 1, BorderSizePixel = 0, Active = true,
		Size = UDim2.fromScale(1, 1), Parent = screen })
	TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 0.25 }):Play()

	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(BOX.X, high),
		BackgroundColor3 = C.navy, BorderSizePixel = 0, Active = true, ZIndex = 2, Parent = screen })
	UIFancy.corner(box, UDim.new(0, 26))
	UIFancy.outline(box, 5, RED_TOP)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(UIFancy.White, Color3.fromRGB(165, 172, 210)), Parent = box })
	local scale = make("UIScale", { Parent = box })
	local function whole(): number
		local size = screen.AbsoluteSize
		local wanted = if size.Y < 520 then 0.84 else math.clamp(size.Y / 860, 0.8, 1.3)
		return math.min(wanted, (size.X - 2 * EDGE) / BOX.X, (size.Y - 2 * EDGE) / (high + 10))
	end

	-- the red band with the warning sign: a yellow road sign that shakes
	local band = make("Frame", { Name = "Band", Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(BOX.X - 28, 76), BackgroundColor3 = UIFancy.White,
		BorderSizePixel = 0, ZIndex = 3, Parent = box })
	UIFancy.corner(band, UDim.new(0, 18))
	UIFancy.outline(band, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(RED_TOP, RED_BOTTOM), Parent = band })
	local holder = make("Frame", { Name = "Sign", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(52, 38),
		Size = UDim2.fromOffset(74, 74), Rotation = -9, ZIndex = 4, Parent = band })
	local sign = make("Frame", { Name = "Diamond", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(50, 50),
		Rotation = 45, BackgroundColor3 = C.yellow, BorderSizePixel = 0, ZIndex = 4, Parent = holder })
	UIFancy.corner(sign, UDim.new(0, 10))
	UIFancy.outline(sign, 3.5)
	local mark = UIFancy.words(holder, "Mark", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 46, 0, UIFancy.Ink)
	mark.Text, mark.ZIndex = "!", 5
	TweenService:Create(holder, TweenInfo.new(0.09, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 9, true), { Rotation = 9 }):Play()
	local head = UIFancy.words(band, "Head", UDim2.fromOffset(100, 8), UDim2.new(1, -118, 1, -16), 40, 3.5)
	head.Text, head.TextScaled, head.TextXAlignment, head.ZIndex = words.head, true, Enum.TextXAlignment.Left, 4
	make("UITextSizeConstraint", { MaxTextSize = 42, MinTextSize = 14, Parent = head })

	local advice = UIFancy.words(box, "Advice", UDim2.fromOffset(28, 98), UDim2.fromOffset(BOX.X - 56, 38), 32, 3, C.yellow)
	advice.Text, advice.ZIndex = W.Advice, 3
	local text = UIFancy.words(box, "Text", UDim2.fromOffset(28, 140), UDim2.fromOffset(BOX.X - 56, 52), 22, 0, nil, UIFancy.BodyFont)
	text.Text, text.ZIndex = words.text, 3

	-- what they would miss
	local x = (BOX.X - (#tiles * TILE.X + (#tiles - 1) * GAP)) / 2
	for index, one in ipairs(tiles) do
		local tile = make("Frame", { Name = "Tile" .. index, Position = UDim2.fromOffset(x + (index - 1) * (TILE.X + GAP), 200), Size = UDim2.fromOffset(TILE.X, TILE.Y),
			BackgroundColor3 = Color3.fromRGB(46, 64, 126), BorderSizePixel = 0, ZIndex = 3, Parent = box })
		UIFancy.corner(tile, UDim.new(0, 18))
		UIFancy.outline(tile, 3)
		make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 6), Size = UDim2.fromOffset(84, 78),
			ScaleType = Enum.ScaleType.Fit, Image = one.image, ZIndex = 4, Parent = tile })
		local amount = UIFancy.words(tile, "Amount", UDim2.fromOffset(4, 82), UDim2.new(1, -8, 0, 36), 34, 3, C.yellow)
		local name = UIFancy.words(tile, "Name", UDim2.fromOffset(4, 116), UDim2.new(1, -8, 0, 24), 20, 2.5)
		local why = UIFancy.words(tile, "Why", UDim2.fromOffset(8, 142), UDim2.new(1, -16, 0, 42), 17, 0, nil, UIFancy.BodyFont)
		amount.Text, name.Text, why.Text = one.amount, one.name, one.why
		amount.ZIndex, name.ZIndex, why.ZIndex = 4, 4, 4
	end

	-- the two buttons
	local stay = UIFancy.button(box, "Stay", words.stay, UDim2.fromOffset(BOX.X - 28 - 440, high - 76), UDim2.fromOffset(440, 60), Color3.fromRGB(126, 226, 92),
		Color3.fromRGB(54, 158, 52), 32, function()
			SkipWarning.close()
		end)
	local skip = UIFancy.button(box, "SkipAnyway", words.skip, UDim2.fromOffset(28, high - 76), UDim2.fromOffset(306, 60), Color3.fromRGB(120, 130, 170),
		Color3.fromRGB(74, 82, 122), 24, function()
			SkipWarning.close()
			onSkip()
		end)
	stay.ZIndex, skip.ZIndex = 4, 4

	MenuKeys.setScene(SCENE, true, SCENE)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	scale.Scale = whole() * 0.7
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = whole() }):Play()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		scale.Scale = whole()
	end)
	for index, note in ipairs(W.Notes) do
		local sound = make("Sound", { Name = "Warning" .. index, SoundId = KitchenConfig.Sounds.Buzzer, Volume = W.Volume, PlaybackSpeed = note.speed, Parent = screen })
		task.delay(note.at, function()
			if gui == screen then
				sound:Play()
			end
		end)
	end
end

return SkipWarning
