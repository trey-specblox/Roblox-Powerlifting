--!strict
--[[
	PlateDesignConfig
	Shared / Config

	THE PLATE DESIGNS (GAME_DESIGN §35.2): looks for the plates and the collars on your own bar. Looks only: never the
	weight, a lift, strength or gains. A design is worn from the Inventory (SKINS); everyone sees it on the bar while its
	owner lifts there (server Training/StationVisuals), and the next lifter gets their own or the CENTRAL plates back.

	THE BAR SKINS (user 2026-12-27: "add bar skins to the crate"; `kind` "Bar") are the bar itself, worn beside a plate design.
	A bar's model is one mesh, BarSkin, shaft and sleeves together (art/scripts/build_bar_skins_01.py): the grip and the
	sleeves are as thick as the plain bar's, so hands and plates fit it the same.

	THE CHRISTMAS GEAR (the same day: "add Christmas's themed gear as well"; `kind` "Gear") is a ShopConfig look that comes
	out of the season crate as a Legendary piece in GEAR. Listed here so the crate, its chances and its reel treat all
	three alike; it is noted as "owned" once it has been given, so the client knows a second one from the first.

	A design's model has the game bar's own part names (Plate_25 ... Plate_1_25, Collar_Lock) lying along the bar as in
	Barbell_02, so a load is built from it the same way (art/scripts/build_plate_skins_01.py, build_xmas_plates_01.py).

	`assetId` nil on plates or a bar: drawn in Blender, not uploaded. Nobody can be given it, and the Inventory has no SKINS
	tab until one design has a model.
]]

local ItemIconConfig = require(script.Parent:WaitForChild("ItemIconConfig"))

export type Design = {
	id: string, -- saved: never rename one that somebody owns
	name: string,
	blurb: string,
	colour: Color3,
	-- What it is: nil = plates, "Bar" = the bar itself, "Gear" = a piece of worn gear (`gear` its ShopConfig id, `slot` its slot).
	kind: ("Bar" | "Gear")?,
	gear: string?,
	slot: string?,
	-- The uploaded model, and its picture for the Inventory and the battle pass.
	assetId: number?,
	picture: string?,
	-- Multiplies its colours: the game's bright light washes some out (Deep Freeze came out pale aqua, Studio 2026-12-27).
	tint: Color3?,
	-- The look worn instead of its own (ServerStorage.GearLooks, default.project.json): one that glows, `glow` strong. A
	-- .glb's own glow picture breaks in the upload and the whole model turns grey (2026-12-27).
	look: string?,
	glow: number?,
	-- A bar whose bumps are not even all round: how far its mesh's middle is above the bar's own line.
	rise: number?,
	-- What the air round it does while somebody lifts it (client World/PlateAura): "Frost".
	aura: string?,
}

local PlateDesignConfig = {}

-- The player attribute the server keeps: the id worn, or "" for the CENTRAL plates.
PlateDesignConfig.Attribute = "PlateDesign"
-- The same for the bar skin ("" = the plain steel bar).
PlateDesignConfig.BarAttribute = "BarDesign"
-- On a bar's model in the world, while plates with an `aura` are on it: which one; the model has a tag of the
-- same name (server StationVisuals -> client PlateAura).
PlateDesignConfig.AuraAttribute = "PlateAura"
-- The folder in ReplicatedStorage with a copy of every skin somebody in the server wears (StationVisuals, client World/SkinPreload).
PlateDesignConfig.ReadyFolder = "WornBarSkins"
-- What the client asks for to take its bar skin off ("" takes the plates off).
PlateDesignConfig.PlainBar = "PlainBar"
-- The rarity of a season crate's own gear (user 2026-12-27: "make the Christmas stuff the legendary rare drop"): as strong as
-- the Legendary a coin crate gives, and no stronger, so the pass sells nothing coins can't get.
PlateDesignConfig.GearRarity = "Legendary"

