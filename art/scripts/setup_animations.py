# Meet lift setups (GAME_DESIGN.md §37.5, user 2026-11-08: "On squat im basically teleporting inside the bar, no unrack
# animation either on squat and bench. No walk up animation, no sitting down animation"), made from the SBD Sheffield
# 2026 meet video the user sent (Perkins' squat, Borenstein's bench, Lawrence's deadlift):
#
#   Setup_Squat     from where the walk out ends in front of the bar: two steps up, both hands grip the bar wide, duck
#                   under it, feet under the bar, brace, stand it up out of the J-cups, three steps back, set the stance
#   Setup_Bench     from just past the foot of the bench: turn round, step back to the bench, sit on its end, lie back,
#                   set the feet, grip the bar, unrack it to arms' length and hold it there
#   Setup_Deadlift  behind the floor bar: set the feet, stand tall and breathe, hinge down, grip (right hand, then
#                   left), drop the hips and set
#
# Each one ends exactly on the station rep animation's pose where the meet's lift starts (StationAnimationConfig
# MeetStages: squat 0.6 s, bench 0.6 s, deadlift 1.8 s), so the lift carries straight on from it.
#
# HOW THE BODY MOVES: in the game the root part stands still at the lift's spot (anchored) for the whole setup; the
# walking, sitting and lying are in the animation's Root joint, so the body moves away from the root part and back.
# Here every pose is made in the rack's own space (rack-local Roblox, StationLayout's numbers) with a "virtual" root
# that walks, and export turns it into a Root transform about the real one (FINAL).
#
#   blender -b --factory-startup --python art/scripts/setup_animations.py -- <preview folder>
# writes art/animations/Setup_<Lift>.rbxmx and, with a folder, preview frames of each at its rack there. Publish with
# art/scripts/upload_animations.py.
import importlib.util
import math
import os
import sys

from mathutils import Matrix, Quaternion, Vector

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"


def _load(name):
    spec = importlib.util.spec_from_file_location(name, os.path.join(_HERE, name + ".py"))
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


E = _load("entrance_animations")
S = E.S
rx, ry, rz, T = S.rx, S.ry, S.rz, S.T
FACE = S.FACE_RACK                 # facing the rack (+Z rack-local)
STAND_Y = S.HRP_STAND_Y            # root part height standing (3.0 torso, 3.4 taller, 3.0 block)
ANKLE_Y = 0.2517                   # ankle joint above the floor with the sole flat (the feet keep their size)
# The leg's bones from the rig (taller rig, user 2026-11-12: x1.2286; block 0.822 and 0.926).
THIGH = S.JOINTS["LeftHip"][3][1] - S.JOINTS["LeftKnee"][2][1]      # hip joint to knee joint
SHIN = S.JOINTS["LeftKnee"][3][1] - S.JOINTS["LeftAnkle"][2][1]     # knee joint to ankle joint
STEP = 0.025                       # solving step (s); export samples every 0.05
I4 = Matrix.Identity(4)
C0_ROOT = T(S.JOINTS["Root"][2])
HANG = {"raise": 4.0, "swing": 0.0, "twist": 0.0, "elbow": 8.0}
# (2026-11-16, the longer thighs, knee 1.00: walking round to the bench, BigBuff's thick thigh swung up into its hanging
#  hand, 0.58 in. The bench set-up's arms hang this much further out from the sides until they reach for the bench.)
BENCH_HANG = dict(HANG, **{"raise": HANG["raise"] + 6.0})

# The rack (StationLayout ComboRack_01, rack-local): bar rests, the bench, the deadlift bar.
# The squat J-cups at the shoulder blades (user 2026-11-08; build_combo_rack_01.py hole 3.975): just under the 3.75
# where the bar rides on the back standing, so a slight knee bend gets under it and standing up lifts it off.
# The taller lifters (2026-11-12) get the squat J-cups 0.70 higher (4.365) and the bench J-cups 0.175 higher (3.315);
# the pad and the floor bar stay where they are.
BAR_SQUAT = Vector((0, S.BAR_REST_SQUAT_Y, -0.28))
BAR_BENCH = Vector((0, S.BAR_REST_BENCH_Y, -0.28))
PAD_TOP, PAD_END_Z = 1.2, -3.4
DL_BAR = Vector((0, S.FLOOR_BAR_Y, -4.2))       # (v2: the floor bar 1.15 up, S.FLOOR_BAR_Y; 1.0 on the other rigs)
# Where each setup starts (the walk's end, MeetLiftAnimation.approachFor) and ends (the lift's spot).
SQUAT_APPROACH_Z, SQUAT_FINAL_Z = -1.2, -1.6
# (v2, 2026-12-06) a deeper chest stands that much further back from the rack's bar when walking up and gripping it.
# Measured chest fronts (UpperTorso, rest): 59 kg 0.55 plain / 0.81 every-stat-max, 120 kg 0.74 / 1.09 = (0.55 + 0.26 x
# stats) x class width. At -1.2 the 120 kg max chest already reached through the bar, and the forearms went 0.27-0.41
# into the chest while reaching for it. Standing back 0.65 of the extra depth (SQ_BACK_K): the full amount left the
# 120 kg max's hands 0.12 short of the bar (its arms are only x1.12 longer, its chest x1.35 deeper), 0.8 still 0.04
# short with the upper arm in the head; 0.65: hands on the bar (0.017), forearms off the chest (<= 0.13). The game's
# approach spot (MeetLiftAnimation SETUP_APPROACH_Z) must move back the same SQ_CHEST_BACK when it plays these set-ups.
SQ_CHEST_BACK = (float(os.environ.get("SQ_BACK_K", "0.0")) * (S.CHEST_FRONT * S._LH["CLASS_WIDTH"] - 0.55)
                 if S.RIG == "v2" else 0.0)
SQUAT_APPROACH_Z -= SQ_CHEST_BACK
BENCH_APPROACH_Z = -4.6
DL_STAND_Z = -4.8
FINAL = {
    "Squat": T((0, STAND_Y, SQUAT_FINAL_Z)) @ FACE,
    "Bench": T((0, S.BENCH_ROOT_HEIGHT, -0.3 - S.BENCH_HEAD_UP)) @ rx(90),
    "Deadlift": T((0, STAND_Y, DL_STAND_Z)) @ FACE,
}
# Where the rep animation takes over (StationAnimationConfig.MeetStages) and its pose there.
REP_AT = {"Squat": 0.6, "Bench": 0.6, "Deadlift": 1.8}
REP_POSE = {"Squat": S.squat_pose, "Bench": S.bench_pose, "Deadlift": S.deadlift_pose}


# ---------------------------------------------------------------- small helpers
def smooth(u):
    return S.smooth(u)


def lerp(a, b, u):
    return a + (b - a) * u


def keyed(keys, t):
    """Value at t from [(time, value...)] keys: smoothstep between each pair (values: numbers or Vectors)."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (t0, v0), (t1, v1) in zip(keys, keys[1:]):
        if t <= t1:
            u = smooth((t - t0) / (t1 - t0)) if t1 > t0 else 1.0
            return v0.lerp(v1, u) if isinstance(v0, Vector) else lerp(v0, v1, u)
    return keys[-1][1]


def root_at(pos, yaw_deg):
    """The virtual root: at `pos` (rack-local), turned `yaw_deg` from facing -Z (180 = facing the rack)."""
    return T(pos) @ ry(yaw_deg)


def yaw_of(m):
    f = m.to_3x3() @ Vector((0, 0, -1))
    return math.degrees(math.atan2(-f.x, -f.z))


def _blend_tf(a, b, u):
    """One joint transform a -> b by u: rotation slerped, translation lerped."""
    q = a.to_quaternion().slerp(b.to_quaternion(), u)
    m = q.to_matrix().to_4x4()
    m.translation = a.to_translation().lerp(b.to_translation(), u)
    return m


def blend_pose(a, b, u):
    """Joint transforms a -> b by u: rotations slerped, translations lerped."""
    out = {}
    for joint in set(a) | set(b):
        ma, mb = a.get(joint, I4), b.get(joint, I4)
        q = ma.to_quaternion().slerp(mb.to_quaternion(), u)
        out[joint] = T(ma.to_translation().lerp(mb.to_translation(), u)) @ q.to_matrix().to_4x4()
    return out


def frame(down, forward):
    """A part's rotation whose local -Y points along `down` and local -Z as near `forward` as it can."""
    y = -down.normalized()
    f = forward - y * forward.dot(y)
    if f.length < 1e-6:
        f = Vector((0, 0, -1)) - y * (-y.z)
    z = -f.normalized()
    x = y.cross(z)
    return Matrix((x, y, z)).transposed().to_4x4()


def upper_frames(root, pose):
    """World matrices of the lower and upper torso (the arms and legs hang off these)."""
    _, _, c0, c1 = S.JOINTS["Root"]
    lt = root @ T(c0) @ pose.get("Root", I4) @ T(c1).inverted()
    _, _, c0, c1 = S.JOINTS["Waist"]
    ut = lt @ T(c0) @ pose.get("Waist", I4) @ T(c1).inverted()
    return lt, ut


# ---------------------------------------------------------------- legs (two-bone, feet where they are told)
def leg_ik(pose, lt, side, ankle, foot_rot, knee_dir):
    """Hip, knee and ankle transforms that put `side`'s ankle joint on `ankle` (world), the foot turned `foot_rot`
    (world rotation) and the knee bending toward `knee_dir`. Too far to reach: as near as a straight leg gets."""
    sx = -1 if side == "Left" else 1
    hip = lt @ Vector(S.JOINTS[side + "Hip"][2])
    d = ankle - hip
    reach = min(d.length, THIGH + SHIN - 1e-4)
    u = d.normalized()
    cos_a = max(-1.0, min(1.0, (THIGH ** 2 + reach ** 2 - SHIN ** 2) / (2 * THIGH * reach)))
    pole = knee_dir - u * knee_dir.dot(u)
    pole = pole.normalized() if pole.length > 1e-6 else Vector((0, 0, -1))
    knee = hip + (u * cos_a + pole * math.sqrt(1 - cos_a ** 2)) * THIGH
    end = hip + u * reach
    r_thigh = frame(knee - hip, pole)
    r_shin = frame(end - knee, pole)
    r_lt = lt.to_3x3().to_4x4()
    pose[side + "Hip"] = r_lt.inverted() @ r_thigh
    pose[side + "Knee"] = r_thigh.inverted() @ r_shin
    pose[side + "Ankle"] = r_shin.inverted() @ foot_rot


def foot_rot(yaw_deg, side, toes=0.0, pitch=0.0):
    """A foot flat on the floor (or pitched, + toes up) facing yaw_deg, turned out by `toes`."""
    sx = -1 if side == "Left" else 1
    return ry(yaw_deg) @ ry(-sx * toes) @ rx(pitch)


