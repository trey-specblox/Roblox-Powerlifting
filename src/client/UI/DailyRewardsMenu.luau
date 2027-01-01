--!strict
--[[
	DailyRewardsMenu
	Client / UI

	THE DAILY REWARDS SCREEN (GAME_DESIGN §47, user 2026-12-19, from their two reference pictures: a 7-tile "Daily
	Rewards" grid with claimed / today / locked tiles and a wide day-7 tile, and a "Rewards" panel with a DAILY LOGIN
	REWARDS row, a big yellow CLAIM DAY button, a reset countdown and a PLAYTIME REWARDS row).

		BUTTON     a purple REWARDS button on the LEFT, under the coin counter (user: "Left side, under coins"), with a
		           red "!" while something is ready to claim
		WEEK ROW   the seven calendar days around today, big: claimed days dark with a green tick, today green and
		           glowing, the days ahead locked (the big days gold)
		MONTH      a strip of all the calendar's days (30), so the whole month reads at a glance
		CLAIM      a big yellow CLAIM DAY n button, or COME BACK TOMORROW with the countdown to the new UTC day
		PLAYTIME   six tiles (5 min ... 2 hours of play today), each CLAIM, the time left, or CLAIMED
		PHONE      (UIPhone, user 2026-12-23) the calendar and the playtime tiles on two pages, half as big again

	Pictures: the game's own renders (coins and the gear crate from the battle pass, the rare strongman's booster
	flasks). The luck spin and the button's gift are drawn in code for now (no render yet).
	Sounds: the chalk clap on opening (UIScreen), the good-lift lights chime on a claim (MeetSoundConfig).
	Display only: the server decides the day, the time played and every reward (DailyRewardService); this only asks.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local DailyRewardConfig = require(Config:WaitForChild("DailyRewardConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local RareStrongmanConfig = require(Config:WaitForChild("RareStrongmanConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local ShopConfig = require(Config:WaitForChild("ShopConfig"))
local CoinConfig = require(Config:WaitForChild("CoinConfig"))
local ItemIconConfig = require(Config:WaitForChild("ItemIconConfig"))
local DailyRewardRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("DailyRewardRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local C = UIStyle.Colours
local make = UIFancy.make

local DailyRewardsMenu = {}

local PHONE = UIStyle.isTouchOnly()
local PANEL_W = if PHONE then UIPhone.PANEL.X else 1060
local PANEL_H = if PHONE then UIPhone.PANEL.Y else 690
local TILE_W, TILE_H, TILE_GAP = 136, if PHONE then 226 else 214, 10
-- A day that gives a gear look (Day 7's TTT singlet) gets a wider tile with the piece standing in it, nearly as tall as
-- the tile (user 2026-12-24: "i just want the TTT singlet to be more visible"); the week's other tiles give up the room.
local HERO_W, BESIDE_HERO_W = 226, 121
local PLAY_W, PLAY_H, PLAY_GAP = 160, if PHONE then 218 else 172, 10
local PHONE_SCALE = 1.45 -- the phone's tiles
local PIP_W, PIP_H, PIP_GAP = 26, 12, 4

local GREEN_TOP, GREEN_BOTTOM = Color3.fromRGB(70, 214, 120), Color3.fromRGB(22, 128, 64)
local GOLD_TOP, GOLD_BOTTOM = Color3.fromRGB(255, 206, 60), Color3.fromRGB(196, 118, 10)
local DARK_TOP, DARK_BOTTOM = Color3.fromRGB(44, 48, 58), Color3.fromRGB(24, 26, 32)
local NAVY_TOP, NAVY_BOTTOM = Color3.fromRGB(34, 42, 80), Color3.fromRGB(16, 20, 42)
local PURPLE_TOP, PURPLE_BOTTOM = Color3.fromRGB(176, 92, 255), Color3.fromRGB(104, 38, 196)
local GREY_TOP, GREY_BOTTOM = Color3.fromRGB(120, 124, 136), Color3.fromRGB(70, 72, 82)
local TICK_GREEN = Color3.fromRGB(46, 200, 100)
local DOT_RED = Color3.fromRGB(235, 40, 50)
-- How long the screen that opens by itself after joining waits for a busy player (seconds).
local AUTO_OPEN_WAIT = 60

local started = false

-- Small words grow on short screens (phones: the whole panel is scaled to about 0.44 there, and 12-16 px captions became
-- unreadable, iPhone 17 Pro check 2026-12-20). Read when a tile is drawn.
local function small(size: number): number
	if PHONE then
		return math.floor(size * 1.25 + 0.5) -- (its tiles are drawn bigger already)
	end
	local camera = workspace.CurrentCamera
	local short = camera ~= nil and camera.ViewportSize.Y < 520
	return if short then math.floor(size * 1.4 + 0.5) else size
end

local function corner(target: GuiObject, radius: number)
	UIFancy.corner(target, UDim.new(0, radius))
end

local function gradient(target: GuiObject, top: Color3, bottom: Color3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom), Parent = target })
end

local function words(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, stroke: number,
	colour: Color3?, align: Enum.TextXAlignment?): TextLabel
	local label = UIFancy.words(parent, name, position, size, textSize, stroke, colour)
	if align then
		label.TextXAlignment = align
	end
	return label
end

-- "21h 22m", "4m 10s", "12s".
local function clockText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return string.format("%dh %02dm", s // 3600, (s % 3600) // 60)
	elseif s >= 60 then
		return string.format("%dm %02ds", s // 60, s % 60)
	end
	return string.format("%ds", s)
end

-- A luck-wheel spin, drawn (no render yet): a gold rim, eight coloured wedges as spokes, a hub and a red pointer.
local WHEEL_COLOURS = { Color3.fromRGB(235, 64, 64), Color3.fromRGB(250, 206, 36), Color3.fromRGB(70, 146, 255),
	Color3.fromRGB(70, 214, 120) }
local function wheelPicture(parent: Instance, size: number): Frame
	local holder = make("Frame", { Name = "Wheel", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Parent = parent })
	local rim = make("Frame", {
		Name = "Rim", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromScale(0.9, 0.9),
		BackgroundColor3 = Color3.fromRGB(255, 214, 80), BorderSizePixel = 0, Parent = holder,
	})
	UIFancy.corner(rim, UDim.new(0.5, 0))
	UIFancy.outline(rim, 2)
	local face = make("Frame", {
		Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.82, 0.82),
		BackgroundColor3 = Color3.fromRGB(250, 246, 236), BorderSizePixel = 0, ClipsDescendants = false, Parent = rim,
	})
	UIFancy.corner(face, UDim.new(0.5, 0))
	for i = 1, 8 do
		local arm = make("Frame", { Name = "Arm", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Rotation = 45 * (i - 1), Parent = face })
		make("Frame", {
			Name = "Wedge", BackgroundColor3 = WHEEL_COLOURS[(i - 1) % #WHEEL_COLOURS + 1], BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.3, 0.48), Parent = arm,
		})
	end
	local hub = make("Frame", {
		Name = "Hub", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.24, 0.24),
		BackgroundColor3 = Color3.fromRGB(255, 214, 80), BorderSizePixel = 0, ZIndex = 3, Parent = face,
	})
	UIFancy.corner(hub, UDim.new(0.5, 0))
	UIFancy.outline(hub, 2)
	local pointer = make("Frame", {
		Name = "Pointer", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.1), Size = UDim2.fromScale(0.2, 0.2),
		Rotation = 45, BackgroundColor3 = DOT_RED, BorderSizePixel = 0, ZIndex = 4, Parent = holder,
	})
	UIFancy.outline(pointer, 2)
	return holder
end

-- A present for the REWARDS button, drawn: a red box, a lid, a yellow ribbon and bow.
local function giftPicture(parent: Instance, size: number): Frame
	local holder = make("Frame", { Name = "Gift", BackgroundTransparency = 1, Size = UDim2.fromOffset(size, size), Parent = parent })
	local box = make("Frame", {
		Name = "Box", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.96), Size = UDim2.fromScale(0.72, 0.5),
		BackgroundColor3 = Color3.fromRGB(232, 58, 70), BorderSizePixel = 0, Parent = holder,
	})
	corner(box, 3)
	UIFancy.outline(box, 2)
	local lid = make("Frame", {
		Name = "Lid", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.48), Size = UDim2.fromScale(0.86, 0.18),
		BackgroundColor3 = Color3.fromRGB(250, 82, 92), BorderSizePixel = 0, ZIndex = 2, Parent = holder,
	})
	corner(lid, 3)
	UIFancy.outline(lid, 2)
	for _, piece in ipairs({ { box, 0.2 }, { lid, 0.2 } }) do
		make("Frame", {
			Name = "Ribbon", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromScale(piece[2], 1),
			BackgroundColor3 = C.yellow, BorderSizePixel = 0, ZIndex = 3, Parent = piece[1],
		})
	end
	for _, side in ipairs({ -1, 1 }) do
		local bow = make("Frame", {
			Name = "Bow", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + side * 0.11, 0.24),
			Size = UDim2.fromScale(0.2, 0.2), Rotation = 45, BackgroundColor3 = C.yellow, BorderSizePixel = 0, ZIndex = 4, Parent = holder,
		})
		UIFancy.outline(bow, 2)
	end
	return holder
