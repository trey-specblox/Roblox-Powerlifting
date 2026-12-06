"""The generated bodies' skeleton and straight arms (2026-12-04). exec'd by build_generated_bodies_02.py and by the
BODY05_BUILDS hook gen_body_builds_02.py (so build_cartoon_rig_05, check_bodies_05 and anim_qa use the same numbers).

SKELETON v2 (user 2026-12-04: "the arms are weirdly too long, and legs weirdly too short", then "All seven builds"):
the old table (TORSO_TALL, arms x1.5) left the hands near the knee; the user's Power Lifters photos have them at the
hips. Arms x1.15, torso x1.15, hips 2.3 (were x1.5, x1.35, 2.0), picked with the deadlift solver
(D:/ClaudeScratch/propsweep/sweep.py on station_animations._solve_deadlift_torso): on today's floor bar it gives shins
upright, hips 0.53 above the knees, shoulders 0.09 in front of the bar, back 45 deg (the approved skeleton: 0.62 /
0.09 / 31). A shorter torso is what lets shorter arms reach (2026-11-13 table: arms x1.2 + torso x1.15 was already
correct technique). GEN02_SKELETON=v1 builds the old table.

STRAIGHT ARMS (user 2026-12-04: "weird Elbow flair ... It should be straight, alined with the whole arm"): the rig
put the elbow and the wrist both at arm_x (forearm hanging straight down) while the upper arm slants out from the
shoulder joint at pivot_x, so every build had a kink at the elbow (11-29 deg; step 4 gen_body_straighten_02 only
took 60% of it out). Now the wrist lies on the line shoulder joint -> elbow, so upper arm, forearm and hand are one
straight line, slanting out like the photos' arms (A-shape). The hand is turned by the same angle (arm_tilt).
GEN02_STRAIGHT=0 keeps the old hanging forearm.
"""
import math as _m
import os as _o

GEN02_SKELETON = _o.environ.get("GEN02_SKELETON", "v2")
GEN02_STRAIGHT = _o.environ.get("GEN02_STRAIGHT", "1") == "1"
# the straight arm leans out at most this much (the live builds' shoulder joint -> elbow gaps on the shorter v2 upper
# arm gave up to 36 deg: hands far out from the body; the photos' arms lean ~15-20 deg). Wider builds get their
# shoulder joint moved out toward the middle of the deltoid instead.
GEN02_ARM_TILT = float(_o.environ.get("GEN02_ARM_TILT", "18"))
# block-skeleton lengths (lifter_heights.py): hips 2.0 -> waist 2.4 -> shoulder 3.763 -> neck 4.0; upper arm 0.7284,
# forearm 0.7596; the arms hang from the shoulder joint
_ARM, _TORSO, _HIPS, _KNEE = 1.15, 1.15, 2.3, 1.172
SKELETON_V2 = dict(A=0.252, K=_KNEE, HJ=_HIPS, W=round(_HIPS + 0.4 * _TORSO, 4),
                   SH=round(_HIPS + 1.763 * _TORSO, 4), N=round(_HIPS + 2.0 * _TORSO, 4))
SKELETON_V2["E"] = round(SKELETON_V2["SH"] - 0.7284 * _ARM, 4)
SKELETON_V2["WR"] = round(SKELETON_V2["E"] - 0.7596 * _ARM, 4)


def arm_gap(gap, L):
    """elbow x minus shoulder-joint x: the live build's gap, capped so the arm leans out at most GEN02_ARM_TILT."""
    if not GEN02_STRAIGHT:
        return gap
    return min(gap, (L["SH"] - L["E"]) * _m.tan(_m.radians(GEN02_ARM_TILT)))


def apply_skeleton(L):
    if GEN02_SKELETON == "v2":
        L.update(SKELETON_V2)
    return L


# HOW the arm ends up straight: the body is still BUILT with the forearm hanging straight down from the elbow (the
# elbow joint of gen_body_joints_02 needs that bend: its knob and the upper arm's socket overlap only when the two
# pieces meet at an angle; built straight, their edges met exactly and left a gap, test 2026-12-04). Step 4,
# gen_body_straighten_02.py, then turns the forearm and hand about the elbow joint fully into line with the upper arm
# (GEN02_STRAIGHT: SA_SPLIT 0, SA_KEEP 0), so the knob stays in its socket.
def arm_line(arm_x, pivot_x, L, z):
    """x of the arm as BUILT at height z: shoulder joint -> elbow, then straight down."""
    return arm_x if z <= L["E"] else pivot_x + (arm_x - pivot_x) * (L["SH"] - z) / (L["SH"] - L["E"])


def wrist_x(arm_x, pivot_x, L):
    return round(arm_line(arm_x, pivot_x, L, L["WR"]), 4)


def arm_tilt(arm_x, pivot_x, L):
    """degrees the hand is turned at build time (0: it hangs; step 4 turns it with the forearm)."""
    return 0.0
