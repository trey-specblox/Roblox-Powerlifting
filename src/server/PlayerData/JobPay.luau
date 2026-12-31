--!strict
--[[
	JobPay
	Server / PlayerData

	WHAT A GYM PERSON'S JOB ADDS TO A LIFTER (user 2026-12-30: "alot of these quest are just coins. make them just give stats,
	split them between competition number and technique stats"). One job, one stat (GymQuestConfig.Jobs):

		Number      Competition Number of one lift: `days` of a full day's training of that lift, through the same formula as
		            the racks and the coaches' quests (CompetitionNumberReward), so it slows down near the records like they do
		Technique   `raw` points in one technique stat, shown as the STATS screen shows them (TechniqueCurve)

	A class with no Progression Reference (120+) gains no Competition Number anywhere: its Number jobs pay the lift's first
	technique stat instead, so no job is done for nothing.

		JobPay.gain(data, classKey, build, grant, more)   what it would add now: for the quest page and the talk. Writes nothing
		JobPay.give(data, classKey, build, grant, more)   adds it. SECURITY BOUNDARY: only ProfileOperations.payGymJob calls it, with the
		                                        game's own config; it checks and computes everything before it writes

	`more`: the worn accessory's boost (0.03 = 3% more). Pure besides `give`'s one write. No yield.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local GymQuestConfig = require(Config:WaitForChild("GymQuestConfig"))
local ProgressionConfig = require(Config:WaitForChild("ProgressionConfig"))
local CompetitionNumberReward = require(Shared:WaitForChild("Progression"):WaitForChild("CompetitionNumberReward"))
local TechniqueTraining = require(Shared:WaitForChild("Progression"):WaitForChild("TechniqueTraining"))
local TechniqueCurve = require(Shared:WaitForChild("Difficulty"):WaitForChild("TechniqueCurve"))

local JobPay = {}

-- `before` / `after`: the Competition Number, or the stat's raw points.
export type Result = { gain: GymQuestConfig.Gain, before: number, after: number }

local LIFTS = 3 -- (a full training day is shared by the three lifts, as in the coaches' quests)

local function usable(value: any): boolean
	return typeof(value) == "number" and value == value and value >= 0 and value < math.huge
end

local function technique(data: any, lift: string, stat: string, raw: number): Result?
	local before = if typeof(data.technique) == "table" then data.technique[stat] else nil
	if not usable(before) or not usable(raw) or raw <= 0 then
		return nil
	end
	local after = before + raw
	local amount = (TechniqueCurve.toEffective(after) - TechniqueCurve.toEffective(before)) * GearStatsConfig.ShownPerPoint
	return { gain = { kind = "Technique", lift = lift, stat = stat, amount = amount }, before = before, after = after }
end

function JobPay.gain(data: any, classKey: string, build: any, grant: GymQuestConfig.Grant, more: number): Result?
	local lift = grant.lift
	local stats = TechniqueTraining.statsFor(lift)
	if lift == nil or stats == nil or not usable(more) then
		return nil
	end
	if grant.kind == "Technique" then
		return if table.find(stats, grant.stat :: string) then technique(data, lift, grant.stat :: string, (grant.raw or 0) * (1 + more)) else nil
	elseif grant.kind ~= "Number" or build == nil or not usable(grant.days) then
		return nil
	end
	local before = build.competitionNumber[lift]
	local ev = (grant.days :: number) * (1 + more) * ProgressionConfig.DailyTraining.DailyCapEV / LIFTS
	local award, why = CompetitionNumberReward.calculateTrainingAward(lift, classKey, before, ev)
	if award == nil then
		return if why == "UnsupportedClass" then technique(data, lift, stats[1], GymQuestConfig.RawPerDay * (grant.days :: number) * (1 + more)) else nil
	end
	return { gain = { kind = "Number", lift = lift, stat = lift, amount = award.deltaCN }, before = before, after = award.competitionNumberAfter }
end

function JobPay.give(data: any, classKey: string, build: any, grant: GymQuestConfig.Grant, more: number): Result?
	local result = JobPay.gain(data, classKey, build, grant, more)
	if result == nil or not usable(result.after) or result.after < result.before then
		return nil
	end
	if result.gain.kind == "Number" then
		build.competitionNumber[result.gain.lift] = result.after
	else
		data.technique[result.gain.stat] = result.after
	end
	return result
end

return JobPay
