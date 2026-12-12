# Unlockable fail styles (user 2026-11-11: "Replace the failure itself", "3 styles", played at every meet): each style
# is a full set of the six fails (fail_animations.py), one for each part of each lift, made with the same rig and
# helpers. Like the defaults, each starts about where its part stops in the meet (the server cross-fades into it), ends
# standing (bench: lying, relaxed), and lets go of the bar at its "release" (the spotters take it; the deadlift is set
# down), the spotters reaching it at "catch". Lengths stay near the defaults' so no meet gets slower.
#
#   GRINDER   long shaking grinds that get close, then give out
#   BAILOUT   quick escapes: dumps the squat off the back, lets go at once on the bench, drops the deadlift fast
#   DRAMATIC  big collapses and frustration: floor slaps, hands on the head, flopped out on the bench
#
#   blender -b --factory-startup --python art/scripts/fail_styles.py -- [preview folder]
# writes art/animations/Fail_<Style>_<Lift>_<Part>.rbxmx (Action priority, not looped) and, with a folder, preview
# sheets there. Publish with art/scripts/upload_animations.py; ids and timings go in StationAnimationConfig.FailStyles.
import importlib.util
import math
import os
import sys

from mathutils import Matrix, Vector

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"
_spec = importlib.util.spec_from_file_location("fail_animations", os.path.join(_HERE, "fail_animations.py"))
F = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(F)
S = F.S
sq, dl, bk, HANG, tremble = F.sq, F.dl, F.bk, F.HANG, F.tremble
SAMPLE_STEP = F.SAMPLE_STEP


# ---------------------------------------------------------------- helpers
def arms_to(p, target, start):
    """Arm angles that put the hands at `target` (root frame, left hand; the right mirrored) for a standing key."""
    a, _ = S.solve_arms(F.standing_body_pose(p), target, start)
    return a


def stand(arm=None, neck=-10.0):
    return sq(0.0, arm=arm or HANG, neck=neck)


def hips(neck=-22.0):
    s = stand(neck=neck)
    return F.planted(dict(s, **F.hips_hold(s), neck=neck))


# Hands on the head, as the celebrations' fixed hold (celebration_animations._HOLD_HEAD, 2026-11-15; the old target sat
# behind the head and threw the elbows back, anim_qa elbow_back ~1.0; user rule 1: "elbows out to the sides, never back
# behind the head"): the hand at the side of the head just under the crown (chest frame, as _HEAD_CLAMP), the wrist
# pitched 70 and rolled a quarter turn so the big hand drapes over the crown, the elbows out to the sides at ear height,
# a touch forward.
_HEAD_UP = (S.JOINTS["Neck"][2][1] - S.JOINTS["Neck"][3][1]) - (S.BLOCK_JOINTS["Neck"][2][1] - S.BLOCK_JOINTS["Neck"][3][1])
HEAD_HAND = Vector((-0.88, 2.24 + _HEAD_UP, 0.0))      # (chest frame: from the upper torso's centre)
HEAD_ELBOW = (-1.0, 0.3, -0.2)
HEAD_WRIST = (S.rx(70.0) @ S.ry(-90.0)).to_quaternion()
_HEAD_HOLD = {}


def head_hold():
    """{"arm", "wrist"} with both hands on top of the head, for an upright key (solved once in the chest's frame)."""
    if not _HEAD_HOLD and F.MUSCLE:
        # (the muscle body: the hands on the upper sides of its own head, 1.0 wide and tall over the neck at 59 kg. A
        #  fully grown or a fat heavy body can't get its arms up there cleanly: its hands go to its waist instead)
        if max(S._LH["CLASS_THICK"] * F._LEVEL, S.FAT_V2) > 0.35:
            _HEAD_HOLD.update(F.hips_hold(None))
        else:
            body = F.standing_body_pose(stand())
            w = S.forward_kinematics(Matrix.Identity(4), body)
            neck = S.joint_point(w, "Neck")
            n = Vector((-0.8, 0.6, 0.0)).normalized()
            # (2026-12-10: the GAME'S head is the same 1.2 on every weight class; scaled with the class, the 53 kg
            #  starter's hands were solved for a 1.08 head and sank inside the real one)
            skin = neck + Vector((-0.46, 0.84, 0.0))
            _HEAD_HOLD.update(F.place_hand(body, skin + n * S.HAND_HALF, n, (0.5, 0.75, 0.25), (-1.0, 0.1, -0.35),
                                           turns=(-60.0, -30.0, 0.0, 30.0, 60.0)))
    if not _HEAD_HOLD:
        body = F.standing_body_pose(stand())
        w = S.forward_kinematics(Matrix.Identity(4), body)
        a, _ = F.solve_hand(body, w["UpperTorso"] @ HEAD_HAND, HEAD_ELBOW, HEAD_WRIST, at="hand")
        _HEAD_HOLD.update(arm=a, wrist=HEAD_WRIST)
    return {"arm": dict(_HEAD_HOLD["arm"]), "wrist": _HEAD_HOLD["wrist"].copy()}


