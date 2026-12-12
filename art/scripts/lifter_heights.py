# The cartoon lifters' heights: ONE source for the bodies, their rig, the clothes and every animation script.
#
# OLD heights (the block skeleton's, as every script was written: hips 2.0, waist 2.4, shoulder joint 3.763, neck 4.0)
# go in; NEW heights come out. Three skeleton tables, chosen with the environment variable LIFTER_RIG:
#
#   torso  (DEFAULT, approved 2026-11-13, user: "Height in the torso", then "Yes fix the arms, legs are good")
#          legs x1.0 (ankle 0.252, knee 1.178, hips 2.0, HipHeight 2.0), torso x1.35 (waist 2.54, shoulder joint 4.38,
#          neck 4.70), arms x1.5 of the block arm (elbow 3.287, wrist 2.148; user 2026-11-13 "1." = arms x1.5, was x1.2:
#          the hands hung above the hips and no correct deadlift set-up existed). The new bodies (CHARACTER_ART_DIRECTION.md
#          §10.1, build_cartoon_body_04.py's TORSO_TALL). Head, hands and feet unchanged.
#   taller (user 2026-11-12, "make all three builds noticeably taller"): legs x1.2286 (hips 2.0 -> 2.4), torso and arms
#          x1.15 (waist 2.86, neck 4.70). The v02 cartoon bodies (build_cartoon_body_02.py, build_cartoon_rig_02.py,
#          build_cartoon_clothes_02.py) were built on it: rebuild those with LIFTER_RIG=taller.
#   block  the measured Roblox R15 block rig (everything x1.0; the live game's animations until Phase 5).
#
# The arms have their own factor (ARM): on the torso table they grow MORE than the torso (x1.5 vs x1.35), so the hands
# hang at hip height like a real person's.
import os

TABLES = {
    # NEW_KNEE (2026-11-16, user-approved in the bodies session, build_cartoon_body_05.L["K"] = 1.00, was 1.178): longer
    # thighs, shorter shins, so the singlet's shorts and the knee sleeves have a gap between them. Hips, ankle and the
    # whole leg's length unchanged: thigh x1.2165, shin x0.808. (No NEW_KNEE: the knee moves with the leg.)
    "torso": {"NEW_HIPS": 2.0, "TORSO": 1.35, "ARM": 1.5, "NEW_KNEE": 1.00},
    # v2 (user 2026-12-04 "All seven builds", 2026-12-06 "Earlier plan"): the live muscle body's skeleton
    # (gen_body_skeleton_02.py, GeneratedBodies_02_V2_Jointed.blend, MuscleBody MBD2 joints): longer legs (hips 2.3,
    # knee 1.172), torso and arms x1.15 (shoulder 4.327, neck 4.6, elbow 3.49, wrist 2.616). Every animation is
    # re-made on it into its own folder (the live set stays the torso table's until the muscle body goes live).
    "v2": {"NEW_HIPS": 2.3, "TORSO": 1.15, "ARM": 1.15, "NEW_KNEE": 1.172},
    "taller": {"NEW_HIPS": 2.4, "TORSO": 1.15, "ARM": 1.15},
    "block": {"NEW_HIPS": 2.0, "TORSO": 1.0, "ARM": 1.0},
}
RIG = os.environ.get("LIFTER_RIG", "torso").strip().lower() or "torso"
if RIG not in TABLES:
    raise ValueError(f"LIFTER_RIG must be one of {sorted(TABLES)}, not {RIG!r}")
# WHAT-IF ONLY (proportion experiments, 2026-11-13 deadlift diagnosis): LIFTER_ARM / LIFTER_TORSO / LIFTER_HIPS override
# one number of the chosen table for a scratch run. Never set them for files that go into the game.
TABLES[RIG] = dict(TABLES[RIG])
for _key, _env in (("ARM", "LIFTER_ARM"), ("TORSO", "LIFTER_TORSO"), ("NEW_HIPS", "LIFTER_HIPS"),
                   ("NEW_KNEE", "LIFTER_KNEE")):      # (LIFTER_KNEE: 2026-12-04 proportion sweep)
    if os.environ.get(_env):
        TABLES[RIG][_key] = float(os.environ[_env])