-- DEEP FREEZE is the exclusive end of the Season 1 premium pass, in nothing else (user 2026-12-27: "the deep freeze should be
-- the exclusive premium skin at the end ... like a frozen air aura"); all the others come from its WINTER CRATE (Crates
-- below). Uploaded 2026-12-27 (art/plates/plates_uploads.json, art/bars/bars_uploads.json).
PlateDesignConfig.Designs = {
	{ id = "DeepFreeze", name = "DEEP FREEZE", blurb = "Plates cut from solid ice. Freezing air rolls off them.",
		colour = Color3.fromRGB(140, 215, 255),
		assetId = 115625545992239, picture = "rbxassetid://70516677952526", tint = Color3.fromRGB(150, 190, 255), aura = "Frost" },
	{ id = "FreshBaked", name = "FRESH BAKED", blurb = "Iced cookies straight from the oven. Don't bite them.",
		colour = Color3.fromRGB(255, 190, 120),
		assetId = 115747763579970, picture = "rbxassetid://138789402013315", tint = Color3.fromRGB(225, 185, 165) },
	{ id = "SpaceRock", name = "SPACE ROCK", blurb = "Pieces of a meteor, still glowing inside.",
		colour = Color3.fromRGB(255, 130, 70),
		assetId = 121429310238095, picture = "rbxassetid://97995894902933", look = "PlatesSpaceRock", glow = 3, tint = Color3.fromRGB(85, 85, 95) },
	{ id = "UglySweater", name = "UGLY SWEATER", blurb = "Knitted by somebody's grandma. All 25 kilos of it.",
		colour = Color3.fromRGB(255, 105, 105),
		assetId = 130162092834945, picture = "rbxassetid://81910355370956" },
	{ id = "GiftWrapped", name = "GIFT WRAPPED", blurb = "Wrapping paper and a bow on every plate.",
		colour = Color3.fromRGB(120, 230, 130),
		assetId = 97926552834611, picture = "rbxassetid://131552260968601" },
	-- the bars
	{ id = "CandyCane", kind = "Bar", name = "CANDY CANE BAR", blurb = "Red and white all the way through. Tastes like chalk.",
		colour = Color3.fromRGB(255, 95, 95), assetId = 117105596880723, picture = "rbxassetid://127261005697354" },
	{ id = "FairyLights", kind = "Bar", name = "FAIRY LIGHTS BAR", blurb = "A garland and working lights, wound round the bar.",
		colour = Color3.fromRGB(110, 220, 130), assetId = 79137792418686, picture = "rbxassetid://78567508179617",
		look = "BarFairyLights", glow = 2.5, rise = 0.008 },
	{ id = "Icicle", kind = "Bar", name = "ICICLE BAR", blurb = "One long icicle. Your grip won't melt it.",
		colour = Color3.fromRGB(150, 220, 255), assetId = 96542945342889, picture = "rbxassetid://106966421073545", rise = 0.009 },
	{ id = "YuleLog", kind = "Bar", name = "YULE LOG BAR", blurb = "Birch bark, chocolate ends, and a little snow on top.",
		colour = Color3.fromRGB(215, 155, 95), assetId = 103419871040908, picture = "rbxassetid://73171673727416", rise = 0.037 },
	-- the Christmas gear (ShopConfig santa_*)
	{ id = "SantaBelt", kind = "Gear", gear = "santa_belt", slot = "Belt", name = "HOLLY BELT", blurb = "A 10 mm lever belt in green leather and holly.",
		colour = Color3.fromRGB(90, 200, 110) },
	{ id = "SantaSleeves", kind = "Gear", gear = "santa_sleeves", slot = "KneeSleeves", name = "CANDY CANE SLEEVES", blurb = "Striped knee sleeves with a fur top.",
		colour = Color3.fromRGB(255, 95, 95) },
	{ id = "SantaWraps", kind = "Gear", gear = "santa_wrist_wraps", slot = "WristWraps", name = "CANDY CANE WRAPS", blurb = "Striped wrist wraps.",
		colour = Color3.fromRGB(255, 95, 95) },
	{ id = "SantaSinglet", kind = "Gear", gear = "santa_singlet", slot = "Singlet", name = "SANTA SINGLET", blurb = "Red velvet, white fur and gold buttons.",
		colour = Color3.fromRGB(255, 70, 70) },
	{ id = "SantaHat", kind = "Gear", gear = "santa_hat", slot = "Accessory", name = "SANTA HAT", blurb = "It stays on, even on a missed lift.",
		colour = Color3.fromRGB(255, 70, 70) },
} :: { Design }