def head_hands(neck=18.0):
    """Standing, both hands on top of the head, looking up: frustration."""
    s = stand(neck=neck)
    return F.planted(dict(s, **head_hold(), neck=neck))


def bent_over(neck=10.0):
    """Bent over, hands on the knees, catching a breath: a deadlift-stance key (the feet stay where they stood at the
    bar; 2026-11-15: a squat-stance key here slid the planted feet 0.4). The wrists rest just above the knees on the
    front of the thighs, palms on them, fingers down toward the knees, elbows a little out."""
    torso, thigh, shin = -42.0, 18.0, -14.0
    if F.MUSCLE:                                      # (shorter arms: bent lower, the hands laid on its own thighs)
        torso, thigh, shin = -62.0, 30.0, -26.0
        body = S._deadlift_body(torso, thigh, shin)
        w = S.forward_kinematics(Matrix.Identity(4), body)
        knee, hip = S.joint_point(w, "LeftKnee"), S.joint_point(w, "LeftHip")
        up = (hip - knee).normalized()
        front = (Vector((0, 0, -1)) + up * up.z).normalized()
        a = F.skin_hold(body, knee + up * 0.3 * S._LH["CLASS_HEIGHT"] + front * 0.35 * S._LH["CLASS_WIDTH"], -up, front,
                        (-1.0, 0.1, 0.0), turns=(-60.0, -30.0, 0.0, 30.0, 60.0))
        return {"mode": "deadlift", "torso": torso, "thigh": thigh, "shin": shin, "held": False, "arm": a["arm"],
                "neck": neck, "grip": 0.0, "wrist": a["wrist"]}
    body = S._deadlift_body(torso, thigh, shin)
    w = S.forward_kinematics(Matrix.Identity(4), body)
    knee, hip = S.joint_point(w, "LeftKnee"), S.joint_point(w, "LeftHip")
    up = (hip - knee).normalized()
    fwd = Vector((0, 0, -1))
    front = (fwd - up * fwd.dot(up)).normalized()
    target = knee + up * KNEE_HAND_UP + front * KNEE_HAND_OUT + Vector((-KNEE_HAND_SIDE, 0.0, 0.0))
    a, _ = F.solve_hand(body, target, KNEE_ELBOW)
    fingers = -up + Vector((0.3, 0.0, 0.0))                                 # down the thigh, a little inward
    ut = w["UpperTorso"].to_3x3().inverted()
    q = F.wrist_for(body, a, ut @ -front, ut @ fingers)
    return {"mode": "deadlift", "torso": torso, "thigh": thigh, "shin": shin, "held": False, "arm": a, "neck": neck,
            "grip": 0.0, "wrist": q}


# the wrist above the knee joint, out in front of the thigh's middle, and toward its outer side (clear of Fat's thighs)
# (2026-11-16, clothes count as the body: 0.5 up / 0.15 out to the side, elbows out and a little back, put the forearms
#  0.31 into the singlet over Fat's belly and the hands into Skinny's belt as he bent over; now the hands sit lower,
#  just above the knees and further to their outer side, the elbows straight out to the sides, so the forearms come
#  down outside the belly; and on the way down the arms swing out wider (down), not through the thighs)
KNEE_HAND_UP, KNEE_HAND_OUT, KNEE_HAND_SIDE = 0.2, 0.68, 0.6
KNEE_ELBOW = (-1.0, -0.1, 0.0)


