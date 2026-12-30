--!strict
--[[
	EntranceConfig
	Shared / Config

	Meet entrances (GAME_DESIGN §36.4, decided by the user 2026-11-08): a lifter walks out to the bar in their own
	walk style, then, at State meets and up, stops for a short hype move before setting up. Every player owns the
	Default entrance; the others are saved per player (ProfileOperations.grantEntrance) and will come from crates
	(§35.9). They are won at the celebration NPC's spin (user 2026-11-11, "Walk-outs at Hype Man"): the same rules as
	celebrations (CelebrationConfig.Spin): a reroll, 5,000 coins, the gear crates' odds by `rarity`, 2,500 back on a duplicate.
	The admin panel can still hand any out, for testing.

	The animations are made in Blender by art/scripts/entrance_animations.py and published by
	art/scripts/upload_animations.py. Each walk is made for its own speed: the server walks the body at
	`walkSpeed`, so the feet keep up with the floor. A walk with no id is Roblox's own walk at the meet's usual speed.
	An empty hype id means the hype move is skipped (until it is uploaded).

	Ids are never renamed or reused: saves keep them.
]]

export type Entrance = {
	name: string,
	-- The looped walk (Movement priority); nil = Roblox's own walk at LocalMeetConfig.WalkSpeed.
	walkAnimationId: string?,
	-- Studs per second the walk is made for (entrance_animations.py prints it).
	walkSpeed: number?,
	-- The hype move at the platform's edge (Action priority, plays once).
	hypeAnimationId: string,
	hypeSeconds: number,
	-- "Default" (everyone's) or a crate rarity (GearStatsConfig.Rarities' ids), for the spin.
	rarity: string,
	-- What players read on the spin card.
	description: string,
	-- The hype move's own sound track (ElevenLabs, lined up with the move, art/scripts/make_celebration_tracks.py);
	-- nil until made.
	hypeSoundtrack: string?,
	-- A gear set's own walk out: its scene (client Meet/SetMoves) is drawn over the walk, and goes on at the bar for
	-- `hypeSeconds` instead of a hype move. `from`: who gives it (never won at the spin).
	acted: string?,
	-- Goes straight into the lift with this set-up instead of a move at the bar (StationAnimationConfig.QuickSetups).
	quickSetup: string?,
	-- No walk out: the lifter is gone from their waiting spot, put on the platform `short` studs from the bar after
	-- `movesAt` seconds, and the scene brings them on until `seconds`.
	-- (`turned`: they come down with their back to the bar, facing the hall)
	rise: { seconds: number, movesAt: number, short: number, turned: boolean?, aside: number? }?,
	-- How they leave after a good lift and after a miss (EntranceConfig.Leaves), instead of walking back.
	leaveGood: string?,
	leaveMiss: string?,
	walkSoundtrack: string?,
	from: string?,
	picture: string?, -- a still of it, for the menus
}

local EntranceConfig = {}

EntranceConfig.DefaultId = "Default"

