--!strict
--[[
	RareStrongmanConfig
	Shared / Config

	The rare strongman on the beach and his Stat Gain Boosters (GAME_DESIGN §40.1 and §45).

	THE USER'S DESIGN, kept as said:
	- 2026-11-18/19: "I wont name it steroids but the strongman gym, im gonna have it where a rare npc spawns, and sells
	  Stat gain boosters, any stat they gain gets boosted ... the "Tp" notification ... limited stock ... only half the
	  player count can get it"; "NPC boosters will be for coins".
	- 2026-12-07: he disappears after 10 minutes; when he spawns he is doing the Hercules Hold (on his own rig); walk up
	  and he says "Can't you see I'm busy?"; you ask "What's your secret?"; he says "Check my bag, I'll sell you my
	  secret"; the shop is a look inside a big duffel bag. Three boosters (+15 / +30 / +50%); the player picks how long
	  each lasts (longer costs more); players can BULK BUY (and later resell, once trading exists); the stock is HALF THE
	  PLAYERS = the total number of boosters he has (the user picked this reading); ONE booster active at a time (the
	  same size adds its time, a bigger one replaces a smaller); he appears at a 5% chance each hour (user: "Yes, 5% each
	  hour": about once every 20 hours of a server's life).
	- NOT called steroids or anything like it: Roblox bans drug references. The items are "Stat Gain Boosters", shown as
	  supplement tubs.

	The server decides everything: when he comes, the stock, every price and every purchase.
]]

local RareStrongmanConfig = {}

RareStrongmanConfig.DisplayName = "The Wandering Strongman"

-- What his boosters are called and look like (user 2026-12-07: "Lets name it "Experiment 861" Just because"; "Lets make
-- them flask, like a lab flask, small one, medium one, large one"; "Glowing flask"). The ids stay Small / Big / Huge
-- (saved in inventories). Then (2026-12-07): "Make the green one a tiny tube flask, and make it where its expierement 861,
-- 862, 863": each size has its own number.
RareStrongmanConfig.ItemName = "EXPERIMENT 861-863"

-- When he comes: a SpawnChance roll at every full hour of the clock, in each server by itself (user 2026-12-28: "10% every
-- hour"; it was 5%, and an hour after the server opened, which a short-lived server never reached). He stays StaySeconds.
RareStrongmanConfig.RollEverySeconds = 3600
RareStrongmanConfig.SpawnChance = 0.10
RareStrongmanConfig.StaySeconds = 600
-- In Studio (tests only): roll every StudioRollEverySeconds at StudioSpawnChance (workspace attribute
-- "StudioStrongmanSpawn" = true spawns him at once; the admin panel's SPAWN STRONGMAN does the same anywhere).
RareStrongmanConfig.StudioRollEverySeconds = 3600
RareStrongmanConfig.StudioSpawnChance = 0

-- The stock: half the players in the server when he arrives (at least 1), boosters in total, any sizes.
function RareStrongmanConfig.stockFor(playerCount: number): number
	return math.max(1, math.floor(playerCount / 2))
end

-- The boosters. `percent` raises EVERY stat gain (training and meets) while it runs.
export type Booster = { id: string, name: string, sizeName: string, percent: number, colour: Color3, icon: string, prices: { [number]: number } }
RareStrongmanConfig.Boosters = {
	{
		id = "Small", name = "EXPERIMENT 861", sizeName = "SMALL TEST TUBE", percent = 15, colour = Color3.fromRGB(110, 220, 90),
		icon = "rbxassetid://100953944985550", -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; the Blender pictures were art/scripts/build_duffel_shop_01.py, rbxassetid://97540157768861)
		prices = { [120] = 7500, [240] = 15000, [360] = 22500, [720] = 45000 },
	},
	{
		id = "Big", name = "EXPERIMENT 862", sizeName = "MEDIUM FLASK", percent = 30, colour = Color3.fromRGB(70, 150, 255),
		icon = "rbxassetid://80263436577050", -- (was rbxassetid://133031927702644)
		prices = { [120] = 13500, [240] = 27000, [360] = 40000, [720] = 80000 },
	},
	{
		id = "Huge", name = "EXPERIMENT 863", sizeName = "LARGE FLASK", percent = 50, colour = Color3.fromRGB(255, 186, 40),
		icon = "rbxassetid://124821489335562", -- (was rbxassetid://101213177813676)
		prices = { [120] = 30000, [240] = 60000, [360] = 90000, [720] = 180000 },
	},
} :: { Booster }

-- How long a booster can last (minutes): the player picks one (user: "pick how long they want the boost to last").
-- HOURS, NOT MINUTES (user 2026-12-28: "these stat buffs will be useess ... for hours. a local meet goes over 10 minutes"): each
-- length is twelve times what it was (10, 20, 30 and 60 minutes), at the same price.
RareStrongmanConfig.Durations = { 120, 240, 360, 720 }
-- What a flask from before that day lasts now (players may still hold some: { type = "Booster", minutes = 10 }).
local OLD_LENGTHS: { [number]: number } = { [10] = 120, [20] = 240, [30] = 360, [60] = 720 }
-- One booster runs at a time; the same size adds its time, but never past this many minutes from now.
RareStrongmanConfig.MaxStackMinutes = 72 * 60
-- The most a booster raises gains (the biggest is +50%), so bulk buying cannot run away (user: "One active").
RareStrongmanConfig.CapPercent = 50
-- The most of one kind bought in one go (the stock is the real limit).
RareStrongmanConfig.MaxPerPurchase = 50

function RareStrongmanConfig.booster(id: any): Booster?
	for _, b in ipairs(RareStrongmanConfig.Boosters) do
		if b.id == id then
			return b
		end
	end
	return nil
end

function RareStrongmanConfig.isDuration(minutes: any): boolean
	return typeof(minutes) == "number" and table.find(RareStrongmanConfig.Durations, minutes) ~= nil
end

-- The minutes a flask lasts, from what its saved item says (an old one lasts as long as a new one of its kind).
function RareStrongmanConfig.minutesOf(saved: any): number
	if typeof(saved) ~= "number" then
		return 0
	end
	return OLD_LENGTHS[saved] or saved
end

-- "2 HOURS".
function RareStrongmanConfig.lengthText(saved: any): string
	local hours = RareStrongmanConfig.minutesOf(saved) / 60
	return string.format("%g HOUR%s", hours, if hours == 1 then "" else "S")
end

function RareStrongmanConfig.price(id: any, minutes: any): number?
	local b = RareStrongmanConfig.booster(id)
	if b == nil or not RareStrongmanConfig.isDuration(minutes) then
		return nil
	end
	return b.prices[minutes]
end

-- The Titan Pass (user 2026-12-07: "Build it as asked, new name"): a Robux game pass, +50% to EVERY stat gain forever,
-- on top of boosters. NOT BUILT YET beyond the saved flag: the game pass must be created first (its id goes here).
RareStrongmanConfig.TitanPass = { percent = 50 } -- (TITAN FUEL; sold in his bag, StoreConfig)

-- Talking to him (CoachDialogue). Voice lines: ElevenLabs (art/sounds/rare_strongman_voice.json).
RareStrongmanConfig.Lines = {
	busy = "Can't you see I'm busy?",
	ask = "What's your secret?",
	leave = "Never mind.",
	bag = "Check my bag... I'll sell you my secret.",
	soldOut = "Bag's empty. Catch me next time.",
}
RareStrongmanConfig.Voice = {
	busy = "rbxassetid://105530129999766",
	bag = "rbxassetid://108469323925516",
	soldOut = "rbxassetid://112841947141376",
}
-- The shop's background: the open duffel bag render (art/scripts/build_duffel_shop_01.py, 1920x1080).
RareStrongmanConfig.BagImage = "rbxassetid://123622201694424"
RareStrongmanConfig.TalkDistance = 14 -- studs from him to buy (the server checks it)

return RareStrongmanConfig
