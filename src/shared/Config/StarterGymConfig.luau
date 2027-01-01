--!strict
--[[
	StarterGymConfig
	Shared / Config

	The Starter Gym building, "version 2" (GAME_DESIGN.md §27, approved
	2026-10-21). StarterGymBuilder builds it at server start, around the rack
	rows of TrainingStationConfig.GymLayout:

	  - a double-height RACK HALL in the middle (all 30 racks);
	  - two-floor ROOM BLOCKS on the left, the right and the front, every room
	    with a glass front onto the hall (decoration only for now; NPCs later);
	  - the ENTRANCE in the front block: glass front, lobby with the spawn.

	Built in stages. Stage 1: floors, upper floor slabs, the room blocks'
	ceilings, every wall and glass front, the rooms. Stage 2: one pitched roof
	over the whole building with skylights over the hall, gable walls and steel
	roof beams. Stage 3: the balcony and the two glass staircases. Stage 4:
	the reception desk, the gym-name wall and the outside name sign, and
	(2026-10-23) automatic sliding doors in the entrance and the hall opening.
	Stage 5: room ceilings and lights.

	The building's size is WORKED OUT from GymLayout, so adding racks or rows
	moves the walls with it. Directions (as in GymLayout): the entrance is at
	-Z and the rows go back toward +Z. Walking in (toward +Z), your LEFT is +X.

	=========================================================================
	EVERY VALUE BELOW IS A PROVISIONAL STARTING VALUE, NOT FINAL.
	=========================================================================
]]

local StarterGymConfig = {}

-- How much room a rack needs around its position (ComboRack_01, facing 0;
-- StationLayout: deadlift stance 4.8 and exit spot 6.2 in front).
StarterGymConfig.RackFrontClearanceStuds = 7.0
StarterGymConfig.RackBackReachStuds = 2.05

-- The rack hall around the rows.
StarterGymConfig.SideAisleStuds = 14 -- beyond the outermost rack's half-spacing, each side
StarterGymConfig.BackAisleStuds = 14 -- behind the last row's racks
-- In front of row 1's lifting space: the front balcony (12) and the stairs
-- behind it (8) stand here, with a 10-stud walkway left before the racks.
-- Kept in step with GymLayout.firstRowZ so the lobby does not move.
StarterGymConfig.FrontOpenAreaStuds = 30

-- The room blocks.
StarterGymConfig.SideBlockDepthStuds = 30 -- left and right blocks, across (X)
StarterGymConfig.FrontBlockDepthStuds = 32 -- front block, front to back (Z)
StarterGymConfig.StoreyHeightStuds = 14 -- floor to floor; the hall's walls are two storeys tall
StarterGymConfig.SlabThicknessStuds = 1 -- upper floors and the blocks' flat roofs

StarterGymConfig.WallThicknessStuds = 1
StarterGymConfig.WallBandHeightStuds = 3 -- the dark strip along the bottom of the outer walls
StarterGymConfig.FloorThicknessStuds = 1

-- Openings.
-- The lobby, in the middle of the front block. 90 since 2026-10-21 (was 70):
-- the user asked for a bigger entrance so the reception desk can be bigger.
StarterGymConfig.LobbyWidthStuds = 90
StarterGymConfig.LobbyOpeningWidthStuds = 46 -- the wide opening from the lobby into the hall
StarterGymConfig.LobbyOpeningHeightStuds = 10
StarterGymConfig.EntranceWidthStuds = 16 -- in the glass front of the lobby
StarterGymConfig.EntranceHeightStuds = 10
StarterGymConfig.RoomDoorWidthStuds = 6
StarterGymConfig.RoomDoorHeightStuds = 9

--[[
	The roof (stage 2; GAME_DESIGN §27): ONE pitched roof over the WHOLE
	building, no flat roof tops (user, 2026-10-21). The ridge runs left to right
	(X) over the middle of the building; the two slopes come down to the front
	and back outer walls (the eaves, at the walls' top). The left and right ends
	are closed by triangular gable walls on the outer side walls.

	Under the roof, the room blocks keep flat CEILINGS over their upper rooms
	(hidden by the roof), and walls above the hall's glass fronts close the
	hall off from the space under the roof over the rooms.
]]
StarterGymConfig.RoofRiseStuds = 21 -- the ridge above the eaves (about 17 degrees)
StarterGymConfig.RoofThicknessStuds = 1
StarterGymConfig.RoofOverhangStuds = 1 -- past the gable walls at each end
-- Skylights: only over the rack hall (the rooms have ceilings). On each slope a
-- band that starts SkylightStartFromRidgeStuds from the ridge and reaches
-- SkylightDepthStuds further toward the eave (measured front to back), split
-- into separate windows along the ridge.
StarterGymConfig.SkylightStartFromRidgeStuds = 6
StarterGymConfig.SkylightDepthStuds = 21
StarterGymConfig.SkylightsPerSlope = 6
StarterGymConfig.SkylightGapStuds = 6 -- solid roof between two skylights
-- Exposed steel roof beams, evenly spaced along the hall: two rafters under
-- the slopes and a tie beam across at eave height each, and one ridge beam.
StarterGymConfig.RoofBeamCount = 9
StarterGymConfig.RoofBeamWidthStuds = 1
StarterGymConfig.RoofBeamDepthStuds = 1.5

--[[
	The balcony and the glass staircases (stage 3; GAME_DESIGN §27). The balcony
	is a U-shaped walkway on the upper floor's level around the left, front and
	right sides of the hall, in front of every upstairs room, with a glass
	railing. Two glass staircases rise from the hall's front corners, right
	where you walk in from the lobby: each runs along the front of the hall,
	just behind the balcony, up toward its corner and lands on the side
	balcony. They must leave every room door clear (checked by
	StarterGym_VerifyShell).
]]
-- Wide enough for 2-3 characters side by side, bulkier future players
-- included (user, 2026-10-21): a bulky character is about 3 studs wide.
StarterGymConfig.BalconyDepthStuds = 12
StarterGymConfig.RailingHeightStuds = 3.5
StarterGymConfig.RailingThicknessStuds = 0.3
StarterGymConfig.HandrailSizeStuds = 0.4
StarterGymConfig.ColumnSizeStuds = 1 -- steel columns under the balcony's inner edge
StarterGymConfig.StairWidthStuds = 8
StarterGymConfig.StairStepRiseStuds = 1 -- StoreyHeightStuds / this = the number of steps
StarterGymConfig.TreadThicknessStuds = 0.4
-- Where a staircase starts, measured in from the hall's side wall. It ends at
-- the side balcony (BalconyDepthStuds in), so it is this minus the balcony
-- long: 30 - 12 = 18 studs for the 14-stud climb.
StarterGymConfig.StairBottomFromSideStuds = 30

--[[
	The gym's name and the reception (stage 4; GAME_DESIGN §27, user
	2026-10-21), styled after the Academia 2.0 reception photo: a white
	counter with a glowing base, a computer, entrance gates, linear lights.

	  - the name wall: a dark sign on the lobby's left wall (as you walk in),
	    standing off the wall with a glowing halo round its edges, above the
	    reception desk in front of it;
	  - the outside sign: the same, on the front of the building above the
	    entrance, lit by two spotlights;
	  - the desk: a white counter (raised front ledge, work surface behind,
	    LED glow along its base), monitor, keyboard and card reader;
	  - entrance gates across the lobby, in front of the hall: turnstiles and
	    steel railings, with a wide free lane in the middle. Decoration only:
	    the turnstile arms are not solid, so nobody is ever blocked;
	  - a merch wall (shelves with shirts and shakers) opposite the desk;
	  - a white lobby ceiling with long LED strips and a light bar over the desk.
]]
StarterGymConfig.GymName = "ELITE PREP GYM"
StarterGymConfig.SignThicknessStuds = 0.3
StarterGymConfig.SignStandOffStuds = 0.6 -- the gap between a sign and its wall, where the halo glows
StarterGymConfig.SignHaloStuds = 0.25 -- how far the halo shows round the sign's edges
StarterGymConfig.NameWallHeightStuds = 7
StarterGymConfig.NameWallBottomStuds = 5 -- above the lobby floor, so the desk does not hide it
StarterGymConfig.FrontSignWidthStuds = 60
StarterGymConfig.FrontSignHeightStuds = 8
StarterGymConfig.FrontSignBottomStuds = 15 -- above the floor, on the wall above the lobby's glass front
-- The desk: in front of the name wall (which is as long as the desk), facing the middle of the lobby.
StarterGymConfig.DeskLengthStuds = 22
StarterGymConfig.DeskDepthStuds = 3.5
StarterGymConfig.DeskCounterHeightStuds = 4.4 -- the front ledge customers lean on
StarterGymConfig.DeskWorkHeightStuds = 3 -- the work surface behind it
StarterGymConfig.DeskGapToWallStuds = 6 -- room behind the desk for the receptionist (an NPC later)
StarterGymConfig.DeskCentreFromFrontStuds = 15 -- the desk's middle, from the lobby's front wall
-- An uploaded image cut into pieces (Roblox shrinks images wider than 1024
-- pixels), shown side by side, left to right, as one picture.
export type ImagePiece = { image: string, widthPixels: number }

-- The desk's whole front as ONE picture (user, 2026-10-21): their "SBD
-- Central" logo banner on a white background with chrome trim, a black band
-- with red lines behind the letters and red and black speed slashes. Drawn by
-- `art/scripts/build_desk_front.ps1` (22 x 4.1 studs, 3072 x 573 pixels) and
-- cut into `art/logos/EPG_DeskFront_1-3.png`, because the same details drawn
-- in Roblox had jagged edges and flickered. Each piece uploaded with the
-- game's group as creator; IDs as "rbxassetid://<number>", left to right.
-- Any piece empty = a plain white desk front.
StarterGymConfig.DeskFrontPieces = {
	{ image = "rbxassetid://133447969053464", widthPixels = 1024 }, -- EPG_DeskFront_1 (left end)
	{ image = "rbxassetid://126387502452428", widthPixels = 1024 }, -- EPG_DeskFront_2
	{ image = "rbxassetid://116605252867039", widthPixels = 1024 }, -- EPG_DeskFront_3 (right end)
} :: { ImagePiece }
-- The gym-name signs' background art behind "ELITE PREP GYM" (user,
-- 2026-10-21: a muscular back; the name stays big in the middle, over it).
-- Name wall: the user's 2170 x 725 artwork cropped to the wall's 22 x 7
-- (2170 x 690) and cut into `art/logos/EPG_NameWallArt_1-3.png`; its
-- see-through edges fade into the dark panel. Any image ID empty = a plain
-- dark sign.
StarterGymConfig.NameSignArt = {
	{ image = "rbxassetid://79949429252377", widthPixels = 723 }, -- EPG_NameWallArt_1 (left end)
	{ image = "rbxassetid://95378292317440", widthPixels = 723 }, -- EPG_NameWallArt_2
	{ image = "rbxassetid://98882870153735", widthPixels = 724 }, -- EPG_NameWallArt_3 (right end)
} :: { ImagePiece }
StarterGymConfig.NameSignArtHeightPixels = 690
-- Outside sign (60 x 8, 7.5 times wider than tall): the same art made wide
-- by `art/scripts/build_front_sign_art.ps1` so it fills the WHOLE sign
-- (user, 2026-10-21): the sharp figure in the middle on a blurred, darkened,
-- enlarged copy of itself. Cut into `art/logos/EPG_FrontSignArt_1-4.png`.
StarterGymConfig.FrontSignArt = {
	{ image = "rbxassetid://82111432062100", widthPixels = 960 }, -- EPG_FrontSignArt_1 (left end)
	{ image = "rbxassetid://111820337142904", widthPixels = 960 }, -- EPG_FrontSignArt_2
	{ image = "rbxassetid://79408703692167", widthPixels = 960 }, -- EPG_FrontSignArt_3
	{ image = "rbxassetid://118298598117791", widthPixels = 960 }, -- EPG_FrontSignArt_4 (right end)
} :: { ImagePiece }
StarterGymConfig.FrontSignArtHeightPixels = 512
-- The user's own "SBD Central" logo banner (barbell over "SBD CENTRAL",
-- transparent, 2172 x 564), the pieces first uploaded for the desk
-- (art/logos/SBDCentral_DeskBanner_1-3.png, Group 529442797). The Shop's
-- logo wall and counter show it on black (user, 2026-10-23: like an SBD stand).
StarterGymConfig.ShopLogoPieces = {
	{ image = "rbxassetid://72367430802433", widthPixels = 724 }, -- SBDCentral_DeskBanner_1 (left)
	{ image = "rbxassetid://137359481610495", widthPixels = 724 }, -- SBDCentral_DeskBanner_2
	{ image = "rbxassetid://72007290259241", widthPixels = 724 }, -- SBDCentral_DeskBanner_3 (right)
} :: { ImagePiece }
StarterGymConfig.ShopLogoHeightPixels = 564
-- Where the Shop's gear models live (art/roblox/ShopGear_01.rbxmx, Rojo-mapped).
StarterGymConfig.ShopGearTemplate = "ShopGear_01"
-- The gates: a line across the lobby this far in front of the hall's glass.
StarterGymConfig.GateLineFromHallStuds = 5
StarterGymConfig.GateFreeLaneStuds = 16 -- the open middle lane (as wide as the entrance)
StarterGymConfig.GateLaneStuds = 4 -- each turnstile lane
StarterGymConfig.TurnstilesPerSide = 2
-- The lights.
StarterGymConfig.CeilingStripCount = 4
StarterGymConfig.CeilingStripWidthStuds = 0.4
StarterGymConfig.SignTextColor = Color3.fromRGB(255, 255, 255)
StarterGymConfig.SignAccentColor = Color3.fromRGB(200, 32, 40) -- the red of the 25 kg plates
StarterGymConfig.LightColor = Color3.fromRGB(255, 250, 240) -- a clean, slightly warm white

--[[
	Lighting (stage 5; References/Visual Style: "bright, clean, even
	lighting"). The Lighting service's own settings (ambient light, time of
	day, Future lighting) are in default.project.json, which Rojo applies.
	Here: what StarterGymBuilder adds to the building.

	  - white ceilings under the ground-floor rooms and under the balcony, so
	    nobody looks up at the upper floor's tiles;
	  - in the rack hall: long LED light bars hanging under the steel beams,
	    front to back, in a few segments each;
	  - in every room except the lobby (which has its own LED strips): one
	    square LED panel in the middle of the ceiling.

	Every light is a SurfaceLight shining down from a glowing (Neon) part,
	without shadows (cheaper, and the rooms stay evenly lit).
]]
StarterGymConfig.CeilingThicknessStuds = 0.2
StarterGymConfig.HallLightDropStuds = 2 -- how far the light bars hang below the steel beams
StarterGymConfig.HallLightSegmentsPerRow = 3
StarterGymConfig.HallLightGapStuds = 4 -- between two segments of a row
StarterGymConfig.HallLightWidthStuds = 0.6
StarterGymConfig.HallLightRange = 40 -- the bars hang about 24 studs above the floor
StarterGymConfig.HallLightBrightness = 1.1 -- (was 1.5; user 2026-12-08: "the light is extremely bright", LightingConfig)
StarterGymConfig.RoomLightPanelStuds = 6
StarterGymConfig.RoomLightRange = 18 -- a storey is 14 studs high
StarterGymConfig.RoomLightBrightness = 1.2
-- Rooms that bring their own (warm) lights in RoomProps and get no white panel.
StarterGymConfig.OwnLightRooms = { Sauna = true }

--[[
	The automatic sliding doors (user, 2026-10-23: "like the ones you see in
	stores"), in the entrance and in the lobby's wide opening into the hall.
	Glass panels close the opening from the lobby side and slide apart, behind
	the fixed glass, when anyone comes near (either side); they slide shut
	again a moment after everyone has gone. StarterGymBuilder builds them
	(Doors.EntranceDoor and Doors.HallDoor, tagged AutoDoorTag) and the
	client's AutoDoorAnimator moves them on every player's screen.
]]
StarterGymConfig.AutoDoorTag = "AutoDoor"
StarterGymConfig.EntranceDoorPanelsPerSide = 1
-- The hall opening is 46 wide: one 23-stud panel per side would not fit
-- beside it in the lobby when open, so two per side slide over each other.
StarterGymConfig.HallDoorPanelsPerSide = 2
StarterGymConfig.DoorSensorReachStuds = 10 -- how far in front of and behind the doors someone opens them
-- The two doors on a new player's way open sooner from the side they come from (spawn test, 2027-01-01: three testers with every
-- hint hidden took the closed glass for a locked gym): whoever arrives already sees them open. Not from the other side: the
-- lobby's arrival spot is 17 studs from the way out, and that door must stay shut behind them.
StarterGymConfig.EntranceOpensFromStuds = 24 -- from outside (they arrive 21 away)
StarterGymConfig.HallOpensFromStuds = 56 -- from the lobby and from in front of the gym, so the racks show through both doors
StarterGymConfig.DoorSensorSideStuds = 2 -- and how far past the entrance's sides
StarterGymConfig.DoorSlideSeconds = 0.6 -- closed to fully open
StarterGymConfig.DoorHoldOpenSeconds = 1 -- they stay open this long after the last person has left
StarterGymConfig.DoorPanelThicknessStuds = 0.3
StarterGymConfig.DoorPanelOverlapStuds = 0.5 -- each closed panel reaches this far behind the fixed glass
StarterGymConfig.DoorFrameStuds = 0.25 -- the aluminium frame round each panel
-- Rooms whose doorway gets real swing doors (user, 2026-10-23: the sauna must
-- not have an open door; 2026-10-25: bigger, double doors). A frame fills the
-- rest of the doorway, and the doors swing into the room when someone is near.
-- The lockers (user, 2026-10-25: a locker room must not be seen into and needs
-- a door) get a single solid door without a window.
export type SwingDoorSpec = {
	openingWidth: number, -- the hole in the wall
	openingHeight: number,
	leaves: number, -- 1 = a single door, 2 = double doors
	width: number, -- all leaves together, inside the frame
	height: number,
	window: boolean, -- a window in each leaf
	look: string, -- Looks names: the leaves,
	frame: string, -- the frame round them,
	handle: string, -- the handles
	plaque: boolean?, -- false = no name plaque over the door (default: one)
}
StarterGymConfig.SwingDoors = {
	Sauna = { openingWidth = 8, openingHeight = 10, leaves = 2, width = 7.4, height = 9, window = true,
		look = "SaunaWood", frame = "SaunaWood", handle = "SaunaBench" },
	Lockers = { openingWidth = 6, openingHeight = 9, leaves = 1, width = 5.2, height = 8.6, window = false,
		look = "LockersSlats", frame = "SignPanel", handle = "Stainless" },
} :: { [string]: SwingDoorSpec }
StarterGymConfig.SwingDoorSensorReachStuds = 5 -- on each side of the wall