class Steps:
    """One foot's moves: [(t0, t1, from, to, yaw0, yaw1)] ankle points (world) and facings; a foot lifts `lift` studs
    on the way and stays put between moves."""

    def __init__(self, start, yaw, toes, moves, lift=0.22):
        self.start, self.yaw, self.toes, self.moves, self.lift = start, yaw, toes, moves, lift

    def at(self, t):
        pos, yaw = self.start, self.yaw
        for t0, t1, p0, p1, y0, y1 in self.moves:
            if t < t0:
                break
            if t <= t1:
                u = (t - t0) / (t1 - t0)
                p = p0.lerp(p1, smooth(u))
                return p + Vector((0, self.lift * math.sin(math.pi * u), 0)), lerp(y0, y1, smooth(u)), \
                    5.0 * math.sin(math.pi * u)
            pos, yaw = p1, y1
        return pos, yaw, 0.0


# ---------------------------------------------------------------- arms (each hand on its own target)
# (v2, 2026-12-08) A THICK BODY'S SHOULDER JOINTS SLIDE OUT in the deadlift (S.DL_SHOULDER_OUT, round its chest and
# lats): the walk-up carries the same slide, eased in over its first DL_SLIDE_IN seconds, so its arms are solved from
# where the shoulders really are and it meets the rep without a jump. 0 for every other lift, body and rig.
_SH_OUT = 0.0
DL_SLIDE_IN = 1.0


def arm_tf(side, a):
    if side == "Left":
        sh = rz(-a["raise"]) @ rx(a["swing"]) @ ry(a["twist"])
        return (T((-_SH_OUT, 0, 0)) @ sh if _SH_OUT else sh), rx(a["elbow"])
    sh = rz(a["raise"]) @ rx(a["swing"]) @ ry(-a["twist"])
    return (T((_SH_OUT, 0, 0)) @ sh if _SH_OUT else sh), rx(a["elbow"])


def hand_world(ut, side, a, grip=None):
    """The hand's centre (wrist straight) and the upper arm's frame. grip = (inward, mix): mix of the way from the hand's
    centre to its Grip hole with the wrist straight and turned to lay the hole along `inward` (S.bench_straight_wrist)."""
    sh, el = arm_tf(side, a)
    _, _, c0, c1 = S.JOINTS[side + "Shoulder"]
    upper = ut @ T(c0) @ sh @ T(c1).inverted()
    _, _, c0, c1 = S.JOINTS[side + "Elbow"]
    lower = upper @ T(c0) @ el @ T(c1).inverted()
    _, _, c0, c1 = S.JOINTS[side + "Wrist"]
    centre = (lower @ T(c0) @ T(c1).inverted()).to_translation()
    if grip is None:
        return centre, upper
    inward, mix = grip
    l3 = lower.to_3x3()
    hole = lower @ Vector(c0) + l3 @ S.bench_straight_wrist(l3, inward).to_3x3() @ S.bench_grip_from_wrist(side)
    return centre.lerp(hole, mix), upper


def lower_rot(ut, side, a):
    """The lower arm's rotation (world) for arm angles a."""
    sh, el = arm_tf(side, a)
    return (ut.to_3x3() @ sh.to_3x3() @ el.to_3x3())


def arm_twist(side, a):
    """How far the upper arm is turned about its own length (degrees, + = the same way on both sides): the twist part
    of the shoulder's whole rotation (raise, swing and the `twist` angle together), as the skinned shoulder feels it."""
    q = arm_tf(side, a)[0].to_quaternion()
    w, y = q.w, q.y
    if abs(w) + abs(y) < 1e-9:
        return 0.0
    deg = (math.degrees(2 * math.atan2(y, w)) + 180.0) % 360.0 - 180.0
    return deg if side == "Right" else -deg


def solve_arm(ut, side, target, start, elbow_down=None, twist_cap=None, grip=None):
    """Arm angles putting `side`'s hand centre on `target` (world), starting from `start` (the last answer, so the arm
    never flips). `elbow_down`: a world direction the elbow should hang toward. `twist_cap`: the most (degrees) the upper
    arm may turn about its own length (arm_twist) before it costs as much as a real miss would."""
    def cost(a):
        if not (-5 <= a["elbow"] <= 150):
            return 1e9
        hand, upper = hand_world(ut, side, a, grip)
        c = 20.0 * (hand - target).length + 0.002 * abs(a["twist"]) + 0.001 * abs(a["raise"])
        if elbow_down is not None:
            point = (upper.to_3x3() @ Vector((0, -1, 0))).normalized()
            c += 0.05 * (1 - point.dot(elbow_down))
        if twist_cap is not None:
            c += 0.02 * max(0.0, abs(arm_twist(side, a)) - twist_cap)
        return c
    a, best = dict(start), cost(start)
    for step in (8, 4, 2, 1, 0.5, 0.25):
        improved = True
        while improved:
            improved = False
            for k in ("raise", "swing", "twist", "elbow"):
                for d in (step, -step):
                    b = dict(a)
                    b[k] += d
                    c = cost(b)
                    if c < best - 1e-7:
                        a, best, improved = b, c, True
    miss = (hand_world(ut, side, a, grip)[0] - target).length
    return a, miss


