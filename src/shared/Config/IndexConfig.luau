--!strict
--[[
	IndexConfig
	Shared / Config

	What the INDEX says: the guide the Gym Owner opens for players, telling them what everything in the game is (user
	2026-12-23: "the index which is the index of stuff that tells players what everything is"). Content only: the screen
	that shows it is built somewhere else.

	RULES FOR THIS FILE
	- Only things that are live for players. When a feature goes live, add its entry here; when it changes, change it here.
	- A number that has a config is read from that config, so the Index can never say an old number.
	- Plain, short sentences for young players. Limits, so the text fits the screen: name 26 characters, text 230, a
	  fact's label 16 and value 34, `where` 40, at most 4 facts an entry.
	- `icon` only when the game already uses that picture for exactly that thing, else nil.
]]

local function config(name: string): any
	return require(script.Parent:WaitForChild(name)) :: any
end

local BattlePassConfig = config("BattlePassConfig") -- its shared pictures, and its own entries once it is open
local BodyweightConfig = config("BodyweightConfig")
local CardioRhythmConfig = config("CardioRhythmConfig")
local CampusConfig = config("CampusConfig")
local CelebrationConfig = config("CelebrationConfig")
local ClothesConfig = config("ClothesConfig")
local CoachingConfig = config("CoachingConfig")
local CoinConfig = config("CoinConfig")
local DailyRewardConfig = config("DailyRewardConfig")
local EmoteConfig = config("EmoteConfig")
local GearStatsConfig = config("GearStatsConfig")
local HerculesHoldConfig = config("HerculesHoldConfig")
local ItemIconConfig = config("ItemIconConfig")
local GymPeopleConfig = config("GymPeopleConfig")
local GymQuestConfig = config("GymQuestConfig")
local KitchenConfig = config("KitchenConfig")
local LiftAttemptConfig = config("LiftAttemptConfig")
local LocalMeetConfig = config("LocalMeetConfig")
local LocalRoomConfig = config("LocalRoomConfig")
local LuckConfig = config("LuckConfig")
local MeetConfig = config("MeetConfig")
local MeetLevelConfig = config("MeetLevelConfig")
local MeetPickerConfig = config("MeetPickerConfig")
local MockMeetConfig = config("MockMeetConfig")
local NationalsConfig = config("NationalsConfig")
local PlateDesignConfig = config("PlateDesignConfig")
local ProgressionConfig = config("ProgressionConfig")
local QuestConfig = config("QuestConfig")
local RankConfig = config("RankConfig")
local RareStrongmanConfig = config("RareStrongmanConfig")
local StartingValuesConfig = config("StartingValuesConfig")
local StateArenaConfig = config("StateArenaConfig")
local TrainingStationConfig = config("TrainingStationConfig")
local WeightClassConfig = config("WeightClassConfig")
local WornGearConfig = config("WornGearConfig")

export type Fact = { label: string, value: string }
export type Entry = { name: string, text: string, facts: { Fact }?, where: string?, icon: string? }
export type Page = { id: string, title: string, colour: Color3, entries: { Entry } }

-- Pictures that live in client files (HudBar ICONS for Emotes and Ranks, TeleportMenu for the rest), copied: change them together.
local ICON_EMOTES = "rbxassetid://73839760053258"
local ICON_RANKS = "rbxassetid://98771804403064"
local ICON_SHOP = "rbxassetid://130325980509572"
local ICON_MOCK_MEET = "rbxassetid://99255105002183"
local ICON_LOCAL_MEET = "rbxassetid://137667422448972"
local ICON_KITCHEN = "rbxassetid://104041073334908"

local function fact(label: string, value: string): Fact
	return { label = label, value = value }
end

-- 1250 -> "1,250 coins"
local function coins(amount: number): string
	return CoinConfig.format(amount) .. " coins"
end

-- 0.05 -> "5%"
local function percent(share: number): string
	return string.format("%d%%", math.floor(share * 100 + 0.5))
end

-- 1.5 -> "1.5", 4 -> "4"
local function short(value: number): string
	return if value == math.floor(value) then string.format("%d", value) else string.format("%.1f", value)
end

-- Gear's technique in the unit the screens show (as GearStats.shown).
local function shown(technique: number): string
	return string.format("%d", math.floor(technique * GearStatsConfig.ShownPerPoint + 0.5))
end

-- What a meet of this level pays for finishing with a total.
local function finishPay(level: string): string
	return coins(CoinConfig.LocalMeet.FinishBonus * MeetLevelConfig.Levels[level].potMultiplier)
end

-- "START! PRESS! RACK!"
local function commands(lift: string): string
	local spec = LocalMeetConfig.RefereeCommands[lift]
	return if #spec.phases > 0 then table.concat(spec.phases, " ") .. " " .. spec.good else spec.good
end

