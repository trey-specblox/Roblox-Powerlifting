--!strict
--[[
	QuestReset
	Server / PlayerData

	RESET DAILY QUESTS (user 2026-12-30: "add a 'reset daily quest' for 250 Robux Players can only reset it once a day";
	QuestConfig.PaidResetsPerDay, StoreConfig.Extras.QuestReset). Pure rules on one save, no yields:

		state(data, nowUnix)   "Open"      something is done today and today's reset is unused: it can be bought
		                       "Waiting"   the same, and one that is paid for already is waiting: used for free
		                       "Nothing"   no quest is done yet today, so there is nothing to reset
		                       "Used"      today's reset is used
		usedToday(...)         whether today's quests are the second set (the people then have another job than before)
		use(data, nowUnix)     uses one that is paid for: every finished coach's quest and gym job of today can be done again. A
		                       quest that is still going keeps its progress. False, and nothing written, when state isn't "Waiting"

	A paid reset that can't be used at once (the receipt came after midnight) waits in `purchases.questResets`: never lost.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DayKey = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Progression"):WaitForChild("DayKey"))

local QuestReset = {}

local function parts(data: any): (any?, any?, any?)
	local coaches, people, bought = data.dailyQuests, data.gymQuests, data.purchases
	if typeof(coaches) ~= "table" or typeof(coaches.done) ~= "table" or typeof(coaches.goodLifts) ~= "table" or typeof(people) ~= "table"
		or typeof(people.jobs) ~= "table" or typeof(people.paid) ~= "number" or typeof(bought) ~= "table" or typeof(bought.questResets) ~= "number" then
		return nil, nil, nil
	end
	return coaches, people, bought
end

function QuestReset.usedToday(data: any, nowUnix: number): boolean
	local coaches = data.dailyQuests
	return typeof(coaches) == "table" and coaches.paidResetDayKey == DayKey.fromUnix(nowUnix)
end

function QuestReset.state(data: any, nowUnix: number): string
	local coaches, people, bought = parts(data)
	if coaches == nil or people == nil or bought == nil then
		return "Nothing"
	elseif QuestReset.usedToday(data, nowUnix) then
		return "Used"
	end
	local today = DayKey.fromUnix(nowUnix)
	local done = people.dayKey == today and people.paid >= 1
	if coaches.dayKey == today then
		for _, finished in pairs(coaches.done) do
			done = done or finished == true
		end
	end
	return if not done then "Nothing" elseif bought.questResets >= 1 then "Waiting" else "Open"
end

function QuestReset.use(data: any, nowUnix: number): boolean
	local coaches, people, bought = parts(data)
	if coaches == nil or people == nil or bought == nil or QuestReset.state(data, nowUnix) ~= "Waiting" then
		return false
	end
	local today = DayKey.fromUnix(nowUnix)
	bought.questResets -= 1
	coaches.paidResetDayKey = today
	if coaches.dayKey == today then
		for lift, finished in pairs(coaches.done) do
			if finished == true then
				coaches.done[lift] = false
				coaches.goodLifts[lift] = 0
				if typeof(coaches.taken) == "table" then
					coaches.taken[lift] = false
				end
			end
		end
	end
	if people.dayKey == today then
		people.paid = 0
		for id, entry in pairs(people.jobs) do
			if typeof(entry) ~= "table" or entry.state == "Paid" then
				people.jobs[id] = nil
			end
		end
	end
	return true
end

return QuestReset