EntranceConfig.Entrances = {
	-- The Last Ferry set's (References/Last Ferry Set Design.md): the walk under it is Stomp's, slow and heavy.
	ThroughTheMist = {
		name = "THROUGH THE MIST",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 3.3,
		rarity = "Legendary",
		description = "The oar on the shoulder, river mist rolling ahead. Three times it closes; only the lantern shows. At the bar: the oar down, the lantern blown out.",
		acted = "MistWalk",
		walkSoundtrack = "rbxassetid://92032128234140",
		hypeSoundtrack = "rbxassetid://87311022603294",
		from = "Halden",
		picture = "rbxassetid://106927384232391",
	},
	-- The Full Volume set's (References/Full Volume Set Design.md): over the same walk, a step every half second.
	OnTheBeat = {
		name = "ON THE BEAT",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 3.1,
		rarity = "Legendary",
		description = "Every step sends a hoop out along the floor, and the hall claps when you do. At the bar: a roll on nothing, until you stand in a drum made of hoops. Then you hit it.",
		acted = "BeatWalk",
		picture = "rbxassetid://89170284346925",
		walkSoundtrack = "rbxassetid://75175454010745",
		hypeSoundtrack = "rbxassetid://129216069903730",
		from = "Rorik",
	},
	-- The Golden King set's (References/Sun Wukong Study.md): in on a cloud, and the staff grows into the bar (client Meet/WukongWalk).
	OneLeap = {
		name = "ONE LEAP",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 2.4,
		quickSetup = "LeapIn",
		rise = { seconds = 9.4, movesAt = 2.45, short = 6.4, turned = true, aside = 13 },
		leaveGood = "CloudLeave",
		leaveMiss = "KingRage",
		rarity = "Legendary",
		description = "A cloud drops out of the lights with you riding it. You jump, your staff grows until it is as wide as the platform, and where it lands is the bar. Then one more leap, and you are already under it.",
		acted = "OneLeap",
		picture = "rbxassetid://100617695897475",
		walkSoundtrack = "rbxassetid://102957837396742",
		hypeSoundtrack = "rbxassetid://129847098554631",
		from = "Wukong",
	},
	-- The Warrior Queen set's (References/Brunhild Study.md): out of a gate of fire, her shield dragged after her (client Meet/QueenWalk).
	ThroughTheFire = {
		name = "THROUGH THE FIRE",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 2.8,
		quickSetup = "FireIn",
		rise = { seconds = 8.3, movesAt = 0.4, short = 6.4, turned = true, aside = 13 },
		rarity = "Legendary",
		description = "A ring of fire opens like a gate and you walk out of it. Four worn-out men drag your shield after you. It gets away from them. You stop it with one hand, and you do not look round.",
		leaveGood = "BeltLeave",
		leaveMiss = "ShieldLeave",
		acted = "ThroughTheFire",
		picture = "rbxassetid://91783735920131",
		walkSoundtrack = "rbxassetid://138380181978892",
		hypeSoundtrack = "rbxassetid://112666900244937",
		from = "Brunhild",
	},
	-- The Gold Gale set's (References/Haruki Senpu (Naruto) Study.md): no walk either. The loaders go up in smoke and copies of
	-- the lifter load the bar (client Meet/SenpuWalk).
	ManyHands = {
		name = "MANY HANDS",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 2.4,
		quickSetup = "PuffIn",
		rise = { seconds = 9.2, movesAt = 6.05, short = 6.4, turned = true, aside = 13 },
		leaveGood = "GaleLeave",
		leaveMiss = "GaleRage",
		rarity = "Legendary",
		description = "Three quick signs and the loaders go up in smoke. Copies of you run the plates in and slam them on, then you drop out of a puff in front of them. They spot you too. After a good lift they carry you off.",
		acted = "ManyHands",
		picture = "rbxassetid://121798184404908",
		walkSoundtrack = "rbxassetid://71059527301510",
		hypeSoundtrack = "rbxassetid://113181600695467",
		from = "Senpu",
	},
	-- The Last Eclipse set's (References/Ryo Tachi (Ichigo) Study.md), over the same slow walk.
	TheLongDark = {
		name = "THE LONG DARK",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "",
		hypeSeconds = 2.4,
		quickSetup = "ShadowStep",
		rise = { seconds = 7.25, movesAt = 0.80, short = 8.2 },
		leaveGood = "ShadowLeave",
		leaveMiss = "ShadowRage",
		rarity = "Legendary",
		description = "You drop through your own shadow and rise out of the platform on one knee. Three stomps that shake the hall, then through the shadow again and under the bar. Good lift or miss, you leave the same way.",
		acted = "DarkWalk",
		walkSoundtrack = "rbxassetid://107380297011640",
		hypeSoundtrack = "rbxassetid://133383363106179",
		picture = "rbxassetid://127128009216599",
		from = "Ryo",
	},
	Default = {
		name = "STANDARD",
		walkAnimationId = nil,
		walkSpeed = nil,
		hypeAnimationId = "rbxassetid://72592066579768",
		hypeSeconds = 3.0,
		hypeSoundtrack = "rbxassetid://102810729209176",
		rarity = "Default",
		description = "The usual walk out, then two snaps of the belt and a clap. Everyone starts with it.",
	},
	Swagger = {
		name = "SWAGGER",
		walkAnimationId = "rbxassetid://136277987646154",
		walkSpeed = 4.49,
		hypeAnimationId = "rbxassetid://113760315926183",
		hypeSeconds = 3.2,
		hypeSoundtrack = "rbxassetid://131229618807163",
		rarity = "Common",
		description = "Chin up, hips swaying, shoulders rolling. At the bar: a double biceps flex, held shaking.",
	},
	Hype = {
		name = "HYPE",
		walkAnimationId = "rbxassetid://116342313694165",
		walkSpeed = 5.48,
		hypeAnimationId = "rbxassetid://82685066561591",
		hypeSeconds = 3.2,
		hypeSoundtrack = "rbxassetid://132691743560862",
		rarity = "Uncommon",
		description = "Bouncy and quick, arms pumping. At the bar: two chest slaps and a roar at the ceiling.",
	},
	Stomp = {
		name = "STOMP",
		walkAnimationId = "rbxassetid://87197265679464",
		walkSpeed = 3.5,
		hypeAnimationId = "rbxassetid://107939027917954",
		hypeSeconds = 3.0,
		hypeSoundtrack = "rbxassetid://93314994803157",
		rarity = "Rare",
		description = "Slow and heavy, leaning in, arms held out. At the bar: a neck roll, two claps, a point at the bar.",
	},
	-- The six from the user's meet videos (References/Clip Study, "Walk-ups" and "Pre-lift rituals"; user 2026-11-11).
	ArmUp = {
		name = "ARM UP",
		walkAnimationId = "rbxassetid://85143213883410",
		walkSpeed = 4.37,
		hypeAnimationId = "rbxassetid://133467207011703", -- (2026-11-28: palms turned up/forward, no twist; was 113191256245253)
		hypeSeconds = 3.0,
		hypeSoundtrack = "rbxassetid://138706907614994",
		rarity = "Common",
		description = "One arm straight up all the way out, calling for noise. At the bar: a clap overhead, arms flung out.",
	},
	Airplane = {
		name = "AIRPLANE",
		walkAnimationId = "rbxassetid://132159144036114",
		walkSpeed = 4.24,
		hypeAnimationId = "rbxassetid://123213175310289", -- (2026-11-28: palms turned up/forward, no twist; was 123372212100433)
		hypeSeconds = 3.2,
		hypeSoundtrack = "rbxassetid://107210658191384",
		rarity = "Uncommon",
		description = "Arms out like wings, banking side to side. At the bar: wings wide, then up into a V with a roar.",
	},
	RaiseRoof = {
		name = "RAISE THE ROOF",
		walkAnimationId = "rbxassetid://117509819811484",
		walkSpeed = 5.13,
		hypeAnimationId = "rbxassetid://83291392791079",
		hypeSeconds = 3.0,
		hypeSoundtrack = "rbxassetid://92238157521990",
		rarity = "Rare",
		description = "A bouncing walk with both hands pumping overhead. At the bar: slaps both traps, then a hard clap.",
	},
	CrowdLift = {
		name = "LIFT THE CROWD",
		walkAnimationId = "rbxassetid://107973148611395", -- (2026-11-28: palms up every stride; was 118872777261167)
		walkSpeed = 4.35,
		hypeAnimationId = "rbxassetid://114947677684806", -- (2026-11-28: palms up through both lifts; was 97506867734908)
		hypeSeconds = 3.2,
		hypeSoundtrack = "rbxassetid://137884153261912",
		rarity = "Epic",
		description = "Palms up, lifting the crowd with every stride. At the bar: two big lifts, then a point at the bar.",
	},
	SuperHeavy = {
		name = "SUPER HEAVY",
		walkAnimationId = "rbxassetid://74471440726726",
		walkSpeed = 3.87,   -- (user 2026-11-15: 2.59 was far too slow; the walk re-made at this speed)
		hypeAnimationId = "rbxassetid://82860928141865", -- (2026-11-28: palms turned up/forward, no twist; was 110603558183471)
		hypeSeconds = 3.4,
		hypeSoundtrack = "rbxassetid://103499626687975",
		rarity = "Epic",
		description = "The super-heavyweight walk: wide, rocking, arms off the body. At the bar: thigh slaps and a chalk clap.",
	},
	WarCry = {
		name = "WAR CRY",
		walkAnimationId = "rbxassetid://79114437201204",
		walkSpeed = 3.68,
		hypeAnimationId = "rbxassetid://86505939583381",
		hypeSeconds = 3.6,
		hypeSoundtrack = "rbxassetid://112103457438818",
		rarity = "Epic",
		description = "A low prowl, arms swung back. At the bar: a trembling war crouch, then up roaring, arms out.",
	},
} :: { [string]: Entrance }