# Pushing the squat bar up and back off the shoulders (a bail-out dump), then the hands come away.
# (2026-11-15: swung forward, swing -10/-25 -> +10: the raised arms put the elbows 0.6-0.7 behind the shoulders, anim_qa
# elbow_back_raised; user rule 1: an elbow never points behind the body. The hands push up and let the bar go behind.)
# (2026-11-16: swing 10 -> 18: on the widest build, BigBuff, the elbow still sat right at the 0.40 limit behind the
#  shoulder on the way up)
PUSH = {"raise": 60.0, "swing": 18.0, "twist": 60.0, "elbow": 90.0}
PUSH_UP = {"raise": 140.0, "swing": 10.0, "twist": 30.0, "elbow": 20.0}
SHAKE_OUT = {"raise": 14.0, "swing": 6.0, "twist": 0.0, "elbow": 20.0}


# ---------------------------------------------------------------- bench keys with free arms
# bk() keys drive both arms along the press; a bench key here may also carry its own arm angles ("armL", "armR",
# S.arms parameters) blended in by "free" (0 the press, 1 the given arms), for gestures while lying.
RELAXED = F.RELAXED


def bkf(ul, ur=None, kick_l=0.0, kick_r=0.0, relax=0.0, neck=0.0, free=0.0, arm_l=None, arm_r=None):
    k = bk(ul, ur, kick_l, kick_r, relax, neck)
    k["free"] = free
    k["armL"] = dict(arm_l or RELAXED)
    k["armR"] = dict(arm_r or arm_l or RELAXED)
    return k


def build_bench(p, extra_u=0.0):
    thigh, table = F._bench()
    pose = {"Neck": S.rx(p["neck"])}
    left = S._bench_legs_at(thigh + p["kl"])
    right = S._bench_legs_at(thigh + p["kr"])
    for k in ("LeftHip", "LeftKnee", "LeftAnkle"):
        pose[k] = left[k]
    for k in ("RightHip", "RightKnee", "RightAnkle"):
        pose[k] = right[k]

    def arm(u, own):
        a = S.lerp_angles(table, max(0.0, min(1.0, u + extra_u)))
        a = F.lerp(a, RELAXED, p["relax"])
        return F.lerp(a, own, p.get("free", 0.0))
    al = S.arms(arm(p["ul"], p.get("armL", RELAXED)))
    ar = S.arms(arm(p["ur"], p.get("armR", RELAXED)))
    pose["LeftShoulder"], pose["LeftElbow"] = al["LeftShoulder"], al["LeftElbow"]
    pose["RightShoulder"], pose["RightElbow"] = ar["RightShoulder"], ar["RightElbow"]
    if S.MODERN:   # (the hands round the bar as the rep holds it, letting go as they relax or gesture)
        pose.update(S.bench_wrists(pose, (1.0 - p["relax"]) * (1.0 - p.get("free", 0.0))))
    return pose


def sample(keys, t, shake):
    a, b, u = F.at(keys, t)
    if a["mode"] == "bench":
        return build_bench(F.lerp_params(a, b, u), shake)
    return F._sample(keys, t, shake)


# ---------------------------------------------------------------- GRINDER
def grinder_squat_1():
    return [(0.0, sq(0.6)), (0.5, sq(1.0, torso_add=-10.0)), (1.0, sq(0.97, torso_add=-12.0)),
            (2.6, sq(0.8, torso_add=-16.0)), (3.0, sq(0.82, torso_add=-18.0)), (3.5, sq(1.02, torso_add=-20.0)),
            (4.3, stand()), (5.2, hips())]


def grinder_squat_2():
    return [(0.0, sq(1.0)), (0.6, sq(0.9, torso_add=-8.0)), (2.4, sq(0.66, torso_add=-12.0)),
            (3.0, sq(0.68, torso_add=-14.0)), (3.6, sq(1.0, torso_add=-16.0)), (4.6, stand(neck=-12.0)),
            (5.6, hips(-24.0))]


def grinder_bench_1():
    return [(0.0, bkf(0.5)), (0.4, bkf(1.0)), (0.7, bkf(0.97)), (2.3, bkf(0.78, 0.8)), (2.8, bkf(0.8, 0.82)),
            (3.2, bkf(1.0)), (3.7, bkf(1.0, relax=1.0, neck=-6.0)), (4.6, bkf(1.0, relax=1.0, neck=-10.0))]


