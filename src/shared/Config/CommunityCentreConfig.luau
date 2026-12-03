--!strict
--[[
	CommunityCentreConfig
	Shared / Config

	The campus Community Center (2026-12-02, campus redo step 3; user: change the Trading Center into "a huge community
	center full of visuals, and Trading areas"; "I want players to want to step outside just to look"; the user saw the
	Blender pictures and said "Yes, upload both" the same day). src/server/World/CommunityCentre.luau builds it from:

	  - the building, CommCentre_01 (item CommCentre; art/scripts/build_community_centre_01.py): a tall glazed hall (the
	    atrium) with a timber wing either side, the TRADING FLOOR (west) and the LOUNGE (east)
	  - its furniture, CommProps_01 (art/scripts/build_community_centre_props_01.py), placed from CommunityCentreLayout
	    (generated from art/scripts/community_centre_layout.json, the list the approved pictures were made from)
	  - the hidden collision blocks, seats, lights, screens and display cases below.

	BUILDING SPACE: x across (-66..66), y from the front wall's outer face (0) back to the back wall's (56), z up from the
	ground (the floor's top is 0.12). The building is turned 180 degrees so its glass front faces the Central Plaza
	(north): a building point (x, y, z) is the game's (x, z, Origin.Z - y). Only the trading ROOM is built here: the
	trading system is its own later job (its own design approval).

	PERFORMANCE: the building is 13 meshes (11,046 triangles); the furniture is 42 copies (171 mesh parts, about 47,000
	triangles if all were in view, 64 shared meshes), all decor; 79 hidden collision blocks, 44 seats, 6 lights (no
	shadows), 8 screen faces, 6 display cases, 2 indoor trees and 2 shrubs. Measured in Studio (2026-12-02): 339 parts,
	109 shadow casters, 86 unique meshes in Workspace.CommunityCentre.
]]

local CommunityCentreConfig = {}

-- The building's front wall's outer face is at game Z = Origin.Z (x 0 = game X 0). Campus master plan v4 (2026-12-03):
-- the building stands in the MIDDLE of the circle (CampusConfig.Ring.centre, (0, -215)), its front toward the gym; it
-- stands 0.06 up so the plaza's paving (top 0.16) tucks under its porch (floor top 0.18). The front door is the 19-stud
-- opening in the glass front; the side doors (z -194.5..-202.5) open onto the park's loop. (Plan v2: (0, 0, -172).)
CommunityCentreConfig.Origin = Vector3.new(0, 0.06, -182.5)
-- The invisible floor players walk on inside and on the porch (the floor mesh is decor): building space, its top.
CommunityCentreConfig.Floors = {
	{ x0 = -66, x1 = 66, y0 = 0, y1 = 56, top = 0.12 },
	{ x0 = -16, x1 = 16, y0 = -8, y1 = 0, top = 0.12 },
}

-- The building model's bounds in building space (Blender, 2026-12-02): its pivot is the bottom centre of these.
CommunityCentreConfig.ModelBounds = { x0 = -70.5, x1 = 70.5, y0 = -8.4, y1 = 57.1, z0 = 0, z1 = 46.37 }

-- Each furniture item's bounds centre measured from the point its pieces were built round (building-space x, y at yaw
-- 0). Only the items whose bounds are not centred on that point are listed; their hidden blocks and seats are given
-- from that point.
CommunityCentreConfig.ItemCentre = {
	JuiceBar = Vector2.new(0, 2.2),
	HelpDesk = Vector2.new(0, -1.419),
	PhotoWall = Vector2.new(0, -2.6),
	MediaWall = Vector2.new(0, -0.7),
} :: { [string]: Vector2 }

