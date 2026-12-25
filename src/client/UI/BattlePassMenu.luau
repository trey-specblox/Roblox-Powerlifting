--!strict
--[[
	BattlePassMenu
	Client / UI

	THE BATTLE PASS SCREEN (GAME_DESIGN §35.3). A PASS tab on the right edge (key P); hidden while the player is in a
	meet venue (Studio 2026-11-28, user screenshots: on the right edge it covered the meet's SCORECARD and the attempt
	card's quick picks).

	REMADE 2026-11-28 from the user's reference (a Fortnite-style pass in another Roblox game; user: "pay attention to how
	smooth it is and you can clearly see what everything is unlike the current one where the quality is just low with
	the photos making it seem unclear"), and their UI reference clip (the Ken game: big clear pictures, full-screen
	menus with the HUD out of the way, staggered pop-in, hover lifts, glass shine sweeps). The earlier "powerlifting
	touches" version (attempt cards, a code-drawn barbell, a brown prong belt) was rejected: the belt was "a normal
	clothing belt" (memory powerlifting-lever-belt) and the small pictures were unclear.

		FULL SCREEN   a dark backdrop and a blur over the game, so nothing else on screen competes with it
		PREVIEW       the picked reward, big: its picture, name, row and level, what it is for; on the right the season
		              and the premium offer
		LEVEL ROW     a level box (the big number), a white speech bubble saying how pass XP is earned, the XP bar with
		              the next level in it, and page arrows
		TRACK         a FREE row (white badge tile: a 25 kg plate) and a PREMIUM row (yellow badge tile: the lever belt),
		              7 levels a page; each reward a big clean picture standing out of a dark tile with a white or
		              yellow foot, its name in bold outlined type; a padlock on premium ones until premium is owned, a
		              tick once claimed
		NUMBERS       the level numbers under the tiles, each with its own small progress bar
		BUNDLES       the premium offers as big cards (scroll down)

	Pictures: BattlePassConfig.Icons (renders of the game's own models; preview paths that show in Studio only until
	uploaded). Motion: tiles pop in one after another (Back easing), slide when the page turns, lift and outline under the
	mouse, the picked reward pops in the preview, a glass shine crosses the premium badge and the bundle cards, the
	backdrop and blur fade in. Sounds: the chalk clap on opening, the bar-rack clank on the premium buttons
	(MeetSoundConfig).

	PREVIEW: no pass progress exists yet (no XP, nothing to claim, premium not on sale); BattlePassConfig's season and
	rewards are placeholders. In Studio only, the player attributes PassPreviewLevel, PassPreviewXp, PassPreviewPremium
	and PassPreviewClaimed (a level) show other states. Display only.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes
local make = UIFancy.make

local BattlePassMenu = {}

-- Layout (design pixels; the whole screen is scaled to fit).
-- THE PHONE (user 2026-12-23) draws it lower, so bigger: five levels a page with the level row on top, and the picked
-- reward with the season and the offer in a column on the right.
local PHONE = UIStyle.isTouchOnly()
local DESIGN_W, DESIGN_H = 1500, if PHONE then 640 else 860
local PER_PAGE = if PHONE then 5 else 7
local TILE_W, TILE_H, TILE_GAP = 172, 176, 12
local LABEL_W = 150
local ROW_X = LABEL_W + 16
local LEFT = if PHONE then 10 else (DESIGN_W - (ROW_X + PER_PAGE * TILE_W + (PER_PAGE - 1) * TILE_GAP)) // 2
local PREVIEW_Y, LEVEL_Y, FREE_Y, PREMIUM_Y, NUMBERS_Y, BUNDLE_Y = 0, 262, 394, 588, 782, 872
if PHONE then
	LEVEL_Y, FREE_Y, PREMIUM_Y, NUMBERS_Y, BUNDLE_Y = 0, 118, 308, 490, 660
end
local SIDE_W = 376 -- the phone's right column
local PREVIEW_X = if PHONE then DESIGN_W - 2 * LEFT - SIDE_W else 0
local CANVAS_H = BUNDLE_Y + 300
local TRACK_W = PER_PAGE * TILE_W + (PER_PAGE - 1) * TILE_GAP
local BUNDLES_W = if PHONE then DESIGN_W - 2 * LEFT else ROW_X + TRACK_W
local XP_W = if PHONE then TRACK_W - 236 else 700

local TAB_OFFSET_Y = -120
local OPEN_KEY = Enum.KeyCode.P

-- Type: the game's family (Montserrat); numbers and names upright and heavy, headings heavy italic.
local HEAVY = UIStyle.font(Enum.FontWeight.Heavy, false)
local BOLD = UIStyle.font(Enum.FontWeight.Bold, false)
local MEDIUM = UIStyle.font(Enum.FontWeight.Medium, false)
local HEADING = UIStyle.heading()

local YELLOW = C.yellow
local YELLOW_DEEP = Color3.fromRGB(232, 150, 20)
-- (a darker gold behind the all-gold belt, so the belt stands out: user 2026-11-29)
local PREMIUM_DARK = Color3.fromRGB(204, 142, 18)
local WHITE = Color3.fromRGB(250, 250, 250)
local TILE_DARK = Color3.fromRGB(18, 20, 30)
local INK = Color3.fromRGB(12, 12, 16)
local GREY = Color3.fromRGB(120, 124, 138)
local GREEN = Color3.fromRGB(70, 214, 96)
local RED = Color3.fromRGB(214, 40, 50)

local started = false

local function corner(target: GuiObject, radius: number)
	UIFancy.corner(target, UDim.new(0, radius))
end

local function label(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, colour: Color3,
	font: Font, stroke: number?): TextLabel
	local text = make("TextLabel", { Name = name, BackgroundTransparency = 1, Position = position, Size = size,
		FontFace = font, TextSize = textSize, TextColor3 = colour, Text = "", TextWrapped = true, Parent = parent })
	if stroke and stroke > 0 then
		UIFancy.outline(text, stroke, INK)
	end
	return text
end

-- Shrinks long words to fit their box, never above `max` design pixels (the limit scales with the screen's UIScale:
-- checked in Studio 2026-11-28).
local function fit(text: TextLabel, max: number)
	text.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = max, Parent = text })