def grinder_bench_2():
    return [(0.0, bkf(1.0)), (1.6, bkf(0.5, 0.52)), (2.4, bkf(0.46, 0.5)), (3.0, bkf(1.0)),
            (3.5, bkf(1.0, relax=1.0, neck=-6.0)), (4.6, bkf(1.0, relax=1.0, neck=-10.0))]


def grinder_deadlift_1():
    b = F._dl_bottom()
    inch = F.on_floor(dl(0.9, torso_add=-8.0, thigh_add=-b[1] * 0.25, shin_add=-b[2] * 0.25), 0.16)
    return [(0.0, dl(1.0)), (0.4, dl(1.0, torso_add=-4.0)), (2.0, inch), (2.4, inch), (2.8, dl(1.0)),
            (3.5, dl(0.0, held=False)), (4.0, dl(0.0, held=False, **F.dl_hips(), neck=-20.0)),
            (4.8, dl(0.0, held=False, **F.dl_hips(), neck=-24.0))]


def grinder_deadlift_2():
    return [(0.0, dl(0.70)), (1.6, dl(0.45, torso_add=-3.0, shin_add=-3.0)), (2.1, dl(0.47, torso_add=-4.0)),
            (2.6, dl(1.0)), (3.2, dl(0.0, held=False)), (3.9, dl(0.0, held=False, **F.dl_hips(), neck=-20.0))]


# ---------------------------------------------------------------- BAILOUT
def bailout_squat_1():
    return [(0.0, sq(0.6)), (0.3, sq(0.72, torso_add=10.0, arm=PUSH)), (0.6, sq(0.68, torso_add=8.0, arm=PUSH_UP)),
            (1.0, sq(0.5, torso_add=-6.0, arm=HANG)), (1.6, stand()), (2.4, hips()), (3.4, hips(-26.0))]


def bailout_squat_2():
    return [(0.0, sq(1.0)), (0.3, sq(1.0, torso_add=10.0, arm=PUSH)), (0.55, sq(0.95, torso_add=8.0, arm=PUSH_UP)),
            (1.3, sq(0.4, arm=HANG)), (2.0, stand()), (2.7, hips()), (3.4, hips(-26.0))]


def bailout_bench_1():
    return [(0.0, bkf(0.5)), (0.3, bkf(0.95)), (0.55, bkf(0.95)), (1.1, bkf(1.0, relax=1.0, neck=-4.0)),
            (3.0, bkf(1.0, relax=1.0, neck=-8.0))]


def bailout_bench_2():
    return [(0.0, bkf(1.0)), (0.4, bkf(0.75)), (0.65, bkf(0.78)), (1.2, bkf(1.0, relax=1.0, neck=-4.0)),
            (3.0, bkf(1.0, relax=1.0, neck=-8.0))]


def bailout_deadlift_1():
    # (muscle body: the bar is down and still when the hands let go at 0.9, not already coming up with him)
    down = [(0.9, dl(1.0))] if F.MUSCLE else []
    return [(0.0, dl(1.0)), (0.4, dl(0.97, torso_add=-4.0)), (0.8, dl(1.0))] + down + [(1.5, dl(0.0, held=False)),
            (2.2, dl(0.0, held=False, arm=SHAKE_OUT, neck=-6.0)), (3.4, dl(0.0, held=False, **F.dl_hips(),
                                                                          neck=-20.0))]


def bailout_deadlift_2():
    return [(0.0, dl(0.70)), (0.3, dl(0.74)), (0.6, dl(0.76, held=False, neck=0.0)), (1.4, dl(0.0, held=False)),
            (2.2, dl(0.0, held=False, **F.dl_hips(), neck=-20.0)),
            (3.0, dl(0.0, held=False, **F.dl_hips(), neck=-24.0))]