end

-- A green round badge with a white tick in it (drawn: two white bars), `size` across, at `position` (centre).
local function tickBadge(parent: Instance, position: UDim2, size: number, z: number): Frame
	local badge = make("Frame", {
		Name = "Tick", BackgroundColor3 = TICK_GREEN, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position, Size = UDim2.fromOffset(size, size), ZIndex = z, Parent = parent,
	})
	UIFancy.corner(badge, UDim.new(0.5, 0))
	UIFancy.outline(badge, 3, UIFancy.White)
	local bar = math.max(4, math.floor(size * 0.13))
	local short = make("Frame", {
		Name = "Short", BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.36, 0.56), Size = UDim2.fromOffset(math.floor(size * 0.32), bar), Rotation = 45,
		ZIndex = z + 1, Parent = badge,
	})
	corner(short, 2)
	local long = make("Frame", {
		Name = "Long", BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.58, 0.47), Size = UDim2.fromOffset(math.floor(size * 0.56), bar), Rotation = -50,
		ZIndex = z + 1, Parent = badge,
	})
	corner(long, 2)
	return badge
end

-- A grant's picture (size x size), its badge text (or nil) and its caption.
local function grantLook(grant: DailyRewardConfig.Grant): (string?, string?, string)
	if grant.kind == "Coins" then
		local amount = grant.amount or 0
		return BattlePassConfig.Icons.Coins, CoinConfig.short(amount), CoinConfig.format(amount) .. " COINS"
	elseif grant.kind == "Spins" then
		local count = grant.count or 1
		return nil, "x" .. count, string.format("%d LUCK SPIN%s", count, if count == 1 then "" else "S")
	elseif grant.kind == "Booster" then
		local spec = RareStrongmanConfig.booster(grant.size)
		return if spec then spec.icon else nil, (grant.minutes or 0) // 60 .. "h",
			string.format("%d%% MORE STATS %s", if spec then spec.percent else 0, RareStrongmanConfig.lengthText(grant.minutes))
	elseif grant.kind == "Crate" then
		local name = "RANDOM CRATE"
		for _, crate in ipairs(GearStatsConfig.Crates) do
			if crate.id == grant.crate then
				name = crate.name
			end
		end
		return BattlePassConfig.Icons.GearCrate, nil, name
	elseif grant.kind == "CoinBoost" then
		local meets = grant.meets or 1
		return BattlePassConfig.Icons.Coins, "x" .. tostring(grant.factor),
			string.format("x%s COINS · %s", tostring(grant.factor), if meets == 1 then "NEXT MEET" else "NEXT " .. meets .. " MEETS")
	elseif grant.kind == "LuckBoost" then
		return nil, (grant.minutes or 0) .. "m", string.format("x2 LUCK %d MIN", grant.minutes or 0)
	elseif grant.kind == "Mystery" then
		return nil, "?", "MYSTERY REWARD"
	elseif grant.kind == "Item" then
		-- a gear look (the TTT singlet): its item picture, else its chest print
		local look = ShopConfig.find(grant.item or "")
		local picture = ItemIconConfig.icon(grant.item or "")
			or (if look and look.print and look.print.image ~= "rbxassetid://0" then look.print.image else nil)
		return picture, nil, string.upper(if look then look.name .. " SINGLET" else "SINGLET")
	end
	return nil, nil, ""
end