# ---------------------------------------------------------------- a setup clip
class Setup:
    """A setup made of `body(t)` -> (root, pose without arms and legs, feet, hand targets, bar):
         feet:    {side: (ankle world, foot rotation world, knee direction world)}
         targets: {side: world point or None (arm hangs)}
         bar:     (world centre, held) or None
    solved in time order every STEP, the last `blend_s` seconds easing into the rep animation's pose."""

    def __init__(self, lift, length, body, blend_s=0.4, arm_step_limit=None, twist_cap=None):
        self.lift, self.length, self.body, self.blend_s = lift, length, body, blend_s
        # (degrees) the most any arm angle may change from one STEP to the next on a reach (solve_arm): the arm then
        # can't snap to another shape mid-reach, it gets there a little later instead
        self.arm_step_limit = arm_step_limit
        self.twist_cap = twist_cap         # (degrees, solve_arm) how far the upper arms may turn about their length
        self.frames, self.bars, self.worst, self.virtual = None, None, 0.0, None
        self.rolls = {}

    def _solve(self):
        final = FINAL[self.lift]
        rep = REP_POSE[self.lift](REP_AT[self.lift])
        arms_now = {"Left": dict(HANG), "Right": dict(HANG)}
        self.frames, self.bars, self.virtual = [], [], []
        for i in range(int(round(self.length / STEP)) + 1):
            t = i * STEP
            root, pose, feet, targets, bar = self.body(t)
            global _SH_OUT
            _SH_OUT = S.DL_SHOULDER_OUT * smooth(t / DL_SLIDE_IN) if self.lift == "Deadlift" else 0.0
            pose = dict(pose)
            lt, ut = upper_frames(root, pose)
            for side, (ankle, rot, knee) in feet.items():
                leg_ik(pose, lt, side, ankle, rot, knee)
            gripped = {}
            for side in ("Left", "Right"):
                target = targets.get(side)
                if isinstance(target, tuple) and target[0] == "v2hold":
                    hold = S.squat_lock_arms()
                    tfs = {j: hold[side + j] for j in ("Shoulder", "Elbow", "Wrist")}
                    pose.update({side + j: m for j, m in tfs.items()})
                    arms_now[side] = dict(S._SQUAT_LOCK[side + "_angles"])
                    continue
                if isinstance(target, tuple) and target[0] == "v2reach":
                    g_angles, g_wrist = self._v2_grip(side)
                    u = target[1]
                    a = {k: HANG[k] + (g_angles[k] - HANG[k]) * u for k in S.ARM_KEYS}
                    sh, el = S._arm_tf(side, a)
                    pose[side + "Shoulder"], pose[side + "Elbow"] = sh, el
                    pose[side + "Wrist"] = Quaternion().slerp(g_wrist.to_quaternion(), u).to_matrix().to_4x4()
                    arms_now[side] = a
                    continue
                if isinstance(target, tuple) and target[0] == "lock":
                    # (torso rig) the hand locked onto the bar by its whole frame (S.lock_hand): Grip hole on the bar
                    _tag, point, rot = target[:3]
                    # (v2) a 4th item = the shoulder joint's slide (S.SQUAT_RETRACT: shoulders pulled back under the bar)
                    shift = target[3] if len(target) > 3 else None
                    if len(target) > 4 and target[4] in ("roll", "duck") and SQ_ROLL_MAX > 0:
                        # (v2, 2026-12-06: with the hands in at the shoulders (grip 1.15) and the palm-under turn the
                        #  elbows ran out of bend mid-duck and the hands slid 0.27 off the bar: while ducking, the hand
                        #  may roll on the bar up to 45 deg, keeping the roll that leaves it ON the bar, changing it slowly)
                        axis = (root.to_3x3() @ Vector((1, 0, 0))).normalized()
                        prev_roll = self.rolls.get(side, 0.0)
                        best = None
                        for roll in sorted({max(-SQ_ROLL_MAX, min(SQ_ROLL_MAX, prev_roll + d))
                                            for d in (-SQ_ROLL_STEP, -SQ_ROLL_STEP / 2, 0, SQ_ROLL_STEP / 2, SQ_ROLL_STEP)}
                                           | {prev_roll}):
                            r2 = Matrix.Rotation(math.radians(roll), 3, axis) @ rot
                            a2, tfs2, miss2 = S.lock_hand(ut, side, point, r2, arms_now[side], Vector((0, -1, 0)),
                                                          root.to_3x3() @ Vector((0, 0, 1)),
                                                          offset=S.squat_grip_from_wrist(side), shoulder_shift=shift,
                                                          miss_weight=SQ_LOCK_MISS_W, first_step=8,
                                                          elbow_max=SQ_DUCK_ELBOW_MAX)
                            sc = 40.0 * miss2 + 0.002 * abs(roll)
                            if best is None or sc < best[0]:
                                best = (sc, roll, r2)
                        self.rolls[side] = best[1]
                        rot = best[2]
                    elif len(target) > 4:
                        self.rolls[side] = self.rolls.get(side, 0.0) * 0.85      # (rolls back to the hold's turn)
                        rot = Matrix.Rotation(math.radians(self.rolls[side]), 3,
                                              (root.to_3x3() @ Vector((1, 0, 0))).normalized()) @ rot
                    duck_max = SQ_DUCK_ELBOW_MAX if (len(target) > 4 and target[4] in ("roll", "duck")) else None
                    small = S.RIG == "v2" and self.lift == "Squat" and SQ_HAND_FOLLOWS
                    # (v2, 2026-12-07: the right arm took another path (elbow up beside the head) while the left's went
                    #  out to the side: the set-up is symmetric, so the right arm starts from the left's answer this
                    #  frame - the same angles are its mirror image - and stays in the same shape: arms always even)
                    mirror = small and side == "Right"
                    a, tfs, miss = S.lock_hand(ut, side, point, rot,
                                               arms_now["Left"] if mirror else arms_now[side], Vector((0, -1, 0)),
                                               root.to_3x3() @ Vector((0, 0, 1)),
                                               offset=S.squat_grip_from_wrist(side) if self.lift == "Squat" else None,
                                               shoulder_shift=shift, miss_weight=SQ_LOCK_MISS_W, elbow_max=duck_max,
                                               first_step=(1 if mirror else 4) if small else 16,
                                               elbow_goal=_sq_elbow_goal(ut, side, point, t) if (small and SQ_ELBOW_FIRST) else None,
                                               elbow_goal_w=SQ_ELBOW_GOAL_W)
                    if self.lift == "Squat":
                        # (2026-11-14) frame by frame the solve could stay stuck in an arm shape that bent the wrist
                        # back ~130 degrees for the whole walk-out: each frame also tries a start nudged at most 6
                        # degrees per angle toward the rep's own hold (S.squat_lock_arms: elbows back and down) and
                        # keeps the straighter wrist, so the arm eases into the approved hold without a snap
                        prev, hold = arms_now[side], S._SQUAT_LOCK[side + "_angles"]
                        nudged = {k: prev[k] + max(-6.0, min(6.0, hold[k] - prev[k])) for k in S.ARM_KEYS}
                        b = S.lock_hand(ut, side, point, rot, nudged, Vector((0, -1, 0)),
                                        root.to_3x3() @ Vector((0, 0, 1)), offset=S.squat_grip_from_wrist(side),
                                        first_step=4, shoulder_shift=shift, miss_weight=SQ_LOCK_MISS_W,
                                        elbow_max=duck_max,
                                        elbow_goal=_sq_elbow_goal(ut, side, point, t) if (small and SQ_ELBOW_FIRST) else None,
                                               elbow_goal_w=SQ_ELBOW_GOAL_W)

                        def score(a2, tfs2, miss2):
                            return (SQ_SCORE_MISS_W * miss2
                                    + 3.0 * max(0.0, math.radians(S.wrist_bend(tfs2[side + "Wrist"]) - 30.0))
                                    + 0.01 * sum(abs(a2[k] - prev[k]) for k in S.ARM_KEYS))
                        if score(*b) < score(a, tfs, miss) and not mirror:
                            a, tfs, miss = b
                        if S.RIG == "v2" and not small:
                            # (v2, 2026-12-06: the left arm alone got stuck in a shape that let its hand slide 0.11-0.15
                            #  off the J-cup bar through the duck while the right held on: also try the other arm's shape,
                            #  mirrored (the same angles), and keep it if the hand stays on the bar)
                            other = arms_now["Right" if side == "Left" else "Left"]
                            c2 = S.lock_hand(ut, side, point, rot, dict(other), Vector((0, -1, 0)),
                                             root.to_3x3() @ Vector((0, 0, 1)), offset=S.squat_grip_from_wrist(side),
                                             first_step=8, shoulder_shift=shift, miss_weight=SQ_LOCK_MISS_W)
                            if score(*c2) < score(a, tfs, miss):
                                a, tfs, miss = c2
                    self.worst = max(self.worst, miss)
                    if os.environ.get("SQ_DEBUG_ARM") and 0.9 < t < 3.2:
                        el = (ut.inverted() @ (root @ Vector((0, 0, 0)))) if False else None
                        _sh, _el = arm_tf(side, a)
                        _, _, _c0, _c1 = S.JOINTS[side + "Shoulder"]
                        _up = T(_c0) @ _sh @ T(_c1).inverted()
                        _, _, _e0, _e1 = S.JOINTS[side + "Elbow"]
                        _elb = _up @ Vector(_e0) - Vector(_c0)
                        _lo = _up @ T(_e0) @ _el @ T(_e1).inverted()
                        _wr = _lo @ Vector(S.JOINTS[side + "Wrist"][2]) - Vector(_c0)
                        if not hasattr(self, "_printed_hold"):
                            self._printed_hold = True
                            _hg = ut.inverted() @ _sq_elbow_goal(ut, side) - Vector(_c0)
                            print("HOLD elbow from shoulder (torso) x %.2f y %.2f z %.2f" % (_hg.x, _hg.y, _hg.z))
                        print("ARM " + side[0] + " t %.2f raise %.0f swing %.0f twist %.0f elbow %.0f miss %.3f | elbow from shoulder (torso) x %.2f y %.2f z %.2f | wrist x %.2f y %.2f z %.2f" % (t, a["raise"], a["swing"], a["twist"], a["elbow"], miss, _elb.x, _elb.y, _elb.z, _wr.x, _wr.y, _wr.z))
                    if os.environ.get("SQ_DEBUG_MISS") and miss > 0.02:
                        print("MISS t %.2f %s %.3f elbow %.0f" % (t, side, miss, a["elbow"]))
                    arms_now[side] = dict(a)
                    if len(target) > 4 and target[4] == "duck" and t > SQ_UNDER_AT - SQ_HOLD_BLEND:
                        # (v2: the last moments of the duck ease into the squat's hold, so it arrives without a pop)
                        hold = S.squat_lock_arms()
                        w = smooth((t - (SQ_UNDER_AT - SQ_HOLD_BLEND)) / SQ_HOLD_BLEND)
                        tfs = {k: _blend_tf(v, hold[k], w) for k, v in tfs.items()}
                    pose.update(tfs)
                    continue
                grip = None
                if isinstance(target, tuple) and target[0] == "grip":
                    # (torso rig, bench) ("grip", point, inward, mix): the hand's centre (mix 0) on to its Grip hole
                    # (mix 1) on the point, the wrist STRAIGHT and turned about the forearm by mix to lay the hole along
                    # `inward` (the bar in the fingers; user 2026-11-30 "the wrist ... should be straight")
                    _tag, target, inward, turned = target
                    grip = (inward, turned)
                if target is None:
                    a = HANG
                elif isinstance(target, dict):
                    a = target
                elif grip is not None and side == "Right" and "Left" in gripped:
                    # (2026-11-30, user: the arms "moving weirdly and not all together") the lying body and both grips
                    # are mirror images, so the right arm copies the left's angles (arm_tf mirrors them); solved on
                    # its own the arm could settle in another shape (twist 17 against the left's 56 holding the bar)
                    a = dict(gripped["Left"])
                    miss = (hand_world(ut, side, a, grip)[0] - target).length
                    if not (S.RIG == "v2" and self.lift == "Bench" and BENCH_REACH_ANGLES
                            and BENCH_REACH[0] < t < BENCH_REACH[1]):     # (v2 reach: an arc, no bar in the hand yet)
                        self.worst = max(self.worst, miss)
                elif (S.RIG == "v2" and self.lift == "Bench" and BENCH_REACH_ANGLES
                      and BENCH_REACH[0] < t < BENCH_REACH[1] and side in getattr(self, "_bench_a0", {})):
                    # (v2, 2026-12-07: the reach from beside the hips up to the bar lagged up to 0.97 behind the bar,
                    #  the arm held to 6 deg a step; now the arm moves straight from its shape beside the hips to its
                    #  grip on the bar (solved once, from that shape, so it stays the same arm shape): no lag, no snap)
                    a0 = self._bench_a0[side]
                    if not hasattr(self, "_bench_g"):
                        self._bench_g = {}
                    if side not in self._bench_g:
                        r2, p2, _f2, tg2, _b2 = self.body(BENCH_REACH[1])
                        _l2, u2 = upper_frames(r2, dict(p2))
                        _tag, pt2, inw2, mix2 = tg2[side]
                        self._bench_g[side] = solve_arm(u2, side, pt2, a0, r2.to_3x3() @ Vector((0, -1, 0.3)).normalized(),
                                                        self.twist_cap, grip=(inw2, mix2))[0]
                    g = self._bench_g[side]
                    w = smooth((t - BENCH_REACH[0]) / (BENCH_REACH[1] - BENCH_REACH[0]))
                    a = {k: a0[k] + (g[k] - a0[k]) * w for k in a0}
                    miss = (hand_world(ut, side, a, grip)[0] - target).length
                    if os.environ.get("SETUP_DEBUG_MISS") and miss > 0.03:
                        print("RMISS %s t %.2f %s %.3f (reach, aim moving)" % (self.lift, t, side, miss))
                else:
                    a, miss = solve_arm(ut, side, target, arms_now[side],
                                        root.to_3x3() @ Vector((0, -1, 0.3)).normalized(), self.twist_cap,
                                        grip=grip)
                    if self.arm_step_limit is not None:
                        lim, prev = self.arm_step_limit, arms_now[side]
                        a = {k: prev[k] + max(-lim, min(lim, a[k] - prev[k])) for k in a}
                        miss = (hand_world(ut, side, a, grip)[0] - target).length
                    if S.RIG == "v2" and self.lift == "Bench" and t <= BENCH_REACH[0]:
                        if not hasattr(self, "_bench_a0"):
                            self._bench_a0 = {}
                        self._bench_a0[side] = dict(a)
                    self.worst = max(self.worst, miss)
                    if os.environ.get("SETUP_DEBUG_MISS") and miss > 0.03:
                        print("GMISS %s t %.2f %s %.3f elbow %.0f twist %.0f" % (self.lift, t, side, miss, a["elbow"], a["twist"]))
                arms_now[side] = dict(a)
                sh, el = arm_tf(side, a)
                pose[side + "Shoulder"], pose[side + "Elbow"] = sh, el
                if grip is not None:
                    gripped[side] = dict(a)
                    full = S.bench_straight_wrist(lower_rot(ut, side, a), grip[0]).to_quaternion()
                    pose[side + "Wrist"] = Quaternion().slerp(full, grip[1]).to_matrix().to_4x4()
            # About the real root part: the virtual root's offset goes into the Root joint.
            moved = C0_ROOT.inverted() @ final.inverted() @ root @ C0_ROOT
            real = dict(pose)
            real["Root"] = moved @ pose.get("Root", I4)
            left = self.length - t
            if left < self.blend_s:
                real = blend_pose(real, rep, smooth(1 - left / self.blend_s))
            self.frames.append(real)
            self.bars.append(bar)
            self.virtual.append(root)

    def _v2_grip(self, side):
        """(v2) this arm's angles and wrist turn gripping the J-cup bar when the reach ends (cached)."""
        if not hasattr(self, "_grip_cache"):
            self._grip_cache = {}
        if side not in self._grip_cache:
            tg = SQ_UNRACK_GRIP_T
            root, pose, _feet, targets, _bar = self.body(tg)
            _lt, ut = upper_frames(root, dict(pose))
            tgt = targets[side]
            point, rot = tgt[1], tgt[2]
            best = None
            # (v2, 2026-12-07: the grip is found from the squat hold's own arm shape, in small steps, so it is the same
            #  arm shape (elbow pointing the same way) the hold has: no flip between the grab and the hold)
            starts = [dict(S._SQUAT_LOCK[side + "_angles"]), dict(HANG)] + S._SQUAT_STARTS[::4]
            if side == "Right" and SQ_ELBOW_FIRST:
                starts = [dict(self._v2_grip("Left")[0])]          # (the left's grip, mirrored: arms even)
            for st in starts:
                a, tfs, miss = S.lock_hand(ut, side, point, rot, st, Vector((0, -1, 0)),
                                           root.to_3x3() @ Vector((0, 0, 1)), offset=S.squat_grip_from_wrist(side),
                                           miss_weight=SQ_LOCK_MISS_W, first_step=1 if (side == "Right" and SQ_ELBOW_FIRST) else 16,
                                           elbow_goal=_sq_elbow_goal(ut, side, point, tg) if SQ_ELBOW_FIRST else None,
                                           elbow_goal_w=SQ_ELBOW_GOAL_W)
                bend = S.wrist_bend(tfs[side + "Wrist"])
                score = 40.0 * miss + 0.01 * bend + 0.002 * sum(abs(a[k] - S._SQUAT_LOCK[side + "_angles"][k])
                                                               for k in S.ARM_KEYS)
                if SQ_ELBOW_FIRST:          # (v2: the grip whose elbow is nearest the hold's, down at the side)
                    _, _, _c0s, _c1s = S.JOINTS[side + "Shoulder"]
                    _, _, _c0e, _ = S.JOINTS[side + "Elbow"]
                    el_w = ut @ ((T(_c0s) @ tfs[side + "Shoulder"] @ T(_c1s).inverted()) @ Vector(_c0e))
                    score += SQ_ELBOW_GOAL_W * (el_w - _sq_elbow_goal(ut, side)).length
                if best is None or score < best[0]:
                    best = (score, a, tfs[side + "Wrist"])
            self._grip_cache[side] = (best[1], best[2])
        return self._grip_cache[side]

    def pose(self, t):
        if self.frames is None:
            self._solve()
        return self.frames[max(0, min(len(self.frames) - 1, int(round(t / STEP))))]

    def world(self, t):
        """Every part's world matrix (rack-local) at t, as the game shows it."""
        return S.forward_kinematics(FINAL[self.lift], self.pose(t))

    def bar_at(self, t):
        """The bar's centre (rack-local) and whether it is in the hands, as the game draws it."""
        if self.frames is None:
            self._solve()
        bar = self.bars[max(0, min(len(self.bars) - 1, int(round(t / STEP))))]
        if bar is None or not bar[1]:
            return (bar[0] if bar else None), False
        w = self.world(t)
        if S.MODERN:                         # (the bar sits in the Grip holes, not between the hand centres)
            gp = S.squat_grip_point if self.lift == "Squat" else S.grip_point      # (squat: the palm heel)
            return (gp(w, "Left") + gp(w, "Right")) / 2, True
        return S.hands_mid(w), True


