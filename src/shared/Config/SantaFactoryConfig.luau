--!strict
--[[
	SantaFactoryConfig
	Shared / Config

	The Winter Crate's cutscene (GAME_DESIGN §35.2; user 2026-12-27: "a cool Christmas Santa factory cutscene for the
	Christmas stuff ... the cutscene pans to like a north pole and goes inside a huge Christmas factory where you can see the
	Christmas gear be manufactured", and Santa "a jolly happy man"). It plays the first time you get each Christmas thing. The
	server makes Santa and shares the models (World/SantaFactoryStage); each opener's own screen plays it (client
	World/SantaFactory, in the place World/SantaWorld builds).

	About 36 seconds in five shots, each one long smooth move. All times are seconds into the scene; the machines strike on
	the music's beats (132 a minute), and the orchestra comes in as the doors let the light out (Times.Light).
]]

local SantaFactoryConfig = {}

-- The models, uploaded 2026-12-27 (art/ui/winter/winter_uploads.json): art/scripts/build_santa_pole_01.py and
-- build_santa_factory_01.py. If one does not load, a Christmas thing goes straight to its unlock screen.
SantaFactoryConfig.AssetIds = { 119252043816117, 117458084034513 }
SantaFactoryConfig.ModelsName = "SantaFactoryModels"
SantaFactoryConfig.SantaName = "SantaFactorySanta"
-- (a copy of the game's own bar and plates among the models, for a bar skin or plates to go with)
SantaFactoryConfig.BarName = "Barbell_02"

-- Where each model's middle is from its own zero, or for the big pieces from where you stand at first (-Z = ahead, to the
-- factory): art/blender/SantaPole_01.json and SantaFactory_01.json.
SantaFactoryConfig.Offs = {
	Pole_Brick = Vector3.new(0, 42, -95.5),
	Pole_Snow = Vector3.new(0, 49.157, -97.5),
	Pole_Glow = Vector3.new(0, 37, -94.925),
	Pole_BackBrick = Vector3.new(0, 30, -104),
	Pole_BackSnow = Vector3.new(0, 87.025, -168.87),
	Pole_BackGlow = Vector3.new(0, 69.55, -154.527),
	Pole_Land = Vector3.new(0, 17.772, -307.5),
	Pole_Barn = Vector3.new(-1.44, 68, -173),
	Pole_Trim = Vector3.new(0, 43.135, -97.5),
	Pole_Chimneys = Vector3.new(5.61, 70.75, -119.26),
	Pole_Bulbs = Vector3.new(0, 60.371, -95.27),
	Pole_Door = Vector3.new(6.53, 19.49, 0),
	Pole_Ground = Vector3.new(0, 21.604, -4),
	Pole_Pine = Vector3.new(-0.169, 8.9, -0),
	Pole_Lamp = Vector3.new(0, 8.2, -0),
	Pole_Nutcracker = Vector3.new(0, 10.25, 0.01),
	Pole_Peaks = Vector3.new(0, 39.644, -244.234),
	Hall_Brick = Vector3.new(0, 29, -1),
	Hall_Wood = Vector3.new(0, 29, 0.314),
	Hall_Glass = Vector3.new(0, 39.5, -1.35),
	End_Brick = Vector3.new(0, 38, -1),
	End_Wood = Vector3.new(0, 33, 0.49),
	End_Glass = Vector3.new(0, 38, -1.35),
	Front_Brick = Vector3.new(0, 38, -0.5),
	Front_Wood = Vector3.new(0, 33, -1.645),
	Hall_Roof = Vector3.new(0, 67, -207),
	Hall_Truss = Vector3.new(0, 60.128, -0),
	Hall_Swag = Vector3.new(0, 48.762, -0.029),
	Hall_Column = Vector3.new(0, 27.5, 0),
	Hall_Gallery = Vector3.new(0, 20.082, 6),
	Gear_Brass = Vector3.new(0, 0, -0),
	Belt_Frame = Vector3.new(0, 1.695, -0),
	Belt_Slats = Vector3.new(0, 3.05, -0),
	Press_Body = Vector3.new(0, 13.469, -0),
	Press_Head = Vector3.new(0, 6.75, -0),
	Striper_Body = Vector3.new(0, 10.22, -0),
	Striper_Roller = Vector3.new(0, 0, -0),
	Hammer_Arm = Vector3.new(-4.065, 0, -0),
	Hammer_Post = Vector3.new(0.061, 5.275, 0),
	Gift_Red = Vector3.new(0, 1.636, -0),
	Gift_Green = Vector3.new(0, 1.636, -0),
	Gift_White = Vector3.new(0, 1.636, -0),
	Box_Base = Vector3.new(0, 1.3, -0),
	Box_Lid = Vector3.new(0, 1.151, -0),
	Tree_Big = Vector3.new(-0.048, 23.8, -0),
	Tree_Lights = Vector3.new(0.465, 30.19, -0.442),
	Roll_Velvet = Vector3.new(0, 1, -0),
	Roll_Snow = Vector3.new(0, 1, -0),
	Elf_Body = Vector3.new(0, 1.875, -0.023),
	Elf_Arm = Vector3.new(0, -0.5, -0),
	Elf_Mallet = Vector3.new(0, 0.585, -0),
	Santa_Beard = Vector3.new(0.029, -0.631, 0.347),
} :: { [string]: Vector3 }