-- What a mystery pool can give, for its tile ("COINS, SPINS, LUCK OR BOOSTER").
local MYSTERY_WORDS = { Coins = "COINS", Spins = "SPINS", LuckBoost = "LUCK", Booster = "BOOSTER", Crate = "CRATE" }
local function mysteryText(pool: any): string
	local names = {}
	for _, entry in ipairs(DailyRewardConfig.MysteryPools[pool] or {}) do
		local name = MYSTERY_WORDS[entry.grant.kind]
		if name and not table.find(names, name) then
			table.insert(names, name)
		end
	end
	if #names <= 1 then
		return table.concat(names)
	end
	return table.concat(names, ", ", 1, #names - 1) .. " OR " .. names[#names]
end

-- The gear look a day gives, if it gives one.
local function lookOf(day: number): DailyRewardConfig.Grant?
	local spec = DailyRewardConfig.day(day)
	for _, grant in ipairs(if spec then spec.grants else {}) do
		if grant.kind == "Item" and grantLook(grant) ~= nil then
			return grant
		end
	end
	return nil
end

-- Where each tile of a week stands and how wide it is: `first` and the `count` - 1 days after it.
local function weekPlaces(first: number, count: number): { { x: number, width: number } }
	local hero = false
	for i = 0, count - 1 do
		hero = hero or lookOf(first + i) ~= nil
	end
	local places, x = {}, 0
	for i = 0, count - 1 do
		local width = if not hero then TILE_W elseif lookOf(first + i) then HERO_W else BESIDE_HERO_W
		table.insert(places, { x = x, width = width })
		x += width + TILE_GAP
	end
	return places
end

-- One grant's picture with its badge, `size` square, at `position` (centre) in `parent`.
local function grantPicture(parent: Instance, grant: DailyRewardConfig.Grant, position: UDim2, size: number, z: number)
	local image, badge = grantLook(grant)
	local slot = make("Frame", {
		Name = "Grant", BackgroundColor3 = Color3.fromRGB(10, 12, 20), BackgroundTransparency = 0.45, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Position = position, Size = UDim2.fromOffset(size, size), ZIndex = z, Parent = parent,
	})
	corner(slot, 10)
	UIFancy.outline(slot, 2, Color3.fromRGB(0, 0, 0), 0.3)
	if image then
		make("ImageLabel", {
			Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(0.92, 0.92), Image = image, ScaleType = Enum.ScaleType.Fit, ZIndex = z + 1, Parent = slot,
		})
	elseif grant.kind == "Spins" or grant.kind == "LuckBoost" or grant.kind == "Mystery" then
		-- The luck wheel (spins, the luck boost) or the gift (a mystery): the render once uploaded, else drawn.
		local render = if grant.kind == "Mystery" then DailyRewardConfig.Icons.Gift
			elseif grant.kind == "LuckBoost" then DailyRewardConfig.Icons.LuckBoost else DailyRewardConfig.Icons.LuckWheel
		if render ~= "" then
			make("ImageLabel", {
				Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(0.92, 0.92), Image = render, ScaleType = Enum.ScaleType.Fit, ZIndex = z + 1, Parent = slot,
			})
		else
			local drawn = if grant.kind == "Mystery" then giftPicture(slot, math.floor(size * 0.86))
				else wheelPicture(slot, math.floor(size * 0.86))
			drawn.AnchorPoint = Vector2.new(0.5, 0.5)
			drawn.Position = UDim2.fromScale(0.5, 0.5)
			for _, child in ipairs(drawn:GetDescendants()) do
				if child:IsA("GuiObject") then
					child.ZIndex += z
				end
			end
		end
	end
	if badge then
		local tag = words(slot, "Badge", UDim2.new(0, 0, 1, -22), UDim2.new(1, -4, 0, 22), small(18), 2, nil, Enum.TextXAlignment.Right)
		tag.Text = badge
		tag.ZIndex = z + 6
	end
end

-- The grants of a day or tier side by side in `area` (one big, or two smaller).
local function grantRow(area: Frame, grants: { DailyRewardConfig.Grant }, big: number, small: number, z: number)
	if #grants == 1 then
		grantPicture(area, grants[1], UDim2.fromScale(0.5, 0.5), big, z)
	else
		for index, grant in ipairs(grants) do
			grantPicture(area, grant, UDim2.new(0.5, (index - 1.5) * (small + 6), 0.5, 0), small, z)
		end
	end
end

local function captionOf(grants: { DailyRewardConfig.Grant }): string
	local parts = {}
	for _, grant in ipairs(grants) do
		local _, _, caption = grantLook(grant)
		if grant.kind == "Mystery" and #grants == 1 then
			-- (alone on its tile: what it can give; next to another reward there's no room)
			caption = "MYSTERY: " .. mysteryText(grant.pool)
		end
		table.insert(parts, caption)
	end
	return table.concat(parts, " + ")
end

local function playCue(name: string)
	local cue = if name == "Claim" then DailyRewardConfig.ClaimSound else MeetSoundConfig.Cues[name]
	if cue == nil then
		return
	end
	local sound = make("Sound", { SoundId = cue.id, Volume = cue.volume, Parent = SoundService })
	sound.Ended:Connect(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(8, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

-- The next reward to come back for (UI/TomorrowNote): today's while it waits, else tomorrow's; nil until the server has said.
export type Upcoming = { today: boolean, day: number, grants: { DailyRewardConfig.Grant }, text: string }
local upcoming: () -> Upcoming? = function()
	return nil
end
function DailyRewardsMenu.upcoming(): Upcoming?
	return upcoming()
end

-- These grants' pictures in a row from the left of `parent`, each `size` square. Returns the row's width.
function DailyRewardsMenu.pictures(parent: Instance, grants: { DailyRewardConfig.Grant }, size: number): number
	for index, grant in ipairs(grants) do
		grantPicture(parent, grant, UDim2.new(0, (index - 0.5) * size + (index - 1) * 5, 0.5, 0), size, 2)
	end
	return #grants * size + (#grants - 1) * 5
end

function DailyRewardsMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = DailyRewardRemotes.waitForClient(ReplicatedStorage)

	local gui = make("ScreenGui", { Name = "DailyRewards", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 6 })
	UIStyle.fitToScreen(gui)

	-- THE BUTTON: left side, under the coin counter (CoinCounter: badge at 12,12, 150 x 44, its name under it).
	local tab = make("TextButton", {
		Name = "Tab", Position = UDim2.fromOffset(12, 90), Size = UDim2.fromOffset(150, 52), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, Parent = gui,
	})
	-- (the breathing "!" scales this inner face: the button itself keeps the one UIScale UIStyle.fitToScreen gives it)
	local face = make("Frame", { Name = "Face", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = tab })
	local tabScale = make("UIScale", { Parent = face })
	local tabFill = make("Frame", { Name = "Fill", BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = face })
	corner(tabFill, 12)
	UIFancy.outline(tabFill, 3)
	gradient(tabFill, PURPLE_TOP, PURPLE_BOTTOM)
	if DailyRewardConfig.Icons.Gift ~= "" then
		make("ImageLabel", {
			Name = "Gift", BackgroundTransparency = 1, Position = UDim2.fromOffset(4, 4), Size = UDim2.fromOffset(44, 44),
			Image = DailyRewardConfig.Icons.Gift, ScaleType = Enum.ScaleType.Fit, Parent = tabFill,
		})
	else
		local tabGift = giftPicture(tabFill, 40)
		tabGift.Position = UDim2.fromOffset(6, 6)
	end
	local tabWords = words(tabFill, "Label", UDim2.fromOffset(48, 0), UDim2.new(1, -52, 1, 0), 22, 2.5, nil, Enum.TextXAlignment.Left)
	tabWords.Text = "REWARDS"
	tabWords.TextWrapped = false
	tabWords.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = 22, Parent = tabWords })
	local dot = make("Frame", {
		Name = "Dot", BackgroundColor3 = DOT_RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(24, 24), Visible = false, ZIndex = 6, Parent = face,
	})
	UIFancy.corner(dot, UDim.new(0.5, 0))
	UIFancy.outline(dot, 2)
	local bang = words(dot, "Bang", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 18, 0)
	bang.Text = "!"
	bang.ZIndex = 7
	-- Hover lift on the face (UIMotion.hover would add a second UIScale to the button, fighting fitToScreen's).
	local hovered = false
	tab.MouseEnter:Connect(function()
		hovered = true
		TweenService:Create(tabScale, TweenInfo.new(0.14, Enum.EasingStyle.Back), { Scale = 1.06 }):Play()
	end)
	tab.MouseLeave:Connect(function()
		hovered = false
		TweenService:Create(tabScale, TweenInfo.new(0.14), { Scale = 1 }):Play()
	end)

	-- The coin boosts waiting, small under the four buttons ("x2 COINS · 3 MEETS").
	local tabBoost = words(gui, "BoostNote", UDim2.fromOffset(12, 334), UDim2.fromOffset(200, 18), 14, 2, C.yellow, Enum.TextXAlignment.Left)
	tabBoost.TextWrapped = false

	-- THE PANEL.
	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_W, PANEL_H))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "DAILY REWARDS", UDim2.fromOffset(-18, -30), UDim2.fromOffset(300, 52), nil, "star")
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)

	if PHONE then
		UIPhone.sides(gui, holder)
	end

	local view: DailyRewardRemotes.DailyRewardView? = nil
	local viewAt = os.clock()
	local asking = false
	local daily = make("Frame", { Name = "Daily", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = body })
	local popList: { GuiObject } = {}

	local function secondsSince(): number
		return os.clock() - viewAt
	end
	local function playedNow(): number
		local current = view
		return if current then current.playSeconds + secondsSince() else 0
	end
	local function resetInNow(): number
		local current = view
		return if current then current.resetIn - secondsSince() else 0
	end
	local function tierReady(tier: DailyRewardConfig.Tier): boolean
		local current = view
		return current ~= nil and current.playClaimed[tier.id] ~= true and playedNow() >= tier.minutes * 60
	end
	local function anyReady(): boolean
		local current = view
		if current == nil then
			return false
		end
		if current.claimable then
			return true
		end
		for _, tier in ipairs(DailyRewardConfig.Playtime) do
			if tierReady(tier) then
				return true
			end
		end
		return false
	end

	upcoming = function(): Upcoming?
		local current = view
		if current == nil then
			return nil
		end
		-- (a new day may have begun since the server's answer: then that one is waiting now)
		local today = current.claimable or resetInNow() <= 0
		local day = if current.claimable then current.day else current.day % DailyRewardConfig.Days + 1
		local spec = DailyRewardConfig.day(day)
		return if spec then { today = today, day = day, grants = spec.grants, text = string.format("DAY %d: %s", day, captionOf(spec.grants)) } else nil
	end

	-- "x2 · 3 MEETS, x1.5 · 2 MEETS" (with `lead` before it), or "" with no coin boost waiting.
	local function boostText(current: DailyRewardRemotes.DailyRewardView?, lead: string): string
		local list = current and current.coinBoosts
		if typeof(list) ~= "table" or #list == 0 then
			return ""
		end
		local parts = {}
		for _, boost in ipairs(list) do
			table.insert(parts, string.format("x%s · %d MEET%s", tostring(boost.factor), boost.meets, if boost.meets == 1 then "" else "S"))
		end
		return lead .. table.concat(parts, ", ")
	end

	-- Labels the second-by-second clock updates.
	local resetLabel: TextLabel? = nil
	local playedLabel: TextLabel? = nil
	local tierLabels: { [string]: TextLabel } = {}
	local claimText: TextLabel? = nil
	local status: TextLabel? = nil
	local redraw: () -> () = function() end

	local function ask(remote: RemoteFunction, ...: any): any
		if asking then
			return nil
		end
		asking = true
		local args = table.pack(...)
		local answer = nil
		for _ = 1, 4 do
			local ok, result = pcall(function()
				return remote:InvokeServer(table.unpack(args, 1, args.n))
			end)
			answer = if ok then result else nil
			if not (typeof(answer) == "table" and answer.outcome == "Busy") then
				break
			end
			task.wait(0.5)
		end
		asking = false
		return answer
	end

	local function setView(newView: any)
		if typeof(newView) == "table" and typeof(newView.day) == "number" then
			view = newView
			viewAt = os.clock()
		end
		dot.Visible = anyReady()
		local first = view and view.coinBoosts and view.coinBoosts[1]
		tabBoost.Text = if first then string.format("x%s COINS · %d MEET%s", tostring(first.factor), first.meets,
			if first.meets == 1 then "" else "S") else ""
		if holder.Visible then
			redraw()
		end
	end

	-- The last message (kept across redraws, which rebuild the label).
	local sayText, sayColour = "", UIFancy.White
	local function say(text: string, colour: Color3?)
		sayText, sayColour = text, colour or UIFancy.White
		local label = status
		if label then
			label.Text = text
			label.TextColor3 = colour or UIFancy.White
		end
	end

	local function claimDaily()
		local answer = ask(remotes.claimDaily)
		if typeof(answer) ~= "table" then
			return
		end
		local outcome = answer.outcome
		setView(answer.view)
		if outcome == "Claimed" then
			playCue("Claim")
			local spec = DailyRewardConfig.day(answer.day)
			local got = if typeof(answer.got) == "table" then answer.got elseif spec then spec.grants else {}
			say(string.format("DAY %d CLAIMED: %s", answer.day or 0, captionOf(got)), C.yellow)
			UIMotion.sparkle(body, UDim2.fromScale(0.5, 0.36), 10, C.yellow)
		elseif outcome == "AlreadyClaimed" then
			say("ALREADY CLAIMED TODAY. COME BACK TOMORROW!")
		elseif outcome == "Full" then
			say("YOUR INVENTORY IS FULL: MAKE ROOM FIRST.", C.red)
		else
			say("COULDN'T CLAIM. TRY AGAIN.", C.red)
		end
	end

	local function claimTier(tier: DailyRewardConfig.Tier)
		local answer = ask(remotes.claimPlay, tier.id)
		if typeof(answer) ~= "table" then
			return
		end
		setView(answer.view)
		if answer.outcome == "Claimed" then
			playCue("Claim")
			local got = if typeof(answer.got) == "table" then answer.got else tier.grants
			say(string.format("%s REWARD: %s!", tier.label, captionOf(got)), C.yellow)
			UIMotion.sparkle(body, UDim2.fromScale(0.5, 0.84), 8, C.yellow)
		elseif answer.outcome == "NotReady" then
			say("NOT YET: KEEP PLAYING!")
		elseif answer.outcome == "Full" then
			say("YOUR INVENTORY IS FULL: MAKE ROOM FIRST.", C.red)
		elseif answer.outcome ~= "AlreadyClaimed" then
			say("COULDN'T CLAIM. TRY AGAIN.", C.red)
		end
	end

	-- One calendar tile.
	local function dayTile(parent: Instance, day: number, x: number, width: number, state: string)
		local spec = DailyRewardConfig.day(day)
		if spec == nil then
			return
		end
		local tile = make("Frame", {
			Name = "Day" .. day, BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(width, TILE_H), Parent = parent,
		})
		corner(tile, 14)
		local isBig = spec.big == true
		local top, bottom = NAVY_TOP, NAVY_BOTTOM
		if state == "claimed" then
			top, bottom = DARK_TOP, DARK_BOTTOM
		elseif state == "today" then
			top, bottom = GREEN_TOP, GREEN_BOTTOM
		elseif isBig then
			top, bottom = GOLD_TOP, GOLD_BOTTOM
		end
		gradient(tile, top, bottom)
		UIFancy.outline(tile, 3, if state == "today" then UIFancy.White elseif isBig then Color3.fromRGB(255, 236, 150) else Color3.fromRGB(0, 0, 0))
		if state == "today" then
			UIFancy.glow(tile, GREEN_TOP, 26, 0.25)
			local clip = make("Frame", { Name = "RayClip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), ClipsDescendants = true, Parent = tile })
			corner(clip, 14)
			local rays = UIFancy.rays(clip, UDim2.fromScale(0.5, 0.42), 220, 12, UIFancy.White)
			rays.ZIndex = 1
			task.spawn(function()
				while rays.Parent do
					rays.Rotation += 0.6
					task.wait(1 / 30)
				end
			end)
		end
		-- A gear look stands on the left, on a light board; the words and whatever comes with it are beside it (`left`).
		local look = lookOf(day)
		local left = if look then 118 else 0
		if look then
			local board = make("Frame", {
				Name = "Look", BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8),
				Size = UDim2.new(0, left - 10, 1, -16), ZIndex = 2, Parent = tile,
			})
			corner(board, 10)
			gradient(board, Color3.fromRGB(255, 252, 238), Color3.fromRGB(255, 224, 150))
			UIFancy.outline(board, 2, Color3.fromRGB(110, 62, 4))
			-- (the picture is square with clear sides, so it is drawn as tall as the board and its sides hang over)
			make("ImageLabel", {
				Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(TILE_H - 20, TILE_H - 20), Image = grantLook(look), ScaleType = Enum.ScaleType.Fit, ZIndex = 3,
				Parent = board,
			})
		end
		local others = {}
		for _, grant in ipairs(spec.grants) do
			if grant ~= look then
				table.insert(others, grant)
			end
		end
		local head = words(tile, "Head", UDim2.fromOffset(left + 4, 6), UDim2.new(1, -left - 8, 0, 28), 24, 2.5)
		head.Text = if state == "today" then "TODAY" else "DAY " .. day
		head.ZIndex = 4
		local area = make("Frame", { Name = "Area", BackgroundTransparency = 1, Position = UDim2.fromOffset(left, 38),
			Size = UDim2.new(1, -left, 0, if look then 64 else 92), Parent = tile })
		grantRow(area, others, if look then 60 else 84, math.min(60, (width - 18) // 2), 3)
		-- (under one big picture the words start lower than under two smaller ones; they shrink before they are cut off)
		local under = if look then 104 elseif #others > 1 then 116 else 128
		local caption = words(tile, "Caption", UDim2.fromOffset(left + 5, under), UDim2.new(1, -left - 10, 0, TILE_H - 40 - under),
			small(14), 1.5)
		caption.Text = captionOf(spec.grants)
		caption.ZIndex = 4
		caption.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = small(if look then 17 else 14), Parent = caption })
		local foot = make("Frame", {
			Name = "Foot", BackgroundColor3 = Color3.fromRGB(10, 12, 20), BackgroundTransparency = 0.35, BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, left // 2, 1, -8), Size = UDim2.new(1, -left - 16, 0, 28), ZIndex = 4, Parent = tile,
		})
		corner(foot, 14)
		local footWords = words(foot, "Words", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), small(16), 2)
		footWords.ZIndex = 5
		if state == "claimed" then
			footWords.Text = "CLAIMED"
			footWords.TextColor3 = Color3.fromRGB(200, 204, 214)
			tickBadge(tile, UDim2.fromScale(0.5, 0.4), 56, 8)
			for _, child in ipairs(tile:GetDescendants()) do
				if child:IsA("ImageLabel") then
					child.ImageTransparency = 0.45
				end
			end
		elseif state == "today" then
			footWords.Text = if view and view.claimable then "CLAIM!" else "CLAIMED"
		else
			footWords.Text = if isBig then "BIG DAY" else "LOCKED"
			footWords.TextColor3 = if isBig then C.yellow else Color3.fromRGB(200, 204, 214)
		end
		table.insert(popList, tile)
	end

	-- One playtime tile.
	local function playTile(parent: Instance, tier: DailyRewardConfig.Tier, x: number)
		local current = view
		local claimed = current ~= nil and current.playClaimed[tier.id] == true
		local ready = tierReady(tier)
		local tile = make("Frame", {
			Name = tier.id, BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(PLAY_W, PLAY_H), Parent = parent,
		})
		corner(tile, 12)
		if claimed then
			gradient(tile, DARK_TOP, DARK_BOTTOM)
		elseif ready then
			gradient(tile, GREEN_TOP, GREEN_BOTTOM)
			UIFancy.glow(tile, GREEN_TOP, 20, 0.3)
		else
			gradient(tile, NAVY_TOP, NAVY_BOTTOM)
		end
		UIFancy.outline(tile, 3, if ready then UIFancy.White else Color3.fromRGB(0, 0, 0))
		local head = words(tile, "Head", UDim2.fromOffset(4, 4), UDim2.new(1, -8, 0, 24), 20, 2)
		head.Text = tier.label
		head.ZIndex = 4
		local area = make("Frame", { Name = "Area", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 28), Size = UDim2.new(1, 0, 0, 66), Parent = tile })
		grantRow(area, tier.grants, 62, 56, 3)
		local caption = words(tile, "Caption", UDim2.fromOffset(4, 95), UDim2.new(1, -8, 0, PLAY_H - 136 - (if PHONE then 12 else 0)), small(if PHONE then 13 else 12), 1.5)
		caption.Text = captionOf(tier.grants)
		if not PHONE then -- (in a small window the bigger words lost their last one, "LUCK OR ...": they shrink until all of it fits)
			caption.TextScaled = true
			make("UITextSizeConstraint", { MaxTextSize = small(12), Parent = caption })
		end
		caption.ZIndex = 4
		if claimed then
			tickBadge(tile, UDim2.fromScale(0.5, 0.44), 42, 8)
		end
		if ready then
			UIFancy.button(tile, "Claim", "CLAIM", UDim2.new(0, 10, 1, if PHONE then -54 else -40),
				UDim2.new(1, -20, 0, if PHONE then 46 else 32), C.yellow, Color3.fromRGB(230, 140, 20), if PHONE then 24 else 18, function()
					task.spawn(claimTier, tier)
				end)
		else
			local foot = make("Frame", {
				Name = "Foot", BackgroundColor3 = Color3.fromRGB(10, 12, 20), BackgroundTransparency = 0.35, BorderSizePixel = 0,
				Position = UDim2.new(0, 10, 1, -38), Size = UDim2.new(1, -20, 0, 28), ZIndex = 4, Parent = tile,
			})
			corner(foot, 14)
			local footWords = words(foot, "Words", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), small(16), 2)
			footWords.ZIndex = 5
			footWords.TextColor3 = Color3.fromRGB(200, 204, 214)
			if claimed then
				footWords.Text = "CLAIMED"
			else
				tierLabels[tier.id] = footWords
				footWords.Text = clockText(tier.minutes * 60 - playedNow()) .. " LEFT"
			end
		end
		table.insert(popList, tile)
	end

	--[[
		THE PHONE: one page at a time, its tiles PHONE_SCALE times as big. Along the bottom: the two pages' tabs, the last
		message, and the claim button.
	]]
	local phonePage = "Daily"
	local function drawPhone(current: DailyRewardRemotes.DailyRewardView)
		local days = DailyRewardConfig.Days
		local onDaily = phonePage == "Daily"
		local grey = Color3.fromRGB(200, 206, 230)
		local head = words(daily, "Head", UDim2.fromOffset(30, 16), UDim2.fromOffset(800, 46), 40, 3, nil, Enum.TextXAlignment.Left)
		head.Text = if onDaily then "DAILY LOGIN REWARDS" else "PLAYTIME REWARDS"
		local clock = words(daily, "Clock", UDim2.new(1, -580, 0, 18), UDim2.fromOffset(500, 42), 34, 2.5, nil, Enum.TextXAlignment.Right)
		local note = words(daily, "Note", UDim2.fromOffset(30, 62), UDim2.fromOffset(1500, 34), 26, 1.5, grey, Enum.TextXAlignment.Left)
		local function row(name: string, width: number, height: number, y: number): Frame
			return (UIPhone.box(daily, name, (PANEL_W - width * PHONE_SCALE) // 2, y, Vector2.new(width, height), PHONE_SCALE))
		end
		if onDaily then
			resetLabel, playedLabel = clock, nil
			clock.Text = "NEW DAY IN " .. clockText(resetInNow())
			note.Text = string.format("DAY %d OF %d  ·  MISS A DAY AND YOU START AGAIN AT DAY 1", current.day, days)
			local first = math.clamp((current.day - 1) // 7 * 7 + 1, 1, math.max(1, days - 6))
			local count = math.min(7, days)
			local places = weekPlaces(first, count)
			local week = row("Week", places[count].x + places[count].width, TILE_H, 106)
			for i = 0, count - 1 do
				local day = first + i
				dayTile(week, day, places[i + 1].x, places[i + 1].width, if day < current.day then "claimed" elseif day == current.day then
					(if current.claimable then "today" else "claimed") else "locked")
			end
			if current.claimable then
				local _, _, label = UIFancy.button(daily, "ClaimDay", "CLAIM DAY " .. current.day, UDim2.fromOffset(1010, 462),
					UDim2.fromOffset(520, 82), C.yellow, Color3.fromRGB(230, 140, 20), 40, function()
						task.spawn(claimDaily)
					end)
				claimText = label
			else
				local tomorrow = words(daily, "Tomorrow", UDim2.fromOffset(1010, 462), UDim2.fromOffset(520, 82), 32, 2.5, grey)
				tomorrow.Text = "COME BACK TOMORROW"
				claimText = nil
			end
		else
			resetLabel, playedLabel = nil, clock
			clock.Text = "PLAYED TODAY: " .. clockText(playedNow())
			local boosts = boostText(current, "COIN BOOSTS WAITING: ")
			note.Text = if boosts ~= "" then boosts else "YOUR TIME IN THE GAME TODAY OPENS THESE"
			note.TextColor3 = if boosts ~= "" then C.yellow else grey
			local tiers = DailyRewardConfig.Playtime
			local play = row("Playtime", #tiers * PLAY_W + (#tiers - 1) * PLAY_GAP, PLAY_H, 124)
			for index, tier in ipairs(tiers) do
				playTile(play, tier, (index - 1) * (PLAY_W + PLAY_GAP))
			end
		end
		local buttons, mark = UIPhone.tabs(daily, 30, 468, Vector2.new(210, 70), { { id = "Daily", text = "DAILY" },
			{ id = "Playtime", text = "PLAYTIME" } }, function(id: string)
				if id ~= phonePage then
					phonePage = id
					redraw()
					UIMotion.stagger(popList, 0.03)
				end
			end)
		mark(phonePage)
		-- (a red dot on the page not shown, when something waits there)
		local waits = if onDaily then false else current.claimable
		if onDaily then
			for _, tier in ipairs(DailyRewardConfig.Playtime) do
				waits = waits or tierReady(tier)
			end
		end
		if waits then
			local badge = make("Frame", { Name = "Dot", BackgroundColor3 = DOT_RED, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(1, -4, 0, 4), Size = UDim2.fromOffset(26, 26), ZIndex = 5,
				Parent = buttons[if onDaily then "Playtime" else "Daily"] })
			UIFancy.corner(badge, UDim.new(0.5, 0))
			UIFancy.outline(badge, 2)
		end
		local said = words(daily, "Status", UDim2.fromOffset(480, 462), UDim2.fromOffset(if onDaily then 510 else 1050, 82), 26, 2)
		said.Text, said.TextColor3 = sayText, sayColour
		status = said
	end

	redraw = function()
		for _, child in ipairs(daily:GetChildren()) do
			child:Destroy()
		end
		table.clear(tierLabels)
		table.clear(popList)
		local current = view
		if current == nil then
			local wait = words(daily, "Loading", UDim2.fromScale(0, 0.4), UDim2.new(1, 0, 0, 40), 28, 2.5)
			wait.Text = "LOADING..."
			return
		end
		if PHONE then
			drawPhone(current)
			return
		end
		local days = DailyRewardConfig.Days

		-- Header.
		local head = words(daily, "DailyHead", UDim2.fromOffset(28, 22), UDim2.fromOffset(520, 36), 32, 3, nil, Enum.TextXAlignment.Left)
		head.Text = "DAILY LOGIN REWARDS"
		local season = words(daily, "Season", UDim2.fromOffset(28, 58), UDim2.fromOffset(760, 24), small(16), 1.5, Color3.fromRGB(200, 206, 230), Enum.TextXAlignment.Left)
		season.Text = string.format("%s  ·  DAY %d OF %d  ·  MISS A DAY AND YOU START AGAIN AT DAY 1", DailyRewardConfig.Season,
			current.day, days)
		resetLabel = words(daily, "Reset", UDim2.new(1, -330, 0, 24), UDim2.fromOffset(300, 32), 24, 2.5, nil, Enum.TextXAlignment.Right)

		-- The week row: seven days around today.
		local first = math.clamp((current.day - 1) // 7 * 7 + 1, 1, math.max(1, days - 6))
		local count = math.min(7, days)
		local places = weekPlaces(first, count)
		local rowW = places[count].x + places[count].width
		local row = make("Frame", { Name = "Week", BackgroundTransparency = 1, Position = UDim2.fromOffset((PANEL_W - rowW) // 2, 92), Size = UDim2.fromOffset(rowW, TILE_H), Parent = daily })
		for i = 0, count - 1 do
			local day = first + i
			local state = if day < current.day then "claimed" elseif day == current.day then
				(if current.claimable then "today" else "claimed") else "locked"
			dayTile(row, day, places[i + 1].x, places[i + 1].width, state)
		end

		-- The month strip.
		local stripW = days * PIP_W + (days - 1) * PIP_GAP
		local strip = make("Frame", { Name = "Month", BackgroundTransparency = 1, Position = UDim2.fromOffset((PANEL_W - stripW) // 2, 318), Size = UDim2.fromOffset(stripW, PIP_H), Parent = daily })
		for day = 1, days do
			local spec = DailyRewardConfig.day(day)
			local done = day < current.day or (day == current.day and not current.claimable)
			local pip = make("Frame", {
				Name = "Pip" .. day, BorderSizePixel = 0, Position = UDim2.fromOffset((day - 1) * (PIP_W + PIP_GAP), 0),
				Size = UDim2.fromOffset(PIP_W, PIP_H),
				BackgroundColor3 = if done then TICK_GREEN elseif day == current.day then UIFancy.White
					elseif spec and spec.big then GOLD_BOTTOM else Color3.fromRGB(40, 46, 76),
				Parent = strip,
			})
			corner(pip, 6)
			if spec and spec.big then
				UIFancy.outline(pip, 2, GOLD_TOP)
			end
		end

		-- The claim button.
		if current.claimable then
			local _, _, label = UIFancy.button(daily, "ClaimDay", "CLAIM DAY " .. current.day, UDim2.new(0.5, -190, 0, 346),
				UDim2.fromOffset(380, 60), C.yellow, Color3.fromRGB(230, 140, 20), 30, function()
					task.spawn(claimDaily)
				end)
			claimText = label
		else
			local _, gradientFill, label = UIFancy.button(daily, "ClaimDay", "COME BACK TOMORROW", UDim2.new(0.5, -190, 0, 346),
				UDim2.fromOffset(380, 60), GREY_TOP, GREY_BOTTOM, 26, function()
					say("YOU'VE CLAIMED TODAY. A NEW DAY STARTS IN " .. clockText(resetInNow()) .. ".")
				end)
			gradientFill.Color = ColorSequence.new(GREY_TOP, GREY_BOTTOM)
			claimText = label
		end

		-- Playtime.
		local divider = make("Frame", { Name = "Divider", BackgroundColor3 = UIFancy.White, BackgroundTransparency = 0.8, BorderSizePixel = 0,
			Position = UDim2.fromOffset(28, 424), Size = UDim2.new(1, -56, 0, 2), Parent = daily })
		divider.ZIndex = 2
		local playHead = words(daily, "PlayHead", UDim2.fromOffset(28, 436), UDim2.fromOffset(520, 36), 30, 3, nil, Enum.TextXAlignment.Left)
		playHead.Text = "PLAYTIME REWARDS"
		playedLabel = words(daily, "Played", UDim2.new(1, -330, 0, 438), UDim2.fromOffset(300, 32), 22, 2.5, nil, Enum.TextXAlignment.Right)
		local boostWords = words(daily, "Boosts", UDim2.fromOffset(330, 442), UDim2.fromOffset(400, 24), 16, 2, C.yellow)
		boostWords.Text = boostText(current, "COIN BOOSTS WAITING: ")
		local tiers = DailyRewardConfig.Playtime
		local playW = #tiers * PLAY_W + (#tiers - 1) * PLAY_GAP
		local playRow = make("Frame", { Name = "Playtime", BackgroundTransparency = 1, Position = UDim2.fromOffset((PANEL_W - playW) // 2, 478), Size = UDim2.fromOffset(playW, PLAY_H), Parent = daily })
		for index, tier in ipairs(tiers) do
			playTile(playRow, tier, (index - 1) * (PLAY_W + PLAY_GAP))
		end

		-- (between the claim button and the playtime line, clear of the board's bottom plate)
		status = words(daily, "Status", UDim2.fromOffset(28, 404), UDim2.new(1, -56, 0, 20), small(16), 2)
		status.Text = sayText
		status.TextColor3 = sayColour
	end

	UIScreen.adopt(gui, holder, { title = "DAILY REWARDS", accent = TICK_GREEN, icon = BattlePassConfig.Icons.Coins,
		personality = "board", sound = "Clap", picture = false, onOpen = function()
			UIMotion.stagger(popList, 0.03)
		end })

	-- The clock: the countdown, today's playtime, the tiers' time left, and the button's "!".
	local lastReadyTiers = 0
	task.spawn(function()
		while true do
			task.wait(1)
			local current = view
			if current then
				if resetInNow() <= 0 then
					-- A new UTC day: ask for the fresh view.
					local answer = ask(remotes.get)
					if answer then
						setView(answer)
					end
				end
				local readyCount = 0
				for _, tier in ipairs(DailyRewardConfig.Playtime) do
					if tierReady(tier) then
						readyCount += 1
					end
				end
				dot.Visible = anyReady()
				if holder.Visible then
					if resetLabel then
						resetLabel.Text = "NEW DAY IN " .. clockText(resetInNow())
					end
					if playedLabel then
						playedLabel.Text = "PLAYED TODAY: " .. clockText(playedNow())
					end
					for id, label in pairs(tierLabels) do
						local tier = DailyRewardConfig.tier(id)
						if tier then
							label.Text = clockText(tier.minutes * 60 - playedNow()) .. " LEFT"
						end
					end
					if readyCount ~= lastReadyTiers then
						redraw()
					end
				end
				lastReadyTiers = readyCount
			end
		end
	end)
	-- The "!" breathes while something is ready.
	task.spawn(function()
		while true do
			if dot.Visible and not hovered then
				TweenService:Create(tabScale, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Scale = 1.06 }):Play()
				task.wait(0.4)
				TweenService:Create(tabScale, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Scale = 1 }):Play()
				task.wait(1.6)
			else
				task.wait(1)
			end
		end
	end)

	remotes.changed.OnClientEvent:Connect(setView)

	-- `stillFree`: it opens by itself, so the screen must still be free once the server has answered (another window came up in
	-- that moment, and the two stood on top of each other: Studio 2027-01-01). False when it was not.
	local function open(stillFree: (() -> boolean)?): boolean
		local answer = ask(remotes.get)
		if answer then
			setView(answer)
		end
		if stillFree and not stillFree() then
			return false
		end
		redraw()
		say("")
		holder.Visible = true
		if resetLabel then
			resetLabel.Text = "NEW DAY IN " .. clockText(resetInNow())
		end
		if playedLabel then
			playedLabel.Text = "PLAYED TODAY: " .. clockText(playedNow())
		end
		return true
	end
	-- A meet starting closes it (Studio 2026-12-20: left open when the meet began, it was hidden on each lift and came
	-- back over the final standings and scorecard at the end: screens never overlap).
	player:GetAttributeChangedSignal("LocalMeetHall"):Connect(function()
		if player:GetAttribute("LocalMeetHall") ~= nil then
			holder.Visible = false
		end
	end)
	tab.Activated:Connect(function()
		if holder.Visible then
			holder.Visible = false
		else
			task.spawn(open)
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	-- The first view, for the "!"; and (user OK 2026-12-19) the screen opens by itself once, a little after joining,
	-- when something is ready to claim, unless the player is lifting, on a meet turn or already in another full menu.
	task.spawn(function()
		task.wait(2)
		local answer = ask(remotes.get)
		if answer then
			setView(answer)
		end
		-- (counted from when the loading screen is gone: the player sees the gym first)
		while player:GetAttribute("LoadingScreen") == true do
			task.wait(0.5)
		end
		task.wait(math.max(0, DailyRewardConfig.AutoOpenSeconds - 2))
		-- (not on a new player's first day: one thing at a time, UI/Tutorial; the button's "!" stays. Studio 2026-12-26: it
		-- opened in the Local room on their way to their first meet)
		if TutorialConfig.indexOf(player:GetAttribute(TutorialConfig.StepAttribute)) then
			return
		end
		local function free(): boolean
			return not MenuKeys.menuOpen() and not MenuKeys.screenBusy() and MenuKeys.allowed(false) and gui.Enabled
				and player:GetAttribute("LocalMeetHall") == nil
		end
		-- (busy: it waits for them, a minute at most; the button's "!" says it either way. Studio 2026-12-21: it opened over
		-- the treadmill game)
		local giveUpAt = os.clock() + AUTO_OPEN_WAIT
		while os.clock() < giveUpAt and anyReady() and not holder.Visible do
			if free() and open(free) then
				break
			end
			task.wait(1)
		end
	end)
end

return DailyRewardsMenu
