--!strict
--[[
	LocalRoomVenue
	Server / Meet

	Builds the Local & Regional meet ROOM (GAME_DESIGN §46) once, far from the campus (LocalRoomConfig.Origin). It
	only builds; LocalRoomService runs the zones.

	The room, in its own frame (X across, Z deep from the doors at -Z to the back wall at +Z, Y up; 0,0,0 = the floor
	under the room's middle):
		DOORS      the front wall: where a player arrives (ARRIVAL, facing the zones) and the EXIT doorway
		ZONES      five side by side along the back half (Meet 1 on the left as you walk in): each a coloured floor
		           (blue Local, gold Regional) with two rows of two benches, 8 seats 5.2+ apart (the widest body is
		           4.92 hand to hand: bodies never overlap), facing the zone's SCREEN on the back wall above it
	The shell copies the meet halls': plain dark walls under one PITCHED ceiling on steel rafters (no flat roofs), the
	red competition stripe, a charcoal carpet, ceiling light panels. Every prop is an existing Blender model: MeetBench
	(MockMeet_01, as at State), MockMeet_01's MeetBoard for the screens, SteelBeam, CeilingPanel.

	PERFORMANCE: about 60 plain parts, 20 bench copies (one mesh), 5 boards, 10 ceiling lights.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local LocalRoomConfig = require(ConfigFolder:WaitForChild("LocalRoomConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local NationalsConfig = require(ConfigFolder:WaitForChild("NationalsConfig"))

local ServerFolder = script.Parent.Parent
local WorldFolder = ServerFolder:WaitForChild("World")
local BuildParts = require(WorldFolder:WaitForChild("BuildParts"))
local RoomProps = require(WorldFolder:WaitForChild("RoomProps"))
local StyledScreen = require(WorldFolder:WaitForChild("StyledScreen"))
local MockMeetArena = require(script.Parent:WaitForChild("MockMeetArena"))
local MeetBannerArt = require(WorldFolder:WaitForChild("MeetBannerArt"))

local LocalRoomVenue = {}

local looks = StarterGymConfig.Looks

local MODEL_NAME = "LocalMeetRoom"
local WALL = 1
local EAVE, RIDGE = 26, 40 -- (LocalRoom_01's numbers: art/scripts/build_local_room_01.py)
local X_HALF = 84
local Z_FRONT, Z_BACK = -50, 56
-- How far inside the doors a player arrives: the camera, 12 studs behind them, was out through the doorway at 10 and the
-- screen plain white (Studio 2026-12-23).
local ARRIVAL_IN = 18
local ZONE_PITCH = 32 -- zone middles 32 apart across the room
local ZONE_HALF_W = 13
local ZONE_Z0, ZONE_Z1 = 4, 36 -- a zone's floor, front to back
local ROW_ZS = { 17, 25 } -- the two bench rows (8 apart: a seated body is about 3 deep)
local BENCH_SCALE = 1.1
local BENCH_LENGTH, BENCH_DEPTH, BENCH_SEAT_TOP = 10 * BENCH_SCALE, 2 * BENCH_SCALE, 1.8 * BENCH_SCALE
local BENCH_XS = { -6, 6 } -- two benches per row, 12 apart
local SEAT_OFFSETS = { -2.6, 2.6 } -- two seats per bench (5.2 apart; across the gap 6.8)
local SCREEN_SCALE = 0.95 -- MeetBoard at 0.95: about 27 x 11 studs (the zones are 32 apart)
local SCREEN_Y = 14

export type Zone = {
	index: number,
	-- The zone's middle on the floor (world).
	centre: Vector3,
	-- The floor a player walks onto to join (world, bottom corner and top corner).
	low: Vector3,
	high: Vector3,
	seats: { Seat },
	-- The coloured floor and its edge strips (recoloured Local / Regional).
	floor: { BasePart },
	screen: BasePart?,
	screenFace: Enum.NormalId,
	-- Where a player who leaves or is kicked is stood: just in front of the zone, facing it (world).
	outSpot: CFrame,
}

export type Room = {
	model: Model,
	arrival: CFrame,
	exitPoint: BasePart,
	zones: { Zone },
	-- Inside the room (world, two corners), for "is this player in the room".
	low: Vector3,
	high: Vector3,
}

local built: Room? = nil

function LocalRoomVenue.room(): Room?
	return built
end

function LocalRoomVenue.build(): Room?
	if built then
		return built
	end
	local centre = LocalRoomConfig.Origin
	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	local span = X_HALF + WALL
	local rise = RIDGE - EAVE

	local function box(parent: Instance, name: string, low: Vector3, high: Vector3, look: StarterGymConfig.Look): BasePart
		return BuildParts.box(parent, name, centre + low, centre + high, look)
	end
	local function decor(name: string, low: Vector3, high: Vector3, look: StarterGymConfig.Look): BasePart
		local part = BuildParts.decor(box(model, name, low, high, look))
		part.CastShadow = false
		return part
	end
	local function solidAt(name: string, size: Vector3, at: CFrame): BasePart
		local part = BuildParts.placed(model, name, size, at, looks.Glass)
		part.Transparency = 1
		part.CastShadow = false
		return part
	end
	local function prop(name: string, item: string, at: CFrame): Model?
		local copy = RoomProps.propCopy(item, 1)
		if copy then
			copy.Name = name
			copy:PivotTo(at)
			copy.Parent = model
		end
		return copy
	end

	-- ---------------------------------------------------------------- the shell: a SPORTS CENTRE hall (user
	-- 2026-12-12: "rebuild the entire room ... like a actual venue, like a sports center"). The big plain surfaces are
	-- textured parts using the project's Poly Haven / ambientCG materials (user: "use the assets we have"): a light wood
	-- sports floor (ambientCG WoodFloor051), painted brick walls and gables (ambientCG PaintedBricks004), the corrugated
	-- roof deck (ambientCG CorrugatedSteel007A). Everything else is the LocalRoom_01 Blender model on top (below).
	-- (the photo's light maple: the wood texture tinted pale)
	local floor = box(model, "Floor", Vector3.new(-X_HALF - WALL, -WALL, Z_FRONT - WALL), Vector3.new(X_HALF + WALL, 0, Z_BACK + WALL),
		{ material = looks.MassageFloor.material, variant = looks.MassageFloor.variant, color = Color3.fromRGB(255, 232, 196) })
	--[[
		The floor's markings PAINTED on its top face (a SurfaceGui lit like paint), flat, never raised (user 2026-12-12:
		raised lines and tube circles looked like "metal sticking out the floor"): a navy apron band round the edge, a
		yellow boundary line inside it, and two white courts across the front half (the sign-up area), each with a centre
		line and a centre circle.
	]]
	do
		local PPS = 8
		local sizeX, sizeZ = floor.Size.X, floor.Size.Z
		local gui = Instance.new("SurfaceGui")
		gui.Name = "FloorMarkings"
		gui.Face = Enum.NormalId.Top
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = PPS
		gui.LightInfluence = 1
		gui.Brightness = 1
		gui.ClipsDescendants = true
		-- A point on the floor (room x, room z) as the canvas sees it. On this Top face the canvas is turned (Studio
		-- 2026-12-12, corner markers): its width runs along the room's depth, from the BACK wall (canvas x 0) toward the
		-- doors, its height across the room from -X (canvas y 0) to +X.
		local backZ = (Z_FRONT + Z_BACK) / 2 + sizeZ / 2
		local function at(x: number, z: number): UDim2
			return UDim2.fromOffset((backZ - z) * PPS, (x + sizeX / 2) * PPS)
		end
		local function rect(name: string, x0: number, z0: number, x1: number, z1: number, colour: Color3)
			local f = Instance.new("Frame")
			f.Name = name
			f.BorderSizePixel = 0
			f.BackgroundColor3 = colour
			local a, b = at(math.min(x0, x1), math.max(z0, z1)), at(math.max(x0, x1), math.min(z0, z1))
			f.Position = a
			f.Size = UDim2.fromOffset(b.X.Offset - a.X.Offset, b.Y.Offset - a.Y.Offset)
			f.Parent = gui
		end
		local function outline(name: string, cx: number, cz: number, hw: number, hd: number, t: number, colour: Color3)
			rect(name .. "_N", cx - hw, cz + hd - t, cx + hw, cz + hd, colour)
			rect(name .. "_S", cx - hw, cz - hd, cx + hw, cz - hd + t, colour)
			rect(name .. "_W", cx - hw, cz - hd, cx - hw + t, cz + hd, colour)
			rect(name .. "_E", cx + hw - t, cz - hd, cx + hw, cz + hd, colour)
		end
		-- (as the user's photo: wide royal blue bands outside the courts, blue keys under the hoops, thin dark lines)
		local ROYAL_FLOOR = Color3.fromRGB(32, 80, 190)
		local LINE = Color3.fromRGB(26, 28, 34)
		local WHITE = LINE
		rect("Apron_N", -X_HALF, Z_BACK - 3, X_HALF, Z_BACK, ROYAL_FLOOR)
		rect("Apron_S", -X_HALF, Z_FRONT, X_HALF, Z_FRONT + 3, ROYAL_FLOOR)
		rect("Apron_W", -X_HALF, Z_FRONT, -X_HALF + 3, Z_BACK, ROYAL_FLOOR)
		rect("Apron_E", X_HALF - 3, Z_FRONT, X_HALF, Z_BACK, ROYAL_FLOOR)
		-- the run-off band in front of the courts (toward the doors) and between them and the zones
		rect("RunOff_Front", -X_HALF, Z_FRONT, X_HALF, Z_FRONT + 5, ROYAL_FLOOR)
		rect("RunOff_Back", -X_HALF, -3, X_HALF, 0, ROYAL_FLOOR)
		for k, cx in ipairs({ -42, 42 }) do
			local cz, hw, hd = -24, 36, 21
			-- the keys (the painted lanes in front of each hoop)
			rect("Court" .. k .. "_KeyL", cx - hw, cz - 4, cx - hw + 12, cz + 4, ROYAL_FLOOR)
			rect("Court" .. k .. "_KeyR", cx + hw - 12, cz - 4, cx + hw, cz + 4, ROYAL_FLOOR)
			outline("Court" .. k, cx, cz, hw, hd, 0.3, WHITE)
			rect("Court" .. k .. "_Centre", cx - 0.15, cz - hd, cx + 0.15, cz + hd, WHITE)
			local ring = Instance.new("Frame")
			ring.Name = "Court" .. k .. "_Circle"
			ring.BackgroundTransparency = 1
			ring.AnchorPoint = Vector2.new(0.5, 0.5)
			ring.Position = at(cx, cz)
			ring.Size = UDim2.fromOffset(14 * PPS, 14 * PPS)
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = ring
			local stroke = Instance.new("UIStroke")
			stroke.Thickness = 0.3 * PPS
			stroke.Color = WHITE
			stroke.Parent = ring
			ring.Parent = gui
		end
		gui.Parent = floor
	end
	-- (the photo's painted block: a warm greige over the brick texture)
	local wallLook: StarterGymConfig.Look = { material = looks.HallWallBrick.material, variant = looks.HallWallBrick.variant,
		color = Color3.fromRGB(214, 210, 196) }
	box(model, "Wall_Left", Vector3.new(-X_HALF - WALL, 0, Z_FRONT), Vector3.new(-X_HALF, EAVE, Z_BACK), wallLook)
	box(model, "Wall_Right", Vector3.new(X_HALF, 0, Z_FRONT), Vector3.new(X_HALF + WALL, EAVE, Z_BACK), wallLook)
	-- the front wall round the glass entrance (x -9..9, 12 high), the back wall whole
	box(model, "Wall_Front_L", Vector3.new(-X_HALF - WALL, 0, Z_FRONT - WALL), Vector3.new(-9, EAVE, Z_FRONT), wallLook)
	box(model, "Wall_Front_R", Vector3.new(9, 0, Z_FRONT - WALL), Vector3.new(X_HALF + WALL, EAVE, Z_FRONT), wallLook)
	box(model, "Wall_Front_Over", Vector3.new(-9, 12, Z_FRONT - WALL), Vector3.new(9, EAVE, Z_FRONT), wallLook)
	-- (behind the glass doors: a lit lobby glow, as if daylight came through)
	decor("DoorLight", Vector3.new(-9, 0, Z_FRONT - WALL - 0.2), Vector3.new(9, 12, Z_FRONT - WALL), looks.GlowWhite)
	box(model, "Wall_Back", Vector3.new(-X_HALF - WALL, 0, Z_BACK), Vector3.new(X_HALF + WALL, EAVE, Z_BACK + WALL), wallLook)

	--[[
		THE ROAD TO ELITE MURALS (user 2026-12-13: "the meet room is bland like on the walls"). Painted on the side walls'
		bare brick between the padding and the clerestory windows (6.9 to 16.3 up; the CENTRAL logo pads reach 6.5), flat
		paint and nothing hung or standing: on 2026-12-12 the user had the hung banners and other room clutter taken out
		("remove ... the other junk you put in the room"). Each side wall: THE ROAD TO ELITE, then the four meets' approved
		Roville badges (MeetBannerArt, GAME_DESIGN §44.9) in painted roundels of their colours, LOCAL by the doors up to
		NATIONALS by the zones, with painted chevrons between, over a royal blue and red stripe like the padding's.
		SurfaceGuis lit like paint (LightInfluence 1) on thin invisible boards 0.06 in front of the brick (nothing flickers).
		No models, lights or shadows: costs only the five pictures' memory.
	]]
	do
		local MURAL_LOW, MURAL_HIGH = 6.9, 16.3
		local PPS = 24
		local ROYAL_BLUE = Color3.fromRGB(26, 78, 186)
		local STRIPE_RED = Color3.fromRGB(196, 32, 40)
		local PAINT_WHITE = Color3.fromRGB(246, 246, 248)
		local MEETS = { { "Local", "LOCAL" }, { "Regional", "REGIONAL" }, { "State", "STATE" }, { "Nationals", "NATIONALS" } }
		local paintFont = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
		for _, sideSign in ipairs({ 1, -1 }) do
			local x = sideSign * (X_HALF - 0.06)
			local board = decor(if sideSign > 0 then "Mural_Right" else "Mural_Left",
				Vector3.new(x - 0.01, MURAL_LOW, Z_FRONT + 1), Vector3.new(x + 0.01, MURAL_HIGH, Z_BACK - 1), looks.Glass)
			board.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Name = "RoadToElite"
			gui.Face = if sideSign > 0 then Enum.NormalId.Left else Enum.NormalId.Right
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = PPS
			gui.LightInfluence = 1
			gui.Brightness = 1
			gui.ClipsDescendants = true
			local length, tall = board.Size.Z, board.Size.Y
			-- (s: studs along the wall from its door end; on the left wall the canvas runs from the back, so it is mirrored)
			local function along(s: number): number
				return if sideSign > 0 then s else length - s
			end
			local function frame(name: string, s0: number, s1: number, y0: number, y1: number, colour: Color3): Frame
				local f = Instance.new("Frame")
				f.Name = name
				f.BorderSizePixel = 0
				f.BackgroundColor3 = colour
				local a, b = along(s0), along(s1)
				f.Position = UDim2.fromOffset(math.min(a, b) * PPS, (tall - y1) * PPS)
				f.Size = UDim2.fromOffset(math.abs(b - a) * PPS, (y1 - y0) * PPS)
				f.Parent = gui
				return f
			end
			local function paint(name: string, text: string, sMid: number, y0: number, y1: number, width: number, colour: Color3,
				align: Enum.TextXAlignment?): TextLabel
				local label = Instance.new("TextLabel")
				label.Name = name
				label.BackgroundTransparency = 1
				label.Position = UDim2.fromOffset((along(sMid) - width / 2) * PPS, (tall - y1) * PPS)
				label.Size = UDim2.fromOffset(width * PPS, (y1 - y0) * PPS)
				label.FontFace = paintFont
				label.TextScaled = true
				label.TextColor3 = colour
				label.TextXAlignment = align or Enum.TextXAlignment.Center
				label.Text = text
				label.Parent = gui
				return label
			end
			-- the stripe along the bottom (y measured up from the board's bottom)
			frame("StripeBlue", 0, length, 0.25, 0.85, ROYAL_BLUE)
			frame("StripeRed", 0, length, 1.05, 1.25, STRIPE_RED)
			-- the title near the doors (in front of the hoops, which are 22 to 28 from the doors)
			paint("TitleSmall", "THE ROAD TO", 12.5, 7.5, 9.3, 13, ROYAL_BLUE)
			paint("TitleBig", "ELITE", 12.5, 1.9, 7.4, 13, STRIPE_RED)
			-- the four meets, every 19 studs from 33 (clear of the hoops at 22 to 28 from the doors)
			for k, meet in ipairs(MEETS) do
				local s = 33 + (k - 1) * 19
				local art = MeetBannerArt.art(meet[1] :: any)
				local roundel = Instance.new("Frame")
				roundel.Name = "Roundel_" .. meet[1]
				roundel.AnchorPoint = Vector2.new(0.5, 0.5)
				roundel.Position = UDim2.fromOffset(along(s) * PPS, (tall - 5.95) * PPS)
				roundel.Size = UDim2.fromOffset(6.7 * PPS, 6.7 * PPS)
				roundel.BackgroundColor3 = art.bg
				roundel.BorderSizePixel = 0
				roundel.Parent = gui
				local round = Instance.new("UICorner")
				round.CornerRadius = UDim.new(0.5, 0)
				round.Parent = roundel
				local ring = Instance.new("UIStroke")
				ring.Color = PAINT_WHITE
				ring.Thickness = 0.35 * PPS
				ring.Parent = roundel
				local badge = Instance.new("ImageLabel")
				badge.Name = "Badge"
				badge.BackgroundTransparency = 1
				badge.AnchorPoint = Vector2.new(0.5, 0.5)
				badge.Position = UDim2.fromScale(0.5, 0.5)
				badge.Size = UDim2.fromScale(0.9, 0.9)
				badge.ScaleType = Enum.ScaleType.Fit
				badge.Image = art.badge
				badge.Parent = roundel
				paint("Label_" .. meet[1], meet[2], s, 1.35, 2.5, 11, art.bg)
				if k < #MEETS then
					paint("Chevron_" .. k, if sideSign > 0 then "›" else "‹", s + 9.5, 3.2, 8.6, 4, ROYAL_BLUE)
				end
			end
			gui.Parent = board
		end
	end
	-- THE DOOR WALL (same request): this is the Local & Regional room, so each side of the doors carries that meet's
	-- approved wide Roville banner picture (MeetBannerArt, 3 : 1) painted large on the brick, Local on the left as you
	-- look at the doors and Regional on the right, clear of LOCAL & REGIONAL MEETS over the doors (x up to 20.4).
	do
		local W, H, Y0 = 54, 18, 5.5
		for _, spec in ipairs({ { -48, "Local" }, { 48, "Regional" } }) do
			local cx = spec[1] :: number
			local key = spec[2] :: string
			local board = decor("Mural_Door_" .. key, Vector3.new(cx - W / 2, Y0, Z_FRONT + 0.05), Vector3.new(cx + W / 2, Y0 + H, Z_FRONT + 0.07),
				looks.Glass)
			board.Transparency = 1
			local gui = Instance.new("SurfaceGui")
			gui.Name = "MeetMural"
			gui.Face = Enum.NormalId.Back -- (+Z: into the room)
			gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			gui.PixelsPerStud = 19
			gui.LightInfluence = 1
			gui.Brightness = 1
			local image = Instance.new("ImageLabel")
			image.Name = "Art"
			image.BackgroundTransparency = 1
			image.Size = UDim2.fromScale(1, 1)
			image.ScaleType = Enum.ScaleType.Fit
			image.Image = MeetBannerArt.art(key :: any).banner
			image.Parent = gui
			gui.Parent = board
		end
	end
	for _, info in ipairs({ { "Wall_Front", Z_FRONT - WALL, Z_FRONT }, { "Wall_Back", Z_BACK, Z_BACK + WALL } }) do
		local name, z0, z1 = info[1] :: string, info[2] :: number, info[3] :: number
		-- the gable: two wedges from the eaves up to the ridge (the ridge runs front to back over the middle)
		for _, side in ipairs({ -1, 1 }) do
			local wedge = BuildParts.placed(model, string.format("%s_Gable%d", name, side), Vector3.new(WALL, rise, span),
				CFrame.new(centre + Vector3.new(side * span / 2, EAVE + rise / 2, (z0 + z1) / 2))
					* CFrame.Angles(0, -side * math.pi / 2, 0), wallLook, "WedgePart")
			wedge.CastShadow = false
		end
	end
	local length = math.sqrt(span * span + rise * rise)
	local tilt = math.atan2(rise, span)
	for _, side in ipairs({ -1, 1 }) do
		BuildParts.placed(model, "Ceiling_" .. (if side < 0 then "Left" else "Right"),
			Vector3.new(length + 2, WALL, Z_BACK - Z_FRONT + 2 * WALL + 2),
			CFrame.new(centre + Vector3.new(side * span / 2, EAVE + rise / 2 + WALL / 2, (Z_FRONT + Z_BACK) / 2))
				* CFrame.Angles(0, 0, -side * tilt), looks.HallRoof)
	end

	-- The sports-centre detail (LocalRoom_01, art/scripts/build_local_room_01.py): court lines, padded lower walls under
	-- the red stripe, steel pilasters and trusses with purlins, the clerestory windows, the glass entrance doors, the
	-- timber slat wall behind the zones, CENTRAL on the back gable, LOCAL & REGIONAL MEETS over the doors, hanging
	-- high-bay lamps and coloured acoustic baffles. Painted here piece by piece (textures where they tile on a mesh are
	-- not used: plain colours with the right material).
	-- (colours after the user's reference photo, References/Local Meet Room/Sports_centre_interior_ref.webp: royal blue
	-- padding, white-painted steel and ducts, black logo pads with blue lettering)
	local ROYAL = Color3.fromRGB(28, 84, 196)
	local WHITE_STEEL = Color3.fromRGB(236, 238, 240)
	local ROOM_PAINT: { [string]: StarterGymConfig.Look } = {
		Padding = { material = Enum.Material.Fabric, color = ROYAL },
		Steel = { material = Enum.Material.Metal, color = WHITE_STEEL },
		WindowGlow = { material = Enum.Material.Neon, color = Color3.fromRGB(196, 220, 240) },
		WindowFrames = { material = Enum.Material.Metal, color = WHITE_STEEL },
		DoorGlass = { material = Enum.Material.Glass, color = Color3.fromRGB(205, 225, 235), transparency = 0.5 },
		DoorFrame = { material = Enum.Material.Metal, color = Color3.fromRGB(60, 66, 74) },
		Slats = { material = Enum.Material.Wood, color = Color3.fromRGB(178, 124, 78) },
		Letters = { material = Enum.Material.SmoothPlastic, color = ROYAL },
		FrontLetters = { material = Enum.Material.SmoothPlastic, color = ROYAL },
		LampHousings = { material = Enum.Material.Metal, color = WHITE_STEEL },
		LampGlow = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 250, 240) },
		Ducts = { material = Enum.Material.Metal, color = Color3.fromRGB(244, 244, 242) },
		DuctHangers = { material = Enum.Material.Metal, color = WHITE_STEEL },
		HoopFrames = { material = Enum.Material.Metal, color = Color3.fromRGB(30, 32, 36) },
		Backboards = { material = Enum.Material.Glass, color = Color3.fromRGB(220, 236, 245), transparency = 0.6 },
		BoardMarks = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(20, 22, 26) },
		Rims = { material = Enum.Material.Metal, color = Color3.fromRGB(236, 96, 30) },
		DividerNet = { material = Enum.Material.Fabric, color = Color3.fromRGB(210, 212, 214), transparency = 0.55 },
		DividerSkirt = { material = Enum.Material.Fabric, color = ROYAL },
		DividerPipe = { material = Enum.Material.Metal, color = WHITE_STEEL },
		LogoPanels = { material = Enum.Material.Fabric, color = Color3.fromRGB(20, 22, 26) },
		LogoText = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(60, 140, 240) },
	}
	local detail = RoomProps.propCopy("LocalRoom", 1)
	if detail then
		detail.Name = "LocalRoom"
		-- (its bounds: x -84..84, the doors' frame 0.8 out at the front (-50.8), back 56, from the floor up)
		detail:PivotTo(CFrame.new(centre + Vector3.new(0, 0, (-50.8 + 56) / 2)))
		for _, part in ipairs(detail:GetDescendants()) do
			if part:IsA("BasePart") then
				local look = ROOM_PAINT[string.sub(part.Name, #"LocalRoom_" + 1)]
				if look then
					part.Material = look.material
					part.Color = look.color
					part.Transparency = look.transparency or 0
				end
				part.CanCollide = false
				part.CanTouch = false
				part.CanQuery = false
				part.CastShadow = false
			end
		end
		detail.Parent = model
	else
		warn("[LocalRoomVenue] LocalRoom_01 is not uploaded yet: the room has its textured shell only")
	end
	-- the light: the high-bay lamps' glow, two rows of five lights hung where the model's lamps are
	for _, z in ipairs({ -19.5, 25.5 }) do
		for _, x in ipairs({ -70, -42, -14, 14, 42, 70 }) do
			local y = RIDGE - math.abs(x) / X_HALF * rise - 3.2
			local holder = BuildParts.decor(box(model, string.format("LampLight_%d_%d", x, z), Vector3.new(x - 0.5, y - 0.1, z - 0.5),
				Vector3.new(x + 0.5, y, z + 0.5), looks.Glass))
			holder.Transparency = 1
			holder.CastShadow = false
			BuildParts.surfaceLight(holder, Enum.NormalId.Bottom, 60, 2.4, 120)
		end
	end

	-- (no sign-up desks, weigh-in booths, signs, banners, lounge or plants: user 2026-12-12 "remove the weigh in thing and
	-- the other junk you put in the room": the sports-centre hall and its zones are the room)

	-- ---------------------------------------------------------------- the doors
	-- (the way out is the model's glass entrance doors)
	local exitPoint = box(model, "ExitPoint", Vector3.new(-1, 0, Z_FRONT + 1), Vector3.new(1, 4, Z_FRONT + 3), looks.Glass)
	exitPoint.Transparency = 1
	exitPoint.CanCollide = false
	exitPoint.CanQuery = false
	exitPoint.CastShadow = false
	local arrival = CFrame.lookAt(centre + Vector3.new(0, 3, Z_FRONT + ARRIVAL_IN), centre + Vector3.new(0, 3, Z_FRONT + ARRIVAL_IN + 10))
	-- (hidden, across the open doorway: it stops only the camera, client HallCameraGuard)
	local doorway = solidAt("Doorway_CameraStop", Vector3.new(18, 12, 0.5), CFrame.new(centre + Vector3.new(0, 6, Z_FRONT + 0.25)))
	doorway.CanCollide = false
	doorway.CanQuery = true
	doorway.CanTouch = false
	CollectionService:AddTag(doorway, NationalsConfig.CameraBlockTag)

	-- ---------------------------------------------------------------- the zones
	local zones: { Zone } = {}
	for index = 1, LocalRoomConfig.ZoneCount do
		-- (Meet 1 on the LEFT as you walk in facing +Z, which is +X)
		local zx = ((LocalRoomConfig.ZoneCount + 1) / 2 - index) * ZONE_PITCH
		local floorParts: { BasePart } = {}
		local function floorPiece(name: string, low: Vector3, high: Vector3)
			local part = decor(string.format("Zone%d_%s", index, name), Vector3.new(zx, 0, 0) + low, Vector3.new(zx, 0, 0) + high,
				{ material = Enum.Material.SmoothPlastic, color = LocalRoomConfig.LocalColour })
			table.insert(floorParts, part)
		end
		-- the coloured floor 0.05 above the carpet, a white edge 0.05 above that (nothing flickers)
		floorPiece("Floor", Vector3.new(-ZONE_HALF_W, 0.04, ZONE_Z0), Vector3.new(ZONE_HALF_W, 0.09, ZONE_Z1))
		for _, edge in ipairs({
			{ "EdgeFront", Vector3.new(-ZONE_HALF_W, 0.09, ZONE_Z0), Vector3.new(ZONE_HALF_W, 0.14, ZONE_Z0 + 0.6) },
			{ "EdgeBack", Vector3.new(-ZONE_HALF_W, 0.09, ZONE_Z1 - 0.6), Vector3.new(ZONE_HALF_W, 0.14, ZONE_Z1) },
			{ "EdgeLeft", Vector3.new(-ZONE_HALF_W, 0.09, ZONE_Z0), Vector3.new(-ZONE_HALF_W + 0.6, 0.14, ZONE_Z1) },
			{ "EdgeRight", Vector3.new(ZONE_HALF_W - 0.6, 0.09, ZONE_Z0), Vector3.new(ZONE_HALF_W, 0.14, ZONE_Z1) },
		}) do
			local part = decor(string.format("Zone%d_%s", index, edge[1] :: string), Vector3.new(zx, 0, 0) + (edge[2] :: Vector3),
				Vector3.new(zx, 0, 0) + (edge[3] :: Vector3), { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) })
			part.Name = string.format("Zone%d_%s", index, edge[1] :: string)
		end
		-- the benches and their seats, facing the zone's SCREEN on the back wall (+Z): seated players see their meet's
		-- rewards while they wait (Studio 2026-12-12: facing the doors, the screen was behind them)
		local seats: { Seat } = {}
		for row, rowZ in ipairs(ROW_ZS) do
			for bench, benchX in ipairs(BENCH_XS) do
				local x = zx + benchX
				local at = centre + Vector3.new(x, 0, rowZ)
				local copy = prop(string.format("Zone%d_Bench%d_%d", index, row, bench), "MeetBench", CFrame.lookAt(at, at + Vector3.zAxis))
				if copy then
					copy:ScaleTo(BENCH_SCALE)
				end
				solidAt(string.format("Zone%d_Bench%d_%d_Solid", index, row, bench), Vector3.new(BENCH_LENGTH, BENCH_SEAT_TOP, BENCH_DEPTH),
					CFrame.new(centre + Vector3.new(x, BENCH_SEAT_TOP / 2, rowZ)))
				for _, offset in ipairs(SEAT_OFFSETS) do
					local seat = Instance.new("Seat")
					seat.Name = string.format("Zone%d_Seat%d", index, #seats + 1)
					seat.Size = Vector3.new(2, 0.2, 1.6)
					local seatAt = centre + Vector3.new(x + offset, BENCH_SEAT_TOP - 0.1, rowZ)
					seat.CFrame = CFrame.lookAt(seatAt, seatAt + Vector3.zAxis)
					seat.Anchored = true
					seat.CanCollide = false
					seat.CanTouch = false -- (only the server sits a player: walking onto the zone)
					seat.Disabled = true
					seat.Transparency = 1
					seat.CastShadow = false
					seat.Parent = model
					table.insert(seats, seat)
				end
			end
		end
		-- the zone's screen on the back wall above it, facing the doors
		local screen: BasePart? = nil
		local frame = RoomProps.propCopy("MeetBoard", 1)
		local piece = frame and frame:FindFirstChild("MeetBoard_Screen", true) :: BasePart?
		if frame and piece then
			frame.Name = string.format("Zone%d_Screen", index)
			frame:ScaleTo(SCREEN_SCALE)
			-- (in front of the timber slats, which stand 0.45 off the back wall)
			MockMeetArena.hangOnWall(frame, piece, centre + Vector3.new(zx, 0, Z_BACK - 0.5), -Vector3.zAxis,
				centre + Vector3.new(zx, SCREEN_Y, Z_BACK))
			frame.Parent = model
			screen = piece
		elseif frame then
			frame:Destroy()
		end
		local zoneCentre = centre + Vector3.new(zx, 0, (ZONE_Z0 + ZONE_Z1) / 2)
		local outAt = centre + Vector3.new(zx, 3, ZONE_Z0 - 5)
		table.insert(zones, {
			index = index,
			centre = zoneCentre,
			low = centre + Vector3.new(zx - ZONE_HALF_W, -1, ZONE_Z0),
			high = centre + Vector3.new(zx + ZONE_HALF_W, 12, ZONE_Z1),
			seats = seats,
			floor = floorParts,
			screen = screen,
			screenFace = if screen then StyledScreen.faceToward(screen, -Vector3.zAxis) else Enum.NormalId.Front,
			outSpot = CFrame.lookAt(outAt, outAt + Vector3.zAxis),
		})
	end

	model.WorldPivot = CFrame.new(centre)
	model.Parent = Workspace
	built = {
		model = model,
		arrival = arrival,
		exitPoint = exitPoint,
		zones = zones,
		low = centre + Vector3.new(-X_HALF, -2, Z_FRONT),
		high = centre + Vector3.new(X_HALF, RIDGE, Z_BACK),
	}
	return built
end

return LocalRoomVenue
