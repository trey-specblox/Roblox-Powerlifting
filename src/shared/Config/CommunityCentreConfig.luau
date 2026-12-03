--!strict
--[[
	CommunityCentreConfig
	Shared / Config

	The campus Community Center (2026-12-02, campus redo step 3; user: change the Trading Center into "a huge community
	center full of visuals, and Trading areas"; "I want players to want to step outside just to look"; the user saw the
	Blender pictures and said "Yes, upload both" the same day). src/server/World/CommunityCentre.luau builds it from:

	  - the building, CommCentre_02 (item CommCentre; art/scripts/build_community_centre_02.py; campus stage 3,
	    GAME_DESIGN 44.6): ONE big glass hall, 120 x 96 (user: "give it one design, the midle building. just make it one
	    big building"): the ATRIUM behind the glass front, the TRADING FLOOR (west), the LOUNGE and juice bar (east),
	    upstairs THE HALL OF FAME (across the back) and two galleries round the atrium, twin grand stairs
	  - its furniture, CommProps_01 + CommProps_02 (art/scripts/build_community_centre_props_01/02.py), placed from
	    CommunityCentreLayout (generated from art/scripts/community_centre_layout.json, the list the approved pictures
	    were made from)
	  - the hidden collision (walls, floors, the stairs' slopes, balcony rails, columns), seats, lights, screens,
	    display cases and the statue plinths' trophies below.

	BUILDING SPACE: x across (-60..60), y from the front wall's outer face (0) back to the back wall's (96), z up from the
	ground (the floor's top is 0.12, the upper floor's 16.12). The building is turned 180 degrees so its glass front faces the Central Plaza
	(north): a building point (x, y, z) is the game's (x, z, Origin.Z - y). Only the trading ROOM is built here: the
	trading system is its own later job (its own design approval).

	PERFORMANCE: the building is 16 meshes (8,194 triangles); the furniture is 79 copies (CommProps_01 21,494 +
	CommProps_02 11,112 triangles as models, copies share meshes), all decor; no trees; 15 lights (no shadows).
	(Stage 1 measured 339 parts, 109 shadow casters in Workspace.CommunityCentre; stage 3's numbers: DEVELOPMENT_STATUS.)
]]

local CommunityCentreConfig = {}

-- The building's front wall's outer face is at game Z = Origin.Z (x 0 = game X 0). It stands in the MIDDLE of the
-- circle (CampusConfig.Ring.centre, (0, -215)): 96 deep, so its front is 48 north of the middle; 0.06 up so the plaza's
-- paving (top 0.16) tucks under its porch (floor top 0.18). The front door is the 20-stud opening in the glass front;
-- the side doors (y 41..49, game z -208..-216) open onto the park's loop paths. (Stage 1: (0, 0.06, -182.5).)
CommunityCentreConfig.Origin = Vector3.new(0, 0.06, -167)
local UF = 16.12 -- the upper floor's top (building space)
-- The invisible floors players walk on (the floor meshes are decor): building space, their tops. The upper floor is a
-- U round the atrium (x +-22, y 1..46): the Hall of Fame across the back and a gallery either side; each stair's
-- landing (y 32..36) is a floor too.
CommunityCentreConfig.Floors = {
	{ x0 = -60, x1 = 60, y0 = 0, y1 = 96, top = 0.12 },
	{ x0 = -16, x1 = 16, y0 = -8, y1 = 0, top = 0.12 },
	{ x0 = 60, x1 = 64.5, y0 = 39.5, y1 = 50.5, top = 0.12 },
	{ x0 = -64.5, x1 = -60, y0 = 39.5, y1 = 50.5, top = 0.12 },
	{ x0 = -59, x1 = 59, y0 = 46, y1 = 95, top = UF },
	{ x0 = -59, x1 = -22, y0 = 1, y1 = 46, top = UF },
	{ x0 = 22, x1 = 59, y0 = 1, y1 = 46, top = UF },
	{ x0 = -21, x1 = -13, y0 = 32, y1 = 36, top = 8.12 },
	{ x0 = 13, x1 = 21, y0 = 32, y1 = 36, top = 8.12 },
}
-- The stairs' flights as walkable slopes (one tilted slab each): x range, from (y, top) to (y, top).
CommunityCentreConfig.Ramps = {
	{ x0 = -21, x1 = -13, y0 = 22, z0 = 0.12, y1 = 32, z1 = 8.12 },
	{ x0 = -21, x1 = -13, y0 = 36, z0 = 8.12, y1 = 46, z1 = UF },
	{ x0 = 13, x1 = 21, y0 = 22, z0 = 0.12, y1 = 32, z1 = 8.12 },
	{ x0 = 13, x1 = 21, y0 = 36, z0 = 8.12, y1 = 46, z1 = UF },
}
-- The balconies' invisible guards round the atrium (on the upper floor, 3.9 high): x0, x1, y0, y1.
CommunityCentreConfig.Rails = {
	{ x0 = -22.3, x1 = -21.7, y0 = 1, y1 = 46 },
	{ x0 = 21.7, x1 = 22.3, y0 = 1, y1 = 46 },
	{ x0 = -13, x1 = 13, y0 = 45.7, y1 = 46.3 },
}
CommunityCentreConfig.RailHeight = 3.9
-- The steel columns under the balcony edges (building x, y), 0.9 across, up to the balcony beams.
CommunityCentreConfig.Columns = {
	Vector2.new(22, 12), Vector2.new(22, 24), Vector2.new(22, 35), Vector2.new(22, 46), Vector2.new(7.3, 46),
	Vector2.new(-22, 12), Vector2.new(-22, 24), Vector2.new(-22, 35), Vector2.new(-22, 46), Vector2.new(-7.3, 46),
}
CommunityCentreConfig.ColumnHeight = 14.2

-- The building model's bounds in building space (Blender, 2026-12-03): its pivot is the bottom centre of these.
CommunityCentreConfig.ModelBounds = { x0 = -64.5, x1 = 64.5, y0 = -8.4, y1 = 97.1, z0 = 0, z1 = 52.37 }

-- Each furniture item's bounds centre measured from the point its pieces were built round (building-space x, y at yaw
-- 0). Only the items whose bounds are not centred on that point are listed; their hidden blocks and seats are given
-- from that point.
CommunityCentreConfig.ItemCentre = {
	JuiceBar = Vector2.new(0, 2.2),
	HelpDesk = Vector2.new(0, -1.419),
	PhotoWall = Vector2.new(0, -2.6),
	MediaWall = Vector2.new(0, -0.7),
	PlateSculpture = Vector2.new(-0.3, 0.07), -- (the loaded bar on top sits off the base's middle)
} :: { [string]: Vector2 }

-- The building's walls you can't walk through (the glass too): x0, x1, y0, y1 (building space) and height. The doors
-- stay open: the front entrance (x -10..10) and the two side doors (y 41..49).
CommunityCentreConfig.Walls = {
	{ name = "GlassFrontWest", x0 = -60.6, x1 = -10, y0 = -0.4, y1 = 1, height = 30 },
	{ name = "GlassFrontEast", x0 = 10, x1 = 60.6, y0 = -0.4, y1 = 1, height = 30 },
	{ name = "GlassOverDoor", x0 = -10, x1 = 10, y0 = -0.4, y1 = 1, height = 30, z = 12.6 },
	{ name = "Back", x0 = -60.6, x1 = 60.6, y0 = 95, y1 = 96.7, height = 30 },
	{ name = "GlassWestFront", x0 = -60.6, x1 = -59.4, y0 = -0.4, y1 = 41, height = 30 },
	{ name = "GlassWestBack", x0 = -60.6, x1 = -59.4, y0 = 49, y1 = 96.7, height = 30 },
	{ name = "GlassEastFront", x0 = 59.4, x1 = 60.6, y0 = -0.4, y1 = 41, height = 30 },
	{ name = "GlassEastBack", x0 = 59.4, x1 = 60.6, y0 = 49, y1 = 96.7, height = 30 },
	{ name = "GlassOverSideDoor", x0 = -60.6, x1 = -59.4, y0 = 41, y1 = 49, height = 18, z = 12.6 },
	{ name = "GlassOverSideDoor", x0 = 59.4, x1 = 60.6, y0 = 41, y1 = 49, height = 18, z = 12.6 },
	-- The entrance canopy's two posts.
	{ name = "CanopyPost", x0 = -14.5, x1 = -13.5, y0 = -7.5, y1 = -6.5, height = 13 },
	{ name = "CanopyPost", x0 = 13.5, x1 = 14.5, y0 = -7.5, y1 = -6.5, height = 13 },
}

export type Block = { x: number, y: number, w: number, d: number, h: number, round: boolean?, z: number? }
export type SeatSpot = { x: number, y: number, top: number, faceY: number?, faceOut: boolean? }

-- The furniture's hidden blocks, in the item's own space (x, y from the point it was built round, before its yaw;
-- w across, d front to back, h up from the item's bottom, or from z; round = an upright cylinder of diameter w).
CommunityCentreConfig.Blocks = {
	TradeBooth = {
		{ x = 0, y = 0, w = 5.6, d = 2.6, h = 3.2 }, -- the table
		{ x = -3.7, y = 0, w = 1.1, d = 1.1, h = 10.2 }, -- the arch's posts
		{ x = 3.7, y = 0, w = 1.1, d = 1.1, h = 10.2 },
	},
	Showcase = { { x = 0, y = 0, w = 2.8, d = 2.8, h = 6.35 } },
	LoungeSofa = {
		{ x = 0, y = 0, w = 8, d = 3.2, h = 1.6 },
		{ x = 0, y = 1.2, w = 8, d = 0.8, h = 3.6 },
	},
	CoffeeTable = { { x = 0, y = 0, w = 4.2, d = 2.6, h = 1.7 } },
	JuiceBar = {
		{ x = 0, y = 0.15, w = 14.6, d = 3.5, h = 4.2 }, -- the counter
		{ x = 0, y = 5.2, w = 14.2, d = 2.2, h = 3.6 }, -- the low back bar
	},
	InfoTotem = { { x = 0, y = 0, w = 3.2, d = 1.28, h = 8.6 } },
	PhotoWall = {
		{ x = 0, y = 0.3, w = 7.4, d = 0.6, h = 9 }, -- the board
		{ x = 0, y = -3.2, w = 5.2, d = 5.2, h = 0.45, round = true }, -- the podium (a step up)
	},
	RingBench = { { x = 0, y = 0, w = 10.4, d = 10.4, h = 2.15, round = true } },
	Planter = { { x = 0, y = 0, w = 6, d = 6, h = 2.4 } },
	StatuePlinth = { { x = 0, y = 0, w = 4.2, d = 4.2, h = 3.2 } },
	PlateSculpture = { { x = 0, y = 0, w = 3.6, d = 3.6, h = 6.6, round = true } },
} :: { [string]: { Block } }

-- The help desk's curved counter (radius 3..4.3 round the point it was built round, open toward +y): this many short
-- blocks along the arc from -200 to 20 degrees.
CommunityCentreConfig.DeskArc = { radius = 3.65, depth = 1.3, height = 3.8, from = -200, to = 20, pieces = 9 }

-- Seats, in the item's own space: x, y, the seat's top; faceY = +1 or -1 (the way the sitter faces along the item's
-- y: -1 = toward its front); faceOut = facing away from the item's middle (the ring benches).
CommunityCentreConfig.Seats = {
	TradeBooth = { -- the two stools face each other across the table
		{ x = 0, y = -2.75, top = 2.3, faceY = 1 },
		{ x = 0, y = 2.75, top = 2.3, faceY = -1 },
	},
	LoungeSofa = {
		{ x = -2.13, y = -0.35, top = 1.95, faceY = -1 },
		{ x = 0, y = -0.35, top = 1.95, faceY = -1 },
		{ x = 2.13, y = -0.35, top = 1.95, faceY = -1 },
	},
	BarStool = { { x = 0, y = 0, top = 3.2, faceY = 1 } }, -- facing the juice bar
} :: { [string]: { SeatSpot } }
-- The ring benches: this many seats round each, facing out.
CommunityCentreConfig.RingSeats = { count = 6, radius = 4.25, top = 2.15 }

-- The shrubs in the planters (Campus_Trees, via CampusDressing.plant). No trees indoors (user 2026-12-03: "The random
-- trees are extremely out of place": the ring benches hold the bronze PlateSculptures).
CommunityCentreConfig.PlanterShrub = { soilTop = 2.05, scale = 1.0 }

-- Warm lights (building space), no shadows: the atrium high up, the ground floor under the upper floor, the Hall of
-- Fame and the galleries under the roof.
CommunityCentreConfig.Lights = {
	{ x = 0, y = 12, z = 34, range = 50, brightness = 1.1 },
	{ x = 0, y = 34, z = 34, range = 50, brightness = 1.1 },
	{ x = -40, y = 15, z = 13, range = 30, brightness = 1 },
	{ x = -40, y = 45, z = 13, range = 30, brightness = 1 },
	{ x = -40, y = 75, z = 13, range = 30, brightness = 1 },
	{ x = 40, y = 20, z = 13, range = 30, brightness = 1 },
	{ x = 40, y = 50, z = 13, range = 30, brightness = 1 },
	{ x = 40, y = 82, z = 13, range = 30, brightness = 1 },
	{ x = 0, y = 70, z = 13, range = 30, brightness = 1 },
	{ x = -36, y = 70, z = 28, range = 38, brightness = 1.1 },
	{ x = 0, y = 70, z = 30, range = 38, brightness = 1.1 },
	{ x = 36, y = 70, z = 28, range = 38, brightness = 1.1 },
	{ x = -40, y = 23, z = 26, range = 32, brightness = 1 },
	{ x = 40, y = 23, z = 26, range = 32, brightness = 1 },
}
CommunityCentreConfig.LightColour = Color3.fromRGB(255, 222, 186)

-- What the display cases hold (in layout order of the Showcase items): a meet trophy (place 1-3: gold, silver,
-- bronze) or a medal (RoomProps' Medal, by colourway), scaled to fit the case.
CommunityCentreConfig.Displays = {
	{ trophy = 1 }, { trophy = 2 }, -- the atrium
	{ trophy = 3 }, { medal = 1 }, { medal = 2 }, { medal = 4 }, -- the Hall of Fame's ends
	{ trophy = 1 }, { medal = 1 }, -- the galleries
} :: { { trophy: number?, medal: number? } }
-- What stands on each Hall of Fame statue plinth until it has a statue: a champion's trophy (1 gold, 2 silver, 3
-- bronze, by row), this many studs at its biggest, on the plinth's top (3.2 up).
CommunityCentreConfig.PlinthTop = 3.2
CommunityCentreConfig.PlinthTrophy = { fit = 2.8, kinds = { 1, 2, 3, 3, 2, 1, 1, 2, 3, 3, 2, 1 } }
CommunityCentreConfig.DisplaySpace = { floor = 3.5, top = 6.0, fit = 1.9 } -- the case's inside (from its bottom)

-- The screens' writing (StyledScreen's style). The media wall and the hanging screens take turns between their pages
-- every `pageSeconds`; "{online}" becomes how many lifters are in the server.
CommunityCentreConfig.PageSeconds = 8
CommunityCentreConfig.Screens = {
	MediaWall = {
		{ tag = "COMMUNITY CENTER", lines = { "Welcome to Central", "Trading floor: on your left", "Lounge and juice bar: on your right" } },
		{ tag = "HALL OF FAME", lines = { "Up the stairs", "Statues and photos of champions" } },
		{ tag = "ONLINE NOW", lines = { "{online} in this server" } },
	},
	HangCube = {
		{ tag = "CENTRAL", lines = { "Community Center" } },
		{ tag = "ONLINE NOW", lines = { "{online}" } },
	},
	TradeBoard = {
		{ tag = "TRADING", lines = { "Trading opens soon", "Grab a booth with a friend" } },
	},
	-- The map totem near the door: the side facing the way in, and the side facing the way out.
	InfoTotemIn = {
		{ tag = "MAP", lines = { "Trading floor: left", "Lounge: right", "Hall of Fame: upstairs", "Plaza: behind you" } },
	},
	InfoTotemOut = {
		{ tag = "MAP", lines = { "Trading floor: right", "Lounge: left", "Hall of Fame: upstairs", "Plaza: ahead" } },
	},
} :: { [string]: { { tag: string, lines: { string } } } }

-- The floating name over the roof, in the Community Center's OWN style (CentreStyle.floatAbove: cream letters, a
-- terracotta ribbon, its areas under it; user 2026-12-03: "give it its own personality"). Over the building's middle.
CommunityCentreConfig.Sign = {
	name = "COMMUNITY CENTER",
	parts = { "TRADING", "LOUNGE", "HALL OF FAME" },
	width = 70,
	height = 22,
	gap = 14, -- (at 6 the front gable's peak hid its bottom line from the plaza: it floats over the middle, Studio 2026-12-03)
	maxDistance = 700,
	middleY = 48, -- building y over which it floats
}

-- The Hall of Fame's writing for when champions are saved (the saved-leaderboards job, GAME_DESIGN 44.6). Until then
-- the frames and plinths show modelled placeholders (CommProps_02: a silhouette in each frame, CHAMPION on each plinth)
-- and no screens; these are the words the job can start from.
CommunityCentreConfig.HallOfFameText = {
	portrait = "TO BE CROWNED",
	plaque = { "YOUR NAME HERE", "CENTRAL HALL OF FAME" },
	statue = { "CHAMPION", "Statue coming soon" },
}

return CommunityCentreConfig