# ---------------------------------------------------------------- DRAMATIC
def dramatic_squat_1():
    keys = F._squat_1_keys()
    by_time = dict(keys)
    kneel = by_time[1.8]
    slap_up = dict(kneel, arm={"raise": 14.0, "swing": 105.0, "twist": 0.0, "elbow": 70.0}, neck=4.0)
    return [(0.0, keys[0][1]), (0.6, by_time[0.6]), (1.1, by_time[1.1]), (1.45, by_time[1.45]), (1.8, kneel),
            (2.15, slap_up), (2.4, kneel), (2.75, slap_up), (3.0, kneel), (3.6, dict(kneel, neck=-10.0)),
            (4.4, by_time[3.7] if F.MUSCLE else
             sq(1.0, torso_add=-14.0, arm={"raise": 10.0, "swing": 55.0, "twist": 0.0, "elbow": 25.0}, neck=10.0)),
            (5.0, stand()), (5.6, head_hands())]


def dramatic_squat_2():
    keys = F._squat_2_keys()
    sit = keys[-3][1] if len(keys) >= 3 else keys[-1][1]
    for _, k in keys:
        if k.get("mode") == "ground":
            sit = k
            break
    # (2026-11-16: the old raw arm angles put the hands behind the head, 0.2-0.4 into the singlet and tee at the upper
    #  back on every build, anim_qa arm_in_outfit; now the same hands-on-the-head hold as standing: hands on the crown,
    #  elbows out to the sides)
    sit_head = dict(sit, **head_hold(), neck=18.0)
    return [(0.0, sq(1.0)), (0.45, sq(0.86, torso_add=-8.0)), (1.6, sq(0.88, torso_add=-12.0)),
            (2.6, sit), (3.2, sit_head), (4.2, sit_head), (5.0, stand(neck=-6.0)), (5.6, hips())]


def dramatic_bench_1():
    flop = {"raise": 80.0, "swing": 0.0, "twist": 0.0, "elbow": 10.0}
    return [(0.0, bkf(0.5)), (0.35, bkf(1.0)), (0.7, bkf(0.95, 1.0, kick_l=40.0)), (1.0, bkf(1.0, 0.95, kick_r=40.0)),
            (1.3, bkf(0.96, 0.98, kick_l=40.0)), (1.6, bkf(0.98, 0.96, kick_r=40.0)), (2.2, bkf(1.0)),
            (2.8, bkf(1.0, relax=1.0, neck=-6.0, free=1.0, arm_l=flop)),
            (4.6, bkf(1.0, relax=1.0, neck=-12.0, free=1.0, arm_l=flop))]


def dramatic_bench_2():
    face = {"raise": 12.0, "swing": 150.0, "twist": 0.0, "elbow": 115.0}
    return [(0.0, bkf(1.0)), (0.6, bkf(0.67, 0.65)), (1.0, bkf(0.74, 0.6)), (1.9, bkf(0.76, 0.62)), (2.5, bkf(1.0)),
            (2.8, bkf(1.0)), (3.4, bkf(1.0, relax=1.0, free=1.0, arm_l=face, neck=-4.0)),
            (4.0, bkf(1.0, relax=1.0, free=1.0, arm_l=face, neck=-6.0)),
            (4.6, bkf(1.0, relax=1.0, neck=-10.0))]


def dramatic_deadlift_1():
    b = F._dl_bottom()
    stuck = F.on_floor(dl(0.95, torso_add=-6.0, thigh_add=-b[1] * 0.4, shin_add=-b[2] * 0.4), 0.06)
    down = [(3.0, dl(1.0))] if F.MUSCLE else []              # (as bailout_deadlift_1: let go at 3.0)
    return [(0.0, dl(1.0)), (0.5, stuck), (1.4, stuck), (1.8, dl(1.0)), (2.2, stuck), (2.8, dl(1.0))] + down + [
            (3.5, dl(0.0, held=False)), (4.1, dl(0.0, held=False, **head_hold(), neck=18.0)),
            (4.8, dl(0.0, held=False, **head_hold(), neck=16.0))]


