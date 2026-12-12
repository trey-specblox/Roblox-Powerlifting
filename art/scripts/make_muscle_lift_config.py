"""Writes src/shared/Config/MuscleLiftAnimations.luau from the muscle body's uploaded lift animations.

    python art/scripts/make_muscle_lift_config.py

Reads art/animations/Muscle/uploaded_ids.txt: one line per upload as art/scripts/upload_animations.py prints it,
"Muscle_<kg>_<plain|max>_<Station|Setup|Rerack>_<Lift> rbxassetid://<number>" (Lift also DeadliftSumo, and the sumo
set-up DeadliftSumo_B) or "Muscle_<kg>_<plain|max>_Fail_[<Style>_]<Lift>_<1|2> rbxassetid://<number>". A later line for the same name
replaces an earlier one, so a re-solved animation is uploaded, its line appended, and this run again.

Also reads art/animations/Muscle/bench_bar_rest.txt, "<kg>_<plain|max> <height>": where the racked bench bar sits for
that body, just under its own lockout (art/scripts/station_animations.py prints it as "BENCH REST v2"). The game's
rack sets its bench hooks there (StationVisuals.hookRaise).
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IDS = ROOT / "art" / "animations" / "Muscle" / "uploaded_ids.txt"
RESTS = ROOT / "art" / "animations" / "Muscle" / "bench_bar_rest.txt"
OUT = ROOT / "src" / "shared" / "Config" / "MuscleLiftAnimations.luau"
LINE = re.compile(r"^Muscle_(\d+)_(plain|max)_(Station|Setup|Rerack|Fail)_(\w+)\s+(rbxassetid://\d+)\s*$")
KINDS = {"Station": "reps", "Setup": "setups", "Rerack": "reracks", "Fail": "fails"}
LIFTS = ("Squat", "Bench", "Deadlift", "DeadliftSumo", "DeadliftSumo_B")
FAIL = re.compile(r"^(?:(Bailout|Grinder|Dramatic)_)?(Squat|Bench|Deadlift|DeadliftSumo)_([12])$")

HEAD = '''--!strict
--[[
	MuscleLiftAnimations
	Shared / Config

	THE MUSCLE BODY'S OWN LIFTS (user 2026-12-08: "all animations should be based off the muscle bodies"; 2026-12-09:
	"have the bodies for the game to be only muscle"; GAME_DESIGN.md 38.2). The muscle body stands on its own skeleton,
	a different one for each weight class, so the cartoon body's lift animations do not fit it (the bar ran through its
	hips). Its lifts are solved for each body by art/scripts/station_animations.py and setup_animations.py with
	LIFTER_RIG=v2, kept in art/animations/Muscle, and uploaded with the user's OK ("Yes upload them", 2026-12-09).

	One SET per solved body: "<kg>_plain" (untrained) and "<kg>_max" (fully trained). Each has the three reps (the same
	6-second loop, stage times and bar windows as StationAnimationConfig's), the three meet set-ups and the squat
	re-racks, the sumo deadlift (reps.DeadliftSumo, setups.DeadliftSumo / _B), and eight of them every missed lift in all
	four styles. A lifter gets the set of the NEAREST solved class, "max" when their three lift levels average a half or
	more. Looks only: nothing here affects training or results.

	WRITTEN BY art/scripts/make_muscle_lift_config.py from art/animations/Muscle/uploaded_ids.txt. Do not edit the ids
	by hand: append the new upload's line to that file and run the script again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClothesConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("ClothesConfig"))

local MuscleLiftAnimations = {}

export type Set = {
	reps: { [string]: string },
	setups: { [string]: string },
	reracks: { [string]: string },
	-- This body's own missed lifts, "<Style>_<Lift>_<part>" (Default_Squat_1, Grinder_DeadliftSumo_2); nil = not made for
	-- this class: failFor takes the nearest class that has them.
	fails: { [string]: string }?,
	-- Where the racked BENCH bar sits for this body, studs above the rack's floor: just under its own lockout
	-- (station_animations.py BAR_REST_BENCH_Y). Nil = not known: StationVisuals keeps its own rule.
	benchBarRest: number?,
}

'''

TAIL = '''
-- The set for a weight class (its kg) and the three lift levels (each 0..1), or nil when none is uploaded: the
-- nearest solved class, "max" when the levels average a half or more (else "plain", or whichever of the two exists).
function MuscleLiftAnimations.setFor(classKg: number?, levels: Vector3?): Set?
	local kg: number = if classKg then classKg else 59
	local trained = levels ~= nil and (levels.X + levels.Y + levels.Z) / 3 >= 0.5
	local best: number? = nil
	for _, solved in ipairs(MuscleLiftAnimations.Classes) do
		if best == nil or math.abs(solved - kg) < math.abs(best - kg) then
			best = solved
		end
	end
	if best == nil then
		return nil
	end
	local first = if trained then "max" else "plain"
	local second = if trained then "plain" else "max"
	return MuscleLiftAnimations.Sets[string.format("%d_%s", best, first)]
		or MuscleLiftAnimations.Sets[string.format("%d_%s", best, second)]
end

-- The set for `character`, or nil when it is not a muscle body (or nothing is uploaded).
function MuscleLiftAnimations.forCharacter(character: Instance): Set?
	if character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	return MuscleLiftAnimations.setFor(if typeof(kg) == "number" then kg else nil,
		if typeof(levels) == "Vector3" then levels else nil)
end

-- `character`'s own rep of `lift`, or nil (not a muscle body, or that rep is not uploaded).
function MuscleLiftAnimations.repFor(character: Instance, lift: string): string?
	local set = MuscleLiftAnimations.forCharacter(character)
	local id = set and set.reps[lift]
	return if id and id ~= "" then id else nil
end

-- `character`'s own animation of the missed lift `key` ("Default_Squat_1": StationAnimationConfig.failKey), or nil (not
-- a muscle body, or not uploaded). Eight bodies have misses; the classes between them borrow the nearest one's, which is
-- within a few hundredths of a stud of their own height.
function MuscleLiftAnimations.failFor(character: Instance, key: string?): string?
	local own = MuscleLiftAnimations.forCharacter(character)
	if own == nil or key == nil then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	local at: number = if typeof(kg) == "number" then kg else 59
	local build = if typeof(levels) == "Vector3" and (levels.X + levels.Y + levels.Z) / 3 >= 0.5 then "max" else "plain"
	local best: string?, bestGap = nil, math.huge
	for _, solved in ipairs(MuscleLiftAnimations.Classes) do
		local set = MuscleLiftAnimations.Sets[string.format("%d_%s", solved, build)]
		local id = set and set.fails and set.fails[key]
		if id and id ~= "" and math.abs(solved - at) < bestGap then
			best, bestGap = id, math.abs(solved - at)
		end
	end
	return best
end

-- Every muscle body rep of `lift`, for telling which animation is playing (StationAnimationConfig.repIdsFor).
function MuscleLiftAnimations.repIds(lift: string): { string }
	local ids = {}
	for _, set in pairs(MuscleLiftAnimations.Sets) do
		for _, name in ipairs(if lift == "Deadlift" then { lift, "DeadliftSumo" } else { lift }) do
			local id = set.reps[name]
			if id and id ~= "" then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

return MuscleLiftAnimations
'''


def main():
    if not IDS.is_file():
        sys.exit(f"Missing {IDS}")
    sets = {}
    for raw in IDS.read_text(encoding="utf-8").splitlines():
        if not raw.strip() or raw.lstrip().startswith("#"):
            continue
        m = LINE.match(raw.strip())
        if not m:
            sys.exit(f"Cannot read this line of {IDS.name}: {raw!r}")
        kg, build, kind, lift, asset = m.groups()
        if kind == "Fail":
            f = FAIL.match(lift)
            if not f:
                sys.exit(f"Unknown fail in {raw!r}")
            lift = f"{f[1] or 'Default'}_{f[2]}_{f[3]}"
        elif lift not in LIFTS:
            sys.exit(f"Unknown lift in {raw!r}")
        sets.setdefault((int(kg), build), {}).setdefault(KINDS[kind], {})[lift] = asset
    if not sets:
        sys.exit("No uploads listed")
    rests = {}
    if RESTS.is_file():
        for raw in RESTS.read_text(encoding="utf-8").splitlines():
            if raw.strip() and not raw.lstrip().startswith("#"):
                name, value = raw.split()
                kg, build = name.split("_")
                rests[(int(kg), build)] = float(value)
    out = [HEAD, "MuscleLiftAnimations.Sets = {\n"]
    for (kg, build) in sorted(sets, key=lambda k: (k[0], k[1] == "max")):
        out.append(f'\t["{kg}_{build}"] = {{\n')
        for field in ("reps", "setups", "reracks"):
            pairs = sets[(kg, build)].get(field, {})
            inner = ", ".join(f'{lift} = "{pairs[lift]}"' for lift in LIFTS if lift in pairs)
            out.append(f"\t\t{field} = {{ {inner} }},\n" if inner else f"\t\t{field} = {{}},\n")
        fails = sets[(kg, build)].get("fails", {})
        if fails:
            out.append("\t\tfails = {\n" + "".join(f'\t\t\t{k} = "{v}",\n' for k, v in sorted(fails.items())) + "\t\t},\n")
        if (kg, build) in rests:
            out.append(f"\t\tbenchBarRest = {rests[(kg, build)]:.3f},\n")
        out.append("\t},\n")
    out.append("} :: { [string]: Set }\n\n")
    classes = sorted({kg for kg, _ in sets})
    out.append("-- The weight classes that have a set, lightest first.\n")
    out.append("MuscleLiftAnimations.Classes = { " + ", ".join(str(c) for c in classes) + " }\n")
    out.append(TAIL)
    OUT.write_text("".join(out), encoding="utf-8", newline="\n")
    print(f"wrote {OUT.relative_to(ROOT)}: {len(sets)} sets, classes {classes}")


if __name__ == "__main__":
    main()
