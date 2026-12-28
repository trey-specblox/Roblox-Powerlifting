--!strict
--[[
	NewLifterHelp
	Shared / Progression

	A new lifter's lifts are easier, and less so the stronger they get (user 2026-12-27: "my friends keep struggling at the
	lifts, even the beginner part so you might have to make it easier"). By the lift's own Competition Number: the full help up
	to FullUntilKg (everybody starts at 25 kg), none left at GoneAtKg. Counts in meets, Mock Meets and practice alike.

	A ModifierRegistry source (LiftAttemptService registers it): one "Multiply" on the base difficulty. It changes how a weight
	plays, never what may be chosen or what it pays.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ModifiersFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Modifiers")
local ModifierSet = require(ModifiersFolder:WaitForChild("ModifierSet"))
local ModifierChannel = require(ModifiersFolder:WaitForChild("ModifierChannel"))
local ModifierRegistry = require(ModifiersFolder:WaitForChild("ModifierRegistry"))

local NewLifterHelp = {}

NewLifterHelp.SourceName = "NewLifter"

-- [PROVISIONAL] The share of the difficulty that is left at the start, and between which Competition Numbers it comes back.
local LEFT_AT_START = 0.55
local FULL_UNTIL_KG = 35
local GONE_AT_KG = 100

-- What the difficulty of a lift is multiplied by for this Competition Number (1 = no help).
function NewLifterHelp.scaleFor(competitionNumberKg: number?): number
	local cn = competitionNumberKg
	if typeof(cn) ~= "number" or cn ~= cn or cn <= 0 then
		return 1
	end
	local grown = math.clamp((cn - FULL_UNTIL_KG) / (GONE_AT_KG - FULL_UNTIL_KG), 0, 1)
	return LEFT_AT_START + (1 - LEFT_AT_START) * grown
end

function NewLifterHelp.producer(context: ModifierRegistry.ModifierContext): ModifierSet.ModifierSet
	local set = ModifierSet.create()
	local scale = NewLifterHelp.scaleFor(context.competitionNumberKg)
	if scale < 1 then
		ModifierSet.add(set, { channel = ModifierChannel.BaseDifficulty, operation = "Multiply", value = scale,
			source = NewLifterHelp.SourceName })
	end
	return set
end

return NewLifterHelp
