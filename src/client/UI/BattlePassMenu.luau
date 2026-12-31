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

	WORKING since 2026-12-27 (BattlePassService, BattlePassRemotes): the level, the XP and what is claimed are the
	server's. A reward that can be claimed has a green CLAIM foot (tap it), CLAIM ALL takes everything waiting, HOW TO EARN
	lists every way to get pass XP. The PASS button shows a red count while something waits, and a card says a new level.
	Rewards still being made (BattlePassConfig.ready) say SOON. The admin panel's PASS buttons show the other states. This
	screen only asks; the server decides everything.

	BUYING PREMIUM (2026-12-27): the green buttons show the price and open PremiumOffer. The server says whether it can be
	bought (PassView.sale): SOON while there is no product, "SEASON OVER", or, for a player Roblox doesn't allow to buy random
	items, no button and no cards at all.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local PlateDesignConfig = require(Config:WaitForChild("PlateDesignConfig"))
local PremiumOffer = require(script.Parent:WaitForChild("PremiumOffer"))
local CrateInside = require(script.Parent:WaitForChild("CrateInside"))
local FunnelConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("FunnelConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local DailyRewardConfig = require(Config:WaitForChild("DailyRewardConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local InventoryRemotes = require(Shared:WaitForChild("Economy"):WaitForChild("InventoryRemotes"))
local BattlePassRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("BattlePassRemotes"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local RankMoment = require(script.Parent:WaitForChild("RankMoment"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes
local make = UIFancy.make

local BattlePassMenu = {}
-- (the STORE's: called whenever the server's view changed)
BattlePassMenu.onView = nil :: (() -> ())?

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
-- (room beside the bar for the picture of the last level's reward and the two arrows)
local XP_W = if PHONE then TRACK_W - 348 else 600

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
	elseif reward.kind == "Plates" then
		return "PLATES"
	end
	return BattlePassConfig.describe(reward)
end

function BattlePassMenu.start()
	if started then
		return
	end
	started = true
	-- (off for players until the pass is Live: BattlePassConfig.open)
	if not BattlePassConfig.open() then
		return
	end
	local player = Players.LocalPlayer

	local gui = make("ScreenGui", { Name = "Pass", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 30 })

	local function sound(cueName: string, volume: number): Sound?
		local cue = MeetSoundConfig.Cues[cueName]
		return if cue then make("Sound", { Name = cueName, SoundId = cue.id, Volume = volume, Parent = gui }) else nil
	end
	local clapSound = sound("ChalkClap", 0.5)
	local clankSound = sound("BarRack", 0.4)
	local claimSound = make("Sound", { Name = "Claim", SoundId = DailyRewardConfig.ClaimSound.id,
		Volume = DailyRewardConfig.ClaimSound.volume, Parent = gui })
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
		-- On a phone the level and its bar are the top row, and they lay behind Roblox's own buttons (overnight play test
		-- 2026-12-29): the page starts under those, a touch smaller.
		local under = game:GetService("GuiService").TopbarInset.Max.Y
		if PHONE and under > 0 then
			contentScale.Scale = math.clamp(math.min(view.X / (DESIGN_W + 40), (view.Y - under - 6) / (DESIGN_H + 45)), 0.3, 1.25)
			content.Position = UDim2.new(0.5, 0, 0, under + 2 + DESIGN_H / 2 * contentScale.Scale - top)
		end
	end

	-- ---------------------------------------------------------------- state (the server's last answer)
	local view: BattlePassRemotes.PassView? = nil
	local level, xp, premiumOwned = 0, 0, false
	-- What a reward is for this player now: "Claimed", "Claim" (can be), "Soon" (still being made), "Premium" (reached, but
	-- needs premium), "Later" (level not reached).
	local function stateOf(tier: number, premium: boolean): string
		local reward = BattlePassConfig.reward(if premium then "Premium" else "Free", tier)
		if view == nil or reward == nil then
			return "Later"
		end
		local claimed = if premium then view.paid else view.free
		if claimed[tostring(tier)] == true then
			return "Claimed"
		elseif not BattlePassConfig.ready(reward) then
			return "Soon"
		elseif tier > level then
			return "Later"
		elseif premium and not premiumOwned then
			return "Premium"
		end
		return "Claim"
	end

	-- ---------------------------------------------------------------- PREVIEW (the picked reward, big)
	local preview = make("Frame", { Name = "Preview", BackgroundTransparency = 1, Position = UDim2.fromOffset(PREVIEW_X, PREVIEW_Y),
		Size = UDim2.fromOffset(820, 250), Parent = page })
	local previewArt = make("Frame", { Name = "Art", BackgroundTransparency = 1, Size = UDim2.fromOffset(250, 250), Parent = preview })
	local previewArtScale = make("UIScale", { Parent = previewArt })
	local previewImage = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1),
		ScaleType = Enum.ScaleType.Fit, Parent = previewArt })
	local previewName = label(preview, "Name", UDim2.fromOffset(270, 34), UDim2.fromOffset(540, 60), 48, WHITE, HEADING, 3)
	previewName.TextXAlignment = Enum.TextXAlignment.Left
	fit(previewName, 50)
	local previewRow = label(preview, "Row", UDim2.fromOffset(272, 94), UDim2.fromOffset(540, 30), 24, YELLOW, HEAVY)
	previewRow.TextXAlignment = Enum.TextXAlignment.Left
	-- (room for a crate's chances, which must be read before anyone buys the premium pass)
	local previewBlurb = label(preview, "Blurb", UDim2.fromOffset(272, 126), UDim2.fromOffset(540, 62), 22, Color3.fromRGB(200, 204, 220), MEDIUM)
	previewBlurb.TextXAlignment, previewBlurb.TextYAlignment = Enum.TextXAlignment.Left, Enum.TextYAlignment.Top
	previewBlurb.TextWrapped = true
	fit(previewBlurb, 24)

	-- What can be done with the picked reward: CLAIM, or why not. On the phone it takes the blurb's place.
	local claimPicked: () -> ()
	local claimEverything: () -> ()
	local claimButton = UIFancy.button(preview, "Claim", "CLAIM", UDim2.fromOffset(270, 196), UDim2.fromOffset(230, 52),
		GREEN, Color3.fromRGB(30, 150, 60), 28, function()
			claimPicked()
		end)
	local claimAllButton, _, claimAllText = UIFancy.button(if PHONE then page else preview, "ClaimAll", "CLAIM ALL",
		if PHONE then UDim2.fromOffset(ROW_X, NUMBERS_Y + 66) else UDim2.fromOffset(514, 196),
		UDim2.fromOffset(if PHONE then 330 else 240, if PHONE then 60 else 52), YELLOW, YELLOW_DEEP, 26, function()
			claimEverything()
		end)
	claimButton.Visible, claimAllButton.Visible = false, false
	-- A crate picked: everything it can give, with the chances (they must be readable before anyone buys premium).
	local selectedReward: (() -> BattlePassConfig.Reward?)? = nil
	local insideButton = UIFancy.button(preview, "Inside", "WHAT'S INSIDE", if PHONE then UDim2.fromOffset((SIDE_W - 260) // 2, 288) else UDim2.fromOffset(270, 161),
		UDim2.fromOffset(if PHONE then 260 else 230, if PHONE then 56 else 32), Color3.fromRGB(120, 190, 250), Color3.fromRGB(50, 110, 190), if PHONE then 26 else 22, function()
			local picked = if selectedReward then selectedReward() else nil
			local season = BattlePassConfig.seasonCrate(if picked then picked.crate else nil)
			if picked and picked.crate == "Gear" then
				CrateInside.showGear(nil)
				return
			elseif season == nil then
				return
			end
			-- (what they have already, for their real chances; without an answer: a new player's)
			local ok, items = pcall(function()
				return InventoryRemotes.waitForClient(ReplicatedStorage).get:InvokeServer()
			end)
			if screen.Visible then
				CrateInside.show(season, if ok and typeof(items) == "table" and items.plates then items.plates.owned else nil)
			end
		end)
	insideButton.Visible = false
	local whyNot = label(preview, "WhyNot", UDim2.fromOffset(272, 204), UDim2.fromOffset(230, 36), 22, YELLOW, HEAVY)
	whyNot.TextXAlignment = Enum.TextXAlignment.Left
	fit(whyNot, 22)
	if PHONE then
		previewArt.Position, previewArt.Size = UDim2.fromOffset((SIDE_W - 200) // 2, 0), UDim2.fromOffset(200, 200)
		for index, text in ipairs({ previewName, previewRow, previewBlurb }) do
			text.Position = UDim2.fromOffset(0, ({ 204, 254, 286 })[index])
			text.Size = UDim2.fromOffset(SIDE_W, ({ 48, 30, 76 })[index])
			text.TextXAlignment = Enum.TextXAlignment.Center
		end
		claimButton.Position, claimButton.Size = UDim2.fromOffset((SIDE_W - 260) // 2, 288), UDim2.fromOffset(260, 60)
		whyNot.Visible = false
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
	local offerTitle = label(season, "Offer", UDim2.fromOffset(0, 148), UDim2.new(1, -224, 0, 36), 32, WHITE, HEADING, 2)
	offerTitle.TextXAlignment = Enum.TextXAlignment.Right
	local offerNote = label(season, "OfferNote", UDim2.fromOffset(0, 184), UDim2.new(1, -224, 0, 26), 20, Color3.fromRGB(200, 204, 220), BOLD)
	offerNote.TextXAlignment = Enum.TextXAlignment.Right
	if PHONE then
		seasonTag.Visible = false
		seasonName.Position, seasonName.Size = UDim2.new(), UDim2.new(1, 0, 0, 44)
		fit(seasonName, 40)
		seasonEnds.Position = UDim2.fromOffset(0, 46)
		offerTitle.Position, offerNote.Position = UDim2.fromOffset(0, 88), UDim2.fromOffset(0, 124)
		offerNote.Size = offerTitle.Size
		for _, text in ipairs({ seasonName, seasonEnds, offerTitle, offerNote }) do
			text.TextXAlignment = Enum.TextXAlignment.Center
		end
	end
	-- What just happened, else what the pass is still waiting for: between the XP bar and the arrows (under the track it was
	-- cut off, Studio 2026-12-27); on the phone beside CLAIM ALL.
	local status = label(page, "Status", if PHONE then UDim2.fromOffset(ROW_X + 344, NUMBERS_Y + 66) else UDim2.fromOffset(ROW_X + XP_W + 24, LEVEL_Y),
		if PHONE then UDim2.fromOffset(TRACK_W - 344, 60) else UDim2.fromOffset(TRACK_W - XP_W - 324 - 48, 108), if PHONE then 24 else 21,
		Color3.fromRGB(200, 204, 220), BOLD)
	if PHONE then
		status.TextXAlignment = Enum.TextXAlignment.Left
	end
	local restWords = if BattlePassConfig.Live then "" else "Not open to players yet."
	local statusToken = 0
	local function say(text: string)
		statusToken += 1
		local token = statusToken
		status.Text = text
		status.TextColor3 = YELLOW
		task.delay(5, function()
			if statusToken == token then
				status.Text = restWords
				status.TextColor3 = Color3.fromRGB(200, 204, 220)
			end
		end)
	end
	status.Text = restWords

	local function priceButton(parent: Instance, name: string, position: UDim2, size: Vector2, top: Color3, bottom: Color3,
		text: string, onClick: () -> ()): TextButton
		local button = make("TextButton", { Name = name, Position = position, Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Color3.new(1, 1, 1), BorderSizePixel = 0, AutoButtonColor = false, Text = "", Parent = parent })
		corner(button, 10)
		UIFancy.outline(button, 3, INK)
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom), Parent = button })
		-- ("Text_": a TextButton already has a property called Text)
		local words = label(button, "Text_", UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0), math.floor(size.Y * 0.45), WHITE, HEAVY, 2.5)
		words.Text = text
		fit(words, math.floor(size.Y * 0.45))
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
	-- A price button pressed: the offer, or why there is none.
	local buyPass: (kind: string) -> string
	local function tellFunnel(step: string)
		local remote = ReplicatedStorage:FindFirstChild(FunnelConfig.RemoteName)
		if remote and remote:IsA("RemoteEvent") then
			remote:FireServer(step)
		end
	end
	-- For the STORE: what its two premium tiles say ("Checking", "Open", "Owned", "Soon", "Over", "TooHigh" or "NotHere"), and what they open.
	function BattlePassMenu.premiumState(kind: string): string
		local now = view
		if now == nil then
			return "Checking"
		elseif now.premium then
			return "Owned"
		elseif now.sale == "Checking" or now.sale == "Soon" then
			return now.sale
		elseif now.sale == "Open" then
			return if BattlePassConfig.levelsFit(kind, now.level) then "Open" else "TooHigh"
		end
		return if now.sale == "Over" then "Over" else "NotHere"
	end
	function BattlePassMenu.openOffer(kind: string)
		local now = view
		if now and BattlePassMenu.premiumState(kind) == "Open" then
			tellFunnel(FunnelConfig.ScreenSteps.PremiumLooked)
			PremiumOffer.open(kind, now, buyPass)
		end
	end
	local function offer(kind: string): () -> ()
		return function()
			play(clankSound)
			local now = view
			if now == nil or now.sale == "Checking" then
				say("One moment, then try again.")
			elseif now.sale == "Soon" then
				say("Premium isn't on sale yet: the pass is still being made.")
			elseif now.sale == "Over" then
				say("This season is over. Claim what's left: the next one is coming.")
			elseif now.sale == "Open" and not now.premium then
				if BattlePassConfig.levelsFit(kind, now.level) then
					tellFunnel(FunnelConfig.ScreenSteps.PremiumLooked)
					PremiumOffer.open(kind, now, buyPass)
				else
					say("PREMIUM PLUS is for up to level " .. BattlePassConfig.Tiers - BattlePassConfig.Products[kind].levels
						.. ". The PREMIUM PASS still gives you every reward.")
				end
			end
		end
	end
	local offerButton = priceButton(season, "Buy", if PHONE then UDim2.new(0.5, -120, 0, 160) else UDim2.new(1, -206, 0, 150),
		if PHONE then Vector2.new(240, 72) else Vector2.new(206, 62), GREEN,
		Color3.fromRGB(30, 150, 60), "SOON", offer("Premium"))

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
	fit(bubbleText, 22)
	bubbleText.TextWrapped = false -- (a long one gets smaller, never a second line)
	bubbleText.Size = UDim2.new(1, -206, 1, 0)
	-- (the words go round every way to earn pass XP while the pass is open)
	local function tip(index: number): string
		local entry = BattlePassConfig.Xp[BattlePassConfig.XpOrder[(index - 1) % #BattlePassConfig.XpOrder + 1]]
		return string.format("%s: +%d XP", entry.words, entry.xp)
	end
	bubbleText.Text = tip(1)
	local howButton = make("TextButton", { Name = "How", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(172, 34), BackgroundColor3 = INK, BorderSizePixel = 0, AutoButtonColor = true, FontFace = HEAVY,
		TextSize = if PHONE then 22 else 19, TextColor3 = YELLOW, Text = "HOW TO EARN", Parent = bubble })
	corner(howButton, 8)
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
	-- The reward at the end of the premium row, always in sight (100 levels is many pages): tap it to go and look at it, tap
	-- it there to come back.
	local top = BattlePassConfig.Track[BattlePassConfig.Tiers].premium
	local topButton = make("TextButton", { Name = "TopReward", Position = UDim2.fromOffset(rightX - 224, 18), Size = UDim2.fromOffset(100, 70),
		BackgroundColor3 = PREMIUM_DARK, BorderSizePixel = 0, AutoButtonColor = true, Text = "", Parent = levelRow })
	corner(topButton, 10)
	UIFancy.outline(topButton, 2, YELLOW)
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = BattlePassConfig.icon(top) or "", ScaleType = Enum.ScaleType.Fit,
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -16), Size = UDim2.fromOffset(96, 70), Parent = topButton })
	local topWords = label(topButton, "Words", UDim2.new(0, 2, 1, -28), UDim2.new(1, -4, 0, 26), 24, WHITE, HEAVY, 2.5)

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
		Size = UDim2.fromOffset(if PHONE then 134 else 118, 30), BackgroundColor3 = INK, BorderSizePixel = 0, ZIndex = 8, Parent = premiumBadge })
	corner(lockedTag, 8)
	padlock(lockedTag, UDim2.new(0, 30, 0, -2))
	local lockedWords = label(lockedTag, "Words", UDim2.fromOffset(30, 0), UDim2.new(1, -36, 1, 0), if PHONE then 22 else 18, YELLOW, HEAVY)
	lockedWords.Text = "LOCKED"
	lockedWords.ZIndex = 9

	-- ---------------------------------------------------------------- the track (one page of tiles)
	local rows = make("Frame", { Name = "Rows", BackgroundTransparency = 1, Position = UDim2.fromOffset(ROW_X, FREE_Y),
		Size = UDim2.fromOffset(TRACK_W, NUMBERS_Y + 56 - FREE_Y), ClipsDescendants = false, Parent = page })
	local pageIndex = 0
	local pages = math.ceil(BattlePassConfig.Tiers / PER_PAGE)
	local selected: { tier: number, premium: boolean }? = nil
	local tileOutlines: { [string]: UIStroke } = {}

	selectedReward = function()
		return if selected then BattlePassConfig.reward(if selected.premium then "Premium" else "Free", selected.tier) else nil
	end
	-- The picked reward's button (CLAIM) or the reason there is none, and CLAIM ALL with how many wait.
	local function showClaim()
		local state = if selected then stateOf(selected.tier, selected.premium) else "Later"
		claimButton.Visible = state == "Claim"
		whyNot.Text = if state == "Claimed" then "CLAIMED" elseif state == "Soon" then "COMING SOON"
			elseif state == "Premium" then "NEEDS PREMIUM"
			else string.format("REACH LEVEL %d", if selected then selected.tier else 1)
		whyNot.TextColor3 = if state == "Claimed" then GREEN elseif state == "Later" then Color3.fromRGB(200, 204, 220) else YELLOW
		local picked = if selected then BattlePassConfig.reward(if selected.premium then "Premium" else "Free", selected.tier) else nil
		local crate = picked ~= nil and picked.kind == "Crate"
		-- (on the phone it takes the blurb's place, as CLAIM does)
		insideButton.Visible = crate and not (PHONE and state == "Claim")
		if PHONE then
			previewBlurb.Visible = state ~= "Claim" and not crate
			previewRow.Text = previewRow.Text:gsub("  ·  [%u ]+$", "")
				.. (if state == "Claimed" then "  ·  CLAIMED" elseif state == "Soon" then "  ·  SOON" else "")
		else
			whyNot.Visible = state ~= "Claim"
			previewBlurb.Size = UDim2.fromOffset(540, if crate then 32 else 62) -- (one line over WHAT'S INSIDE, never under it)
		end
		local waiting = if view then view.waiting else 0
		claimAllButton.Visible = waiting > 0
		claimAllText.Text = string.format("CLAIM ALL (%d)", waiting)
	end
	local claimTile: (tier: number, premium: boolean) -> ()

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
			nameCard(previewArt, BattlePassConfig.titleName(reward), 240, 70)
		end
		previewName.Text = if reward.kind == "Title" then BattlePassConfig.titleName(reward) else BattlePassConfig.describe(reward)
		previewRow.Text = string.format("%s  ·  LEVEL %d", if premium then "PREMIUM" else "FREE", tier)
		previewRow.TextColor3 = if premium then YELLOW else WHITE
		previewBlurb.Text = BattlePassConfig.blurb(reward)
		showClaim()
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
			nameCard(art, BattlePassConfig.titleName(reward), 150, 46)
		end
		local words = label(holder, "Words", UDim2.new(0, 6, 1, -50), UDim2.new(1, -12, 0, 32), 22, WHITE, HEAVY, 2.5)
		words.Text = tileWords(reward)
		fit(words, 22)
		-- (no padlock per tile: on every premium tile it covered the pictures, Studio 2026-11-28; the PREMIUM badge tile
		-- says LOCKED instead, as in the reference)
		local state = stateOf(tier, premium)
		if state == "Claim" then
			-- a green CLAIM foot, and the words a little higher
			foot.Size, foot.Position = UDim2.new(1, 0, 0, 38), UDim2.new(0, 0, 1, -38)
			foot.BackgroundColor3 = GREEN
			body.FootTop.Visible = false
			local claimWords = label(foot, "Claim", UDim2.new(), UDim2.fromScale(1, 1), 24, WHITE, HEAVY, 2.5)
			claimWords.Text = "CLAIM"
			words.Position = UDim2.new(0, 6, 1, -70)
			local glow = make("UIStroke", { Name = "Ready", Thickness = 3, Color = GREEN, Parent = foot })
			TweenService:Create(glow, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
				{ Transparency = 0.8 }):Play()
		elseif state == "Soon" then
			local soon = make("Frame", { Name = "Soon", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 6, 0, 50),
				Size = UDim2.fromOffset(66, 28), BackgroundColor3 = INK, BorderSizePixel = 0, Rotation = 6, ZIndex = 6, Parent = holder })
			corner(soon, 7)
			UIFancy.outline(soon, 2, YELLOW)
			local soonWords = label(soon, "Text", UDim2.new(), UDim2.fromScale(1, 1), 18, YELLOW, HEAVY)
			soonWords.Text, soonWords.ZIndex = "SOON", 7
		end
		if state == "Claimed" then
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
			if stateOf(tier, premium) == "Claim" then
				claimTile(tier, premium)
			end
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
				then select(2, BattlePassConfig.levelOf(xp)) / BattlePassConfig.XpPerTier else 0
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
		topWords.Text = if pageIndex == pages - 1 then "BACK" else tostring(BattlePassConfig.Tiers)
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
		step = math.sign(step)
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
	topButton.Activated:Connect(function()
		local tier = if pageIndex == pages - 1 then math.clamp(level + 1, 1, BattlePassConfig.Tiers) else BattlePassConfig.Tiers
		turnPage((tier - 1) // PER_PAGE - pageIndex)
		showPreview(tier, true, true)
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
		priceButton(card, "Buy", UDim2.fromOffset(28, 194), Vector2.new(220, 62), GREEN, Color3.fromRGB(30, 150, 60), "SOON", offer(name))
		return card
	end
	local premiumCard = bundle("Premium", 0, PREMIUM_DARK, Color3.fromRGB(138, 88, 8), BattlePassConfig.Icons.PremiumBadge,
		"PREMIUM PASS", "Every premium reward,\nfrom level 1 to 100.")
	local deluxeCard = bundle("PremiumPlus", (BUNDLES_W + 20) // 2, Color3.fromRGB(176, 28, 36), Color3.fromRGB(84, 8, 14),
		BattlePassConfig.Icons.PremiumPlusBadge, "PREMIUM PLUS", string.format("The premium pass, %d levels\nand %d Golden Crates right away.",
			BattlePassConfig.Products.PremiumPlus.levels, BattlePassConfig.Products.PremiumPlus.crates))
	local function isOpen(): boolean
		return screen.Visible
	end
	-- The three price buttons, and the two cards, as the server says it stands.
	local function drawSale()
		local sale = if view then view.sale else "Checking"
		local cards = sale ~= "NotHere" and not premiumOwned
		premiumCard.Visible, deluxeCard.Visible = cards, cards
		scroller.CanvasSize = UDim2.fromOffset(0, if cards then CANVAS_H else BUNDLE_Y - 20)
		offerButton.Visible = cards
		for button, kind in pairs({ [offerButton] = "Premium", [premiumCard.Buy] = "Premium", [deluxeCard.Buy] = "PremiumPlus" } :: { [any]: string }) do
			local words = button.Text_
			if sale ~= "Open" then
				words.Text = if sale == "Soon" then "SOON" elseif sale == "Over" then "OVER" else "..."
			elseif not BattlePassConfig.levelsFit(kind, level) then
				words.Text = string.format("UP TO LV %d", BattlePassConfig.Tiers - BattlePassConfig.Products[kind].levels)
			else
				PremiumOffer.price(kind, function(text)
					words.Text = text or "..."
				end)
			end
		end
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
			-- (REWARDS, QUESTS and the quest list showed through at the left edge; Studio 2026-12-27)
			for _, name in ipairs({ "RecordNews", "Coins", "DailyRewards", "Quests", "InviteFriends", "Store", "QuestTracker", "Boosts" }) do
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
		local _, into = BattlePassConfig.levelOf(xp)
		local need = BattlePassConfig.XpPerTier
		barNext.Text = string.format("Level %d", level + 1)
		if level >= BattlePassConfig.Tiers then
			-- past the last level: bonus levels for premium owners
			local bonus, past = BattlePassConfig.bonusOf(xp)
			into, need = past, BattlePassConfig.Bonus.Xp
			barNext.Text = if premiumOwned
				then string.format("Bonus %d: %s", bonus + 1, BattlePassConfig.describe(BattlePassConfig.bonusReward(bonus + 1)))
				else "MAX LEVEL"
			if not premiumOwned then
				into, need = 1, 1
			end
		end
		local amount = into / need
		barXp.Text = if need > 1 then string.format("%d / %d XP", into, need) else ""
		local left = view and view.endsIn
		local season = BattlePassConfig.Season
		local ends = if left == nil then string.format(if PHONE then "%d DAYS LONG" else "ENDS %d DAYS AFTER RELEASE", season.days)
			elseif left <= 0 then "SEASON OVER"
			elseif left < 86400 then string.format("ENDS IN %d HOURS", math.ceil(left / 3600))
			else string.format("ENDS IN %d DAYS", math.ceil(left / 86400))
		seasonEnds.Text = if PHONE then string.format("SEASON %d  ·  %s", season.number, ends) else ends
		if animate then
			barFill.Size = UDim2.fromScale(0, 1)
			tween(barFill, 0.6, { Size = UDim2.fromScale(amount, 1) }, Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0.2)
		else
			barFill.Size = UDim2.fromScale(amount, 1)
		end
		local notHere = view ~= nil and view.sale == "NotHere" and not premiumOwned
		offerTitle.Text = if premiumOwned then "PREMIUM OWNED" elseif notHere then "PREMIUM" else "GET PREMIUM"
		offerNote.Text = if view and view.owed > 0 then string.format("%d crates wait for room in your INVENTORY", view.owed)
			elseif premiumOwned and view and view.kept > 0 then "One more is kept for next season"
			elseif premiumOwned then "Every premium reward is yours"
			elseif notHere then "Not available for your account" else "Every premium reward"
		lockedTag.Visible = not premiumOwned
		drawSale()
		-- (with no button the words take the whole width: "...is yours" was cut off, Studio 2026-11-28)
		local room = if premiumOwned or notHere then 0 else offerRoom
		offerTitle.Size = UDim2.new(1, room, 0, 36)
		offerNote.Size = UDim2.new(1, room, 0, 26)
	end

	-- HOW TO EARN: a card over the pass with every way to earn pass XP and what today still has.
	local howShade = make("TextButton", { Name = "HowTo", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(),
		BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 30, Parent = screen })
	UIStyle.toTheGlass(howShade)
	local howRows = #BattlePassConfig.XpOrder
	local ROW_H = if PHONE then 50 else 52
	local howCard = make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(760, 84 + howRows * ROW_H + 14), BackgroundColor3 = TILE_DARK,
		BorderSizePixel = 0, ZIndex = 31, Parent = howShade })
	corner(howCard, 14)
	UIFancy.outline(howCard, 3, YELLOW)
	local howScale = make("UIScale", { Parent = howCard })
	local howTitle = label(howCard, "Title", UDim2.fromOffset(28, 16), UDim2.new(1, -110, 0, 52), 38, YELLOW, HEADING, 2)
	howTitle.Text, howTitle.TextXAlignment = "HOW TO EARN PASS XP", Enum.TextXAlignment.Left
	local howClose = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16),
		Size = UDim2.fromOffset(52, 52), BackgroundColor3 = RED, BorderSizePixel = 0, FontFace = HEAVY, TextSize = 30, TextColor3 = WHITE,
		Text = "X", Parent = howCard })
	corner(howClose, 10)
	local howNotes: { [string]: TextLabel } = {}
	for index, id in ipairs(BattlePassConfig.XpOrder) do
		local entry = BattlePassConfig.Xp[id]
		local row = make("Frame", { Name = id, Position = UDim2.fromOffset(18, 80 + (index - 1) * ROW_H), Size = UDim2.new(1, -36, 0, ROW_H - 6),
			BackgroundColor3 = Color3.fromRGB(38, 41, 58), BorderSizePixel = 0, Parent = howCard })
		corner(row, 8)
		local amount = label(row, "Xp", UDim2.fromOffset(12, 0), UDim2.new(0, 116, 1, 0), 26, YELLOW, HEAVY)
		amount.Text, amount.TextXAlignment = string.format("+%d XP", entry.xp), Enum.TextXAlignment.Left
		local words = label(row, "Words", UDim2.fromOffset(136, 0), UDim2.new(1, -330, 1, 0), 24, WHITE, BOLD)
		words.Text, words.TextXAlignment = entry.words, Enum.TextXAlignment.Left
		local note = label(row, "Note", UDim2.new(1, -192, 0, 0), UDim2.new(0, 180, 1, 0), 22, GREEN, HEAVY)
		note.TextXAlignment = Enum.TextXAlignment.Right
		howNotes[id] = note
	end
	local function fitHow()
		local camera = workspace.CurrentCamera
		if camera then
			local space = camera.ViewportSize
			howScale.Scale = math.clamp(math.min(space.X / 800, (space.Y - 40) / howCard.Size.Y.Offset), 0.3, 1.1)
		end
	end
	local function showHow(on: boolean)
		howShade.Visible = on
		if on then
			fitHow()
			howNotes.FirstMeet.Text = if view and view.metToday then "DONE TODAY" else ""
			local cap = BattlePassConfig.Xp.TrainMinute.cap or 0
			howNotes.TrainMinute.Text = string.format("%d / %d TODAY", if view then view.trainXp else 0, cap)
			play(clapSound)
		end
	end
	howButton.Activated:Connect(function()
		showHow(true)
	end)
	Gamepad.onBack(howClose, function()
		showHow(false)
	end)
	howClose.Activated:Connect(function()
		showHow(false)
	end)
	howShade.Activated:Connect(function()
		showHow(false)
	end)

	-- ---------------------------------------------------------------- the server's view, and claiming
	local remotes: BattlePassRemotes.RemoteSet? = nil
	local function setView(fresh: any)
		if typeof(fresh) ~= "table" then
			return
		end
		view = fresh
		level, xp, premiumOwned = fresh.level, fresh.xp, fresh.premium
		HudBar.setBadge("Pass", fresh.waiting)
		if screen.Visible then
			drawTop(false)
			drawPage(false)
			showClaim()
		end
		local told = BattlePassMenu.onView
		if told then
			told()
		end
	end
	local PROBLEMS: { [string]: string } = {
		Full = "Your inventory is full. Open or use some items first, then claim it.",
		NeedsPremium = "That one needs the premium pass.",
		NotReached = "You haven't reached that level yet.",
		NotReady = "That reward is still being made.",
		Busy = "One moment, then try again.",
	}
	-- "BELT CRATE, SINGLET CRATE" for the crates in a claim's grants, or nil.
	local function cratesIn(grants: any): string?
		local names = {}
		for _, grant in ipairs(if typeof(grants) == "table" then grants else {}) do
			if grant.kind == "Crate" then
				local season = PlateDesignConfig.crate(grant.crate)
				if season then
					table.insert(names, season.name)
				end
				for _, crate in ipairs(GearStatsConfig.Crates) do
					if crate.id == grant.crate then
						table.insert(names, crate.name)
					end
				end
			end
		end
		if #names > 1 and names[1] == names[#names] then
			return string.format("%s x%d", names[1], #names)
		end
		return if #names > 0 then table.concat(names, " and ") else nil
	end
	local asking = false
	-- Asks once at a time; whatever happens the buttons work again after it.
	local function ask(remote: RemoteFunction?, ...: any): any
		if remote == nil or asking then
			return nil
		end
		asking = true
		local ok, answer = pcall(remote.InvokeServer, remote, ...)
		asking = false
		return if ok and typeof(answer) == "table" then answer else nil
	end
	-- For the STORE: asks the server again (its answer to "may this player buy premium?" can come late, or not the first time).
	function BattlePassMenu.refresh()
		setView(ask(remotes and remotes.get))
	end
	function buyPass(kind: string): string
		local set = remotes
		if set == nil then
			return "Busy"
		end
		local ok, answer = pcall(set.buy.InvokeServer, set.buy, kind)
		return if ok and typeof(answer) == "string" then answer else "NoAnswer"
	end
	local function celebrate(key: string)
		local tile = rows:FindFirstChild(key)
		if tile and tile:IsA("GuiObject") then
			UIMotion.pop(tile, 0, 0.8)
			UIMotion.sparkle(tile, UDim2.fromScale(0.5, 0.45), 8, YELLOW)
		end
	end
	function claimTile(tier: number, premium: boolean)
		local track = if premium then "Premium" else "Free"
		local reward = BattlePassConfig.reward(track, tier)
		local answer = ask(remotes and remotes.claim, track, tier)
		if answer == nil or reward == nil then
			return
		end
		setView(answer.view)
		if answer.outcome == "Claimed" then
			play(claimSound)
			celebrate((if premium then "P" else "F") .. tier)
			local crates = cratesIn(answer.got)
			say(if crates then crates .. (if (reward.count or 1) > 1 then " are" else " is") .. " in your INVENTORY. Open it there!"
				elseif reward.kind == "Title" then "New title: " .. BattlePassConfig.titleName(reward) .. ". Pick it on the RANKS screen."
				elseif reward.kind == "CookSkip" then "COOK SKIP added. Use it at W Chews."
				else "+" .. BattlePassConfig.describe(reward))
		elseif PROBLEMS[answer.outcome] then
			say(PROBLEMS[answer.outcome])
		end
	end
	function claimPicked()
		if selected then
			claimTile(selected.tier, selected.premium)
		end
	end
	function claimEverything()
		local ready: { string } = {}
		for _, tile in ipairs(rows:GetChildren()) do
			local tier = tonumber(string.sub(tile.Name, 2))
			if tile:IsA("TextButton") and tier and stateOf(tier, string.sub(tile.Name, 1, 1) == "P") == "Claim" then
				table.insert(ready, tile.Name)
			end
		end
		local answer = ask(remotes and remotes.claimAll)
		if answer == nil then
			return
		end
		setView(answer.view)
		local count = tonumber(answer.count) or 0
		if count > 0 then
			play(claimSound)
			for _, key in ipairs(ready) do
				celebrate(key)
			end
		end
		say(if answer.outcome == "Full" then string.format("%d claimed. %s", count, PROBLEMS.Full)
			elseif count == 0 and PROBLEMS[answer.outcome] then PROBLEMS[answer.outcome]
			elseif count > 0 then string.format("%d REWARD%s CLAIMED! Crates are in your INVENTORY.", count, if count == 1 then "" else "S")
			else "Nothing to claim yet.")
	end

	-- ---------------------------------------------------------------- A NEW LEVEL: one small card at the top, a few seconds
	-- (it waits for the end of a turn, a lift, a talk or a scene; levels reached meanwhile share the one card)
	local card = make("TextButton", { Name = "LevelCard", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -140),
		Size = UDim2.fromOffset(430, 92), BackgroundColor3 = TILE_DARK, BorderSizePixel = 0, Text = "", AutoButtonColor = false,
		Visible = false, Parent = gui })
	corner(card, 12)
	UIFancy.outline(card, 3, YELLOW)
	local cardScale = make("UIScale", { Parent = card })
	make("ImageLabel", { Name = "Belt", BackgroundTransparency = 1, Image = BattlePassConfig.Icons.PremiumBadge,
		Position = UDim2.fromOffset(10, 6), Size = UDim2.fromOffset(92, 80), ScaleType = Enum.ScaleType.Fit, Parent = card })
	local cardTitle = label(card, "Title", UDim2.fromOffset(112, 10), UDim2.new(1, -124, 0, 40), 32, YELLOW, HEADING, 2)
	local cardWords = label(card, "Words", UDim2.fromOffset(112, 50), UDim2.new(1, -124, 0, 30), 22, WHITE, BOLD)
	for _, text in ipairs({ cardTitle, cardWords }) do
		text.TextXAlignment = Enum.TextXAlignment.Left
		fit(text, text.TextSize)
	end
	local cardUp = false
	RankMoment.addBlocker(function()
		return card.Visible
	end)
	local newLevel: number? = nil
	local function levelCard(reached: number)
		newLevel = reached
		if cardUp then
			return
		end
		cardUp = true
		task.spawn(function()
			-- (and for a rank or title moment, which stands in the same place: Studio 2026-12-28)
			while MenuKeys.screenBusy() or MenuKeys.menuOpen() or RankMoment.waiting() do
				task.wait(0.5)
			end
			local now = newLevel or reached
			newLevel = nil
			local top = BattlePassConfig.Tiers
			cardTitle.Text = if now > top then string.format("PASS BONUS %d", now - top) else string.format("PASS LEVEL %d", now)
			local waiting = if view then view.waiting else 0
			cardWords.Text = if waiting == 0 then "Keep lifting for the next reward"
				elseif waiting == 1 then "1 reward to claim" else string.format("%d rewards to claim", waiting)
			cardScale.Scale = UIStyle.screenScale()
			card.Position = UDim2.new(0.5, 0, 0, -140)
			card.Visible = true
			tween(card, 0.35, { Position = UDim2.new(0.5, 0, 0, if PHONE then 14 else 70) }, Enum.EasingStyle.Back)
			play(clankSound)
			local until_ = os.clock() + 4
			while os.clock() < until_ and not MenuKeys.screenBusy() and not screen.Visible do
				task.wait(0.1)
			end
			local out = tween(card, 0.25, { Position = UDim2.new(0.5, 0, 0, -140) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			out.Completed:Wait()
			card.Visible = false
			cardUp = false
			if newLevel then
				levelCard(newLevel)
			end
		end)
	end

	-- (the dashboard's battle pass funnel: only players who could buy premium count, World/GameFunnels)
	local opened = 0 -- (counts openings: the tips of an earlier one stop, instead of flickering over the new ones)
	local function open()
		fitScreen()
		-- the page with the first reward to claim, else the one with the next level
		local first = level + 1
		for tier = 1, level do
			if stateOf(tier, false) == "Claim" or stateOf(tier, true) == "Claim" then
				first = tier
				break
			end
		end
		first = math.clamp(first, 1, BattlePassConfig.Tiers)
		pageIndex = math.clamp((first - 1) // PER_PAGE, 0, pages - 1)
		screen.Visible = true
		if view and view.sale == "Open" and not view.premium then
			tellFunnel(FunnelConfig.ScreenSteps.PassOpened)
		end
		UIScreen.took(screen)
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
		showPreview(first, not (BattlePassConfig.Track[first].free and stateOf(first, false) == "Claim"), true)
		play(clapSound)
		-- the ways to earn pass XP go by in the bubble; a fresh view, in case one was missed
		opened += 1
		local thisOpening = opened
		task.spawn(function()
			local fresh = ask(remotes and remotes.get)
			if fresh then
				setView(fresh)
			end
			local index = 1
			while screen.Visible and opened == thisOpening do
				bubbleText.Text = tip(index)
				bubbleText.TextTransparency = 1
				tween(bubbleText, 0.25, { TextTransparency = 0 })
				index += 1
				task.wait(3.5)
			end
		end)
	end

	function BattlePassMenu.close()
		screen.Visible = false
	end
	-- (another full menu opening shuts it the same way: UIScreen.took)
	screen:GetPropertyChangedSignal("Visible"):Connect(function()
		-- (E turns the page here: it must not also talk to whoever stands behind the screen)
		PromptController.hide("Menu Pass", screen.Visible)
		if screen.Visible then
			return
		end
		howShade.Visible = false
		CrateInside.hide()
		PremiumOffer.close()
		stepAside(false)
		if blur then
			blur:Destroy()
			blur = nil
		end
	end)
	card.Activated:Connect(function()
		if not screen.Visible then
			open()
		end
	end)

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

	gui.Parent = player:WaitForChild("PlayerGui")

	local set = BattlePassRemotes.waitForClient(ReplicatedStorage)
	remotes = set
	set.changed.OnClientEvent:Connect(function(fresh: any, news: any)
		setView(fresh)
		if typeof(news) == "table" and typeof(news.bought) == "string" and view then
			-- (paid: its own big moment, and no level card on top of it)
			if news.bought == "Kept" then
				PremiumOffer.close()
				say("You have premium already, so this one is kept for the next season.")
			else
				PremiumOffer.celebrate(news.bought, view)
			end
			return
		end
		if typeof(news) == "table" and typeof(news.after) == "number" and typeof(news.before) == "number"
			and news.after > news.before then
			-- (without premium the levels past the last one give nothing)
			if news.after <= BattlePassConfig.Tiers or premiumOwned then
				levelCard(news.after)
			end
		end
	end)
	-- The first view, once the save is there (for the count on the PASS button).
	while view == nil do
		setView(ask(set.get))
		if view == nil then
			task.wait(2)
		end
	end
end

function BattlePassMenu.close() end

return BattlePassMenu