-- The order they are listed in (the admin panel).
-- The gear sets' own (won at Hype Man's spin, all Legendary: LoadoutConfig.spinPool; not in Order, so never on a computer lifter).
EntranceConfig.SetOrder = { "ThroughTheMist", "OnTheBeat", "TheLongDark", "ManyHands", "OneLeap", "ThroughTheFire" }
-- A scene that never hears of its lifter arriving ends itself after this long.
EntranceConfig.ActedMostSeconds = 45

-- LEAVING THE PLATFORM in a scene of its own (user 2026-12-24: "when the lift is over cant just have it where they do their
-- celebration then js normally walk out ... implement another teleport"; client Meet/ShadowLeaves). The body is put back at the
-- waiting spot after `movesAt` seconds, out of sight.
-- (`from`: whose set it is, as above: its theme plays on over it, SetThemeConfig)
-- (`carried`: nothing out of sight: from `movesAt` on the server walks the body back to the waiting spot under the scene, which lasts
--  as long as the walk does, `seconds` at the most)
export type Leave = { acted: string, seconds: number, movesAt: number, soundtrack: string?, from: string?, carried: boolean?, settles: number? } -- (settles: seconds the scene goes on once a carried lifter is there)
EntranceConfig.Leaves = {
	-- (not off the platform: the bar back in the rack and out from under it, StationAnimationConfig.QuickReracks)
	ShadowRack = { acted = "DarkRack", seconds = 2.4, movesAt = 0, soundtrack = "rbxassetid://118257382698987" },
	-- a fist up, and down through the floor, the fist last
	ShadowLeave = { acted = "DarkLeave", from = "Ryo", seconds = 3.5, movesAt = 2.25, soundtrack = "rbxassetid://100317321320971" },
	-- a fist into the floor, the roar, and the floor gives way
	ShadowRage = { acted = "DarkRage", from = "Ryo", seconds = 5.3, movesAt = 4.0, soundtrack = "rbxassetid://130012947154986" },
	-- THE GOLD GALE SET'S (client Meet/SenpuLeaves). The bar back in the rack in two puffs of smoke
	PuffRack = { acted = "PuffRack", seconds = 2.4, movesAt = 0 },
	-- two copies hoist them on their shoulders and carry them back to the door, a third runs behind (user 2026-12-25: "just have it
	-- where he walks back to the door on the shoulders of the clones"); there they burst, and the last steps are their own
	GaleLeave = { acted = "GaleLeave", from = "Senpu", seconds = 24, movesAt = 1.0, carried = true, soundtrack = "rbxassetid://78937958208597" },
	-- on the knees; the scream, the fist; the headband tied again; a smoke bomb
	-- THE GOLDEN KING SET'S (client Meet/WukongLeaves). The bar back in the rack in two snaps of cloud
	CloudRack = { acted = "CloudRack", seconds = 2.4, movesAt = 0 },
	-- (THE WARRIOR QUEEN SET'S: the bar back in the rack in two blooms of flame, client Meet/QueenWalk)
	FireRack = { acted = "FireRack", seconds = 2.4, movesAt = 0 },
	-- she walks back at once, and on the way past a strap brings one of the men along on her shoulder (client Meet/QueenLeaves)
	BeltLeave = { acted = "BeltLeave", from = "Brunhild", seconds = 24, movesAt = 0, carried = true, soundtrack = "rbxassetid://102660559550445" },
	-- after a miss: asleep on her shield over four men's heads, and tipped onto her feet where she waits (client Meet/QueenFail)
	ShieldLeave = { acted = "ShieldLeave", from = "Brunhild", seconds = 24, movesAt = 0.35, carried = true, settles = 1.50, soundtrack = "rbxassetid://109171324761492" },
	-- two fingers to the brow, and gone (user 2026-12-25: "his final yell, then instant transmissions out")
	CloudLeave = { acted = "CloudLeave", from = "Wukong", seconds = 2.3, movesAt = 0.80, soundtrack = "rbxassetid://80336056587365" },
	-- the last rock kicked away, and off with the tail lashing
	KingRage = { acted = "KingRage", from = "Wukong", seconds = 3.9, movesAt = 2.2, soundtrack = "rbxassetid://84062833605234" },
	GaleRage = { acted = "GaleRage", from = "Senpu", seconds = 5.0, movesAt = 3.35, soundtrack = "rbxassetid://132132016007101" },
} :: { [string]: Leave }

-- The scene over a quick re-rack (above), by the set-up's name (StationAnimationConfig.QuickReracks).
-- Someone carried off (Leaves `carried`) turns over this many studs: within the usual step and a half the men round them were
-- whipped about (user 2026-12-29, "a lot of stuttering").
EntranceConfig.CarriedTurnStuds = 9
EntranceConfig.RackScenes = { ShadowStep = "ShadowRack", PuffIn = "PuffRack", LeapIn = "CloudRack", FireIn = "FireRack" } :: { [string]: string }

EntranceConfig.Order = {
	"Default", "Swagger", "ArmUp", "Hype", "Airplane", "Stomp", "RaiseRoof", "CrowdLift", "SuperHeavy", "WarCry",
}

-- The walk style covers only the last stretch of the walk out (studs), out on the platform where everyone watches; before
-- that the lifter walks at the usual speed. The whole State walk out is about 55 studs, so a slow walk style all the way
-- would add over 10 seconds to every attempt. [Claude's number, 2026-11-08]
EntranceConfig.StyleWalkStuds = 16

-- Meets where the hype move plays (the walk style plays at every meet): every meet (user 2026-11-12: Local and Regional
-- get the entrances too, "no flashy cinematic, just to keep local and regionals quick but still a little styleish"; it was
-- State only, user 2026-11-08). The coach's ritual and its film-look walk-out shots stay State only. Keyed by the meet's
-- level name, as CheerConfig.MeetLevels.
EntranceConfig.HypeMeetLevels = { Local = true, Regional = true, State = true, Nationals = true } :: { [string]: boolean }

-- (Now only for a walk-out with no hype move, at a meet without them; every meet has them since 2026-11-12.)
-- Local and Regional meets, where no hype move plays: everyone's quick "game face" over the last steps of the walk out
-- (user 2026-11-08: those walk-outs "too bland, and not smooth", but not flashy or long). Two chalky claps, then both hands
-- tap the belt, arms only, so the legs keep walking; timed to end as the walk does, so it adds no time. `clapSeconds`: the
-- claps' moments in it (the ChalkClap sound). An empty id skips it (until it is uploaded).
export type QuickTouch = {
	animationId: string,
	seconds: number,
	clapSeconds: { number },
	clapVolume: number,
}
EntranceConfig.QuickTouch = {
	animationId = "rbxassetid://97330538941149",
	seconds = 1.5,
	clapSeconds = { 0.32, 0.56 },
	clapVolume = 0.6,
} :: QuickTouch

-- The entrance an id names, or nil for an unknown id.
function EntranceConfig.get(id: string?): Entrance?
	if typeof(id) ~= "string" then
		return nil
	end
	return EntranceConfig.Entrances[id]
end

-- Whether a walk style is uploaded and usable (computer lifters pick from these).
function EntranceConfig.hasWalk(entrance: Entrance): boolean
	return entrance.walkAnimationId ~= nil and entrance.walkAnimationId ~= "" and entrance.walkSpeed ~= nil
end

-- The uploaded walk styles, for computer lifters' random walks (the Default's Roblox walk included).
function EntranceConfig.computerWalks(): { string }
	local ids = {}
	for _, id in ipairs(EntranceConfig.Order) do
		local entrance = EntranceConfig.Entrances[id]
		if id == EntranceConfig.DefaultId or EntranceConfig.hasWalk(entrance) then
			table.insert(ids, id)
		end
	end
	return ids
end

return EntranceConfig
