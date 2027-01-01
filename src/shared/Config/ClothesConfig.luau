--!strict
--[[
	ClothesConfig
	Shared / Config

	The lifter body and the plain basic clothes (GAME_DESIGN.md §38.5-38.6, user 2026-11-12).

	The body (GAME_DESIGN §38.7, the cartoon style, user 2026-11-12): every character gets one of the cartoon lifter
	bodies (Bodies: the six production builds of CartoonBodies_05 on the torso-tall skeleton; every animation re-made
	for it); the player keeps their own full-size head. Which build a lifter gets comes from their bodyweight and
	numbers (§38.1, LifterBuild); in Studio the workspace attribute "LifterBodyBuild" ("Skinny", "SkinnyFat", "Fat",
	"Fit", "Muscular", "BigBuff") picks one for a test. Live for everyone since 2026-11-16 (LiveEnabled); the workspace
	attribute "LifterBody" (true/false) overrides that in Studio.

	The clothes: one shirt, one bottom and one pair of shoes, in any of Colours. Every piece is a skinned mesh in the
	build's clothes model (Bodies[build].clothesAssetId, art/scripts/export_cartoon_08.py: the tee from
	build_cartoon_gear_07.py, the rest from build_cartoon_gear_05.py), named "<Item>__<Part>",
	worn over the body part <Part> and bending with it. Basic clothes are free (`free`); clothing stores come later (the
	save keeps a list of owned clothes for them).

	The gear toggle: gear ON wears the gear slots (WornGearConfig) and, when a singlet or suit is worn, takes the
	bottom off so the legs show; the shirt stays on, WHOLE, under it (user 2026-11-16: gear is an accessory worn over the
	clothes, it never removes or cuts anything under it; gear v6, art/scripts/build_cartoon_gear_06.py: the tee and the
	singlet are both built on the body's own mesh, stacked, so they bend together). One exception: under a bench shirt
	the shirt comes off (user 2026-11-29; the skin-tight bench shirt covers it whole and the shirt's cuffs came through it).
	Gear OFF wears the outfit alone.
]]

local ClothesConfig = {}

export type Body = {
	assetId: number,
	-- The Neck mark in the body's UpperTorso, where the player's head sits (art/exports/CartoonBody_<Build>_joints.json).
	neckMark: Vector3,
	-- Where the squat bar's centre rests, in the UpperTorso's own space (+Z is the back): on the upper back, whatever
	-- the hands do. The squat animation was made for the thinner block body, and each build's arms hang differently, so
	-- following the hands left the bar inside the back (gym) or floating above it (meet, muscular). Measured on the
	-- Blender meshes 2026-11-12: the back reaches 0.36 / 0.74 / 0.53 behind the chest's centre at the bar's height;
	-- plus the bar's radius 0.07, plus 0.07 for the shirt and the singlet over it (build_cartoon_gear_02.py layers: shirt 0.04, singlet 0.07).
	squatBarRest: number,
	-- The bench bar comes down to the chest but never into it: its centre stays at least this far in front of the
	-- UpperTorso's centre (-Z). Measured on the Blender meshes at each build's touch height 2026-11-12: the chest
	-- front is 0.31 / 0.46 / 0.45 in front; plus the bar's radius 0.07 (the heavy bar sank 0.16 into the chest), plus
	-- 0.07 for the shirt and singlet.
	benchBarClear: number,
	-- This build's clothes (materials.json "CartoonClothes14_<Build>", uploaded 2026-11-20: the tee's and the long
	-- sleeve's crew neck lowered so the neck shows, art/scripts/tee_neck_fix.py; was CartoonClothes12); 0 = not uploaded
	-- yet.
	clothesAssetId: number,
	-- Each hand's grip on the squat bar, from the bar's centre (studs; Character Animation Quality.md §4.1b): a
	-- little outside the shoulders, wide only on the big builds. For the game's per-build squat hold.
	squatGrip: number,
	-- The Root joint's height above the floor for this body (the Humanoid's HipHeight); nil = ClothesConfig.HipHeight.
	-- Only the coaches' bodies differ (their own skeletons).
	hipHeight: number?,
	-- The head's size (the Humanoid's HeadScale) on this body; nil = ClothesConfig.HeadScale (a player keeps their own).
	-- Only the coaches' big cartoon heads differ (CoachLookConfig).
	headScale: number?,
	-- The whole body (and everything shaped for it: its clothes, hand shapes, joints, hip height) stretched this much
	-- across (X), up (Y) and front to back (Z); nil = as modelled. Only the gym owner (user 2026-12-02: "make him way
	-- bigger and wider ... bigger than benchamin", without rebuilding him).
	bodyScale: Vector3?,
}

