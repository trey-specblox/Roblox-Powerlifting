--!strict
--[[
	FilmConfig
	Shared / Config

	What the admin panel's CINEMATIC page offers (user 2026-12-29, for videos): client UI/AdminFilmPage, server Admin/FilmStudio.
]]

local FilmConfig = {}

-- Actors out at once, besides a filmed State meet.
FilmConfig.MostActors = 8

-- The set characters as actors, in their set's gear. `hair`: their own head pieces (they are not part of the gear); `formHair`: the
-- set's outfit has the hair of their final form, which is worn instead of theirs away from a meet.
FilmConfig.Characters = {
	Senpu = { set = "Senpu", hair = { "WhirlHair" }, formHair = true },
	Wukong = { set = "Wukong", hair = { "MonkeyHair", "MonkeyTail" }, formHair = true },
	Ryo = { set = "Ryo", hair = { "SpikyHair" }, formHair = true },
	Brunhild = { set = "Brunhild", hair = { "QueenBraid", "QueenLocks" } },
} :: { [string]: { set: string, hair: { string }, formHair: boolean? } }

-- The WHO buttons, in order.
FilmConfig.Who = {
	{ id = "Me", label = "ME" },
	{ id = "Senpu", label = "HARUKI" },
	{ id = "Wukong", label = "WUKONG" },
	{ id = "Ryo", label = "RYO" },
	{ id = "Brunhild", label = "BRUNHILD" },
	{ id = "Lifter", label = "A LIFTER" },
}

-- The GEAR buttons; no id = what they normally wear.
FilmConfig.Gear = {
	{ label = "THEIR OWN" },
	{ id = "Senpu", label = "HARUKI'S SET" },
	{ id = "Wukong", label = "WUKONG'S SET" },
	{ id = "Ryo", label = "RYO'S SET" },
	{ id = "Brunhild", label = "BRUNHILD'S SET" },
	{ id = "Lava", label = "LAVA" },
} :: { { id: string?, label: string } }

-- A filmed State meet: how many lifters (40: a full server at once, 4 racks of 10; user 2026-12-30), and what the others wear.
FilmConfig.StateCounts = { 5, 10, 20, 40 }
FilmConfig.CrowdGear = { "Normal", "Mix", "Sets" }
FilmConfig.CrowdSets = { "Senpu", "Wukong", "Ryo", "Brunhild", "Lava" }
-- Their bodies, in turn: a few shapes shared by all, since each new shape takes the server a while to make.
FilmConfig.CrowdBodies = {
	{ kg = 93, level = 0.8 }, { kg = 74, level = 0.7 }, { kg = 120, level = 0.9 }, { kg = 83, level = 0.5 }, { kg = 105, level = 0.7 },
}

return FilmConfig
