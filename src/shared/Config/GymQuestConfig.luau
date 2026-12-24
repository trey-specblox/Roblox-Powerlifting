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

	A job never pays Competition Number, technique or anything else a lifter has to earn: coins, luck spins, a coin boost,
	a Stat Gain Booster (better training gains for a while), or a cook skip. The coaches' daily quests (QuestConfig) are
	apart from these and stay the only ones that pay strength.

	[PROVISIONAL] amounts and times. A finished meet pays 500 to 1,000 coins and the smallest booster costs 750, so the
	jobs are capped: MaxActive at once, MaxPaidPerDay.
]]

export type Grant = { kind: string, amount: number?, count: number?, size: string?, minutes: number?, factor: number?, meets: number? }
export type Job = {
	kind: string,
	need: number,
	task: string, -- on the quest list: short
	ask: string, -- what they say when you ask for work
	done: string, -- what they say when they pay
	lift: string?,
	machine: string?,
	room: string?,
	to: string?,
	received: string?,
	pays: { Grant },
}

local GymQuestConfig = {}

GymQuestConfig.MaxActive = 2
GymQuestConfig.MaxPaidPerDay = 4
-- How close to a person the server wants a player who takes a job or is paid (their prompt reaches less).
GymQuestConfig.TalkStuds = 22

local function coins(amount: number): Grant
	return { kind = "Coins", amount = amount }
end
local function spins(count: number): Grant
	return { kind = "Spins", count = count }
end
local BOOSTER: Grant = { kind = "Booster", size = "Small", minutes = 10 }
local COOK_SKIP: Grant = { kind = "CookSkip", count = 1 }
local COIN_BOOST: Grant = { kind = "CoinBoost", factor = 1.25, meets = 1 }

