--!strict
--[[
	PlayerProfileSchema
	Server / PlayerData

	Defines the SHAPE of persistent player data, and how old saves are brought
	forward when that shape changes.

	This module is pure data and pure functions. It performs no DataStore work and
	knows nothing about ProfileStore, so the schema can be reasoned about and
	migrated without touching persistence.

	WHAT IS AND IS NOT IN HERE

	Version 1 contains only fields whose values are actually decided: forecasted
	maxes, technique stats and bodyweight, all drawn from StartingValuesConfig.

	Fatigue, buffs, meet progression, titles,
	cosmetics, coaches and origins are all coming (coins arrived in version 12,
	the Shop inventory in 13, worn gear in 14, meet titles in 15, ladder
	points in 16, per weight class in 17, State qualifications in 18),
	and GAME_DESIGN.md Q3 lists
	them, but their SHAPES are undefined. Guessing a shape now would mean
	migrating away from that guess later. The migration system below is what makes
	adding them safe, so each is added when its system is built.

	STORAGE RULES (enforced by validateTemplate below)

	ProfileStore saves to a DataStore as JSON, so stored values may only be
	numbers, strings, booleans, or tables of those. No Instances, no Vector3 or
	other userdata, no functions, and no arrays with gaps.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local StartingValuesConfig = require(ConfigFolder:WaitForChild("StartingValuesConfig"))
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))

local WeightClassConfig = require(ConfigFolder:WaitForChild("WeightClassConfig"))
local MeetLevelConfig = require(ConfigFolder:WaitForChild("MeetLevelConfig"))
local CoinConfig = require(ConfigFolder:WaitForChild("CoinConfig"))

local ProgressionFolder = Shared:WaitForChild("Progression")
local ResourceRegeneration = require(ProgressionFolder:WaitForChild("ResourceRegeneration"))
local DayKey = require(ProgressionFolder:WaitForChild("DayKey"))
local WeightClass = require(ProgressionFolder:WaitForChild("WeightClass"))
local MeetCnAllowance = require(ProgressionFolder:WaitForChild("MeetCnAllowance"))

local PlayerProfileSchema = {}