--[[
	Closed rooms (GAME_DESIGN §27 "Closed rooms and the spa wing", user
	2026-10-26: real-life rooms are not seen into and have doors). Only the
	GlassFrontRooms keep a glass front onto the hall (shop windows). Every other
	room has a solid wall wherever it faces the hall and a real door that
	closes (SwingDoors, or else one solid door coloured like its room's wall),
	except the lobby and the OpenDoorwayRooms.

	ClosedRooms: what the hall sees of a room. `label` is the room's name on its
	name plaque; `colour` paints its wall on the hall side and its door
	(2026-10-26; the user found plain colours "lazy", so they stay only until
	the room's themed front is built); `face` = a Looks name for the wall's hall
	side instead (a themed front's base texture; RoomProps FRONT adds its
	details); `slats` = oak slats instead (the lockers); `door` = a Looks name
	for the door instead of the colour; `plaque = false` = no name plaque. A
	room with no entry gets a plain door and its own name.
	The name plaque (user 2026-10-26, with photos of real office door signs:
	"instead of the big ugly text on top of every room, a small sign"): a room
	with a wall onto the hall gets a small wall plaque beside its door
	(NamePlaque below), on the door's right as you face it (`plaqueSide = -1`:
	its left), `plaqueOffset` studs from the door trim (default
	NamePlaque.offsetStuds); other rooms keep a small plaque over the door.
]]
-- How far a themed front's details may stand out from its wall (aisles and the
-- 12-stud balcony stay clear).
StarterGymConfig.FrontDepthStuds = 3
StarterGymConfig.GlassFrontRooms = { Cafe = true, SupplementBar = true, Shop = true } :: { [string]: boolean }
-- The showers are reached only through the lockers, which have the door.
StarterGymConfig.OpenDoorwayRooms = { Showers = true } :: { [string]: boolean }
--[[
	Rooms open to the hall (user 2026-10-26, from a drawn plan: "remove all the
	walls of the 3 rooms, leaving the gym manager office"): no wall and no door
	onto the hall, only steel columns holding up the floor above at the hall's
	edge; the gym's rubber floor runs in from the hall. A room name repeated in
	neighbouring places in Rooms is one zone across them. RoomProps FURNISH
	fills them like rooms (the "door" is the middle of the open side).
]]
StarterGymConfig.OpenToHall = { TrainingZone = true } :: { [string]: boolean }
StarterGymConfig.OpenZoneColumnSpacingStuds = 12 -- about; the columns split the open side evenly
StarterGymConfig.OpenZoneColumnStuds = 1.2 -- square

--[[
	Real wall mirrors (user 2026-10-26: "make this mirror reflect like a
	mirror"; Roblox's Reflectance only mirrors the sky): RoomProps tags a mirror
	part with MirrorTag and its "Facing" attribute (the direction its glass
	faces); the client's MirrorController shows a mirrored copy of the room
	in front of it, and the players in it, seen from that player's camera.
	Only within MirrorRangeStuds of the glass; the room is copied MirrorDepthStuds
	deep in front of it (MirrorSideStuds past each side, MirrorHeightStuds tall).
]]
StarterGymConfig.MirrorTag = "Mirror"
StarterGymConfig.MirrorRangeStuds = 70
StarterGymConfig.MirrorDepthStuds = 70 -- deep enough to show the racks across the hall
StarterGymConfig.MirrorSideStuds = 25
StarterGymConfig.MirrorHeightStuds = 80 -- up and down from the glass's middle: the hall's roof too

--[[
	The Cardio room's machines (user 2026-10-26: look-only, players "hop on a
	machine for a fun running/cycling animation, no stats"). RoomProps tags each
	machine Model with CardioMachineTag and its item name in the "Kind"
	attribute; the server's CardioMachineService puts a "Hop on" prompt on it
	and holds a player there; the client's CardioMachineAnimator moves them.
	Nothing is saved and nothing is rewarded.

	Per kind (RoomProps_09, art/scripts/build_room_props_09.py POSES): `spot` is
	where the player's feet (standing) or seat (seated) go, in the placed
	machine's own space from its pivot (the bottom centre of its bounding box;
	-Z is the machine's front, and the player faces +Z, the machine's back);
	`motion` is the animation. `chainFrom` (rower) and `pulleys` (ski erg) are
	where the moving chain / cords start. The bike's rider reaches (IKControl):
	`feet` are the pedals, from the crank's centre at rest; `hands` the grips,
	from the pivot (Roblox mirrors Blender's X: -X is the rider's right).
]]
StarterGymConfig.CardioMachineTag = "CardioMachine"
export type CardioMachine = {
	label: string,
	motion: string,
	spot: Vector3,
	seated: boolean,
	chainFrom: Vector3?,
	pulleys: { Vector3 }?,
	feet: { [string]: Vector3 }?,
	hands: { [string]: Vector3 }?,
}
-- The gym's own rider on a machine (GymPeople, user 2026-12-23): moved like a player on it.
StarterGymConfig.CardioPersonTag = "CardioPerson"
StarterGymConfig.CardioMachines = {
	Treadmill = { label = "Treadmill", motion = "Run", spot = Vector3.new(0, 0.66, -0.75), seated = false },
	-- Sized for Roblox avatars (hips about 2 studs up), user 2026-10-26.
	ExerciseBike = {
		label = "Exercise bike",
		motion = "Cycle",
		spot = Vector3.new(0, 1.75, -0.8),
		seated = true,
		feet = { LeftFoot = Vector3.new(0.6, 0, -0.4), RightFoot = Vector3.new(-0.6, 0, 0.4) },
		hands = { LeftHand = Vector3.new(0.45, 3.12, 0.25), RightHand = Vector3.new(-0.45, 3.12, 0.25) },
	},
	Rower = {
		label = "Rowing machine",
		motion = "Row",
		spot = Vector3.new(0, 1.6, -0.85),
		seated = true,
		chainFrom = Vector3.new(0, 1.85, 2.65),
	},
	SkiErg = {
		label = "Ski erg",
		motion = "Ski",
		spot = Vector3.new(0, 0.26, -0.55),
		seated = false,
		pulleys = { Vector3.new(-0.4, 5.6, 0.15), Vector3.new(0.4, 5.6, 0.15) },
	},
} :: { [string]: CardioMachine }
StarterGymConfig.CardioPromptHoldSeconds = 0.3
StarterGymConfig.CardioPromptDistanceStuds = 7

--[[
	The records wall (user 2026-10-26): the hall's back wall, behind the rack
	rows, becomes a display of the leaderboard, the main records and the meet
	ladder. StarterGymBuilder leaves a front region "Front_<name>" over it (no
	door) and RoomProps FRONT[<name>] builds the boards, up to `heightStuds`.
	Look only for now: the boards' names and numbers come from player data in
	a later gameplay step.
]]
StarterGymConfig.RecordsWall = { name = "RecordsWall", heightStuds = 22 }

--[[
	The main hall's clean realistic finish (HallFinish, 2026-12-02, GAME_DESIGN §44.1), laid after the rest of the
	gym: a lifting platform under every gym rack (an oak centre between two rubber mats, a dark CENTRAL logo burned
	into the oak's front), lighter rubber aisles across the hall between the rows, and painted brick lining the back
	wall round the records board. Floor finishes are flat slabs like the floors themselves; they stand `raise` above
	the hall floor (more than 0.05, so the two tops never flicker), the rack feet sink that far into them (1.35 cm).
	Platform sizes are from the rack's position (its floor centre): ComboRack_01 is 9.9 wide and reaches 3.4 in front
	and 2.0 behind; the deadlift stance is 4.8 and the exit spot 6.2 in front of it (StationLayout).
]]
StarterGymConfig.HallFinish = {
	raise = 0.06,
	platformHalfWidth = 6, -- 12 wide: the rack (9.9) plus a margin; racks are 16 apart, so 4-stud gaps between
	platformFront = 8, -- in front of the rack's position (the exit spot is 6.2)
	platformBack = 2.6, -- behind it (the rack reaches 2.0)
	oakHalfWidth = 2.8, -- the oak centre; the rest each side is rubber mat
	aisleWidth = 6, -- the rubber aisles across the hall, midway between two rows' platforms
	logo = {
		image = "rbxassetid://114644943724696", -- CentralGearLogo_03 (white, 4:1), tinted dark by the decal
		color = Color3.fromRGB(46, 30, 18),
		transparency = 0.15,
		width = 3.6,
		fromFront = 1.4, -- the logo's centre, in from the platform's front edge
		lift = 0.05, -- its holder above the oak (a fully transparent part); 0.05 proud, the no-flicker rule
	},
	lining = 0.06, -- the brick lining's thickness on the back wall (the board stands 0.06 off the wall)
	dadoHeight = 3, -- the charcoal brick band along the bottom (the outer walls' band is 3 too)
}

--[[
	The lobby's realistic finish (LobbyFinish, 2026-12-02, realistic world area 2): the floor is LobbyFloor (light
	terrazzo); LobbyFinish lines the side walls (walnut behind the reception desk on +X, painted brick with the hall's
	charcoal band on -X, 0.06 thick: the name wall and merch wall stand further out), lays a rubber mat inside the
	entrance, stands two of the rooms' leafy plants (SBarPlant) by the glass front, and hides the place's default
	spawn pad in the lobby (players still spawn there; it was Roblox's grey block with its sun decal).
]]
StarterGymConfig.LobbyFinish = {
	lining = 0.06,
	-- inside the entrance (16 wide), from the glass front in; at 20 x 6 in black it read as a stark black slab
	entranceMat = { halfWidth = 9, depth = 4.5, raise = 0.06 },
	plants = { { x = 20, fromFront = 2.2 }, { x = -20, fromFront = 2.2 } }, -- either side, clear of the door panels
}

--[[
	Outside (OutdoorFinish; campus master plan v2, user 2026-12-02: "Approve the plan"; the picture is
	D:\ClaudeScratch\campus\v2\Campus_Master_Plan_v2.png, made by site_plan.py there). The place's Baseplate is resized to
	the campus's lawn (Roblox's own Grass; its grid Texture hidden: it showed through the gym floors from far away); the
	paved areas lie on it as flat slabs, `raise` above it (0.01 above the gym's floors, which they only meet edge to
	edge: nothing paved overlaps a floor). ONE ground system: concrete paths (edged, `edge`), warm pavers in the plaza,
	big slabs at the entrances, wood decks, a rubber strongman yard. The ring road, sidewalks, parking, beach and sea are
	CampusGround's (CampusConfig.Ground). The gym's outer walls still get the 0.06 red brick layer (to be replaced by
	the new gym front, plan stage 2).
	Buildings (their own configs; CampusConfig.Buildings): gym x -126..126 z -37..107 (door z -37); Community Center
	x -70.5..70.5 z -229..-164; Local meet x 170..234 z -95..-37 (door z -95 onto Meet Street); State arena x 146..258
	z -257..-145 (door z -145); Nationals x -292..-113 z -230..-145 (door x -211, z -145 onto Champions Way); W Chews
	x -173..-92 z -95..-51 (door z -95); Strongman shed x -298..-214 z -38.5..24.5 (door x -256, z -38.5 onto its yard).
]]
StarterGymConfig.OutdoorFinish = {
	lining = 0.06,
	-- The red brick layer on the gym's outer walls: OFF since the gym's new outside (GymExterior, 2026-12-03, user: "It
	-- does not look good or make sense for it to be full brick").
	brick = false,
	world = { x0 = -362, x1 = 362, z0 = -322, z1 = 177, depth = 20 }, -- the Baseplate = the lawn (top at y 0)
	raise = 0.06, -- paved slabs' top above the lawn
	edging = { width = 1, proud = 0.05 }, -- the darker kerb strips along both long sides of an `edge` path
	-- (Campus master plan v4, 2026-12-03: the ground is round and built by CampusGround from CampusConfig; no paved
	-- slabs here any more.)
	paved = {} :: { { name: string, look: string, x0: number, x1: number, z0: number, z1: number, edge: boolean? } },
}
export type ClosedRoom = {
	label: string,
	colour: Color3?,
	face: string?,
	slats: boolean?,
	door: string?,
	plaque: boolean?,
	plaqueSide: number?,
	plaqueOffset: number?,
}
StarterGymConfig.ClosedRooms = {
	Lockers = { label = "LOCKER ROOM", slats = true },
	-- Ground floor.
	-- Themed fronts, batch 2a: walnut panels, a frosted window with blinds, brass lamps.
	Office = { label = "OFFICE", face = "OfficeWalnut", door = "OfficeWalnut", plaqueSide = -1 },
	-- (Dumbbells, Machines and the Index room became the open TrainingZone, user 2026-10-26.)
	-- Batch 2a: green corrugated steel, stencilled letters, crates on a pallet, stacks of bumper plates.
	Storage = { label = "STORAGE", face = "StorageSteel", door = "SignPanel" },
	Cardio = { label = "CARDIO", face = "FrontGraphite", door = "CardioTrack" }, -- running track, speed lines
	-- Behind the cafe: the cafe's own "STAFF ONLY" sign is over this door.
	StaffRoom = { label = "STAFF ROOM", colour = Color3.fromRGB(96, 132, 160), plaque = false }, -- dusty blue
	-- Upper floor. The spa wing: its wall onto the hall, then the rooms off its
	-- corridor (oak doors; the sauna's own doors are in SwingDoors).
	SpaReception = { label = "RECOVERY & SPA", face = "MassageStone", door = "LockersSlats" }, -- stone, oak, planters
	Sauna = { label = "SAUNA" },
	Recovery = { label = "RECOVERY", door = "LockersSlats" },
	Massage = { label = "MASSAGE", door = "LockersSlats" },
	SpareRoom = { label = "THE DOJO", colour = Color3.fromRGB(150, 154, 160) }, -- Ryo Tachi cuts straw in here (user 2026-12-26: fill the empty rooms)
	-- Themed fronts, batch 2b: a chalkboard in an oak frame with chalk technique drawings (the plaque on its oak pillar).
	Classroom = { label = "CLASSROOM", face = "ClassroomBoard", door = "LockersSlats", plaqueOffset = 0.2 },
	-- Batch 2b: charcoal felt, acoustic foam panels in colours, a studio mic, ON AIR over the door.
	MediaRoom = { label = "MEDIA ROOM", face = "MediaFelt", door = "SignPanel" },
	-- Batch 2b: light oak with horizontal slats, bands on hooks, foam-roller racks.
	WarmUp = { label = "WARM-UP & MOBILITY", face = "LockersSlats", door = "LockersSlats" },
	-- The Mock Meet Room (was Max Testing; user 2026-10-27: "more realistic"): black, red stripes, plates.
	MockMeet = { label = "MOCK MEET", face = "MaxBlack", door = "MaxBlack" },
	-- Batch 2b: navy panels, a big whiteboard with the week's programme, clipboards.
	Coach = { label = "COACHES", face = "CoachesNavy", door = "CoachesNavy" },
	Lounge = { label = "LOUNGE", colour = Color3.fromRGB(214, 108, 88) }, -- coral
	TrophyRoom = { label = "TROPHY ROOM", colour = Color3.fromRGB(176, 136, 48) }, -- gold
} :: { [string]: ClosedRoom }
-- The name plaque beside a closed room's door (see ClosedRooms; user 2026-10-26, from photos of real
-- office door signs): a brushed-steel back plate on four stand-offs, a black face, the name in pale gold, at
-- eye height. Measured along the wall from the door trim, and up from the floor.
StarterGymConfig.NamePlaque = {
	offsetStuds = 1.4, -- from the door trim to the plaque (clear of the fronts' door portals)
	widthStuds = 2.0,
	bottomStuds = 5.6,
	heightStuds = 1.4,
	standOffStuds = 0.24, -- the back plate's distance from the wall (clear of slats and battens)
	textColour = Color3.fromRGB(232, 206, 140),
}

-- The door of a closed room that has no SwingDoors entry: one solid door
-- (no window, user 2026-10-26), its look from ClosedRooms.
StarterGymConfig.ClosedRoomDoor = { openingWidth = 6, openingHeight = 9, leaves = 1, width = 5.2, height = 8.6,
	window = false, look = "DoorPlain", frame = "SignPanel", handle = "Stainless" } :: SwingDoorSpec

--[[
	The rooms (GAME_DESIGN §27). What each room is and holds was approved by
	the user on 2026-10-23 (step 6); the ground floor's furniture is built by
	RoomProps (6a), the upper floor keeps placeholder names until step 6b. A
	name here is the room's name in Workspace. Each becomes an
	invisible region part "Room_<Name>" in Workspace.StarterGym.Rooms, with its
	floor and door position as attributes, ready for NPCs and signs later.
]]
StarterGymConfig.Rooms = {
	-- The side blocks, FRONT TO BACK. Left = +X (your left as you walk in).
	-- A name in two neighbouring places is ONE room across both (no wall
	-- between, one door in the middle): the sauna upstairs, where Room8 and
	-- Room7 were (user, 2026-10-25: upstairs, bigger).
	-- Where each room goes: user, 2026-10-26 (GAME_DESIGN §27 "Closed rooms and
	-- the spa wing"); the old ground-floor Coach room is Cardio, the coaches
	-- are upstairs (where the Studio was planned).
	-- The left block's upper floor is the Recovery & Spa wing (SpaWing below).
	-- The Dumbbells, Machines and Index rooms became one open dumbbell & machine
	-- zone (OpenToHall, user 2026-10-26); the Office took over the Index's "learn the game" job.
	LeftGround = { "Office", "TrainingZone", "TrainingZone", "TrainingZone" },
	RightGround = { "Storage", "SupplementBar", "Cardio", "Shop" },
	LeftUpper = { "SpaWing", "SpaWing", "SpaWing", "SpaWing" },
	-- SpareRoom: where Strongman was (it is the StrongmanShed beside the gym now); THE DOJO since 2026-12-26.
	RightUpper = { "SpareRoom", "SpareRoom", "Classroom", "MediaRoom" },
	-- The front block between its two corner rooms, LEFT TO RIGHT as you walk in.
	-- Ground: the middle one is the lobby (LobbyWidthStuds); upstairs: equal widths.
	FrontGround = { "Lockers", "Lobby", "Cafe" },
	FrontUpper = { "WarmUp", "MockMeet", "Coach" },
	-- The front corners, both floors (the stairs' place in the drawing; see stage 3).
	-- Ground: reached through Lockers (left) and Cafe (right). The Staff Room was
	-- the Kitchen (user, 2026-10-25: the steak kitchen becomes its own building).
	-- Upper: reached through Warm-up (left) and Coach (right).
	CornerGround = { Left = "Showers", Right = "StaffRoom" },
	CornerUpper = { Left = "Lounge", Right = "TrophyRoom" },
}

--[[
	The Recovery & Spa wing (GAME_DESIGN §27 "Closed rooms and the spa wing",
	user 2026-10-26: three big rooms). It fills the places named `name` in
	Rooms (the left block's upper floor): one door from the balcony into the
	reception at the wing's front end, across the whole block; from there a
	corridor runs back along the hall wall, and the rooms open off it, front
	to back, each with its own door. The last room takes what is left. No
	windows onto the hall.
]]
--[[
	The Strongman Shed (GAME_DESIGN §27 "Strongman becomes an outdoor yard",
	then "a big shed", user 2026-10-26): its own building, disconnected from the
	gym, beside it on the side `side` (-1 = -X: on your right as you face the
	entrance from outside, by the Cafe corner), `gapStuds` from its side wall,
	its front level with the gym's front so players see it as they walk out. A
	steel and timber barn: weathered timber along the bottom, dark corrugated
	steel above, a pitched corrugated roof (the ridge front to back, gable ends
	front and back), steel trusses with hanging lamps inside, and a big roller
	door in its front, always rolled up (no sign over it: user, 2026-10-27).
	RoomProps lays out its equipment (FURNISH.StrongmanShed) like a room's, from the door.
]]
--[[
	The gym's new outside (campus plan v4 stage 2, 2026-12-03; GymExterior.luau; model GymExterior_01, built in game
	coordinates): each part's pivot (its bounds' bottom middle, from the Blender build's printout) and the hidden blocks
	for what sticks out (the two stone fins, the portal's jambs).
]]
StarterGymConfig.GymExterior = {
	pivots = {
		GymSkin = Vector3.new(0, 0, 35.05),
		GymEntry = Vector3.new(0, 0, -44),
		GymRoof = Vector3.new(0, 27.45, 35.05),
	},
	blocks = { -- min and max corners
		{ Vector3.new(52, 0, -46), Vector3.new(64, 33, -37.2) },
		{ Vector3.new(-64, 0, -46), Vector3.new(-52, 33, -37.2) },
		{ Vector3.new(45, 0, -38.5), Vector3.new(47.2, 14.6, -37.05) },
		{ Vector3.new(-47.2, 0, -38.5), Vector3.new(-45, 14.6, -37.05) },
	},
	-- Which pieces cast a shadow (the rest are a skin over walls and a roof that already do).
	shadows = { GymEntry_Fin = true, GymEntry_Canopy = true, GymSkin_Fins = true },
	--[[
		The real windows (user 2026-12-03: "Make it see through like glass" -> "Windows where it fits"). Only the free
		stretches of the furnished, non-private rooms' outer walls (measured in Studio): the café over its booths, the
		coach's office above it, the mock meet room either side of its board. The supplement bar and the training zone
		have no free wall (fridge, screens, shelves; mirror, steel panels); the cardio room's TV leaves only one bay each
		side (tried: two peepholes, dropped); the unfurnished upstairs rooms wait for furniture. Edges sit on the model's
		fins (front wing: 13 bays of 6.0769 from x -126) or the curtain's mullions (every 5). `lo`/`hi` = what is cut
		(the old wall and the room's lining, which stands 0.55 inside the wall); `wallLo`/`wallHi` = the invisible
		blocker in the wall's thickness. GymExterior frames each opening in dark aluminium from the wall to the lining.
		The model's clear glass and panel openings (build_gym_exterior_01.py WINDOWS) must match the first two.
	]]
	windows = {
		{ name = "Cafe", along = "X", lo = Vector3.new(-89.538, 4.5, -37.05), hi = Vector3.new(-71.308, 11.5, -35.3),
			wallLo = Vector3.new(-89.538, 4.5, -37), wallHi = Vector3.new(-71.308, 11.5, -36) },
		{ name = "Coach", along = "X", lo = Vector3.new(-89.538, 16, -37.05), hi = Vector3.new(-71.308, 25, -35.3),
			wallLo = Vector3.new(-89.538, 16, -37), wallHi = Vector3.new(-71.308, 25, -36) },
		-- Behind the curtain above the lobby (no model change: the curtain is glass all over).
		{ name = "MockMeet_1", along = "X", lo = Vector3.new(-30, 17.6, -37.05), hi = Vector3.new(-10, 26.8, -35.3),
			wallLo = Vector3.new(-30, 17.6, -37), wallHi = Vector3.new(-10, 26.8, -36) },
		{ name = "MockMeet_2", along = "X", lo = Vector3.new(10, 17.6, -37.05), hi = Vector3.new(30, 26.8, -35.3),
			wallLo = Vector3.new(10, 17.6, -37), wallHi = Vector3.new(30, 26.8, -36) },
	},
}

StarterGymConfig.StrongmanShed = {
	-- Campus master plan v4 (2026-12-03, user: "a giant outside area, on the beach ... removing the shed"): the shed
	-- is not built; strongman is the Strongman Beach (CampusConfig.StrongmanBeach). Its settings stay for reference.
	-- (It was look-only: "no gameplay yet".)
	enabled = false,
	name = "StrongmanShed",
	side = -1,
	gapStuds = 90, -- campus master plan v2 (2026-12-02): x -298..-214, its yard in front (plan v1 44, before that 12)
	widthStuds = 80, -- outside, across (X)
	depthStuds = 60, -- outside, from its front (level with the gym's front) back (Z)
	wallHeightStuds = 16,
	roofRiseStuds = 9, -- the ridge above the walls' top
	roofOverhangStuds = 1.5,
	timberBandStuds = 4, -- the weathered timber along the bottom of the walls
	doorWidthStuds = 22,
	doorHeightStuds = 13,
	trussSpacingStuds = 12,
}

export type SpaWingRoom = { name: string, lengthStuds: number? }
StarterGymConfig.SpaWing = {
	name = "SpaWing",
	reception = "SpaReception",
	receptionDepthStuds = 20, -- front to back
	corridorWidthStuds = 6, -- from the hall wall's inside face to the corridor wall's middle
	rooms = {
		{ name = "Sauna", lengthStuds = 33 },
		{ name = "Recovery", lengthStuds = 28 },
		{ name = "Massage" },
	} :: { SpaWingRoom },
}

--[[
	The rooms' 3D props (2026-10-25): uploaded as Model assets owned by the
	game's group (art/materials/materials.json) and loaded by RoomProps with
	InsertService when the server starts. A room whose props fail to load uses
	simple part-built ones (or leaves them out).
	An asset holds one item per name prefix ("<Item>_<Piece>": SBarWhey_Body,
	Locker_Door, ...); `whole` makes the whole asset one item instead (a Poly
	Haven model with its own part names). Sources: art/scripts/
	build_sbar_props_01.py, prep_sbar_plant.py, build_room_props_02.py, build_room_props_03.py.
]]
-- `rename` gives one of an asset's items another name, where a later asset has a different model under the same name.
export type PropAsset = { id: number, whole: string?, rename: { [string]: string }? }
StarterGymConfig.PropAssets = {
	{ id = 132125943556268 }, -- SBarProps_02: supplement bar products, shaker, bar stool (SBarProps_01 82461187336012 with
	-- the pieces the game always paints the same joined, performance pass 2026-12-20, user "Yes, upload all")
	{ id = 72818612497691, whole = "SBarPlant" }, -- SBarPlant_01: the leafy potted plant
	{ id = 95409978233696 }, -- RoomProps_02: Lockers, Cafe and Staff Room
	{ id = 95190345614206 }, -- RoomProps_03: Showers, Recovery and Massage
	-- RoomProps_04: themed room fronts, batch 1. Its slim planter is "WallPlanter" here: Campus_02 has a 6 x 6 street
	-- "Planter", which took its place from 2026-12-03 to 12-23 and left five fronts and the records wall unbuilt.
	{ id = 103672329284661, rename = { Planter = "WallPlanter" } },
	{ id = 125479986784261 }, -- RoomProps_05: Strongman Yard (tyre, sandbag, yoke, farmer's handle)
	{ id = 71767379502226 }, -- RoomProps_06: themed room fronts, batch 2a (weight stack, sconce, crate, pallet, bumper plate, medal)
	{ id = 122130943505239 }, -- RoomProps_07: themed room fronts, batch 2b (mic, ON AIR lamp, headphones, band, roller, rack, clipboard)
	{ id = 129805125310943 }, -- RoomProps_08b: the open zone's machines (tricep pulldown, lat pulldown, seated row, leg
	-- extension); RoomProps_08 122294195016059 with same-look pieces joined (performance pass 2026-12-20)
	{ id = 77291688307242 }, -- RoomProps_09: the Cardio machines (treadmill, exercise bike, rower, ski erg)
	{ id = 127520535803138 }, -- CardioTV_01: the Cardio room's wall TV and soundbar
	{ id = 104295814087547 }, -- MockMeet_01: the Mock Meet's check-in desk, platform, wait bench, board frame, banner
	{ id = 80843208048332 }, -- Furniture_01: office chair, desk, monitor + keyboard, shelf frames, storage box, books
	{ id = 110775352617639 }, -- Lights_01: hall light bar, ceiling panel, shed lamp, stage light, track spot and rail
	{ id = 138346322157297 }, -- Doors_01: door leaves, handles, name plaque, sliding-door frame and sensor, door sign
	-- (StarterGymBuilder paints the Doors_01 pieces with each door's own looks, so they have no colourways.)
	{ id = 78320327648297 }, -- Reception_01: reception desk, card reader, light strip, turnstile and arm, railing,
	-- merch wall, outside sign lamp
	{ id = 135516072435746 }, -- CafeShop_01: counter, wall shelf, till, round and high tables, window bar, blender,
	-- drinks fridge, supplement bar counter, slatwall, podium, tee stack, tee table, shop counter top
	{ id = 72413560307802 }, -- Spa_01: sauna bench, duckboard, heater, lamp, bucket, thermometer, shower screen,
	-- wall ladder, plunge step, floor mat
	{ id = 106359740301632 }, -- BackRooms_01: kitchen unit, cork board, hang rail, coat hook, filing cabinet, wall
	-- clock, whiteboard frame, laptop, flat plate, bar stand, flat bench, chalk stand, strongman rig
	{ id = 82188043511002 }, -- Fronts_01: barbell (lying, standing), wall bar rack, gun rack, judges' lights, stick,
	-- duster, foam tile, blinds
	{ id = 103112945740574 }, -- LocalMeet_03: the chalk stand a lifter chalks up at (art/scripts/build_local_meet_03.py)
	{ id = 101716180690166 }, -- GearCrate_01: the gear crates in the Shop's opening intro (art/scripts/build_gear_crate_01.py)
	{ id = 139793685980962 }, -- Steel_01: steel I-beam and round handrail (StarterGymBuilder stretches them)
	{ id = 96498344946081 }, -- LocalMeet_01: referee light box, tiered seating, awards podium, plate tree, the venue's
	-- entrance building outside the gym (all placed by LocalMeetVenue)
	{ id = 71979666360161 }, -- LocalMeet_02: crowd barricade, referee chair, platform number sign, awards backdrop (all
	-- placed by LocalMeetVenue)
	{ id = 120696869428785 }, -- StateArena_01: the State arena's bowl and dome slices, floor, centre cube, rack gantries,
	-- judges' tables, camera tripods, banners, flag, name signs, gantry banners and its entrance building (all placed by
	-- StateArenaVenue)
	{ id = 131904337029901 }, -- StateCrowd_01: the crowd in the State arena's stands (StateCrowdLowerA / LowerB / Upper, one a
	-- slice, placed by StateArenaVenue; art/scripts/build_state_crowd_01.py, CHECK PASSED)
	{ id = 73272782464755 }, -- Crowd_01: the fake spectators in the Local meet's stands (placed by LocalMeetVenue)
	{ id = 106669210036999 }, -- WeighBooth_01: the State arena's weigh-in booth by the sign-up desk (placed by StateArenaVenue)
	{ id = 76335862835551 }, -- MeetHall_03: the Local meet's bigger entrance building (item MeetHallBig, placed by
	-- LocalMeetVenue.buildEntrance; art/scripts/build_meet_hall_02.py), user 2026-11-18. The old MeetHall stays in
	-- LocalMeet_01, unused.
	{ id = 78592412560833 }, -- NationalsArena_09: the Nationals building on the plaza and its hall (GAME_DESIGN §39, placed by
	-- NationalsArenaVenue; art/scripts/build_nationals_arena_02.py). Supersedes 123515201004163 (v08: no live screens, the
	-- banner 68 wide), 128919812028471 (v07), 87733481257371 (v06), 122896682956726 (v05), 116718498126356 (v04),
	-- 81304095031113 (v03), 72716651059879 (v02).
	{ id = 110593831900615 }, -- AnnouncerMic_01: the Nationals announcer's hand-held microphone (item AnnouncerMic, welded
	-- into the right hand by MeetFigures.giveMicrophone; art/scripts/build_announcer_mic_01.py, CHECK PASSED, 560 triangles).
	{ id = 133935733618984 }, -- KitchenPan_01: the Kitchen's pan zone, shared by all 40 zones: GiantPan, PanClock (Face carries
	-- the countdown) and BigSteak (one steak, scaled per cook) (GAME_DESIGN §40.7; art/scripts/build_kitchen_pan_01.py,
	-- CHECK PASSED, 5,384 triangles).
	{ id = 92909239501532 }, -- KitchenChef_01: the Kitchen chef's hat, apron bib and apron skirt, FITTED to the Fat body
	-- in its root space (KitchenChef welds them on; art/scripts/build_kitchen_chef_01.py, CHECK PASSED, 6,088 triangles;
	-- refitted 2026-11-20, was 72842442823666: the hat over the eyes, the apron off the chest).
	{ id = 85645891800668 }, -- SpotterPrint_01: the meet spotters' CENTRAL shirt print, front and back, shaped onto the
	-- Fat build's tee (MeetFigures welds it on; art/scripts/build_spotter_print_01.py, CHECK PASSED, 1,196 triangles).
	{ id = 105788984871145 }, -- KitchenExtras_01: the chef scene's props: MeatGrinder, MeatBag, Cow, MeatMound
	-- (art/scripts/build_kitchen_extras_01.py, CHECK PASSED, 5,564 triangles).
	{ id = 81094364762706 }, -- KitchenGrinder_02: W Chews' stainless mixer-grinder on red wheels (user's photo, look approved
	-- 2026-11-21). Its pieces are MeatGrinder_*, so it REPLACES KitchenExtras_01's MeatGrinder: it must stay AFTER that
	-- asset in this list (a later asset's item wins). art/scripts/build_kitchen_grinder_02.py, CHECK PASSED, 4,133 triangles.
	{ id = 115083646967578 }, -- KitchenBuilding_01: the Kitchen's entrance house and the pan hall's shell (KitchenBuilding;
	-- art/scripts/build_kitchen_building_01.py, CHECK PASSED, 5,666 triangles).
	{ id = 92806815963499 }, -- WChewsHall_02: W Chews' hall shell (item WChewsHall): the fancy front, the kitchen and the
	-- back room's shell, to floor plan 02 (GAME_DESIGN §40.7, user 2026-11-21; look approved "Yes upload it"). Replaces
	-- KitchenBuilding_01's KitchenHall. Version 02 (user 2026-11-22: "Yes, upload"; was 139239848125079, WChewsHall_01:
	-- the same pieces' names, so only one of the two may be in this list): the EMPLOYEES ONLY doorway is 16 x 13 in
	-- the MIDDLE of the kitchen's back wall and the back room stands behind it. art/scripts/build_wchews_hall_02.py,
	-- CHECK PASSED, 3,892 triangles.
	{ id = 130064569566225 }, -- WChewsKit_01: W Chews' restaurant kit, one mesh per repeated object (items Wc*): counter,
	-- range, fryer, hood, fridge, sink, island, service counter, table, chair, pendant, chandelier, host stand, plant,
	-- staff door, and the chef scene's button panel, chute, display bay and meat tube. Placed from WChewsLayout
	-- (art/scripts/wchews_layout.py). art/scripts/build_wchews_kit_01.py, CHECK PASSED, 20,312 triangles.
	{ id = 72709187235561 }, -- WChewsDoor_01: the EMPLOYEES ONLY double door (item WcDoubleDoor; user 2026-11-22: "a double
	-- door ... push open both of them at the same time", "Yes, upload"): walnut frame with a pitched pediment, two deep
	-- red leaves with glowing round windows. It replaces the kit's single WcStaffDoor (no longer placed).
	-- art/scripts/build_wchews_door_01.py, CHECK PASSED, 6,136 triangles.
	{ id = 112316736547236 }, -- WChewsFront_02: W Chews' building in the front square (item WChewsFront), from the user's photo
	-- References/W Chews/kitchen1.png (user 2026-11-21: "Upload the new building"). Replaces KitchenBuilding_01's
	-- KitchenHouse. Version 02 (was 121517778514497, WChewsFront_01: the same pieces' names, so only one of the two
	-- may be in this list): the terrace remodelled from one dark block into a sandstone terrace with a glass
	-- balustrade, tables, parasols and plants. art/scripts/build_wchews_front_02.py, CHECK PASSED, 2,988 triangles.
	{ id = 128536049849365 }, -- WChewsBack_01: W Chews' back room kit (GAME_DESIGN §40.7): the luck wheel's wedge and stand,
	-- arm wrestling table, shuffle table, cloche, boss desk and chair, booth, milk shelf, stool, rope span, portrait,
	-- THE MOO ROOM neon, rug. art/scripts/build_wchews_back_01.py, CHECK PASSED, 11,604 triangles.
	{ id = 90852818389171 }, -- WChewsCowBoss_01: the mafia boss cow (item CowBoss): pinstripe suit, fedora, horns through the
	-- brim. art/scripts/build_wchews_cow_boss_01.py, CHECK PASSED, 3,088 triangles.
	{ id = 91387152636333 }, -- WChewsMeat_01: the chef scene's meat (user 2026-11-22): MeatPress (the giant press), MincePile
	-- (the mountain of mince, 11,774 triangles: only ever on the cooking player's own screen), MeatChunk (falling raw
	-- meat). art/scripts/build_wchews_meat_01.py, CHECK PASSED, 13,484 triangles.
	{ id = 93427071048621 }, -- WChewsBay_02: the meat display bay WITHOUT its sign (item WcBay; user 2026-11-23: the YOUR MEAT
	-- words and their bar removed, "Yes, upload both"). Its pieces are WcBay_*, so it REPLACES WChewsKit_01's WcBay: it must
	-- stay AFTER that asset in this list (a later asset's item wins). art/scripts/build_wchews_bay_02.py, CHECK PASSED,
	-- 216 triangles.
	{ id = 121160158126451 }, -- MeetMeal_01: the meet meal (item MeetMeal; GAME_DESIGN §40.7, user 2026-11-23): a plate of
	-- grilled chicken, rice and broccoli, scaled per cook like BigSteak, on your pan and in the chef's picker.
	-- art/scripts/build_meet_meal_01.py, CHECK PASSED, 4,962 triangles.
	{ id = 76529672344710 }, -- WChewsMealProps_02: the meet meal scene's props (GAME_DESIGN §40.7, user 2026-11-23): WcBayStairs
	-- (the steps up to the meat bay, placed from WChewsLayout), LiveChicken (user: "instead of the raw chicken ... a live
	-- chicken"), BroccoliBag, RiceBag (CENTRAL labels), BroccoliBit. Replaces WChewsMealProps_01 (110375084853759, the raw
	-- chicken: never placed; only one of the two may be in this list). art/scripts/build_wchews_meal_props_02.py, CHECK
	-- PASSED, 10,788 triangles. (Its stairs and bags are no longer used: the dispenser below replaced them the same day.)
	{ id = 104922146247811 }, -- WChewsDispenser_01: the meet meal's food dispenser on top of the meat bay (item
	-- WcMealDispenser, placed from WChewsLayout) and the food pile on the pan while a meal cooks (item MealPile; user
	-- 2026-11-23: "Yes, upload them"). art/scripts/build_wchews_dispenser_01.py, CHECK PASSED, 10,666 triangles.
	{ id = 108125800434914 }, -- Campus_02: the campus street furniture (campus redo step 2, user 2026-12-02: "Yes, upload
	-- them"): StreetLamp (CENTRAL banner), ParkBench, LitterBin, Bollard, Planter, FlowerBed, CafeSet, Fingerpost,
	-- FingerArrow, BikeRack. Placed by src/server/World/CampusDressing.luau. art/scripts/build_campus_02.py, CHECK
	-- PASSED, 7,060 triangles.
	{ id = 79603977025682 }, -- Campus_Trees: leaf-card trees (ShadeTree, RoundTree, PineTree), Hedge, Shrub, BedPlants
	-- (same upload). The leaf pieces get see-through SurfaceAppearances from ServerStorage.CampusLooks.
	-- art/scripts/build_campus_trees.py, CHECK PASSED, 13,008 triangles.
	{ id = 93800210321333 }, -- CommCentre_02 r2 (user 2026-12-03 "Yes, re-upload them": open trusses over the atrium; r1
	-- 107758910340979) (campus stage 3, user 2026-12-03 "Yes, upload both"; replaces CommCentre_01
	-- 114765262150284, the glazed hall between two timber wings): the Community Center as ONE big glass hall (item
	-- CommCentre): glass front gable and sides on a dark grid, stone back, the atrium, the upper floor (the Hall of Fame
	-- and galleries) with glass balconies, columns, twin grand stairs. Placed by src/server/World/CommunityCentre.luau.
	-- art/scripts/build_community_centre_02.py, CHECK PASSED, 8,194 triangles.
	{ id = 75858604257090 }, -- CommProps_01: its furniture (same upload): MediaWall, HangCube, TradeBooth, TradeBoard,
	-- Showcase, LoungeSofa, CoffeeTable, BarStool, JuiceBar, MenuBoard, HelpDesk, InfoTotem, PhotoWall, Banner,
	-- RingBench, SignTrading, SignLounge (CommunityCentreLayout). art/scripts/build_community_centre_props_01.py, CHECK
	-- PASSED, 21,494 triangles.
	{ id = 105019824242875 }, -- CommProps_02 r2 (same re-upload: the Hall of Fame's placeholders modelled, no screens; r1
	-- 119140554240325): PlateSculpture (bronze plate tower, instead of the indoor
	-- trees), HallOfFame (photo wall: Portrait1..12, Plaque1..12), StatuePlinth, BoardWide, BoardTall, SignHallOfFame.
	-- art/scripts/build_community_centre_props_02.py, CHECK PASSED, 11,112 triangles.
	{ id = 83158831975516 }, -- CampusWalk_01 r2 (user 2026-12-03 "Make the leaderboard longer" -> Taller, all 9, "Yes,
	-- re-upload it": ClassBoard 14.0 tall; r1 104111438086460) (campus stage 4a, user "Yes, upload it"): the Champions Walk's
	-- ChampPodium (top-3 podium), ClassBoard (leaderboard), FloatBarbell (the golden barbell floating over each board),
	-- SinglePodium (MOST ROBUX SPENT). art/scripts/build_champions_walk_01.py, CHECK PASSED, 2,374 triangles.
	{ id = 79186020606673 }, -- RobuxSymbol_01 (2026-12-08, user "Yes upload"): RobuxSymbol, the big golden Robux symbol
	-- that floats over the MOST ROBUX SPENT board in the barbell's place (Ring, Core, Web).
	-- art/scripts/build_robux_symbol_01.py, CHECK PASSED, 856 triangles.
	{ id = 122226097405315 }, -- GymExterior_03 (2026-12-20: _02 124845641144589 with same-look pieces joined, performance
	-- pass, user "Yes, upload all"). GymExterior_02 (2026-12-03, user "Yes, upload it"; replaces _01 136984289824553): the same
	-- outside plus real windows (panels open + clear GymSkin_Window over the café and the coach's office). _01 was:
	-- Elite Prep Gym's new outside (campus plan v4 stage 2, user 2026-12-03:
	-- "Yes, upload it"): GymSkin (walls, glazed gables), GymEntry (portal, canopy, stone fins with ELITE / PREP), GymRoof
	-- (standing seam, skylight glass, ridge lantern, fascia). Placed by src/server/World/GymExterior.luau.
	-- art/scripts/build_gym_exterior_01.py (writes _02), CHECK PASSED, 8,042 triangles (_01: 7,922).
	{ id = 131345446827770 }, -- HerculesHold_01 (2026-12-07, user "Yes, upload them"; GAME_DESIGN 45): the strongman beach's
	-- Hercules Hold: HerculesPillar (hinged stone column), HerculesBase (34 x 10 stage, mat, sandbags), HerculesHandle,
	-- HerculesChain (stretched by the game), HerculesChainPile, HerculesChalk, HerculesSpot. Placed by HerculesHold.luau.
	-- art/scripts/build_hercules_hold_01.py, CHECK PASSED, 7,608 triangles.
	{ id = 109833209867192 }, -- StrongmanBeach_01 (2026-12-07, user "Yes, upload them"; GAME_DESIGN 45): 40 strongman
	-- beach items (implements, competition props, beach filler; see the colourways). Placed by StrongmanBeach.luau.
	-- art/scripts/build_strongman_beach_01.py, CHECK PASSED, 36,396 triangles.
	{ id = 128366073781716 }, -- LocalRoom_01 (2026-12-12, user "its fine just upload"; GAME_DESIGN 46): the Local & Regional
	-- meet room's sports-centre detail (item LocalRoom: padding, white steel, windows, doors, slats, letters, strip lights,
	-- ducts, hoops, logo pads). Placed and painted by LocalRoomVenue. art/scripts/build_local_room_01.py, CHECK PASSED,
	-- 14,570 triangles.
	{ id = 72392916412534 }, -- LocalMeetHouse_01 (2026-12-12, same OK): the Local meet building's outside after the
	-- user's sports-centre photo (item LocalMeetHouse: cladded entrance bay, letters, windows, glass doors, canopy,
	-- columns, trims, landing). Placed by LocalMeetVenue.buildEntrance. art/scripts/build_local_meet_house_01.py,
	-- CHECK PASSED, 6,890 triangles.
	{ id = 118913291951493 }, -- MeetHallDetail_01 (2026-12-12, user "remake the actual meet room thing according to our room",
	-- "its fine just upload"): the Local meet halls' sports-centre detail (item MeetHallDetail: windows, ducts, strip lights,
	-- logo pads, CENTRAL letters), one copy per hall. Placed by LocalMeetVenue.build. art/scripts/build_meet_hall_detail_01.py,
	-- CHECK PASSED, 8,146 triangles.
} :: { PropAsset }

-- The colours a prop piece can take (material SmoothPlastic unless named here).
export type PropPaint = { color: Color3, material: Enum.Material?, reflectance: number?, transparency: number? }
StarterGymConfig.PropPaints = {
	Black = { color = Color3.fromRGB(22, 22, 24) },
	Charcoal = { color = Color3.fromRGB(46, 48, 54) },
	Red = { color = Color3.fromRGB(200, 30, 38) },
	White = { color = Color3.fromRGB(236, 236, 232) },
	LightGrey = { color = Color3.fromRGB(176, 180, 186) },
	Blue = { color = Color3.fromRGB(30, 92, 205) },
	Navy = { color = Color3.fromRGB(30, 48, 98) },
	Yellow = { color = Color3.fromRGB(242, 190, 30) },
	Mustard = { color = Color3.fromRGB(214, 160, 38) },
	Green = { color = Color3.fromRGB(95, 222, 60) },
	Forest = { color = Color3.fromRGB(34, 98, 62) },
	Sage = { color = Color3.fromRGB(140, 164, 134) },
	Mint = { color = Color3.fromRGB(172, 218, 196) },
	Teal = { color = Color3.fromRGB(0, 138, 140) },
	Purple = { color = Color3.fromRGB(128, 52, 190) },
	Lavender = { color = Color3.fromRGB(184, 170, 222) },
	Orange = { color = Color3.fromRGB(245, 130, 30) },
	Terracotta = { color = Color3.fromRGB(196, 98, 62) },
	Pink = { color = Color3.fromRGB(240, 125, 172) },
	Cream = { color = Color3.fromRGB(236, 224, 196) },
	Kraft = { color = Color3.fromRGB(184, 142, 98) },
	Oak = { color = Color3.fromRGB(198, 152, 102), material = Enum.Material.Wood },
	Coffee = { color = Color3.fromRGB(62, 34, 20) },
	Chocolate = { color = Color3.fromRGB(94, 52, 32) },
	Dough = { color = Color3.fromRGB(214, 160, 92) },
	Silver = { color = Color3.fromRGB(190, 192, 198), material = Enum.Material.Metal },
	Brass = { color = Color3.fromRGB(200, 160, 82), material = Enum.Material.Metal },
	Glass = { color = Color3.fromRGB(205, 225, 235), transparency = 0.7, reflectance = 0.1 },
	WaterBlue = { color = Color3.fromRGB(150, 200, 235), transparency = 0.35 },
	Mirror = { color = Color3.fromRGB(122, 134, 148), reflectance = 0.6 }, -- darker, so it reads as glass, not a white plate
	WarmGlow = { color = Color3.fromRGB(255, 205, 150), material = Enum.Material.Neon },
	-- Showers, Recovery and Massage (2026-10-26).
	Coral = { color = Color3.fromRGB(238, 112, 92) },
	Lime = { color = Color3.fromRGB(170, 214, 60) },
	Sky = { color = Color3.fromRGB(120, 178, 224) },
	Slate = { color = Color3.fromRGB(78, 82, 88), material = Enum.Material.Slate },
	Amber = { color = Color3.fromRGB(190, 110, 40), transparency = 0.25, reflectance = 0.1 }, -- brown glass
	BlueGlass = { color = Color3.fromRGB(40, 90, 170), transparency = 0.25, reflectance = 0.1 },
	Ice = { color = Color3.fromRGB(225, 240, 250), transparency = 0.35, reflectance = 0.1 },
	-- RoomProps_04 (themed room fronts, batch 1)
	Granite = { color = Color3.fromRGB(150, 150, 146), material = Enum.Material.Granite },
	-- RoomProps_06 (themed room fronts, batch 2a)
	Bronze = { color = Color3.fromRGB(176, 110, 60), material = Enum.Material.Metal },
	-- RoomProps_07 (themed room fronts, batch 2b): the ON AIR lamp's light.
	RedGlow = { color = Color3.fromRGB(230, 40, 40), material = Enum.Material.Neon },
	-- Lights_01 (the light fittings' glowing parts; the same as Looks.GlowWhite) and the Cardio TV's power light.
	GlowWhite = { color = Color3.fromRGB(255, 250, 240), material = Enum.Material.Neon },
	GlowGreen = { color = Color3.fromRGB(60, 220, 110), material = Enum.Material.Neon },
	-- The State arena (StateArena_01, GAME_DESIGN §36: the user's photos of a domed college arena).
	Concrete = { color = Color3.fromRGB(120, 122, 128), material = Enum.Material.Concrete },
	ArenaSeat = { color = Color3.fromRGB(36, 52, 104) },
	DomeNavy = { color = Color3.fromRGB(34, 40, 92) },
	Brick = { color = Color3.fromRGB(150, 64, 52), material = Enum.Material.Brick },
	RoofBeige = { color = Color3.fromRGB(214, 180, 168) },
	MatGrey = { color = Color3.fromRGB(128, 130, 136), material = Enum.Material.Fabric },
	SuiteDark = { color = Color3.fromRGB(20, 22, 30) },
	TintedGlass = { color = Color3.fromRGB(60, 80, 110), transparency = 0.3, reflectance = 0.1 },
	-- Crowd_01 (the fake spectators).
	SkinLight = { color = Color3.fromRGB(232, 190, 160) },
	SkinTan = { color = Color3.fromRGB(190, 136, 96) },
	SkinDark = { color = Color3.fromRGB(112, 72, 50) },
	HairBrown = { color = Color3.fromRGB(110, 74, 40) },
	-- The Nationals arena (NationalsArena_02, GAME_DESIGN §39: the user's photos of a civic-center hall, a dark room).
	NatRoofTeal = { color = Color3.fromRGB(64, 150, 140), material = Enum.Material.Metal },
	NatGlass = { color = Color3.fromRGB(70, 100, 125), transparency = 0.35, reflectance = 0.15 },
	NatStepGrey = { color = Color3.fromRGB(100, 102, 108), material = Enum.Material.Concrete },
	NatSeatBlue = { color = Color3.fromRGB(34, 64, 140) },
	NatRailBlue = { color = Color3.fromRGB(40, 96, 190), material = Enum.Material.Metal },
	NatTrussBlue = { color = Color3.fromRGB(36, 84, 168), material = Enum.Material.Metal },
	NatHallCream = { color = Color3.fromRGB(206, 200, 188) },
	NatRoofInside = { color = Color3.fromRGB(52, 54, 62) },
	NatDrapeWhite = { color = Color3.fromRGB(214, 214, 218) },
	-- (2026-11-18, user: "make curtains a black, design": black stage curtains; a lifted black, not pure black, so the walk-
	--  out's lights still show the folds. Was a deep red 104, 20, 34 for a moment, and 40, 16, 22 before.)
	NatDrapeDark = { color = Color3.fromRGB(26, 26, 30) },
	-- The stage's light leaking past the lifter's curtain (NatCurtainGlow).
	NatStageLeak = { color = Color3.fromRGB(255, 226, 180), material = Enum.Material.Neon, transparency = 0.25 },
	NatBackdrop = { color = Color3.fromRGB(74, 36, 120) },
	-- The Kitchen (KitchenPan_01).
	KitIron = { color = Color3.fromRGB(26, 26, 30), material = Enum.Material.Metal },
	KitBurner = { color = Color3.fromRGB(255, 120, 30), material = Enum.Material.Neon },
	KitSteak = { color = Color3.fromRGB(120, 44, 26) },
	KitSteakFat = { color = Color3.fromRGB(248, 232, 206) },
	KitSteakSear = { color = Color3.fromRGB(58, 22, 12) },
	KitSteakBone = { color = Color3.fromRGB(242, 232, 210) },
	-- The meet meal (MeetMeal_01, user 2026-11-23): a pale blue-grey plate with a navy rim, grilled chicken, rice, broccoli.
	-- (a white plate hid the white rice in the game's flat light: Studio 2026-11-23)
	MealPlate = { color = Color3.fromRGB(190, 204, 222) },
	MealRimNavy = { color = Color3.fromRGB(22, 40, 104) },
	MealLabelYellow = { color = Color3.fromRGB(250, 200, 30) },
	MealChicken = { color = Color3.fromRGB(214, 140, 66) },
	MealGrill = { color = Color3.fromRGB(78, 38, 16) },
	MealRice = { color = Color3.fromRGB(252, 250, 240) },
	MealBroccoli = { color = Color3.fromRGB(40, 132, 46) },
	MealStem = { color = Color3.fromRGB(150, 196, 92) },
	-- The meet meal scene's props (WChewsMealProps_02).
	MealSafetyYellow = { color = Color3.fromRGB(250, 200, 20) },
	MealHenWhite = { color = Color3.fromRGB(248, 246, 238) },
	MealHenCream = { color = Color3.fromRGB(232, 222, 196) },
	MealHenRed = { color = Color3.fromRGB(220, 34, 34) },
	MealHenBeak = { color = Color3.fromRGB(250, 186, 30) },
	MealHenEye = { color = Color3.fromRGB(12, 12, 14) },
	MealHenLegs = { color = Color3.fromRGB(246, 142, 32) },
	MealBagGreen = { color = Color3.fromRGB(176, 214, 176), transparency = 0.15 },
	MealBagWhite = { color = Color3.fromRGB(248, 248, 246) },
	MealBagBlue = { color = Color3.fromRGB(28, 116, 216) },
	MealBagNavy = { color = Color3.fromRGB(14, 38, 108) },
	MealBagGreenInk = { color = Color3.fromRGB(22, 94, 34) },
	MealRiceBag = { color = Color3.fromRGB(226, 216, 186) },
	KitGrinderRed = { color = Color3.fromRGB(200, 34, 34), reflectance = 0.05 },
	KitBurlap = { color = Color3.fromRGB(184, 144, 92), material = Enum.Material.Fabric },
	KitRope = { color = Color3.fromRGB(128, 92, 52), material = Enum.Material.Fabric },
	KitCowPink = { color = Color3.fromRGB(244, 160, 168) },
	KitCream = { color = Color3.fromRGB(242, 230, 196) },
	KitGroundMeat = { color = Color3.fromRGB(198, 80, 78) },
	-- The chef scene's mince and raw meat (WChewsMeat_01; the colours of its Blender materials).
	KitMinceCore = { color = Color3.fromRGB(100, 16, 24) },
	KitMinceRed = { color = Color3.fromRGB(190, 38, 48) },
	KitMincePink = { color = Color3.fromRGB(218, 92, 104) },
	KitMeatFat = { color = Color3.fromRGB(238, 214, 208) },
	KitChunkMeat = { color = Color3.fromRGB(172, 30, 40) },
	KitHouseCream = { color = Color3.fromRGB(238, 222, 188), material = Enum.Material.Plaster },
	KitRoofRed = { color = Color3.fromRGB(160, 36, 30), material = Enum.Material.Slate },
	KitWindow = { color = Color3.fromRGB(120, 160, 200), transparency = 0.3, reflectance = 0.2 },
	KitBrick = { color = Color3.fromRGB(140, 58, 42), material = Enum.Material.Brick },
	KitTile = { color = Color3.fromRGB(242, 242, 238), material = Enum.Material.CeramicTiles },
	KitHallRoof = { color = Color3.fromRGB(52, 54, 62), material = Enum.Material.CorrodedMetal },
	KitFloorRed = { color = Color3.fromRGB(176, 40, 34), material = Enum.Material.CeramicTiles },
	KitFloorWhite = { color = Color3.fromRGB(236, 234, 226), material = Enum.Material.CeramicTiles },
	KitExitGreen = { color = Color3.fromRGB(40, 210, 90), material = Enum.Material.Neon },
	-- W Chews' stainless steel (KitchenGrinder_02 and the restaurant kit, user 2026-11-21: "big, clean, stainless").
	KitStainless = { color = Color3.fromRGB(206, 210, 216), material = Enum.Material.Metal, reflectance = 0.12 },
	KitStainlessDark = { color = Color3.fromRGB(128, 132, 140), material = Enum.Material.Metal, reflectance = 0.06 },
	KitWheelRed = { color = Color3.fromRGB(214, 44, 36) },
	-- W Chews' hall and kit (WChewsHall_01, WChewsKit_01; user 2026-11-21: a "beautiful", fancy restaurant).
	-- (a warm neutral grey: 146, 154, 166 read as strong blue under the hall's light, Studio 2026-11-21)
	WcFloorTile = { color = Color3.fromRGB(162, 158, 152), material = Enum.Material.CeramicTiles },
	WcWallPale = { color = Color3.fromRGB(214, 219, 224) },
	WcCeiling = { color = Color3.fromRGB(234, 236, 238) },
	WcBeam = { color = Color3.fromRGB(58, 62, 70), material = Enum.Material.Metal },
	WcWalnut = { color = Color3.fromRGB(84, 48, 28), material = Enum.Material.Wood },
	WcWoodFloor = { color = Color3.fromRGB(132, 84, 48), material = Enum.Material.WoodPlanks },
	WcMaple = { color = Color3.fromRGB(214, 172, 120), material = Enum.Material.Wood },
	WcDeepGreen = { color = Color3.fromRGB(28, 84, 66) },
	WcDoorGreen = { color = Color3.fromRGB(20, 70, 52) },
	WcDoorRed = { color = Color3.fromRGB(156, 30, 40) }, -- (the EMPLOYEES ONLY double door's leaves)
	WcBurgundy = { color = Color3.fromRGB(120, 28, 44), material = Enum.Material.Fabric },
	WcCushionTeal = { color = Color3.fromRGB(0, 138, 140), material = Enum.Material.Fabric },
	WcCushionMustard = { color = Color3.fromRGB(214, 160, 38), material = Enum.Material.Fabric },
	WcCloth = { color = Color3.fromRGB(244, 242, 236), material = Enum.Material.Fabric },
	WcStone = { color = Color3.fromRGB(232, 226, 214), material = Enum.Material.Marble },
	WcDarkCeiling = { color = Color3.fromRGB(36, 30, 30) },
	WcCopper = { color = Color3.fromRGB(196, 112, 70), material = Enum.Material.Metal, reflectance = 0.1 },
	WcMeat = { color = Color3.fromRGB(190, 56, 56) },
	WcOil = { color = Color3.fromRGB(214, 160, 40), reflectance = 0.2 },
	WcLeaf = { color = Color3.fromRGB(52, 140, 60) },
	WcGlowYellow = { color = Color3.fromRGB(255, 214, 70), material = Enum.Material.Neon },
	-- W Chews' building in the square (WChewsFront_01): pale stone panels, dark plinth and roofs, orange-red light strips.
	-- (lighter and warmer than the model's own colour: the front faces away from the sun and read as cold grey; Studio)
	WcStucco = { color = Color3.fromRGB(244, 230, 204), material = Enum.Material.Concrete },
	WcDarkStone = { color = Color3.fromRGB(44, 44, 50), material = Enum.Material.Slate },
	WcStepStone = { color = Color3.fromRGB(150, 150, 156), material = Enum.Material.Concrete },
	WcRoofSlate = { color = Color3.fromRGB(48, 56, 62), material = Enum.Material.Metal },
	WcStripGlow = { color = Color3.fromRGB(255, 110, 60), material = Enum.Material.Neon },
	WcSandstone = { color = Color3.fromRGB(214, 176, 132), material = Enum.Material.Sandstone }, -- (the terrace's body)
	-- W Chews' back room (WChewsBack_01) and the mafia boss cow (WChewsCowBoss_01).
	WcFelt = { color = Color3.fromRGB(22, 104, 62), material = Enum.Material.Fabric },
	WcLeatherGreen = { color = Color3.fromRGB(26, 84, 60), material = Enum.Material.Leather },
	WcLeatherBurgundy = { color = Color3.fromRGB(128, 30, 46), material = Enum.Material.Leather },
	WcStrawberry = { color = Color3.fromRGB(246, 160, 184) },
	WcChocolate = { color = Color3.fromRGB(104, 62, 40) },
	WcGlowPink = { color = Color3.fromRGB(255, 110, 170), material = Enum.Material.Neon },
	WcWedge = { color = Color3.fromRGB(236, 228, 208) },
	CowSuit = { color = Color3.fromRGB(34, 36, 52), material = Enum.Material.Fabric },
	CowStripe = { color = Color3.fromRGB(190, 194, 206) },
	CowHat = { color = Color3.fromRGB(30, 30, 36), material = Enum.Material.Fabric },
	CowHide = { color = Color3.fromRGB(240, 238, 230) },
	-- The campus (step 2, 2026-12-02): street iron, tree bark and leaves (the leaves' colour comes from their
	-- SurfaceAppearance; this only shows if that is missing), soil and planter concrete.
	LampIron = { color = Color3.fromRGB(38, 52, 46), material = Enum.Material.Metal },
	-- (light: the Campus_Bark texture is multiplied by this colour, and a dark brown made the trunks near black)
	Bark = { color = Color3.fromRGB(205, 195, 185), material = Enum.Material.Wood },
	LeafGreen = { color = Color3.fromRGB(78, 112, 52) },
	LeafCore = { color = Color3.fromRGB(38, 66, 32) },
	Soil = { color = Color3.fromRGB(62, 44, 32), material = Enum.Material.Ground },
	PlanterConcrete = { color = Color3.fromRGB(196, 190, 178), material = Enum.Material.Concrete },
	-- The Community Center (campus step 3, 2026-12-02; CommunityCentre): white render, stone, warm timber cladding, dark
	-- metal roofs and window frames, a pale polished floor, light wood ceilings and darker trusses, cyan screen glows.
	CcRender = { color = Color3.fromRGB(238, 234, 226) },
	CcStone = { color = Color3.fromRGB(196, 188, 172), material = Enum.Material.Concrete },
	-- The Hercules Hold (HerculesHold_01): pale marble columns; the rare NPC's rig in dark veined stone.
	HhMarble = { color = Color3.fromRGB(226, 218, 200), material = Enum.Material.Marble },
	HhMarbleDark = { color = Color3.fromRGB(70, 66, 74), material = Enum.Material.Marble },
	HhChalk = { color = Color3.fromRGB(246, 246, 242), material = Enum.Material.Sand },
	CcTimber = { color = Color3.fromRGB(178, 120, 74), material = Enum.Material.Wood },
	CcRoof = { color = Color3.fromRGB(56, 60, 68), material = Enum.Material.Metal },
	CcFrame = { color = Color3.fromRGB(38, 42, 48), material = Enum.Material.Metal },
	CcFloor = { color = Color3.fromRGB(222, 218, 208), reflectance = 0.04 },
	CcCeiling = { color = Color3.fromRGB(206, 164, 116), material = Enum.Material.Wood },
	CcBeams = { color = Color3.fromRGB(124, 82, 50), material = Enum.Material.Wood },
	CcCyanGlow = { color = Color3.fromRGB(120, 230, 255), material = Enum.Material.Neon },
	CcSofaBlue = { color = Color3.fromRGB(70, 96, 120) },
	-- The Community Center's stage 3 (2026-12-03): the Hall of Fame's oak floor, granite, bronze, brass, portrait panels.
	CcOakFloor = { color = Color3.fromRGB(168, 118, 74), material = Enum.Material.WoodPlanks },
	CcGranite = { color = Color3.fromRGB(58, 56, 62), material = Enum.Material.Slate },
	CcBronze = { color = Color3.fromRGB(150, 100, 54), material = Enum.Material.Metal, reflectance = 0.1 },
	CcBrass = { color = Color3.fromRGB(214, 172, 86), material = Enum.Material.Metal, reflectance = 0.15 },
	-- The Champions Walk's floating barbells, all gold (user 2026-12-03: "make it a golden barbell"): a bright gold bar
	-- and collars, the plates a deeper gold so each one still reads.
	CwGold = { color = Color3.fromRGB(255, 204, 72), material = Enum.Material.Metal, reflectance = 0.25 },
	CwGoldDeep = { color = Color3.fromRGB(226, 160, 34), material = Enum.Material.Metal, reflectance = 0.2 },
	CcPortrait = { color = Color3.fromRGB(44, 32, 26) },
	CcSilhouette = { color = Color3.fromRGB(110, 82, 58) },
	CcEngrave = { color = Color3.fromRGB(74, 42, 18) },
	-- The gym's new outside (2026-12-03, GymExterior): white panels, dark tinted glass (opaque, a little reflective),
	-- dark aluminium, a cool LED white, granite, smooth stone, dark seamed roof, warm timber.
	GePanel = { color = Color3.fromRGB(236, 236, 232) },
	GePlinth = { color = Color3.fromRGB(52, 54, 58), material = Enum.Material.Slate },
	-- The glass ribbons (user 2026-12-03: "make them glass panels", "Make it see through like glass", "Windows where it
	-- fits"): FROSTED where a room's feature wall or a private room is behind (over the model's white panel), CLEAR in
	-- the real windows (GymExterior.windows; the model's GymSkin_Window pieces).
	GeGlass = { color = Color3.fromRGB(62, 88, 110), material = Enum.Material.Glass, transparency = 0.4, reflectance = 0.15 },
	GeWindowGlass = { color = Color3.fromRGB(150, 182, 200), material = Enum.Material.Glass, transparency = 0.75, reflectance = 0.1 },
	-- The curtain above the lobby renders greyer than the bands with the same paint, so it gets a bluer tint to match.
	GeCurtainGlass = { color = Color3.fromRGB(46, 86, 128), material = Enum.Material.Glass, transparency = 0.4, reflectance = 0.15 },
	GeFin = { color = Color3.fromRGB(44, 48, 56), material = Enum.Material.Metal },
	GeLed = { color = Color3.fromRGB(215, 238, 255), material = Enum.Material.Neon },
	GeStone = { color = Color3.fromRGB(232, 228, 220), material = Enum.Material.Concrete },
	GeRoof = { color = Color3.fromRGB(50, 54, 62), material = Enum.Material.Metal },
	GeTimber = { color = Color3.fromRGB(176, 124, 82), material = Enum.Material.Wood },
} :: { [string]: PropPaint }

-- Pieces made of cloth (Fabric) whatever their colour, as "<Item>_<Piece>".
StarterGymConfig.PropFabricPieces = {
	-- The Kitchen chef's cloth hat and apron.
	ChefHat_Band = true, ChefHat_Puff = true, ChefBib_Cloth = true, ChefBib_Strap = true, ChefSkirt_Cloth = true,
	ChefSkirt_Ties = true,
	Sandbag_Body = true,
	CafeSet_Canopy = true, StreetLamp_Banner = true,
	LoungeSofa_Frame = true, LoungeSofa_Cushions = true, Banner_Cloth = true,
	Sofa_Frame = true,
	Sofa_Cushion = true,
	Curtain_Cloth = true,
	GymBag_Body = true,
	StaffTee_Body = true,
	ArenaBanner_Cloth = true,
	ArenaFlag_Cloth = true,
	TeeStack_TeeA = true,
	TeeStack_TeeB = true,
	TeeStack_TeeC = true,
	Towel_Body = true,
	Towel_Stripe = true,
	HangingTowel_Body = true,
	HangingTowel_Stripe = true,
	TowelBin_Body = true,
	TowelBin_Fill = true,
	Lounger_Pad = true,
	Lounger_Pillow = true,
	MassageTable_Towel = true,
	Pouf_Body = true,
	Pouf_Piping = true,
	FoldingScreen_Panel = true,
	NatDrape_Cloth = true,
	NatStageSet_Drapes = true,
	NatCurtainPanel_Cloth = true,
	-- (the curtain runs closing the curtain line)
	NatCurtainGap_Cloth = true,
	NatCurtainEndL_Cloth = true,
	NatCurtainEndR_Cloth = true,
	NatBanner_Cloth = true,
	NatFloor_Rubber = true,
}

--[[
	Each item's colourways: piece -> paint name (PropPaints). A piece left out
	keeps the asset's plain look. Variety, not just red and black (user,
	2026-10-25); every product, bag and tee label says CENTRAL.
]]
-- One colourway of a RoomProps_08 machine (art/scripts/build_room_props_08.py `machine`): frame, shroud
-- panels (and the top plate and cam), pads (and the stack's cap), CENTRAL, the selector pin, the plates.
local function machine(frame: string, shroud: string, pad: string, logo: string, pin: string, plate: string?): { [string]: string }
	return {
		Frame = frame, Shroud = shroud, Top = shroud, Pad = pad, Cap = pad, Logo = logo, Pin = pin, Plate = plate or "Black",
		Rod = "Silver", Cable = "Black", Pulley = "Silver", Bar = "Silver", Grip = "Black", Text = "White",
	}
end

-- One colourway of a RoomProps_09 cardio machine (art/scripts/build_room_props_09.py `cardio`): frame, shroud
-- (motor hood, flywheel cover, head), pads (saddle, seat), CENTRAL, the screen's display; and the moving pieces.
local function cardio(frame: string, shroud: string, pad: string, logo: string, display: string): { [string]: string }
	return {
		Frame = frame, Shroud = shroud, Pad = pad, Logo = logo, Display = display, Screen = "Black", Belt = "Charcoal",
		Grip = "Black", Metal = "Silver", Text = "White", Crank = "Silver", Handle = "Black", Chain = "Silver",
		HandleLeft = "Black", HandleRight = "Black", CordLeft = "Charcoal", CordRight = "Charcoal",
	}
end

local function crowdColours(shirts: { string }, pants: { string }, hair: { string }): { [string]: string }
	return { Skin1 = "SkinLight", Skin2 = "SkinTan", Skin3 = "SkinDark", Shirt1 = shirts[1], Shirt2 = shirts[2],
		Shirt3 = shirts[3], Shirt4 = shirts[4], Shirt5 = shirts[5], Pants1 = pants[1], Pants2 = pants[2], Hair1 = hair[1],
		Hair2 = hair[2], Eyes = "Black" }
end
local CROWD_COLOURWAYS = {
	crowdColours({ "Red", "Blue", "Yellow", "White", "Teal" }, { "Navy", "Charcoal" }, { "Black", "HairBrown" }),
	crowdColours({ "Orange", "Purple", "Green", "Charcoal", "Sky" }, { "Black", "LightGrey" }, { "HairBrown", "Black" }),
	crowdColours({ "Pink", "Navy", "Lime", "White", "Coral" }, { "Charcoal", "Slate" }, { "Black", "Coffee" }),
	crowdColours({ "Red", "Forest", "Mustard", "LightGrey", "Lavender" }, { "Navy", "Black" }, { "Coffee", "HairBrown" }),
}

StarterGymConfig.PropColourways = {
	-- The supplement bar (product: body, lid, label, text; the shaker has no label).
	SBarWhey = {
		{ Body = "Black", Lid = "Red", Label = "Red", Text = "White" },
		{ Body = "White", Lid = "Black", Label = "Black", Text = "White" },
	},
	SBarIsolate = { { Body = "White", Lid = "Blue", Label = "Blue", Text = "White" } },
	SBarGainer = { { Body = "Black", Lid = "Black", Label = "Yellow", Text = "Black" } },
	SBarPreWorkout = {
		{ Body = "Black", Lid = "Green", Label = "Green", Text = "Black" },
		{ Body = "Black", Lid = "Purple", Label = "Purple", Text = "White" },
	},
	SBarCreatine = { { Body = "White", Lid = "Silver", Label = "Silver", Text = "Black" } },
	SBarBCAA = { { Body = "White", Lid = "Orange", Label = "Orange", Text = "White" } },
	SBarShaker = {
		{ Body = "Red", Lid = "Black", Text = "White" },
		{ Body = "Blue", Lid = "Black", Text = "White" },
		{ Body = "White", Lid = "Black", Text = "Black" },
		{ Body = "Black", Lid = "White", Text = "White" },
		{ Body = "Green", Lid = "Black", Text = "Black" },
		{ Body = "Pink", Lid = "White", Text = "White" },
	},
	SBarStool = { { Seat = "Black", Metal = "Silver" } },
	-- Lockers (as art/scripts/build_room_props_02.py COLOURWAYS).
	Locker = {
		{ Door = "Navy", Frame = "Charcoal", Metal = "Silver", Dark = "Black" },
		{ Door = "Sage", Frame = "Charcoal", Metal = "Silver", Dark = "Black" },
		{ Door = "Oak", Frame = "Charcoal", Metal = "Silver", Dark = "Black" },
		{ Door = "LightGrey", Frame = "Charcoal", Metal = "Silver", Dark = "Black" },
	},
	LockerBench = { { Seat = "Oak", Metal = "Black" } },
	GymBag = {
		{ Body = "Black", Trim = "Red", Text = "White" },
		{ Body = "Navy", Trim = "White", Text = "White" },
		{ Body = "Pink", Trim = "Black", Text = "Black" },
		{ Body = "LightGrey", Trim = "Teal", Text = "Black" },
		{ Body = "Mustard", Trim = "Black", Text = "Black" },
	},
	WaterBottle = {
		{ Body = "Blue", Cap = "Black", Text = "White" },
		{ Body = "Pink", Cap = "White", Text = "White" },
		{ Body = "Teal", Cap = "Black", Text = "White" },
		{ Body = "Orange", Cap = "Black", Text = "Black" },
	},
	RoundMirror = { { Glass = "Mirror", Glow = "WarmGlow" } },
	Sink = { { Bowl = "White", Metal = "Silver" } },
	Curtain = {
		{ Cloth = "Teal", Metal = "Silver" },
		{ Cloth = "Mustard", Metal = "Silver" },
		{ Cloth = "Terracotta", Metal = "Silver" },
	},
	-- Cafe.
	Espresso = {
		{ Body = "Silver", Panel = "Black", Metal = "Silver", Text = "White" },
		{ Body = "Mint", Panel = "Cream", Metal = "Silver", Text = "Black" },
	},
	Grinder = { { Body = "Black", Hopper = "Glass", Beans = "Coffee", Metal = "Silver" } },
	CoffeeCup = {
		{ Body = "White", Lid = "Black", Label = "Kraft", Text = "White" },
		{ Body = "White", Lid = "Black", Label = "Forest", Text = "White" },
		{ Body = "White", Lid = "Black", Label = "Terracotta", Text = "White" },
		{ Body = "White", Lid = "Black", Label = "Black", Text = "White" },
	},
	Mug = {
		{ Body = "White", Coffee = "Coffee" },
		{ Body = "Mint", Coffee = "Coffee" },
		{ Body = "Mustard", Coffee = "Coffee" },
		{ Body = "Terracotta", Coffee = "Coffee" },
		{ Body = "Navy", Coffee = "Coffee" },
	},
	PastryCase = { { Base = "Oak", Glass = "Glass", Metal = "Brass" } },
	Donut = { { Dough = "Dough", Icing = "Pink" }, { Dough = "Dough", Icing = "Chocolate" }, { Dough = "Dough", Icing = "White" } },
	Muffin = { { Case = "Red", Top = "Chocolate" }, { Case = "Teal", Top = "Dough" }, { Case = "Mustard", Top = "Chocolate" } },
	Croissant = { { Dough = "Dough" } },
	CafeChair = {
		{ Shell = "Mustard", Legs = "Oak" },
		{ Shell = "Teal", Legs = "Oak" },
		{ Shell = "Terracotta", Legs = "Black" },
		{ Shell = "White", Legs = "Oak" },
	},
	Booth = { { Frame = "Oak", Cushion = "Forest" }, { Frame = "Black", Cushion = "Mustard" }, { Frame = "Oak", Cushion = "Terracotta" } },
	PendantLamp = {
		{ Shade = "Brass", Bulb = "WarmGlow" },
		{ Shade = "Black", Bulb = "WarmGlow" },
		{ Shade = "Sage", Bulb = "WarmGlow" },
		{ Shade = "Terracotta", Bulb = "WarmGlow" },
	},
	CoffeeBag = {
		{ Body = "Black", Label = "Cream", Text = "Black" },
		{ Body = "Kraft", Label = "Cream", Text = "Black" },
		{ Body = "Forest", Label = "Cream", Text = "Black" },
		{ Body = "Terracotta", Label = "Cream", Text = "Black" },
	},
	-- Staff Room.
	Sofa = {
		{ Frame = "Teal", Cushion = "Teal", Legs = "Oak" },
		{ Frame = "Mustard", Cushion = "Mustard", Legs = "Oak" },
		{ Frame = "LightGrey", Cushion = "LightGrey", Legs = "Oak" },
	},
	Microwave = {
		{ Body = "White", Door = "Black", Panel = "Black", Metal = "Silver" },
		{ Body = "Silver", Door = "Black", Panel = "Black", Metal = "Silver" },
	},
	Kettle = { { Body = "Cream", Trim = "Black" }, { Body = "Sage", Trim = "Silver" }, { Body = "Red", Trim = "Black" } },
	WaterCooler = { { Body = "White", Bottle = "WaterBlue", Tap = "Blue", Dark = "Black" } },
	-- The Cardio wall TV (CardioTV_01, art/scripts/build_cardio_tv_01.py).
	CardioTV = { {
		Bezel = "Black", Screen = "Black", Back = "Charcoal", Mount = "Silver", Logo = "White",
		PowerLight = "GlowGreen", Soundbar = "Black", SoundbarGrille = "Charcoal", SoundbarTrim = "Yellow",
		SoundbarCaps = "Silver", SoundbarLogo = "White", SoundbarBrackets = "Silver",
	} },
	-- The Mock Meet's furniture (MockMeet_01, art/scripts/build_mock_meet_01.py): the check-in desk and the
	-- private room's platform, wait bench, attempt board frame and banners, in the UI's yellow/white/navy.
	MeetDesk = { {
		Body = "Navy", Kick = "Black", Top = "Oak", Tag = "Black", Lettering = "White", Accent = "Yellow",
		Monitor = "Black", MonitorScreen = "Black", Bell = "Brass", Clipboard = "Kraft", Paper = "White",
	} },
	MeetPlatform = { { Base = "Navy", Wood = "Oak", Rubber = "Charcoal", Edge = "Yellow", Logo = "White" } },
	MeetBench = { { Slats = "Oak", Frame = "Yellow", Feet = "Black", Badge = "Navy", Logo = "White" } },
	-- The State arena's weigh-in booth (WeighBooth_01, art/scripts/build_weigh_booth_01.py).
	WeighBooth = { {
		Base = "Charcoal", Frame = "Black", Walls = "Navy", Stripes = "Yellow", Sign = "Black", SignTrim = "Yellow", SignText = "White",
		Curtain = "White", Hem = "Navy", Rail = "Silver", Rings = "Silver", ScaleBase = "Black", ScaleTop = "Silver", ScalePost = "Black",
		ScaleScreen = "GlowGreen", ScaleLogo = "White",
	} },
	MeetBoard = { { Frame = "Black", Screen = "Black", Header = "Yellow", HeaderText = "Black", Trim = "Red" } },
	MeetBanner = { { Cloth = "Navy", Rails = "Silver", Caps = "Yellow", Brackets = "Black" } },
	-- The shared furniture (Furniture_01, art/scripts/build_furniture_01.py). The shelf frames take the room's
	-- own look instead of a colourway.
	OfficeChair = { { Seat = "Charcoal", Frame = "Black" }, { Seat = "Navy", Frame = "Black" } },
	Desk = { { Top = "Oak", Frame = "Silver" } },
	Workstation = { { Body = "Black", Screen = "Black", Keys = "Charcoal" } },
	StorageBox = { { Body = "Kraft" } },
	BookRow = { { Books = "Red" }, { Books = "Blue" }, { Books = "Navy" }, { Books = "Cream" }, { Books = "Forest" },
		{ Books = "Mustard" } },
	-- The light fittings (Lights_01, art/scripts/build_lights_01.py).
	LightBar = { { Housing = "Silver", Diffuser = "GlowWhite" } },
	CeilingPanel = { { Frame = "White", Diffuser = "GlowWhite" } },
	HighBayLamp = { { Shade = "Charcoal", Lens = "GlowWhite" } },
	StageLight = { { Body = "Black", Lens = "GlowWhite" } },
	TrackSpot = { { Head = "Black", Lens = "GlowWhite" } },
	TrackRail = { { Rail = "Black" } },
	-- The lobby (Reception_01, art/scripts/build_reception_01.py).
	ReceptionDesk = { { Plinth = "Black", Glow = "GlowWhite", Body = "White", Work = "LightGrey", Ledge = "Oak",
		Accent = "Yellow" } },
	CardReader = { { Body = "Black", Screen = "GlowGreen" } },
	LightStrip = { { Housing = "Silver", Diffuser = "GlowWhite" } },
	Turnstile = { { Body = "Charcoal", Cap = "Silver", Light = "GlowGreen", Reader = "Black" } },
	TurnstileArm = { { Arm = "Silver", Tips = "Yellow" } },
	RailPost = { { Post = "Silver" } },
	RailRun = { { Rails = "Silver" } },
	MerchWall = { { Back = "Navy", Shelves = "White", Glow = "GlowWhite", ShakerA = "Black", ShakerB = "Yellow",
		ShakerC = "Blue", Lids = "White", ShirtA = "Black", ShirtB = "White", ShirtC = "Red", ShirtD = "Navy",
		Lettering = "Yellow" } },
	FloodLamp = { { Arm = "Silver", Head = "Black", Lens = "GlowWhite" } },
	-- The Cafe, Supplement Bar and Shop (CafeShop_01, art/scripts/build_cafe_shop_01.py). RoomProps paints the
	-- pieces made of the room's own surfaces (counters, boards, table tops) with the room's looks over these.
	CounterUnit = { { Body = "White", Top = "White" } },
	WallShelf = { { Board = "Oak", Brackets = "Black" } },
	Till = { { Body = "Black", Screen = "Navy" } },
	RoundTable = { { Top = "White", Stand = "Black" } },
	HighTable = { { Top = "Black", Stand = "Silver" } },
	WindowBar = { { Top = "White", Legs = "Black" } },
	Blender = { { Body = "Black", Jug = "Glass" } },
	DrinksFridge = { { Body = "Silver", Glass = "Glass", Glow = "GlowWhite", BottleA = "Blue", BottleB = "Red",
		BottleC = "Green", BottleD = "Yellow" } },
	SBarCounter = { { Plinth = "Black", Body = "Kraft", Top = "Black", Rail = "Silver" } },
	Slatwall = { { Panel = "Black", Metal = "Silver" } },
	Podium = { { Base = "Black", Glow = "RedGlow" } },
	TeeStack = {
		{ TeeA = "Black", TeeB = "Red", TeeC = "Black" },
		{ TeeA = "Red", TeeB = "Black", TeeC = "White" },
		{ TeeA = "White", TeeB = "Black", TeeC = "Red" },
	},
	DisplayTable = { { Body = "Black", Edge = "RedGlow" } },
	ShopCounterTop = { { Top = "Black", Edge = "RedGlow" } },
	-- The spa wing (Spa_01, art/scripts/build_spa_01.py). RoomProps paints the wooden and stone pieces with the
	-- rooms' looks over these.
	SaunaBench = { { Base = "Kraft", Slats = "Oak" } },
	Duckboard = { { Slats = "Oak" } },
	SaunaHeater = { { Stove = "Black", Metal = "Silver", Glow = "WarmGlow", Stones = "Slate", Guard = "Oak" } },
	SaunaLamp = { { Frame = "Oak", Glow = "WarmGlow" } },
	SaunaBucket = { { Wood = "Oak", Band = "Silver" } },
	Thermometer = { { Body = "Oak", Face = "White", Needle = "Red" } },
	ShowerScreen = { { Glass = "Glass", Frame = "Black" } },
	WallLadder = { { Wood = "Oak" } },
	PlungeStep = { { Wood = "Oak" } },
	FloorMat = { { Mat = "Teal" } },
	-- The back rooms (BackRooms_01, art/scripts/build_back_rooms_01.py). RoomProps paints the pieces made of a
	-- room's surfaces with its looks over these.
	KitchenUnit = { { Body = "Sage", Top = "Oak", Handles = "Silver" } },
	CorkBoard = { { Frame = "Oak", Cork = "Kraft", NoteA = "Yellow", NoteB = "Mint" } },
	HangRail = { { Rail = "Silver" } },
	CoatHook = { { Hook = "Silver" } },
	FilingCabinet = { { Body = "LightGrey", Handles = "Silver" } },
	WallClock = { { Rim = "Black", Face = "White" } },
	WhiteboardFrame = { { Frame = "Silver" } },
	Laptop = { { Body = "Charcoal", Screen = "Black" } },
	FlatPlate = { { Plate = "Red" } },
	BarStand = { { Holder = "Charcoal", Bars = "Silver" } },
	FlatBench = { { Pad = "Red", Frame = "Black" } },
	ChalkStand = { { Stand = "Charcoal", Bowl = "White" } },
	StrongmanRig = { { Frame = "Charcoal", Bar = "Silver" } },
	-- The themed fronts (Fronts_01, art/scripts/build_fronts_01.py). RoomProps paints each bar's shaft, stick and
	-- foam tile with its look over these.
	Barbell = { { Shaft = "Silver", Steel = "Silver" } },
	BarbellUpright = { { Shaft = "Silver", Steel = "Silver" } },
	WallBarRack = { { Rack = "Black" } },
	GunRack = { { Rack = "Black" } },
	JudgesLights = { { Housing = "Black", Lamps = "GlowWhite" } },
	Stick = { { Body = "White" } },
	Duster = { { Body = "Oak" } },
	FoamTile = { { Foam = "Blue" } },
	Blinds = { { Slats = "White" } },
	-- The structural steel (Steel_01, art/scripts/build_steel_01.py); StarterGymBuilder paints it SteelBeam.
	SteelBeam = { { Steel = "Charcoal" } },
	Handrail = { { Steel = "Charcoal" } },
	-- The Local meet venue (LocalMeet_01, art/scripts/build_local_meet_01.py). LocalMeetVenue relights the referee
	-- lamps (Lamp1..3) white or red after every lift; Charcoal is "off".
	RefLights = { { Housing = "Black", Lamp1 = "Charcoal", Lamp2 = "Charcoal", Lamp3 = "Charcoal", Trim = "Yellow",
		Logo = "White" } },
	Bleachers = { { Body = "Navy", Seats = "Oak", Nosing = "Yellow", Rail = "Silver", Logo = "White" } },
	-- The fake spectators (Crowd_01, art/scripts/build_crowd_01.py): each section of the stands takes the next colourway.
	CrowdA = CROWD_COLOURWAYS,
	CrowdB = CROWD_COLOURWAYS,
	AwardPodium = { { Blocks = "Navy", Gold = "Yellow", Silver = "Silver", Bronze = "Bronze", Numbers = "White",
		Logo = "Yellow" } },
	PlateTree = { { Frame = "Black", Hubs = "Silver", PlatesLarge = "Red", PlatesMid = "Blue", PlatesSmall = "Yellow" } },
	MeetHall = { {
		Walls = "Charcoal", Roof = "Black", RoofTrim = "Yellow", GableLogo = "White", Stripe = "Red", Pinstripe = "White",
		Facade = "Navy", DoorFrame = "Black", Inside = "Black", Doors = "Glass", Handles = "Silver", DoorLight = "GlowWhite",
		Landing = "LightGrey", Lamps = "WarmGlow", Windows = "Glass", SignFrame = "Black", SignScreen = "Black",
		SignTrim = "Yellow", Slashes = "Yellow", CornerLights = "GlowWhite",
	} },
	MeetHallBig = { {
		Walls = "Charcoal", Roof = "Black", RoofTrim = "Yellow", GableLogo = "White", Stripe = "Red", Pinstripe = "White",
		Facade = "Navy", DoorFrame = "Black", Inside = "Black", Doors = "Glass", Handles = "Silver", DoorLight = "GlowWhite",
		Landing = "LightGrey", Lamps = "WarmGlow", Windows = "Glass", CornerLights = "GlowWhite",
	} },
	-- The redesigned venue (LocalMeet_02, art/scripts/build_local_meet_02.py). The game writes on the dark screens.
	Barricade = { { Frame = "Silver", Feet = "Black", Banner = "Navy", Stripe = "Yellow", Logo = "White" } },
	RefChair = { { Frame = "Black", Cushion = "Red", Logo = "White" } },
	MeetChalkStand = { { Frame = "Black", Collar = "Yellow", Bowl = "Silver", Chalk = "White", Logo = "White" } },
	-- The Nationals announcer's hand-held microphone (AnnouncerMic_01, MeetFigures.giveMicrophone).
	AnnouncerMic = { { Handle = "Black", Collar = "Yellow", Head = "Silver", Band = "Charcoal" } },
	-- The Kitchen's pan zone (KitchenPan_01, KitchenPans).
	GiantPan = { {
		Body = "KitIron", Grip = "Red", Label = "White", Stand = "Navy", StandLabel = "White", Grate = "Silver",
		Burner = "KitBurner",
	} },
	PanClock = { { Post = "Silver", Body = "Yellow", Bells = "Navy", Face = "White", Ticks = "Black" } },
	BigSteak = { { Meat = "KitSteak", Fat = "KitSteakFat", Sear = "KitSteakSear", Bone = "KitSteakBone" } },
	MeetMeal = { {
		Plate = "MealPlate", Rim = "MealRimNavy", Label = "MealLabelYellow", Chicken = "MealChicken", Grill = "MealGrill",
		Rice = "MealRice", Broccoli = "MealBroccoli", Stems = "MealStem",
	} },
	-- The meet meal scene (WChewsMealProps_02).
	WcBayStairs = { { Steel = "KitStainlessDark", Rails = "KitStainless", Nosing = "MealSafetyYellow" } },
	LiveChicken = { {
		Body = "MealHenWhite", Wings = "MealHenCream", Comb = "MealHenRed", Beak = "MealHenBeak", Eyes = "MealHenEye",
		Legs = "MealHenLegs",
	} },
	BroccoliBag = { {
		Bag = "MealBagGreen", Print = "MealBroccoli", Stems = "MealStem", Label = "MealBagWhite", Banner = "MealBagBlue",
		Words = "MealBagGreenInk", Brand = "MealBagWhite",
	} },
	RiceBag = { {
		Bag = "MealRiceBag", Band = "MealBagNavy", Grains = "MealBagWhite", Label = "MealBagWhite", Words = "MealBagNavy",
		Brand = "MealBagBlue",
	} },
	BroccoliBit = { { Head = "MealBroccoli", Stem = "MealStem" } },
	-- The meal dispenser on the bay and the food pile on the pan (WChewsDispenser_01, user 2026-11-23).
	WcMealDispenser = { {
		Frame = "KitStainlessDark", Body = "KitStainless", Hens = "MealHenWhite", Combs = "MealHenRed", Beaks = "MealHenBeak",
		Greens = "MealBroccoli", Rice = "MealRice", Glass = "Glass", Trim = "KitStainlessDark", Plates = "Navy",
		Text = "WcGlowYellow", Gates = "Red", Lamp = "WarmGlow",
	} },
	MealPile = { { Rice = "MealRice", Chicken = "MealChicken", Broccoli = "MealBroccoli", Stems = "MealStem" } },
	-- The Kitchen chef's clothes (KitchenChef_01, KitchenChef).
	ChefHat = { { Band = "White", Puff = "White", Label = "Navy" } },
	ChefBib = { { Cloth = "Navy", Strap = "Navy", Label = "Yellow" } },
	ChefSkirt = { { Cloth = "Navy", Pocket = "Yellow", Ties = "Navy" } },
	-- The meet spotters' shirt print (SpotterPrint_01, MeetFigures).
	SpotterPrint = { { Front = "White", Back = "White" } },
	-- The chef scene's props (KitchenExtras_01).
	-- MeatGrinder is KitchenGrinder_02's stainless mixer-grinder (2026-11-21); it replaced KitchenExtras_01's squat red
	-- one, whose pieces (Body, Feet, Crank, Label) are no longer used.
	MeatGrinder = { {
		Hopper = "KitStainless", Rim = "KitStainless", Head = "KitStainless", Spout = "KitStainless", Guard = "KitStainless",
		Motor = "KitStainless", Cabinet = "KitStainless", Frame = "KitStainlessDark", Casters = "KitStainlessDark",
		Wheels = "KitWheelRed", Cord = "Black", Plate = "Navy", PlateText = "Yellow", Caution = "Yellow",
	} },
	MeatBag = { { Sack = "KitBurlap", Tie = "KitRope", Label = "Red" } },
	Cow = { { Body = "White", Spots = "Black", Snout = "KitCowPink", Horns = "KitCream", Eyes = "Black", Hooves = "Black" } },
	MeatMound = { { Meat = "KitGroundMeat" } },
	MeatPress = { { Plate = "KitStainless", Handle = "KitStainless", Text = "KitStainlessDark" } },
	MincePile = { { Core = "KitMinceCore", Red = "KitMinceRed", Pink = "KitMincePink", Fat = "KitMeatFat" } },
	MeatChunk = { { Meat = "KitChunkMeat", Fat = "KitMeatFat" } },
	-- The Kitchen's buildings (KitchenBuilding_01).
	KitchenHouse = { {
		Body = "KitHouseCream", Roof = "KitRoofRed", Trim = "White", Glass = "KitWindow", Door = "Charcoal", Sign = "Navy",
		SignText = "Yellow", Awning = "Red", AwningWhite = "White", Chimney = "KitBrick",
	} },
	KitchenHall = { {
		Walls = "KitTile", Band = "Red", Roof = "KitHallRoof", Trusses = "Silver", FloorRed = "KitFloorRed",
		FloorWhite = "KitFloorWhite", ExitDoor = "Charcoal", ExitSign = "Navy", ExitText = "KitExitGreen", BackSign = "Yellow",
	} },
	-- W Chews' hall shell (WChewsHall_01).
	WChewsHall = { {
		Floor = "WcFloorTile", FloorLines = "Yellow", WallTile = "KitTile", WallAccent = "Teal", WallUpper = "WcWallPale",
		WallRail = "KitStainless", Ceiling = "WcCeiling", Beams = "WcBeam", LightPanels = "GlowWhite",
		FrontFloor = "WcWoodFloor", FrontWalls = "WcDeepGreen", FrontWainscot = "WcWalnut", FrontCeiling = "Cream",
		FrontBeams = "WcWalnut", FrontCove = "WarmGlow", FrontGlass = "Glass", FrontMullions = "Black", FrontBrass = "Brass",
		ExitText = "GlowGreen", FrontRunner = "WcBurgundy", FrontRunnerEdge = "Brass", FrontPanels = "Navy",
		FrontSconces = "WarmGlow", FrontSign = "WarmGlow", BackFloor = "WcBurgundy", BackWalls = "WcWalnut",
		BackTrim = "Brass", BackCeiling = "WcDarkCeiling",
	} },
	-- W Chews' building in the front square (WChewsFront_02; the name floats over it, so it has no sign piece).
	WChewsFront = { {
		Walls = "WcStucco", Base = "WcDarkStone", Steps = "WcStepStone", Roofs = "WcRoofSlate", Glass = "Glass",
		Mullions = "Black", Inside = "WarmGlow", Strips = "WcStripGlow", StepLights = "GlowWhite", Rails = "Black",
		Carpet = "WcBurgundy", Brass = "Brass", Door = "Glass",
		-- (02's terrace)
		TerraceStone = "WcSandstone", Deck = "WcWoodFloor", Furniture = "WcMaple", Cushions = "WcCushionMustard",
		Parasols = "WcCushionTeal", Greenery = "WcLeaf", Pots = "Terracotta",
	} },
	-- W Chews' restaurant kit (WChewsKit_01).
	WcCounter = { { Top = "KitStainless", Frame = "KitStainlessDark" } },
	WcRange = { { Body = "KitStainless", Top = "Black", Knobs = "Red", Pots = "WcCopper", Flame = "KitBurner" } },
	WcFryer = { { Body = "KitStainless", Oil = "WcOil", Baskets = "KitStainlessDark", Grips = "Teal" } },
	WcHood = { { Canopy = "KitStainless", Filters = "KitStainlessDark", Light = "GlowWhite" } },
	WcFridge = { {
		Body = "KitStainless", Light = "GlowWhite", Meat = "WcMeat", Greens = "WcLeaf", Cheese = "Yellow", Glass = "Glass",
	} },
	WcSink = { { Body = "KitStainless", Frame = "KitStainlessDark", Water = "WaterBlue" } },
	WcIsland = { {
		Top = "KitStainless", Frame = "KitStainlessDark", Boards = "WcMaple", Tomatoes = "Red", Greens = "WcLeaf",
		Bowls = "Teal", Pans = "WcCopper",
	} },
	WcButtonPanel = { {
		Body = "KitStainless", Button = "Red", Collar = "Yellow", Lamp = "GlowGreen", Plate = "Navy", PlateText = "Yellow",
	} },
	WcChute = { { Duct = "KitStainless", Band = "Yellow", Inside = "Black" } },
	WcBay = { {
		Tray = "KitStainless", Frame = "KitStainlessDark", Glass = "Glass", Lights = "GlowWhite", SignText = "WcGlowYellow",
	} },
	WcTubeBranch = { { Glass = "Glass", Collars = "KitStainless", Hangers = "KitStainlessDark" } },
	WcTubeTrunk = { { Glass = "Glass", Collars = "KitStainless", Hangers = "KitStainlessDark" } },
	WcTubeIntake = { { Glass = "Glass", Collars = "KitStainless", Hangers = "KitStainlessDark" } },
	WcTable = { { Cloth = "WcCloth", Base = "Brass", Plates = "Navy", Flame = "WarmGlow" } },
	WcChair = {
		{ Frame = "WcWalnut", Cushion = "WcCushionTeal" },
		{ Frame = "WcWalnut", Cushion = "WcBurgundy" },
		{ Frame = "WcWalnut", Cushion = "WcCushionMustard" },
	},
	WcPendant = { { Cord = "Black", Shade = "Brass", Bulb = "WarmGlow" } },
	WcChandelier = { { Ring = "Brass", Globes = "WarmGlow" } },
	WcHostStand = { { Body = "WcWalnut", Trim = "Brass", Text = "Brass", Menu = "Navy" } },
	WcBar = { { Body = "WcWalnut", Top = "WcStone", Trim = "Brass" } },
	WcPlant = { { Pot = "Teal", Leaves = "WcLeaf" } },
	WcStaffDoor = { { Frame = "WcWalnut", Door = "WcDoorGreen", DoorBrass = "Brass", DoorText = "Black" } },
	-- The EMPLOYEES ONLY double door in the middle of the kitchen's back wall (WChewsDoor_01; it replaced the kit's
	-- single WcStaffDoor, which is no longer placed). Each leaf's five pieces swing together (KitchenBackDoor).
	WcDoubleDoor = { {
		Frame = "WcWalnut", Trim = "Brass", Lamps = "WarmGlow",
		LeafL = "WcDoorRed", LeafLBrass = "Brass", LeafLPlate = "Navy", LeafLText = "WcGlowYellow", LeafLWindow = "WarmGlow",
		LeafR = "WcDoorRed", LeafRBrass = "Brass", LeafRPlate = "Navy", LeafRText = "WcGlowYellow", LeafRWindow = "WarmGlow",
	} },
	-- W Chews' back room kit (WChewsBack_01). LuckService repaints each wheel wedge's Face by its prize.
	WcWheelWedge = { { Face = "WcWedge", Rim = "Brass" } },
	WcWheelStand = { { Frame = "WcWalnut", Brass = "Brass", Pointer = "Red", Sign = "WarmGlow", Bulbs = "WarmGlow" } },
	WcArmTable = { { Wood = "WcWalnut", Pads = "WcLeatherBurgundy", Pins = "WcCushionMustard", Brass = "Brass" } },
	WcShuffleTable = { { Wood = "WcWalnut", Felt = "WcFelt", Brass = "Brass" } },
	WcCloche = { { Dome = "KitStainless" } },
	WcBossDesk = { { Body = "WcWalnut", Leather = "WcLeatherGreen", Trim = "Brass", Lamp = "GlowGreen", White = "White" } },
	WcBossChair = { { Leather = "WcLeatherBurgundy", Wood = "WcWalnut", Brass = "Brass" } },
	WcBooth = {
		{ Wood = "WcWalnut", Leather = "WcLeatherBurgundy", Brass = "Brass" },
		{ Wood = "WcWalnut", Leather = "WcLeatherGreen", Brass = "Brass" },
	},
	WcMilkShelf = { {
		Wood = "WcWalnut", Brass = "Brass", Milk = "White", Strawberry = "WcStrawberry", Chocolate = "WcChocolate",
		Glow = "WarmGlow",
	} },
	WcStool = { { Brass = "Brass", Seat = "WcLeatherBurgundy" } },
	WcRopeSpan = { { Posts = "Brass", Rope = "WcBurgundy" } },
	WcPortrait = {
		{ Frame = "Brass", Canvas = "Navy", Hide = "White", Snout = "KitCowPink", Dark = "Black", Tie = "Red" },
		{ Frame = "Brass", Canvas = "WcDeepGreen", Hide = "White", Snout = "KitCowPink", Dark = "Black", Tie = "Red" },
		{ Frame = "Brass", Canvas = "WcBurgundy", Hide = "White", Snout = "KitCowPink", Dark = "Black", Tie = "Yellow" },
	},
	WcNeonMoo = { { Words = "WcGlowPink", Line = "WarmGlow" } },
	WcRug = { { Field = "Navy", Gold = "WcCushionMustard", Centre = "WcBurgundy" } },
	-- The mafia boss cow (WChewsCowBoss_01): his Head* pieces and his ArmR* pieces are moved by code.
	CowBoss = { {
		Suit = "CowSuit", Lapels = "Black", Stripes = "CowStripe", White = "White", Tie = "Red", Brass = "Brass",
		Hooves = "Black", Hide = "CowHide", ArmRSuit = "CowSuit", ArmRHoof = "Black", ArmRCuff = "White",
		HeadHide = "CowHide", HeadSpots = "Black", HeadSnout = "KitCowPink", HeadEyes = "Black", HeadWhites = "White",
		HeadHorns = "KitCream", HeadHat = "CowHat", HeadBand = "WcBurgundy", HeadTag = "Yellow",
	} },
	-- The Shop's menu colours the Body and Lid for the crate being opened and keeps only its labels (GearStatsConfig.Crates).
	GearCrate = { {
		Body = "Navy", Lid = "Navy", Steel = "Silver", LidSteel = "Silver", Yellow = "Yellow", LidYellow = "Yellow",
		Rubber = "Black", Logo = "White", LidLogo = "White", Glow = "WarmGlow", LatchLeft = "Silver", LatchRight = "Silver",
		LabelBelt = "Yellow", LabelWristWraps = "Yellow", LabelSinglet = "Yellow", LabelKneeSleeves = "Yellow", LabelKneeWraps = "Yellow",
		LidLabelBelt = "Yellow", LidLabelWristWraps = "Yellow", LidLabelSinglet = "Yellow", LidLabelKneeSleeves = "Yellow", LidLabelKneeWraps = "Yellow",
		PlatformWood = "Oak", PlatformRubber = "Black", PlateRed = "Red", PlateBlue = "Blue",
	} },
	PlatformSign = { { Base = "Black", Pole = "Silver", Board = "Navy", Screen = "Black", Trim = "Yellow",
		Logo = "White" } },
	AwardsBackdrop = { {
		Truss = "Silver", Feet = "Black", Panel = "Navy", Pattern = "Blue", TitleFrame = "Black", Title = "Black",
		Trim = "Yellow", Cans = "Black", Lenses = "GlowWhite",
	} },
	-- The State arena (StateArena_01, art/scripts/build_state_arena_01.py). The game writes on the dark screens.
	StandWedge = { {
		Concrete = "Concrete", SeatsLower = "ArenaSeat", SeatsUpper = "ArenaSeat", Board = "Navy", BoardTrim = "Yellow",
		BoardLogo = "White", Ribbon = "RedGlow", Suites = "SuiteDark", Glass = "TintedGlass", Rails = "Silver",
	} },
	-- (its crowd: StateCrowd_01, art/scripts/build_state_crowd_01.py)
	StateCrowdLowerA = CROWD_COLOURWAYS,
	StateCrowdLowerB = CROWD_COLOURWAYS,
	StateCrowdUpper = CROWD_COLOURWAYS,
	DomeWedge = { { Shell = "DomeNavy", Lattice = "Silver", Lights = "GlowWhite" } },
	ArenaFloor = { { Base = "Oak", Mat = "MatGrey", Aisle = "Charcoal" } },
	CentreCube = { { Frame = "Black", Screens = "Black", Ring = "RedGlow", Speakers = "Black", Logo = "White" } },
	RackGantry = { { Frame = "Black", Screen = "Black", Trim = "Yellow", Logo = "White" } },
	GantryBanner = { { Cloth = "Navy", Trim = "Yellow", Logo = "White" } },
	ArenaEntrance = { {
		Brick = "Brick", Stone = "Cream", Doors = "SuiteDark", Glass = "TintedGlass", SignFrame = "Black",
		SignScreen = "Black", Windows = "SuiteDark", Cornice = "Concrete", Drum = "Cream", Roof = "RoofBeige", Ring = "White",
	} },
	JudgesTable = { { Top = "Black", Skirt = "Navy", Trim = "Yellow", Logo = "White", Legs = "Silver" } },
	CameraTripod = { { Legs = "Black", Body = "Charcoal", Lens = "TintedGlass", Screen = "Black" } },
	ArenaBanner = { { Cloth = "Red", Trim = "Yellow", Text = "White", Rod = "Silver" } },
	ArenaFlag = { { Cloth = "Navy", Stripes = "Yellow", Logo = "White", Rod = "Silver" } },
	NameSign = { { Frame = "Black", Screen = "Black", Trim = "Yellow" } },
	Fridge = {
		{ Body = "Mint", Dark = "Charcoal", Metal = "Silver" },
		{ Body = "Cream", Dark = "Charcoal", Metal = "Silver" },
		{ Body = "Lavender", Dark = "Charcoal", Metal = "Silver" },
	},
	StaffTee = {
		{ Body = "Black", Text = "White", Metal = "Silver" },
		{ Body = "Red", Text = "White", Metal = "Silver" },
		{ Body = "Navy", Text = "White", Metal = "Silver" },
		{ Body = "White", Text = "Black", Metal = "Silver" },
	},
	-- Showers, Recovery and Massage (as art/scripts/build_room_props_03.py COLOURWAYS).
	RainShower = {
		{ Metal = "Silver", Head = "Silver", Dark = "Charcoal" },
		{ Metal = "Black", Head = "Black", Dark = "Charcoal" },
		{ Metal = "Brass", Head = "Brass", Dark = "Charcoal" },
	},
	ShowerGel = {
		{ Body = "Teal", Pump = "White", Label = "White", Text = "Black" },
		{ Body = "Lavender", Pump = "White", Label = "White", Text = "Black" },
		{ Body = "Coral", Pump = "Black", Label = "White", Text = "Black" },
		{ Body = "Charcoal", Pump = "Silver", Label = "White", Text = "Black" },
		{ Body = "Mint", Pump = "White", Label = "White", Text = "Black" },
	},
	Shampoo = {
		{ Body = "Sky", Cap = "White", Label = "White", Text = "Navy" },
		{ Body = "Lime", Cap = "White", Label = "White", Text = "Black" },
		{ Body = "Orange", Cap = "Black", Label = "Cream", Text = "Black" },
		{ Body = "White", Cap = "Navy", Label = "Navy", Text = "White" },
	},
	Towel = {
		{ Body = "White", Stripe = "LightGrey" },
		{ Body = "Sage", Stripe = "White" },
		{ Body = "Navy", Stripe = "White" },
		{ Body = "Terracotta", Stripe = "Cream" },
		{ Body = "Mustard", Stripe = "White" },
		{ Body = "Sky", Stripe = "White" },
	},
	HangingTowel = {
		{ Body = "White", Stripe = "LightGrey", Metal = "Silver" },
		{ Body = "Sage", Stripe = "White", Metal = "Silver" },
		{ Body = "Navy", Stripe = "White", Metal = "Silver" },
		{ Body = "Terracotta", Stripe = "Cream", Metal = "Silver" },
		{ Body = "Mustard", Stripe = "White", Metal = "Silver" },
		{ Body = "Sky", Stripe = "White", Metal = "Silver" },
	},
	SoapDispenser = {
		{ Body = "White", Window = "Ice", Button = "Silver", Text = "Black" },
		{ Body = "Black", Window = "Ice", Button = "Silver", Text = "White" },
	},
	TowelBin = {
		{ Body = "Sage", Rim = "Oak", Text = "White", Fill = "White" },
		{ Body = "Charcoal", Rim = "Oak", Text = "White", Fill = "White" },
		{ Body = "Cream", Rim = "Black", Text = "Black", Fill = "White" },
	},
	Slides = {
		{ Sole = "Black", Strap = "Black", Text = "White" },
		{ Sole = "White", Strap = "Navy", Text = "White" },
		{ Sole = "White", Strap = "Teal", Text = "White" },
		{ Sole = "Black", Strap = "Sage", Text = "Black" },
		{ Sole = "Cream", Strap = "Coral", Text = "White" },
	},
	ColdPlunge = {
		{ Body = "Oak", Band = "Black", Rim = "Oak", Water = "WaterBlue", Ice = "Ice" },
		{ Body = "White", Band = "Silver", Rim = "Silver", Water = "WaterBlue", Ice = "Ice" },
		{ Body = "Charcoal", Band = "Oak", Rim = "Oak", Water = "WaterBlue", Ice = "Ice" },
	},
	FoamRoller = {
		{ Body = "Blue", Core = "Black" },
		{ Body = "Orange", Core = "Black" },
		{ Body = "Pink", Core = "White" },
		{ Body = "Lime", Core = "Charcoal" },
		{ Body = "Teal", Core = "White" },
		{ Body = "Purple", Core = "Black" },
	},
	Lounger = {
		{ Pad = "Charcoal", Frame = "Silver", Pillow = "LightGrey" },
		{ Pad = "Sage", Frame = "Oak", Pillow = "Cream" },
		{ Pad = "Terracotta", Frame = "Black", Pillow = "Cream" },
		{ Pad = "Navy", Frame = "Silver", Pillow = "White" },
	},
	MassageGun = {
		{ Body = "Black", Grip = "Charcoal", Head = "Orange", Text = "White" },
		{ Body = "Sage", Grip = "Charcoal", Head = "White", Text = "White" },
		{ Body = "White", Grip = "LightGrey", Head = "Teal", Text = "Black" },
		{ Body = "Lavender", Grip = "Charcoal", Head = "White", Text = "Black" },
	},
	YogaMat = {
		{ Body = "Purple", Strap = "Black" },
		{ Body = "Teal", Strap = "Black" },
		{ Body = "Coral", Strap = "White" },
		{ Body = "Mustard", Strap = "Black" },
		{ Body = "Sky", Strap = "White" },
		{ Body = "Sage", Strap = "Oak" },
	},
	MassageTable = {
		{ Pad = "Cream", Frame = "Oak", Legs = "Oak", Bolster = "Sage", Towel = "White" },
		{ Pad = "Sage", Frame = "Oak", Legs = "Oak", Bolster = "Cream", Towel = "White" },
		{ Pad = "Charcoal", Frame = "Black", Legs = "Black", Bolster = "Terracotta", Towel = "White" },
		{ Pad = "Terracotta", Frame = "Oak", Legs = "Oak", Bolster = "Cream", Towel = "Cream" },
	},
	OilBottle = {
		{ Body = "Amber", Cap = "Black", Label = "Cream", Text = "Black" },
		{ Body = "BlueGlass", Cap = "White", Label = "Cream", Text = "Black" },
		{ Body = "White", Cap = "Brass", Label = "Cream", Text = "Black" },
	},
	CandleSet = {
		{ Wax = "Cream", Flame = "WarmGlow", Tray = "Brass" },
		{ Wax = "Sage", Flame = "WarmGlow", Tray = "Oak" },
		{ Wax = "Terracotta", Flame = "WarmGlow", Tray = "Black" },
		{ Wax = "White", Flame = "WarmGlow", Tray = "Oak" },
	},
	Diffuser = {
		{ Body = "White", Base = "Oak", Light = "WarmGlow" },
		{ Body = "Sage", Base = "Oak", Light = "WarmGlow" },
		{ Body = "Terracotta", Base = "Black", Light = "WarmGlow" },
	},
	SpaStones = {
		{ Stone = "Slate" },
		{ Stone = "Charcoal" },
		{ Stone = "White" },
	},
	Pouf = {
		{ Body = "Mustard", Piping = "Cream" },
		{ Body = "Sage", Piping = "Cream" },
		{ Body = "Terracotta", Piping = "Cream" },
		{ Body = "Cream", Piping = "Kraft" },
		{ Body = "Navy", Piping = "Cream" },
	},
	FoldingScreen = {
		{ Frame = "Oak", Panel = "Cream" },
		{ Frame = "Black", Panel = "Sage" },
		{ Frame = "Oak", Panel = "Kraft" },
	},
	-- RoomProps_04: the themed room fronts, batch 1 (art/scripts/build_room_props_04.py COLOURWAYS).
	AtlasStone = { { Stone = "Granite" }, { Stone = "Slate" }, { Stone = "Charcoal" } },
	AtlasStand = { { Frame = "Oak", Top = "Chocolate" }, { Frame = "Black", Top = "Oak" } },
	StrongLog = {
		{ Body = "Black", Cap = "Silver", Slot = "Charcoal", Handle = "Silver", Text = "White" },
		{ Body = "Navy", Cap = "Silver", Slot = "Charcoal", Handle = "Silver", Text = "White" },
		{ Body = "Forest", Cap = "Brass", Slot = "Charcoal", Handle = "Silver", Text = "Cream" },
		{ Body = "Orange", Cap = "Black", Slot = "Charcoal", Handle = "Silver", Text = "Black" },
	},
	Chain = { { Metal = "Silver" }, { Metal = "Charcoal" } },
	HexDumbbell = {
		{ Head = "Black", Face = "Red", Handle = "Silver", Text = "White" },
		{ Head = "Black", Face = "Blue", Handle = "Silver", Text = "White" },
		{ Head = "Black", Face = "Yellow", Handle = "Silver", Text = "Black" },
		{ Head = "Black", Face = "Green", Handle = "Silver", Text = "Black" },
		{ Head = "Black", Face = "Orange", Handle = "Silver", Text = "Black" },
		{ Head = "Black", Face = "White", Handle = "Silver", Text = "Black" },
		{ Head = "Black", Face = "Purple", Handle = "Silver", Text = "White" },
		{ Head = "Black", Face = "Teal", Handle = "Silver", Text = "White" },
	},
	DumbbellRack = { { Frame = "Black", Shelf = "Charcoal", Text = "White" }, { Frame = "Silver", Shelf = "Black", Text = "Black" } },
	-- IPF calibrated plate colours: 25 red, 20 blue, 15 yellow, 10 green, 5 white.
	CompPlate = {
		{ Disc = "Red", Hub = "Silver", Text = "White" },
		{ Disc = "Blue", Hub = "Silver", Text = "White" },
		{ Disc = "Yellow", Hub = "Silver", Text = "Black" },
		{ Disc = "Green", Hub = "Silver", Text = "White" },
		{ Disc = "White", Hub = "Silver", Text = "Black" },
	},
	WallPlanter = { { Body = "Oak", Soil = "Chocolate" }, { Body = "Charcoal", Soil = "Chocolate" },
		{ Body = "Terracotta", Soil = "Chocolate" }, { Body = "Cream", Soil = "Chocolate" } },
	WallUplight = { { Body = "Brass", Light = "WarmGlow" }, { Body = "Black", Light = "WarmGlow" },
		{ Body = "White", Light = "WarmGlow" } },
	-- RoomProps_05: the Strongman Yard (art/scripts/build_room_props_05.py COLOURWAYS).
	Tyre = { { Rubber = "Black", Text = "Yellow" }, { Rubber = "Black", Text = "White" } },
	Sandbag = {
		{ Body = "Forest", Strap = "Black", Text = "White" },
		{ Body = "Kraft", Strap = "Black", Text = "Black" },
		{ Body = "Navy", Strap = "Black", Text = "White" },
		{ Body = "Terracotta", Strap = "Black", Text = "White" },
		{ Body = "Black", Strap = "Black", Text = "Yellow" },
	},
	Yoke = {
		{ Frame = "Black", Horn = "Silver", Pad = "Black", Text = "White" },
		{ Frame = "Red", Horn = "Silver", Pad = "Black", Text = "White" },
		{ Frame = "Navy", Horn = "Silver", Pad = "Black", Text = "White" },
	},
	FarmerHandle = {
		{ Frame = "Black", Grip = "Silver", Text = "White" },
		{ Frame = "Orange", Grip = "Silver", Text = "Black" },
		{ Frame = "Teal", Grip = "Silver", Text = "White" },
	},
	-- RoomProps_06: themed room fronts, batch 2a (art/scripts/build_room_props_06.py COLOURWAYS).
	WeightStack = {
		{ Frame = "Black", Rod = "Silver", Plate = "Black", Top = "Red", Pin = "Yellow", Cable = "Black", Pulley = "Silver",
			Text = "White", Logo = "White" },
		{ Frame = "LightGrey", Rod = "Silver", Plate = "Charcoal", Top = "Blue", Pin = "Red", Cable = "Black", Pulley = "Silver",
			Text = "White", Logo = "White" },
		{ Frame = "White", Rod = "Silver", Plate = "Black", Top = "Yellow", Pin = "Red", Cable = "Black", Pulley = "Silver",
			Text = "White", Logo = "Black" },
		{ Frame = "Navy", Rod = "Silver", Plate = "Black", Top = "Orange", Pin = "Yellow", Cable = "Black", Pulley = "Silver",
			Text = "White", Logo = "Black" },
	},
	WallSconce = {
		{ Mount = "Brass", Shade = "Cream", Light = "WarmGlow" },
		{ Mount = "Black", Shade = "White", Light = "WarmGlow" },
		{ Mount = "Brass", Shade = "Forest", Light = "WarmGlow" },
		{ Mount = "Silver", Shade = "Navy", Light = "WarmGlow" },
	},
	WoodCrate = {
		{ Slats = "Oak", Frame = "Chocolate", Text = "Black" },
		{ Slats = "Kraft", Frame = "Coffee", Text = "Black" },
		{ Slats = "Forest", Frame = "Black", Text = "White" },
		{ Slats = "Navy", Frame = "Black", Text = "White" },
		{ Slats = "Mustard", Frame = "Black", Text = "Black" },
	},
	Pallet = { { Boards = "Kraft", Blocks = "Kraft" }, { Boards = "Blue", Blocks = "Blue" }, { Boards = "Oak", Blocks = "Chocolate" } },
	BumperPlate = {
		{ Disc = "Red", Hub = "Silver", Text = "White" },
		{ Disc = "Blue", Hub = "Silver", Text = "White" },
		{ Disc = "Yellow", Hub = "Silver", Text = "Black" },
		{ Disc = "Green", Hub = "Silver", Text = "Black" },
		{ Disc = "Black", Hub = "Silver", Text = "White" },
		{ Disc = "LightGrey", Hub = "Silver", Text = "Black" },
	},
	Medal = {
		{ Disc = "Brass", Ribbon = "Red", Text = "Coffee" },
		{ Disc = "Silver", Ribbon = "Blue", Text = "Charcoal" },
		{ Disc = "Bronze", Ribbon = "Forest", Text = "Coffee" },
		{ Disc = "Brass", Ribbon = "Navy", Text = "Coffee" },
		{ Disc = "Silver", Ribbon = "Purple", Text = "Charcoal" },
	},
	-- RoomProps_07: themed room fronts, batch 2b (art/scripts/build_room_props_07.py COLOURWAYS).
	StudioMic = {
		{ Mount = "Black", Body = "Black", Grille = "Silver", Ring = "Silver", Text = "White" },
		{ Mount = "Black", Body = "Silver", Grille = "Charcoal", Ring = "Silver", Text = "Black" },
		{ Mount = "Black", Body = "Red", Grille = "Silver", Ring = "Silver", Text = "White" },
	},
	OnAirLamp = { { Body = "Black", Glow = "RedGlow", Text = "White" } },
	Headphones = {
		{ Band = "Black", Cups = "Red", Pads = "Black", Text = "White" },
		{ Band = "White", Cups = "Sky", Pads = "Black", Text = "Black" },
		{ Band = "Black", Cups = "Yellow", Pads = "Black", Text = "Black" },
		{ Band = "Charcoal", Cups = "Teal", Pads = "Black", Text = "White" },
	},
	ResistanceBand = {
		{ Band = "Red", Hook = "Silver" },
		{ Band = "Yellow", Hook = "Silver" },
		{ Band = "Green", Hook = "Silver" },
		{ Band = "Blue", Hook = "Silver" },
		{ Band = "Purple", Hook = "Silver" },
		{ Band = "Black", Hook = "Silver" },
		{ Band = "Orange", Hook = "Silver" },
	},
	-- (MobilityRoller, not FoamRoller: that is the Recovery room's roller from RoomProps_03.)
	MobilityRoller = {
		{ Body = "Teal", Ends = "Black", Text = "White" },
		{ Body = "Orange", Ends = "Black", Text = "White" },
		{ Body = "Purple", Ends = "Black", Text = "White" },
		{ Body = "Blue", Ends = "Black", Text = "White" },
		{ Body = "Lime", Ends = "Black", Text = "White" },
		{ Body = "Pink", Ends = "Black", Text = "White" },
	},
	RollerRack = { { Frame = "Black", Text = "White" }, { Frame = "Silver", Text = "Black" }, { Frame = "White", Text = "Black" } },
	Clipboard = {
		{ Board = "Kraft", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
		{ Board = "Blue", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
		{ Board = "Red", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
		{ Board = "Green", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
		{ Board = "Orange", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
		{ Board = "Purple", Clip = "Silver", Paper = "White", Lines = "Charcoal", Text = "Black" },
	},
	-- RoomProps_08: the open zone's machines (art/scripts/build_room_props_08.py COLOURWAYS; mixed frames, user 2026-10-26).
	TricepPulldown = {
		machine("White", "Blue", "Black", "White", "Yellow"),
		machine("Black", "Orange", "Black", "Black", "Yellow"),
		machine("LightGrey", "Teal", "Charcoal", "White", "Red"),
	},
	LatPulldown = {
		machine("Blue", "Yellow", "Charcoal", "Black", "Red"),
		machine("White", "Red", "Black", "White", "Yellow"),
		machine("LightGrey", "Purple", "Charcoal", "White", "Yellow"),
	},
	SeatedRow = {
		machine("LightGrey", "Teal", "Charcoal", "White", "Yellow"),
		machine("Yellow", "Black", "Black", "Yellow", "Red", "Charcoal"),
		machine("Navy", "Lime", "Navy", "Black", "Yellow"),
	},
	LegExtension = {
		machine("Black", "Orange", "Navy", "Black", "Yellow", "Charcoal"),
		machine("White", "Green", "Forest", "Black", "Red"),
		machine("Teal", "White", "Charcoal", "Teal", "Yellow"),
	},
	-- RoomProps_09: the Cardio machines (art/scripts/build_room_props_09.py COLOURWAYS).
	Treadmill = {
		cardio("Charcoal", "Red", "Black", "White", "Sky"),
		cardio("White", "Teal", "Black", "White", "Lime"),
		cardio("Black", "Orange", "Black", "Black", "Sky"),
	},
	ExerciseBike = {
		cardio("White", "Blue", "Black", "White", "Sky"),
		cardio("Charcoal", "Lime", "Black", "Black", "Lime"),
		cardio("LightGrey", "Coral", "Navy", "White", "Sky"),
	},
	Rower = {
		cardio("Black", "Yellow", "Black", "Black", "Lime"),
		cardio("LightGrey", "Navy", "Charcoal", "White", "Sky"),
		cardio("White", "Purple", "Black", "White", "Sky"),
	},
	SkiErg = {
		cardio("Black", "Teal", "Black", "White", "Lime"),
		cardio("White", "Orange", "Black", "White", "Sky"),
		cardio("Charcoal", "Green", "Black", "Black", "Lime"),
	},
	-- The Nationals arena (NationalsArena_02, art/scripts/build_nationals_arena_02.py). The game writes on the dark screens.
	NatBay = { {
		Roof = "NatRoofTeal", Trim = "White", Truss = "White", Column = "White", Glass = "NatGlass", Frames = "Charcoal",
		Inside = "Cream", Walls = "White", Brick = "Brick", Lamp = "WarmGlow", LampArm = "Black", Gutter = "Charcoal",
	} },
	NatBayEnd = { { Column = "White", Lamp = "WarmGlow", LampArm = "Black" } },
	NatPorch = { {
		Roof = "NatRoofTeal", Trim = "White", Piers = "Brick", Gable = "White", Glass = "NatGlass", Frames = "Charcoal",
		Handles = "Silver", SignFrame = "Navy", SignScreen = "Black", Inside = "Cream",
	} },
	NatEndLeft = { { Wall = "White", Wood = "Oak", Brick = "Brick", Windows = "NatGlass" } },
	NatEndRight = { { Wall = "White", Wood = "Oak", Brick = "Brick", Windows = "NatGlass" } },
	NatWalkway = { { Roof = "NatRoofTeal", Posts = "White" } },
	NatFloor = { { Concrete = "Concrete", Rubber = "Charcoal", Lines = "White" } },
	NatStandMain = { { Steps = "NatStepGrey", Aisle = "Concrete", SeatsLower = "NatSeatBlue", SeatsUpper = "NatSeatBlue",
		Rails = "NatRailBlue" } },
	NatStandEnd = { { Steps = "NatStepGrey", Aisle = "Concrete", Seats = "NatSeatBlue", Rails = "NatRailBlue" } },
	NatWall = { { Band = "Charcoal", Wall = "NatHallCream", Pilaster = "Charcoal" } },
	NatRoofBay = { { Plates = "NatRoofInside", Purlins = "Silver", Gables = "NatHallCream" } },
	NatTruss = { { Steel = "NatTrussBlue" } },
	-- The high bays stay unlit (LightGrey, not Neon): the hall is a dark room.
	NatHighBay = { { Dish = "Black", Lens = "LightGrey" } },
	NatDrape = { { Cloth = "NatDrapeWhite", Pipe = "Silver" } },
	NatStageSet = { {
		Riser = "Black", Top = "Charcoal", Edge = "Navy", EdgeLogo = "White", Steps = "Black", Backdrop = "NatBackdrop",
		FlashGold = "Yellow", FlashOrange = "Orange", Logo = "White", VideoFrame = "Black", Screen = "Black",
		Drapes = "NatDrapeDark", Pipe = "Silver",
	} },
	NatCurtainPanel = { { Cloth = "NatDrapeDark" } },
	-- (the split's line and the hem's strip, both glowing)
	NatCurtainGlow = { { Split = "NatStageLeak", Hem = "NatStageLeak" } },
	-- The curtain runs closing the curtain line between the stage sets and out to the side barricades.
	NatCurtainGap = { { Cloth = "NatDrapeDark", Pipe = "Silver" } },
	NatCurtainEndL = { { Cloth = "NatDrapeDark", Pipe = "Silver" } },
	NatCurtainEndR = { { Cloth = "NatDrapeDark", Pipe = "Silver" } },
	-- The live screens (the game draws the platform's lifter and live minigame on the Screen).
	NatLiveScreen = { { Frame = "Black", Screen = "Black", Trim = "Yellow", Cables = "Silver" } },
	NatBanner = { { Cloth = "Navy", Trim = "Yellow", Text = "White", TextBack = "White", Rods = "Silver" } },
	NatCrowdMainA = CROWD_COLOURWAYS,
	NatCrowdMainB = CROWD_COLOURWAYS,
	NatCrowdEnd = CROWD_COLOURWAYS,
	-- The campus (step 2, 2026-12-02; CampusDressing): dark green street iron, banners and canopies in many colours.
	StreetLamp = {
		{ Pole = "LampIron", Head = "LampIron", Glass = "WarmGlow", Banner = "Navy", BannerText = "White" },
		{ Pole = "LampIron", Head = "LampIron", Glass = "WarmGlow", Banner = "Teal", BannerText = "White" },
		{ Pole = "LampIron", Head = "LampIron", Glass = "WarmGlow", Banner = "Terracotta", BannerText = "White" },
		{ Pole = "LampIron", Head = "LampIron", Glass = "WarmGlow", Banner = "Mustard", BannerText = "Navy" },
	},
	ParkBench = {
		{ Slats = "Oak", Frame = "LampIron" }, { Slats = "Oak", Frame = "Forest" }, { Slats = "Oak", Frame = "Charcoal" },
	},
	LitterBin = {
		{ Body = "LampIron", Lid = "Silver", Band = "Teal" }, { Body = "Forest", Lid = "Silver", Band = "Mustard" },
	},
	Bollard = { { Post = "LampIron", Glow = "WarmGlow" } },
	Planter = { { Box = "PlanterConcrete", Soil = "Soil" } },
	FlowerBed = { { Edge = "Granite", Soil = "Soil" } },
	CafeSet = {
		{ Table = "LampIron", Top = "White", Chairs = "Teal", Pole = "Silver", Canopy = "Cream" },
		{ Table = "LampIron", Top = "White", Chairs = "Mustard", Pole = "Silver", Canopy = "White" },
		{ Table = "LampIron", Top = "White", Chairs = "Terracotta", Pole = "Silver", Canopy = "Cream" },
	},
	Fingerpost = { { Post = "LampIron" } },
	FingerArrow = { { Board = "Navy" } },
	BikeRack = { { Hoops = "Silver" } },
	ShadeTree = { { Bark = "Bark", Leaves = "LeafGreen" } },
	RoundTree = { { Bark = "Bark", Leaves = "LeafGreen" } },
	PineTree = { { Bark = "Bark", Needles = "LeafGreen", Core = "LeafCore" } },
	Hedge = { { Core = "LeafCore", Leaves = "LeafGreen" } },
	Shrub = { { Core = "LeafCore", Leaves = "LeafGreen" } },
	BedPlants = { { Leaves = "LeafGreen" } },
	-- The Community Center (campus step 3, 2026-12-02; CommunityCentre, CommunityCentreLayout).
	CommCentre = { {
		Render = "CcRender", Stone = "CcStone", Timber = "CcTimber", Roof = "CcRoof", Ceiling = "CcCeiling",
		Beams = "CcBeams", Frame = "CcFrame", Glass = "Glass", Floor = "CcFloor", InlayRing = "Navy", InlayWest = "Teal",
		InlayEast = "Terracotta", Glow = "WarmGlow", UpperFloor = "CcOakFloor", Stairs = "CcTimber", Columns = "CcFrame",
	} },
	MediaWall = { { Frame = "CcFrame", Screen = "Black", Glow = "CcCyanGlow" } },
	HangCube = { { Frame = "CcFrame", Screen = "Black", Glow = "CcCyanGlow" } },
	TradeBooth = { -- teal, mustard, terracotta, navy
		{ Table = "CcFrame", Top = "Oak", Stools = "Teal", Frame = "CcFrame", Sign = "Teal", SignText = "White", Glow = "CcCyanGlow", Pad = "Teal" },
		{ Table = "CcFrame", Top = "Oak", Stools = "Mustard", Frame = "CcFrame", Sign = "Mustard", SignText = "Navy", Glow = "CcCyanGlow", Pad = "Mustard" },
		{ Table = "CcFrame", Top = "Oak", Stools = "Terracotta", Frame = "CcFrame", Sign = "Terracotta", SignText = "White", Glow = "CcCyanGlow", Pad = "Terracotta" },
		{ Table = "CcFrame", Top = "Oak", Stools = "Navy", Frame = "CcFrame", Sign = "Navy", SignText = "White", Glow = "CcCyanGlow", Pad = "Navy" },
	},
	TradeBoard = { { Frame = "CcFrame", Screen = "Black", Text = "White", Glow = "CcCyanGlow" } },
	Showcase = {
		{ Plinth = "White", Glass = "Glass", Glow = "WarmGlow", Cap = "CcFrame" },
		{ Plinth = "White", Glass = "Glass", Glow = "WarmGlow", Cap = "Teal" },
		{ Plinth = "White", Glass = "Glass", Glow = "WarmGlow", Cap = "Terracotta" },
	},
	LoungeSofa = {
		{ Frame = "CcSofaBlue", Cushions = "Cream" },
		{ Frame = "Teal", Cushions = "Cream" },
		{ Frame = "Mustard", Cushions = "Cream" },
	},
	CoffeeTable = { { Base = "CcFrame", Top = "Oak" } },
	BarStool = { { Frame = "Silver", Seat = "Terracotta" }, { Frame = "Silver", Seat = "Teal" } },
	JuiceBar = { {
		Counter = "White", Top = "Oak", Front = "Terracotta", Text = "White", BottlesA = "Pink", BottlesB = "Lime",
		BottlesC = "Orange",
	} },
	MenuBoard = { { Board = "Navy", Text = "White", Glow = "WarmGlow" } },
	HelpDesk = { { Body = "White", Top = "Oak", Plaque = "Navy", Text = "White", Glow = "CcCyanGlow" } },
	InfoTotem = { { Body = "White", Screen = "Black", Glow = "CcCyanGlow" } },
	PhotoWall = { { Board = "White", Logos = "Navy", Podium = "Terracotta", Stands = "Black", Lamps = "WarmGlow" } },
	Banner = {
		{ Cloth = "Teal", Text = "White", Rod = "CcFrame" },
		{ Cloth = "Mustard", Text = "Navy", Rod = "CcFrame" },
		{ Cloth = "Terracotta", Text = "White", Rod = "CcFrame" },
		{ Cloth = "Navy", Text = "White", Rod = "CcFrame" },
	},
	RingBench = { { Curb = "PlanterConcrete", Soil = "Soil", Seat = "Oak", Base = "CcFrame" } },
	SignTrading = { { Board = "Teal", Text = "White", Glow = "WarmGlow" } },
	SignLounge = { { Board = "Terracotta", Text = "White", Glow = "WarmGlow" } },
	-- The Community Center's stage 3 pieces (CommProps_02; the HallOfFame's 24 numbered pieces are added below the table).
	PlateSculpture = { { Plinth = "CcGranite", Letters = "CcBrass", Bronze = "CcBronze" } },
	HallOfFame = { {
		Panel = "CcTimber", Band = "Terracotta", Letters = "CcBrass", Frames = "CcBrass", Glow = "WarmGlow", Ovals = "Cream",
		Silhouettes = "CcSilhouette",
	} },
	StatuePlinth = { { Stone = "CcGranite", Trim = "CcBrass", Plaque = "CcBrass", Text = "CcEngrave" } },
	BoardWide = { { Frame = "CcTimber", Screen = "CcPortrait", Cap = "Terracotta", Trim = "CcBrass", Glow = "WarmGlow" } },
	BoardTall = { { Frame = "CcTimber", Screen = "CcPortrait", Cap = "Terracotta", Trim = "CcBrass", Glow = "WarmGlow" } },
	SignHallOfFame = { { Board = "Terracotta", Text = "Cream", Glow = "WarmGlow" } },
	-- The Champions Walk (CampusWalk_01, campus stage 4a; ChampionsWalk.luau).
	ChampPodium = { { Base = "CcGranite", Steps = "CcStone", Bands = "Terracotta", Numbers = "CcBrass" } },
	ClassBoard = { {
		Posts = "CcStone", Frame = "CcTimber", Screen = "CcPortrait", Back = "CcStone", Cap = "Terracotta", Trim = "CcBrass",
		Glow = "WarmGlow",
	} },
	FloatBarbell = { {
		Bar = "CwGold", PlatesBig = "CwGoldDeep", PlatesMid = "CwGold", PlatesSmall = "CwGoldDeep", Collars = "CwGold",
	} },
	SinglePodium = { { Base = "CcGranite", Step = "CcStone", Band = "Terracotta", Brass = "CcBrass" } },
	-- The big Robux symbol over the MOST ROBUX SPENT board (RobuxSymbol_01, art/scripts/build_robux_symbol_01.py).
	RobuxSymbol = { { Ring = "CwGold", Core = "CwGold", Web = "CwGoldDeep" } },
	-- The Hercules Hold (HerculesHold_01; HerculesHold.luau). Colourway 2 = the rare NPC's bigger rig (user 2026-12-07:
	-- "maybe it has more indicators that its special ... chalk on the floor, or chains ... bigger and has the spotlight").
	HerculesPillar = { { Stone = "HhMarble", Eye = "Silver", Bracket = "Charcoal" },
		{ Stone = "HhMarbleDark", Eye = "CcBrass", Bracket = "CcBrass" } },
	HerculesBase = { { Deck = "Oak", Steel = "Charcoal", Mat = "Black", Sandbags = "Kraft" },
		{ Deck = "Coffee", Steel = "CcBrass", Mat = "Black", Sandbags = "Forest" } },
	HerculesHandle = { { Steel = "Silver", Grip = "Black" }, { Steel = "CcBrass", Grip = "Black" } },
	HerculesChain = { { Steel = "Silver" }, { Steel = "CcBrass" } },
	HerculesChainPile = { { Steel = "Silver" }, { Steel = "CcBrass" } },
	HerculesChalk = { { Chalk = "HhChalk" } },
	HerculesSpot = { { Stand = "Black", Head = "Black", Lamp = "GlowWhite" } },
	-- The strongman beach filler (StrongmanBeach_01, art/scripts/build_strongman_beach_01.py; StrongmanBeach.luau).
	-- Every item in several colourways (props in many colours, never only red and black).
	AxleBar = {
		{ Shaft = "Silver", Collars = "Black", Sleeves = "Silver", Caps = "Black" },
		{ Shaft = "Charcoal", Collars = "Orange", Sleeves = "Silver", Caps = "Orange" },
		{ Shaft = "Silver", Collars = "Teal", Sleeves = "Silver", Caps = "Teal" },
	},
	AxlePlate = {
		{ Rubber = "Black", Hub = "Silver", Text = "White" },
		{ Rubber = "Blue", Hub = "Silver", Text = "White" },
		{ Rubber = "Yellow", Hub = "Silver", Text = "Black" },
		{ Rubber = "Green", Hub = "Silver", Text = "Black" },
		{ Rubber = "Red", Hub = "Silver", Text = "White" },
	},
	Keg = {
		{ Body = "KitStainless", Chimes = "KitStainless", Valve = "Charcoal", Band = "Teal", Text = "White" },
		{ Body = "KitStainless", Chimes = "KitStainless", Valve = "Charcoal", Band = "Orange", Text = "Black" },
		{ Body = "KitStainless", Chimes = "KitStainless", Valve = "Charcoal", Band = "Purple", Text = "White" },
		{ Body = "Slate", Chimes = "KitStainless", Valve = "Black", Band = "Yellow", Text = "Black" },
	},
	SandbagSmall = {
		{ Body = "KitBurlap", Strap = "Black", Text = "Black" },
		{ Body = "Forest", Strap = "Black", Text = "White" },
		{ Body = "Coral", Strap = "Charcoal", Text = "White" },
		{ Body = "Sky", Strap = "Navy", Text = "Navy" },
	},
	SandbagLarge = {
		{ Body = "Terracotta", Seam = "Chocolate", Text = "White" },
		{ Body = "KitBurlap", Seam = "Chocolate", Text = "Black" },
		{ Body = "Navy", Seam = "Black", Text = "Yellow" },
		{ Body = "Sage", Seam = "Charcoal", Text = "Black" },
	},
	DuckWalk = {
		{ Frame = "Charcoal", Handle = "Black", Horns = "Silver", Plates = "Black" },
		{ Frame = "Orange", Handle = "Black", Horns = "Silver", Plates = "Charcoal" },
		{ Frame = "Purple", Handle = "Black", Horns = "Silver", Plates = "Black" },
	},
	BigTyre = {
		{ Rubber = "Black", Text = "Yellow" },
		{ Rubber = "Black", Text = "White" },
		{ Rubber = "Charcoal", Text = "Orange" },
	},
	Sled = {
		{ Base = "Charcoal", Post = "Orange", Grip = "Black", Horn = "Silver", Ring = "Silver" },
		{ Base = "Black", Post = "Yellow", Grip = "Black", Horn = "Silver", Ring = "Silver" },
		{ Base = "Navy", Post = "LightGrey", Grip = "Black", Horn = "Silver", Ring = "Silver" },
	},
	FrameCarry = {
		{ Frame = "Black", Handles = "Silver" },
		{ Frame = "Red", Handles = "Silver" },
		{ Frame = "Teal", Handles = "Black" },
	},
	SilverDollarFrame = {
		{ Frame = "Navy", Saddles = "Yellow", Bar = "Silver", Sleeves = "Silver", Collars = "Black" },
		{ Frame = "Black", Saddles = "Red", Bar = "Silver", Sleeves = "Silver", Collars = "Black" },
		{ Frame = "Forest", Saddles = "Cream", Bar = "Silver", Sleeves = "Silver", Collars = "Black" },
	},
	PullHarness = {
		{ Belt = "Black", Pad = "Red", Straps = "Charcoal", Ring = "Silver", Rope = "KitRope" },
		{ Belt = "Navy", Pad = "Yellow", Straps = "Navy", Ring = "Silver", Rope = "KitRope" },
		{ Belt = "Black", Pad = "Teal", Straps = "Black", Ring = "Silver", Rope = "Cream" },
	},
	LoadingPlatform = {
		{ Base = "Navy", Top = "Charcoal", Fascia = "Yellow", Text = "Navy", Bumpers = "Black" },
		{ Base = "Oak", Top = "Black", Fascia = "Teal", Text = "White", Bumpers = "Black" },
		{ Base = "Charcoal", Top = "MatGrey", Fascia = "Orange", Text = "Black", Bumpers = "Black" },
	},
	Cone = {
		{ Base = "Black", Body = "Orange", Band = "White" },
		{ Base = "Black", Body = "Yellow", Band = "Black" },
		{ Base = "Charcoal", Body = "Lime", Band = "White" },
	},
	LaneMarker = {
		{ Strip = "Charcoal", Dashes = "Yellow" },
		{ Strip = "White", Dashes = "Blue" },
		{ Strip = "Navy", Dashes = "White" },
	},
	DistanceMarker = {
		{ Boards = "White", Hinge = "Charcoal", Screen = "SuiteDark" },
		{ Boards = "Yellow", Hinge = "Black", Screen = "SuiteDark" },
		{ Boards = "Orange", Hinge = "Black", Screen = "SuiteDark" },
	},
	Barrier = {
		{ Frame = "Silver", Bars = "Silver", Feet = "Charcoal", Panel = "Navy", Text = "Yellow" },
		{ Frame = "Silver", Bars = "Silver", Feet = "Charcoal", Panel = "Yellow", Text = "Navy" },
		{ Frame = "White", Bars = "White", Feet = "Charcoal", Panel = "Teal", Text = "White" },
		{ Frame = "Orange", Bars = "Orange", Feet = "Black", Panel = "Charcoal", Text = "Orange" },
	},
	TimerDisplay = {
		{ Base = "Black", Stand = "Silver", Box = "Navy", Screen = "SuiteDark" },
		{ Base = "Charcoal", Stand = "Silver", Box = "Black", Screen = "SuiteDark" },
		{ Base = "Charcoal", Stand = "Black", Box = "Orange", Screen = "SuiteDark" },
	},
	MegaphoneTable = {
		{ Top = "White", Legs = "Charcoal", Horn = "White", Handle = "Red" },
		{ Top = "Charcoal", Legs = "Silver", Horn = "Yellow", Handle = "Black" },
		{ Top = "Sky", Legs = "Charcoal", Horn = "White", Handle = "Navy" },
	},
	AwardsTable = {
		{ Cloth = "Navy", Runner = "Yellow", Bases = "Black", TrophyGold = "CwGold", TrophySilver = "Silver", TrophyBronze = "Bronze" },
		{ Cloth = "White", Runner = "Teal", Bases = "Chocolate", TrophyGold = "CwGold", TrophySilver = "Silver", TrophyBronze = "Bronze" },
		{ Cloth = "Charcoal", Runner = "Orange", Bases = "Black", TrophyGold = "CwGold", TrophySilver = "Silver", TrophyBronze = "Bronze" },
	},
	StartFinishSign = {
		{ Posts = "Silver", Bases = "Orange", Banner = "Navy", Screen = "SuiteDark" },
		{ Posts = "White", Bases = "Blue", Banner = "Yellow", Screen = "SuiteDark" },
		{ Posts = "Charcoal", Bases = "Teal", Banner = "White", Screen = "SuiteDark" },
	},
	JudgeStand = {
		{ Deck = "Oak", Frame = "Charcoal", Steps = "Oak", Rail = "Silver", Skirt = "Teal", Chair = "Black" },
		{ Deck = "Charcoal", Frame = "White", Steps = "Charcoal", Rail = "Silver", Skirt = "Navy", Chair = "Red" },
		{ Deck = "WcMaple", Frame = "Navy", Steps = "WcMaple", Rail = "Silver", Skirt = "Yellow", Chair = "Navy" },
	},
	Scoreboard = {
		{ Posts = "Charcoal", Cabinet = "Navy", Screen = "SuiteDark", Cap = "Yellow", Text = "Navy" },
		{ Posts = "Silver", Cabinet = "Black", Screen = "SuiteDark", Cap = "Teal", Text = "White" },
		{ Posts = "White", Cabinet = "Charcoal", Screen = "SuiteDark", Cap = "Orange", Text = "Black" },
	},
	EventBoard = {
		{ Legs = "Oak", Board = "White", Ledge = "Oak", Screen = "SuiteDark" },
		{ Legs = "Black", Board = "Yellow", Ledge = "Black", Screen = "SuiteDark" },
		{ Legs = "Chocolate", Board = "Cream", Ledge = "Chocolate", Screen = "SuiteDark" },
	},
	SponsorBanner = {
		{ Fence = "Silver", Feet = "Charcoal", Banner = "Yellow", Screen = "SuiteDark" },
		{ Fence = "Silver", Feet = "Black", Banner = "Navy", Screen = "SuiteDark" },
		{ Fence = "Silver", Feet = "Charcoal", Banner = "Teal", Screen = "SuiteDark" },
		{ Fence = "Silver", Feet = "Black", Banner = "White", Screen = "SuiteDark" },
	},
	StrongmanArch = {
		{ Truss = "Silver", Base = "Charcoal", Banner = "Navy", Screen = "SuiteDark", SideBanners = "Yellow", Text = "Navy" },
		{ Truss = "Black", Base = "Charcoal", Banner = "Orange", Screen = "SuiteDark", SideBanners = "Charcoal", Text = "Orange" },
		{ Truss = "Silver", Base = "Charcoal", Banner = "Teal", Screen = "SuiteDark", SideBanners = "White", Text = "Teal" },
	},
	BeachFlag = {
		{ Pole = "Silver", Base = "Charcoal", Flag = "Teal", Text = "White" },
		{ Pole = "Silver", Base = "Charcoal", Flag = "Yellow", Text = "Navy" },
		{ Pole = "Silver", Base = "Charcoal", Flag = "Coral", Text = "White" },
		{ Pole = "Silver", Base = "Charcoal", Flag = "Navy", Text = "Yellow" },
	},
	CanopyTent = {
		{ Frame = "Silver", Roof = "Teal", Valance = "Teal", Text = "White" },
		{ Frame = "Silver", Roof = "White", Valance = "Navy", Text = "White" },
		{ Frame = "Charcoal", Roof = "Yellow", Valance = "Yellow", Text = "Navy" },
		{ Frame = "Silver", Roof = "Coral", Valance = "White", Text = "Coral" },
	},
	LightPole = {
		{ Base = "Yellow", Wheels = "Black", Legs = "Charcoal", Mast = "Silver", Head = "Charcoal", Lamp = "GlowWhite" },
		{ Base = "Orange", Wheels = "Black", Legs = "Charcoal", Mast = "Silver", Head = "Charcoal", Lamp = "GlowWhite" },
		{ Base = "White", Wheels = "Black", Legs = "Charcoal", Mast = "Silver", Head = "Black", Lamp = "WarmGlow" },
	},
	FirstAidTent = {
		{ Walls = "White", Roof = "White", Cross = "Red", Door = "LightGrey", Poles = "Silver" },
		{ Walls = "Cream", Roof = "White", Cross = "Red", Door = "White", Poles = "Silver" },
	},
	PortableRestroom = {
		{ Shell = "Sky", Base = "Charcoal", Roof = "White", Door = "Blue", Vent = "Charcoal", Latch = "Red" },
		{ Shell = "Forest", Base = "Charcoal", Roof = "Cream", Door = "Forest", Vent = "Charcoal", Latch = "Red" },
		{ Shell = "Orange", Base = "Charcoal", Roof = "White", Door = "Orange", Vent = "Charcoal", Latch = "Red" },
	},
	FoldingTable = {
		{ Top = "White", Legs = "Charcoal" },
		{ Top = "LightGrey", Legs = "Black" },
		{ Top = "Oak", Legs = "Charcoal" },
		{ Top = "Sky", Legs = "Silver" },
	},
	FoldingChair = {
		{ Seat = "Navy", Frame = "Silver" },
		{ Seat = "Teal", Frame = "Charcoal" },
		{ Seat = "Coral", Frame = "Silver" },
		{ Seat = "Charcoal", Frame = "Black" },
		{ Seat = "White", Frame = "Silver" },
	},
	Speaker = {
		{ Stand = "Black", Cabinet = "Charcoal", Grille = "Black", Handle = "Black" },
		{ Stand = "Black", Cabinet = "Navy", Grille = "Charcoal", Handle = "Black" },
		{ Stand = "Silver", Cabinet = "White", Grille = "Charcoal", Handle = "Charcoal" },
	},
	Generator = {
		{ Body = "Yellow", Frame = "Black", Wheels = "Black", Panel = "Charcoal", Controls = "Red" },
		{ Body = "Orange", Frame = "Black", Wheels = "Black", Panel = "Charcoal", Controls = "Black" },
		{ Body = "Forest", Frame = "Charcoal", Wheels = "Black", Panel = "Black", Controls = "Yellow" },
	},
	RopePost = {
		{ Base = "Charcoal", Pole = "Silver", Cap = "Silver", Rope = "KitRope" },
		{ Base = "Black", Pole = "Brass", Cap = "Brass", Rope = "Navy" },
		{ Base = "Charcoal", Pole = "White", Cap = "White", Rope = "Red" },
		{ Base = "Charcoal", Pole = "Silver", Cap = "Silver", Rope = "Teal" },
	},
	StorageBin = {
		{ Body = "Charcoal", Lid = "Yellow", Clips = "Black" },
		{ Body = "Blue", Lid = "Blue", Clips = "Yellow" },
		{ Body = "Forest", Lid = "Charcoal", Clips = "Orange" },
		{ Body = "LightGrey", Lid = "Red", Clips = "Charcoal" },
	},
	TrashBin = {
		{ Body = "Forest", Band = "Sage", Lid = "Charcoal", Flap = "Black" },
		{ Body = "Charcoal", Band = "Yellow", Lid = "Black", Flap = "Black" },
		{ Body = "Terracotta", Band = "Cream", Lid = "Charcoal", Flap = "Black" },
	},
	RecycleBin = {
		{ Body = "Blue", Lid = "Navy", Slot = "Black", Band = "White", Symbol = "White" },
		{ Body = "Green", Lid = "Forest", Slot = "Black", Band = "White", Symbol = "White" },
		{ Body = "Sky", Lid = "Blue", Slot = "Black", Band = "Navy", Symbol = "Navy" },
	},
	CoolerStation = {
		{ Top = "White", Legs = "Charcoal", CoolerA = "Red", CoolerB = "Blue", Lids = "White", Jug = "Orange", Spigot = "White" },
		{ Top = "Oak", Legs = "Charcoal", CoolerA = "Teal", CoolerB = "Yellow", Lids = "White", Jug = "Green", Spigot = "White" },
		{ Top = "LightGrey", Legs = "Black", CoolerA = "Navy", CoolerB = "Coral", Lids = "White", Jug = "Orange", Spigot = "Black" },
	},
	BoardwalkPlank = {
		{ Planks = "CcTimber", Joists = "Chocolate" },
		{ Planks = "Kraft", Joists = "Chocolate" },
		{ Planks = "WcMaple", Joists = "Chocolate" },
		{ Planks = "Granite", Joists = "Charcoal" },
	},
	UtilityCart = {
		{ Body = "White", Seat = "Charcoal", Bed = "Charcoal", Roof = "Teal", Posts = "Black", Wheels = "Black", Hubs = "Silver", Lights = "GlowWhite" },
		{ Body = "Forest", Seat = "Cream", Bed = "Black", Roof = "Cream", Posts = "Black", Wheels = "Black", Hubs = "Silver", Lights = "GlowWhite" },
		{ Body = "Red", Seat = "Black", Bed = "Charcoal", Roof = "White", Posts = "Black", Wheels = "Black", Hubs = "Silver", Lights = "WarmGlow" },
		{ Body = "Sky", Seat = "White", Bed = "Navy", Roof = "White", Posts = "Charcoal", Wheels = "Black", Hubs = "Silver", Lights = "GlowWhite" },
	},
	Trailer = {
		{ Body = "White", Trim = "Silver", Doors = "White", Wheels = "Black", Hubs = "Silver", Tongue = "Charcoal", Lights = "RedGlow", Text = "Navy" },
		{ Body = "Navy", Trim = "Silver", Doors = "Navy", Wheels = "Black", Hubs = "Silver", Tongue = "Charcoal", Lights = "RedGlow", Text = "Yellow" },
		{ Body = "Charcoal", Trim = "Silver", Doors = "Charcoal", Wheels = "Black", Hubs = "Silver", Tongue = "Black", Lights = "RedGlow", Text = "Orange" },
	},
	-- The gym's new outside (GymExterior). The skylights and the ridge lantern stay see-through (Glass).
	GymSkin = { {
		Plinth = "GePlinth", Panels = "GePanel", Glass = "GeGlass", Window = "GeWindowGlass", Led = "GeLed", Fins = "GeFin",
		Gable = "GeGlass", GableSeams = "GeFin",
	} },
	GymEntry = { {
		Portal = "GeFin", Curtain = "GeCurtainGlass", Mullions = "GeFin", Canopy = "GePanel", CanopyGlow = "WarmGlow",
		Soffit = "GeTimber", FinGlow = "WarmGlow", Fin = "GeStone", Letters = "WarmGlow",
	} },
	GymRoof = { {
		Skin = "GeRoof", Seams = "GeFin", Glass = "Glass", Lantern = "GeFin", LanternGlass = "Glass", Fascia = "GePanel",
		FasciaGlow = "GeLed",
	} },
} :: { [string]: { { [string]: string } } }
-- The Hall of Fame wall's 12 portraits (dark panels the game draws on) and their 12 brass name plaques.
for k = 1, 12 do
	StarterGymConfig.PropColourways.HallOfFame[1]["Portrait" .. k] = "CcPortrait"
	StarterGymConfig.PropColourways.HallOfFame[1]["Plaque" .. k] = "CcBrass"
end

-- `variant` names one of the MaterialVariants below; `material` must then be that variant's base material.
export type Look = { material: Enum.Material, color: Color3, transparency: number?, reflectance: number?, variant: string? }

--[[
	Textured materials (2026-10-25): free CC0 maps from ambientCG and Poly Haven,
	prepared with the Roblox Maps kit and uploaded as images owned by the
	game's group (art/scripts/upload_group_images.py; sources, licences and ids
	in art/materials/materials.json). Game scripts may not create
	MaterialVariants, so Rojo does: default.project.json has one
	MaterialService.<name> MaterialVariant per entry below, with the same
	values. KEEP THE TWO IN STEP (the verify script compares them). A part
	whose variant is missing just shows its plain base material.
]]
export type MaterialVariantSpec = {
	base: Enum.Material,
	studsPerTile: number,
	color: string,
	normal: string?, -- (Campus_Bark has a colour map only)
	roughness: string?,
}
StarterGymConfig.MaterialVariants = {
	Suit_RoughCanvas = { -- own work (art/scripts/make_suit_canvas.py): the rare suits' rough canvas, tinted by the part's colour
		base = Enum.Material.Fabric,
		studsPerTile = 1.2,
		color = "rbxassetid://77913741997628",
		normal = "rbxassetid://126714973613895",
		roughness = "rbxassetid://72577262654714",
	},
	SBar_DarkWoodFloor = { -- ambientCG WoodFloor064
		base = Enum.Material.WoodPlanks,
		studsPerTile = 9,
		color = "rbxassetid://116853125392813",
		normal = "rbxassetid://131023733106403",
		roughness = "rbxassetid://99877885379174",
	},
	SBar_CreamWallTiles = { -- Poly Haven long_white_tiles
		base = Enum.Material.CeramicTiles,
		studsPerTile = 6,
		color = "rbxassetid://87087652044414",
		normal = "rbxassetid://78705441173025",
		roughness = "rbxassetid://136168219104020",
	},
	SBar_BlackMarble = { -- ambientCG Marble006
		base = Enum.Material.Marble,
		studsPerTile = 8,
		color = "rbxassetid://134658265297491",
		normal = "rbxassetid://81687991928406",
		roughness = "rbxassetid://85154963086209",
	},
	SBar_DarkPlanks = { -- ambientCG Planks037A
		base = Enum.Material.Wood,
		studsPerTile = 6,
		color = "rbxassetid://78285911641083",
		normal = "rbxassetid://77687587802341",
		roughness = "rbxassetid://134955031392788",
	},
	-- Lockers, Cafe and Staff Room (2026-10-25, picked by the user from a preview sheet).
	Lockers_DarkGridTiles = { -- ambientcg Tiles108
		base = Enum.Material.CeramicTiles,
		studsPerTile = 14,
		color = "rbxassetid://82594454999235",
		normal = "rbxassetid://101853108914550",
		roughness = "rbxassetid://74507281506922",
	},
	Lockers_OakSlats = { -- polyhaven oak_veneer_02
		base = Enum.Material.Wood,
		studsPerTile = 8,
		color = "rbxassetid://89603927198995",
		normal = "rbxassetid://128274853236069",
		roughness = "rbxassetid://87590195110822",
	},
	Lockers_GreenPennyTiles = { -- ambientcg Tiles126
		base = Enum.Material.CeramicTiles,
		studsPerTile = 6,
		color = "rbxassetid://87108536379404",
		normal = "rbxassetid://85589153419592",
		roughness = "rbxassetid://110819419280798",
	},
	Cafe_Herringbone = { -- polyhaven herringbone_parquet
		base = Enum.Material.WoodPlanks,
		studsPerTile = 10,
		color = "rbxassetid://117332819213723",
		normal = "rbxassetid://90927464344679",
		roughness = "rbxassetid://131534083397873",
	},
	Cafe_RedBrick = { -- polyhaven red_brick_03
		base = Enum.Material.Brick,
		studsPerTile = 6,
		color = "rbxassetid://117468038485514",
		normal = "rbxassetid://102691661534276",
		roughness = "rbxassetid://86141807694480",
	},
	Cafe_GreenTiles = { -- ambientcg Tiles032
		base = Enum.Material.CeramicTiles,
		studsPerTile = 5,
		color = "rbxassetid://124067811087466",
		normal = "rbxassetid://91163032168998",
		roughness = "rbxassetid://105784961345502",
	},
	Cafe_WhiteMarble = { -- ambientcg Marble021
		base = Enum.Material.Marble,
		studsPerTile = 10,
		color = "rbxassetid://112174899086953",
		normal = "rbxassetid://98757688022461",
		roughness = "rbxassetid://79859733110735",
	},
	Staff_Laminate = { -- polyhaven laminate_floor_03
		base = Enum.Material.WoodPlanks,
		studsPerTile = 10,
		color = "rbxassetid://71311120498653",
		normal = "rbxassetid://104370922500764",
		roughness = "rbxassetid://74679013768559",
	},
	Staff_WoodWorktop = { -- ambientcg Wood049
		base = Enum.Material.Wood,
		studsPerTile = 6,
		color = "rbxassetid://121763820794578",
		normal = "rbxassetid://111180060671694",
		roughness = "rbxassetid://104817297102607",
	},
	Staff_Cork = { -- ambientcg Cork002
		base = Enum.Material.Cardboard,
		studsPerTile = 6,
		color = "rbxassetid://116250822379910",
		normal = "rbxassetid://138250345893095",
		roughness = "rbxassetid://108333057618621",
	},
	-- Showers, Recovery and Massage (2026-10-26, picked by the user from a preview board).
	Showers_BlueMosaic = { -- ambientcg Tiles035
		base = Enum.Material.CeramicTiles,
		studsPerTile = 5,
		color = "rbxassetid://79063036119056",
		normal = "rbxassetid://118506027233058",
		roughness = "rbxassetid://136996293743606",
	},
	Showers_MarbleBrick = { -- ambientcg Tiles010
		base = Enum.Material.CeramicTiles,
		studsPerTile = 5,
		color = "rbxassetid://113634510763149",
		normal = "rbxassetid://88969744448400",
		roughness = "rbxassetid://92946355183459",
	},
	Showers_Terrazzo = { -- ambientcg Terrazzo018
		base = Enum.Material.Marble,
		studsPerTile = 8,
		color = "rbxassetid://120098259872294",
		normal = "rbxassetid://93489427314386",
		roughness = "rbxassetid://123968892636231",
	},
	Recovery_Rubber = { -- ambientcg Rubber004
		base = Enum.Material.Rubber,
		studsPerTile = 10,
		color = "rbxassetid://72558321603795",
		normal = "rbxassetid://110859541932271",
		roughness = "rbxassetid://94838493037491",
	},
	Recovery_MicroCement = { -- ambientcg Concrete048
		base = Enum.Material.Concrete,
		studsPerTile = 14,
		color = "rbxassetid://79376788124469",
		normal = "rbxassetid://134234346592830",
		roughness = "rbxassetid://111992267111245",
	},
	Massage_LightWood = { -- ambientcg WoodFloor051
		base = Enum.Material.WoodPlanks,
		studsPerTile = 10,
		color = "rbxassetid://72532828654279",
		normal = "rbxassetid://79403708872298",
		roughness = "rbxassetid://118527570413370",
	},
	Massage_StoneWall = { -- polyhaven japanese_stone_wall
		base = Enum.Material.Slate,
		studsPerTile = 12,
		color = "rbxassetid://124186023288911",
		normal = "rbxassetid://78046982833492",
		roughness = "rbxassetid://112502857619364",
	},
	Massage_Limewash = { -- polyhaven painted_plaster_wall
		base = Enum.Material.Plaster,
		studsPerTile = 12,
		color = "rbxassetid://105884708597781",
		normal = "rbxassetid://80941039028506",
		roughness = "rbxassetid://128584025842739",
	},
	-- Themed room fronts, batch 1 (2026-10-26).
	Strongman_Timber = { -- polyhaven weathered_brown_planks
		base = Enum.Material.WoodPlanks,
		studsPerTile = 10,
		color = "rbxassetid://115601618684425",
		normal = "rbxassetid://89422451719522",
		roughness = "rbxassetid://118545744197354",
	},
	Strongman_SteelPlates = { -- ambientCG MetalPlates013
		base = Enum.Material.Metal,
		studsPerTile = 8,
		color = "rbxassetid://109321439128150",
		normal = "rbxassetid://86451185616305",
		roughness = "rbxassetid://130651176889490",
	},
	Dumbbells_DiamondPlate = { -- ambientCG DiamondPlate008A
		base = Enum.Material.DiamondPlate,
		studsPerTile = 6,
		color = "rbxassetid://103167934441698",
		normal = "rbxassetid://84895998611329",
		roughness = "rbxassetid://101546373474764",
	},
	Cardio_Track = { -- polyhaven rubberized_track
		base = Enum.Material.Rubber,
		studsPerTile = 10,
		color = "rbxassetid://115211432323838",
		normal = "rbxassetid://97991264023733",
		roughness = "rbxassetid://135222975761483",
	},
	-- The Strongman Shed (2026-10-26).
	Shed_CorrugatedSteel = { -- ambientCG CorrugatedSteel005
		base = Enum.Material.Metal,
		studsPerTile = 8,
		color = "rbxassetid://78063520458469",
		normal = "rbxassetid://108554226634224",
		roughness = "rbxassetid://110330213785139",
	},
	Shed_Shutter = { -- polyhaven painted_metal_shutter
		base = Enum.Material.Metal,
		studsPerTile = 6,
		color = "rbxassetid://121529721433172",
		normal = "rbxassetid://119842376730446",
		roughness = "rbxassetid://75579880290713",
	},
	-- Themed room fronts, batch 2a (2026-10-26, picked by the user from a preview board).
	Office_Walnut = { -- polyhaven walnut_veneer_02
		base = Enum.Material.Wood,
		studsPerTile = 8,
		color = "rbxassetid://94298329377256",
		normal = "rbxassetid://120418570645120",
		roughness = "rbxassetid://128706919134224",
	},
	Machines_SteelPanels = { -- ambientCG MetalPlates001
		base = Enum.Material.Metal,
		studsPerTile = 10,
		color = "rbxassetid://120663242806268",
		normal = "rbxassetid://77095484702474",
		roughness = "rbxassetid://122670398560555",
	},
	Index_Tiles = { -- ambientCG Tiles107
		base = Enum.Material.CeramicTiles,
		studsPerTile = 6,
		color = "rbxassetid://84345694547823",
		normal = "rbxassetid://125733647653307",
		roughness = "rbxassetid://72505428069044",
	},
	Storage_Corrugated = { -- ambientCG CorrugatedSteel006A
		base = Enum.Material.Metal,
		studsPerTile = 8,
		color = "rbxassetid://95672327931285",
		normal = "rbxassetid://90858943002731",
		roughness = "rbxassetid://108191610762847",
	},
	-- Themed room fronts, batch 2b (2026-10-26, picked by the user from a preview board).
	Classroom_Chalkboard = { -- ambientCG Plaster001
		base = Enum.Material.Plaster,
		studsPerTile = 10,
		color = "rbxassetid://112307825250984",
		normal = "rbxassetid://127097939765707",
		roughness = "rbxassetid://103438640351702",
	},
	Media_Foam = { -- ambientCG AcousticFoam003 (colour map lightened so tints show)
		base = Enum.Material.Fabric,
		studsPerTile = 4,
		color = "rbxassetid://122357090322313",
		normal = "rbxassetid://75000682808290",
		roughness = "rbxassetid://128022995157349",
	},
	Media_Felt = { -- ambientCG Fabric030
		base = Enum.Material.Fabric,
		studsPerTile = 8,
		color = "rbxassetid://116386534932599",
		normal = "rbxassetid://81250484802635",
		roughness = "rbxassetid://123834114511186",
	},
	Coaches_Panels = { -- polyhaven white_planks_clean
		base = Enum.Material.WoodPlanks,
		studsPerTile = 8,
		color = "rbxassetid://97890308702102",
		normal = "rbxassetid://125195452589850",
		roughness = "rbxassetid://130902670264775",
	},
	-- The main hall's clean realistic finish (2026-12-02, GAME_DESIGN §44.1; prep script in materials.json). Sizes at
	-- the game's 0.225 m per stud: 1 m rubber tiles (4 x 4 per map = 18 studs), ~7.5 cm brick courses, deck ribs.
	-- Uploaded 2026-12-02 on the user's OK ("Yes, upload them").
	Hall_RubberTiles = { -- polyhaven rubber_tiles (re-tinted charcoal, tile tones, cavity shade)
		base = Enum.Material.Rubber,
		studsPerTile = 18,
		color = "rbxassetid://117307674349453",
		normal = "rbxassetid://103985681822974",
		roughness = "rbxassetid://114916132461300",
	},
	Hall_OakPlatform = { -- polyhaven wood_floor: the lifting platforms' oak centres
		base = Enum.Material.WoodPlanks,
		studsPerTile = 5,
		color = "rbxassetid://107054380985298",
		normal = "rbxassetid://118915966469635",
		roughness = "rbxassetid://104307488114518",
	},
	Hall_PaintedBrick = { -- ambientCG PaintedBricks004 (re-tinted neutral: the part's Color paints it)
		base = Enum.Material.Brick,
		studsPerTile = 4,
		color = "rbxassetid://140410400658833",
		normal = "rbxassetid://110074460609627",
		roughness = "rbxassetid://103658647912635",
	},
	-- ambientCG CorrugatedSteel007A: the roof deck seen from below. Its own colour map (128621397159487, unused)
	-- looked stained in Studio (cloudy blotches, 2026-12-02); this one is flat light grey with soft rib shading
	-- (prep_deck_clean.py; uploaded on the user's OK). A variant needs a colour map or Roblox will not load it.
	-- The lobby (realistic world area 2, 2026-12-02): uploaded on the user's OK ("Upload terrazzo").
	-- Outside (realistic world area 3, 2026-12-02): uploaded on the user's OK ("Yes, upload it").
	-- The ground for release (user: "Light concrete"): ambientCG Concrete034 lightened, with our own slab joints
	-- (prep_light_concrete.py): 2 x 2 slabs per map, 1.2 m slabs.
	Ground_LightConcrete = {
		base = Enum.Material.Concrete,
		studsPerTile = 10.6,
		color = "rbxassetid://75080947429726",
		normal = "rbxassetid://138972833494029",
		roughness = "rbxassetid://102063191097442",
	},
	-- UNUSED since 2026-12-02 (user: "I dont like ths stone pavement"); kept so Studio's MaterialService has no
	-- leftover variant. Was the first outdoor ground.
	Ground_StonePaving = { -- polyhaven large_grey_tiles: stone paving slabs
		base = Enum.Material.Slate,
		studsPerTile = 8,
		color = "rbxassetid://103539754925714",
		normal = "rbxassetid://80227127469191",
		roughness = "rbxassetid://138959333983976",
	},
	-- The campus trees' bark (2026-12-02, our own drawing: art/scripts/make_foliage_textures.py). On the trees'
	-- MeshParts it follows their UVs (one picture every 7 studs up the trunk).
	Campus_Bark = {
		base = Enum.Material.Wood,
		studsPerTile = 7,
		color = "rbxassetid://126558802310522",
	},
	Lobby_Terrazzo = { -- ambientCG Terrazzo013: light terrazzo with fine flecks
		base = Enum.Material.Marble,
		studsPerTile = 5,
		color = "rbxassetid://76386114696702",
		normal = "rbxassetid://119362193390243",
		roughness = "rbxassetid://72858686429214",
	},
	Hall_CorrugatedDeck = {
		base = Enum.Material.Metal,
		studsPerTile = 4,
		color = "rbxassetid://96934032974366",
		normal = "rbxassetid://80561351615450",
		roughness = "rbxassetid://105326952054803",
	},
} :: { [string]: MaterialVariantSpec }

-- The Classroom front's chalk drawings (transparent PNGs drawn by art/scripts/draw_chalk_lessons.py, uploaded
-- as group images, user-approved 2026-10-26), left to right on the chalkboard.
StarterGymConfig.ChalkLessons = {
	"rbxassetid://82768532927795", -- TECHNIQUE 101: the big three
	"rbxassetid://105865566921970", -- squat
	"rbxassetid://109475773438357", -- bench
	"rbxassetid://78602138170847", -- deadlift
}

-- Bright and clean, black rubber under the racks (References/Visual Style).
StarterGymConfig.Looks = {
	GymFloor = { material = Enum.Material.Rubber, color = Color3.fromRGB(30, 30, 32) },
	-- Light terrazzo since 2026-12-02 (was plain grey concrete; LobbyFinish dresses the rest of the lobby).
	LobbyFloor = { material = Enum.Material.Marble, color = Color3.fromRGB(255, 255, 255), variant = "Lobby_Terrazzo" },
	-- The wood panelling behind the reception desk: the Office front's walnut (already uploaded). The Lockers' oak
	-- was tried first and read as plain beige paint in Studio (2026-12-02).
	LobbyWood = { material = Enum.Material.Wood, color = Color3.fromRGB(255, 255, 255), variant = "Office_Walnut" },
	-- The entrance mat: dark grey rubber (the platforms' black read as a hole in the light terrazzo).
	EntranceMat = { material = Enum.Material.Rubber, color = Color3.fromRGB(235, 235, 235), variant = "Recovery_Rubber" },
	-- Outside (OutdoorFinish, 2026-12-02): the ground's light concrete paving, the gym's red brick outer walls (the Cafe's
	-- brick map) above the hall's charcoal band, and lawns in Roblox's own Grass inside light concrete kerbs.
	-- (228, 226, 220: at white it was glary and bluish in full sun, Studio 2026-12-02.)
	GroundPaving = { material = Enum.Material.Concrete, color = Color3.fromRGB(228, 226, 220), variant = "Ground_LightConcrete" },
	ExteriorBrick = { material = Enum.Material.Brick, color = Color3.fromRGB(255, 255, 255), variant = "Cafe_RedBrick" },
	Lawn = { material = Enum.Material.Grass, color = Color3.fromRGB(86, 128, 58) },
	-- The Central Plaza's brick paving (the Cafe's brick map, laid flat), a little muted so it isn't a red sheet.
	PlazaBrick = { material = Enum.Material.Brick, color = Color3.fromRGB(255, 232, 216), variant = "Cafe_RedBrick" },
	-- Campus master plan v2 (2026-12-02): the rest of the one ground system, all Roblox's own materials (no uploads).
	ForecourtSlab = { material = Enum.Material.Pavement, color = Color3.fromRGB(214, 210, 202) }, -- big entrance slabs
	PathEdging = { material = Enum.Material.Concrete, color = Color3.fromRGB(150, 148, 142) }, -- path kerbs
	Asphalt = { material = Enum.Material.Asphalt, color = Color3.fromRGB(64, 64, 68) },
	Sidewalk = { material = Enum.Material.Concrete, color = Color3.fromRGB(206, 204, 198), variant = "Ground_LightConcrete" },
	RoadPaint = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(236, 236, 230) },
	RoadPaintYellow = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(232, 196, 64) },
	Deck = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(170, 120, 76) },
	DeckPost = { material = Enum.Material.Wood, color = Color3.fromRGB(96, 70, 48) },
	YardRubber = { material = Enum.Material.Rubber, color = Color3.fromRGB(90, 90, 96), variant = "Recovery_Rubber" },
	Sand = { material = Enum.Material.Sand, color = Color3.fromRGB(226, 208, 164) },
	-- The coastal promenade round the island (campus master plan v4, 2026-12-03): warm stone between timber edges.
	PromenadeStone = { material = Enum.Material.Limestone, color = Color3.fromRGB(226, 214, 190) },
	PromenadeTimber = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(150, 116, 80) },
	RoomFloor = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(205, 205, 200) },
	WallPaint = { material = Enum.Material.Plaster, color = Color3.fromRGB(228, 228, 224) },
	WallBand = { material = Enum.Material.Concrete, color = Color3.fromRGB(62, 62, 66) },
	-- Not the Glass material: Roblox hides see-through things behind Glass,
	-- signs included, so the lobby's logos were invisible from outside
	-- (user, 2026-10-21). Clear plastic with a little shine instead.
	Glass = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(196, 218, 230), transparency = 0.7,
		reflectance = 0.15 },
	-- The pitched roof is seen from below in the hall, so it stays light (bright and clean). Since 2026-12-02 a
	-- corrugated steel deck (the whole roof: the same panels are the outside).
	HallRoof = { material = Enum.Material.Metal, color = Color3.fromRGB(236, 238, 242), variant = "Hall_CorrugatedDeck" },
	-- The main hall's finish (2026-12-02, HallFinish): rubber tile floor, painted brick on the plain walls facing
	-- the hall (light above a charcoal dado), oak-and-rubber lifting platforms under the racks.
	-- (Studio check 2026-12-02: at 205 the tiles read as light stone pavers; 120 reads as dark rubber.)
	HallFloor = { material = Enum.Material.Rubber, color = Color3.fromRGB(120, 120, 120), variant = "Hall_RubberTiles" },
	HallAisle = { material = Enum.Material.Rubber, color = Color3.fromRGB(165, 165, 165), variant = "Hall_RubberTiles" },
	HallWallBrick = { material = Enum.Material.Brick, color = Color3.fromRGB(244, 242, 238), variant = "Hall_PaintedBrick" },
	HallWallDado = { material = Enum.Material.Brick, color = Color3.fromRGB(70, 72, 78), variant = "Hall_PaintedBrick" },
	PlatformOak = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "Hall_OakPlatform" },
	PlatformRubber = { material = Enum.Material.Rubber, color = Color3.fromRGB(150, 150, 150), variant = "Recovery_Rubber" },
	Skylight = { material = Enum.Material.Glass, color = Color3.fromRGB(205, 228, 240), transparency = 0.55 },
	SteelBeam = { material = Enum.Material.Metal, color = Color3.fromRGB(38, 38, 42) },
	-- Glass steps: less see-through than the walls, so players can see where to step.
	StairGlass = { material = Enum.Material.Glass, color = Color3.fromRGB(200, 224, 236), transparency = 0.35 },
	-- Reception: a white desk, dark name signs with white letters, steel gates.
	DeskBody = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(242, 242, 240) },
	DeskWork = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(222, 222, 220) },
	DeskPlinth = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(28, 28, 30) },
	SignPanel = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(22, 22, 24) },
	Gadget = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(18, 18, 20) }, -- monitor, keyboard
	Stainless = { material = Enum.Material.Metal, color = Color3.fromRGB(200, 202, 206) },
	TurnstileBody = { material = Enum.Material.Metal, color = Color3.fromRGB(42, 42, 46) },
	Ceiling = { material = Enum.Material.Plaster, color = Color3.fromRGB(246, 246, 244) },
	GlowWhite = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 250, 240) },
	GlowGreen = { material = Enum.Material.Neon, color = Color3.fromRGB(60, 220, 110) },
	GlowRed = { material = Enum.Material.Neon, color = Color3.fromRGB(225, 40, 40) }, -- the door sensor while closed
	DoorFrame = { material = Enum.Material.Metal, color = Color3.fromRGB(52, 54, 58) }, -- the entrance doors' aluminium
	-- Room furniture (RoomProps, step 6).
	LockerBody = { material = Enum.Material.Metal, color = Color3.fromRGB(64, 70, 80) },
	Wood = { material = Enum.Material.Wood, color = Color3.fromRGB(190, 150, 104) },
	SaunaWood = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(178, 126, 78) },
	SaunaBench = { material = Enum.Material.Wood, color = Color3.fromRGB(214, 172, 118) }, -- lighter slats
	SaunaGlass = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(150, 108, 66), transparency = 0.45 },
	Tile = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(236, 238, 240) },
	Mat = { material = Enum.Material.Rubber, color = Color3.fromRGB(44, 44, 48) },
	Carpet = { material = Enum.Material.Fabric, color = Color3.fromRGB(150, 20, 28) }, -- the shop's red carpet
	Padding = { material = Enum.Material.Fabric, color = Color3.fromRGB(34, 34, 38) },
	PaddingBlue = { material = Enum.Material.Fabric, color = Color3.fromRGB(40, 78, 150) },
	Water = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(150, 205, 230), transparency = 0.25 },
	Cardboard = { material = Enum.Material.Cardboard, color = Color3.fromRGB(176, 136, 92) },
	Whiteboard = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(250, 250, 250) },
	-- (at 0.5 the indoor mirrors showed the sky's pink clouds, Studio 2026-12-27)
	Mirror = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(136, 152, 168), reflectance = 0.15 },
	Plant = { material = Enum.Material.Grass, color = Color3.fromRGB(70, 140, 62) },
	Stone = { material = Enum.Material.Slate, color = Color3.fromRGB(92, 92, 96) },
	GlowWarm = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 140, 60) },
	-- IPF plate colours (SignAccentColor is the 25 kg red).
	PlateRed = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(200, 32, 40) },
	PlateBlue = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(30, 72, 180) },
	PlateYellow = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(232, 190, 30) },
	PlateGreen = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(40, 150, 70) },
	ShirtBlack = { material = Enum.Material.Fabric, color = Color3.fromRGB(26, 26, 28) },
	ShirtWhite = { material = Enum.Material.Fabric, color = Color3.fromRGB(235, 235, 232) },
	ShirtRed = { material = Enum.Material.Fabric, color = Color3.fromRGB(190, 30, 38) },
	-- The supplement bar (2026-10-25): textured materials, white so the maps show their own colours.
	SBarFloor = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "SBar_DarkWoodFloor" },
	SBarTiles = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "SBar_CreamWallTiles" },
	SBarMarble = { material = Enum.Material.Marble, color = Color3.fromRGB(255, 255, 255), variant = "SBar_BlackMarble" },
	SBarPlanks = { material = Enum.Material.Wood, color = Color3.fromRGB(255, 255, 255), variant = "SBar_DarkPlanks" },
	SBarWall = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(34, 34, 38) }, -- charcoal side walls
	-- Lockers, Cafe and Staff Room (2026-10-25): textured the same way.
	LockersFloor = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "Lockers_DarkGridTiles" },
	LockersSlats = { material = Enum.Material.Wood, color = Color3.fromRGB(255, 255, 255), variant = "Lockers_OakSlats" },
	LockersPenny = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "Lockers_GreenPennyTiles" },
	LockersWall = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(226, 226, 222) }, -- warm white walls
	CafeFloor = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "Cafe_Herringbone" },
	CafeBrick = { material = Enum.Material.Brick, color = Color3.fromRGB(255, 255, 255), variant = "Cafe_RedBrick" },
	CafeTiles = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "Cafe_GreenTiles" },
	CafeMarble = { material = Enum.Material.Marble, color = Color3.fromRGB(255, 255, 255), variant = "Cafe_WhiteMarble" },
	CafeWall = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(238, 230, 214) }, -- cream walls
	StaffFloor = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "Staff_Laminate" },
	StaffWorktop = { material = Enum.Material.Wood, color = Color3.fromRGB(255, 255, 255), variant = "Staff_WoodWorktop" },
	StaffCork = { material = Enum.Material.Cardboard, color = Color3.fromRGB(255, 255, 255), variant = "Staff_Cork" },
	StaffCabinet = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(140, 164, 134) }, -- sage kitchen units
	StaffAccent = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(96, 132, 160) }, -- a dusty blue wall
	-- Showers, Recovery and Massage (2026-10-26): textured the same way.
	ShowersFloor = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "Showers_BlueMosaic" },
	ShowersTiles = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(255, 255, 255), variant = "Showers_MarbleBrick" },
	ShowersTerrazzo = { material = Enum.Material.Marble, color = Color3.fromRGB(255, 255, 255), variant = "Showers_Terrazzo" },
	RecoveryFloor = { material = Enum.Material.Rubber, color = Color3.fromRGB(255, 255, 255), variant = "Recovery_Rubber" },
	RecoveryCement = { material = Enum.Material.Concrete, color = Color3.fromRGB(255, 255, 255), variant = "Recovery_MicroCement" },
	RecoveryWall = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(198, 222, 234) }, -- icy blue walls
	GlowIce = { material = Enum.Material.Neon, color = Color3.fromRGB(150, 215, 255) },
	MatTeal = { material = Enum.Material.Rubber, color = Color3.fromRGB(0, 138, 140) }, -- stretching mats
	MatCoral = { material = Enum.Material.Rubber, color = Color3.fromRGB(238, 112, 92) },
	MatLavender = { material = Enum.Material.Rubber, color = Color3.fromRGB(184, 170, 222) },
	MassageFloor = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "Massage_LightWood" },
	MassageStone = { material = Enum.Material.Slate, color = Color3.fromRGB(255, 255, 255), variant = "Massage_StoneWall" },
	-- The grey limewash tinted warm (Roblox multiplies the map by the colour).
	MassageWall = { material = Enum.Material.Plaster, color = Color3.fromRGB(255, 236, 214), variant = "Massage_Limewash" },
	-- The door of a closed room without a colour of its own (2026-10-26).
	DoorPlain = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(236, 236, 232) },
	-- The Strongman Shed's turf lanes (yoke, farmer's walk).
	YardTurf = { material = Enum.Material.Grass, color = Color3.fromRGB(78, 132, 62) },
	-- The Strongman Shed's corrugated steel (tinted dark) and its roller door's shutter.
	ShedSteel = { material = Enum.Material.Metal, color = Color3.fromRGB(92, 96, 104), variant = "Shed_CorrugatedSteel" },
	ShedShutter = { material = Enum.Material.Metal, color = Color3.fromRGB(205, 205, 210), variant = "Shed_Shutter" },
	-- Themed room fronts, batch 1 (2026-10-26).
	StrongmanTimber = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(255, 255, 255), variant = "Strongman_Timber" },
	StrongmanSteel = { material = Enum.Material.Metal, color = Color3.fromRGB(255, 255, 255), variant = "Strongman_SteelPlates" },
	-- The diamond plate's map is a pale steel: tinted dark, it reads as black steel plate.
	DumbbellsPlate = { material = Enum.Material.DiamondPlate, color = Color3.fromRGB(92, 94, 100), variant = "Dumbbells_DiamondPlate" },
	CardioTrack = { material = Enum.Material.Rubber, color = Color3.fromRGB(255, 255, 255), variant = "Cardio_Track" },
	FrontCharcoal = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(38, 40, 46) },
	FrontGraphite = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(30, 34, 44) },
	MaxBlack = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(16, 16, 18) },
	LaneWhite = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(240, 240, 236) },
	-- Rusted barbells on the Mock Meet Room's wall (user, 2026-10-26: black bars were invisible on black).
	RustBar = { material = Enum.Material.CorrodedMetal, color = Color3.fromRGB(118, 66, 40) },
	RustSleeve = { material = Enum.Material.CorrodedMetal, color = Color3.fromRGB(96, 76, 64) }, -- the rusted bar's sleeves
	-- Themed room fronts, batch 2a (2026-10-26). The walnut veneer tinted dark; the white tiles tinted teal.
	OfficeWalnut = { material = Enum.Material.Wood, color = Color3.fromRGB(84, 62, 52), variant = "Office_Walnut" },
	MachinesSteel = { material = Enum.Material.Metal, color = Color3.fromRGB(150, 154, 160), variant = "Machines_SteelPanels" },
	IndexTiles = { material = Enum.Material.CeramicTiles, color = Color3.fromRGB(16, 112, 116), variant = "Index_Tiles" },
	StorageSteel = { material = Enum.Material.Metal, color = Color3.fromRGB(255, 255, 255), variant = "Storage_Corrugated" },
	-- A frosted office window, half see-through: the blinds and a pale panel behind it stand in for the room
	-- (no seeing in).
	FrostedGlass = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(212, 226, 232), transparency = 0.45,
		reflectance = 0.2 },
	Brass = { material = Enum.Material.Metal, color = Color3.fromRGB(200, 160, 82) },
	GlowTeal = { material = Enum.Material.Neon, color = Color3.fromRGB(60, 220, 210) },
	GlowGold = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 196, 60) },
	-- The open zone's wall mirror: darker than Mirror, so a big one reads as glass, not a white wall.
	GymMirror = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(104, 116, 130), reflectance = 0.6 },
	-- The records wall's black chalkboard (the Classroom's chalkboard texture, tinted near black).
	ChalkWall = { material = Enum.Material.Plaster, color = Color3.fromRGB(40, 42, 44), variant = "Classroom_Chalkboard" },
	-- Themed room fronts, batch 2b (2026-10-26), tinted darker than the board (Studio shows them brighter).
	ClassroomBoard = { material = Enum.Material.Plaster, color = Color3.fromRGB(46, 72, 66), variant = "Classroom_Chalkboard" },
	MediaFelt = { material = Enum.Material.Fabric, color = Color3.fromRGB(84, 84, 98), variant = "Media_Felt" },
	CoachesNavy = { material = Enum.Material.WoodPlanks, color = Color3.fromRGB(32, 54, 124), variant = "Coaches_Panels" },
	-- The Media Room's acoustic foam panels in several colours.
	FoamRed = { material = Enum.Material.Fabric, color = Color3.fromRGB(220, 60, 60), variant = "Media_Foam" },
	FoamBlue = { material = Enum.Material.Fabric, color = Color3.fromRGB(50, 110, 210), variant = "Media_Foam" },
	FoamYellow = { material = Enum.Material.Fabric, color = Color3.fromRGB(240, 180, 40), variant = "Media_Foam" },
	FoamGreen = { material = Enum.Material.Fabric, color = Color3.fromRGB(60, 180, 110), variant = "Media_Foam" },
	FoamPurple = { material = Enum.Material.Fabric, color = Color3.fromRGB(130, 70, 200), variant = "Media_Foam" },
	FoamGrey = { material = Enum.Material.Fabric, color = Color3.fromRGB(120, 122, 130), variant = "Media_Foam" },
} :: { [string]: Look }
-- Each closed room's colour (ClosedRooms) as a look: its wall on the hall side and its door.
for name, closed in pairs(StarterGymConfig.ClosedRooms) do
	if closed.colour then
		StarterGymConfig.Looks["HallFront_" .. name] = { material = Enum.Material.SmoothPlastic, color = closed.colour }
	end
