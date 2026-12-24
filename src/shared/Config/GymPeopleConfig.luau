--!strict
--[[
	GymPeopleConfig
	Shared / Config

	THE PEOPLE IN THE GYM (user 2026-12-23: "you can start building the other npcs, and put them in areas, put them in
	interactive areas like one npc can be in the sauna ... just have them all in the gym"). Who they are, where they are,
	what they do there, what they wear and what they say when a player talks to them. GymPeople (server) puts them in,
	GymPeopleMoves (client) moves them, GymPeopleTalk (client) is the talk.

	EVERYONE LOOKS LIKE THEMSELVES (user 2026-12-23: "they shouldnt just have basic hair, give them more to their character
	give them unique looks"): own clothes (outfits made for them: art/scripts/build_gym_looks_01.py and build_gym_staff_01.py,
	or the game's own gym clothes and gear), own hair, hats, glasses and beards (Roblox catalog, looked at on their heads one
	by one) and own face. No two alike; a woman never in the shared polo. Everyone is on a muscle body (GAME_DESIGN §35.6).
	Made-up people, never a real one. The job each gives: GymQuestConfig.

	A place is in its room's own frame: `a` across (0 = the room's middle, + to the right as you walk in), `d` in from the
	door's wall, `facing` "+a", "-a", "+d" (away from the door) or "-d".

	PERFORMANCE: a new body costs a few seconds and about 25 MB on the server, so they share FOUR: the staff's (the
	referees' too), the women's, a light and a heavy member's. An outfit is one mesh of at most 20,000 triangles.
]]

export type Hold = { hand: string, item: string, colourway: number, at: CFrame, shape: string?, size: Vector3? }
export type Person = {
	id: string,
	name: string, -- on their prompt and the talk's name bar
	room: string,
	a: number,
	d: number,
	facing: string,
	seat: number?, -- a seat this high above the floor (nil = standing)
	lie: number?, -- lying face down on a table this high, the head toward `facing`
	machine: string?, -- on this machine of the Cardio room instead
	activity: string?, -- GymPeopleMoves
	work: { a: number, d: number, y: number }?, -- what the hands work on
	holds: { Hold }?,
	step: number?, -- a low wooden step they stand on, this high (short people behind a tall desk)
	lays: { item: string, colourway: number, a: number, d: number, y: number, facing: string }?, -- a thing on the table
	staff: { outfit: string, colours: { [string]: Color3 }? }?, -- a staff outfit, else `wears` on `body`
	body: { classKg: number, level: number }?,
	wears: any?, -- MuscleWear.Want
	skin: Color3,
	-- catalog hair, hats and things on the face (comma lists of ids) and a face picture (nil = the smile). Look at every
	-- new one on its head in Studio: some sit wrong (MeetFigures.person).
	-- `fit` (by the piece's MESH id, not its catalog id) moves and sizes a piece that sits wrong (MeetFigures.fitPieces).
	looks: { hair: string?, hats: string?, onFace: string?, face: string?, fit: { [string]: { move: Vector3, size: Vector3 } }? },
	hello: string?, -- nil = nobody talks to them (lying on the massage table)
	asks: { { ask: string, answer: string } }?, -- two at most: a talk shows three answers, the last is "Bye."
}

local GymPeopleConfig = {}

GymPeopleConfig.PromptTag = "GymPersonPrompt"
GymPeopleConfig.PersonAttribute = "GymPerson"
-- The Gym Owner's prompt (QuestService puts it on him): his talk opens the Index.
GymPeopleConfig.OwnerPromptTag = "GymOwnerPrompt"

-- The body every staff outfit was fitted on.
GymPeopleConfig.StaffBody = { classKg = 83, level = 0.2 }
-- The women's: the game's slim 53 kg body.
GymPeopleConfig.WomensBody = { classKg = 53, level = 0.1 }
GymPeopleConfig.OutfitBody = {
	TrackJacket = GymPeopleConfig.WomensBody, Scrubs = GymPeopleConfig.WomensBody, SpaWrap = GymPeopleConfig.WomensBody,
	Jersey = GymPeopleConfig.WomensBody,
} :: { [string]: { classKg: number, level: number } }
-- What a staff outfit covers. The upper arms too: it carries the bare arm below its sleeves itself, in the wearer's skin
-- (art/scripts/add_arm_skin.py), so no shoulder comes through the polo when an arm reaches out.
GymPeopleConfig.StaffHides = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
	"LeftFoot", "RightFoot" }