local PLACE_PAY = CoinConfig.LocalMeet.PlaceBonus
local LADDER = MeetLevelConfig.Ladder
local BOND = CoachingConfig.Bond
local TRIAL_1 = CoachingConfig.Trial1
local TRIAL_2 = CoachingConfig.Trial2
local COACHES = QuestConfig.Coaches
local RARITIES = GearStatsConfig.Rarities
local LOWEST = RARITIES[1]
local HIGHEST = RARITIES[#RARITIES]
local SUIT = GearStatsConfig.Suits[1]
local LAVA_SET = GearStatsConfig.Sets[1]
local FERRY_SET = GearStatsConfig.Sets[2]
local DRUM_SET = GearStatsConfig.Sets[3]
local ECLIPSE_SET = GearStatsConfig.Sets[4]
local GALE_SET = GearStatsConfig.Sets[5]
local KING_SET = GearStatsConfig.Sets[6]
local QUEEN_SET = GearStatsConfig.Sets[7]
local TEST = GearStatsConfig.SuitTest
local BOOSTERS = RareStrongmanConfig.Boosters
local CLASSES = WeightClassConfig.Classes
local FIRST_RANK = RankConfig.Ranks[1]
local ICONS = ItemIconConfig.Icons
local INVENTORY_KEY = WornGearConfig.OpenKey.Name
local EMOTE_KEY = EmoteConfig.WheelKey.Name

local START: Page = {
	id = "Start",
	title = "START HERE",
	colour = Color3.fromRGB(250, 206, 36),
	entries = {
		{
			name = "1. TRAIN AT A RACK",
			text = "Walk to a free rack, hold E and pick a lift. Your lifter trains by itself while you stay there, and your Competition Number goes up the whole time.",
			facts = { fact("START WITH", "Squat, bench or deadlift"), fact("ON A PHONE", "Hold the button at the rack") },
			where = "The racks in the main hall",
		},
		{
			name = "2. LEARN THE LIFTS",
			text = "At a rack, pick Practice Lifts. You play the real lift games at any weight you like. Nothing is saved, so you can miss as much as you want.",
			where = "Any rack, then PRACTICE LIFTS",
		},
		{
			name = "3. TRY A MOCK MEET",
			text = "A Mock Meet is a full practice competition in your own room, with a coach. It shows you how a meet works before you do a real one.",
			facts = { fact("PAYS", "Nothing, it is practice"), fact("AGAIN AFTER", string.format("%d minutes", MockMeetConfig.CooldownSeconds // 60)) },
			where = "TELEPORT, then MOCK MEET DESK",
			icon = ICON_MOCK_MEET,
		},
		{
			name = "4. LIFT IN A LOCAL MEET",
			text = "Press MEET and choose Local. Anyone can join. Make at least one good squat, bench and deadlift and you get paid, win or lose.",
			facts = { fact("FINISHING PAYS", finishPay("Local")), fact("FIRST RANK", FIRST_RANK.label) },
			where = "MEET button, then Local & Regional",
			icon = ICON_LOCAL_MEET,
		},
		{
			name = "5. OPEN YOUR FIRST CRATE",
			text = "Your first meet total gives you a rank, and every rank gives a free gear crate. Claim it in RANKS, pick a crate, then open it in your INVENTORY and wear what you get.",
			where = "RANKS button, then INVENTORY",
			icon = BattlePassConfig.Icons.GearCrate,
		},
		{
			name = "6. CLAIM YOUR REWARDS",
			text = "You get a reward for every day you log in, and more for staying to play. A red dot means something is ready to claim.",
			where = "REWARDS button, under your coins",
			icon = DailyRewardConfig.Icons.Gift,
		},
		{
			name = "7. SPIN THE WHEEL",
			text = "The Boss gives you one free spin of the Wheel of Luck every day. Good luck helps you find better gear in crates.",
			where = "The back room of W Chews",
			icon = DailyRewardConfig.Icons.LuckWheel,
		},
		{
			name = "8. ASK A COACH FOR A JOB",
			text = "Talk to a coach and ask if he has a quest for you. He gives you a small job for today's meets, and doing it raises that lift's Competition Number.",
			where = "Upstairs rooms in the gym",
		},
		{
			name = "WHAT TO DO EVERY DAY",
			text = "Claim your daily reward. Spin the free wheel. Eat steaks, then train until your number slows down. Take a coach's job and jobs from gym people, then lift in meets to finish them.",
			facts = {
				fact("RED DOT", "Something is ready to claim"),
				fact("YELLOW !", "Someone has a job for you"),
				fact("GREEN ?", "Job done, go get paid"),
				fact("NEW DAY", "Midnight UTC"),
			},
		},
		{
			name = "BUTTONS AND KEYS",
			text = "Tap a button on the bar, or press its key on a keyboard. E is for talking to people and using things.",
			facts = {
				fact("MEET / STATS", "M / C"),
				fact("INVENTORY", INVENTORY_KEY),
				fact("TELEPORT / RANKS", "T / R"),
				fact("EMOTES", EMOTE_KEY),
			},
			where = "The bar on your screen",
		},
	},
}

local LIFTS: Page = {
	id = "Lifts",
	title = "THE LIFTS",
	colour = Color3.fromRGB(226, 46, 56),
	entries = {
		{
			name = "SQUAT",
			text = "First keep the bar steady: each click or tap pushes your white bar up. Keep the marker inside it until the meter is full. Then hit one timing check to stand up.",
			facts = { fact("COMPUTER", "Click, then SPACE or click"), fact("PHONE", "Tap anywhere on the screen"), fact("CONSOLE", "A button or right trigger") },
		},
		{
			name = "BENCH PRESS",
			text = "First mash to build power and close the ring. When it says HOLD, press and keep holding, or you lose power. Then hit one timing check to lock your arms out.",
			facts = { fact("COMPUTER", "Click fast, then SPACE or click"), fact("PHONE", "Tap fast anywhere on the screen"), fact("CONSOLE", "A button or right trigger, fast") },
		},
		{
			name = "DEADLIFT",
			text = "First type the words on the screen to pull the bar up. It sinks when you stop, and wrong letters cost height. Then hit one timing check to stand tall at the top.",
			facts = { fact("COMPUTER", "Type, then SPACE or click"), fact("PHONE", "Press the letter that lights up"), fact("CONSOLE", "Press the buttons shown in the row") },
		},
		{
			name = "HOW TO GET BETTER AT THEM",
			text = "Practice Lifts at any rack is free and nothing is saved. Train technique to make the games easier, wear good gear, and start each lift at a meet with a weight you know.",
			facts = { fact("MISSING THE BAR", "Train that lift's technique"), fact("MISSING AT NOW!", "Wait for NOW! and press once") },
			where = "Any rack, then PRACTICE LIFTS",
		},
		{
			name = "THE TIMING CHECK",
			text = "A ring closes in on a white band. Press once while the ring is inside the band, when it says NOW! Too early or too late is a miss. Every lift ends with one.",
		},
		{
			name = "REFEREE COMMANDS",
			text = "At a meet the referee calls out each part of your lift. Hearing the last call means your lift is good.",
			facts = {
				fact("SQUAT", commands("Squat")),
				fact("BENCH", commands("Bench")),
				fact("DEADLIFT", commands("Deadlift")),
			},
		},
		{
			name = "GOOD LIFT OR NO LIFT",
			text = "Pass both parts of the lift and it is a GOOD LIFT: the weight counts. Fail any part and it is NO LIFT: that weight does not count.",
		},
		{
			name = "ATTEMPTS",
			text = "You get three tries at each lift. Your best good squat, bench and deadlift are added up. That is your total. Miss all three of one lift and you have no total.",
			facts = {
				fact("TRIES PER LIFT", string.format("%d", MeetConfig.AttemptsPerLift)),
				fact("ORDER", string.upper(table.concat(MeetConfig.LiftOrder, ", "))),
			},
		},
		{
			name = "PICKING YOUR WEIGHT",
			text = "Heavier is harder. Start with a weight you know you can do. After a good lift you must go up. After a miss you can try the same weight again, but never less.",
			facts = {
				fact("SMALLEST JUMP", short(MeetConfig.MinimumIncrementKg) .. " kg"),
				fact("SAFE FIRST TRY", percent(LocalMeetConfig.OpenerSuggestionPercent) .. " of your number"),
				fact("TIME TO PICK", string.format("%d seconds", LocalMeetConfig.ChooseSeconds)),
			},
		},
		{
			name = "OVER THE LIMIT",
			text = "At a meet you can try far more than your Competition Number, but the games get much harder with every step. A good lift past the limit counts for your total and pays extra coins, but it does not raise your Competition Number.",
			facts = {
				fact("THE LIMIT", percent(LiftAttemptConfig.MaximumAttemptPercent) .. " of your number"),
				fact("MOST YOU CAN TRY", percent(LiftAttemptConfig.MeetCeilingPercent) .. " of your number"),
				fact("EXTRA PAY", coins(CoinConfig.LocalMeet.OverLimitBonus) .. " or more"),
			},
		},
	},
}

local STRENGTH: Page = {
	id = "Strength",
	title = "STRENGTH & STATS",
	colour = Color3.fromRGB(70, 146, 255),
	entries = {
		{
			name = "COMPETITION NUMBER",
			text = "How much you can lift right now, in kilos. Squat, bench and deadlift each have their own, called CN for short. It goes up with training, meets, coach jobs and jobs from gym people. It never drops from a miss.",
			facts = { fact("EVERYONE STARTS", string.format("%d kg on each lift", StartingValuesConfig.Forecasted.Squat)) },
			where = "STATS button",
		},
		{
			name = "TRAINING RACKS",
			text = "Hold E at a rack, then choose Competition Number to lift more kilos or Technique Stats to make the lift games easier. Stay at the rack and it keeps going by itself.",
			facts = { fact("RACKS", string.format("%d", #TrainingStationConfig.GymRacks)) },
			where = "The main hall",
		},
		{
			name = "THE DAILY LIMIT",
			text = "Racks can only add so much to your Competition Number a day, shared by all three lifts. Each lift slows down after a while, so training two lifts fills your day faster than one.",
			facts = {
				fact("FULL SPEED", string.format("First %s hours of each lift", short(ProgressionConfig.DailyTraining.FullRateHours))),
				fact("STARTS AGAIN", "Every day at midnight UTC"),
			},
		},
		{
			name = "TECHNIQUE",
			text = "Technique makes the lift games easier, like a bigger band on the timing check. It does not change your number. Good lifts at meets raise it the most, and you can train it at a rack as long as you want. The deadlift typing has no technique.",
			facts = {
				fact("SQUAT", "Squat Control, Depth Awareness"),
				fact("BENCH", "Start Control, Press Power"),
				fact("DEADLIFT", "Lockout"),
				fact("DAILY LIMIT", "None at racks"),
			},
			where = "Any rack, then TECHNIQUE STATS",
		},
		{
			name = "STATS FROM MEETS",
			text = "Every good lift raises that lift's technique. A good lift above your Competition Number raises that number too, toward the weight you lifted. Meets are the main way your stats go up. You must finish the meet with a total.",
			facts = {
				fact("NUMBER, A DAY", string.format("%.1f times the racks", ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay / ProgressionConfig.DailyTraining.RackGain)),
				fact("SAVES UP", string.format("%d days at most", ProgressionConfig.MeetCnAllowance.MaxDays)),
				fact("TECHNIQUE, A DAY", string.format("Your first %d good lifts", ProgressionConfig.MeetTechnique.DailyCapRaw // ProgressionConfig.MeetTechnique.RawPerGoodLift)),
			},
		},
		{
			name = "BODYWEIGHT",
			text = "What your lifter weighs. Hold E at a rack and pick a class: your weight moves toward it the whole time you train there. Pick STAY to keep the weight you have.",
			facts = {
				fact("YOU START AT", string.format("%d kg", StartingValuesConfig.BodyweightKg)),
				fact("MOVES", short(BodyweightConfig.KgPerHour) .. " kg an hour at a rack"),
			},
			where = "A rack's menu, or STATS, then GOAL",
		},
		{
			name = "WEIGHT CLASSES",
			text = "Lifters are grouped by bodyweight. Your records, State points and State finishes are kept for each class on its own. Meets are scored so small and big lifters can both win.",
			facts = {
				fact("CLASSES", string.format("%d", #CLASSES)),
				fact("LIGHTEST", CLASSES[1].label),
				fact("HEAVIEST", CLASSES[#CLASSES].label),
			},
		},
		{
			name = "YOUR BODY GROWS",
			text = "Everyone starts thin. The stronger you are for your weight class, the more muscle you show. Each lift grows its own muscles, and a heavier class makes you bigger.",
			facts = {
				fact("SQUAT", "Legs"),
				fact("BENCH", "Chest, shoulders and arms"),
				fact("DEADLIFT", "Back"),
			},
		},
		{
			name = "THE STATS SCREEN",
			text = "Your own page: Competition Numbers, technique, bodyweight goal, best total, State points and Nationals finishes. PROVEN means you did that weight at a meet.",
			where = "STATS button",
		},
	},
}

-- (its own page: "How do I get to Nationals?" at the Gym Owner opens it)
local ROAD: Page = {
	id = "Nationals",
	title = "ROAD TO NATIONALS",
	colour = Color3.fromRGB(255, 176, 40),
	entries = {
		{
			name = "THE GOAL OF THE GAME",
			text = "Raise your Competition Numbers, build a bigger total, and win Nationals. Every meet is a step up: Local, then Regional, then State, then Nationals. This page is the whole way, one step at a time.",
			facts = { fact("THE LADDER", "Local, Regional, State, Nationals"), fact("YOUR TOTAL", "Squat + bench + deadlift") },
		},
		{
			name = "STEP 1: TRAIN AT THE RACKS",
			text = "Train all three lifts at the racks. Eat steaks first so it goes faster. Your Competition Number on each lift is what you can lift at a meet.",
			facts = { fact("FASTER WITH", "Steaks, flasks, hired coaches") },
			where = "The racks in the main hall",
		},
		{
			name = "STEP 2: LOCAL MEETS",
			text = "Lift in Local and Regional meets. They are the main way your Competition Numbers go up: make good lifts above them. Finishing gives State points, and a high place gives more. Regional meets are the gold floors and give more points for the same work.",
			facts = {
				fact("REGIONAL POINTS", string.format("x%d", MeetLevelConfig.Levels.Regional.ladderMultiplier)),
				fact("JUST FINISHING", string.format("+%d point", LADDER.FinishPoints)),
			},
			where = "MEET button, then Local & Regional",
			icon = MeetPickerConfig.Art.LocalRegional,
		},
		{
			name = "STEP 3: GET INTO STATE",
			text = "Fill your State points and State opens for you. The points belong to the weight class you lift in, so try to stay in one class.",
			facts = {
				fact("FIRST TIME EVER", string.format("%d points", LADDER.FirstStateTarget)),
				fact("AFTER THAT", string.format("%d points each month", LADDER.StateTarget)),
			},
			where = "STATS button, STATE POINTS",
		},
		{
			name = "STEP 4: TOP 3 AT STATE",
			text = "State is the big one. Finish near the top there enough times in one class and you have earned your spot at Nationals.",
			facts = {
				fact("YOU NEED", string.format("%d top %d finishes", MeetLevelConfig.Nationals.PlacingsTarget, MeetLevelConfig.Nationals.TopPlaces)),
				fact("STATE MEET EVERY", string.format("%d minutes", StateArenaConfig.CycleSeconds // 60)),
			},
			where = "MEET button, then State",
			icon = MeetPickerConfig.Art.State,
		},
		{
			name = "STEP 5: NATIONALS",
			text = "Join the queue and keep training until you are called. You lift against the best from every server, in the biggest arena in the game.",
			facts = {
				fact("EVERY", string.format("%d hours", NationalsConfig.CycleSeconds // 3600)),
				fact("FINISHING PAYS", finishPay("Nationals")),
			},
			where = "MEET button, then Nationals",
			icon = MeetPickerConfig.Art.Nationals,
		},
	},
}

local MEETS: Page = {
	id = "Meets",
	title = "MEETS",
	colour = Color3.fromRGB(255, 140, 50),
	entries = {
		{
			name = "HOW A MEET GOES",
			text = "You wait on the bench with the others. When it is your turn you pick a weight, chalk up, walk out and lift on the referee's calls. Three lifts, three tries at each. Then the best totals get medals.",
			facts = {
				fact("ORDER", string.upper(table.concat(MeetConfig.LiftOrder, ", "))),
				fact("TRIES", string.format("%d at each lift", MeetConfig.AttemptsPerLift)),
				fact("YOU WIN WITH", "Your best score, not one lift"),
			},
		},
		{
			name = "THE THREE LIGHTS",
			text = "Three referees watch every lift. White lights mean it was good and the weight counts. Red lights mean no lift. The middle referee also shouts the commands.",
			facts = { fact("WHITE", "Good lift"), fact("RED", "No lift") },
		},
		{
			name = "MOCK MEET",
			text = "A practice meet in your own room. All nine tries, all the commands, a coach beside you. It pays nothing and saves nothing.",
			facts = { fact("ONE EVERY", string.format("%d minutes", MockMeetConfig.CooldownSeconds // 60)) },
			where = "Mock Meet room, upstairs in the gym",
			icon = ICON_MOCK_MEET,
		},
		{
			name = "LOCAL MEET",
			text = "Open to everyone. Walk into a zone and you are sat down. The first one in is the host, who can start the meet, invite friends or kick people. It also starts by itself.",
			facts = {
				fact("ZONES", string.format("%d, with %d seats each", LocalRoomConfig.ZoneCount, LocalRoomConfig.SeatsPerZone)),
				fact("STARTS IN", string.format("%d seconds", LocalRoomConfig.StartSeconds)),
				fact("FINISHING PAYS", finishPay("Local")),
			},
			where = "MEET button, then Local & Regional",
			icon = MeetPickerConfig.Art.LocalRegional,
		},
		{
			name = "REGIONAL MEET",
			text = "Some zones in the Local room have a gold floor. Those are Regional meets. You join the same way, but you earn more coins and more State points, and the top 3 get a title.",
			facts = {
				fact("FINISHING PAYS", finishPay("Regional")),
				fact("STATE POINTS", string.format("x%d", MeetLevelConfig.Levels.Regional.ladderMultiplier)),
			},
			where = "Gold zones in the Local meet room",
		},
		{
			name = "COMPUTER LIFTERS",
			text = "If a Local or Regional meet is short of people, computer lifters fill it. You still get coins, rank and a higher Competition Number. With no other real player there are no titles, gym records or rare suits.",
			facts = {
				fact("FILLS UP TO", string.format("%d lifters", LocalMeetConfig.FillToLifters)),
				fact("FOR EVERYTHING", string.format("%d real players", MeetConfig.OfficialLocalMeetMinimumRealPlayers)),
			},
		},
		{
			name = "MEET PAY",
			text = "Finish with a total and you get coins, win or lose. You get more for a top 3 place, for nine good lifts out of nine, and for breaking a gym record. Bigger meets pay more.",
			facts = {
				fact("1ST, 2ND, 3RD", string.format("+%d, +%d, +%d", PLACE_PAY[1], PLACE_PAY[2], PLACE_PAY[3])),
				fact("NINE OUT OF NINE", "+" .. coins(CoinConfig.LocalMeet.PerfectBonus)),
				fact("GYM RECORD", "+" .. coins(CoinConfig.LocalMeet.GymRecordBonus)),
				fact("STATE, NATIONALS", string.format("Pay x%d and x%d", MeetLevelConfig.Levels.State.potMultiplier,
					MeetLevelConfig.Levels.Nationals.potMultiplier)),
			},
			icon = BattlePassConfig.Icons.Coins,
		},
		{
			name = "STATE POINTS",
			text = "Finish Local and Regional meets to earn points for State. Higher places earn more. Points are for the class you lift in. When a new month starts, you keep "
				.. percent(LADDER.SeasonCarryShare) .. " of them.",
			facts = {
				fact("FIRST TIME EVER", string.format("%d points for State", LADDER.FirstStateTarget)),
				fact("AFTER THAT", string.format("%d points each month", LADDER.StateTarget)),
				fact("1ST, 2ND, 3RD", string.format("%d, %d, %d points", LADDER.PlacePoints[1], LADDER.PlacePoints[2], LADDER.PlacePoints[3])),
				fact("FOR FINISHING", string.format("+%d point", LADDER.FinishPoints)),
			},
			where = "STATS button, STATE POINTS",
		},
		{
			name = "STATE MEET",
			text = "The big meet in your server, for lifters with enough State points. Computer lifters fill the empty places. Stand in the zone on the arena floor to sign up. The winner gets a trophy and a numbered badge.",
			facts = {
				fact("EVERY", string.format("%d minutes", StateArenaConfig.CycleSeconds // 60)),
				fact("LIFTERS", string.format("%d to %d", StateArenaConfig.MinimumLifters,
					StateArenaConfig.MaxRacks * StateArenaConfig.LiftersPerRack)),
				fact("FINISHING PAYS", finishPay("State")),
			},
			where = "MEET button, then State",
			icon = MeetPickerConfig.Art.State,
		},
		{
			name = "NATIONALS",
			text = "The best lifters from every server. Finish top 3 at State enough times in one class to earn a spot. You keep it until the end of the month you use it in. Join the queue and keep training until you are called.",
			facts = {
				fact("YOU NEED", string.format("%d top %d State finishes", MeetLevelConfig.Nationals.PlacingsTarget,
					MeetLevelConfig.Nationals.TopPlaces)),
				fact("EVERY", string.format("%d hours", NationalsConfig.CycleSeconds // 3600)),
				fact("LIFTERS", string.format("Up to %d", NationalsConfig.MaxLifters)),
				fact("FINISHING PAYS", finishPay("Nationals")),
			},
			where = "MEET button, then Nationals",
			icon = MeetPickerConfig.Art.Nationals,
		},
		{
			name = "SMALL STATE MEETS",
			text = "At State, only the top half of the lifters can earn a finish for Nationals, and never more than three. Bring friends: with more lifters, 2nd and 3rd count too. Against computer lifters only, you have to win.",
			facts = {
				fact("2ND COUNTS WITH", string.format("%d lifters or more", MeetLevelConfig.nationalsFieldFor(2))),
				fact("3RD COUNTS WITH", string.format("%d lifters or more", MeetLevelConfig.nationalsFieldFor(3))),
			},
		},
		{
			name = "CHEERING",
			text = "At State and Nationals, stand near a lifter and cheer with voice chat. Fill the bar and their lift gets easier. If the lift is good, everyone who helped gets coins.",
			facts = { fact("YOU NEED", "Roblox voice chat") },
			where = "By the platforms at State and Nationals",
		},
	},
}

local RANKS: Page = {
	id = "Ranks",
	title = "RANKS & REWARDS",
	colour = Color3.fromRGB(176, 96, 240),
	entries = {
		{
			name = "RANKS",
			text = "Your rank comes from your best total at a real meet. A better total means a higher rank, and you never lose it. It shows under your name.",
			facts = {
				fact("RANKS", string.format("%d", RankConfig.Count)),
				fact("FIRST", FIRST_RANK.label),
				fact("TOP", RankConfig.Ranks[RankConfig.Count].label),
			},
			where = "RANKS button",
			icon = ICON_RANKS,
		},
		{
			name = "RANK REWARDS",
			text = "Every new rank gives you a free gear crate and coins. Higher ranks pay more. Reaching a new rank name also gives you extra luck for a day. Press CLAIM to get them.",
			facts = {
				fact("CRATES", string.format("%d for each rank", RankConfig.CratesPerRank)),
				fact("FIRST RANK", coins(RankConfig.coinsFor(1))),
				fact("TOP RANK", coins(RankConfig.coinsFor(RankConfig.Count))),
				fact("NEW NAME", string.format("Luck x%d for %d hours", RankConfig.LuckBoost.Factor, RankConfig.LuckBoost.Hours)),
			},
			where = "RANKS button, then CLAIM",
		},
		{
			name = "GL POINTS",
			text = "A fair score for lifters of any size. It looks at your total and your bodyweight together, so a small strong lifter can beat a big one. Local, Regional and State meets and ranks use it.",
		},
		{
			name = "TITLES",
			text = "Words to wear by your name, like Nine for Nine or State Champion. Win meets, reach big weights or get close to your coaches to earn them. Tap one you own to wear it.",
			facts = {
				fact("TITLES", string.format("%d", #RankConfig.Titles)),
				fact("RAREST KIND", RankConfig.TierNames[#RankConfig.TierNames]),
			},
			where = "RANKS button, then TITLES",
		},
		{
			name = "MEDALS AND TROPHIES",
			text = "Win a Local or Regional meet to keep a medal. Win State or Nationals to keep a medal and a trophy. Hold one in your hands and everyone sees how many you have won.",
			where = "INVENTORY button, then TROPHIES",
		},
		{
			name = "COINS",
			text = "The money of the game. Meets pay the most. You also get coins from ranks, rewards and selling gear. Spend them on crates, food, coaches and celebrations.",
			icon = BattlePassConfig.Icons.Coins,
		},
		{
			name = "DAILY REWARDS",
			text = "One reward a day: coins, wheel spins, crates and flasks that give you more stats for a while. Every seventh day is a big one. Miss a day and you go back to day 1.",
			facts = {
				fact("DAYS", string.format("%d", DailyRewardConfig.Days)),
				fact("NEW DAY", "Midnight UTC"),
			},
			where = "REWARDS button, under your coins",
			icon = DailyRewardConfig.Icons.Gift,
		},
		{
			name = "PLAYTIME REWARDS",
			text = "The longer you play today, the more you can claim. They start again every day, so there is always something for playing.",
			facts = {
				fact("REWARDS A DAY", string.format("%d", #DailyRewardConfig.Playtime)),
				fact("FIRST ONE", string.format("After %d minutes", DailyRewardConfig.Playtime[1].minutes)),
				fact("LAST ONE", string.format("After %d minutes", DailyRewardConfig.Playtime[#DailyRewardConfig.Playtime].minutes)),
			},
			where = "REWARDS button, under your coins",
		},
		{
			name = "COIN BOOSTS",
			text = "Some playtime rewards make your next meets pay more coins. A boost is only used up when a meet pays you, so it waits until you lift.",
			facts = {
				fact("SMALLEST", string.format("x%s coins", tostring(DailyRewardConfig.CoinBoostFactors[1]))),
				fact("BIGGEST", string.format("x%s coins", tostring(DailyRewardConfig.CoinBoostFactors[#DailyRewardConfig.CoinBoostFactors]))),
			},
		},
	},
}

local GEAR: Page = {
	id = "Gear",
	title = "GEAR & STYLE",
	colour = Color3.fromRGB(255, 96, 60),
	entries = {
		{
			name = "GEAR CRATES",
			text = "Gear comes from crates. Each crate holds one piece of its kind. Crates you buy wait in your INVENTORY until you open them. Gear makes lifts easier. It never changes your Competition Number.",
			facts = {
				fact("PRICE", coins(GearStatsConfig.Crates[1].price)),
				fact("KINDS", string.format("%d", #GearStatsConfig.Crates)),
			},
			where = "The Shop, or RANKS for free ones",
			icon = BattlePassConfig.Icons.GearCrate,
		},
		{
			name = "RARITY",
			text = "Every piece from a crate has a rarity. Rarer gear gives more technique and trains your technique faster. Wear one piece in each place and the bonuses add up.",
			facts = {
				fact("KINDS", string.format("%d, %s to %s", #RARITIES, LOWEST.id, HIGHEST.id)),
				fact("TECHNIQUE", string.format("+%s to +%s", shown(LOWEST.technique), shown(HIGHEST.technique))),
				fact("TRAINING SPEED", string.format("+%s to +%s", percent(LOWEST.trainingSpeed), percent(HIGHEST.trainingSpeed))),
			},
		},
		{
			name = "LEGENDARY SETS",
			text = "Everything Legendary is part of a set. The Lava set comes out of crates, each piece made for you in its own scene. The people below have sets of their own: win their three Legendary moves and their quests open.",
			facts = {
				fact("FIRST SET", LAVA_SET.name),
				fact("PIECES", string.format("%d", #LAVA_SET.slots)),
				fact("WEAR THEM ALL", string.format("+%s technique on every lift", shown(LAVA_SET.technique))),
			},
			where = "Gear crates, at the Shop",
			icon = ICONS.lava_belt,
		},
		{
			name = FERRY_SET.name,
			text = "Halden Reed rows the ferry at night, and he is looking for somebody to hand it on to. He won't say what comes with it. Win his walk-out, celebration and fail at Russ Swole, then ask him.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Halden.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(FERRY_SET.technique))),
				fact("NEEDS", "A Regional win for the last quest"),
			},
			where = "Halden Reed, in the upstairs lounge",
			icon = CelebrationConfig.byId.NightCrossing.picture, -- (not the gear: that is a secret)
		},
		{
			name = DRUM_SET.name,
			text = "Rorik Drumm says a quiet lift is a wasted lift. He keeps a case nobody has seen inside, and it opens one lock at a time. Win his walk-out, celebration and fail at Russ Swole, then ask him.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Rorik.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(DRUM_SET.technique))),
				fact("NEEDS", "A Regional win for the last quest"),
			},
			where = "Rorik Drumm, in the cardio room",
			icon = CelebrationConfig.byId.TheWholeKit.picture, -- (not the gear: that is a secret)
		},
		{
			name = ECLIPSE_SET.name,
			text = "Ryo Tachi gave up everything he had for one perfect swing. He won't say what was left of him after. Win his walk-out, celebration and fail at Russ Swole, then ask him. It is the hardest line of quests in the gym.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Ryo.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(ECLIPSE_SET.technique))),
				fact("NEEDS", string.format("%d State Championships, %d Nationals, 3 for 3 on each lift, 9 for 9 in %d meets", GymQuestConfig.StateMeets, GymQuestConfig.NationalsMeets, GymQuestConfig.PerfectMeets)),
				fact("WEIGHTS", "2nd and 3rd attempts 105% of your max or more"),
			},
			where = "Ryo Tachi, in the Dojo upstairs",
			icon = CelebrationConfig.byId.TheLastEclipse.picture, -- (not the gear: that is a secret)
		},
		{
			name = GALE_SET.name,
			text = "Haruki Senpu trains with two copies of himself, and one of them keeps quitting. He says anybody can learn it if they don't stop. Win his walk-out, celebration and fail at Russ Swole, then ask him.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Senpu.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(GALE_SET.technique))),
				fact("NEEDS", string.format("%d State Championships, %d Nationals, 3 for 3 on each lift, 9 for 9 in %d meets", GymQuestConfig.StateMeets, GymQuestConfig.NationalsMeets, GymQuestConfig.PerfectMeets)),
				fact("WEIGHTS", "2nd and 3rd attempts 105% of your max or more"),
			},
			where = "Haruki Senpu, in the warm-up room",
			icon = CelebrationConfig.byId.TheWholeGale.picture, -- (not the gear: that is a secret)
		},
		{
			name = KING_SET.name,
			text = "Sun Wukong eats on a cloud in W Chews and gets bored easily. He says he once stole a king's things for a joke and they fit him. Win his walk-out, celebration and fail at Russ Swole, then ask him.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Wukong.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(KING_SET.technique))),
				fact("NEEDS", string.format("%d State Championships, %d Nationals, 3 for 3 on each lift, 9 for 9 in %d meets", GymQuestConfig.StateMeets, GymQuestConfig.NationalsMeets, GymQuestConfig.PerfectMeets)),
				fact("WEIGHTS", "2nd and 3rd attempts 105% of your max or more"),
			},
			where = "Sun Wukong, in W Chews",
			icon = CelebrationConfig.byId.TheKingWakes.picture, -- (not the gear: that is a secret)
		},
		{
			name = QUEEN_SET.name,
			text = "Brunhild was a queen in an old poem, and nobody could win her who had not beaten her in three contests. She is still waiting. Win her walk-out, celebration and fail at Russ Swole, then ask her.",
			facts = {
				fact("QUESTS", string.format("%d", #GymQuestConfig.Lines.Brunhild.steps)),
				fact("EACH PIECE", string.format("+%s technique, only suits and bench shirts give more", shown(GearStatsConfig.QuestGear.technique))),
				fact("WEAR ALL THE GEAR", string.format("+%s more on every lift", shown(QUEEN_SET.technique))),
				fact("NEEDS", string.format("%d State Championships, %d Nationals, 3 for 3 on each lift, 9 for 9 in %d meets", GymQuestConfig.StateMeets, GymQuestConfig.NationalsMeets, GymQuestConfig.PerfectMeets)),
				fact("WEIGHTS", "2nd and 3rd attempts 105% of your max or more"),
			},
			where = "Brunhild, on the strongman beach at the atlas stones",
			icon = CelebrationConfig.byId.TheQueensStone.picture, -- (not the gear: that is a secret)
		},
		{
			name = "ACCESSORIES AND OUTFITS",
			text = "One accessory and one outfit go over your gear. An accessory has one small boost while you wear it. Outfits are for looks. You earn them from people in the gym, they are never sold.",
			facts = {
				fact("ACCESSORIES", "One at a time"),
				fact("LEGENDARY ONES", "+15 technique on one lift"),
				fact("RARE ONES", "+3% stats from every gym job"),
			},
			where = "Inventory (" .. INVENTORY_KEY .. ")",
			icon = BattlePassConfig.Icons.GearCrate,
		},
		{
			name = "SCRAP",
			text = "Do not need a piece? Scrap it for coins. It is gone for good, so the button asks you twice. Rarer pieces pay more.",
			facts = {
				fact(string.upper(LOWEST.id), coins(LOWEST.scrap)),
				fact(string.upper(HIGHEST.id), coins(HIGHEST.scrap)),
				fact("MOST YOU CAN OWN", string.format("%d pieces", GearStatsConfig.MaxPieces)),
			},
			where = "INVENTORY button, pick a piece",
		},
		{
			name = "SINGLET",
			text = "The tight one-piece suit lifters wear at meets, over a T-shirt. You always wear one at a meet.",
			facts = { fact("HELPS", "All three lifts") },
			where = "Singlet Crate, at the Shop",
			icon = ICONS.singlet_central,
		},
		{
			name = "BELT",
			text = "A thick, stiff belt around your waist. Lifters push their belly against it to stay tight under heavy weight.",
			facts = { fact("HELPS", "All three lifts") },
			where = "Belt Crate, at the Shop",
			icon = ICONS.belt_black,
		},
		{
			name = "KNEE SLEEVES",
			text = "Tight sleeves that keep your knees warm and help you out of the bottom of a squat.",
			facts = { fact("HELPS", "Squat") },
			where = "Knee Sleeve Crate, at the Shop",
			icon = ICONS.sleeves_black,
		},
		{
			name = "WRIST WRAPS",
			text = "Strong bands around your wrists that keep them straight when you hold a heavy bar.",
			facts = { fact("HELPS", "Bench and deadlift") },
			where = "Wrist Wrap Crate, at the Shop",
			icon = ICONS.wraps_classic,
		},
		{
			name = "RARE SUITS",
			text = "The Squat Suit, Bench Shirt and Deadlift Suit are the rarest gear. They never come from crates. They only drop at meets with another real player, and each one helps one lift a lot.",
			facts = {
				fact("TECHNIQUE", string.format("+%s on its lift", shown(SUIT.technique))),
				fact("SCRAP", coins(SUIT.scrap)),
			},
			where = "Finish meets with other players",
			icon = ICONS.suit_squat,
		},
		{
			name = "THE SUIT TEST",
			text = "A rare suit is locked until your coach sees you can use it. Press TEST on it, then make three good lifts in a row, each one heavier. Pass once and you can wear it.",
			facts = {
				fact("THE WEIGHTS", string.format("%s, %s, %s", percent(TEST.Shares[1]), percent(TEST.Shares[2]), percent(TEST.Shares[3]))),
				fact("IF YOU MISS", string.format("Try again in %d hours", TEST.WaitSeconds // 3600)),
			},
			where = "INVENTORY button, pick the suit",
		},
		{
			name = "CLOTHES",
			text = "Pick a shirt, bottoms and shoes in any colour, all free. The GEAR switch shows or hides your lifting gear over your clothes.",
			facts = {
				fact("COLOURS", string.format("%d", #ClothesConfig.Colours)),
				fact("PRICE", "Free"),
			},
			where = "INVENTORY button, then CLOTHES",
		},
	},
}

local COACH_PAGE: Page = {
	id = "Coaches",
	title = "COACHES",
	colour = Color3.fromRGB(46, 150, 92),
	entries = {
		{
			name = "THE GYM OWNER",
			text = "He runs this gym and he is your first coach, for free. He watches you at meets until you hire someone else. Get close to him and meets pay you more coins.",
			facts = {
				fact("PRICE", "Free"),
				fact("BEST BONUS", string.format("+%s coins from meets", percent(BOND.CoinsPerLevel * BOND.MaxLevel))),
			},
			where = "His office, left side of the main hall",
		},
		{
			name = string.upper(COACHES.Squat.name),
			text = "The squat coach. Very short and very strong. Ask him for a squat quest (it raises your Squat Number), or hire him to have him with you at meets.",
			facts = { fact("HIS LIFT", "Squat") },
			where = "An upstairs room, see the board",
		},
		{
			name = string.upper(COACHES.Bench.name),
			text = "The bench coach. Huge chest and arms, skinny legs. Ask him for a bench quest (it raises your Bench Number), or hire him to have him with you at meets.",
			facts = { fact("HIS LIFT", "Bench press") },
			where = "An upstairs room, see the board",
		},
		{
			name = string.upper(COACHES.Deadlift.name),
			text = "The deadlift coach. Lean, with very long arms and legs. Ask him for a deadlift quest (it raises your Deadlift Number). He can also teach you a new way to pull.",
			facts = { fact("HIS LIFT", "Deadlift") },
			where = "An upstairs room, see the board",
		},
		{
			name = "DAILY JOBS",
			text = "Ask a coach for a quest and he gives you a job: make good lifts in today's meets. Do it and that lift's Competition Number goes up. You do not have to hire him.",
			facts = {
				fact("THE JOB", string.format("%d good lifts of his lift", QuestConfig.GoodLiftsNeeded)),
				fact("PAYS", string.format("%d full day of training", QuestConfig.RewardTrainingDays)),
				fact("MOCK MEET", "Does not count"),
			},
			where = "Talk to a coach",
		},
		{
			name = "HIRING A COACH",
			text = "Ask a coach to coach you and pay him. Then you must pass two tests to prove yourself. After that he is yours for good, and you can switch between the coaches you have hired.",
			facts = { fact("PRICE", coins(CoachingConfig.Price)), fact("COACHES AT ONCE", "1") },
			where = "Talk to a coach",
		},
		{
			name = "TEST 1: DON'T MISS",
			text = "Make good lifts in a row in your Mock Meet room, on the coach's lift, with your full Competition Number on the bar. Miss one and you have to pay again.",
			facts = {
				fact("GOOD LIFTS", string.format("%d in a row", TRIAL_1.Lifts)),
				fact("WEIGHT", percent(TRIAL_1.PercentOfCn) .. " of your number"),
			},
		},
		{
			name = "TEST 2: A REAL MEET",
			text = "At a real meet, make all three tries on his lift, go heavy on the last one and finish near the top. Against only computer lifters you must win. You can try as often as you like.",
			facts = {
				fact("LAST TRY", percent(TRIAL_2.ThirdAtLeast) .. " of your number"),
				fact("PLACE", string.format("Top %d", TRIAL_2.TopPlacesWithPlayers)),
			},
		},
		{
			name = "BONDS",
			text = "Make all three tries on your coach's lift at a meet and your bond goes up. A higher bond means his lift's Competition Number goes up faster, that lift is easier at meets while he is your coach, and you get new titles.",
			facts = {
				fact("TOP LEVEL", string.format("%d", BOND.MaxLevel)),
				fact("NUMBER GAINED AT TOP", string.format("+%s on his lift", percent(BOND.GainsPerLevel * BOND.MaxLevel))),
				fact("EASIER AT TOP", percent(BOND.TechniquePerLevel * BOND.MaxLevel) .. " on his lift"),
				fact("DAILY JOB", "Half a level, once hired"),
			},
			where = "Ask him: How's our bond?",
		},
		{
			name = "SUMO DEADLIFT",
			text = "A deadlift with your feet very wide. The typing gets easier, but the timing check at the top gets harder. Coach Sumo teaches it when your bond is high enough.",
			facts = {
				fact("BOND LEVEL", string.format("%d with Coach Sumo", CoachingConfig.Sumo.Level)),
				fact("TYPING", percent(CoachingConfig.Sumo.TypingEasier) .. " easier"),
				fact("TIMING CHECK", percent(CoachingConfig.Sumo.LockoutHarder) .. " harder"),
			},
			where = "Ask Coach Sumo: Deadlift stance",
		},
		{
			name = "JOBS FROM GYM PEOPLE",
			text = "People in the gym need a hand. A yellow ! over someone means they have a job for you, a green ? means you are done: go there to get paid. Every job raises one stat, and QUESTS shows which one and by how much. Everyone has a new job every day.",
			facts = {
				fact("AT ONE TIME", string.format("%d jobs", GymQuestConfig.MaxActive)),
				fact("EVERY DAY", string.format("Up to %d jobs", GymQuestConfig.MaxPaidPerDay)),
				fact("THEY PAY", "A lift's Competition Number, or one technique stat"),
			},
			where = "Ask them: Need a hand?",
		},
	},
}

local FOOD: Page = {
	id = "Food",
	title = "FOOD, BOOSTS & LUCK",
	colour = Color3.fromRGB(230, 80, 90),
	entries = {
		{
			name = "W CHEWS",
			text = "The restaurant. Talk to the Chef, choose steaks or meet meals and how long they cook. Pick them up when they are done and eat them from your INVENTORY.",
			facts = { fact("AT ONE TIME", "1 cook"), fact("COOKS OFFLINE", "Yes") },
			where = "TELEPORT button, then W CHEWS",
			icon = ICON_KITCHEN,
		},
		{
			name = "STEAKS",
			text = "Eat steaks, then train at the racks: your Competition Number and your technique go up faster. They do nothing at meets. Eat about 50 every day and the racks keep up with meets, but meets with meet meals always give more.",
			facts = {
				fact("PRICE", string.format("%s each for %d hours", coins(KitchenConfig.PricePerSteak), KitchenConfig.BoostHours)),
				fact("10 STEAKS", KitchenConfig.percentText(KitchenConfig.boostPercent(10)) .. " stats from racks"),
				fact(string.format("%d STEAKS", KitchenConfig.MaxSteaksPerCook),
					KitchenConfig.percentText(KitchenConfig.boostPercent(KitchenConfig.MaxSteaksPerCook)) .. ", the most"),
			},
			where = "Talk to the Chef at W Chews",
		},
		{
			name = "MEET MEALS",
			text = "Chicken, rice and broccoli. Eat them, then compete: good lifts raise your Competition Number and technique more than normal. They do nothing at the racks, and you can have steaks going too.",
			facts = {
				fact("PRICE", string.format("%s each for %d hours", coins(KitchenConfig.PricePerMeal), KitchenConfig.BoostHours)),
				fact("10 MEALS", KitchenConfig.percentText(KitchenConfig.boostPercent(10, "Meal")) .. " stats from meets"),
			},
			where = "Talk to the Chef at W Chews",
		},
		{
			name = "COOKING TIME",
			text = "You choose the time. The boost lasts exactly as long as the food cooked. Short cooks cost less, but long cooks are cheaper for each hour of boost.",
			facts = {
				fact("SHORTEST", string.format("%d minutes", KitchenConfig.CookHours[1] * 60)),
				fact("LONGEST", string.format("%d hours", KitchenConfig.CookHours[#KitchenConfig.CookHours])),
			},
		},
		{
			name = "COOK SKIP",
			text = "Finishes the food that is cooking right now, whatever time is left. The boost still lasts as long as the full cook. Tell the Chef to skip the wait to use one.",
			where = "The battle pass",
		},
		{
			name = "LUCK",
			text = "Luck changes how easily you find rare things in crates, celebration spins and rare suit drops. Above 1x is good. Below 1x is bad.",
			facts = {
				fact("WORST", LuckConfig.multiplierText(LuckConfig.LowestMultiplier)),
				fact("BEST", LuckConfig.multiplierText(LuckConfig.HighestMultiplier)),
				fact("MYTHIC LUCK", string.format("5x to 10x, 1 spin in %d", math.floor(1 / LuckConfig.mythicChance() + 0.5))),
			},
		},
		{
			name = "WHEEL OF LUCK",
			text = "Spin it to set your luck. A new spin replaces your old luck, even if the old one was better. The wheel shows you everything it can land on.",
			facts = {
				fact("FREE SPINS", "1 every day"),
				fact("GOOD LUCK LASTS", string.format("%d hours", LuckConfig.LuckHours)),
				fact("BAD LUCK LASTS", string.format("%d hours", LuckConfig.BadLuckHours)),
			},
			where = "The back room of W Chews",
			icon = DailyRewardConfig.Icons.LuckWheel,
		},
		{
			name = "THE BOSS'S STEAK GAME",
			text = "The Boss is the cow who runs the back room. He hides a steak under one of three lids and moves them around. Find the steak to win one more spin of the wheel. It costs nothing.",
			facts = {
				fact("TRIES", string.format("%d a day", LuckConfig.GameTriesPerDay)),
				fact("TIME TO PICK", string.format("%d seconds", LuckConfig.Shuffle.AnswerSeconds)),
			},
			where = "EMPLOYEES ONLY door in W Chews",
		},
		{
			name = "WANDERING STRONGMAN",
			text = "Now and then a strongman shows up on the beach, and a message tells everyone. Talk to him and he sells flasks from his bag. He has only a few, then he leaves.",
			facts = {
				fact("STAYS FOR", string.format("%d minutes", RareStrongmanConfig.StaySeconds // 60)),
				fact("FLASKS", "One for every two players"),
			},
			where = "Strongman Beach",
		},
		{
			name = "EXPERIMENT FLASKS",
			text = "Drink one, then train or compete: your Competition Number and technique go up faster, at racks and at meets. Only one works at a time. You buy them from the strongman or get them from rewards.",
			facts = {
				fact(BOOSTERS[1].name, string.format("+%d%% stats", BOOSTERS[1].percent)),
				fact(BOOSTERS[2].name, string.format("+%d%% stats", BOOSTERS[2].percent)),
				fact(BOOSTERS[3].name, string.format("+%d%% stats", BOOSTERS[3].percent)),
			},
			where = "INVENTORY button, then BOOSTS",
			icon = BOOSTERS[2].icon,
		},
	},
}

local GYM: Page = {
	id = "Gym",
	title = "INSIDE THE GYM",
	colour = Color3.fromRGB(60, 190, 200),
	entries = {
		{
			name = "MAIN HALL",
			text = "Where you train. Every rack does squat, bench and deadlift. One lifter at a rack, so find a free one and hold E.",
			facts = { fact("RACKS", string.format("%d", #TrainingStationConfig.GymRacks)) },
			where = "Straight ahead from the lobby",
		},
		{
			name = "SHOP",
			text = "Buy gear crates with your coins, or claim the free ones you got from ranking up.",
			where = "Ground floor, or TELEPORT",
			icon = ICON_SHOP,
		},
		{
			name = "MOCK MEET ROOM",
			text = "Check in at the desk to start a practice meet. You are taken to your own private room.",
			where = "Upstairs, or TELEPORT",
			icon = ICON_MOCK_MEET,
		},
		{
			name = "THE GYM OWNER'S OFFICE",
			text = "Come here with any question. He opens this Index and tells you where to go next.",
			where = "Left side of the main hall",
		},
		{
			name = "COACHES ROOM",
			text = "The board outside the door tells you which room each coach is in right now. Sometimes one of them is in here.",
			where = "Upstairs, at the front",
		},
		{
			name = "UPSTAIRS ROOMS",
			text = "The Classroom, Media Room, Lounge, Trophy Room and Warm-up Room. The three lift coaches spread out here, and they change rooms in every server.",
			where = "Upstairs",
		},
		{
			name = "CARDIO ROOM",
			text = "Hop on a treadmill for a music game: press each arrow in time with the beat. It gets faster and faster. The longest runs go on the board. The bikes, rowers and ski machines are just for fun.",
			facts = {
				fact("COMPUTER", "Arrow keys, or " .. table.concat(CardioRhythmConfig.LaneLabels, " ")),
				fact("FASTER EVERY", string.format("%d seconds", CardioRhythmConfig.LevelSeconds)),
				fact("BOARD", string.format("Top %d, week and all time", CardioRhythmConfig.Leaderboard.TopCount)),
			},
			where = "Ground floor",
		},
		{
			name = "RUSS SWOLE",
			text = "Pay him to spin for new moves: walk-outs, celebrations, fails and emotes. You keep what you win. Land on one you already have and you get some coins back. The Legendary ones belong to people in the gym: win all three of someone's and their quests open.",
			facts = {
				fact("ONE SPIN", coins(CelebrationConfig.Spin.price)),
				fact("LEGENDARY FOR SURE", string.format("Within %d spins of one kind", CelebrationConfig.Spin.sureWithin)),
				fact("ALREADY HAVE IT", coins(CelebrationConfig.Spin.duplicateRefund) .. " back"),
			},
			where = "The dumbbell corner, ground floor",
		},
		{
			name = "EMOTES AND MOVES",
			text = "Open the wheel to do an emote. Use the arrows on it to choose your walk-out, your celebration and what you do after a miss, for each of your three tries.",
			facts = { fact("KEY", EMOTE_KEY), fact("EMOTES", string.format("%d to collect", #EmoteConfig.List)) },
			where = "EMOTES button",
			icon = ICON_EMOTES,
		},
		{
			name = "RECORDS WALL",
			text = "The best squat, bench, deadlift and total ever done in every weight class, from every server. Beat one at a meet with another real player and your name goes up.",
			where = "The back wall of the main hall",
		},
		{
			name = "PEOPLE IN THE GYM",
			text = "Staff in CENTRAL shirts look after the desk, the shop, the bars and the spa. Members train and rest all over the gym. Walk up to anyone and press E to talk. Some of them know good tips.",
			where = "Everywhere inside",
		},
		{
			name = "SAUNA, ICE BATH, MASSAGE",
			text = "The Recovery and Spa hallway. It is just for hanging out: it does not change your stats.",
			where = "Upstairs, past the spa desk",
		},
		{
			name = "CAFE AND SUPPLEMENT BAR",
			text = "Places to sit and hang out. Steaks and meet meals, which give you more stats, come from W Chews, outside.",
			where = "Ground floor, by the lobby",
		},
	},
}

local CAMPUS: Page = {
	id = "Campus",
	title = "OUTSIDE THE GYM",
	colour = Color3.fromRGB(84, 200, 96),
	entries = {
		{
			name = "THE ISLAND",
			text = "The gym is on a round island. A wide path goes in a circle past every building, with a park in the middle and the sea all around. Signposts show you the way.",
			where = "Go out of the gym's front doors",
		},
		{
			name = "W CHEWS",
			text = "The restaurant. The Chef cooks steaks and meet meals for you, and The Boss keeps his Wheel of Luck in the back.",
			where = "Left side of the circle",
			icon = ICON_KITCHEN,
		},
		{
			name = "LOCAL MEET BUILDING",
			text = "Go to the doors and hold E to enter the Local meet room. Every Local and Regional meet starts in there.",
			where = "Right side of the circle, or MEET",
			icon = ICON_LOCAL_MEET,
		},
		{
			name = "STATE ARENA",
			text = "Home of the State meet. Anyone can go in and watch from the stands. Lifters with enough State points sign up on the floor.",
			where = "Far right of the circle, or MEET",
			icon = MeetPickerConfig.Art.State,
		},
		{
			name = "NATIONALS ARENA",
			text = "The biggest building on the island. If you have your Nationals spot, you can also sign up at the desk inside.",
			where = "Far left of the circle",
		},
		{
			name = "STRONGMAN BEACH",
			text = "A beach full of tyres, logs and giant stones. The Hercules Hold is here, and it is where the Wandering Strongman shows up.",
			where = "On the sand, left of the gym",
		},
		{
			name = "HERCULES HOLD",
			text = "Hold up two falling columns by hitting one timing check after another. They never stop, and one miss ends it. The longest holds go on the board. Just for glory. Brunhild lifts her stone next to it.",
			facts = { fact("BOARD", string.format("Top %d", HerculesHoldConfig.Leaderboard.TopCount)) },
			where = "Strongman Beach",
		},
		{
			name = "COMMUNITY CENTER",
			text = "The plaza: the big glass hall in the middle of the park. Sofas, a juice bar and lots of seats, a good place to meet up with friends.",
			where = "The middle of the circle",
		},
		{
			name = "CHAMPIONS WALK",
			text = "One board for every weight class with the best meet totals in the game. The top three lifters stand on the podium in front of it.",
			facts = {
				fact("BOARDS", string.format("%d", #CLASSES)),
				fact("EACH SHOWS", string.format("Top %d", CampusConfig.ChampionsWalk.leaderboard.topCount)),
			},
			where = "In front of the Community Center",
		},
	},
}

-- What players get stuck on.
local HELP: Page = {
	id = "Help",
	title = "STUCK? READ THIS",
	colour = Color3.fromRGB(255, 110, 170),
	entries = {
		{
			name = "I DON'T KNOW WHERE TO GO",
			text = "Press TELEPORT and pick a place: it takes you straight there. For a meet press MEET. For your quests press QUESTS on the left side: it says who to talk to and where they are.",
			facts = { fact("TELEPORT / MEET", "T / M") },
		},
		{
			name = "MY NUMBER STOPPED GOING UP",
			text = "You are burnt out on that lift: you trained it as far as it goes today. Switch to a lift you have not trained yet, train technique, or go to a meet: a good lift above your Competition Number there still raises it.",
			facts = { fact("STARTS AGAIN", "Midnight UTC") },
		},
		{
			name = "I NEED COINS",
			text = "Meets pay the most, even if you come last, as long as you make one good lift in each. Ranks, daily rewards and playtime rewards pay too.",
			facts = { fact("LOCAL MEET", finishPay("Local")), fact("REGIONAL MEET", finishPay("Regional")) },
			icon = BattlePassConfig.Icons.Coins,
		},
		{
			name = "THE LIFTS ARE TOO HARD",
			text = "Pick a lighter weight: it makes the game easier. Then train technique for that lift at a rack and wear better gear. You can practise at any weight for free.",
			where = "Any rack, then PRACTICE LIFTS",
		},
		{
			name = "I MISSED ALL THREE TRIES",
			text = "Then you have no total at that meet, and no pay for finishing. Nothing else is lost: your numbers, rank and gear stay. Next time start lighter and get one good lift first.",
			facts = { fact("SAFE FIRST TRY", percent(LocalMeetConfig.OpenerSuggestionPercent) .. " of your number") },
		},
		{
			name = "WHERE IS WHAT I WON?",
			text = "Crates, food, flasks, gear, suits and trophies all wait in your INVENTORY. New celebrations and walk-outs are on the EMOTES wheel. Rewards with a red dot still have to be claimed.",
			facts = { fact("INVENTORY", INVENTORY_KEY), fact("EMOTES", EMOTE_KEY) },
		},
		{
			name = "I CAN'T GET INTO STATE",
			text = "You need State points in the class you weigh now. If you changed weight class, your points are still there but they count for the old class.",
			where = "STATS button, STATE POINTS",
		},
		{
			name = "MY FOOD DOES NOTHING",
			text = "Food only works after you eat it: open your INVENTORY and press EAT. Steaks give you more stats from the racks. Meet meals give you more stats from meets.",
			where = "INVENTORY button",
		},
		{
			name = "TURN THE MUSIC OFF",
			text = "Press the note button next to your coins. Press it again to turn the music back on. The game remembers what you picked.",
			where = "Next to your coins",
		},
	},
}

local IndexConfig = {}

-- A set whose person isn't in the gym (GymPeopleConfig `away`) stays out of the Index too: nobody can win its moves yet.
for _, person in ipairs(GymPeopleConfig.People) do
	local set = if person.id == "Halden" then FERRY_SET elseif person.id == "Rorik" then DRUM_SET else nil
	if set and person.away then
		for index = #GEAR.entries, 1, -1 do
			if GEAR.entries[index].name == set.name then
				table.remove(GEAR.entries, index)
			end
		end
	end
end

-- THE BATTLE PASS, only while it is open (BattlePassConfig.open: Studio, or live): second and third on RANKS & REWARDS.
if BattlePassConfig.open() then
	local xp = BattlePassConfig.Xp
	table.insert(RANKS.entries, 3, {
		name = "BATTLE PASS",
		text = "A season of rewards. Play to fill the bar: every full bar is a level, and levels give coins, crates, cook skips and titles. The FREE row is for everyone. The PREMIUM row gives about twice as much.",
		facts = {
			fact("LEVELS", string.format("%d", BattlePassConfig.Tiers)),
			fact("ONE LEVEL", CoinConfig.format(BattlePassConfig.XpPerTier) .. " pass XP"),
			fact("SEASON", string.format("%d days", BattlePassConfig.Season.days)),
		},
		where = "PASS button, then CLAIM",
	})
	table.insert(RANKS.entries, 4, {
		name = "PASS XP",
		text = "Meets fill the pass fastest, and your first meet of the day gives extra. Coach quests, gym jobs, daily rewards and training fill it too. When a new season starts, the bar starts again at 0.",
		facts = {
			fact("FIRST MEET", string.format("+%d a day", xp.FirstMeet.xp)),
			fact("EVERY MEET", string.format("+%d with a total", xp.Meet.xp)),
			fact("COACH QUEST", string.format("+%d", xp.CoachQuest.xp)),
			fact("TRAINING", string.format("+%d a minute, up to %d", xp.TrainMinute.xp, xp.TrainMinute.cap)),
		},
		where = "PASS button, then HOW TO EARN",
	})
	if PlateDesignConfig.any() then
		table.insert(GEAR.entries, {
			name = "PLATES AND BARS",
			text = "Your own look for the plates and for the bar itself, in the gym and at meets. Wear one of each. They change nothing about the lift: 25 kg is still 25 kg. They come from the battle pass and from season crates.",
			icon = PlateDesignConfig.Designs[1].picture,
			facts = {},
			where = "INVENTORY, then SKINS",
		})
		local texts = {
			{ kind = "Season", where = "PASS free rewards, open it in INVENTORY",
				text = "This season's crate. Mostly normal gear, as in the Shop's crates. The rarest drop is a MYTHIC: Christmas plates, a bar or gear, straight from Santa's factory. Press WHAT'S INSIDE to see every chance." },
			{ kind = "Golden", where = "PASS premium rewards, open it in INVENTORY",
				text = "Premium's own crate. The same things as the Winter Crate, but MYTHIC and LEGENDARY come twice as often. Press WHAT'S INSIDE to see every chance." },
		}
		for _, one in texts do
			local crate = BattlePassConfig.seasonCrate(one.kind)
			if crate then
				local odds = {}
				local normal, legendary = 0, 0
				for _, entry in crate.normal do
					if entry.rarity == "Legendary" then
						legendary = entry.odds
					else
						normal += entry.odds
					end
				end
				table.insert(odds, fact("NORMAL GEAR", PlateDesignConfig.percent(normal)))
				table.insert(odds, fact("LEGENDARY GEAR", PlateDesignConfig.percent(legendary)))
				table.insert(odds, fact("MYTHIC (CHRISTMAS)", string.format("%s, %d different", PlateDesignConfig.percent(PlateDesignConfig.ownOdds(crate)), #crate.designs)))
				table.insert(odds, fact("SAME ONE AGAIN", CoinConfig.format(crate.repeatCoins) .. " coins (plates, bars)"))
				table.insert(GEAR.entries, { name = crate.name, text = one.text, icon = crate.picture, facts = odds, where = one.where })
			end
		end
	end
end

-- In the order the Index shows them.
IndexConfig.Pages = { START, ROAD, HELP, LIFTS, STRENGTH, MEETS, RANKS, GEAR, COACH_PAGE, FOOD, GYM, CAMPUS } :: { Page }

-- The most characters each piece of text may have (the screen is laid out for these).
IndexConfig.Limits = { name = 26, text = 230, label = 16, value = 34, where = 40, facts = 4 }

return IndexConfig
