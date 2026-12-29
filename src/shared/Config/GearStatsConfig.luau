--!strict
--[[
	GearStatsConfig
	Shared / Config

	Gear with stats (GAME_DESIGN.md §35.12, user 2026-11-06, picked from options): what
	each rarity gives, which lifts each piece helps, and the crates. The server reads
	every number from here, never from a client; the client reads the same list to draw
	the menus. All [PROVISIONAL]: a piece saves only its rarity, so changing a number
	here rebalances every piece already owned, with no save change.

	Gear never raises Competition Number: technique makes a lift easier to perform and
	training speed is technique training only.

	A rarity's `id` is saved in players' inventories, so never rename or reuse one.
]]

local GearStatsConfig = {}

export type Rarity = {
	id: string,
	-- The chance a crate gives this rarity, the same in every crate. They add up to 1.
	odds: number,
	-- Added to effective technique on every lift this piece helps.
	technique: number,
	-- Added to technique training speed on those lifts (0.1 = +10%).
	trainingSpeed: number,
	-- The coins a piece scraps for.
	scrap: number,
	colour: Color3,
	-- Only the rare suits: the one lift it helps, whatever its slot helps otherwise.
	onlyLift: string?,
}

-- One crate at the Shop. Its id is only sent when asking to open one; it is never saved.
export type Crate = {
	id: string,
	-- The WornGearConfig slot of everything inside.
	slot: string,
	-- The ShopConfig category its looks come from, when it isn't the slot's own.
	category: string?,
	name: string,
	-- The menu's short name for it.
	button: string,
	price: number,
	-- The crate model's body colour.
	colour: Color3,
}

local rgb = Color3.fromRGB

-- How many a point of technique is on a screen (user 2026-12-24: "instead of +1 stats say it in a way where it seems like
-- players are getting more"). Only the unit: everything that shows gear technique goes through GearStats.shown.
GearStatsConfig.ShownPerPoint = 10

-- Lowest to highest.
GearStatsConfig.Rarities = {
	{ id = "Common", odds = 0.60, technique = 1, trainingSpeed = 0.02, scrap = 500, colour = rgb(176, 178, 186) },
	{ id = "Uncommon", odds = 0.25, technique = 1.5, trainingSpeed = 0.03, scrap = 1000, colour = rgb(84, 200, 96) },
	{ id = "Rare", odds = 0.10, technique = 2, trainingSpeed = 0.05, scrap = 2000, colour = rgb(70, 146, 255) },
	{ id = "Epic", odds = 0.04, technique = 3, trainingSpeed = 0.07, scrap = 4000, colour = rgb(176, 96, 240) },
	{ id = "Legendary", odds = 0.01, technique = 4, trainingSpeed = 0.10, scrap = 8000, colour = rgb(250, 206, 36) },
} :: { Rarity }

-- WornGearConfig slot -> the lifts a piece in it helps. Every lift has three pieces.
GearStatsConfig.SlotLifts = {
	KneeSleeves = { Squat = true },
	Belt = { Squat = true, Bench = true, Deadlift = true },
	WristWraps = { Bench = true, Deadlift = true },
	BenchShirt = { Bench = true },
	Singlet = { Squat = true, Bench = true, Deadlift = true },
} :: { [string]: { [string]: boolean } }

--[[
	The rare suits (GAME_DESIGN §35.10, §35.12): the supportive gear of equipped lifting, a meet's rarest drop, never in a crate.
	Each is a rarity of its own with one look. +15 on its one lift; the squat and deadlift suits go in the singlet's slot
	and replace it, the bench shirt has its own slot under the singlet. No training speed, and 5,000 coins if scrapped (Claude's
	choices, 2026-11-06, open to change). The drop chances are MeetLevelConfig's. An id is saved: never rename or reuse one.
]]
export type Suit = Rarity & { slot: string, look: string, name: string }
GearStatsConfig.Suits = {
	{ id = "SquatSuit", name = "SQUAT SUIT", odds = 0, technique = 15, trainingSpeed = 0, scrap = 50000, colour = rgb(255, 96, 60),
		onlyLift = "Squat", slot = "Singlet", look = "suit_squat" },
	{ id = "BenchShirt", name = "BENCH SHIRT", odds = 0, technique = 15, trainingSpeed = 0, scrap = 50000, colour = rgb(255, 96, 60),
		onlyLift = "Bench", slot = "BenchShirt", look = "shirt_bench" },
	{ id = "DeadliftSuit", name = "DEADLIFT SUIT", odds = 0, technique = 15, trainingSpeed = 0, scrap = 50000, colour = rgb(255, 96, 60),
		onlyLift = "Deadlift", slot = "Singlet", look = "suit_deadlift" },
} :: { Suit }

--[[
	The coach's test (user's picks, 2026-11-06): a rare suit is locked until passed. Three attempts in the gear, on its own lift, at
	these shares of the player's Competition Number; every one must be good. A try costs the wait, passed or not, counted from when
	it starts, so walking out can't dodge a fail.
]]
GearStatsConfig.SuitTest = {
	Shares = { 1.0, 1.05, 1.10 },
	WaitSeconds = 24 * 60 * 60,
	-- In Studio, so a test does not wait a day.
	StudioWaitSeconds = 20,
}

