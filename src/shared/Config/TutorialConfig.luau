--!strict
--[[
	TutorialConfig
	Shared / Config

	THE OPENING: a brand-new player's first minutes (user 2026-12-26, GAME_DESIGN §52). Two parts:

	THE DREAM (Dream below)     the game opens on the last lifts of Nationals: they are their own future self, huge, the
	                            hall roaring, the Gym Owner yelling what to do. One squat, one bench, one deadlift: the three
	                            minigames. Winning it, the picture goes white: they wake up in bed, late for their first
	                            day at the gym, jump up, and stand in front of the gym.
	THE FIRST MEET (Steps)      straight on to the one thing the game is about: a real meet, alone, with him. Then out of the hall, the road
	                            to Nationals in one picture, and the game is theirs.
	WHAT COMES UP (Tips)        the rest is mixed into playing (user 2027-01-01: "the tutorial progresses with their progression like it's
	                            mixed into the gameplay instead of seeming like just a tutorial", "it's just a indication instead of
	                            forcing players"). The Gym Owner OFFERS each thing when it fits: the chef after the first meet, a free
	                            crate once crates are in reach, a rack after a missed lift, the people with a job, his office. SHOW ME
	                            leads there with arrows; the X leaves it, and he brings it up once more after a later meet. What a rack
	                            and the stats are is said the first time they are opened. Each has its gift, paid once ever.

	One short instruction at a time, one tip at a time, and nothing ever lost: the steps and the tips are saved. Server: World/TutorialService (the steps, the gifts),
	World/TutorialDream (the dream). Client: World/DreamScene, UI/Tutorial.
]]

local TutorialConfig = {}

-- What the Gym Owner pays for (user 2026-12-28: "give players both 25 steaks and 25 meet meals"; the meet meals are eaten first,
-- for the first meet: "players would want to keep playing meets for stats").
TutorialConfig.FreeSteaks = 25
TutorialConfig.FreeMeals = 25

-- `gift`: { coins, crate = a free crate in the inventory, steak / meal = a plate of so many cooked steaks / meet meals, spins = luck spins }, given by the
-- server as `giftAt` says: "Start" (the step needs it) or "Done". `says`: the Gym Owner's line as the step begins.
export type Gift = { coins: number?, crate: boolean?, steak: number?, meal: number?, spins: number? }
-- `giftWhy`: what the gift is good for, under it. `lesson`: a lesson told as the step begins (Lessons).
export type Step = { id: string, words: string, gift: Gift?, giftAt: string?, giftText: string?, giftWhy: string?, says: { string }?, lesson: string?,
	funnel: string }

-- In order; the first is the dream. All amounts [PROVISIONAL].
TutorialConfig.Steps = {
	{ id = "Dream", words = "", gift = { coins = 2000 }, giftAt = "Done", giftText = "2,000 COINS", funnel = "Woke up" },
	{ id = "Meet", words = "LIFT IN YOUR FIRST LOCAL MEET", says = { "DR13" }, gift = { coins = 2000 }, giftAt = "Done",
		giftText = "2,000 COINS", giftWhy = "FOR YOUR FIRST MEET, ON TOP OF ITS PAY", funnel = "First meet" },
	-- (out of the hall, or straight into another meet; then the road to Nationals)
	{ id = "Back", words = "FOLLOW THE ARROWS TO THE EXIT SIGN", funnel = "Out of the first meet" },
} :: { Step }
-- The onboarding funnel's numbers, kept from before the change so the dashboard still compares (the dream's own are 1-4).
TutorialConfig.Funnel = { Dream = 5, Meet = 11, Back = 14 } :: { [string]: number }