--[[
	Bump this whenever the shape of ProfileData changes, and add a matching entry
	to the migrations table below (version 9: the meet CN allowance and career;
	version 10: the Competition Budget removed; version 11: the official-meet
	bests for the gym records wall; version 12: the coin wallet; version 13:
	the Shop inventory; version 14: the gear being worn; version 15: meet
	titles in the career; version 16: ladder points in the career; version
	17: ladder points per weight class; version 18: how many times the
	player has qualified for State; version 19: gear with stats; version 20:
	the coach's tests for rare suits; version 21: meet entrances; version 22:
	the player's celebration; version 23: the fail style and the emotes won;
	version 24: walk-outs, celebrations and fail styles collected, with a slot
	for each attempt; version 25: clothes and the gear toggle; version 26: the
	numbered State Champion badges; version 27: the Nationals spots; version
	28: the Worlds spots; version 31: the Kitchen and gain boosts; version 32:
	whether the player has watched the chef scene once; version 33: the luck
	wheel's multiplier, spins and game tries; version 34: meet meals; version
	35: ranks and feat titles; version 36: the cook timer; version 37: inventory
	items: food, medals, trophies; version 38: coaching; version 39: coach bond points and the deadlift style; version
	40: the rare strongman's stat gain boosters and the Titan Pass flag; version 41: the daily login streak and
	today's playtime rewards; version 42: the gym people's jobs and the cook skips; version 47: the first day's step
	and the battle pass (`battlePass`: a save without one gets the template's, by Reconcile); version 48: what was bought
	with Robux (`purchases`); version 49: the technique points meets gave today (`meetTechnique`); version 50: the second
	pan (`kitchen.second`) and the season game passes already used (`purchases.passes`); version 51: the settings page's
	switches (`settings.off`); version 52: luck spins and quest resets bought with Robux and not used yet (`purchases.spins`,
	`purchases.questResets`); version 53: the furthest step of the first day ever reached (`tutorial.best`), so a replay pays no
	gift a second time); version 54: whether they were told, once ever, where a luck spin is used (`settings.spinTold`);
	version 55: whether the coach sent them to the Shop, once ever, when they first had a lot of coins (`settings.gearTold`);
	version 56: the tutorial's three steps and its tips (`tutorial.tips`, `meets`, `missed`).
]]
PlayerProfileSchema.CURRENT_VERSION = 56

--[[
	Renamed from `Forecasted` in version 3. Player-facing terminology is
	Competition Number, per GAME_DESIGN.md section 29.1.

	NOTE THE DELIBERATELY INCOMPLETE RENAME. The in-memory plumbing of the
	difficulty engine and the four phase services still says `forecastedMax` /
	`forecastedMaxKg`, in roughly forty places. Those are function parameters and
	per-attempt snapshot fields, NOT persisted data, so renaming them buys no
	data safety while touching every lifting file in the project. They are left
	for a separate, purely mechanical pass. Only the SAVED field is renamed here,
	because only the saved field needs a migration.
]]
export type CompetitionNumber = {
	-- Kilograms. These ARE the lifter's strength; there is no hidden true value.
	Squat: number,
	Bench: number,
	Deadlift: number,
}

--[[
	UNPROVEN. The stored Competition Scale of a lift nobody has ever made in an
	eligible meet, per GAME_DESIGN.md section 33.8.

	WHY A 0 SENTINEL AND NOT AN ABSENT FIELD. A DataStore stores JSON, and a
	Lua table cannot hold a nil value -- `{ Squat = nil }` IS `{}`. So "absent"
	and "never written" are indistinguishable after a save/load round trip, and
	an optional `number?` would force every reader to handle a case the storage
	layer cannot actually represent. A fixed-shape record with an explicit
	sentinel survives serialization unchanged and reconciles cleanly.

	WHY 0 IS SAFE AS A SENTINEL. Scale is a weight in kilograms that was
	actually loaded on a bar and lifted. 0 kg is not a liftable weight, so it
	can never collide with a legitimate proven value. Any Scale above 0 is a
	real achievement; exactly 0 means there is none.

	0 IS NOT A PROVEN 0 KG LIFT, AND IT IS NOT 25 KG. A new lifter has
	Competition Number 25 kg because training gave them that capability, and an
	unproven Scale because they have never competed. Those are different
	quantities and the gap between them is the normal state of an untested
	lifter, not missing data to be filled in.

	A FALLBACK IS NOT A STORED VALUE. Section 33.4 leaves open what the Scale
	challenge modifier does when no Scale exists, and 25 kg may end up being
	the number a future calculation substitutes. If it does, that substitution
	belongs to the calculation and must never be written back here. Writing it
	would fabricate a successful meet attempt that never happened.
]]
PlayerProfileSchema.UNPROVEN_SCALE = 0

--[[
	Competition Scale, added in version 4. From GAME_DESIGN.md section 33.

	The heaviest weight the lifter has SUCCESSFULLY PROVEN in an eligible meet,
	per lift, in kilograms. Competition Number is what training built; this is
	what competition confirmed. They move independently and neither caps the
	other.

	`UNPROVEN_SCALE` above means the lift has never been proven.

	Lives inside a Build (version 6). Written only by the meet: each good lift
	raises the Scale of the build for the meet's weigh-in class, through
	ProfileOperations.raiseCompetitionScale.
]]
export type CompetitionScale = {
	-- Kilograms, or UNPROVEN_SCALE. Never decreases once above 0.
	Squat: number,
	Bench: number,
	Deadlift: number,
}

--[[
	NO BEST TOTAL YET. Same reasoning as UNPROVEN_SCALE: 0 kg is not a total
	anyone can make, so it can never collide with a real one.
]]
PlayerProfileSchema.NO_TOTAL = 0

--[[
	NO OFFICIAL-MEET BEST YET. Same reasoning as UNPROVEN_SCALE: 0 kg is not a
	liftable weight, so it can never collide with a real one.
]]
PlayerProfileSchema.NO_OFFICIAL_BEST = 0

--[[
	The heaviest GOOD LIFT at an OFFICIAL meet (a meet against other players
	that rewards; never a Solo / Mock Meet), per lift, in kilograms or
	NO_OFFICIAL_BEST. Added in version 11 for the GYM RECORDS wall
	(GAME_DESIGN.md 31.6, user 2026-10-30): the wall's Total is one lifter's
	three bests added up, so each lifter's bests are kept here.

	NOT Competition Scale: Scale also counts Solo meets, which never reach the
	wall. Saved right after the good lift, with or without a total at the end
	(user, 2026-10-30). Never decreases once above 0.
]]
export type OfficialMeetBest = {
	Squat: number,
	Bench: number,
	Deadlift: number,
}

--[[
	A WEIGHT-CLASS BUILD, added in version 6. GAME_DESIGN.md section 29.11,
	"Weight-class builds" (user, 2026-10-28).

	The lifter's progress in ONE weight class. Competition Number and Scale
	live here together, so the profile has one answer to "which build is this".

		competitionNumber   what training built in this class
		competitionScale    the heaviest lift proven in a meet in this class
		bestTotalKg         the best Total from ONE finished meet in this class,
		                    or NO_TOTAL. Personal only: never a record, never the
		                    gym records wall, and never a sum of Scales (33.8)
		meetAllowance       (version 9) how far meets against other players may
		                    still raise each lift's CN, in DAYS saved up
		                    (MeetCnAllowance, section 33.3b)
		officialMeetBest    (version 11) the heaviest good lift per lift at an
		                    official meet in this class, for the gym records wall
]]
export type Build = {
	competitionNumber: CompetitionNumber,
	competitionScale: CompetitionScale,
	bestTotalKg: number,
	meetAllowance: MeetAllowance,
	officialMeetBest: OfficialMeetBest,
}

--[[
	A continuously regenerating resource. See ResourceRegeneration for why a
	timestamp is stored rather than the resource being ticked by a loop.
]]
export type Resource = ResourceRegeneration.Resource

--[[
	The meet CN allowance of one build, added in version 9 (GAME_DESIGN.md
	33.3b, user 2026-10-29). One Resource per lift whose amount is DAYS saved
	up (0 .. ProgressionConfig.MeetCnAllowance.MaxDays), refilling one day per
	24 hours. PER BUILD, so each class keeps its own and restores it on return;
	a new build copies the allowance of the lighter build it copies its
	kilograms from, so moving up never hands out a fresh one.
]]
export type MeetAllowance = {
	Squat: Resource,
	Bench: Resource,
	Deadlift: Resource,
}

--[[
	The lifter's meet career, account-wide, added in version 9.

		localWins   Local meets won (1st place in a meet against at least
		            MeetConfig.OfficialLocalMeetMinimumRealPlayers lifters);
		            they once unlocked Nationals (section 15)
		titles      (version 15) the meet titles earned, by id
		            (MeetLevelConfig.Titles, e.g. "StateChampion") -> how many
		            times: the top 3 at a Regional or State meet (§35.8). Only
		            ProfileOperations.addTitle adds to it.
		ladders     (version 17) the ladder points toward the State
		            Championship, PER WEIGHT CLASS (GAME_DESIGN §36.3,
		            MeetLevelConfig.Ladder): class key ("74 kg") -> Ladder.
		            Points count only for the class they were earned in. A
		            class with no entry has 0 points. Only
		            ProfileOperations.addLadderPoints writes it.
		            (Version 16 had one account-wide `ladder`; version 17
		            moved it into `ladders`.)
		stateQualifications
		            (version 18) how many times the player has qualified for
		            State, in any class and season. While it is 0 the first
		            State needs only MeetLevelConfig.Ladder.FirstStateTarget
		            points (user 2026-11-01). Only
		            ProfileOperations.addLadderPoints adds to it.
		stateChampionBadges
		            (version 26) the numbered State Champion badges (GAME_DESIGN
		            §36.4, MeetLevelConfig.ChampionBadge): season ("2026-11") ->
		            the badge's game-wide number (#1001), or 0 = won, number on
		            its way (the game-wide counter could not be reached yet;
		            ChampionBadges fills it in). At most one per season. Only
		            ProfileOperations.addStateChampionBadge adds one and only
		            fillStateChampionNumber fills a 0.
		nationals   (version 27) the Nationals spots, PER WEIGHT CLASS
		            (GAME_DESIGN §36.4 "The Nationals spot", MeetLevelConfig.
		            Nationals): class key ("74 kg") -> NationalsSpot. A class
		            with no entry has 0 placings. Only
		            ProfileOperations.addNationalsPlacing and
		            markNationalsCompeted write it.
		worlds      (version 28) the Worlds spots, PER WEIGHT CLASS (GAME_DESIGN
		            §39, user 2026-11-17): class key -> WorldsSpot. Earned by
		            winning the class at Nationals. Only
		            ProfileOperations.addWorldsSpot and markWorldsCompeted
		            write it.

	localWins is a lifetime statistic now: ladder points decide State.
]]
export type Career = {
	localWins: number,
	titles: { [string]: number },
	ladders: { [string]: Ladder },
	stateQualifications: number,
	stateChampionBadges: { [string]: number },
	nationals: { [string]: NationalsSpot },
	worlds: { [string]: WorldsSpot },
}

--[[
	One class's road to Nationals (version 27; user 2026-11-17, GAME_DESIGN §36.4).

		placings        top-3 State placings that counted, in this class (a
		                whole number, 0 .. MeetLevelConfig.Nationals.PlacingsTarget).
		                NEVER reset by a new month: they add up until the target.
		qualified       reached the target: the class's Nationals spot. Kept,
		                however long, until the player competes at Nationals
		competedSeason  "" = has not competed at Nationals on this spot yet;
		                otherwise the season ("2026-12") of the first Nationals
		                meet lifted on it. When that season is over the spot and
		                the placings reset to 0 (the player earns it again).
]]
export type NationalsSpot = {
	placings: number,
	qualified: boolean,
	competedSeason: string,
}

--[[
	One class's Worlds spot (version 28; user 2026-11-17, GAME_DESIGN §39: "like the Nationals spot").

		earnedSeason    the season ("2026-11") of the Nationals win that earned it
		competedSeason  "" = has not competed at Worlds on it yet; otherwise the
		                season of the first Worlds meet lifted on it. When that
		                season is over the spot is gone (won again at Nationals).
	A class with an entry holds its spot until then, however long.
]]
export type WorldsSpot = {
	earnedSeason: string,
	competedSeason: string,
}

--[[
	One class's ladder points in one season (version 16; per class since 17).

		season     the season the points belong to (MeetLevelConfig.seasonFor,
		           "2026-11"), or "" = NOT STAMPED YET: the points belong to
		           whatever season the player next earns in (old Local wins
		           turned into points wait here for the player's first season)
		points     whole points earned in that season (never negative)
		qualified  reached MeetLevelConfig.Ladder.StateTarget in that
		           season: qualified for that class's State Championship, and
		           extra points stop

	When a season is over, the season just after it counts
	MeetLevelConfig.Ladder.SeasonCarryShare of its points (not qualified);
	any later season counts 0. The next addLadderPoints starts the new season.
]]
export type Ladder = {
	season: string,
	points: number,
	qualified: boolean,
}

--[[
	The player's coins, account-wide, added in version 12 (GAME_DESIGN.md
	30.6, the money system's first build).

		coins         whole coins the player has now; never negative
		earnedTotal   every coin ever added (never goes down)
		spentTotal    every coin ever spent (never goes down)

	WHOLE NUMBERS ONLY. Coins are counted, not measured, so ProfileOperations
	refuses a fraction rather than rounding it away. Only ProfileOperations.
	addCoins / spendCoins change them; nothing sets a balance outright.
]]
export type Wallet = {
	coins: number,
	earnedTotal: number,
	spentTotal: number,
}

--[[
	What the player owns from the Shop, account-wide, added in version 13
	(GAME_DESIGN.md 30.6, the money system's step 4).

		owned   item id (ShopConfig.Items) -> true

	A MAP, NOT A LIST, so "do they own it" is one lookup and a duplicate is
	impossible. Only ProfileOperations.purchaseItem adds to it, together with
	the coins it costs. Ids are never renamed or reused (ShopConfig), so an id
	a later catalogue no longer sells stays owned.
]]
export type Inventory = {
	owned: { [string]: boolean },
	-- What the player wears (version 14): gear slot (WornGearConfig.Slots: "Belt", "KneeSleeves", ...) ->
	-- an owned item id. A slot that is missing is empty. Only ProfileOperations.setWorn writes it, and only
	-- with an item the player owns.
	wearing: { [string]: string },
	-- Gear with stats (version 19, GAME_DESIGN §35.12): piece id -> what it is. Each piece is its own item, so there are
	-- no duplicates. It saves only its rarity, so its stats can be rebalanced (GearStatsConfig). Only
	-- ProfileOperations.openCrate adds one, together with the coins it costs, and scrapPiece removes one.
	pieces: { [string]: StatPiece },
	-- Which piece is worn in a slot; a slot has either this or `wearing`, never both.
	wearingPieces: { [string]: string },
	-- The next piece's number. Only ever goes up, so an id is never reused.
	nextPieceId: number,
	-- The coach's test for each rare suit (version 20, GAME_DESIGN §35.12): suit id -> passed, or when it can next be tried
	-- (os.time). Written only by ProfileOperations.startSuitTrial, endSuitTrial and resetSuitTests.
	suitTests: { [string]: { passed: boolean?, nextTryAt: number? } },
	-- A test running now: the piece on loan for it, and what was worn before. Cleared on the next load if the server went down.
	suitTrial: { pieceId: string, slot: string, before: string?, beforeItem: string? }?,
	-- Meet entrances (walk-outs; version 21, GAME_DESIGN §36.4): entrance id (EntranceConfig) -> true. The Default is
	-- everyone's and never stored. Written only by ProfileOperations.grantEntrance and the spins.
	entrances: { [string]: boolean },
	-- (Versions 21 to 23 kept ONE walk-out, celebration and fail style in `entrance`, `celebration` and `failStyle`; a
	-- reroll. Version 24 moves each into the collections and slots below and clears them, user 2026-11-12.)
	entrance: string?,
	celebration: string?,
	failStyle: string?,
	-- The celebrations and fail styles they have won (version 24, user 2026-11-12: "collect these walk outs,
	-- celebrations, and lift fails"): CelebrationConfig / StationAnimationConfig.FailStyles id -> true. Defaults are
	-- everyone's and never needed here. Only ever added to, by ProfileOperations.grantLoadoutItem (the spins, the admin).
	celebrations: { [string]: boolean },
	failStyles: { [string]: boolean },
	-- What they do on each attempt (version 24, LoadoutConfig): kind ("Entrance", "Celebration", "Fail") -> three ids,
	-- for the 1st, 2nd and 3rd attempt. A missing kind or slot is the Default. Written only by
	-- ProfileOperations.setLoadoutSlot (with one they own) and when a spin fills a slot still on the Default.
	loadout: { [string]: { string } },
	-- The emotes they have won (version 23): EmoteConfig id -> true. Free ones are everyone's and never stored. A
	-- collection: only ever added to. Written only by ProfileOperations.spinEmote and adminGiveEmote.
	emotes: { [string]: boolean },
	-- What they wear over the lifter body (version 25, ClothesConfig, user 2026-11-12): kind ("Shirt", "Bottom",
	-- "Shoes") -> { item, colour }. A missing or unknown one reads as ClothesConfig.Default's. Written only by
	-- ProfileOperations.setOutfitPiece.
	outfit: { [string]: { item: string, colour: string } },
	-- Clothes they own that aren't free (for the clothing stores to come): ClothesConfig item id -> true.
	clothes: { [string]: boolean },
	-- The gear toggle (version 25): true wears the gear slots (`wearing`), false the outfit alone. Starts true, so
	-- everyone keeps seeing the gear they had on. Written only by ProfileOperations.setGearOn.
	gearOn: boolean,
}

export type StatPiece = {
	-- A WornGearConfig slot id.
	slot: string,
	-- A GearStatsConfig rarity id.
	rarity: string,
	-- The ShopConfig item whose look it has.
	look: string,
}

-- (The three account-wide Competition Budgets, section 29.9, added in version 3, were removed in
-- version 10: the per-build meet allowance above replaced them.)

--[[
	One account-wide daily allowance, added in version 5. From GAME_DESIGN.md
	section 34.12.

		spentToday         how much of today's allowance has been consumed
		dayKey             the UTC day that figure belongs to
		lastUpdatedUnix    the server time it was last written

	THE DAY KEY IS WHAT MAKES THIS WORK WITHOUT A LOOP. Nothing resets these at
	midnight. A reader compares the stored key against the current one and treats
	a mismatch as "a new day, nothing spent yet". That is why a server restart, a
	daily reset landing mid-session, and a player offline for a week all need the
	same single line of logic and no special cases. Section 34.5 requires the
	phase to be DERIVED from these counters for exactly this reason.

	FRACTIONAL BY DESIGN. Section 34.4's EV accrues continuously, so rounding a
	counter to an integer would silently discard part of an award. Both are
	plain numbers, which a DataStore stores as JSON numbers.

	NO CAP IS STORED HERE. The 4.00 EV daily CN cap (section 34.1, decision 2)
	is config, not profile data. Storing a cap per player would mean a later
	balance change could never reach anyone who already has a profile.

	THE TECHNIQUE ALLOWANCE IS LEGACY DATA (checkpoint 5B.7). Technique training
	has no earning cap, so nothing spends `techniqueAllowance` or reads a limit
	from it. It is kept -- not removed, renamed or migrated -- so every saved
	profile loads unchanged, and the CN plan still rolls and stamps it exactly
	as before.
]]
export type DailyAllowance = {
	spentToday: number,
	dayKey: string,
	lastUpdatedUnix: number,
}

--[[
	The three per-lift training-time accumulators, added in version 5. From
	GAME_DESIGN.md section 34.12.

	Hours of station CN training spent on each lift today. These feed the per-lift
	diminishing-efficiency function H(t) of section 34.4, and they are REQUIRED
	rather than derivable: H(t) is scoped per lift while the EV cap is scoped per
	account, so `t` cannot be recovered from either allowance above.

	UNCAPPED, DELIBERATELY. These shape efficiency; they never stop training.
	Section 34.3 is explicit that there is no hard daily training-hour limit, so
	nothing bounds them and a reader must not treat a large value as corrupt.

	SWITCHING LIFTS PRESERVES ALL THREE. Section 34.12: a player who trains Squat
	for two hours, switches to Bench, and later switches back resumes Squat at
	t = 2.00 rather than at zero. That falls out of storing the hours per lift and
	resetting only on a day change -- there is no switch handler to get wrong,
	because there is no switch handler at all.

	ONE SHARED DAY KEY, NOT THREE. The three lifts always roll over together,
	because they roll over with the calendar and not with anything per-lift. Three
	keys would permit a state the game cannot produce.

	THE LIFT NAMES SHARE A TABLE WITH `dayKey` AND `lastUpdatedUnix`, which is the
	flat shape section 34.12 specifies. It is safe because ProgressionConfig.Lifts
	is Squat, Bench and Deadlift, none of which can collide with a bookkeeping
	key. A fourth lift would have to respect the same rule.
]]
export type TrainingTimeToday = {
	Squat: number,
	Bench: number,
	Deadlift: number,
	dayKey: string,
	lastUpdatedUnix: number,
}

export type Technique = {
	-- Unbounded raw values. Always read through TechniqueCurve, never directly.
	SquatControl: number,
	DepthAwareness: number,
	StartControl: number,
	PressPower: number,
	--[[
		The Deadlift's one stat: its typing pull reads none (GAME_DESIGN 34.6,
		34.9). PullStrength, added in version 2, was removed in version 7.
	]]
	Lockout: number,
}

--[[
	TODAY'S DAILY QUESTS, added in version 29 (GAME_DESIGN §40.6, user 2026-11-19). One quest per lift from its coach:
	make QuestConfig.GoodLiftsNeeded good lifts of that lift in meets today. Account-wide, one day key (DayKey, the same
	UTC day as the training cap): a different day means a fresh, empty set, so nothing carries over.

	Written only by ProfileOperations.addQuestGoodLifts (a meet's save), ProfileOperations.takeQuest (asking the coach)
	and, later, a paid reset. `taken` was added in version 30.
]]
export type DailyQuests = {
	-- The day these counts belong to (DayKey), or DayKey.UNSTAMPED before the first quest progress.
	dayKey: string,
	-- Good lifts made in meets today, per lift.
	goodLifts: { Squat: number, Bench: number, Deadlift: number },
	-- Whether today's quest for that lift is finished and paid.
	done: { Squat: boolean, Bench: boolean, Deadlift: boolean },
	-- The day the one paid reset was used (GAME_DESIGN §40.6, not sold yet), or unstamped.
	paidResetDayKey: string,
	-- Whether the player asked that coach for today's quest (it then shows on their quest tracker). Version 30.
	taken: { Squat: boolean, Bench: boolean, Deadlift: boolean },
}

--[[
	THE KITCHEN'S COOKER, added in version 31 (GAME_DESIGN §40.7, user 2026-11-19). One cook at a time; it cooks by the
	server clock, so it finishes while the player is away or offline. `steaks` 0 = empty.

	Written only by ProfileOperations.startCook (pays and starts it) and eatSteak (empties it).
]]
export type Kitchen = {
	-- Steaks cooking (or cooked and waiting to be eaten); 0 when the cooker is empty.
	steaks: number,
	-- Server time the cook started, and when it is ready (0 when empty).
	startedAt: number,
	readyAt: number,
	-- (version 32) Whether the player has watched the chef scene to the end once: after that it can be skipped
	-- (user 2026-11-21: "Skip after first time"). Written only by ProfileOperations.markChefSceneSeen.
	sceneSeen: boolean,
	-- (version 34) What is in the cooker: "Steak" or "Meal" (meet meals, user 2026-11-23: one cook at a time, so the
	-- cooker holds one kind; `steaks` is then the count of that kind). "Steak" when empty.
	kind: string,
	-- (version 42) Cook skips won from the gym people (user 2026-12-23): each finishes one cook at once
	-- (ProfileOperations.useCookSkip).
	skips: number,
	-- (version 50) The second pan (the SECOND PAN game pass, StoreConfig): the same fields as the first one's. What is on it
	-- stays theirs even without the pass; only a new cook needs it.
	second: { steaks: number, startedAt: number, readyAt: number, kind: string, hours: number },
}

--[[
	ACTIVE GAIN BOOSTS, added in version 31 (GAME_DESIGN §40.1, §40.7). Each entry: the boost in percent and the server
	time it ends (an ended or zero entry is no boost). GainBoosts reads them; they add together.

	Written only by ProfileOperations.eatSteak (steak and meal). Boosters will add their own entries.
]]
export type Boosts = {
	-- The steak meal: a TRAINING gain boost (strength and technique). `steaks` is the meal's size, for screens.
	steak: { percent: number, endsAt: number, steaks: number },
	-- (version 34) The meet meal: a MEET gain boost (the strength a finished meet gives). `meals` is its size.
	meal: { percent: number, endsAt: number, meals: number },
	-- (version 40, GAME_DESIGN §45) The rare strongman's Stat Gain Booster in use: raises EVERY stat gain (training and
	-- meets). One at a time: the same size adds its time, a bigger one replaces a smaller (RareStrongmanConfig).
	-- `size` is "Small" / "Big" / "Huge" ("" = none). Written only by ProfileOperations.useItem.
	booster: { percent: number, endsAt: number, size: string },
	-- (version 40) Whether the player owns the Titan Pass (a Robux game pass: +50% to every stat gain, forever). Set
	-- only by the server after MarketplaceService says they own it; never from a client.
	titan: boolean,
}

--[[
	LUCK, added in version 33 (GAME_DESIGN §40.7, user 2026-11-21: the mafia boss cow's wheel). ONE multiplier at a
	time on every rollable (crates, celebration spins, rare suit drops); a new spin replaces it.

	Written only by ProfileOperations.spinLuckWheel, startCowGame, winCowGame and addLuckSpins.
]]
export type Luck = {
	-- The wheel's result in force, and the server time it ends (1 and 0 = none).
	multiplier: number,
	endsAt: number,
	-- The UTC day (DayKey) the free daily spin was last used ("" = never).
	freeDayKey: string,
	-- Spins won from the cow's games (or bought), not used yet.
	spins: number,
	-- The cow's games: the UTC day `gameTries` counts, and the tries used that day.
	gameDayKey: string,
	gameTries: number,
}

--[[
	RANKS AND TITLES (version 35; GAME_DESIGN §41, RankConfig). Account-wide: one rank per player, from the best GL points
	of any real meet total in any weight class. A rank never goes down.

	Written only by ProfileOperations' rank operations (recordRankMeet, claimRankRewards, useFreeCrate, setTitle,
	markTitlesSeen); the server decides every value from the meet's result.
]]
export type Ranks = {
	-- The best real meet total, in GL points, and what it was (hasTotal false = no total yet).
	hasTotal: boolean,
	bestPoints: number,
	bestTotalKg: number,
	bestBodyweightKg: number,
	bestClass: string,
	bestUnix: number,
	-- The highest rank whose rewards have been given (0 = none). Ranks above it up to the reached rank are waiting.
	claimed: number,
	-- Free crates from rank-ups, not opened yet.
	freeCrates: number,
	-- The new-name luck boost (luck x RankConfig.LuckBoost.Factor) lasts until this server time (0 = none).
	luckBoostEndsAt: number,
	-- The title the lifter picked to show ("" = none picked: their newest shows).
	title: string,
	-- Feat titles earned: id -> the server time it was earned.
	feats: { [string]: number },
	-- Titles earned after this server time show NEW on the titles screen.
	titlesSeenUnix: number,
	-- Iron Streak: the UTC day of the last real meet finished, and how many days in a row up to it.
	streakDayKey: string,
	streakDays: number,
}

-- Getting coached (version 38, GAME_DESIGN §40.5): each lift coach's stage with this player (CoachingConfig.Stages) and
-- how many real meets they've lifted with that coach as their active coach (`bond`, kept as a count); and who is active.
-- Version 39 (2026-11-28, "COACH BONDS IN DEPTH"): bond POINTS per coach, the gym owner too (CoachingConfig.Bond: 100
-- levels of 100, no daily limit), and the deadlift style (sumo unlocks at Coach Sumo's bond level
-- CoachingConfig.Sumo.Level).
export type CoachRecord = { stage: string, bond: number }
export type Coaching = {
	-- "Owner" (the gym owner, everyone's free basic coach) or a hired coach's lift ("Squat", "Bench", "Deadlift").
	active: string,
	coaches: { [string]: CoachRecord },
	-- coach id ("Owner", "Squat", "Bench", "Deadlift") -> bond points, all time
	bondPoints: { [string]: number },
	-- "Conventional" or "Sumo"
	deadliftStyle: string,
}

--[[
	DAILY AND PLAYTIME REWARDS (version 41; user 2026-12-19, GAME_DESIGN §47, DailyRewardConfig). Never Competition Number.

		streakDay       the calendar day last claimed (1..DailyRewardConfig.Days; 0 = never claimed)
		lastClaimDayKey the UTC day (DayKey) of that claim ("" = never). A claim on the next UTC day moves on one day; a
		                missed day starts again at Day 1 (user: "Back to Day 1").
		playDayKey      the UTC day `playSeconds` counts
		playSeconds     seconds connected that UTC day (counted by the server, never the client)
		playClaimed     playtime tier id -> true, the tiers claimed that UTC day
		coinBoosts      coin boost size ("1.25", "1.5", "2") -> meets left; a meet that pays coins uses one meet of the
		                biggest (DailyRewardConfig, user 2026-12-19: playtime gives money multipliers "by meets")

	Written only by ProfileOperations' daily reward operations (claimDailyReward, addPlaySeconds, claimPlaytimeReward)
	and the admin's skip/set.
]]
export type DailyRewards = {
	streakDay: number,
	lastClaimDayKey: string,
	playDayKey: string,
	playSeconds: number,
	playClaimed: { [string]: boolean },
	coinBoosts: { [string]: number },
}

-- THE BATTLE PASS (GAME_DESIGN §35.3; what each field is: PassOperations, which is the only writer). Never strength.
export type BattlePass = {
	season: number,
	xp: number,
	premium: boolean,
	free: { [string]: boolean },
	paid: { [string]: boolean },
	bonus: number,
	dayKey: string,
	trainXp: number,
	metToday: boolean,
	waiting: number,
}

--[[
	What was bought with Robux (version 48, PurchaseOperations; ReceiptService writes it).
		receipts      Roblox's ids of the purchases already given, newest last: the same one is never given twice
		premium       battle pass premiums paid for and not used yet; plus: the same for PREMIUM PLUS. Used by the
		              season being played, else kept for the next one
		crates        crate id -> how many paid ones are still owed (the inventory was full)
		passes        (version 50) a season's premium bought as a GAME PASS: Roblox's id of the pass -> true once it was
		              given, so owning it for ever gives that one season once
		spins         (version 52) spins of the Wheel of Luck paid for and not used yet (the ones won are in `luck.spins`)
		questResets   (version 52) RESET DAILY QUESTS paid for and not used yet (QuestReset)
	NEVER CLEAR THESE in a data reset: players paid for them.
]]
export type Purchases = { receipts: { string }, premium: number, plus: number, crates: { [string]: number },
	passes: { [string]: boolean }, spins: number, questResets: number }

-- The plate designs and bar skins (PlateDesignConfig, PlateOperations): id -> when it was given, and the plates and the bar
-- worn ("" = CENTRAL's own).
export type Plates = { owned: { [string]: number }, worn: string, bar: string }

--[[
	THE GYM PEOPLE'S JOBS (version 42, user 2026-12-23; GymQuestConfig, GAME_DESIGN §48).

		dayKey  the UTC day `paid` counts
		paid    jobs paid that day (at most GymQuestConfig.MaxPaidPerDay)
		jobs    person id -> { job (the number in that person's list), progress, state: "Active" | "Ready" | "Paid" }

	A new day clears the paid ones; a job taken stays until it is paid. Written only by ProfileOperations' gym job
	operations.
]]
export type GymQuests = {
	dayKey: string,
	paid: number,
	jobs: { [string]: { job: number, progress: number, state: string } },
}

export type Bodyweight = {
	currentKg: number,
	-- What the player is eating toward. Equal to current means "maintain".
	targetKg: number,
}

export type Meta = {
	-- Unix seconds of first load. 0 in the template, stamped on first session.
	createdUnix: number,
	-- Unix seconds of the most recent session start.
	lastSessionUnix: number,
	sessionCount: number,
}

export type ProfileData = {
	version: number,

	--[[
		ONE BUILD PER WEIGHT CLASS, added in version 6 (GAME_DESIGN.md 29.11).

		Keyed by the class label from WeightClass.resolve ("59 kg" ... "120+ kg"),
		the same keys ProgressionReferenceConfig uses. Until version 6 the
		Competition Number and Scale sat flat on the profile; migrations[5] moved
		them here, under the class the player was in, unchanged.

		THE ACTIVE BUILD IS NOT STORED. It is the class of bodyweight.currentKg,
		derived on every read (ProfileOperations.getActiveBuild), so the profile
		can never hold two answers to "which build is this".

		A meet does NOT use the active build when it writes. It credits the class
		frozen at its weigh-in (section 32.7), so a Scale proven in one class can
		never land in another.

		Builds are created on first entry to a class and kept forever, free; at
		most one per class (ensureBuild below). Nothing deletes a build.
	]]
	builds: { [string]: Build },

	technique: Technique,
	bodyweight: Bodyweight,

	-- Today's coach quests (version 29).
	dailyQuests: DailyQuests,
	kitchen: Kitchen,
	boosts: Boosts,
	luck: Luck,
	ranks: Ranks,
	coaching: Coaching,
	-- The daily login streak and today's playtime (version 41).
	dailyRewards: DailyRewards,
	-- The gym people's jobs (version 42).
	gymQuests: GymQuests,
	-- The battle pass this season (2026-12-27; BattlePassConfig). Missing in older saves: Reconcile fills it from the template.
	battlePass: BattlePass,
	purchases: Purchases,
	-- The plate designs owned and worn (2026-12-27). Missing in older saves: Reconcile fills it from the template.
	plates: Plates,
	-- The set quests (version 43; GymQuestConfig.Lines): person id -> the step they are on, how far along it is, and its
	-- state ("Offer", "Active", "Ready"; step past the last = all done). Kept for good.
	setQuests: { [string]: { step: number, progress: number, state: string } },
	-- Spins at Hype Man since the last Legendary, per kind ("Entrance", "Celebration", "Fail"; version 44). The next one is
	-- sure at CelebrationConfig.Spin.sureWithin.
	spinPity: { [string]: number },
	-- The first day (version 47; TutorialConfig.Steps): the step a new player is on, and whether it is over (done or skipped).
	-- `best`: the furthest step ever reached. Every gift up to it is paid: replaying the tutorial pays only what is past it.
	-- (version 56) `meets` finished and `missed` a lift since it began, and `tips` by id (TutorialConfig.Tips): how often the coach has
	-- brought it up, after how many meets the last time, whether it is done, and whether its gift is paid.
	tutorial: { step: number, done: boolean, best: number, meets: number, missed: boolean,
		tips: { [string]: { told: number, at: number, done: boolean, paid: boolean } } },
	-- Raw technique points earned at meets on the UTC day `dayKey` (version 49; ProgressionConfig.MeetTechnique.DailyCapRaw).
	meetTechnique: { dayKey: string, raw: number },
	-- The player's own choices on the screen (2026-12-26). Missing in older saves: Reconcile fills them from the template.
	-- `burntOutTold`: the coach has told them, once ever, what the day's training limit is (TutorialConfig.Lessons.BurntOut).
	-- `off` (version 51): the settings page's switches they turned off, id -> true (SettingsConfig).
	-- `spinTold` (version 54): they know where a luck spin is used (told at their first one, or they had spun before).
	-- `gearTold` (version 55): the coach sent them to the Shop when they first had a lot of coins (CoinConfig.GearHint).
	settings: { musicOff: boolean, burntOutTold: boolean, spinTold: boolean, gearTold: boolean, off: { [string]: boolean } },

	-- (competitionBudget, added in version 3, was removed in version 10: GAME_DESIGN 29.9.)
	-- (trainingEnergy, added in version 3, was retired in version 8: GAME_DESIGN 29.8.)

	--[[
		DAILY TRAINING ACCOUNTING, added in version 5. GAME_DESIGN.md section
		34.12. Five counters in three records, and all three are ACCOUNT-WIDE --
		not per build slot, not per weight class, not per station, not per
		server -- so they stay outside the `builds` map too.

		The two allowances are account-wide in the quantity they bound. The
		third record holds three PER-LIFT hour counters but is still account
		state: there is one of it per profile, sharing one day key.

		Written only by the CN training award (5B.5, driven by the 5B.6 racks).
		`techniqueAllowance` is LEGACY since 5B.7: technique has no cap, so it
		is never spent; the CN award still rolls and stamps it unchanged.
	]]
	cnAllowance: DailyAllowance,
	techniqueAllowance: DailyAllowance,
	trainingTimeToday: TrainingTimeToday,

	-- Account-wide meet results that are not a build's (version 9).
	career: Career,

	-- Account-wide coins (version 12).
	wallet: Wallet,

	-- Account-wide Shop items (version 13).
	inventory: Inventory,

	meta: Meta,
}

--[[
	The template handed to ProfileStore.New. New profiles receive a deep copy of
	it, and Profile:Reconcile fills in any key missing from an older save.

	Starting values come from StartingValuesConfig so that the "what a new lifter
	begins with" decision stays in one place beside the rest of the balancing
	configuration, rather than being duplicated here.
]]
local template: ProfileData = {
	version = PlayerProfileSchema.CURRENT_VERSION,

	--[[
		EMPTY IN THE TEMPLATE, ON PURPOSE. ProfileStore's Reconcile fills every
		missing key of the template INTO NESTED TABLES TOO, so a template build
		under "59 kg" would be planted into every profile that lacks one -- a
		phantom 25 kg build that a later cut to 59 kg would "restore". The
		starting build is created by ensureBuild instead, which migrate() runs on
		every load, new profiles included. See newBuild for what a new lifter
		starts with.
	]]
	builds = {},

	--[[
		A NEW LIFTER HAS SPENT NOTHING AND TRAINED NO HOURS TODAY.

		Zero spent, zero hours, and an UNSTAMPED day key. Same reasoning as
		meta.createdUnix below: a real day key baked into the template would
		record the day the SERVER started rather than the day the player first
		trained, and every profile that server created would share it.

		UNSTAMPED IS NOT A FREE ALLOWANCE. The sentinel matches no real day, so
		the first read sees a mismatch and resets these counters to zero, which
		is already their value. A no-op, not a grant, and it is why an unstamped
		counter needs no special case in the reader.

		THE STARTING VALUES ARE NOT IN StartingValuesConfig, on purpose. That
		file holds balance decisions -- what a lifter begins with -- and "has not
		yet trained today" is not a balance number. It is the only value these
		counters could possibly start at.
	]]
	cnAllowance = {
		spentToday = 0,
		dayKey = DayKey.UNSTAMPED,
		lastUpdatedUnix = 0,
	},

	techniqueAllowance = {
		spentToday = 0,
		dayKey = DayKey.UNSTAMPED,
		lastUpdatedUnix = 0,
	},

	trainingTimeToday = {
		Squat = 0,
		Bench = 0,
		Deadlift = 0,
		dayKey = DayKey.UNSTAMPED,
		lastUpdatedUnix = 0,
	},

	technique = {
		SquatControl = StartingValuesConfig.Technique.SquatControl,
		DepthAwareness = StartingValuesConfig.Technique.DepthAwareness,
		StartControl = StartingValuesConfig.Technique.StartControl,
		PressPower = StartingValuesConfig.Technique.PressPower,
		Lockout = StartingValuesConfig.Technique.Lockout,
	},

	-- A new lifter has won nothing, has no ladder points in any class, has never qualified for State, has no
	-- State Champion badge and no State placings toward Nationals.
	career = {
		localWins = 0,
		titles = {},
		ladders = {},
		stateQualifications = 0,
		stateChampionBadges = {},
		nationals = {},
		worlds = {},
	},

	-- A new lifter has no coins: they are earned at official meets (GAME_DESIGN 30.6).
	wallet = {
		coins = 0,
		earnedTotal = 0,
		spentTotal = 0,
	},

	-- A new lifter owns nothing from the Shop and wears nothing from it.
	inventory = {
		owned = {},
		wearing = {},
		pieces = {},
		wearingPieces = {},
		nextPieceId = 1,
		suitTests = {},
		entrances = {},
		emotes = {},
		celebrations = {},
		failStyles = {},
		loadout = {},
		outfit = {},
		clothes = {},
		gearOn = true,
		-- Inventory items (version 37, GAME_DESIGN §42): food collected from the chef, medals, trophies.
		items = {},
		nextItemId = 1,
	},

	bodyweight = {
		currentKg = StartingValuesConfig.BodyweightKg,
		--[[
			Confirmed design decision: a new lifter starts at MAINTENANCE, with
			target equal to current bodyweight. They are not automatically
			bulking.

			Players change their target deliberately, later, through the
			bodyweight and nutrition system. Target bodyweight is a choice the
			player makes, never a default the game makes for them.
		]]
		targetKg = StartingValuesConfig.BodyweightKg,
	},

	-- No quest progress yet; an unstamped day reads as a fresh day.
	dailyQuests = {
		dayKey = "",
		goodLifts = { Squat = 0, Bench = 0, Deadlift = 0 },
		done = { Squat = false, Bench = false, Deadlift = false },
		paidResetDayKey = "",
		taken = { Squat = false, Bench = false, Deadlift = false },
	},

	-- An empty cooker and no boosts.
	kitchen = { steaks = 0, startedAt = 0, readyAt = 0, sceneSeen = false, kind = "Steak", hours = 24, skips = 0,
		second = { steaks = 0, startedAt = 0, readyAt = 0, kind = "Steak", hours = 24 } },
	boosts = {
		steak = { percent = 0, endsAt = 0, steaks = 0 },
		meal = { percent = 0, endsAt = 0, meals = 0 },
		booster = { percent = 0, endsAt = 0, size = "" },
		titan = false,
	},
	-- No luck from the wheel yet, the free spin unused, no spins won, no tries used.
	luck = { multiplier = 1, endsAt = 0, freeDayKey = "", spins = 0, gameDayKey = "", gameTries = 0 },
	-- No meet total yet, so no rank, no rewards waiting, no titles, no streak.
	ranks = {
		hasTotal = false,
		bestPoints = 0,
		bestTotalKg = 0,
		bestBodyweightKg = 0,
		bestClass = "",
		bestUnix = 0,
		claimed = 0,
		freeCrates = 0,
		luckBoostEndsAt = 0,
		title = "",
		feats = {},
		titlesSeenUnix = 0,
		streakDayKey = "",
		streakDays = 0,
	},

	-- Coached by the gym owner; no lift coach paid for yet.
	coaching = {
		active = "Owner",
		coaches = {
			Squat = { stage = "none", bond = 0 },
			Bench = { stage = "none", bond = 0 },
			Deadlift = { stage = "none", bond = 0 },
		},
		bondPoints = { Owner = 0, Squat = 0, Bench = 0, Deadlift = 0 },
		deadliftStyle = "Conventional",
	},

	-- Nothing claimed yet, no playtime counted.
	dailyRewards = { streakDay = 0, lastClaimDayKey = "", playDayKey = "", playSeconds = 0, playClaimed = {}, coinBoosts = {} },
	gymQuests = { dayKey = "", paid = 0, jobs = {} },
	-- season 0: not started; the first pass XP starts the season in BattlePassConfig.
	battlePass = { season = 0, xp = 0, premium = false, free = {}, paid = {}, bonus = 0, dayKey = "", trainXp = 0, metToday = false, waiting = 0 },
	purchases = { receipts = {}, premium = 0, plus = 0, crates = {}, passes = {}, spins = 0, questResets = 0 },
	plates = { owned = {}, worn = "", bar = "" },
	setQuests = {},
	spinPity = {},
	tutorial = { step = 1, done = false, best = 1, meets = 0, missed = false, tips = {} },
	meetTechnique = { dayKey = "", raw = 0 },
	settings = { musicOff = false, burntOutTold = false, spinTold = false, gearTold = false, off = {} },

	meta = {
		--[[
			Deliberately 0 rather than os.time(). A timestamp baked into the
			template would record when the SERVER started, not when the player
			first played. PlayerDataService stamps this on first load.
		]]
		createdUnix = 0,
		lastSessionUnix = 0,
		sessionCount = 0,
	},
}

--[[
	Migrations from one version to the next.

		migrations[n] transforms data at version n into version n + 1.

	They run in sequence, so a profile last seen at version 1 can reach version 4
	by running 1 to 2, then 2 to 3, then 3 to 4. Each one must be safe to run on
	real saved data: read the old fields, write the new ones, remove what is dead.

	A STEP MUST EXIST FOR EVERY VERSION GAP, even one Reconcile would already
	cover. migrate() warns and abandons the profile at its old version if it finds
	no step, so a missing entry is not a harmless omission.
]]
local migrations: { [number]: (ProfileData) -> () } = {}

--[[
	True once a profile's Competition Number and Scale live in builds (version
	6). The older steps that wrote the FLAT fields check this, so re-running
	them on an upgraded profile -- the double-migration bug the probe guards
	against -- cannot plant a 25 kg flat table for migrations[5] to file over
	the real build.
]]
local function hasMovedToBuilds(data: ProfileData): boolean
	local builds = (data :: any).builds
	return typeof(builds) == "table"
		and next(builds) ~= nil
		and (data :: any).competitionNumber == nil
		and (data :: any).forecasted == nil
end

--[[
	Version 1 to 2: originally gave every lifter the Deadlift's PullStrength stat
	at 0. That stat was removed in version 7 (migrations[6] deletes it), so this
	step no longer adds it.

	THE STEP ITSELF MUST STAY. migrate() abandons a profile at its old version if
	a gap has no step, so deleting this would strand every version-1 save
	(GAME_DESIGN 34.14, checkpoint 9). It keeps its one remaining job: repairing a
	missing technique table, so the later steps find one.
]]
migrations[1] = function(data: ProfileData)
	if typeof(data.technique) ~= "table" then
		--[[
			Defensive. A v1 save always has this table, but a migration runs against
			whatever is actually in the DataStore, and crashing here would fail the
			load and kick the player rather than repairing their profile.
		]]
		data.technique = {
			SquatControl = StartingValuesConfig.Technique.SquatControl,
			DepthAwareness = StartingValuesConfig.Technique.DepthAwareness,
			StartControl = StartingValuesConfig.Technique.StartControl,
			PressPower = StartingValuesConfig.Technique.PressPower,
			Lockout = StartingValuesConfig.Technique.Lockout,
		}
	end
end

--[[
	Version 2 to 3: the Competition Number progression foundation.

	TWO THINGS HAPPEN HERE, and the first is the one that can lose data.

	1. THE STORED STRENGTH FIELD IS RENAMED.

		forecasted {Squat, Bench, Deadlift}  ->  competitionNumber {...}

	Reconcile() runs BEFORE this and will have created `competitionNumber` from
	the template, which holds 25 kg for each lift. The old `forecasted` table is
	untouched by Reconcile, because the template no longer mentions it.

	So on arrival here a real v2 save looks like:

		forecasted        = { Squat = 180, Bench = 120, Deadlift = 210 }   <- REAL
		competitionNumber = { Squat = 25,  Bench = 25,  Deadlift = 25 }    <- template

	COPYING THE OLD VALUES OVER IS THEREFORE MANDATORY, NOT DEFENSIVE. Skipping
	it would reset every existing lifter to 25 kg. 25 is only ever the default
	for genuinely new lift data.

	SINCE VERSION 6 the template has no flat `competitionNumber` (it moved into
	`builds`), so Reconcile no longer creates it and the "Defensive" branch
	below is the normal path for an old save. The result is the same; the
	flat table then lives only until migrations[5] moves it into a build.

	Each lift is copied independently and only when the old value is a usable
	number, so a save with two good lifts and one corrupt field keeps the two.

	`forecasted` is then removed. It has to go: leaving it would mean two fields
	claiming to be the lifter's strength, and the next person to read the profile
	would have to guess which one won.

	2. THE NEW RESOURCES WERE STARTED FULL (the Competition Budget and Training
	Energy). Both have since been removed (versions 8 and 10), so this part of
	the step no longer does anything.

	IDEMPOTENT. Running this twice is harmless. The second run finds no
	`forecasted` field, finds every `competitionNumber` already a good number,
	and changes nothing.
]]
migrations[2] = function(data: ProfileData)
	-- Already in builds (version 6): the flat field is gone for good, so leave it gone.
	if not hasMovedToBuilds(data) then
		local legacy = (data :: any).forecasted

		if typeof((data :: any).competitionNumber) ~= "table" then
			--[[
				Defensive. Reconcile should always have created this. Building it
				empty lets the copy below fill it, rather than erroring and failing
				the load, which would kick the player instead of repairing them.
			]]
			(data :: any).competitionNumber = {}
		end

		for _, lift in ipairs(ProgressionConfig.Lifts) do
			local saved = if typeof(legacy) == "table" then (legacy :: any)[lift] else nil

			--[[
				Only a finite number above zero is accepted. NaN, infinity, nil, a
				string and a non-positive value all fall through to whatever
				Reconcile put there, which is the 25 kg default.
			]]
			if typeof(saved) == "number" and saved == saved and saved > 0 and saved < math.huge then
				(data :: any).competitionNumber[lift] = saved
			elseif typeof((data :: any).competitionNumber[lift]) ~= "number" then
				(data :: any).competitionNumber[lift] = StartingValuesConfig.Forecasted[lift]
			end
		end

		-- The rename is only complete once the old field is gone. See note 1 above.
		(data :: any).forecasted = nil
	end

	--[[
		This step also used to repair the Competition Budget and Training Energy.
		Both were removed (Training Energy in version 8, the budget in version 10;
		migrations[7] and [9] delete them), so the repairs are gone; the step
		itself stays, as every version gap needs one.
	]]
end

--[[
	Version 3 to 4: Competition Scale arrives.

	EVERY EXISTING PLAYER MIGRATES TO UNPROVEN, WITH NO EXCEPTIONS.

	Nothing is read from the old save, because there is nothing to read. No meet
	system has ever existed, so no profile in the DataStore contains a record of
	a successful meet attempt, and there is no data from which a Scale could
	honestly be derived.

	IT MUST NOT BE SEEDED FROM COMPETITION NUMBER. A player with a 182.5 kg
	Squat CN trained that number; they never proved it under competition. Copying
	it here would fabricate a successful meet attempt, hand them a Scale they did
	not earn, and -- once the section 33.4 challenge modifier exists -- silently
	remove a mechanic from their account. GAME_DESIGN.md section 33.8 settles
	this: migrating players start unproven.

	So this step only guarantees the field exists and is well formed. Reconcile
	normally does that already from the template; doing it here too means the
	migration does not depend on Reconcile's behaviour staying the same.

	REPAIR, NEVER OVERWRITE. A value that is already a usable non-negative
	number is left exactly as found, so running this step twice cannot wipe a
	Scale that a later version legitimately set. Only a wrong shape -- a missing
	table, a string, a NaN, a negative -- is replaced with UNPROVEN.
]]
migrations[3] = function(data: ProfileData)
	-- Already in builds (version 6): there is no flat Scale to repair.
	if hasMovedToBuilds(data) and (data :: any).competitionScale == nil then
		return
	end

	if typeof((data :: any).competitionScale) ~= "table" then
		(data :: any).competitionScale = {}
	end

	for _, lift in ipairs(ProgressionConfig.Lifts) do
		local saved = (data :: any).competitionScale[lift]

		--[[
			A legitimate Scale is a finite number of 0 or more. 0 is the
			UNPROVEN sentinel and is therefore valid, which is why this accepts
			it where the Competition Number migration above requires above-zero.
		]]
		local usable = typeof(saved) == "number"
			and saved == saved
			and saved >= 0
			and saved < math.huge

		if not usable then
			(data :: any).competitionScale[lift] = PlayerProfileSchema.UNPROVEN_SCALE
		end
	end
end

--[[
	Whether a stored counter is a number this system can safely keep.

	Finite, not NaN, and not negative. Shared by both repairs below so the three
	version-5 records cannot drift apart in what they accept.

	ZERO IS VALID, and is the normal value. That is why this accepts it where the
	Competition Number repair in migrations[2] requires above-zero: a spent amount
	of 0 means "nothing used today", not "missing".
]]
local function isUsableCounter(value: any): boolean
	return typeof(value) == "number"
		and value == value
		and value >= 0
		and value < math.huge
end

--[[
	Brings one `{ spentToday, dayKey, lastUpdatedUnix }` record into shape.
]]
local function repairDailyAllowance(data: ProfileData, field: string)
	local record = (data :: any)[field]

	--[[
		THE DAY KEY IS WHAT GIVES `spentToday` ITS MEANING, so an unusable key
		resets the record as a UNIT. A spent amount with no day attached cannot be
		compared against anything, and keeping it beside an UNSTAMPED key would
		leave the profile in a state the reader never produces.

		THE COST IS ONE EXTRA DAY'S ALLOWANCE, AND THAT IS THE RIGHT DIRECTION.
		Resetting may hand a corrupted profile an allowance it already used.
		Stamping today's key instead would freeze whatever `spentToday` happened to
		hold until tomorrow, which on a corrupt 4.00 locks the player out of
		training for a day. Corruption is our bug either way, and our bug should
		not cost a player their day. It is unreachable by any player action: no
		remote, dev trigger or gameplay system can write these fields.
	]]
	if typeof(record) ~= "table" or typeof(record.dayKey) ~= "string" then
		(data :: any)[field] = {
			spentToday = 0,
			dayKey = DayKey.UNSTAMPED,
			lastUpdatedUnix = 0,
		}
		return
	end

	if not isUsableCounter(record.spentToday) then
		record.spentToday = 0
	end

	if not isUsableCounter(record.lastUpdatedUnix) then
		record.lastUpdatedUnix = 0
	end
end

--[[
	Brings the three per-lift hour counters into shape, under one shared day key.

	Same unit-reset rule as the allowances, and for the same reason: hours with no
	day attached are not data worth keeping. Resetting hours is the gentler repair
	of the two, because a lost hour count restores full H(t) efficiency rather
	than removing anything the player earned.
]]
local function repairTrainingTimeToday(data: ProfileData)
	local record = (data :: any).trainingTimeToday

	if typeof(record) ~= "table" or typeof(record.dayKey) ~= "string" then
		local fresh: any = {
			dayKey = DayKey.UNSTAMPED,
			lastUpdatedUnix = 0,
		}

		for _, lift in ipairs(ProgressionConfig.Lifts) do
			fresh[lift] = 0
		end

		(data :: any).trainingTimeToday = fresh
		return
	end

	for _, lift in ipairs(ProgressionConfig.Lifts) do
		if not isUsableCounter((record :: any)[lift]) then
			(record :: any)[lift] = 0
		end
	end

	if not isUsableCounter(record.lastUpdatedUnix) then
		record.lastUpdatedUnix = 0
	end
end

--[[
	Version 4 to 5: the daily training allowances arrive.

	GAME_DESIGN.md section 34.12. Five counters in three records: the account-wide
	CN allowance, the account-wide technique allowance, and the three per-lift
	training-time accumulators that feed H(t).

	NOBODY IS CREDITED FOR TIME THEY DID NOT SPEND AT A STATION.

	Every migrating player arrives with zero spent, zero hours and an UNSTAMPED
	day key. That is not a grant and not a penalty -- it is the only honest
	reading of a save that predates the system. No profile in the DataStore
	records a minute of station training, because no station has ever existed, so
	there is no data from which a part-spent allowance could be derived.

	AN UNSTAMPED KEY IS NOT A FREE ALLOWANCE. The sentinel matches no real day, so
	the first read after this migration resets the counters to zero -- which is
	already their value. The player then has that day's allowance, exactly as they
	would on any later day. Nothing is backdated and nothing accrued while they
	were offline, so section 34.2's no-offline-progression rule holds by
	construction rather than by a check that could be forgotten.

	REPAIR, NEVER OVERWRITE. Same discipline as migrations[3]. A counter that is
	already usable is left exactly as found, so running this step twice cannot
	wipe a day's spending and let it be spent again.

	NOTHING IS CLAMPED TO A CAP HERE, deliberately. The 4.00 EV daily cap is a
	READER's rule (section 34.1, decision 2) and the config carrying it is
	checkpoint 5B.2. A migration that clamped would silently rewrite a player's
	spending because a balance constant moved, which is the quiet data edit the
	repair-never-overwrite rule exists to prevent.
]]
migrations[4] = function(data: ProfileData)
	repairDailyAllowance(data, "cnAllowance")
	repairDailyAllowance(data, "techniqueAllowance")
	repairTrainingTimeToday(data)
end

--[[
	=========================================================================
	WEIGHT-CLASS BUILDS (version 6, GAME_DESIGN.md 29.11)
	=========================================================================
]]

local function isUsableCompetitionNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value > 0 and value < math.huge
end

-- A finite number of 0 or more: a Scale (0 = UNPROVEN) or a best Total (0 = none).
local function isUsableProvenWeight(value: any): boolean
	return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
end

--[[
	The build key for a bodyweight: the weight class label, e.g. "59 kg". Nil
	for a bodyweight that is not a usable positive number.
]]
function PlayerProfileSchema.classKeyFor(bodyweightKg: any): string?
	if not isUsableCompetitionNumber(bodyweightKg) then
		return nil
	end
	return WeightClass.resolve(bodyweightKg).label
end

-- Position of a class key in WeightClassConfig.Classes (1 = lightest), or nil if it is not a class.
local function classIndex(classKey: string): number?
	for index, class in ipairs(WeightClassConfig.Classes) do
		if class.label == classKey then
			return index
		end
	end
	return nil
end

--[[
	A new build. Its Competition Number and meet allowance are copied from
	`from` (the closest lighter build; copied, never shared) or are the
	starting values and a full allowance; its Scale is UNPROVEN and it has no
	best Total and no official-meet bests.

	SCALE, BEST TOTAL AND OFFICIAL-MEET BESTS ALWAYS START EMPTY. Section 29.11:
	proof never carries between classes, so a new build has proven nothing.

	THE ALLOWANCE IS COPIED (user, 2026-10-29, section 33.3b): a used-up
	allowance stays used up in the new class, so moving up never hands out a
	fresh one.
]]
local function newBuild(from: any): Build
	local fromCN = if typeof(from) == "table" and typeof(from.competitionNumber) == "table" then from.competitionNumber
		else nil
	local fromAllowance = if typeof(from) == "table" and typeof(from.meetAllowance) == "table" then from.meetAllowance
		else nil
	local competitionNumber: any = {}
	local competitionScale: any = {}
	local meetAllowance: any = {}
	local officialMeetBest: any = {}

	for _, lift in ipairs(ProgressionConfig.Lifts) do
		local copied = if fromCN then fromCN[lift] else nil
		competitionNumber[lift] = if isUsableCompetitionNumber(copied)
			then copied
			else StartingValuesConfig.Forecasted[lift]
		competitionScale[lift] = PlayerProfileSchema.UNPROVEN_SCALE
		meetAllowance[lift] = if fromAllowance then MeetCnAllowance.copy(fromAllowance[lift]) else MeetCnAllowance.newFull()
		officialMeetBest[lift] = PlayerProfileSchema.NO_OFFICIAL_BEST
	end

	return {
		competitionNumber = competitionNumber,
		competitionScale = competitionScale,
		bestTotalKg = PlayerProfileSchema.NO_TOTAL,
		meetAllowance = meetAllowance,
		officialMeetBest = officialMeetBest,
	}
end

--[[
	Fills in any MISSING part of an existing build. ProfileStore's Reconcile
	cannot reach inside the `builds` map (its keys are not in the template), so
	this is that job for builds.

	ONLY MISSING FIELDS ARE FILLED, never corrupt ones. A NaN Competition
	Number or Scale is left for the operations to refuse, exactly as before
	version 6, rather than quietly replaced on every load.
]]
local function fillMissing(build: any)
	if typeof(build.competitionNumber) ~= "table" then
		build.competitionNumber = {}
	end
	if typeof(build.competitionScale) ~= "table" then
		build.competitionScale = {}
	end
	for _, lift in ipairs(ProgressionConfig.Lifts) do
		if build.competitionNumber[lift] == nil then
			build.competitionNumber[lift] = StartingValuesConfig.Forecasted[lift]
		end
		if build.competitionScale[lift] == nil then
			build.competitionScale[lift] = PlayerProfileSchema.UNPROVEN_SCALE
		end
	end
	if build.bestTotalKg == nil then
		build.bestTotalKg = PlayerProfileSchema.NO_TOTAL
	end
	-- Version 9: a build saved before the meet allowance existed gets a full one.
	if typeof(build.meetAllowance) ~= "table" then
		build.meetAllowance = {}
	end
	for _, lift in ipairs(ProgressionConfig.Lifts) do
		if build.meetAllowance[lift] == nil then
			build.meetAllowance[lift] = MeetCnAllowance.newFull()
		end
	end
	-- Version 11: a build saved before the gym records wall has no official-meet bests.
	if typeof(build.officialMeetBest) ~= "table" then
		build.officialMeetBest = {}
	end
	for _, lift in ipairs(ProgressionConfig.Lifts) do
		if build.officialMeetBest[lift] == nil then
			build.officialMeetBest[lift] = PlayerProfileSchema.NO_OFFICIAL_BEST
		end
	end
end

--[[
	THE ONE PLACE A BUILD IS CREATED. Returns the build for `classKey`, creating
	it on first entry to that class, or nil when `classKey` is not a weight class.

	The rules (GAME_DESIGN.md 29.11, user 2026-10-28):
	  - A class the player has had: its build is returned exactly as saved.
	  - A class entered for the first time: the Competition Number is COPIED
	    from the closest LIGHTER build. Moving up keeps your kilograms (you skip
	    nothing); a class skipped on the way up gets what you had below it.
	  - No lighter build (unreachable today -- every lifter starts in the
	    lightest class): the starting values.
	  - Scale and best Total always start empty: proof never changes class.

	Never deletes or replaces an existing build. Pure: no clock, no Player.
	The future bodyweight system must call this for every class it crosses, so
	each crossed class keeps the numbers the lifter had while in it.
]]
function PlayerProfileSchema.ensureBuild(data: ProfileData, classKey: string): Build?
	local index = classIndex(classKey)
	if index == nil then
		return nil
	end

	if typeof(data.builds) ~= "table" then
		data.builds = {}
	end

	local existing = data.builds[classKey]
	if typeof(existing) == "table" then
		fillMissing(existing)
		return existing
	end

	local from: Build? = nil
	for lighter = index - 1, 1, -1 do
		local below = data.builds[WeightClassConfig.Classes[lighter].label]
		if typeof(below) == "table" and typeof(below.competitionNumber) == "table" then
			from = below
			break
		end
	end

	local created = newBuild(from)
	data.builds[classKey] = created
	return created
end

--[[
	Makes sure the build for the player's CURRENT class exists. Run by migrate()
	on every load, which is how a brand new profile gets its starting build.

	An unusable bodyweight creates nothing: without a class there is no build to
	make, and guessing one would file the numbers under the wrong class.
]]
function PlayerProfileSchema.ensureActiveBuild(data: ProfileData): Build?
	local bodyweight = (data :: any).bodyweight
	local classKey = PlayerProfileSchema.classKeyFor(if typeof(bodyweight) == "table" then bodyweight.currentKg else nil)
	if classKey == nil then
		return nil
	end
	return PlayerProfileSchema.ensureBuild(data, classKey)
end

--[[
	Version 5 to 6: weight-class builds.

	THE FLAT COMPETITION NUMBER AND SCALE MOVE, TOGETHER, INTO ONE BUILD:

		competitionNumber {S, B, D}           ->  builds[classKey].competitionNumber
		competitionScale  {S, B, D}           ->  builds[classKey].competitionScale
		(new)                                 ->  builds[classKey].bestTotalKg = 0

	classKey is the class of the player's CURRENT bodyweight, the only build
	they have ever had (no bodyweight system has ever changed anyone's class).
	Section 33.8: no value is invented and nothing is lost.

	  - Each Competition Number is copied exactly when usable. An unusable one
	    (NaN, missing, not above 0) gets the starting value -- the same repair
	    migrations[2] applies -- because a build must hold a weight the
	    difficulty engine can divide by.
	  - Each Scale is copied exactly when usable (0 = UNPROVEN stays 0). An
	    unusable one becomes UNPROVEN: under-crediting is the safe failure.
	  - bestTotalKg starts at NO_TOTAL. No meet has ever saved a total, so
	    there is nothing to copy.

	Then both flat fields are REMOVED, so the profile has one answer to "what
	is this lifter's Competition Number".

	ANY BUILDS ALREADY PRESENT ARE REPLACED BY THE MOVED ONE. A v5 save has no
	`builds` key at all; Reconcile adds the template's empty table. Starting
	from an empty map guarantees nothing but the real numbers end up there.

	AN UNUSABLE BODYWEIGHT: the class falls back to that of the starting
	bodyweight (every player's class today) with a warning, so the numbers are
	kept rather than dropped.
]]
migrations[5] = function(data: ProfileData)
	local legacyCN = (data :: any).competitionNumber
	local legacyScale = (data :: any).competitionScale

	-- IDEMPOTENT: nothing flat left and builds already filled means it already ran. Change nothing.
	if legacyCN == nil and legacyScale == nil and hasMovedToBuilds(data) then
		return
	end

	local bodyweight = (data :: any).bodyweight
	local classKey = PlayerProfileSchema.classKeyFor(if typeof(bodyweight) == "table" then bodyweight.currentKg else nil)
	if classKey == nil then
		classKey = WeightClass.resolve(StartingValuesConfig.BodyweightKg).label
		warn(string.format(
			"[PlayerProfileSchema] v5 to v6: unusable bodyweight; filing the build under %s",
			classKey :: string
		))
	end

	local competitionNumber: any = {}
	local competitionScale: any = {}
	for _, lift in ipairs(ProgressionConfig.Lifts) do
		local cn = if typeof(legacyCN) == "table" then legacyCN[lift] else nil
		competitionNumber[lift] = if isUsableCompetitionNumber(cn) then cn else StartingValuesConfig.Forecasted[lift]

		local scale = if typeof(legacyScale) == "table" then legacyScale[lift] else nil
		competitionScale[lift] = if isUsableProvenWeight(scale) then scale else PlayerProfileSchema.UNPROVEN_SCALE
	end

	-- (No meet allowance yet: migrations[8] gives every build one in version 9.)
	data.builds = {
		[classKey :: string] = {
			competitionNumber = competitionNumber,
			competitionScale = competitionScale,
			bestTotalKg = PlayerProfileSchema.NO_TOTAL,
		} :: any,
	}

	(data :: any).competitionNumber = nil;
	(data :: any).competitionScale = nil
end

--[[
	Version 6 to 7: PullStrength is removed (GAME_DESIGN 34.6, 34.9, checkpoint 9).

	The Deadlift's typing pull reads no trainable stat any more. Every lifter had
	PullStrength at 0 (it was never trainable), where its curves multiplied by 1,
	so removing it changes nobody's lifting.

	Dropping it from the template is not enough: Reconcile only ADDS missing keys,
	so a saved profile would keep the field for ever. This deletes it. Nothing
	else is read, written or removed: Competition Number, Competition Scale, the
	five technique stats, budgets, Training Energy, bodyweight and meta stay
	exactly as they are.

	IDEMPOTENT: a second run finds no field and changes nothing.
]]
migrations[6] = function(data: ProfileData)
	local technique = (data :: any).technique
	if typeof(technique) == "table" then
		technique.PullStrength = nil
	end
end

--[[
	Version 7 to 8: Training Energy is retired (user, 2026-10-29; GAME_DESIGN
	29.8, 34.13 item 8).

	It limited nothing since section 34 replaced it with the 4.00 EV daily cap and
	no hour limit, and no game code read it. Reconcile only ADDS missing keys, so
	the saved field must be deleted here. Nothing else is read, written or
	removed; the Competition Budget stays (kept for meet CN raises, section 33.3b).

	IDEMPOTENT: a second run finds no field and changes nothing.
]]
migrations[7] = function(data: ProfileData)
	(data :: any).trainingEnergy = nil
end

--[[
	Version 8 to 9: the meet CN allowance and the meet career (user, 2026-10-29;
	GAME_DESIGN 33.3b, 29.10 "The Local meet").

	EVERY BUILD GETS A FULL MEET ALLOWANCE (three days saved up for each lift).
	No meet against other players has ever raised anyone's CN, so nobody has
	used any; full is the honest starting point, as ResourceRegeneration.newFull
	explains for every new allowance. fillMissing does it, so a build that
	already has one keeps it exactly.

	THE CAREER STARTS AT ZERO LOCAL WINS: no Local meet has ever saved a result.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED. Competition Number, Scale, best
	Totals, technique, the daily training counters, bodyweight and meta stay as
	they are. (The old account-wide Competition Budget stayed too, unused, until
	migrations[9] removed it.)

	IDEMPOTENT: a second run finds every allowance and the career present and
	changes nothing.
]]
migrations[8] = function(data: ProfileData)
	local builds = (data :: any).builds
	if typeof(builds) == "table" then
		for _, build in pairs(builds) do
			if typeof(build) == "table" then
				fillMissing(build)
			end
		end
	end
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0 }
	elseif not isUsableCounter(career.localWins) then
		career.localWins = 0
	end
end

--[[
	Version 9 to 10: the Competition Budget is removed (user, 2026-10-29;
	GAME_DESIGN 29.9).

	The three account-wide pools limited meet CN in the old section 29 model;
	section 33 stopped meets awarding that, and the per-build meet allowance
	(version 9) now limits meet CN raises. No game code read the pools after
	that. Reconcile only ADDS missing keys, so the saved field must be deleted
	here. Nothing else is read, written or removed.

	IDEMPOTENT: a second run finds no field and changes nothing.
]]
migrations[9] = function(data: ProfileData)
	(data :: any).competitionBudget = nil
end

--[[
	Version 10 to 11: the official-meet bests for the gym records wall (user,
	2026-10-30; GAME_DESIGN 31.6 "The gym record wall — first build").

	EVERY BUILD GETS EMPTY BESTS (NO_OFFICIAL_BEST for each lift). Nothing
	before this version recorded which good lifts were at official meets, and
	Competition Scale cannot stand in for them (it also counts Solo meets), so
	empty is the honest starting point: under-crediting is the safe failure.
	fillMissing does it, so a build that already has them keeps them exactly.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds every build's bests present and changes nothing.
]]
migrations[10] = function(data: ProfileData)
	local builds = (data :: any).builds
	if typeof(builds) == "table" then
		for _, build in pairs(builds) do
			if typeof(build) == "table" then
				fillMissing(build)
			end
		end
	end
end

--[[
	Version 11 to 12: the coin wallet (user, 2026-10-30; GAME_DESIGN 30.6, the
	money system's first build).

	EVERY PROFILE STARTS WITH 0 COINS. Nothing before this version earned any.
	Reconcile usually adds the template's wallet before this runs; this step
	makes sure one exists and REPAIRS, NEVER OVERWRITES: a usable count (a
	whole number of at least 0) is kept exactly, and only a missing, negative,
	fractional or non-number count becomes 0.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds a usable wallet and changes nothing.
]]
local function isUsableCoinCount(value: any): boolean
	return isUsableCounter(value) and value == math.floor(value)
end

migrations[11] = function(data: ProfileData)
	local wallet = (data :: any).wallet
	if typeof(wallet) ~= "table" then
		(data :: any).wallet = { coins = 0, earnedTotal = 0, spentTotal = 0 }
		return
	end
	for _, field in ipairs({ "coins", "earnedTotal", "spentTotal" }) do
		if not isUsableCoinCount(wallet[field]) then
			wallet[field] = 0
		end
	end
end

--[[
	Version 12 to 13: the Shop inventory (user, 2026-10-30; GAME_DESIGN 30.6,
	the money system's step 4).

	EVERY PROFILE STARTS OWNING NOTHING: nothing could be bought before. This
	step makes sure `inventory.owned` exists and REPAIRS, NEVER OVERWRITES:
	every entry that is a non-empty string id mapped to true is kept; only
	malformed entries (a non-string key, a value other than true) are dropped.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds a clean inventory and changes nothing.
]]
migrations[12] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		(data :: any).inventory = { owned = {} }
		return
	end
	local owned = inventory.owned
	if typeof(owned) ~= "table" then
		inventory.owned = {}
		return
	end
	local bad = {}
	for key, value in pairs(owned) do
		if typeof(key) ~= "string" or key == "" or value ~= true then
			table.insert(bad, key)
		end
	end
	for _, key in ipairs(bad) do
		owned[key] = nil
	end
end

--[[
	Version 13 to 14: the gear being worn (user, 2026-10-30; GAME_DESIGN 30.6,
	the money system's step 5).

	NOBODY WEARS ANYTHING YET: wearing did not exist before. This step makes
	sure `inventory.wearing` exists and REPAIRS, NEVER OVERWRITES: an entry is
	kept when it is a non-empty string slot holding the id of an item the
	player owns; anything else is dropped (nothing else could have written it).
	An inventory that is missing altogether is created empty (as step 12 does).

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds a clean list and changes nothing.
]]
migrations[13] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		(data :: any).inventory = { owned = {}, wearing = {} }
		return
	end
	if typeof(inventory.owned) ~= "table" then
		inventory.owned = {}
	end
	local wearing = inventory.wearing
	if typeof(wearing) ~= "table" then
		inventory.wearing = {}
		return
	end
	local bad = {}
	for slot, itemId in pairs(wearing) do
		if typeof(slot) ~= "string" or slot == "" or typeof(itemId) ~= "string" or inventory.owned[itemId] ~= true then
			table.insert(bad, slot)
		end
	end
	for _, slot in ipairs(bad) do
		wearing[slot] = nil
	end
end

--[[
	Version 14 to 15: meet titles (user, 2026-10-31; GAME_DESIGN §35.8, the
	meet ladder's Regional and State meets).

	NOBODY HAS A TITLE YET: titles did not exist before. This step makes sure
	`career.titles` exists and REPAIRS, NEVER OVERWRITES: an entry is kept when
	it is a non-empty string id with a whole count of at least 1; anything
	else is dropped. A missing career is created (localWins 0), as step 8
	does.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds a clean list and changes nothing.
]]
migrations[14] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {} }
		return
	end
	local titles = career.titles
	if typeof(titles) ~= "table" then
		career.titles = {}
		return
	end
	local bad = {}
	for id, count in pairs(titles) do
		if typeof(id) ~= "string" or id == "" or typeof(count) ~= "number" or count ~= count or count < 1
			or count ~= math.floor(count) or count == math.huge then
			table.insert(bad, id)
		end
	end
	for _, id in ipairs(bad) do
		titles[id] = nil
	end
end

--[[
	Version 15 to 16: ladder points (user, 2026-10-31; GAME_DESIGN §35.8, the
	meet ladder's step 2). Ladder points replace "10 Local wins unlock
	Nationals".

	THE ONE-TIME CONVERSION: each saved Local win (career.localWins) becomes
	MeetLevelConfig.Ladder.PointsPerOldLocalWin points, a Local 1st place, in
	an UNSTAMPED ladder (season ""), so they count in the first season the
	player earns in. Enough of them qualify at once. career.localWins itself
	is kept untouched as a lifetime statistic.

	REPAIRS, NEVER OVERWRITES: a ladder field that is usable is kept; a
	missing or broken field gets its starting value. The conversion only
	fills a ladder that is still untouched (season "", 0 points, not
	qualified), which is all Reconcile can have put there: nothing wrote
	ladder points before version 16. A missing career is created.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run finds a usable ladder that is no longer
	untouched (or has no wins to add) and changes nothing.
]]
migrations[15] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladder = { season = "", points = 0, qualified = false } }
		return
	end
	local ladder = career.ladder
	if typeof(ladder) ~= "table" then
		ladder = { season = "", points = 0, qualified = false }
		career.ladder = ladder
	end
	if typeof(ladder.season) ~= "string" or #ladder.season > 16 then
		ladder.season = ""
	end
	if not isUsableCounter(ladder.points) or ladder.points ~= math.floor(ladder.points) then
		ladder.points = 0
	end
	if typeof(ladder.qualified) ~= "boolean" then
		ladder.qualified = false
	end
	local wins = career.localWins
	if ladder.season == "" and ladder.points == 0 and not ladder.qualified and isUsableCounter(wins) and wins >= 1 then
		ladder.points = math.floor(wins) * MeetLevelConfig.Ladder.PointsPerOldLocalWin
		ladder.qualified = ladder.points >= MeetLevelConfig.Ladder.StateTarget
	end
end

-- Whether a stored ladder's fields are all usable (version 16's shape).
local function isUsableLadder(ladder: any): boolean
	return typeof(ladder) == "table" and typeof(ladder.season) == "string" and #ladder.season <= 16
		and isUsableCounter(ladder.points) and ladder.points == math.floor(ladder.points)
		and typeof(ladder.qualified) == "boolean"
end

--[[
	Version 16 to 17: ladder points per weight class (user, 2026-11-01;
	GAME_DESIGN §36.3). Points now qualify for the State Championship, and
	only in the class they were earned in.

	THE ACCOUNT-WIDE `career.ladder` MOVES INTO `career.ladders`, under the
	class of the player's bodyweight now (the class they lift in), with its
	season, points and qualified flag exactly. An unusable bodyweight files it
	under the starting class, as version 6 did with the builds. An empty
	ladder (unstamped, 0 points, not qualified) is simply dropped: nothing to
	move. Unusable fields of the old ladder count as their starting values.

	REPAIRS, NEVER OVERWRITES: an entry already in `ladders` is kept (the old
	ladder never replaces it); entries that are not a known class or not a
	usable ladder are dropped. A missing career is created.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED (except `career.ladder`, moved).

	IDEMPOTENT: once moved, `career.ladder` is gone and a second run changes
	nothing.
]]
migrations[16] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladders = {} }
		return
	end
	local ladders = career.ladders
	if typeof(ladders) ~= "table" then
		ladders = {}
		career.ladders = ladders
	end
	local bad = {}
	for classKey, ladder in pairs(ladders) do
		if typeof(classKey) ~= "string" or classIndex(classKey) == nil or not isUsableLadder(ladder) then
			table.insert(bad, classKey)
		end
	end
	for _, classKey in ipairs(bad) do
		ladders[classKey] = nil
	end

	local old = career.ladder
	career.ladder = nil
	if typeof(old) ~= "table" then
		return
	end
	local season = if typeof(old.season) == "string" and #old.season <= 16 then old.season else ""
	local points = if isUsableCounter(old.points) then math.floor(old.points) else 0
	local qualified = old.qualified == true
	if season == "" and points == 0 and not qualified then
		return
	end
	local bodyweight = (data :: any).bodyweight
	local classKey = PlayerProfileSchema.classKeyFor(if typeof(bodyweight) == "table" then bodyweight.currentKg else nil)
		or WeightClass.resolve(StartingValuesConfig.BodyweightKg).label
	if ladders[classKey] == nil then
		ladders[classKey] = { season = season, points = points, qualified = qualified }
	end
end

--[[
	Version 17 to 18: State qualifications (user, 2026-11-01; GAME_DESIGN
	§35.8). A player's first State needs fewer ladder points
	(MeetLevelConfig.Ladder.FirstStateTarget), so the career now counts how
	many times the player has qualified for State.

	THE ONE-TIME COUNT: every stored class ladder that is qualified counts
	once, whatever its season (each was one qualification).

	REPAIRS, NEVER OVERWRITES: a usable whole count is kept when it is higher
	than that; a missing or broken one is replaced. Reconcile has already put
	a 0 there (nothing wrote the field before version 18), which the count
	replaces. A missing career is created.

	NOTHING ELSE IS READ, WRITTEN OR REMOVED.

	IDEMPOTENT: a second run counts the same ladders and changes nothing.
]]
migrations[17] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladders = {}, stateQualifications = 0 }
		return
	end
	local counted = 0
	if typeof(career.ladders) == "table" then
		for _, ladder in pairs(career.ladders) do
			if typeof(ladder) == "table" and ladder.qualified == true then
				counted += 1
			end
		end
	end
	local stored = career.stateQualifications
	if isUsableCounter(stored) and stored == math.floor(stored) and stored > counted then
		return
	end
	career.stateQualifications = counted
end

--[[
	Version 18 to 19: gear with stats (user, 2026-11-06; GAME_DESIGN §35.12).

	NOBODY HAS A PIECE YET: pieces did not exist before. This step makes sure the three
	new inventory fields exist and REPAIRS, NEVER OVERWRITES: a piece is kept when its
	three fields are non-empty strings, a worn entry when it names a kept piece for that
	slot; anything else is dropped (nothing else could have written it). `nextPieceId` is
	kept when usable and always above every kept piece's number, so an id is never reused.
	An inventory that is missing altogether is created empty (as step 12 does).

	What the player owns from the Shop and wears from it is NOT read, written or removed.

	IDEMPOTENT: a second run finds clean fields and changes nothing.
]]
migrations[18] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		(data :: any).inventory = { owned = {}, wearing = {}, pieces = {}, wearingPieces = {}, nextPieceId = 1 }
		return
	end
	if typeof(inventory.pieces) ~= "table" then
		inventory.pieces = {}
	end
	local badPieces = {}
	local highest = 0
	for id, piece in pairs(inventory.pieces) do
		local number = if typeof(id) == "string" then tonumber(id) else nil
		if number == nil or typeof(piece) ~= "table" or typeof(piece.slot) ~= "string" or piece.slot == ""
			or typeof(piece.rarity) ~= "string" or piece.rarity == "" or typeof(piece.look) ~= "string" or piece.look == "" then
			table.insert(badPieces, id)
		else
			highest = math.max(highest, number)
		end
	end
	for _, id in ipairs(badPieces) do
		inventory.pieces[id] = nil
	end
	if typeof(inventory.wearingPieces) ~= "table" then
		inventory.wearingPieces = {}
	end
	local badWorn = {}
	for slot, pieceId in pairs(inventory.wearingPieces) do
		local piece = inventory.pieces[pieceId]
		if piece == nil or piece.slot ~= slot then
			table.insert(badWorn, slot)
		end
	end
	for _, slot in ipairs(badWorn) do
		inventory.wearingPieces[slot] = nil
	end
	local stored = inventory.nextPieceId
	if not isUsableCounter(stored) or stored ~= math.floor(stored) or stored <= highest then
		inventory.nextPieceId = highest + 1
	end
end

--[[
	Version 19 -> 20: the coach's tests for rare suits. Nobody has passed one yet, so any suit is now locked: it stays owned but
	comes off, whatever was under it stays gone (the slot is just empty). The ids are written out here, as they were at this version.
]]
migrations[19] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return
	end
	if typeof(inventory.suitTests) ~= "table" then
		inventory.suitTests = {}
	end
	local pieces = inventory.pieces
	local wearingPieces = inventory.wearingPieces
	if typeof(pieces) == "table" and typeof(wearingPieces) == "table" then
		local locked = { SquatSuit = true, BenchShirt = true, DeadliftSuit = true }
		local off = {}
		for slot, pieceId in pairs(wearingPieces) do
			local piece = pieces[pieceId]
			if typeof(piece) == "table" and locked[piece.rarity] then
				table.insert(off, slot)
			end
		end
		for _, slot in ipairs(off) do
			wearingPieces[slot] = nil
		end
	end
end

--[[
	Version 20 -> 21: meet entrances. Nobody owns one yet, so an empty list and the Default in use.
]]
migrations[20] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return
	end
	if typeof(inventory.entrances) ~= "table" then
		inventory.entrances = {}
	end
	if inventory.entrance ~= nil and typeof(inventory.entrance) ~= "string" then
		inventory.entrance = nil
	end
end

--[[
	Version 21 -> 22: the player's celebration. Nobody has spun yet, so the Default (nil).
]]
migrations[21] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) == "table" and inventory.celebration ~= nil and typeof(inventory.celebration) ~= "string" then
		inventory.celebration = nil
	end
end

--[[
	Version 22 -> 23: the fail style and the emotes. Nobody has either yet: the default fails, an empty list.
]]
migrations[22] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return
	end
	if inventory.failStyle ~= nil and typeof(inventory.failStyle) ~= "string" then
		inventory.failStyle = nil
	end
	if typeof(inventory.emotes) ~= "table" then
		inventory.emotes = {}
	end
end

--[[
	Version 23 -> 24: collections and attempt slots (user 2026-11-12). The one walk-out, celebration and fail style they
	had becomes theirs to keep and goes in all three slots, so nothing they do at a meet changes; the old fields are
	cleared. Ids are copied as they are: reads check them against the configs (an unknown one counts as the Default).
	Safe to run twice: a second run finds the old fields empty and the slots already made.
]]
migrations[23] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return
	end
	for _, name in ipairs({ "entrances", "celebrations", "failStyles", "emotes", "loadout" }) do
		if typeof(inventory[name]) ~= "table" then
			inventory[name] = {}
		end
	end
	local moves = {
		{ old = "entrance", owned = "entrances", kind = "Entrance" },
		{ old = "celebration", owned = "celebrations", kind = "Celebration" },
		{ old = "failStyle", owned = "failStyles", kind = "Fail" },
	}
	for _, move in ipairs(moves) do
		local id = inventory[move.old]
		if typeof(id) == "string" and id ~= "" then
			inventory[move.owned][id] = true
			if typeof(inventory.loadout[move.kind]) ~= "table" then
				inventory.loadout[move.kind] = { id, id, id }
			end
		end
		inventory[move.old] = nil
	end
end

--[[
	Version 24 -> 25: clothes and the gear toggle (user 2026-11-12, GAME_DESIGN §38.6). An empty outfit (the defaults),
	no owned clothes, and the gear toggle ON, so nobody's gear disappears. Safe to run twice: nothing set is replaced.
]]
migrations[24] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return
	end
	if typeof(inventory.outfit) ~= "table" then
		inventory.outfit = {}
	end
	if typeof(inventory.clothes) ~= "table" then
		inventory.clothes = {}
	end
	if typeof(inventory.gearOn) ~= "boolean" then
		inventory.gearOn = true
	end
end

--[[
	Version 25 -> 26: the numbered State Champion badges (user 2026-11-16, GAME_DESIGN §36.4).

	A player who ALREADY WON STATE (career.titles.StateChampion) gets their badge for the season they won it in, with its
	number on its way (0): ChampionBadges numbers it when they next join, in the order they come back. Every State meet so
	far ran in November 2026 (the arena opened 2026-11-01, the meet 2026-11-06), so that is the season. Everyone else gets
	an empty list.

	REPAIRS, NEVER OVERWRITES: a usable stored map is kept (only broken entries go); a missing career is created.
	IDEMPOTENT: a second run finds the badge already there and changes nothing.
]]
local FIRST_STATE_SEASON = "2026-11"
migrations[25] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladders = {}, stateQualifications = 0, stateChampionBadges = {},
			nationals = {}, worlds = {} }
		return
	end
	local badges = career.stateChampionBadges
	if typeof(badges) ~= "table" then
		badges = {}
		career.stateChampionBadges = badges
	end
	for season, number in pairs(badges) do
		if typeof(season) ~= "string" or not string.match(season, "^%d%d%d%d%-%d%d$") or typeof(number) ~= "number"
			or number ~= number or number < 0 or number ~= math.floor(number) or number == math.huge then
			badges[season] = nil
		end
	end
	local titles = career.titles
	local wins = if typeof(titles) == "table" then titles.StateChampion else nil
	if typeof(wins) == "number" and wins >= 1 and next(badges) == nil then
		badges[FIRST_STATE_SEASON] = 0
	end
end

--[[
	Version 26 -> 27: the Nationals spots (user 2026-11-17, GAME_DESIGN §36.4 "The Nationals spot").

	Everyone starts at 0 placings in every class (the user's pick: State results from before today do not count).

	REPAIRS, NEVER OVERWRITES: a usable stored map is kept (only broken entries go); a missing career is created.
	IDEMPOTENT: a second run finds the map there and changes nothing.
]]
migrations[26] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladders = {}, stateQualifications = 0, stateChampionBadges = {},
			nationals = {}, worlds = {} }
		return
	end
	local spots = career.nationals
	if typeof(spots) ~= "table" then
		career.nationals = {}
		return
	end
	for classKey, spot in pairs(spots) do
		local placings = if typeof(spot) == "table" then spot.placings else nil
		if typeof(classKey) ~= "string" or typeof(spot) ~= "table" or typeof(placings) ~= "number" or placings ~= placings
			or placings < 0 or placings ~= math.floor(placings) or placings == math.huge
			or typeof(spot.qualified) ~= "boolean" or typeof(spot.competedSeason) ~= "string" then
			spots[classKey] = nil
		end
	end
end

--[[
	Version 27 -> 28: the Worlds spots (user 2026-11-17, GAME_DESIGN §39). Nobody has one yet (Nationals is new).

	REPAIRS, NEVER OVERWRITES: a usable stored map is kept (only broken entries go); a missing career is created.
	IDEMPOTENT: a second run finds the map there and changes nothing.
]]
local function isSeasonText(value: any): boolean
	return typeof(value) == "string" and string.match(value, "^%d%d%d%d%-%d%d$") ~= nil
end
migrations[27] = function(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) ~= "table" then
		(data :: any).career = { localWins = 0, titles = {}, ladders = {}, stateQualifications = 0, stateChampionBadges = {},
			nationals = {}, worlds = {} }
		return
	end
	local spots = career.worlds
	if typeof(spots) ~= "table" then
		career.worlds = {}
		return
	end
	for classKey, spot in pairs(spots) do
		if typeof(classKey) ~= "string" or typeof(spot) ~= "table" or not isSeasonText(spot.earnedSeason)
			or not (spot.competedSeason == "" or isSeasonText(spot.competedSeason)) then
			spots[classKey] = nil
		end
	end
end

--[[
	Version 28 -> 29: today's daily quests (user 2026-11-19, GAME_DESIGN §40.6). Nobody has progress yet.

	REPAIRS, NEVER OVERWRITES: usable stored counts are kept; a missing or broken record or field is set to fresh.
	IDEMPOTENT: a second run finds everything usable and changes nothing.
]]
migrations[28] = function(data: ProfileData)
	local quests = (data :: any).dailyQuests
	if typeof(quests) ~= "table" then
		(data :: any).dailyQuests = { dayKey = "", goodLifts = { Squat = 0, Bench = 0, Deadlift = 0 },
			done = { Squat = false, Bench = false, Deadlift = false }, paidResetDayKey = "" }
		return
	end
	if typeof(quests.dayKey) ~= "string" then
		quests.dayKey = ""
	end
	if typeof(quests.paidResetDayKey) ~= "string" then
		quests.paidResetDayKey = ""
	end
	if typeof(quests.goodLifts) ~= "table" then
		quests.goodLifts = {}
	end
	if typeof(quests.done) ~= "table" then
		quests.done = {}
	end
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		local count = quests.goodLifts[lift]
		if typeof(count) ~= "number" or count ~= count or count < 0 or count == math.huge or count ~= math.floor(count) then
			quests.goodLifts[lift] = 0
		end
		if typeof(quests.done[lift]) ~= "boolean" then
			quests.done[lift] = false
		end
	end
end

--[[
	Version 29 -> 30: which of today's quests the player took from a coach (user 2026-11-19: the quest tracker shows
	"whenever we have a quest"). Nobody has taken one yet.

	REPAIRS, NEVER OVERWRITES: a usable stored flag is kept; a missing or broken one is set to false. A missing quest
	record is left to migration 28's repair (it already ran). IDEMPOTENT.
]]
migrations[29] = function(data: ProfileData)
	local quests = (data :: any).dailyQuests
	if typeof(quests) ~= "table" then
		return
	end
	if typeof(quests.taken) ~= "table" then
		quests.taken = {}
	end
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		if typeof(quests.taken[lift]) ~= "boolean" then
			quests.taken[lift] = false
		end
	end
end

--[[
	Version 30 -> 31: the Kitchen's cooker and the gain boosts (user 2026-11-19, GAME_DESIGN §40.7). Nobody has cooked.

	REPAIRS, NEVER OVERWRITES: usable stored numbers are kept; a missing or broken record or field is set to empty.
	IDEMPOTENT: a second run finds everything usable and changes nothing.
]]
local function isTimeOrCount(value: any): boolean
	return typeof(value) == "number" and value == value and value >= 0 and value ~= math.huge
end
migrations[30] = function(data: ProfileData)
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) ~= "table" then
		kitchen = {}
		(data :: any).kitchen = kitchen
	end
	for _, field in ipairs({ "steaks", "startedAt", "readyAt" }) do
		if not isTimeOrCount(kitchen[field]) then
			kitchen[field] = 0
		end
	end
	local boosts = (data :: any).boosts
	if typeof(boosts) ~= "table" then
		boosts = {}
		(data :: any).boosts = boosts
	end
	if typeof(boosts.steak) ~= "table" then
		boosts.steak = {}
	end
	for _, field in ipairs({ "percent", "endsAt", "steaks" }) do
		if not isTimeOrCount(boosts.steak[field]) then
			boosts.steak[field] = 0
		end
	end
end

--[[
	Version 31 -> 32: whether the player has watched the chef scene once (user 2026-11-21, GAME_DESIGN §40.7: the scene
	can be skipped after the first time). Everyone starts as not having watched it.

	REPAIRS, NEVER OVERWRITES: a stored true or false is kept; anything else (missing) becomes false. A missing kitchen
	record is version 31's to make; it is made here too so the field has somewhere to live.
	IDEMPOTENT: a second run finds a boolean and changes nothing.
]]
migrations[31] = function(data: ProfileData)
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) ~= "table" then
		kitchen = { steaks = 0, startedAt = 0, readyAt = 0 }
		(data :: any).kitchen = kitchen
	end
	if typeof(kitchen.sceneSeen) ~= "boolean" then
		kitchen.sceneSeen = false
	end
end

--[[
	Version 32 -> 33: luck (user 2026-11-21, GAME_DESIGN §40.7: the mafia boss cow's wheel). Nobody has spun: no
	multiplier, the free spin unused, no spins waiting, no game tries used.

	REPAIRS, NEVER OVERWRITES: usable stored values are kept; a missing or broken record or field is set to its empty
	value. IDEMPOTENT: a second run finds everything usable and changes nothing.
]]
migrations[32] = function(data: ProfileData)
	local luck = (data :: any).luck
	if typeof(luck) ~= "table" then
		luck = {}
		(data :: any).luck = luck
	end
	if typeof(luck.multiplier) ~= "number" or luck.multiplier ~= luck.multiplier or luck.multiplier <= 0
		or luck.multiplier == math.huge then
		luck.multiplier = 1
	end
	for _, field in ipairs({ "endsAt", "spins", "gameTries" }) do
		if not isTimeOrCount(luck[field]) then
			luck[field] = 0
		end
	end
	for _, field in ipairs({ "freeDayKey", "gameDayKey" }) do
		if typeof(luck[field]) ~= "string" then
			luck[field] = ""
		end
	end
end

--[[
	Version 33 -> 34: meet meals (user 2026-11-23, GAME_DESIGN §40.7). Everything cooking so far was steaks, and nobody
	has eaten a meal: the cooker's kind is "Steak" and the meal boost is empty.

	REPAIRS, NEVER OVERWRITES: a stored "Steak" or "Meal" is kept, usable stored numbers are kept; anything missing or
	broken is set to its empty value. Missing kitchen or boosts records are version 31's to make; they are made here too
	so the fields have somewhere to live. IDEMPOTENT: a second run finds everything usable and changes nothing.
]]
migrations[33] = function(data: ProfileData)
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) ~= "table" then
		kitchen = { steaks = 0, startedAt = 0, readyAt = 0, sceneSeen = false }
		(data :: any).kitchen = kitchen
	end
	if kitchen.kind ~= "Steak" and kitchen.kind ~= "Meal" then
		kitchen.kind = "Steak"
	end
	local boosts = (data :: any).boosts
	if typeof(boosts) ~= "table" then
		boosts = { steak = { percent = 0, endsAt = 0, steaks = 0 } }
		(data :: any).boosts = boosts
	end
	if typeof(boosts.meal) ~= "table" then
		boosts.meal = {}
	end
	for _, field in ipairs({ "percent", "endsAt", "meals" }) do
		if not isTimeOrCount(boosts.meal[field]) then
			boosts.meal[field] = 0
		end
	end
end

--[[
	Version 34 -> 35: ranks and titles (user 2026-11-23, GAME_DESIGN §41). Nobody has a rank yet: past meets were not
	scored for ranks, so every lifter starts unranked and ranks up at their next real meet (their meet titles in
	career.titles are kept where they are and count as titles at once).

	REPAIRS, NEVER OVERWRITES: usable stored values are kept; anything missing or broken is set to its empty value. A
	broken feats map keeps only its usable entries. IDEMPOTENT: a second run finds everything usable and changes nothing.
]]
migrations[34] = function(data: ProfileData)
	local ranks = (data :: any).ranks
	if typeof(ranks) ~= "table" then
		ranks = {}
		(data :: any).ranks = ranks
	end
	if typeof(ranks.hasTotal) ~= "boolean" then
		ranks.hasTotal = false
	end
	for _, field in ipairs({ "bestPoints", "bestTotalKg", "bestBodyweightKg", "bestUnix", "claimed", "freeCrates",
		"luckBoostEndsAt", "titlesSeenUnix", "streakDays" }) do
		if not isTimeOrCount(ranks[field]) then
			ranks[field] = 0
		end
	end
	for _, field in ipairs({ "bestClass", "title", "streakDayKey" }) do
		if typeof(ranks[field]) ~= "string" then
			ranks[field] = ""
		end
	end
	if typeof(ranks.feats) ~= "table" then
		ranks.feats = {}
	else
		for id, when in pairs(ranks.feats) do
			if typeof(id) ~= "string" or not isTimeOrCount(when) then
				ranks.feats[id] = nil
			end
		end
	end
end

--[[
	Version 35 -> 36: the cook timer (user 2026-11-23, GAME_DESIGN §41.5). The cook's length is saved with it (`hours`),
	and that is how long its boost lasts. Every cook so far was a 24-hour one (boosts were 24 hours).

	REPAIRS, NEVER OVERWRITES: a usable stored length (0.5 to 24) is kept; anything else becomes 24. IDEMPOTENT.
]]
migrations[35] = function(data: ProfileData)
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) ~= "table" then
		return -- (version 31's step makes the record; the template fills the field)
	end
	local hours = kitchen.hours
	if typeof(hours) ~= "number" or hours ~= hours or hours < 0.5 or hours > 24 then
		kitchen.hours = 24
	end
end

--[[
	Version 36 -> 37: inventory items (user 2026-11-24, GAME_DESIGN §42): food is collected from the chef into the
	inventory and eaten from there; medals and trophies are items too. Nobody has any items yet.

	REPAIRS, NEVER OVERWRITES: a usable items map is kept (broken entries dropped); nextItemId stays above every id.
	IDEMPOTENT.
]]
migrations[36] = function(data: ProfileData)
	local inventory = (data :: any).inventory
	if typeof(inventory) ~= "table" then
		return -- (an older step makes the record; the template fills the fields)
	end
	if typeof(inventory.items) ~= "table" then
		inventory.items = {}
	end
	local highest = 0
	for id, item in pairs(inventory.items) do
		local number = tonumber(id)
		if typeof(id) ~= "string" or number == nil or typeof(item) ~= "table" or typeof(item.type) ~= "string"
			or typeof(item.qty) ~= "number" or item.qty < 1 then
			inventory.items[id] = nil
		elseif number > highest then
			highest = number
		end
	end
	if typeof(inventory.nextItemId) ~= "number" or inventory.nextItemId ~= inventory.nextItemId
		or inventory.nextItemId <= highest then
		inventory.nextItemId = highest + 1
	end
end

--[[
	Version 37 -> 38: coaching (user 2026-11-19 to 2026-11-23, GAME_DESIGN §40.5). Nobody has a coach yet: everyone is
	coached by the gym owner. REPAIRS, NEVER OVERWRITES: a usable record is kept; a broken stage reads "none", a broken
	bond 0, an unknown active coach the gym owner. IDEMPOTENT.
]]
migrations[37] = function(data: ProfileData)
	local coaching = (data :: any).coaching
	if typeof(coaching) ~= "table" then
		(data :: any).coaching = { active = "Owner", coaches = {} }
		coaching = (data :: any).coaching
	end
	if typeof(coaching.coaches) ~= "table" then
		coaching.coaches = {}
	end
	for _, lift in ipairs({ "Squat", "Bench", "Deadlift" }) do
		local record = coaching.coaches[lift]
		if typeof(record) ~= "table" then
			record = {}
			coaching.coaches[lift] = record
		end
		if typeof(record.stage) ~= "string" or not table.find({ "none", "trial1", "trial2", "hired" }, record.stage) then
			record.stage = "none"
		end
		if typeof(record.bond) ~= "number" or record.bond ~= record.bond or record.bond < 0 then
			record.bond = 0
		end
	end
	if coaching.active ~= "Owner" and not (coaching.coaches[coaching.active] and coaching.coaches[coaching.active].stage == "hired") then
		coaching.active = "Owner"
	end
end

--[[
	Version 38 -> 39: coach bond POINTS (2026-11-28, GAME_DESIGN §40.5 "COACH BONDS IN DEPTH"). The old bond count (real
	meets with that coach active, clean lifts or not) carries over at BOND_POINTS_PER_OLD_MEET a meet (half a level); the
	gym owner starts at 0 (his meets weren't counted); the conventional deadlift. REPAIRS, NEVER OVERWRITES: points
	already there are kept. IDEMPOTENT.
]]
local BOND_POINTS_PER_OLD_MEET = 50
migrations[38] = function(data: ProfileData)
	local coaching = (data :: any).coaching
	if typeof(coaching) ~= "table" then
		return -- (version 37 -> 38 always makes it; nothing to carry over)
	end
	if typeof(coaching.bondPoints) ~= "table" then
		coaching.bondPoints = {}
	end
	local function usable(value: any): boolean
		return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
	end
	for _, id in ipairs({ "Owner", "Squat", "Bench", "Deadlift" }) do
		if not usable(coaching.bondPoints[id]) then
			local record = typeof(coaching.coaches) == "table" and coaching.coaches[id] or nil
			local meets = if typeof(record) == "table" and usable(record.bond) then math.floor(record.bond) else 0
			coaching.bondPoints[id] = meets * BOND_POINTS_PER_OLD_MEET
		end
	end
	if coaching.deadliftStyle ~= "Conventional" and coaching.deadliftStyle ~= "Sumo" then
		coaching.deadliftStyle = "Conventional"
	end
end

--[[
	Version 39 -> 40: the rare strongman's Stat Gain Boosters (2026-12-07, GAME_DESIGN §45). Makes sure `boosts.booster`
	(no booster running) and `boosts.titan` (false) exist. REPAIRS, NEVER OVERWRITES: a usable entry is kept; only a
	missing or broken one is reset. Booster ITEMS live in inventory.items (version 37), so nothing else changes.
	IDEMPOTENT.
]]
migrations[39] = function(data: ProfileData)
	local boosts = (data :: any).boosts
	if typeof(boosts) ~= "table" then
		boosts = {
			steak = { percent = 0, endsAt = 0, steaks = 0 },
			meal = { percent = 0, endsAt = 0, meals = 0 },
		};
		(data :: any).boosts = boosts
	end
	local function usable(value: any): boolean
		return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
	end
	local booster = boosts.booster
	if typeof(booster) ~= "table" or not usable(booster.percent) or not usable(booster.endsAt)
		or typeof(booster.size) ~= "string" then
		boosts.booster = { percent = 0, endsAt = 0, size = "" }
	end
	if typeof(boosts.titan) ~= "boolean" then
		boosts.titan = false
	end
end

--[[
	Version 40 -> 41: daily and playtime rewards (user 2026-12-19, GAME_DESIGN §47). Makes sure `dailyRewards` exists:
	nothing claimed, no playtime counted. REPAIRS, NEVER OVERWRITES: usable fields are kept. IDEMPOTENT.
]]
migrations[40] = function(data: ProfileData)
	local rewards = (data :: any).dailyRewards
	if typeof(rewards) ~= "table" then
		rewards = {};
		(data :: any).dailyRewards = rewards
	end
	local function usable(value: any): boolean
		return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
	end
	if not usable(rewards.streakDay) then
		rewards.streakDay = 0
	end
	if typeof(rewards.lastClaimDayKey) ~= "string" then
		rewards.lastClaimDayKey = ""
	end
	if typeof(rewards.playDayKey) ~= "string" then
		rewards.playDayKey = ""
	end
	if not usable(rewards.playSeconds) then
		rewards.playSeconds = 0
	end
	if typeof(rewards.playClaimed) ~= "table" then
		rewards.playClaimed = {}
	end
	if typeof(rewards.coinBoosts) ~= "table" then
		rewards.coinBoosts = {}
	end
end

--[[
	Version 41 -> 42: the gym people's jobs and the cook skips (user 2026-12-23, GAME_DESIGN §48). Makes sure `gymQuests`
	exists (no job taken) and `kitchen.skips` counts (none). REPAIRS, NEVER OVERWRITES: usable fields are kept. IDEMPOTENT.
]]
migrations[41] = function(data: ProfileData)
	local function usable(value: any): boolean
		return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
	end
	local quests = (data :: any).gymQuests
	if typeof(quests) ~= "table" then
		quests = {};
		(data :: any).gymQuests = quests
	end
	if typeof(quests.dayKey) ~= "string" then
		quests.dayKey = ""
	end
	if not usable(quests.paid) then
		quests.paid = 0
	end
	if typeof(quests.jobs) ~= "table" then
		quests.jobs = {}
	end
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) == "table" and not usable(kitchen.skips) then
		kitchen.skips = 0
	end
end

--[[
	Version 42 -> 43: the set quests (2026-12-24, GymQuestConfig.Lines). Makes sure `setQuests` exists (none begun).
	REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[42] = function(data: ProfileData)
	if typeof((data :: any).setQuests) ~= "table" then
		(data :: any).setQuests = {}
	end
end

--[[
	Version 43 -> 44: the sure Legendary (user 2026-12-24: "add pity at 250 spins"). Makes sure `spinPity` exists (no spins
	counted). REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[43] = function(data: ProfileData)
	if typeof((data :: any).spinPity) ~= "table" then
		(data :: any).spinPity = {}
	end
end

--[[
	Version 44 -> 45: Ryo's quests changed (user 2026-12-24: 3 for 3 in five meets instead of minutes of training). One
	already taken starts counting from 0 in its new form (its old count was seconds); one already done is still paid, and
	the pieces already given stay. His accessories moved to a fifth quest: whoever had finished all four has them already,
	so they stay finished. Nobody else's quest is touched. IDEMPOTENT (it runs once, on version 44).
]]
migrations[44] = function(data: ProfileData)
	local quests = (data :: any).setQuests
	local ryo = if typeof(quests) == "table" then quests.Ryo else nil
	if typeof(ryo) == "table" and ryo.state == "Active" then
		ryo.progress = 0
	end
	if typeof(ryo) == "table" and ryo.step == 5 then
		ryo.step = 6
	end
end

--[[
	Version 45 -> 46: every coin number is ten times bigger (user 2026-12-24, CoinConfig.Scale): every price and payout was
	multiplied by 10, so the coins a player already has are too, and buy exactly what they bought before. The lifetime
	totals go with them. NOT idempotent by itself: it runs once, on version 45, and the version is saved with the coins.
	(The 10 is written out here on purpose: a later change of the config must never change what an old save becomes.)
]]
migrations[45] = function(data: ProfileData)
	local wallet = (data :: any).wallet
	if typeof(wallet) ~= "table" then
		return
	end
	for _, field in ipairs({ "coins", "earnedTotal", "spentTotal" }) do
		if isUsableCoinCount(wallet[field]) then
			wallet[field] = math.min(wallet[field] * 10, CoinConfig.MaxBalance)
		end
	end
end

--[[
	Version 46 -> 47: the first day (2026-12-26, TutorialConfig). Whoever has a save from before it knows the game: it is
	over for them. Only a brand-new save (the template) starts it. IDEMPOTENT.
]]
migrations[46] = function(data: ProfileData)
	(data :: any).tutorial = { step = 1, done = true }
end

--[[
	Version 47 -> 48: what was bought with Robux (2026-12-27). Nothing was on sale before, so everyone starts with nothing
	bought. REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[47] = function(data: ProfileData)
	local bought = (data :: any).purchases
	if typeof(bought) ~= "table" then
		bought = {}
		;(data :: any).purchases = bought
	end
	if typeof(bought.receipts) ~= "table" then
		bought.receipts = {}
	end
	if typeof(bought.crates) ~= "table" then
		bought.crates = {}
	end
	for _, field in ipairs({ "premium", "plus" }) do
		local n = bought[field]
		if typeof(n) ~= "number" or n ~= n or n < 0 or n == math.huge then
			bought[field] = 0
		end
	end
end

--[[
	Version 48 -> 49: technique from meets (2026-12-28). Nothing earned yet today. The technique a player has is not touched.
	REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[48] = function(data: ProfileData)
	local today = (data :: any).meetTechnique
	if typeof(today) ~= "table" then
		today = {}
		;(data :: any).meetTechnique = today
	end
	if typeof(today.dayKey) ~= "string" then
		today.dayKey = ""
	end
	if typeof(today.raw) ~= "number" or today.raw ~= today.raw or today.raw < 0 or today.raw == math.huge then
		today.raw = 0
	end
end

--[[
	Version 49 -> 50: a second pan, empty, and no season game pass used yet (2026-12-28). What is on the first pan and
	everything bought is not touched. REPAIRS, NEVER OVERWRITES.

	The four characters' quests got two new ones in front (3 State Championships, then Nationals: GymQuestConfig): a line
	already begun moves on by two, so nobody loses what they did and nobody is sent back; one not begun starts with the
	new ones. 3 for 3 takes one meet now, so whoever has one is done with it. The last quest of two of them became
	something else (its old count was seconds): that count starts over. THIS PART IS NOT IDEMPOTENT: it runs once, on
	version 49.
]]
migrations[49] = function(data: ProfileData)
	local function usable(n: any): boolean
		return typeof(n) == "number" and n == n and n >= 0 and n ~= math.huge
	end
	local kitchen = (data :: any).kitchen
	if typeof(kitchen) == "table" then
		local second = kitchen.second
		if typeof(second) ~= "table" then
			second = {}
			kitchen.second = second
		end
		for _, field in ipairs({ "steaks", "startedAt", "readyAt" }) do
			if not usable(second[field]) then
				second[field] = 0
			end
		end
		if second.kind ~= "Steak" and second.kind ~= "Meal" then
			second.kind = "Steak"
		end
		if not usable(second.hours) then
			second.hours = 24
		end
	end
	local bought = (data :: any).purchases
	if typeof(bought) == "table" and typeof(bought.passes) ~= "table" then
		bought.passes = {}
	end
	local quests = (data :: any).setQuests
	for _, id in ipairs({ "Wukong", "Brunhild", "Senpu", "Ryo" }) do
		local entry = if typeof(quests) == "table" then quests[id] else nil
		if typeof(entry) == "table" and usable(entry.step) and (entry.step > 1 or entry.state ~= "Offer") then
			local old = entry.step
			entry.step = old + 2
			if old <= 3 and entry.state == "Active" and usable(entry.progress) and entry.progress >= 1 then
				entry.progress, entry.state = 1, "Ready"
			elseif old == 5 and entry.state == "Active" and (id == "Wukong" or id == "Brunhild") then
				entry.progress = 0
			end
		end
	end
end

--[[
	Version 50 -> 51: the settings page (2026-12-30). Makes sure `settings.off` exists, with nothing turned off; a switch in it
	that isn't simply `true` is dropped. The music button's own choice is not touched. REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[50] = function(data: ProfileData)
	local settings = (data :: any).settings
	if typeof(settings) ~= "table" then
		settings = { musicOff = false, burntOutTold = false }
		;(data :: any).settings = settings
	end
	if typeof(settings.off) ~= "table" then
		settings.off = {}
	end
	for id, off in pairs(settings.off) do
		if typeof(id) ~= "string" or off ~= true then
			settings.off[id] = nil
		end
	end
end

--[[
	Version 51 -> 52: luck spins and quest resets bought with Robux (2026-12-30). None were on sale before, so everyone starts with
	none. Nothing else in `purchases` is touched. REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[51] = function(data: ProfileData)
	local bought = (data :: any).purchases
	if typeof(bought) ~= "table" then
		return -- (the template's own, by Reconcile)
	end
	for _, field in ipairs({ "spins", "questResets" }) do
		local n = bought[field]
		if typeof(n) ~= "number" or n ~= n or n < 0 or n == math.huge then
			bought[field] = 0
		end
	end
end

--[[
	Version 52 -> 53: the tutorial can be played again from the settings page (2026-12-30), and pays each gift once ever. How far
	somebody got is the step they are on (one past the last for who finished it; where they pressed SKIP for who did not).
	REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[52] = function(data: ProfileData)
	local tutorial = (data :: any).tutorial
	if typeof(tutorial) ~= "table" then
		return -- (the template's own, by Reconcile)
	end
	local step = if typeof(tutorial.step) == "number" and tutorial.step == tutorial.step then tutorial.step else 1
	if typeof(tutorial.best) ~= "number" or tutorial.best ~= tutorial.best or tutorial.best < step then
		tutorial.best = step
	end
end

--[[
	Version 53 -> 54: the note at somebody's first luck spin (user 2027-01-01). Nobody was told before; who has spun already is
	never told (ProfileOperations.tellFirstSpin). REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[53] = function(data: ProfileData)
	local settings = (data :: any).settings
	if typeof(settings) ~= "table" then
		return -- (the template's own, by Reconcile)
	end
	if typeof(settings.spinTold) ~= "boolean" then
		settings.spinTold = false
	end
end

--[[
	Version 54 -> 55: the coach's one word about a lot of coins (user 2027-01-01). Nobody has heard it yet.
	REPAIRS, NEVER OVERWRITES. IDEMPOTENT.
]]
migrations[54] = function(data: ProfileData)
	local settings = (data :: any).settings
	if typeof(settings) ~= "table" then
		return -- (the template's own, by Reconcile)
	end
	if typeof(settings.gearTold) ~= "boolean" then
		settings.gearTold = false
	end
end

--[[
	Version 55 -> 56: the tutorial is mixed into playing (user 2027-01-01): three steps (dream, first meet, out of the hall), and
	the rest are tips of their own. The old steps were 1 Dream, 2 Train, 3 Stats, 4 Crate, 5 Chef, 6 Meal, 7 Meet, 8 Quest,
	9 Office. Whoever was through with it (or skipped it) hears no tip any more; whoever was in the middle keeps what they did,
	and no gift is paid twice. REPAIRS, NEVER OVERWRITES. IDEMPOTENT (a save with `tips` has been through it).
]]
migrations[55] = function(data: ProfileData)
	local tutorial = (data :: any).tutorial
	if typeof(tutorial) ~= "table" then
		return -- (the template's own, by Reconcile)
	end
	local function whole(value: any, other: number): number
		return if typeof(value) == "number" and value == value and math.abs(value) < 1e6 then math.floor(value) else other
	end
	-- (Reconcile may have put the template's empty list there already: the version says this save is an old one)
	if typeof(tutorial.tips) == "table" and next(tutorial.tips) ~= nil then
		return
	end
	local step = whole(tutorial.step, 1)
	local best = math.max(whole(tutorial.best, step), step)
	local over = tutorial.done == true
	local was = { Train = 2, Stats = 3, Crate = 4, Chef = 5, Meal = 6, Quest = 8, Office = 9 }
	tutorial.tips = {}
	for id, number in pairs(was) do
		-- (the crate was given as its step began; the chef's food as the step after him did)
		local paid = if id == "Crate" then best >= number else best > number
		tutorial.tips[id] = { told = 0, at = 0, done = over or step > number, paid = paid }
	end
	tutorial.tips.Weight = { told = 0, at = 0, done = over or step > 3, paid = false }
	local function now(old: number): number
		return if old <= 1 then 1 elseif old <= 7 then 2 else 4
	end
	tutorial.step, tutorial.best = now(step), now(best)
	tutorial.done = over or step > 7
	tutorial.meets = if best > 7 then 1 else 0
	tutorial.missed = false
end

--[[
	Reads the version from raw saved data.

	Returns 0 when the field is absent, and that matters a great deal. Reconcile
	fills missing keys from the template, and the template's version is the
	CURRENT version, so a save predating versioning would be stamped as current
	and silently skip every migration. Callers must therefore detect the version
	BEFORE reconciling.
]]
function PlayerProfileSchema.detectVersion(data: any): number
	if typeof(data) ~= "table" then
		return 0
	end

	local version = data.version
	if typeof(version) ~= "number" then
		return 0
	end

	return version
end

--[[
	Brings data forward to CURRENT_VERSION, returning the version it ended at.

	`fromVersion` must be the value captured before Reconcile ran.
]]
function PlayerProfileSchema.migrate(data: ProfileData, fromVersion: number): number
	-- A brand new profile is created from the template, so it is already current.
	if fromVersion == 0 and data.version == PlayerProfileSchema.CURRENT_VERSION then
		-- The template's `builds` is empty on purpose; this creates the starting build.
		PlayerProfileSchema.ensureActiveBuild(data)
		return PlayerProfileSchema.CURRENT_VERSION
	end

	local version = fromVersion

	while version < PlayerProfileSchema.CURRENT_VERSION do
		local step = migrations[version]

		if step == nil then
			warn(string.format(
				"[PlayerProfileSchema] no migration from version %d to %d. Data left at "
					.. "version %d and may be missing fields.",
				version,
				version + 1,
				version
			))
			break
		end

		step(data)
		version += 1
	end

	if version > PlayerProfileSchema.CURRENT_VERSION then
		--[[
			Saved by a NEWER server than this one. Do not rewrite it: an older
			server stamping its own version over newer data is how rollbacks and
			item loss happen. Leave it exactly as found.
		]]
		warn(string.format(
			"[PlayerProfileSchema] profile is at version %d but this server only knows %d. "
				.. "Leaving it untouched to avoid destroying newer data.",
			version,
			PlayerProfileSchema.CURRENT_VERSION
		))
		return version
	end

	data.version = version

	-- Only a fully current profile: a stalled migration may still hold the flat fields.
	if version == PlayerProfileSchema.CURRENT_VERSION then
		PlayerProfileSchema.ensureActiveBuild(data)
	end

	return version
end

--[[
	Confirms the template holds only values a DataStore can store.

	Runs once at startup. The mistake it exists to catch is someone adding a
	Vector3, an Instance or a function to the template, which would otherwise not
	fail until a real save attempt in production.
]]
local function validateTemplate(value: any, path: string)
	local valueType = typeof(value)

	if valueType == "number" then
		assert(value == value, string.format("[PlayerProfileSchema] %s is NaN", path))
		assert(
			value ~= math.huge and value ~= -math.huge,
			string.format("[PlayerProfileSchema] %s is infinite", path)
		)
		return
	end

	if valueType == "string" or valueType == "boolean" then
		return
	end

	assert(
		valueType == "table",
		string.format(
			"[PlayerProfileSchema] %s is a %s, which cannot be saved to a DataStore. Only "
				.. "numbers, strings, booleans and tables of those are allowed.",
			path,
			valueType
		)
	)

	local numericKeys = 0
	local stringKeys = 0

	for key, child in pairs(value) do
		local keyType = typeof(key)
		assert(
			keyType == "string" or keyType == "number",
			string.format("[PlayerProfileSchema] %s has a %s key, which cannot be saved", path, keyType)
		)

		if keyType == "number" then
			numericKeys += 1
		else
			stringKeys += 1
		end

		validateTemplate(child, string.format("%s.%s", path, tostring(key)))
	end

	assert(
		numericKeys == 0 or stringKeys == 0,
		string.format(
			"[PlayerProfileSchema] %s mixes numeric and string keys. Only the numeric "
				.. "entries would be saved.",
			path
		)
	)

	if numericKeys > 0 then
		assert(
			#value == numericKeys,
			string.format("[PlayerProfileSchema] %s is an array with gaps, which cannot be saved", path)
		)
	end
end

validateTemplate(template, "template")

PlayerProfileSchema.template = template

--[[
	Nothing QUALIFIES: the State ladders, the Nationals placings and spots and the Worlds spots of every class are empty (the owner's
	own account on every join, user 2026-12-31: "make my stats save, just don't let me be on any official record ... or qualify for
	something": Admin/AdminAccounts). Everything else stays as saved, all stats too. Pure; the result is a valid save.
]]
function PlayerProfileSchema.clearQualifying(data: ProfileData)
	local career = (data :: any).career
	if typeof(career) == "table" then
		career.ladders, career.nationals, career.worlds = {}, {}, {}
	end
end

return PlayerProfileSchema