end

--[[
	Where everything goes, worked out from the rack floor plan. Pure maths, used
	by StarterGymBuilder and by the Studio check and setup scripts, so they can
	never disagree. X and Z values are INSIDE faces; the walls stand outside them.
]]
export type Footprint = {
	hallMinX: number,
	hallMaxX: number,
	hallFrontZ: number, -- the hall's front glass wall stands just in front of this
	hallBackZ: number, -- the back wall stands just behind this
	frontZ: number, -- the front wall (entrance) stands just in front of this
	centreX: number, -- the building's middle (the rows' centre)
	hallHalfWidth: number,
	outerHalfWidth: number, -- the side outer walls stand just outside centreX +/- this
	lobbyHalfWidth: number,
	floorY: number, -- top of the ground floor
	upperFloorY: number, -- top of the upper floor
	upperSlabBottomY: number, -- the ground floor's ceiling
	roofSlabBottomY: number, -- the upper floor's ceiling
	roofY: number, -- top of the room blocks' flat roofs = the hall's eaves
}

type FloorPlan = {
	rows: number,
	racksPerRow: number,
	rackSpacingStuds: number,
	rowSpacingStuds: number,
	firstRowZ: number,
	rowCentreX: number,
	floorY: number,
}

function StarterGymConfig.footprint(layout: FloorPlan): Footprint
	local cfg = StarterGymConfig
	local halfRow = (layout.racksPerRow - 1) / 2 * layout.rackSpacingStuds
	local hallHalfWidth = halfRow + layout.rackSpacingStuds / 2 + cfg.SideAisleStuds
	local lastRowZ = layout.firstRowZ + (layout.rows - 1) * layout.rowSpacingStuds
	local hallFrontZ = layout.firstRowZ - cfg.RackFrontClearanceStuds - cfg.FrontOpenAreaStuds
	local upperFloorY = layout.floorY + cfg.StoreyHeightStuds
	local roofY = upperFloorY + cfg.StoreyHeightStuds
	return {
		hallMinX = layout.rowCentreX - hallHalfWidth,
		hallMaxX = layout.rowCentreX + hallHalfWidth,
		hallFrontZ = hallFrontZ,
		hallBackZ = lastRowZ + cfg.RackBackReachStuds + cfg.BackAisleStuds,
		frontZ = hallFrontZ - cfg.WallThicknessStuds - cfg.FrontBlockDepthStuds,
		centreX = layout.rowCentreX,
		hallHalfWidth = hallHalfWidth,
		outerHalfWidth = hallHalfWidth + cfg.WallThicknessStuds + cfg.SideBlockDepthStuds,
		lobbyHalfWidth = cfg.LobbyWidthStuds / 2,
		floorY = layout.floorY,
		upperFloorY = upperFloorY,
		upperSlabBottomY = upperFloorY - cfg.SlabThicknessStuds,
		roofSlabBottomY = roofY - cfg.SlabThicknessStuds,
		roofY = roofY,
	}
