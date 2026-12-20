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
}

-- The invisible point at the Shop's counter (RoomProps), where the "Browse the shop" prompt sits.
ShopConfig.CounterTag = "ShopCounter"
ShopConfig.PromptDistanceStuds = 8
ShopConfig.PromptHoldSeconds = 0.3
-- A crate is refused unless the player stands this close to the counter.
ShopConfig.MaxBuyDistanceStuds = 24

-- The menu's tabs, in order.
ShopConfig.Categories = { "BELTS", "KNEE SLEEVES", "WRIST WRAPS", "SINGLETS" }

local rgb = Color3.fromRGB
local BLACK, WHITE, STEEL = rgb(22, 22, 24), rgb(238, 238, 238), rgb(150, 152, 158)
local GOLD, NAVY, YELLOW = rgb(214, 170, 52), rgb(20, 30, 74), rgb(250, 206, 36)
local DARK, THREAD = rgb(46, 46, 52), rgb(226, 196, 110)
local SEAM = rgb(88, 88, 98) -- the suits' seam lines: a shade off the dark panels (gear v15)

ShopConfig.Items = {
	-- Belts.
	{ id = "belt_black", name = "Classic Black Belt", category = "BELTS", model = "LeverBelt", price = 500,
		colours = { Outer = BLACK, Lining = rgb(190, 28, 36), Stitch = rgb(78, 78, 82), Lever = STEEL, Text = WHITE } },
	{ id = "belt_royal", name = "Royal Blue Belt", category = "BELTS", model = "LeverBelt", price = 600,
		colours = { Outer = rgb(28, 74, 196), Lining = BLACK, Stitch = WHITE, Lever = STEEL, Text = WHITE } },
	{ id = "belt_forest", name = "Forest Green Belt", category = "BELTS", model = "LeverBelt", price = 600,
		colours = { Outer = rgb(28, 104, 58), Lining = rgb(232, 224, 200), Stitch = rgb(232, 224, 200), Lever = STEEL,
			Text = rgb(232, 224, 200) } },
	{ id = "belt_violet", name = "Violet Belt", category = "BELTS", model = "LeverBelt", price = 700,
		colours = { Outer = rgb(106, 46, 168), Lining = rgb(250, 160, 200), Stitch = rgb(250, 160, 200), Lever = STEEL,
			Text = WHITE } },
	{ id = "belt_gold", name = "Gold Standard Belt", category = "BELTS", model = "LeverBelt", price = 900,
		colours = { Outer = GOLD, Lining = BLACK, Stitch = BLACK, Lever = rgb(60, 60, 64), Text = BLACK } },

	-- Knee sleeves.
	{ id = "sleeves_black", name = "Blackout Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 300,
		colours = { Body = BLACK, Stripes = rgb(70, 70, 74), Patch = WHITE } },
	{ id = "sleeves_navy", name = "Central Navy Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 350,
		colours = { Body = NAVY, Stripes = YELLOW, Patch = YELLOW } },
	{ id = "sleeves_teal", name = "Teal Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 350,
		colours = { Body = rgb(18, 140, 140), Stripes = WHITE, Patch = BLACK } },
	{ id = "sleeves_pink", name = "Flamingo Sleeves", category = "KNEE SLEEVES", model = "KneeSleeve", price = 400,
		colours = { Body = rgb(236, 96, 150), Stripes = WHITE, Patch = WHITE } },

	-- Wrist wraps.
	{ id = "wraps_classic", name = "Classic Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 150,
		colours = { Body = BLACK, Tail = BLACK, Stripes = rgb(190, 28, 36), Text = WHITE } },
	{ id = "wraps_ice", name = "Ice Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 200,
		colours = { Body = WHITE, Tail = WHITE, Stripes = rgb(70, 146, 255), Text = rgb(20, 60, 140) } },
	{ id = "wraps_blaze", name = "Blaze Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 200,
		colours = { Body = rgb(240, 120, 24), Tail = rgb(240, 120, 24), Stripes = BLACK, Text = BLACK } },
	{ id = "wraps_lime", name = "Lime Wraps", category = "WRIST WRAPS", model = "WristWrap", price = 250,
		colours = { Body = rgb(150, 210, 40), Tail = rgb(150, 210, 40), Stripes = rgb(30, 60, 30), Text = rgb(30, 60, 30) } },

	-- Singlets.
	{ id = "singlet_central", name = "Central Navy Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 800,
		colours = { Black = NAVY, Red = YELLOW, Trim = YELLOW, Patch = YELLOW, Shorts = NAVY, ShortsRed = YELLOW } },
	{ id = "singlet_red", name = "Meet Day Red Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 900,
		colours = { Black = rgb(190, 28, 36), Red = BLACK, Trim = WHITE, Patch = WHITE, Shorts = rgb(190, 28, 36),
			ShortsRed = BLACK } },
	{ id = "singlet_teal", name = "Lagoon Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 1000,
		colours = { Black = rgb(18, 140, 140), Red = WHITE, Trim = WHITE, Patch = WHITE, Shorts = rgb(18, 140, 140),
			ShortsRed = WHITE } },
	{ id = "singlet_gold", name = "Black & Gold Singlet", category = "SINGLETS", model = "MannequinSinglet", price = 1500,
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
