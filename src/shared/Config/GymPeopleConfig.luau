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
	door's wall, `facing` "+a", "-a", "+d" (away from the door) or "-d". Outside the gym's rooms: Places.

	NOBODY CROWDED, EVERYBODY BUSY (user 2026-12-26: "just dont have them overlapping ... fill in rooms with stuff that the npcs
	can be doing, like how sun wukong is eating"): one person (or one group) to a place, clear of the coaches' spots, each
	doing something of their own with real things. Empty rooms, W Chews, the plaza and the meets' waiting rooms may have some.

	PERFORMANCE: a new body costs a few seconds and about 25 MB on the server, so they share FOUR: the staff's (the
	referees' too), the women's, a light and a heavy member's. An outfit is one mesh of at most 20,000 triangles.
]]

-- `item`: a room prop, or (with `scale`) one of WornPropConfig's.
export type Hold = { hand: string, item: string, colourway: number, at: CFrame, shape: string?, size: Vector3?, scale: number?,
	part: string? } -- (`part`: carried by this part of the body, not a hand)
export type Person = {
	id: string,
	away: boolean?, -- not in the gym for now (kept, not built)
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
	float: number?, -- in the air, this much higher than standing (his cloud)
	step: number?, -- a low wooden step they stand on, this high (short people behind a tall desk)
	-- a thing on the table (or, with `scale`, one of WornPropConfig's standing in the room)
	-- (`solid`: players walk round it, a block this big on its foot)
	lays: { { item: string, colourway: number?, a: number, d: number, y: number, facing: string, scale: number?, solid: Vector3? } }?,
	staff: { outfit: string, colours: { [string]: Color3 }?, props: { string }? }?, -- a staff outfit, else `wears` on `body`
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

local CampusConfig = require(script.Parent:WaitForChild("CampusConfig"))
local KitchenConfig = require(script.Parent:WaitForChild("KitchenConfig"))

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
	Jersey = GymPeopleConfig.WomensBody, QueenDress = GymPeopleConfig.WomensBody,
} :: { [string]: { classKg: number, level: number } }
-- What a staff outfit covers. The upper arms too: it carries the bare arm below its sleeves itself, in the wearer's skin
-- (art/scripts/add_arm_skin.py), so no shoulder comes through the polo when an arm reaches out.
GymPeopleConfig.StaffHides = { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
	"LeftFoot", "RightFoot" }
-- Sleeveless ones leave the body's own arms and chest on show (nothing is cut out where the arm goes in).
GymPeopleConfig.BareArms = {
	KingJacket = { "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" },
} :: { [string]: { string } }
-- Outfits with sleeves down to the wrist cover the lower arms too (a bent elbow would show skin through the cloth).
GymPeopleConfig.LongSleeves = { Shinobi = true, TrackJacket = true, Hoodie = true, Varsity = true } :: { [string]: boolean }

local rgb = Color3.fromRGB
local LIGHT, HEAVY = { classKg = 66, level = 0.25 }, { classKg = 105, level = 0.75 }

-- Roblox's own classic faces.
local FACES = { Woman = "rbxassetid://83022608", Man = "rbxassetid://83017053", Chill = "rbxassetid://7074749",
	Yawn = "rbxassetid://161124757", Skeptic = "rbxassetid://31117192", Glee = "rbxassetid://7074712",
	Freckles = "rbxassetid://12145059", Smile = "rbxassetid://144080495", Hmm = "rbxassetid://7076053" }

local function clothes(cut: string, bottom: Color3, top: { style: string, main: Color3 }?, shoe: Color3?): any
	local function shade(c: Color3): Color3
		return c:Lerp(if c.R + c.G + c.B > 1.5 then Color3.new() else Color3.new(1, 1, 1), 0.18)
	end
	return {
		cut = cut, main = bottom, panel = bottom, piping = shade(bottom),
		top = if top then { style = top.style, main = top.main, trim = shade(top.main) } else nil,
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

-- Places outside the gym's rooms: `at` = the floor there, `inward` = the way "+d" goes. `label` for the QUESTS menu, `where` for
-- the admin panel. Whoever is there is always sent to every player (GymPeople), so the QUESTS menu can show their face.
local beach = CampusConfig.StrongmanBeach
local beachOut = Vector3.new(math.sin(math.rad(beach.angle)), 0, math.cos(math.rad(beach.angle)))
local beachAt = CampusConfig.Ring.centre + beachOut * beach.radius
beachAt = Vector3.new(beachAt.X, CampusConfig.Ground.heights.sand, beachAt.Z)

GymPeopleConfig.Places = {
	WChews = { at = (KitchenConfig.HallOrigin * KitchenConfig.planSpot(0, -100)).Position, inward = Vector3.zAxis, label = "W CHEWS", where = "W Chews, at a table" },
	-- (the glass hall in the middle of the park, CommunityCentreConfig: the middle of its atrium, facing the doors)
	Plaza = { at = Vector3.new(0, 0.18, -191), inward = -Vector3.zAxis, label = "THE PLAZA", where = "Inside the plaza" },
	-- (the strongman bay: `a` across, `d` toward the sea, as in CampusConfig.StrongmanBeach.equipment)
	StrongmanBeach = { at = beachAt, inward = beachOut, label = "STRONGMAN BEACH", where = "Strongman beach, at the atlas stones" },
} :: { [string]: { at: Vector3, inward: Vector3, label: string, where: string } }

GymPeopleConfig.People = {
	{
		id = "FrontDesk", name = "Riley", room = "Lobby", a = 40.7, d = 20, facing = "-a", activity = "Desk",
		work = { a = 39.15, d = 20, y = 3.02 }, step = 0.75,
		staff = { outfit = "TrackJacket" }, skin = rgb(198, 145, 105), looks = { hair = "87331305394068", hats = "101352268122936", face = FACES.Woman },
		hello = "Welcome to ELITE PREP GYM! Need a hand finding something?",
		asks = {
			{ ask = "Where do I train?", answer = "Go through the gates. The racks are straight ahead: squat, bench and deadlift." },
			{ ask = "I'm lost.", answer = "Go see the Gym Owner. His office is in the main hall, on the left. Ask him anything." },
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
		lays = { { item = "Towel", colourway = 1, a = 7.2, d = 10.0, y = 3.84, facing = "-d" } },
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
		lays = { { item = "Towel", colourway = 3, a = -1.9, d = 23.6, y = 3.54, facing = "-d" } },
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
	{
		-- In the Media Room, at the microphone (user 2026-12-26: "start filling in rooms with stuff that the npcs can be doing").
		id = "Podcaster", name = "Milo", room = "MediaRoom", a = -8.5, d = 14, facing = "-a", seat = 1.9, activity = "Record",
		work = { a = -10.9, d = 14, y = 3.06 },
		body = LIGHT, wears = clothes("joggers", rgb(52, 58, 74), { style = "LongSleeve", main = rgb(226, 142, 44) }, rgb(240, 240, 236)),
		skin = rgb(212, 158, 116), looks = { hair = "98588731108499", hats = "8465473385", face = FACES.Smile },
		hello = "And we're back on CENTRAL RADIO! Oh hey, a guest! Say something, it's live!",
		asks = {
			{ ask = "What's the show about?", answer = "Lifting. Every day. Yesterday was two hours on where to put your thumbs." },
			{ ask = "How many listeners?", answer = "Four! And one of them is not my mum!" },
		},
	},
	{
		-- In the Classroom, learning the rules before her first meet.
		id = "Student", name = "Tess", room = "Classroom", a = -8, d = 7.6, facing = "+d", seat = 1.92, activity = "Study",
		work = { a = -8, d = 8.95, y = 2.98 },
		holds = { { hand = "Right", item = "Pencil", scale = 0.8, at = CFrame.new(-0.13, -0.30, -0.10) * CFrame.Angles(math.rad(14), 0, math.rad(-12)) } },
		lays = { { item = "Notebook", a = -7.8, d = 9.0, y = 2.97, facing = "+d", scale = 0.95 } },
		body = GymPeopleConfig.WomensBody, wears = clothes("joggers", rgb(76, 62, 120), { style = "Tank", main = rgb(172, 220, 196) }, rgb(250, 214, 120)),
		skin = rgb(120, 80, 54), looks = { hair = "11191070577", face = FACES.Woman },
		hello = "Shh... red light for depth... red light for depth... Sorry! My first meet is on Saturday.",
		asks = {
			{ ask = "What are you learning?", answer = "The commands. On bench it's start, press, rack. If I rush one, the lift doesn't count." },
			{ ask = "Are you nervous?", answer = "I wrote it all down twice. So only a little. ...Three times. I wrote it down three times." },
		},
	},
	{
		-- The first anime set's own person: RYO TACHI (Ichigo). Orange spiky hair, black robe, white sash, his mask and blade.
		id = "Ryo", name = "Ryo Tachi", room = "SpareRoom", a = -3.0, d = 14, facing = "+a", activity = "StrawCut",
		work = { a = 1.6, d = 14, y = 3.36 },
		holds = { { hand = "Right", item = "GreatBlade", scale = 0.88, shape = "Grip", at = CFrame.new(-0.16, -0.17, 0)
			* CFrame.Angles(math.rad(-120), 0, 0) * CFrame.Angles(0, math.rad(90), 0) * CFrame.new(0, 1.892, 0) } },
		lays = {
			{ item = "StrawStand", a = 1.6, d = 14, y = 0.09, facing = "+a", scale = 0.85, solid = Vector3.new(1.4, 4.6, 1.4) },
			{ item = "StrawTop", a = 1.6, d = 14, y = 0.09, facing = "+a", scale = 0.85 },
			{ item = "BladeRack", a = 0, d = 28.6, y = 0, facing = "-d", scale = 1.35, solid = Vector3.new(6, 4.4, 1.6) },
		},
		body = { classKg = 83, level = 0.6 }, wears = geared(clothes("joggers", rgb(16, 16, 19)), {
			shoes = { Upper = rgb(238, 236, 230), Trim = rgb(214, 212, 206), Sole = rgb(196, 160, 104) },
			coat = { main = rgb(34, 34, 40), lining = rgb(58, 56, 64), rope = rgb(238, 236, 230), cut = "Robe" },
			props = { "SpikyHair", "HalfMask" }, -- (his blade is in his hands: holds)
		}),
		skin = rgb(240, 200, 165), looks = { face = "rbxassetid://91487707182065" },
		hello = "You lift like someone's watching. Good. I am.",
		asks = {
			{ ask = "Why the mask?", answer = "It only comes out when a weight won't move the normal way." },
			{ ask = "Is that sword real?", answer = "Ask the straw. Stand behind me, not in front." },
		},
	},
	{
		-- The Gold Gale set's own person: HARUKI SENPU (Naruto). Messy golden hair, a headband with a steel plate, orange and
		-- black. He trains with two copies of himself, and one of them always overdoes it (References/Haruki Senpu (Naruto) Study.md).
		id = "Senpu", name = "Haruki Senpu", room = "WarmUp", a = 14, d = 11.5, facing = "+a", activity = "Copies",
		work = { a = 15.95, d = 11.5, y = 3.75 }, lays = { { item = "PunchPost", a = 16.36, d = 11.5, y = 0, facing = "-a", scale = 1, solid = Vector3.new(1.2, 5, 1.2) } },
		staff = { outfit = "Shinobi", props = { "WhirlHair", "WhirlBand" } },
		skin = rgb(236, 188, 146), looks = { face = "rbxassetid://87875270747730" },
		hello = "Hey! You're the one everybody's talking about! I'm Haruki! The guy next to me is also Haruki!",
		asks = {
			{ ask = "Are those your brothers?", answer = "Nope! All me! The left one's lazy and the right one eats my lunch!" },
			{ ask = "How do you get stronger?", answer = "I miss a lift. Then I do it again. And again. That's it, that's the whole secret!" },
		},
	},
	{
		id = "SenpuCopyA", name = "Haruki", room = "WarmUp", a = 14, d = 5.5, facing = "+a", activity = "CopyLazy",
		work = { a = 15.95, d = 5.5, y = 3.75 }, lays = { { item = "PunchPost", a = 16.36, d = 5.5, y = 0, facing = "-a", scale = 1, solid = Vector3.new(1.2, 5, 1.2) } },
		staff = { outfit = "Shinobi", props = { "WhirlHair", "WhirlBand" } },
		skin = rgb(236, 188, 146), looks = { face = "rbxassetid://87875270747730" },
	},
	{
		id = "SenpuCopyB", name = "Haruki", room = "WarmUp", a = 14, d = 17.5, facing = "+a", activity = "CopyKeen",
		work = { a = 15.95, d = 17.5, y = 3.75 }, lays = { { item = "PunchPost", a = 16.36, d = 17.5, y = 0, facing = "-a", scale = 1, solid = Vector3.new(1.2, 5, 1.2) } },
		staff = { outfit = "Shinobi", props = { "WhirlHair", "WhirlBand" } },
		skin = rgb(236, 188, 146), looks = { face = "rbxassetid://87875270747730" },
	},
	{
		-- The King's set's own person: SUN WUKONG (Goku). Silver mane, gold circlet, a monkey's tail, crimson and jade. He
		-- is on his cloud, pulled up to a table of W Chews where two chairs were (wchews_layout.py leaves them out), with his empty
		-- bowls towering on the cloth ("make wukong be at a table not just floating at a random spot", user 2026-12-26; user 2026-12-26: "he shoundt have all
		-- those bowls at a cafe"; References/Sun Wukong Study.md).
		id = "Wukong", name = "Sun Wukong", room = "WChews", a = 24, d = 9.95, facing = "-d", float = 1.55, activity = "CloudFeast",
		work = { a = 24, d = 5, y = 4.6 },
		holds = {
			{ hand = "Right", item = "KingPeach", scale = 1.1, at = CFrame.new(-0.40, -0.14, -0.04) * CFrame.Angles(0, 0, math.rad(90)) },
			{ hand = "", part = "LowerTorso", item = "KingCloud", scale = 1.35,
				at = CFrame.new(0, 0.55, -1.02) * CFrame.Angles(math.rad(90), 0, 0) * CFrame.Angles(0, math.pi, 0) },
		},
		lays = {
			{ item = "BowlTower", a = 22.2, d = 3.2, y = 3.40, facing = "-d", scale = 1.1 },
			{ item = "BowlTower", a = 25.8, d = 2.9, y = 3.40, facing = "+a", scale = 1.3 },
			{ item = "BowlTower", a = 26.0, d = 5.2, y = 3.40, facing = "-a", scale = 0.8 },
		},
		staff = { outfit = "KingJacket", props = { "MonkeyHair", "GoldCirclet", "MonkeyTail" } },
		skin = rgb(228, 178, 136), looks = { face = "rbxassetid://103395922411097" },
		hello = "Ha! You smell like chalk! Sit, sit! You gonna finish that? ...Kidding. I already ate yours.",
		asks = {
			{ ask = "Is that a real cloud?", answer = "Best seat in the house! She only carries people who aren't scared of heavy things." },
			{ ask = "Who's the strongest here?", answer = "Me! Then you, maybe. That's why I came. I get so bored when nobody can keep up!" },
		},
	},
	{
		-- The Warrior Queen set's own person: BRUNHILD, the queen of the old poem. A wine red training dress, a golden braid, her own
		-- crown. On the strongman beach, at the end of the row of atlas stones (user 2026-12-28): she lifts the stone twelve men could
		-- not carry off the sand and over her head, holds it on one hand, and is bored (References/Brunhild Study.md; GymPeopleMoves).
		id = "Brunhild", name = "Brunhild", room = "StrongmanBeach", a = -23, d = 17, facing = "-d", activity = "QueenStone",
		lays = {
			{ item = "QueenStone", a = -23, d = 15.05, y = 1.26, facing = "-d", scale = 0.55, solid = Vector3.new(2.2, 2.4, 2.2) },
		},
		staff = { outfit = "QueenDress", props = { "QueenBraid", "QueenLocks", "QueenCrown" } },
		skin = rgb(244, 204, 172), looks = { face = "rbxassetid://81121387532522" },
		hello = "This? Twelve men carried it in. It took them the whole morning. ...Is there anyone here who is not boring?",
		asks = {
			{ ask = "Isn't that heavy?", answer = "It was, once. Then I picked it up every day. You should try it. Start with a small one." },
			{ ask = "Are you a real queen?", answer = "I had a castle with fire all round it. Now I have a gym bag. I like the gym bag better." },
		},
	},
	{
		-- The Last Ferry set's own person (References/Last Ferry Set Design.md): his four steps pay the whole set
		-- (GymQuestConfig.Lines). His oar, lantern and mask are the set's own models.
		id = "Halden", away = true, name = "Halden Reed", room = "Lounge", a = 11.6, d = 11.5, facing = "-a", activity = "Lantern",
		holds = { { hand = "Left", item = "Lantern", colourway = 1, scale = 0.72,
			at = CFrame.new(0.16, -0.17, 0) * CFrame.Angles(0, 0, math.rad(90)), shape = "Grip" } },
		body = HEAVY, wears = geared(clothes("joggers", rgb(58, 46, 38), { style = "LongSleeve", main = rgb(222, 210, 182) }, rgb(52, 38, 28)), {
			belt = { Outer = rgb(66, 48, 36), Lining = rgb(255, 186, 84), Stitch = rgb(66, 48, 36), Lever = rgb(150, 152, 158) },
			wrists = { Body = rgb(110, 84, 56), Stripes = rgb(110, 84, 56), Tail = rgb(110, 84, 56) },
			coat = { main = rgb(38, 86, 78), lining = rgb(206, 184, 138), rope = rgb(110, 84, 56), skin = "Ferry" },
			props = { "BoundOar", "OtterMask", "FerryToken" }, skins = { Belt = "Ferry", Wrists = "Ferry" },
		}),
		skin = rgb(86, 56, 38), looks = { hair = "15930274084", onFace = "137676723163609", face = FACES.Chill },
		hello = "Last boat goes when you're finished. So finish.",
		asks = {
			{ ask = "What boat?", answer = "The last one. It crosses at night, whatever the weather. I have never left anybody on the bank." },
			{ ask = "Why the oar?", answer = "I rowed for thirty years. A barbell is only an oar that stays still." },
		},
	},
	{
		-- The Full Volume set's own person (References/Full Volume Set Design.md): a drummer who beats time for the riders.
		-- (`away`: out of the public game for now, user 2026-12-28; his set stays for whoever owns it)
		id = "Rorik", away = true, name = "Rorik Drumm", room = "Cardio", a = 4.2, d = 9.0, facing = "-a", activity = "Drum",
		lays = { { item = "RopeDrum", a = 1.35, d = 9.0, y = 0, facing = "-a", scale = 1.2 } },
		holds = {
			{ hand = "Right", item = "DrumStick", colourway = 1, scale = 0.85, at = CFrame.new(-0.16, -0.17, 0) * CFrame.Angles(math.rad(-127), 0, 0), shape = "Grip" },
			{ hand = "Left", item = "DrumStick", colourway = 1, scale = 0.85, at = CFrame.new(0.16, -0.17, 0) * CFrame.Angles(math.rad(-127), 0, 0), shape = "Grip" },
		},
		body = HEAVY, wears = geared(clothes("joggers", rgb(44, 34, 50), { style = "Tank", main = rgb(232, 214, 178) }, rgb(206, 150, 58)), {
			belt = { Outer = rgb(196, 40, 118), Lining = rgb(232, 214, 178), Stitch = rgb(196, 40, 118), Lever = rgb(206, 150, 58) },
			wrists = { Body = rgb(206, 150, 58), Stripes = rgb(206, 150, 58), Tail = rgb(206, 150, 58) },
			coat = { main = rgb(74, 32, 82), lining = rgb(232, 214, 178), rope = rgb(206, 150, 58), skin = "Drum", cut = "Major" },
			props = { "BigBeater", "EarCup", "DrumKey" }, skins = { Belt = "Drum", Wrists = "Drum" },
		}),
		skin = rgb(212, 158, 116), looks = { hair = "295453051", face = FACES.Glee },
		hello = "You pedal like a dripping tap! Sit! I'll count, you suffer!",
		asks = {
			{ ask = "Do you ever stop?", answer = "I stopped once. For a whole afternoon. Terrible afternoon." },
			{ ask = "Why the ear defenders?", answer = "Have you HEARD me?" },
		},
	},
} :: { Person }

return GymPeopleConfig
