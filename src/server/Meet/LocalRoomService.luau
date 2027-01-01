--!strict
--[[
	LocalRoomService
	Server / Meet

	The Local & Regional meet ROOM's join zones (GAME_DESIGN §46, user 2026-12-11; LocalRoomConfig). Players walk onto
	a zone's floor and are sat on its next free seat; the first one seated is the zone's HOST. The host can START the
	meet at any time (alone too: computer lifters fill it to 4), KICK a seated player (kept out of that zone for a minute)
	and INVITE friends (a Roblox invite on their own screen). If the host never starts, the zone starts by itself
	StartSeconds after its first player sat down. At the start LocalMeetService.startZoneMeet takes the seated players
	into a free meet hall and the zone RESETS at once (a fresh level roll: about 1 in 4 rounds Regional), so the next
	players can sit straight down. While every hall is busy the zone keeps its players seated and says so.

	Each zone's SCREEN on the back wall shows its meet (Local / Regional), how full it is, the timer, who is seated
	(HOST tag) and the meet's REWARDS (user 2026-12-12: "when players are ... waiting for a meet to start have the
	rewards be on screens"). Seated players also get their zone on their own screen (LocalRoomController: START, KICK,
	INVITE, LEAVE). The server decides everything; clients only ask.

	THE STATE JOIN ZONE (user 2026-12-17: "It should be in the State stadium", a whole different building from the Local
	room): ONE zone of 40 seats on the State arena's floor in front of the main stand, there between meets
	(StateArenaVenue). Walking into it signs a qualified player up for the next State meet (LocalMeetService.stateSignUp:
	ladder points, sign-ups open, weigh-in); walking out takes the name off. No host, START or KICK: StateReleaseSeconds
	before the State timer runs out (or when the floor is cleared for the meet) the players in it are let go, still
	signed up, and the State start makes them its lifters. Its screen shows the State timer, who is seated and the State
	rewards (a glowing trophy for the winner).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LocalRoomConfig = require(ConfigFolder:WaitForChild("LocalRoomConfig"))
local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetLevelConfig = require(ConfigFolder:WaitForChild("MeetLevelConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local LocalRoomRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalRoomRemotes"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))

local BattlePassConfig = require(ConfigFolder:WaitForChild("BattlePassConfig"))
local LocalRoomVenue = require(script.Parent:WaitForChild("LocalRoomVenue"))
local StateArenaVenue = require(script.Parent:WaitForChild("StateArenaVenue"))
local LocalMeetService = require(script.Parent:WaitForChild("LocalMeetService"))
local LiftAttemptService = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))
local SafeArrival = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SafeArrival"))

local LocalRoomService = {}

local IS_STUDIO = RunService:IsStudio()
local MOCK_MEET_ATTRIBUTE = "MockMeetSlot"
local STREAM_TIMEOUT_SECONDS = 4

