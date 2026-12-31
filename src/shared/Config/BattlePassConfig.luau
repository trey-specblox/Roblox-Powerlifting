--!strict
--[[
	BattlePassConfig
	Shared / Config

	THE BATTLE PASS (GAME_DESIGN §35.3, user 2026-11-28: "a 'battlepass' like system ... like the game fortnite. Where
	there is a free section and premium section"). A season of `Tiers` levels, each `XpPerTier` pass XP. The FREE track has
	about half the rewards of PREMIUM (user: "the free pass will maby get only half the amount of premium").

	HOW IT WORKS (built 2026-12-27, the user's overnight list; BattlePassService, PassOperations):
		- pass XP comes from playing, counted by the server (`Xp` below): meets, training, coach quests, gym jobs, the daily
		  reward. Never from coins. The one thing bought with Robux that moves the level is PREMIUM PLUS (50 levels)
		- a level reached unlocks its rewards; the player claims each one (or CLAIM ALL). Premium ones need premium
		- past the last level premium owners get a BONUS level every `Bonus.Xp` (user: after maxing, "more coins, crates")
		- NEVER strength, technique or a gain boost (GAME_DESIGN §35.3: that would be pay to win)
		- a new season number starts everyone at level 0. Rewards reached but never claimed pay `LeftoverCoins` each, so
		  nobody loses what they earned

	[PROVISIONAL], Claude's draft for the user to change: the season's name and length, every XP amount, the coin amounts,
	and what sits on which level.

	SELLING PREMIUM (`Products`, 2026-12-27; ReceiptService, PolicyCheck, BattlePassService): premium lasts one season, so it
	is a Developer Product (bought again next season), not a game pass. Prices (user, 2026-12-27): PREMIUM 599 Robux; PREMIUM
	PLUS 749: half the pass at once (50 levels) and 5 of the season's golden crates ("premium plus lets make it give players half
	the battlepass, + 5 event crates"). While a product's id is 0 its
	button says SOON and nothing can be bought. Premium holds crates (random) and coins (which buy crates), so Roblox's rules
	for paid random items apply: every chance can be read before buying (CrateInside), and a player whose country doesn't allow
	it is never offered it.

	THE PASS IS ON (`Live`, 2026-12-27) with no countdown yet. AT THE GAME'S RELEASE: `Season.startsAt` = that moment, publish.

	A reward whose model isn't uploaded yet shows on the track and says SOON; it can't be claimed, and BattlePassConfig.open
	refuses to open the pass to players while there is one.

	A reward: { kind = "Coins", amount } | { kind = "Crate", crate = "Gear" | "Season" | "Golden", count } |
	{ kind = "CookSkip", count } | { kind = "Title", title = <RankConfig title id> } | { kind = "Plates", name, plates = <PlateDesignConfig id> };
	`special` = the season's top reward (drawn bigger, shining).
]]

local RunService = game:GetService("RunService")

local PlateDesignConfig = require(script.Parent:WaitForChild("PlateDesignConfig"))

export type Reward = { kind: string, amount: number?, crate: string?, count: number?, title: string?, name: string?,
	special: boolean?, plates: string? }
export type Tier = { free: Reward?, premium: Reward }

local BattlePassConfig = {}

BattlePassConfig.Season = {
	number = 1,
	name = "WINTER LIFT", -- [PROVISIONAL]
	days = 45, -- [PROVISIONAL]
	-- When the countdown starts (Unix seconds; the server's clock). 0 = not yet: the pass runs, and the screen says that it ends
	-- `days` after the release (user 2026-12-27: "publish the battlepass, but when i say the game is released, then start the
	-- countdown"). AT THE RELEASE: put that moment here and publish; levels and purchases stay.
	startsAt = 0,
	-- The PlateDesignConfig crates of the season: the free row's, and premium's with the better chances.
	crate = "WinterCrate",
	goldCrate = "GoldenWinterCrate",
}
-- Whether players in live servers have the pass (off: only Studio).
BattlePassConfig.Live = true

-- What premium is sold as: the Developer Products' ids on Roblox (0 = not made yet: SOON). The price is the product's own, on
-- Roblox; the screen asks for it. The same two products are used every season. `levels` and `crates` (golden ones) =
-- given on top, at once.
-- `pass`: the GAME PASS of this season's premium (user 2026-12-28: "how do i make the premium a game pass so players can see it
-- in the store"). 0: not made. Once it has a number the buttons in the game sell the pass instead of the product. A game pass is
-- owned for ever and premium lasts one season, so EVERY SEASON NEEDS ITS OWN TWO PASSES; take the old ones off sale.
BattlePassConfig.Products = {
	Premium = { id = 3754108381, pass = 2134805049, name = "PREMIUM PASS", levels = 0, crates = 0 },
	PremiumPlus = { id = 3754108386, pass = 2134928613, name = "PREMIUM PLUS", levels = 50, crates = 5 },
} :: { [string]: { id: number, pass: number, name: string, levels: number, crates: number } }
BattlePassConfig.Tiers = 100
BattlePassConfig.XpPerTier = 500 -- [PROVISIONAL]

--[[
	PASS XP [PROVISIONAL]. A normal day (two meets with 7 good lifts each, ten minutes of training, a coach quest, a gym
	job and the daily reward) is about 1,900 XP, so nearly four levels: level 100 in about 26 such days of the 45.
	`words` is how the pass screen says it.
]]
BattlePassConfig.Xp = {
	FirstMeet = { xp = 300, words = "First meet of the day" },
	Meet = { xp = 200, words = "Finish a meet with a total" },
	GoodLift = { xp = 30, words = "Each good lift at a meet" },
	MeetWin = { xp = 150, words = "Win a meet" },
	CoachQuest = { xp = 250, words = "Finish a coach's daily quest" },
	GymJob = { xp = 150, words = "Finish a gym job" },
	SetQuest = { xp = 400, words = "Finish a set quest step" },
	Daily = { xp = 100, words = "Claim your daily reward" },
	-- (each whole minute at a rack or a machine, up to `cap` a UTC day: standing at a rack all day must not beat playing)
	TrainMinute = { xp = 10, cap = 300, words = "Each minute of training" },
} :: { [string]: { xp: number, words: string, cap: number? } }
-- The order the screen lists them in.
BattlePassConfig.XpOrder = { "FirstMeet", "Meet", "GoodLift", "MeetWin", "CoachQuest", "GymJob", "SetQuest", "Daily", "TrainMinute" }

-- Past the last level: every `Xp` more is a bonus level for premium owners. Every `CrateEvery`th one is a golden crate, the
-- others coins. [PROVISIONAL]
BattlePassConfig.Bonus = { Xp = 2000, Coins = 5000, CrateEvery = 3 }
-- What a reward reached but never claimed pays when the next season starts: no more than the smallest reward on the track, or
-- leaving them there would pay better than claiming. [PROVISIONAL]
BattlePassConfig.LeftoverCoins = 500

local function coins(amount: number): Reward
	return { kind = "Coins", amount = amount }
end
local function crate(kind: string, count: number?): Reward
	return { kind = "Crate", crate = kind, count = count or 1 }
end
local function cookSkip(count: number): Reward
	return { kind = "CookSkip", count = count }
end

--[[
	level -> its rewards [PROVISIONAL]. Premium has one on every level, free on about every other.
	100 LEVELS, SEASON CRATES ON BOTH ROWS (user 2026-12-27: "Make the battlepass 100 tiers, add a few crates in the free
	pass, add more in the premium pass"): 25 on each row, on the same levels, WINTER CRATE on
	free and GOLDEN CRATE on premium (user 2026-12-27: "make it where the free lifters get the same amount of winter crates"). GEAR CRATES ONLY ON THE FREE ROW,
	15 of them (user 2026-12-27: "I want premium to have a lot more winter crates than the free pass, and dont have premium
	give normal crates, give that to the free pass"). DEEP FREEZE is the very last premium reward ("the exclusive
	premium skin at the end"), the free row ends on a title. Every fifth level's coins are a bigger pile.
]]
BattlePassConfig.Track = {} :: { [number]: Tier }
for tier = 1, BattlePassConfig.Tiers do
	local big = tier % 5 == 0
	local premium: Reward
	if tier == BattlePassConfig.Tiers then
		-- (user 2026-12-27, picked from five: "Deep freeze")
		premium = { kind = "Plates", name = "DEEP FREEZE PLATES", special = true, plates = "DeepFreeze" }
	elseif tier == 50 then
		premium = { kind = "Title", title = "PassS1Premium" }
	elseif tier == 1 or tier % 4 == 0 then
		-- (the very first level too: one to open the moment premium is bought)
		premium = crate("Golden", 1)
	elseif tier % 14 == 7 then
		premium = cookSkip(1)
	else
		premium = coins(if big then 5000 else 1000 + 250 * (tier // 20))
	end
	local free: Reward? = nil
	if tier == BattlePassConfig.Tiers then
		free = { kind = "Title", title = "PassS1" }
	elseif tier == 1 or tier % 4 == 0 then
		-- (the same levels as premium's golden ones)
		free = crate("Season", 1)
	elseif tier % 20 == 6 or tier % 20 == 14 or tier % 20 == 18 then
		free = crate("Gear", 1)
	elseif tier % 40 == 15 then
		free = cookSkip(1)
	elseif tier % 2 == 0 then
		free = coins(if tier % 10 == 0 then 2500 else 500)
	end
	BattlePassConfig.Track[tier] = { free = free, premium = premium }
end

-- The titles the track gives, by id (RankConfig lists them with the other titles). KEEP every past season's here: a title
-- no longer listed is taken off the players who earned it.
BattlePassConfig.Titles = {
	{ id = "PassS1", name = "Winter Lifter", how = "Reach level 100 of the Season 1 pass", tier = 2 },
	{ id = "PassS1Premium", name = "Winter Legend", how = "Premium reward of the Season 1 pass", tier = 3 },
}

local titleNames: { [string]: string } = {}
for _, title in ipairs(BattlePassConfig.Titles) do
	titleNames[title.id] = title.name
end

-- A title reward's name in capitals ("WINTER LEGEND").
function BattlePassConfig.titleName(reward: Reward): string
	return string.upper(titleNames[reward.title or ""] or "TITLE")
end

-- The season's crate a "Season" or "Golden" reward is; nil for a gear crate or anything else.
function BattlePassConfig.seasonCrate(kind: string?): PlateDesignConfig.Crate?
	return if kind == "Season" then PlateDesignConfig.crate(BattlePassConfig.Season.crate)
		elseif kind == "Golden" then PlateDesignConfig.crate(BattlePassConfig.Season.goldCrate)
		else nil
end

-- Whether a reward can really be given today (a plate design needs its uploaded model, a season crate all of its own).
function BattlePassConfig.ready(reward: Reward?): boolean
	if reward == nil then
		return true
	end
	return reward.kind == "Coins" or reward.kind == "CookSkip" or reward.kind == "Title"
		or (reward.kind == "Crate" and (reward.crate == "Gear" or PlateDesignConfig.crateReady((BattlePassConfig.seasonCrate(reward.crate) or { id = "" }).id))) or (reward.kind == "Plates" and PlateDesignConfig.ready(reward.plates))
end

local allReady = true
for _, tier in pairs(BattlePassConfig.Track) do
	if not BattlePassConfig.ready(tier.free) or not BattlePassConfig.ready(tier.premium) then
		allReady = false
	end
end

-- Whether the pass is on here: always in Studio; for players once it is Live and every reward on it can be given.
function BattlePassConfig.open(): boolean
	return RunService:IsStudio() or (BattlePassConfig.Live and allReady)
end

-- Seconds until the season ends (0: it is over), or nil while its countdown has not started.
function BattlePassConfig.endsIn(nowUnix: number): number?
	local season = BattlePassConfig.Season
	return if season.startsAt > 0 then math.max(0, season.startsAt + season.days * 86400 - nowUnix) else nil
end

-- Whether buying this one still gives everything it says at `level` (fifty levels bought at 80 would give twenty).
function BattlePassConfig.levelsFit(kind: string, level: number): boolean
	local product = BattlePassConfig.Products[kind]
	return product ~= nil and level + product.levels <= BattlePassConfig.Tiers
end

-- Everything on the premium row added up, for the offer: coins, gear crates, golden crates, cook skips.
function BattlePassConfig.premiumTotals(): { Coins: number, Gear: number, Golden: number, CookSkip: number }
	local totals = { Coins = 0, Gear = 0, Golden = 0, CookSkip = 0 }
	for _, tier in pairs(BattlePassConfig.Track) do
		local reward = tier.premium
		if reward.kind == "Coins" then
			totals.Coins += reward.amount or 0
		elseif reward.kind == "Crate" then
			local which = if reward.crate == "Golden" then "Golden" else "Gear"
			totals[which] += reward.count or 1
		elseif reward.kind == "CookSkip" then
			totals.CookSkip += reward.count or 1
		end
	end
	return totals
end

-- The level `xp` pass XP is (0 to Tiers), and how far into the next one (0 at the last level).
function BattlePassConfig.levelOf(xp: number): (number, number)
	local level = math.min(xp // BattlePassConfig.XpPerTier, BattlePassConfig.Tiers)
	return level, if level >= BattlePassConfig.Tiers then 0 else xp - level * BattlePassConfig.XpPerTier
end

-- How many bonus levels `xp` has reached past the last level, and how far into the next one.
function BattlePassConfig.bonusOf(xp: number): (number, number)
	local past = xp - BattlePassConfig.Tiers * BattlePassConfig.XpPerTier
	if past <= 0 then
		return 0, 0
	end
	return past // BattlePassConfig.Bonus.Xp, past % BattlePassConfig.Bonus.Xp
end

-- Bonus level `index`'s reward (1, 2, 3 ...).
function BattlePassConfig.bonusReward(index: number): Reward
	return if index % BattlePassConfig.Bonus.CrateEvery == 0 then crate("Golden", 1) else coins(BattlePassConfig.Bonus.Coins)
end

-- The reward on a track ("Free" or "Premium") at a level, or nil. Safe with anything a client sends.
function BattlePassConfig.reward(track: any, tier: any): Reward?
	if (track ~= "Free" and track ~= "Premium") or typeof(tier) ~= "number" or tier ~= math.floor(tier) then
		return nil
	end
	local entry = BattlePassConfig.Track[tier]
	return if entry == nil then nil elseif track == "Free" then entry.free else entry.premium
end

--[[
	The pictures (user 2026-11-28: the pass's pictures were "low ... making it seem unclear"): clean Blender renders of the
	game's own models, art/scripts/render_ui_icons_01.py (the premium badge is a real lever belt,
	build_premium_lever_belt_01.py). Uploaded 2026-11-29 (user: "Yes, upload") as images owned by the game's group, from
	art/ui/battlepass (art/ui/battlepass/battle_pass_icons.json keeps the files and their ids).
]]
BattlePassConfig.Icons = {
	Coins = "rbxassetid://95072400785470", -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://103952969197298)
	GearCrate = "rbxassetid://95599503509689", -- (2026-12-19: the ElevenLabs game-icon set, art/ui/rewards/reward_icons.json; was the Blender render rbxassetid://83647025798504)
	ChristmasCrate = "rbxassetid://126198931739652", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://131486833080070)
	CookSkip = "rbxassetid://130315068209236", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://109178020397530)
	FreeBadge = "rbxassetid://124571379709454", -- a red 25 kg plate -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://81133881952750)
	-- (v3 2026-11-29: the whole belt, one strap overlapping itself, the lever on its hole rows, measured from the user's
	-- SBD photos; then all gold for PREMIUM and all red for PREMIUM PLUS, like the reference's same-colour emblems)
	PremiumBadge = "rbxassetid://90074925330562", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://93860473456801)
	PremiumPlusBadge = "rbxassetid://85630982641448", -- (2026-12-19 ElevenLabs set, art/ui/rewards/reward_icons.json; was rbxassetid://79741177164896) (the gold belt recoloured red)
}

-- A reward's picture (nil for a title or a plate design with no picture yet: the screen draws its name card).
function BattlePassConfig.icon(reward: Reward): string?
	local icons = BattlePassConfig.Icons
	if reward.kind == "Coins" then
		return icons.Coins
	elseif reward.kind == "Crate" then
		local season = BattlePassConfig.seasonCrate(reward.crate)
		return if season then season.picture else icons.GearCrate
	elseif reward.kind == "CookSkip" then
		return icons.CookSkip
	elseif reward.kind == "Plates" then
		local design = PlateDesignConfig.find(reward.plates)
		return if design then PlateDesignConfig.pictureOf(design) or icons.FreeBadge else icons.FreeBadge
	end
	return nil
end

-- One line saying what a reward is for (the screen's preview of the picked reward).
function BattlePassConfig.blurb(reward: Reward): string
	if reward.kind == "Coins" then
		return "Coins to spend in the shop and at W Chews."
	elseif reward.kind == "Crate" then
		return if reward.crate == "Golden" then "Better gear, and MYTHIC Christmas things twice as often."
			elseif reward.crate == "Season" then "Gear, or a MYTHIC Christmas thing."
			else "One random piece of CENTRAL gear."
	elseif reward.kind == "CookSkip" then
		return "Skips one cooking wait at W Chews."
	elseif reward.kind == "Title" then
		return "A title over your head and on the Ranks screen."
	elseif reward.kind == "Plates" then
		return "Ice plates with freezing air rolling off them. Only here, at the end of premium."
	end
	return ""
end

local function counted(name: string, count: number?): string
	return if (count or 1) > 1 then string.format("%s x%d", name, count or 1) else name
end

-- The words for a reward on its tile ("5,000 COINS", "WINTER CRATE x2").
function BattlePassConfig.describe(reward: Reward): string
	if reward.kind == "Coins" then
		local amount = reward.amount or 0
		return (if amount >= 1000 then string.format("%d,%03d", amount // 1000, amount % 1000) else tostring(amount)) .. " COINS"
	elseif reward.kind == "Crate" then
		local season = BattlePassConfig.seasonCrate(reward.crate)
		return counted(if season then season.name else "GEAR CRATE", reward.count)
	elseif reward.kind == "CookSkip" then
		return counted("COOK SKIP", reward.count)
	elseif reward.kind == "Title" then
		return "TITLE: " .. BattlePassConfig.titleName(reward)
	elseif reward.kind == "Plates" then
		local design = PlateDesignConfig.find(reward.plates)
		return if design then PlateDesignConfig.fullName(design) else reward.name or "PLATES"
	end
	return ""
end

return BattlePassConfig
