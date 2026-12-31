--!strict
--[[
	GymQuestConfig
	Shared / Config

	THE GYM PEOPLE'S JOBS (user 2026-12-23: "If your going to add random npcs in random places give them random quest for
	the lifter that improves their gains or gives them coins, or gives them stuff like a cooking cooldown skip"). Every
	person in the gym who talks (GymPeopleConfig) has a few jobs of their own; each UTC day every player gets one of them
	from each person, picked at random (offer). Do it, go back, get paid.

	What a job can be (`kind`), all of it counted by the server (GymQuestService):
		Train      `need` seconds training at a station (`lift`: only that lift)
		Cardio     `need` seconds on a cardio machine (`machine`: only that one)
		Room       `need` seconds spent in `room`
		Deliver    take something to the person `to`, who pays (`received` is what they say)
		GoodLifts  `need` good lifts in finished meets
		Cook       start a cook with the chef at W Chews
		Carry      `need` deliveries made for anybody (set quests only)
		WinMeet    win `need` meets at Regional level or better (set quests only)
		CleanLift  `need` meets finished with every attempt of `lift` good, 3 of 3 (set quests only)
		PerfectMeet `need` meets finished with every attempt good, 9 of 9 (set quests only)
		MeetLevel  `need` meets of `level` ("State", "Nationals") finished with a total, in any place (set quests only)
		(a meet counts once it is over and has a total: a bomb-out saves nothing, a Mock Meet doesn't count; and only with
		real weights: CleanShares)

	SET QUESTS (Lines, 2026-12-24; GAME_DESIGN §40.3): a person who gives a whole gear set has a line of steps instead of
	daily jobs. Each step is taken from them, done and paid like a job, but it is kept for good, waits for no day, comes
	after the one before it and does not count against the daily limits. It pays gear and accessories (`pieces`), each once.
	THE CHARACTER'S MOVES COME FIRST (user 2026-12-24: "everything should be rollable like the walk out entrance all of
	that, once a player unlocks everything then he gets the quest line to unlock stuff like knee sleeves belt wrist wraps
	singlet"): their walk-out, celebration and fail (`rolls`) are won at Hype Man's spin (LoadoutConfig.spinPool), and the
	line only opens to a player who owns all of them. A step already taken before this rule stays taken.

	A DAILY JOB PAYS STATS ONLY (user 2026-12-30: "alot of these quest are just coins. make them just give stats, split them
	between competition number and technique stats"): one lift's Competition Number, or one technique stat (server JobPay). No
	coins, spins, flasks or boosts, and NEVER a cook skip (user 2026-12-28). A set quest pays its gear.

	[PROVISIONAL] sizes. The jobs are capped: MaxActive at once, MaxPaidPerDay.
]]

local CoinConfig = require(script.Parent:WaitForChild("CoinConfig"))
local MeetLevelConfig = require(script.Parent:WaitForChild("MeetLevelConfig"))
local TrainingStationConfig = require(script.Parent:WaitForChild("TrainingStationConfig"))

export type Grant = { kind: string, amount: number?, count: number?, size: string?, minutes: number?, factor: number?, meets: number?,
	lift: string?, days: number?, stat: string?, raw: number? }
-- What a daily job adds to THIS lifter now, worked out by the server (JobPay). `kind`: "Number" or "Technique"; `amount` in kg,
-- or in the number the STATS screen shows.
export type Gain = { kind: string, lift: string, stat: string, amount: number }
export type Piece = { slot: string, rarity: string, look: string, name: string }
export type Move = { kind: string, id: string, name: string }
export type Job = {
	kind: string,
	need: number,
	task: string, -- on the quest list: short
	ask: string, -- what they say when you ask for work
	done: string, -- what they say when they pay
	lift: string?,
	level: string?, -- MeetLevel: "State" or "Nationals"
	machine: string?,
	room: string?,
	to: string?,
	received: string?,
	pays: { Grant },
	pieces: { Piece }?, -- set quests only
	-- Set quests only, the mystery (user 2026-12-24: "make the anime gear set stuff more mysterious ... makes players curious on
	-- what this quest is going to give, let them know its worth it"): the quest's own name, a clue on the board, and what they
	-- answer to "What will I get?". None of them says what it is: that is told when it is earned.
	title: string?,
	clue: string?,
	tease: string?,
	gives: string?, -- what it pays, in short words for the talk (else payOf)
}
-- `rolls`: the character's own moves, won at Hype Man; the line opens to a player who owns every one of them. `locked`:
-- what the person says until then.
-- `rule`: a line on the quest board about what counts. `promise`: why it is worth it, without saying what it is.
export type Line = { set: string, rolls: { Move }, locked: string, steps: { Job }, after: string, rule: string?, promise: string,
	yes: string, no: string } -- what they say when a quest is taken, or not now

local GymQuestConfig = {}

-- CleanLift and PerfectMeet: the least an attempt may weigh to count, as a share of the Competition Number the lifter came
-- in with (user 2026-12-28: "2nd attempt has to be atleast 105%"; the third too. It was 100% and 105%). The first may be anything.
GymQuestConfig.CleanShares = { [2] = 1.05, [3] = 1.05 } :: { [number]: number }

GymQuestConfig.MaxActive = 2
GymQuestConfig.MaxPaidPerDay = 4
-- How close to a person the server wants a player who takes a job or is paid (their prompt reaches less).
GymQuestConfig.TalkStuds = 22

-- (what the last steps of a set quest pay beside their gear)
local function coins(amount: number): Grant
	return { kind = "Coins", amount = amount }
end
local function spins(count: number): Grant
	return { kind = "Spins", count = count }
end
local BOOSTER: Grant = { kind = "Booster", size = "Small", minutes = 120 } -- (10 minutes until 2026-12-28: shorter than one meet)

-- What each daily job pays (user 2026-12-30: "make them just give stats, split them between competition number and technique
-- stats"): one stat, half of the jobs a lift's Competition Number and half a technique stat, bigger for the harder jobs.
-- [PROVISIONAL] In days of that lift's training: a coach's quest is 1. Four middle jobs a day are about 7% more than a whole
-- day of racks, meets and coaches gives. RawPerDay: technique points for one such day (a good meet lift gives 4).
GymQuestConfig.RawPerDay = 24
local SMALL, MIDDLE, BIG = 0.35, 0.5, 0.75
local LIFT_OF = { SquatControl = "Squat", DepthAwareness = "Squat", StartControl = "Bench", PressPower = "Bench", Lockout = "Deadlift" }
local function number(lift: string, days: number): Grant
	return { kind = "Number", lift = lift, days = days }
end
local function technique(stat: string, days: number): Grant
	return { kind = "Technique", lift = (LIFT_OF :: any)[stat], stat = stat, raw = days * GymQuestConfig.RawPerDay }
end

GymQuestConfig.Jobs = {
	FrontDesk = {
		{ kind = "Deliver", need = 1, to = "SpaDesk", task = "Take Riley's key cards to Wren at the spa",
			ask = "These key cards belong to Wren at the spa desk. Could you run them over?", done = "",
			received = "My key cards! I've been locked out of my own towel room.", pays = { number("Squat", SMALL) } },
		{ kind = "Train", need = 180, task = "Train anything for 3 minutes",
			ask = "Visitors are coming and nobody is lifting. Can you train for 3 minutes so this looks like a gym?",
			done = "They signed up! All of them! That was you.", pays = { technique("PressPower", MIDDLE) } },
		{ kind = "GoodLifts", need = 3, task = "Make 3 good lifts in a meet",
			ask = "I need a photo of someone from here doing well. Get me 3 good lifts in a meet?",
			done = "That one's going on the front desk. Look at you!", pays = { number("Deadlift", BIG) } },
	},
	Barista = {
		{ kind = "Deliver", need = 1, to = "FrontDesk", task = "Take Marlo's coffee to Riley at the front desk",
			ask = "Riley ordered this ten minutes ago and I can't leave the counter. Take it over before it's cold?", done = "",
			received = "Is that my coffee? You just saved my whole morning.", pays = { technique("StartControl", SMALL) } },
		{ kind = "Cook", need = 1, task = "Start a cook with the chef at W Chews",
			ask = "The chef at W Chews says nobody cooks before training. Go put something on the pan and prove him wrong?",
			done = "Ha! He took it well. A lifter who eats first benches better, you know.",
			pays = { number("Bench", MIDDLE) } },
		{ kind = "Train", need = 240, task = "Train anything for 4 minutes",
			ask = "I'm testing a new roast. Drink this, train for 4 minutes, and tell me how it was.",
			done = "No shaking hands? Perfect. That one goes on the menu. And your squats looked good on it.",
			pays = { technique("SquatControl", MIDDLE) } },
	},
	CafeGuest = {
		{ kind = "Deliver", need = 1, to = "Curler", task = "Take Dez's old lifting straps to Big Otis",
			ask = "I borrowed Big Otis's straps. In March. Bring them back for me? I'm resting.", done = "",
			received = "My straps! I've been blaming Marlo for months.", pays = { number("Deadlift", SMALL) } },
		{ kind = "Train", need = 180, lift = "Squat", task = "Train squat for 3 minutes",
			ask = "Do my squats for me. Three minutes. I'll feel it from here, I promise.",
			done = "I think my legs got bigger. Thanks, we did great.", pays = { number("Squat", MIDDLE) } },
		{ kind = "Room", need = 45, room = "Cafe", task = "Relax in the cafe for 45 seconds",
			ask = "Nobody here knows how to rest. Stay in the cafe for 45 seconds. No lifting. Can you do that?",
			done = "See? That's recovery. You're a natural.", pays = { technique("DepthAwareness", SMALL) } },
	},
	SupplementBar = {
		{ kind = "Deliver", need = 1, to = "BikeRider", task = "Take Koa's shake to Pim on the bike",
			ask = "This one's for Pim, on the bikes. If they stop pedalling they'll fall off, so take it over?", done = "",
			received = "Put it... in the... holder... thank you...", pays = { technique("Lockout", SMALL) } },
		{ kind = "Train", need = 180, lift = "Bench", task = "Train bench for 3 minutes",
			ask = "New mix. I need someone to bench on it for 3 minutes and not fall asleep.",
			done = "You're still standing. It works! And your bench moved up.", pays = { number("Bench", MIDDLE) } },
		{ kind = "Cardio", need = 90, task = "Spend 90 seconds on any cardio machine",
			ask = "This one's meant for cardio. Ninety seconds on any machine and tell me if it stays down.",
			done = "It stayed down! Best review I've had all week.", pays = { technique("SquatControl", SMALL) } },
	},
	ShopKeeper = {
		{ kind = "Deliver", need = 1, to = "SaunaGuest", task = "Take a towel to Bruno in the sauna",
			ask = "Bruno left without the towel he paid for. He's in the sauna. He's always in the sauna.", done = "",
			received = "My towel! I've been sitting on the bench like an animal.", pays = { number("Bench", SMALL) } },
		{ kind = "GoodLifts", need = 2, task = "Make 2 good lifts in a meet",
			ask = "Nothing sells gear like a white-light day. Get me 2 good lifts in a meet?",
			done = "Someone just asked what you were wearing. And your bench starts looked sharp.", pays = { technique("StartControl", BIG) } },
		{ kind = "Train", need = 180, lift = "Deadlift", task = "Train deadlift for 3 minutes",
			ask = "I want to know how our gear holds up. Deadlift for 3 minutes and don't be gentle.",
			done = "Not one loose stitch. I'm putting that on the sign.", pays = { number("Deadlift", MIDDLE) } },
	},
	BikeRider = {
		{ kind = "Cardio", need = 60, machine = "ExerciseBike", task = "Ride a bike for 60 seconds",
			ask = "Race me... sixty seconds... any bike...", done = "You... won... don't tell... anyone...",
			pays = { technique("DepthAwareness", SMALL) } },
		{ kind = "Cardio", need = 90, machine = "Treadmill", task = "Run on a treadmill for 90 seconds",
			ask = "Show me... how the treadmill... is done... ninety seconds...", done = "Okay... that was... fast. Your legs... are getting strong.",
			pays = { number("Squat", SMALL) } },
		{ kind = "Deliver", need = 1, to = "ColdPlunger", task = "Ask Sunny to save Pim a place in the cold plunge",
			ask = "Tell Sunny... in the cold plunge... I'm next... I'm so hot...", done = "",
			received = "P-P-Pim wants in? Tell them it's n-n-nice and warm. Hee hee.", pays = { technique("PressPower", SMALL) } },
	},
	Curler = {
		{ kind = "Train", need = 240, task = "Train anything for 4 minutes",
			ask = "I don't do small talk with people who don't lift. Four minutes at a rack, then we talk.",
			done = "Now we're talking. That goes straight into your bench.", pays = { number("Bench", MIDDLE) } },
		{ kind = "Deliver", need = 1, to = "Barista", task = "Tell Marlo that Big Otis needs six eggs",
			ask = "Tell Marlo I need six eggs. No. Eight. I can't stop, I'm on fourteen.", done = "",
			received = "Eight eggs?! He had eight an hour ago. Fine. All that carrying, your lockout must be getting good.", pays = { technique("Lockout", SMALL) } },
		{ kind = "GoodLifts", need = 4, task = "Make 4 good lifts in meets",
			ask = "Anybody can train. Go get 4 good lifts at a meet and come back with your head up.",
			done = "That's a lifter. Respect.", pays = { number("Squat", BIG) } },
	},
	SaunaGuest = {
		{ kind = "Room", need = 60, room = "Sauna", task = "Sit in the sauna for 60 seconds",
			ask = "Everyone leaves after ten seconds. Stay in here for a full minute. I dare you.",
			done = "Look at you, red as a plate. That's how it's done.", pays = { technique("PressPower", SMALL) } },
		{ kind = "Deliver", need = 1, to = "Physio", task = "Book Bruno a massage with Noor",
			ask = "Go ask Noor if there's a free massage. If I stand up I'll faint.", done = "",
			received = "Bruno again? Tell him tomorrow. And tell him to drink some water!", pays = { number("Deadlift", SMALL) } },
		{ kind = "Room", need = 45, room = "Recovery", task = "Stay by the cold plunge for 45 seconds",
			ask = "Go stand by the cold plunge for 45 seconds and tell me if Sunny is still alive in there.",
			done = "Still alive? Tough one. I'd have been out in two seconds.", pays = { technique("SquatControl", SMALL) } },
	},
	ColdPlunger = {
		{ kind = "Room", need = 60, room = "Recovery", task = "Stay in the recovery room for 60 seconds",
			ask = "K-k-keep me company? One m-m-minute. Then I'm allowed out.",
			done = "W-w-we did it! You're a real friend.", pays = { number("Bench", SMALL) } },
		{ kind = "Deliver", need = 1, to = "SupplementBar", task = "Ask Koa for something hot for Sunny",
			ask = "Ask K-K-Koa for something hot. Anything. P-p-please.", done = "",
			received = "Hot? I only do cold shakes. I'll put this one in the microwave. Don't tell anyone.", pays = { technique("DepthAwareness", SMALL) } },
		{ kind = "Train", need = 180, task = "Train anything for 3 minutes",
			ask = "Go get w-w-warm for me. Three minutes of training. I'll imagine it.",
			done = "I felt that! I think. I can't feel m-m-much.", pays = { number("Deadlift", MIDDLE) } },
	},
	Physio = {
		{ kind = "Room", need = 60, room = "Massage", task = "Rest in the massage room for 60 seconds",
			ask = "You're all shoulders and stress. Stay in here for a minute and just breathe.",
			done = "Better. Your back is loose again, so you'll finish your deadlifts.", pays = { technique("Lockout", SMALL) } },
		{ kind = "Deliver", need = 1, to = "Curler", task = "Take Noor's elbow cream to Big Otis",
			ask = "Big Otis won't come see me about his elbows. Would you take him this cream?", done = "",
			received = "Cream? My elbows are fine. ...Leave it there. Don't tell Dez.", pays = { number("Squat", SMALL) } },
		{ kind = "Cardio", need = 60, task = "Warm up on cardio for 60 seconds",
			ask = "Half my work is people who never warm up. Do a minute of cardio for me, please.",
			done = "Thank you. That's one body I won't have to fix.", pays = { technique("StartControl", SMALL) } },
	},
	SpaDesk = {
		{ kind = "Deliver", need = 1, to = "ShopKeeper", task = "Ask Jules for more towels for Wren",
			ask = "We're nearly out of towels. Could you ask Jules in the shop to send some up?", done = "",
			received = "More towels? I swear Bruno eats them. They're on the way.", pays = { number("Bench", SMALL) } },
		{ kind = "Room", need = 60, room = "Sauna", task = "Enjoy the sauna for 60 seconds",
			ask = "You look like you've had a day. A minute in the sauna, on the house. Go on.",
			done = "There's the glow. Come back any time.", pays = { technique("PressPower", SMALL) } },
		{ kind = "GoodLifts", need = 3, task = "Make 3 good lifts in a meet",
			ask = "I tell people the spa makes them stronger. Get 3 good lifts in a meet so it's true?",
			done = "I knew it. It's the towels. You finish every deadlift now.", pays = { technique("Lockout", BIG) } },
	},
} :: { [string]: { Job } }

local function legendary(slot: string, look: string, name: string): Piece
	return { slot = slot, rarity = "Legendary", look = look, name = name }
end

-- Set quests by person. `after`: what they say when it is all done.
-- A character's line, in order (user 2026-12-28: "once a player starts a anime character quest, all they have to do is do the 3
-- state champion ships 1 national championship, then they gotta go 3/3 on squat to get the sleeves, 3/3 on deadlift to get belt
-- etc etc. and make up something for the accessories"; "9/9 for 3 meets"): State, Nationals, then the gear one lift at a time,
-- the singlet for perfect meets, the accessories for something of the character's own. THE WORDS BELOW SAY THE NUMBERS TOO.
-- The save counts steps by their place in the list: a step put in between needs a migration (PlayerProfileSchema 49 -> 50).
GymQuestConfig.StateMeets = 3
GymQuestConfig.NationalsMeets = 1
GymQuestConfig.CleanMeets = 1
GymQuestConfig.PerfectMeets = 3
-- What the two championships pay, as they give no gear [PROVISIONAL].
local STATE_PAYS: { Grant } = { coins(10000), BOOSTER }
local STATE_GIVES = "10,000 coins and +15% stats for 2 hours"
local NATIONALS_PAYS: { Grant } = { coins(25000), BOOSTER, spins(3) }
local NATIONALS_GIVES = "25,000 coins, 3 luck spins and +15% stats for 2 hours"
-- No riddle for these two: how to get into them.
local STATE_HOW = string.format("%d ladder points from Local meets get you in. Any place counts, but a bomb-out does not.", MeetLevelConfig.Ladder.FirstStateTarget)
local NATIONALS_HOW = string.format("%d top-3 places at State in one weight class get you in. Any place at Nationals counts.", MeetLevelConfig.Nationals.PlacingsTarget)

GymQuestConfig.Lines = {
	-- The Golden King set (References/Sun Wukong Study.md): the same line as Ryo's, his own words.
	Wukong = {
		set = "Wukong",
		rolls = {
			{ kind = "Entrance", id = "OneLeap", name = "ONE LEAP" },
			{ kind = "Celebration", id = "TheKingWakes", name = "THE KING WAKES" },
			{ kind = "Fail", id = "UnderTheMountain", name = "UNDER THE MOUNTAIN" },
		},
		locked = "Ha! You want MY things and you can't even do my moves? Walk-out, celebration, fail! Hype Man has them. I'll be here. Eating!",
		after = "Now THERE'S somebody worth getting up for! Come on, one more lift! Just one! ...Okay, ten!",
		yes = "HAHA! Yes! Finally! I was getting so bored!", no = "No? Fine! More food for me!",
		promise = "He pats his cloud and says nothing. That never happens. No crate has what's in it.",
		rule = "It counts when your 2nd and 3rd attempts are both 105% of your max or more.",
		steps = {
			{ kind = "MeetLevel", level = "State", need = GymQuestConfig.StateMeets, task = "Wukong: finish 3 State Championships",
				title = "THE LITTLE HEAVEN", clue = STATE_HOW,
				ask = "Heaven gave me a job once! I looked after the horses! ...I didn't stay long. You start small too: finish three State Championships!",
				done = "Three! And you didn't even steal anything! I'm a little disappointed! Take this, buy peaches!", pays = STATE_PAYS, gives = STATE_GIVES },
			{ kind = "MeetLevel", level = "Nationals", need = GymQuestConfig.NationalsMeets, task = "Wukong: finish Nationals once",
				title = "THE BIG HEAVEN", clue = NATIONALS_HOW,
				ask = "Now the BIG one! Nationals! Every god was watching when I walked in there. Finish one! Then my things will even look at you!",
				done = "You lifted in front of EVERYBODY! Was it loud? I bet it was loud! Okay! NOW we talk about the good stuff!", pays = NATIONALS_PAYS, gives = NATIONALS_GIVES },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Squat", task = "Wukong: go 3 for 3 on squat in a meet",
				title = "WHAT THE GUARDS HEARD", clue = "Two of something. They rang when he knelt, so he never knelt.",
				tease = "I borrowed them! From a palace! They were just hanging there! I'll give them back someday. Probably!",
				ask = "Everybody up there told me to kneel. So I squatted instead, haha! One meet, three squats, three good! And your second and third at 105%!",
				done = "You went down and you came UP! That's the part they never understood. Here! Your knees outrank everybody now!", pays = {},
				pieces = { legendary("KneeSleeves", "wukong_sleeves", "the Golden King knee sleeves") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Bench", task = "Wukong: go 3 for 3 on bench in a meet",
				title = "THE SMALLEST ONE", clue = "It fits behind an ear. It weighs more than this gym.",
				tease = "You know how I carry my staff? It shrinks. So does this. Hold out your arms. No, not yet! You'd drop it!",
				ask = "They put a mountain on my chest once. A whole one! So don't cry to me about bench! Three for three, same weights!",
				done = "No shaking! Look at that! Now hold still while they grow. ...Heavy? Good. Heavy means they like you!", pays = {},
				pieces = { legendary("WristWraps", "wukong_wrist_wraps", "the Golden King wrist wraps") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Deadlift", task = "Wukong: go 3 for 3 on deadlift in a meet",
				title = "WHAT NOBODY COULD MOVE", clue = "A thousand of them pulled. It waited for one.",
				tease = "It sat at the bottom of the sea holding everything still. Kings came. Dragons came. Then I came, and it went: oh, it's you!",
				ask = "Pick a thing up. That's all it is! Everybody says it's too heavy, and nobody asks IT! Three for three, same weights!",
				done = "HAHA! It listened to you! Put this on, right there in the middle. That's where a king keeps everything!", pays = {},
				pieces = { legendary("Belt", "wukong_belt", "the Golden King belt") } },
			{ kind = "PerfectMeet", need = GymQuestConfig.PerfectMeets, task = "Wukong: go 9 for 9 in 3 meets",
				title = "THE DAY HE SAT ON THE THRONE", clue = "It was made for somebody who never came. He put it on for a joke.",
				tease = "I only tried it on to be funny. Then the whole sky got quiet. I'm not showing you! ...It's really shiny, though!",
				ask = "Nine lifts, nine good, nothing light, three times! That's what it wants. I tried to bribe it with peaches. No good!",
				done = "Put it on. Go on! ...Oh. OH! It fits you better than me! Don't tell anybody I said that!", pays = {},
				pieces = { legendary("Singlet", "wukong_singlet", "the Golden King Armour") } },
			{ kind = "Cook", need = 5, task = "Wukong: start 5 cooks with the chef at W Chews",
				title = "FIVE HUNDRED YEARS", clue = "One thing they put on him to hold him down. One thing they couldn't.",
				tease = "The first one's gold and it used to hurt. The other one only shows up when I'm really, REALLY happy. You've seen my tail move? Like that, but everywhere!",
				ask = "I sat under a rock for five hundred years! You know what I missed? FOOD! Go to the chef and get him cooking! Five times!",
				done = "Smell that? That's a feast! ...Wait, your hair's going up! HAHA! That's you! That was always you! And take this. It only hurts if you quit!", pays = {},
				pieces = { legendary("Outfit", "wukong_form", "the White Mane"), legendary("Accessory", "wukong_circlet", "the Cloud King's Circlet") } },
		},
	},
	-- The Warrior Queen set (References/Brunhild Study.md): the same line as Ryo's. In the old poem nobody wins her who has not beaten her
	-- in three contests; here they are the three lifts.
	Brunhild = {
		set = "Brunhild",
		rolls = {
			{ kind = "Entrance", id = "ThroughTheFire", name = "THROUGH THE FIRE" },
			{ kind = "Celebration", id = "TheQueensStone", name = "THE QUEEN'S STONE" },
			{ kind = "Fail", id = "TheFireGoesOut", name = "THE FIRE GOES OUT" },
		},
		locked = "You want to challenge a queen? Then arrive like somebody. My walk-out, my celebration, my fail. Hype Man has them. Go.",
		after = "You beat me three times and then you beat me again. Do you know how long I have waited to lose?",
		yes = "Good. Do not hold back. I never do.", no = "Wise. Most men found that out later than you did.",
		promise = "She looks at the locked chest, then at you, for a long time. No crate has what's in it.",
		rule = "It counts when your 2nd and 3rd attempts are both 105% of your max or more.",
		steps = {
			{ kind = "MeetLevel", level = "State", need = GymQuestConfig.StateMeets, task = "Brunhild: finish 3 State Championships",
				title = "THE ROAD TO THE HALL", clue = STATE_HOW,
				ask = "I do not take challenges from strangers. Finish three State Championships. Let the hall learn your name before I say it.",
				done = "Three times you stood up in front of them. Good. I have heard your name now. Take this for the road.", pays = STATE_PAYS, gives = STATE_GIVES },
			{ kind = "MeetLevel", level = "Nationals", need = GymQuestConfig.NationalsMeets, task = "Brunhild: finish Nationals once",
				title = "IN FRONT OF THE WHOLE COUNTRY", clue = NATIONALS_HOW,
				ask = "Now go where the best are. Finish Nationals once. I will not be beaten by somebody who has never been afraid.",
				done = "You were afraid, and you lifted anyway. That is all I wanted to know. Now we can begin.", pays = NATIONALS_PAYS, gives = NATIONALS_GIVES },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Squat", task = "Brunhild: go 3 for 3 on squat in a meet",
				title = "THE FIRST CONTEST", clue = "Two of something. Every man who knelt to her asked where she got them.",
				tease = "Kings have gone down on one knee in front of me. Not one of them could get up again with a bar on his back.",
				ask = "The first contest. Go down lower than any of them did, and stand up. Three for three in one meet, the second and the third at 105%.",
				done = "You went down like a servant and came up like a queen. Nobody who wears these kneels to anyone.", pays = {},
				pieces = { legendary("KneeSleeves", "brunhild_sleeves", "the Warrior Queen knee sleeves") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Bench", task = "Brunhild: go 3 for 3 on bench in a meet",
				title = "THE SECOND CONTEST", clue = "They go where a shield is strapped on.",
				tease = "Four men carry my shield into the hall, and they complain the whole way. I carry it with one arm. Guess what holds that arm together.",
				ask = "The second contest. Lie down, let the weight come, and send it back where it came from. Three for three, same weights.",
				done = "It came down and you did not blink. Give me your hands. Tighter. A shield is only as good as the wrist behind it.", pays = {},
				pieces = { legendary("WristWraps", "brunhild_wrist_wraps", "the Warrior Queen wrist wraps") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Deadlift", task = "Brunhild: go 3 for 3 on deadlift in a meet",
				title = "THE THIRD CONTEST", clue = "She once hung a king on the wall with it. He had asked for it.",
				tease = "My husband once tried to tell me what to do. He spent the night hanging from a nail in the wall. This is what I hung him up with.",
				ask = "The third contest. My stone was too heavy for twelve men. Yours is only as heavy as you say it is. Three for three, same weights.",
				done = "Three contests. Three! Nobody has done that since I started keeping count. Put this on. And be nice to your husband.", pays = {},
				pieces = { legendary("Belt", "brunhild_belt", "the Warrior Queen belt") } },
			{ kind = "PerfectMeet", need = GymQuestConfig.PerfectMeets, task = "Brunhild: go 9 for 9 in 3 meets",
				title = "WHAT SHE WORE BEHIND THE FIRE", clue = "It is never the same one twice.",
				tease = "They put a ring of fire round me and told everyone I was asleep. I was not asleep. I was deciding what to wear.",
				ask = "Now all three at once. Nine lifts, nine good, nothing light, in three meets. Then I open the wardrobe.",
				done = "Put it on and go and stand by a bar. Then stand by another one. ...You see? A queen does not wear the same thing twice.", pays = {},
				pieces = { legendary("Singlet", "brunhild_singlet", "the Warrior Queen Singlet") } },
			{ kind = "Train", need = 1200, lift = "Deadlift", task = "Brunhild: train deadlift for 20 minutes",
				title = "THE LAST THING IN THE CHEST", clue = "It cannot be won. It can only be handed over.",
				tease = "The poem says twelve men carried my stone. It does not say who carried it on the days nobody was singing. I did.",
				ask = "Nobody watches a queen on an ordinary day. That is when she earns it. Pick up something heavy for twenty minutes. Your hair will be a mess. Good.",
				done = "Hold still. ...There. It is heavier than it looks, is it not? That is how you know it is real. Now stand up straight. They are all looking.", pays = {},
				pieces = { legendary("Accessory", "brunhild_crown", "the Warrior Queen Crown") } },
		},
	},
	-- The Gold Gale set (References/Haruki Senpu (Naruto) Study.md): the same line as Ryo's, his own words.
	Senpu = {
		set = "Senpu",
		rolls = {
			{ kind = "Entrance", id = "ManyHands", name = "MANY HANDS" },
			{ kind = "Celebration", id = "TheWholeGale", name = "THE WHOLE GALE" },
			{ kind = "Fail", id = "OneMoreTime", name = "ONE MORE TIME" },
		},
		locked = "Whoa, slow down! You don't even have my moves yet! Walk-out, celebration, fail. Hype Man's got all three. Then we go!",
		after = "Look at you! All gold! Told you! I told everybody!",
		yes = "YES! Okay! Go! Go go go!", no = "That's fine! I'll still be here! All three of me!",
		promise = "He won't say what's in the box. He just grins. Whatever it is, no crate has it.",
		rule = "It counts when your 2nd and 3rd attempts are both 105% of your max or more.",
		steps = {
			{ kind = "MeetLevel", level = "State", need = GymQuestConfig.StateMeets, task = "Haruki: finish 3 State Championships",
				title = "NOBODY KNOWS YOUR NAME", clue = STATE_HOW,
				ask = "Nobody knew my name either! So I kept showing up till they did! Finish three State Championships! Then you're somebody!",
				done = "Three! I heard a guy say your name in the hallway! I told him I KNOW you! Here, this is for you!", pays = STATE_PAYS, gives = STATE_GIVES },
			{ kind = "MeetLevel", level = "Nationals", need = GymQuestConfig.NationalsMeets, task = "Haruki: finish Nationals once",
				title = "NOW THEY'RE ALL LOOKING", clue = NATIONALS_HOW,
				ask = "I always told everybody I'd stand on the biggest stage there is! Now you go! Finish Nationals once! I'll be yelling!",
				done = "You did it! You DID it! All of us were jumping, all three of me! Okay! Now you get to see what's in the box!", pays = NATIONALS_PAYS, gives = NATIONALS_GIVES },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Squat", task = "Haruki: go 3 for 3 on squat in a meet",
				title = "THE FIRST GUST", clue = "It lifts dust off the floor when nobody is near it.",
				tease = "Okay, so there's this box, and it hums. It hums louder when you squat. I'm not allowed to say more!",
				ask = "You know how many times I fell before I stood up right? Everybody laughed. So, one meet, three squats, three good! Second and third at 105%!",
				done = "HA! Three! I counted out loud, people were staring! Here, put these on. Feel that? That's wind!", pays = {},
				pieces = { legendary("KneeSleeves", "senpu_sleeves", "the Gold Gale knee sleeves") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Bench", task = "Haruki: go 3 for 3 on bench in a meet",
				title = "THE STUBBORN ONE", clue = "Tie it once. It never comes loose, however hard you are hit.",
				tease = "I've had these since I was nobody. They got burned, soaked, chewed on. Still not one thread loose. Weird, right?",
				ask = "You hate waiting for the press call? Me too! I'm terrible at it! That's why you're doing it. Three for three, same weights!",
				done = "You waited! I'd never have made it! Hold out your hands. Tighter. There.", pays = {},
				pieces = { legendary("WristWraps", "senpu_wrist_wraps", "the Gold Gale wrist wraps") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Deadlift", task = "Haruki: go 3 for 3 on deadlift in a meet",
				title = "THE EYE OF IT", clue = "Quiet in the middle. Everything round it moves.",
				tease = "My teacher put it on me and the whole room went quiet. Just me in the middle and everything else spinning. That's all you get!",
				ask = "Last lift, everybody's tired, everybody's going home. That's when I get up! You too! Three for three!",
				done = "Still standing! That's the whole trick! Here. It goes round you and it keeps going.", pays = {},
				pieces = { legendary("Belt", "senpu_belt", "the Gale Ring Belt") } },
			{ kind = "PerfectMeet", need = GymQuestConfig.PerfectMeets, task = "Haruki: go 9 for 9 in 3 meets",
				title = "THE DAY THEY CHEERED", clue = "For one day, the whole hall was gold.",
				tease = "Nobody clapped for me for years. Then one day everybody did, and I looked down, and I was... no. You have to see it yourself.",
				ask = "Nine lifts, nine good, no light weights, three times. Sounds impossible, right? People told me that every single day!",
				done = "Do you hear them? That's for YOU! Now put it on. Go on! It's been waiting to be somebody else's!", pays = {},
				pieces = { legendary("Singlet", "senpu_singlet", "the Gale Cloak") } },
			{ kind = "Cardio", need = 1200, task = "Haruki: 20 minutes on any cardio machine",
				title = "THE LONG RUN", clue = "What he wore when nobody believed him, and what he became.",
				tease = "Two more things. One's old and scratched, and I'd never sell it. The other one isn't really a thing. It's more like... you'll see!",
				ask = "No bar! Just run! Every morning, before anybody was up, I ran till the sun came. Twenty minutes, all at once or not!",
				done = "See? Sun's up! This was on my head the day I swore I'd be the best. You wear it now. And the gold comes with it!", pays = {},
				pieces = { legendary("Outfit", "senpu_form", "the Gold Gale"), legendary("Accessory", "senpu_headband", "the Whirl Headband") } },
		},
	},
	-- The Last Eclipse set (References/Ryo Tachi (Ichigo) Study.md): he hands on his own final form, piece by piece.
	Ryo = {
		set = "Ryo",
		rolls = {
			{ kind = "Entrance", id = "TheLongDark", name = "THE LONG DARK" },
			{ kind = "Celebration", id = "TheLastEclipse", name = "THE LAST ECLIPSE" },
			{ kind = "Fail", id = "TheDarkLetsGo", name = "THE DARK LETS GO" },
		},
		locked = "You move like you, not like me. Get my walk-out, my celebration and my fail from the Hype Man first. All three. Then we train.",
		after = "It looks right on you. Use it for somebody, not for show.",
		yes = "Then go. I'll know when it's done.", no = "It'll wait. It's waited this long.",
		promise = "He never says what he gives. Only that no crate is this strong.",
		rule = "It counts when your 2nd and 3rd attempts are both 105% of your max or more.",
		steps = {
			{ kind = "MeetLevel", level = "State", need = GymQuestConfig.StateMeets, task = "Ryo: finish 3 State Championships",
				title = "THE FIRST FIGHTS", clue = STATE_HOW,
				ask = "Training alone only gets you so far. Finish three State Championships. Then come back and tell me what you learned.",
				done = "You look different. That's what a real platform does. Take this. We're not done.", pays = STATE_PAYS, gives = STATE_GIVES },
			{ kind = "MeetLevel", level = "Nationals", need = GymQuestConfig.NationalsMeets, task = "Ryo: finish Nationals once",
				title = "THE BIG ONE", clue = NATIONALS_HOW,
				ask = "One more before I hand you anything. Nationals. Finish it once. If you can stand there, you can carry what I have.",
				done = "Now you know how quiet it gets up there. All right. I'll start giving it to you, piece by piece.", pays = NATIONALS_PAYS, gives = NATIONALS_GIVES },
			-- (the user's own quests, 2026-12-24: "knee sleeves quest go 3/3 on squat 5 times at a meet, same thing for bench
			-- for wrist wraps same thing for belt on deadlift, for singlet go 9/9 at a meet 3 times")
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Squat", task = "Ryo: go 3 for 3 on squat in a meet",
				title = "THE WEIGHT", clue = "It held him up on the last night, when his legs were gone.",
				tease = "Something still warm. It held me up on the last night, when my legs were gone. No crate has anything like it.",
				ask = "You want what I had? It starts in the legs. One meet, three squats, three good. The second and the third at 105%.",
				done = "Three times down and your legs never lied to you. These held my knees together when nothing else would.", pays = {},
				pieces = { legendary("KneeSleeves", "ryo_sleeves", "the Shadow-Bound knee sleeves") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Bench", task = "Ryo: go 3 for 3 on bench in a meet",
				title = "THE WAIT", clue = "Two strips of the dark. They stop your hands from shaking.",
				tease = "Two strips of the dark. They stopped my hands from shaking. I never found out where they came from.",
				ask = "Now the hands. On the bench you wait for the call, even when it burns. Three for three, same weights.",
				done = "You waited every time. Wrap your wrists with this.", pays = {},
				pieces = { legendary("WristWraps", "ryo_wrist_wraps", "the Shadow-Bound wrist wraps") } },
			{ kind = "CleanLift", need = GymQuestConfig.CleanMeets, lift = "Deadlift", task = "Ryo: go 3 for 3 on deadlift in a meet",
				title = "THE LAST PULL", clue = "It closes by itself, and it never lets go.",
				tease = "It closes by itself. Only for someone who earned it. And it has never let go of anybody.",
				ask = "Deadlift comes last, when you've got nothing left. That's when I need you clean. Three for three, same weights.",
				done = "I counted every one. The ring goes round your middle, and it doesn't let go.", pays = {},
				pieces = { legendary("Belt", "ryo_belt", "the Shadow Ring Belt") } },
			{ kind = "PerfectMeet", need = GymQuestConfig.PerfectMeets, task = "Ryo: go 9 for 9 in 3 meets",
				title = "THE PERFECT DAY", clue = "You have seen it once, for a heartbeat, in his celebration.",
				tease = "You've seen it already. One heartbeat, in my celebration, after the light goes out. That was it, looking back at you.",
				ask = "I gave up everything I had for one perfect swing. Give me a perfect day. Nine for nine, no light weights. Then do it two more times.",
				done = "So that's what it looks like from the outside. The shadow is yours to wear now. Come back when you want the rest.", pays = {},
				pieces = { legendary("Singlet", "ryo_singlet", "the Bound Shadow singlet") } },
			-- (the accessories, after the gear and away from the meets: user 2026-12-24 "you can make up a quest maby something
			-- outside meets ... something simple ... something you can unlock after the gear")
			{ kind = "Room", need = 1200, room = "Sauna", task = "Ryo: sit in the sauna for 20 minutes",
				title = "THE QUIET", clue = "What was left of him when it was over. And a promise.",
				tease = "The part I don't talk about. What was left of me when it was over. And a promise I still owe somebody.",
				ask = "No bar this time. I had to sit alone in the dark until I stopped fighting it. The sauna will do. Twenty minutes, all at once or not.",
				done = "Quieter in your head now, right? Then take the rest. The wrap, the badge, all of it. I never needed it back.", pays = {},
				pieces = { legendary("Outfit", "ryo_robe", "the Last Eclipse"), legendary("Accessory", "ryo_mask", "the Bound Face Wrap"),
					{ slot = "Accessory", rarity = "Rare", look = "ryo_badge", name = "the Oath Badge" } } },
		},
	},
	-- The Full Volume set (References/Full Volume Set Design.md).
	Rorik = {
		set = "Drum",
		rolls = {
			{ kind = "Entrance", id = "OnTheBeat", name = "ON THE BEAT" },
			{ kind = "Celebration", id = "TheWholeKit", name = "THE WHOLE KIT" },
			{ kind = "Fail", id = "DroppedTheBeat", name = "DROPPED THE BEAT" },
		},
		locked = "You want the kit? Play my songs first! Win my walk-out, my celebration and my fail from the Hype Man. All three. Then we get loud.",
		yes = "HA! Then GO! I'll hear you from here!", no = "The drum isn't going anywhere! Neither am I!",
		promise = "He won't tell you what's in the case. No crate is this strong.",
		after = "Listen to you! They'll hear you in the next town! GOOD!",
		steps = {
			{ kind = "Cardio", need = 180, task = "Rorik: 3 minutes on any cardio machine",
				title = "FIND THE BEAT", clue = "His first two. Round, loud, and you won't guess where they go.",
				tease = "My first two! They're round, they're LOUD, and you will never guess where they go!",
				ask = "Legs first! Drummers stand all night! Three minutes on any machine in here, and I'll keep the time!",
				done = "HA! You found the beat in the last minute! Strap these drums on your knees, they were my first two!", pays = {},
				pieces = { legendary("KneeSleeves", "drum_sleeves", "the Kick Drum knee sleeves") } },
			{ kind = "Train", need = 600, lift = "Deadlift", task = "Rorik: train deadlift for 10 minutes",
				title = "THE BIG ONE", clue = "Something brass. And something small that fixes a sour note.",
				tease = "Something brass! And something small that fixes a sour note! That's ALL you get out of me!",
				ask = "Now the big drum! A deadlift is one beat, but you hit it with EVERYTHING! Ten minutes of them!",
				done = "The floor shook! Twice! Take the brass for your wrists, and my key. A drum out of tune is only a box!", pays = {},
				pieces = { legendary("WristWraps", "drum_wrist_wraps", "the Hoop Stack wrist wraps"),
					{ slot = "Accessory", rarity = "Rare", look = "drum_key", name = "the Drum Key" } } },
			{ kind = "GoodLifts", need = 6, task = "Rorik: make 6 good lifts in meets",
				title = "A REAL CROWD", clue = "It carried the loudest thing he owns for twenty years.",
				tease = "It carried the loudest thing I own for twenty years! It can carry YOU!",
				ask = "A room with nobody in it is only practice! Six good lifts, in real meets, and make them CLAP!",
				done = "I heard them from in here! That's a crowd that knows your name! The strap, it carried my drum for years!", pays = {},
				pieces = { legendary("Belt", "drum_belt", "the Snare Strap") } },
			{ kind = "WinMeet", need = 1, task = "Rorik: win a Regional meet or better",
				title = "LEAD THE PARADE", clue = "The reason he walks at the front. The next town will hear it.",
				tease = "There's a reason I walk at the front! You'll see it! EVERYBODY will see it! From the next town!",
				ask = "Last one! The front of the parade! Win a Regional, or bigger, and don't you DARE do it quietly!",
				done = "THAT is how you end a show! My coat, my beater, and these for your ears. You'll need them. Go and be LOUD!", pays = {},
				pieces = { legendary("Singlet", "drum_singlet", "the Loudest Drum singlet"), legendary("Accessory", "drum_ears", "the Ear Defenders"),
					legendary("Outfit", "drum_coat", "the Drum Major's Coat & Beater") } },
		},
	},
	-- The Last Ferry set (References/Last Ferry Set Design.md).
	Halden = {
		set = "Ferry",
		rolls = {
			{ kind = "Entrance", id = "ThroughTheMist", name = "THROUGH THE MIST" },
			{ kind = "Celebration", id = "NightCrossing", name = "NIGHT CROSSING" },
			{ kind = "Fail", id = "LampGoesOut", name = "LAMP GOES OUT" },
		},
		locked = "You don't know the crossing yet. Win my walk-out, my celebration and my fail from the Hype Man. All three. Then I'll have work for you.",
		yes = "Go on, then. I'll keep the lantern lit.", no = "The river isn't going anywhere.",
		promise = "He carries it across for one person. No crate is this strong.",
		after = "You've been across and back. The boat's as much yours as mine now.",
		steps = {
			{ kind = "Train", need = 600, lift = "Squat", task = "Halden: train squat for 10 minutes",
				title = "THE FIRST CROSSING", clue = "Cut from something that has crossed more nights than he can count.",
				tease = "Cut from something that has crossed more nights than I can count. It still smells of the river.",
				ask = "I row every night. Ten minutes without stopping, or the river takes you back. You do ten on the squat, then we talk.",
				done = "Your legs held. Good. Wrap your knees in this, it's from my own sail.", pays = {},
				pieces = { legendary("KneeSleeves", "ferry_sleeves", "the Sailbound knee sleeves") } },
			{ kind = "Carry", need = 2, task = "Halden: make 2 deliveries for people in the gym",
				title = "THE CARGO", clue = "It held a boat in every storm. And with it, the fare.",
				tease = "Something that has held my boat in every storm. And the fare, so nobody can leave you on the bank.",
				ask = "A ferry is only as good as what it carries. People in here always need something taken across. Make two deliveries.",
				done = "Nothing dropped, nobody left waiting. That's the job. Take the rope for your wrists, and your token.", pays = {},
				pieces = { legendary("WristWraps", "ferry_wrist_wraps", "the Mooring Turns wrist wraps"),
					{ slot = "Accessory", rarity = "Rare", look = "ferry_token", name = "the Ferry Token" } } },
			{ kind = "GoodLifts", need = 5, task = "Halden: make 5 good lifts in meets",
				title = "OPEN WATER", clue = "It used to float.",
				tease = "It used to float. That's all I'll say.",
				ask = "The bank is easy. Now show me out on the water. Five good lifts, in real meets.",
				done = "Five times across and you never tipped. These planks were my first boat. Wear them round your middle.", pays = {},
				pieces = { legendary("Belt", "ferry_belt", "the Clinker Belt") } },
			{ kind = "WinMeet", need = 1, task = "Halden: win a Regional meet or better",
				title = "THE WIDE ONE", clue = "What he wears when there is nobody to see it. An old friend comes too.",
				tease = "What I wear when there's nobody to see it. An old friend comes with it. He doesn't talk much.",
				ask = "One crossing left, the wide one. Win a Regional, or bigger. I'll keep the lantern lit.",
				done = "I saw the light from here. The coat, the oar, the old otter. They were always going to somebody. They're yours.", pays = {},
				pieces = { legendary("Singlet", "ferry_singlet", "the Oilskin singlet"), legendary("Accessory", "ferry_mask", "the Otter Half Mask"),
					legendary("Outfit", "ferry_coat", "the Ferryman's Coat & Oar") } },
		},
	},
} :: { [string]: Line }

-- That person's job with this number (for a set quest: that step), or nil. Safe with anything a client sends.
function GymQuestConfig.job(personId: any, index: any): Job?
	local line = if typeof(personId) == "string" then GymQuestConfig.Lines[personId] else nil
	if line then
		return if typeof(index) == "number" then line.steps[index] else nil
	end
	local jobs = if typeof(personId) == "string" then GymQuestConfig.Jobs[personId] else nil
	return if jobs and typeof(index) == "number" then jobs[index] else nil
end

-- The least `attempt` may weigh for CleanLift and PerfectMeet, or nil when it may be anything. Rounded down to the weight
-- step, as the game's own 100% and 105% buttons are.
function GymQuestConfig.cleanKg(competitionNumber: number, attempt: number, stepKg: number): number?
	local share = GymQuestConfig.CleanShares[attempt]
	return if share then math.floor(competitionNumber * share / stepKg + 1e-6) * stepKg else nil
end

-- Whether every attempt taken so far on a lift is good and heavy enough (`history`: in the order they were taken).
function GymQuestConfig.stillClean(competitionNumber: number, history: { any }, stepKg: number): boolean
	for index, attempt in ipairs(history) do
		if attempt.result ~= "GoodLift" or attempt.weightKg < (GymQuestConfig.cleanKg(competitionNumber, index, stepKg) or 0) - 1e-6 then
			return false
		end
	end
	return true
end

-- The people with daily jobs in a fixed order: every second one pays Competition Number on a day and the others technique, the
-- other way round the next day (user 2026-12-30: "split them between competition number and technique stats").
local dailyPlace: { [string]: number } = {}
do
	local ids = {}
	for id in pairs(GymQuestConfig.Jobs) do
		table.insert(ids, id)
	end
	table.sort(ids)
	for index, id in ipairs(ids) do
		dailyPlace[id] = index
	end
end

-- Which of a person's jobs a player is offered on a day: random among the ones that pay that day's kind, but the same all that
-- day. `again`: after RESET DAILY QUESTS, always another one than before it (it pays the other kind).
function GymQuestConfig.offer(personId: string, userId: number, dayNumber: number, again: boolean?): number
	local jobs = GymQuestConfig.Jobs[personId]
	if jobs == nil or #jobs == 0 then
		return 0
	end
	local seed = (math.abs(userId) % 1000003) * 31 + dayNumber * 7919
	for i = 1, #personId do
		seed = (seed * 33 + string.byte(personId, i)) % 2147483647
	end
	local kind = if (dailyPlace[personId] + math.abs(userId) + dayNumber + (if again then 1 else 0)) % 2 == 0 then "Number" else "Technique"
	local fitting = {}
	for index, job in ipairs(jobs) do
		if job.pays[1].kind == kind then
			table.insert(fitting, index)
		end
	end
	local random = Random.new(seed)
	return if #fitting > 0 then fitting[random:NextInteger(1, #fitting)] else random:NextInteger(1, #jobs)
end

-- A stat gain's number: "+1.2 kg", "+0.08 kg", "+24", "+0.6".
function GymQuestConfig.gainNumber(gain: Gain): string
	local size = gain.amount
	if gain.kind == "Number" then
		return string.format(if size >= 0.095 then "+%.1f kg" elseif size >= 0.0095 then "+%.2f kg" else "+%.3f kg", size)
	end
	return string.format(if size >= 9.95 then "+%.0f" elseif size >= 0.095 then "+%.1f" else "+%.2f", size)
end

-- The stat's name: "Squat Competition Number", "Press Power (bench technique)".
function GymQuestConfig.statName(grant: { kind: string, lift: string?, stat: string? }): string
	if grant.kind == "Number" then
		return tostring(grant.lift) .. " Competition Number"
	end
	local name = (TrainingStationConfig.TechniqueStatNames :: any)[grant.stat] or tostring(grant.stat)
	return string.format("%s (%s technique)", name, string.lower(tostring(grant.lift)))
end

-- Everything a job pays, in words: its pay, then its gear. `gain`: what the server says it adds to this player.
function GymQuestConfig.payOf(job: Job, gain: Gain?): string
	if gain then
		return GymQuestConfig.gainNumber(gain) .. " " .. GymQuestConfig.statName(gain)
	end
	local parts = {}
	if #job.pays > 0 then
		table.insert(parts, GymQuestConfig.payText(job.pays))
	end
	for _, piece in ipairs(job.pieces or {}) do
		table.insert(parts, piece.name)
	end
	if #parts < 2 then
		return parts[1] or "my thanks"
	end
	return table.concat(parts, ", ", 1, #parts - 1) .. " and " .. parts[#parts]
end

function GymQuestConfig.payText(pays: { Grant }): string
	local parts = {}
	for _, grant in ipairs(pays) do
		if grant.kind == "Number" or grant.kind == "Technique" then
			table.insert(parts, "more " .. GymQuestConfig.statName(grant))
		elseif grant.kind == "Coins" then
			table.insert(parts, CoinConfig.format(grant.amount or 0) .. " coins")
		elseif grant.kind == "Spins" then
			table.insert(parts, if grant.count == 1 then "1 luck spin" else string.format("%d luck spins", grant.count or 0))
		elseif grant.kind == "Booster" then
			table.insert(parts, string.format("a flask that gives you more stats from meets and racks for %d hours", (grant.minutes or 0) // 60))
		elseif grant.kind == "CookSkip" then
			table.insert(parts, "a cook skip")
		elseif grant.kind == "CoinBoost" then
			table.insert(parts, string.format("x%s coins at your next meet", tostring(grant.factor)))
		end
	end
	return table.concat(parts, " + ")
end

return GymQuestConfig
