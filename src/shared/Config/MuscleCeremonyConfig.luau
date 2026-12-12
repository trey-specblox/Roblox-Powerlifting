--!strict
--[[
	MuscleCeremonyConfig
	Shared / Config

	Where the referee stands in the medal ceremony (GAME_DESIGN §40.5) for each MUSCLE BODY (2026-12-11), from the
	lifter's root: `medal` studs in front of it to put the medal on (his fists just off the chest as the ribbon lands),
	and `shakeX` to its right, `shakeD` in front for the handshake (the two palms meet at the same spot of HIS clip).

	WRITTEN BY art/scripts/muscle_moves/make_ceremony_places.py (the distances are fitted by ceremony_fit.py and
	ceremony_animations.py with LIFTER_RIG=v2). Do not edit by hand. The clips themselves are in MuscleMoveAnimations
	("Ceremony_..."): a body whose handshake is not there yet uses the old distances and clips.
]]

local MuscleMoveAnimations = require(script.Parent:WaitForChild("MuscleMoveAnimations"))

local MuscleCeremonyConfig = {}

export type Places = { medal: number, shakeX: number, shakeD: number }

MuscleCeremonyConfig.Bodies = {
	["53_plain"] = { medal = 3.211, shakeX = 0.519, shakeD = 2.974 },
	["53_max"] = { medal = 3.298, shakeX = 0.519, shakeD = 2.974 },
	["59_plain"] = { medal = 3.263, shakeX = 0.547, shakeD = 3.231 },
	["59_max"] = { medal = 3.368, shakeX = 0.547, shakeD = 3.231 },
	["66_plain"] = { medal = 3.321, shakeX = 0.565, shakeD = 3.299 },
	["66_max"] = { medal = 3.430, shakeX = 0.565, shakeD = 3.296 },
	["74_plain"] = { medal = 3.366, shakeX = 0.585, shakeD = 3.364 },
	["74_max"] = { medal = 3.503, shakeX = 0.584, shakeD = 3.356 },
	["83_plain"] = { medal = 3.416, shakeX = 0.607, shakeD = 3.423 },
	["83_max"] = { medal = 3.591, shakeX = 0.604, shakeD = 3.409 },
	["93_plain"] = { medal = 3.471, shakeX = 0.630, shakeD = 3.478 },
	["93_max"] = { medal = 3.689, shakeX = 0.626, shakeD = 3.455 },
	["105_plain"] = { medal = 3.536, shakeX = 0.656, shakeD = 3.532 },
	["105_max"] = { medal = 3.810, shakeX = 0.651, shakeD = 3.497 },
	["120_plain"] = { medal = 3.616, shakeX = 0.687, shakeD = 3.590 },
	["120_max"] = { medal = 3.966, shakeX = 0.680, shakeD = 3.533 },
} :: { [string]: Places }

-- `character`'s distances, or nil: not a muscle body, or its ceremony clips are not in the game.
function MuscleCeremonyConfig.forCharacter(character: Instance?): Places?
	local set = MuscleMoveAnimations.forCharacter(character)
	if set == nil or (set.moves.Ceremony_Lifter_Handshake or "") == "" then
		return nil
	end
	for name, other in pairs(MuscleMoveAnimations.Sets) do
		if other == set then
			return MuscleCeremonyConfig.Bodies[name]
		end
	end
	return nil
end

return MuscleCeremonyConfig
