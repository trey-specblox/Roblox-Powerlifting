--!strict
--[[
	StoreConfig
	Shared / Config

	EVERYTHING SOLD FOR ROBUX besides the battle pass's premium (user 2026-12-28: "i want to add a store button ... Premium,
	Premium Plus, Naruto Character Pack ..."; GAME_DESIGN §57). The STORE screen, the strongman's bag, the server's checks and
	what a purchase gives all read this list.

		kind "Pass"     a game pass: bought once, owned for good, and it shows on the game's Store page on Roblox. Whether a
		                player owns it is always asked from Roblox (PassService), never kept by us
		kind "Product"  a Developer Product, not on the Store page: TITAN FUEL, "only accessable when you talk to the ...
		                strongman". Kept in the save (boosts.titan)
		id              Roblox's own number. 0: not made on Roblox yet, so its button says SOON
		person          a character pack: gives that character's walk-out, celebration and fail (GymQuestConfig.Lines), which
		                opens their quest line. NEVER THE GEAR: that is always earned (Robux never buys stats, except TITAN FUEL)
		where           "Store" (the STORE screen) or "Bag" (the strongman's bag only)

	NOTHING HERE IS RANDOM, so everybody may buy it (premium holds crates and has its own check: BattlePassService).
	The prices are Roblox's own; the screens ask for them.
	NAMES: our own characters' names only, never an anime's (GAME_DESIGN, copyright). The packs are numbered
	(user 2026-12-28: "lets name the anime character pass or pack, DLC 1, DLC, 2 Etc"): the next character is DLC 5.
]]

export type Item = {
	key: string, kind: "Pass" | "Product", id: number, where: "Store" | "Bag", name: string,
	short: string, -- on the store's tile: one line
	about: string, -- on its own card
	picture: string, colour: Color3, deep: Color3,
	person: string?,
	points: { { string } }?, -- three facts for its card: big words, small words (a pack shows its moves instead)
	thanks: string, -- under its name once it is theirs
}

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local StoreConfig = {}

local rgb = Color3.fromRGB
local PACK_ABOUT = "You get all three moves now, with no spins. They also open %s quest line, where you earn the gear."

StoreConfig.Items = {
	{
		key = "PackSenpu", kind = "Pass", id = 2134419659, where = "Store", person = "Senpu", name = "DLC 1: HARUKI SENPU",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://86342731817276", colour = rgb(255, 146, 40), deep = rgb(160, 66, 8),
		thanks = "Pick the moves in EMOTES. Haruki has a quest for you!",
	},
	{
		key = "PackWukong", kind = "Pass", id = 2134761155, where = "Store", person = "Wukong", name = "DLC 2: SUN WUKONG",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://136798246088465", colour = rgb(250, 196, 40), deep = rgb(170, 84, 10),
		thanks = "Pick the moves in EMOTES. Wukong has a quest for you!",
	},
	{
		key = "PackRyo", kind = "Pass", id = 2134379733, where = "Store", person = "Ryo", name = "DLC 3: RYO TACHI",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://91928742343729", colour = rgb(120, 124, 170), deep = rgb(34, 34, 58),
		thanks = "Pick the moves in EMOTES. Ryo has a quest for you!",
	},
	{
		key = "PackBrunhild", kind = "Pass", id = 2134774982, where = "Store", person = "Brunhild", name = "DLC 4: BRUNHILD",
		short = "Her 3 moves and her quest line", about = string.format(PACK_ABOUT, "her"),
		picture = "rbxassetid://99225290965631", colour = rgb(226, 74, 110), deep = rgb(116, 20, 52),
		thanks = "Pick the moves in EMOTES. Brunhild has a quest for you!",
	},
	{
		-- (GAME_DESIGN §40.3, decided 2026-11-19: only the basic openings; the first time a cutscene comes it always plays)
		key = "SkipSpin", kind = "Pass", id = 2134813052, where = "Store", name = "SKIP SPIN",
		short = "See what you won at once", about = "Crates and Hype Man's spins show what you won at once. A Legendary's cutscene still plays the first time you get it.",
		picture = "rbxassetid://95599503509689", colour = rgb(90, 170, 250), deep = rgb(26, 74, 160),
		points = { { "CRATES", "Open and show what you won at once" }, { "SPINS", "Land at once" }, { "CUTSCENES", "Still play the first time you get a Legendary" } },
		thanks = "Crates and spins finish at once from now on.",
	},
	{
		-- (GAME_DESIGN §41.5: more food at once, never a bigger boost)
		key = "ExtraPan", kind = "Pass", id = 2134897020, where = "Store", name = "SECOND PAN",
		short = "Cook two things at the same time", about = "The chef at W Chews cooks two things for you at the same time, like steaks and meet meals. Your boosts stay the same size.",
		picture = "rbxassetid://130315068209236", colour = rgb(236, 96, 60), deep = rgb(130, 30, 14),
		points = { { "2 PANS", "Cook two things at the same time" }, { "MIX THEM", "Steaks on one, meet meals on the other" }, { "SAME BOOSTS", "More food, never a bigger boost" } },
		thanks = "Talk to the chef at W Chews: he has two pans for you.",
	},
	{
		key = "StrongmanAlert", kind = "Pass", id = 2134683224, where = "Store", name = "STRONGMAN ALERT",
		short = "Know when he comes, and teleport to him", about = "The Wandering Strongman comes for 10 minutes and sells flasks that raise the stats you gain. You get a message when he comes, or when you join while he is here, with a button that takes you to him.",
		picture = "rbxassetid://129447860715035", colour = rgb(170, 100, 240), deep = rgb(70, 26, 130),
		points = { { "A MESSAGE", "When he comes, or when you join while he is here" }, { "A GO BUTTON", "Takes you straight to him" }, { "10 MINUTES", "Then he is gone again" } },
		thanks = "You get a message the moment he comes.",
	},
	{
		key = "TitanFuel", kind = "Product", id = 3754955533, where = "Bag", name = "TITAN FUEL",
		short = "+50% to all stat gains, forever", about = "You gain 50% more Competition Number and technique from racks and meets, forever. It adds to steaks, meet meals and flasks. Only sold here.",
		picture = "rbxassetid://92507390126091", colour = rgb(250, 206, 36), deep = rgb(150, 84, 6),
		points = { { "+50% FROM RACKS", "Competition Number and technique" }, { "+50% FROM MEETS", "Competition Number and technique" }, { "FOREVER", "It never runs out" } },
		thanks = "+50% to all stats you gain, forever.",
	},
} :: { Item }

--[[
	What happens on the buyer's own body when it is theirs (server Economy/PurchaseShow, client UI/BigMoment): `move` (CelebrationConfig),
	`style` = the hand its name is written in (client UI/MomentTitles), `titleAt` = when, in seconds, and `titleTo` = when it goes (else just before the end). Without a `move`: a flex (EmoteConfig).
]]
StoreConfig.Shows = {
	PackSenpu = { move = "TheWholeGale", style = "Senpu", titleAt = 2.2 },
	PackWukong = { move = "TheKingWakes", style = "Wukong", titleAt = 1.9 },
	PackRyo = { move = "TheLastEclipse", style = "Ryo", titleAt = 5.7 },
	PackBrunhild = { move = "TheQueensStone", style = "Brunhild", titleAt = 2.5 },
	Premium = { move = "TheGoldBelt", style = "Premium", titleAt = 3.05 },
	PremiumPlus = { move = "TheGoldBelt", style = "Premium", titleAt = 3.05 },
	TitanFuel = { move = "TheTitanFuel", style = "Titan", titleAt = 4.6, titleTo = 7.6 },
} :: { [string]: { move: string, style: string, titleAt: number, titleTo: number? } }
-- Where the body a buyer of Titan Fuel swells up to waits (server Economy/TitanBody, client Meet/ShowMoves).
StoreConfig.TitanBodies = "TitanBodies"
StoreConfig.Flexes = { SkipSpin = "TrapSlap", ExtraPan = "BeltTighten", StrongmanAlert = "DoubleBiceps" } :: { [string]: string }

-- The attribute of anyone who bought anything at all: a gold name for everybody (client UI/GoldName).
StoreConfig.GoldName = "GoldName"

-- What the attribute on a player is called that says (for their own screens only) that they own `key`.
function StoreConfig.attribute(key: string): string
	return "Owns" .. key
end

-- Whether it can be bought at all: made on Roblox, or the Studio test sale is on.
function StoreConfig.onSale(item: Item): boolean
	return item.id ~= 0 or (RunService:IsStudio() and Workspace:GetAttribute("StudioTestSale") == true)
end

function StoreConfig.find(key: any): Item?
	for _, item in ipairs(StoreConfig.Items) do
		if item.key == key then
			return item
		end
	end
	return nil
end

return StoreConfig