# ---------------------------------------------------------------- squat
SQ = {"grip": S.SQUAT_GRIP_X if S.MODERN else 1.55, "toes": S.SQUAT_TOES_OUT}
# The bar on the upper back, in the upper torso's frame (where the rep's hands hold it; torso rig: the placed bar,
# S.SQUAT_BAR_REST, that the hands lock onto).
_w0 = S.forward_kinematics(T((0, STAND_Y, 0)), S.squat_pose(0.0))
if S.MODERN:
    BACK_BAR = S.forward_kinematics(T((0, STAND_Y, 0)), {})["UpperTorso"].inverted() @ S.SQUAT_BAR_REST
else:
    BACK_BAR = _w0["UpperTorso"].inverted() @ S.hands_mid(_w0)
SQ_STANCE = [_w0[f] @ Vector(S.JOINTS[j][3]) for f, j in (("LeftFoot", "LeftAnkle"), ("RightFoot", "RightAnkle"))]
SQ_UNDER_LEAN = -8.0
SQ_UNRACK, SQ_LENGTH = 3.1, 6.7


def _under_root():
    """Where the root goes so the bar on the back (BACK_BAR) is exactly the bar in the J-cups, leaning SQ_UNDER_LEAN."""
    probe = T((0, 0, 0)) @ FACE
    _, ut = upper_frames(probe, {"Root": rx(SQ_UNDER_LEAN)})
    offset = ut @ BACK_BAR
    return BAR_SQUAT - offset


SQ_UNDER = _under_root()
# The duck under the bar at shoulder-blade height (user 2026-11-08: no crouch to the floor; searched for the least
# overlap of the big block head with the bar, the knees bending a quarter at most): a small dip, the head ducks
# forward and down under the bar as they step under it, then they rise into it. About 0.08 is left, for a moment.
# The root heights were tuned on the block rig (standing 3.0, bar 3.665). On the taller rig the shoulders, the head and
# the J-cups are all 0.70 higher and the head sits 0.30 higher on the root, so the same dips below standing (0.176,
# 0.347, 0.187) duck the head under the bar the same way: DUCK_DIP keeps them as dips (user 2026-11-12).
# The torso rig (2026-11-13): the neck is as high as on the taller rig (4.70) but the squat cups are a hole lower (4.19),
# so the bar is 0.175 lower against the head than on the block rig: each dip goes 0.175 deeper (DUCK_EXTRA, 0 on the
# block and taller rigs) to duck the head under it the same way.
DUCK_EXTRA = max(0.0, (S.up_floor(4.0) - BAR_SQUAT.y) - (4.0 - 3.665))
DUCK_DIP = tuple(d + DUCK_EXTRA for d in (3.0 - 2.824, 3.0 - 2.653, 3.0 - 2.813))
SQ_DUCK = {"grip_z": -1.05 - SQ_CHEST_BACK,"t1": 1.458, "y1": STAND_Y - DUCK_DIP[0], "lean1": 0.0, "neck1": 10.0,
           "t2": 1.759, "y2": STAND_Y - DUCK_DIP[1], "z2": -0.563, "lean2": -22.0, "neck2": -25.5,
           "t3": 2.285, "y3": STAND_Y - DUCK_DIP[2], "lean3": -22.0}
SQ_UNDER_AT = 2.6
if S.RIG == "v2":
    # (v2, 2026-12-06: at the duck's deepest point (t3) both arms were fully straight and still 0.15 short of the J-cup
    #  bar with the grips fitted to the thicker bar: the duck there is shallower and leans less, by SQ_DUCK3_UP / _LEAN)
    SQ_DUCK["y3"] += float(os.environ.get("SQ_DUCK3_UP", "0.12"))
    SQ_DUCK["lean3"] += float(os.environ.get("SQ_DUCK3_LEAN", "6.0"))
    # (and with the hands brought in to the shoulders (grip 1.15) the elbows were fully bent and still 0.27 short of the
    #  bar mid-duck (t2): the body stays SQ_DUCK2_BACK further from the bar there and leans SQ_DUCK2_LEAN less)
    # (2026-12-06, the hands in at the shoulders slipped 0.27 off the bar mid-duck: the shoulders pass under the bar a
    #  little lower and further back (0.3 / 0.3, the same light knee bend: 0.6 deeper fixed it too but was a deep squat,
    #  ruled out), the hand rolls on the bar up to SQ_ROLL_MAX and the elbow may bend to SQ_DUCK_ELBOW_MAX there:
    #  59 kg plain 0.27 -> 0.00, 120 kg plain -> 0.04)
    _plain = 1.0 - S.MUSCLE_STATS              # (only the narrow-gripping plain bodies need it; max bodies grip wider)
    SQ_DUCK["z2"] -= float(os.environ.get("SQ_DUCK2_BACK", "0.3")) * _plain
    SQ_DUCK["lean2"] += float(os.environ.get("SQ_DUCK2_LEAN", "0.0")) * _plain
    # (2026-12-07, user: on the heavier bodies "the duck under is gone and the character just phasing through the bar":
    #  the deeper duck was for the plain bodies only; the every-stat-max bodies passed with the head's middle 0.62-0.69
    #  ABOVE the bar (the bar through the neck). Every body ducks the same: the head's middle passes level with the bar)
    _duck_k = float(os.environ.get("SQ_DUCK_ALL", "1.0"))
    _dk = (_plain + (1.0 - _plain) * _duck_k) * S._LH["CLASS_HEIGHT"] ** float(os.environ.get("SQ_DUCK_H_POW", "1.0"))
    SQ_DUCK["y2"] -= float(os.environ.get("SQ_DUCK2_DOWN", "0.7")) * _dk   # (deeper as the shoulders pass under)
    SQ_DUCK["y1"] -= float(os.environ.get("SQ_DUCK1_DOWN", "0.4")) * _dk
    SQ_DUCK["lean1"] += float(os.environ.get("SQ_DUCK1_LEAN", "0.0"))
    SQ_DUCK["lean3"] += float(os.environ.get("SQ_DUCK3_LEAN2", "0.0"))
# (v2) halfway up the reach the hand is turned fingers-forward (from hanging, fingers down, to the bar, fingers over),
# so the forearm points straight ahead from an elbow at the waist: on the widest bodies that ran it 0.23-0.41 into the
# torso's sides. The hands' path bows out by SQ_REACH_WIDE x the chest's extra depth (SQ_CHEST_BACK) at its middle.
SQ_REACH_WIDE = float(os.environ.get("SQ_REACH_WIDE", "0.5"))
# (v2, 2026-12-06: with the grips fitted to the thicker bar the hands slid 0.11 on the J-cup bar through the duck, the
#  solve trading the bar for a straighter wrist; the hands stay on the bar first. Other rigs: 20, unchanged)
SQ_LOCK_MISS_W = float(os.environ.get("SQ_LOCK_MISS_W", "80" if S.RIG == "v2" else "20"))
SQ_SCORE_MISS_W = 60.0 if S.RIG == "v2" else 20.0
# (v2: the most the hand rolls on the bar while ducking, degrees, and how fast per frame step: 90 / 15 for the plain
#  bodies' narrow grip, 45 / 6 for the max bodies, which hold on fine with less and slipped 0.13 with more)
# (2026-12-06, user: "the arms do a whole 360 to grab the bar": the big fast roll is gone; only a small, slow one
#  during the duck, on the plain bodies' narrow grip)
SQ_ROLL_MAX = float(os.environ.get("SQ_ROLL_MAX", "0"))      # (off: the rack's own hand turn does it, SQ_RACK_TURN)
SQ_ROLL_STEP = float(os.environ.get("SQ_ROLL_STEP", "4"))
SQ_DUCK_ELBOW_MAX = float(os.environ.get("SQ_DUCK_ELBOW_MAX", "158"))   # (v2: the elbow may bend this far while ducking)
SQ_HOLD_BLEND = 0.25            # (v2: seconds the duck eases into the squat's hold before the bar is on the back)
SQ_UNRACK_GRIP_T = 1.2          # (v2: when the reach ends and the hands are on the J-cup bar)


