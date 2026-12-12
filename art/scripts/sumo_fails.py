# SUMO DEADLIFT FAILS (user 2026-11-28: "You can upload the 3 and start the sumo fails"): the sumo versions of every
# deadlift fail, one per minigame part, in all four fail sets (StationAnimationConfig.Fails / FailStyles):
#
#   Fail_DeadliftSumo_1 / _2                  Default   (fail_animations.py Deadlift_1 / _2)
#   Fail_Bailout_DeadliftSumo_1 / _2          BAIL-OUT  (fail_styles.py bailout_deadlift_1 / _2)
#   Fail_Grinder_DeadliftSumo_1 / _2          GRINDER   (fail_styles.py grinder_deadlift_1 / _2)
#   Fail_Dramatic_DeadliftSumo_1 / _2         DRAMATIC  (fail_styles.py dramatic_deadlift_1 / _2)
#
# Built on Station_DeadliftSumo (sumo_animations.py: the same rig, stance, mixed grip and solvers; nothing there is
# changed) from the real sumo misses in References/Meet Study/Sheffield V Study.md section 7.4 / 5.1:
#   part 1 (the typing pull, from the SET at 1.8 s): the bar never really breaks the floor - the hips rise a little, the
#          chest stays up, the knees stay out, the body shakes 2-4.5 s, then the lifter lets go and stands (the
#          commonest men's sumo miss, 304:19-304:24, 308:12.5-308:17, 316:47.5-316:50, 267:58.0-267:59.6)
#   part 2 (the lockout game, from just above the knees at 2.2 s): the hips will not come through - an inch short with
#          the shoulders in front (264:31.6-264:36.0), soft knees hitching / a re-bend dip (312:13.5-312:16,
#          260:10.6-260:11.6), small hip surges on a slow lockout (305:34.5-305:38.5) - then the bar is lowered by
#          SITTING BACK INTO THE SAME STANCE with both hands on it (beat 18), never dropped from height.
# Each starts EXACTLY on the matching Station_DeadliftSumo pose (seam 0), keeps the sumo stance until the bar is down,
# the hands are off it and the lifter is standing, then steps the feet back in (beat 20: "steps back out of the stance"),
# ending feet together where the walk starts (Setup_DeadliftSumo's first stance), so the game's walk back carries on.
# `release` = the moment the bar is down on the floor and leaves the hands (the game opens the hands then; nothing
# falls, so the bar lands AT the release).
#
#   blender -b --factory-startup --python art/scripts/sumo_fails.py
# writes Fail_*DeadliftSumo_*.rbxmx to ANIM_OUT_DIR (default art/animations). The other scripts are only imported:
# every existing export stays byte-identical.
import importlib.util
import math
import os

from mathutils import Matrix, Quaternion, Vector

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"