-- WHAT COMES UP, the most fitting first (server World/TutorialService `due` says when). `offer`: the card's words when he brings it up, `calls` his line
-- then (`callsMissed`: only to somebody who missed a lift in a meet); `words`, `says` and `lesson`: once they pressed SHOW ME. `after`: a lesson once it is done. `inPlace`: never offered, it is said
-- where it happens (the stats opened). A gift with `giftAt` "Done" is paid whenever they do the thing, offered or not.
export type Tip = Step & { offer: string?, calls: { string }?, callsMissed: boolean?, after: string?, inPlace: boolean? }
TutorialConfig.Tips = {
	{ id = "Chef", offer = "HUNGRY? MEET THE CHEF AT W CHEWS", calls = { "DR14" }, words = "MEET THE CHEF AT W CHEWS", says = { "DR15" },
		gift = { meal = TutorialConfig.FreeMeals, steak = TutorialConfig.FreeSteaks }, giftAt = "Done", giftText = "25 MEET MEALS + 25 STEAKS",
		giftWhy = "+24% STATS FROM MEETS  ·  +24% STATS FROM RACKS", funnel = "Met the chef" },
	{ id = "Crate", offer = "A FREE CRATE FROM THE GYM OWNER", calls = { "DR12" }, words = "OPEN YOUR FREE CRATE", lesson = "Crate", after = "Gear",
		gift = { crate = true }, giftAt = "Start", giftText = "A FREE BELT CRATE", giftWhy = "A BETTER BELT MAKES EVERY LIFT EASIER", funnel = "Opened a crate" },
	{ id = "Meal", offer = "EAT A MEET MEAL BEFORE YOUR NEXT MEET", words = "EAT A MEET MEAL", giftText = "+24% STATS FROM MEETS", funnel = "Ate a meet meal" },
	{ id = "Train", offer = "TRAIN YOUR TECHNIQUE AT A RACK", calls = { "DR54" }, callsMissed = true, words = "FOLLOW THE ARROWS TO THE RACK", gift = { coins = 1000 }, giftAt = "Done",
		giftText = "1,000 COINS", giftWhy = "COINS BUY CRATES, FOOD AND NEW LOOKS", funnel = "First training gain" },
	{ id = "Quest", offer = "SOMEBODY IN THE GYM NEEDS A HAND", words = "HELP SOMEBODY WITH A ! OVER THEM", lesson = "Quest", gift = { coins = 5000, spins = 3 },
		giftAt = "Done", giftText = "5,000 COINS + 3 LUCK SPINS", giftWhy = "FOR THE WHEEL OF LUCK, IN THE BACK OF W CHEWS", funnel = "Finished a job" },
	-- (where every question is answered from now on: he stands in his office and opens his Index)
	{ id = "Office", offer = "ANY QUESTIONS? COME TO MY OFFICE", words = "VISIT THE GYM OWNER'S OFFICE", lesson = "Office", gift = { coins = 1000 }, giftAt = "Done",
		giftText = "1,000 COINS", giftWhy = "COME BACK ANY TIME YOU HAVE A QUESTION", funnel = "Found the Index" },
	{ id = "Stats", inPlace = true, words = "", gift = { coins = 1000 }, giftAt = "Done", giftText = "1,000 COINS",
		giftWhy = "A NEW BELT CRATE COSTS 5,000 AT THE SHOP", funnel = "Opened the stats" },
	{ id = "Weight", inPlace = true, words = "", funnel = "Read about weight" },
} :: { Tip }
-- Seconds from one tip to the next, the first one after the first meet, how long an offer stays on the screen, and how often he
-- brings the same thing up at most (the second time only after another meet).
TutorialConfig.TipGap, TutorialConfig.FirstTipAfter, TutorialConfig.OfferSeconds, TutorialConfig.OffersMost = 90, 8, 40, 2
-- (the price of a crate at the Shop: from here on a crate means something to them)
TutorialConfig.CrateCoins = 5000
--[[
	WHAT HE EXPLAINS (user 2026-12-26: "The tutorial explains nothing about the meets at all ... you didnt explain the steaks, or
	how cooking works either. you didnt explain stats at all, or the goal lifters should be going for"). Each lesson is a few
	pages of UI/CoachLesson: his face, a heading, one or two sentences, NEXT when the player has read it, and a gold box round
	what he talks about.

	`mark`: that piece, "Screen/Part" ("Part+Part" = one box round both). `fact`: the page's one number, big and yellow.
	`says`: his recorded line (CoachVoiceConfig.Lines.Owner), whose words are then the page's; `text` until it is recorded.
	`shot`: World/ChefIntro's camera for it. `picture`: over the box, "Meals" (what they do, as bars), "Meets" (a day of meets beside a day at the racks), "Foods" (steak and meet meal side by side) or one of BattlePassConfig.Icons.
]]
export type Page = { head: string, text: string, says: string?, mark: string?, fact: string?, shot: string?, button: string?, picture: string?,
	leave: boolean? } -- (`leave`: a red X beside its button, for a page that offers something)
TutorialConfig.Lessons = {
	-- The rack's panel, the first time it opens.
	Train = {
		{ head = "TRAINING AT A RACK", says = "DR18", mark = "TrainingMenu/Panel",
			text = "This is where you train! Pick a lift, hit start, and your numbers climb the whole time you're at the rack!" },
		{ head = "THREE WAYS TO TRAIN", says = "DR38", mark = "TrainingMenu/Kinds",
			text = "Competition Number makes your max go up! Technique makes the bar easier to control! Practice is for trying a lift, just for fun!" },
	},
	-- The stats, the first time they open.
	Stats = {
		{ head = "YOUR THREE LIFTS", says = "DR19", mark = "Stats/Squat_Name+Deadlift_CN",
			text = "These are your three lifts! Squat, bench and deadlift. That's the most you can lift today, and training pushes them all up!" },
		{ head = "YOUR TOTAL", says = "DR20", mark = "Stats/TotalName+Total", fact = "SQUAT + BENCH + DEADLIFT = TOTAL",
			text = "Add them together and that's your total! In powerlifting, the total is everything!" },
	},
	-- ...and the second time (user 2026-12-26: "you didnt explain weight").
	Weight = {
		{ head = "YOUR WEIGHT CLASS", says = "DR41", mark = "Stats/Class+Bodyweight",
			text = "This is your bodyweight, and that's your weight class! You only go up against lifters your own size, so everybody's got a shot!" },
		{ head = "GETTING BIGGER", says = "DR42", mark = "Stats/WeightGoal", fact = "PICK A CLASS  >  TRAIN  >  GROW",
			text = "Want to get bigger? Press this and pick a heavier class! Every time you train, you grow a little. A bigger body can lift a whole lot more!" },
	},
	-- Before the free crate, and once it is open.
	Crate = {
		{ head = "WHY GEAR MATTERS", says = "DR22", picture = "GearCrate",
			text = "Here's why I'm giving you this! Good gear makes every lift easier, and there's a belt in that crate with your name on it!" },
	},
	Gear = {
		{ head = "WEAR IT", says = "DR23", fact = "RARER GEAR = EASIER LIFTS",
			text = "Look at that! Wear it whenever you lift! The rarer the gear, the more it helps, and the Shop has plenty more crates!" },
	},
	-- After it, once they have seen the gold ??? card in their first crate's reel (UI/CrateOpening; user 2026-12-26: "make sure
	-- the first crate the lifter opens, shows like a legendary item, have it like a ??? tho").
	Mystery = {
		{ head = "THE GOLD ???", says = "DR46", fact = "LEGENDARY = 1 IN 100",
			text = "Did you see that gold one with the question marks? That's a legendary! They're super rare, and when you finally get one, trust me, you'll know!" },
	},
	-- Not in the first day: the first time ever that they hit the day's Competition Number limit (user 2026-12-27: "have coach
	-- explain to the user that they are burnt out for the day and cant keep training it. Then it recommends them to start
	-- training the specific stats from the normal training racks, or they can continue doing meets and continue gaining more
	-- money"). server Training/TrainingStationService says when, with the rack's panel open.
	BurntOut = {
		{ head = "YOU'RE BURNT OUT!", says = "DR43", fact = "BACK TO FULL TOMORROW",
			text = "Whoa, hold up, champ! You're burnt out for today! Training here won't raise your Competition Number any more until tomorrow. That was a great day of work!" },
		{ head = "TRAIN YOUR TECHNIQUE", says = "DR44", mark = "TrainingMenu/Kinds", fact = "TECHNIQUE HAS NO DAILY LIMIT",
			text = "But you're not done! Stay at the rack and train your technique! Pick it right here. It never burns you out, and it makes every lift easier!" },
		{ head = "OR GO LIFT IN A MEET", says = "DR45", fact = "MEETS CAN STILL RAISE YOUR NUMBERS TODAY", button = "GOT IT",
			text = "Or go lift in a meet! You can do as many as you want, and every single one pays you more money! So, what's it going to be?" },
	},
	-- Rich for the first time (CoinConfig.GearHint, client UI/GearHint). The user's words.
	GearHint = {
		{ head = "THAT'S A LOT OF COINS!", says = "DR53", fact = "BELTS, SLEEVES, WRAPS AND SINGLETS", button = "GO SHOP", leave = true,
			text = "Hey, champ! I see you've got a lot of coins! Why don't you go to the SBD shop and buy some more gear?" },
	},
	-- In the Local room.
	MeetRoom = {
		{ head = "THE MEETS", says = "DR24",
			text = "This is where meets happen! Step on a floor and you're in. Your first one is just you and me, so step right up!" },
	},
	-- Their first meet's first choice.
	MeetChoose = {
		{ head = "HOW A MEET WORKS", says = "DR25", mark = "LocalMeet/Attempts", fact = "3 LIFTS  x  3 ATTEMPTS",
			text = "Here's how a meet works! Three lifts, three tries at each one. Your best squat, bench and deadlift make your total!" },
		{ head = "PICK YOUR WEIGHT", says = "DR26", mark = "LocalMeet/Well+Share_1+Share_8",
			text = "Pick your weight here! It shows how close you are to your max. Start light and get one in the bank!" },
		{ head = "NOT SURE?", says = "DR27", mark = "LocalMeet/Need_1+Need_3",
			text = "Not sure what to pick? Tap one of these! Safe is one you should make. PR is a brand new best!" },
		{ head = "MAKE IT OR MISS IT", says = "DR28", mark = "LocalMeet/Make+Miss", fact = "LIFT ABOVE YOUR NUMBER TO RAISE IT",
			text = "This is what you get if you make it, and what happens if you don't. Miss all three and your meet is over, so be smart!" },
		{ head = "LOCK IT IN", says = "DR29", mark = "LocalMeet/Confirm", button = "GOT IT",
			text = "Happy with it? Lock it in! Then we chalk up and go lift!" },
	},
	-- The second attempt.
	MeetLights = {
		{ head = "THE THREE LIGHTS", says = "DR30", fact = "2 WHITE LIGHTS = GOOD LIFT", button = "GOT IT",
			text = "Three judges, three lights! Two whites and the lift counts! Now go a little heavier. Only your best one goes in your total!" },
	},
	-- The meet's end.
	MeetDone = {
		{ head = "WHAT A MEET PAYS", says = "DR31", fact = "FINISHING + YOUR PLACE + 9 GOOD LIFTS",
			text = "And that's a meet! Finishing pays, winning pays more, and nine good lifts out of nine pays extra!" },
		-- (user 2026-12-28: "players need to know that they get stats from meets, and for now that is their main source",
		-- GAME_DESIGN §37.1. Only a good lift above the number raises it.)
		{ head = "MEETS RAISE YOUR STATS", says = "DR49", picture = "Meets",
			text = "And here's the big one! Most of your stats come from meets! Every good lift raises your technique, and one that's heavier than your Competition Number raises that too!" },
		{ head = "GYM RECORDS", says = "DR32", fact = "BREAK A GYM RECORD = BONUS COINS",
			text = "Next time you lift against real people! Beat the best lift in this gym at your weight, and that's a gym record! Records pay a bonus!" },
	},
	-- At W Chews' counter (World/ChefIntro films it).
	Chef = {
		{ head = "MEET THE CHEF", says = "DR33", shot = "Both",
			text = "There you are! I want you to meet somebody! This is our chef, and nobody cooks a steak like this!" },
		-- (user 2026-12-28: "the word 'stronger' is too broad": every line names the stat, and where it comes from)
		{ head = "WHY MEET MEALS?", says = "DR47", shot = "Pans", picture = "Meals", fact = "EAT  >  COMPETE  >  YOUR STATS GO UP MORE",
			text = "Most of your stats come from meets, and a meet meal gives you even more! Your good lifts raise your Competition Number and your technique extra!" },
		-- (user 2026-12-28: "i dont think the gym owner explained what meet meals was and what the steaks do, like the difference")
		{ head = "AND STEAKS?", says = "DR48", shot = "Pans", picture = "Foods",
			text = "Steaks are for the racks! Eat one, go train, and your Competition Number and your technique both go up faster! Keep eating them, and you can keep up with the lifters at the meets!" },
		{ head = "HOW COOKING WORKS", says = "DR35", shot = "Chef", fact = "ORDER  >  WAIT  >  COLLECT  >  EAT",
			text = "Tell the chef how many you want and how long to cook them. They keep cooking even when you're gone!" },
		{ head = "ON THE HOUSE", says = "DR51", shot = "Owner", button = "THANKS!",
			text = "Twenty five meet meals and twenty five steaks, all on me! Eat a meet meal now, then go lift in your first meet! Save the steaks for when you train!" },
	},
	-- (that last page for somebody who has lifted in a meet already)
	ChefLater = {
		{ head = "ON THE HOUSE", says = "DR36", shot = "Owner", button = "THANKS!", fact = "25 MEET MEALS + 25 STEAKS",
			text = "These twenty five are on me! Eat up, then go train and watch your numbers fly!" },
	},
	Quest = {
		{ head = "HELPING OUT", says = "DR37", fact = "TALK  >  DO THE JOB  >  GO BACK  >  GET PAID",
			text = "One more thing! See the mark over somebody's head? They need a hand! Talk to them, do the job, and get paid!" },
	},
	Office = {
		{ head = "ANY QUESTIONS?", says = "DR40", fact = "MAIN HALL  >  LEFT SIDE  >  OFFICE", button = "GOT IT",
			text = "Still got questions? My office is in the main hall, on the left! Come see me, and I'll tell you about anything in this game!" },
	},
} :: { [string]: { Page } }

-- On the player's own screen only: they have seen the gold ??? card in a crate's reel (UI/CrateOpening).
TutorialConfig.SawMysteryAttribute = "SawMysteryCard"

-- His lines that are not recorded yet: only written, in his bubble (World/TutorialGuide.say). [Take a line out once it is in CoachVoiceConfig.]
TutorialConfig.Unrecorded = {
} :: { [string]: string }

-- Over the road to Nationals, once they are out of their first meet.
TutorialConfig.LastSays = "DR21"

-- WHERE THE PATH ON THE FLOOR ENDS (World/TutorialGuide), for the steps that send them somewhere.
-- On top of the steps at W Chews' door (its Enter button is in reach there), till they are in the hall; there, in front of the chef's counter
-- (from him, toward the door).
TutorialConfig.ChewsDoor = Vector3.new(-213.5, 4.5, -214.8)
TutorialConfig.ChefFront = Vector3.new(0, 0, -13)
-- In the Local room (from LocalRoomConfig.Origin): the front of the middle join zone, straight ahead of the doors.
TutorialConfig.ZoneSpot = Vector3.new(0, 1, 10)

export type DreamLook = { classKg: number, levels: Vector3, worn: { [string]: string } }
-- `celebration`: what they do after it (CelebrationConfig). `power`: before it they turn into the Golden King (PowerWorn).
export type DreamLift = { lift: string, shownKg: number, says: string, celebration: string, power: boolean? }
TutorialConfig.Dream = {
	-- The future self: the weight class and training of the body, and what they wear (WornGearConfig slot -> ShopConfig id).
	Look = {
		classKg = 105,
		levels = Vector3.new(1, 1, 1),
		worn = { Singlet = "singlet_gold", Belt = "belt_black", KneeSleeves = "sleeves_black", WristWraps = "wraps_classic" },
	} :: DreamLook,
	-- `shownKg`: the plates on the bar and the number on the screen. The minigame itself is their real first weight.
	Lifts = {
		{ lift = "Squat", shownKg = 400, says = "DR2", celebration = "CrouchRoarJump" },
		{ lift = "Bench", shownKg = 280, says = "DR3", celebration = "WingspanBiceps" },
		{ lift = "Deadlift", shownKg = 420, says = "DR4", celebration = "TheKingWakes", power = true },
	} :: { DreamLift },
	-- BUILD UP TO ONE (user 2026-12-26: squat and bench in normal gear with big celebrations, "then he transforms into Sun Wukong
	-- for the last deadlift"): the Golden King set over the same body, its song and its celebration, so a
	-- new player sees what there is to win.
	PowerWorn = { Singlet = "wukong_singlet", Belt = "wukong_belt", KneeSleeves = "wukong_sleeves", WristWraps = "wukong_wrist_wraps",
		Outfit = "wukong_form", Accessory = "wukong_circlet" } :: { [string]: string },
	PowerTheme = "Wukong", -- (SetThemeConfig.Themes)
	PowerTitle = { over = "THE GOLDEN KING SET", words = "YOU CAN WIN THIS" },
	-- (seconds from the first tremble to the white in which the clothes change, and the longest it waits for the player's screen)
	PowerHold = 5.1, -- (he stands there glowing till the Gym Owner's line, 4.9 s, is out)
	PowerCharge = 1.7,
	PowerSeconds = 20,
	Says = { Open = "DR1", Good = "DR5", TwoDown = "DR6", Won = "DR7", Miss = "DR8", Wake = "DR9", Gym = "DR10", Power = "DR17" },
	-- The minigame's weight: this share of the lift's Competition Number, never under the empty bar.
	LiftShare = 0.6,
	-- A lift is tried until it is good (user 2026-12-27: "make sure the user has to actually complete the lift before moving
	-- on"), each try easier: what is left of the difficulty, and technique lent on top (0-100). The last line for every try after.
	Help = {
		{ difficulty = 0.8, technique = 0 },
		{ difficulty = 0.4, technique = 25 },
		{ difficulty = 0, technique = 55 },
		{ difficulty = 0, technique = 90 },
	} :: { { difficulty: number, technique: number } },
	-- The server waits this long at most for the player's own screen (a phone that stopped answering).
	IntroSeconds = 75, -- (their loading screen may still be up for part of it)
	WakeSeconds = 30,
	SelfName = "DreamSelf", -- (in the player's own PlayerGui while they dream: who they really are, for the waking-up)
	WinSeconds = 5.6,
	-- Where they stand after waking up: in front of the gym's door, facing it.
	GymFront = Vector3.new(0, 6, -58),
	GymFrontLooks = Vector3.new(0, 6, -37),
	-- Where the Gym Owner stands then.
	OwnerFront = Vector3.new(4.5, 6, -45),
	-- ElevenLabs, 2026-12-26 (art/sounds/dream).
	Sounds = {
		Fire = { id = "rbxassetid://98259762065782", volume = 0.7 },
		Power = { id = "rbxassetid://97146442225709", volume = 1 },
		Flash = { id = "rbxassetid://129715585322295", volume = 0.9 },
		Alarm = { id = "rbxassetid://105704378296814", volume = 0.45 },
		Wake = { id = "rbxassetid://95989346744688", volume = 1 },
	},
	-- The music under the whole dream (MusicConfig.Songs), before, during and after every lift, till the Golden King's own; the
	-- crowd's chant under it (MeetSoundConfig.NationalsChant.Mixes, this share of it); his walk to the bar (EntranceConfig).
	Music = "MeetRock",
	MusicVolume = 0.42,
	Song = "ForTheWin",
	ChantShare = 0.6,
	Walk = "Swagger",
	-- The pictures in the bedroom: over the bed (the dream he fell asleep under) and on the wall.
	CeilingPicture = "rbxassetid://94366991356446",
	WallPicture = "rbxassetid://118097363731948",
	-- The bedroom, far from everything, on their screen only.
	-- (over the bar they dreamed at: far from where the player stands, the game draws nothing at all)
	BedroomOver = Vector3.new(0, 220, 0),
}
-- What the dream tells the client (RemoteEvent TutorialDream): { phase = one of these, ... }.
TutorialConfig.DreamRemoteName = "TutorialDream"

-- Player attributes the server sets: the step's id (nil = no tutorial), and where the free rack stands (its CFrame).
-- DreamAttribute: "Coming" from the moment a new player's save is read, "Ready" once the hall and the body stand (the
-- loading screen waits for it, first/LoadingScreen), nil once they are awake.
TutorialConfig.StepAttribute = "TutorialStep"
-- THE BUTTONS ONE BY ONE (client UI/FirstDayButtons): the step each button of the screen comes with; one not named here comes
-- when the first day is over. OFF until the user says yes (play test 2026-12-29).
TutorialConfig.ButtonsOneByOne = false
TutorialConfig.ButtonsFrom = {
	Admin = "Dream", Meets = "Meet",
} :: { [string]: string }
TutorialConfig.RackAttribute = "TutorialRack"
TutorialConfig.DreamAttribute = "TutorialDream"
-- REPLAY TUTORIAL (the settings page, user 2026-12-30: "Players can replay the tutorial if they didnt finish it But dont let them
-- get rewards over and over again"): on the Player while they play it again, how far they had got before. Each gift is paid once
-- ever (the save's `tutorial.best`), so a replay pays only what they never reached; a step that is only about a gift they have had
-- (the free crate, the free meal) is passed over.
TutorialConfig.AgainAttribute = "TutorialAgain"
-- The tips, on the Player: the one he brings up now, the one they said SHOW ME to, those still to come, and those whose gift they have
-- had (the last two as "Chef,Crate,...").
TutorialConfig.OfferAttribute, TutorialConfig.TipAttribute = "TutorialOffer", "TutorialTip"
TutorialConfig.MissedAttribute = "TutorialMissed" -- (they have missed a lift in a meet)
TutorialConfig.TipsAttribute, TutorialConfig.PaidAttribute = "TutorialTips", "TutorialPaid"
TutorialConfig.JobAttribute = "TutorialJob" -- (the job step: the place to go now)

-- What a client may tell the server (one RemoteEvent). Stats and Chef (their lesson read to its end) are known on the client
-- only; the server still takes them in order, once each, and checks the chef's distance itself.
TutorialConfig.RemoteName = "TutorialRequest"
-- (which crate the free one is: GearStatsConfig.Crates)
TutorialConfig.CrateId = "Belt"
TutorialConfig.Requests = { Skip = "Skip", OpenedStats = "OpenedStats", MetChef = "MetChef", AskedOwner = "AskedOwner", DreamNext = "DreamNext", DreamSkip = "DreamSkip", Replay = "Replay",
	ShowMe = "ShowMe", Later = "Later", ReadWeight = "ReadWeight" }

-- The hall's middle door: they are sent to the free rack nearest to it.
TutorialConfig.Door = Vector3.new(0, 0, -4.4)

-- Beside the rack, from its middle: where the player's coach stands (the Gym Owner, on that player's screen only), and the
-- spot he looks at.
TutorialConfig.CoachSpot = Vector3.new(6.6, 0, -7)
TutorialConfig.CoachLooksAt = Vector3.new(0, 0, -5)
-- Where the lifter stands at the rack: the path ends here.
TutorialConfig.LiftSpot = Vector3.new(0, 0, -6.2)
-- How near the chef counts as meeting him (from the front of his counter), and how much farther the server still takes it.
TutorialConfig.ChefStuds = 24 -- (the floor arrows end about 20 from him)
TutorialConfig.ChefSpareStuds = 12
-- How near the Gym Owner in his office they must be for the server to take that they asked him.
TutorialConfig.OwnerStuds = 24
-- In the lobby, in front of Riley at the front desk: the job step (Riley has a job for everybody).
TutorialConfig.FrontDeskAt = Vector3.new(40.7, 2, -30)
-- In front of the Gym Owner's office door: the last step, until they are by it.
TutorialConfig.OfficeDoorAt = Vector3.new(91.5, 2, 10.6)
-- Then in front of his desk (from him).
TutorialConfig.OwnerFront = Vector3.new(0, 0, -7.5)

-- (art/scripts/make_tutorial_pictures.py; the hand and the tick are the UI kit's)
TutorialConfig.Images = {
	Arrow = "rbxassetid://134669310934004",
	Chevron = "rbxassetid://127353497521333",
	Hand = "rbxassetid://90044047091720",
	Check = "rbxassetid://88041685690048",
}

-- Words. Eight or fewer in an instruction.
TutorialConfig.Words = {
	StepUp = "STEP UP TO THE RACK",
	HoldKey = "HOLD E AT THE RACK",
	HoldTouch = "HOLD THE BUTTON AT THE RACK",
	Start = "PRESS START TRAINING",
	-- (still at the rack when the next thing is somewhere else; the second: with the rack's panel closed)
	StopFirst = "FIRST, PRESS STOP TRAINING",
	StopKey = "HOLD E, THEN PRESS STOP TRAINING",
	StopTouch = "HOLD THE BUTTON, THEN PRESS STOP TRAINING",
	TalkKey = "PRESS E TO TALK TO HIM",
	TalkTouch = "TAP THE BUTTON TO TALK TO HIM",
	LeaveHall = "PRESS EXIT TO LEAVE THE HALL",
	LeaveHallWalk = "FOLLOW THE ARROWS TO THE EXIT SIGN",
	Training = "STAY HERE. YOUR STATS ARE GOING UP!",
	Zone = "WALK ONTO A MEET'S FLOOR",
	ZoneStart = "PRESS START TO LIFT",
	MeetAgain = "FINISH ONE WHOLE MEET",
	-- (their first meet is done, and they may as well lift again)
	BackTouch = "TAP NEXT MEET TO LIFT AGAIN, OR WALK OUT",
	BackKey = "PRESS NEXT MEET TO LIFT AGAIN, OR EXIT",
	ShowMe = "SHOW ME",
	JobReady = "JOB DONE! GO BACK FOR YOUR PAY",
	Again_ = "AGAIN?",
	Next = "NEXT",
	CelebrationHead = "CELEBRATIONS: WIN MORE FROM RUSS SWOLE",
	GiftHead = "FROM THE GYM OWNER",
	Skip = "SKIP",
}

-- SKIP asks first, with a warning sound and everything the player would miss (user 2026-12-27: "whenever a player clicks the
-- skip button, add a warning ... tell them how much they are missing out on like how much rewards"). Client UI/SkipWarning.
-- `Day`: the first day's card; what is left of its gifts is gone for good. `Dream`: the dream, which costs no gift: they wait
-- after it, and it says so.
TutorialConfig.SkipWarning = {
	-- (over every one of these, user 2027-01-01)
	Advice = "TUTORIAL IS RECOMMENDED AND BENEFICIAL",
	Day = { head = "SKIP YOUR FIRST MEET?", text = "He explains everything in this one, and nobody rushes you. You get this for finishing it! (REPLAY TUTORIAL is in the SETTINGS.)",
		stay = "KEEP GOING", skip = "SKIP ANYWAY" },
	Dream = { head = "SKIP THE DREAM?", text = "This is where you learn all three lifts! Your free rewards are still waiting after it:",
		stay = "KEEP LIFTING", skip = "SKIP DREAM" },
	-- (a replay, with every gift had already)
	Again = { head = "STOP THE TUTORIAL?", text = "You can play it again any time from the SETTINGS.", stay = "KEEP GOING", skip = "STOP" },
	AgainDream = { head = "SKIP THE DREAM?", text = "The rest of the tutorial starts right after it.", stay = "KEEP LIFTING", skip = "SKIP DREAM" },
	-- What each reward is for, under its number.
	Coins = "FOR CRATES, FOOD AND NEW LOOKS",
	Crate = "A BETTER BELT MAKES LIFTS EASIER",
	Food = "MORE STATS FROM MEETS AND RACKS",
	Spins = "BETTER ODDS ON CRATES AND SPINS",
	-- (the kitchen machine's buzzer, KitchenConfig.Sounds.Buzzer, high and then low: "uh-oh")
	Notes = { { at = 0, speed = 1.3 }, { at = 0.34, speed = 0.9 } },
	Volume = 0.45,
}

-- How each lift's game is played: its picture (UI/TutorialDemo) and one line, for a mouse, for a finger and for a controller
-- ({A} is said as that controller's own button, UI/Gamepad).
TutorialConfig.How = {
	Squat = { key = "Click to lift the white bar. Keep the marker inside it.",
		touch = "Tap to lift the white bar. Keep the marker inside it.",
		pad = "Press {A} to lift the white bar. Keep the marker inside it." },
	Bench = { key = "Click as fast as you can. Hold when it says HOLD.",
		touch = "Tap as fast as you can. Hold when it says HOLD.",
		pad = "Press {A} as fast as you can. Hold when it says HOLD." },
	Deadlift = { key = "Type the words. Don't stop.", touch = "Press the letter that lights up. Don't stop.",
		pad = "Press the buttons as they light up. Don't stop." },
}
-- In the dream after a miss, instead of the above: what to do about the part that was missed (1 the game, 2 the press at the end).
TutorialConfig.MissTips = {
	Squat = { { key = "Short, quick clicks! Follow the yellow marker with the white bar.", touch = "Short, quick taps! Follow the yellow marker with the white bar.",
		pad = "Short, quick presses of {A}! Follow the yellow marker with the white bar." } },
	Bench = { { key = "Click faster! When it says HOLD, press and keep holding.", touch = "Tap faster! When it says HOLD, press and keep holding.",
		pad = "Press {A} faster! When it says HOLD, press and keep holding." } },
	Deadlift = { { key = "One letter at a time! Press the big yellow one.", touch = "Watch all four letters! Press the one that lights up.",
		pad = "One at a time! Press the big one that lights up." } },
	End = { key = "Click when the ring closes into the thick white band.", touch = "Tap when the ring closes into the thick white band.",
		pad = "Press {A} when the ring closes into the thick white band." },
} :: { [string]: any }
TutorialConfig.Words.Again = { over = "NO LIFT", words = "TRY AGAIN!", button = "TRY AGAIN!", easier = "It's easier now." }
TutorialConfig.HowEnds = { key = "Then click once at NOW!", touch = "Then tap once at NOW!", pad = "Then press {A} once at NOW!" }

function TutorialConfig.indexOf(id: string?): number?
	for index, step in ipairs(TutorialConfig.Steps) do
		if step.id == id then
			return index
		end
	end
	return nil
end

-- Whether the gift of step `index` is theirs already, for somebody who had got as far as step `best` (nil: their first time).
function TutorialConfig.isPaid(index: number, best: number?): boolean
	local step = TutorialConfig.Steps[index]
	if best == nil or step == nil then
		return false
	end
	return index < best
end

-- Whether tip `id` is in `list` (TipsAttribute, PaidAttribute).
function TutorialConfig.lists(list: unknown, id: string): boolean
	return typeof(list) == "string" and string.find("," .. list .. ",", "," .. id .. ",", 1, true) ~= nil
end

-- A step or a tip by its id.
function TutorialConfig.find(id: string?): Tip?
	for _, list in ipairs({ TutorialConfig.Steps :: { any }, TutorialConfig.Tips :: { any } }) do
		for _, step in ipairs(list) do
			if step.id == id then
				return step
			end
		end
	end
	return nil
end

-- Everything the Gym Owner still gives from step `id` on, added up; in the dream that is all of it, the tips' gifts too (`paid` =
-- PaidAttribute).
function TutorialConfig.giftsLeft(id: string?, best: number?, paid: unknown): Gift
	local total = { coins = 0, spins = 0, steak = 0, meal = 0, crate = false }
	local function add(gift: Gift?)
		if gift then
			total.coins += gift.coins or 0
			total.spins += gift.spins or 0
			total.steak += gift.steak or 0
			total.meal += gift.meal or 0
			total.crate = total.crate or gift.crate == true
		end
	end
	for index = TutorialConfig.indexOf(id) or math.huge, #TutorialConfig.Steps do
		if not TutorialConfig.isPaid(index, best) then
			add(TutorialConfig.Steps[index].gift)
		end
	end
	if id == "Dream" then
		for _, tip in ipairs(TutorialConfig.Tips) do
			if not TutorialConfig.lists(paid, tip.id) then
				add(tip.gift)
			end
		end
	end
	return total
end

return TutorialConfig