-- The production cartoon bodies (2026-11-15, materials.json "CartoonBody08_<Build>": CartoonBodies_05, the torso-tall
-- skeleton, arms x1.5, the OPEN hand as the body's own hand; since 2026-11-16 on the LONGER legs, knee 1.00 (was 1.178,
-- the 05 uploads); exported by art/scripts/export_cartoon_body_08.py, every number here from
-- art/exports/CartoonExport05.json). squatBarRest = the §4.1b bar centre behind the spine (0.51 / 0.52 /
-- 0.85 / 0.64 / 0.93 / 1.08) moved into the UpperTorso's own space (its centre isn't on the spine); benchBarClear = the
-- chest's front from the UpperTorso's centre + the bar's radius 0.07 + 0.07 for the tee and singlet. Replaced the
-- three block-skeleton fist bodies (Skinny 129935421578716, Heavy 86964380216834, Muscular 92735685532150).
ClothesConfig.Bodies = {
	Skinny = { assetId = 89940499075640, neckMark = Vector3.new(0, 1.0255, 0.0013), squatBarRest = 0.511,
		squatGrip = 1.55, benchBarClear = 0.581, clothesAssetId = 109818199363077 },
	SkinnyFat = { assetId = 119724826023810, neckMark = Vector3.new(0, 0.9993, 0.0838), squatBarRest = 0.604,
		squatGrip = 1.66, benchBarClear = 0.486, clothesAssetId = 83996803580290 },
	Fat = { assetId = 113520176766393, neckMark = Vector3.new(0, 0.9503, 0.179), squatBarRest = 1.029,
		squatGrip = 2.05, benchBarClear = 0.711, clothesAssetId = 124174207343029 },
	Fit = { assetId = 102399068343184, neckMark = Vector3.new(0, 0.9552, -0.0155), squatBarRest = 0.624,
		squatGrip = 1.87, benchBarClear = 0.69, clothesAssetId = 125949799228742 },
	Muscular = { assetId = 93479186515150, neckMark = Vector3.new(0, 0.8869, -0.0172), squatBarRest = 0.913,
		squatGrip = 2.17, benchBarClear = 0.754, clothesAssetId = 110811863806108 },
	BigBuff = { assetId = 127501040475668, neckMark = Vector3.new(0, 0.8354, -0.0047), squatBarRest = 1.075,
		squatGrip = 2.35, benchBarClear = 0.847, clothesAssetId = 113927749809120 },

	-- THE THREE LIFT COACHES' OWN BODIES (GAME_DESIGN §40.5; user 2026-11-23 descriptions, bodies approved 2026-11-24
	-- "They look right", clothes "Cloths look right"; CHARACTER_ART_DIRECTION.md §12): Coach Squatavious very short and
	-- very muscular, Coach Benchamin a huge top on thin legs, Coach Sumo lean with a short torso and long legs and arms.
	-- Each on his own skeleton, so his own HipHeight. materials.json "CoachBody01_<Coach>" / "CoachClothes01_<Coach>",
	-- every number from art/exports/CoachExport01.json (art/scripts/export_coach_01.py). Never a player's build
	-- (LifterBuild only picks the six above); figures ask for them by name (QuestConfig.Coaches[lift].body). They don't
	-- lift yet: squatGrip is the nearest lifter build's, the bar numbers are measured but unused.
	-- VERSION 02 (2026-12-01, user "They look good" then "Yes, put them in"; CHARACTER_ART_DIRECTION.md §13.2): the
	-- same approved bodies with the rebuilt garments (materials.json "CoachBody02_<Coach>" / "CoachClothes02_<Coach>",
	-- art/scripts/export_coach_02.py, every number from art/exports/CoachExport02.json), worn whole in fixed colours
	-- with a standard head, the user's faces and catalog hair (CoachLookConfig). The gym owner joins them. The clothes
	-- are "CoachClothes04_<Coach>": every garment CUT PER BODY PART like the players' clothes (dress() welds each piece
	-- rigidly to one part; the whole jacket on the torso left its sleeves behind when the arms rose), stiff pieces kept
	-- whole; the owner's, Benchamin's and Sumo's are CoachClothes06 (+ the CENTRAL print's UVs; Sumo's jacket sleeves
	-- parted from its sides below the armpit, its sides hanging less). The owner's and Sumo's are now CoachClothes08
	-- (2026-12-02): an upper-body garment is never welded to a leg, and sleeve corners only bend with the arm (the
	-- game bends these pieces by their weights: Sumo's sleeve insides stayed at his hips with the arms out); v06 were
	-- 82246177789184 / 117575382794613, v07 (welds fixed, weights not) 71362591172741 / 139061554632808. ALL FOUR are
	-- now CoachClothes09 (2026-12-02, user: "make sure they are not phasing through their close"): cloth close to the
	-- skin bends as the skin does, elbow sleeves / knee sleeves / socks are two overlapping halves (export_coach_02.py
	-- follow_skin, JOINT_SPLIT; art/scripts/check_coach_clipping_02.py). Before: owner 08 103402003071294,
	-- Squatavious 04 93986904608636, Benchamin 06 114919254023811, Sumo 08 89605567320677. (Uncut
	-- CoachClothes02 / 03 uploads are unused.) (Version 01:
	-- bodies 94688113139502 / 82139846461954 / 139907082755699, clothes 70373891178480 / 137430095064056 /
	-- 96887330165432.)
	CoachOwner = { assetId = 133668268714982, neckMark = Vector3.new(0, 0.9277, 0.0363), squatBarRest = 1.003,
		squatGrip = 2.35, benchBarClear = 1.003, clothesAssetId = 95726114631985, hipHeight = 1.832, headScale = 1.36,
		-- (user 2026-12-02: "way bigger and wider", bigger than Benchamin: 6.1 -> ~7.9 studs tall, the chest 3.4 -> 4.7
		-- across; Benchamin is 7.2 tall, 2.7 across. hipHeight is scaled with it. The head grows a little less:
		-- CoachLookConfig headScale.)
		bodyScale = Vector3.new(1.4, 1.3, 1.3) },
	CoachSquatavious = { assetId = 77790646344302, neckMark = Vector3.new(0, 0.5271, -0.0179), squatBarRest = 0.781,
		squatGrip = 2.17, benchBarClear = 0.781, clothesAssetId = 123783652998373, hipHeight = 1.192, headScale = 1.30 },
	CoachBenchamin = { assetId = 137863227842147, neckMark = Vector3.new(0, 0.8659, 0.0376), squatBarRest = 0.801,
		squatGrip = 2.35, benchBarClear = 0.801, clothesAssetId = 79905510516095, hipHeight = 2.0, headScale = 1.30 },
	CoachSumo = { assetId = 127984965365845, neckMark = Vector3.new(0, 0.5252, -0.0068), squatBarRest = 0.635,
		squatGrip = 1.87, benchBarClear = 0.635, clothesAssetId = 123501552447325, hipHeight = 2.902, headScale = 1.15 },
} :: { [string]: Body }
ClothesConfig.DefaultBuild = "Skinny"
ClothesConfig.StudioBuildAttribute = "LifterBodyBuild"

