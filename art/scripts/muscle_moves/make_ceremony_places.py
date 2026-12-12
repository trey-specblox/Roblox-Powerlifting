"""make_ceremony_places.py : writes src/shared/Config/MuscleCeremonyConfig.luau from ceremony_fit.json (the medal) and the PLACEMENT lines
ceremony_animations.py printed for each muscle body (the handshake), <animconv>/batch/oraw/<body>/ceremony.txt."""
import json, os, re
A = "D:/ClaudeScratch/animconv"
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "src", "shared", "Config", "MuscleCeremonyConfig.luau")
fit = json.load(open(A + "/ceremony_fit.json"))
rows = []
for b, d in sorted(fit.items(), key=lambda kv: (int(kv[0].split("_")[0]), kv[0])):
    kg, st = b.split("_")
    m = re.search(r"handshake x ([-\d.]+) d ([-\d.]+)", open("%s/batch/oraw/%s/ceremony.txt" % (A, b)).read())
    rows.append('\t["%s_%s"] = { medal = %.3f, shakeX = %.3f, shakeD = %.3f },' % (kg, "max" if st == "1" else "plain", d, float(m.group(1)), float(m.group(2))))
open(OUT, "w", encoding="utf-8", newline="\n").write('''--!strict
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
''' + "\n".join(rows) + '''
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
''')
print("wrote", len(rows), "bodies")