-- The building's walls you can't walk through: x0, x1, y0, y1 (building space) and height. The doors stay open: the
-- front entrance (x -9.5..9.5) and the two side doors (y 12.5..19.5).
CommunityCentreConfig.Walls = {
	{ name = "FrontWestWing", x0 = -66.5, x1 = -30.6, y0 = -0.5, y1 = 1, height = 20 },
	{ name = "FrontEastWing", x0 = 30.6, x1 = 66.5, y0 = -0.5, y1 = 1, height = 20 },
	{ name = "GlassFrontWest", x0 = -30.6, x1 = -9.5, y0 = -0.4, y1 = 1, height = 30 },
	{ name = "GlassFrontEast", x0 = 9.5, x1 = 30.6, y0 = -0.4, y1 = 1, height = 30 },
	{ name = "Back", x0 = -66.5, x1 = 66.5, y0 = 55, y1 = 56.6, height = 30 },
	{ name = "WestSideFront", x0 = -66.5, x1 = -65, y0 = -0.5, y1 = 12.5, height = 20 },
	{ name = "WestSideBack", x0 = -66.5, x1 = -65, y0 = 19.5, y1 = 56.6, height = 20 },
	{ name = "EastSideFront", x0 = 65, x1 = 66.5, y0 = -0.5, y1 = 12.5, height = 20 },
	{ name = "EastSideBack", x0 = 65, x1 = 66.5, y0 = 19.5, y1 = 56.6, height = 20 },
	-- The entrance canopy's two posts.
	{ name = "CanopyPost", x0 = -14.5, x1 = -13.5, y0 = -7.5, y1 = -6.5, height = 13 },
	{ name = "CanopyPost", x0 = 13.5, x1 = 14.5, y0 = -7.5, y1 = -6.5, height = 13 },
}
-- The arcade piers between the atrium and the wings (both sides, x +-29.5..30.5): y ranges, 16 high.
CommunityCentreConfig.Piers = { { 0.6, 2.6 }, { 13, 15 }, { 26.5, 28.5 }, { 40, 42 }, { 53, 55 } }
CommunityCentreConfig.PierHeight = 16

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

-- The trees in the ring benches and the shrubs in the planters (Campus_Trees, via CampusDressing.plant).
CommunityCentreConfig.RingTree = { kind = "RoundTree", soilTop = 2.05, scale = 0.62 }
CommunityCentreConfig.PlanterShrub = { soilTop = 2.05, scale = 1.0 }

-- Warm lights under the roofs (building space), no shadows: two in the atrium, two in each wing.
CommunityCentreConfig.Lights = {
	{ x = 0, y = 16, z = 24, range = 42, brightness = 1.1 },
	{ x = 0, y = 44, z = 24, range = 42, brightness = 1.1 },
	{ x = -48, y = 16, z = 14, range = 30, brightness = 1 },
	{ x = -48, y = 40, z = 14, range = 30, brightness = 1 },
	{ x = 48, y = 16, z = 14, range = 30, brightness = 1 },
	{ x = 48, y = 40, z = 14, range = 30, brightness = 1 },
}
CommunityCentreConfig.LightColour = Color3.fromRGB(255, 222, 186)

-- What the display cases hold (in layout order of the Showcase items): a meet trophy (place 1-3: gold, silver,
-- bronze) or a medal (RoomProps' Medal, by colourway), scaled to fit the case.
CommunityCentreConfig.Displays = {
	{ trophy = 1 }, { trophy = 2 }, { trophy = 3 }, { medal = 1 }, { medal = 2 }, { medal = 4 },
} :: { { trophy: number?, medal: number? } }
CommunityCentreConfig.DisplaySpace = { floor = 3.5, top = 6.0, fit = 1.9 } -- the case's inside (from its bottom)

-- The screens' writing (StyledScreen's style). The media wall and the hanging screens take turns between their pages
-- every `pageSeconds`; "{online}" becomes how many lifters are in the server.
CommunityCentreConfig.PageSeconds = 8
CommunityCentreConfig.Screens = {
	MediaWall = {
		{ tag = "COMMUNITY CENTER", lines = { "Welcome to Central", "Trading floor: on your left", "Lounge and juice bar: on your right" } },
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
		{ tag = "MAP", lines = { "Trading floor: left", "Lounge: right", "Plaza: behind you" } },
	},
	InfoTotemOut = {
		{ tag = "MAP", lines = { "Trading floor: right", "Lounge: left", "Plaza: ahead" } },
	},
} :: { [string]: { { tag: string, lines: { string } } } }

-- The floating name over the roof (the game's floating-name style, like the gym's and the meets').
CommunityCentreConfig.Sign = {
	name = "COMMUNITY CENTER",
	lines = { "Trading - Lounge" }, -- (a longer line was cut off, Studio 2026-12-02)
	width = 60,
	height = 18,
	gap = 9, -- (at 4 the front gable's peak hid part of the line from the plaza, Studio 2026-12-02)
	maxDistance = 650,
}

return CommunityCentreConfig