end

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?,
	direction: Enum.EasingDirection?, delay: number?): Tween
	local made = TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quart,
		direction or Enum.EasingDirection.Out, 0, false, delay or 0), goal)
	made:Play()
	return made
end

-- A glass shine that sweeps across `target` (which clips) every `every` seconds while `alive()` (the Ken phone's sweep).
local function shine(target: GuiObject, every: number, alive: () -> boolean)
	target.ClipsDescendants = true
	local bar = make("Frame", { Name = "Shine", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.new(0.35, 0, 2.5, 0), Position = UDim2.fromScale(-0.4, 0.5),
		Rotation = 18, ZIndex = 20, Parent = target })
	make("UIGradient", { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Parent = bar })
	task.spawn(function()
		while target.Parent do
			task.wait(every)
			if alive() then
				bar.Position = UDim2.fromScale(-0.4, 0.5)
				tween(bar, 0.9, { Position = UDim2.fromScale(1.4, 0.5) }, Enum.EasingStyle.Quad, Enum.EasingDirection.InOut)
			end
		end
	end)
end

-- A drawn padlock badge (top-right of a tile).
local function padlock(parent: Instance, position: UDim2)
	local badge = make("Frame", { Name = "Lock", AnchorPoint = Vector2.new(1, 0), Position = position,
		Size = UDim2.fromOffset(34, 34), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 6, Parent = parent })
	UIFancy.corner(badge, UDim.new(0.5, 0))
	UIFancy.outline(badge, 2, YELLOW)
	local shackle = make("Frame", { Name = "Shackle", BackgroundTransparency = 1, Position = UDim2.fromOffset(11, 6),
		Size = UDim2.fromOffset(12, 14), ZIndex = 6, Parent = badge })
	UIFancy.corner(shackle, UDim.new(0.5, 0))
	UIFancy.outline(shackle, 3, YELLOW)
	local body = make("Frame", { Name = "Body", BackgroundColor3 = YELLOW, BorderSizePixel = 0,
		Position = UDim2.fromOffset(8, 15), Size = UDim2.fromOffset(18, 13), ZIndex = 7, Parent = badge })
	corner(body, 3)
end

-- A drawn tick badge (claimed).
local function tickBadge(parent: Instance, position: UDim2)
	local badge = make("Frame", { Name = "Tick", AnchorPoint = Vector2.new(1, 0), Position = position,
		Size = UDim2.fromOffset(38, 38), BackgroundColor3 = GREEN, BorderSizePixel = 0, ZIndex = 6, Parent = parent })
	UIFancy.corner(badge, UDim.new(0.5, 0))
	UIFancy.outline(badge, 2, INK)
	make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(14, 22), Size = UDim2.fromOffset(6, 13), Rotation = -45, ZIndex = 7, Parent = badge })
	make("Frame", { BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(22, 18), Size = UDim2.fromOffset(6, 22), Rotation = 40, ZIndex = 7, Parent = badge })
end

-- A title's picture: a broadcast-style name card (dark bar, gold edge, the name).
local function nameCard(parent: Instance, name: string, width: number, height: number): Frame
	local card = make("Frame", { Name = "NameCard", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45),
		Size = UDim2.fromOffset(width, height), BackgroundColor3 = INK, BorderSizePixel = 0, Rotation = -4, Parent = parent })
	corner(card, 6)
	UIFancy.outline(card, 3, YELLOW)
	make("Frame", { Name = "Edge", Size = UDim2.new(0, math.floor(height * 0.18), 1, 0), BackgroundColor3 = YELLOW,
		BorderSizePixel = 0, Parent = card })
	local words = label(card, "Name", UDim2.new(0, height * 0.28, 0, 4), UDim2.new(1, -height * 0.36, 1, -8),
		height * 0.4, YELLOW, HEADING)
	words.Text = name
	words.TextXAlignment = Enum.TextXAlignment.Left
	fit(words, math.floor(height * 0.42))
	return card
end