-- Outfits with sleeves down to the wrist cover the lower arms too (a bent elbow would show skin through the cloth).
GymPeopleConfig.LongSleeves = { TrackJacket = true, Hoodie = true, Varsity = true } :: { [string]: boolean }

local rgb = Color3.fromRGB
local LIGHT, HEAVY = { classKg = 66, level = 0.25 }, { classKg = 105, level = 0.75 }

-- Roblox's own classic faces.
local FACES = { Woman = "rbxassetid://83022608", Man = "rbxassetid://83017053", Chill = "rbxassetid://7074749",
	Yawn = "rbxassetid://161124757", Skeptic = "rbxassetid://31117192", Glee = "rbxassetid://7074712",
	Freckles = "rbxassetid://12145059", Smile = "rbxassetid://144080495", Hmm = "rbxassetid://7076053" }

local function clothes(cut: string, bottom: Color3, top: { style: string, main: Color3 }, shoe: Color3?): any
	local function shade(c: Color3): Color3
		return c:Lerp(if c.R + c.G + c.B > 1.5 then Color3.new() else Color3.new(1, 1, 1), 0.18)
	end
	return {
		cut = cut, main = bottom, panel = bottom, piping = shade(bottom),
		top = { style = top.style, main = top.main, trim = shade(top.main) },
		shoes = if shoe then { Upper = shoe, Trim = shade(shoe), Sole = rgb(236, 234, 228) } else nil,
	}
end

-- The same clothes with gear on top (MuscleWear.Want: belt, knees, wrists).
local function geared(wears: any, gear: { [string]: any }): any
	for piece, value in pairs(gear) do
		wears[piece] = value
	end
	return wears
end