-- The place is made this far up, over the map, on the opener's screen only.
SantaFactoryConfig.Place = Vector3.new(0, 3500, 0)

local rgb = Color3.fromRGB
-- Santa: a 120 kg lifter trained to the top, in the Santa set, this many times a player's size. His hat is the one the crate
-- gives; his beard is one of the models.
SantaFactoryConfig.Santa = {
	classKg = 120,
	level = 1,
	scale = 3.2,
	skin = rgb(236, 178, 146),
	looks = { face = "rbxassetid://7074712" },
	hat = "SantaHat",
	wears = {
		cut = "singlet", main = rgb(140, 14, 24), panel = rgb(140, 14, 24), piping = rgb(240, 236, 228),
		belt = { Outer = rgb(14, 74, 42), Lining = rgb(110, 16, 22), Stitch = rgb(214, 172, 74), Lever = rgb(214, 172, 74) },
		knees = { kind = "sleeve", colours = { Body = rgb(176, 30, 36), Stripes = rgb(240, 236, 228) } },
		wrists = { Body = rgb(176, 30, 36), Stripes = rgb(240, 236, 228), Tail = rgb(176, 30, 36) },
		shoes = { Upper = rgb(30, 28, 32), Trim = rgb(238, 236, 230), Sole = rgb(18, 17, 19) },
		skins = { Singlet = "Santa", Belt = "Santa", Knees = "Santa", Wrists = "Santa" },
	},
}

-- What he says, in the scene's own track, each from its second on.
SantaFactoryConfig.Words = {
	{ 22.9, "HO HO HO!" },
	{ 24.6, "You've been lifting ALL year!" },
	{ 27.5, "This one's YOURS!" },
	{ 28.9, "" },
} :: { { any } }

SantaFactoryConfig.Times = {
	-- the North Pole: the snow clears, you get up and walk to the factory
	Up = 1.2,
	Doors = 5.6, -- (you stand before them)
	Open = 6.9,
	Light = 7.4,
	In = 8.0, -- you run in
	-- along the line, with the machines beside you
	Line = 13.2,
	Press = 14.67,
	Stripe = 17.4,
	Hammer = 19.21,
	-- Santa
	Santa = 20.6,
	Drop = 21.26, -- yours falls off the end of the belt into his box
	Lid = 21.92,
	Bow = 22.55,
	Laugh = 22.9,
	Give = 25.9,
	-- the box
	Box = 28.95,
	Pop = 29.72,
	-- it is yours
	Yours = 32.2,
	On = 33.62,
	Pull = 35.6,
	Out = 36.5,
}
-- Seconds between two strikes of the press, and how fast the belt runs (two pieces a strike, 4 studs apart).
SantaFactoryConfig.Strike = 1.818
SantaFactoryConfig.BeltSpeed = 4.4

-- Its sound (art/scripts/make_santa_factory_sound.py), uploaded 2026-12-27; and the crate before and after it (UI/CrateBurst).
SantaFactoryConfig.Track = "rbxassetid://80298442357381"
SantaFactoryConfig.CrateTrack = "rbxassetid://120703788878643"
SantaFactoryConfig.OutTrack = "rbxassetid://112870560547040"

return SantaFactoryConfig