def _squat_body(t):
    z_app, z_fin = SQUAT_APPROACH_Z, SQUAT_FINAL_Z
    under = SQ_UNDER
    pos = keyed([(0.3, Vector((0, STAND_Y, z_app))), (1.2, Vector((0, STAND_Y, SQ_DUCK["grip_z"]))),
                 (SQ_DUCK["t1"], Vector((0, SQ_DUCK["y1"], SQ_DUCK["grip_z"] - 0.04))),
                 (SQ_DUCK["t2"], Vector((0, SQ_DUCK["y2"], SQ_DUCK["z2"]))),
                 (SQ_DUCK["t3"], Vector((0, SQ_DUCK["y3"], under.z - 0.04))), (SQ_UNDER_AT, under),
                 (SQ_UNRACK, under), (3.65, Vector((0, STAND_Y, under.z))), (3.95, Vector((0, STAND_Y, under.z))),
                 (4.4, Vector((0, STAND_Y, under.z - 0.5))), (4.9, Vector((0, STAND_Y, z_fin + 0.12))),
                 (5.35, Vector((0, STAND_Y, z_fin)))], t)
    lean = keyed([(1.2, 0.0), (SQ_DUCK["t1"], SQ_DUCK["lean1"]), (SQ_DUCK["t2"], SQ_DUCK["lean2"]),
                  (SQ_DUCK["t3"], SQ_DUCK["lean3"]), (SQ_UNDER_AT, SQ_UNDER_LEAN), (SQ_UNRACK, SQ_UNDER_LEAN),
                  (3.65, 0.0)], t)
    neck = keyed([(0.0, -6.0), (1.2, -4.0), (SQ_DUCK["t1"], SQ_DUCK["neck1"]), (SQ_DUCK["t2"], SQ_DUCK["neck2"]),
                  (SQ_UNDER_AT, 4.0), (2.85, 10.0), (SQ_UNRACK, 4.0), (3.65, 0.0)], t)
    # Swaying onto the standing foot through the walk-out.
    sway = 2.5 * math.sin(math.pi * max(0.0, min(1.0, (t - 3.95) / 0.95))) * (1 if t < 4.9 else 0)
    root = root_at(pos, 180.0) @ rz(sway)
    pose = {"Root": rx(lean), "Neck": rx(neck - lean * 0.55)}

    # Feet: two steps up, a shuffle under the bar into the squat stance, three steps back, set.
    stand = lambda z, x: Vector((x, ANKLE_Y, z))
    # SQ_STANCE was measured facing -Z at the origin: turned to face the rack, the left ankle is at rack +x.
    stance_x = abs(SQ_STANCE[0].x)
    gz = SQ_DUCK["grip_z"]
    left = Steps(stand(z_app, 0.5), 180.0, 0.0, [
        (0.3, 0.72, stand(z_app, 0.5), stand(gz - 0.04, 0.55), 180.0, 180.0),
        (1.95, 2.3, stand(gz - 0.04, 0.55), stand(under.z - 0.02, stance_x), 180.0, 180.0),
        (4.4, 4.85, stand(under.z - 0.02, stance_x), stand(z_fin - 0.02, stance_x), 180.0, 180.0)])
    right = Steps(stand(z_app, -0.5), 180.0, 0.0, [
        (0.7, 1.12, stand(z_app, -0.5), stand(gz + 0.04, -0.55), 180.0, 180.0),
        (2.2, 2.55, stand(gz + 0.04, -0.55), stand(under.z + 0.02, -stance_x), 180.0, 180.0),
        (3.95, 4.4, stand(under.z + 0.02, -stance_x), stand(under.z - 0.6, -stance_x), 180.0, 180.0),
        (4.9, 5.3, stand(under.z - 0.6, -stance_x), stand(z_fin + 0.02, -stance_x), 180.0, 180.0)])
    feet = {}
    for side, steps in (("Left", left), ("Right", right)):
        ankle, yaw, pitch = steps.at(t)
        toes = keyed([(1.95, 0.0), (2.55, SQ["toes"])], t)
        sx = -1 if side == "Left" else 1
        rot = foot_rot(yaw, side, toes, pitch)
        knee = ry(yaw) @ ry(-sx * toes) @ Vector((0, 0, -1))
        feet[side] = (ankle, rot, knee)

    # Hands: up to the bar as they step in, on it through the duck, then on the bar riding the back.
    _, ut = upper_frames(root, pose)
    if t < SQ_UNRACK:
        bar, held = BAR_SQUAT, False
    else:
        bar, held = ut @ BACK_BAR, True
    grip = Vector((SQ["grip"], 0, 0))
    targets = {}
    reach = smooth((t - 0.45) / 0.75)
    if S.MODERN:
        # (torso rig) both hands LOCK onto the bar (S.lock_hand): in the J-cups the hand keeps the turn it will have
        # on the back once under it (the bar doesn't turn), then rides the back with the torso
        for side, sign in (("Left", 1), ("Right", -1)):
            if reach <= 0:
                targets[side] = None
                continue
            if held:
                point, rot = ut @ (BACK_BAR + grip * sign * -1), ut.to_3x3() @ _sq_hand_torso(side)
            else:
                point, rot = bar + grip * sign, _sq_hand_rack(side)
                if S.RIG == "v2" and SQ_HAND_FOLLOWS:
                    # (v2, 2026-12-07, user: "his elbows are doing a fucking 180, going through itself". Real lifters
                    #  (Sheffield brWUtR69PFc 45.0-45.8, IPF Worlds 59 kg c5oY-m6ypNk 7.6-9.0, watched frame by frame):
                    #  elbows bent and pulled back and down from the grab, the arm keeping that shape against the body
                    #  while the body ducks forward under the bar; the bar only rolls in the palm. So the hand keeps the
                    #  hold's turn in the CURRENT torso's frame (it used to stay fixed to the rack while the torso
                    #  pitched forward and back, and the arm had to flip through itself to keep up))
                    rot = ut.to_3x3() @ _sq_hand_torso(side)
                    if SQ_ELBOW_FIRST:
                        rot = _sq_rolled(ut, root, side, point, rot, t)
                if S.RIG == "v2" and SQ_RACK_ABS is not None and t > SQ_TURN_FROM:
                    # (v2: from the palm-forward rack grip the wrist turns on the bar as the lifter steps under, the
                    #  elbows swinging from down to back as the shoulders pass beneath the bar (SQ_PASS_TURN at
                    #  SQ_PASS_AT: there the hands are closest to the shoulders), then into the squat's hold)
                    S.squat_lock_arms()
                    turn = keyed([(SQ_TURN_FROM, SQ_RACK_ABS), (SQ_PASS_AT, SQ_PASS_TURN),
                                  (max(SQ_PASS_AT, SQ_PASS_END), SQ_PASS_TURN2), (SQ_DUCK["t3"], S._SQUAT_LOCK[side + "_turn"])], t)
                    rot = _sq_hand_rack(side, turn)
                    w_turn = smooth((t - SQ_DUCK["t3"]) / (SQ_UNDER_AT - SQ_DUCK["t3"]))
                    if w_turn > 0:
                        hold_rot = ut.to_3x3() @ _sq_hand_torso(side)
                        rot = rot.to_quaternion().slerp(hold_rot.to_quaternion(), w_turn).to_matrix()
            if reach < 1:
                hang_centre, hang_upper = hand_world(ut, side, HANG)
                hang_rot = hang_upper.to_3x3() @ arm_tf(side, HANG)[1].to_3x3()          # (the hanging hand's turn)
                hang_grip = hang_centre + hang_rot @ (S.squat_grip_from_wrist(side) + Vector(S.JOINTS[side + "Wrist"][3]))
                point = hang_grip.lerp(point, reach)
                if SQ_CHEST_BACK:               # (v2: the path bows out to the hand's side, clear of the wide torso)
                    point = point + root.to_3x3() @ Vector((-sign * SQ_REACH_WIDE * SQ_CHEST_BACK * math.sin(math.pi * reach), 0, 0))
                rot = hang_rot.to_quaternion().slerp(rot.to_quaternion(), reach).to_matrix()
            # (v2, 2026-12-06 "Shoulders pull back") the shoulders squeeze back as the lifter gets under the bar and stay
            # back through the unrack and walk-out, as in the rep's hold (S.SQUAT_RETRACT; 0 = plain bodies, other rigs)
            squeeze = smooth((t - SQ_DUCK["t3"]) / (SQ_UNDER_AT - SQ_DUCK["t3"])) if S.SQUAT_RETRACT else 0.0
            if S.RIG == "v2":
                # (v2, 2026-12-06, user: "the arms do a whole 360 to grab the bar ... why would the player walk out, then
                #  fix the elbow thing ... is this even the same position"): reaching, the arm moves smoothly from
                #  hanging to its grip (joint angles, no per-frame re-solve to spin through); in the J-cups and the duck
                #  the hand stays locked on the bar; once the bar is on the back (SQ_UNDER_AT) the arms are EXACTLY the
                #  squat's own hold (S.squat_lock_arms), the same position through the unrack, walk-out and the squat
                if reach < 1:
                    targets[side] = ("v2reach", reach)
                elif t >= SQ_UNDER_AT:
                    targets[side] = ("v2hold",)
                else:
                    targets[side] = ("lock", point, rot,
                                     Vector((0.0, 0.0, S.SQUAT_RETRACT * squeeze)) if squeeze > 0 else None, "duck")
                continue
            if squeeze > 0:
                targets[side] = ("lock", point, rot, Vector((0.0, 0.0, S.SQUAT_RETRACT * squeeze)))
                continue
            targets[side] = ("lock", point, rot)
        return root, pose, feet, targets, (bar, held)
    for side, sign in (("Left", 1), ("Right", -1)):
        on_bar = bar + grip * sign
        if reach <= 0:
            targets[side] = None
        elif reach < 1:
            hang = hand_world(ut, side, HANG)[0]
            targets[side] = hang.lerp(on_bar, reach)
        else:
            targets[side] = on_bar
    return root, pose, feet, targets, (bar, held)