-- The short words on a tile ("250 COINS", "GEAR CRATE", "XMAS CRATE x3", "COOK SKIP", the title's name).
local function tileWords(reward: BattlePassConfig.Reward): string
	if reward.kind == "Title" then
		return "TITLE"
	elseif reward.kind == "Crate" and reward.crate == "Christmas" then
		return if (reward.count or 1) > 1 then string.format("XMAS CRATE x%d", reward.count or 1) else "XMAS CRATE"
	end
	return BattlePassConfig.describe(reward)
end

function BattlePassMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	local gui = make("ScreenGui", { Name = "Pass", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 30 })

	local function sound(cueName: string, volume: number): Sound?
		local cue = MeetSoundConfig.Cues[cueName]
		return if cue then make("Sound", { Name = cueName, SoundId = cue.id, Volume = volume, Parent = gui }) else nil
	end
	local clapSound = sound("ChalkClap", 0.5)
	local clankSound = sound("BarRack", 0.4)
	local function play(s: Sound?)
		if s then
			SoundService:PlayLocalSound(s)
		end
	end

	-- ---------------------------------------------------------------- the tab (the game's tab look)
	local tab = make("TextButton", { Name = "Tab", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, TAB_OFFSET_Y),
		Size = UDim2.fromOffset(150, 44), BackgroundColor3 = C.ink, BorderSizePixel = 0, AutoButtonColor = true, Text = "",
		Parent = gui })
	UIStyle.stroke(tab, C.yellow, 2)
	local tabScale = make("UIScale", { Parent = tab })
	local tabText = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -54, 1, 0), SIZES.body, C.white, UIStyle.heading())
	tabText.Text = "PASS"
	make("ImageLabel", { Name = "Belt", BackgroundTransparency = 1, Image = BattlePassConfig.Icons.PremiumBadge,
		AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(46, 46),
		ScaleType = Enum.ScaleType.Fit, Parent = tab })
	local keyHint = UIStyle.text(tab, "Key", UDim2.new(0, 10, 1, 2), UDim2.fromOffset(100, 16), SIZES.small, C.muted)
	keyHint.Text = "[" .. OPEN_KEY.Name .. "]"
	keyHint.Visible = not UIStyle.isTouchOnly()

	-- ---------------------------------------------------------------- the full screen
	local screen = make("Frame", { Name = "Screen", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
		Parent = gui })
	local backdrop = make("TextButton", { Name = "Backdrop", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(8, 10, 22), BackgroundTransparency = 1, BorderSizePixel = 0, Parent = screen })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(40, 44, 80), Color3.fromRGB(10, 10, 18)),
		Parent = backdrop })
	UIStyle.toTheGlass(backdrop)
	local content = make("Frame", { Name = "Content", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(DESIGN_W, DESIGN_H), Parent = screen })
	local contentScale = make("UIScale", { Parent = content })
	local scroller = make("ScrollingFrame", { Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), CanvasSize = UDim2.fromOffset(0, CANVAS_H), ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 6, ScrollBarImageColor3 = YELLOW, ElasticBehavior = Enum.ElasticBehavior.Never, Parent = content })
	local page = make("Frame", { Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(LEFT, 0),
		Size = UDim2.fromOffset(DESIGN_W - 2 * LEFT, CANVAS_H), Parent = scroller })

	local function fitScreen()
		local camera = workspace.CurrentCamera
		if camera == nil then
			return
		end
		local view = camera.ViewportSize
		contentScale.Scale = math.clamp(math.min(view.X / (DESIGN_W + 40), view.Y / (DESIGN_H + 90)), 0.3, 1.25)
		tabScale.Scale = UIStyle.screenScale()
		-- BACK hangs a little under the page: on a short screen the page goes up by just what is missing for it, and never past
		-- the top (measured from where this ScreenGui really is; Studio 2026-12-25: the top row was cut on a phone).
		local top = gui.AbsolutePosition.Y + game:GetService("GuiService"):GetGuiInset().Y
		local middle, half = top + gui.AbsoluteSize.Y / 2, DESIGN_H / 2 * contentScale.Scale
		local missing = middle + half + 45 * contentScale.Scale + 6 - view.Y
		content.Position = UDim2.new(0.5, 0, 0.5, -math.clamp(missing, 0, math.max(0, middle - half)))
	end

	-- ---------------------------------------------------------------- state (placeholders; Studio preview attributes)
	local level, xp, premiumOwned, claimedTo = 0, 0, false, 0
	local function readState()
		level, xp, premiumOwned, claimedTo = 0, 0, false, 0
		if RunService:IsStudio() then
			level = math.clamp(tonumber(player:GetAttribute("PassPreviewLevel")) or 0, 0, BattlePassConfig.Tiers)
			xp = math.max(0, tonumber(player:GetAttribute("PassPreviewXp")) or 0)
			premiumOwned = player:GetAttribute("PassPreviewPremium") == true
			claimedTo = math.clamp(tonumber(player:GetAttribute("PassPreviewClaimed")) or 0, 0, level)
		end
	end

	-- ---------------------------------------------------------------- PREVIEW (the picked reward, big)
	local preview = make("Frame", { Name = "Preview", BackgroundTransparency = 1, Position = UDim2.fromOffset(PREVIEW_X, PREVIEW_Y),
		Size = UDim2.fromOffset(820, 250), Parent = page })
	local previewArt = make("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 250), Parent = preview })
	local previewArtScale = make("UIScale", { Parent = previewArt })
	local previewImage = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit, Parent = previewArt })
	local previewName = label(preview, "Name", UDim2.fromOffset(270, 62), UDim2.fromOffset(540, 60), 48, WHITE, HEADING, 3)
	previewName.TextXAlignment = Enum.TextXAlignment.Left
	fit(previewName, 50)
	local previewRow = label(preview, "Row", UDim2.fromOffset(272, 126), UDim2.fromOffset(540, 30), 24, YELLOW, HEAVY)
	previewRow.TextXAlignment = Enum.TextXAlignment.Left
	local previewBlurb = label(preview, "Blurb", UDim2.fromOffset(272, 160), UDim2.fromOffset(540, 30), 22, Color3.fromRGB(200, 204, 220), MEDIUM)
	previewBlurb.TextXAlignment = Enum.TextXAlignment.Left

	if PHONE then
		previewArt.Position, previewArt.Size = UDim2.fromOffset((SIDE_W - 200) // 2, 0), UDim2.fromOffset(200, 200)
		for index, text in ipairs({ previewName, previewRow, previewBlurb }) do
			text.Position = UDim2.fromOffset(0, ({ 204, 254, 286 })[index])
			text.Size = UDim2.fromOffset(SIDE_W, ({ 48, 30, 62 })[index])
			text.TextXAlignment = Enum.TextXAlignment.Center
		end
		previewBlurb.TextYAlignment = Enum.TextYAlignment.Top
	end

	-- The season and the premium offer, top right (the phone: under the picked reward).
	local trackRight = if PHONE then PREVIEW_X + SIDE_W else ROW_X + TRACK_W
	local seasonY = if PHONE then 366 else PREVIEW_Y + 6
	local offerRoom = if PHONE then 0 else -224
	local season = make("Frame", { Name = "Season", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(trackRight, seasonY), Size = UDim2.fromOffset(if PHONE then SIDE_W else 500, 240), Parent = page })
	local seasonTag = make("Frame", { Name = "Tag", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.fromOffset(130, 34), BackgroundColor3 = YELLOW, BorderSizePixel = 0, Rotation = -3, Parent = season })
	local seasonTagText = label(seasonTag, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 22, INK, HEADING)
	seasonTagText.Text = string.format("SEASON %d", BattlePassConfig.Season.number)
	local seasonName = label(season, "Name", UDim2.fromOffset(0, 38), UDim2.new(1, 0, 0, 56), 52, WHITE, HEADING, 3)
	seasonName.TextXAlignment = Enum.TextXAlignment.Right
	seasonName.Text = BattlePassConfig.Season.name
	local seasonEnds = label(season, "Ends", UDim2.fromOffset(0, 96), UDim2.new(1, 0, 0, 26), 22, Color3.fromRGB(200, 204, 220), BOLD)
	seasonEnds.TextXAlignment = Enum.TextXAlignment.Right
	seasonEnds.Text = string.format("ENDS IN %d DAYS", BattlePassConfig.Season.days)
	local offerTitle = label(season, "Offer", UDim2.fromOffset(0, 148), UDim2.new(1, -224, 0, 36), 32, WHITE, HEADING, 2)
	offerTitle.TextXAlignment = Enum.TextXAlignment.Right
	local offerNote = label(season, "OfferNote", UDim2.fromOffset(-60, 184), UDim2.new(1, -164, 0, 26), 20, Color3.fromRGB(200, 204, 220), BOLD)
	offerNote.TextXAlignment = Enum.TextXAlignment.Right
	if PHONE then
		seasonTag.Visible = false
		seasonName.Position, seasonName.Size = UDim2.new(), UDim2.new(1, 0, 0, 44)
		fit(seasonName, 40)
		seasonEnds.Position = UDim2.fromOffset(0, 46)
		seasonEnds.Text = string.format("SEASON %d  ·  ENDS IN %d DAYS", BattlePassConfig.Season.number, BattlePassConfig.Season.days)
		offerTitle.Position, offerNote.Position = UDim2.fromOffset(0, 88), UDim2.fromOffset(0, 124)
		offerNote.Size = offerTitle.Size
		for _, text in ipairs({ seasonName, seasonEnds, offerTitle, offerNote }) do
			text.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	local status = label(page, "Status", UDim2.fromOffset(ROW_X, NUMBERS_Y + 62), UDim2.fromOffset(TRACK_W, 28), if PHONE then 22 else 18,
		Color3.fromRGB(170, 176, 200), MEDIUM)
	status.Text = "PREVIEW: the season, its rewards and how you earn pass XP aren't set yet."

	local function priceButton(parent: Instance, name: string, position: UDim2, size: Vector2, top: Color3, bottom: Color3,
		text: string, onClick: () -> ()): TextButton
		local button = make("TextButton", { Name = name, Position = position, Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AutoButtonColor = false, Text = "", Parent = parent })
		corner(button, 10)
		UIFancy.outline(button, 3, INK)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom), Parent = button })
		local words = label(button, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), math.floor(size.Y * 0.45), WHITE, HEAVY, 2.5)
		words.Text = text
		local scale = make("UIScale", { Parent = button })
		button.MouseEnter:Connect(function()
			tween(scale, 0.15, { Scale = 1.06 }, Enum.EasingStyle.Back)
		end)
		button.MouseLeave:Connect(function()
			tween(scale, 0.15, { Scale = 1 })
		end)
		button.Activated:Connect(function()
			scale.Scale = 0.94
			tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
			onClick()
		end)
		return button
	end
	local function notOnSale()
		play(clankSound)
		status.Text = "Premium isn't on sale yet: the pass is still being made."
	end
	local offerButton = priceButton(season, "Buy", if PHONE then UDim2.new(0.5, -120, 0, 160) else UDim2.new(1, -206, 0, 150),
		if PHONE then Vector2.new(240, 72) else Vector2.new(206, 62), GREEN,
		Color3.fromRGB(30, 150, 60), "SOON", notOnSale)

	-- ---------------------------------------------------------------- LEVEL ROW
	local levelRow = make("Frame", { Name = "LevelRow", BackgroundTransparency = 1, Position = UDim2.fromOffset(0, LEVEL_Y),
		Size = UDim2.fromOffset(ROW_X + TRACK_W, 112), Parent = page })
	local levelBox = make("Frame", { Name = "LevelBox", Size = UDim2.fromOffset(LABEL_W, 112), BackgroundColor3 = TILE_DARK,
		BackgroundTransparency = 0.1, BorderSizePixel = 0, Parent = levelRow })
	corner(levelBox, 12)
	local levelNumber = label(levelBox, "Number", UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 70), 68, WHITE, HEAVY)
	local levelWord = label(levelBox, "Word", UDim2.fromOffset(0, 74), UDim2.new(1, 0, 0, 30), 26, WHITE, BOLD)
	levelWord.Text = "Level"
	local bubble = make("Frame", { Name = "Bubble", Position = UDim2.fromOffset(ROW_X, 0), Size = UDim2.fromOffset(XP_W, 46),
		BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = levelRow })
	corner(bubble, 10)
	make("Frame", { Name = "Point", BackgroundColor3 = WHITE, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0, 34, 1, 0), Size = UDim2.fromOffset(18, 18), Rotation = 45, Parent = bubble })
	local bubbleText = label(bubble, "Text", UDim2.fromOffset(16, 0), UDim2.new(1, -32, 1, 0), 22, INK, BOLD)
	bubbleText.TextXAlignment = Enum.TextXAlignment.Left
	bubbleText.Text = "Lift at meets and train at the gym to earn pass XP"
	fit(bubbleText, 22)
	local bar = make("Frame", { Name = "XpBar", Position = UDim2.fromOffset(ROW_X + 4, 66), Size = UDim2.fromOffset(XP_W, 38),
		BackgroundColor3 = Color3.fromRGB(46, 48, 62), BorderSizePixel = 0, Parent = levelRow })
	UIFancy.corner(bar, UDim.new(0.5, 0))
	UIFancy.outline(bar, 3, INK)
	local barFill = make("Frame", { Name = "Fill", BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0,
		Size = UDim2.fromScale(0, 1), Parent = bar })
	UIFancy.corner(barFill, UDim.new(0.5, 0))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(YELLOW, YELLOW_DEEP), Parent = barFill })
	local barXp = label(bar, "Xp", UDim2.fromOffset(18, 0), UDim2.new(0.5, 0, 1, 0), 20, WHITE, HEAVY, 2)
	barXp.TextXAlignment = Enum.TextXAlignment.Left
	local barNext = label(bar, "Next", UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, -18, 1, 0), 22, WHITE, HEAVY, 2)
	barNext.TextXAlignment = Enum.TextXAlignment.Right

	-- Page arrows (white when there is a page that way, grey when not).
	local function arrowButton(name: string, x: number, pointLeft: boolean): (TextButton, () -> ())
		local button = make("TextButton", { Name = name, Position = UDim2.fromOffset(x, 18), Size = UDim2.fromOffset(100, 70),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, AutoButtonColor = false, Text = "", Parent = levelRow })
		corner(button, 10)
		local scale = make("UIScale", { Parent = button })
		local flip = if pointLeft then 1 else -1
		local bars = {
			make("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -9), Size = UDim2.fromOffset(34, 12), Rotation = -40 * flip, Parent = button }),
			make("Frame", { BackgroundColor3 = INK, BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, 9), Size = UDim2.fromOffset(34, 12), Rotation = 40 * flip, Parent = button }),
		}
		for _, piece in ipairs(bars) do
			corner(piece, 4)
		end
		button.MouseEnter:Connect(function()
			if button.Active then
				tween(scale, 0.15, { Scale = 1.07 }, Enum.EasingStyle.Back)
			end
		end)
		button.MouseLeave:Connect(function()
			tween(scale, 0.15, { Scale = 1 })
		end)
		local function setEnabled()
			local on = button.Active
			button.BackgroundColor3 = if on then WHITE else Color3.fromRGB(96, 100, 114)
			for _, piece in ipairs(bars) do
				piece.BackgroundColor3 = if on then INK else Color3.fromRGB(140, 144, 156)
			end
		end
		return button, setEnabled
	end
	local rightX = ROW_X + TRACK_W - 100
	local prevButton, prevLook = arrowButton("Previous", rightX - 112, true)
	local nextButton, nextLook = arrowButton("Next", rightX, false)

	-- ---------------------------------------------------------------- the badge tiles (FREE plate, PREMIUM lever belt)
	local function badgeTile(name: string, y: number, colour: Color3, image: string, words: string, wordColour: Color3): Frame
		local tile = make("Frame", { Name = name, Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(LABEL_W, TILE_H),
			BackgroundColor3 = colour, BorderSizePixel = 0, Parent = page })
		corner(tile, 12)
		make("ImageLabel", { Name = "Badge", BackgroundTransparency = 1, Image = image, AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(132, 120), ScaleType = Enum.ScaleType.Fit, Parent = tile })
		local text = label(tile, "Words", UDim2.new(0, 6, 1, -42), UDim2.new(1, -12, 0, 34), 26, wordColour, HEADING)
		text.Text = words
		fit(text, 26)
		return tile
	end
	badgeTile("FreeBadge", FREE_Y, WHITE, BattlePassConfig.Icons.FreeBadge, "FREE", INK)
	local premiumBadge = badgeTile("PremiumBadge", PREMIUM_Y, PREMIUM_DARK, BattlePassConfig.Icons.PremiumBadge, "PREMIUM", INK)
	-- LOCKED over the badge's top while premium isn't owned (instead of a padlock on every tile).
	local lockedTag = make("Frame", { Name = "Locked", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -12),
		Size = UDim2.fromOffset(118, 30), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 8, Parent = premiumBadge })
	corner(lockedTag, 8)
	padlock(lockedTag, UDim2.new(0, 30, 0, -2))
	local lockedWords = label(lockedTag, "Words", UDim2.fromOffset(30, 0), UDim2.new(1, -36, 1, 0), 18, YELLOW, HEAVY)
	lockedWords.Text = "LOCKED"
	lockedWords.ZIndex = 9

	-- ---------------------------------------------------------------- the track (one page of tiles)
	local rows = make("Frame", { Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromOffset(ROW_X, FREE_Y),
		Size = UDim2.fromOffset(TRACK_W, NUMBERS_Y + 56 - FREE_Y), ClipsDescendants = false, Parent = page })
	local pageIndex = 0
	local pages = math.ceil(BattlePassConfig.Tiers / PER_PAGE)
	local selected: { tier: number, premium: boolean }? = nil
	local tileOutlines: { [string]: UIStroke } = {}

	local function showPreview(tier: number, premium: boolean, animate: boolean)
		local entry = BattlePassConfig.Track[tier]
		local reward = if premium then entry.premium else entry.free
		if reward == nil then
			return
		end
		selected = { tier = tier, premium = premium }
		for key, outline in pairs(tileOutlines) do
			outline.Transparency = if key == (if premium then "P" else "F") .. tier then 0 else 1
		end
		for _, child in ipairs(previewArt:GetChildren()) do
			if child.Name == "NameCard" then
				child:Destroy()
			end
		end
		local icon = BattlePassConfig.icon(reward)
		previewImage.Image = icon or ""
		previewImage.Visible = icon ~= nil
		if icon == nil then
			nameCard(previewArt, reward.name or "TITLE", 240, 70)
		end
		previewName.Text = if reward.kind == "Title" then (reward.name or "TITLE") else BattlePassConfig.describe(reward)
		previewRow.Text = string.format("%s  ·  LEVEL %d", if premium then "PREMIUM" else "FREE", tier)
		previewRow.TextColor3 = if premium then YELLOW else WHITE
		previewBlurb.Text = BattlePassConfig.blurb(reward)
		if animate then
			previewArtScale.Scale = 0.6
			tween(previewArtScale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end

	local function rewardTile(parent: Instance, x: number, y: number, tier: number, reward: BattlePassConfig.Reward,
		premium: boolean, index: number, animate: boolean)
		local key = (if premium then "P" else "F") .. tier
		local holder = make("TextButton", { Name = key, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(TILE_W, TILE_H),
			BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Parent = parent })
		local scale = make("UIScale", { Parent = holder })
		-- The dark body, the coloured foot (white free, yellow premium).
		local body = make("Frame", { Name = "Body", Position = UDim2.fromOffset(0, 58), Size = UDim2.new(1, 0, 1, -58),
			BackgroundColor3 = TILE_DARK, BackgroundTransparency = 0.05, BorderSizePixel = 0, Parent = holder })
		corner(body, 10)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(70, 74, 96), Color3.new(1, 1, 1)),
			Parent = body })
		local footColour = if premium then YELLOW else WHITE
		local foot = make("Frame", { Name = "Foot", Position = UDim2.new(0, 0, 1, -14), Size = UDim2.new(1, 0, 0, 14),
			BackgroundColor3 = footColour, BorderSizePixel = 0, Parent = body })
		corner(foot, 10)
		make("Frame", { Name = "FootTop", Position = UDim2.new(0, 0, 1, -14), Size = UDim2.new(1, 0, 0, 7),
			BackgroundColor3 = footColour, BorderSizePixel = 0, Parent = body })
		local outline = make("UIStroke", { Thickness = 4, Color = WHITE, Transparency = 1, Parent = body })
		tileOutlines[key] = outline
		-- The picture stands out of the top of the tile.
		local art = make("Frame", { Name = "Art", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, 0), Size = UDim2.fromOffset(176, 138), Parent = holder })
		local icon = BattlePassConfig.icon(reward)
		if icon then
			make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = icon, Size = UDim2.fromScale(1, 1),
				ScaleType = Enum.ScaleType.Fit, Parent = art })
		else
			nameCard(art, reward.name or "TITLE", 150, 46)
		end
		local words = label(holder, "Words", UDim2.new(0, 6, 1, -50), UDim2.new(1, -12, 0, 32), 22, WHITE, HEAVY, 2.5)
		words.Text = tileWords(reward)
		fit(words, 22)
		-- (no padlock per tile: on every premium tile it covered the pictures, Studio 2026-11-28; the PREMIUM badge tile
		-- says LOCKED instead, as in the reference)
		local claimed = tier <= claimedTo and (not premium or premiumOwned)
		if claimed then
			-- (on the tile's corner, half outside it, clear of the picture)
			tickBadge(holder, UDim2.new(1, 12, 0, 46))
			body.BackgroundTransparency = 0.35
		end
		holder.MouseEnter:Connect(function()
			tween(scale, 0.16, { Scale = 1.06 }, Enum.EasingStyle.Back)
			tween(art, 0.16, { Position = UDim2.new(0.5, 0, 0, -8) })
			if not (selected and selected.tier == tier and selected.premium == premium) then
				outline.Transparency = 0.5
			end
		end)
		holder.MouseLeave:Connect(function()
			tween(scale, 0.16, { Scale = 1 })
			tween(art, 0.16, { Position = UDim2.new(0.5, 0, 0, 0) })
			if not (selected and selected.tier == tier and selected.premium == premium) then
				outline.Transparency = 1
			end
		end)
		holder.Activated:Connect(function()
			showPreview(tier, premium, true)
		end)
		if animate then
			scale.Scale = 0.55
			tween(scale, 0.32, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out, index * 0.03)
		end
	end

	local function drawPage(animate: boolean)
		for _, child in ipairs(rows:GetChildren()) do
			child:Destroy()
		end
		table.clear(tileOutlines)
		-- (the last page shows the last 7 levels, not just the leftover 2: Studio 2026-11-28)
		local first = math.max(1, math.min(pageIndex * PER_PAGE + 1, BattlePassConfig.Tiers - PER_PAGE + 1))
		-- the level numbers bar
		local numbers = make("Frame", { Name = "Numbers", Position = UDim2.fromOffset(-ROW_X, NUMBERS_Y - FREE_Y),
			Size = UDim2.fromOffset(ROW_X + TRACK_W, 56), BackgroundColor3 = TILE_DARK, BackgroundTransparency = 0.05,
			BorderSizePixel = 0, Parent = rows })
		corner(numbers, 12)
		for slot = 0, PER_PAGE - 1 do
			local tier = first + slot
			if tier > BattlePassConfig.Tiers then
				break
			end
			local entry = BattlePassConfig.Track[tier]
			local x = slot * (TILE_W + TILE_GAP)
			if entry.free then
				rewardTile(rows, x, 0, tier, entry.free, false, slot, animate)
			else
				local empty = make("Frame", { Name = "F" .. tier, Position = UDim2.fromOffset(x, 58), Size = UDim2.fromOffset(TILE_W, TILE_H - 58),
					BackgroundColor3 = TILE_DARK, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = rows })
				corner(empty, 10)
			end
			rewardTile(rows, x, PREMIUM_Y - FREE_Y, tier, entry.premium, true, slot + PER_PAGE, animate)
			-- its number and its own little bar
			local cell = make("Frame", { Name = "N" .. tier, BackgroundTransparency = 1, Position = UDim2.fromOffset(ROW_X + x, 0),
				Size = UDim2.fromOffset(TILE_W, 56), Parent = numbers })
			local number = label(cell, "Number", UDim2.fromOffset(0, 4), UDim2.new(1, 0, 0, 30), 28,
				if tier <= level then YELLOW else WHITE, HEAVY)
			number.Text = tostring(tier)
			local track = make("Frame", { Name = "Bar", Position = UDim2.new(0, 0, 0, 40), Size = UDim2.new(1, 0, 0, 8),
				BackgroundColor3 = Color3.fromRGB(70, 74, 92), BorderSizePixel = 0, Parent = cell })
			UIFancy.corner(track, UDim.new(0.5, 0))
			local amount = if tier <= level then 1 elseif tier == level + 1
				then (xp % BattlePassConfig.XpPerTier) / BattlePassConfig.XpPerTier else 0
			local fill = make("Frame", { Name = "Fill", BackgroundColor3 = YELLOW, BorderSizePixel = 0,
				Size = UDim2.fromScale(if animate then 0 else amount, 1), Parent = track })
			UIFancy.corner(fill, UDim.new(0.5, 0))
			if animate and amount > 0 then
				tween(fill, 0.5, { Size = UDim2.fromScale(amount, 1) }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.15 + slot * 0.04)
			end
		end
		prevButton.Active = pageIndex > 0
		nextButton.Active = pageIndex < pages - 1
		prevLook()
		nextLook()
		if selected then
			local key = (if selected.premium then "P" else "F") .. selected.tier
			if tileOutlines[key] then
				tileOutlines[key].Transparency = 0
			end
		end
	end

	local turning = false
	local function turnPage(step: number)
		local target = math.clamp(pageIndex + step, 0, pages - 1)
		if target == pageIndex or turning then
			return
		end
		turning = true
		local out = tween(rows, 0.12, { Position = UDim2.fromOffset(ROW_X - 50 * step, FREE_Y) }, Enum.EasingStyle.Quad,
			Enum.EasingDirection.In)
		out.Completed:Wait()
		pageIndex = target
		drawPage(true)
		rows.Position = UDim2.fromOffset(ROW_X + 70 * step, FREE_Y)
		tween(rows, 0.28, { Position = UDim2.fromOffset(ROW_X, FREE_Y) })
		turning = false
	end
	prevButton.Activated:Connect(function()
		turnPage(-1)
	end)
	nextButton.Activated:Connect(function()
		turnPage(1)
	end)

	-- ---------------------------------------------------------------- BUNDLES (scroll down)
	-- (user 2026-11-29, like the reference's same-colour emblems: the premium card darker gold with an all-gold belt, the
	-- premium + levels card red with an all-red belt; the belt drawn big)
	local function bundle(name: string, x: number, top: Color3, bottom: Color3, image: string, title: string,
		lines: string): Frame
		local card = make("Frame", { Name = name, Position = UDim2.fromOffset(x, BUNDLE_Y), Size = UDim2.fromOffset(
			(BUNDLES_W - 20) // 2, 280), BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, Parent = page })
		corner(card, 14)
		make("UIGradient", { Rotation = 35, Color = ColorSequence.new(top, bottom), Parent = card })
		make("ImageLabel", { Name = "Belt", BackgroundTransparency = 1, Image = image,
			AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.62, 0), Size = UDim2.fromOffset(330, 200),
			ScaleType = Enum.ScaleType.Fit, Parent = card })
		local heading = label(card, "Title", UDim2.fromOffset(28, 24), UDim2.new(1, -330, 0, 56), 46, WHITE, HEADING, 3)
		heading.TextXAlignment = Enum.TextXAlignment.Left
		heading.Text = title
		fit(heading, 46)
		local words = label(card, "Lines", UDim2.fromOffset(30, 88), UDim2.new(1, -390, 0, 80), 22, WHITE, BOLD, 1.5)
		words.TextXAlignment = Enum.TextXAlignment.Left
		words.TextYAlignment = Enum.TextYAlignment.Top
		words.Text = lines
		priceButton(card, "Buy", UDim2.fromOffset(28, 194), Vector2.new(220, 62), GREEN, Color3.fromRGB(30, 150, 60), "SOON", notOnSale)
		return card
	end
	local premiumCard = bundle("PremiumPass", 0, PREMIUM_DARK, Color3.fromRGB(138, 88, 8), BattlePassConfig.Icons.PremiumBadge,
		"PREMIUM PASS", "Every premium reward,\nfrom level 1 to 30.")
	local deluxeCard = bundle("PremiumPlus", (BUNDLES_W + 20) // 2, Color3.fromRGB(176, 28, 36), Color3.fromRGB(84, 8, 14),
		BattlePassConfig.Icons.PremiumPlusBadge, "PREMIUM + 10 LEVELS", "The premium pass, and jump\n10 levels straight away.")
	local function isOpen(): boolean
		return screen.Visible
	end
	-- (the sweep clips: on its own inner frame, so the LOCKED tag sticking out above the badge isn't cut off, user
	-- 2026-12-19 "the locked is being slightly hidden")
	local premiumShine = make("Frame", { Name = "ShineClip", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ZIndex = 7, Parent = premiumBadge })
	corner(premiumShine, 12)
	shine(premiumShine, 3.2, isOpen)
	shine(premiumCard, 4.1, isOpen)
	shine(deluxeCard, 4.7, isOpen)

	-- ---------------------------------------------------------------- BACK
	local back = UIStyle.exitButton(content, "Back", "BACK", UDim2.new(1, -150, 1, 18), function()
		BattlePassMenu.close()
	end)
	back.ZIndex = 5

	-- ---------------------------------------------------------------- open / close
	local blur: BlurEffect? = nil
	-- how see-through the dark tint over the blurred game is
	local BACKDROP_REST = 0.35
	-- The news lines (RecordNews) and the coin count (Coins) would show through the see-through backdrop: hidden while
	-- the pass is open, back as they were after.
	local hidden: { ScreenGui } = {}
	local function stepAside(hide: boolean)
		if hide then
			for _, name in ipairs({ "RecordNews", "Coins" }) do
				local other = player.PlayerGui:FindFirstChild(name)
				if other and other:IsA("ScreenGui") and other.Enabled then
					other.Enabled = false
					table.insert(hidden, other)
				end
			end
		else
			for _, other in ipairs(hidden) do
				other.Enabled = true
			end
			table.clear(hidden)
		end
	end
	local function drawTop(animate: boolean)
		levelNumber.Text = tostring(level)
		local into = xp % BattlePassConfig.XpPerTier
		local amount = if level >= BattlePassConfig.Tiers then 1 else into / BattlePassConfig.XpPerTier
		barXp.Text = string.format("%d / %d XP", into, BattlePassConfig.XpPerTier)
		barNext.Text = if level >= BattlePassConfig.Tiers then "MAX" else string.format("Level %d", level + 1)
		if animate then
			barFill.Size = UDim2.fromScale(0, 1)
			tween(barFill, 0.6, { Size = UDim2.fromScale(amount, 1) }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.2)
		else
			barFill.Size = UDim2.fromScale(amount, 1)
		end
		offerTitle.Text = if premiumOwned then "PREMIUM OWNED" else "GET PREMIUM"
		offerNote.Text = if premiumOwned then "Every premium reward is yours" else "Every premium reward"
		offerButton.Visible = not premiumOwned
		lockedTag.Visible = not premiumOwned
		-- (with no button the words take the whole width: "...is yours" was cut off, Studio 2026-11-28)
		local room = if premiumOwned then 0 else offerRoom
		offerTitle.Size = UDim2.new(1, room, 0, 36)
		offerNote.Size = UDim2.new(1, room, 0, 26)
	end

	local function open()
		readState()
		fitScreen()
		pageIndex = math.clamp(level // PER_PAGE, 0, pages - 1)
		screen.Visible = true
		scroller.CanvasPosition = Vector2.zero
		backdrop.BackgroundTransparency = 1
		-- See-through over the blurred game, like the reference pass (user 2026-11-29: "get rid the black make it
		-- transparent ... a blurred transparant background"). It was solid because the side buttons and meet banners
		-- showed through (2026-11-28); the side buttons are on the bottom bar now (it hides for the pass), and the news
		-- lines and the coin count step aside while the pass is open.
		tween(backdrop, 0.25, { BackgroundTransparency = BACKDROP_REST })
		stepAside(true)
		if blur == nil then
			local made = Instance.new("BlurEffect")
			made.Name = "PassBlur"
			made.Size = 0
			made.Parent = Lighting
			blur = made
		end
		tween(blur :: BlurEffect, 0.3, { Size = 20 })
		-- the preview slides in from the left, the season from the right
		preview.Position = UDim2.fromOffset(PREVIEW_X + (if PHONE then 60 else -60), PREVIEW_Y)
		tween(preview, 0.35, { Position = UDim2.fromOffset(PREVIEW_X, PREVIEW_Y) })
		season.Position = UDim2.fromOffset(trackRight + 60, seasonY)
		tween(season, 0.35, { Position = UDim2.fromOffset(trackRight, seasonY) })
		drawTop(true)
		drawPage(true)
		local start = math.clamp(level + 1, 1, BattlePassConfig.Tiers)
		showPreview(start, true, true)
		play(clapSound)
	end

	function BattlePassMenu.close()
		if not screen.Visible then
			return
		end
		screen.Visible = false
		stepAside(false)
		if blur then
			blur:Destroy()
			blur = nil
		end
	end

	MenuKeys.onCloseMenus(BattlePassMenu.close)

	local function toggle()
		if screen.Visible then
			BattlePassMenu.close()
		else
			open()
		end
	end
	tab.Activated:Connect(toggle)
	HudBar.add(tab, { id = "Pass", label = "PASS", key = OPEN_KEY, order = 7, accent = PREMIUM_DARK, onPress = toggle,
		isOpen = function()
			return screen.Visible
		end })
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if input.KeyCode == OPEN_KEY and MenuKeys.allowed(gameProcessed) then
			toggle()
		elseif screen.Visible and not gameProcessed then
			if input.KeyCode == Enum.KeyCode.Left or input.KeyCode == Enum.KeyCode.Q then
				turnPage(-1)
			elseif input.KeyCode == Enum.KeyCode.Right or input.KeyCode == Enum.KeyCode.E then
				turnPage(1)
			end
		end
	end)
	local camera = workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitScreen)
	gui:GetPropertyChangedSignal("AbsolutePosition"):Connect(fitScreen)
	fitScreen()
	-- If something hides the screen (MenuKeys on a lifter's turn), the blur goes too.
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			BattlePassMenu.close()
		end
	end)

	-- The tab stays out of the way in a meet venue (it covered the scorecard and the attempt card).
	local function placeTab()
		local inVenue = player:GetAttribute(LocalMeetConfig.VenueAttribute) == true
			or player:GetAttribute(NationalsConfig.InHallAttribute) == true
		tab.Visible = not inVenue
		if inVenue then
			BattlePassMenu.close()
		end
	end
	player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(placeTab)
	player:GetAttributeChangedSignal(NationalsConfig.InHallAttribute):Connect(placeTab)
	placeTab()

	-- (a preview: only in Studio until BattlePassConfig.Live)
	if not BattlePassConfig.Live and not RunService:IsStudio() then
		gui.Enabled = false
		return
	end
	gui.Parent = player:WaitForChild("PlayerGui")
end

function BattlePassMenu.close() end

return BattlePassMenu
