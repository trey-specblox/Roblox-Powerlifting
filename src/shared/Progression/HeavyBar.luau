--!strict
--[[
	HeavyBar
	Shared / Progression

	The more a lifter lifts, the harder their games are (user 2026-12-28: "the more experience a player is the higher the skill
	ceiling is. like if they are doing heavier weight they should be having harder overall games than a beginner. Which makes
	them NEED gear"). Until then only how close a weight was to the lifter's own best counted, while technique kept growing, so
	an experienced lifter's games got easier for ever.

	By the lift's Competition Number as a share of its weight class's record (ReferenceRecordConfig): nothing up to FROM_SHARE,
	then rising evenly to FULL_POINTS more base difficulty and FULL_TECHNIQUE less effective technique at the record. A whole set of
	gear gives about that much technique back (GearStatsConfig: +14 to +17), so at the top gear is what makes the games feel as they
	used to. New lifters keep their help (NewLifterHelp).

	OVER THE LIMIT (user 2026-12-28: "everyone is maxxing out their numbers like doing 150% easy"): past the normal limit
	(LiftAttemptConfig.MaximumAttemptPercent, 125% of their number) the difficulty is already at its top, so there the lifter's
	technique counts for less and less, down to OVER_LEFT of it at the meet's ceiling (150%), for everybody.

	A ModifierRegistry source (LiftAttemptService registers it), on every lift the player makes. It changes how a weight plays,
	never what may be chosen or what it pays. The choice screen's hardness bars count it too (client MeetChoiceMath).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModifiersFolder = Shared:WaitForChild("Modifiers")
local ModifierSet = require(ModifiersFolder:WaitForChild("ModifierSet"))
local ModifierChannel = require(ModifiersFolder:WaitForChild("ModifierChannel"))
local ModifierRegistry = require(ModifiersFolder:WaitForChild("ModifierRegistry"))
local ReferenceRecordConfig = require(Shared:WaitForChild("Config"):WaitForChild("ReferenceRecordConfig"))
local LiftAttemptConfig = require(Shared:WaitForChild("Config"):WaitForChild("LiftAttemptConfig"))

local HeavyBar = {}

HeavyBar.SourceName = "HeavyBar"

-- [PROVISIONAL] The share of the record where it starts, and the points it adds at the record. A 100% attempt is 65 of 100.
local FROM_SHARE = 0.25
local FULL_POINTS = 18
-- The effective technique (of 100) taken off at the record.
local FULL_TECHNIQUE = 20
-- The share of the technique that still counts at the meet's ceiling, and never less than this.
local OVER_LEFT = 0.4

-- How far the lifter is toward the record: 0 up to FROM_SHARE of it, 1 at it.
local function shareOf(lift: string?, classLabel: string?, competitionNumberKg: number?): number
	local records = if lift then ReferenceRecordConfig.Records[lift] else nil
	local record = if records and classLabel then records[classLabel] else nil
	local cn = competitionNumberKg
	if record == nil or typeof(cn) ~= "number" or cn ~= cn or cn <= 0 then
		return 0
	end
	return math.clamp((cn / record - FROM_SHARE) / (1 - FROM_SHARE), 0, 1)
end

-- The points it adds to a lift's base difficulty (0 = none).
function HeavyBar.pointsFor(lift: string?, classLabel: string?, competitionNumberKg: number?): number
	return FULL_POINTS * shareOf(lift, classLabel, competitionNumberKg)
end

-- What the lifter's technique is multiplied by at `weightKg` on the bar (1 up to the normal limit).
function HeavyBar.techniqueShare(competitionNumberKg: number?, weightKg: number?): number
	if typeof(competitionNumberKg) ~= "number" or typeof(weightKg) ~= "number" or not (competitionNumberKg > 0) then
		return 1
	end
	local from, to = LiftAttemptConfig.MaximumAttemptPercent, LiftAttemptConfig.MeetCeilingPercent
	return 1 - (1 - OVER_LEFT) * math.clamp((weightKg / competitionNumberKg - from) / (to - from), 0, 1)
end

function HeavyBar.producer(context: ModifierRegistry.ModifierContext): ModifierSet.ModifierSet
	local set = ModifierSet.create()
	local points = HeavyBar.pointsFor(context.liftName, context.classLabel, context.competitionNumberKg)
	if points > 0 then
		ModifierSet.add(set, { channel = ModifierChannel.BaseDifficulty, operation = "Add", value = points, source = HeavyBar.SourceName })
		ModifierSet.add(set, { channel = ModifierChannel.EffectiveTechnique, operation = "Add",
			value = -FULL_TECHNIQUE * points / FULL_POINTS, source = HeavyBar.SourceName })
	end
	local left = HeavyBar.techniqueShare(context.competitionNumberKg, context.attemptWeightKg)
	if left < 1 then
		ModifierSet.add(set, { channel = ModifierChannel.EffectiveTechnique, operation = "Multiply", value = left,
			source = HeavyBar.SourceName })
	end
	return set
end

return HeavyBar