def _sq_elbow_goal(ut, side, point=None, t=None):
    """(v2) where the squat hold has this elbow, carried with the current torso (world). With the bar point and the
    time: at the grab the elbow straight under the hand, forearm upright (Sheffield brWUtR69PFc 45.0-45.2), easing
    into the hold's elbow from SQ_TURN_FROM to the bar on the back."""
    hold = S.squat_lock_arms()
    _, _, c0s, c1s = S.JOINTS[side + "Shoulder"]
    _, _, c0e, c1e = S.JOINTS[side + "Elbow"]
    goal = ut @ ((T(c0s) @ hold[side + "Shoulder"] @ T(c1s).inverted()) @ Vector(c0e))
    if point is None or t is None or not SQ_GOAL_UNDER:
        return goal
    fore = (Vector(c1e) - Vector(S.JOINTS[side + "Wrist"][2])).length    # (the forearm: elbow joint to wrist joint)
    under = point - Vector((0, fore, 0))
    w = smooth((t - SQ_TURN_FROM) / (SQ_UNDER_AT - SQ_TURN_FROM))
    return under.lerp(goal, w)


def _sq_rolled(ut, root, side, point, rot, t=None):
    """(v2, 2026-12-07) the hand rolled on the bar so its length lines up with the forearm coming from the elbow's goal
    (_sq_elbow_goal: under the hand at the grab, then the hold's elbow, out to the side and low) (Sheffield
    brWUtR69PFc 45.0-45.8: elbows stay down and out through the duck; the bar rolls in the palm). Without it the hand's
    turn was fixed and dragged the elbow in front of the chest at the grab, up beside the head mid-duck and round
    into the hold: the "180 through itself"."""
    elbow_w = _sq_elbow_goal(ut, side, point, t)
    axis = (root.to_3x3() @ Vector((1, 0, 0))).normalized()
    want = point - elbow_w                                  # elbow -> hand: the hand's length points on along it
    have = rot @ Vector((0, -1, 0))
    pw = (want - axis * want.dot(axis)).normalized()
    ph = (have - axis * have.dot(axis)).normalized()
    ang = math.atan2(ph.cross(pw).dot(axis), ph.dot(pw))
    return Matrix.Rotation(ang, 3, axis) @ rot


def _sq_hand_torso(side):
    """(torso rig) the hand's turn on the back, in the upper torso's frame (the rep's: palms forward, fingers over)."""
    return S.squat_hand_frame(side)          # (the palm-heel grip's turn, chosen with the elbows back: S.squat_lock_arms)


def _sq_hand_rack(side, turn=None):
    """... and in the rack's frame while the bar is in the J-cups: the same turn as once under the bar (SQ_UNDER)."""
    probe = T(SQ_UNDER) @ FACE
    _, ut = upper_frames(probe, {"Root": rx(SQ_UNDER_LEAN)})
    if S.RIG == "v2" and SQ_RACK_ABS is not None:
        # (v2, 2026-12-06, user on the grab frame "in what way is this realistic": the hands were narrow on the racked bar
        #  with the forearms folded in front of the chest, elbows tucked down like a press. As the approved walk-up does,
        #  the racked bar is gripped palm forward, fingers up over it (squat_turn_frame 0 = SQ_RACK_ABS), forearms
        #  straight up from elbows below the bar; the hands turn into the squat's hold as the bar meets the back)
        probe0 = T(SQ_UNDER) @ FACE
        _, ut0 = upper_frames(probe0, {"Root": rx(0.0)})
        return ut0.to_3x3() @ S.squat_turn_frame(side, SQ_RACK_ABS if turn is None else turn)
    if S.RIG == "v2" and SQ_RACK_TURN:
        # (v2, 2026-12-06: in the J-cups the hand holds the bar SQ_RACK_TURN degrees round from the squat's palm-under
        #  turn (palm more forward, as lifters grip a racked bar); it settles into the squat's hold as the bar meets the
        #  back. Holding the palm-under turn through the duck folded the narrow-gripping arms past their bend: the hands
        #  slid off the bar)
        S.squat_lock_arms()
        return ut.to_3x3() @ S.squat_turn_frame(side, S._SQUAT_LOCK[side + "_turn"] + SQ_RACK_TURN)
    return ut.to_3x3() @ _sq_hand_torso(side)


SQ_HAND_FOLLOWS = os.environ.get("SQ_HAND_FOLLOWS", "1") == "1"
SQ_ELBOW_FIRST = os.environ.get("SQ_ELBOW_FIRST", "1") == "1"
SQ_GOAL_UNDER = os.environ.get("SQ_GOAL_UNDER", "0") == "1"
SQ_ELBOW_GOAL_W = float(os.environ.get("SQ_ELBOW_GOAL_W", "3.0"))
SQ_ELBOW_Z_K = float(os.environ.get("SQ_ELBOW_Z_K", "1.0"))
SQ_TURN_FROM = float(os.environ.get("SQ_TURN_FROM", "1.3"))   # (v2: when the hands start turning from the rack grip)
SQ_PASS_AT = float(os.environ.get("SQ_PASS_AT", "1.62"))
SQ_PASS_TURN = float(os.environ.get("SQ_PASS_TURN", "60"))
SQ_PASS_END = float(os.environ.get("SQ_PASS_END", "1.92"))
SQ_PASS_TURN2 = float(os.environ.get("SQ_PASS_TURN2", "75"))
# (2026-12-06, user: "what frame in that powerlifting competition did the lifter ... do a 360 with its elbow": real
#  lifters (Meet Study 5.1) put both hands on, elbows bent and pulled BACK and up, and duck under; the hand never turns
#  on the bar and the elbows never flip. Off: the racked bar is held with the hold's own turn from the grab on)
SQ_RACK_ABS = float(os.environ["SQ_RACK_ABS"]) if os.environ.get("SQ_RACK_ABS", "off") != "off" else None
SQ_RACK_TURN = float(os.environ.get("SQ_RACK_TURN", "0"))
# (75 on the plain bodies: 59 kg 0.27 -> 0.00 slip, 120 kg -> 0.035, no roll needed; 90 flipped an arm; the max bodies
#  grip wider and hold on with the squat's own turn)


SQUAT = Setup("Squat", SQ_LENGTH, _squat_body)


# ---------------------------------------------------------------- bench
BE = {"grip": 1.9}
BENCH_UNRACK, BENCH_LENGTH = 5.4, 6.9
_wb = S.forward_kinematics(FINAL["Bench"], S.bench_pose(0.6))
BENCH_LOCK_BAR = S.hands_mid(_wb)
# (torso rig, 2026-11-30: the hands hold the bar in the BenchGrip hole, low in the palm, fingers and thumb round it, as
# the rep does) each hand's hole from the bar's centre, and the hand's turn, in the rep's lockout: the set-up grips the
# bar exactly so
BENCH_GRIP_OFF = {}
if S.MODERN:
    BENCH_LOCK_BAR = (S.bench_hole_point(_wb, "Left") + S.bench_hole_point(_wb, "Right")) / 2
    for _s in ("Left", "Right"):
        BENCH_GRIP_OFF[_s] = S.bench_hole_point(_wb, _s) - BENCH_LOCK_BAR
BENCH_ANKLES = {"Left": _wb["LeftFoot"] @ Vector(S.JOINTS["LeftAnkle"][3]),
                "Right": _wb["RightFoot"] @ Vector(S.JOINTS["RightAnkle"][3])}
BENCH_FOOT_ROT = {s: _wb[s + "Foot"].to_3x3().to_4x4() for s in ("Left", "Right")}
BENCH_KNEE = {s: (_wb[s + "LowerLeg"] @ Vector(S.JOINTS[s + "Knee"][3])) for s in ("Left", "Right")}
# The hips: where they sit on the bench's end and stay as the lifter lies back (root part 1.2 above them).
# On the taller rig the head is further from the hips (BENCH_HEAD_UP 1.886, 1.586 on the block rig), so they sit
# SIT_BACK (that 0.30) further toward the bench's end, to lie back with the head passing under the bar as before and
# slide up into place by the same 0.19 (bar into the head 0.13, 0.17 on the block rig). They sit right at the pad's end.
SIT_BACK = S.BENCH_HEAD_UP - 1.586
HIP_SIT = Vector((0, S.BENCH_ROOT_HEIGHT, -3.28 - SIT_BACK))
# Lying down from there leaves the head short of the bar (so it passes under it); then they slide up into place.
LIE_SLIDE = FINAL["Bench"].to_translation().z - (HIP_SIT.z + 1.2)
SIT_FEET_Z = HIP_SIT.z - 0.95 * S.LEG_SCALE      # about a thigh's length in front (longer on the taller rig)


def _lying_root(angle):
    """The root lying back by `angle` degrees about the hips (0 = sitting up, facing away from the rack)."""
    return T(HIP_SIT) @ rx(angle) @ T((0, 1.2, 0))