end

-- Every room's name, once each (a name in two neighbouring places is one
-- room; the spa wing is its reception and its rooms).
function StarterGymConfig.roomNames(): { string }
	local wing = StarterGymConfig.SpaWing
	local names = {}
	local function add(name: string)
		if not table.find(names, name) then
			table.insert(names, name)
		end
	end
	for _, list in pairs(StarterGymConfig.Rooms) do
		for _, name in pairs(list) do
			if name == wing.name then
				add(wing.reception)
				for _, wingRoom in ipairs(wing.rooms) do
					add(wingRoom.name)
				end
			else
				add(name)
			end
		end
	end
	return names
end

-- The text on a room's sign and door plaque.
function StarterGymConfig.roomLabel(name: string): string
	local closed = StarterGymConfig.ClosedRooms[name]
	return if closed then closed.label else string.upper(name)
end

-- The real door in a room's doorway (ClosedRooms), or nil for a room with an
-- open doorway: a glass-fronted room, the lobby, the OpenDoorwayRooms and the
-- rooms open to the hall (OpenToHall).
function StarterGymConfig.swingDoorFor(name: string): SwingDoorSpec?
	local cfg = StarterGymConfig
	local own = cfg.SwingDoors[name]
	if own then
		return own
	end
	local open = cfg.GlassFrontRooms[name] or cfg.OpenDoorwayRooms[name] or cfg.OpenToHall[name]
	if open or name == cfg.Rooms.FrontGround[2] then
		return nil
	end
	local spec = table.clone(cfg.ClosedRoomDoor)
	local closed = cfg.ClosedRooms[name]
	if closed then
		spec.look = closed.door or (if closed.colour then "HallFront_" .. name else spec.look)
		spec.plaque = closed.plaque
	end
	return spec
end

return StarterGymConfig