type ZoneScreen = {
	-- (the rewards as picture tiles, user 2026-12-13: "it needs to be like seen like the items, not just letters"; redrawn
	-- only when the zone's level changes)
	rewardsHolder: Frame,
	rewardsLevel: string?,
	-- the countdown floating over the board (user 2026-12-13: "make the timer float in the air so players know when
	-- something starts")
	float: TextLabel?,
	title: TextLabel,
	level: TextLabel,
	levelPill: Frame,
	count: TextLabel,
	status: TextLabel,
	names: { TextLabel },
	accent: { GuiObject },
}

type Zone = {
	parts: LocalRoomVenue.Zone,
	-- The State join zone (user 2026-12-17): standing in it = on the State list, no host, starts on the State timer.
	state: boolean,
	-- Counts up each time the zone resets for its next meet (an invite is only good for the round it was sent in).
	round: number,
	players: { Player },
	seatOf: { [Player]: Seat },
	firstSitAt: number?,
	level: string,
	kicked: { [number]: number },
	waitingForHall: boolean,
	screen: ZoneScreen?,
}

local started = false
local room: LocalRoomVenue.Room? = nil
local zones: { Zone } = {}
local zoneOf: { [Player]: Zone } = {}
local leftAt: { [Player]: number } = {}
-- A player out of a zone must step off its floor before it seats them again (Studio 2026-12-12: LEAVE left them standing
-- on the floor and 4 seconds later they were sat back down).
local stepOff: { [Player]: Zone } = {}
local cameFrom: { [Player]: CFrame } = {}
local lastPress: { [Player]: number } = {}
local remotes: LocalRoomRemotes.RemoteSet? = nil
local levelRandom = Random.new()

local function now(): number
	return Workspace:GetServerTimeNow()
end

local function startSeconds(): number
	return if IS_STUDIO then LocalRoomConfig.StudioStartSeconds else LocalRoomConfig.StartSeconds
end

local function bodyOf(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if character and humanoid and root and humanoid.Health > 0 then
		return character, humanoid, root
	end
	return nil, nil, nil
end

local function inside(position: Vector3, low: Vector3, high: Vector3): boolean
	return position.X >= low.X and position.X <= high.X and position.Y >= low.Y and position.Y <= high.Y
		and position.Z >= low.Z and position.Z <= high.Z
end

local function pressAllowed(player: Player): boolean
	local t = os.clock()
	if t - (lastPress[player] or -math.huge) < LocalRoomConfig.PressSeconds then
		return false
	end
	lastPress[player] = t
	return true
end

-- How many seats a zone has (Local 8, State 40).
local function seatCount(zone: Zone): number
	return #zone.parts.seats
end

local function clock(seconds: number): string
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function rollLevel(): string
	local forced = if IS_STUDIO then Workspace:GetAttribute("ForceMeetLevel") else nil
	if forced == "Local" or forced == "Regional" then
		return forced
	end
	local level = MeetLevelConfig.roll(levelRandom:NextNumber())
	return if level == "Regional" then "Regional" else "Local"
end

-- ---------------------------------------------------------------- the zone screens

local SCREEN_BG_TOP = Color3.fromRGB(44, 30, 78)
local SCREEN_BG_BOTTOM = Color3.fromRGB(14, 10, 28)
local WHITE = Color3.fromRGB(250, 250, 252)
local MUTED = Color3.fromRGB(196, 190, 218)
local INK = Color3.fromRGB(10, 8, 18)
local HEAVY = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
local BOLD = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)

local function label(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, colour: Color3,
	font: Font): TextLabel
	local text = Instance.new("TextLabel")
	text.Name = name
	text.BackgroundTransparency = 1
	text.Position = position
	text.Size = size
	text.FontFace = font
	text.TextSize = textSize
	text.TextColor3 = colour
	text.TextXAlignment = Enum.TextXAlignment.Left
	text.Text = ""
	text.Parent = parent
	return text
end

local function corner(target: GuiObject, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = target
end

-- The countdown floating in the air just over the zone's board, seen from the doors: "MEET n" and what happens next, one
-- big outlined line (like the buildings' floating names). Over the boards there are only about 4 studs before the roof
-- beams (Studio 2026-12-13: a taller sign with a tag ran into them), so it is one line FLOAT_H tall.
local FLOAT_ABOVE_BOARD = 0.3
local FLOAT_W, FLOAT_H = 24, 3.4
local function buildFloat(zone: Zone): TextLabel?
	local part = zone.parts.screen
	if part == nil then
		return nil
	end
	local frame = part:FindFirstAncestorOfClass("Model")
	local top = if frame then frame:GetBoundingBox().Position.Y + frame:GetExtentsSize().Y / 2
		else part.Position.Y + part.Size.Y / 2
	local anchor = Instance.new("Part")
	anchor.Name = "Zone" .. zone.parts.index .. "_TimerAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(1, 1, 1)
	-- (a little in front of the board, toward the doors: the board faces -Z)
	-- (2 studs out in front of the board: the Local room's boards face -Z, the State arena's faces the main stand's way)
	local front = part.CFrame:VectorToWorldSpace(Vector3.FromNormalId(zone.parts.screenFace))
	front = Vector3.new(front.X, 0, front.Z).Unit
	anchor.Position = Vector3.new(part.Position.X, top + FLOAT_ABOVE_BOARD + FLOAT_H / 2, part.Position.Z) + front * 2
	anchor.Parent = part.Parent
	local gui = Instance.new("BillboardGui")
	gui.Name = "ZoneTimer"
	gui.Size = UDim2.fromScale(FLOAT_W, FLOAT_H)
	gui.LightInfluence = 0
	gui.Brightness = 1.3
	gui.MaxDistance = 260
	gui.Adornee = anchor
	gui.Parent = anchor
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
	text.TextScaled = true
	text.RichText = true
	text.TextColor3 = WHITE
	text.Text = ""
	text.Parent = gui
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 4
	outline.Transparency = 0.1
	outline.Parent = text
	return text
end

-- The pictures in the rewards list: already uploaded (the battle pass's coins, the menu bar's trophy and lights board,
-- art/ui/hudbar/hud_bar_icons.json).
local REWARD_PICTURES = {
	coins = BattlePassConfig.Icons.Coins,
	trophy = "rbxassetid://95632793186163", -- (HudRanks)
	lights = "rbxassetid://106990624717305", -- (HudMeets: three white lights, a 9 for 9)
}
local GOLD = Color3.fromRGB(250, 206, 36)
local STAT_GREEN = Color3.fromRGB(110, 226, 96)
local MEDAL_GOLD = Color3.fromRGB(250, 206, 36)
local DRIPSTONE_COLOURS = { Color3.fromRGB(64, 224, 208), Color3.fromRGB(122, 70, 230) }

-- Meets whose winner is handed a TROPHY on the podium (MeetCeremony: State and Nationals). Local and Regional only give
-- medals (user 2026-12-17: "local meets dont have trophies").
local function hasTrophy(levelId: string): boolean
	return levelId == "State" or levelId == "Nationals"
end

-- One ITEM tile (user 2026-12-17: the tiles are only the rare drop, the DripStone and the title): a drawn picture, the
-- item's name and a small caption under it, like an item card.
local TILE_W, TILE_H, TILE_GAP = 91, 152, 8
local function rewardTile(parent: Instance, column: number, value: string, caption: string, dim: boolean,
	draw: (holder: Frame) -> ())
	local tile = Instance.new("Frame")
	tile.Name = "Tile_" .. value
	tile.Position = UDim2.fromOffset((column - 1) * (TILE_W + TILE_GAP), 0)
	tile.Size = UDim2.fromOffset(TILE_W, TILE_H)
	tile.BackgroundColor3 = Color3.fromRGB(34, 24, 62)
	tile.BackgroundTransparency = if dim then 0.5 else 0.1
	tile.BorderSizePixel = 0
	tile.Parent = parent
	corner(tile, 14)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 2
	edge.Color = if dim then Color3.fromRGB(80, 70, 110) else Color3.fromRGB(120, 100, 180)
	edge.Parent = tile
	local holder = Instance.new("Frame")
	holder.Name = "Picture"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0)
	holder.Position = UDim2.new(0.5, 0, 0, 8)
	holder.Size = UDim2.fromOffset(108, 84)
	holder.ClipsDescendants = false
	holder.Parent = tile
	local fit = Instance.new("UIScale") -- (the pictures are drawn for a tile of 124)
	fit.Scale = 0.8
	fit.Parent = holder
	draw(holder)
	local big = label(tile, "Value", UDim2.fromOffset(6, 96), UDim2.new(1, -12, 0, 26), 24, if dim then MUTED else WHITE,
		HEAVY)
	big.TextXAlignment = Enum.TextXAlignment.Center
	big.Text = value
	big.TextScaled = true
	local small = label(tile, "Caption", UDim2.fromOffset(6, 124), UDim2.new(1, -12, 0, 20), 18, if dim then MUTED else GOLD,
		BOLD)
	small.TextXAlignment = Enum.TextXAlignment.Center
	small.Text = caption
	small.TextScaled = true
end

-- The rare drop's picture: just a big "??" (user 2026-12-17: "make the icon for the squat suit just a ??"), so players
-- know something rare can drop without being told what.
local function drawMystery(holder: Frame)
	local marks = label(holder, "Mystery", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 72, GOLD, HEAVY)
	marks.TextXAlignment = Enum.TextXAlignment.Center
	marks.Text = "??"
	local outline = Instance.new("UIStroke")
	outline.Color = INK
	outline.Thickness = 4
	outline.Parent = marks
end

-- A plain DripStone square (user 2026-12-17: "make a square for dripstone, we will update icon later when we have the
-- actual dripstone item"): a rounded square in teal to violet with a white rim.
local function drawDripStone(holder: Frame, dim: boolean)
	local stone = Instance.new("Frame")
	stone.Name = "DripStone"
	stone.AnchorPoint = Vector2.new(0.5, 0.5)
	stone.Position = UDim2.fromScale(0.5, 0.5)
	stone.Size = UDim2.fromOffset(66, 66)
	stone.BorderSizePixel = 0
	stone.BackgroundColor3 = WHITE
	stone.BackgroundTransparency = if dim then 0.5 else 0
	stone.Parent = holder
	corner(stone, 14)
	local colour = Instance.new("UIGradient")
	colour.Rotation = 45
	colour.Color = ColorSequence.new(DRIPSTONE_COLOURS[1], DRIPSTONE_COLOURS[2])
	colour.Parent = stone
	local rim = Instance.new("UIStroke")
	rim.Thickness = 3
	rim.Color = WHITE
	rim.Transparency = if dim then 0.6 else 0.1
	rim.Parent = stone
end

-- The stats' picture: three green bars, each taller than the last, with an arrow up (user 2026-12-28: "letting players know much
-- stats you get not just coins and the possible drops").
local function drawStats(holder: Frame)
	for i = 1, 3 do
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. i
		bar.AnchorPoint = Vector2.new(0, 1)
		bar.Position = UDim2.new(0.5, -44 + (i - 1) * 31, 1, 0)
		bar.Size = UDim2.fromOffset(26, 16 + i * 18)
		bar.BackgroundColor3 = STAT_GREEN
		bar.BorderSizePixel = 0
		bar.Parent = holder
		corner(bar, 5)
		local rim = Instance.new("UIStroke")
		rim.Thickness = 2.5
		rim.Color = INK
		rim.Parent = bar
	end
end

-- One line of the rewards LIST under the tiles (user 2026-12-17: coins, the 9 for 9, medals and the trophy "just have it
-- listed"): a small picture (or `draw`), what earns it on the left, what you get on the right.
local ROW_H = 26
local function rewardRow(parent: Instance, index: number, top: number, picture: string?, what: string, get: string,
	colour: Color3?, draw: ((holder: Frame) -> ())?)
	local row = Instance.new("Frame")
	row.Name = "Row_" .. what
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, top + (index - 1) * ROW_H)
	row.Size = UDim2.new(1, 0, 0, ROW_H)
	row.Parent = parent
	local icon = Instance.new("Frame")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Position = UDim2.fromOffset(4, 2)
	icon.Size = UDim2.fromOffset(26, 26)
	icon.Parent = row
	local fit = Instance.new("UIScale")
	fit.Scale = 0.88
	fit.Parent = icon
	if picture then
		local image = Instance.new("ImageLabel")
		image.Name = "Image"
		image.BackgroundTransparency = 1
		image.Size = UDim2.fromScale(1, 1)
		image.ScaleType = Enum.ScaleType.Fit
		image.Image = picture
		image.Parent = icon
	elseif draw then
		draw(icon)
	end
	local left = label(row, "What", UDim2.fromOffset(36, 0), UDim2.new(0.5, -36, 1, 0), 20, MUTED, BOLD)
	left.Text = what
	local right = label(row, "Get", UDim2.new(0.5, 0, 0, 0), UDim2.new(0.5, -6, 1, 0), 20, colour or WHITE, HEAVY)
	right.TextXAlignment = Enum.TextXAlignment.Right
	right.Text = get
	return row
end

-- A small gold medal on its red ribbon: the medal row's picture.
local function drawMedal(holder: Frame)
	local ribbon = Instance.new("Frame")
	ribbon.Name = "Ribbon"
	ribbon.BorderSizePixel = 0
	ribbon.BackgroundColor3 = Color3.fromRGB(196, 30, 40)
	ribbon.Position = UDim2.fromOffset(9, 0)
	ribbon.Size = UDim2.fromOffset(8, 12)
	ribbon.Parent = holder
	local disc = Instance.new("Frame")
	disc.Name = "Medal"
	disc.BorderSizePixel = 0
	disc.BackgroundColor3 = MEDAL_GOLD
	disc.Position = UDim2.fromOffset(3, 8)
	disc.Size = UDim2.fromOffset(20, 20)
	disc.Parent = holder
	corner(disc, 10)
	local rim = Instance.new("UIStroke")
	rim.Thickness = 2
	rim.Color = INK
	rim.Transparency = 0.4
	rim.Parent = disc
end

-- A small white ladder: the ladder points row's picture (not the menu's trophy: Local meets have no trophies).
local function drawLadder(holder: Frame)
	for side = 0, 1 do
		local rail = Instance.new("Frame")
		rail.Name = "Rail" .. side
		rail.BorderSizePixel = 0
		rail.BackgroundColor3 = WHITE
		rail.Position = UDim2.fromOffset(5 + side * 13, 0)
		rail.Size = UDim2.fromOffset(3, 26)
		rail.Parent = holder
	end
	for rung = 0, 3 do
		local step = Instance.new("Frame")
		step.Name = "Rung" .. rung
		step.BorderSizePixel = 0
		step.BackgroundColor3 = WHITE
		step.Position = UDim2.fromOffset(5, 3 + rung * 6)
		step.Size = UDim2.fromOffset(16, 3)
		step.Parent = holder
	end
end

-- The trophy row's picture at a meet with trophies (user 2026-12-17: "a cool little Icon maby it glows"): the trophy with
-- a soft gold glow behind it (a native UIShadow, the UI kit's glow).
local function drawGlowingTrophy(holder: Frame)
	local glow = Instance.new("Frame")
	glow.Name = "Glow"
	glow.AnchorPoint = Vector2.new(0.5, 0.5)
	glow.Position = UDim2.fromScale(0.5, 0.5)
	glow.Size = UDim2.fromOffset(18, 18)
	glow.BackgroundColor3 = GOLD
	glow.BackgroundTransparency = 0.35
	glow.BorderSizePixel = 0
	glow.Parent = holder
	corner(glow, 9)
	local shadow = Instance.new("UIShadow")
	shadow.Name = "Glow"
	shadow.Color = GOLD
	shadow.Offset = UDim2.fromOffset(0, 0)
	shadow.BlurRadius = UDim.new(0, 16)
	shadow.Parent = glow
	local image = Instance.new("ImageLabel")
	image.Name = "Trophy"
	image.BackgroundTransparency = 1
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromOffset(30, 30)
	image.ScaleType = Enum.ScaleType.Fit
	image.Image = REWARD_PICTURES.trophy
	image.ZIndex = 2
	image.Parent = holder
end

-- A gold name card reading TITLE: the titles' picture (titles are name cards, BattlePassConfig.icon has none).
local function drawTitleCard(holder: Frame, dim: boolean)
	local card = Instance.new("Frame")
	card.Name = "TitleCard"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.55)
	card.Size = UDim2.fromOffset(104, 34)
	card.BorderSizePixel = 0
	card.BackgroundColor3 = if dim then Color3.fromRGB(90, 84, 110) else GOLD
	card.Rotation = -4
	card.Parent = holder
	corner(card, 8)
	local edge = Instance.new("UIStroke")
	edge.Thickness = 3
	edge.Color = INK
	edge.Parent = card
	local word = label(card, "Word", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 22, INK, HEAVY)
	word.TextXAlignment = Enum.TextXAlignment.Center
	word.Text = "TITLE"
end

-- The zone's screen, in the MEET picker's look (deep violet, rounded, bold white type; not the old navy panel).
local function buildScreen(zone: Zone): ZoneScreen?
	local part = zone.parts.screen
	if part == nil then
		return nil
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "ZoneScreen"
	gui.Face = zone.parts.screenFace
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(1200, 520)
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.ZOffset = 1
	local bg = Instance.new("Frame")
	bg.Name = "Background"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = WHITE
	bg.BorderSizePixel = 0
	bg.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new(SCREEN_BG_TOP, SCREEN_BG_BOTTOM)
	gradient.Parent = bg
	local accentBar = Instance.new("Frame")
	accentBar.Name = "AccentBar"
	accentBar.Size = UDim2.new(1, 0, 0, 14)
	accentBar.BorderSizePixel = 0
	accentBar.BackgroundColor3 = LocalRoomConfig.LocalColour
	accentBar.Parent = bg

	local title = label(bg, "Title", UDim2.fromOffset(40, 34), UDim2.fromOffset(360, 80), 72, WHITE, HEAVY)
	title.Text = if zone.state then "STATE" else "MEET " .. zone.parts.index
	local levelPill = Instance.new("Frame")
	levelPill.Name = "LevelPill"
	levelPill.Position = UDim2.fromOffset(40, 122)
	levelPill.Size = UDim2.fromOffset(300, 52)
	levelPill.BackgroundColor3 = LocalRoomConfig.LocalColour
	levelPill.BorderSizePixel = 0
	levelPill.Parent = bg
	corner(levelPill, 14)
	local level = label(levelPill, "Text", UDim2.fromOffset(0, 0), UDim2.fromScale(1, 1), 30, WHITE, HEAVY)
	level.TextXAlignment = Enum.TextXAlignment.Center
	local count = label(bg, "Count", UDim2.fromOffset(40, 196), UDim2.fromOffset(360, 90), 84, WHITE, HEAVY)
	local status = label(bg, "Status", UDim2.fromOffset(40, 292), UDim2.fromOffset(370, 200), 38, MUTED, BOLD)
	status.TextWrapped = true
	status.TextYAlignment = Enum.TextYAlignment.Top

	-- who is in: two columns of four (standing in the zone counts since 2026-12-17: nobody sits, so not "SEATED")
	local listTitle = label(bg, "SeatedTitle", UDim2.fromOffset(430, 40), UDim2.fromOffset(320, 40), 30, MUTED, HEAVY)
	listTitle.Text = "IN THE ZONE"
	-- (eight lines: the State zone's 40 show the first seven and "+n MORE" on the last)
	local names: { TextLabel } = {}
	for i = 1, 8 do
		local column = (i - 1) // 4
		local row = (i - 1) % 4
		local name = label(bg, "Seat" .. i, UDim2.fromOffset(430 + column * 162, 90 + row * 96), UDim2.fromOffset(156, 80), 30,
			WHITE, BOLD)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		table.insert(names, name)
	end

	-- the rewards panel on the right
	local panel = Instance.new("Frame")
	panel.Name = "Rewards"
	panel.Position = UDim2.fromOffset(762, 34)
	panel.Size = UDim2.fromOffset(420, 452)
	panel.BackgroundColor3 = Color3.fromRGB(8, 6, 18)
	panel.BackgroundTransparency = 0.35
	panel.BorderSizePixel = 0
	panel.Parent = bg
	corner(panel, 22)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = LocalRoomConfig.LocalColour
	stroke.Parent = panel
	local rewardsTitle = label(panel, "Title", UDim2.fromOffset(24, 18), UDim2.new(1, -48, 0, 44), 40, WHITE, HEAVY)
	rewardsTitle.Text = "REWARDS"
	local rewards = Instance.new("Frame")
	rewards.Name = "Tiles"
	rewards.BackgroundTransparency = 1
	rewards.Position = UDim2.fromOffset(16, 66)
	rewards.Size = UDim2.new(1, -32, 1, -76)
	rewards.Parent = panel

	gui.Adornee = part
	gui.Parent = part
	return { title = title, level = level, levelPill = levelPill, count = count, status = status, names = names,
		rewardsHolder = rewards, accent = { accentBar, levelPill, stroke :: any }, float = buildFloat(zone) }
end

-- The rewards of a meet at `levelId` on its screen (the same numbers the meet pays: CoinConfig.LocalMeet x the level's
-- pot, MeetLevelConfig.Ladder x the level's ladder multiplier). User 2026-12-17: the tiles are only the ITEMS (rare drop,
-- DripStone, title); coins, the 9 for 9, ladder points, medals and the trophy are a list under them.
local function drawRewards(holder: Frame, levelId: string)
	holder:ClearAllChildren()
	local level = MeetLevelConfig.Levels[levelId]
	local coins = CoinConfig.LocalMeet
	local pot, ladder = level.potMultiplier, level.ladderMultiplier
	local places = MeetLevelConfig.Ladder.PlacePoints
	local finish = MeetLevelConfig.Ladder.FinishPoints
	local bonus = coins.PlaceBonus
	local titles = level.titles == true

	-- the stats first (they are what meets are for: more come from here than from the racks, GAME_DESIGN §37.1), then the items
	rewardTile(holder, 1, "STATS", string.format("%.1fx THE RACKS", ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay / ProgressionConfig.DailyTraining.RackGain), false, drawStats)
	rewardTile(holder, 2, "RARE DROP", "ANY FINISHER", false, drawMystery)
	-- (DripStone is not built yet, GAME_DESIGN §35.12: about 5% for each of the top 3 at Regional and up)
	rewardTile(holder, 3, "DRIPSTONE", "COMING SOON", true, function(picture)
		drawDripStone(picture, true)
	end)
	rewardTile(holder, 4, "TITLE", if titles then "TOP 3" else "REGIONAL+", not titles, function(picture)
		drawTitleCard(picture, not titles)
	end)

	-- the list
	local top = TILE_H + 12
	local index = 0
	local function row(picture: string?, what: string, get: string, colour: Color3?, draw: ((holder: Frame) -> ())?): Frame
		index += 1
		return rewardRow(holder, index, top, picture, what, get, colour, draw)
	end
	-- (its words are longer than the others': the name gets less of the line)
	local stats = row(REWARD_PICTURES.lights, "GOOD LIFTS", "+NUMBER  +TECHNIQUE", STAT_GREEN);
	(stats :: any).What.Size, (stats :: any).Get.Position, (stats :: any).Get.Size = UDim2.new(0.3, -36 + 20, 1, 0), UDim2.fromScale(0.3, 0), UDim2.new(0.7, -6, 1, 0)
	row(REWARD_PICTURES.coins, "FINISH", string.format("+%s coins", CoinConfig.format(coins.FinishBonus * pot)), GOLD)
	row(REWARD_PICTURES.coins, "TOP 3", string.format("+%s / %s / %s coins", CoinConfig.short(bonus[1] * pot), CoinConfig.short(bonus[2] * pot),
		CoinConfig.short(bonus[3] * pot)), GOLD) -- (short: three full numbers don't fit the row)
	row(REWARD_PICTURES.lights, "9 FOR 9", string.format("+%s coins", CoinConfig.format(coins.PerfectBonus * pot)), GOLD)
	if ladder > 0 then
		row(nil, "STATE POINTS", string.format("1ST +%d", (places[1] + finish) * ladder), nil, drawLadder)
	end
	if hasTrophy(levelId) then
		row(nil, "WINNER", "TROPHY", GOLD, drawGlowingTrophy)
		row(nil, "2ND & 3RD", "MEDAL", nil, drawMedal)
	else
		row(nil, "TOP 3", "MEDAL", nil, drawMedal)
	end
	local footer = label(holder, "Footer", UDim2.fromOffset(0, 352), UDim2.new(1, 0, 0, 22), 20, MUTED, BOLD)
	footer.TextXAlignment = Enum.TextXAlignment.Center
	footer.Text = string.format("Full rewards with %d+ players", MeetConfig.OfficialLocalMeetMinimumRealPlayers)
end

local function zoneColour(zone: Zone): Color3
	return if zone.state then LocalRoomConfig.StateColour
		elseif zone.level == "Regional" then LocalRoomConfig.RegionalColour
		else LocalRoomConfig.LocalColour
end

-- The State zone's words: the screen's status lines and the floating line's tail (rich text), from the State timer.
local function stateWords(): (string, string)
	local status = LocalMeetService.stateStatus()
	if status == nil then
		return "The State arena is closed right now.", "<font color=\"#C4BEDA\">CLOSED</font>"
	end
	local t = now()
	if status.running then
		return "A State meet is running now.", "<font color=\"#FACE24\">RUNNING NOW</font>"
	elseif t >= status.closesAt then
		return string.format("Sign-ups are closed.\nStarts in %s", clock(status.nextStartAt - t)),
			string.format("<font color=\"#FACE24\">STARTS IN %s</font>", clock(status.nextStartAt - t))
	end
	return string.format("Starts in %s\nQualified lifters: walk in to sign up", clock(status.nextStartAt - t)),
		string.format("<font color=\"#FACE24\">STARTS IN %s</font>", clock(status.nextStartAt - t))
end

local function drawScreen(zone: Zone)
	local screen = zone.screen
	if screen == nil then
		return
	end
	local regional = zone.level == "Regional"
	local colour = zoneColour(zone)
	screen.level.Text = if zone.state then "STATE MEET  x3" elseif regional then "REGIONAL  x2" else "LOCAL MEET"
	screen.level.TextColor3 = if regional then INK else WHITE
	for _, piece in ipairs(screen.accent) do
		if piece:IsA("UIStroke") then
			(piece :: any).Color = colour
		else
			piece.BackgroundColor3 = colour
		end
	end
	screen.count.Text = string.format("%d / %d", #zone.players, seatCount(zone))
	local stateStatus, stateFloat = "", ""
	if zone.state then
		stateStatus, stateFloat = stateWords()
		screen.status.Text = stateStatus
	elseif zone.waitingForHall then
		screen.status.Text = "Every meet hall is busy. Starting as soon as one is free."
	elseif zone.firstSitAt then
		local seconds = math.max(0, math.ceil(zone.firstSitAt + startSeconds() - now()))
		screen.status.Text = string.format("Starts in %d:%02d\nor when the host starts it", seconds // 60, seconds % 60)
	else
		screen.status.Text = "Walk in to join"
	end
	local shown = #screen.names
	for i, name in ipairs(screen.names) do
		local player = zone.players[i]
		local more = #zone.players - (shown - 1)
		if i == shown and more > 1 then
			-- (State: 40 seats, eight lines: the last one counts the rest)
			name.Text = string.format("+%d MORE", more)
			name.TextColor3 = MUTED
		elseif player then
			local host = i == 1 and not zone.state
			name.Text = if host then player.DisplayName .. "  ★" else player.DisplayName
			name.TextColor3 = if host then LocalRoomConfig.RegionalColour else WHITE
		else
			name.Text = "·"
			name.TextColor3 = Color3.fromRGB(90, 84, 120)
		end
	end
	if screen.rewardsLevel ~= zone.level then
		screen.rewardsLevel = zone.level
		drawRewards(screen.rewardsHolder, zone.level)
	end
	-- the floating countdown over the board
	local float = screen.float
	if float then
		local name = "<font color=\"#FFFFFF\">" .. (if zone.state then "STATE MEET" else "MEET " .. zone.parts.index) .. "</font>"
		local line
		if zone.state then
			line = name .. "  " .. stateFloat
		elseif zone.waitingForHall then
			line = name .. "  <font color=\"#FACE24\">STARTING SOON</font>"
		elseif zone.firstSitAt then
			local seconds = math.max(0, math.ceil(zone.firstSitAt + startSeconds() - now()))
			line = string.format("%s  <font color=\"#FACE24\">STARTS IN %d:%02d</font>", name, seconds // 60, seconds % 60)
		else
			line = name .. "  <font color=\"#C4BEDA\">WALK IN TO JOIN</font>"
		end
		if float.Text ~= line then
			float.Text = line
		end
	end
end

local function paintFloor(zone: Zone)
	local colour = zoneColour(zone)
	for _, part in ipairs(zone.parts.floor) do
		part.Color = colour
	end
end

-- ---------------------------------------------------------------- what each seated player sees

local function viewFor(zone: Zone, player: Player): LocalRoomRemotes.ZoneView
	-- (the panel has eight lines: the State zone sends the first eight names and the full count)
	local seated: { LocalRoomRemotes.Seated } = {}
	for i, other in ipairs(zone.players) do
		if i > 8 then
			break
		end
		table.insert(seated, { userId = other.UserId, name = other.DisplayName, host = i == 1 and not zone.state })
	end
	local level = MeetLevelConfig.Levels[zone.level]
	local startsAt = if zone.firstSitAt then zone.firstSitAt + startSeconds() else nil
	if zone.state then
		local status = LocalMeetService.stateStatus()
		startsAt = if status and not status.running then status.nextStartAt else nil
	end
	return {
		index = zone.parts.index,
		levelLabel = level.label,
		regional = zone.level == "Regional",
		state = zone.state,
		seated = seated,
		seatedCount = #zone.players,
		maxSeats = seatCount(zone),
		startsAt = startsAt,
		youHost = not zone.state and zone.players[1] == player,
		waitingForHall = zone.waitingForHall,
	}
end

local function sendZone(zone: Zone)
	local set = remotes
	if set == nil then
		return
	end
	for _, player in ipairs(zone.players) do
		set.zone:FireClient(player, viewFor(zone, player))
	end
	drawScreen(zone)
end

-- ---------------------------------------------------------------- seating

local function unseat(player: Player, seat: Seat?)
	local _, humanoid = bodyOf(player)
	if seat then
		local weld = seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		seat.Disabled = true
	end
	if humanoid then
		humanoid.Sit = false
	end
end

-- Takes `player` out of their zone: off the seat and (unless `stay`) stood just in front of the zone.
local function leaveZone(player: Player, stay: boolean?)
	local zone = zoneOf[player]
	if zone == nil then
		return
	end
	zoneOf[player] = nil
	local seat = zone.seatOf[player]
	zone.seatOf[player] = nil
	local index = table.find(zone.players, player)
	if index then
		table.remove(zone.players, index)
	end
	leftAt[player] = os.clock()
	stepOff[player] = zone
	if player.Parent then
		player:SetAttribute(LocalRoomConfig.ZoneAttribute, nil)
	end
	if not zone.state then
		unseat(player, seat)
	end
	if not stay then
		local character = bodyOf(player)
		if character then
			-- (a moment after getting up: moved at once, the player's own client put them back where they sat)
			task.delay(0.3, function()
				if character.Parent and zoneOf[player] == nil then
					character:PivotTo(SafeArrival.free(player, zone.parts.outSpot))
				end
			end)
		end
	end
	if #zone.players == 0 then
		zone.firstSitAt = nil
		zone.waitingForHall = false
	end
	-- (getting up in the State zone takes the name off the State list; quiet when they left the game)
	if zone.state then
		LocalMeetService.stateSignOff(player, player.Parent == nil)
	end
	if remotes and player.Parent then
		(remotes :: LocalRoomRemotes.RemoteSet).zone:FireClient(player, nil)
	end
	sendZone(zone)
	LocalMeetService.refreshLobby()
end

local function joinZone(player: Player, zone: Zone)
	local _, humanoid = bodyOf(player)
	if humanoid == nil or #zone.players >= seatCount(zone) then
		return
	end
	-- The State zone: only a player the State list takes may sit (qualified, sign-ups open; the reason why not is told
	-- to them). Not asked again until they step off the zone's floor.
	if zone.state and not LocalMeetService.stateSignUp(player) then
		leftAt[player] = os.clock()
		stepOff[player] = zone
		return
	end
	-- STANDING in a zone counts (user 2026-12-17, State: "instead of forcing players to sit, if they are in the zone they
	-- are counted as in"; then for the Local room: "Yes, Local too"): nobody is sat down, they stay free to move about
	-- inside it; walking out takes them out. The first in a Local zone is its host.
	-- A new player's first meet is their own (user 2026-12-26): straight into a free hall with nobody but their coach, off
	-- whichever floor they step on; the zone and whoever stands in it are not touched.
	if not zone.state and room and player:GetAttribute(TutorialConfig.StepAttribute) == "Meet" then
		leftAt[player] = os.clock() + 12
		if not LocalMeetService.startZoneMeet({ player }, "Local", (room :: any).arrival, true) then
			leftAt[player] = os.clock() + 4
			LocalMeetService.tell(player, "Every meet hall is busy. Yours starts as soon as one is free.")
		end
		return
	end
	zoneOf[player] = zone
	table.insert(zone.players, player)
	if zone.firstSitAt == nil and not zone.state then
		zone.firstSitAt = now()
	end
	player:SetAttribute(LocalRoomConfig.ZoneAttribute, zone.parts.index)
	sendZone(zone)
	LocalMeetService.refreshLobby()
end

-- Whether `player` may be seated now (not lifting, not in a Mock Meet, not just out of a zone, not kicked from it).
local function maySit(player: Player, zone: Zone): boolean
	if os.clock() - (leftAt[player] or -math.huge) < LocalRoomConfig.RejoinSeconds or stepOff[player] == zone then
		return false
	end
	if (zone.kicked[player.UserId] or 0) > os.clock() then
		return false
	end
	-- (the State zone is inside the State arena, a meet venue: its visitors may sit there)
	if player:GetAttribute(MOCK_MEET_ATTRIBUTE) ~= nil
		or (not zone.state and player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil) then
		return false
	end
	if LiftAttemptService.isAttemptActive(player) then
		return false
	end
	return true
end

-- ---------------------------------------------------------------- starting

local function resetZone(zone: Zone)
	zone.round += 1
	zone.players = {}
	zone.seatOf = {}
	zone.firstSitAt = nil
	zone.waitingForHall = false
	zone.level = rollLevel()
	paintFloor(zone)
	drawScreen(zone)
end

local function startZone(zone: Zone)
	local set = room
	if set == nil or #zone.players == 0 then
		return
	end
	if LocalMeetService.freeHalls() <= 0 then
		if not zone.waitingForHall then
			zone.waitingForHall = true
			sendZone(zone)
		end
		return
	end
	local players = table.clone(zone.players)
	local level = zone.level
	-- Off the seats first (a seat's weld would hold them in the room), kept from sitting back down while they are taken
	-- to the hall, then into it; they go back to the room's doors after it, not to the seat they sat on.
	for _, player in ipairs(players) do
		local seat = zone.seatOf[player]
		zoneOf[player] = nil
		leftAt[player] = os.clock() + 12
		if player.Parent then
			player:SetAttribute(LocalRoomConfig.ZoneAttribute, nil)
			if remotes then
				(remotes :: LocalRoomRemotes.RemoteSet).zone:FireClient(player, nil)
			end
		end
		unseat(player, seat)
	end
	resetZone(zone)
	if not LocalMeetService.startZoneMeet(players, level, set.arrival) then
		warn("[LocalRoomService] no free hall after all for a zone's meet")
	end
	LocalMeetService.refreshLobby()
end

-- The State zone, just before the State timer runs out (or when its floor is cleared for a meet): everyone in it is let
-- go where they stand, STILL SIGNED UP, so the State start (LocalMeetService's timetable) can place them as lifters.
local function releaseStateZone(zone: Zone)
	if #zone.players == 0 then
		return
	end
	for _, player in ipairs(table.clone(zone.players)) do
		zoneOf[player] = nil
		leftAt[player] = os.clock() + 12
		if player.Parent then
			player:SetAttribute(LocalRoomConfig.ZoneAttribute, nil)
			if remotes then
				(remotes :: LocalRoomRemotes.RemoteSet).zone:FireClient(player, nil)
			end
		end
	end
	zone.round += 1
	zone.players = {}
	zone.seatOf = {}
	drawScreen(zone)
	LocalMeetService.refreshLobby()
end

-- Whether the State zone stands now (its parts are in the State arena's sign-up folder, there only between meets).
local function zoneStands(zone: Zone): boolean
	local seat = zone.parts.seats[1]
	return seat ~= nil and seat:IsDescendantOf(Workspace)
end

-- ---------------------------------------------------------------- in and out of the room

local function exitPoint(): CFrame?
	local doors = game:GetService("CollectionService"):GetTagged(LocalMeetConfig.EntranceTag)
	local door = doors[1]
	if door and door:IsA("BasePart") then
		-- a few studs out from the Local meet building's doors, facing away from them
		local out = door.CFrame.LookVector
		local at = door.Position + out * 6 + Vector3.yAxis * 3
		return CFrame.lookAt(at, at + out)
	end
	return nil
end

-- Into the room from anywhere (the campus doors, the MEET picker, TeleportService). Returns whether they went.
local function enter(player: Player): (boolean, string?)
	local set = room
	if set == nil then
		return false, "The Local meet room is still being built. Try again in a moment."
	end
	local character, humanoid, root = bodyOf(player)
	if character == nil or humanoid == nil or root == nil or (root.Anchored and not SafeArrival.holding(player)) then
		return false, nil
	end
	if player:GetAttribute(MOCK_MEET_ATTRIBUTE) ~= nil then
		return false, "Leave the Mock Meet first."
	end
	if LiftAttemptService.isAttemptActive(player) then
		return false, "Finish your lift first."
	end
	if not inside(root.Position, set.low, set.high) then
		cameFrom[player] = root.CFrame
	end
	pcall(function()
		player:RequestStreamAroundAsync(set.arrival.Position, STREAM_TIMEOUT_SECONDS)
	end)
	if humanoid.Sit then
		humanoid.Sit = false
	end
	SafeArrival.put(player, character, set.arrival)
	player:SetAttribute(LocalRoomConfig.InRoomAttribute, true)
	return true, nil
end

local function leaveRoom(player: Player)
	leaveZone(player, true)
	local character = bodyOf(player)
	local back = cameFrom[player] or exitPoint()
	cameFrom[player] = nil
	if character and back then
		pcall(function()
			player:RequestStreamAroundAsync(back.Position, STREAM_TIMEOUT_SECONDS)
		end)
		SafeArrival.put(player, character, back)
	end
	player:SetAttribute(LocalRoomConfig.InRoomAttribute, nil)
end

-- ---------------------------------------------------------------- for LocalMeetService (picker, entrance sign)

local function lobbyZones(): { LocalMeetRemotes.ZoneRow }
	local rows: { LocalMeetRemotes.ZoneRow } = {}
	for _, zone in ipairs(zones) do
		if zone.state then
			continue
		end
		local level = MeetLevelConfig.Levels[zone.level]
		table.insert(rows, {
			index = zone.parts.index,
			levelLabel = level.label,
			potMultiplier = level.potMultiplier,
			seated = #zone.players,
			maxSeats = LocalRoomConfig.SeatsPerZone,
			startsAt = if zone.firstSitAt then zone.firstSitAt + startSeconds() else nil,
		})
	end
	return rows
end

local SIGN_WHITE, SIGN_YELLOW = Color3.fromRGB(248, 248, 244), Color3.fromRGB(250, 206, 36)
local function signLines(): ({ string }, { Color3 })
	local lines, colours = {}, {}
	for _, zone in ipairs(zones) do
		if zone.state then
			continue
		end
		local regional = zone.level == "Regional"
		table.insert(lines, string.format("MEET %d  ·  %s%d / %d", zone.parts.index, if regional then "REGIONAL  ·  " else "",
			#zone.players, LocalRoomConfig.SeatsPerZone))
		table.insert(colours, if regional then SIGN_YELLOW else SIGN_WHITE)
	end
	return lines, colours
end

-- ---------------------------------------------------------------- inviting a player in this server

--[[
	INVITE (user 2026-12-17: "I want it where players can directly invite someone in the server list, and the person
	will get it popped up as a ui on screen, something tiny like top left"). A player in a zone picks someone in the server
	(LocalRoomController's list); that player gets a small popup at the top left: who, where, JOIN / no. JOIN takes them
	straight into the zone (standing in it counts them in; for State, the State arena first). The server checks all of
	it: the inviter is in the zone, the other player is free, the zone hasn't started or reset since and has room.
]]
local INVITE_SECONDS = 30
-- One player can't invite the same player again sooner than this.
local INVITE_AGAIN_SECONDS = 10
-- ... nor anyone at all sooner than this after their last invite (no popup spam across the server).
local INVITE_ANY_SECONDS = 2
type Invite = { from: Player, to: Player, zone: Zone, round: number, expiresAt: number }
local invites: { [number]: Invite } = {}
local nextInviteId = 0
local lastInvite: { [Player]: { [Player]: number } } = {}
local lastAnyInvite: { [Player]: number } = {}

local function zoneName(zone: Zone): string
	if zone.state then
		return "the STATE MEET"
	end
	return string.format("MEET %d (%s)", zone.parts.index, if zone.level == "Regional" then "REGIONAL x2" else "LOCAL MEET")
end

-- Why `player` can't be taken into a zone now, or nil when they can.
local function busyWhy(player: Player, zone: Zone): string?
	local _, humanoid = bodyOf(player)
	if humanoid == nil then
		return "isn't ready yet"
	end
	if player:GetAttribute(MOCK_MEET_ATTRIBUTE) ~= nil then
		return "is in a Mock Meet"
	end
	if player:GetAttribute(LocalMeetConfig.PlatformAttribute) ~= nil or LiftAttemptService.isAttemptActive(player) then
		return "is lifting"
	end
	-- (State is for qualified lifters: an invite would only take them there to be refused)
	if zone.state then
		local qualified = LocalMeetService.stateQualified(player)
		if not qualified then
			return "hasn't qualified for State yet"
		end
	end
	-- (in a meet hall: only the State arena itself is fine for the State zone)
	if player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil then
		local _, _, root = bodyOf(player)
		local nearZone = root ~= nil and (root.Position - zone.parts.centre).Magnitude < 200
		if not (zone.state and nearZone) then
			return "is at a meet"
		end
	end
	return nil
end

local function sendInvite(from: Player, toUserId: number)
	local set = remotes
	local zone = zoneOf[from]
	if set == nil then
		return
	end
	if zone == nil then
		LocalMeetService.tell(from, "Stand in a meet zone first, then invite someone to it.")
		return
	end
	local to = Players:GetPlayerByUserId(toUserId)
	if to == nil or to == from then
		return
	end
	if zoneOf[to] == zone then
		LocalMeetService.tell(from, to.DisplayName .. " is already in your zone.")
		return
	end
	local mine = lastInvite[from] or {}
	lastInvite[from] = mine
	if os.clock() - (mine[to] or -math.huge) < INVITE_AGAIN_SECONDS then
		LocalMeetService.tell(from, "You just invited " .. to.DisplayName .. ".")
		return
	end
	if os.clock() - (lastAnyInvite[from] or -math.huge) < INVITE_ANY_SECONDS then
		return
	end
	if #zone.players >= seatCount(zone) then
		LocalMeetService.tell(from, "Your zone is full.")
		return
	end
	if zone.state and not zoneStands(zone) then
		return
	end
	local why = busyWhy(to, zone)
	if why then
		LocalMeetService.tell(from, string.format("%s %s right now.", to.DisplayName, why))
		return
	end
	mine[to] = os.clock()
	lastAnyInvite[from] = os.clock()
	nextInviteId += 1
	local expiresAt = now() + INVITE_SECONDS
	invites[nextInviteId] = { from = from, to = to, zone = zone, round = zone.round, expiresAt = expiresAt }
	set.invited:FireClient(to, { id = nextInviteId, fromName = from.DisplayName,
		where = if zone.state then "STATE MEET" else string.format("MEET %d  ·  %s", zone.parts.index,
			if zone.level == "Regional" then "REGIONAL x2" else "LOCAL MEET"),
		expiresAt = expiresAt })
	LocalMeetService.tell(from, "Invite sent to " .. to.DisplayName .. ".")
end

-- The spot just inside the front of `zone` (in from its out spot, facing in), where an invited player is put.
local function entryOf(zone: Zone): CFrame
	local out = zone.parts.outSpot
	local at = Vector3.new(out.Position.X, out.Position.Y, zone.parts.low.Z + 2.5)
	return CFrame.lookAt(at, at + out.LookVector)
end

local function answerInvite(player: Player, id: number, join: boolean)
	local invite = invites[id]
	if invite == nil or invite.to ~= player then
		return
	end
	invites[id] = nil
	if not join then
		return
	end
	local zone = invite.zone
	if now() > invite.expiresAt then
		LocalMeetService.tell(player, "That invite ran out.")
		return
	end
	if zone.round ~= invite.round then
		LocalMeetService.tell(player, "That meet has already started. Join the next one!")
		return
	end
	if #zone.players >= seatCount(zone) then
		LocalMeetService.tell(player, "That zone is full now.")
		return
	end
	if zone.state and not zoneStands(zone) then
		LocalMeetService.tell(player, "The State meet is running now: the waiting area opens again after it.")
		return
	end
	local why = busyWhy(player, zone)
	if why then
		LocalMeetService.tell(player, "You can't join right now: you " .. (string.gsub(why, "^is ", "are ")) .. ".")
		return
	end
	if zoneOf[player] then
		leaveZone(player, true)
	end
	-- Into the room (or for State the arena) first, then just inside the zone: standing there counts them in.
	if zone.state then
		local _, _, root = bodyOf(player)
		if root == nil or (root.Position - zone.parts.centre).Magnitude >= 200 then
			local went, problem = LocalMeetService.teleportInState(player)
			if not went then
				LocalMeetService.tell(player, problem or "Couldn't take you to the State arena.")
				return
			end
		end
	else
		local went, problem = enter(player)
		if not went then
			LocalMeetService.tell(player, problem or "Couldn't take you to the meet room.")
			return
		end
	end
	local character = bodyOf(player)
	if character then
		leftAt[player] = nil
		stepOff[player] = nil
		SafeArrival.put(player, character, entryOf(zone) * CFrame.new(0, 3, 0))
	end
	if invite.from.Parent then
		LocalMeetService.tell(invite.from, player.DisplayName .. " is joining " .. zoneName(zone) .. ".")
	end
end

-- ---------------------------------------------------------------- start

function LocalRoomService.start()
	if started then
		return
	end
	started = true
	local set = LocalRoomRemotes.createOnServer(ReplicatedStorage)
	remotes = set

	task.spawn(function()
		local built = LocalRoomVenue.build()
		if built == nil then
			warn("[LocalRoomService] the Local meet room could not be built")
			return
		end
		room = built
		local function prompt(parent: BasePart, action: string, object: string, onTrigger: (Player) -> ())
			local made = Instance.new("ProximityPrompt")
			made.ActionText = action
			made.ObjectText = object
			made.HoldDuration = 0.3
			made.MaxActivationDistance = 10
			made.RequiresLineOfSight = false
			made.Parent = parent
			made.Triggered:Connect(onTrigger)
		end
		for _, parts in ipairs(built.zones) do
			local zone: Zone = { parts = parts, state = false, round = 0, players = {}, seatOf = {}, firstSitAt = nil, level = rollLevel(),
				kicked = {}, waitingForHall = false, screen = nil }
			zone.screen = buildScreen(zone)
			paintFloor(zone)
			drawScreen(zone)
			table.insert(zones, zone)
		end
		-- the way out
		prompt(built.exitPoint, "Back to the gym", "Exit", function(player)
			leaveRoom(player)
		end)
		LocalMeetService.setRoom({ enter = enter, lobbyZones = lobbyZones, signLines = signLines })
		print(string.format("[LocalRoomService] the Local meet room is open: %d zones of %d seats", #zones,
			LocalRoomConfig.SeatsPerZone))

		-- THE STATE JOIN ZONE (user 2026-12-17: "It should be in the State stadium"): StateArenaVenue builds it on the
		-- arena's floor; LocalMeetService builds the arena after its halls, so it is picked up when it appears.
		local stateZone: Zone? = nil
		local stateWasUp = false
		local function findStateZone()
			local arena = StateArenaVenue.venue()
			local parts = arena and arena.joinZone
			if parts == nil or stateZone ~= nil then
				return
			end
			local zone: Zone = { parts = parts :: any, state = true, round = 0, players = {}, seatOf = {}, firstSitAt = nil, level = "State",
				kicked = {}, waitingForHall = false, screen = nil }
			zone.screen = buildScreen(zone)
			paintFloor(zone)
			drawScreen(zone)
			table.insert(zones, zone)
			stateZone = zone
			LocalMeetService.setStateZoneOpen()
			print(string.format("[LocalRoomService] the State join zone is open in the State arena: %d seats", #parts.seats))
		end

		local nextScreens = 0
		while true do
			task.wait(LocalRoomConfig.CheckSeconds)
			findStateZone()
			-- The State zone comes and goes with the arena's floor (there between meets). Cleared for a meet: anyone seated is
			-- stood up, still signed up. Back after one: whoever stands on it (lifters just finished) must step off and
			-- walk back on to sign up again.
			if stateZone then
				local up = zoneStands(stateZone)
				if up ~= stateWasUp then
					stateWasUp = up
					if not up then
						releaseStateZone(stateZone)
					else
						for _, player in ipairs(Players:GetPlayers()) do
							local _, _, root = bodyOf(player)
							if root and inside(root.Position, stateZone.parts.low, stateZone.parts.high) then
								stepOff[player] = stateZone
							end
						end
					end
				end
			end
			for _, player in ipairs(Players:GetPlayers()) do
				local character, humanoid, root = bodyOf(player)
				local zone = zoneOf[player]
				if character == nil or humanoid == nil or root == nil then
					if zone then
						leaveZone(player, true)
					end
					continue
				end
				local inRoom = inside(root.Position, built.low, built.high)
				if player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= (if inRoom then true else nil) then
					player:SetAttribute(LocalRoomConfig.InRoomAttribute, if inRoom then true else nil)
				end
				if zone and zone.state then
					-- (State: walked out of the zone, or no longer on the State list: out, standing where they are)
					if not inside(root.Position, zone.parts.low, zone.parts.high) or not LocalMeetService.isStateSignedUp(player) then
						leaveZone(player, true)
					end
				elseif zone then
					-- walked out of the zone (or was moved away): out of it, standing where they are
					if not inside(root.Position, zone.parts.low, zone.parts.high) or not inRoom then
						leaveZone(player, true)
					end
				else
					local off = stepOff[player]
					if off and not inside(root.Position, off.parts.low, off.parts.high) then
						stepOff[player] = nil
					end
					for _, candidate in ipairs(zones) do
						local open = if candidate.state then stateWasUp else inRoom
						if open and inside(root.Position, candidate.parts.low, candidate.parts.high) and maySit(player, candidate) then
							joinZone(player, candidate)
							break
						end
					end
				end
			end
			for _, zone in ipairs(zones) do
				if zone.state then
					-- just before the State timer runs out: stood up, still signed up, for the start to take them
					local status = LocalMeetService.stateStatus()
					if #zone.players > 0 and status and not status.running
						and status.nextStartAt - now() <= LocalRoomConfig.StateReleaseSeconds then
						releaseStateZone(zone)
					end
				elseif #zone.players > 0 and zone.firstSitAt and now() >= zone.firstSitAt + startSeconds() then
					startZone(zone)
				end
			end
			if os.clock() >= nextScreens then
				nextScreens = os.clock() + 0.5
				for _, zone in ipairs(zones) do
					-- (the State screen always counts down to the next State meet)
					if zone.state or zone.firstSitAt or zone.waitingForHall then
						drawScreen(zone)
					end
				end
			end
		end
	end)

	set.start.OnServerEvent:Connect(function(player)
		if not pressAllowed(player) then
			return
		end
		local zone = zoneOf[player]
		if zone and not zone.state and zone.players[1] == player then
			startZone(zone)
		end
	end)
	set.kick.OnServerEvent:Connect(function(player, userId: any)
		if not pressAllowed(player) or typeof(userId) ~= "number" or userId == player.UserId then
			return
		end
		local zone = zoneOf[player]
		if zone == nil or zone.state or zone.players[1] ~= player then
			return
		end
		for _, other in ipairs(zone.players) do
			if other.UserId == userId then
				zone.kicked[userId] = os.clock() + LocalRoomConfig.KickedSeconds
				leaveZone(other)
				LocalMeetService.tell(other, string.format("The host took you out of Meet %d.", zone.parts.index))
				break
			end
		end
	end)
	set.leave.OnServerEvent:Connect(function(player)
		if pressAllowed(player) then
			leaveZone(player)
		end
	end)
	set.invitePlayer.OnServerEvent:Connect(function(player, userId: any)
		if pressAllowed(player) and typeof(userId) == "number" and userId == math.floor(userId) then
			sendInvite(player, userId)
		end
	end)
	set.inviteAnswer.OnServerEvent:Connect(function(player, id: any, join: any)
		if typeof(id) == "number" and typeof(join) == "boolean" then
			answerInvite(player, id, join)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		lastInvite[player] = nil
		lastAnyInvite[player] = nil
		for _, theirs in pairs(lastInvite) do
			theirs[player] = nil
		end
		for id, invite in pairs(invites) do
			if invite.from == player or invite.to == player then
				invites[id] = nil
			end
		end
		leaveZone(player, true)
		leftAt[player] = nil
		stepOff[player] = nil
		cameFrom[player] = nil
		lastPress[player] = nil
	end)
end

return LocalRoomService