def _bench_body(t):
    z0 = BENCH_APPROACH_Z
    # Turn round (facing the rack -> facing away), two steps back to the bench's end, sit, lie back.
    yaw = keyed([(0.15, 180.0), (1.15, 0.0)], t)
    stand_z = keyed([(1.15, z0), (2.0, SIT_FEET_Z + 0.08)], t)
    if t < 2.0:
        root = root_at(Vector((0, STAND_Y, stand_z)), yaw)
        pose = {"Neck": rx(keyed([(0.0, -4.0), (1.2, 4.0), (2.0, -6.0)], t))}
    elif t < 2.9:
        # Sitting down: the hips go back and down onto the pad's end, leaning forward, then sit up.
        u = smooth((t - 2.0) / 0.9)
        standing = Vector((0, STAND_Y, SIT_FEET_Z + 0.08))
        sitting = HIP_SIT + Vector((0, 1.2, 0))
        pos = standing.lerp(sitting, u)
        root = root_at(pos, 0.0)
        pose = {"Root": rx(-28.0 * math.sin(math.pi * u)), "Neck": rx(-6.0 + 10 * u)}
    else:
        angle = 90.0 * smooth((t - 2.9) / 1.3)
        # Slide up the bench into place, then an arch through the grip and the unrack, flat again for the rep.
        slide = LIE_SLIDE * smooth((t - 4.1) / 0.4)
        arch = keyed([(4.4, 0.0), (4.9, 9.0), (6.2, 9.0), (6.55, 0.0)], t)
        root = T((0, 0, slide)) @ _lying_root(angle) @ T((0, 0, -0.04 * arch / 6.0))
        pose = {"Root": rx(-arch * 0.4), "Waist": rx(arch),
                # (chin tucked further while the head passes under the bar: 30 left the bar 0.18 into the head, 2026-11-15)
                "Neck": rx(keyed([(2.9, 4.0), (3.3, 45.0), (4.05, 45.0), (4.45, -6.0), (5.0, 0.0)], t))}

    # Feet: turning steps round the root, two steps back, planted in front of the bench as they sit, out to the
    # bench stance lying.
    def spot(side, heading):
        sx = -1 if side == "Left" else 1
        left_dir = ry(heading).to_3x3() @ Vector((-1, 0, 0))
        return Vector((0, ANKLE_Y, z0)) - left_dir * (0.5 * sx)
    left = Steps(spot("Left", 180.0), 180.0, 0.0, [
        (0.15, 0.5, spot("Left", 180.0), spot("Left", 110.0), 180.0, 110.0),
        (0.8, 1.15, spot("Left", 110.0), spot("Left", 0.0), 110.0, 0.0),
        (1.5, 1.95, spot("Left", 0.0), Vector((-0.55, ANKLE_Y, SIT_FEET_Z)), 0.0, 0.0)])
    right = Steps(spot("Right", 180.0), 180.0, 0.0, [
        (0.45, 0.85, spot("Right", 180.0), spot("Right", 40.0), 180.0, 40.0),
        (1.15, 1.55, spot("Right", 40.0), Vector((0.55, ANKLE_Y, SIT_FEET_Z)), 40.0, 0.0)])
    feet = {}
    for side, steps in (("Left", left), ("Right", right)):
        ankle, yaw_f, pitch = steps.at(t)
        rot = foot_rot(yaw_f, side, 0.0, pitch)
        knee = ry(yaw_f) @ Vector((0, 0.35, -1)).normalized()
        if t > 2.9:
            u = smooth((t - 2.9) / 1.5)
            ankle = ankle.lerp(BENCH_ANKLES[side], u) + Vector((0, 0.25 * math.sin(math.pi * u), 0))
            q = rot.to_quaternion().slerp(BENCH_FOOT_ROT[side].to_quaternion(), u)
            rot = q.to_matrix().to_4x4()
            sx = -1 if side == "Left" else 1
            hip_now = Vector((sx * 0.55, HIP_SIT.y, HIP_SIT.z + LIE_SLIDE))
            knee = knee.lerp((BENCH_KNEE[side] - (hip_now + BENCH_ANKLES[side]) / 2).normalized(), u)
        feet[side] = (ankle, rot, knee)

    # Hands: hanging, onto the thighs as they sit, beside the hips lying back, up to the bar, then the unrack.
    _, ut = upper_frames(root, pose)
    lt, _ = upper_frames(root, pose)
    if t < BENCH_UNRACK:
        bar, held = BAR_BENCH, False
    else:
        u = smooth((t - BENCH_UNRACK) / 0.9)
        top = Vector((0, max(BAR_BENCH.y, BENCH_LOCK_BAR.y) + 0.18, BAR_BENCH.z))
        if S.RIG == "v2":
            # (v2, 2026-12-07: 0.18 over the lockout was out of reach for the muscle body's shorter arms: the elbows locked
            #  straight and the hands came 0.15 off the bar. The bar comes out of the cups and over the shoulders at
            #  arm's length, as the hand-off does: its path stays inside the straight arms' reach)
            top = Vector((0, max(BAR_BENCH.y, BENCH_LOCK_BAR.y) + BENCH_TOP_UP_V2,
                          BAR_BENCH.z + (BENCH_LOCK_BAR.z - BAR_BENCH.z) * BENCH_TOP_Z_V2))
        bar = (BAR_BENCH * (1 - u) ** 2 + top * 2 * u * (1 - u) + BENCH_LOCK_BAR * u * u)
        held = True
    left_dir = FINAL["Bench"].to_3x3() @ Vector((-1, 0, 0))
    targets = {}
    for side, sign in (("Left", 1), ("Right", -1)):
        hang = hand_world(ut, side, BENCH_HANG)[0]
        sx = -1 if side == "Left" else 1
        thigh = lt @ Vector(S.JOINTS[side + "Hip"][2])
        # (2026-11-15: a quarter of the way down the thigh the folded forearm sank into the Fat belly, 0.52, as he lay
        #  back: halfway to the knee and a little outside, the elbow stays clear)
        knee_pt = thigh + (feet[side][0] - thigh) * 0.42
        on_thigh = knee_pt + Vector((0, 0.78, 0)) + left_dir * (0.55 * sign)   # (resting ON the thigh, not in it)
        beside = hang + left_dir * (0.35 * sign)    # (a little out from the sides lying back: tight in, 0.25 into Skinny)
        on_bar = bar + left_dir * (BE["grip"] * sign)
        if BENCH_GRIP_OFF:
            # the Grip hole on the bar, the wrist straight; during the reach the aim moves from the hand's centre beside
            # the hips to the hole on the bar as the wrist turns onto it
            inward = left_dir * -sign
            on_grip = bar + BENCH_GRIP_OFF[side]
            if 4.3 <= t < 4.95:
                u = smooth((t - 4.3) / 0.65)
                targets[side] = ("grip", beside.lerp(on_grip, u), inward, u)
                continue
            if t >= 4.95:
                targets[side] = ("grip", on_grip, inward, 1.0)
                continue
        if t < 3.3:
            targets[side] = dict(BENCH_HANG)  # (relaxed arms while he sits: the big hands resting on the thighs dipped
            #                                   their fingers into Skinny's legs, 0.24-0.30; 2026-11-15)
        elif t < 3.9:
            targets[side] = hang.lerp(beside, smooth((t - 3.3) / 0.6))
        elif t < 4.3:
            # (2026-11-15, Studio: this was the plain hanging pose, a jump from `beside` at 3.9 and back at 4.3)
            targets[side] = beside
        elif t < 4.95:
            targets[side] = beside.lerp(on_bar, smooth((t - 4.3) / 0.65))
        else:
            targets[side] = on_bar
    return root, pose, feet, targets, (bar, held)


# (2026-11-15, Studio: lying back and reaching up for the bar, the straight arm ran out of reach at 4.40 s and the solve
#  snapped to a bent arm in one frame, elbow 3 -> 40 deg and the shoulder 17 deg round: 1020 deg/s in the game, the
#  user's "elbows and shoulders doing a full 360" at the bench set-up. 6 deg a step at most: the elbow bends over ~0.4 s.)
# (2026-11-30, the user's "tears and gaps" in the bench shirt: from the J-cups to arms' length (5.6-6.8 s) nothing
#  stopped the straight arms turning about their own length, 130-160 deg against 39 before and 71-78 in the rep's hold,
#  and that crumpled the skin at the front of the shoulders through the shirt and the singlet on every build. The twist
#  is now capped at 72 deg; the arms below it are solved exactly as before.)
# (2026-11-30, the BenchGrip: the bar low in the palm made the unrack turn the arms up to 78 degrees at 72; 64 keeps
#  them at the old ~64 peak, the shirt still whole; what-if: BENCH_TWIST_CAP=...)
BENCH_TWIST_CAP = float(os.environ.get("BENCH_TWIST_CAP", "90.0" if S.RIG == "v2" else "64.0"))
# (v2, 2026-12-07: 64 held the muscle body's shorter arms 0.12 short of the bar while taking it out of the J-cups; at 90
#  they reach it (their twist peaks ~46, inside the old limit))
BENCH_TOP_UP_V2 = float(os.environ.get("BENCH_TOP_UP_V2", "-0.1"))
BENCH_TOP_Z_V2 = float(os.environ.get("BENCH_TOP_Z_V2", "0.5"))
BENCH_REACH_ANGLES = os.environ.get("BENCH_REACH_ANGLES", "1") == "1"
BENCH_REACH = (4.3, 4.95)
BENCH = Setup("Bench", BENCH_LENGTH, _bench_body, blend_s=0.35, arm_step_limit=6.0, twist_cap=BENCH_TWIST_CAP)


# ---------------------------------------------------------------- deadlift
DL_BOTTOM = S._solve_deadlift_bottom()[0]
DL_LENGTH = 3.3
DL_HANG_OUT = 4.0                  # the hanging arms' raise out from the sides before the reach (degrees)


def _deadlift_body(t):
    final = FINAL["Deadlift"]
    # Set the feet (toes turn out), stand tall and breathe, hinge down to the bar, set.
    u = smooth((t - 1.4) / 1.0)
    torso, thigh, shin = (lerp(0.0, DL_BOTTOM[i], u) for i in range(3))
    tall = 4.0 * math.sin(math.pi * max(0.0, min(1.0, (t - 0.95) / 0.6)))
    # (torso rig) the two foot-setting steps also step in under the bar (S.deadlift_forward), the body following
    # half a step at a time, so the set-up starts where the walk-in ends and the feet never slide
    fwd = S.deadlift_forward()
    stepped = {s: smooth((t - (0.2 if s == "Left" else 0.55)) / 0.3) for s in ("Left", "Right")}
    body = S._deadlift_body(torso + tall, thigh, shin, forward=fwd * (stepped["Left"] + stepped["Right"]) / 2)
    pose = {k: v for k, v in body.items() if k in ("Root", "Neck", "Waist")}
    pose["Neck"] = pose.get("Neck", I4) @ rx(keyed([(0.0, -10.0), (0.9, -14.0), (1.2, 8.0), (1.6, 0.0)], t))
    root = final
    feet = {}
    planted = S._deadlift_body(torso + tall, thigh, shin, forward=0.0)
    for side in ("Left", "Right"):
        sx = -1 if side == "Left" else 1
        w = S.forward_kinematics(root, planted)
        ankle = w[side + "Foot"] @ Vector(S.JOINTS[side + "Ankle"][3])
        ankle = ankle + root.to_3x3() @ Vector((0, 0, -fwd * stepped[side]))
        toes_now = keyed([(0.2 if side == "Left" else 0.55, 0.0), (0.5 if side == "Left" else 0.85, S.DEADLIFT_TOES_OUT)], t)
        step_u = (t - (0.2 if side == "Left" else 0.55)) / 0.3
        pitch = 5.0 * math.sin(math.pi * step_u) if 0 < step_u < 1 else 0.0
        lift = 0.12 * math.sin(math.pi * step_u) if 0 < step_u < 1 else 0.0
        rot = foot_rot(180.0, side, toes_now, pitch)
        knee = ry(180.0) @ ry(-sx * S.DEADLIFT_TOES_OUT) @ Vector((0, 0, -1))
        feet[side] = (ankle + Vector((0, lift, 0)), rot, knee)
    _, ut = upper_frames(root, pose)
    targets = {}
    # (2026-11-16, clothes count as the body, rule 17: hanging straight down, the open left hand sank 0.08 into Skinny's
    #  loose singlet shorts while he stood tall; DL_HANG_OUT degrees out from the sides keeps the hands on the outside)
    hanging = {"raise": DL_HANG_OUT + S.DL_ARM_OUT_BODY, "swing": -(torso + tall), "twist": 0.0, "elbow": 0.0}   # (+ a thick v2 body's wider arms)
    for side, sign, at in (("Right", -1, 2.45), ("Left", 1, 2.65)):
        grip = DL_BAR + Vector((1.5 * sign, 0, 0))
        hang = hand_world(ut, side, hanging)[0]
        v = smooth((t - (at - 0.45)) / 0.45)
        if S.MODERN:
            # (torso rig) the MIXED GRIP: the hand turns as it reaches (left palm forward, right palm back) and goes
            # where the bar lands in its fingers (S.grip_point), not with its centre on the bar
            grip = grip - _dl_grip_offsets()[side]
            if S.RIG == "v2":
                # (v2, 2026-12-06) exactly where the rep's set has this hand: the class-sized floor bar and the rep's own
                # grip (its hands land at +-1.64-1.70 on the 120 kg body, not the 1.5 here), so the set-up meets the rep
                # with the hand already on the bar (it was 0.09-0.2 off, then slid onto it in the last 0.5 s)
                grip = _dl_rep_hand(side)
            pose.update({side + "Wrist": S.mixed_grip_wrists(max(0.0, v))[side + "Wrist"]})
        targets[side] = dict(hanging) if v <= 0 else hang.lerp(grip, v)
    return root, pose, feet, targets, (DL_BAR, False)


