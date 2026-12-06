# Hook for build_cartoon_rig_05.py / check_bodies_05.py (BODY05_BUILDS): the six build slots made from the growing
# body (build_generated_bodies_02.py). Same six build names and order as the live bodies, so every downstream tool
# (gear fitter, export, game config keys) keeps working. arm_x / pivot_x / hand come from the build script's specs file.
#   set BODY05_BUILDS=D:\Powerlifting Roblox\art\scripts\gen_body_builds_02.py
#   set RIG05_OUT=D:\Powerlifting Roblox\art\blender\GeneratedBodies_02_Rigged.blend
#   blender -b art/blender/GeneratedBodies_02.blend --python art/scripts/build_cartoon_rig_05.py
import json as _json

# The generated bodies' armpits sit lower than the live bodies': rig_05's shoulder spread reaches 0.85 below the joint
# with 200 rounds (live: 0.57 / 120). Chosen 2026-12-03: the armpit pinch with raised arms softened on the slimmer
# builds; anim_qa PASS on Setup_Squat, Celebrate_ArmsUpBounce, Entrance_Hype_OverheadClap, Emote_DoubleBiceps.
os.environ.setdefault("RIG05_SPREAD_DROP", "0.85")
os.environ.setdefault("RIG05_SPREAD_ROUNDS", "200")
# Armpit pass (2026-12-03, user: "Yes, keep going" on the big builds' armpits). check_bodies_05 shoulder folds
# (SquatBarHold / ArmsUp / OverheadClap) before -> after:
#   Fat 200/14/4 -> 28/4/22, Muscular 144/144/52 -> 14/18/0, Big and buff 228/159/192 -> 13/52/0,
#   Skinny 46/70/44 -> 28/36/44, Skinny-fat and Fit unchanged-ish (0-14).
# 1. the fold solve reaches down to elbow + 0.15 (live 0.4): these bodies' armpit crease sits lower;
# 2. Muscular and Big and buff re-solve the shoulder for their own shape (Fat was better on the shared answer);
# 3. NO deltoid-cap patch: it was made for the live Big and buff's head clash, here it caused most of its folds
#    (221-235 -> 0-52 without it), and anim_qa upper_in_head stays 0.00 on every overhead clip without it.
os.environ.setdefault("SOLVE_ARM_FLOOR", "0.15")
os.environ.setdefault("RIG05_SOLO_BUILDS", "Muscular,BigBuff,Champion")
# Champion (2026-12-04, EXPERIMENTAL) is left out of the shared shoulder/hip solve, so the six approved builds keep
# exactly the weights they had; it gets its own shoulder solve from the shared answer (RIG05_SOLO_BUILDS).
os.environ.setdefault("RIG05_SHARED_SKIP", "Champion")
os.environ.setdefault("RIG05_CAP_BUILDS", "none")

# skeleton v2 and straight arms (2026-12-04): the same numbers the build script used (L is body_05's, changed in place)
exec(open(os.path.join(ROOT, "art", "scripts", "gen_body_skeleton_02.py"), encoding="utf-8").read())
apply_skeleton(L)
_GEN02_SPECS = _json.load(open(os.environ.get("GEN02_SPECS") or
                               os.path.join(ROOT, "art", "blender", "GeneratedBodies_02_specs.json")))["specs"]
ORDER = tuple(_GEN02_SPECS)          # (the seven builds, or the ladder M00..M10 + F01..F05, in build order)
BASE = "Fit"
OUT_BLEND = os.path.join(ROOT, "art", "blender", "GeneratedBodies_02.blend")


def body_spec(build):
    return dict(_GEN02_SPECS[build])