def _load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(_HERE, name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


M = _load("sumo_animations")        # the sumo rep: stance, grip, solvers
F = _load("fail_animations")        # tremble, the hands-on-hips hold, the free-hand solver
FS = _load("fail_styles")           # the hands-on-the-head hold, SHAKE_OUT
S, SA, E = M.S, M.SA, M.E
I4 = Matrix.Identity(4)
smooth, lerp = M.smooth, M.lerp
SET, STALL_T, SET_T = M.SET, M.P_STALL, M.P_SET
SAMPLE_STEP = 0.05

# ---------------------------------------------------------------- free-arm holds (chest frame, so any upright key)
_F_STAND = {"torso": 0.0, "thigh": 0.0, "shin": 0.0, "stance": 0.0, "toes": 0.0, "neck": 0.0}
_HOLDS = {}


def _free_hold(name, local, elbow_dir, palm, fingers):
    """Arm angles + the left wrist's turn putting the wrist joint at `local` (the upper torso's frame) with the palm
    facing `palm` and the fingers pointing `fingers` (chest-frame directions); the right arm mirrored."""
    if name not in _HOLDS:
        body = F.standing_body_pose(_F_STAND)
        w = F.S.forward_kinematics(I4, body)
        a, cost = F.solve_hand(body, w["UpperTorso"] @ Vector(local), elbow_dir)
        _HOLDS[name] = {"arm": a, "wrist": F.wrist_for(body, a, palm, fingers), "cost": cost}
    h = _HOLDS[name]
    return {"arm": dict(h["arm"]), "wrist": h["wrist"].copy()}


# (2026-11-28, user on Dramatic_2's arms-wide: "the wrist of the hand is [not] lined up properly ... it's flaring up".
#  _free_hold aimed the fingers at a fixed direction, so the hand bent 23 deg (shrug) and 53 deg (wide) away from the
#  forearm's line. The open-palm reactions now keep the hand ON the forearm's line: the wrist only rolls about the
#  forearm (palm up / forward) plus a slight natural extension WRIST_EXT, never a sideways or sharp bend; the arm is
#  solved together with that roll so the palm still faces where it should.)
WRIST_EXT = 10.0          # degrees: the relaxed hand's slight lift at the wrist (back of the hand toward the forearm)
WRIST_ROLL_MAX = 80.0     # degrees the wrist may roll about the forearm before it is penalised


def natural_wrist(roll, ext=WRIST_EXT):
    """The left wrist's turn: a roll about the forearm's own axis, then a slight extension (fingers toward the back of
    the hand, palm +X / fingers -Y on the left hand)."""
    return (M.ry(roll) @ M.rz(-ext)).to_quaternion()


def _natural_hold(name, local, elbow_dir, palm, ext=WRIST_EXT):
    """Arm angles + wrist roll putting the wrist joint at `local` (the upper torso's frame), the elbow toward elbow_dir
    and the palm facing `palm` (chest frame), with the hand continuing the forearm (only WRIST_EXT of bend)."""
    if name in _HOLDS:
        h = _HOLDS[name]
        return {"arm": dict(h["arm"]), "wrist": h["wrist"].copy()}
    body = F.standing_body_pose(_F_STAND)
    w0 = F.S.forward_kinematics(I4, body)
    ut = w0["UpperTorso"]
    target = ut @ Vector(local)
    pole_dir = (ut.to_3x3() @ Vector(elbow_dir)).normalized()
    want = (ut.to_3x3() @ Vector(palm)).normalized()

    def cost(v):
        a = {"raise": v[0], "swing": v[1], "twist": v[2], "elbow": v[3]}
        if not (-5 <= a["elbow"] <= 150):
            return 1e9
        p = dict(body)
        p.update(F.S.arms(a))
        p.update(F.wrists(natural_wrist(v[4], ext)))
        w = F.S.forward_kinematics(I4, p)
        wr = F.S.joint_point(w, "LeftWrist")
        c = 6.0 * (wr - target).length
        sh, el = F.S.joint_point(w, "LeftShoulder"), F.S.joint_point(w, "LeftElbow")
        line = wr - sh
        if a["elbow"] > 15 and line.length > 1e-6:
            u = line.normalized()
            off = (el - sh) - u * (el - sh).dot(u)
            if off.length > 1e-6:
                c += 1.5 * (1 - off.normalized().dot(pole_dir))
        pa = (w["LeftHand"].to_3x3() @ Vector((1, 0, 0))).normalized()
        c += 2.5 * (1 - pa.dot(want))
        c += 0.05 * max(0.0, abs(v[4]) - WRIST_ROLL_MAX)
        return c + 0.0015 * abs(a["twist"]) + 0.0004 * abs(a["raise"]) + 0.001 * abs(v[4])

    a0, _c = F.solve_hand(body, target, elbow_dir)
    best = None
    for roll0 in (-60.0, 0.0, 60.0):
        for start in [a0] + F.ARM_STARTS:
            v = [start["raise"], start["swing"], start["twist"], start["elbow"], roll0]
            c = cost(v)
            for step in (16, 8, 4, 2, 1, 0.5, 0.25):
                improved = True
                while improved:
                    improved = False
                    for i in range(5):
                        for d in (step, -step):
                            u = list(v)
                            u[i] += d
                            cu = cost(u)
                            if cu < c - 1e-7:
                                v, c, improved = u, cu, True
            if best is None or c < best[1]:
                best = (v, c)
    v, c = best
    _HOLDS[name] = {"arm": {"raise": v[0], "swing": v[1], "twist": v[2], "elbow": v[3]},
                    "wrist": natural_wrist(v[4], ext), "cost": c, "roll": v[4]}
    return _natural_hold(name, local, elbow_dir, palm, ext)


def own_reach(local):
    """A free hand's spot written for the cartoon's long arms (chest frame), at the same share of this body's reach."""
    if not M.MUSCLE:
        return local
    J = F.S.JOINTS
    c = Vector(J["LeftShoulder"][2])
    reach = -(J["LeftElbow"][2][1] - J["LeftElbow"][3][1]) - J["LeftWrist"][2][1] + J["LeftShoulder"][3][1]
    k = reach / 2.341                      # (the cartoon's shoulder-to-wrist; its shoulder joint sat 1.0 out, 0.76 up)
    return tuple(c + (Vector(local) - Vector((-1.0, 0.76, 0.0))) * k)


def hold(name):
    if name == "hang":
        return {"arm": dict(M.HANG_ARM), "wrist": Quaternion()}
    if name == "hips":                    # the approved hands-on-hips (on the belt's side, fail_animations.hips_hold)
        return F.hips_hold(_F_STAND)
    if name == "head":                    # the approved hands-on-the-head (fail_styles.head_hold)
        return FS.head_hold()
    if name == "shakeout":                # bail-out: the arms out from the sides, shaken loose (fail_styles.SHAKE_OUT)
        return {"arm": dict(FS.SHAKE_OUT), "wrist": Quaternion()}
    if name == "shrug":                   # the smiling shrug after a no-break (304:25): forearms out, palms up
        return _natural_hold("shrug", own_reach((-1.95, -0.72, -0.95)), (-0.45, -1.0, 0.25), (0.0, 1.0, 0.0))
    if name == "wide":                    # arms thrown wide in disbelief (312:21.5): out to the sides, palms up/forward
        return _natural_hold("wide", own_reach((-2.75, -0.35, -0.85)), (0.0, -1.0, 0.3), (0.15, 0.75, -0.65))
    raise ValueError(name)


def arm_mats(h):
    """Shoulder/elbow/wrist transforms of a hold (both sides)."""
    out = {}
    wr = F.wrists(h["wrist"])
    for side in ("Left", "Right"):
        sh, el = SA.arm_tf(side, h["arm"])
        out[side + "Shoulder"], out[side + "Elbow"], out[side + "Wrist"] = sh, el, wr[side + "Wrist"]
    return out


# ---------------------------------------------------------------- the feet: the stance, then stepping back in
def step_in_feet(right, left):
    """Feet stepping from the sumo stance back in under the hips (the RIGHT foot, then the LEFT: the step-out in
    reverse), each lifting a little and turning its toes back in. right/left: (t0, t1) or None (stays in the stance)."""
    steps = {"Right": right, "Left": left}

    def at(t):
        feet = {}
        for side in ("Left", "Right"):
            sx = -1 if side == "Left" else 1
            if steps[side] is None:
                u = 0.0
            else:
                t0, t1 = steps[side]
                u = max(0.0, min(1.0, (t - t0) / (t1 - t0)))
            e = smooth(u)
            x = lerp(M.ANKLE_X, M.START_FEET_X, e)
            lift = 0.16 * math.sin(math.pi * u) if 0 < u < 1 else 0.0
            toes = lerp(M.TOES_OUT, 0.0, e)
            pitch = 6.0 * math.sin(math.pi * u) if 0 < u < 1 else 0.0
            ankle = Vector((sx * x, M.ANKLE_Y + lift, M.BAR_Z + M.ANKLE_BEHIND))
            feet[side] = (ankle, M.foot_turn(side, toes, pitch), M.knee_dir(side, lerp(M.KNEE_YAW, 25.0, e)))
        return feet
    return at


STANCE = step_in_feet(None, None)


# ---------------------------------------------------------------- the clip: segments
# ("floor", t0, t1, keys)   both hands on the bar at (or just off) the floor, the body solved onto it (solve_set):
#                           keys [(t, {"hy", "waist", "ahead", "neck", "bar"})] (smoothstep between keys)
# ("pull", t0, t1, keys)    the bar off the floor on the rep's own pull path (sumo_animations.pull_state, the arms
#                           straight on the bar line): keys [(t, {"u", "dhy", "dhz", "dpitch", "dwaist", "dneck"})]
# ("letgo", t0, t1, spec, neck)  the hands come off the floor bar (the rep's let-go curve, in front of the thighs)
#                           while the lifter stands up in the stance (spec: the floor key it starts from)
# ("stand", t0, t1, body keys [(t, pitch, waist, neck)], arm keys [(t, hold name)], feet)
#                           standing; the arms blended as rotations between holds
# shake(t) -> (floor: waist degrees, hip studs; pull: torso degrees): the strain's tremble
def _keyed(keys, t, mix):
    if t <= keys[0][0]:
        return dict(keys[0][1])
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return mix(a, b, smooth((t - t0) / (t1 - t0)) if t1 > t0 else 1.0)
    return dict(keys[-1][1])


def _mix(a, b, u):
    return {k: lerp(a[k], b.get(k, 0.0), u) for k in a}


def floor_key(hy=None, waist=None, ahead=None, neck=None, bar=M.BAR_Y):
    return {"hy": SET["hy"] if hy is None else hy, "waist": SET["waist"] if waist is None else waist,
            "ahead": SET["ahead"] if ahead is None else ahead, "neck": SET["neck"] if neck is None else neck,
            "bar": bar}


def pull_key(u, dhy=0.0, dhz=0.0, dpitch=0.0, dwaist=0.0, dneck=0.0):
    return {"u": u, "dhy": dhy, "dhz": dhz, "dpitch": dpitch, "dwaist": dwaist, "dneck": dneck}


SET_FLOOR = floor_key()


def solve_floor(spec, shake=(0.0, 0.0)):
    return M.solve_set(spec["hy"] + shake[1], waist=spec["waist"] + shake[0], ahead=spec["ahead"], neck=spec["neck"],
                       bar_y=spec["bar"], start=list(M.body_set_v()))


def pull_pose(spec, shake=0.0):
    hip, pitch, waist, neck = M.pull_state(spec["u"])
    hip = hip + Vector((0.0, spec["dhy"], spec["dhz"]))
    state = (hip, pitch + spec["dpitch"] + shake, waist + spec["dwaist"], neck + spec["dneck"])
    if M.MUSCLE:                          # (the muscle body's bar stays in front of its own thighs, as in its rep)
        return M._grip_arms_at(state, M._SOLVED["SET"]["arms"], bar_z=M.pull_bar_z(spec["u"]))[0]
    return M._grip_arms_at(state, M._SOLVED["SET"]["arms"])[0]


class SumoFail:
    def __init__(self, name, part, length, release, segments, shake=None, notes=""):
        self.name, self.part, self.length, self.release = name, part, length, release
        self.segments, self.shake, self.notes = segments, shake or (lambda t: 0.0), notes
        self.cache = {}

    def _seg(self, t):
        for seg in self.segments:
            if seg[1] <= t <= seg[2]:
                return seg
        return self.segments[-1]

    def pose(self, t):
        t = round(max(0.0, min(self.length, t)), 4)
        if t not in self.cache:
            self.cache[t] = self._pose(t)
        return self.cache[t]

    def _pose(self, t):
        seg = self._seg(t)
        kind = seg[0]
        sh = self.shake(t)
        if kind == "floor":
            spec = _keyed(seg[3], t, _mix)
            return solve_floor(spec, (sh, 0.004 * sh))["pose"]
        if kind == "pull":
            spec = _keyed(seg[3], t, _mix)
            return pull_pose(spec, sh)
        if kind == "letgo":
            _k, t0, t1, spec, neck = seg
            s = solve_floor(spec)
            u = smooth((t - t0) / (t1 - t0))
            hip, pitch, waist, _n = M.body_state("STAND")
            state = M.blend_state((s["hip"], s["pitch"], s["waist"], spec["neck"]), (hip, pitch, waist, neck), u)
            v = 1.0 - smooth((t - t0) / (t1 - t0 - 0.1))
            return M.reach_pose(state, v, s["arms"])
        if kind == "stand":
            _k, t0, t1, bkeys, akeys, feet_fn = seg
            feet = feet_fn(t)
            b = _keyed([(k, {"pitch": p, "waist": w, "neck": n}) for k, p, w, n in bkeys], t, _mix)
            hip = M.standing_hip(feet)
            pose = M.pose_of(hip, b["pitch"], {"Left": M.HANG_ARM, "Right": M.HANG_ARM}, b["waist"], b["neck"],
                             feet=feet)
            pose.update(self._arms(akeys, t))
            return pose
        raise ValueError(kind)

    @staticmethod
    def _arms(akeys, t):
        def mats(k):
            name = k[1]
            h = hold(name)
            if len(k) > 2 and k[2]:                       # (a tweak: {"raise": +d, ...} added to the hold)
                h["arm"] = {a: h["arm"][a] + k[2].get(a, 0.0) for a in h["arm"]}
            return arm_mats(h)
        if t <= akeys[0][0]:
            return mats(akeys[0])
        for k0, k1 in zip(akeys, akeys[1:]):
            if t <= k1[0]:
                u = smooth((t - k0[0]) / (k1[0] - k0[0])) if k1[0] > k0[0] else 1.0
                return M.slerp_arms(mats(k0), mats(k1), u)
        return mats(akeys[-1])

    def held(self, t):
        return t < self.release

    def export(self):
        return E.export(self.name, self.length, self.pose, False, 2, SAMPLE_STEP)


def grind(t0, t1, amp, hz=6.0):
    return lambda t: F.tremble(t, t0, t1, amp, hz)


def shakes(*parts):
    return lambda t: sum(p(t) for p in parts)


STAND_NECK = M.STAND["neck"]
U0 = M.U_STALL                      # the pull at the phase boundary (2.2 s): the bar just above the knees, 1.28 up


def stand_seg(t0, t1, bkeys, akeys, feet):
    return ("stand", t0, t1, bkeys, akeys, feet)


# ---------------------------------------------------------------- DEFAULT
# 1 "Won't break the floor" (4.8 s, release 2.55, as Fail_Deadlift_1): the never-break (304:19-304:24, the 59 kg man):
#   0.0 the set (rep 1.8) -> 0.0-0.5 the squeeze: the hips rise a little, the bar only creeps a hair (plates down),
#   chest up -> 0.5-2.2 pulling, shaking, the hips edging up -> 2.2-2.5 gives up, the hips settle -> 2.55 the bar is
#   down: lets go -> 2.55-3.35 stands up in the stance -> 3.35-3.9 the smiling shrug, palms up (304:25) -> 3.9-4.6 the
#   arms drop, the right foot then the left step back in -> 4.8 standing, feet together.
_D1_STRAIN = floor_key(hy=M.hy(1.552), waist=13.0, ahead=0.13, neck=15.0, bar=1.012)
_D1_TOP = floor_key(hy=M.hy(1.57), waist=12.0, ahead=0.14, neck=16.0, bar=1.015)
_D1_DOWN = floor_key(hy=M.hy(1.515), waist=14.0, ahead=0.11, neck=4.0)
DEFAULT_1 = SumoFail("Fail_DeadliftSumo_1", 1, 4.8, 2.55, [
    ("floor", 0.0, 2.55, [(0.0, SET_FLOOR), (0.5, _D1_STRAIN), (2.2, _D1_TOP), (2.5, _D1_DOWN), (2.55, _D1_DOWN)]),
    ("letgo", 2.55, 3.35, _D1_DOWN, -10.0),
    stand_seg(3.35, 4.8, [(3.35, 0.0, 0.0, -10.0), (3.9, 0.0, 0.0, -2.0), (4.6, 0.0, 0.0, -12.0)],
              [(3.35, "hang"), (3.8, "shrug"), (4.05, "shrug"), (4.5, "hang")],
              step_in_feet((3.95, 4.35), (4.25, 4.65))),
], grind(0.4, 2.3, 1.6, 6.5))

# 2 "Can't lock out" (3.8 s, as Fail_Deadlift_2; release 1.85 = the bar back on the floor, the conventional drop's
# landing 1.45 + 0.3 = 1.75): the lockout an inch short (264:31.6-264:36.0) with soft knees (312:13.5-312:16):
#   0.0 just above the knees (rep 2.2) -> 0.0-0.6 the hips drive through toward lockout, the shoulders still in front
#   -> 0.6-1.0 stuck an inch short, shaking -> 1.0-1.15 the knees go soft, one hitch -> 1.15-1.4 drives again, gives
#   out -> 1.4-1.85 lowers it, sitting back into the stance, hands on -> 1.85 down: lets go -> 1.85-2.6 stands up ->
#   2.6-3.0 hands on the hips (264:36.7) -> 3.0-3.6 steps back in -> 3.8.
_D2_NEAR = pull_key(0.80, dpitch=-6.0, dhz=0.02, dneck=4.0)
_D2_NEAR2 = pull_key(0.83, dpitch=-5.0, dhz=0.02, dneck=6.0)
_D2_SOFT = pull_key(0.74, dhy=-0.04, dpitch=-7.0, dhz=0.0, dneck=6.0)
_D2_AGAIN = pull_key(0.81, dpitch=-6.0, dhz=0.02, dneck=4.0)
_D2_OUT = pull_key(0.70, dpitch=-6.0, dneck=0.0)
_D2_DOWN = floor_key(hy=M.hy(1.5), waist=14.0, ahead=0.10, neck=2.0)
DEFAULT_2 = SumoFail("Fail_DeadliftSumo_2", 2, 3.8, 1.85, [
    ("pull", 0.0, 1.4, [(0.0, pull_key(U0)), (0.6, _D2_NEAR), (1.0, _D2_NEAR2), (1.15, _D2_SOFT), (1.3, _D2_AGAIN),
                        (1.4, _D2_OUT)]),
    ("pull", 1.4, 1.8, [(1.4, _D2_OUT), (1.8, pull_key(0.0))]),
    ("floor", 1.8, 1.85, [(1.8, SET_FLOOR), (1.85, _D2_DOWN)]),
    ("letgo", 1.85, 2.6, _D2_DOWN, -10.0),
    stand_seg(2.6, 3.8, [(2.6, 0.0, 0.0, -10.0), (3.0, 0.0, 0.0, -20.0), (3.8, 0.0, 0.0, -24.0)],
              [(2.6, "hang"), (3.0, "hips")], step_in_feet((3.0, 3.35), (3.25, 3.6))),
], grind(0.2, 1.4, 1.3))

# ---------------------------------------------------------------- BAIL-OUT (quick escapes)
# 1 (3.4 s, release 0.9, as Fail_Bailout_Deadlift_1): one squeeze, it doesn't move, gives up at once (the "wave-off",
#   56:47-56:50.5; "or jumps back up out of the stance", 7.4): 0.0-0.35 squeeze -> 0.35-0.85 settles -> 0.9 lets go ->
#   0.9-1.5 up quickly -> 1.5-2.4 shakes the arms out loose, steps back in -> 3.4 hands on the hips, head down.
_B1_SQ = floor_key(hy=M.hy(1.53), waist=14.0, ahead=0.12, neck=14.0, bar=1.006)
_B1_DOWN = floor_key(hy=M.hy(1.51), waist=14.0, ahead=0.10, neck=6.0)
BAILOUT_1 = SumoFail("Fail_Bailout_DeadliftSumo_1", 1, 3.4, 0.9, [
    ("floor", 0.0, 0.9, [(0.0, SET_FLOOR), (0.35, _B1_SQ), (0.85, _B1_DOWN), (0.9, _B1_DOWN)]),
    ("letgo", 0.9, 1.5, _B1_DOWN, -6.0),
    stand_seg(1.5, 3.4, [(1.5, 0.0, 0.0, -6.0), (2.2, 0.0, 0.0, -8.0), (2.9, 0.0, 0.0, -20.0), (3.4, 0.0, 0.0, -26.0)],
              [(1.5, "hang"), (1.85, "shakeout"), (2.25, "shakeout"), (2.9, "hips")],
              step_in_feet((1.9, 2.25), (2.15, 2.5))),
], shakes(grind(0.1, 0.8, 1.0), lambda t: 0.0))

# 2 (3.0 s, release 0.5; the conventional bail-out lets go at 0.35 above the knees and the bar falls, 0.65 to land):
#   gives up at once and puts it straight back down, quick but lowered with the hands, sitting back into the stance:
#   0.0-0.45 down -> 0.5 lets go -> 0.5-1.1 up -> 1.1-1.75 steps back in, hands to the hips -> 3.0 head down.
_B2_DOWN = floor_key(hy=M.hy(1.5), waist=14.0, ahead=0.10, neck=4.0)
BAILOUT_2 = SumoFail("Fail_Bailout_DeadliftSumo_2", 2, 3.0, 0.5, [
    ("pull", 0.0, 0.45, [(0.0, pull_key(U0)), (0.45, pull_key(0.0))]),
    ("floor", 0.45, 0.5, [(0.45, SET_FLOOR), (0.5, _B2_DOWN)]),
    ("letgo", 0.5, 1.1, _B2_DOWN, -8.0),
    stand_seg(1.1, 3.0, [(1.1, 0.0, 0.0, -8.0), (1.8, 0.0, 0.0, -20.0), (3.0, 0.0, 0.0, -24.0)],
              [(1.1, "hang"), (1.8, "hips")], step_in_feet((1.15, 1.5), (1.4, 1.75))),
])

# ---------------------------------------------------------------- GRINDER (long shaking grinds, so close)
# 1 (4.8 s, release 2.9, as Fail_Grinder_Deadlift_1): it BREAKS, slowly, and creeps an inch or two off the floor (the
#   slow squeeze, 7.2 beat 13; the hips rising a little, 7.4), stuck there shaking, then sinks back down:
#   0.0-0.4 squeeze -> 0.4-2.0 creeps up 0.12 shaking hard, hips rising -> 2.0-2.4 stuck -> 2.4-2.85 sinks back ->
#   2.9 lets go -> 2.9-3.6 stands -> 3.6-4.0 hands on the hips, head down -> 4.0-4.6 steps back in -> 4.8.
_G1_SQ = floor_key(hy=M.hy(1.53), waist=14.0, ahead=0.12, neck=14.0, bar=1.005)
_G1_UP = floor_key(hy=M.hy(1.60), waist=12.0, ahead=0.12, neck=17.0, bar=1.12)
_G1_UP2 = floor_key(hy=M.hy(1.61), waist=11.0, ahead=0.13, neck=18.0, bar=1.125)
_G1_DOWN = floor_key(hy=M.hy(1.52), waist=14.0, ahead=0.11, neck=2.0)
GRINDER_1 = SumoFail("Fail_Grinder_DeadliftSumo_1", 1, 4.8, 2.9, [
    ("floor", 0.0, 2.9, [(0.0, SET_FLOOR), (0.4, _G1_SQ), (2.0, _G1_UP), (2.4, _G1_UP2), (2.85, _G1_DOWN),
                         (2.9, _G1_DOWN)]),
    ("letgo", 2.9, 3.6, _G1_DOWN, -14.0),
    stand_seg(3.6, 4.8, [(3.6, 0.0, 0.0, -14.0), (4.0, 0.0, 0.0, -22.0), (4.8, 0.0, 0.0, -24.0)],
              [(3.6, "hang"), (4.0, "hips")], step_in_feet((4.0, 4.35), (4.25, 4.6))),
], grind(0.3, 2.6, 2.0, 6.5))

# 2 (3.9 s, release 2.7, as Fail_Grinder_Deadlift_2): the slow lockout in small hip SURGES (305:34.5-305:38.5,
#   310:48-310:49) that gets an inch short (264:31.6-264:36.0), grinds there, then gives out:
#   0.0-0.5 surge 1 -> 0.5-0.7 stall -> 0.7-1.1 surge 2 -> 1.1-1.3 stall -> 1.3-1.7 surge 3, an inch short -> 1.7-2.2
#   grinding, knees soft -> 2.2-2.7 gives out, lowered sitting back -> 2.7 lets go -> 2.7-3.3 stands -> 3.3-3.9 steps
#   back in, hands to the hips.
_G2 = [(0.0, pull_key(U0)), (0.5, pull_key(0.515, dpitch=-3.0, dneck=3.0)), (0.7, pull_key(0.53, dpitch=-3.5, dneck=4.0)),
       (1.1, pull_key(0.70, dpitch=-5.0, dhz=0.01, dneck=5.0)), (1.3, pull_key(0.71, dpitch=-5.5, dhz=0.01, dneck=6.0)),
       (1.7, pull_key(0.86, dpitch=-5.0, dhz=0.02, dneck=6.0)),
       (2.2, pull_key(0.84, dhy=-0.03, dpitch=-6.0, dhz=0.01, dneck=6.0))]
_G2_DOWN = floor_key(hy=M.hy(1.5), waist=14.0, ahead=0.10, neck=2.0)
GRINDER_2 = SumoFail("Fail_Grinder_DeadliftSumo_2", 2, 3.9, 2.7, [
    ("pull", 0.0, 2.2, _G2),
    ("pull", 2.2, 2.65, [(2.2, _G2[-1][1]), (2.65, pull_key(0.0))]),
    ("floor", 2.65, 2.7, [(2.65, SET_FLOOR), (2.7, _G2_DOWN)]),
    ("letgo", 2.7, 3.3, _G2_DOWN, -12.0),
    stand_seg(3.3, 3.9, [(3.3, 0.0, 0.0, -12.0), (3.9, 0.0, 0.0, -22.0)],
              [(3.3, "hang"), (3.85, "hips")], step_in_feet((3.3, 3.6), (3.5, 3.8))),
], grind(0.2, 2.25, 1.6, 7.0))

# ---------------------------------------------------------------- DRAMATIC (big efforts and frustration)
# 1 (4.8 s, release 3.0, as Fail_Dramatic_Deadlift_1): two all-out efforts at a bar that never breaks, re-wedging the
#   hips between them (the 13 s "hips up and down" man, 7.2 beat 10; the angry no-break, 308:12.5-308:17):
#   0.0-0.5 effort 1, hips rising -> 0.5-1.3 shaking -> 1.3-1.8 the hips sink again, chest up (a new wedge) -> 1.8-2.5
#   effort 2, harder -> 2.5-2.95 gives up -> 3.0 lets go -> 3.0-3.7 stands -> 3.7-4.15 both hands on the head, looking
#   up -> 4.15-4.75 steps back in, hands still on the head -> 4.8.
_R1_E1 = floor_key(hy=M.hy(1.56), waist=13.0, ahead=0.13, neck=16.0, bar=1.012)
_R1_RE = floor_key(hy=M.hy(1.505), waist=16.0, ahead=0.10, neck=12.0)
_R1_E2 = floor_key(hy=M.hy(1.58), waist=12.0, ahead=0.14, neck=18.0, bar=1.015)
_R1_DOWN = floor_key(hy=M.hy(1.53), waist=13.0, ahead=0.11, neck=0.0)
DRAMATIC_1 = SumoFail("Fail_Dramatic_DeadliftSumo_1", 1, 4.8, 3.0, [
    ("floor", 0.0, 3.0, [(0.0, SET_FLOOR), (0.5, _R1_E1), (1.3, _R1_E1), (1.8, _R1_RE), (2.5, _R1_E2),
                         (2.95, _R1_DOWN), (3.0, _R1_DOWN)]),
    ("letgo", 3.0, 3.7, _R1_DOWN, 4.0),
    stand_seg(3.7, 4.8, [(3.7, 0.0, 0.0, 4.0), (4.15, 0.0, 0.0, 18.0), (4.8, 0.0, 0.0, 16.0)],
              [(3.7, "hang"), (4.15, "head")], step_in_feet((4.15, 4.5), (4.4, 4.75))),
], shakes(grind(0.4, 1.4, 2.2, 6.5), grind(1.9, 2.6, 2.4, 6.5)))

# 2 (3.9 s, as Fail_Dramatic_Deadlift_2; release 1.8): soft knees at the top, re-bending and driving again TWICE
#   (260:10.6-260:11.6, 312:13.5-312:16), then lowered; arms thrown wide in disbelief (312:21.5), then steps back in:
#   0.0-0.5 drives up -> 0.5-0.7 the knees go soft, dips -> 0.7-0.9 drives again -> 0.9-1.05 dips again -> 1.05-1.3
#   gives out -> 1.3-1.75 lowered, sitting back -> 1.8 lets go -> 1.8-2.5 stands -> 2.5-2.85 arms thrown wide, palms up
#   -> 3.2-3.85 the arms drop, steps back in -> 3.9.
_R2 = [(0.0, pull_key(U0)), (0.5, pull_key(0.80, dpitch=-5.0, dhz=0.02, dneck=4.0)),
       (0.7, pull_key(0.70, dhy=-0.05, dpitch=-6.0, dneck=6.0)), (0.9, pull_key(0.80, dpitch=-5.0, dhz=0.02, dneck=5.0)),
       (1.05, pull_key(0.69, dhy=-0.05, dpitch=-7.0, dneck=6.0)), (1.3, pull_key(0.62, dpitch=-6.0, dneck=0.0))]
_R2_DOWN = floor_key(hy=M.hy(1.5), waist=14.0, ahead=0.10, neck=0.0)
DRAMATIC_2 = SumoFail("Fail_Dramatic_DeadliftSumo_2", 2, 3.9, 1.8, [
    ("pull", 0.0, 1.3, _R2),
    ("pull", 1.3, 1.75, [(1.3, _R2[-1][1]), (1.75, pull_key(0.0))]),
    ("floor", 1.75, 1.8, [(1.75, SET_FLOOR), (1.8, _R2_DOWN)]),
    ("letgo", 1.8, 2.5, _R2_DOWN, -4.0),
    stand_seg(2.5, 3.9, [(2.5, 0.0, 0.0, -4.0), (2.85, -3.0, 0.0, 10.0), (3.2, -2.0, 0.0, 6.0), (3.85, 0.0, 0.0, -14.0)],
              [(2.5, "hang"), (2.85, "wide"), (3.2, "wide"), (3.75, "hang")], step_in_feet((3.25, 3.6), (3.5, 3.85))),
], grind(0.15, 1.3, 1.5, 7.0))

FAILS = [DEFAULT_1, DEFAULT_2, BAILOUT_1, BAILOUT_2, GRINDER_1, GRINDER_2, DRAMATIC_1, DRAMATIC_2]
# For StationAnimationConfig (DeadliftSumo): {set: [(length, release, catch)]}, catch nil (no spotters on a deadlift).
TIMINGS = {f.name: (f.length, f.release, None) for f in FAILS}


# SUMO_FAIL_NOTES (2026-11-28; Blender pictures and anim_qa only, nothing uploaded or tested in Studio):
# - Every clip starts on the rep's own pose through the rep's own solvers (seam 0.000000 studs), holds the bar with
#   both straight arms on the bar line (the approved mixed grip), lowers it on the rep's own pull path into the SET,
#   and lets go with the rep's own let-go curve (in front of the thighs), so the hands never pass through the legs.
# - The bar never falls: each `release` is the frame the bar is back down on the floor. The game's
#   MeetSoundConfig.fallSeconds gives "Deadlift" part 2 a 0.3 s fall; the sumo clips want 0 (the bar lands AT release).
# - anim_qa arm_in_body is a ray-parity test with three fixed rays against parts that are open at their joint cuts. With
#   the hands still on the floor bar it flagged single frames at ~0.4 on random builds (and, for the same pose, only
#   when the builds stood in different places in the scene); a 15-random-direction vote on each flagged point found it
#   OUTSIDE the body (0 of 15) and the close-ups showed nothing in the body. Those keys were nudged by a hair (the part-1
#   shakes 6 / 7 -> 6.5 Hz, hip heights by 0.002-0.005, Grinder_2's first surge 0.52 -> 0.515) until every export PASSes on all six builds.
def seam(f):
    """How far any part is from the matching Station_DeadliftSumo pose at t 0 (studs)."""
    rep = M.world_of(M.station_pose(SET_T if f.part == 1 else STALL_T))
    w = M.world_of(f.pose(0.0))
    return max((rep[p].to_translation() - w[p].to_translation()).length for p in rep)


if __name__ == "__main__":
    for _f in FAILS:
        print("CHECK %s: length %.2f release %.2f catch nil seam %.6f" % (_f.name, _f.length, _f.release, seam(_f)))
        print("EXPORTED", _f.export())
    print("HOLDS", {k: round(v["cost"], 4) for k, v in _HOLDS.items()})