def dramatic_deadlift_2():
    soft = dict(torso_add=-8.0, shin_add=-8.0)
    # (2026-11-15: raise 8 -> 18, swing -30 -> -20: on the way down to the knees the hands brushed through the thighs)
    # (2026-11-16: raise 18 -> 28, swing -20 -> -5, elbow 5 -> 15: with the hands nearer the knees they swung through
    #  the singlet shorts on the way down)
    down = {"raise": 28.0, "swing": -5.0, "twist": 0.0, "elbow": 15.0}
    if F.MUSCLE:                             # (its thighs are closer to its arms: further out and forward on the way)
        down = {"raise": 44.0, "swing": 30.0, "twist": 0.0, "elbow": 25.0}
    return [(0.0, dl(0.70)), (0.5, dl(0.72, **soft)), (1.0, dl(0.62, torso_add=-4.0, shin_add=-4.0)),
            (1.3, dl(0.75, **soft)), (1.45, dl(0.76, **soft)), (1.8, dl(0.76, held=False, neck=0.0, **soft)),
            (2.3, dl(0.0, held=False, arm=down, neck=-12.0)), (3.0, bent_over()), (3.9, bent_over(6.0))]


# ---------------------------------------------------------------- the styles
def grind(t0, t1, amp, hz=7.0):
    return lambda t: tremble(t, t0, t1, amp, hz)


STYLES = {
    "Grinder": {
        "Squat_1": (grinder_squat_1, 5.2, 3.6, 3.2, grind(0.9, 3.4, 1.8)),
        "Squat_2": (grinder_squat_2, 5.6, 3.8, 3.4, grind(0.5, 3.5, 1.9)),
        "Bench_1": (grinder_bench_1, 4.6, 3.4, 3.1, grind(0.8, 3.0, 0.025, 8.0)),
        "Bench_2": (grinder_bench_2, 4.6, 3.3, 2.9, grind(0.4, 2.6, 0.025, 8.0)),
        "Deadlift_1": (grinder_deadlift_1, 4.8, 2.9, None, grind(0.3, 2.6, 2.0)),
        "Deadlift_2": (grinder_deadlift_2, 3.9, 2.7, None, grind(0.2, 2.2, 1.6)),
    },
    "Bailout": {
        "Squat_1": (bailout_squat_1, 3.4, 0.6, 0.5, grind(0.0, 0.0, 0.0)),
        "Squat_2": (bailout_squat_2, 3.4, 0.55, 0.45, grind(0.0, 0.0, 0.0)),
        "Bench_1": (bailout_bench_1, 3.0, 0.7, 0.45, grind(0.0, 0.0, 0.0)),
        "Bench_2": (bailout_bench_2, 3.0, 0.8, 0.55, grind(0.0, 0.0, 0.0)),
        "Deadlift_1": (bailout_deadlift_1, 3.4, 0.9, None, grind(0.1, 0.8, 1.0)),
        "Deadlift_2": (bailout_deadlift_2, 3.0, 0.35, None, grind(0.0, 0.0, 0.0)),
    },
    "Dramatic": {
        "Squat_1": (dramatic_squat_1, 5.6, 1.3, 0.9, grind(0.4, 1.2, 1.5)),
        "Squat_2": (dramatic_squat_2, 5.6, 2.6, 2.1, grind(0.5, 2.2, 1.6)),
        "Bench_1": (dramatic_bench_1, 4.6, 2.2, 1.5, grind(0.5, 2.2, 0.03, 9.0)),
        "Bench_2": (dramatic_bench_2, 4.6, 2.8, 2.2, grind(0.7, 2.4, 0.04, 9.0)),
        "Deadlift_1": (dramatic_deadlift_1, 4.8, 3.0, None, grind(0.4, 2.8, 2.2)),
        "Deadlift_2": (dramatic_deadlift_2, 3.9, 1.45, None, grind(0.2, 1.4, 1.5)),
    },
}
_KEYS = {}


def pose_of(style, name):
    keys_fn, length, _release, _catch, shake = STYLES[style][name]

    def pose(t):
        key = (style, name)
        if key not in _KEYS:
            _KEYS[key] = keys_fn()
        return sample(_KEYS[key], max(0.0, min(length, t)), shake(t))
    return pose


