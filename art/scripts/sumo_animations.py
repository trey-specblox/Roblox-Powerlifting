# SUMO DEADLIFT (user 2026-11-28: "Yes you can make the new deadlift animation and for every body type. You watched
# powerlifting videos, and you studied lifters using sumo, and their entrances, set up, etc. Use those to determine the
# sumo animation and entrances."), built from References/Meet Study/Sheffield V Study.md section 7 (the SUMO DEADLIFT
# ANIMATOR SPEC, 34 real sumo pulls) on the same rig, tools and rules as the conventional deadlift
# (station_animations.py, setup_animations.py; References/Character Animation Quality.md section 5.0).
#
#   Station_DeadliftSumo   the 6 s rep, the SAME stage structure and times as Station_Deadlift (so the meet plays it in
#                          stages exactly like the conventional one: StationAnimationConfig.MeetStages.Deadlift)
#   Setup_DeadliftSumo     the meet set-up, ending exactly on the rep's set pose (1.8 s)
#   Setup_DeadliftSumo_B   a second set-up: the "stand up and reset once" lifter
#
#   blender -b --factory-startup --python art/scripts/sumo_animations.py
# writes them to ANIM_OUT_DIR (default art/animations). Nothing else is changed: the conventional scripts are only
# imported (every existing export stays byte-identical).
import importlib.util
import math
import os
import sys

from mathutils import Matrix, Vector

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"