-- The clothes are remade for the cartoon bodies (one model per build, Bodies[build].clothesAssetId); shown once uploaded.
-- (The realistic body's clothes, 122615782726867, are no longer used.)
ClothesConfig.ClothesShown = true

-- On in the live game: the user watched a full meet in Studio and approved going live (2026-11-16: "lets just go live",
-- skipping the phone test).
ClothesConfig.LiveEnabled = true
ClothesConfig.StudioEnabled = true
ClothesConfig.StudioAttribute = "LifterBody"

-- The Root joint's height above the floor: the torso-tall skeleton keeps the R15 block rig's legs (GAME_DESIGN §38.2,
-- user 2026-11-13: HipHeight 2.0, the root node at 3.0; every animation re-made on that rig), and the player's head at
-- its own size. (2.4 was the taller rig's, before.)
ClothesConfig.HipHeight = 2.0
ClothesConfig.HeadScale = 1.0

-- LIVE MUSCLE BODY (user 2026-12-05: "Live growth"; server/Economy/MuscleBody): the approved section-style body,
-- built for the lifter's own squat / deadlift / bench levels instead of the build's fixed body. TEST ONLY for now: off
-- in the live game; in Studio the workspace attribute MuscleBodyAttribute (true) turns it on, and MuscleStatsAttribute
-- (a Vector3: squat, deadlift, bench, each 0..1) picks the levels for a test. A lift's level is its Competition Number
-- over the class's Progression Reference (LifterBuild.liftProximity) divided by MuscleFullAtPP, capped at 1.
-- Its size comes from the weight class (user 2026-12-06 "Taller + wider", GAME_DESIGN §38.2: 59 kg x1, 120 kg x1.12
-- tall and x1.35 wide; MuscleBody.classSize); in Studio MuscleClassAttribute (a number: 53, 59, 66 ... 120) picks one.
-- 2026-12-07 (GAME_DESIGN §38.2): the 53 kg starter is x0.898 of the 59 kg body in every direction, and the body's
-- thickness grows with the class, from the lean 59 kg body to the big 120 kg body (MuscleBody.thickness).
-- The character carries MuscleClassAttribute too. Its hands are fists; the hand shapes come with the body.
-- Still to do before it can go live: the lift animations re-made on its skeleton for every class (in progress), clothes
-- and gear fitted to it (none are put on it yet), the equipment sizes.
-- ON FOR EVERYONE since 2026-12-11 (user: "publish the new bodies ... I want to test sumo on the new bodies. You can
-- publish without fully refitting everything"). All gear is fitted to it (MuscleWear); since 2026-12-22 so are the plain
-- clothes below: T-shirt, long sleeve, tank top, joggers and sneakers (built in code per body, no uploads).
ClothesConfig.MuscleLiveEnabled = true
-- (2026-12-08, user: "The new bar and plates replace the old bar and plates entirely") Barbell_02's shaft is 0.10 in
-- radius, Barbell_01's was 0.07. The cartoon bodies' bar spots below (squatBarRest, benchBarClear) were measured for
-- the thinner bar: the client moves the bar this much further off the back and the chest (StationPoseAnimator.barSpot).
ClothesConfig.BarThicker = 0.03
ClothesConfig.MuscleBodyAttribute = "LifterMuscleBody"
ClothesConfig.MuscleStatsAttribute = "LifterMuscleStats"
ClothesConfig.MuscleClassAttribute = "LifterMuscleClass"
ClothesConfig.MuscleFullAtPP = 1.0

-- Folder in the character holding the clothes (rebuilt whenever the outfit or the gear toggle changes).
ClothesConfig.FolderName = "Outfit"
-- A MUSCLE BODY IS NEVER SEEN HALF DRESSED (user 2026-12-22, on a test picture of a bare body with red scraps at the
-- hips: "make sure that does NOT ever happen"). A new outfit's pieces reach a player's screen a moment before they
-- can be drawn (0.1 to 0.55 s in Studio, the first time a garment is made), so:
--   * the clothes being replaced stay on the body under OldFolderName for a few seconds (server: MuscleWear);
--   * each player's own game shows the new outfit, and takes the old one out of sight, in the same frame, once the new
--     one can be drawn (client: World/MuscleWearGate, which finds the outfits by OutfitTag);
--   * a body with no clothes on yet (just spawned, just grown) carries BareAttribute = true and FigureTag, and is
--     kept out of sight until its first outfit is drawn.
ClothesConfig.OldFolderName = "OutfitOld"
-- On an outfit: the names of all its garments, so a screen knows when they have ALL come (they are sent piece by piece, and an outfit
-- of which only the wraps had come was taken for a whole one: "some npcs spawned with no cloths", user 2026-12-30).
ClothesConfig.PiecesAttribute = "Pieces"
-- A dressed body's light twin for far away (server Economy/FarBody makes it, client World/FarBodies shows it).
ClothesConfig.FarBodyName = "FarBody"
ClothesConfig.FarBodyTag = "FarBody"
-- The collision group of everything that looks like a person but must never be in anyone's way: it touches nothing (made on the
-- server, Meet/MeetFigures.makeGhost). CanCollide alone is not enough: a Humanoid makes its torso solid again.
ClothesConfig.GhostGroup = "MeetFigures"
ClothesConfig.FarBodyKeeps = "Keeps" -- (on the twin: the names of the pieces that stay themselves)
ClothesConfig.FarBodyNumber = "Number"
-- What a player's game sends in place of a garment's name when it is the body itself that it has lost (client MuscleWearGate).
ClothesConfig.BodyLost = "Body" -- (each one's own: a copy of somebody carries the same)
-- Clothes a player's lifter will need at one exact moment (Brunhild's plain singlet when she misses) are sent to the players'
-- games long before it, in a folder of this name in ReplicatedStorage, one child per player (named by UserId): a piece that is
-- lost on the way is found and made again before anybody waits for it (server MuscleWear.sendAhead, client MuscleWearGate).
ClothesConfig.AheadFolderName = "WearAhead"
ClothesConfig.OutfitTag = "MuscleWearOutfit"
ClothesConfig.FigureTag = "MuscleWearFigure"
ClothesConfig.WholeOutfitAttribute = "WholeOutfit" -- true on a suit made in one piece with the body left out under it (server MuscleOutfit)
ClothesConfig.BareAttribute = "MuscleWearBare"
-- Who a new player sees first (the Gym Owner, the staff of the dream's platform): on a figure, or on the folder a platform's staff
-- goes in. The server makes their bodies and clothes along with the players' own, before anybody else's (MuscleBody.rush): made in
-- turn with the forty others of a fresh server, they kept a new player on the loading screen for most of a minute (2026-12-28).
ClothesConfig.FirstAttribute = "DressFirst"
-- On a piece MuscleWearGate keeps out of sight on this screen: the Transparency it goes back to. Whoever changes such a
-- piece meanwhile (HandShapeAnimator) changes this instead.
ClothesConfig.HiddenWasAttribute = "MuscleWearWas"
-- Marks a character that has the lifter body.
ClothesConfig.BodyAttribute = "LifterBody"

ClothesConfig.Kinds = { "Shirt", "Bottom", "Shoes" }
ClothesConfig.KindLabels = { Shirt = "SHIRT", Bottom = "SHORTS / PANTS", Shoes = "SHOES" } :: { [string]: string }

export type Item = {
	id: string,
	kind: string,
	label: string,
	free: boolean,
	-- Pieces of the item that keep their own colour (a sneaker's sole), by piece prefix.
	fixed: { [string]: Color3 }?,
	-- "Nothing worn" as a choice of its kind (the shirt: GAME_DESIGN §38.8, a player may go without one).
	none: boolean?,
}

local WHITE = Color3.fromRGB(238, 238, 234)

ClothesConfig.Items = {
	-- The thick white cuffs, the doubled white waistband and its drawstrings stay white (References/Body Study.md).
	{ id = "Tee", kind = "Shirt", label = "T-SHIRT", free = true, fixed = { TeeWhite = WHITE } },
	{ id = "LongSleeve", kind = "Shirt", label = "LONG SLEEVE", free = true, fixed = { LongSleeveWhite = WHITE } },
	{ id = "Tank", kind = "Shirt", label = "TANK TOP", free = true },
	-- (2026-12-22: the plain shirts are drawn on the muscle body now, so going without one has to be a choice)
	{ id = "NoShirt", kind = "Shirt", label = "NO SHIRT", free = true, none = true },
	{ id = "Shorts", kind = "Bottom", label = "SHORTS", free = true, fixed = { ShortsWhite = WHITE } },
	{ id = "Joggers", kind = "Bottom", label = "JOGGERS", free = true, fixed = { JoggersWhite = WHITE } },
	{ id = "Sneakers", kind = "Shoes", label = "SNEAKERS", free = true,
		fixed = { SneakersSole = Color3.fromRGB(236, 234, 228) } },
} :: { Item }

export type Colour = { id: string, label: string, colour: Color3 }

-- Plain colours, many of them (user: props in many colours, never just red and black).
ClothesConfig.Colours = {
	{ id = "Black", label = "BLACK", colour = Color3.fromRGB(24, 24, 27) },
	{ id = "Charcoal", label = "CHARCOAL", colour = Color3.fromRGB(58, 60, 66) },
	{ id = "Grey", label = "GREY", colour = Color3.fromRGB(128, 131, 138) },
	{ id = "White", label = "WHITE", colour = Color3.fromRGB(232, 232, 228) },
	{ id = "Sand", label = "SAND", colour = Color3.fromRGB(196, 176, 140) },
	{ id = "Navy", label = "NAVY", colour = Color3.fromRGB(28, 40, 78) },
	{ id = "Royal", label = "ROYAL BLUE", colour = Color3.fromRGB(36, 84, 190) },
	{ id = "Sky", label = "SKY BLUE", colour = Color3.fromRGB(110, 170, 225) },
	{ id = "Teal", label = "TEAL", colour = Color3.fromRGB(24, 128, 128) },
	{ id = "Forest", label = "FOREST GREEN", colour = Color3.fromRGB(34, 86, 50) },
	{ id = "Olive", label = "OLIVE", colour = Color3.fromRGB(104, 106, 58) },
	{ id = "Red", label = "RED", colour = Color3.fromRGB(196, 36, 36) },
	{ id = "Maroon", label = "MAROON", colour = Color3.fromRGB(110, 26, 36) },
	{ id = "Orange", label = "ORANGE", colour = Color3.fromRGB(226, 112, 32) },
	{ id = "Yellow", label = "YELLOW", colour = Color3.fromRGB(236, 196, 48) },
	{ id = "Pink", label = "PINK", colour = Color3.fromRGB(226, 120, 160) },
	{ id = "Purple", label = "PURPLE", colour = Color3.fromRGB(96, 58, 150) },
} :: { Colour }

export type Choice = { item: string, colour: string }

-- What a new lifter wears (and what a broken save falls back to).
ClothesConfig.Default = {
	Shirt = { item = "Tee", colour = "Grey" },
	Bottom = { item = "Shorts", colour = "Black" },
	Shoes = { item = "Sneakers", colour = "White" },
} :: { [string]: Choice }

local itemsById: { [string]: Item } = {}
for _, item in ipairs(ClothesConfig.Items) do
	itemsById[item.id] = item
end
local coloursById: { [string]: Colour } = {}
for _, colour in ipairs(ClothesConfig.Colours) do
	coloursById[colour.id] = colour
end

function ClothesConfig.item(id: any): Item?
	return if typeof(id) == "string" then itemsById[id] else nil
end

function ClothesConfig.colour(id: any): Colour?
	return if typeof(id) == "string" then coloursById[id] else nil
end

function ClothesConfig.isKind(kind: any): boolean
	return kind == "Shirt" or kind == "Bottom" or kind == "Shoes"
end

-- Every item of one kind, in the menu's order.
function ClothesConfig.itemsOf(kind: string): { Item }
	local list = {}
	for _, item in ipairs(ClothesConfig.Items) do
		if item.kind == kind then
			table.insert(list, item)
		end
	end
	return list
end

return ClothesConfig
