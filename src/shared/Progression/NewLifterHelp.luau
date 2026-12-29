--!strict
--[[
	NewLifterHelp
	Shared / Progression

	A new lifter's lifts are easier, and less so the stronger they get (user 2026-12-27: "my friends keep struggling at the
	lifts, even the beginner part so you might have to make it easier"). By the lift's own Competition Number: the full help up
	to FullUntilKg (everybody starts at 25 kg), none left at GoneAtKg. Counts in meets, Mock Meets and practice alike.

	Only up to their own number (user 2026-12-28: "everyone is maxxing out their numbers like doing 150% easy"): past 100% the help
	runs out, and at HELP_GONE_AT of their number a new lifter gets none, so going over your number is a real gamble for everybody.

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
-- The share of the lifter's own number where the help starts to run out, and where it is gone.
local HELP_FULL_TO = 1.00
local HELP_GONE_AT = 1.40

-- What the difficulty of a lift is multiplied by for this Competition Number (1 = no help), at `weightKg` on the bar.
function NewLifterHelp.scaleFor(competitionNumberKg: number?, weightKg: number?): number
	local cn = competitionNumberKg
	if typeof(cn) ~= "number" or cn ~= cn or cn <= 0 then
		return 1
	end
	local grown = math.clamp((cn - FULL_UNTIL_KG) / (GONE_AT_KG - FULL_UNTIL_KG), 0, 1)
	local help = (1 - LEFT_AT_START) * (1 - grown)
	if typeof(weightKg) == "number" and weightKg == weightKg then
		help *= 1 - math.clamp((weightKg / cn - HELP_FULL_TO) / (HELP_GONE_AT - HELP_FULL_TO), 0, 1)
	end
	return 1 - help
end

function NewLifterHelp.producer(context: ModifierRegistry.ModifierContext): ModifierSet.ModifierSet
	local set = ModifierSet.create()
	local scale = NewLifterHelp.scaleFor(context.competitionNumberKg, context.attemptWeightKg)
	if scale < 1 then
		ModifierSet.add(set, { channel = ModifierChannel.BaseDifficulty, operation = "Multiply", value = scale,
			source = NewLifterHelp.SourceName })
	end
	return set
end

return NewLifterHelp