GymQuestConfig.Jobs = {
	FrontDesk = {
		{ kind = "Deliver", need = 1, to = "SpaDesk", task = "Take Riley's key cards to Wren at the spa",
			ask = "These key cards belong to Wren at the spa desk. Could you run them over?", done = "",
			received = "My key cards! I've been locked out of my own towel room.", pays = { coins(150) } },
		{ kind = "Train", need = 180, task = "Train anything for 3 minutes",
			ask = "Visitors are coming and nobody is lifting. Can you train for 3 minutes so this looks like a gym?",
			done = "They signed up! All of them! That was you.", pays = { coins(200) } },
		{ kind = "GoodLifts", need = 3, task = "Make 3 good lifts in a meet",
			ask = "I need a photo of someone from here doing well. Get me 3 good lifts in a meet?",
			done = "That one's going on the front desk. Look at you!", pays = { spins(1), coins(150) } },
	},
	Barista = {
		{ kind = "Deliver", need = 1, to = "FrontDesk", task = "Take Marlo's coffee to Riley at the front desk",
			ask = "Riley ordered this ten minutes ago and I can't leave the counter. Take it over before it's cold?", done = "",
			received = "Is that my coffee? You just saved my whole morning.", pays = { coins(150) } },
		{ kind = "Cook", need = 1, task = "Start a cook with the chef at W Chews",
			ask = "The chef at W Chews says nobody cooks before training. Go put something on the pan and prove him wrong?",
			done = "Ha! He took it well. He gave me this for you: it gets your food off the pan right away.",
			pays = { COOK_SKIP } },
		{ kind = "Train", need = 240, task = "Train anything for 4 minutes",
			ask = "I'm testing a new roast. Drink this, train for 4 minutes, and tell me how it was.",
			done = "No shaking hands? Perfect. Take this, the chef owes me one: your next cook is done on the spot.",
			pays = { COOK_SKIP } },
	},
	CafeGuest = {
		{ kind = "Deliver", need = 1, to = "Curler", task = "Take Dez's old lifting straps to Big Otis",
			ask = "I borrowed Big Otis's straps. In March. Bring them back for me? I'm resting.", done = "",
			received = "My straps! I've been blaming Marlo for months.", pays = { coins(150) } },
		{ kind = "Train", need = 180, lift = "Squat", task = "Train squat for 3 minutes",
			ask = "Do my squats for me. Three minutes. I'll feel it from here, I promise.",
			done = "I think my legs got bigger. Thanks, we did great.", pays = { BOOSTER } },
		{ kind = "Room", need = 45, room = "Cafe", task = "Relax in the cafe for 45 seconds",
			ask = "Nobody here knows how to rest. Stay in the cafe for 45 seconds. No lifting. Can you do that?",
			done = "See? That's recovery. You're a natural.", pays = { coins(120) } },
	},
	SupplementBar = {
		{ kind = "Deliver", need = 1, to = "BikeRider", task = "Take Koa's shake to Pim on the bike",
			ask = "This one's for Pim, on the bikes. If they stop pedalling they'll fall off, so take it over?", done = "",
			received = "Put it... in the... holder... thank you...", pays = { coins(150) } },
		{ kind = "Train", need = 180, lift = "Bench", task = "Train bench for 3 minutes",
			ask = "New mix. I need someone to bench on it for 3 minutes and not fall asleep.",
			done = "You're still standing. It works! Take a proper one with you.", pays = { BOOSTER } },
		{ kind = "Cardio", need = 90, task = "Spend 90 seconds on any cardio machine",
			ask = "This one's meant for cardio. Ninety seconds on any machine and tell me if it stays down.",
			done = "It stayed down! Best review I've had all week.", pays = { coins(180) } },
	},
	ShopKeeper = {
		{ kind = "Deliver", need = 1, to = "SaunaGuest", task = "Take a towel to Bruno in the sauna",
			ask = "Bruno left without the towel he paid for. He's in the sauna. He's always in the sauna.", done = "",
			received = "My towel! I've been sitting on the bench like an animal.", pays = { coins(150) } },
		{ kind = "GoodLifts", need = 2, task = "Make 2 good lifts in a meet",
			ask = "Nothing sells gear like a white-light day. Get me 2 good lifts in a meet?",
			done = "Someone just asked what you were wearing. Here's your cut.", pays = { COIN_BOOST, coins(100) } },
		{ kind = "Train", need = 180, lift = "Deadlift", task = "Train deadlift for 3 minutes",
			ask = "I want to know how our gear holds up. Deadlift for 3 minutes and don't be gentle.",
			done = "Not one loose stitch. I'm putting that on the sign.", pays = { coins(200) } },
	},
	BikeRider = {
		{ kind = "Cardio", need = 60, machine = "ExerciseBike", task = "Ride a bike for 60 seconds",
			ask = "Race me... sixty seconds... any bike...", done = "You... won... don't tell... anyone...",
			pays = { coins(150) } },
		{ kind = "Cardio", need = 90, machine = "Treadmill", task = "Run on a treadmill for 90 seconds",
			ask = "Show me... how the treadmill... is done... ninety seconds...", done = "Okay... that was... fast. Here.",
			pays = { spins(1) } },
		{ kind = "Deliver", need = 1, to = "ColdPlunger", task = "Ask Sunny to save Pim a place in the cold plunge",
			ask = "Tell Sunny... in the cold plunge... I'm next... I'm so hot...", done = "",
			received = "P-P-Pim wants in? Tell them it's n-n-nice and warm. Hee hee.", pays = { coins(150) } },
	},
	Curler = {
		{ kind = "Train", need = 240, task = "Train anything for 4 minutes",
			ask = "I don't do small talk with people who don't lift. Four minutes at a rack, then we talk.",
			done = "Now we're talking. Take this and go again.", pays = { BOOSTER } },
		{ kind = "Deliver", need = 1, to = "Barista", task = "Tell Marlo that Big Otis needs six eggs",
			ask = "Tell Marlo I need six eggs. No. Eight. I can't stop, I'm on fourteen.", done = "",
			received = "Eight eggs?! He had eight an hour ago. Fine. Here, for the walk.", pays = { coins(150) } },
		{ kind = "GoodLifts", need = 4, task = "Make 4 good lifts in meets",
			ask = "Anybody can train. Go get 4 good lifts at a meet and come back with your head up.",
			done = "That's a lifter. Respect.", pays = { BOOSTER, coins(150) } },
	},
	SaunaGuest = {
		{ kind = "Room", need = 60, room = "Sauna", task = "Sit in the sauna for 60 seconds",
			ask = "Everyone leaves after ten seconds. Stay in here for a full minute. I dare you.",
			done = "Look at you, red as a plate. That's how it's done.", pays = { BOOSTER } },
		{ kind = "Deliver", need = 1, to = "Physio", task = "Book Bruno a massage with Noor",
			ask = "Go ask Noor if there's a free massage. If I stand up I'll faint.", done = "",
			received = "Bruno again? Tell him tomorrow. And tell him to drink some water!", pays = { coins(150) } },
		{ kind = "Room", need = 45, room = "Recovery", task = "Stay by the cold plunge for 45 seconds",
			ask = "Go stand by the cold plunge for 45 seconds and tell me if Sunny is still alive in there.",
			done = "Still alive? Tough one. I'd have been out in two seconds.", pays = { coins(130) } },
	},
	ColdPlunger = {
		{ kind = "Room", need = 60, room = "Recovery", task = "Stay in the recovery room for 60 seconds",
			ask = "K-k-keep me company? One m-m-minute. Then I'm allowed out.",
			done = "W-w-we did it! You're a real friend.", pays = { coins(150) } },
		{ kind = "Deliver", need = 1, to = "SupplementBar", task = "Ask Koa for something hot for Sunny",
			ask = "Ask K-K-Koa for something hot. Anything. P-p-please.", done = "",
			received = "Hot? I only do cold shakes. I'll put this one in the microwave. Don't tell anyone.", pays = { coins(150) } },
		{ kind = "Train", need = 180, task = "Train anything for 3 minutes",
			ask = "Go get w-w-warm for me. Three minutes of training. I'll imagine it.",
			done = "I felt that! I think. I can't feel m-m-much.", pays = { BOOSTER } },
	},
	Physio = {
		{ kind = "Room", need = 60, room = "Massage", task = "Rest in the massage room for 60 seconds",
			ask = "You're all shoulders and stress. Stay in here for a minute and just breathe.",
			done = "Better. You'll lift more tomorrow for that. Take this too.", pays = { BOOSTER } },
		{ kind = "Deliver", need = 1, to = "Curler", task = "Take Noor's elbow cream to Big Otis",
			ask = "Big Otis won't come see me about his elbows. Would you take him this cream?", done = "",
			received = "Cream? My elbows are fine. ...Leave it there. Don't tell Dez.", pays = { coins(150) } },
		{ kind = "Cardio", need = 60, task = "Warm up on cardio for 60 seconds",
			ask = "Half my work is people who never warm up. Do a minute of cardio for me, please.",
			done = "Thank you. That's one body I won't have to fix.", pays = { coins(150) } },
	},
	SpaDesk = {
		{ kind = "Deliver", need = 1, to = "ShopKeeper", task = "Ask Jules for more towels for Wren",
			ask = "We're nearly out of towels. Could you ask Jules in the shop to send some up?", done = "",
			received = "More towels? I swear Bruno eats them. They're on the way.", pays = { coins(150) } },
		{ kind = "Room", need = 60, room = "Sauna", task = "Enjoy the sauna for 60 seconds",
			ask = "You look like you've had a day. A minute in the sauna, on the house. Go on.",
			done = "There's the glow. Come back any time.", pays = { coins(150) } },
		{ kind = "GoodLifts", need = 3, task = "Make 3 good lifts in a meet",
			ask = "I tell people the spa makes them stronger. Get 3 good lifts in a meet so it's true?",
			done = "I knew it. It's the towels. This one is from all of us.", pays = { BOOSTER, spins(1) } },
	},
} :: { [string]: { Job } }