GymPeopleConfig.People = {
	{
		id = "FrontDesk", name = "Riley", room = "Lobby", a = 40.7, d = 20, facing = "-a", activity = "Desk",
		work = { a = 39.15, d = 20, y = 3.02 }, step = 0.75,
		staff = { outfit = "TrackJacket" }, skin = rgb(198, 145, 105), looks = { hair = "87331305394068", hats = "101352268122936", face = FACES.Woman },
		hello = "Welcome to CENTRAL! Need a hand finding something?",
		asks = {
			{ ask = "Where do I train?", answer = "Go through the gates. The racks are straight ahead: squat, bench and deadlift." },
			{ ask = "I'm lost.", answer = "Ask the Gym Owner for his Index. He's upstairs, in the COACHES room." },
		},
	},
	{
		id = "Barista", name = "Marlo", room = "Cafe", a = 15.4, d = 27.9, facing = "-d", activity = "Wipe",
		work = { a = 15.4, d = 26.2, y = 3.79 },
		holds = { { hand = "Right", item = "Towel", colourway = 3, at = CFrame.new(-0.17, -0.16, 0) * CFrame.Angles(0, 0, math.rad(90)),
			size = Vector3.new(0.75, 0.10, 0.6) } },
		staff = { outfit = "Barista" }, skin = rgb(141, 95, 65), looks = { hats = "139792506537690", onFace = "134051334715561,96727796613574", fit = {
			["138500681888421"] = { move = Vector3.new(0, 0.2, 0.02), size = Vector3.new(0.86, 0.82, 0.95) }, -- glasses
			["90092708655206"] = { move = Vector3.new(0, -0.12, 0.03), size = Vector3.new(0.86, 0.86, 0.92) }, -- moustache
		} },
		hello = "Hey! Watch the counter, it's still wet.",
		asks = {
			{ ask = "What's good here?", answer = "The protein coffee. Half the gym runs on it." },
			{ ask = "I want real food.", answer = "Then you want W Chews, outside. The chef there cooks steaks and full meals." },
		},
	},
	{
		id = "CafeGuest", name = "Dez", room = "Cafe", a = -16.1, d = 29.7, facing = "-d", seat = 1.84, activity = "Drink",
		work = { a = -16.1, d = 28.0, y = 3.1 },
		holds = { { hand = "Right", item = "Mug", colourway = 3, at = CFrame.new(-0.2, -0.08, -0.02) * CFrame.Angles(math.rad(-90), 0, 0),
			shape = "Grip" } },
		staff = { outfit = "Hoodie" },
		skin = rgb(234, 192, 160), looks = { hair = "109072785352560", hats = "15219167518", face = FACES.Yawn, fit = {
			["15219144740"] = { move = Vector3.new(0, 0, 0), size = Vector3.new(0.94, 1, 1) }, -- headphones
		} },
		hello = "Rest day. Best day of the week.",
		asks = {
			{ ask = "You just sit here?", answer = "I squatted yesterday. Walking in here was my workout today." },
			{ ask = "Any tips?", answer = "Pick a first attempt you know you can lift. Then go up." },
		},
	},
	{
		id = "SupplementBar", name = "Koa", room = "SupplementBar", a = 3, d = 25.9, facing = "-d", activity = "Shake",
		work = { a = 3, d = 23.6, y = 3.79 },
		holds = { { hand = "Right", item = "SBarShaker", colourway = 3, at = CFrame.new(-0.2, -0.08, 0.34) * CFrame.Angles(math.rad(-90), 0, 0),
			shape = "Grip", size = Vector3.new(0.42, 0.92, 0.42) } },
		body = HEAVY, wears = geared(clothes("joggers", rgb(24, 24, 28), { style = "Tank", main = rgb(190, 34, 40) }, rgb(240, 240, 236)),
			{ wrists = { Body = rgb(24, 24, 28), Stripes = rgb(190, 34, 40), Tail = rgb(24, 24, 28) } }),
		skin = rgb(96, 63, 43), looks = { hair = "91324599823077", onFace = "107069697509880", face = FACES.Smile, fit = {
			["108228307565227"] = { move = Vector3.new(0, 0, 0.03), size = Vector3.new(0.88, 1, 0.86) }, -- beard
		} },
		hello = "One second... almost mixed.",
		asks = {
			{ ask = "What's in that?", answer = "Whey, water and a lot of shaking. The shaking is the secret." },
			{ ask = "Will it make me strong?", answer = "It helps you recover. The bar makes you strong." },
		},
	},
	{
		id = "ShopKeeper", name = "Jules", room = "Shop", a = 7.2, d = 12.5, facing = "-d", activity = "Fold",
		work = { a = 7.2, d = 10.0, y = 4.15 },
		lays = { item = "Towel", colourway = 1, a = 7.2, d = 10.0, y = 3.84, facing = "-d" },
		staff = { outfit = "Varsity" },
		skin = rgb(245, 214, 186), looks = { hair = "76201786311391", face = FACES.Chill },
		hello = "Everything here is CENTRAL gear. Have a look!",
		asks = {
			{ ask = "What should I buy?", answer = "Start with a belt. It's the one piece every powerlifter wants first." },
			{ ask = "Do I need a singlet?", answer = "At meets, yes. Everyone lifts in one, so we lend you a plain one until you own yours." },
		},
	},
	{
		id = "BikeRider", name = "Pim", room = "Cardio", a = 6, d = 15.7, facing = "+d", machine = "Bike_3",
		staff = { outfit = "Jersey" },
		skin = rgb(141, 95, 65), looks = { hair = "15789807245", face = FACES.Woman },
		hello = "Can't... stop... two more minutes...",
		asks = {
			{ ask = "Cardio? In here?", answer = "It's so I can still breathe on my third deadlift." },
			{ ask = "Which one is best?", answer = "The treadmill. It plays a rhythm game on the big TV." },
		},
	},
	{
		id = "Curler", name = "Big Otis", room = "TrainingZone", a = -20.0, d = 16.4, facing = "+a", activity = "Curl",
		holds = {
			{ hand = "Right", item = "HexDumbbell", colourway = 3, at = CFrame.new(-0.2, -0.40, 0) * CFrame.Angles(0, math.rad(90), 0), shape = "Grip" },
			{ hand = "Left", item = "HexDumbbell", colourway = 3, at = CFrame.new(0.2, -0.40, 0) * CFrame.Angles(0, math.rad(90), 0), shape = "Grip" },
		},
		body = HEAVY, wears = geared(clothes("shorts", rgb(26, 26, 30), { style = "Tank", main = rgb(70, 74, 82) }, rgb(170, 40, 44)), {
			belt = { Outer = rgb(22, 22, 24), Lining = rgb(150, 30, 34), Stitch = rgb(236, 234, 228), Lever = rgb(190, 194, 200) },
			knees = { kind = "sleeve", colours = { Body = rgb(26, 26, 30), Stripes = rgb(170, 40, 44), Patch = rgb(236, 234, 228) } },
			wrists = { Body = rgb(170, 40, 44), Stripes = rgb(236, 234, 228), Tail = rgb(26, 26, 30) },
		}),
		skin = rgb(198, 145, 105), looks = { hats = "94950750251346", onFace = "81324103746983", face = FACES.Skeptic, fit = {
			["100852703510369"] = { move = Vector3.new(0, 0.02, 0.05), size = Vector3.new(0.93, 1, 0.95) }, -- beard
		} },
		hello = "Eleven... twelve... what's up?",
		asks = {
			{ ask = "Do curls help?", answer = "They hold your elbows together. And they look good." },
			{ ask = "How did you get so big?", answer = "I trained every day until my limit, then I ate. Your body grows with your lifts too." },
		},
	},
	{
		id = "SaunaGuest", name = "Bruno", room = "Sauna", a = 2.4, d = 19.0, facing = "-d", seat = 1.59, activity = "Sauna",
		body = HEAVY, wears = clothes("shorts", rgb(28, 100, 110), { style = "Tank", main = rgb(70, 74, 82) }),
		skin = rgb(234, 192, 160), looks = { hats = "134609440292416", onFace = "129917196677493", face = FACES.Chill, fit = {
			["91723115545797"] = { move = Vector3.new(0, 0.05, 0.1), size = Vector3.new(1, 1, 0.85) }, -- moustache
		} },
		hello = "Phew. Shut the door, you're letting the heat out.",
		asks = {
			{ ask = "How long have you been in?", answer = "Ten minutes. Or an hour. Hard to tell in here." },
			{ ask = "Why the sauna?", answer = "Heavy legs yesterday. The heat loosens them up." },
		},
	},
	{
		id = "ColdPlunger", name = "Sunny", room = "Recovery", a = -8.5, d = 21.0, facing = "-d", seat = 0.95, activity = "Plunge",
		work = { a = -8.5, d = 20.8, y = 3.08 },
		body = GymPeopleConfig.WomensBody, wears = { cut = "singlet", main = rgb(20, 150, 170), panel = rgb(250, 120, 90),
			piping = rgb(255, 236, 214) },
		skin = rgb(245, 214, 186), looks = { hair = "70889282730189", hats = "99922642462347", face = FACES.Glee },
		hello = "C-c-c-come on in. It's l-l-lovely.",
		asks = {
			{ ask = "Is it cold?", answer = "There's ice in it. What do you think?" },
			{ ask = "Why do that?", answer = "My coach said it makes me tough. I think he just likes watching." },
		},
	},
	{
		id = "Physio", name = "Noor", room = "Massage", a = 3.75, d = 15.6, facing = "+a", activity = "Massage",
		work = { a = 6.3, d = 15.6, y = 3.95 },
		staff = { outfit = "Scrubs" },
		skin = rgb(141, 95, 65), looks = { hair = "80591184422691", onFace = "78157301071689", face = FACES.Woman, fit = {
			["123128704154008"] = { move = Vector3.new(0, 0.1, -0.02), size = Vector3.new(0.92, 0.92, 0.95) }, -- glasses
		} },
		hello = "Hi! Give me a minute, these calves are like rocks.",
		asks = {
			{ ask = "Can you fix my back?", answer = "Keep it flat on your deadlifts and I won't have to." },
			{ ask = "Does that hurt?", answer = "They haven't said a word. That means yes." },
		},
	},
	{
		id = "MassageGuest", name = "Guest", room = "Massage", a = 6.5, d = 18.1, facing = "+d", lie = 3.34, activity = "Lie",
		body = LIGHT, wears = clothes("shorts", rgb(60, 64, 74), { style = "Tank", main = rgb(140, 60, 190) }),
		skin = rgb(198, 145, 105), looks = { hair = "9057554547" },
	},
	{
		id = "SpaDesk", name = "Wren", room = "SpaReception", a = -1.9, d = 26.0, facing = "-d", activity = "Fold",
		work = { a = -1.9, d = 23.6, y = 3.85 }, step = 0.5,
		lays = { item = "Towel", colourway = 3, a = -1.9, d = 23.6, y = 3.54, facing = "-d" },
		staff = { outfit = "SpaWrap" },
		skin = rgb(234, 192, 160), looks = { hair = "124295131273308", onFace = "100192799374806", face = FACES.Woman, fit = {
			["74977509926682"] = { move = Vector3.new(0.05, -0.03, 0.13), size = Vector3.new(1, 1, 1) }, -- flower
		} },
		hello = "Welcome to Recovery and Spa. Take a breath.",
		asks = {
			{ ask = "What's in here?", answer = "The sauna, the cold plunge and the massage room, all down this hallway." },
			{ ask = "Which one first?", answer = "Hot, then cold, then massage. You'll sleep like a baby." },
		},
	},
} :: { Person }

return GymPeopleConfig
