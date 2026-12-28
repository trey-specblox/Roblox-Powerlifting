--!strict
--[[
	CampusConfig
	Shared / Config

	The campus outside, campus master plan v4 "the circle" (2026-12-03, user: "Approve plan v4"; picture
	D:\ClaudeScratch\campus\v3\Campus_Master_Plan_v4.png, drawn by site_plan_v4.py there; GAME_DESIGN §44.5). A round
	island: the Community Center in the middle of a round park, a ring promenade round the park, every building on its
	own themed wedge round the ring facing the middle, the gym (the spawn) at the bottom, Strongman Beach on the sand
	beside the gym, a coastal promenade round the island (no road), a beach and the sea all round.
	  - src/server/World/CampusGround.luau builds the ground (Ground below): the lawn disc, the beach and the
	    Strongman Beach bay, the sea, the ring promenade, the park's loop, the plaza, the gym forecourt, the district
	    wedges, the spokes, walks and steps, the coastal promenade, the seaplane boardwalk.
	  - src/server/World/CampusDressing.luau places lamps, benches, bins, trees and flower beds from the plan below,
	    and the strongman equipment on the beach.
	Every walkway starts and ends on another walkway, a door, the promenade or the beach (user: "dont just stop at
	random points, or have random unrealistic curves, or holes").

	Coordinates are the game's (studs): +X east, -Z away from the gym. Angles are degrees round the circle's middle
	from +Z (toward the gym, 0) turning toward +X (90). Heights: the lawn's top is y 0; minor paths 0.06, main paths
	0.11, plazas 0.16, kerbs 0.05 above what they edge (each higher surface overlaps the lower one's end: no flicker).
]]

export type Rect = { x0: number, x1: number, z0: number, z1: number }
export type Door = { x: number, z: number, side: string? }

local CampusConfig = {}

-- The circle.
CampusConfig.Ring = {
	centre = Vector3.new(0, 0, -215), -- the Community Center's middle
	parkRadius = 110, -- the round park (its lawn) inside the ring promenade
	ringInner = 110, -- the ring promenade
	ringOuter = 128,
	loopInner = 86, -- the park's loop path round the Community Center
	loopOuter = 94,
	districtFront = 235, -- every ring building's front (its door) is this far from the middle
	wedgeHalfAngle = 21, -- each district's own paved area: a wedge this many degrees either side of its line
	lawnRadius = 395, -- the island's lawn
	promenadeInner = 362, -- the coastal promenade (timber edges, stone between)
	promenadeOuter = 382,
	beachRadius = 445, -- the sand, then the sea
}

-- The buildings round the ring, by angle (the dressing keeps clear of them). The State arena, Nationals, W Chews and the
-- Local meet are placed by their own configs to these spots (their doors at districtFront, facing the middle).
-- 2026-12-07 (user: "Have every building Fit in their designated triangle area ... if the building is too big, it can
-- slip into the open area zone ... i just want the buildings to be big like the plaza or gym"; plan approved "Yes,
-- build it"): each building is its approved model scaled up evenly and brought forward into its paved wedge; `front`
-- is its front-most point's distance from the middle (was districtFront 235 for all). Its own config holds its scale.
CampusConfig.Districts = {
	{ name = "WChews", angle = -90, width = 140, depth = 78, front = 200 }, -- x1.7 (was 81 x 44)
	{ name = "Nationals", angle = -135, width = 186, depth = 92, front = 235 }, -- x1.08 about its door (was 180 x 85)
	{ name = "TravelTerminal", angle = 180, width = 110, depth = 60, future = true }, -- built with the first Worlds map
	{ name = "StateArena", angle = 135, width = 142, depth = 142, front = 190 }, -- x1.25 (was 112 x 112)
	{ name = "LocalMeet", angle = 90, width = 138, depth = 142, front = 190 }, -- x2.25 (was 64 x 58)
}

-- The buildings' footprints (rough boxes, kept clear by the dressing) and their doors.
CampusConfig.Buildings = {
	{ name = "Gym", x0 = -126, x1 = 126, z0 = -37, z1 = 107, door = { x = 0, z = -37 } },
	-- (stage 3, 2026-12-03: one big glass hall, 120 x 96 + side canopies, porch to z -158.6)
	{ name = "CommunityCentre", x0 = -66, x1 = 66, z0 = -265, z1 = -158, door = { x = 0, z = -158.6 } },
}

-- The Community Center's spot (the dressing keeps out of it; the park round it is dressed by plan).
CampusConfig.CommunityCentre = { x0 = -66, x1 = 66, z0 = -265, z1 = -158 } :: Rect

-- Straight paths (x0, z0) -> (x1, z1), width, level ("minor" 0.06 / "main" 0.11), kerbs (true = darker edges).
export type PathSpec = { name: string, x0: number, z0: number, x1: number, z1: number, width: number, level: string,
	kerbs: boolean?, look: string? }

-- The ground's surfaces and paths. Angle-based paths are worked out by CampusGround from the Ring numbers.
CampusConfig.Ground = {
	heights = { lawn = 0, minor = 0.06, main = 0.11, plaza = 0.16, kerb = 0.05, sand = -0.1, deck = 0.3 },
	kerbWidth = 1,
	-- The gym forecourt: from the gym's front down to the ring promenade (its bottom follows the ring).
	forecourt = { x0 = -80, x1 = 80, z1 = -37.06 },
	-- The plaza from the ring to the Community Center's porch (it ends on the ring's inner edge).
	-- The plaza: as wide as the Community Center (x +-60, user 2026-12-03: "Aline the flooring with the entrance, So All
	-- of the podiums, and leaderboards are aligned with the edge of the building"), from the ring's inner edge to the
	-- building's glass front (z -167), the building's own porch (its floor, x +-16) cut out of it (no two floors on top
	-- of each other).
	plaza = { x0 = -60, x1 = 60, z1 = -167, porch = { x0 = -16.2, x1 = 16.2, z0 = -167.2, z1 = -158.5 } },
	-- The two spokes from the ring past the gym gardens to the coastal promenade (west = to Strongman Beach).
	spokeAngle = 50,
	spokeWidth = 14,
	-- The walk along the gym's front from the forecourt to each spoke, and up each side of the gym to the promenade.
	gymWalkZ = -46.5, -- (clear of the flower beds along the gym's front)
	gymWalkWidth = 8,
	gymSideX = 139,
	-- The park: links from the loop to the ring in line with each district (and the loop to the Community Center's
	-- side doors).
	parkLinkAngles = { 45, -45, 90, -90, 135, -135, 180 },
	parkLinkWidth = 8,
	sideDoorZ = -212, -- the Community Center's side doors (building y 45; stage 1: -198.5)
	-- The travel terminal's lot: a path from its wedge to the promenade, steps to the sand, a boardwalk to the jetty.
	terminalPathWidth = 10,
	jetty = { length = 75, width = 12, headLength = 22, headWidth = 60, postSpacing = 10 },
	-- Steps from the coastal promenade down to the sand, in line with each path that reaches it.
	stepAngles = { -50, 50, 180 },
	-- The sea (terrain water, out to `reach` from the middle) and invisible walls a little way out.
	sea = { reach = 1100, surface = -1, floor = -9, shelfRadius = 470 },
	seaWall = 505, -- the walls stand on a square this far from the middle each way
}

-- Strongman Beach (user 2026-12-03: "a giant outside area, on the beach ... add all of the strong man stuff removing the
-- shed"): the sand grows into a bay at this angle; the walk from the gym arrives on its land side; the crowd stands go
-- on its sea side (stage 4, Blender) so players walk straight in.
CampusConfig.StrongmanBeach = {
	angle = -50,
	radius = 485, -- the bay's middle from the circle's middle
	size = 95, -- the bay's radius
	-- The equipment (the old shed's models) on the sand, at (across, out) from the bay's middle (out = toward the sea,
	-- across = to the right looking out), turned `yaw` degrees from facing the land side.
	equipment = {
		{ item = "Tyre", across = -46, out = -24, yaw = 20, colourway = 1 },
		{ item = "Tyre", across = -40, out = -14, yaw = 70, colourway = 1 },
		{ item = "StrongLog", across = -16, out = -30, yaw = 90, colourway = 1 },
		{ item = "StrongLog", across = -14, out = -22, yaw = 90, colourway = 2 },
		{ item = "Yoke", across = 36, out = -18, yaw = 0, colourway = 1 }, -- (was 46, -24: the event lane is there now)
		{ item = "FarmerHandle", across = 22, out = 14, yaw = 0, colourway = 1 },
		{ item = "FarmerHandle", across = 26, out = 14, yaw = 0, colourway = 1 },
		{ item = "AtlasStand", across = -48, out = 18, yaw = 0, colourway = 1 },
		{ item = "AtlasStand", across = -40, out = 18, yaw = 0, colourway = 1 },
		{ item = "AtlasStand", across = -32, out = 18, yaw = 0, colourway = 1 },
		{ item = "Sandbag", across = 4, out = -10, yaw = 15, colourway = 1 },
		{ item = "Sandbag", across = 8, out = -8, yaw = 60, colourway = 2 },
		{ item = "ChalkStand", across = 0, out = -36, yaw = 0, colourway = 1 },
	},
	atlasStones = { -- a stone on each stand (scale 1 = the shed's)
		{ across = -48, out = 18, scale = 0.85 }, { across = -40, out = 18, scale = 1 }, { across = -32, out = 18, scale = 1.15 },
	},
}

-- Street furniture.
CampusConfig.Lamps = {
	ringSpacingDeg = 12, -- lamps on both edges of the ring promenade (gaps where paths join)
	promenadeSpacingDeg = 6, -- along the coastal promenade's inner edge
	pathSpacing = 30, -- along the spokes and the gym walks
	light = { range = 18, brightness = 0.9, color = Color3.fromRGB(255, 214, 160) }, -- no shadows (cheap)
	-- Only these lamps give real light (the light budget, 200 in view): the ring promenade's outer edge and the spokes.
	litRingOuter = true,
	litSpokes = true,
}
CampusConfig.Benches = {
	ringSpacingDeg = 24, -- on the park side of the ring, facing out
	promenadeSpacingDeg = 12, -- on the coastal promenade's sea side, facing the sea
}

-- Planned planting (no random scatter): a ring of trees just outside the ring promenade (gaps at every path and wedge),
-- shade trees in the two gym gardens, a few in the park round the statues' spots, none in front of a door or on a path.
CampusConfig.Trees = {
	ringRadius = 140, -- a tree ring outside the ring promenade
	ringSpacingDeg = 10,
	parkRadius = 102, -- trees between the loop and the ring (the statue garden's backdrop)
	parkSpacingDeg = 30,
	coastRadius = 342, -- a ring of trees just inside the coastal promenade (gaps at buildings and paths)
	coastSpacingDeg = 7,
	gardens = { -- x, z, kind, scale: the gym gardens either side of the gym
		{ -190, -25, "ShadeTree", 1.1 }, { -240, -5, "RoundTree", 1.0 }, { -205, 25, "ShadeTree", 1.05 },
		{ -250, 40, "PineTree", 1.1 }, { 190, -25, "ShadeTree", 1.1 }, { 240, -5, "RoundTree", 1.0 },
		{ 205, 25, "ShadeTree", 1.05 }, { 250, 40, "PineTree", 1.1 },
	} :: { { any } },
	clearOfPaths = 4, -- trunks this far from any path
	-- Each tree's trunk relative to its model's middle (the model's bounds centre; Blender, 2026-12-02), and its radius.
	trunks = {
		ShadeTree = { dx = -1.43, dz = 0.14, radius = 0.9 },
		RoundTree = { dx = -0.24, dz = -0.5, radius = 1.1 },
		PineTree = { dx = -0.06, dz = -0.39, radius = 0.88 },
	},
	-- How far each kind's crown reaches from its middle at scale 1 (measured in Studio, 2026-12-23): kept out of buildings.
	crowns = { ShadeTree = 22.5, RoundTree = 13.6, PineTree = 15 } :: { [string]: number },
	trunkColliderHeight = 9,
}

-- The gym front: flower beds along the wall either side of the door.
CampusConfig.GymFront = {
	bedZ = -40.6,
	bedXs = { -114, -98, -82, -66, -50, -34, 34, 50, 66, 82, 98, 114 },
}

-- Where the fingerposts point (each destination's door) and where the posts stand (by the ring's junctions).
CampusConfig.Destinations = {
	{ text = "ELITE PREP GYM", x = 0, z = -37 },
	{ text = "COMMUNITY CENTER", x = 0, z = -174 },
	{ text = "W CHEWS", x = -200, z = -215 }, -- (the bigger buildings' doors, 2026-12-07)
	{ text = "LOCAL MEET", x = 190, z = -215 },
	{ text = "NATIONALS", x = -166, z = -381 },
	{ text = "STATE ARENA", x = 134, z = -349 },
	{ text = "STRONGMAN BEACH", x = -305, z = 41 },
}
-- Each destination's name as an uploaded picture for the finger posts' arrow boards (Decals, front and back), drawn by
-- art/scripts/make_fingerpost_signs_01.py exactly like the old live text (performance pass 2026-12-20: those were 32
-- world screens for fixed text). 0 = not uploaded yet: that board keeps the live text (SurfaceGui).
CampusConfig.FingerpostSigns = {
	["ELITE PREP GYM"] = 77067665502071,
	["COMMUNITY CENTER"] = 77433410865232,
	["W CHEWS"] = 103573254854199,
	["LOCAL MEET"] = 129925420894407,
	["NATIONALS"] = 102908110688952,
	["STATE ARENA"] = 115729868357933,
	["STRONGMAN BEACH"] = 80784560362696,
} :: { [string]: number }
CampusConfig.Fingerposts = { -- by the ring's outer edge: angle, radius
	{ angle = 20, radius = 134 }, { angle = -70, radius = 134 }, { angle = 70, radius = 134 }, { angle = 160, radius = 134 },
}

--[[
	THE CHAMPIONS WALK (campus stage 4a, 2026-12-03, GAME_DESIGN 44.6; plan D:\ClaudeScratch\campus\stage4\
	Champions_Walk_Plan.png): the plaza walk from the ring to the Community Center's door. Game coordinates (x across,
	z north-south; the walk runs along z, x +-6 stays open). Built by src/server/World/ChampionsWalk.luau from the
	CampusWalk_01 model (ChampPodium, ClassBoard, FloatBarbell, SinglePodium).
	  - in the middle of the entrance (the ring end), the MOST ROBUX SPENT station (user 2026-12-03: "replace the big sbd
	    central thing with another Leaderboard ... the 'most robux spent' ... It will just be one person"): a single
	    podium facing the people arriving, its board behind it (the bronze plate sculptures beside it removed, user
	    2026-12-03: "remove the bronze statues, just put a barbell on top of the leaderboards")
	  - 8 stations, one per weight class (WeightClassConfig order), 4 a side, light to heavy from the ring to the door,
	    lined up with the building's side edges (x +-60, the plaza as wide as the building): a top-3 podium facing the
	    walk (its steps run along the walk) and the class's board behind it, its back on the building's edge line.
	    The podium tops (1st, 2nd, 3rd) are where the class's top lifters' characters will stand (the saved-leaderboards
	    job); champion trophies meanwhile.
]]
CampusConfig.ChampionsWalk = {
	centre = { podium = Vector3.new(0, 0.16, -109.5), board = Vector3.new(0, 0.16, -114.5), top = 2.9,
		header = "MOST ROBUX SPENT", lines = { "Our top supporter:", "coming soon" } },
	-- each side, from the ring to the door: 4 boards of 10.8 between the ring's edge (z -121.6 at the building's edge
	-- line) and the glass front (z -167)
	stationZ = { -127.2, -138.6, -150, -161.4 },
	podiumX = 52.5, -- the podium's middle, either side of the walk
	boardX = 59.3, -- the board's middle (its back on the building's edge line, x +-60)
	ground = 0.16, -- the plaza's top
	-- The podium tops in the podium's own space (x along its width, from its middle; height above its bottom).
	tops = { { x = 0, h = 2.25 }, { x = -3.4, h = 1.75 }, { x = 3.4, h = 1.35 } }, -- 1st, 2nd, 3rd
	trophyFit = 2.4,
	-- The 2nd and 3rd trophies since the number 1 dances between them (user 2026-12-08): 1.9 big and 0.5 toward the
	-- outer end of their steps (inner edge 2.95 from the dancer's middle, top 1.4 and 1.0 above the dancer's feet; the
	-- dancer reaches 1.7 sideways below 2 studs up and 3.3 above: measured, ChampionStatue).
	sideTrophy = { fit = 1.9, out = 0.5 },
	championHeight = 6.0, -- a taller avatar is scaled down to this
	-- The 2nd and 3rd lifters' own characters (user 2026-12-22, "Top 3 characters"): standing, `out` studs toward the
	-- outer end of their steps (the step is 3 wide: feet stay on it) and at most `height` tall, clear of the dancer.
	-- `back`: that far back on the step (toward the board), and the dancing 1st `championForward` toward the walk: side
	-- by side the dancer's hands went through the 2nd's arm in 75% of the frames (Studio 2026-12-22, points on every
	-- part tested); 1.5 apart dances 1 and 2 never touched, dance 3 still grazed the 3rd (18 of 601 frames); 1.9 apart
	-- none of the three touch. Feet stay on the 3-deep steps.
	runnerUp = { out = 0.9, height = 5.4, back = 1.0 },
	championForward = 0.9,
	-- THE SAVED CLASS LEADERBOARDS (ChampionsWalkBoards, user 2026-12-22: each player's BEST MEET TOTAL in the class,
	-- top 10; the same number as the Ranks page): one OrderedDataStore per class, `storePrefix` .. "59kg", key = the
	-- UserId, value = the total in tenths of a kg, written only when it beats the stored one. The players' own saves
	-- are only read: every `checkSeconds` the online players' best totals are compared with what was last sent.
	-- `refreshSeconds` re-reads each class's top 10 (8 stores: about 1.6 reads a minute, beside the treadmill and
	-- Hercules boards' own).
	leaderboard = { storePrefix = "ChampionsWalkTotal_2_", studioPrefix = "Studio_", topCount = 10, refreshSeconds = 300,
		checkSeconds = 20, maxKg = 2000, saveRetries = 3 },
	-- What the boards say: the class's label is their header, then the first line (until 2026-12-22 the second said
	-- "coming soon"; now it is the boards' footer: ChampionsWalkBoards)
	comingSoon = { "Best meet total in this class:", "updates every few minutes" },
	-- The loaded barbell floating over every board (user 2026-12-03: "Make the barbell float, and give it vfx"): its
	-- bottom `lift` studs over the board's foot (the board is 14.0 tall since the user's "Make the leaderboard
	-- longer"), turning `turn` radians a second and bobbing
	-- `bob` studs on each screen (client PodiumFloatSpin) when the camera is within `range` studs.
	barbell = { lift = 15.0, turn = 0.6, bob = 0.3, range = 170 },
	-- Over the MOST ROBUX SPENT board the barbell is a big golden Robux symbol that shoots little Robux (user
	-- 2026-12-08: "have the barbell be replaced with a big robux symbol that has robux vfx"; RobuxSymbol_01,
	-- RobuxSymbolEffect): floated like the barbell; every `burstEvery` seconds a volley of `burstCount` Robux, and
	-- `stream` a second between volleys. `texture` is the little Robux picture: our own picture of the gold symbol
	-- (RobuxCoin_256, art/images/RobuxSymbol, uploaded 2026-12-08; the Robux mark that ships with Roblox was only the
	-- stand-in before the upload: a phone or console may not carry that file).
	robux = { lift = 15.4, turn = 0.9, bob = 0.3, range = 170, burstEvery = 2.4, burstCount = 14, stream = 4,
		texture = "rbxassetid://102410254782480" },
}

return CampusConfig
