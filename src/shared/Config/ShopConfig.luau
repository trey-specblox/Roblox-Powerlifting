--!strict
--[[
	ShopConfig
	Shared / Config

	The gear's looks (GAME_DESIGN.md §35.12): what a crate piece can look like, and what
	anyone who bought an item before crates still owns. NOTHING HERE IS FOR SALE any more
	(user 2026-11-06: gear is unlocked through crates only), so `price` is only a record
	of what an item cost. APPEARANCE ONLY: stats are on crate gear (GearStatsConfig).

	Each item is one of the Shop's Blender gear models (ServerStorage.
	PropTemplates.ShopGear_01, every logo says CENTRAL) in its own colours:
	`colours` maps a part of the model ("<Model>_<Part>", e.g. LeverBelt_Outer)
	to its colour. Parts not listed keep the model's own colour.

		LeverBelt         Outer, Lining, Stitch, Lever, Text
		KneeSleeve        Body, Stripes, Patch
		WristWrap         Body, Tail, Stripes, Text
		MannequinSinglet  Black (the body), Red (side panels), Trim, Patch,
		                  Shorts, ShortsRed (the stand and form stay)

	A new look is one more line; an item's `id` is saved in players' inventories, so
	never rename or reuse one.

	The rare suits and knee wraps (GAME_DESIGN §35.12) are worn in a slot of their own category's, on their own worn
	model, in the rough canvas, with a preview GearService builds from that model:

		WornSquatSuit, WornDeadliftSuit  Body, Panel, Trim, Stitch, Label, Patch
		WornBenchShirt                   Body, Shoulder, Panel, Trim, Stitch, Label, Patch
		WornKneeWrap                     Body, Stripes, Accent
]]

local ShopConfig = {}

