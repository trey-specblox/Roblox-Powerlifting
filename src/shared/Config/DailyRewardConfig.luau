--!strict
--[[
	DailyRewardConfig
	Shared / Config

	The DAILY LOGIN REWARDS and PLAYTIME REWARDS (GAME_DESIGN §47, user 2026-12-19, from their two reference pictures):

		- a calendar of up to 30 days: claim one day per UTC day; a missed day starts again at Day 1 (user: "Back to
		  Day 1"); after the last day it starts again at Day 1
		- the rewards change every month (user: "many new rewards every month"): swap the `Calendar` table below
		- Day 7 at release: a special singlet (user: "a tung tung sahur singlet"). ITS DESIGN IS NOT DECIDED, so Day 7
		  gives a Singlet crate + coins for now; the `ReleaseSinglet` entry says where it goes once it exists
		- playtime tiers: minutes connected in one UTC day (counted by the server, so rejoining can't farm them), each
		  tier once a day
		- NEVER Competition Number (strength): GAME_DESIGN §34.2 (FINAL) forbids it from login rewards

	The amounts are [PROVISIONAL] (Claude's draft 2026-12-19, sized from the economy: a finished meet pays 5,000-10,000
	coins, a gear crate costs 5,000, a small 10-minute Stat Gain Booster 7,500).

	A reward is a list of one or two grants:
		{ kind = "Coins", amount = n }
		{ kind = "Spins", count = n }                       luck wheel spins (never lost to the banked-spin cap)
		{ kind = "Booster", size = "Small"|"Big"|"Huge", minutes = 120|240|360|720 }   a Stat Gain Booster into the Inventory
		{ kind = "Crate", crate = <GearStatsConfig crate id> | "Random" }        an unopened gear crate into the Inventory
		{ kind = "CoinBoost", factor = 1.25|1.5|2, meets = n }   more coins from your next n meets (user 2026-12-19:
		                                                        "playtime just be a money multiplier ... by meets")
		{ kind = "LuckBoost", minutes = n }                 the x2 luck boost (RankConfig.LuckBoost) for n minutes
		{ kind = "Mystery", pool = "Small"|"Big" }          one random grant from MysteryPools, rolled by the server
		                                                    (user: "add random rewards as well, like luck spins, luck
		                                                    boost, coins, crates"); free, never bought, so no betting
	The server makes every grant (DailyRewardService); a client only asks to claim.

	COIN BOOSTS (by meets, never by time, so one is never wasted on a session without a meet): they wait until used; a
	meet that pays you coins uses ONE meet of your BIGGEST boost and multiplies that meet's coins by it (with the gym
	owner's bond bonus, LocalMeetService). They never multiply each other, and never touch strength, cheering coins or
	these rewards' own coins.
]]

local DailyRewardConfig = {}

export type Grant = { kind: string, amount: number?, count: number?, size: string?, minutes: number?, crate: string?,
	factor: number?, meets: number?, pool: string?, item: string? }
export type Day = { grants: { Grant }, big: boolean? }
export type Tier = { id: string, minutes: number, label: string, grants: { Grant } }

local function coins(amount: number): Grant
	return { kind = "Coins", amount = amount }
end
local function spins(count: number): Grant
	return { kind = "Spins", count = count }
end
local function booster(size: string, minutes: number): Grant
	return { kind = "Booster", size = size, minutes = minutes }
end
local function crate(id: string): Grant
	return { kind = "Crate", crate = id }
end
local function coinBoost(factor: number, meets: number): Grant
	return { kind = "CoinBoost", factor = factor, meets = meets }
end
local function luckBoost(minutes: number): Grant
	return { kind = "LuckBoost", minutes = minutes }
end
local function mystery(pool: string): Grant
	return { kind = "Mystery", pool = pool }
end
-- A gear look (ShopConfig id) to own; one already owned pays ReleaseSinglet.FallbackCoins instead (DailyRewardService).
local function item(id: string): Grant
	return { kind = "Item", item = id }
end

-- The coin boost sizes a grant may give (the server refuses any other).
DailyRewardConfig.CoinBoostFactors = { 1.25, 1.5, 2 }
-- The most meets one size can have waiting.
DailyRewardConfig.MaxBoostMeets = 20

--[[
	The mystery pools: { weight, grant } (a "Coins" grant with `max` rolls a whole amount from `amount` to `max`).
	[PROVISIONAL]. The screen lists what a pool can give, so nobody is surprised.
]]
DailyRewardConfig.MysteryPools = {
	Small = {
		{ weight = 40, grant = { kind = "Coins", amount = 750, max = 1500 } },
		{ weight = 25, grant = spins(1) },
		{ weight = 20, grant = luckBoost(15) },
		{ weight = 15, grant = booster("Small", 120) },
	},
	Big = {
		{ weight = 30, grant = { kind = "Coins", amount = 3000, max = 6000 } },
		{ weight = 20, grant = spins(2) },
		{ weight = 20, grant = luckBoost(30) },
		{ weight = 20, grant = crate("Random") },
		{ weight = 10, grant = booster("Big", 120) },
	},
} :: { [string]: { { weight: number, grant: any } } }

-- The pictures drawn for rewards with no game model: flat 2D drawings (art/scripts/draw_reward_icons_01.py,
-- art/ui/rewards/). "" = not uploaded yet: the screen draws a stand-in.
DailyRewardConfig.Icons = {
	-- (2026-12-19: the ElevenLabs game-icon set the user liked; the drawn ones were 102112723606704 / 86426187184772)
	LuckWheel = "rbxassetid://81528373953739", -- art/ui/rewards/reward_icons.json
	Gift = "rbxassetid://92051820544301",
	LuckBoost = "rbxassetid://138174091356783",
}

-- The claim sound (ElevenLabs Sound Effects, art/sounds/ui/ui_sounds.json; user OK 2026-12-19).
DailyRewardConfig.ClaimSound = { id = "rbxassetid://73359465436369", volume = 0.6 }

-- The month's name, shown on the screen.
DailyRewardConfig.Season = "LAUNCH MONTH"

--[[
	The calendar: index = day. `big` days (every 7th, and the last) get the wide gold tile. Up to two grants a day.
	[PROVISIONAL] amounts.
]]
DailyRewardConfig.Calendar = {
	{ grants = { coins(1500) } },
	{ grants = { spins(1) } },
	{ grants = { coins(2500), booster("Small", 120) } },
	{ grants = { crate("Belt") } },
	{ grants = { coins(4000) } },
	{ grants = { booster("Big", 120), spins(1) } },
	-- Day 7: the release singlet, TTT (see ReleaseSinglet), and coins.
	{ grants = { item("ttt_singlet"), coins(5000) }, big = true },
	{ grants = { coins(3000) } },
	{ grants = { spins(1) } },
	{ grants = { crate("WristWraps") } },
	{ grants = { coins(4500) } },
	{ grants = { booster("Small", 240) } },
	{ grants = { spins(2) } },
	{ grants = { crate("KneeSleeves"), coins(6000) }, big = true },
	{ grants = { coins(5000) } },
	{ grants = { booster("Big", 240) } },
	{ grants = { spins(2) } },
	{ grants = { crate("Random") } },
	{ grants = { coins(7000) } },
	{ grants = { booster("Huge", 120) } },
	{ grants = { crate("Singlet"), spins(2) }, big = true },
	{ grants = { coins(8000) } },
	{ grants = { spins(2) } },
	{ grants = { crate("Belt") } },
	{ grants = { booster("Big", 360) } },
	{ grants = { coins(10000) } },
	{ grants = { spins(3) } },
	{ grants = { crate("WristWraps"), coins(10000) }, big = true },
	{ grants = { booster("Huge", 240) } },
	{ grants = { booster("Huge", 360), coins(20000) }, big = true },
} :: { Day }

DailyRewardConfig.Days = #DailyRewardConfig.Calendar

--[[
	The release singlet (user 2026-12-19: day 7 "a tung tung sahur singlet ... just for release"): the "TTT" singlet: the
	user's own Tung Tung Sahur picture printed on the chest, no text or branding on it. NOT BUILT yet. Once it exists as an
	item, Day 7's first grant becomes it, and a player who already owns it gets `FallbackCoins` instead.
]]
DailyRewardConfig.ReleaseSinglet = { day = 7, itemId = "ttt_singlet", FallbackCoins = 10000 }

-- Playtime tiers: minutes connected today (UTC day): coin boosts by meets and mystery rewards (user 2026-12-19).
-- [PROVISIONAL] sizes.
DailyRewardConfig.Playtime = {
	{ id = "P5", minutes = 5, label = "5 MIN", grants = { mystery("Small") } },
	{ id = "P10", minutes = 10, label = "10 MIN", grants = { coinBoost(1.25, 1) } },
	{ id = "P15", minutes = 15, label = "15 MIN", grants = { mystery("Small") } },
	{ id = "P30", minutes = 30, label = "30 MIN", grants = { coinBoost(1.5, 2) } },
	{ id = "P60", minutes = 60, label = "1 HOUR", grants = { mystery("Big") } },
	{ id = "P120", minutes = 120, label = "2 HOURS", grants = { coinBoost(2, 3), mystery("Big") } },
} :: { Tier }

-- The screen opens by itself this many seconds after joining when today's day or a playtime tier is ready to claim
-- (once per session; not during a lift or a meet turn). User OK 2026-12-19.
DailyRewardConfig.AutoOpenSeconds = 8

-- How often the server adds connected time to the save (seconds), and the most one step may add.
DailyRewardConfig.PlayTickSeconds = 30
DailyRewardConfig.MaxPlayStepSeconds = 120

-- The text key of a coin boost size ("1.25", "1.5", "2"), or nil when it isn't one.
function DailyRewardConfig.boostKey(factor: any): string?
	if typeof(factor) ~= "number" then
		return nil
	end
	for _, allowed in ipairs(DailyRewardConfig.CoinBoostFactors) do
		if math.abs(allowed - factor) < 1e-6 then
			return tostring(allowed)
		end
	end
	return nil
end

-- The day at index `day` (1..Days), or nil.
function DailyRewardConfig.day(day: any): Day?
	if typeof(day) ~= "number" or day ~= math.floor(day) then
		return nil
	end
	return DailyRewardConfig.Calendar[day]
end

-- The playtime tier with this id, or nil. Safe with anything a client sends.
function DailyRewardConfig.tier(id: any): Tier?
	for _, tier in ipairs(DailyRewardConfig.Playtime) do
		if tier.id == id then
			return tier
		end
	end
	return nil
end

return DailyRewardConfig
