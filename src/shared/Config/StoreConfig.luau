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

-- Sold where it is used, not in the STORE (StoreConfig.Extras). `testId`: the Studio test sale's product id, never a real one.
export type Extra = { id: number, testId: number, name: string, thanks: string, picture: string, colour: Color3, deep: Color3 }
export type Item = {
	key: string, kind: "Pass" | "Product", id: number, where: "Store" | "Bag", name: string,
	short: string, -- on the store's tile: one line
	about: string, -- on its own card
	picture: string, colour: Color3, deep: Color3,
	person: string?,
	points: { { string } }?, -- three facts for its card: big words, small words (a pack shows its moves instead)
	thanks: string?, -- once it is theirs: what it does now and where (a pack's card says that for each move, client UI/PurchaseCard)
}


local StoreConfig = {}

local rgb = Color3.fromRGB
local PACK_ABOUT = "You get all three moves now, with no spins. They also open %s quest line, where you earn the gear."

StoreConfig.Items = {
	{
		key = "PackSenpu", kind = "Pass", id = 2134419659, where = "Store", person = "Senpu", name = "DLC 1: HARUKI SENPU",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://86342731817276", colour = rgb(255, 146, 40), deep = rgb(160, 66, 8),
	},
	{
		key = "PackWukong", kind = "Pass", id = 2134761155, where = "Store", person = "Wukong", name = "DLC 2: SUN WUKONG",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://136798246088465", colour = rgb(250, 196, 40), deep = rgb(170, 84, 10),
	},
	{
		key = "PackRyo", kind = "Pass", id = 2134379733, where = "Store", person = "Ryo", name = "DLC 3: RYO TACHI",
		short = "His 3 moves and his quest line", about = string.format(PACK_ABOUT, "his"),
		picture = "rbxassetid://91928742343729", colour = rgb(120, 124, 170), deep = rgb(34, 34, 58),
	},
	{
		key = "PackBrunhild", kind = "Pass", id = 2134774982, where = "Store", person = "Brunhild", name = "DLC 4: BRUNHILD",
		short = "Her 3 moves and her quest line", about = string.format(PACK_ABOUT, "her"),
		picture = "rbxassetid://99225290965631", colour = rgb(226, 74, 110), deep = rgb(116, 20, 52),
	},
	{
		-- (GAME_DESIGN §40.3, decided 2026-11-19: only the basic openings; the first time a cutscene comes it always plays)
		key = "SkipSpin", kind = "Pass", id = 2134813052, where = "Store", name = "SKIP SPIN",
		short = "See what you won at once", about = "Crates and Russ Swole's spins show what you won at once. A Legendary's cutscene still plays the first time you get it.",
		picture = "rbxassetid://95599503509689", colour = rgb(90, 170, 250), deep = rgb(26, 74, 160),
		points = { { "CRATES", "Open and show what you won at once" }, { "SPINS", "Land at once" }, { "CUTSCENES", "Still play the first time you get a Legendary" } },
		thanks = "Crates and spins show what you won at once. Turn it on or off in SETTINGS.",
	},
	{
		-- (GAME_DESIGN §41.5: more food at once, never a bigger boost)
		key = "ExtraPan", kind = "Pass", id = 2134897020, where = "Store", name = "SECOND PAN",
		short = "Cook two things at the same time", about = "The chef at W Chews cooks two things for you at the same time, like steaks and meet meals. Your boosts stay the same size.",
		picture = "rbxassetid://130315068209236", colour = rgb(236, 96, 60), deep = rgb(130, 30, 14),
		points = { { "2 PANS", "Cook two things at the same time" }, { "MIX THEM", "Steaks on one, meet meals on the other" }, { "SAME BOOSTS", "More food, never a bigger boost" } },
		thanks = "Go to the chef at W Chews. He cooks two things at once for you now.",
	},
	{
		key = "StrongmanAlert", kind = "Pass", id = 2134683224, where = "Store", name = "STRONGMAN ALERT",
		short = "Know when he comes, and teleport to him", about = "The Wandering Strongman comes for 10 minutes and sells flasks that raise the stats you gain. You get a message when he comes, or when you join while he is here, with a button that takes you to him.",
		picture = "rbxassetid://129447860715035", colour = rgb(170, 100, 240), deep = rgb(70, 26, 130),
		points = { { "A MESSAGE", "When he comes, or when you join while he is here" }, { "A GO BUTTON", "Takes you straight to him" }, { "10 MINUTES", "Then he is gone again" } },
		thanks = "A message comes up when the strongman is here. Press GO on it and you are with him.",
	},
	{
		key = "TitanFuel", kind = "Product", id = 3754955533, where = "Bag", name = "TITAN FUEL",
		short = "+50% to all stat gains, forever", about = "You gain 50% more Competition Number and technique from racks and meets, forever. It adds to steaks, meet meals and flasks. Only sold here.",
		picture = "rbxassetid://92507390126091", colour = rgb(250, 206, 36), deep = rgb(150, 84, 6),
		points = { { "+50% FROM RACKS", "Competition Number and technique" }, { "+50% FROM MEETS", "Competition Number and technique" }, { "FOREVER", "It never runs out" } },
		thanks = "It is on already and never runs out: racks and meets give 50% more Competition Number and technique.",
	},
} :: { Item }

--[[
	What happens on the buyer's own body when it is theirs (server Economy/PurchaseShow, client UI/BigMoment): `move` (CelebrationConfig),
	`style` = the hand its name is written in (client UI/MomentTitles), `titleAt` = when, in seconds, and `titleTo` = when it goes (else just before the end). Not on this list: no scene, only a small card (client UI/PurchaseCard).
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
--[[
	SMALL THINGS BOUGHT AGAIN AND AGAIN, on the screen where they are used (user 2026-12-30: "Add a robux option to buy another Luck
	spin, make it 50 robux ... and add a 'reset daily quest' for 250 Robux Players can only reset it once a day"; server
	Economy/ExtraService). Developer Products; no scene, only the screen itself, or a small note when that screen is shut.
	LuckSpin IS A PAID RANDOM ITEM: the server never offers it where that isn't allowed (PolicyCheck).
]]
StoreConfig.Extras = {
	LuckSpin = {
		id = 3756746222, testId = -4, name = "LUCK SPIN", thanks = "Use it at the Wheel of Luck, in the back room of W Chews.",
		picture = "rbxassetid://81528373953739", colour = rgb(250, 196, 40), deep = rgb(150, 84, 6),
	},
	QuestReset = {
		id = 3756746231, testId = -5, name = "QUEST RESET", thanks = "Finished daily quests are new again. Press QUESTS, then TODAY.",
		picture = "rbxassetid://92051820544301", colour = rgb(74, 176, 255), deep = rgb(22, 92, 206),
	},
	-- (user 2027-01-01: "add a skip cook option for players who want to buy and skip the cooking cooldown, make it 250 Robux": from the
	-- chef at W Chews, while something is cooking. It is the same cook skip the battle pass gives, and it is used at once)
	CookSkip = {
		id = 3758260460, testId = -6, name = "COOK SKIP", thanks = "It waits for you. Ask the chef at W Chews to skip the wait.",
		picture = "rbxassetid://130315068209236", colour = rgb(236, 96, 60), deep = rgb(130, 30, 14),
	},
} :: { [string]: Extra }

-- Where the body a buyer of Titan Fuel swells up to waits (server Economy/TitanBody, client Meet/ShowMoves).
StoreConfig.TitanBodies = "TitanBodies"

-- The attribute that says what coloured name a player has: "Gold" (PREMIUM) or "Rainbow" (PREMIUM PLUS), for everybody (user
-- 2026-12-30; client UI/GoldName, server PassService.nameLook). Nothing else that is sold gives one.
StoreConfig.GoldName = "GoldName"

-- What the attribute on a player is called that says (for their own screens only) that they own `key`.
function StoreConfig.attribute(key: string): string
	return "Owns" .. key
end

-- The admin's BUY TEST (server Admin/AdminBuy, on their own practice copy of the save): on for this player alone. Only the server sets it,
-- and what a client writes here never reaches the server.
StoreConfig.TestSale = "TestSale"
function StoreConfig.testing(player: Player): boolean
	return player:GetAttribute(StoreConfig.TestSale) == true
end

-- Whether this player can buy it at all: made on Roblox, or they are testing.
function StoreConfig.onSale(item: { id: number }, player: Player): boolean
	return item.id ~= 0 or StoreConfig.testing(player)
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
