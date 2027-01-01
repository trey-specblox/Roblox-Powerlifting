--!strict
--[[
	StateArenaVenue
	Server / Meet

	The State Championship arena (GAME_DESIGN.md §36, the user's reference
	photos in §36.1), built once when the server starts, far from the gym
	(StateArenaConfig.Origin), and its ENTRANCE BUILDING across the plaza in
	front of the gym (the domed building with three arches, facing the gym's
	doors), whose doors take a player in. Every
	piece is StateArena_01 (art/scripts/build_state_arena_01.py): the models
	were made in the arena's own frame, so each template's pivot is where the
	piece sits in that frame and `arena * turn * pivot` puts it in place.

	The arena, in its own frame (0,0,0 = the floor's middle, Y up, the MAIN
	stand toward -Z):
		FLOOR      round, radius 80, with the grey mat; the 4 racks in a row
		           across the middle (x -45, -15, 15, 45) facing the main stand,
		           each on a platform with its screen gantry (and the CENTRAL
		           backdrop inside it) behind it and the judges' table in
		           front; a barricade line round the meet area (in front of
		           the judges, down both sides); behind the gantries the
		           WARM-UP area, rows of racks (looks only for now)
		BOWL       24 slices of seats all round: the lower tier, a walkway (where
		           a visitor arrives, on the main side, and the EXIT), the upper
		           tier, the suites, the outer wall
		ROOF       24 slices of the lattice dome, the centre cube hanging over
		           the floor, the flag, banners round the top, the name signs at
		           both ends

	Hidden solids make the stands walkable: a slope per tier per slice (through
	the middles of the rows), the walkway, the suites and the outer wall, and the
	low wall round the floor (spectators may hop it). The MEET AREA (inside the
	barricades, warm-up included) is closed by walls too high to jump over that
	only competing lifters pass (StateArenaConfig.MeetBarrierGroup). It only
	builds; StateArenaService runs the visits.

	PERFORMANCE: the bowl is one seat mesh pair repeated 24 times (about
	150,000 triangles in all); 4 rack spotlights and 8 bowl lights; only the
	dome and the stands' shell cast shadows (72 parts). THE FLOOR IS SET UP PER MEET
	(user 2026-11-06): between meets only the sign-up desk and weigh-in booths stand
	there; a meet's racks, banners, benches, barricades and warm-up racks exist only
	while it runs, so they cost nothing the rest of the time. A rack adds its staff
	(about 8 figures), a banner, a screen on both sides of its gantry (its live minigame:
	MeetLiveScreens), a lifting order board for its benches, up to 3 benches and a
	spotlight.
]]

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local StateArenaConfig = require(ConfigFolder:WaitForChild("StateArenaConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetConfig = require(ConfigFolder:WaitForChild("MeetConfig"))
local CheerConfig = require(ConfigFolder:WaitForChild("CheerConfig"))
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local NationalsConfig = require(ConfigFolder:WaitForChild("NationalsConfig"))

local ServerFolder = script.Parent.Parent
local WorldFolder = ServerFolder:WaitForChild("World")
local BuildParts = require(WorldFolder:WaitForChild("BuildParts"))
local RoomProps = require(WorldFolder:WaitForChild("RoomProps"))
local MockMeetArena = require(script.Parent:WaitForChild("MockMeetArena"))
local LocalMeetVenue = require(script.Parent:WaitForChild("LocalMeetVenue"))
local LifterDisplay = require(script.Parent:WaitForChild("LifterDisplay"))
local MeetFigures = require(script.Parent:WaitForChild("MeetFigures"))
local StateArenaShow = require(script.Parent:WaitForChild("StateArenaShow"))
local StyledScreen = require(WorldFolder:WaitForChild("StyledScreen"))
local MeetBannerArt = require(WorldFolder:WaitForChild("MeetBannerArt"))
local StationVisuals = require(ServerFolder:WaitForChild("Training"):WaitForChild("StationVisuals"))

local StateArenaVenue = {}

local MODEL_NAME = "StateArenaVenue"
local ENTRANCE_NAME = "StateArenaEntrance"
local WEDGES = 24
local WEDGE = math.rad(15)
-- The bowl, as modelled (build_state_arena_01.py): radii from the middle, heights above the floor.
local FLOOR_R = 80
local FLOOR_WALL_R = 82
local FLOOR_WALL_TOP = 4 -- the low wall round the floor, as modelled: spectators may hop it (user 2026-11-01)
-- The slices of the floor's wall behind the warm-up area (between the meet area's side lines, toward +Z): there the
-- wall is part of the meet area's barrier, too high to jump over (StateArenaConfig.MeetBarrierHeightStuds).
local BACK_WALL_SLICES = { [9] = true, [10] = true, [11] = true, [12] = true, [13] = true, [14] = true, [15] = true }
-- The walking slopes run through the middles of the rows' treads: (radius, height) at each end.
local LOWER_SLOPE = { Vector2.new(82, 4.8), Vector2.new(112, 20.8) }
local UPPER_SLOPE = { Vector2.new(116, 27), Vector2.new(146, 47) }
local WALK_R0, WALK_R1, WALK_Y = 112, 116, 20
local ARRIVAL_TURN = math.rad(14) -- a visitor's first look: from along the walkway, this far round to the floor
local WALK_STEP_Y = 23.5 -- a step at the walkway's back, half way up to the upper tier's first row
local SUITE_R0, SUITE_R1, SUITE_TOP = 146, 154, 56
local WALL_R0, WALL_R1, WALL_TOP = 154, 156, 80
-- The props, as in the Blender preview.
-- Hung lower than modelled (was 62; user 2026-11-10): its screens sit in view from the seats, 43 studs up.
local CUBE_Y = 50
-- The banners stand well behind the racks (user 2026-11-06), leaving a clear stretch to walk out along.
local GANTRY_BEHIND = 22
-- The meet area's barricade line (user 2026-11-01: "make sure the meet area is properly barricaded"): LocalMeet_02's
-- Barricade (7 wide, 3.3 high) in front of the judges' tables and down both sides to the floor's wall.
local BARRICADE_W = 7
local MEET_FRONT_Z = -25
local MEET_SIDE_X = 63
local MEET_SIDE_END_Z = 49 -- where the side lines meet the floor's wall
-- The warm-up area behind the gantries (user 2026-11-01: "a warm up area, with tons of racks"): rows of the gym's
-- competition rack facing the platforms, as many as fit inside the floor's round wall, and plate trees at the back.
-- (A row at z = 30 went, user 2026-11-06, for the lifters' benches and the caller.)
-- (Both rows moved back, 2026-11-18, for the benches' second row: they were at z 44 and 58. Nothing was taken out.)
local WARMUP_ROWS = { { z = 52, halfWidth = 54 }, { z = 62, halfWidth = 42 } }
local WARMUP_RACK_SPACING = 12
local PLATE_TREES = { Vector3.new(-24, 0, 69), Vector3.new(-8, 0, 69), Vector3.new(8, 0, 69), Vector3.new(24, 0, 69) }
local JUDGES_IN_FRONT = 17
local PLATFORM_SIZE = 16
local PLATFORM_HEIGHT = 0.6
-- As a Local meet's platform: the lift spot behind the rack, on the side the lifter walks in from.
local LIFT_SPOT_BEHIND = 6.2
-- Behind the banners, in front of the warm-up racks: each rack's chalk stand, its caller, and its benches (MeetBench, 10 long, its
-- seat this high), 4 lifters to a bench. The walk out comes through the gap beside the banner and along this line behind the platform.
local WALK_LINE_Z = 11
-- Each lifter's chalk stand is right behind their own banner (user 2026-11-07), the lifter on its far side facing it, and the way out
-- starts along this line. The coach waits back there off that way out, follows the lifter out on their own line, and watches from
-- beside the gap (user 2026-11-07).
local WAIT_Z = 28
local BEHIND_BANNERS_Z = 24
local LIFTER_LINE_FROM_RACK = 15.5
local COACH_LINE_FROM_RACK = 14
local COACH_REST_FROM_RACK = 6
local COACH_REST_Z = 26
-- Where the coach watches: a body's width from the walk along behind the platform, and from the line through the gap.
local COACH_WATCH_FROM_RACK = 10
local COACH_WATCH_Z = 15
local COACH_WAY_FRONT_Z = 16
-- Going round the lifter at the chalk stand, on the way to behind them.
local COACH_ROUND_FROM_RACK = 3
local COACH_ROUND_Z = 32
-- The lifting order board for the lifters on the benches (user 2026-11-08; it showed the live minigame until then), on the back of the
-- banner: MeetBoard at this scale, its middle this high. The live minigame is up on the back of the gantry's screen, as on the front.
local BENCH_SCREEN_SCALE = 0.6
local BENCH_SCREEN_Y = 9.5
-- The back screen sits on the black backing behind the gantry's screen: this far behind the screen's middle (build_state_arena_01.py:
-- the screen at -0.9, the backing's back face at -0.3).
local BACK_SCREEN_BEHIND = 0.62
-- The lifting order board is laid out for this many rows (LocalMeetService fills at most this many).
local ORDER_BOARD_ROWS = 5
-- (Half a stud nearer the banner than at first, 2026-11-18: clear of a wide lifter turning onto the benches' front lane.)
local CALLER_Z = 29
-- The invisible cheering zones (GAME_DESIGN §36.4, user 2026-11-08; MeetCheering). The spectators': for each rack, the stands in
-- front of it from the barricade out to the outer wall and this high, as wide as its side referees (their chairs, 10 studs from the
-- middle, and a body more) and never past the gap a lifter walks out of, so nobody stands in two racks' zones. The lifters': the
-- whole meet area, where each picks the lifter they cheer for.
local STANDS_ZONE_TOP = 70
local STANDS_ZONE_HALF_WIDTH = math.min(10 + 2, LIFTER_LINE_FROM_RACK)
local CALLER_ASIDE = 9
-- THE BENCHES, nobody inside anybody (user 2026-11-18, after Nationals: "Yes, fix State"; the seats were 2.4 apart, 4 to
-- a 10-stud bench, and the slimmest body is 2.74 wide). The seats are SEAT_GAP apart: the widest body build (4.31 hand
-- to hand, NationalsConfig.LiftOffScene.BodyWidths) with a little air. A rack has up to 10 lifters and only 34 studs
-- of width (StateArenaConfig.RackSpacingStuds), so they sit in TWO ROWS of up to SEATS_PER_ROW, both facing the
-- lifting order board: the front row first, the back row only when a rack has more than 5. Each row is MeetBench copies
-- end to end, each BENCH_SCALE as big (11 long: one for 1 or 2 seats, two for 3 to 5).
-- THE LANES (as at Nationals, LocalMeetVenue.Platform.seatLane): a lifter walks along a line SEAT_TO_LANE in front of
-- their row's seats, the one line clear of the sitting lifters' hands and feet (2.01 in front of a seat's middle) for a
-- walker up to 2.16 wide either side. The front row's lane (z 32.6) is clear of the caller and of the coach behind the
-- chalk stand; the back row's lane (z 40.5) is the aisle between the rows, and its lifters go round the end of the
-- front row (ROW_END_X from the rack's middle) onto the front lane (seatAround).
local BENCH_SCALE = 1.1
local BENCH_LENGTH, BENCH_DEPTH, BENCH_SEAT_TOP = 10 * BENCH_SCALE, 2 * BENCH_SCALE, 1.8 * BENCH_SCALE
-- (5.2 since 2026-12-11: the trained 120 kg muscle body is 4.92 hand to hand, user "120 kg at 7.2"; was 4.4 for 4.31)
local SEATS_PER_ROW, SEAT_GAP = 5, 5.2
local SEAT_STAND, SEAT_LANE = 1.3, 3.0
local SEAT_TO_LANE = SEAT_STAND + SEAT_LANE
local BENCH_ROW_ZS = { 36.9, 44.8 }
local BENCH_Z = BENCH_ROW_ZS[1]
local ROW_END_X = 13.5
-- The sign-up desk and the weigh-in booths beside it, there between meets; and where a lifter ends up after the meet: on the floor, on
-- the spectators' side of the barricades.
local DESK_Z = -40
-- (the weigh-in booths, either side of the join zone; were at +-20 / +-30 round the old desk)
local BOOTH_XS = { -50, -40, 40, 50 }
-- THE STATE JOIN ZONE (user 2026-12-17), in front of the main stand between meets: its floor (half width, front and back
-- z: the front corners stay inside the floor's round wall at radius 80), five bench rows 8 apart (z) of four benches
-- 14 apart (x), two seats a bench 5.2 apart (40 seats). The screen stands at the zone's far end, toward the platforms,
-- FACING THE MAIN STAND, and the benches face it (user 2026-12-17: arriving on the main stand's walkway, by the doors
-- or a teleport, the player saw only the back of a screen that faced the far wall; "you should be able to teleport or
-- spawn and can still see their sign thing and chairs").
local JOIN_HALF_W = 28
local JOIN_Z0, JOIN_Z1 = -72, -32
local JOIN_ROW_ZS = { -68, -60, -52, -44, -36 }
local JOIN_BENCH_XS = { -21, -7, 7, 21 }
local JOIN_BENCH_SCALE = 1.1
local JOIN_SEAT_TOP = 1.8 * JOIN_BENCH_SCALE
local JOIN_SCREEN_SCALE = 1.0
-- The screen's back (z): 0.4 before the meet area's front line (MEET_FRONT_Z -25, its barricades only stand during a
-- meet), its front about 2.9 nearer the zone.
local JOIN_SCREEN_BACK_Z = -24.6
local JOIN_SCREEN_Y = 10.5
-- Where a lifter ends up after the meet: outside the zone on the main stand's side, looking over the chairs at the zone's
-- screen, as a player turned away does. (-29 until 2026-12-28: that is right against the screen, which was built there
-- later, so after every State meet the camera sat behind it and the view was mostly black.)
local LOBBY_Z = -76
local BANNER_WEDGES = { 2, 4, 8, 10, 14, 16, 20, 22 }
local BANNER_R, BANNER_Y = 143, 47
local NAME_SIGN_R, NAME_SIGN_Y = 145.2, 47.5
local FLAG_AT = Vector3.new(0, 72, 42)
-- The entrance building. Campus master plan v4 (2026-12-03, user: "Approve plan v4"; CampusConfig.Ring): on the ring
-- round the Community Center's park, north-east, its brick front (the door) at ENTRANCE_DOOR facing the park's middle
-- along ENTRANCE_FACING. 2026-12-07: scaled up evenly by ENTRANCE_SCALE and brought forward to EntranceFrontStuds
-- (StateArenaConfig; was 235, the door at 166.17, -381.17). (Plan v2: x 202, gap 113 from the gym's front, facing +Z;
-- before that x 180 / x 150.)
local ENTRANCE_ANGLE = math.rad(StateArenaConfig.EntranceAngleDegrees)
local ENTRANCE_OUT = Vector3.new(math.sin(ENTRANCE_ANGLE), 0, math.cos(ENTRANCE_ANGLE)) -- from the ring's middle outward
local ENTRANCE_DOOR = CampusConfig.Ring.centre * Vector3.new(1, 0, 1) + ENTRANCE_OUT * StateArenaConfig.EntranceFrontStuds
local ENTRANCE_FACING = -ENTRANCE_OUT
local ENTRANCE_SCALE = StateArenaConfig.EntranceScale
-- The entrance building's floating sign (STATE ARENA and the next State meet's timer, written by LocalMeetService).
local entranceSign: StyledScreen.FloatingHandle? = nil
-- The building's round part's radius as modelled (before ENTRANCE_SCALE).
local ENTRANCE_R = 55

local looks = StarterGymConfig.Looks
-- The arena's only shadow casters (see placeIn).
local SHADOW_PIECES = { DomeWedge_Shell = true, StandWedge_Concrete = true, StandWedge_Suites = true }

-- The State join zone (the same shape as a Local room zone, LocalRoomVenue.Zone; LocalRoomService runs both).
export type JoinZone = {
	index: number,
	centre: Vector3,
	low: Vector3,
	high: Vector3,
	seats: { Seat },
	floor: { BasePart },
	screen: BasePart?,
	screenFace: Enum.NormalId,
	outSpot: CFrame,
}

export type Venue = {
	model: Model,
	-- The State join zone between meets (nil when its benches did not load). Its parts are only in the world between
	-- meets.
	joinZone: JoinZone?,
	-- The arena's frame: the floor's middle, the main stand toward its -Z.
	frame: CFrame,
	-- Where a visitor arrives: on the walkway of the main stand, facing the floor.
	arrival: CFrame,
	-- The invisible point carrying the exit prompt.
	exitPoint: BasePart,
	-- Each rack's lifting spot (on its platform in front of the rack, facing the main stand) and its gantry screen.
	-- The arena as a place to hold a meet, in the shape LocalMeetService runs every hall. Its platforms exist only during a meet.
	meet: LocalMeetVenue.Venue,
	-- Sets up the floor: `racks` racks, seating `perRack` lifters each; 0 clears it for sign-ups. Returns a problem, if any.
	setFloor: (racks: number, perRack: number) -> string?,
	-- Whether a point is inside the meet area's barricades.
	inMeetArea: (point: Vector3) -> boolean,
}

local venue: Venue? = nil

-- Rack 1 on the left as the main stand (looking +Z) sees it, which is +X; however many racks there are, they share the floor's middle.
local function rackX(index: number, count: number): number
	return -(index - (count + 1) / 2) * StateArenaConfig.RackSpacingStuds
end

-- A chord across one slice at radius r, a little wider so neighbouring solids overlap.
local function chord(r: number): number
	return 2 * r * math.sin(WEDGE / 2) * 1.04
end

-- A hidden solid: collides, never seen, casts no shadow.
local function hide(part: BasePart): BasePart
	part.Transparency = 1
	part.CastShadow = false
	return part
end

-- A copy of StateArena_01's `item` placed by `at` in the arena's `frame`, or nil when the asset did not load.
local function placeIn(frame: CFrame, parent: Instance, item: string, at: CFrame, name: string?, colourway: number?): Model?
	local copy = RoomProps.propCopy(item, colourway or 1)
	if copy == nil then
		return nil
	end
	copy.Name = name or item
	copy:PivotTo(frame * at * copy:GetPivot())
	-- PERFORMANCE: indoors under its own lights, only the dome and the stands' shell cast shadows (they keep the
	-- sunlight out); every other piece is a shadow caster nobody would miss (the 2026-11-01 audit: 408 of them).
	for _, part in ipairs(copy:GetDescendants()) do
		if part:IsA("BasePart") and not SHADOW_PIECES[part.Name] then
			part.CastShadow = false
		end
	end
	copy.Parent = parent
	return copy
end

-- The direction from `part` toward the arena's middle, level.
local function towardMiddle(frame: CFrame, part: BasePart): Vector3
	local d = frame.Position - part.Position
	return Vector3.new(d.X, 0, d.Z).Unit
end

-- Competing lifters: the connection that keeps parts added to their character (tools, accessories) in the group.
local competitors: { [Player]: RBXScriptConnection } = {}

local function setGroup(character: Model, group: string)
	for _, part in ipairs(character:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CollisionGroup = group
		end
	end
end

--[[
	Lets `player` through the meet area's walls (on) or not (off): only lifters competing in the State meet may go all round the meet
	(user 2026-11-01), and they roam there while they wait for their turn (user 2026-11-06).
]]
-- The arena once built (nil before).
function StateArenaVenue.venue(): Venue?
	return venue
end

function StateArenaVenue.setCompetitor(player: Player, on: boolean)
	local old = competitors[player]
	if old then
		old:Disconnect()
		competitors[player] = nil
	end
	local character = player.Character
	if character == nil then
		return
	end
	if on then
		local group = StateArenaConfig.CompetitorGroup
		setGroup(character, group)
		competitors[player] = character.DescendantAdded:Connect(function(part)
			if part:IsA("BasePart") then
				part.CollisionGroup = group
			end
		end)
	else
		setGroup(character, "Default")
	end
end

-- The meet area's barrier group and the competitors' group, which do not collide with each other (once).
function StateArenaVenue.registerCollisionGroups()
	local barrier, competitor = StateArenaConfig.MeetBarrierGroup, StateArenaConfig.CompetitorGroup
	for _, group in ipairs({ barrier, competitor }) do
		if not PhysicsService:IsCollisionGroupRegistered(group) then
			PhysicsService:RegisterCollisionGroup(group)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(barrier, competitor, false)
	-- (a group made after the ghosts' own touches them again: a competitor must not bump into the copy of their own body)
	if PhysicsService:IsCollisionGroupRegistered(MeetFigures.GhostGroup) then
		for _, group in ipairs({ barrier, competitor }) do
			PhysicsService:CollisionGroupSetCollidable(MeetFigures.GhostGroup, group, false)
		end
	end
end

-- Builds the arena once and returns it (later calls return the same one), or nil and the reason.
function StateArenaVenue.build(): (Venue?, string?)
	if venue then
		return venue, nil
	end
	local probe = RoomProps.propCopy("StandWedge", 1)
	if probe == nil then
		return nil, "the StateArena_01 models did not load"
	end
	probe:Destroy()
	StateArenaVenue.registerCollisionGroups()
	local frame = CFrame.new(StateArenaConfig.Origin)
	local model = Instance.new("Model")
	model.Name = MODEL_NAME

	local function solid(name: string, size: Vector3, at: CFrame): BasePart
		return hide(BuildParts.placed(model, name, size, frame * at, looks.Glass))
	end
	local function place(parent: Instance, item: string, at: CFrame, name: string?): Model?
		return placeIn(frame, parent, item, at, name)
	end
	-- A hidden wall of the meet area: in the barrier collision group, which competing lifters pass through.
	local function meetBarrier(part: BasePart): BasePart
		part.CollisionGroup = StateArenaConfig.MeetBarrierGroup
		return part
	end

	-- ---------------------------------------------------------------- the floor
	place(model, "ArenaFloor", CFrame.identity)
	solid("Floor_Solid", Vector3.new(2 * FLOOR_WALL_R, 2, 2 * FLOOR_WALL_R), CFrame.new(0, -0.9, 0))

	-- ---------------------------------------------------------------- the bowl and the roof, slice by slice
	-- (hidden, so Roblox's own camera goes straight through them: HallCameraGuard stops it)
	local function stopsCamera(part: BasePart)
		CollectionService:AddTag(part, NationalsConfig.CameraBlockTag)
	end
	local function slope(name: string, turn: CFrame, from: Vector2, to: Vector2)
		local run, rise = to.X - from.X, to.Y - from.Y
		local mid = (from + to) / 2
		local tilt = math.atan2(rise, run)
		stopsCamera(solid(name, Vector3.new(chord(to.X), 1, math.sqrt(run * run + rise * rise)),
			turn * CFrame.new(0, mid.Y, -mid.X) * CFrame.Angles(tilt, 0, 0) * CFrame.new(0, -0.5, 0)))
	end
	local function ring(name: string, turn: CFrame, r0: number, r1: number, y0: number, y1: number): BasePart
		return solid(name, Vector3.new(chord(r1), y1 - y0, r1 - r0), turn * CFrame.new(0, (y0 + y1) / 2, -(r0 + r1) / 2))
	end
	for k = 0, WEDGES - 1 do
		local turn = CFrame.Angles(0, k * WEDGE, 0)
		place(model, "StandWedge", turn, "Stand_" .. k)
		-- THE CROWD (user 2026-12-28: "we need to add a crowd to state"): blocky fans in the seats of both tiers, one section a
		-- slice, in turn in four sets of colours. They only sit there: no collision, no touch, no shadows.
		placeIn(frame, model, if k % 2 == 0 then "StateCrowdLowerA" else "StateCrowdLowerB", turn, "CrowdLower_" .. k, k % 4 + 1)
		placeIn(frame, model, "StateCrowdUpper", turn, "CrowdUpper_" .. k, (k + 2) % 4 + 1)
		place(model, "DomeWedge", turn, "Dome_" .. k)
		if BACK_WALL_SLICES[k] then
			meetBarrier(solid("FloorWall_" .. k, Vector3.new(chord(FLOOR_WALL_R), StateArenaConfig.MeetBarrierHeightStuds,
				FLOOR_WALL_R - FLOOR_R), turn * CFrame.new(0, StateArenaConfig.MeetBarrierHeightStuds / 2, -(FLOOR_R + FLOOR_WALL_R) / 2)))
		else
			ring("FloorWall_" .. k, turn, FLOOR_R, FLOOR_WALL_R, 0, FLOOR_WALL_TOP)
		end
		slope("LowerTier_" .. k, turn, LOWER_SLOPE[1], LOWER_SLOPE[2])
		ring("Walkway_" .. k, turn, WALK_R0, WALK_R1, 0, WALK_Y)
		ring("WalkStep_" .. k, turn, WALK_R1 - 1.5, WALK_R1, WALK_Y, WALK_STEP_Y)
		slope("UpperTier_" .. k, turn, UPPER_SLOPE[1], UPPER_SLOPE[2])
		-- (the upper stand's upright front, behind whoever stands on the walkway: the camera slipped in under the seats there and
		--  the whole picture was dark concrete, Studio 2026-12-30. Only for the camera: nobody is stopped by it.)
		local front = ring("UpperFront_" .. k, turn, WALK_R1, WALK_R1 + 1, WALK_Y, UPPER_SLOPE[1].Y)
		front.CanCollide = false
		stopsCamera(front)
		stopsCamera(ring("Suites_" .. k, turn, SUITE_R0, SUITE_R1, 0, SUITE_TOP))
		stopsCamera(ring("OuterWall_" .. k, turn, WALL_R0, WALL_R1, 0, WALL_TOP))
	end

	-- ---------------------------------------------------------------- hung from the roof
	local cube = place(model, "CentreCube", CFrame.new(0, CUBE_Y, 0))
	local cubeScreens = cube and cube:FindFirstChild("CentreCube_Screens", true) :: BasePart?
	-- Its four screens follow the meet's biggest moment (StateArenaShow, user 2026-11-10); STATE CHAMPIONSHIP between.
	local cubeOut: { Vector3 } = {}
	for _, out in ipairs({ Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }) do
		table.insert(cubeOut, frame:VectorToWorldSpace(out))
	end
	StateArenaShow.attach(cubeScreens, cubeOut, model)
	-- Where the arena is, for each player's StateArenaLights (dark only for those inside it).
	model:SetAttribute("ArenaCentre", frame.Position)
	model:SetAttribute("ArenaRadius", WALL_R1)
	model:SetAttribute("ArenaTop", WALL_TOP + 40)
	place(model, "ArenaFlag", CFrame.new(FLAG_AT))
	for i, k in ipairs(BANNER_WEDGES) do
		local a = k * WEDGE
		place(model, "ArenaBanner", CFrame.Angles(0, a, 0) * CFrame.new(0, BANNER_Y, -BANNER_R) * CFrame.Angles(0, math.pi, 0),
			"Banner_" .. i)
	end
	for i, a in ipairs({ math.pi / 2, 3 * math.pi / 2 }) do
		local sign = place(model, "NameSign",
			CFrame.Angles(0, a, 0) * CFrame.new(0, NAME_SIGN_Y, -NAME_SIGN_R) * CFrame.Angles(0, math.pi, 0), "NameSign_" .. i)
		local screen = sign and sign:FindFirstChild("NameSign_Screen", true) :: BasePart?
		if screen then
			-- It shows the meet's biggest moment too, like the cube (StateArenaShow; STATE CHAMPIONSHIP between).
			StateArenaShow.addWideScreen(screen, towardMiddle(frame, screen))
		end
	end

	-- Props from other files (not made in the arena's frame): their pivot, the bottom centre, goes on the spot,
	-- facing `toward` (in the arena's frame).
	local function prop(parent: Instance, name: string, item: string, at: Vector3, toward: Vector3): Model?
		local copy = RoomProps.propCopy(item, 1)
		if copy then
			copy.Name = name
			local world = frame * at
			copy:PivotTo(CFrame.lookAt(world, world + frame:VectorToWorldSpace(toward)))
			copy.Parent = parent
		end
		return copy
	end
	-- What stands only during a meet (not in the world between meets), and only between them.
	local meetArea = Instance.new("Folder")
	meetArea.Name = "MeetArea"
	local lobby = Instance.new("Folder")
	lobby.Name = "SignUps"

	-- ---------------------------------------------------------------- the meet area's barricades
	local barricades = 0
	local function barricadeLine(from: Vector3, to: Vector3, out: Vector3)
		local length = (to - from).Magnitude
		local count = math.ceil(length / BARRICADE_W)
		for k = 0, count - 1 do
			barricades += 1
			prop(meetArea, "Barricade_" .. barricades, "Barricade", from + (to - from).Unit * (k + 0.5) * BARRICADE_W, out)
		end
		-- One hidden wall along the line, too high to jump over: only competing lifters pass (meetBarrier).
		local mid = (from + to) / 2
		local height = StateArenaConfig.MeetBarrierHeightStuds
		meetBarrier(solid("BarricadeLine_" .. barricades,
			Vector3.new(math.abs(to.X - from.X) + 1, height, math.abs(to.Z - from.Z) + 1), CFrame.new(mid.X, height / 2, mid.Z))).Parent = meetArea
	end
	barricadeLine(Vector3.new(-MEET_SIDE_X, 0, MEET_FRONT_Z), Vector3.new(MEET_SIDE_X, 0, MEET_FRONT_Z), -Vector3.zAxis)
	barricadeLine(Vector3.new(MEET_SIDE_X, 0, MEET_FRONT_Z), Vector3.new(MEET_SIDE_X, 0, MEET_SIDE_END_Z), Vector3.xAxis)
	barricadeLine(Vector3.new(-MEET_SIDE_X, 0, MEET_FRONT_Z), Vector3.new(-MEET_SIDE_X, 0, MEET_SIDE_END_Z), -Vector3.xAxis)

	-- ---------------------------------------------------------------- the warm-up area behind the gantries
	local warmUp = Instance.new("Folder")
	warmUp.Name = "WarmUp"
	warmUp.Parent = meetArea
	local warmUpRacks: { LocalMeetVenue.WarmUpRack } = {}
	for _, row in ipairs(WARMUP_ROWS) do
		local x = -row.halfWidth
		while x <= row.halfWidth + 0.01 do
			-- Working racks (user 2026-11-06): a lifter waiting for their turn can practise, like in a Local hall's warm-up room.
			local holder = Instance.new("Folder")
			holder.Name = "WarmUpRack_" .. #warmUpRacks + 1
			holder.Parent = warmUp
			local placed, problem = MockMeetArena.placeRack(holder, frame * Vector3.new(x, 0, row.z))
			if not placed then
				warn("[StateArenaVenue] a warm-up rack was not placed: " .. tostring(problem))
				break
			end
			local rack = holder:FindFirstChild("CompetitionRack") :: Model?
			if rack then
				StationVisuals.show(rack, nil)
			end
			local spotAt = frame * Vector3.new(x, 0, row.z - LocalMeetConfig.WarmUp.LiftSpotInFrontStuds)
			local point = BuildParts.placed(holder, "WarmUpPoint", Vector3.new(2, 4, 2), CFrame.new(spotAt + Vector3.new(0, 2, 0)), looks.Glass)
			hide(point)
			point.CanCollide = false
			point.CanQuery = false
			table.insert(warmUpRacks, {
				-- Numbered after the five halls' racks: one LocalMeetWarmUp serves them all.
				index = LocalMeetConfig.HallCount * LocalMeetConfig.MaxLifters + #warmUpRacks + 1,
				rack = rack,
				liftSpot = CFrame.lookAt(spotAt, spotAt - frame.ZVector),
				point = point,
			})
			x += WARMUP_RACK_SPACING
		end
	end
	for i, at in ipairs(PLATE_TREES) do
		prop(meetArea, "PlateTree_" .. i, "PlateTree", at, -Vector3.zAxis)
	end
	-- PERFORMANCE: the warm-up racks are many copies of one rack; none of them casts a shadow under the arena's lights.
	for _, part in ipairs(warmUp:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CastShadow = false
		end
	end

	-- TV cameras on the walkway between the tiers and on the floor's front corners.
	-- (the middle one a little to the side: a visitor arrives in the middle, and stood inside it, Studio 2026-12-23)
	for i, a in ipairs({ -0.3, 0.2, 0.34 }) do
		place(model, "CameraTripod", CFrame.Angles(0, a, 0) * CFrame.new(0, WALK_Y, -114) * CFrame.Angles(0, math.pi, 0),
			"Camera_" .. i)
	end
	for i, corner in ipairs({ { x = 62, turn = 1 }, { x = -62, turn = -1 } }) do
		place(model, "CameraTripod", CFrame.new(corner.x, 0, -34) * CFrame.Angles(0, math.pi + corner.turn * 0.5, 0),
			"FloorCamera_" .. i)
	end

	-- ---------------------------------------------------------------- lights
	-- A spotlight over each rack, and a ring of soft lights over the bowl (the dome's rim lights glow too).
	local function lamp(name: string, at: Vector3): BasePart
		local part = solid(name, Vector3.new(1, 1, 1), CFrame.new(at))
		part.CanCollide = false
		part.CanQuery = false
		return part
	end
	for i = 1, 8 do
		local a = (i - 0.5) * math.pi / 4
		local light = Instance.new("PointLight")
		light.Range = 60
		light.Brightness = 1.5
		light.Color = StarterGymConfig.LightColor
		local bowlLamp = lamp("BowlLight_" .. i, Vector3.new(120 * math.sin(a), 52, -120 * math.cos(a)))
		light.Parent = bowlLamp
		-- Dimmed for a meet on each spectator's screen (StateArenaLights).
		CollectionService:AddTag(bowlLamp, StateArenaShow.BowlLightTag)
	end

	-- ---------------------------------------------------------------- arriving and leaving
	-- On the main stand's walkway (slice 0: its aisle is at the other edge), facing the floor; the EXIT beside it,
	-- a sign on the upper tier's front wall over a hidden point carrying the prompt.
	-- They look ALONG the walkway, turned a little to the floor beside them: facing the floor, the camera behind them stood
	-- in the upper stand's seats and they never saw themselves (Studio 2026-12-23).
	local arrivalAt = frame * Vector3.new(0, WALK_Y, -(WALK_R0 + 1.4))
	local arrival = CFrame.lookAt(arrivalAt, arrivalAt + frame.XVector * math.cos(ARRIVAL_TURN) + frame.ZVector * math.sin(ARRIVAL_TURN))
	-- (Twice the size it was, user 2026-11-18: "make the exit sign in the back bigger"; on a phone it is the only way out.)
	-- (Its top stays under the upper tier's railing.)
	local exitSign = BuildParts.placed(model, "ExitSign", Vector3.new(12, 3.6, 0.3),
		frame * CFrame.new(6, WALK_Y + 3.1, -(WALK_R1 - 0.4)), looks.Glass)
	exitSign.Transparency = 0
	exitSign.CanCollide = false
	LocalMeetVenue.writeSign(exitSign, frame:VectorToWorldSpace(Vector3.zAxis), "EXIT", "BACK TO THE GYM", 40)
	local exitPoint = BuildParts.placed(model, "ExitPoint", Vector3.new(3, 4, 2),
		frame * CFrame.new(6, WALK_Y + 2, -(WALK_R1 - 2)), looks.Glass)
	hide(exitPoint)
	exitPoint.CanCollide = false
	exitPoint.CanQuery = false

	-- ---------------------------------------------------------------- signing up: THE STATE JOIN ZONE
	--[[
		(GAME_DESIGN §46, user 2026-12-17: "It should be in the State stadium", "the waiting room should not be the same room
		as local or regionals its a whole different building".) Between meets the floor in front of the main stand is the
		State waiting area: ONE zone of 40 seats (five rows of four MeetBench benches, the Local room's benches and seat
		spacing: bodies never overlap) facing the zone's screen (MockMeet_01's MeetBoard), which stands on the floor at the
		zone's far end and faces the main stand, so it is the first thing a player arriving there sees. Walking onto the zone sits a player down and signs them up (LocalRoomService
		runs it); it is in the sign-up folder, so like the old desk it is only there between meets. The desk itself went:
		sitting down is how a player signs up now.
	]]
	local signUpPoint = BuildParts.placed(lobby, "SignUpPoint", Vector3.new(2, 4, 2), frame * CFrame.new(0, 2, DESK_Z - 4), looks.Glass)
	hide(signUpPoint)
	signUpPoint.CanCollide = false
	signUpPoint.CanQuery = false
	local deskScreen: StyledScreen.Handle? = nil
	local joinZone: JoinZone? = nil
	do
		local seats: { Seat } = {}
		local floorParts: { BasePart } = {}
		local zoneLook = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(214, 44, 56) }
		local edgeLook = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) }
		local function flat(name: string, x0: number, z0: number, x1: number, z1: number, y0: number, y1: number,
			look: StarterGymConfig.Look): BasePart
			local part = BuildParts.decor(BuildParts.placed(lobby, name, Vector3.new(x1 - x0, y1 - y0, z1 - z0),
				frame * CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), look))
			part.CastShadow = false
			return part
		end
		-- the red zone floor 0.02 over the floor's walking surface (0.1), a white edge 0.05 over that (nothing flickers)
		local W, Z0, Z1 = JOIN_HALF_W, JOIN_Z0, JOIN_Z1
		table.insert(floorParts, flat("JoinZone_Floor", -W, Z0, W, Z1, 0.12, 0.17, zoneLook))
		flat("JoinZone_EdgeFront", -W, Z0, W, Z0 + 0.6, 0.17, 0.22, edgeLook)
		flat("JoinZone_EdgeBack", -W, Z1 - 0.6, W, Z1, 0.17, 0.22, edgeLook)
		flat("JoinZone_EdgeLeft", -W, Z0, -W + 0.6, Z1, 0.17, 0.22, edgeLook)
		flat("JoinZone_EdgeRight", W - 0.6, Z0, W, Z1, 0.17, 0.22, edgeLook)
		for row, rowZ in ipairs(JOIN_ROW_ZS) do
			for bench, benchX in ipairs(JOIN_BENCH_XS) do
				local copy = prop(lobby, string.format("JoinZone_Bench%d_%d", row, bench), "MeetBench", Vector3.new(benchX, 0.1, rowZ),
					Vector3.zAxis)
				if copy then
					copy:ScaleTo(JOIN_BENCH_SCALE)
				end
				solid(string.format("JoinZone_Bench%d_%d_Solid", row, bench),
					Vector3.new(10 * JOIN_BENCH_SCALE, JOIN_SEAT_TOP, 2 * JOIN_BENCH_SCALE),
					CFrame.new(benchX, 0.1 + JOIN_SEAT_TOP / 2, rowZ)).Parent = lobby
				for _, offset in ipairs({ -2.6, 2.6 }) do
					local seat = Instance.new("Seat")
					seat.Name = string.format("JoinZone_Seat%d", #seats + 1)
					seat.Size = Vector3.new(2, 0.2, 1.6)
					local seatAt = frame * Vector3.new(benchX + offset, 0.1 + JOIN_SEAT_TOP - 0.1, rowZ)
					seat.CFrame = CFrame.lookAt(seatAt, seatAt + frame.ZVector)
					seat.Anchored = true
					seat.CanCollide = false
					seat.CanTouch = false -- (only the server sits a player: walking onto the zone)
					seat.Disabled = true
					seat.Transparency = 1
					seat.CastShadow = false
					seat.Parent = lobby
					table.insert(seats, seat)
				end
			end
		end
		-- the zone's screen, standing on the floor at the zone's far end, facing the benches and the main stand
		local screen: BasePart? = nil
		local board = RoomProps.propCopy("MeetBoard", 1)
		local piece = board and board:FindFirstChild("MeetBoard_Screen", true) :: BasePart?
		if board and piece then
			board.Name = "JoinZone_Screen"
			board:ScaleTo(JOIN_SCREEN_SCALE)
			MockMeetArena.hangOnWall(board, piece, frame * Vector3.new(0, 0, JOIN_SCREEN_BACK_Z), -frame.ZVector,
				frame * Vector3.new(0, JOIN_SCREEN_Y, JOIN_SCREEN_BACK_Z))
			-- standing ON the floor (Studio 2026-12-17: hung higher it floated)
			local box, size = board:GetBoundingBox()
			local bottom = box.Position.Y - size.Y / 2
			board:PivotTo(board:GetPivot() + Vector3.new(0, (frame * Vector3.new(0, 0.1, 0)).Y - bottom, 0))
			for _, part in ipairs(board:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CastShadow = false
				end
			end
			board.Parent = lobby
			screen = piece
		elseif board then
			board:Destroy()
		end
		if #seats > 0 then
			-- (a player getting up or turned away stands just outside the zone on the main stand's side, facing it)
			local outAt = frame * Vector3.new(0, 3, Z0 - 4)
			joinZone = {
				index = 1,
				centre = frame * Vector3.new(0, 0, (Z0 + Z1) / 2),
				low = frame * Vector3.new(-W, -1, Z0),
				high = frame * Vector3.new(W, 12, Z1),
				seats = seats,
				floor = floorParts,
				screen = screen,
				screenFace = if screen then StyledScreen.faceToward(screen, -frame.ZVector) else Enum.NormalId.Front,
				outSpot = CFrame.lookAt(outAt, outAt + frame.ZVector),
			}
			-- (no desk prompt: sitting down signs up; LocalMeetService skips a sign-up point marked like this)
			signUpPoint:SetAttribute("NoDeskPrompt", true)
		end
	end
	-- The weigh-in booths with their shower curtains (user 2026-11-06), either side of the join zone. Scenery: weigh-in
	-- is automatic.
	for i, x in ipairs(BOOTH_XS) do
		if prop(lobby, "WeighBooth_" .. i, "WeighBooth", Vector3.new(x, 0, DESK_Z), -Vector3.zAxis) then
			solid("WeighBooth_" .. i .. "_Solid", Vector3.new(6, 8, 5), CFrame.new(x, 4, DESK_Z)).Parent = lobby
		end
	end

	-- ---------------------------------------------------------------- the awards stage (kept out until the end)
	local awards, backdropTitle, podiumSpots = LocalMeetVenue.awardsStage(frame.Position)
	local lobbyAt = frame * Vector3.new(0, 0, LOBBY_Z)

	-- ---------------------------------------------------------------- a meet's racks, built for how many have signed up
	local floor = Instance.new("Folder")
	floor.Name = "Racks"
	floor.Parent = model
	local platforms: { LocalMeetVenue.Platform } = {}

	local function buildRack(index: number, count: number, perRack: number): string?
		local x = rackX(index, count)
		local half = PLATFORM_SIZE / 2
		local rack = Instance.new("Folder")
		rack.Name = "Rack_" .. index
		rack.Parent = floor
		-- MockMeet_01's platform was not made in the arena's frame: its pivot (the bottom centre) goes on the spot.
		local platform = RoomProps.propCopy("MeetPlatform", 1)
		if platform then
			platform.Name = "Platform"
			platform:PivotTo(frame * CFrame.new(x, 0, 0))
			platform.Parent = rack
		else
			BuildParts.box(rack, "Platform_Top", frame * Vector3.new(x - half, 0, -half),
				frame * Vector3.new(x + half, PLATFORM_HEIGHT, half), looks.Wood)
		end
		solid("Platform_Solid", Vector3.new(PLATFORM_SIZE + 0.6, PLATFORM_HEIGHT, PLATFORM_SIZE + 0.6),
			CFrame.new(x, PLATFORM_HEIGHT / 2, 0)).Parent = rack
		-- As on a Local meet's platform: the rack, the referees' chairs and lights, which make way for the awards.
		local gear, lamps, refSeats, problem = LocalMeetVenue.platformGear(rack, frame * Vector3.new(x, 0, 0), index)
		if gear == nil then
			return problem
		end
		local gantry = place(rack, "RackGantry", CFrame.new(x, 0, GANTRY_BEHIND), "Gantry")
		-- The CENTRAL backdrop inside the gantry, from under the screen to the floor.
		local banner = place(rack, "GantryBanner", CFrame.new(x, 0, GANTRY_BEHIND), "GantryBanner")
		local screen = gantry and gantry:FindFirstChild("RackGantry_Screen", true) :: BasePart?
		-- The lifter on this rack: their name, lift, weight and result, and their minigame live (MeetLiveScreens).
		local displayPart = screen or BuildParts.placed(rack, "RackScreen", Vector3.new(20, 9, 0.3),
			frame * CFrame.new(x, 24, GANTRY_BEHIND), looks.Gadget)
		-- (its own words while nobody is on the rack: it said LOCAL MEET, the display's default, 2026-12-10)
		local idle: LifterDisplay.Idle = { name = "OPEN", line = "SIGN UP IN MEETS TO LIFT HERE",
			facts = { "STATE MEET", "COINS X3", "TOP 3 EARN TITLES" } }
		local display = LifterDisplay.build(displayPart, frame:VectorToWorldSpace(-Vector3.zAxis), index, MeetConfig.LiftOrder,
			nil, idle)
		local towardBenches = frame:VectorToWorldSpace(Vector3.zAxis)
		-- The same up on the back of the gantry's screen, for the lifters behind it (user 2026-11-08: "on top as well"). An invisible
		-- holder on the black backing carries it: nothing new to see but the screen.
		if screen then
			local back = Instance.new("Part")
			back.Name = "RackGantry_BackScreen"
			back.Anchored = true
			back.CanCollide = false
			back.CanTouch = false
			back.CanQuery = false
			back.CastShadow = false
			back.Transparency = 1
			back.Size = Vector3.new(screen.Size.X, screen.Size.Y, 0.05)
			local at = screen.Position + towardBenches * BACK_SCREEN_BEHIND
			back.CFrame = CFrame.lookAt(at, at + towardBenches)
			back.Parent = rack
			display = LifterDisplay.together(display, LifterDisplay.build(back, towardBenches, index, MeetConfig.LiftOrder, true,
				idle))
		end
		-- Lower down on the back of the banner, facing the benches: the rack's lifting order (who is up, on deck, in the hole, ...).
		local cloth = banner and banner:FindFirstChild("GantryBanner_Cloth", true)
		-- (Studio 2026-11-26: the end-of-meet scene starts behind it, and the scene's spot and camera find walls by raycast
		-- while decor can't be hit or walked into: the pair faced the cloth from a step away and the camera set up on its far
		-- side, showing only the cloth) a solid backdrop now, as it looks. Every walk goes round it (the gaps beside it).
		if cloth and cloth:IsA("BasePart") then
			cloth.CanQuery = true
			cloth.CanCollide = true
			-- the State meet's approved Roville banner on the side the crowd sees (user 2026-12-09 "Yes, put them up"), its badge
			-- filling the banner; the model's raised CENTRAL / STATE CHAMPIONSHIP letters and its two yellow stripes are hidden
			-- (user 2026-12-17: "Central overlaps with the icon. The icon should be big on the banner"), as on the Nationals
			-- banners. (1.15: the badge picture is 81% badge, 19% clear margin; at 1.15 the badge fills about 93% of the
			-- banner's height, the clear margin is cut off)
			for _, piece in ipairs({ "GantryBanner_Logo", "GantryBanner_Trim" }) do
				local old = banner and banner:FindFirstChild(piece, true)
				if old and old:IsA("BasePart") then
					old.Transparency = 1
					old.CastShadow = false
				end
			end
			MeetBannerArt.show(cloth, StyledScreen.faceToward(cloth, frame:VectorToWorldSpace(-Vector3.zAxis)), "State", 1.15)
		end
		local orderBoard = RoomProps.propCopy("MeetBoard", 1)
		local orderScreen = orderBoard and orderBoard:FindFirstChild("MeetBoard_Screen", true)
		local showOrder: ((heading: string, lines: { string }) -> ())? = nil
		if cloth and cloth:IsA("BasePart") and orderBoard and orderScreen and orderScreen:IsA("BasePart") then
			orderBoard.Name = "LiftingOrderBoard"
			orderBoard:ScaleTo(BENCH_SCREEN_SCALE)
			MockMeetArena.hangOnWall(orderBoard, orderScreen, cloth.Position + towardBenches * (cloth.Size.Z / 2 + 0.02), towardBenches,
				frame * Vector3.new(x, BENCH_SCREEN_Y, GANTRY_BEHIND))
			orderBoard.Parent = rack
			local written = StyledScreen.build(orderScreen, StyledScreen.faceToward(orderScreen, towardBenches), "LIFTING ORDER",
				{ "WAITING FOR THE ROUND" }, "chevron")
			showOrder = function(heading: string, lines: { string })
				written.setTag(heading)
				-- Always ORDER_BOARD_ROWS rows, so a short list keeps each name on one line; empty rows show no marker.
				local rows = table.clone(lines)
				while #rows < ORDER_BOARD_ROWS do
					table.insert(rows, "")
				end
				written.setLines(rows)
				local holder = written.gui:FindFirstChild("Lines", true)
				for row, line in ipairs(rows) do
					local marker = holder and holder:FindFirstChild("Marker_" .. row)
					if line == "" and marker and marker:IsA("GuiObject") then
						marker.Visible = false
					end
				end
			end
		elseif orderBoard then
			orderBoard:Destroy()
		end
		-- (Studio 2026-11-26: it stood in the way of the podium ceremony, on the walk from the line to the blocks and in front
		-- of the camera) in with the rack's gear, so it makes way for the awards stage too (LocalMeetVenue.showAwards).
		place(gear, "JudgesTable", CFrame.new(x, 0, -JUDGES_IN_FRONT) * CFrame.Angles(0, math.pi, 0), "Judges")
		local spotlight = Instance.new("SpotLight")
		spotlight.Face = Enum.NormalId.Bottom
		spotlight.Range = 70
		spotlight.Angle = 50
		spotlight.Brightness = 4
		spotlight.Color = StarterGymConfig.LightColor
		local lampPart = solid("RackLight", Vector3.new(1, 1, 1), CFrame.new(x, 58, -2))
		lampPart.CanCollide = false
		lampPart.CanQuery = false
		lampPart.Parent = rack
		spotlight.Parent = lampPart
		-- Spotlit while a lifter is on this rack, dim otherwise, on each player's screen in the arena (StateArenaLights).
		lampPart:SetAttribute("Rack", index)
		lampPart:SetAttribute(StateArenaShow.ActiveAttribute, false)
		CollectionService:AddTag(lampPart, StateArenaShow.RackLightTag)
		-- The frame's LookVector (-Z) points at the main stand: the lifter walks in from behind the rack and faces it.
		local spot = frame * Vector3.new(x, PLATFORM_HEIGHT, LIFT_SPOT_BEHIND)
		local staff = Instance.new("Folder")
		staff.Name = "Staff"
		staff.Parent = rack
		-- The way out: from the chalk stand behind the banner, round it through the gap beside it, along behind the platform to its middle.
		local chalk = LocalMeetConfig.Chalk
		local side = if index % 2 == 1 then -1 else 1
		local waitAt = frame * Vector3.new(x, 0, WAIT_Z)
		-- A soft light over the chalk stand: behind the banner it was so dark that the lifter looked blue and the coach's face
		-- could not be seen in his big moment (overnight play test 2026-12-29). No shadows, so it costs next to nothing.
		do
			local chalkLamp = solid("ChalkLight", Vector3.new(1, 1, 1), CFrame.new(x, 9, WAIT_Z))
			chalkLamp.CanCollide = false
			chalkLamp.CanQuery = false
			chalkLamp.Parent = rack
			local glow = Instance.new("PointLight")
			glow.Range = 20
			glow.Brightness = 1
			glow.Color = Color3.fromRGB(255, 236, 210)
			glow.Shadows = false
			glow.Parent = chalkLamp
		end
		-- Where the coach waits between turns, and where they follow the lifter out to, to watch from beside the gap.
		local coachRest = frame * Vector3.new(x + side * COACH_REST_FROM_RACK, 0, COACH_REST_Z)
		local coachWatch = frame * Vector3.new(x + side * COACH_WATCH_FROM_RACK, 0, COACH_WATCH_Z)
		-- The gap may be shared with the next rack, running at the same time: each lifter keeps to their own side of it.
		local lifterLine = x + side * LIFTER_LINE_FROM_RACK
		-- The cheering zones: invisible, touching nothing (MeetCheering tests who stands in them).
		local function cheerZone(name: string, at: CFrame, size: Vector3)
			local zone = Instance.new("Part")
			zone.Name = name
			zone.Anchored = true
			zone.CanCollide = false
			zone.CanTouch = false
			zone.CanQuery = false
			zone.CastShadow = false
			zone.Transparency = 1
			zone.Size = size
			zone.CFrame = at
			zone:SetAttribute(CheerConfig.ZoneRackAttribute, index)
			CollectionService:AddTag(zone, CheerConfig.ZoneTag)
			zone.Parent = rack
		end
		local standsNear, standsFar = MEET_FRONT_Z - 0.5, -WALL_R0
		cheerZone("CheerZone_Stands", frame * CFrame.new(x, STANDS_ZONE_TOP / 2 - 2, (standsNear + standsFar) / 2),
			Vector3.new(2 * STANDS_ZONE_HALF_WIDTH, STANDS_ZONE_TOP + 4, standsNear - standsFar))
		-- The benches behind the stand and real seats on them, enough for this rack's lifters: a lifter gets up by jumping.
		local seats: { Seat } = {}
		local seatAround: { [Seat]: { Vector3 } } = {}
		local benchCount = 0
		local seatsLeft = math.clamp(perRack, 1, SEATS_PER_ROW * #BENCH_ROW_ZS)
		for row, rowZ in ipairs(BENCH_ROW_ZS) do
			local inRow = math.min(seatsLeft, SEATS_PER_ROW)
			seatsLeft -= inRow
			if inRow <= 0 then
				break
			end
			-- The benches under the row: one for 1 or 2 lifters, two for more.
			local benches = if inRow <= 2 then 1 else 2
			for bench = 1, benches do
				benchCount += 1
				local benchX = x + (bench - (benches + 1) / 2) * BENCH_LENGTH
				local copy = prop(rack, "WaitBench_" .. benchCount, "MeetBench", Vector3.new(benchX, 0, rowZ), -Vector3.zAxis)
				if copy then
					copy:ScaleTo(BENCH_SCALE)
				end
				solid("WaitBench_" .. benchCount .. "_Solid", Vector3.new(BENCH_LENGTH, BENCH_SEAT_TOP, BENCH_DEPTH),
					CFrame.new(benchX, BENCH_SEAT_TOP / 2, rowZ)).Parent = rack
			end
			-- The row's seats, handed out from the caller's side outward (a small field sits together, by the caller).
			local offsets: { number } = {}
			for k = 1, inRow do
				table.insert(offsets, (k - (inRow + 1) / 2) * SEAT_GAP)
			end
			table.sort(offsets, function(a: number, b: number)
				return math.abs(a - side * CALLER_ASIDE) < math.abs(b - side * CALLER_ASIDE)
			end)
			for _, offset in ipairs(offsets) do
				local seat = Instance.new("Seat")
				seat.Name = "BenchSeat"
				seat.Size = Vector3.new(2, 0.2, 1.6)
				seat.CFrame = CFrame.lookAt(frame * Vector3.new(x + offset, BENCH_SEAT_TOP - 0.1, rowZ),
					frame * Vector3.new(x + offset, BENCH_SEAT_TOP - 0.1, rowZ - 1))
				seat.Anchored = true
				seat.CanCollide = false
				seat.CanTouch = false
				seat.Disabled = true
				seat.Transparency = 1
				seat.CastShadow = false
				seat.Parent = rack
				table.insert(seats, seat)
				if row > 1 then
					-- Round the nearer end of the front row (its own side of the rack; the middle seat by the caller's side).
					local endX = x + (if offset ~= 0 then math.sign(offset) else side) * ROW_END_X
					seatAround[seat] = { frame * Vector3.new(endX, 0, rowZ - SEAT_TO_LANE),
						frame * Vector3.new(endX, 0, BENCH_ROW_ZS[1] - SEAT_TO_LANE) }
				end
			end
		end
		-- The caller (user 2026-11-06), behind the banner where the lifters wait: who is up, on deck and in the hole.
		local callerAt = frame * Vector3.new(x + side * CALLER_ASIDE, 0, CALLER_Z)
		local callerLine = MeetFigures.build(rack, "Caller", callerAt, frame * Vector3.new(x + side * CALLER_ASIDE, 0, BENCH_Z))
		local caller = rack:FindFirstChild("Caller")
		if caller then
			caller:SetAttribute("RackIndex", index)
			CollectionService:AddTag(caller, StateArenaConfig.CallerTag)
		end
		table.insert(platforms, {
			index = index,
			liftSpot = CFrame.lookAt(spot, spot + frame.LookVector),
			waitSpot = CFrame.lookAt(waitAt, waitAt - frame.ZVector),
			walkOut = {
				frame * Vector3.new(lifterLine, 0, BEHIND_BANNERS_Z),
				frame * Vector3.new(lifterLine, 0, WALK_LINE_Z),
				frame * Vector3.new(x, 0, WALK_LINE_Z),
			},
			-- The walk style starts as they draw level with their banner (user 2026-11-11).
			styleFrom = frame * Vector3.new(lifterLine, 0, GANTRY_BEHIND),
			straightToLine = true,
			rack = gear:FindFirstChild("CompetitionRack") :: Model?,
			privateTags = {},
			display = display,
			lamps = lamps,
			refSeats = refSeats,
			stageLight = nil,
			coachSpot = coachRest,
			coachDoorSpot = CFrame.lookAt(coachWatch, Vector3.new(spot.X, coachWatch.Y, spot.Z)),
			coachWay = {
				frame * Vector3.new(x + side * COACH_LINE_FROM_RACK, 0, BEHIND_BANNERS_Z),
				frame * Vector3.new(x + side * COACH_LINE_FROM_RACK, 0, COACH_WAY_FRONT_Z),
			},
			coachBackVia = frame * Vector3.new(x + side * COACH_ROUND_FROM_RACK, 0, COACH_ROUND_Z),
			coachFrontVia = nil,
			-- Chalking up: a line from the banner back, stand, lifter, and on squat the coach behind them. All clear of the way out.
			coachBackSpot = CFrame.lookAt(waitAt + frame.ZVector * chalk.CoachBehindStuds, waitAt),
			coachFrontSpot = CFrame.lookAt(waitAt - frame.ZVector * chalk.CoachFrontAheadStuds
				- frame.RightVector * side * chalk.CoachFrontSideStuds, waitAt),
			chalkStandSpot = CFrame.lookAt(waitAt - frame.ZVector * chalk.StandAheadStuds,
				waitAt - frame.ZVector * chalk.StandAheadStuds + frame.RightVector * side),
			chalkCentre = waitAt - frame.ZVector * 0.2 + Vector3.new(0, 2.8, 0),
			chalkOut = frame.RightVector * side,
			gear = gear,
			gearHome = rack,
			staff = staff,
			coachLine = nil,
			headRefLine = nil,
			spotters = {},
			spotterLift = nil,
			seats = seats,
			seatLane = SEAT_LANE,
			seatAround = seatAround,
			callerLine = callerLine,
			caller = if caller and caller:IsA("Model") then caller else nil,
			orderBoard = showOrder,
		})
		return nil
	end

	local function setFloor(racks: number, perRack: number): string?
		table.clear(platforms)
		floor:ClearAllChildren()
		lobby.Parent = if racks == 0 then model else nil
		meetArea.Parent = if racks == 0 then nil else model
		for index = 1, racks do
			local problem = buildRack(index, racks, perRack)
			if problem then
				return problem
			end
		end
		-- The lifters' cheering zone (§36.4): the whole meet area, where each picks which lifter to cheer for.
		if racks > 0 then
			local area = Instance.new("Part")
			area.Name = "CheerZone_MeetArea"
			area.Anchored = true
			area.CanCollide = false
			area.CanTouch = false
			area.CanQuery = false
			area.CastShadow = false
			area.Transparency = 1
			local far = FLOOR_WALL_R
			area.Size = Vector3.new(2 * MEET_SIDE_X, WALK_Y, far - MEET_FRONT_Z)
			area.CFrame = frame * CFrame.new(0, WALK_Y / 2 - 1, (MEET_FRONT_Z + far) / 2)
			area:SetAttribute(CheerConfig.ZoneChoiceAttribute, true)
			CollectionService:AddTag(area, CheerConfig.ZoneTag)
			area.Parent = floor
		end
		return nil
	end

	local function inMeetArea(point: Vector3): boolean
		local seen = frame:PointToObjectSpace(point)
		return math.abs(seen.X) < MEET_SIDE_X and seen.Z > MEET_FRONT_Z and seen.Y < WALK_Y
	end

	setFloor(0, 0)
	model.Parent = Workspace
	venue = {
		model = model,
		joinZone = joinZone,
		frame = frame,
		arrival = arrival,
		exitPoint = exitPoint,
		meet = {
			model = model,
			arrival = arrival,
			lobbySpot = CFrame.lookAt(lobbyAt, lobbyAt + frame.ZVector),
			lobbyRows = 1, -- (a second row would stand in the join zone, and sign up)
			platforms = platforms,
			signUpPoint = signUpPoint,
			exitPoint = exitPoint,
			scoreboard = nil,
			banner = nil,
			deskScreen = deskScreen,
			backdropTitle = backdropTitle,
			awards = awards,
			podiumSpots = podiumSpots,
			warmUpRacks = warmUpRacks,
		},
		setFloor = setFloor,
		inMeetArea = inMeetArea,
	}
	return venue, nil
end

--[[
	Builds the arena's ENTRANCE BUILDING across the plaza in front of the gym
	(StateArena_01's ArenaEntrance: the brick base with three arches, the ribbed
	drum and the dome), facing the gym's doors, on hidden solid walls, with its
	sign, and returns the invisible point in front of its middle doors (tagged
	StateArenaConfig.EntranceTag), or nil when the model did not load.
]]
-- The entrance building's floating sign's lines (the event, the next State meet's timer).
function StateArenaVenue.setEntranceLines(lines: { string })
	local sign = entranceSign
	if sign then
		sign.setLines(lines)
	end
end

function StateArenaVenue.buildEntrance(): BasePart?
	local existing = Workspace:FindFirstChild(ENTRANCE_NAME)
	if existing then
		return existing:FindFirstChild("DoorPoint") :: BasePart?
	end
	local building = RoomProps.propCopy("ArenaEntrance", 1)
	if building == nil then
		warn("[StateArenaVenue] the entrance building's model did not load")
		return nil
	end
	local model = Instance.new("Model")
	model.Name = ENTRANCE_NAME
	building.Name = "ArenaEntrance"
	building.Parent = model
	-- The building's own frame: its middle at 0,0,0, the arches toward -Z, the brick front ENTRANCE_FRONT out.
	-- Scaled up evenly by S = ENTRANCE_SCALE about that middle, then turned so that front faces ENTRANCE_FACING (its
	-- local -Z turned onto it), the front at ENTRANCE_DOOR. Every size and distance in the building's frame below is the
	-- modelled one times S (the door point and the prompt stay player-sized).
	local S = ENTRANCE_SCALE
	local frontLocal = (ENTRANCE_R * math.cos(1.5 * WEDGE) + 0.5) * S
	local facing = ENTRANCE_FACING.Unit
	local turn = math.atan2(-facing.X, -facing.Z)
	local here = CFrame.new(ENTRANCE_DOOR - facing * frontLocal) * CFrame.Angles(0, turn, 0)
	-- (ScaleTo scales about the model's pivot; moving the pivot S times as far from the frame's middle makes it a
	-- scale about the middle.)
	local pivot = building:GetPivot()
	building:ScaleTo(building:GetScale() * S)
	building:PivotTo(here * (CFrame.new(pivot.Position * S) * pivot.Rotation))
	local sign = building:FindFirstChild("ArenaEntrance_SignScreen", true) :: BasePart?
	if sign == nil then
		model:Destroy()
		warn("[StateArenaVenue] the entrance building's model is missing its sign")
		return nil
	end

	-- Hidden solid walls (in the building's frame): one per slice round the round part, and the flat front.
	local function solid(name: string, size: Vector3, at: CFrame)
		hide(BuildParts.placed(model, name, size, here * at, looks.Glass))
	end
	for k = 0, WEDGES - 1 do
		if k ~= 0 and k ~= 1 and k ~= WEDGES - 1 then
			solid("Wall_" .. k, Vector3.new(chord(ENTRANCE_R), 24, 3) * S,
				CFrame.Angles(0, k * WEDGE, 0) * CFrame.new(0, 12 * S, -(ENTRANCE_R - 1.5) * S))
		end
	end
	local frontHalf = ENTRANCE_R * math.sin(1.5 * WEDGE) * S
	solid("Front_Solid", Vector3.new(2 * frontHalf, 24 * S, 3 * S), CFrame.new(0, 12 * S, -frontLocal + 1.5 * S))

	-- The sign: STATE ARENA and the next State meet's timer as big floating text high over the MIDDLE of the building,
	-- in the game's style (user 2026-11-18: "make it float on top the building and make the text bigger, Same with ...
	-- state meet", then "put it higher and put it in the middle, and put the timers for the meets like nationals"). Its
	-- board on the front comes off. LocalMeetService writes the timer every second.
	for _, piece in ipairs({ "ArenaEntrance_SignScreen", "ArenaEntrance_SignFrame" }) do
		local part = building:FindFirstChild(piece, true)
		if part then
			part:Destroy()
		end
	end
	local _, buildingSize = building:GetBoundingBox()
	entranceSign = StyledScreen.floatAbove(model, here.Position, building:GetBoundingBox().Position.Y + buildingSize.Y / 2,
		-- (26 over its top as modelled, times S like the sign: well clear of the Local meet's sign, its neighbour round the
		-- ring.)
		"STATE ARENA", { "State Championship", "" }, "chevron", 56 * S, 22 * S, 26 * S, 1200)

	-- The point in front of the middle doors that carries the "Go to the State arena" prompt.
	local doorPoint = BuildParts.placed(model, "DoorPoint", Vector3.new(3, 4, 3), here * CFrame.new(0, 2.3, -frontLocal - 2.5),
		looks.Glass)
	hide(doorPoint)
	doorPoint.CanCollide = false
	doorPoint.CanQuery = false
	doorPoint:AddTag(StateArenaConfig.EntranceTag)
	model.Parent = Workspace
	return doorPoint
end

return StateArenaVenue