-- That person's job with this number, or nil. Safe with anything a client sends.
function GymQuestConfig.job(personId: any, index: any): Job?
	local jobs = if typeof(personId) == "string" then GymQuestConfig.Jobs[personId] else nil
	return if jobs and typeof(index) == "number" then jobs[index] else nil
end

-- Which of a person's jobs a player is offered on a day: random, but the same all that day.
function GymQuestConfig.offer(personId: string, userId: number, dayNumber: number): number
	local jobs = GymQuestConfig.Jobs[personId]
	if jobs == nil or #jobs == 0 then
		return 0
	end
	local seed = (math.abs(userId) % 1000003) * 31 + dayNumber * 7919
	for i = 1, #personId do
		seed = (seed * 33 + string.byte(personId, i)) % 2147483647
	end
	return Random.new(seed):NextInteger(1, #jobs)
end

-- A reward in words: "150 coins + 1 luck spin".
function GymQuestConfig.payText(pays: { Grant }): string
	local parts = {}
	for _, grant in ipairs(pays) do
		if grant.kind == "Coins" then
			table.insert(parts, string.format("%d coins", grant.amount or 0))
		elseif grant.kind == "Spins" then
			table.insert(parts, if grant.count == 1 then "1 luck spin" else string.format("%d luck spins", grant.count or 0))
		elseif grant.kind == "Booster" then
			table.insert(parts, string.format("a %d-minute Stat Gain Booster", grant.minutes or 0))
		elseif grant.kind == "CookSkip" then
			table.insert(parts, "a cook skip")
		elseif grant.kind == "CoinBoost" then
			table.insert(parts, string.format("x%s coins at your next meet", tostring(grant.factor)))
		end
	end
	return table.concat(parts, " + ")
end

return GymQuestConfig
