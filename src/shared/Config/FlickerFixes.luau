--!strict
--[[
	FlickerFixes
	Shared / Config

	Tiny nudges that stop two surfaces being drawn through each other ("z-fighting", the flashing between two
	colours; user 2026-11-22 and 2026-12-08: "go around the map again and fix All z-fighting"). Applied to the built
	world by src/server/World/FlickerFixer.luau.

	WHERE THE LIST COMES FROM: tools/studio/FlickerAuditExact.luau, run in a Studio play test on 2026-12-08. It read
	the real triangles of all 1,413 meshes (1.56 million triangles) and found 1,715 pairs of parts with faces in one
	plane, facing the same way, overlapping and looking different. 960 of those cannot be seen (something stands in
	front, or they are undersides on a floor). For each of the rest ONE part of the pair is moved 0.03 studs along the
	shared face's direction, in the part's OWN axes, so a part turned another way still moves the right way: the
	detail piece goes proud of the big surface (fins on glass, a fridge's light on its body), a ceiling's edge or a
	beam goes back under the surface that should win. 0.03 is under what anyone can see and over what the renderer
	needs. The comment on each line is the overlap's area in square studs when it was found.

	These fix the BUILT game; the models themselves still have the faces in one plane. When a model is rebuilt and
	uploaded again with the faces 0.05 apart (the project's rule), take its line out.

	Rules = { the model's top-level name in Workspace, the part's name (# = any number), the nudge in the part's own
	axes }.
]]

local FlickerFixes = {}

FlickerFixes.Rules = {
	{ "CommunityCentre", "CommCentre_Beams", Vector3.new(0, -0.03, 0) }, -- 48: beam tops in the upper floor's surface
	{ "CommunityCentre", "CommCentre_Floor", Vector3.new(0, 0, -0.03) }, -- 42
	{ "CommunityCentre", "CommCentre_Glass", Vector3.new(-0.03, 0, 0) }, -- 25
	{ "CommunityCentre", "CommCentre_InlayEast", Vector3.new(0, 0.03, 0) }, -- 1: the floor inlays where they cross the ring
	{ "CommunityCentre", "CommCentre_InlayWest", Vector3.new(0, 0.03, 0) }, -- 1
	{ "CommunityCentre", "Showcase_Glow", Vector3.new(0, -0.03, 0) }, -- 13
	{ "KitchenEntrance", "WChewsFront_Carpet", Vector3.new(0, 0.03, 0) }, -- 1
	{ "KitchenEntrance", "WChewsFront_Deck", Vector3.new(0, 0, 0.03) },
	{ "KitchenEntrance", "WChewsFront_Mullions", Vector3.new(0, 0.03, 0.03) }, -- 21
	{ "KitchenEntrance", "WChewsFront_Strips", Vector3.new(-0.03, 0, 0) }, -- 1
	{ "KitchenEntrance", "WChewsFront_TerraceStone", Vector3.new(-0.03, 0, 0.06) }, -- 17 (twice the deck's nudge)
	{ "KitchenHall", "WChewsHall_FrontBeams", Vector3.new(0, -0.03, -0.03) }, -- 10
	{ "KitchenHall", "WChewsHall_FrontBrass", Vector3.new(-0.03, 0, 0) },
	{ "KitchenHall", "WChewsHall_FrontMullions", Vector3.new(0.03, -0.03, 0) }, -- 6
	{ "KitchenHall", "WcBay_Tray", Vector3.new(0, 0, 0.03) }, -- 15
	{ "KitchenHall", "WcDoubleDoor_LeafLBrass", Vector3.new(0, 0, -0.03) },
	{ "KitchenHall", "WcDoubleDoor_LeafRBrass", Vector3.new(0, 0, -0.03) },
	{ "KitchenHall", "WcFridge_Light", Vector3.new(-0.03, 0, 0.03) }, -- 63: 18 fridges
	{ "KitchenHall", "WcMealDispenser_Frame", Vector3.new(0, -0.03, 0) }, -- 1
	{ "LocalMeetEntrance", "MeetHallBig_Facade", Vector3.new(0, 0.03, 0.03) }, -- 65
	{ "LocalMeetVenue", "MeetBoard_Header", Vector3.new(0, 0, -0.03) }, -- 10: 26 boards
	{ "LocalMeetVenue", "MeetBoard_HeaderText", Vector3.new(0, 0, -0.03) }, -- (it stood 0.03 proud of the header: it goes with it)
	{ "LocalMeetVenue", "Planter_Box", Vector3.new(0.03, -0.03, 0.03) }, -- 267
	{ "NationalsBuilding", "NatBay_Gutter", Vector3.new(0, -0.06, 0.06) }, -- 8 (twice the roof's nudge: they share planes too)
	{ "NationalsBuilding", "NatBay_Roof", Vector3.new(0, 0, 0.03) }, -- 103
	{ "NationalsBuilding", "NatPorch_Roof", Vector3.new(0, 0, 0.03) },
	{ "NationalsHall", "NatRoofBay_Gables", Vector3.new(0, -0.03, -0.03) }, -- 2149: the hall's roof bays, the biggest find
	{ "NationalsHall", "NatWall_Pilaster", Vector3.new(0.03, 0.03, 0) }, -- 253: 28 pilasters
	{ "NationalsHall", "PlateTree_PlatesMid", Vector3.new(0, 0, -0.03) }, -- 6
	{ "StarterGym", "Bench_Lower_Light", Vector3.new(0.03, 0, 0) }, -- 1
	{ "StarterGym", "Carpet", Vector3.new(-0.03, 0, -0.03) }, -- 6
	{ "StarterGym", "Ceiling_Room_Cafe", Vector3.new(0, 0, -0.03) }, -- 16
	{ "StarterGym", "Ceiling_Room_Cardio", Vector3.new(0.03, 0, 0) },
	{ "StarterGym", "Ceiling_Room_Lockers", Vector3.new(0, 0, -0.03) }, -- 16
	{ "StarterGym", "Ceiling_Room_Office", Vector3.new(-0.03, 0, 0.03) }, -- 15
	{ "StarterGym", "Ceiling_Room_Shop", Vector3.new(0.03, 0, 0) },
	{ "StarterGym", "Ceiling_Room_Storage", Vector3.new(0.03, 0, 0.03) }, -- 15
	{ "StarterGym", "Ceiling_Room_SupplementBar", Vector3.new(0.03, 0, 0) }, -- 15
	{ "StarterGym", "Ceiling_Room_TrainingZone", Vector3.new(-0.03, 0, 0) }, -- 15
	{ "StarterGym", "Circle", Vector3.new(0, 0.03, 0) },
	{ "StarterGym", "GymRoof_LanternGlass", Vector3.new(0, -0.03, 0) }, -- 8
	{ "StarterGym", "GymSkin_Fins", Vector3.new(-0.03, 0, 0) }, -- 886: the gym's fins against its glass and LED strip
	{ "StarterGym", "HallFront_Lockers_Batten_#", Vector3.new(0, 0, 0.03) }, -- 1
	{ "StarterGym", "SaunaBench_Slats", Vector3.new(0, 0, 0.03) }, -- 9
	{ "StarterGym", "SteelBeam_Steel", Vector3.new(0, 0.03, 0) }, -- 3
	{ "StarterGym", "Wall_Tiles", Vector3.new(0, 0.03, 0) }, -- 2
	{ "StarterGym", "WoodCrate_Slats", Vector3.new(0, 0, -0.03) }, -- 1
	{ "StateArenaEntrance", "ArenaEntrance_Doors", Vector3.new(0, 0, 0.03) }, -- 38
	{ "StateArenaEntrance", "ArenaEntrance_Ring", Vector3.new(0, -0.03, 0) }, -- 243: the entrance canopy's underside
	{ "StateArenaEntrance", "ArenaEntrance_Stone", Vector3.new(0.028, -0.041, 0) }, -- 2
	{ "StateArenaVenue", "ArenaFlag_Cloth", Vector3.new(-0.03, 0, 0) }, -- 1
	{ "StateArenaVenue", "ArenaFloor_Aisle", Vector3.new(-0.03, 0, 0) }, -- 2
	{ "StateArenaVenue", "DomeWedge_Lattice", Vector3.new(0.03, 0, 0) }, -- 58: 24 wedges of the dome
	{ "StateArenaVenue", "StandWedge_BoardLogo", Vector3.new(0, 0, 0.016) }, -- 1 (0.03 put it in the concrete's plane)
	{ "StateArenaVenue", "StandWedge_SeatsLower", Vector3.new(0, 0, 0.045) },
	{ "StateArenaVenue", "StandWedge_SeatsUpper", Vector3.new(0, 0, 0.03) }, -- 4 (-0.03 met the concrete's next faces)
	{ "StateArenaVenue", "WeighBooth_Base", Vector3.new(0, 0.03, 0) }, -- 118: the booths' floors in the mat's surface
	{ "StateArenaVenue", "WeighBooth_Frame", Vector3.new(-0.03, 0, 0.03) }, -- 1
	{ "StrongmanBeachProps", "WoodCrate_Slats", Vector3.new(0, 0, -0.03) }, -- 1
} :: { { any } }

--[[
	The crowds. A crowd block is a handful of meshes, one for each shirt colour, skin tone and trouser colour
	(CrowdA_Shirt1 .. 5 and so on), and the figures of two colours stand shoulder to shoulder: their flat tops and
	sides lie in one plane and overlap (395 pairs). Every colour's mesh is nudged by its own amount, its NUMBER times
	`step` plus the kind's `base`, so no two of them share a plane any more; the trousers also come up off the seat
	they sat in. All far below what can be seen on a figure.
	{ top-level name, the part's name without its number, base, step }
]]
FlickerFixes.Numbered = {
	{ "LocalMeetVenue", "CrowdA_Shirt", Vector3.new(0, 0, 0), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdB_Shirt", Vector3.new(0.004, 0.005, 0.006), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdA_Skin", Vector3.new(0.002, 0.0025, 0.003), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdB_Skin", Vector3.new(0.006, 0.0075, 0.009), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdA_Hair", Vector3.new(0.009, 0.011, 0.013), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdB_Hair", Vector3.new(0.012, 0.014, 0.016), Vector3.new(0.011, 0.013, 0.017) },
	{ "LocalMeetVenue", "CrowdA_Pants", Vector3.new(0, 0.03, 0), Vector3.new(0, 0.004, 0) },
	{ "LocalMeetVenue", "CrowdB_Pants", Vector3.new(0, 0.032, 0), Vector3.new(0, 0.004, 0) },
	{ "NationalsHall", "NatCrowdMainA_Shirt", Vector3.new(0.005, 0, 0), Vector3.new(0.011, 0.013, 0.017) },
	{ "NationalsHall", "NatCrowdMainB_Shirt", Vector3.new(0, 0, 0), Vector3.new(0.011, 0.013, 0.017) },
	{ "NationalsHall", "NatCrowdEnd_Shirt", Vector3.new(0, 0, 0), Vector3.new(0.011, 0.013, 0.017) },
} :: { { any } }

return FlickerFixes