# WEIGHT CLASS SIZE (user 2026-12-06, "Taller + wider", GAME_DESIGN §38.2): on the v2 table, LIFTER_CLASS=<59..120> makes
# that class's skeleton: every height x CLASS_HEIGHT, every sideways / front-back offset x CLASS_WIDTH (the scripts apply
# the width to their joint tables). 59 (or unset) = x1, x1.
CLASS_KG = int(os.environ.get("LIFTER_CLASS", "59") or 59)
# (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))
CLASS_HEIGHT = (CLASS_KG / 59.0) ** 0.30 if RIG == "v2" else 1.0
CLASS_WIDTH = (CLASS_KG / 59.0) ** 0.56 if RIG == "v2" else 1.0
# the head grows with the height (the game's HeadScale on a muscle body, LifterBodyService); 1 below 59 kg
CLASS_HEAD = CLASS_HEIGHT if RIG == "v2" and CLASS_KG >= 59 else 1.0
# THE 53 KG STARTER (user 2026-12-07, "Yes, shrink the 53", GAME_DESIGN §38.2, MuscleBody.classSize): below 59 kg the
# whole body is smaller in EVERY direction by its bodyweight, kg / 59 (53 kg: x0.898); LIFTER_CLASS=<53..58>.
if RIG == "v2" and CLASS_KG < 59:
    CLASS_HEIGHT = CLASS_WIDTH = max(CLASS_KG, 53) / 59.0
# THICKNESS BY WEIGHT CLASS (user 2026-12-07, "Yes, grow to 120", MuscleBody.thickness): the trained body is the LEAN
# one at 59 kg and the BIG one at 120 kg, (kg - 59) / 61 of the way between. The fist's growth with the arms goes with
# it: k = 1 + CLASS_FIST_GROW x arms (lean x1.20, big x1.62 at every stat max).
CLASS_THICK = max(0.0, min(1.0, (CLASS_KG - 59) / 61.0)) if RIG == "v2" else 1.0
CLASS_FIST_GROW = 0.20 + 0.42 * CLASS_THICK if RIG == "v2" else 0.62

ANKLE = 0.25          # below this nothing changes (the feet)
OLD_HIPS = 2.0
NEW_HIPS = TABLES[RIG]["NEW_HIPS"]
LEG = (NEW_HIPS - ANKLE) / (OLD_HIPS - ANKLE)     # 1.0 torso / block, 1.2286 taller (the whole leg)
OLD_KNEE = 1.178                                  # the block skeleton's knee joint
NEW_KNEE = TABLES[RIG].get("NEW_KNEE") or ANKLE + (OLD_KNEE - ANKLE) * LEG
THIGH = (NEW_HIPS - NEW_KNEE) / (OLD_HIPS - OLD_KNEE)   # the upper leg (x1.2165 torso)
SHIN = (NEW_KNEE - ANKLE) / (OLD_KNEE - ANKLE)          # the lower leg (x0.808 torso)
TORSO = TABLES[RIG]["TORSO"]                      # the torso and everything above the hips
ARM = TABLES[RIG]["ARM"]                          # upper and lower arm (the hands keep their size)

if CLASS_HEIGHT != 1.0:
    # (a weight class's skeleton: every height above the floor x CLASS_HEIGHT, so every length along the body too; the
    # root part keeps its 2-stud size, its centre 1.0 over the hips as on every rig)
    NEW_HIPS, NEW_KNEE, ANKLE_NEW = NEW_HIPS * CLASS_HEIGHT, NEW_KNEE * CLASS_HEIGHT, ANKLE * CLASS_HEIGHT
    LEG, THIGH, SHIN = LEG * CLASS_HEIGHT, THIGH * CLASS_HEIGHT, SHIN * CLASS_HEIGHT
    TORSO, ARM = TORSO * CLASS_HEIGHT, ARM * CLASS_HEIGHT
HIP_HEIGHT = NEW_HIPS                              # Humanoid.HipHeight (ClothesConfig.HipHeight)
HRP_STAND_Y = NEW_HIPS + 1.0                       # the 2-stud root part's centre when standing


def z(old):
    """An old (block-skeleton) height on the body to the new one (the arms hang from it: lengths along an arm use ARM)."""
    k = CLASS_HEIGHT           # (1 except a v2 weight class: every height scaled from the floor)
    if old <= ANKLE:
        return old * k
    if old <= OLD_KNEE:
        return (ANKLE + (old - ANKLE) * SHIN / k) * k
    if old <= OLD_HIPS:
        return NEW_KNEE + (old - OLD_KNEE) * THIGH
    return NEW_HIPS + (old - OLD_HIPS) * TORSO


def slope(old):
    """How much a short length at that height stretches."""
    if old <= ANKLE:
        return 1.0
    if old <= OLD_KNEE:
        return SHIN
    return THIGH if old <= OLD_HIPS else TORSO


def span(old_low, old_high):
    """How much a length between two old heights stretches on average."""
    if old_high <= old_low:
        return slope(old_low)
    return (z(old_high) - z(old_low)) / (old_high - old_low)
