--!strict
--[[
	StrongmanBeachConfig
	Shared / Config

	Where the strongman beach's filler props stand (user 2026-12-07: "fill the strongman section" with implements,
	competition props and beach filler; GAME_DESIGN §45). The models are StrongmanBeach_01 (art/scripts/
	build_strongman_beach_01.py, 40 items, each one mesh set reused for every copy). Placed by StrongmanBeach.luau.

	Every spot is (across, out) from the bay's middle like CampusConfig.StrongmanBeach.equipment (out = toward the sea,
	across = to the right looking out); `yaw` turns the item from facing the land side (where the walk comes in);
	`up` lifts it; `screen` writes on its *_Screen piece (style, tag, lines). `collide` gives a big item a hidden block so
	players don't walk through it (small decor has none, and casts no shadow: BuildParts.decor).

	THE AREAS
	- The way in (land side): the STRONGMAN BEACH arch, beach flags, sponsor banners, a boardwalk to the middle, the
	  event board and two PA speakers.
	- The event lane (right): a start/finish lane toward the sea with lane strips, distance markers, barriers, cones, a
	  timer, the judge's stand and megaphone table, a sled, frame carry and duck walk at the start.
	- The loading race (left): a loading platform, kegs and sandbags in a row to carry onto it.
	- The heavy corner (land side): the silver dollar deadlift frame, an axle bar with big plates, big tyres, a pulling
	  harness.
	- The camp (left, sea side): canopy tents with tables and chairs, a cooler station, the first-aid tent, storage
	  bins, a trailer and utility cart with pallets and crates, portable restrooms, a generator, bins, light towers.
	- The sea edge: rope fencing along the water's side of the Hercules area; the scoreboard across from the board.
	The Hercules rigs (across 0, out 29..72) and the shed's old equipment (CampusConfig) are kept clear.
]]

