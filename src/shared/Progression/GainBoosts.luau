--!strict
--[[
	GainBoosts
	Shared / Progression

	The one place that says how much the player's active gain boosts raise a gain (GAME_DESIGN §40.1, §40.2, §40.7).
	Boosts ADD TOGETHER (a steak's +50% and, later, a booster's +30% = +80%), so several at once can't multiply into
	runaway gains.

	(2026-12-07) The rare strongman's Stat Gain Booster (`boosts.booster`, version 40) raises BOTH training and meet gains,
	never more than RareStrongmanConfig.CapPercent; the Titan Pass (`boosts.titan`, a Robux game pass) adds its percent
	to both, forever.

	Before that there were two boosts: the steak meal (a TRAINING boost) and the meet meal (a MEET boost, version 34), both
	KitchenConfig. The strongman NPC's boosters and stat-gain gear add their own entries to the save's `boosts` record
	and to the sums below.

	Pure: reads the saved boosts record and a SERVER clock passed in, writes nothing, never yields. The server uses it
	in the training awards; the client uses the same numbers to show the boost timer.
]]

local RareStrongmanConfig = require(script.Parent.Parent:WaitForChild("Config"):WaitForChild("RareStrongmanConfig"))

local GainBoosts = {}

export type Boost = { percent: number, endsAt: number }

local function isFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

-- The booster and Titan Pass part, shared by training and meets (a fraction).
local function everyGain(boosts: any, nowUnix: number): number
	local total = 0
	local booster = GainBoosts.active(boosts.booster, nowUnix)
	if booster then
		total += math.min(booster.percent, RareStrongmanConfig.CapPercent) / 100
	end
	if boosts.titan == true then
		total += RareStrongmanConfig.TitanPass.percent / 100
	end
	return total
end

-- An active boost from a saved entry, or nil when it is missing, broken or over.
function GainBoosts.active(entry: any, nowUnix: number): Boost?
	if typeof(entry) ~= "table" or not isFiniteNumber(nowUnix) then
		return nil
	end
	local percent, endsAt = entry.percent, entry.endsAt
	if not isFiniteNumber(percent) or percent <= 0 or not isFiniteNumber(endsAt) or endsAt <= nowUnix then
		return nil
	end
	return { percent = percent, endsAt = endsAt }
end

--[[
	How much the active boosts raise TRAINING gains right now, as a fraction (0.8 = +80%). `boosts` is the save's
	`boosts` record (nil or broken reads as no boost).
]]
function GainBoosts.trainingBonus(boosts: any, nowUnix: number): number
	if typeof(boosts) ~= "table" then
		return 0
	end
	local total = 0
	local steak = GainBoosts.active(boosts.steak, nowUnix)
	if steak then
		total += steak.percent / 100
	end
	return total + everyGain(boosts, nowUnix)
end

--[[
	How much the active boosts raise MEET gains right now (the Competition Number a finished meet raises), as a fraction.
	Today: the meet meal (GAME_DESIGN §40.7, user 2026-11-23).
]]
function GainBoosts.meetBonus(boosts: any, nowUnix: number): number
	if typeof(boosts) ~= "table" then
		return 0
	end
	local total = 0
	local meal = GainBoosts.active(boosts.meal, nowUnix)
	if meal then
		total += meal.percent / 100
	end
	return total + everyGain(boosts, nowUnix)
end

return GainBoosts