def _load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(_HERE, name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


SA = _load("setup_animations")
S = SA.S
E = SA.E
rx, ry, rz, T = S.rx, S.ry, S.rz, S.T
I4 = Matrix.Identity(4)
STAND_Y = S.HRP_STAND_Y
BASE = T((0, STAND_Y, 0))                     # the root part in the station's frame (faces -Z, the floor at y 0)
PIVOT0 = Vector((0, STAND_Y - 1.0, 0))        # the Root joint's pivot standing (level with the hip joints)
ANKLE_Y = SA.ANKLE_Y
BAR_Y = 1.0                                   # the floor bar's centre (plates 1.0 in radius)
BAR_Z = -0.6                                  # 0.6 in front of the root part (the game's floor bar, as conventional)
PLATE_INNER_X = 3.31                          # BarLoad.SleeveStart: the inner plate's face from the bar's centre


def smooth(u):
    return S.smooth(u)


def lerp(a, b, u):
    return a + (b - a) * u


def keyed(keys, t):
    return SA.keyed(keys, t)


# ---------------------------------------------------------------- small solver
def _lsq_step(J, r, lam):
    """(J^T J + lam I) dx = -J^T r for small systems (Gaussian elimination)."""
    n = len(J[0])
    A = [[sum(J[k][i] * J[k][j] for k in range(len(J))) + (lam if i == j else 0.0) for j in range(n)] for i in range(n)]
    b = [-sum(J[k][i] * r[k] for k in range(len(J))) for i in range(n)]
    for c in range(n):
        p = max(range(c, n), key=lambda q: abs(A[q][c]))
        A[c], A[p], b[c], b[p] = A[p], A[c], b[p], b[c]
        if abs(A[c][c]) < 1e-12:
            continue
        for q in range(c + 1, n):
            f = A[q][c] / A[c][c]
            for j in range(c, n):
                A[q][j] -= f * A[c][j]
            b[q] -= f * b[c]
    x = [0.0] * n
    for c in range(n - 1, -1, -1):
        x[c] = (b[c] - sum(A[c][j] * x[j] for j in range(c + 1, n))) / A[c][c] if abs(A[c][c]) > 1e-12 else 0.0
    return x


def solve(fun, v0, iters=40, h=1e-4, tol=1e-6):
    """Damped Gauss-Newton: v that makes the residual list fun(v) zero (least squares)."""
    v = list(v0)
    r = fun(v)
    lam = 1e-3
    for _ in range(iters):
        err = sum(x * x for x in r)
        if err < tol * tol:
            break
        J = []
        cols = []
        for i in range(len(v)):
            w = list(v)
            w[i] += h
            cols.append([(a - b) / h for a, b in zip(fun(w), r)])
        J = [[cols[i][k] for i in range(len(v))] for k in range(len(r))]
        while True:
            dx = _lsq_step(J, r, lam)
            w = [a + b for a, b in zip(v, dx)]
            rw = fun(w)
            if sum(x * x for x in rw) < err:
                v, r, lam = w, rw, max(1e-6, lam * 0.3)
                break
            lam *= 10.0
            if lam > 1e6:
                return v, r
    return v, r


# ---------------------------------------------------------------- the stance (spec 7.1 / 7.6)
# Feet wide, toes out, shins vertical at the bar, knees pushed out over the toes, the stance well inside the plates.
# The cartoon legs are short for the bar (the bar's centre is at knee height: plates 1.0 in radius, knee joint 1.0 up),
# so "2x shoulder width" is set from the legs, not the big cartoon shoulders: see SUMO_NOTES at the end.
ANKLE_X = float(os.environ.get("SUMO_ANKLE_X", "1.35"))       # each ankle out from the centre
TOES_OUT = float(os.environ.get("SUMO_TOES", "45"))           # toes turned out (spec 40-60)
KNEE_YAW = float(os.environ.get("SUMO_KNEE_YAW", "90"))       # the knees bend out this far from straight ahead
ANKLE_BEHIND = float(os.environ.get("SUMO_ANKLE_BEHIND", "0.60"))   # ankle joint behind the bar's centre
GRIP_X = float(os.environ.get("SUMO_GRIP_X", "1.0"))          # each grip point out from the centre (the shared rig)
SHOULDER_AHEAD = float(os.environ.get("SUMO_SHOULDER_AHEAD", "0.10"))  # shoulders this far in front of the bar
SET_HIP_Y = float(os.environ.get("SUMO_SET_HIP_Y", "1.5"))   # the hip joints' height at the set (knees ~1.0)

# THE MUSCLE BODY (LIFTER_RIG=v2, 2026-12-09): the numbers in this file are the cartoon body's short legs and wide
# shoulders. A muscle body takes the SAME sumo (stance, knee bend, stages) on its own lengths: the stance and grip by its
# width, every hip height by how much of its straight leg is left (hy below), the bar in front of its own thighs and
# belly (pull_bar_z). The default rig is untouched.
MUSCLE = S.RIG == "v2"
_W = S._LH["CLASS_WIDTH"] if MUSCLE else 1.0
_HIP_X = 0.5 * _W
_LEG = 1.745
if MUSCLE:
    # (2026-12-11, user on the 120 kg set, side view: "look like body is leaning back instead of standing up straight
    #  with legs"): knees bending straight out sideways (90) can't come forward over the toes, so with the hips 0.9-1.1
    #  behind the ankles every muscle body's shins leaned 0.45-0.57 BACK. Knees out over the toes (60; toes 45) and the
    #  hips sunk to cartoon 1.25 (0.25-0.35 above the knees) stand the shins vertical (within 0.1) with the back ~35 deg
    #  from vertical (was 47-57) on 83 and 120 kg alike (scratch refit/wrist/sumo_probe.py).
    KNEE_YAW = float(os.environ.get("SUMO_KNEE_YAW", "60"))
    SET_HIP_Y = float(os.environ.get("SUMO_SET_HIP_Y", "1.25"))
    _rest = S.forward_kinematics(T((0, STAND_Y, 0)), {})
    _LEG = S.joint_point(_rest, "LeftHip").y - S.joint_point(_rest, "LeftAnkle").y
    ANKLE_X = float(os.environ.get("SUMO_ANKLE_X", "1.35")) * _W
    GRIP_X = float(os.environ.get("SUMO_GRIP_K", "1.0")) * abs(S.joint_point(_rest, "LeftShoulder").x)
_LEG_UP0 = math.sqrt(1.714 ** 2 - 0.85 ** 2)                                  # (the cartoon's hips over its ankles, stance)
_LEG_UP = math.sqrt((_LEG * 1.714 / 1.745) ** 2 - (ANKLE_X - _HIP_X) ** 2)


def hy(cartoon):
    """This body's hip height for a cartoon hip height in the stance: the same share of its straight legs."""
    return ANKLE_Y + (cartoon - 0.252) * _LEG_UP / _LEG_UP0 if MUSCLE else cartoon


SET_HIP_Y = hy(SET_HIP_Y)
_PULL_Z = {}


def skin_front(pose, y, half):
    """(muscle body) the frontmost z of the posed thighs, hips and belly at height y, out to `half` from the middle."""
    if "skin" not in _PULL_Z:
        MS = _load("muscle_surface")
        rest = S.forward_kinematics(T((0, STAND_Y, 0)), {})
        level = float(os.environ.get("LIFTER_STATS", "0") or 0)
        _PULL_Z["skin"] = {n: (rest[n].inverted(), [Vector(p) for p in P]) for n, (P, _N) in
                           MS.surface(S._LH["CLASS_KG"], level).items()
                           if n in ("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg")}
    w, front = world_of(pose), 9.0
    for n, (back, pts) in _PULL_Z["skin"].items():
        m = w[n] @ back
        for p in pts:
            q = m @ p
            if abs(q.y - y) < 0.12 and abs(q.x) < half and q.z < front:
                front = q.z
    return front


# (the hands may press into the thighs this much at most: 0.08 at 59 kg, more for the big hands of a big body)
HAND_IN_THIGH = 0.08 * (((_W ** 2 * S._LH["CLASS_HEIGHT"]) ** (1 / 3)
                         * (1 + S._LH["CLASS_FIST_GROW"] * float(os.environ.get("LIFTER_STATS", "0") or 0)))
                        if MUSCLE else 1.0)


def hand_depth(pose):
    """(muscle body) how deep the hands are in the posed thighs and hips (the true inside test, muscle_surface data)."""
    import numpy as np
    if "mesh" not in _PULL_Z:
        MS = _load("muscle_surface")
        rest = S.forward_kinematics(T((0, STAND_Y, 0)), {})
        big = MS.M.parse_body(MS.M.folder_bytes(os.path.join(MS.M.ECO, "MuscleBodyData")))[1]
        skin = MS.surface(S._LH["CLASS_KG"], float(os.environ.get("LIFTER_STATS", "0") or 0))
        _PULL_Z["mesh"] = (MS.M.winding, {n: (np.array(rest[n].inverted()), skin[n][0], big[n]["T"]) for n in
                           ("LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LowerTorso")})
    winding, parts = _PULL_Z["mesh"]
    w, at = world_of(pose), {}
    for n, (back, P, _t) in parts.items():
        m = np.array(w[n]) @ back
        at[n] = P @ m[:3, :3].T + m[:3, 3]
    worst = 0.0
    for side in ("Left", "Right"):
        hand = at[side + "Hand"][::2]
        for n in (side + "UpperLeg", "LowerTorso"):
            inside = np.abs(winding(hand, at[n], parts[n][2])) > 0.5
            if inside.any():
                q = hand[inside]
                worst = max(worst, float(np.sqrt(((q[:, None] - at[n]) ** 2).sum(2)).min(1).max()))
    return worst


def pull_bar_z(u):
    """(muscle body) the bar's z along the pull, u 0 (set) .. 1 (lockout): from the floor line back to resting against its
    own thighs, never inside the skin in between."""
    if not MUSCLE or u <= 0.0:
        return BAR_Z
    if "table" not in _PULL_Z:
        clear, table = S.BAR_RADIUS if hasattr(S, "BAR_RADIUS") else 0.07, []
        for i in range(13):
            v = i / 12.0
            state, z = pull_state(v), BAR_Z
            for _ in range(4):
                pose, _a, gy, _m = bar_grip_arms(state[0], state[1], _SOLVED["SET"]["arms"], None, state[2], state[3],
                                                 bar_z=z)
                z = skin_front(pose, gy, GRIP_X + 0.35 * _W) - clear - 0.02
            for _ in range(8):                  # (room for the hands between the bar and the thighs)
                pose = bar_grip_arms(state[0], state[1], _SOLVED["SET"]["arms"], None, state[2], state[3], bar_z=z)[0]
                deep = hand_depth(pose)
                if deep <= HAND_IN_THIGH + 0.005:
                    break
                z -= max(0.02, 0.8 * (deep - HAND_IN_THIGH))
            table.append(z)
        end = table[-1]
        table = [min(z, lerp(BAR_Z, end, smooth(i / 12.0))) for i, z in enumerate(table)]
        table[0] = BAR_Z                                     # (the floor line; then one smooth curve, no wobble)
        for _ in range(4):
            table = [table[0]] + [(a + 2 * b + c) / 4 for a, b, c in zip(table, table[1:], table[2:])] + [table[-1]]
        _PULL_Z["table"] = table
        print("SUMO BAR Z along the pull", [round(z, 2) for z in _PULL_Z["table"]])
    t = _PULL_Z["table"]
    i = min(11, int(u * 12))
    return lerp(t[i], t[i + 1], u * 12 - i)


def foot_spot(side, x=None, z=None):
    sx = -1 if side == "Left" else 1
    return Vector((sx * (ANKLE_X if x is None else x), ANKLE_Y, BAR_Z + ANKLE_BEHIND if z is None else z))


def foot_turn(side, toes=None, pitch=0.0):
    return SA.foot_rot(0.0, side, TOES_OUT if toes is None else toes, pitch)


def knee_dir(side, yaw=None):
    sx = -1 if side == "Left" else 1
    return (ry(-sx * (KNEE_YAW if yaw is None else yaw)).to_3x3() @ Vector((0, 0, -1)))


def stance_feet():
    return {s: (foot_spot(s), foot_turn(s), knee_dir(s)) for s in ("Left", "Right")}


HANG = {"raise": 4.0, "swing": 0.0, "twist": 0.0, "elbow": 6.0}


def arm(raise_, swing, twist=0.0, elbow=0.0):
    return {"raise": raise_, "swing": swing, "twist": twist, "elbow": elbow}


def pose_of(hip, pitch, arms, waist=0.0, neck=0.0, grip=(0.0, 0.0), feet=None, wrists=None):
    """Joint transforms (station frame): the hips' pivot at `hip` (world, the floor at 0), the pelvis and torso pitched
    `pitch` (negative = leaning forward), the legs solved onto the feet, the arms from angles. grip (left, right) 0..1:
    the hands turned into the MIXED GRIP (S.mixed_grip_wrists: left palm forward, right palm back)."""
    pose = {"Root": T(hip - PIVOT0) @ rx(pitch), "Waist": rx(waist), "Neck": rx(neck)}
    lt, _ut = SA.upper_frames(BASE, pose)
    for side, (ankle, rot, kd) in (feet or stance_feet()).items():
        SA.leg_ik(pose, lt, side, ankle, rot, kd)
    for i, side in enumerate(("Left", "Right")):
        sh, el = SA.arm_tf(side, arms[side])
        pose[side + "Shoulder"], pose[side + "Elbow"] = sh, el
        if wrists and side in wrists:
            pose[side + "Wrist"] = wrists[side]
        elif grip[i] > 0:
            pose[side + "Wrist"] = S.mixed_grip_wrists(grip[i])[side + "Wrist"]
    return pose


def world_of(pose):
    return S.forward_kinematics(BASE, pose)


def shoulder_top(w, side="Left"):
    return w[side + "UpperArm"] @ Vector((0, S.JOINTS[side + "Shoulder"][3][1], 0))


def joint(w, name):
    return S.joint_point(w, name)


def bar_grip_arms(hip, pitch, start, bar_y=None, waist=0.0, neck=0.0, feet=None, x_t=None, elbow=0.0,
                  bar_z=None):
    """Both straight arms on the bar line (z BAR_Z): the left grip at x -x_t (and at bar_y if given, else wherever the
    straight arm reaches), the right grip level with the left one. Returns (pose, arms, left grip y, miss)."""
    x_t = GRIP_X if x_t is None else x_t
    bar_z = BAR_Z if bar_z is None else bar_z
    arms = {s: dict(start[s]) for s in ("Left", "Right")}

    def left_res(v):
        a = dict(arms)
        a["Left"] = arm(v[0], v[1], 0.0, elbow)
        g = S.grip_point(world_of(pose_of(hip, pitch, a, waist, neck, (1, 1), feet)), "Left")
        return [g.x + x_t, g.z - bar_z] + ([g.y - bar_y] if bar_y is not None else [])
    v, r = solve(left_res, [arms["Left"]["raise"], arms["Left"]["swing"]])
    arms["Left"] = arm(v[0], v[1], 0.0, elbow)
    gy = S.grip_point(world_of(pose_of(hip, pitch, arms, waist, neck, (1, 1), feet)), "Left").y

    def right_res(v):
        a = dict(arms)
        a["Right"] = arm(v[0], v[1], 0.0, elbow)
        g = S.grip_point(world_of(pose_of(hip, pitch, a, waist, neck, (1, 1), feet)), "Right")
        # (muscle body: the right hand stays at the grip's width too, it never slides along the bar)
        return [g.y - gy, g.z - bar_z] + ([0.5 * (g.x - x_t)] if MUSCLE else [])
    v2, r2 = solve(right_res, [arms["Right"]["raise"], arms["Right"]["swing"]])
    arms["Right"] = arm(v2[0], v2[1], 0.0, elbow)
    pose = pose_of(hip, pitch, arms, waist, neck, (1, 1), feet)
    miss = math.sqrt(sum(x * x for x in r) + sum(x * x for x in r2))
    return pose, arms, gy, miss


def solve_set(hip_y=None, x_t=None, ahead=None, waist=0.0, neck=0.0, feet=None, start=None, bar_y=BAR_Y):
    """The set position at the bar: hips at hip_y, the left grip on the bar at (-x_t, BAR_Y, BAR_Z) with a straight
    arm, the shoulders `ahead` in front of the bar. Unknowns: hips' z, torso pitch, left arm raise/swing."""
    hip_y = SET_HIP_Y if hip_y is None else hip_y
    x_t = GRIP_X if x_t is None else x_t
    ahead = SHOULDER_AHEAD if ahead is None else ahead
    v0 = start or [BAR_Z + 0.7, -15.0, -10.0, 15.0]

    def res(v):
        hz, pitch, r, s = v
        a = {"Left": arm(r, s), "Right": arm(r, s)}
        w = world_of(pose_of(Vector((0, hip_y, hz)), pitch, a, waist, neck, (1, 1), feet))
        g = S.grip_point(w, "Left")
        return [g.x + x_t, g.y - bar_y, g.z - BAR_Z, shoulder_top(w).z - (BAR_Z - ahead)]
    v, r = solve(res, v0)
    hz, pitch, rl, sl = v
    hip = Vector((0, hip_y, hz))
    pose, arms, gy, miss = bar_grip_arms(hip, pitch, {"Left": arm(rl, sl), "Right": arm(rl, sl)}, bar_y, waist, neck,
                                         feet, x_t)
    return {"hip": hip, "pitch": pitch, "arms": arms, "pose": pose, "miss": miss + math.sqrt(sum(x * x for x in r)),
            "waist": waist, "neck": neck, "v": v}


def numbers(pose):
    """Set-up / pull numbers (station frame): knees, hips, shins, torso, feet."""
    w = world_of(pose)
    out = {}
    for side in ("Left", "Right"):
        k, a, h = joint(w, side + "Knee"), joint(w, side + "Ankle"), joint(w, side + "Hip")
        out[side] = {"knee": tuple(round(c, 3) for c in k), "ankle": tuple(round(c, 3) for c in a),
                     "hip": tuple(round(c, 3) for c in h),
                     "shin_side_lean": round(a.z - k.z, 3), "shin_out": round(abs(k.x) - abs(a.x), 3),
                     "grip": tuple(round(c, 3) for c in S.grip_point(w, side))}
    hipm = (joint(w, "LeftHip") + joint(w, "RightHip")) / 2
    sh = (shoulder_top(w, "Left") + shoulder_top(w, "Right")) / 2
    d = sh - hipm
    out["back_from_vertical"] = round(math.degrees(math.atan2(-d.z, d.y)), 1)
    out["hip_above_knee"] = round(hipm.y - joint(w, "LeftKnee").y, 3)
    out["shoulder_ahead_of_bar"] = round(BAR_Z - sh.z, 3)
    toe = w["LeftFoot"] @ Vector((0, 0, -0.52))
    out["left_toe"] = tuple(round(c, 3) for c in toe)
    return out


# ---------------------------------------------------------------- Station_DeadliftSumo (the 6 s rep)
# The SAME stage times as Station_Deadlift (station_animations.DEADLIFT_PHASES / DEADLIFT_BAR_HELD), so the meet's
# MeetStages.Deadlift and BarHeldWindows fit it unchanged:
#   0.0-0.5 standing tall in the wide stance; 0.5-1.3 down between the knees, the hands reaching in, gripping (mixed)
#   with the hips HIGH (wedge stage 1, spec beat 9); 1.3-1.8 the hips SINK slowly, chest up (wedge stage 2, beat 11):
#   the SET at 1.8; 1.8-2.2 the slow squeeze off the floor to just ABOVE THE KNEES, knees still bent and out, hips
#   behind the bar (the meet's first phase stops here: the sumo sticking point, beat 15); 2.2-2.9 the hips drive
#   through to the lockout; 2.9-3.3 hold; 3.3-4.2 sit back down into the same stance, hands on (beat 18); 4.2-4.4 stay
#   down, let go (4.3); 4.4-5.2 stand up in the stance; rest.
SUMO_LENGTH = 6.0
SUMO_PHASES = (0.5, 1.3, 1.8, 2.2, 2.9, 3.3, 4.2, 4.4, 5.2)
SUMO_BAR_HELD = (1.6, 4.3)            # = DEADLIFT_BAR_HELD (the hands are on the bar 1.3-4.4)
SUMO_MEET_STAGES = {"setup": (0.5, 1.8), "phases": ((1.8, 2.2), (2.2, 2.2)), "finish": (2.2, 4.2)}

STAND = {"hy": hy(1.74), "hz": 0.0, "pitch": 0.0, "waist": 0.0, "neck": -8.0}
HIGH = {"hy": hy(1.70), "waist": 4.0, "ahead": 0.28, "neck": 18.0}            # wedge stage 1: hips high, chest over the bar
SET = {"hy": SET_HIP_Y, "waist": 15.0, "ahead": 0.10, "neck": 12.0}        # wedge stage 2 done: hips sunk, chest up
# (muscle body, 2026-12-11) each body sinks its hips to the height that stands ITS shins vertical at the set (the knee
# SUMO_SHIN in front of the ankle): one cartoon height left the 120 kg every-stat-max body's shins 0.62 forward while the
# untrained ones stood straight. SUMO_SET_HIP_Y given = that height instead.
SUMO_SHIN = float(os.environ.get("SUMO_SHIN", "0.03"))


def _shin_at(cart):
    s = solve_set(hy(cart), waist=SET["waist"], ahead=SET["ahead"], neck=SET["neck"],
                  start=[BAR_Z + 0.8, -30.0, -10.0, 25.0])
    return numbers(s["pose"])["Left"]["shin_side_lean"]


if MUSCLE and "SUMO_SET_HIP_Y" not in os.environ:
    _lo, _hi = 0.95, 1.7                       # (cartoon hip heights: lower = shins further forward)
    for _ in range(14):
        _mid = 0.5 * (_lo + _hi)
        if _shin_at(_mid) > SUMO_SHIN:
            _lo = _mid
        else:
            _hi = _mid
    SET_HIP_Y = hy(0.5 * (_lo + _hi))
    SET["hy"] = SET_HIP_Y
    print("SUMO SET hips: cartoon %.3f -> %.3f up, shin %.3f" % (0.5 * (_lo + _hi), SET_HIP_Y, _shin_at(0.5 * (_lo + _hi))))
STALL = {"hy": hy(1.64), "hz": 0.12, "pitch": -16.0, "waist": 6.0, "neck": 6.0}   # just above the knees (t 2.2)
LOCK = {"hy": hy(1.74), "hz": 0.16, "pitch": 1.0, "waist": 0.0, "neck": -4.0}   # tall, hips through, shoulders back
HANG_ARM = {"raise": 8.0, "swing": 0.0, "twist": 0.0, "elbow": 6.0}       # standing: out from the splayed thighs
_SOLVED = {}


def _set_like(key, spec, bar_y=BAR_Y):
    if key not in _SOLVED:
        s = solve_set(spec["hy"], waist=spec["waist"], ahead=spec["ahead"], neck=spec["neck"], bar_y=bar_y,
                      start=[BAR_Z + 0.8, -30.0, -10.0, 25.0])
        _SOLVED[key] = s
    return _SOLVED[key]


def body_state(key):
    """(hip Vector, pitch, waist, neck) of a key pose."""
    if key == "STAND":
        return Vector((0, STAND["hy"], STAND["hz"])), STAND["pitch"], STAND["waist"], STAND["neck"]
    if key in ("LOCK", "STALL"):
        k = LOCK if key == "LOCK" else STALL
        return Vector((0, k["hy"], k["hz"])), k["pitch"], k["waist"], k["neck"]
    spec = {"HIGH": HIGH, "SET": SET}[key]
    s = _set_like(key, spec, spec.get("bar_y", BAR_Y))
    return s["hip"], s["pitch"], s["waist"], spec["neck"]


def blend_state(a, b, u):
    return (a[0].lerp(b[0], u), lerp(a[1], b[1], u), lerp(a[2], b[2], u), lerp(a[3], b[3], u))


def pull_state(u):
    """The body along the pull, u 0 (set) .. 1 (lockout), through STALL at U_STALL (piecewise, eased at STALL)."""
    if u <= U_STALL:
        return blend_state(body_state("SET"), body_state("STALL"), u / U_STALL)
    return blend_state(body_state("STALL"), body_state("LOCK"), (u - U_STALL) / (1.0 - U_STALL))


P_STAND_END, P_HIGH, P_SET, P_STALL, P_LOCK, P_HOLD, P_DOWN, P_RELEASE, P_UP = SUMO_PHASES
U_STALL = smooth((P_STALL - P_SET) / (P_LOCK - P_SET))         # where the one smooth pull passes 2.2 s
_ARMS_PREV = {}


def _grip_arms_at(state, start, bar_y=None, bar_z=None):
    hip, pitch, waist, neck = state
    return bar_grip_arms(hip, pitch, start, bar_y, waist, neck, bar_z=bar_z)


def _floor_set(hy, ahead, waist, neck, start=None):
    """A set-like pose with the hands ON THE FLOOR BAR (the body solved so the straight arms reach it exactly)."""
    s = solve_set(hy, waist=waist, ahead=ahead, neck=neck, start=start or [BAR_Z + 0.8, -30.0, -10.0, 25.0])
    return s


# The reach (and the let-go, reversed): the grip point goes from the hanging hand, in front of the knees at grip width,
# down onto the bar (a curve: never straight through the thighs), the arm solved with a free elbow (straight at the bar).
REACH_FRONT = Vector((GRIP_X, hy(1.62), BAR_Z - 0.18 * _W - (0.25 * S.FAT_V2 if MUSCLE else 0.0)))     # (left hand: x mirrored) the curve's middle control point


def hang_grip(state, side, start_arm=None, feet=None):
    hip, pitch, waist, neck = state
    a = start_arm or HANG_ARM
    return S.grip_point(world_of(pose_of(hip, pitch, {"Left": a, "Right": a}, waist, neck, feet=feet)), side)


def reach_target(state, side, v, start_arm=None, feet=None):
    sx = -1 if side == "Left" else 1
    p0 = hang_grip(state, side, start_arm, feet)
    p1 = Vector((sx * REACH_FRONT.x, REACH_FRONT.y, REACH_FRONT.z))
    p2 = Vector((sx * GRIP_X, BAR_Y, BAR_Z))
    return p0 * (1 - v) ** 2 + p1 * 2 * v * (1 - v) + p2 * v * v


def reach_pose(state, v, grip_arms):
    """Body `state`, both hands v (0 hanging .. 1 on the bar) along the reach curve, turning into the mixed grip."""
    hip, pitch, waist, neck = state
    g = smooth(v)
    arms = {sd: {k: lerp(HANG_ARM[k], grip_arms[sd][k], v) for k in HANG_ARM} for sd in ("Left", "Right")}
    if v <= 0.0:
        return pose_of(hip, pitch, {"Left": HANG_ARM, "Right": HANG_ARM}, waist, neck)
    if v >= 1.0:
        return pose_of(hip, pitch, grip_arms, waist, neck, (1, 1))
    for side in ("Left", "Right"):
        target = reach_target(state, side, v)

        def res(q, side=side):
            a = dict(arms)
            a[side] = arm(q[0], q[1], 0.0, max(0.0, q[2]))
            gp = S.grip_point(world_of(pose_of(hip, pitch, a, waist, neck, (g, g))), side)
            return [gp.x - target.x, gp.y - target.y, gp.z - target.z, 0.02 * q[2]]
        q, _r = solve(res, [arms[side]["raise"], arms[side]["swing"], arms[side]["elbow"]])
        arms[side] = arm(q[0], q[1], 0.0, max(0.0, min(150.0, q[2])))
    return pose_of(hip, pitch, arms, waist, neck, (g, g))


def station_pose(t):
    t = max(0.0, min(SUMO_LENGTH, t))
    if t < P_STAND_END or t >= P_UP:
        hip, pitch, waist, neck = body_state("STAND")
        breath = 1.5 * math.sin(math.pi * max(0.0, min(1.0, (t - 5.4) / 0.6))) if t >= P_UP else 0.0
        return pose_of(hip, pitch - breath, {"Left": HANG_ARM, "Right": HANG_ARM}, waist + breath, neck)
    if t < P_HIGH:
        # down between the knees, the hands coming in FRONT of the thighs at grip width and down to the bar, turning
        # into the mixed grip (spec beat 7: the arms dangle between the legs)
        u = smooth((t - P_STAND_END) / (P_HIGH - P_STAND_END))
        state = blend_state(body_state("STAND"), body_state("HIGH"), u)
        body_state("HIGH")
        v = smooth((t - (P_STAND_END + 0.1)) / (P_HIGH - P_STAND_END - 0.1))
        return reach_pose(state, v, _SOLVED["HIGH"]["arms"])
    if t < P_SET or (P_DOWN <= t < P_UP):
        # the hands on the floor bar: wedge stage 1 -> 2 (hips sink, chest up), or staying down / letting go
        if t < P_SET:
            u = smooth((t - P_HIGH) / (P_SET - P_HIGH))
            spec = {k: lerp(HIGH[k], SET[k], u) for k in ("hy", "waist", "ahead", "neck")}
        else:
            spec = dict(SET)
        s = solve_set(spec["hy"], waist=spec["waist"], ahead=spec["ahead"], neck=spec["neck"],
                      start=list(body_set_v()))         # (always the same start: the export is deterministic)
        if t < P_RELEASE:
            return s["pose"]
        if MUSCLE:
            # (2026-12-11) the way down reversed: the hands stay on the floor bar while the hips rise to the high-hip
            # wedge (4.4-4.65), then the hands come up in front of the thighs as the body stands (4.65-5.2). Rising
            # straight from the lower, shins-vertical set swung the hands through the thighs (anim_qa arm_in_body
            # 0.15-0.53 at 4.7-4.8 on the 83-120 kg bodies).
            p_mid = P_RELEASE + 0.25
            if t < p_mid:
                u = smooth((t - P_RELEASE) / (p_mid - P_RELEASE))
                spec = {k: lerp(SET[k], HIGH[k], u) for k in ("hy", "waist", "ahead", "neck")}
                return solve_set(spec["hy"], waist=spec["waist"], ahead=spec["ahead"], neck=spec["neck"],
                                 start=list(body_set_v()))["pose"]
            u = smooth((t - p_mid) / (P_UP - p_mid))
            state = blend_state(body_state("HIGH"), body_state("STAND"), u)
            v = 1.0 - smooth((t - p_mid) / (P_UP - p_mid - 0.1))
            return reach_pose(state, v, _SOLVED["HIGH"]["arms"])
        # 4.4-5.2: let go and stand up in the stance, the hands back up in front of the thighs and out to hanging
        u = smooth((t - P_RELEASE) / (P_UP - P_RELEASE))
        state = blend_state((s["hip"], s["pitch"], s["waist"], spec["neck"]), body_state("STAND"), u)
        v = 1.0 - smooth((t - P_RELEASE) / (P_UP - P_RELEASE - 0.1))
        return reach_pose(state, v, s["arms"])
    # the bar in the hands off the floor: the pull, hold, lowering
    if t < P_LOCK:
        u = smooth((t - P_SET) / (P_LOCK - P_SET))
    elif t < P_HOLD:
        u = 1.0
    else:
        u = 1.0 - smooth((t - P_HOLD) / (P_DOWN - P_HOLD))
    state = pull_state(u)
    start = _SOLVED["SET"]["arms"]
    pose, arms, gy, miss = _grip_arms_at(state, start, bar_z=pull_bar_z(u))
    return pose


def station_bar_held(t):
    return SUMO_BAR_HELD[0] <= t < SUMO_BAR_HELD[1]


def bar_centre(t):
    """Where the game draws the bar (station frame): between the grips while held, else on the floor."""
    if not station_bar_held(t):
        return Vector((0, BAR_Y, BAR_Z))
    w = world_of(station_pose(t))
    return (S.grip_point(w, "Left") + S.grip_point(w, "Right")) / 2


def export_station():
    S.ANIMATIONS["DeadliftSumo"] = {"length": SUMO_LENGTH, "pose": station_pose, "held": station_bar_held}
    return S.export("DeadliftSumo")


# ---------------------------------------------------------------- the meet set-ups (Setup_DeadliftSumo, _B)
# Authored in the station frame (the root part stands at the lift's spot all along, as Setup_Deadlift; the walk ends
# here, feet together, 0.6 behind the bar: spec beat 2 "stops ~0.5 m behind the bar"). Each ends EXACTLY on
# station_pose(P_SET) (1.8 s), so the meet's rep carries straight on. The bar stays on the floor (barHeldAt = length).
START_FEET_X = _HIP_X                         # the walk's end: feet under the hips
START_ARM = {"raise": 4.0, "swing": 0.0, "twist": 0.0, "elbow": 2.0}   # (Setup_Deadlift's first frame: DL_HANG_OUT)
GUN_ARM = {"raise": 17.0, "swing": 3.0, "twist": 14.0, "elbow": 26.0}   # gunslinger: out from the sides, elbows bent


def keyed_state(keys, t):
    """Smoothstep between body states [(t, (hip, pitch, waist, neck))]."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            return blend_state(a, b, smooth((t - t0) / (t1 - t0)) if t1 > t0 else 1.0)
    return keys[-1][1]


def keyed_arm(keys, t):
    if t <= keys[0][0]:
        return dict(keys[0][1])
    for (t0, a), (t1, b) in zip(keys, keys[1:]):
        if t <= t1:
            u = smooth((t - t0) / (t1 - t0)) if t1 > t0 else 1.0
            return {k: lerp(a[k], b[k], u) for k in a}
    return dict(keys[-1][1])


class Feet:
    """Both feet: from together (START_FEET_X, toes 0) stepping out into the stance, LEFT then RIGHT (spec beat 4), each
    lifting a little and turning its toes out on the way; shuffles (side, t0, t1, toes) small toe re-sets (beat 5)."""

    def __init__(self, left_step, right_step, shuffles=()):
        self.steps = {"Left": left_step, "Right": right_step}
        self.shuffles = shuffles

    def at(self, t):
        feet = {}
        for side in ("Left", "Right"):
            sx = -1 if side == "Left" else 1
            t0, t1 = self.steps[side]
            u = max(0.0, min(1.0, (t - t0) / (t1 - t0)))
            e = smooth(u)
            x = lerp(START_FEET_X, ANKLE_X, e)
            lift = 0.16 * math.sin(math.pi * u) if 0 < u < 1 else 0.0
            toes = lerp(0.0, TOES_OUT, e)
            pitch = 6.0 * math.sin(math.pi * u) if 0 < u < 1 else 0.0
            for sd, s0, s1, extra in self.shuffles:
                if sd == side and s0 < t < s1:
                    w = math.sin(math.pi * (t - s0) / (s1 - s0))
                    toes += extra * w
                    lift += 0.04 * w
            ankle = Vector((sx * x, ANKLE_Y + lift, BAR_Z + ANKLE_BEHIND))
            feet[side] = (ankle, foot_turn(side, toes, pitch), knee_dir(side, lerp(25.0, KNEE_YAW, e)))
        return feet


def standing_hip(feet, extra_drop=0.0, z=0.0):
    """The hips' pivot standing tall on these feet (legs a hair bent), from the lower of the two (a lifted foot counts
    at the floor so the body does not bob with the step)."""
    best = None
    mid = (feet["Left"][0].x + feet["Right"][0].x) / 2     # (the hips over the middle of the feet: the weight shifts
    for side, (ankle, _r, _k) in feet.items():              #  onto the planted foot while the other one steps out)
        sx = -1 if side == "Left" else 1
        d = Vector((ankle.x - (mid + sx * _HIP_X), 0, ankle.z - z))
        reach = (1.714 if abs(ankle.x) > 0.8 * _W else 1.738) * _LEG / 1.745
        h = ANKLE_Y + math.sqrt(max(0.0, reach * reach - d.length_squared))
        best = h if best is None else min(best, h)
    return Vector((mid, best - extra_drop, z))


_BELT_CACHE = {}


def _belt_arms(tb):
    """The approved belt tug (entrance_animations Hype_Belt, PASS with the outfit on every build) at its time tb: its
    arm and wrist transforms, its torso lean and its neck."""
    key = round(tb, 4)
    if key not in _BELT_CACHE:
        p = E.BELT.pose(tb)
        r = p["Root"].to_3x3()
        pitch = math.degrees(math.atan2(r[2][1], r[1][1]))
        arms = {j: p[j] for j in ("LeftShoulder", "LeftElbow", "LeftWrist", "RightShoulder", "RightElbow", "RightWrist")
                if j in p}
        _BELT_CACHE[key] = (arms, pitch, p.get("Neck", I4))
    return _BELT_CACHE[key]


def body_set_v():
    body_state("SET")
    return _SOLVED["SET"]["v"]


def floor_spec_pose(spec):
    return solve_set(spec["hy"], waist=spec["waist"], ahead=spec["ahead"], neck=spec["neck"], start=list(body_set_v()))


TOUCH = {"hy": hy(1.44), "waist": 18.0, "ahead": 0.02, "neck": 14.0}          # first touch from a squat (men: straight down)
TOUCH_B = {"hy": hy(1.46), "waist": 16.0, "ahead": 0.06, "neck": 16.0}       # women: upright, squat-like first touch


def spec_mix(a, b, u):
    return {k: lerp(a[k], b[k], u) for k in ("hy", "waist", "ahead", "neck")}


def slerp_arms(a, b, u):
    out = {}
    for j in set(a) | set(b):
        qa, qb = a.get(j, I4).to_quaternion(), b.get(j, I4).to_quaternion()
        out[j] = qa.slerp(qb, u).to_matrix().to_4x4()
    return out


def arm_tfs(a, side_list=("Left", "Right")):
    out = {}
    for side in side_list:
        sh, el = SA.arm_tf(side, a)
        out[side + "Shoulder"], out[side + "Elbow"], out[side + "Wrist"] = sh, el, I4
    return out


class SumoSetup:
    """A sumo set-up built from time segments (each a tuple, kind first):
         ("stand", t0, t1, body keys, arm keys)           standing on the feet, arms from angles
         ("belt", t0, t1, tb0, tb1)                       the approved Hype_Belt arms (its time tb0..tb1)
         ("beltdrop", t0, t1, body keys, tb)              hands from the belt (at its time tb) down to hanging
         ("reach", t0, t1, body keys, end spec, (left t0, t1), (right t0, t1))
                                                          down, the hands along the reach curve onto the bar
         ("floor", t0, t1, spec keys)                     hands on the floor bar, the body solved (wedge)
         ("letgo", t0, t1, spec, body key fn)             let go and stand up (the reset)
       Body keys are (t, state) or (t, fn(feet) -> state); the feet come from a Feet."""

    def __init__(self, name, length, feet, segments):
        self.name, self.length, self.feet, self.segments = name, length, feet, segments
        self.cache = {}

    def pose(self, t):
        t = round(max(0.0, min(self.length, t)), 4)
        if t not in self.cache:
            self.cache[t] = self._pose(t)
        return self.cache[t]

    def _seg(self, t):
        for seg in self.segments:
            if seg[1] <= t <= seg[2]:
                return seg
        return self.segments[-1]

    @staticmethod
    def _keys(bkeys, feet):
        return [(k, b(feet) if callable(b) else b) for k, b in bkeys]

    def _pose(self, t):
        if t >= self.length - 1e-6:
            return station_pose(P_SET)
        feet = self.feet.at(t)
        seg = self._seg(t)
        kind = seg[0]
        if kind == "stand":
            _k, t0, t1, bkeys, akeys = seg
            hip, pitch, waist, neck = keyed_state(self._keys(bkeys, feet), t)
            a = keyed_arm(akeys, t)
            return pose_of(hip, pitch, {"Left": a, "Right": a}, waist, neck, feet=feet)
        if kind == "belt":
            _k, t0, t1, tb0, tb1 = seg
            tb = lerp(tb0, tb1, (t - t0) / (t1 - t0))
            arms, pitch, neckm = _belt_arms(tb)
            pose = pose_of(_belt_hip(feet, t - t0), pitch, {"Left": START_ARM, "Right": START_ARM}, 0.0, 0.0, feet=feet)
            pose.update(arms)
            pose["Neck"] = neckm
            return pose
        if kind == "beltdrop":
            _k, t0, t1, bkeys, tb = seg
            u = smooth((t - t0) / (t1 - t0))
            hip, pitch, waist, neck = keyed_state(self._keys(bkeys, feet), t)
            arms, _p, _n = _belt_arms(tb)
            pose = pose_of(hip, pitch, {"Left": HANG_ARM, "Right": HANG_ARM}, waist, neck, feet=feet)
            pose.update(slerp_arms(arms, arm_tfs(HANG_ARM), u))
            return pose
        if kind == "reach":
            _k, t0, t1, bkeys, end_spec, lt, rt = seg[:7]
            a_start = seg[7] if len(seg) > 7 else HANG_ARM
            end = floor_spec_pose(end_spec)
            end_state = (end["hip"], end["pitch"], end["waist"], end_spec["neck"])
            state = keyed_state(self._keys(bkeys, feet) + [(t1, end_state)], t)
            hip, pitch, waist, neck = state
            v, g, a = {}, {}, {}
            for side, (a0, a1) in (("Left", lt), ("Right", rt)):
                v[side] = smooth((t - a0) / (a1 - a0))
                g[side] = smooth(v[side])
                a[side] = {k: lerp(a_start[k], end["arms"][side][k], v[side]) for k in HANG_ARM}
            for side in ("Left", "Right"):
                if v[side] <= 0.0:
                    a[side] = dict(a_start)
                    continue
                if t >= t1 - 1e-6:
                    a[side] = dict(end["arms"][side])
                    continue
                target = reach_target(state, side, v[side], a_start, feet)
                tw = a[side]["twist"]                       # (the start arm's twist eases out with the reach)

                def res(q, side=side, tw=tw):
                    aa = dict(a)
                    aa[side] = arm(q[0], q[1], tw, max(0.0, q[2]))
                    w = world_of(pose_of(hip, pitch, aa, waist, neck, (g["Left"], g["Right"]), feet))
                    gp = S.grip_point(w, side)
                    return [gp.x - target.x, gp.y - target.y, gp.z - target.z, 0.02 * q[2]]
                q, _r = solve(res, [a[side]["raise"], a[side]["swing"], a[side]["elbow"]])
                a[side] = arm(q[0], q[1], tw, max(0.0, min(150.0, q[2])))
            return pose_of(hip, pitch, a, waist, neck, (g["Left"], g["Right"]), feet)
        if kind == "floor":
            _k, t0, t1, skeys = seg
            spec = skeys[-1][1]
            for (k0, s0), (k1, s1) in zip(skeys, skeys[1:]):
                if k0 <= t <= k1:
                    spec = spec_mix(s0, s1, smooth((t - k0) / (k1 - k0)) if k1 > k0 else 1.0)
                    break
            return floor_spec_pose(spec)["pose"]
        if kind == "letgo":
            _k, t0, t1, spec, end_fn = seg
            s = floor_spec_pose(spec)
            u = smooth((t - t0) / (t1 - t0))
            state = blend_state((s["hip"], s["pitch"], s["waist"], spec["neck"]), end_fn(feet), u)
            v = 1.0 - smooth((t - t0) / (t1 - t0 - 0.1))
            return reach_pose(state, v, s["arms"])
        raise ValueError(kind)

    def export(self):
        return E.export(self.name, self.length, self.pose, False, 2, 0.05)


def _stand_state(neck, waist=0.0, drop=0.0, pitch=0.0):
    return lambda feet: (standing_hip(feet, drop), pitch, waist, neck)


def _belt_hip(feet, tl):
    # a small knee dip on each tug (Hype_Belt's dips at 1.05 and 1.4 of its own timeline)
    k = 1.1 / 1.6                                  # (its time scaled into this 1.1 s belt segment)
    dip = 0.05 * (math.exp(-((tl - 1.05 * k) / 0.07) ** 2) + math.exp(-((tl - 1.4 * k) / 0.07) ** 2))
    return standing_hip(feet, dip)


# Variant A, "belt tug + gunslinger" (spec 7.2 beats 2, 3, 4, 5, 6a, 7, 8, 9, 11, 12; the 7.3 men's timeline), 6.6 s:
#   0.0-0.2 arrived behind the bar, eyes on it; 0.2-1.3 both hands at the belt buckle, elbows out, head down, two tugs
#   (the approved Hype_Belt arms); 1.3-1.6 hands down, looking at the feet; 1.6-2.1 LEFT foot out, 2.1-2.6 RIGHT foot
#   out, toes turning out; 2.6-2.85 a small toe shuffle; 2.85-3.8 the GUNSLINGER: tall, chest up, arms out from the sides
#   with the elbows bent, staring at the bar; 3.8-4.5 squats straight down between the knees, the left hand on the bar
#   then the right (mixed grip); 4.5-4.85 hips HIGH, legs nearly straight (wedge stage 1); 4.85-6.35 the hips SINK
#   slowly, chest up (wedge stage 2, 1.5 s); 6.35-6.6 still, squeezing: the set (= the rep at 1.8 s).
SETUP_A_LENGTH = 6.6
SETUP_A = SumoSetup("Setup_DeadliftSumo", SETUP_A_LENGTH, Feet((1.6, 2.1), (2.1, 2.6), (("Left", 2.6, 2.85, -6.0),)), [
    ("stand", 0.0, 0.2, [(0.0, _stand_state(-14.0))], [(0.0, START_ARM)]),
    ("belt", 0.2, 1.3, 0.0, 1.6),
    ("beltdrop", 1.3, 1.6, [(1.3, lambda f: (_belt_hip(f, 1.1), _belt_arms(1.6)[1], 0.0, -14.0)),
                            (1.6, _stand_state(-24.0))], 1.6),
    ("stand", 1.6, 3.8, [(1.6, _stand_state(-24.0)), (2.6, _stand_state(-22.0)), (2.85, _stand_state(-12.0)),
                         (3.2, _stand_state(-6.0, 7.0)), (3.8, _stand_state(-8.0, 6.0))],
     [(1.6, HANG_ARM), (2.85, HANG_ARM), (3.2, GUN_ARM), (3.8, GUN_ARM)]),
    ("reach", 3.8, 4.5, [(3.8, _stand_state(-8.0, 6.0))], TOUCH, (3.8, 4.4), (3.9, 4.5), GUN_ARM),
    ("floor", 4.5, 6.6, [(4.5, TOUCH), (4.85, HIGH), (6.35, SET), (6.6, SET)]),
])

# Variant B, "the reset lifter" (spec beats 2 skipped: steps straight in on arrival, 4, 5, 7 women's way, 8 both hands at
# once, 9, 10 the stand-up reset, 7 men's way, 8, 9, 11, 12; the 7.3 women's timeline, compressed), 6.8 s:
#   0.0-0.2 arrives looking at the floor marks; 0.2-0.7 LEFT foot out, 0.7-1.2 RIGHT; 1.2-1.45 a toe shuffle; 1.45-2.3
#   knees out, arms dangling between the legs, the first touch from an upright, squat-like position, both hands at
#   once; 2.3-2.7 hips HIGH; 2.7-3.6 not happy: lets go and stands ALL the way up; 3.6-4.1 looks down at the bar and
#   breathes; 4.1-4.8 squats straight down again, grips; 4.8-5.1 hips high; 5.1-6.5 the slow sink (1.4 s); 6.5-6.8 the set.
SETUP_B_LENGTH = 6.8
SETUP_B = SumoSetup("Setup_DeadliftSumo_B", SETUP_B_LENGTH, Feet((0.2, 0.7), (0.7, 1.2), (("Right", 1.2, 1.45, -6.0),)), [
    ("stand", 0.0, 1.45, [(0.0, _stand_state(-20.0)), (1.2, _stand_state(-24.0)), (1.45, _stand_state(-18.0))],
     [(0.0, START_ARM), (0.7, HANG_ARM), (1.45, HANG_ARM)]),
    ("reach", 1.45, 2.3, [(1.45, _stand_state(-18.0))], TOUCH_B, (1.6, 2.3), (1.6, 2.3)),
    ("floor", 2.3, 2.7, [(2.3, TOUCH_B), (2.7, HIGH)]),
    ("letgo", 2.7, 3.6, HIGH, _stand_state(-10.0)),
    ("stand", 3.6, 4.1, [(3.6, _stand_state(-10.0)), (3.85, _stand_state(-12.0, 6.0)), (4.1, _stand_state(-8.0, 3.0))],
     [(3.6, HANG_ARM), (4.1, HANG_ARM)]),
    ("reach", 4.1, 4.8, [(4.1, _stand_state(-8.0, 3.0))], TOUCH, (4.15, 4.75), (4.2, 4.8)),
    ("floor", 4.8, 6.8, [(4.8, TOUCH), (5.1, HIGH), (6.5, SET), (6.8, SET)]),
])
SETUPS = {"A": SETUP_A, "B": SETUP_B}

# SUMO_NOTES (2026-11-28, anim_qa PASS on all six builds; Blender pictures only, nothing uploaded or tested in Studio):
# - The cartoon proportions decide the stance. The bar's centre sits at knee height (plates 1.0 in radius, knee joint
#   1.0 up), the hips are wide (joints at +-0.5) and the thighs short (1.0) and thick, so "2x shoulder width" (the big
#   cartoon shoulders: Fit 3.1 delt to delt) would be a split. Ankles at +-1.35 (legs splayed ~29 deg standing), toes 45
#   out, knees bending straight out (KNEE_YAW 90): the feet end ~1.4 inside the inner plates (3.31).
# - One animation plays on every build and each build's hands sit at a different x (Skinny 0.48 narrower than the shared
#   rig, BigBuff 0.16 wider), while the thighs are the same skeleton but much thicker on the big builds: GRIP_X 1.0 (on
#   the shared rig) keeps BigBuff's hands inside its knees and Skinny's still apart. The under-hand (left) sits ~0.4
#   behind the bar, so the knees must stay that far behind the bar: the bar is ~0.48 ahead of the midfoot (the
#   conventional's 0.25), shins near vertical (knee 0.08 behind the ankle).
# - The pull is short (bar 1.0 -> 1.52) because the splayed legs lower the hips at lockout; the phase boundary (2.2) has
#   the bar at 1.28, above the knees, knees still bent and out, hips behind the bar.
# - The lockout keeps the hips 0.16 behind the ankles so Skinny's under-hand clears its singlet shorts; the arms then
#   slant forward ~18 deg (the conventional lockout: 17).


if __name__ == "__main__":
    print("EXPORTED", export_station())
    for _k, _setup in SETUPS.items():
        print("EXPORTED", _setup.export())
    print("STATION phases", SUMO_PHASES, "bar held", SUMO_BAR_HELD, "meet stages", SUMO_MEET_STAGES)
    print("SETUPS", {k: (v.name, v.length) for k, v in SETUPS.items()})