-- The coach's cutscene (client SuitCutscene): its art (art/scripts/make_cutscene_art.py).
GearStatsConfig.CutsceneArt = {
	Bubble = "rbxassetid://111472851400982",
	Panel = "rbxassetid://101738144418251",
}

--[[
	THE LEGENDARY SETS (user 2026-12-23: "let's have it in sets as in same animation for knee sleeves singlets etc ... if a
	lifter has a full lava set they get technique additions or something"). A set's looks are ShopConfig items with `set`;
	each comes out of its own crate as a Legendary. Wearing one in every slot listed gives `technique` more on every lift.
	The bonus is [PROVISIONAL] and small on purpose: a Legendary piece already gives +4, so a full set is +12 on each lift.
]]
export type Set = {
	id: string,
	name: string,
	slots: { string },
	technique: number,
	colour: Color3,
	-- The cutscene its pieces play when won (client LegendaryReveal), or nil for none.
	scene: string?,
	-- A character's own set, earned with their quests: its gear has QuestGear's numbers.
	questGear: boolean?,
}
--[[
	A CHARACTER'S GEAR (user 2026-12-24: "the anime quest gear should be like a second best gear under the equipped suits and
	shirts"): saved as Legendary, but a little better than a crate's Legendary, and far under a suit's or bench shirt's +15 on
	its lift. A whole set is +17 on every lift (Lava +14); a suit with a belt and sleeves of a set is +25 on its own lift.
	[PROVISIONAL]
]]
GearStatsConfig.QuestGear = { technique = 5, trainingSpeed = 0.12 }
GearStatsConfig.Sets = {
	{ id = "Lava", name = "LAVA SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2,
		colour = rgb(255, 118, 22), scene = "LavaForge" },
	-- (paid by Halden Reed's quest line, never in a crate: its ShopConfig looks are rewardOnly)
	{ id = "Ferry", name = "LAST FERRY SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(255, 186, 84) },
	-- (paid by Rorik Drumm's quest line)
	{ id = "Drum", name = "FULL VOLUME SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(255, 92, 186) },
	-- (paid by Ryo Tachi's quest line)
	{ id = "Ryo", name = "LAST ECLIPSE SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(128, 108, 255) },
	-- (paid by Haruki Senpu's quest line)
	{ id = "Senpu", name = "GOLD GALE SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(255, 176, 36) },
	-- (paid by Sun Wukong's quest line)
	{ id = "Wukong", name = "GOLDEN KING SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(255, 196, 62) },
	-- (paid by Brunhild's quest line)
	{ id = "Brunhild", name = "WARRIOR QUEEN SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(236, 72, 92) },
	-- (paid by Posy Hexham's quest line)
	{ id = "Hive", name = "GOLDEN HIVE SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2, questGear = true,
		colour = rgb(255, 178, 40) },
	-- (the Winter Crate's rare drop, PlateDesignConfig.Crates; its Santa Hat is looks only and not one of the four)
	{ id = "Santa", name = "SANTA SET", slots = { "Belt", "KneeSleeves", "WristWraps", "Singlet" }, technique = 2,
		colour = rgb(255, 84, 84), scene = "SantaFactory" },
} :: { Set }

-- Gear's total technique training speed on one lift stops here.
GearStatsConfig.MaxTrainingSpeed = 0.25

-- One crate per item (user 2026-11-06: "every item to have its own crate"). [PROVISIONAL] all the same price.
GearStatsConfig.Crates = {
	{ id = "Belt", slot = "Belt", name = "BELT CRATE", button = "BELT", price = 5000, colour = rgb(28, 44, 100) },
	{ id = "WristWraps", slot = "WristWraps", name = "WRIST WRAP CRATE", button = "WRIST", price = 5000, colour = rgb(150, 28, 36) },
	{ id = "Singlet", slot = "Singlet", name = "SINGLET CRATE", button = "SINGLET", price = 5000, colour = rgb(16, 110, 110) },
	{ id = "KneeSleeves", slot = "KneeSleeves", name = "KNEE SLEEVE CRATE", button = "SLEEVES", price = 5000, colour = rgb(44, 46, 54) },
} :: { Crate }
--[[
	KNEE WRAPS ARE NOT IN THE GAME (user 2026-12-28: "make sure players cant just unlock a knee wrap ... remove them from all
	public things. knee wraps are going to a completly different thing, like a whole new crate, when i say to make em"). No shop
	crate, no reward, no crate's contents. The looks and models stay in the project for that later crate. Anyone who already had
	a pair or an unopened knee wrap crate has knee sleeves in their place, of the same rarity: the save keeps what it had, and
	GearStats.shownLook / GearStats.crate swap it as it is read.
]]
GearStatsConfig.RetiredCrates = { KneeWraps = "KneeSleeves" } :: { [string]: string }
GearStatsConfig.RetiredLooks = {
	wraps_knee_navy = "sleeves_black", wraps_knee_red = "sleeves_black", wraps_knee_grey = "sleeves_black",
	wraps_knee_green = "sleeves_black", lava_knee_wraps = "lava_sleeves", ferry_knee_wraps = "ferry_sleeves",
} :: { [string]: string }
-- How many stat pieces a player can hold: a full inventory has to scrap before opening another crate.
GearStatsConfig.MaxPieces = 100

-- The crate's sounds, played on the player's own screen: Drop, Rattle and Open through its intro, Tick for the reel's
-- cards passing, Big for Epic and up.
GearStatsConfig.Sounds = {
	Open = "rbxassetid://78601167944819",
	Big = "rbxassetid://93621931694016",
	Tick = "rbxassetid://77524292668778",
	Drop = "rbxassetid://89711320801766",
	Rattle = "rbxassetid://104195321031097",
}
GearStatsConfig.BigFrom = "Epic"

--[[
	The crate's intro before the reel (client ShopMenu, user 2026-11-06), in seconds: it drops onto the
	platform, rattles, its latches snap, its lid flies up and a circle of light fills the panel.
]]
--[[
	The character opening a crate from the Inventory (GAME_DESIGN §40.3, user 2026-11-19 / 2026-11-29: "your character
	lifts the crate up, puts it down and unlocks it"; then "he just puts it down. then opens it"): the animation Crate_Open
	(art/scripts/crate_animations.py; it starts holding the crate), the crate's size and distance when no grip can be
	measured, and the moments the client moves the crate on (seconds into the animation; they match crate_animations.py's
	EVENTS). With AnimationId "" the crate drops in by itself instead (CrateIntro, below).
]]
GearStatsConfig.CrateOpen = {
	AnimationId = "rbxassetid://98396192008384", -- (uploaded 2026-11-29 with the user's OK)
	-- the crate's size against the Shop's model, and its centre's distance in front of the character (studs)
	Scale = 0.4,
	Ahead = 2.05,
	-- (the crate is in the hands from the start, user 2026-11-29: "he just puts it down. then opens it")
	SetDown = 0.75,
	Latches = 1.05,
	Lid = 1.25,
	-- the light starts here and fills the screen in CrateIntro.FlashSeconds
	Flash = 1.6,
}

GearStatsConfig.CrateIntro = {
	DropSeconds = 0.4,
	DropHeight = 8,
	BounceSeconds = 0.3,
	BounceHeight = 0.2,
	RattleSeconds = 0.75,
	RattleDegrees = 3,
	-- Each latch, the second starting this long after the first.
	LatchSeconds = 0.14,
	LatchGap = 0.14,
	-- The lid starts this long after the first latch.
	LidAfter = 0.32,
	LidSeconds = 0.42,
	LidDegrees = 105,
	LatchDegrees = 100,
	-- The light starts this long after the lid and takes this long to fill the panel, then this long to fade off the reel.
	FlashAfter = 0.12,
	FlashSeconds = 0.34,
	FadeSeconds = 0.3,
}

--[[
	The reel a crate opens with (client ShopMenu, user 2026-11-06). Display only: the server
	has already rolled what is inside, and the reel lands on that. The other cards are rolled
	on the same odds, so the reel never fakes a near miss.
]]
GearStatsConfig.Reel = {
	Seconds = 5.5,
	-- How many cards the strip has, and which one is the prize (some after it, so it doesn't end on the prize).
	Cards = 34,
	PrizeAt = 29,
	-- In the Shop's design size: the card, the gap between cards, and how far off the middle of the prize the marker may stop.
	CardWidth = 170,
	CardHeight = 210,
	Gap = 8,
	StopOffset = 60,
	-- The tick as each card passes, at most this many a second.
	TicksPerSecond = 18,
	-- How long the prize stays under the marker before the result shows.
	HoldSeconds = 0.9,
	-- THE GOLD ??? CARD (user 2026-12-26: "make sure the first crate the lifter opens, shows like a legendary item, have it like a
	-- ??? tho"). Every legendary in a reel is one: a dark shape behind "???". A player's first crate always has two at these
	-- places. They only flash by while the reel is fast (user 2026-12-27: "i dont like how the first crate opening immeddiately
	-- holds the legendary in front, it is supposed to just flash by"), and are out of sight long before it stops, so it never
	-- looks like one was nearly won.
	Mystery = { Words = "???", Cards = { 12, 21 } },
}

do
	local total = 0
	for _, rarity in ipairs(GearStatsConfig.Rarities) do
		total += rarity.odds
		assert(rarity.scrap > 0 and rarity.scrap == math.floor(rarity.scrap), "[GearStatsConfig] a scrap value is unusable")
	end
	assert(math.abs(total - 1) < 1e-9, "[GearStatsConfig] the crate's odds do not add up to 1")
	for _, crate in ipairs(GearStatsConfig.Crates) do
		assert(GearStatsConfig.SlotLifts[crate.slot] ~= nil, "[GearStatsConfig] a crate holds an unknown item")
	end
end

return GearStatsConfig
