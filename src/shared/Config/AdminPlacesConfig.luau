--!strict
--[[
	AdminPlacesConfig
	Shared / Config

	What the admin panel's GO TO and SETS pages list (user 2026-12-24). The people come from GymPeopleConfig by themselves, so
	a new one is on the page as soon as they are in the gym. `path`: where the thing is under Workspace.
]]

local ConfigFolder = script.Parent
local GymPeopleConfig = require(ConfigFolder:WaitForChild("GymPeopleConfig"))

local AdminPlacesConfig = {}

export type Place = { id: string, name: string, where: string, path: { string }, set: string? }

-- The gear set each quest person hands out.
local SET_OF: { [string]: string } = { Ryo = "Ryo", Senpu = "Senpu", Wukong = "Wukong", Brunhild = "Brunhild", Rorik = "Drum", Halden = "Ferry" }
local ROOMS: { [string]: string } = {
	Lobby = "Lobby", Cafe = "Cafe", SupplementBar = "Supplement bar", Shop = "Shop", Cardio = "Cardio room", TrainingZone = "Training floor",
	Sauna = "Sauna", Recovery = "Cold plunge", Massage = "Massage room", SpaReception = "Spa desk", WarmUp = "Warm-up room, upstairs", Lounge = "Lounge, upstairs",
	SpareRoom = "The Dojo, upstairs", MediaRoom = "Media room, upstairs", Classroom = "Classroom, upstairs",
}

local places: { Place } = {}
for _, person in ipairs(GymPeopleConfig.People) do
	if not person.away and person.hello then
		local place: Place = { id = person.id, name = person.name, where = if GymPeopleConfig.Places[person.room] then GymPeopleConfig.Places[person.room].where else ROOMS[person.room] or person.room,
			path = { "StarterGym", "GymPeople", person.id }, set = SET_OF[person.id] }
		-- (the set people first)
		if place.set then
			table.insert(places, 1, place)
		else
			table.insert(places, place)
		end
	end
end
for _, place in ipairs({
	{ id = "GymOwner", name = "Gym Owner", where = "His office, ground floor", path = { "QuestCoaches", "GymOwner" } },
	{ id = "CoachSquat", name = "Squat coach", where = "Upstairs", path = { "QuestCoaches", "QuestCoach_Squat" } },
	{ id = "CoachBench", name = "Bench coach", where = "Upstairs", path = { "QuestCoaches", "QuestCoach_Bench" } },
	{ id = "CoachDeadlift", name = "Deadlift coach", where = "Upstairs", path = { "QuestCoaches", "QuestCoach_Deadlift" } },
	{ id = "HypeMan", name = "Hype Man", where = "Spins for moves", path = { "StarterGym", "Props", "TrainingZone", "CelebrationNpc" } },
	{ id = "MockMeet", name = "Mock Meet", where = "Check-in, upstairs", path = { "StarterGym", "Props", "MockMeet", "CheckInPoint" } },
} :: { Place }) do
	table.insert(places, place)
end
AdminPlacesConfig.Places = places

AdminPlacesConfig.ById = {} :: { [string]: Place }
for _, place in ipairs(places) do
	AdminPlacesConfig.ById[place.id] = place
end

-- The SETS page: each fighter, what they can do, and their three moves. `leaves`: ways off the platform to watch on their own.
export type Fighter = { set: string, person: string?, name: string, ability: string,
	entrance: string?, celebration: string?, fail: string?, leaves: { { id: string, label: string } }? }
AdminPlacesConfig.Fighters = {
	{ set = "Ryo", person = "Ryo", name = "RYO TACHI", ability = "SHADOW STEP. Drops through the floor, rises out of the platform, and takes the bar with them. A miss ends in a roar and the floor giving way.",
		entrance = "TheLongDark", celebration = "TheLastEclipse", fail = "TheDarkLetsGo",
		leaves = { { id = "ShadowLeave", label = "EXIT: GOOD LIFT" }, { id = "ShadowRage", label = "EXIT: MISSED LIFT" } } },
	{ set = "Wukong", person = "Wukong", name = "SUN WUKONG", ability = "THE KING WAKES. Rides in on a cloud, his staff grows into the bar, and one leap puts him under it. After a good lift: one shout, his mane burns white, a giant stands up behind him, and he is gone in a blink.",
		entrance = "OneLeap", celebration = "TheKingWakes", fail = "UnderTheMountain",
		leaves = { { id = "CloudLeave", label = "EXIT: GOOD LIFT" }, { id = "KingRage", label = "EXIT: MISSED LIFT" } } },
	{ set = "Brunhild", person = "Brunhild", name = "BRUNHILD", ability = "FOUR DRESSES, one for each lift, and a power after every rep. Walks out of a gate of fire, throws a boulder one-handed, leaves with a spotter over her shoulder. A miss: she falls asleep on her shield.",
		entrance = "ThroughTheFire", celebration = "TheQueensStone", fail = "TheFireGoesOut",
		leaves = { { id = "BeltLeave", label = "EXIT: GOOD LIFT" }, { id = "ShieldLeave", label = "EXIT: MISSED LIFT" } } },
	{ set = "Senpu", person = "Senpu", name = "HARUKI SENPU", ability = "MANY HANDS. Copies of the lifter burst out of smoke, load the bar, spot the lift and carry them off. After a good lift: a ball of wind bigger than a person.",
		entrance = "ManyHands", celebration = "TheWholeGale", fail = "OneMoreTime",
		leaves = { { id = "GaleLeave", label = "EXIT: GOOD LIFT" }, { id = "GaleRage", label = "EXIT: MISSED LIFT" } } },
	{ set = "Drum", person = "Rorik", name = "RORIK DRUMM", ability = "FULL VOLUME. Walks out to a drum beat, then plays the whole kit after a good lift.",
		entrance = "OnTheBeat", celebration = "TheWholeKit", fail = "DroppedTheBeat" },
	{ set = "Ferry", name = "THE LAST FERRY", ability = "NIGHT CROSSING. Comes out of the mist with a lantern and an oar. Their person isn't in the gym for now.",
		entrance = "ThroughTheMist", celebration = "NightCrossing", fail = "LampGoesOut" },
	{ set = "Hive", name = "THE GOLDEN HIVE", ability = "Gear only so far: no person and no moves yet." },
	{ set = "Lava", name = "LAVA", ability = "Gear only: from crates." },
} :: { Fighter }

-- Where a move is watched: the most open floor of the gym hall (30 studs clear all round, nobody near), so no wall or person
-- stands between the camera and the lifter. Floor point, and the way they face.
AdminPlacesConfig.WatchAt, AdminPlacesConfig.WatchFacing = Vector3.new(-10, 0.1, 42), Vector3.new(0, 0, 1)

-- Which slot a shop look is worn in.
AdminPlacesConfig.SlotOfCategory = {
	BELTS = "Belt", ["KNEE SLEEVES"] = "KneeSleeves", ["WRIST WRAPS"] = "WristWraps", SINGLETS = "Singlet",
	["KNEE WRAPS"] = "KneeWraps", ACCESSORIES = "Accessory", OUTFITS = "Outfit",
} :: { [string]: string }
AdminPlacesConfig.LookOrder = { "SINGLETS", "BELTS", "KNEE SLEEVES", "KNEE WRAPS", "WRIST WRAPS", "ACCESSORIES", "OUTFITS" }

return AdminPlacesConfig