_DL_GRIP = {}


def _dl_grip_offsets():
    """Grip hole minus hand centre (rack-local) for each hand in the rep's starting pose (the set position)."""
    if not _DL_GRIP:
        w = S.forward_kinematics(FINAL["Deadlift"], REP_POSE["Deadlift"](REP_AT["Deadlift"]))
        for side in ("Left", "Right"):
            _DL_GRIP[side] = S.grip_point(w, side) - w[side + "Hand"].to_translation()
    return _DL_GRIP


def _dl_rep_hand(side):
    """(v2) this hand's centre (rack-local) in the rep's starting pose (the set position)."""
    w = S.forward_kinematics(FINAL["Deadlift"], REP_POSE["Deadlift"](REP_AT["Deadlift"]))
    return w[side + "Hand"].to_translation()


DEADLIFT = Setup("Deadlift", DL_LENGTH, _deadlift_body, blend_s=0.5)

SETUPS = {"Squat": SQUAT, "Bench": BENCH, "Deadlift": DEADLIFT}
# When the bar leaves its rest and is in the hands (the server tells every client then: MeetBarHeld).
BAR_HELD_AT = {"Squat": SQ_UNRACK, "Bench": BENCH_UNRACK, "Deadlift": DL_LENGTH}


# ---------------------------------------------------------------- checks
def _bar_inside(world, part, bar):
    """How deep the bar's line (along x, at `bar`'s height and z) goes into `part`'s box, or 0."""
    sx, sy, sz = S.SIZES[part]
    inv = world[part].inverted()
    deepest = 0.0
    for i in range(41):
        p = inv @ Vector((-2.0 + i * 0.1, bar.y, bar.z))
        depth = min(sx / 2 + 0.07 - abs(p.x), sy / 2 + 0.07 - abs(p.y), sz / 2 + 0.07 - abs(p.z))
        deepest = max(deepest, depth)
    return deepest


def checks():
    lines = []
    for name, setup in SETUPS.items():
        lowest, bar_in, bar_jump, prev, bar_in_at = 9.0, 0.0, 0.0, None, "-"
        t = 0.0
        while t <= setup.length + 1e-6:
            w = setup.world(t)
            for part in ("LeftFoot", "RightFoot", "LeftHand", "RightHand", "LowerTorso"):
                sx, sy, sz = S.SIZES[part]
                ys = [(w[part] @ Vector((x * sx / 2, y * sy / 2, z * sz / 2))).y
                      for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)]
                lowest = min(lowest, min(ys))
            bar, held = setup.bar_at(t)
            if bar is not None and not held:
                for part in ("Head", "UpperTorso", "LowerTorso"):
                    depth = _bar_inside(w, part, bar)
                    if depth > bar_in:
                        bar_in, bar_in_at = depth, "%s at %.2f" % (part, t)
            if prev is not None and bar is not None and prev is not None:
                bar_jump = max(bar_jump, (bar - prev).length)
            prev = bar
            t += 0.05
        if name == "Squat" and os.environ.get("SQ_DEBUG_HEAD"):
            # (debug) as the head passes the bar: how high the head's top and middle are above the bar's centre
            best = None
            tt = 1.0
            while tt <= 2.8:
                w = setup.world(tt)
                bar, held = setup.bar_at(tt)
                if bar is not None and not held:
                    hc = w["Head"].to_translation()
                    sx, sy, sz = S.SIZES["Head"]
                    top = max((w["Head"] @ Vector((x * sx / 2, y * sy / 2, z * sz / 2))).y
                              for x in (-1, 1) for y in (-1, 1) for z in (-1, 1))
                    gap = abs(hc.z - bar.z)
                    if best is None or gap < best[0]:
                        best = (gap, tt, top - bar.y, hc.y - bar.y, sy)
                tt += 0.025
            print("HEADPASS t %.2f head top above bar %.2f, head middle above bar %.2f (head %.2f tall)" % best[1:])
        rep = S.forward_kinematics(FINAL[name], REP_POSE[name](REP_AT[name]))
        end = setup.world(setup.length)
        seam = max((rep[p].to_translation() - end[p].to_translation()).length for p in rep)
        lines.append(f"Setup_{name}: {setup.length} s, worst hand miss {setup.worst:.3f}, lowest {lowest:.2f}, "
                     f"bar into the body {bar_in:.2f} ({bar_in_at}), biggest bar move in 0.05 s {bar_jump:.2f}, "
                     f"seam with the rep {seam:.3f}, bar held from {BAR_HELD_AT[name]} s")
    return lines


# ---------------------------------------------------------------- previews (each setup at its rack, with the bar)
def previews(folder):
    import bpy
    os.makedirs(folder, exist_ok=True)
    for name, setup in SETUPS.items():
        bpy.ops.wm.read_homefile(use_empty=True)
        scene = bpy.context.scene
        scene.render.engine = "BLENDER_WORKBENCH"
        scene.display.shading.light = "STUDIO"
        scene.display.shading.color_type = "MATERIAL"
        world = bpy.data.worlds.new("World")
        world.color = (0.75, 0.77, 0.8)
        scene.world = world
        # The rack as collection instances (as station_animations.preview_all shows it): the J-cups on their own, at
        # the bench hole for the bench; the bench only at the bench; no rack for the deadlift (the meet takes it away).
        with bpy.data.libraries.load(os.path.join(S.ROOT_DIR, "art", "blender", "ComboRack_01.blend"), link=True) as (src, dst):
            dst.objects = list(src.objects)
        groups = {"Frame": bpy.data.collections.new("Rack_Frame"), "JCups": bpy.data.collections.new("Rack_JCups"),
                  "Bench": bpy.data.collections.new("Rack_Bench")}
        for o in dst.objects:
            if o is None:
                continue
            key = "Bench" if o.name.startswith("Bench_") else "JCups" if o.name.startswith("JCup") else "Frame"
            groups[key].objects.link(o)
        shown = [] if name == "Deadlift" else ["Frame", "JCups"] + (["Bench"] if name == "Bench" else [])
        for key in shown:
            inst = bpy.data.objects.new("Rack_" + key, None)
            inst.instance_type = "COLLECTION"
            inst.instance_collection = groups[key]
            if key == "JCups" and name == "Bench":
                inst.matrix_world = Matrix.Translation((0, 0, -0.35 + (BAR_BENCH.y - 3.14)))
            elif key == "JCups":
                # (the taller lifters' squat cups sit higher than in the .blend, as the game moves them)
                inst.matrix_world = Matrix.Translation((0, 0, BAR_SQUAT.y - 3.665))
            scene.collection.objects.link(inst)
        with bpy.data.libraries.load(os.path.join(S.ROOT_DIR, "art", "blender", "Barbell_01.blend"), link=True) as (src, dst):
            dst.objects = list(src.objects)
        kit = {o.name: o for o in dst.objects if o is not None}
        bar = bpy.data.objects.new("Bar", None)
        scene.collection.objects.link(bar)
        for piece_name in ("Bar_Shaft", "Bar_Sleeves"):
            c = bpy.data.objects.new(piece_name, kit[piece_name].data)
            c.parent = bar
            scene.collection.objects.link(c)
        for side in ((1, -1) if os.environ.get("SETUP_VIEW") != "side" else ()):
            x = 3.31
            for n in S.DISPLAY_LOAD:
                w = kit[n].dimensions.x
                c = bpy.data.objects.new(n, kit[n].data)
                m = Matrix.Translation((side * (x + w / 2), 0, kit[n].location.z))
                if side < 0:
                    m = m @ Matrix.Scale(-1, 4, (1, 0, 0))
                c.parent = bar
                c.matrix_basis = m
                scene.collection.objects.link(c)
                x += w
        objs = E._figure(bpy, name, E.COLOURS[1])
        frames = int(setup.length * 30)
        for f in range(0, frames + 1):
            t = f / 30
            w = setup.world(t)
            for part, o in objs.items():
                o.matrix_world = S.TO_BLENDER @ w[part]
                o.keyframe_insert("location", frame=f + 1)
                o.keyframe_insert("rotation_quaternion", frame=f + 1)
            centre, _ = setup.bar_at(t)
            bar.matrix_world = S.TO_BLENDER @ T(centre) @ S.TO_BLENDER.inverted()
            bar.keyframe_insert("location", frame=f + 1)
            bar.keyframe_insert("rotation_euler", frame=f + 1)
        # From the lifter's right, a little behind: Blender (x, y, z) = rack-local (-x, z, y).
        centre_z, offset, width = {"Squat": (-0.8, (15.0, -5.0, 4.0), 10.0), "Bench": (-2.4, (15.0, -4.0, 6.0), 12.0),
                                   "Deadlift": (-4.4, (13.0, -7.0, 4.0), 12.0)}[name]
        target = Vector((0.0, centre_z, 2.2 + 2 * (STAND_Y - 3.0) if name != "Bench" else 1.8))
        if os.environ.get("SETUP_VIEW") == "side":
            # Straight from the lifter's right (for checking where the body goes past the bar).
            offset = (18.0, 0.0, 0.6)
        E._camera(bpy, scene, target + Vector(offset), target, width)
        scene.frame_start, scene.frame_end = 1, frames
        scene.render.resolution_x, scene.render.resolution_y = 720, 480
        if E._video_settings(scene, os.path.join(folder, f"Setup_{name}_frames")):
            bpy.ops.render.render(animation=True)


if __name__ == "__main__":
    for line in checks():
        print("CHECK", line)
    for name, setup in SETUPS.items():
        print("EXPORTED", E.export(f"Setup_{name}", setup.length, setup.pose, False, 2, 0.05))
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if argv:
        previews(argv[0])
    print("DONE")