export type Item = {
	id: string,
	name: string,
	category: string,
	model: string,
	colours: { [string]: Color3 },
	price: number,
	-- The WornGearConfig slot it goes in, when its category isn't that slot's own.
	slot: string?,
	-- The worn model, when it isn't its slot's own.
	worn: string?,
	-- Worn in the rough canvas (WornGearConfig.RoughVariant).
	rough: boolean?,
	-- A picture printed on the muscle-body singlet: mode "wrap" all over it (MuscleGear.wrapUV: image, front, back,
	-- plain), else on the chest (MuscleGear.buildPrint: image, aspect, width, drop, lift). The TTT singlet.
	print: { [string]: any }?,
	-- Never in a crate or the Shop: given another way (the TTT singlet: Day 7 of the daily rewards).
	rewardOnly: boolean?,
	-- The one rarity it comes out of a crate in (user 2026-12-30: "make these odds make sense ... Match them you have common
	-- uncommon rare epic legendary odds"): so a colour always means its rarity. Every look in a crate has one. Pieces from
	-- before then keep the rarity they came with.
	onlyRarity: string?,
	-- A Legendary set's look (GearStatsConfig.Sets, user 2026-12-23): the set's id and its glowing skin (GearSkinConfig).
	set: string?,
	skin: string?,
	-- A gift that can only be earned once: never scrapped (GearService refuses, the menu shows no button).
	keep: boolean?,
	-- An accessory's one small boost: `technique` more on `lift` (nil = every lift), or `jobCoins` more coins (0.03 = 3%)
	-- from the gym people's jobs; `text` says it on the menus. Only the worn accessory's counts (there is one slot).
	boost: { text: string, technique: number?, lift: string?, jobCoins: number? }?,
	-- Solid things it puts on the body (WornPropConfig), and an outfit's long coat (server MuscleCoat).
	props: { string }?,
	under: Color3?, -- (an outfit that is a glow, not a coat: the shirt and shoes under it go this colour)
	coat: { main: Color3, lining: Color3, rope: Color3, cut: string? }?, -- (`cut`: MuscleCoat, nil = a torn hem)
}

-- The invisible point at the Shop's counter (RoomProps), where the "Browse the shop" prompt sits.
ShopConfig.CounterTag = "ShopCounter"
ShopConfig.PromptDistanceStuds = 12 -- (at 8, TELEPORT > SHOP set you down just out of its reach, 2026-12-29)
ShopConfig.PromptHoldSeconds = 0.3
-- A crate is refused unless the player stands this close to the counter.
ShopConfig.MaxBuyDistanceStuds = 24

-- The menu's tabs, in order.
ShopConfig.Categories = { "BELTS", "KNEE SLEEVES", "WRIST WRAPS", "SINGLETS" }

local rgb = Color3.fromRGB
local BLACK, WHITE, STEEL = rgb(22, 22, 24), rgb(238, 238, 238), rgb(150, 152, 158)
local GOLD, NAVY, YELLOW = rgb(214, 170, 52), rgb(20, 30, 74), rgb(250, 206, 36)
local DARK, THREAD = rgb(46, 46, 52), rgb(226, 196, 110)
local ROCK, EMBER, MOLTEN = rgb(30, 26, 24), rgb(150, 28, 12), rgb(255, 118, 22) -- the Lava set
local SHADOW, BANDAGE, SHADOWRIM = rgb(14, 14, 20), rgb(96, 110, 122), rgb(120, 100, 255) -- Ryo Tachi's set
local LACQUER, DRUMSKIN, DRUMBRASS, PLUM = rgb(168, 24, 104), rgb(224, 208, 174), rgb(196, 148, 68), rgb(66, 28, 74) -- the Full Volume set
local NIGHT, GALE, FLAME = rgb(22, 22, 26), rgb(255, 184, 40), rgb(236, 104, 16) -- Haruki Senpu's set
local REGAL, IVORY = rgb(150, 16, 34), rgb(250, 242, 224) -- Brunhild's set
local KINGGOLD, CRIMSON = rgb(214, 146, 40), rgb(168, 12, 20) -- Sun Wukong's set
local WAX, HONEY, LINEN, MEADOW = rgb(232, 180, 88), rgb(246, 158, 24), rgb(228, 214, 182), rgb(84, 134, 66) -- the Golden Hive set
local SANTA_RED, SNOW, HOLLY, SANTA_GOLD = rgb(150, 16, 26), rgb(214, 212, 208), rgb(14, 78, 44), rgb(218, 158, 60) -- the Winter Crate's Santa set
local OILCLOTH, SAILCLOTH = rgb(38, 86, 78), rgb(226, 216, 192) -- the Last Ferry set
local PLANK, ROPE, LANTERN = rgb(66, 48, 36), rgb(110, 84, 56), rgb(255, 186, 84)
local SEAM = rgb(88, 88, 98) -- the suits' seam lines: a shade off the dark panels (gear v15)

ShopConfig.Items = {
	-- Belts.
	{ id = "belt_black", onlyRarity = "Common", name = "Classic Black Belt", category = "BELTS", model = "LeverBelt", price = 500,
		colours = { Outer = BLACK, Lining = rgb(190, 28, 36), Stitch = rgb(78, 78, 82), Lever = STEEL, Text = WHITE } },
	{ id = "belt_royal", onlyRarity = "Rare", name = "Royal Blue Belt", category = "BELTS", model = "LeverBelt", price = 600,
		colours = { Outer = rgb(28, 74, 196), Lining = BLACK, Stitch = WHITE, Lever = STEEL, Text = WHITE } },
	{ id = "belt_forest", onlyRarity = "Uncommon", name = "Forest Green Belt", category = "BELTS", model = "LeverBelt", price = 600,
		colours = { Outer = rgb(28, 104, 58), Lining = rgb(232, 224, 200), Stitch = rgb(232, 224, 200), Lever = STEEL,
			Text = rgb(232, 224, 200) } },
	{ id = "belt_violet", onlyRarity = "Epic", name = "Violet Belt", category = "BELTS", model = "LeverBelt", price = 700,
		colours = { Outer = rgb(106, 46, 168), Lining = rgb(250, 160, 200), Stitch = rgb(250, 160, 200), Lever = STEEL,
			Text = WHITE } },
	{ id = "belt_gold", onlyRarity = "Epic", name = "Gold Standard Belt", category = "BELTS", model = "LeverBelt", price = 900,
		colours = { Outer = GOLD, Lining = BLACK, Stitch = BLACK, Lever = rgb(60, 60, 64), Text = BLACK } },

	-- Knee sleeves.
	{ id = "sleeves_black", onlyRarity = "Common", name = "Blackout Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 300,
		colours = { Body = BLACK, Stripes = rgb(70, 70, 74), Patch = WHITE } },
	{ id = "sleeves_navy", onlyRarity = "Uncommon", name = "Central Navy Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 350,
		colours = { Body = NAVY, Stripes = YELLOW, Patch = YELLOW } },
	{ id = "sleeves_teal", onlyRarity = "Rare", name = "Teal Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 350,
		colours = { Body = rgb(18, 140, 140), Stripes = WHITE, Patch = BLACK } },
	{ id = "sleeves_pink", onlyRarity = "Epic", name = "Flamingo Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 400,
		colours = { Body = rgb(236, 96, 150), Stripes = WHITE, Patch = WHITE } },

	-- Wrist wraps.
	{ id = "wraps_classic", onlyRarity = "Common", name = "Classic Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 150,
		colours = { Body = BLACK, Tail = BLACK, Stripes = rgb(190, 28, 36), Text = WHITE } },
	{ id = "wraps_ice", onlyRarity = "Uncommon", name = "Ice Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 200,
		colours = { Body = WHITE, Tail = WHITE, Stripes = rgb(70, 146, 255), Text = rgb(20, 60, 140) } },
	{ id = "wraps_blaze", onlyRarity = "Rare", name = "Blaze Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 200,
		colours = { Body = rgb(240, 120, 24), Tail = rgb(240, 120, 24), Stripes = BLACK, Text = BLACK } },
	{ id = "wraps_lime", onlyRarity = "Epic", name = "Lime Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 250,
		colours = { Body = rgb(150, 210, 40), Tail = rgb(150, 210, 40), Stripes = rgb(30, 60, 30), Text = rgb(30, 60, 30) } },

	-- Singlets.
	{ id = "singlet_central", onlyRarity = "Common", name = "Central Navy Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 800,
		colours = { Black = NAVY, Red = YELLOW, Trim = YELLOW, Patch = YELLOW, Shorts = NAVY, ShortsRed = YELLOW } },
	{ id = "singlet_red", onlyRarity = "Uncommon", name = "Meet Day Red Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 900,
		colours = { Black = rgb(190, 28, 36), Red = BLACK, Trim = WHITE, Patch = WHITE, Shorts = rgb(190, 28, 36),
			ShortsRed = BLACK } },
	{ id = "singlet_teal", onlyRarity = "Rare", name = "Lagoon Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 1000,
		colours = { Black = rgb(18, 140, 140), Red = WHITE, Trim = WHITE, Patch = WHITE, Shorts = rgb(18, 140, 140),
			ShortsRed = WHITE } },
	{ id = "singlet_gold", onlyRarity = "Epic", name = "Black & Gold Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 1500,
		colours = { Black = BLACK, Red = GOLD, Trim = GOLD, Patch = GOLD, Shorts = BLACK, ShortsRed = GOLD } },
	-- TTT (GAME_DESIGN §47, user 2026-12-19): the release Day 7 reward. The user's own Tung Tung Sahur picture on the chest
	-- (art/scripts/make_ttt_print_01.py fades its edges into Black); NO text or branding on it (user: "don't have any
	-- branding like central on the singlet or the name TTT on the singlet just the design"), so its Patch is its body
	-- colour. Espresso brown with wood-orange panels, his colours.
	{ id = "ttt_singlet", name = "TTT", category = "SINGLETS", model = "MannequinSinglet", price = 0, rewardOnly = true,
		colours = { Black = rgb(28, 20, 16), Red = rgb(196, 120, 52), Trim = rgb(232, 170, 90), Patch = rgb(28, 20, 16),
			Shorts = rgb(28, 20, 16), ShortsRed = rgb(196, 120, 52) },
		-- (all over, user 2026-12-19: "the design all around like the whole thing recolored"; texture
		--  art/scripts/make_ttt_print_02.py: front panel u 0..496, back panel 512..1008, white at 1008..1024)
		print = { mode = "wrap", image = "rbxassetid://125547489320319", -- art/ui/ttt/ttt_wrap.png (art/ui/ttt/ttt_images.json)
			front = { 0, 496 / 1024 }, back = { 512 / 1024, 1008 / 1024 }, plain = { 1016 / 1024, 0.5 } } },

	-- The rare suits: meet drops only (GearStatsConfig.Suits), never in a crate. No colour is near black: dark colours
	-- hide the canvas's weave. The suits' seams are tonal (gear v15, user 2026-11-29: no gold thread) and their chest
	-- emblem white.
	{ id = "suit_squat", name = "Squat Suit", category = "SUITS", model = "PreviewSquatSuit", price = 0, slot = "Singlet",
		worn = "WornSquatSuit", rough = true,
		colours = { Body = rgb(176, 30, 38), Panel = DARK, Trim = DARK, Stitch = SEAM, Label = DARK, Patch = WHITE } },
	{ id = "suit_deadlift", name = "Deadlift Suit", category = "SUITS", model = "PreviewDeadliftSuit", price = 0, slot = "Singlet",
		worn = "WornDeadliftSuit", rough = true,
		colours = { Body = rgb(104, 52, 170), Panel = DARK, Trim = DARK, Stitch = SEAM, Label = DARK, Patch = WHITE } },
	{ id = "shirt_bench", name = "Bench Shirt", category = "BENCH SHIRTS", model = "PreviewBenchShirt", price = 0, rough = true,
		colours = { Body = rgb(240, 120, 24), Shoulder = rgb(240, 120, 24), Panel = DARK, Trim = DARK,
			Stitch = rgb(40, 30, 20), Label = DARK, Patch = WHITE } },

	-- Knee wraps: their own crate, worn in place of the sleeves.
	{ id = "wraps_knee_navy", name = "Competition Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0,
		slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = rgb(40, 48, 84), Stripes = rgb(60, 130, 240), Accent = rgb(220, 50, 50) } },
	{ id = "wraps_knee_red", name = "Red Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0,
		slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = rgb(160, 32, 38), Stripes = WHITE, Accent = rgb(250, 206, 36) } },
	{ id = "wraps_knee_grey", name = "Heavy Grey Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0,
		slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = rgb(120, 122, 128), Stripes = rgb(250, 206, 36), Accent = BLACK } },
	{ id = "wraps_knee_green", name = "Green Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0,
		slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = rgb(30, 110, 60), Stripes = rgb(232, 224, 200), Accent = rgb(250, 206, 36) } },

	-- THE LAVA SET (user 2026-12-23: "let's have it in sets"): cracked black rock with lava glowing in the cracks. Legendary
	-- only. Its colours here are what the menus' 3D previews show.
	{ id = "lava_belt", name = "Lava Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Lava",
		onlyRarity = "Legendary", skin = "Lava",
		colours = { Outer = ROCK, Lining = EMBER, Stitch = rgb(176, 84, 34), Lever = rgb(74, 70, 70), Text = MOLTEN } },
	{ id = "lava_sleeves", name = "Lava Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Lava",
		onlyRarity = "Legendary", skin = "Lava", colours = { Body = ROCK, Stripes = MOLTEN, Patch = MOLTEN } },
	{ id = "lava_wrist_wraps", name = "Lava Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Lava",
		onlyRarity = "Legendary", skin = "Lava", colours = { Body = ROCK, Tail = ROCK, Stripes = MOLTEN, Text = MOLTEN } },
	{ id = "lava_singlet", name = "Lava Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Lava",
		onlyRarity = "Legendary", skin = "Lava",
		colours = { Black = ROCK, Red = ROCK, Trim = MOLTEN, Patch = MOLTEN, Shorts = ROCK, ShortsRed = ROCK } },
	{ id = "lava_knee_wraps", name = "Lava Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0, set = "Lava",
		onlyRarity = "Legendary", skin = "Lava", slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = ROCK, Stripes = MOLTEN, Accent = EMBER } },

	-- THE FULL VOLUME SET (References/Full Volume Set Design.md): our own character's gear, a drum in the shape of each
	-- piece. Never in a crate: Rorik Drumm's quest line pays it.
	{ id = "drum_belt", name = "Snare Strap", category = "BELTS", model = "LeverBelt", price = 0, set = "Drum",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Drum",
		colours = { Outer = LACQUER, Lining = PLUM, Stitch = LACQUER, Lever = STEEL, Text = DRUMSKIN } },
	{ id = "drum_sleeves", name = "Kick Drum Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Drum",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Drum", colours = { Body = DRUMSKIN, Stripes = DRUMBRASS, Patch = DRUMSKIN } },
	{ id = "drum_wrist_wraps", name = "Hoop Stack Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Drum",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Drum", colours = { Body = DRUMBRASS, Tail = DRUMBRASS, Stripes = LACQUER, Text = DRUMSKIN } },
	{ id = "drum_singlet", name = "Loudest Drum Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Drum",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Drum",
		colours = { Black = LACQUER, Red = LACQUER, Trim = LACQUER, Patch = LACQUER, Shorts = LACQUER, ShortsRed = LACQUER } },
	{ id = "drum_key", name = "Drum Key", category = "ACCESSORIES", model = "DrumKey", price = 0, set = "Drum",
		rewardOnly = true, onlyRarity = "Rare", keep = true, props = { "DrumKey" },
		boost = { text = "Extra coins from every gym job (+3%)", jobCoins = 0.03 },
		colours = { Disc = DRUMBRASS, Marks = LACQUER } },
	{ id = "drum_ears", name = "Ear Defenders", category = "ACCESSORIES", model = "EarCup", price = 0, set = "Drum",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "EarCup" },
		boost = { text = "+15 technique on the deadlift", technique = 1.5, lift = "Deadlift" },
		colours = { Shell = LACQUER, Nose = DRUMBRASS } },
	{ id = "drum_coat", name = "Drum Major's Coat & Beater", category = "OUTFITS", model = "BigBeater", price = 0, set = "Drum",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "Drum", props = { "BigBeater" },
		coat = { main = PLUM, lining = DRUMSKIN, rope = DRUMBRASS, cut = "Major" },
		colours = { Shaft = DRUMSKIN, Cloth = LACQUER, Coat = PLUM } },
	-- THE LAST ECLIPSE SET (References/Ryo Tachi (Ichigo) Study.md, second study): Ryo Tachi's FINAL form: the body wrapped in
	-- slate bandages, black aura from the waist down. Paid by his quest line, never sold.
	{ id = "ryo_belt", name = "Shadow Ring Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Ryo",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ryo",
		colours = { Outer = SHADOW, Lining = SHADOW, Stitch = SHADOW, Lever = STEEL, Text = SHADOWRIM } },
	{ id = "ryo_sleeves", name = "Shadow-Bound Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Ryo",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ryo", colours = { Body = BANDAGE, Stripes = SHADOW, Patch = BANDAGE } },
	{ id = "ryo_wrist_wraps", name = "Shadow-Bound Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Ryo",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ryo", colours = { Body = BANDAGE, Tail = SHADOW, Stripes = SHADOW, Text = SHADOW } },
	{ id = "ryo_singlet", name = "Bound Shadow Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Ryo",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ryo",
		colours = { Black = BANDAGE, Red = SHADOW, Trim = SHADOW, Patch = BANDAGE, Shorts = SHADOW, ShortsRed = SHADOW } },
	{ id = "ryo_badge", name = "Oath Badge", category = "ACCESSORIES", model = "OathBadge", price = 0, set = "Ryo",
		rewardOnly = true, onlyRarity = "Rare", keep = true, props = { "OathBadge" },
		boost = { text = "Extra coins from every gym job (+3%)", jobCoins = 0.03 },
		colours = { Disc = rgb(120, 68, 30), Marks = SHADOW } },
	{ id = "ryo_mask", name = "Bound Face Wrap", category = "ACCESSORIES", model = "HalfMask", price = 0, set = "Ryo",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "FaceWrap" },
		boost = { text = "+15 technique on the squat", technique = 1.5, lift = "Squat" },
		colours = { Shell = BANDAGE, Nose = SHADOW } },
	{ id = "ryo_robe", name = "Last Eclipse", category = "OUTFITS", model = "GreatBlade", price = 0, set = "Ryo",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "Ryo", props = { "DarkHair", "DarkMane" },
		coat = { main = SHADOW, lining = SHADOW, rope = SHADOW, cut = "Aura" },
		colours = { Shaft = SHADOW, Cloth = SHADOW, Coat = SHADOW } },
	-- THE GOLD GALE SET (References/Haruki Senpu (Naruto) Study.md): a cloak of orange light, worn in the shape of each piece, with
	-- flames for edges and an aura off the whole outline (user 2026-12-24: "like a cloak singlet"; the first version, bands of
	-- gold wound over black, was rejected). Paid by Haruki Senpu's quest line, never sold.
	{ id = "senpu_belt", name = "Gale Ring Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Senpu",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Senpu",
		colours = { Outer = NIGHT, Lining = NIGHT, Stitch = GALE, Lever = STEEL, Text = GALE } },
	{ id = "senpu_sleeves", name = "Gold Gale Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Senpu",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Senpu", colours = { Body = GALE, Stripes = NIGHT, Patch = GALE } },
	{ id = "senpu_wrist_wraps", name = "Gold Gale Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Senpu",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Senpu", colours = { Body = GALE, Tail = NIGHT, Stripes = NIGHT, Text = NIGHT } },
	{ id = "senpu_singlet", name = "Gale Cloak", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Senpu",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Senpu",
		colours = { Black = NIGHT, Red = GALE, Trim = FLAME, Patch = NIGHT, Shorts = NIGHT, ShortsRed = GALE } },
	{ id = "senpu_headband", name = "Whirl Headband", category = "ACCESSORIES", model = "WhirlBand", price = 0, set = "Senpu",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "WhirlBand" },
		boost = { text = "+15 technique on the bench", technique = 1.5, lift = "Bench" },
		colours = { Shell = NIGHT, Nose = STEEL } },
	{ id = "senpu_form", name = "Gold Gale", category = "OUTFITS", model = "GaleHair", price = 0, set = "Senpu",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "Senpu", props = { "GaleHair" },
		under = NIGHT,
		colours = { Shaft = NIGHT, Cloth = GALE, Coat = GALE } },
	-- THE GOLDEN KING SET (References/Sun Wukong Study.md): king's armour in the shape of gear. Paid by his quest line, never sold.
	{ id = "wukong_belt", name = "Golden King Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Wukong",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "KingArmour",
		colours = { Outer = CRIMSON, Lining = CRIMSON, Stitch = KINGGOLD, Lever = KINGGOLD, Text = KINGGOLD } },
	{ id = "wukong_sleeves", name = "Golden King Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Wukong",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "KingArmour", colours = { Body = KINGGOLD, Stripes = CRIMSON, Patch = CRIMSON } },
	{ id = "wukong_wrist_wraps", name = "Golden King Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Wukong",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "KingArmour", colours = { Body = KINGGOLD, Tail = KINGGOLD, Stripes = CRIMSON, Text = CRIMSON } },
	{ id = "wukong_singlet", name = "Golden King Armour", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Wukong",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "KingArmour",
		colours = { Black = KINGGOLD, Red = KINGGOLD, Trim = CRIMSON, Patch = KINGGOLD, Shorts = KINGGOLD, ShortsRed = KINGGOLD } },
	{ id = "wukong_circlet", name = "Cloud King's Circlet", category = "ACCESSORIES", model = "GoldCirclet", price = 0, set = "Wukong",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "GoldCirclet" },
		boost = { text = "+15 technique on the deadlift", technique = 1.5, lift = "Deadlift" },
		colours = { Shell = KINGGOLD, Nose = KINGGOLD } },
	-- (his form awake: the mane burning white, and the tail)
	{ id = "wukong_form", name = "The White Mane", category = "OUTFITS", model = "MonkeyFire", price = 0, set = "Wukong",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "KingArmour", props = { "MonkeyFire", "MonkeyTail" },
		colours = { Shaft = KINGGOLD, Cloth = KINGGOLD, Coat = KINGGOLD } },
	-- THE WARRIOR QUEEN SET (Brunhild, References/Brunhild Study.md): one set with four modes, its own look and one for each lift
	-- (GearSkinConfig modes, server GearModes). Paid by her quest line, never sold. No outfit: her four dresses are that.
	{ id = "brunhild_belt", name = "Warrior Queen Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Brunhild",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "RoseQueen",
		colours = { Outer = REGAL, Lining = IVORY, Stitch = KINGGOLD, Lever = KINGGOLD, Text = IVORY } },
	{ id = "brunhild_sleeves", name = "Warrior Queen Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Brunhild",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "RoseQueen", colours = { Body = REGAL, Stripes = IVORY, Patch = IVORY } },
	{ id = "brunhild_wrist_wraps", name = "Warrior Queen Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Brunhild",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "RoseQueen", colours = { Body = REGAL, Tail = REGAL, Stripes = IVORY, Text = IVORY } },
	{ id = "brunhild_singlet", name = "Warrior Queen Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Brunhild",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "RoseQueen",
		colours = { Black = REGAL, Red = REGAL, Trim = IVORY, Patch = REGAL, Shorts = REGAL, ShortsRed = REGAL } },
	{ id = "brunhild_crown", name = "Warrior Queen Crown", category = "ACCESSORIES", model = "QueenCrown", price = 0, set = "Brunhild",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "QueenBraid", "QueenLocks", "QueenCrown" },
		boost = { text = "+15 technique on the squat", technique = 1.5, lift = "Squat" },
		colours = { Shell = KINGGOLD, Nose = KINGGOLD } },
	-- THE GOLDEN HIVE SET (References/Golden Hive Set Design.md): our own character's gear, honeycomb in the shape of each
	-- piece. Never in a crate: Posy Hexham's quest line pays it.
	{ id = "hive_belt", name = "Hive Box Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Hive",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Hive",
		colours = { Outer = WAX, Lining = MEADOW, Stitch = WAX, Lever = STEEL, Text = LINEN } },
	{ id = "hive_sleeves", name = "Brood Comb Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Hive",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Hive", colours = { Body = WAX, Stripes = HONEY, Patch = WAX } },
	{ id = "hive_wrist_wraps", name = "Wax Turn Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Hive",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Hive", colours = { Body = WAX, Tail = WAX, Stripes = HONEY, Text = LINEN } },
	{ id = "hive_singlet", name = "Honeycomb Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Hive",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Hive",
		colours = { Black = WAX, Red = WAX, Trim = WAX, Patch = WAX, Shorts = WAX, ShortsRed = WAX } },
	{ id = "hive_charm", name = "Bee Charm", category = "ACCESSORIES", model = "BeeCharm", price = 0, set = "Hive",
		rewardOnly = true, onlyRarity = "Rare", keep = true, props = { "BeeCharm" },
		boost = { text = "Extra coins from every gym job (+3%)", jobCoins = 0.03 },
		colours = { Disc = HONEY, Marks = LINEN } },
	{ id = "hive_hat", name = "Keeper's Veil Hat", category = "ACCESSORIES", model = "KeeperHat", price = 0, set = "Hive",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "KeeperHat" },
		boost = { text = "+15 technique on the bench", technique = 1.5, lift = "Bench" },
		colours = { Shell = LINEN, Nose = MEADOW } },
	{ id = "hive_coat", name = "Keeper's Coat & Great Dipper", category = "OUTFITS", model = "GreatDipper", price = 0, set = "Hive",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "Hive", props = { "GreatDipper" },
		coat = { main = LINEN, lining = MEADOW, rope = MEADOW, cut = "Major" },
		colours = { Shaft = WAX, Cloth = HONEY, Coat = LINEN } },
	-- THE SANTA SET (the user, 2026-12-27: "add Christmas's themed gear as well"): out of the Winter Crate only (PlateDesignConfig), its rare drop
	-- (the same day: "make the Christmas stuff the legendary rare drop"): a Legendary like the coin crates', and no stronger. Looks: GearSkinConfig.Santa.
	{ id = "santa_belt", name = "Holly Belt", category = "BELTS", model = "LeverBelt", price = 0, rewardOnly = true, onlyRarity = "Legendary", set = "Santa", skin = "Santa",
		colours = { Outer = HOLLY, Lining = SANTA_RED, Stitch = SANTA_GOLD, Lever = SANTA_GOLD, Text = SANTA_GOLD } },
	{ id = "santa_sleeves", name = "Candy Cane Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, rewardOnly = true, onlyRarity = "Legendary", set = "Santa",
		skin = "Santa", colours = { Body = SANTA_RED, Stripes = SNOW, Patch = HOLLY } },
	{ id = "santa_wrist_wraps", name = "Candy Cane Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, rewardOnly = true, onlyRarity = "Legendary", set = "Santa",
		skin = "Santa", colours = { Body = SANTA_RED, Tail = SNOW, Stripes = SNOW, Text = HOLLY } },
	{ id = "santa_singlet", name = "Santa Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, rewardOnly = true, onlyRarity = "Legendary", set = "Santa", skin = "Santa",
		colours = { Black = SANTA_RED, Red = SANTA_RED, Trim = SNOW, Patch = SANTA_RED, Shorts = SANTA_RED, ShortsRed = SANTA_RED } },
	{ id = "santa_hat", name = "Santa Hat", category = "ACCESSORIES", model = "SantaHat", price = 0, rewardOnly = true, onlyRarity = "Legendary", props = { "SantaHat" },
		colours = { Shell = SANTA_RED, Nose = SNOW } },
	-- THE LAST FERRY SET (References/Last Ferry Set Design.md): our own character's gear, made of ferry planks, sailcloth,
	-- tarred rope and oilcloth. Never in a crate: Halden Reed's quest line pays it.
	{ id = "ferry_belt", name = "Clinker Belt", category = "BELTS", model = "LeverBelt", price = 0, set = "Ferry",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ferry",
		colours = { Outer = PLANK, Lining = LANTERN, Stitch = PLANK, Lever = STEEL, Text = SAILCLOTH } },
	{ id = "ferry_sleeves", name = "Sailbound Knee Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 0, set = "Ferry",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ferry", colours = { Body = SAILCLOTH, Stripes = ROPE, Patch = SAILCLOTH } },
	{ id = "ferry_wrist_wraps", name = "Mooring Wrist Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 0, set = "Ferry",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ferry", colours = { Body = ROPE, Tail = ROPE, Stripes = PLANK, Text = SAILCLOTH } },
	{ id = "ferry_singlet", name = "Oilskin Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 0, set = "Ferry",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ferry",
		colours = { Black = OILCLOTH, Red = OILCLOTH, Trim = OILCLOTH, Patch = OILCLOTH, Shorts = OILCLOTH, ShortsRed = OILCLOTH } },
	{ id = "ferry_knee_wraps", name = "Torn Sail Knee Wraps", category = "KNEE WRAPS", model = "PreviewKneeWrap", price = 0, set = "Ferry",
		rewardOnly = true, keep = true, onlyRarity = "Legendary", skin = "Ferry", slot = "KneeSleeves", worn = "WornKneeWrap", rough = true,
		colours = { Body = SAILCLOTH, Stripes = ROPE, Accent = PLANK } },
	{ id = "ferry_token", name = "Ferry Token", category = "ACCESSORIES", model = "FerryToken", price = 0, set = "Ferry",
		rewardOnly = true, onlyRarity = "Rare", keep = true, props = { "FerryToken" },
		boost = { text = "Extra coins from every gym job (+3%)", jobCoins = 0.03 },
		colours = { Disc = LANTERN, Marks = OILCLOTH } },
	{ id = "ferry_mask", name = "Otter Half Mask", category = "ACCESSORIES", model = "OtterMask", price = 0, set = "Ferry",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, props = { "OtterMask" },
		boost = { text = "+15 technique on the squat", technique = 1.5, lift = "Squat" },
		colours = { Shell = SAILCLOTH, Nose = OILCLOTH } },
	{ id = "ferry_coat", name = "Ferryman's Coat & Oar", category = "OUTFITS", model = "BoundOar", price = 0, set = "Ferry",
		rewardOnly = true, onlyRarity = "Legendary", keep = true, skin = "Ferry", props = { "BoundOar", "Lantern" },
		coat = { main = OILCLOTH, lining = rgb(206, 184, 138), rope = ROPE },
		colours = { Shaft = PLANK, Cloth = SAILCLOTH, Coat = OILCLOTH } },
} :: { Item }

-- The item with this id, or nil.
function ShopConfig.find(id: string): Item?
	for _, item in ipairs(ShopConfig.Items) do
		if item.id == id then
			return item
		end
	end
	return nil
end

return ShopConfig
