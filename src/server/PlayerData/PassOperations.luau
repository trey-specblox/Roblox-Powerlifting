--!strict
--[[
	PassOperations
	Server / PlayerData

	The battle pass's rules on one save (`battlePass`, BattlePassConfig, GAME_DESIGN §35.3): adding pass XP, what is
	waiting to be claimed, claiming each reward once, the bonus levels, and starting a new season.

	Its own module because ProfileOperations is already very long; it gives rewards only through
	ProfileOperations.giveRewards, so coins, crates and cook skips are added by the same code as everywhere else.

	SECURITY BOUNDARY: nothing here takes an amount or a reward from a client. The XP amounts and the rewards come from
	BattlePassConfig; a client names only a track and a level, and both are checked. Never strength, technique or gains.

	SAVED FIELDS (all server-written):
		season      the season these numbers belong to; another number in the config starts a new, empty record
		xp          pass XP this season
		premium     whether the player owns this season's premium track (bought: PurchaseOperations.usePass)
		free, paid  level (as text) -> true for each reward claimed
		bonus       how many bonus levels have been claimed
		dayKey      the UTC day the two below count
		trainXp     XP from training that day (capped)
		metToday    whether that day's first-meet bonus was paid
		waiting     rewards reached and not claimed, kept up to date: what the next season pays coins for. Counted while this
		            season's own track is in the config, because the next season's track can be a different one

	A SERVER STILL ON THE LAST SEASON'S VERSION never touches a save already on the next one (for a while after every publish
	old and new servers run side by side): it earns, claims and resets nothing there.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattlePassConfig = require(Shared:WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local DayKey = require(Shared:WaitForChild("Progression"):WaitForChild("DayKey"))
local PlayerProfileSchema = require(script.Parent:WaitForChild("PlayerProfileSchema"))
local ProfileOperations = require(script.Parent:WaitForChild("ProfileOperations"))
local PlateOperations = require(script.Parent:WaitForChild("PlateOperations"))

type ProfileData = PlayerProfileSchema.ProfileData

local PassOperations = {}

-- More XP than anyone can reach in a season: keeps the number whole and safe.
local MAX_XP = 10_000_000

export type View = {
	season: number,
	xp: number,
	level: number,
	premium: boolean,
	free: { [string]: boolean },
	paid: { [string]: boolean },
	-- Bonus levels reached and claimed (premium owners, past the last level).
	bonus: number,
	bonusClaimed: number,
	-- Rewards that can be claimed right now.
	waiting: number,
	metToday: boolean,
	trainXp: number,
}
export type Outcome = "Claimed" | "AlreadyClaimed" | "NotReached" | "NeedsPremium" | "NotReady" | "Full" | "Rejected"

local function finite(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

local function usable(data: ProfileData): any?
	local pass = (data :: any).battlePass
	if typeof(pass) ~= "table" or not finite(pass.season) or not finite(pass.xp) or pass.xp < 0
		or typeof(pass.free) ~= "table" or typeof(pass.paid) ~= "table" or not finite(pass.bonus)
		or typeof(pass.dayKey) ~= "string" or not finite(pass.trainXp) then
		return nil
	end
	return pass
end

-- How many rewards of a record are reached and not claimed, and ready to be given.
local function waitingIn(pass: any): number
	local level = BattlePassConfig.levelOf(pass.xp)
	local n = 0
	for tier = 1, level do
		local key = tostring(tier)
		local entry = BattlePassConfig.Track[tier]
		if entry.free and pass.free[key] ~= true and BattlePassConfig.ready(entry.free) then
			n += 1
		end
		if pass.premium == true and pass.paid[key] ~= true and BattlePassConfig.ready(entry.premium) then
			n += 1
		end
	end
	if pass.premium == true then
		n += math.max(0, BattlePassConfig.bonusOf(pass.xp) - pass.bonus)
	end
	return n
end

-- Puts right what is missing or of the wrong kind in the record, keeping the rest (a damaged one would never earn again).
local function mend(data: ProfileData)
	local pass = (data :: any).battlePass
	if typeof(pass) ~= "table" then
		pass = {}
		;(data :: any).battlePass = pass
	end
	for field, start in pairs({ season = 0, xp = 0, bonus = 0, trainXp = 0, waiting = 0 }) do
		if not finite(pass[field]) or pass[field] < 0 then
			pass[field] = start
		end
	end
	for _, field in ipairs({ "free", "paid" }) do
		if typeof(pass[field]) ~= "table" then
			pass[field] = {}
		end
	end
	if typeof(pass.dayKey) ~= "string" then
		pass.dayKey = ""
	end
	pass.premium = pass.premium == true
	pass.metToday = pass.metToday == true
end

--[[
	Starts the season in the config when the save is still on an earlier one. Whatever was reached and never claimed pays
	BattlePassConfig.LeftoverCoins each (the old season's own rewards are gone from the config by then). Returns those
	coins, or 0. A brand-new save (season 0) just starts.
]]
function PassOperations.startSeason(data: ProfileData): number
	mend(data)
	local pass = usable(data)
	if pass == nil or pass.season > BattlePassConfig.Season.number then
		return 0
	elseif pass.season == BattlePassConfig.Season.number then
		pass.waiting = waitingIn(pass)
		return 0
	end
	local leftover = 0
	if pass.season > 0 then
		leftover = math.floor(pass.waiting) * BattlePassConfig.LeftoverCoins
	end
	;(data :: any).battlePass = { season = BattlePassConfig.Season.number, xp = 0, premium = false, free = {}, paid = {},
		bonus = 0, dayKey = "", trainXp = 0, metToday = false, waiting = 0 }
	if leftover > 0 then
		ProfileOperations.addCoins(data, leftover)
	end
	return leftover
end

-- The record, on the season in the config; nil when it is unusable or already on a later season.
local function current(data: ProfileData): any?
	PassOperations.startSeason(data)
	local pass = usable(data)
	return if pass and pass.season == BattlePassConfig.Season.number then pass else nil
end

-- The pass as the screen shows it. Reads only; a save still on an older season reads as a fresh one.
function PassOperations.view(data: ProfileData, nowUnix: number): View?
	local pass = usable(data)
	if pass == nil then
		return nil
	end
	if pass.season ~= BattlePassConfig.Season.number then
		return { season = BattlePassConfig.Season.number, xp = 0, level = 0, premium = false, free = {}, paid = {}, bonus = 0,
			bonusClaimed = 0, waiting = 0, metToday = false, trainXp = 0 }
	end
	local sameDay = pass.dayKey == DayKey.fromUnix(nowUnix)
	return {
		season = pass.season,
		xp = pass.xp,
		level = (BattlePassConfig.levelOf(pass.xp)),
		premium = pass.premium == true,
		free = table.clone(pass.free),
		paid = table.clone(pass.paid),
		bonus = (BattlePassConfig.bonusOf(pass.xp)),
		bonusClaimed = pass.bonus,
		waiting = waitingIn(pass),
		metToday = sameDay and pass.metToday == true,
		trainXp = if sameDay then pass.trainXp else 0,
	}
end

local function rollDay(pass: any, nowUnix: number)
	local today = DayKey.fromUnix(nowUnix)
	if pass.dayKey ~= today then
		pass.dayKey = today
		pass.trainXp = 0
		pass.metToday = false
	end
end

-- Adds one of BattlePassConfig.Xp's rewards `times` over. Returns the XP added (0: an unknown one, or the day's cap).
function PassOperations.earn(data: ProfileData, what: string, times: number, nowUnix: number): number
	local entry = BattlePassConfig.Xp[what]
	if entry == nil or not finite(times) or times < 1 or times ~= math.floor(times) or not finite(nowUnix)
		or nowUnix < 0 then
		return 0
	end
	local pass = current(data)
	if pass == nil then
		return 0
	end
	rollDay(pass, nowUnix)
	local xp = entry.xp * times
	if entry.cap then
		xp = math.clamp(entry.cap - pass.trainXp, 0, xp)
		pass.trainXp += xp
	end
	if what == "FirstMeet" then
		if pass.metToday then
			return 0
		end
		pass.metToday = true
	end
	pass.xp = math.min(pass.xp + xp, MAX_XP)
	pass.waiting = waitingIn(pass)
	return xp
end

-- A pass reward as the grants the rest of the game gives ("Gear" crates as "Random": the caller picks which).
local function grantsOf(reward: BattlePassConfig.Reward): { any }
	if reward.kind == "Coins" then
		return { { kind = "Coins", amount = reward.amount } }
	elseif reward.kind == "CookSkip" then
		return { { kind = "CookSkip", count = reward.count } }
	elseif reward.kind == "Crate" then
		local season = BattlePassConfig.seasonCrate(reward.crate)
		local list = {}
		for _ = 1, reward.count or 1 do
			table.insert(list, { kind = "Crate", crate = if season then season.id else "Random" })
		end
		return list
	end
	return {}
end

-- Gives one reward. `pickCrate` names a crate for a gear crate.
local function give(data: ProfileData, reward: BattlePassConfig.Reward, nowUnix: number, pickCrate: () -> string): (Outcome, { any })
	if not BattlePassConfig.ready(reward) then
		return "NotReady", {}
	end
	if reward.kind == "Title" then
		return if ProfileOperations.grantFeat(data, reward.title or "", nowUnix) then "Claimed" else "Rejected", {}
	elseif reward.kind == "Plates" then
		return if PlateOperations.grant(data, reward.plates or "", nowUnix) then "Claimed" else "Rejected", {}
	end
	local grants = grantsOf(reward)
	for _, grant in ipairs(grants) do
		if grant.crate == "Random" then
			grant.crate = pickCrate()
		end
	end
	local outcome = ProfileOperations.giveRewards(data, grants, nowUnix)
	return if outcome == "Given" then "Claimed" else outcome :: any, grants
end

--[[
	Claims one level's reward on one track ("Free" or "Premium"). Returns the outcome, the reward and what was given
	(grants). Nothing is written unless "Claimed".
]]
function PassOperations.claim(data: ProfileData, track: any, tier: any, nowUnix: number, pickCrate: () -> string)
	: (Outcome, BattlePassConfig.Reward?, { any })
	local pass = usable(data)
	local reward = BattlePassConfig.reward(track, tier)
	if pass == nil or reward == nil or pass.season ~= BattlePassConfig.Season.number then
		return "Rejected", nil, {}
	end
	local claimed = if track == "Free" then pass.free else pass.paid
	local key = tostring(tier)
	if claimed[key] == true then
		return "AlreadyClaimed", nil, {}
	elseif BattlePassConfig.levelOf(pass.xp) < tier then
		return "NotReached", nil, {}
	elseif track == "Premium" and pass.premium ~= true then
		return "NeedsPremium", nil, {}
	end
	local outcome, grants = give(data, reward, nowUnix, pickCrate)
	if outcome == "Claimed" then
		claimed[key] = true
		pass.waiting = waitingIn(pass)
	end
	return outcome, reward, grants
end

-- Claims the next bonus level (premium owners past the last level).
function PassOperations.claimBonus(data: ProfileData, nowUnix: number, pickCrate: () -> string)
	: (Outcome, BattlePassConfig.Reward?, { any })
	local pass = usable(data)
	if pass == nil or pass.season ~= BattlePassConfig.Season.number then
		return "Rejected", nil, {}
	elseif pass.premium ~= true then
		return "NeedsPremium", nil, {}
	elseif BattlePassConfig.bonusOf(pass.xp) <= pass.bonus then
		return "NotReached", nil, {}
	end
	local reward = BattlePassConfig.bonusReward(pass.bonus + 1)
	local outcome, grants = give(data, reward, nowUnix, pickCrate)
	if outcome == "Claimed" then
		pass.bonus += 1
		pass.waiting = waitingIn(pass)
	end
	return outcome, reward, grants
end

-- Turns premium on or off for this season. SERVER-ONLY: a paid receipt (PurchaseOperations.usePass) or the admin panel.
function PassOperations.setPremium(data: ProfileData, on: boolean): boolean
	local pass = current(data)
	if pass == nil then
		return false
	end
	pass.premium = on == true
	pass.waiting = waitingIn(pass)
	return true
end

-- `levels` more (PREMIUM PLUS, the admin's test); what is claimed stays claimed.
function PassOperations.addLevels(data: ProfileData, levels: number): boolean
	local pass = current(data)
	if pass == nil or not finite(levels) or levels < 1 or levels > 100 then
		return false
	end
	pass.xp = math.min(pass.xp + math.floor(levels) * BattlePassConfig.XpPerTier, MAX_XP)
	pass.waiting = waitingIn(pass)
	return true
end

-- The admin's test: this season's XP set to the start of `level` (past the last level: bonus levels), nothing claimed.
function PassOperations.setLevel(data: ProfileData, level: number): boolean
	local pass = current(data)
	if pass == nil or not finite(level) or level < 0 or level > 200 then
		return false
	end
	level = math.floor(level)
	local top = BattlePassConfig.Tiers
	pass.xp = math.min(level, top) * BattlePassConfig.XpPerTier + math.max(0, level - top) * BattlePassConfig.Bonus.Xp
	pass.free, pass.paid, pass.bonus = {}, {}, 0
	pass.waiting = waitingIn(pass)
	return true
end

return PassOperations