--[[
	THE SEASON CRATES the designs come in (GAME_DESIGN §35.2, §35.3). An unopened one is an inventory item like a gear crate
	(its id is saved: never rename or remove one, a player may still hold it seasons later).
	Mostly ordinary gear, as from the coin crates, any of their items; its own things are the rare drop (user 2026-12-27: "give
	you duplicates, let's make the winter gear rare, so add normal stuff to the crate, let's make the normal legendaries a
	little bit less rare ... and make the Christmas stuff the legendary rare drop").
	`normal` = each ordinary rarity with its chance, `designs` = each of its own things with its chance; together they add up
	to 1, always the same whatever the player has. The wheel's LUCK does not touch these crates.
	ITS OWN THINGS ARE THE MYTHIC SECTION (user 2026-12-30: "make the lava gear set a legendary with more chance, and the mythic
	which will be the christmas gear a lower chance than the lava gear"): `section` names it, over Legendary. As gear they are
	saved as Legendary and give the same. In the GOLDEN CRATE Mythic and Legendary are twice as likely as in the WINTER CRATE
	(the same day: "rmb the golden crates increase odds for better drops").
	EVERYTHING OF ONE RARITY HAS THE SAME CHANCE, and a rarer one always a smaller one (the same day: "make these odds make
	sense. its just a bunch of random numbers and colors"). The checks under the table hold the chances to it.
	It gives DUPLICATES: gear again is one
	more piece; plates or a bar again pay `repeatCoins`, what scrapping a Legendary pays.
	[PROVISIONAL], Claude's draft for the user to change: every chance, the coins.
	TWO OF THEM (user 2026-12-27: "two different christmas crates, like a normal christmas crate, and a golden christmas crate,
	so people who get premium just have a higher chance to get the good loot"): the WINTER CRATE is on the pass's free row, the
	GOLDEN CRATE on the premium row and in PREMIUM PLUS. The same things in both, only the chances differ.
]]
export type Section = { name: string, theme: string, colour: Color3 }
export type Crate = {
	id: string,
	name: string,
	colour: Color3,
	-- The crate in the player's hands (client UI/CrateOpening): its corners' colour and what it is made of.
	trim: Color3,
	material: Enum.Material,
	picture: string,
	normal: { { rarity: string, odds: number } },
	section: Section,
	designs: { { id: string, odds: number } },
	repeatCoins: number,
}

-- (the wheel's MYTHIC colour, LuckConfig.Mythic: one word, one colour in the whole game)
local MYTHIC: Section = { name = "MYTHIC", theme = "CHRISTMAS", colour = Color3.fromRGB(235, 40, 78) }

-- These things with this chance in all, each as likely as the next.
local function evenly(ids: { string }, odds: number): { { id: string, odds: number } }
	local list = {}
	for _, id in ipairs(ids) do
		table.insert(list, { id = id, odds = odds / #ids })
	end
	return list
end
local CHRISTMAS = { "FreshBaked", "UglySweater", "GiftWrapped", "SpaceRock", "YuleLog", "CandyCane", "Icicle", "FairyLights", "SantaWraps", "SantaSleeves",
	"SantaBelt", "SantaHat", "SantaSinglet" }

PlateDesignConfig.Crates = {
	{ id = "WinterCrate", name = "WINTER CRATE", colour = Color3.fromRGB(78, 150, 220),
		trim = Color3.fromRGB(176, 230, 255), material = Enum.Material.Ice, picture = "rbxassetid://134888683607207",
		section = MYTHIC,
		designs = evenly(CHRISTMAS, 0.03),
		normal = {
			{ rarity = "Common", odds = 0.45 }, { rarity = "Uncommon", odds = 0.25 }, { rarity = "Rare", odds = 0.14 },
			{ rarity = "Epic", odds = 0.08 }, { rarity = "Legendary", odds = 0.05 },
		},
		repeatCoins = 8000 },
	{ id = "GoldenWinterCrate", name = "GOLDEN CRATE", colour = Color3.fromRGB(226, 164, 44),
		trim = Color3.fromRGB(255, 226, 120), material = Enum.Material.Foil,
		picture = "rbxassetid://131078755593347",
		section = MYTHIC,
		designs = evenly(CHRISTMAS, 0.06),
		normal = {
			{ rarity = "Common", odds = 0.27 }, { rarity = "Uncommon", odds = 0.23 }, { rarity = "Rare", odds = 0.2 },
			{ rarity = "Epic", odds = 0.14 }, { rarity = "Legendary", odds = 0.1 },
		},
		repeatCoins = 8000 },
} :: { Crate }

-- The chance a crate gives one of its own things.
function PlateDesignConfig.ownOdds(crate: Crate): number
	local total = 0
	for _, entry in ipairs(crate.designs) do
		total += entry.odds
	end
	return total
end

-- The chance of each ordinary rarity as a whole (its own things are a section of their own: ownOdds).
function PlateDesignConfig.rarityOdds(crate: Crate, rarity: string): number
	local total = 0
	for _, entry in ipairs(crate.normal) do
		if entry.rarity == rarity then
			total += entry.odds
		end
	end
	return total
end

for _, crate in ipairs(PlateDesignConfig.Crates) do
	local total = PlateDesignConfig.ownOdds(crate)
	for _, entry in ipairs(crate.normal) do
		total += entry.odds
	end
	assert(math.abs(total - 1) < 1e-9, "[PlateDesignConfig] a crate's chances do not add up to 1")
	for _, entry in ipairs(crate.designs) do
		assert(entry.odds == crate.designs[1].odds, "[PlateDesignConfig] things of one rarity must have the same chance")
	end
	for i = 2, #crate.normal do
		assert(PlateDesignConfig.rarityOdds(crate, crate.normal[i].rarity) < PlateDesignConfig.rarityOdds(crate, crate.normal[i - 1].rarity),
			"[PlateDesignConfig] a rarer thing must have a smaller chance")
	end
	assert(PlateDesignConfig.ownOdds(crate) < crate.normal[#crate.normal].odds, "[PlateDesignConfig] Mythic must be rarer than Legendary")
end

-- The section of the crate a design comes from (MYTHIC), or nil for one that is in no crate (Deep Freeze).
function PlateDesignConfig.sectionOf(id: string): Section?
	for _, crate in ipairs(PlateDesignConfig.Crates) do
		for _, entry in ipairs(crate.designs) do
			if entry.id == id then
				return crate.section
			end
		end
	end
	return nil
end

-- The same for a piece of gear, by its look ("santa_hat"): nil for all ordinary gear, whose rarity says it.
function PlateDesignConfig.sectionOfGear(look: string): Section?
	for _, design in ipairs(PlateDesignConfig.Designs) do
		if design.gear == look then
			return PlateDesignConfig.sectionOf(design.id)
		end
	end
	return nil
end

-- The season crate with this id, or nil. Safe with anything a client or a save holds.
function PlateDesignConfig.crate(id: any): Crate?
	for _, crate in ipairs(PlateDesignConfig.Crates) do
		if crate.id == id then
			return crate
		end
	end
	return nil
end

-- What a roll of `pick` (0 to 1) gives: one of the crate's own things, or else a rarity of ordinary gear.
function PlateDesignConfig.roll(crate: Crate, pick: number): (Design?, string?)
	local upTo = 0
	for _, entry in ipairs(crate.designs) do
		upTo += entry.odds
		if pick < upTo then
			return PlateDesignConfig.find(entry.id), nil
		end
	end
	for _, entry in ipairs(crate.normal) do
		upTo += entry.odds
		if pick < upTo then
			return nil, entry.rarity
		end
	end
	return nil, crate.normal[1].rarity
end

-- "9%", or "7.4%" when it is not a whole one: the chances shown are the real ones.
function PlateDesignConfig.percent(odds: number): string
	local tenths = math.floor(odds * 1000 + 0.5)
	return if tenths % 10 == 0 then string.format("%d%%", tenths // 10) else string.format("%.1f%%", tenths / 10)
end

-- "8,000 COINS": what plates or a bar you already have pay.
-- The same, never rounded away: four more decimals than its first real digit ("1.8583%"), as Roblox asks where something is
-- sold for Robux.
function PlateDesignConfig.exact(odds: number): string
	local percent = odds * 100
	if percent <= 0 then
		return "0%"
	end
	local decimals = 4 + math.max(0, -math.floor(math.log10(percent) + 1e-9))
	local text = string.format("%." .. decimals .. "f", percent)
	return (string.gsub(string.gsub(text, "0+$", ""), "%.$", "")) .. "%"
end

function PlateDesignConfig.repeatText(crate: Crate): string
	return string.format("%d,%03d COINS", crate.repeatCoins // 1000, crate.repeatCoins % 1000)
end

-- What a design is, in capitals: "PLATES", "BAR" or "GEAR".
function PlateDesignConfig.kindWord(design: Design): string
	return if design.kind == "Bar" then "BAR" elseif design.kind == "Gear" then "GEAR" else "PLATES"
end

-- Its whole name: "FRESH BAKED PLATES", "CANDY CANE BAR", "SANTA HAT".
function PlateDesignConfig.fullName(design: Design): string
	return if design.kind == nil then design.name .. " PLATES" else design.name
end

-- A design's picture; gear has its item's own (ItemIconConfig).
function PlateDesignConfig.pictureOf(design: Design): string?
	return if design.gear then ItemIconConfig.icon(design.gear) else design.picture
end

-- Whether everything in a crate can be given (its reward on the pass says SOON until then).
function PlateDesignConfig.crateReady(id: any): boolean
	local crate = PlateDesignConfig.crate(id)
	if crate == nil then
		return false
	end
	for _, entry in ipairs(crate.designs) do
		if not PlateDesignConfig.ready(entry.id) then
			return false
		end
	end
	return true
end

function PlateDesignConfig.find(id: any): Design?
	for _, design in ipairs(PlateDesignConfig.Designs) do
		if design.id == id then
			return design
		end
	end
	return nil
end

-- The design that is this piece of gear (a ShopConfig id), or nil.
function PlateDesignConfig.ofGear(look: any): Design?
	for _, design in ipairs(PlateDesignConfig.Designs) do
		if design.gear ~= nil and design.gear == look then
			return design
		end
	end
	return nil
end

-- Whether a design can really be given and shown.
function PlateDesignConfig.ready(id: any): boolean
	local design = PlateDesignConfig.find(id)
	return design ~= nil and (design.assetId ~= nil or design.gear ~= nil)
end

-- Whether any design can: before that the game shows nothing about plate designs.
function PlateDesignConfig.any(): boolean
	for _, design in ipairs(PlateDesignConfig.Designs) do
		if design.assetId ~= nil then
			return true
		end
	end
	return false
end

return PlateDesignConfig