# ---------------------------------------------------------------- export, checks, previews
def export(style, name):
    _, length, *_ = STYLES[style][name]
    pose = pose_of(style, name)
    clip = f"Fail_{style}_{name}"
    refs = iter(range(1, 1_000_000))
    out = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
           f'<Item class="KeyframeSequence" referent="RBX{next(refs)}"><Properties>'
           f'<float name="AuthoredHipHeight">{S.AUTHORED_HIP_HEIGHT:g}</float><bool name="Loop">false</bool>'
           f'<string name="Name">{clip}</string><token name="Priority">2</token>'
           f'</Properties>']
    children = {}
    for joint, (parent, child, c0, c1) in S.JOINTS.items():
        children.setdefault(parent, []).append((child, joint))

    def pose_xml(part, transforms):
        joint = S.CHILD_JOINT.get(part)
        m = transforms.get(joint, Matrix.Identity(4)) if joint else Matrix.Identity(4)
        s = (f'<Item class="Pose" referent="RBX{next(refs)}"><Properties>'
             f'<CoordinateFrame name="CFrame">{S._cframe_xml(m)}</CoordinateFrame>'
             f'<token name="EasingDirection">0</token><token name="EasingStyle">0</token>'
             f'<string name="Name">{part}</string><float name="Weight">1</float></Properties>')
        for child, _ in children.get(part, []):
            s += pose_xml(child, transforms)
        return s + "</Item>"

    steps = int(round(length / SAMPLE_STEP))
    for i in range(steps + 1):
        t = i * SAMPLE_STEP
        out.append(f'<Item class="Keyframe" referent="RBX{next(refs)}"><Properties>'
                   f'<string name="Name">Keyframe</string><float name="Time">{t:.3f}</float></Properties>')
        out.append(pose_xml("HumanoidRootPart", pose(t)))
        out.append("</Item>")
    out.append("</Item></roblox>")
    path = os.path.join(S.OUT_DIR, f"{clip}.rbxmx")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    return path


def base_of(name):
    return S.PREVIEW_BASES["Bench"] if name.startswith("Bench") else S.T((0, S.HRP_STAND_Y, 0))


def lowest(style, name):
    """The lowest corner of the feet, shins, hands, torso and head through the clip (nothing may go below 0; the bench
    figure lies over a bench that isn't there, so its number is only compared with the default's)."""
    _, length, *_ = STYLES[style][name]
    pose = pose_of(style, name)
    low = 9.0
    t = 0.0
    while t <= length + 1e-6:
        w = S.forward_kinematics(base_of(name), pose(t))
        for part in ("LeftFoot", "RightFoot", "LeftLowerLeg", "RightLowerLeg", "LeftHand", "RightHand", "LowerTorso", "Head"):
            sx, sy, sz = S.SIZES[part]
            m = w[part]
            low = min(low, min((m @ Vector((x * sx / 2, y * sy / 2, z * sz / 2))).y
                               for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)))
        t += 0.05
    return low


def preview(folder):
    import bpy
    E_spec = importlib.util.spec_from_file_location("entrance_animations", os.path.join(_HERE, "entrance_animations.py"))
    E = importlib.util.module_from_spec(E_spec)
    E_spec.loader.exec_module(E)
    os.makedirs(folder, exist_ok=True)
    for style, fails in STYLES.items():
        for name, (_, length, release, catch, _) in fails.items():
            scene = E._scene_setup(bpy)
            count, spacing = 8, 4.6
            pose = pose_of(style, name)
            for i in range(count):
                t = length * i / (count - 1)
                objs = E._figure(bpy, f"F{i}", E.COLOURS[0] if t < release else E.COLOURS[2])
                world = S.forward_kinematics(base_of(name), pose(t))
                for part, ob in objs.items():
                    ob.matrix_world = Matrix.Translation(Vector((i * spacing, 0, 0))) @ S.TO_BLENDER @ world[part]
            centre = Vector(((count - 1) * spacing / 2, 0, 2.2))
            # Standing fails from in front (they face Blender -Y); bench fails from above, a little toward the feet.
            view = Vector((3.0, -20.0, 4.0)) if not name.startswith("Bench") else Vector((0.0, -9.0, 22.0))
            E._camera(bpy, scene, centre + view, centre, count * spacing + 2)
            scene.render.resolution_x, scene.render.resolution_y = 1800, 520
            scene.render.filepath = os.path.join(folder, f"Fail_{style}_{name}.png")
            bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    for style, fails in STYLES.items():
        for name, (_, length, release, catch, _) in fails.items():
            print(f"CHECK Fail_{style}_{name}: {length} s, release {release}, catch {catch}, lowest {lowest(style, name):.2f}")
            print("EXPORTED", export(style, name))
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if argv:
        preview(argv[0])
    print("DONE")
