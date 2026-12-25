--!strict
--[[
	AdminConfig
	Shared / Config

	What the admin panel offers (user 2026-11-06: testing on a phone means joining the real
	game; 2026-11-08: "fully control anyones stats" to playtest without earning them). Who may
	use it is NOT here: that list is on the server only (AdminService). A coin button's amount
	is read by the server from here by the button's id; a client only ever sends the id, so it
	can't ask for any other amount. A typed stat is clamped by the server to StatLimits.
]]

local ConfigFolder = script.Parent
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))
local TrainingStationConfig = require(ConfigFolder:WaitForChild("TrainingStationConfig"))

local AdminConfig = {}

export type CoinButton = {
	id: string,
	label: string,
	amount: number,
}

AdminConfig.CoinButtons = {
	{ id = "Coins1000", label = "+10,000", amount = 10000 },
	{ id = "Coins10000", label = "+100,000", amount = 100000 },
	{ id = "Coins100000", label = "+1,000,000", amount = 1000000 },
} :: { CoinButton }

-- The ADMIN tab on the left edge, from the middle of the screen: above the MEETS tab.
AdminConfig.TabOffsetY = -218

--[[
	The PLAYER STATS page: every stat the admin can type for any player in the server, in the
	order shown. `kind` picks the limits below and how the server writes it:
		Bodyweight         the current bodyweight (and the target, so it stays): picks the class
		Ladder             State ladder points in the current class, this season
		Nationals          top-3 State placings toward Nationals in the current class (the target = the spot)
		CompetitionNumber  one lift's CN in the current class
		Scale              one lift's proven weight (Competition Scale) in the current class
		Technique          one raw technique stat (the stats screen shows it through the curve)
]]
export type StatField = { id: string, label: string, kind: string, lift: string?, stat: string? }

AdminConfig.StatLimits = {
	Bodyweight = { min = 40, max = 200 },
	Ladder = { min = 0, max = 100 },
	Nationals = { min = 0, max = 10 },
	CompetitionNumber = { min = 20, max = 1000 },
	Scale = { min = 0, max = 1000 },
	Technique = { min = 0, max = 1000 },
	-- (user 2026-12-19) the daily reward day to claim next, to test every tile (DailyRewardConfig.Days)
	DailyDay = { min = 1, max = 30 },
} :: { [string]: { min: number, max: number } }

local fields: { StatField } = {
	{ id = "Bodyweight", label = "BODYWEIGHT KG", kind = "Bodyweight" },
	{ id = "Ladder", label = "LADDER POINTS", kind = "Ladder" },
	{ id = "Nationals", label = "NATIONALS PLACINGS", kind = "Nationals" },
	{ id = "DailyDay", label = "DAILY REWARD DAY", kind = "DailyDay" },
}
for _, lift in ipairs(ProgressionConfig.Lifts) do
	table.insert(fields, { id = "CN_" .. lift, label = string.upper(lift) .. " CN", kind = "CompetitionNumber", lift = lift })
end
for _, lift in ipairs(ProgressionConfig.Lifts) do
	table.insert(fields, { id = "Scale_" .. lift, label = string.upper(lift) .. " PROVEN", kind = "Scale", lift = lift })
end
for _, lift in ipairs(ProgressionConfig.Lifts) do
	for _, stat in ipairs((ProgressionConfig.TrainableTechnique :: any)[lift] or {}) do
		local name = (TrainingStationConfig.TechniqueStatNames :: any)[stat] or stat
		table.insert(fields, { id = "Tech_" .. stat, label = string.upper(name), kind = "Technique", stat = stat })
	end
end
AdminConfig.StatFields = fields

--[[
	The BODY page (user 2026-12-16: "how do i check all builds can you build me a build selector, or a slider"): the
	admin's OWN muscle body shown as any weight class and any training level, to check every build. Only a look: the
	admin's real bodyweight, lifts and save are untouched, and it ends with MY OWN BODY or on leaving the server.
	BodyPreviewClasses = the muscle body's classes (kg, LifterBodyService.classForKg); BodyPreviewLevels = the quick picks
	of the TRAINED slider (0 = untrained, 1 = maxed; the slider gives any step of 0.05, the body's own step).
]]
AdminConfig.BodyPreviewClasses = { 53, 59, 66, 74, 83, 93, 105, 120 }
AdminConfig.BodyPreviewLevels = { 0, 0.25, 0.5, 0.75, 1 }

-- The stat field with this id, or nil. Safe with anything a client sends.
function AdminConfig.statField(id: any): StatField?
	for _, field in ipairs(AdminConfig.StatFields) do
		if field.id == id then
			return field
		end
	end
	return nil
end

return AdminConfig
