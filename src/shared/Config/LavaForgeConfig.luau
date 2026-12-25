--!strict
--[[
	LavaForgeConfig
	Shared / Config

	The Lava set's cutscene (GAME_DESIGN §40.3; user 2026-11-19: "the crate pulls you in ... staring at a huge volcano; it
	erupts, and a gigantic, very buff powerlifter blocks the eruption ... stay safe kid ... grabs molten lava and rocks and
	smashes them together into a powerlifting belt ... you get thrown out of the chest with the belt on your waist"; user
	2026-12-23: one scene for the whole set, "same animation ... but your getting a different item"). The server makes the
	giant and shares the models (World/LavaForgeStage); each opener's own screen plays it (client World/LavaForge).

	About 34 seconds in eight shots, each one long smooth move (user 2026-12-23: one camera behind the lifter was "not a
	cutscene at all", and the lava "came out of nowhere"). Now the lava plainly IS the eruption: it bursts out of the crater
	and the camera rides it down the mountain to you. All times are seconds into the scene, from the tunnel.
]]

local LavaForgeConfig = {}

-- The scene's models, uploaded 2026-12-23 (art/ui/lava/lava_uploads.json): LavaForge_01 and LavaWorld_01 (art/blender, made
-- by art/scripts/build_lava_forge_01.py and build_lava_world_01.py). If one does not load, a Legendary goes straight to its
-- unlock screen.
LavaForgeConfig.AssetIds = { 126679602560890, 122721355961538 }
LavaForgeConfig.ModelsName = "LavaForgeModels"
LavaForgeConfig.GiantName = "LavaForgeGiant"

-- Where each model's middle goes, from where the player stands (-Z = ahead, toward the volcano): art/blender/LavaForge_01.json.
LavaForgeConfig.Centres = {
	Volcano_Rock = Vector3.new(0.783, 72.904, -429.716),
	Volcano_Lava = Vector3.new(-14.427, 72.286, -299.616),
	Ledge_Columns = Vector3.new(-1.191, -13.0, -11.063),
	Ridge_Far = Vector3.new(0, 3.466, -200),
} :: { [string]: Vector3 }

-- The place is made this far up, over the map, on the opener's screen only.
LavaForgeConfig.Place = Vector3.new(0, 3500, 0)

local rgb = Color3.fromRGB
LavaForgeConfig.Colours = {
	Rock = rgb(78, 68, 74),
	Ledge = rgb(66, 58, 58),
	Painted = rgb(255, 255, 255), -- (these models' colours are painted on them)
	Lava = rgb(255, 106, 20),
	River = rgb(255, 86, 14),
	Haze = rgb(112, 52, 62),
	Glow = rgb(255, 140, 50),
}

-- The giant: a 120 kg lifter trained to the top, in the set he forges, this many times a player's size.
LavaForgeConfig.Giant = {
	classKg = 120,
	level = 1,
	scale = 4.6,
	skin = rgb(122, 74, 48),
	-- (bald, with the black beard already fitted on the game's heads: GymPeopleConfig)
	looks = { onFace = "81324103746983", face = "rbxassetid://31117192", fit = {
		["100852703510369"] = { move = Vector3.new(0, 0.02, 0.05), size = Vector3.new(0.93, 1, 0.95) },
	} },
	wears = {
		cut = "singlet", main = rgb(30, 26, 24), panel = rgb(30, 26, 24), piping = rgb(255, 118, 22),
		belt = { Outer = rgb(30, 26, 24), Lining = rgb(150, 28, 12), Stitch = rgb(176, 84, 34), Lever = rgb(74, 70, 70) },
		knees = { kind = "sleeve", colours = { Body = rgb(30, 26, 24), Stripes = rgb(255, 118, 22) } },
		wrists = { Body = rgb(30, 26, 24), Stripes = rgb(255, 118, 22), Tail = rgb(30, 26, 24) },
		skins = { Singlet = "Lava", Belt = "Lava", Knees = "Lava", Wrists = "Lava" },
	},
	-- Where he stands: this far ahead of the player.
	ahead = 25,
}

LavaForgeConfig.Line = "Stay safe, kid."
-- (he says it in the scene's own track, at Times.Line: loud and proud, user 2026-12-23)
LavaForgeConfig.Words = { "MOLTEN.", "FORGED.", "LEGENDARY." }

LavaForgeConfig.Times = {
	-- the tunnel
	FadeUp = 0.3,
	-- you land on the ledge, scared, and look about; the camera comes round from your face to over your shoulder
	Arrive = 2.0,
	Feet = 2.7,
	Thunder = 4.7, -- lightning, close: you duck
	Rumble = 5.8,
	Hush = 8.0, -- everything stops
	Erupt = 8.5,
	-- your face: you back away, trip, and crawl
	Scared = 9.7,
	Trip = 10.95,
	Down = 11.35,
	-- riding the lava down the mountain
	Ride = 12.2,
	Boot = 15.25, -- the giant's feet hit the ledge
	-- behind you, looking up at his back
	Block = 15.65,
	Hit = 16.4,
	Dies = 19.3,
	TurnFrom = 20.2,
	TurnOver = 21.5,
	Line = 21.7,
	-- the forge, close
	Forge = 24.1,
	GrabAt = 24.65,
	LiftOver = 25.45,
	Smashes = { 26.0, 26.7 },
	Dark = 27.5, -- black and silent ...
	Reveal = 27.95, -- ... and the last blow
	-- it comes to you
	Give = 31.5,
	On = 32.05,
	Pull = 33.75,
	Out = 34.5,
}

-- The way the lava runs, out of the crater, down the mountain's first gully (printed by the models' builder) and over the
-- sea to where he stops it; and how far along it the front is, second by second.
LavaForgeConfig.Run = {
	Vector3.new(-2, 160, -428), Vector3.new(-2, 194, -405), Vector3.new(-2.8, 187, -390), Vector3.new(-4.2, 135, -358),
	Vector3.new(-3.3, 94, -325), Vector3.new(-1.9, 58, -292), Vector3.new(-4.9, 27, -260), Vector3.new(-14, 4, -228),
	Vector3.new(-24, -10, -197), Vector3.new(-18, -12, -150), Vector3.new(-6, -9, -104), Vector3.new(0, -4, -74), Vector3.new(0, 1, -50),
} :: { Vector3 }
LavaForgeConfig.Front = { { 8.5, 0 }, { 9.4, 32 }, { 12.2, 112 }, { 13.1, 200 }, { 13.9, 292 }, { 14.8, 386 }, { 15.65, 456 }, { 16.4, 500 },
	{ 19.3, 716 }, { 20.9, 780 }, { 45, 782 } } :: { { number } }

-- Its sound: one track for the whole scene (effects, music and the giant's line), made from ElevenLabs takes and laid on these times by
-- art/scripts/make_lava_forge_sound.py; uploaded 2026-12-23 (art/ui/lava/lava_uploads.json).
LavaForgeConfig.Track = "rbxassetid://103444104926534"
-- The crate before it (it shakes, bursts and pulls you in) and after it (it throws you out): UI/CrateBurst.
LavaForgeConfig.CrateTrack = "rbxassetid://93860181164055"
LavaForgeConfig.OutTrack = "rbxassetid://101142038764645"

return LavaForgeConfig