export type Spot = {
	item: string,
	across: number,
	out: number,
	yaw: number?,
	up: number?,
	colourway: number?,
	collide: boolean?,
	-- What is written on its *_Screen piece, in the look of the real object (user 2026-12-07: "stop using that generic
	-- sign for everything ... its a banner why would there be a box with another box"): "banner" = printed letters
	-- across the banner's own colour, "led" = a black LED face with glowing digits, "whiteboard" = marker on a white
	-- board, "plate" = a painted number.
	screen: { style: string, tag: string, lines: { string } }?,
}

local StrongmanBeachConfig = {}

local spots: { Spot } = {}
local function add(item: string, across: number, out: number, yaw: number?, extra: { [string]: any }?)
	local spot: any = { item = item, across = across, out = out, yaw = yaw or 0 }
	for k, v in pairs(extra or {}) do
		spot[k] = v
	end
	table.insert(spots, spot)
end

-- ---------------------------------------------------------------- the way in (land side)
add("StrongmanArch", 0, -72, 0, { collide = false, screen = { style = "banner", tag = "STRONGMAN BEACH", lines = { "HERCULES HOLD  ·  EVENTS  ·  TRAINING" } } })
add("BeachFlag", -11, -70, 10, { colourway = 1 })
add("BeachFlag", 11, -70, -10, { colourway = 2 })
add("BeachFlag", -23, -66, 20, { colourway = 3 })
add("BeachFlag", 23, -66, -20, { colourway = 1 })
add("SponsorBanner", -17, -60, 0, { colourway = 1, screen = { style = "banner", tag = "CENTRAL", lines = { "STRENGTH PARTNER" } } })
add("SponsorBanner", 17, -60, 0, { colourway = 2, screen = { style = "banner", tag = "CENTRAL", lines = { "STRONGMAN SERIES" } } })
add("Speaker", -9, -61, 15, { colourway = 1 })
add("Speaker", 9, -61, -15, { colourway = 1 })
for k = 0, 6 do -- the boardwalk from the arch toward the middle (tiles 4 deep, along out)
	add("BoardwalkPlank", 0, -66 + k * 4, 0)
end
add("EventBoard", 9, -44, -25, { colourway = 1, screen = { style = "whiteboard", tag = "TODAY'S EVENTS", lines = {
	"HERCULES HOLD: longest time wins",
	"YOKE RUN: 280 kg, 20 m, 60 s cap",
	"FARMER'S WALK: 2 x 140 kg, 20 m",
	"LOADING RACE: 5 items, 60 s cap",
	"ATLAS STONES: 100-180 kg",
} } })
add("TrashBin", 7, -38, 0, { colourway = 1 })
add("RecycleBin", 9.2, -38, 0, { colourway = 1 })

-- ---------------------------------------------------------------- the event lane (right, along out)
local LANE = 54 -- (66 put the barriers and the judge at the waterline: Studio 2026-12-07)
add("StartFinishSign", LANE, -42, 0, { collide = false, screen = { style = "banner", tag = "START", lines = {} } })
add("StartFinishSign", LANE, 42, 180, { collide = false, colourway = 2, screen = { style = "banner", tag = "FINISH", lines = {} } })
for k = 0, 9 do
	add("LaneMarker", LANE - 6, -36 + k * 8, 0)
	add("LaneMarker", LANE + 6, -36 + k * 8, 0)
end
add("DistanceMarker", LANE + 9, -20, -90, { colourway = 1, screen = { style = "plate", tag = "5 M", lines = {} } })
add("DistanceMarker", LANE + 9, 0, -90, { colourway = 1, screen = { style = "plate", tag = "10 M", lines = {} } })
add("DistanceMarker", LANE + 9, 20, -90, { colourway = 1, screen = { style = "plate", tag = "15 M", lines = {} } })
for k = 0, 7 do
	add("Barrier", LANE + 11, -28 + k * 8, 90, { colourway = 1 + k % 2, collide = true })
end
add("Cone", LANE - 6, -40, 0, { colourway = 1 })
add("Cone", LANE + 6, -40, 0, { colourway = 1 })
add("Cone", LANE - 6, 40, 0, { colourway = 2 })
add("Cone", LANE + 6, 40, 0, { colourway = 2 })
add("TimerDisplay", LANE - 11, -45, 30, { colourway = 1, screen = { style = "led", tag = "0:60", lines = { "TIME CAP" } } })
add("JudgeStand", LANE + 15, 0, -90, { colourway = 1, collide = true })
add("MegaphoneTable", LANE + 15, -10, -90, { colourway = 1, collide = true })
add("Speaker", LANE + 15, 12, -100, { colourway = 2 })
add("Sled", LANE - 3, -34, 0, { colourway = 1, collide = true })
add("FrameCarry", LANE + 3, -33, 0, { colourway = 1, collide = true })
add("DuckWalk", LANE + 9, -36, 15, { colourway = 2, collide = true })

-- ---------------------------------------------------------------- the loading race (left)
add("LoadingPlatform", -66, 22, 90, { colourway = 1, collide = true })
add("Keg", -66, -28, 0, { colourway = 1, collide = true })
add("SandbagLarge", -66, -18, 90, { colourway = 1, collide = true })
add("Keg", -66, -8, 0, { colourway = 2, collide = true })
add("SandbagSmall", -66, 1, 30, { colourway = 2 })
add("SandbagLarge", -66, 10, 90, { colourway = 3, collide = true })
add("Cone", -72, -34, 0, { colourway = 1 })
add("Cone", -60, -34, 0, { colourway = 1 })

-- ---------------------------------------------------------------- the heavy corner (land side)
add("SilverDollarFrame", -28, -52, 0, { colourway = 1, collide = true })
add("AxleBar", 26, -51, 0, { up = 0.8, colourway = 1 })
add("AxlePlate", 26 - 3.75, -51, 0, { colourway = 1 })
add("AxlePlate", 26 - 4.2, -51, 0, { colourway = 1 })
add("AxlePlate", 26 + 3.75, -51, 180, { colourway = 1 })
add("AxlePlate", 26 + 4.2, -51, 180, { colourway = 1 })
add("BigTyre", 44, -56, 25, { colourway = 1, collide = true })
add("BigTyre", 36, -42, -40, { colourway = 2, collide = true })
add("PullHarness", 14, -54, 70, { colourway = 1 })

-- ---------------------------------------------------------------- the camp (left, sea side)
add("CanopyTent", -42, 42, 160, { colourway = 1, collide = false })
add("FoldingTable", -42, 42, 160, { colourway = 1, collide = true })
add("FoldingChair", -44.5, 44.5, -20, { colourway = 1 })
add("FoldingChair", -40, 45, 10, { colourway = 1 })
add("CanopyTent", -56, 56, 135, { colourway = 2, collide = false })
add("CoolerStation", -56, 56, 135, { colourway = 1, collide = true })
add("FirstAidTent", -72, 34, 90, { colourway = 1, collide = true })
add("StorageBin", -50, 33, 10, { colourway = 1 })
add("StorageBin", -52.8, 33.4, -5, { colourway = 2 })
add("StorageBin", -51.4, 33.2, 4, { colourway = 3, up = 2.2 })
add("Trailer", -70, -42, 90, { colourway = 1, collide = true })
add("UtilityCart", -64, -56, 30, { colourway = 1, collide = true })
add("Pallet", -72, -26, 15, { colourway = 1 })
add("WoodCrate", -72, -26, 15, { colourway = 1, up = 0.6 })
add("PortableRestroom", -74, -8, 90, { colourway = 1, collide = true })
add("PortableRestroom", -74, -2, 90, { colourway = 2, collide = true })
add("Generator", -60, -58, 40, { colourway = 1, collide = true })
add("TrashBin", -30, 46, 0, { colourway = 2 })
add("RecycleBin", -27.8, 46, 0, { colourway = 1 })
add("LightPole", -40, 78, 180, { colourway = 1, collide = true })
add("LightPole", 40, 78, 180, { colourway = 1, collide = true })
add("LightPole", -58, -64, 20, { colourway = 1, collide = true })
add("LightPole", 58, -64, -20, { colourway = 1, collide = true })

-- ---------------------------------------------------------------- the sea edge
for k = -5, 5 do -- rope fencing (posts 6 apart, the rope runs to the next post)
	add("RopePost", k * 6, 84, 180, { colourway = 1 })
end
add("Scoreboard", -26, 50, 90, { colourway = 1, collide = true, screen = { style = "led", tag = "STRONGMAN SHOWDOWN", lines = {
	"HERCULES HOLD: hold E on the stage",
	"Beat the board, then beat it again",
	"Rare visitor: the Wandering Strongman",
} } })
add("AwardsTable", -18, -46, 20, { colourway = 1, collide = true })

StrongmanBeachConfig.Spots = spots

--[[
	NEAR-ONLY FILLER (performance pass 2026-12-20, user chose "Plan A"): the filler props are drawn only for players near
	the beach. The lobby is 310-480 studs away, so a player in the gym no longer loads the beach's ~170 different meshes
	and 10 printed signs; nothing changes for a player at the beach. The server keeps them in
	ReplicatedStorage.NearOnlyDecor and the client (NearOnlyDecor) puts its own copy in the world when its player comes
	within `showWithin` studs of the beach's middle, and takes it away again past `hideBeyond`.
	The big landmarks seen from across the campus (the arch, flags and light towers) and the hidden blocks players
	can't walk through always stay in the world.
]]
StrongmanBeachConfig.NearOnly = {
	-- (the lobby spawn is 389 studs from the middle: keep hideBeyond under that, or the lobby loads the beach again)
	showWithin = 350,
	hideBeyond = 375,
}
StrongmanBeachConfig.Landmarks = {
	StrongmanArch = true,
	BeachFlag = true,
	LightPole = true,
}


return StrongmanBeachConfig
