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
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LocalRoomConfig = require(ConfigFolder:WaitForChild("LocalRoomConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetLevelConfig = require(ConfigFolder:WaitForChild("MeetLevelConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local LocalRoomRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalRoomRemotes"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))

local LocalRoomVenue = require(script.Parent:WaitForChild("LocalRoomVenue"))
local LocalMeetService = require(script.Parent:WaitForChild("LocalMeetService"))
local LiftAttemptService = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptService"))

local LocalRoomService = {}

local IS_STUDIO = RunService:IsStudio()
local MOCK_MEET_ATTRIBUTE = "MockMeetSlot"
local STREAM_TIMEOUT_SECONDS = 4

type ZoneScreen = {
	title: TextLabel,
	level: TextLabel,
	levelPill: Frame,
	count: TextLabel,
	status: TextLabel,
	names: { TextLabel },
	rewards: TextLabel,
	accent: { GuiObject },
}

type Zone = {
	parts: LocalRoomVenue.Zone,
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
	title.Text = "MEET " .. zone.parts.index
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
	local status = label(bg, "Status", UDim2.fromOffset(40, 292), UDim2.fromOffset(380, 200), 40, MUTED, BOLD)
	status.TextWrapped = true
	status.TextYAlignment = Enum.TextYAlignment.Top

	-- who is seated: two columns of four
	local listTitle = label(bg, "SeatedTitle", UDim2.fromOffset(440, 40), UDim2.fromOffset(380, 40), 30, MUTED, HEAVY)
	listTitle.Text = "SEATED"
	local names: { TextLabel } = {}
	for i = 1, LocalRoomConfig.SeatsPerZone do
		local column = (i - 1) // 4
		local row = (i - 1) % 4
		local name = label(bg, "Seat" .. i, UDim2.fromOffset(440 + column * 190, 90 + row * 96), UDim2.fromOffset(186, 80), 34,
			WHITE, BOLD)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		table.insert(names, name)
	end

	-- the rewards panel on the right
	local panel = Instance.new("Frame")
	panel.Name = "Rewards"
	panel.Position = UDim2.fromOffset(830, 34)
	panel.Size = UDim2.fromOffset(340, 452)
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
	local rewards = label(panel, "Lines", UDim2.fromOffset(24, 70), UDim2.new(1, -48, 1, -84), 31, WHITE, BOLD)
	rewards.TextWrapped = true
	rewards.TextYAlignment = Enum.TextYAlignment.Top
	rewards.LineHeight = 1.15
	rewards.RichText = true

	gui.Adornee = part
	gui.Parent = part
	return { title = title, level = level, levelPill = levelPill, count = count, status = status, names = names,
		rewards = rewards, accent = { accentBar, levelPill, stroke :: any } }
end

-- The rewards of a meet at `levelId`, for its screen (the same numbers the meet pays: CoinConfig.LocalMeet x the level's
-- pot, MeetLevelConfig.Ladder x the level's ladder multiplier).
local function rewardsText(levelId: string): string
	local level = MeetLevelConfig.Levels[levelId]
	local coins = CoinConfig.LocalMeet
	local pot, ladder = level.potMultiplier, level.ladderMultiplier
	local places = MeetLevelConfig.Ladder.PlacePoints
	local finish = MeetLevelConfig.Ladder.FinishPoints
	local lines = {
		string.format("<font color=\"#FACE24\">%d</font> coins to finish", coins.FinishBonus * pot),
		string.format("1st / 2nd / 3rd: +%d / +%d / +%d", coins.PlaceBonus[1] * pot, coins.PlaceBonus[2] * pot,
			coins.PlaceBonus[3] * pot),
		string.format("9/9: +%d coins", coins.PerfectBonus * pot),
		string.format("Ladder: %d / %d / %d pts", (places[1] + finish) * ladder, (places[2] + finish) * ladder,
			(places[3] + finish) * ladder),
	}
	if level.titles then
		table.insert(lines, "<font color=\"#FACE24\">Top 3 earn titles</font>")
	end
	table.insert(lines, string.format("<font color=\"#B4ACCC\">Full rewards with %d+ players</font>",
		MeetConfig.OfficialLocalMeetMinimumRealPlayers))
	return table.concat(lines, "\n")
end

local function drawScreen(zone: Zone)
	local screen = zone.screen
	if screen == nil then
		return
	end
	local regional = zone.level == "Regional"
	local colour = if regional then LocalRoomConfig.RegionalColour else LocalRoomConfig.LocalColour
	screen.level.Text = if regional then "REGIONAL  x2" else "LOCAL MEET"
	screen.level.TextColor3 = if regional then INK else WHITE
	for _, piece in ipairs(screen.accent) do
		if piece:IsA("UIStroke") then
			(piece :: any).Color = colour
		else
			piece.BackgroundColor3 = colour
		end
	end
	screen.count.Text = string.format("%d / %d", #zone.players, LocalRoomConfig.SeatsPerZone)
	if zone.waitingForHall then
		screen.status.Text = "Every meet hall is busy. Starting as soon as one is free."
	elseif zone.firstSitAt then
		local seconds = math.max(0, math.ceil(zone.firstSitAt + startSeconds() - now()))
		screen.status.Text = string.format("Starts in %d:%02d\nor when the host starts it", seconds // 60, seconds % 60)
	else
		screen.status.Text = "Walk in and sit down to join"
	end
	for i, name in ipairs(screen.names) do
		local player = zone.players[i]
		if player then
			name.Text = if i == 1 then player.DisplayName .. "  ★" else player.DisplayName
			name.TextColor3 = if i == 1 then LocalRoomConfig.RegionalColour else WHITE
		else
			name.Text = "·"
			name.TextColor3 = Color3.fromRGB(90, 84, 120)
		end
	end
	screen.rewards.Text = rewardsText(zone.level)
end

local function paintFloor(zone: Zone)
	local colour = if zone.level == "Regional" then LocalRoomConfig.RegionalColour else LocalRoomConfig.LocalColour
	for _, part in ipairs(zone.parts.floor) do
		part.Color = colour
	end
end

-- ---------------------------------------------------------------- what each seated player sees

local function viewFor(zone: Zone, player: Player): LocalRoomRemotes.ZoneView
	local seated: { LocalRoomRemotes.Seated } = {}
	for i, other in ipairs(zone.players) do
		table.insert(seated, { userId = other.UserId, name = other.DisplayName, host = i == 1 })
	end
	local level = MeetLevelConfig.Levels[zone.level]
	return {
		index = zone.parts.index,
		levelLabel = level.label,
		regional = zone.level == "Regional",
		seated = seated,
		maxSeats = LocalRoomConfig.SeatsPerZone,
		startsAt = if zone.firstSitAt then zone.firstSitAt + startSeconds() else nil,
		youHost = zone.players[1] == player,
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
	unseat(player, seat)
	if not stay then
		local character = bodyOf(player)
		if character then
			-- (a moment after getting up: moved at once, the player's own client put them back where they sat)
			task.delay(0.3, function()
				if character.Parent and zoneOf[player] == nil then
					character:PivotTo(zone.parts.outSpot)
				end
			end)
		end
	end
	if #zone.players == 0 then
		zone.firstSitAt = nil
		zone.waitingForHall = false
	end
	if remotes and player.Parent then
		(remotes :: LocalRoomRemotes.RemoteSet).zone:FireClient(player, nil)
	end
	sendZone(zone)
	LocalMeetService.refreshLobby()
end

local function joinZone(player: Player, zone: Zone)
	local _, humanoid = bodyOf(player)
	if humanoid == nil or #zone.players >= LocalRoomConfig.SeatsPerZone then
		return
	end
	local free: Seat? = nil
	for _, seat in ipairs(zone.parts.seats) do
		local taken = false
		for _, other in pairs(zone.seatOf) do
			if other == seat then
				taken = true
			end
		end
		if not taken then
			free = seat
			break
		end
	end
	if free == nil then
		return
	end
	zoneOf[player] = zone
	zone.seatOf[player] = free
	table.insert(zone.players, player)
	if zone.firstSitAt == nil then
		zone.firstSitAt = now()
	end
	player:SetAttribute(LocalRoomConfig.ZoneAttribute, zone.parts.index)
	free.Disabled = false
	free:Sit(humanoid)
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
	if player:GetAttribute(MOCK_MEET_ATTRIBUTE) ~= nil or player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil then
		return false
	end
	if LiftAttemptService.isAttemptActive(player) then
		return false
	end
	return true
end

-- ---------------------------------------------------------------- starting

local function resetZone(zone: Zone)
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
	if character == nil or humanoid == nil or root == nil or root.Anchored then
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
	character:PivotTo(set.arrival)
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
		character:PivotTo(back)
	end
	player:SetAttribute(LocalRoomConfig.InRoomAttribute, nil)
end

-- ---------------------------------------------------------------- for LocalMeetService (picker, entrance sign)

local function lobbyZones(): { LocalMeetRemotes.ZoneRow }
	local rows: { LocalMeetRemotes.ZoneRow } = {}
	for _, zone in ipairs(zones) do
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
		local regional = zone.level == "Regional"
		table.insert(lines, string.format("MEET %d  ·  %s%d / %d", zone.parts.index, if regional then "REGIONAL  ·  " else "",
			#zone.players, LocalRoomConfig.SeatsPerZone))
		table.insert(colours, if regional then SIGN_YELLOW else SIGN_WHITE)
	end
	return lines, colours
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
		for _, parts in ipairs(built.zones) do
			local zone: Zone = { parts = parts, players = {}, seatOf = {}, firstSitAt = nil, level = rollLevel(), kicked = {},
				waitingForHall = false, screen = nil }
			zone.screen = buildScreen(zone)
			paintFloor(zone)
			drawScreen(zone)
			table.insert(zones, zone)
		end
		-- the way out
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Back to the gym"
		prompt.ObjectText = "Exit"
		prompt.HoldDuration = 0.3
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = built.exitPoint
		prompt.Triggered:Connect(leaveRoom)
		LocalMeetService.setRoom({ enter = enter, lobbyZones = lobbyZones, signLines = signLines })
		print(string.format("[LocalRoomService] the Local meet room is open: %d zones of %d seats", #zones,
			LocalRoomConfig.SeatsPerZone))

		local nextScreens = 0
		while true do
			task.wait(LocalRoomConfig.CheckSeconds)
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
				if zone then
					-- jumped off the seat (or was moved away): out of the zone
					if humanoid.SeatPart ~= zone.seatOf[player] or not inRoom then
						leaveZone(player, not inRoom)
					end
				elseif inRoom then
					local off = stepOff[player]
					if off and not inside(root.Position, off.parts.low, off.parts.high) then
						stepOff[player] = nil
					end
					for _, candidate in ipairs(zones) do
						if inside(root.Position, candidate.parts.low, candidate.parts.high) and maySit(player, candidate) then
							joinZone(player, candidate)
							break
						end
					end
				end
			end
			for _, zone in ipairs(zones) do
				if #zone.players > 0 and zone.firstSitAt and now() >= zone.firstSitAt + startSeconds() then
					startZone(zone)
				end
			end
			if os.clock() >= nextScreens then
				nextScreens = os.clock() + 0.5
				for _, zone in ipairs(zones) do
					if zone.firstSitAt or zone.waitingForHall then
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
		if zone and zone.players[1] == player then
			startZone(zone)
		end
	end)
	set.kick.OnServerEvent:Connect(function(player, userId: any)
		if not pressAllowed(player) or typeof(userId) ~= "number" or userId == player.UserId then
			return
		end
		local zone = zoneOf[player]
		if zone == nil or zone.players[1] ~= player then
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
	Players.PlayerRemoving:Connect(function(player)
		leaveZone(player, true)
		leftAt[player] = nil
		stepOff[player] = nil
		cameFrom[player] = nil
		lastPress[player] = nil
	end)
end

return LocalRoomService
