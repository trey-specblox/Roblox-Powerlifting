# Station rep animations (GAME_DESIGN.md §34.12 decision 15: slow repeating reps).
#
# One source for each animation: joint rotations over time, defined below in
# Roblox's own R15 coordinates. This script
#   - builds a preview R15 rig in Blender (the exact Roblox block rig measured
#     from art/animations/R15_BlockRig.rbxmx) and keyframes it, with the station
#     rack and a loaded bar for context;
#   - writes each animation as a Roblox KeyframeSequence (.rbxmx) to
#     art/animations/, ready for Studio: Insert from File -> right-click ->
#     Save to Roblox (publishes it as an Animation asset).
#
# Roblox space: +Y up, the character faces -Z, its Left side is -X. A joint
# moves its child part as  child = parent * C0 * Transform * C1:Inverse(),
# where C0/C1 are the joint's rig attachments (positions only on this rig) and
# Transform is what an animation Pose sets. Rotations here are about X (bend
# forward/back) and Z (raise sideways); see the angle notes per animation.
#
# Blender preview space: Blender = (-X, Z, Y) of Roblox (the project's FBX
# mapping, so the rack's open front is -Y in Blender and -Z in Roblox).
#
# Run inside Blender (bpy + mathutils). preview("Squat") / export("Squat").
import math, os
from mathutils import Matrix, Quaternion, Vector

ROOT_DIR = r"D:\Powerlifting Roblox"
OUT_DIR = os.environ.get("ANIM_OUT_DIR") or os.path.join(ROOT_DIR, "art", "animations")   # (env: a scratch folder)
FPS = 30
SAMPLE_STEP = 0.1          # seconds between written keyframes

# ---------------------------------------------------------------- R15 block rig (measured)
# Part sizes (studs) from R15_BlockRig.rbxmx (Rig Builder, R15 Block, 2026-10-19).
SIZES = {
    "HumanoidRootPart": (2, 2, 1), "LowerTorso": (2, 0.4, 1), "UpperTorso": (2, 1.6, 1),
    "Head": (1.196, 1.203, 1.198),
    "LeftUpperArm": (1, 1.169, 1), "LeftLowerArm": (1, 1.052, 1), "LeftHand": (1, 0.3, 1),
    "RightUpperArm": (1, 1.169, 1), "RightLowerArm": (1, 1.052, 1), "RightHand": (1, 0.3, 1),
    "LeftUpperLeg": (1, 1.217, 1), "LeftLowerLeg": (1, 1.193, 1), "LeftFoot": (1, 0.3, 1),
    "RightUpperLeg": (1, 1.217, 1), "RightLowerLeg": (1, 1.193, 1), "RightFoot": (1, 0.3, 1),
}
# joint: (parent, child, attachment position in parent (C0), in child (C1))
JOINTS = {
    "Root": ("HumanoidRootPart", "LowerTorso", (0, -1, 0), (0, -0.2, 0)),
    "Waist": ("LowerTorso", "UpperTorso", (0, 0.2, 0), (0, -0.8, 0)),
    "Neck": ("UpperTorso", "Head", (0, 0.8, 0), (0, -0.586, 0)),
    "LeftShoulder": ("UpperTorso", "LeftUpperArm", (-1, 0.563, 0), (0.5, 0.3943, 0)),
    "LeftElbow": ("LeftUpperArm", "LeftLowerArm", (0, -0.3341, 0), (0, 0.2587, 0)),
    "LeftWrist": ("LeftLowerArm", "LeftHand", (0, -0.5009, 0), (0, 0.125, 0)),
    "RightShoulder": ("UpperTorso", "RightUpperArm", (1, 0.563, 0), (-0.5, 0.3943, 0)),
    "RightElbow": ("RightUpperArm", "RightLowerArm", (0, -0.3342, 0), (0, 0.2586, 0)),
    "RightWrist": ("RightLowerArm", "RightHand", (0, -0.5009, 0), (0, 0.125, 0)),
    "LeftHip": ("LowerTorso", "LeftUpperLeg", (-0.5, -0.2, 0), (0, 0.4208, 0)),
    "LeftKnee": ("LeftUpperLeg", "LeftLowerLeg", (0, -0.4011, 0), (0, 0.379, 0)),
    "LeftAnkle": ("LeftLowerLeg", "LeftFoot", (0, -0.5472, 0), (0, 0.1019, 0)),
    "RightHip": ("LowerTorso", "RightUpperLeg", (0.5, -0.2, 0), (0, 0.4208, 0)),
    "RightKnee": ("RightUpperLeg", "RightLowerLeg", (0, -0.4009, 0), (0, 0.3792, 0)),
    "RightAnkle": ("RightLowerLeg", "RightFoot", (0, -0.5472, 0), (0, 0.1019, 0)),
}
# ---------------------------------------------------------------- the cartoon rig (lifter_heights.py)
# The cartoon lifters are taller than the block rig. lifter_heights.py holds the skeleton tables, chosen with the
# environment variable LIFTER_RIG: "torso" (DEFAULT, approved 2026-11-13: legs x1.0, torso x1.35, arms x1.2, HipHeight
# 2.0), "taller" (2026-11-12: legs x1.2286, torso and arms x1.15, HipHeight 2.4) or "block" (the measured block rig).
# Head, hands and feet are never stretched. Every animation is re-made on the chosen rig: each joint offset along a
# part's length is stretched by that part's factor. BLOCK_JOINTS keeps the measured block rig (the live game's bodies
# until the cartoon bodies go live).
_LH = {"__name__": "lifter_heights"}
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals()
                       else os.path.join(ROOT_DIR, "art", "scripts"), "lifter_heights.py")).read(), _LH)
BLOCK_JOINTS = dict(JOINTS)
BLOCK_SIZES = dict(SIZES)
_STRETCH = {"HumanoidRootPart": 1.0, "LowerTorso": _LH["TORSO"], "UpperTorso": _LH["TORSO"], "Head": 1.0,
            "UpperArm": _LH["ARM"], "LowerArm": _LH["ARM"], "Hand": 1.0,
            "UpperLeg": _LH["THIGH"], "LowerLeg": _LH["SHIN"], "Foot": 1.0}   # (knee 1.00 since 2026-11-16)


def _stretch_of(part):
    return _STRETCH.get(part.replace("Left", "").replace("Right", ""), 1.0)


RIG = _LH["RIG"]                   # "torso" (default), "taller" or "block"
TALLER = RIG != "block"            # (any stretched cartoon rig, not only the "taller" table)
# The approved lift / contact methods (2026-11-13 on) were written for the torso table; the live muscle body's v2
# skeleton (2026-12-06) uses the same methods, re-solved for its lengths.
MODERN = RIG in ("torso", "v2")
if TALLER:
    JOINTS = {name: (parent, child, (c0[0], c0[1] * _stretch_of(parent), c0[2]), (c1[0], c1[1] * _stretch_of(child), c1[2]))
              for name, (parent, child, c0, c1) in BLOCK_JOINTS.items()}
    SIZES = {part: (x, y * _stretch_of(part), zz) for part, (x, y, zz) in BLOCK_SIZES.items()}

if RIG == "v2":
    # The live muscle body's own arms (MuscleBody MBD2 joints, 2026-12-06), not the stretched block arm: shoulder joints at
    # x +-0.80 (block 1.0), elbow +-1.02, wrist +-1.242 (the arms hang in a slight A from narrower shoulders; upper arm
    # 0.865, forearm 0.874 long). The parts still rest unturned, so a Transform here moves each part exactly as in the
    # game and the hands land where this script puts them. Heights are the table's (shoulder 4.327, elbow 3.49).
    _h = _LH["CLASS_HEIGHT"]
    for _side, _s in (("Left", -1), ("Right", 1)):
        _p, _c, _c0, _c1 = JOINTS[_side + "Shoulder"]
        JOINTS[_side + "Shoulder"] = (_p, _c, (_s * 0.80, _c0[1], 0), (-_s * 0.11, 0.4185 * _h, 0))
        _p, _c, _c0, _c1 = JOINTS[_side + "Elbow"]
        JOINTS[_side + "Elbow"] = (_p, _c, (_s * 0.11, -0.4185 * _h, 0), (-_s * 0.111, 0.4225 * _h, 0))
        _p, _c, _c0, _c1 = JOINTS[_side + "Wrist"]
        JOINTS[_side + "Wrist"] = (_p, _c, (_s * 0.111, -0.4225 * _h, 0), (_c1[0], _c1[1] * _h, _c1[2]))
    SIZES.update({_side + _part: (0.6, _len * _h, 0.6) for _side in ("Left", "Right")
                  for _part, _len in (("UpperArm", 0.865), ("LowerArm", 0.874))})
    # THE FAT BODY (user 2026-12-08 / 09, GAME_DESIGN 38.2: an untrained heavy lifter is fat, not small; MuscleBody.luau
    # fatAmount = thickness of the class x (1 - average lift level), art/scripts/make_body_fat_01.py). FAT_V2 is that
    # amount for the body being solved: 0 for every trained ("max") set and for 53 / 59 kg, 0.39 for the untrained 83 kg,
    # 1 for the untrained 120 kg. Its arms hang wider: at full fat the shoulder joints sit 0.015 and the elbows and
    # wrists 0.14 further out (59 kg space, x the class width below; MuscleBodyDataFat's joints), so the upper arm's
    # line from shoulder to elbow leans 0.125 further out and everything below it moves with it. Solved without this,
    # the fat 120 kg body's hands slid 0.12 along the bench bar through the rep (Studio, 2026-12-09).
    FAT_V2 = _LH["CLASS_THICK"] * (1.0 - max(0.0, min(1.0, float(os.environ.get("LIFTER_STATS", "0") or 0))))
    if os.environ.get("FAT_V2_OFF") == "1":
        FAT_V2 = 0.0
    for _side, _s in (("Left", -1), ("Right", 1)):
        _p, _c, _c0, _c1 = JOINTS[_side + "Shoulder"]
        JOINTS[_side + "Shoulder"] = (_p, _c, (_c0[0] + _s * 0.015 * FAT_V2, _c0[1], _c0[2]), _c1)
        _p, _c, _c0, _c1 = JOINTS[_side + "Elbow"]
        JOINTS[_side + "Elbow"] = (_p, _c, (_c0[0] + _s * 0.125 * FAT_V2, _c0[1], _c0[2]), _c1)
    # A weight class (GAME_DESIGN §38.2, LIFTER_CLASS): every sideways and front-back offset x CLASS_WIDTH (the body is
    # the 59 kg one scaled x width across, x height up), and the hand, foot and head heights x CLASS_HEIGHT.
    _w = _LH["CLASS_WIDTH"]
    for _n, (_p, _c, _c0, _c1) in list(JOINTS.items()):
        _y0 = _c0[1] * (_h if _p in ("Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot", "HumanoidRootPart") and _n != "Root" else 1)
        _y1 = _c1[1] * (_h if _c in ("Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot") else 1)
        JOINTS[_n] = (_p, _c, (_c0[0] * _w, _y0, _c0[2] * _w), (_c1[0] * _w, _y1, _c1[2] * _w))
    SIZES = {_part: (_x * _w, _y * (_h if _part in ("Head", "LeftHand", "RightHand", "LeftFoot", "RightFoot") else 1),
                     _z * _w) if _part != "HumanoidRootPart" else (_x, _y, _z)
             for _part, (_x, _y, _z) in SIZES.items()}
CHILD_JOINT = {child: name for name, (parent, child, c0, c1) in JOINTS.items()}
ORDER = ["LowerTorso", "UpperTorso", "Head", "LeftUpperArm", "LeftLowerArm", "LeftHand",
         "RightUpperArm", "RightLowerArm", "RightHand", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot",
         "RightUpperLeg", "RightLowerLeg", "RightFoot"]
HRP_STAND_Y = _LH["HRP_STAND_Y"] if TALLER else 3.0          # HipHeight (2.0 torso, 2.4 taller, 2 block) + half the root part
# Roblox scales an animation's root translation by Humanoid.HipHeight / AuthoredHipHeight, so every exporter writes the
# hip height of the rig it was made on (2.0 torso, 2.4 taller, 2 block; ClothesConfig.HipHeight).
AUTHORED_HIP_HEIGHT = _LH["HIP_HEIGHT"] if TALLER else 2.0
LEG_SCALE = _LH["LEG"] if TALLER else 1.0                    # lengths along the legs (a step, a crouch, a jump)
TORSO_SCALE = _LH["TORSO"] if TALLER else 1.0                # lengths along the torso
ARM_SCALE = _LH["ARM"] if TALLER else 1.0                    # lengths along the arms (x1.2 torso, x1.15 taller)


def _straight_arm_reach(joints):
    """Shoulder joint to the hand's centre with the arm straight (the joints sit 0.5 to the side of the arm's line)."""
    down = (joints["LeftShoulder"][3][1] - joints["LeftElbow"][2][1] + joints["LeftElbow"][3][1]
            - joints["LeftWrist"][2][1] + joints["LeftWrist"][3][1])
    return math.hypot(down, joints["LeftShoulder"][3][0])


# How much further a straight arm reaches (1.170 torso, 1.127 taller: the hands and the shoulder's side offset are not
# stretched).
# Hand targets held out at arm's length are moved out from the shoulder by this, so they stay just within reach.
ARM_REACH_SCALE = _straight_arm_reach(JOINTS) / _straight_arm_reach(BLOCK_JOINTS)


def up_floor(height_from_floor):
    """A height above the floor on the BLOCK rig's body (a knee, the hips) to the same place on this rig's body."""
    return _LH["z"](height_from_floor) if TALLER else height_from_floor


def up_body(y_from_block_root):
    """A height written relative to the BLOCK rig's standing root (3.0 above the floor) on the body (a shoulder, the
    chest), moved to the same place on this rig's body."""
    return (_LH["z"](y_from_block_root + 3.0) - HRP_STAND_Y) if TALLER else y_from_block_root


def reach(length):
    """A distance along the arms (straight-arm reach) on this rig."""
    return length * ARM_SCALE


BLOCK_SHOULDER = Vector((-1.0, 0.763, 0.0))            # the left shoulder joint, block rig, root part's frame


def within_arm(target_block, target_now, shoulder_block=BLOCK_SHOULDER, shoulder_now=None):
    """A hand ON THE BODY (the belt, the hips, a thigh, the chest): target_now is the block rig's target_block moved
    with the body (up_body). On the torso rig the arms grow less than the torso (x1.2 vs x1.35), so a hand low on the
    body can end up out of reach (the arm locks straight and the hand misses). Then the point rises toward the
    shoulder just enough that the arm reaches it no straighter than on the block rig (its distance from the shoulder
    grows only by ARM_REACH_SCALE): the same bend of the arm, a little higher on the body. Anywhere the arm reaches,
    and on rigs whose arms grow with the torso (taller, block), target_now is kept. Distances are from the nearer
    shoulder (|x|), so it works for either hand. Same frame for all four points."""
    if not TALLER or ARM_SCALE >= TORSO_SCALE:
        return target_now
    if shoulder_now is None:
        shoulder_now = Vector((shoulder_block[0], up_body(shoulder_block[1]), shoulder_block[2]))

    def offset(t, s):
        return Vector((abs(t[0]) - abs(s[0]), t[1] - s[1], t[2] - s[2]))
    allowed = offset(target_block, shoulder_block).length * ARM_REACH_SCALE
    if offset(target_now, shoulder_now).length <= allowed:
        return target_now
    o = offset(target_now, shoulder_now)
    rise = math.sqrt(max(0.0, allowed * allowed - o.x * o.x - o.z * o.z))
    y = shoulder_now[1] - rise if target_now[1] < shoulder_now[1] else shoulder_now[1] + rise
    return type(target_now)((target_now[0], y, target_now[2]))


# The belt on the new bodies (gear v4, approved 2026-11-13): round the navel, a third of the way from the hips to the
# shoulder joint (2.79 above the floor on the torso rig), in the root part's frame. The block rig's belt hands were
# written lower (2.25-2.45, its waist), so moved with the body they would land below the belt.
BELT_NAVEL_Y = (_LH["NEW_HIPS"] + (_LH["z"](3.763) - _LH["NEW_HIPS"]) / 3.0) - HRP_STAND_Y


def on_belt(x, y, z, belt_ref):
    """A hand on the lifter's belt, written on the block rig (root part's frame) for a move whose own belt key is at
    belt_ref. On the torso rig the hand goes to the navel belt (BELT_NAVEL_Y), keeping its offset from belt_ref
    (stretched with the torso: a tug a little lower), within the arm's reach. Other rigs: hand_on_body, as before."""
    if not MODERN:
        return hand_on_body(x, y, z)
    return within_arm(Vector((x, y, z)), Vector((x, BELT_NAVEL_Y + (y - belt_ref) * TORSO_SCALE, z)))


def hand_on_body(x, y, z):
    """A hand target on the body, written on the block rig in the root part's frame: its height follows the body
    (up_body), kept within the arm's reach (within_arm)."""
    return within_arm(Vector((x, y, z)), Vector((x, up_body(y), z)))

def rx(deg):
    return Matrix.Rotation(math.radians(deg), 4, "X")

def rz(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Z")

def T(v):
    return Matrix.Translation(Vector(v))

def forward_kinematics(hrp, transforms):
    """World matrix of every part (Roblox space) for a root matrix and {joint: Transform}."""
    world = {"HumanoidRootPart": hrp}
    for part in ORDER:
        joint = CHILD_JOINT[part]
        parent, child, c0, c1 = JOINTS[joint]
        world[part] = world[parent] @ T(c0) @ transforms.get(joint, Matrix.Identity(4)) @ T(c1).inverted()
    return world

def ankle_points(world):
    return [world[f] @ Vector(JOINTS[j][3]) for f, j in (("LeftFoot", "LeftAnkle"), ("RightFoot", "RightAnkle"))]

STAND_ANKLES = ankle_points(forward_kinematics(T((0, HRP_STAND_Y, 0)), {}))

def plant_feet(transforms):
    """Adds the Root translation that keeps both ankles where they are when standing."""
    world = forward_kinematics(T((0, HRP_STAND_Y, 0)), transforms)
    now = ankle_points(world)
    shift = sum(((a - b) for a, b in zip(STAND_ANKLES, now)), Vector((0, 0, 0))) / 2
    out = dict(transforms)
    out["Root"] = T(shift) @ transforms.get("Root", Matrix.Identity(4))
    return out

def ry(deg):
    return Matrix.Rotation(math.radians(deg), 4, "Y")

def arms(a):
    """Both arms, mirrored. raise: upper arm out sideways; swing: forward (+) / back (-);
    twist: about the upper arm; elbow: hinge, forearm folds forward/up (+)."""
    return {
        "LeftShoulder": rz(-a["raise"]) @ rx(a["swing"]) @ ry(a["twist"]),
        "RightShoulder": rz(a["raise"]) @ rx(a["swing"]) @ ry(-a["twist"]),
        "LeftElbow": rx(a["elbow"]), "RightElbow": rx(a["elbow"]),
    }

def smooth(u):
    u = max(0.0, min(1.0, u))
    return u * u * (3 - 2 * u)

def blend(a, b, u):
    return a + (b - a) * u

# ---------------------------------------------------------------- animations
# Each animation: length (s), and pose(t) -> {joint: Transform}.

SQUAT_LENGTH = 6.0
# Phases (s): stand, descend, pause at the bottom, stand up, rest.
SQUAT_PHASES = (0.6, 1.9, 2.1, 3.1)
# Absolute segment angles about X, standing -> bottom (degrees).
# Torso: negative = leans forward. Thigh: positive = knee forward/up (90 = parallel).
# Shin: negative = knee travels forward over the toes. The foot stays flat.
# User review 2026-10-19: torso more upright (was -42), wider stance, toes out.
SQUAT_TORSO = (0.0, -30.0)
SQUAT_THIGH = (0.0, 98.0)
SQUAT_SHIN = (0.0, -36.0)
# Stance: each leg out sideways (degrees, ankles ~0.85 studs from the centre
# instead of 0.5) and turned out; knees bend the way the toes point.
SQUAT_STANCE_OUT, SQUAT_TOES_OUT = 11.0, 25.0
# Arms hold the bar on the upper back the whole time (relative to the torso).
# Solved in Blender (2026-10-19) so the hands sit on the bar at x = +-1.55 with
# the elbows below and behind it: shoulder raise / swing / twist and a hinge
# elbow (see arm()).
SQUAT_ARM = {"raise": 8.0, "swing": 0.0, "twist": 98.0, "elbow": 136.0}
# On the taller rig the arms are re-solved (squat_arm()) to put the hands at the same place on the upper back: the
# block rig's hand (x 1.55) at the bar's height on the back, a little behind the torso's centre.
SQUAT_HAND = Vector((-1.55, up_body(0.65), 0.3))
_SQUAT_ARM = None


SQUAT_ARM_RESOLVE = False   # (re-solving folded the longer arms to the elbow's limit: the approved angles look right)


def squat_arm():
    global _SQUAT_ARM
    if MODERN:
        squat_lock_arms()                  # (torso rig: the arms that lock the hands onto the placed bar, mirrored)
        return dict(_SQUAT_LOCK["Left_angles"])
    if not TALLER or not SQUAT_ARM_RESOLVE:
        return SQUAT_ARM
    if _SQUAT_ARM is None:
        body = {"Root": rx(0.0), "Neck": rx(0.0)}
        body.update(legs(0.0, 0.0, 0.0, SQUAT_STANCE_OUT, SQUAT_TOES_OUT))

        def behind(w, a):
            elbow = joint_point(w, "LeftElbow")
            hand = w["LeftHand"].to_translation()
            # elbows below and behind the bar, and as close as it can stay to the approved block pose (user review
            # 2026-10-19): left free, the solver folded the elbow to its limit and turned the arm in.
            return (max(0.0, elbow.y - hand.y + 0.4) + max(0.0, hand.z - elbow.z)
                    + 0.004 * sum(abs(a[k] - SQUAT_ARM[k]) for k in ARM_KEYS))
        _SQUAT_ARM = solve_arms(body, SQUAT_HAND, SQUAT_ARM, behind, 5.0)[0]
    return _SQUAT_ARM

def squat_depth(t):
    a, b, c, d = SQUAT_PHASES
    if t < a or t >= d:
        return 0.0
    if t < b:
        return smooth((t - a) / (b - a))
    if t < c:
        return 1.0
    return 1.0 - smooth((t - c) / (d - c))

def legs(torso, thigh, shin, stance_out, toes_out, lying=False, leg_twist=None):
    """Both legs from absolute angles (see SQUAT_*), mirrored, feet flat and turned out.
    The leg is first set out sideways and turned (leg_twist, default toes_out), then
    bends in that turned plane.
    lying: the body lies face up (root frame turned by rx(90)), so 'flat on the floor'
    means the sole faces the root's +Z and the toes point down the body."""
    root = rx(torso)
    twist = toes_out if leg_twist is None else leg_twist
    pose = {}
    for side, sx in (("Left", -1), ("Right", 1)):
        turned = rz(sx * stance_out) @ ry(-sx * twist)
        thigh_world = turned @ rx(thigh)
        knee = rx(shin - thigh)
        foot_world = rz(sx * toes_out) @ rx(-90) if lying else ry(-sx * toes_out)
        pose[side + "Hip"] = root.inverted() @ thigh_world
        pose[side + "Knee"] = knee
        pose[side + "Ankle"] = (thigh_world @ knee).inverted() @ foot_world
    return pose

# ---------------------------------------------------------------- reaching the bar
ARM_KEYS = ("raise", "swing", "twist", "elbow")

def joint_point(world, joint):
    """World position of a joint (its attachment on the child part)."""
    parent, child, c0, c1 = JOINTS[joint]
    return world[child] @ Vector(c1)

def hands_mid(world):
    return (world["LeftHand"].to_translation() + world["RightHand"].to_translation()) / 2

def solve_arms(body_pose, target_left, start, extra=None, hand_weight=1.0,
               steps=(16, 8, 4, 2, 1, 0.5, 0.25)):
    """Arm angles (mirrored) that put the LEFT hand's centre on target_left, in the
    root part's frame. extra(world, angles) adds a preference cost; hand_weight sets
    how much more the hand-on-target term counts. Coordinate descent; small steps
    only refine near the start."""
    def cost(a):
        if not (-5 <= a["elbow"] <= 150):
            return 1e9
        p = dict(body_pose)
        p.update(arms(a))
        w = forward_kinematics(Matrix.Identity(4), p)
        c = hand_weight * (w["LeftHand"].to_translation() - target_left).length
        return c + (extra(w, a) if extra else 0.0)
    a, best = dict(start), cost(start)
    for step in steps:
        improved = True
        while improved:
            improved = False
            for k in ARM_KEYS:
                for d in (step, -step):
                    b = dict(a)
                    b[k] += d
                    c = cost(b)
                    if c < best - 1e-7:
                        a, best, improved = b, c, True
    return a, best

def lerp_angles(table, u):
    """Angles from a table solved at u = 0, 1/n, ... 1 (linear in between)."""
    n = len(table) - 1
    i = min(int(u * n), n - 1)
    f = u * n - i
    return {k: blend(table[i][k], table[i + 1][k], f) for k in table[i]}

def _left_ankle_x(pose):
    w = forward_kinematics(T((0, HRP_STAND_Y, 0)), pose)
    return (w["LeftFoot"] @ Vector(JOINTS["LeftAnkle"][3])).x

# ---------------------------------------------------------------- hands LOCKED onto a bar (torso rig)
# A hand that holds a bar is placed by its whole frame, not its centre: the bar in the Grip swap's hole (GRIP_POINT),
# the palm and fingers turned the way a lifter's are. lock_hand() solves the arm (shoulder raise/swing/twist, elbow)
# so the wrist lands where that frame needs it, then turns the wrist to match exactly (References/Character Animation
# Quality.md: one shared animation; the game's per-build hand IK does the same per body).

def hand_frame(side, palm, fingers):
    """The hand part's rotation with its palm facing `palm` and its fingers pointing `fingers` (the hand hangs palm-in
    at rest: palm +X on the left hand, -X on the right; fingers -Y; the thumb and the Grip hole's axis -Z)."""
    p, f = Vector(palm).normalized(), Vector(fingers).normalized()
    x = p if side == "Left" else -p
    y = -f
    z = x.cross(y)
    return Matrix((x, y, z)).transposed()


def grip_from_wrist(side):
    """The Grip hole's centre from the wrist joint, in the hand part's frame."""
    if RIG == "v2":
        return muscle_grip_local("Grip", side) - Vector(JOINTS[side + "Wrist"][3])
    return Vector((GRIP_POINT.x if side == "Left" else -GRIP_POINT.x, GRIP_POINT.y - JOINTS[side + "Wrist"][3][1], 0.0))


def _arm_tf(side, a):
    s = 1 if side == "Left" else -1
    return rz(-s * a["raise"]) @ rx(a["swing"]) @ ry(s * a["twist"]), rx(a["elbow"])


def hand_centre_from_wrist(side):
    """The hand part's centre from the wrist joint, in the hand's frame (for lock_hand's `offset`)."""
    return Vector((0.0, -JOINTS[side + "Wrist"][3][1], 0.0))


# (the most an arm may bend in lock_hand: 150; v2 env LOCK_ELBOW_MAX for tests)
LOCK_ELBOW_MAX = float(os.environ.get("LOCK_ELBOW_MAX", "150"))
LOCK_ELBOW_OUT_W = float(os.environ.get("LOCK_ELBOW_OUT_W", "20.0"))   # (how much lock_hand's elbow_out wish counts)


def lock_hand(ut, side, point, rot, start, down=Vector((0, -1, 0)), back=Vector((0, 0, 1)), below=0.45, offset=None,
              clear_of=None, clearance=0.18, clear_upper=False, clear_build=None, keep=0.0005, first_step=16,
              shoulder_shift=None, miss_weight=20.0, elbow_out=None, elbow_max=None, elbow_goal=None,
              elbow_goal_w=0.0):
    """Arm angles + wrist turn putting `side`'s Grip hole on `point` with the hand turned `rot` (both in the frame `ut`
    is given in; ut = the UpperTorso part's frame). The elbow prefers to sit `below` under the bar and toward `back`.
    clear_of: posed part frames ({part: frame}, same frame as `ut`): the elbow and the forearm then keep `clearance`
    off that body's skin (the middle build's, _skin_near), so they never dig into the ribs or belly (user 2026-11-13,
    the chest slap's elbows "digging and phasing through the character's body"); back=None drops the elbow-behind wish.
    Returns (arm angles, {joint: Transform} for Shoulder, Elbow, Wrist, miss)."""
    _, _, c0s, c1s = JOINTS[side + "Shoulder"]
    _, _, c0e, c1e = JOINTS[side + "Elbow"]
    c0w = Vector(JOINTS[side + "Wrist"][2])
    wrist_goal = point - rot @ (grip_from_wrist(side) if offset is None else offset)

    def fk(a):
        sh, el = _arm_tf(side, a)
        if shoulder_shift is not None:                  # (the shoulder joint slid, e.g. pulled back in the squat hold)
            sh = T(shoulder_shift) @ sh
        upper = ut @ T(c0s) @ sh @ T(c1s).inverted()
        lower = upper @ T(c0e) @ el @ T(c1e).inverted()
        return upper, lower

    def cost(a):
        if not (-5 <= a["elbow"] <= (LOCK_ELBOW_MAX if elbow_max is None else elbow_max)):
            return 1e9
        upper, lower = fk(a)
        wrist = lower @ c0w
        turn = (lower.to_3x3().transposed() @ rot).to_quaternion().angle
        elbow = upper @ Vector(c0e)
        c = miss_weight * (wrist - wrist_goal).length      # (miss_weight: 20; set-ups holding a bar may ask more)
        c += 0.15 * turn + 2.0 * max(0.0, turn - math.radians(60))       # wrists near straight
        c += 0.5 * max(0.0, (elbow - point).dot(-down) + below)            # elbow under the bar
        if back is not None:
            c += 0.3 * max(0.0, -(elbow - point).dot(back) - 0.1)          # and not in front of it
        if elbow_out is not None:                    # (v2 squat: the elbow at least this far out from the body's middle)
            c += LOCK_ELBOW_OUT_W * max(0.0, elbow_out - abs(elbow.x))
        if elbow_goal is not None:                   # (v2 squat set-up: the elbow kept near where the hold has it)
            c += elbow_goal_w * (elbow - elbow_goal).length
        if clear_of is not None:                                            # upper arm, elbow, forearm clear of it
            shoulder = upper @ Vector(c1s)
            for q in ([shoulder.lerp(elbow, 0.7)] if clear_upper else []) + [elbow.lerp(wrist, k) for k in (0.0, 0.33, 0.66)]:
                near = _skin_near(q, clear_of, clear_build or CONTACT_BUILD)
                if near is not None:
                    c += 8.0 * max(0.0, clearance - near[0])
        c += keep * sum(abs(a[k] - start[k]) for k in ARM_KEYS)    # (keep: stay near `start`, the last frame;
        #  higher stops the elbow swinging round the shoulder-hand line from frame to frame, Chalk_Lifter 2026-11-13)
        return c
    a, best = dict(start), cost(start)
    for step in [s for s in (16, 8, 4, 2, 1, 0.5, 0.25) if s <= first_step]:   # (first_step < 16: no hops to another
        improved = True                                                          #  arm shape far from `start`)
        while improved:
            improved = False
            for k in ARM_KEYS:
                for d in (step, -step):
                    b = dict(a)
                    b[k] += d
                    c = cost(b)
                    if c < best - 1e-7:
                        a, best, improved = b, c, True
    upper, lower = fk(a)
    sh, el = _arm_tf(side, a)
    if shoulder_shift is not None:
        sh = T(shoulder_shift) @ sh
    wr = (lower.to_3x3().transposed() @ rot).to_4x4()
    return a, {side + "Shoulder": sh, side + "Elbow": el, side + "Wrist": wr}, ((lower @ c0w) - wrist_goal).length


# ---------------------------------------------------------------- hands STOP AT THE SKIN (torso rig)
# References/Character Animation Quality.md: a hand aimed at the body (a chest slap, a trap slap, hands on the belly)
# stops at its skin instead of sinking in. Body-contact targets were written on the thin block rig; the production
# bodies are much deeper (chest, belly, traps), so a target moved over sinks in. contact_out() pushes a hand-centre
# target out along the skin's normal until the hand's centre is a hand's half-thickness off the skin, on the middle
# build (Fit; art/data/body_surface_05.json, export_body_surface.py), following the posed torso. Other builds: the
# game's per-build hand correction (anim_qa.py "@ik" previews it). Targets clear of the body are left alone.
import json as _json
from mathutils.kdtree import KDTree as _KDTree

BODY_SURFACE = os.path.join(ROOT_DIR, "art", "data", "body_surface_05.json")
CONTACT_BUILD = "Fit"
HAND_HALF = 0.135 * 1.22 + 0.03          # hand centre to the skin when the hand lies on it (palm or back), Fit's hand
_SURFACE = {}


def _surface(build=CONTACT_BUILD):
    """{part: (KDTree of rest points relative to the root part, [(point, normal)])} for a build."""
    if build not in _SURFACE:
        data = _json.load(open(BODY_SURFACE))["builds"][build]
        parts = {}
        for part, rows in data.items():
            pts = [(Vector((r[0], r[1] - HRP_STAND_Y, r[2])), Vector(r[3:6])) for r in rows]
            tree = _KDTree(len(pts))
            for i, (p, _n) in enumerate(pts):
                tree.insert(p, i)
            tree.balance()
            parts[part] = (tree, pts)
        _SURFACE[build] = parts
    return _SURFACE[build]


_REST_FRAMES = None


def contact_out(target, posed, rest=None, depth=HAND_HALF, build=CONTACT_BUILD):
    """(Three passes of contact_out_once: each nearest skin point's plane is only a local guess.)"""
    for _ in range(3):
        moved = contact_out_once(target, posed, rest, depth, build)
        if (moved - target).length < 1e-4:
            break
        target = moved
    return target


def contact_out_once(target, posed, rest=None, depth=HAND_HALF, build=CONTACT_BUILD):
    """`target` (a hand centre, in the frame `posed` is in: {part: part frame}, the root part at the origin) moved out
    of the posed body's skin to `depth` off it. rest: the same parts' frames at rest (default: this rig standing with
    the root part at the origin)."""
    global _REST_FRAMES
    if rest is None:
        if _REST_FRAMES is None:
            _REST_FRAMES = forward_kinematics(Matrix.Identity(4), {})
        rest = _REST_FRAMES
    worst = None
    for part, (tree, pts) in _surface(build).items():
        if part not in posed or part not in rest:
            continue
        m = posed[part] @ rest[part].inverted()
        local = m.inverted() @ target
        co, i, dist = tree.find(local)
        if co is None or dist > 1.2:
            continue
        p, n = pts[i]
        s = (local - p).dot(n)
        if s < depth and (worst is None or s - depth < worst[0]):
            worst = (s - depth, m, local, n)
    if worst is None:
        return target
    short, m, local, n = worst
    return m @ (local - n * short)


def _skin_near(point, frames, build=CONTACT_BUILD, facing=None):
    """The posed skin nearest `point` (root part's frame): (signed distance, skin point, outward normal) or None.
    facing: only skin whose outward normal points that way (within ~65 degrees), e.g. up for the top of a trap."""
    global _REST_FRAMES
    if _REST_FRAMES is None:
        _REST_FRAMES = forward_kinematics(Matrix.Identity(4), {})
    best = None
    for part, (tree, pts) in _surface(build).items():
        if part not in frames:
            continue
        m = frames[part] @ _REST_FRAMES[part].inverted()
        local = m.inverted() @ point
        if facing is None:
            co, i, dist = tree.find(local)
        else:
            want = (m.to_3x3().inverted() @ Vector(facing)).normalized()
            hits = [h for h in tree.find_n(local, 60) if pts[h[1]][1].dot(want) > 0.42]
            co, i, dist = hits[0] if hits else (None, None, None)
        if co is None or dist > 1.5:
            continue
        p, n = pts[i]
        s = (local - p).dot(n)
        if best is None or (facing is not None and dist < best[3]) or (facing is None and s < best[0]):
            best = (s, m @ p, (m.to_3x3() @ n).normalized(), dist)
    return best[:3] if best else None


CONTACT_PULL = 0.12      # a hand this close beyond resting on the skin is drawn onto it (a slap that falls short)
CONTACT_TURN = 0.30      # within this, the hand turns toward lying flat on the skin (fully at the skin)


def contact_pass(pose, build=CONTACT_BUILD, depth=HAND_HALF):
    """(torso rig) The hands of a finished pose made to LIE on the body where they meet it: a hand that sinks in, or
    falls just short, is put a hand's half-thickness off the skin, turned palm-to-skin (fingers carrying on along the
    arm's line, laid onto the skin), easing in as it nears; the shoulder and elbow move by the least that does it and
    the wrist takes the turn. Hands clear of the body are untouched. (References/Character Animation Quality.md)"""
    out = dict(pose)
    for side in ("Left", "Right"):
        frames = forward_kinematics(Matrix.Identity(4), out)
        centre = frames[side + "Hand"].to_translation()
        near = _skin_near(centre, frames, build)
        if near is None:
            continue
        s, skin, n = near
        if s > depth + CONTACT_TURN:
            continue
        w = 1.0 - smooth((s - depth) / CONTACT_TURN) if s > depth else 1.0
        move = (depth - s) if s < depth else ((depth - s) if s < depth + CONTACT_PULL else 0.0)
        goal = centre + n * move * (1.0 if s < depth else w)
        free = frames[side + "Hand"].to_3x3()
        fingers = free @ Vector((0, -1, 0))
        along = fingers - n * fingers.dot(n)
        if along.length < 1e-4:
            continue
        rot = free.to_quaternion().slerp(hand_frame(side, -n, along).to_quaternion(), w).to_matrix()
        sh0, el0 = out.get(side + "Shoulder", Matrix.Identity(4)), out.get(side + "Elbow", Matrix.Identity(4))

        def apply(q):
            p = dict(out)
            p[side + "Shoulder"] = sh0 @ rx(q[0]) @ ry(q[1]) @ rz(q[2])
            p[side + "Elbow"] = el0 @ rx(q[3])
            f = forward_kinematics(Matrix.Identity(4), p)
            lower = f[side + "LowerArm"].to_3x3()
            p[side + "Wrist"] = (lower.transposed() @ rot).to_4x4()
            c0 = Vector(JOINTS[side + "Wrist"][2])
            wrist = f[side + "LowerArm"] @ c0
            return p, wrist + rot @ Vector((0, -JOINTS[side + "Wrist"][3][1], 0))

        def cost(q):
            return 20.0 * (apply(q)[1] - goal).length + 0.002 * sum(abs(v) for v in q)
        q, best = [0.0, 0.0, 0.0, 0.0], cost([0.0, 0.0, 0.0, 0.0])
        for step in (8, 4, 2, 1, 0.5, 0.25):
            improved = True
            while improved:
                improved = False
                for i in range(4):
                    for d in (step, -step):
                        r = list(q)
                        r[i] += d
                        c = cost(r)
                        if c < best - 1e-7:
                            q, best, improved = r, c, True
        out = apply(q)[0]
    return out


def palm_contact(pose, side, spot, fingers, w, start, below=0.25, facing=None):
    """(torso rig) AUTHORED body contact on a finished pose (approved method, ChestSlap 2026-11-13): `side`'s hand
    goes, `w` of the way, to lie flat on the posed middle build's skin at `spot` (root part's frame), palm to the
    skin, fingers along `fingers` laid onto it, the elbow and arm kept off the body; the wrist takes the turn.
    start: arm angles to solve from (the last answer). Returns (pose, arm angles)."""
    if w <= 0:
        return pose, start
    frames = forward_kinematics(Matrix.Identity(4), pose)
    near = _skin_near(Vector(spot), frames, facing=facing)
    if near is None:
        return pose, start
    _s, skin, n = near
    on_skin = skin + n * HAND_HALF
    hand = frames[side + "Hand"]
    target = hand.to_translation().lerp(on_skin, w)
    f = Vector(fingers)
    along = f - n * f.dot(n)
    rot = hand.to_3x3().to_quaternion().slerp(hand_frame(side, -n, along).to_quaternion(), w).to_matrix()
    a, tfs, _miss = lock_hand(frames["UpperTorso"], side, target, rot, start, back=None, below=below,
                              offset=hand_centre_from_wrist(side), clear_of=frames, clear_upper=True)
    out = dict(pose)
    out.update(tfs)
    return out, a


# ---- The squat's bar and hands on the torso rig (2026-11-13; GAME_DESIGN §37.5 / user 2026-11-08: the bar across the
# upper back and shoulder blades, below the neck, wide grip outside the shoulders, elbows back and down). The block-rig
# arm angles (SQUAT_ARM, approved 2026-10-19) on the x1.5 arms put the hands, and so the bar the game draws between
# them, high near the neck with the elbows flared. Now the BAR is placed (on the middle build's back: Fit, at
# shoulder-blade height) and the hands lock onto it: palms forward, fingers over the bar, thumbs in. Each body's own
# back depth and shoulder width (Skinny back 0.39 ... Big and buff 0.72; delts 1.23 ... 2.03) is the game's per-build
# hand IK (anim_qa.py QA_BUILD_IK previews it).
SQUAT_BAR_REST = Vector((0.0, 4.30, 0.556 + 0.07 + 0.01))   # standing, from the floor (Roblox; +Z = behind): Fit's back


def body_dim(plain, lean_max, big_max):
    """(v2, 2026-12-07) a measurement of the muscle body being solved, at the 59 kg class size (the callers multiply by
    the class width): `plain` on the untrained body; on the every-stat-max body `lean_max` at 59 kg and `big_max` at
    120 kg, (kg - 59) / 61 of the way between (THICKNESS BY WEIGHT CLASS, MuscleBody.thickness; LIFTER_STATS runs from
    plain to max). Measured on the installed key shapes (keys_v3_lean / keys_v3 g0_0_0 and g1_1_1, scratch
    refit/measure.py; the same method gives the old constants on the old bodies)."""
    st = float(os.environ.get("LIFTER_STATS", "0") or 0)
    mx = lean_max + (big_max - lean_max) * _LH["CLASS_THICK"]
    return plain + (mx - plain) * st


if RIG == "v2":
    # (the live muscle body, 2026-12-06: its arms are x1.15 of the block arm (not x1.5), so at shoulder-blade height
    # (4.25) the elbows could only get 0.25 under and 0.10 behind the bar. Across the upper traps below the neck (4.42;
    # neck joint 4.60) they get 0.41 under and 0.17 behind, like the approved hold. The middle body's back there 0.56
    # (plain 0.55, Max 0.65, MuscleBody MBD2) + bar radius 0.07 + 0.01)
    SQUAT_BAR_REST = Vector((0.0, 4.42 * _LH["CLASS_HEIGHT"], 0.56 * _LH["CLASS_WIDTH"] + 0.07 + 0.01))   # (x the class size)
    # (2026-12-06, user, with the pictures: "change where the bar is held, to shoulder blade area". Back on the shoulder
    # blades: 4.25, just under the shoulder joints (4.327), as the approved hold sat 0.08 under them. With the hands on
    # their real grip points (muscle_grip_local) the elbows get ~0.27 under and ~0.10 behind the bar there, down and back.
    # The back there: plain 0.58, every stat max 0.75 (MBD2 UpperTorso keys); LIFTER_STATS picks the body)
    _stats = float(os.environ.get("LIFTER_STATS", "0") or 0)
    SQUAT_BAR_REST = Vector((0.0, 4.25 * _LH["CLASS_HEIGHT"],
                             (body_dim(0.58, 0.615, 0.853) + 0.085 * FAT_V2) * _LH["CLASS_WIDTH"] + 0.10 + 0.01))
    # (+ 0.085 x fat, 2026-12-09: the fat body's back at the bar is that much thicker at full fat, fat01.npz 0.579 ->
    #  0.663; without it the bar sat 0.10-0.11 inside the fat 120 kg body's upper back, Studio)
    # (2026-12-07, THICKNESS BY CLASS: the back under the bar in the hold is 0.58 plain, 0.615 on the lean every-stat-max
    #  59 kg body and 0.853 on the big 120 kg one (the whole-body rework made it 0.1 deeper than the 0.755 this was
    #  fitted to: the bar sank 0.10 into the 120 kg back). The furthest points at that height are 0.641 / 0.880; the
    #  bar lies 0.026 nearer, measured with anim_qa QA_BAR_GAP: 0.01-0.02 off the skin on every body now)
    # (2026-12-06: + the thicker v2 bar's radius 0.10, was 0.07: its centre sits that much further off the back)
# Grip width (2026-11-14, user: the 1.95 grip was "right up against the plates", "only bigger builds should be doing
# that like 105kgs+"): a little outside the shoulders, Fit's outer delt (1.55) + 0.12. Per build (the game's per-build
# hand IK): delt + 0.12 for Skinny, Skinny-fat, Fit, Muscular; wide near the plates only for Fat and Big and buff.
SQUAT_GRIP_X = 1.67                                         # each hand's grip point out from the centre
if RIG == "v2":
    # (the muscle body's shoulder joints are only 0.80 out: 1.67 forced the upper arms straight out sideways, a
    # "goalpost". The same rule on its middle body: outer delt at bar height 1.26 + 0.12 (plain 1.10, Max 1.43);
    # bigger bodies may grip wider in the game, never narrower)
    SQUAT_GRIP_X = 1.38 * _LH["CLASS_WIDTH"]           # (a bigger class grips wider)
    # (2026-12-06: plain bodies 1.38 (a narrower grip pulls the elbows forward, measured: 1.22 gave 0.05 behind, 1.38 0.09),
    # every stat max outside its 1.43 delts, 1.75 (with the shoulders pulled back, SQUAT_RETRACT); LIFTER_STATS = the body)
    # (2026-12-06, user: "bring in the Forearm and hand a little closer, its so far out, the hand should be lined up with
    #  the shoulder": plain 1.38 -> 1.15 (just outside the shoulder), every-stat-max 1.75 -> 1.58 (the outside of its far
    #  bigger shoulders; 1.48 put the forearm 0.26 into the back again, 1.58 0.16))
    # (2026-12-07, THICKNESS BY CLASS: the same rule, a little outside the delts, on the bodies as they are now. Outer
    #  delt at the bar: plain 1.11, lean every-stat-max 59 kg 1.33, big 120 kg 1.62 (was 1.43 before the rework))
    SQUAT_GRIP_X = body_dim(float(os.environ.get("SQ_GRIP0", "1.15")), float(os.environ.get("SQ_GRIP_LEAN", "1.48")),
                            float(os.environ.get("SQ_GRIP1", "1.78"))) * _LH["CLASS_WIDTH"]
    # (2026-12-09, the fat body: the same rule on its wider shoulders. The outer delt at the bar is 0.18 further out at
    #  full fat, fat01.npz 1.096 -> 1.276; gripping at the thin body's width, the fat 120 kg body's hands missed the bar
    #  by 0.20 in Setup_Squat)
    SQUAT_GRIP_X += float(os.environ.get("SQ_GRIP_FAT", "0.18")) * FAT_V2 * _LH["CLASS_WIDTH"]
# The squat's thumbless grip (user 2026-11-14 "Bar in palm heel"; the wrist wraps cut into the hand at the Grip's 80
# degrees): the "SquatGrip" swap hand, the bar in the HEEL of the palm (build_cartoon_hands_04.HEEL_C (0, -0.197,
# -0.19) in hand space, at Fit's hand size), much closer to the wrist than the Grip hole, so the wrist can stay nearer
# straight while the elbows stay BACK AND DOWN (approved 2026-11-13; never pointed forward).
SQUAT_GRIP_POINT = Vector((0.135 * 1.22 + 0.07, -(0.13 * 1.22 - 0.125), 0.0))
# The hand's turn round the bar is chosen with the arm: of the shapes with the elbows at least SQUAT_ELBOW_UNDER below
# the bar and SQUAT_ELBOW_BEHIND behind it (as far back as the approved hold), the straightest wrist. Measured
# 2026-11-14: 59 degrees (the approved hold with the Grip hand: 80); elbows only level with the bar would allow 46, a
# straight wrist only with the elbows forward, which the user rejected.
SQUAT_ELBOW_UNDER, SQUAT_ELBOW_BEHIND = 0.35, 0.20     # (the approved hold: 0.72 under, +0.25 behind)
if RIG == "v2":
    # (the muscle body's upper arm is 0.865 long: with the bar on the upper traps, elbows at least 0.38 under and 0.08
    # behind it is as far down and back as the arm reaches in every class (59 kg gets 0.17, 120 kg 0.10); never in front)
    SQUAT_ELBOW_UNDER, SQUAT_ELBOW_BEHIND = 0.38, 0.08   # (120 kg: its back is x1.35 deep, its arms only x1.12 long)
    # (2026-12-06, bar back on the shoulder blades, hands on the real grip points: as far down and back as reaches)
    SQUAT_ELBOW_UNDER, SQUAT_ELBOW_BEHIND = (float(os.environ.get("SQ_UNDER", "0.25")),
                                             float(os.environ.get("SQ_BEHIND", "0.08")))
# ---- (v2) the LIVE MUSCLE BODY's grips (2026-12-06, user: "none of the weightclasses are holding onto the bar", "make
# sure they are gripping it straight across"): its hands are its own grip shapes (export_body_morph TUNNELS: each turned
# so its finger tunnel runs along the hand's thumb axis, the bar point in the tunnel's middle), not the cartoon hands
# the GRIP_POINT constants describe. Their bar points at k = 1, 59 kg, Roblox axes (rest pose, shapes.npz "_H"); the
# shape grows k = 1 + 0.62 x arms about MUSCLE_WR (0.20 up the forearm from the wrist), then the class size.
# LIFTER_STATS (0 plain .. 1 every stat max) = the body a hold is solved for (k and its back depth).
MUSCLE_STATS = float(os.environ.get("LIFTER_STATS", "0") or 0)
# (2026-12-07, THICKNESS BY CLASS: the fist grows x1.20 with the arms on the lean 59 kg body, x1.62 on the big 120 kg
#  one, MuscleBody: k = 1 + (0.20 + 0.42 x thickness) x arms)
MUSCLE_K = 1.0 + _LH["CLASS_FIST_GROW"] * MUSCLE_STATS
MUSCLE_HAND_EVEN = (_LH["CLASS_WIDTH"] ** 2 * _LH["CLASS_HEIGHT"]) ** (1.0 / 3.0)   # (the hands' even class size)
MUSCLE_WR = {"Left": Vector((-1.19108, 2.83829, 0.0)), "Right": Vector((1.19108, 2.83829, 0.0))}
MUSCLE_WRIST = {"Left": Vector((-1.24188, 2.64485, 0.0)), "Right": Vector((1.24188, 2.64485, 0.0))}
MUSCLE_HOLES = {
    # (SquatGrip: the hands lowered ~0.20 onto the bar, the bar hidden inside the fist, export_body_morph BAR_SHIFT; was (-+1.128, 2.428, ...))
    "SquatGrip": {"Left": Vector((-1.3323, 2.4194, 0.0255)), "Right": Vector((1.3362, 2.4261, 0.0360))},
    # (Grip: the hands lowered ~0.22 onto the deadlift bar the same way, BAR_SHIFT; was (-+1.214, 2.284, ...))
    "Grip": {"Left": Vector((-1.2597, 2.5140, 0.0275)), "Right": Vector((1.2642, 2.5053, 0.0221))},
    # (BenchGrip: the bar moved onto the forearm's line low in the palm, BAR_SHIFT; was (-+1.1412, 2.3949, ...))
    "BenchGrip": {"Left": Vector((-1.2312, 2.5549, 0.0065)), "Right": Vector((1.2312, 2.5548, 0.0046))},
}
# (the squat bar point before the hands were lowered: squat_lock_arms finds the hand's turn on the bar with it, then
# keeps that turn and only moves the hand down, user: "JUST MOVE THE HANDS")
MUSCLE_SQUAT_UNLOWERED = {"Left": Vector((-1.1284, 2.4275, 0.0255)), "Right": Vector((1.1281, 2.4301, 0.0360))}
_SQUAT_USE_UNLOWERED = False
# (2026-12-06, user: "Bar is phasing through the hand, through the palm, needs to be sitting inside the hand ... in
# between the fingers and palm NOT INSIDE" and a thicker bar) the grips are now fitted to the bar on every body
# (art/scripts/build_muscle_grips_01.py: four keys, arms 0/1 x class 59/120, the hole between the palm and the fingers
# sized to the 0.10 bar after the game's scaling), so the bar point is that hole's centre, blended for THIS body
# exactly as the game blends it (MuscleBody GRIP_KIND). The two-pass squat search is then the same point twice.
MUSCLE_GRIPS_FILE = r"D:/ClaudeScratch/keys_v3/grips.npz"
BAR_R_V2 = 0.10                                   # (the v2 game bar's shaft radius, Barbell_02)
if RIG == "v2" and os.path.exists(MUSCLE_GRIPS_FILE):
    import numpy as _np
    _G = _np.load(MUSCLE_GRIPS_FILE)
    _a = max(0.0, min(1.0, MUSCLE_STATS))
    _c = max(0.0, min(1.0, (_LH["CLASS_KG"] - 59) / (120 - 59.0)))   # (53..58 kg use the 59 kg keys, as the game)
    _w4 = ((1 - _a) * (1 - _c), _a * (1 - _c), (1 - _a) * _c, _a * _c)
    for _shape in ("Grip", "SquatGrip", "BenchGrip"):
        for _sd in ("Left", "Right"):
            _h = sum(_G["Shape_%s_%s_H%d" % (_shape, _sd, _i)] * _w4[_i] for _i in range(4))
            MUSCLE_HOLES[_shape][_sd] = Vector((-float(_h[0]), float(_h[2]), float(_h[1])))   # (Roblox axes)
    MUSCLE_SQUAT_UNLOWERED = dict(MUSCLE_HOLES["SquatGrip"])
    # (the palm's outward normal in the hand part's frame, Roblox axes: the squat hand turns until the palm is under
    #  the bar, user 2026-12-06)
    MUSCLE_PALM = {_sd: Vector((-float(_G["Shape_SquatGrip_%s_PN" % _sd][0]), float(_G["Shape_SquatGrip_%s_PN" % _sd][2]),
                                float(_G["Shape_SquatGrip_%s_PN" % _sd][1]))) for _sd in ("Left", "Right")}


def muscle_grip_local(shape, side):
    """(v2) the muscle grip shape's bar point in the hand part's own frame (its centre: the wrist joint's C1 above)."""
    wr = MUSCLE_WR[side]
    hole = MUSCLE_SQUAT_UNLOWERED[side] if (shape == "SquatGrip" and _SQUAT_USE_UNLOWERED) else MUSCLE_HOLES[shape][side]
    d = wr + (hole - wr) * MUSCLE_K - MUSCLE_WRIST[side]
    c1 = JOINTS[side + "Wrist"][3]
    # (the hands grow evenly with the class, user 2026-12-06: one factor, MuscleBody.handScale)
    u = MUSCLE_HAND_EVEN
    return Vector((d.x * u + c1[0], d.y * u + c1[1], d.z * u + c1[2]))


SQUAT_TURNS = tuple(range(-90, 61, 15))
_SQUAT_STARTS = [{"raise": r, "swing": sw, "twist": tw, "elbow": e} for r in (-30.0, 0.0, 30.0, 60.0)
                 for sw in (-40.0, 0.0, 40.0) for tw in (30.0, 80.0, 130.0) for e in (100.0, 130.0)]
_SQUAT_LOCK = None


def squat_turn_frame(side, turn):
    """The hand's frame turned `turn` degrees round the bar from palm forward / fingers up."""
    t = math.radians(turn)
    return hand_frame(side, Vector((0.0, math.sin(t), -math.cos(t))), Vector((0.0, math.cos(t), math.sin(t))))


def squat_grip_from_wrist(side):
    """The squat grip point (palm heel) from the wrist joint, in the hand part's frame (lock_hand's offset)."""
    if RIG == "v2":
        return muscle_grip_local("SquatGrip", side) - Vector(JOINTS[side + "Wrist"][3])
    return Vector((SQUAT_GRIP_POINT.x if side == "Left" else -SQUAT_GRIP_POINT.x,
                   SQUAT_GRIP_POINT.y - JOINTS[side + "Wrist"][3][1], 0.0))


def squat_grip_point(w, side):
    """Where this hand holds the squat bar (the SquatGrip palm heel), root part's frame."""
    if RIG == "v2":
        return w[side + "Hand"] @ muscle_grip_local("SquatGrip", side)
    return w[side + "Hand"] @ Vector((SQUAT_GRIP_POINT.x if side == "Left" else -SQUAT_GRIP_POINT.x,
                                      SQUAT_GRIP_POINT.y, 0.0))


def wrist_bend(wrist):
    """Degrees between the hand's long axis and the forearm's (a wrist bent back, forward or sideways)."""
    return math.degrees((wrist.to_3x3() @ Vector((0, -1, 0))).angle(Vector((0, -1, 0))))


def squat_lock_arms():
    """{joint: Transform} of both arms holding the bar on the back (torso rig), in the torso's frame: solved once."""
    global _SQUAT_LOCK, _SQUAT_USE_UNLOWERED
    if _SQUAT_LOCK is None:
        world = forward_kinematics(T((0, HRP_STAND_Y, 0)), {})        # standing: rest positions = SQUAT_BAR_REST's frame
        ut = world["UpperTorso"]
        _SQUAT_LOCK = {}
        for side, s in (("Left", -1), ("Right", 1)):
            point = SQUAT_BAR_REST + Vector((s * SQUAT_GRIP_X, 0, 0))
            _, _, c0s, c1s = JOINTS[side + "Shoulder"]
            c0e = JOINTS[side + "Elbow"][2]
            turns = SQUAT_TURNS
            if RIG == "v2":                             # (the hand's turn as it was before the hands were lowered)
                _SQUAT_USE_UNLOWERED = True
                turns = (_squat_search(ut, side, point, c0s, c1s, c0e, SQUAT_TURNS)[1],)
                _SQUAT_USE_UNLOWERED = False
            best = _squat_search(ut, side, point, c0s, c1s, c0e, turns)
            bend, turn, a, tfs, miss = best
            _SQUAT_LOCK.update(tfs)
            _SQUAT_LOCK[side + "_miss"] = miss
            _SQUAT_LOCK[side + "_angles"] = a
            _SQUAT_LOCK[side + "_turn"] = turn
            _SQUAT_LOCK[side + "_bend"] = bend
    return {k: v for k, v in _SQUAT_LOCK.items() if not k.endswith(("_miss", "_angles", "_turn", "_bend"))}


def _squat_search(ut, side, point, c0s, c1s, c0e, turns):
    """(bend, turn, angles, transforms, miss) of the best squat hold over `turns` (squat_lock_arms)."""
    if RIG == "v2":
        return _squat_search_slant(ut, side, point, c0s, c1s, c0e, turns)
    best = None
    fallback = None
    for turn in turns:
        rot = squat_turn_frame(side, turn)
        for start in _SQUAT_STARTS:
            a, tfs, miss = lock_hand(ut, side, point, rot, start, offset=squat_grip_from_wrist(side))
            if miss > 0.02:
                continue
            sh, _el = _arm_tf(side, a)
            elbow = (ut @ T(c0s) @ sh @ T(c1s).inverted()) @ Vector(c0e)
            bend = wrist_bend(tfs[side + "Wrist"])
            under, behind = point.y - elbow.y, elbow.z - point.z
            if RIG == "v2" and under >= 0.8 * SQUAT_ELBOW_UNDER:
                # (v2: a body whose back is deeper than its upper arm reaches: the elbows as far back as they go)
                key = (round(behind, 2), -bend)
                if fallback is None or key > fallback[0]:
                    fallback = (key, (bend, turn, a, tfs, miss), under, behind)
            if under < SQUAT_ELBOW_UNDER or behind < SQUAT_ELBOW_BEHIND:
                continue                                   # (elbows down, and back: never in front of the bar)
            if best is None or bend < best[0]:
                best = (bend, turn, a, tfs, miss)
    if best is None and fallback is not None:
        best = fallback[1]
        print("[Squat] %s: no hold with the elbows %.2f under / %.2f behind; farthest back: %.2f under, "
              "%.2f behind, wrist %.0f" % (side, SQUAT_ELBOW_UNDER, SQUAT_ELBOW_BEHIND, fallback[2],
                                           fallback[3], fallback[1][0]))
    return best


# (v2) THE SLANTED HOLD (2026-12-06, user, with two side photos of real squats: "The arms look very straight going to the
# characters back, when instead it should be a slant and the arms barely cross the back"). The old pick (elbow only
# 0.25 under the bar, then as far back as it goes) ran the forearm flat back across the body. Now the elbow drops
# SQUAT_SLANT_UNDER x the class height under the bar (forearm on a slant up to the hand) and comes back only to the
# back's line (behind the bar counted up to SQUAT_SLANT_BEHIND, never more: the arms barely cross the back), then the
# straightest wrist. Elbows stay down and never point forward (squat-hold rules).
SQUAT_SLANT_UNDER = float(os.environ.get("SQ_SLANT_UNDER", "0.62")) * _LH["CLASS_HEIGHT"]
SQUAT_SLANT_BEHIND = float(os.environ.get("SQ_SLANT_BEHIND", "-0.08"))
# (2026-12-06, user: "Have the same hand Straighten it so it is aligned with the whole arm": the hold's wrist was bent
#  87-93 degrees; the straight wrist now counts SQUAT_BEND_W per degree against the elbow wishes, was 0.001)
SQUAT_BEND_W = float(os.environ.get("SQ_BEND_W", "0.001"))
# (2026-12-06, user: "instead of straightening the wrist, bend the wrist forward a little, turn it counterclockwise just
#  enough where the palm of the hand is sitting underneath the bar, where the bar is resting on the palm"; the elbows
#  stay as they were): v2 tries the hand's turn all the way round the bar and counts SQUAT_PALM_W for the palm facing
#  up under the bar (palm normal . up, 1 = straight up)
SQUAT_PALM_W = float(os.environ.get("SQ_PALM_W", "1.0")) if RIG == "v2" else 0.0
# (2026-12-06, user, 59 kg from behind: "his elbows look a little too inwards ... lessen how much the elbow goes into the
#  back"): the elbow at least SQ_ELBOW_OUT x class width out from the body's middle (none = no wish)
SQUAT_ELBOW_OUT = (float(os.environ.get("SQ_ELBOW_OUT", "0.6")) * _LH["CLASS_WIDTH"]) if RIG == "v2" else None
# (the way the palm should face: up, tilted SQ_PALM_TILT degrees toward the back, +Z; -30 = a little forward: then
#  the fingers lie over the top of the bar and past it on every body, palm under it; 0 or + left the big hands with
#  the bar at the heel and the fingers pointing past it, 2026-12-06 close-ups)
_pt = math.radians(float(os.environ.get("SQ_PALM_TILT", "-30")))
SQUAT_PALM_DIR = Vector((0.0, math.cos(_pt), math.sin(_pt)))
if RIG == "v2":
    SQUAT_TURNS = tuple(range(-180, 180, 15))
SQUAT_SLANT_BELOWS = (0.45, 0.7, 0.95)        # (lock_hand elbow-drop wishes tried: the low elbows need the bigger ones)
# SHOULDERS PULL BACK (2026-12-06, user chose "Shoulders pull back" for the every-stat-max bodies, whose upper back is
# deeper than their upper arm reaches): in the hold each shoulder joint slides back (+Z, the torso's frame) by
# SQUAT_RETRACT x stats x class width, as a real lifter squeezes the shoulder blades together under the bar. Plain
# bodies (stats 0) are unchanged. The slide is part of the Shoulder joint's Transform (Roblox poses carry position).
# Measured (anims scratch grip/high/combos.sh, every-stat-max 59 / 120 kg): no slide left the forearm 0.06-0.2 inside
# the back; 0.20 with the max grip at 1.75 (SQUAT_GRIP_X, was 1.55) takes it out completely and brings the elbows to
# the back's line (59: -0.07, 120: -0.17). Still open: the forearm folds 0.30-0.37 into its own biceps at the elbow.
# (2026-12-07, THICKNESS BY CLASS: the lean every-stat-max 59 kg body's back and arms are far thinner, so it slides
#  SQ_RETRACT_LEAN; the big 120 kg body keeps SQ_RETRACT)
SQUAT_RETRACT = (body_dim(0.0, float(os.environ.get("SQ_RETRACT_LEAN", "0.07")), float(os.environ.get("SQ_RETRACT", "0.20")))
                 * _LH["CLASS_WIDTH"]) if RIG == "v2" else 0.0


def _squat_search_slant(ut, side, point, c0s, c1s, c0e, turns):
    best, best_key = None, None
    for below in SQUAT_SLANT_BELOWS:
        for turn in turns:
            rot = squat_turn_frame(side, turn)
            for start in _SQUAT_STARTS:
                a, tfs, miss = lock_hand(ut, side, point, rot, start, below=below, offset=squat_grip_from_wrist(side),
                                         shoulder_shift=Vector((0.0, 0.0, SQUAT_RETRACT)) if SQUAT_RETRACT else None,
                                         elbow_out=SQUAT_ELBOW_OUT)
                if miss > 0.02:
                    continue
                elbow = (ut @ T(c0s) @ tfs[side + "Shoulder"] @ T(c1s).inverted()) @ Vector(c0e)
                bend = wrist_bend(tfs[side + "Wrist"])
                under, behind = point.y - elbow.y, elbow.z - point.z
                off = max(0.0, abs(under - SQUAT_SLANT_UNDER) - 0.08)
                palm_up = (rot @ MUSCLE_PALM[side]).dot(SQUAT_PALM_DIR) if SQUAT_PALM_W else 0.0
                key = -3.0 * off + min(behind, SQUAT_SLANT_BEHIND) - SQUAT_BEND_W * bend + SQUAT_PALM_W * palm_up
                if best_key is None or key > best_key:
                    best_key, best = key, ((bend, turn, a, tfs, miss), under, behind, palm_up)
    (bend, turn, a, tfs, miss), under, behind, palm_up = best
    _el = (ut @ T(c0s) @ tfs[side + "Shoulder"] @ T(c1s).inverted()) @ Vector(c0e)
    print("[Squat] %s slant hold: elbow %.2f under the bar (want %.2f), %.2f behind it (want %.2f), wrist %.0f, turn %d, "
          "palm up %.2f, elbow out %.2f" % (side, under, SQUAT_SLANT_UNDER, behind, SQUAT_SLANT_BEHIND, bend, turn, palm_up,
                                          abs(_el.x)))
    return best[0]


def squat_hand_frame(side):
    """(torso rig) the hand's turn on the bar in the hold, in the upper torso's frame (the set-up uses the same)."""
    squat_lock_arms()
    return squat_turn_frame(side, _SQUAT_LOCK[side + "_turn"])


def squat_wrists(g):
    """(torso rig) the hands' turn on the squat bar, g of the way from relaxed (0) to holding it (1)."""
    lock = squat_lock_arms()
    q0 = Matrix.Identity(4).to_quaternion()
    return {j: q0.slerp(lock[j].to_quaternion(), g).to_matrix().to_4x4() for j in ("LeftWrist", "RightWrist")}


def squat_pose(t):
    u = squat_depth(t)
    torso = blend(*SQUAT_TORSO, u)
    thigh, shin = blend(*SQUAT_THIGH, u), blend(*SQUAT_SHIN, u)

    def build(stance_out):
        pose = {"Root": rx(torso), "Neck": rx(-torso * 0.55)}   # neck: eyes roughly level
        pose.update(legs(torso, thigh, shin, stance_out, SQUAT_TOES_OUT))
        pose.update(squat_lock_arms() if MODERN else arms(squat_arm()))
        return pose

    # Keep the feet planted: as the turned-out knees bend, open the legs a little
    # more so each ankle stays exactly as wide as when standing (bisection).
    want = _left_ankle_x(build(SQUAT_STANCE_OUT) if u == 0 else squat_pose(0.0))
    lo, hi = 0.0, 45.0
    for _ in range(30):
        mid = (lo + hi) / 2
        if _left_ankle_x(build(mid)) > want:     # not wide enough yet (left ankle is at -x)
            lo = mid
        else:
            hi = mid
    return plant_feet(build((lo + hi) / 2))

# ---- Bench press. The game lays the lifter face up on the pad (StationPoses):
# root part at pad top + 0.5, turned by rx(90), so in the ROOT'S frame "up to the
# ceiling" is -Z and "down to the floor" is +Z; the head is +Y.
BENCH_LENGTH = 6.0
# Phases (s): hold at lockout, lower, pause on the chest, press, hold.
BENCH_PHASES = (0.6, 2.0, 2.2, 3.0)
BENCH_ROOT_HEIGHT = 1.7            # pad top 1.2 + half the root part's depth
# Left hand centre in the root's frame (the right hand mirrors). Wide competition
# grip, hands well outside the shoulders (user review 2026-10-19: was 1.5).
BENCH_LOCKOUT = Vector((-1.9, up_body(0.75), reach(-1.52)))    # over the shoulders, arms straight
# Where the left elbow sits at lockout: shoulder level, turned out (the touch and
# lockout must be on the same arm "branch" or the arm would flip mid-rep).
BENCH_ELBOW_AT_LOCKOUT = Vector((-1.6, up_body(0.74), reach(-0.66)))
# The touch (user 2026-11-30 with meet photos: "touching the bar on the 'belly' area, instead of the chest ... the
# arms/elbows seem to flare and bend instead of being aligned, and being straight"): the bar comes down on the LOWER
# CHEST, about 0.48 below the shoulder joints (was up_body(0.3), 0.62 below: just over the belt), with the elbows TUCKED
# about 60 degrees from the body (was a 90-120 degree "T" with the elbows above the bar) and the forearms STRAIGHT UP
# under the bar, as every lifter in the photos. The elbow sits under the bar, below the body's mid-plane.
BENCH_CHEST = Vector((-1.9, up_body(0.40), -0.64))     # (-0.64: just on the chest of BigBuff, the deepest)
BENCH_ELBOW_AT_CHEST = Vector((-1.85, up_body(0.40), 0.70))
# The GRIP (user 2026-11-30: "the hands are not even fully gripping the bar, hands and fingers need to be fully around
# the bar"; "pinching at the elbow area"; "going way too outwards"; "Fix the wrist, it is not straight ... it looks like
# the lifter is bending their wrist"). Torso rig: the hands hold the bar in the Grip swap's hole (GRIP_POINT, the
# fingers wrapped round it; the game draws the bench bar there too, StationPoseAnimator.benchGrip) and the WRIST IS
# STRAIGHT: the hand stays in line with the forearm and only turns about it (bench_straight_wrist), to lay the hole along
# the bar with the thumb in and the palm toward the feet.
# The grip is BENCH_GRIP_X out from the middle (was 1.9 at the hand centres): the cartoon arms are long for the chest's
# depth, so the narrower the grip the deeper the elbow folds at the touch (2.05: 126 degrees, the "pinching"; 2.4 opened
# it to 104 but read as "way too outwards"); 2.2 folds ~117, the hands well inside the collars (+-3.25). A forearm can't
# stand straight under the grip (the upper arm is too short for it), so it may lean; the solve keeps it as square to
# the bar as it can (seen from the feet) so the bar crosses the fist square. (env BENCH_*: what-if values only)
BENCH_GRIP_X = float(os.environ.get("BENCH_GRIP_X", "2.2"))
if RIG == "v2":
    # (v2, user 2026-12-09 with a marked game picture of the 53 kg muscle body: "Can u fix the grip, hands are facing up
    #  and it's phasing through the bar". 2.2 is the long-armed cartoon body's width. The muscle body's arms are a normal
    #  length and its shoulders 0.72 (53 kg) to 1.08 (120 kg) out: at 2.2 the 53 kg body gripped next to the collars, its
    #  forearms leaned 42 degrees out and the Grip's tunnel lay 35-38 degrees ACROSS the bar, so the bar cut through the
    #  fist; the 120 kg body, 2.0 x its shoulders, was 2 degrees off. Now every body grips BENCH_GRIP_SHOULDERS_V2 x its
    #  own shoulder joints' half-width out.)
    #  (1.85 x on an untrained body; a trained one's thicker chest, lats and arms need a little more room: 1.95 x on
    #  the lean 59 kg every-stat-max body, 2.05 x on the big 120 kg one. At 1.85 x the 83 kg max's arm sat 0.22 in its
    #  side at the touch, anim_qa arm_in_body, limit 0.15.)
    #  (the same day, once the bar came down onto the real chest, 0.07 lower: 1.95 / 2.05 left the 83 kg max's arm 0.17
    #   in its side; 2.0 / 2.10 now)
    BENCH_GRIP_SHOULDERS_V2 = float(os.environ.get("BENCH_GRIP_SHOULDERS_V2", "0") or 0) or body_dim(1.85, 2.0, 2.10)
    BENCH_SHOULDER_X_V2 = abs(joint_point(forward_kinematics(Matrix.Identity(4), {}), "LeftShoulder").x)
    if "BENCH_GRIP_X" not in os.environ:
        BENCH_GRIP_X = BENCH_GRIP_SHOULDERS_V2 * BENCH_SHOULDER_X_V2
        # (the fat body: its elbows and wrists sit 0.14 x fat further out, so its hands take the bar that much wider;
        #  at the thin width the fat 120 kg body's arms sat 0.28 in its sides at the touch, anim_qa on the fat body)
        BENCH_GRIP_X += 0.14 * FAT_V2 * _LH["CLASS_WIDTH"]
    print("BENCH GRIP v2: shoulders %.3f out, grip %.3f out" % (BENCH_SHOULDER_X_V2, BENCH_GRIP_X))
# (v2) the most the wrist may tilt SIDEWAYS (toward the thumb or the little finger) to lay the tunnel along the bar
# when the forearm leans (bench_straight_wrist); it never bends forward or back
# (2026-12-11, user: "Make sure all bench grips have a straight wrist, look like the wrist are sliding more down while
#  the arm is straight": at the lockout that tilt reached its 13-20 degree cap on every 66-120 kg body, the hand visibly
#  bent off the forearm. Now 0: the hand stays exactly in line with the forearm, turned only about it; the bar crosses
#  the fist a little askew at the lockout instead.)
BENCH_WRIST_TILT_V2 = float(os.environ.get("BENCH_WRIST_TILT_V2", "0"))
# (how far the elbows may hang below the shoulders toward the floor at the touch: 1.0 = free. With the wrist straight
#  and the bar in the fingers the tucked elbow hangs ~0.81 below, as a real bencher's at the bottom; anim_qa allows
#  the bench's elbows that, its elbow_back limit being for standing moves)
BENCH_ELBOW_DEPTH = float(os.environ.get("BENCH_ELBOW_DEPTH", "1.0"))
BENCH_SQUARE = float(os.environ.get("BENCH_SQUARE", "0.5"))      # (cost of the forearm leaning out, seen from the feet)
BENCH_TUCK = float(os.environ.get("BENCH_TUCK", "3.0"))
BENCH_REACH_LOCK_V2 = os.environ.get("BENCH_REACH_LOCK_V2", "1") == "1"   # (v2: lockout inside the arms' reach)
BENCH_REACH_MARGIN_V2 = float(os.environ.get("BENCH_REACH_MARGIN_V2", "0.005"))   # (that far inside the straight reach)
BENCH_KEEP_V2 = float(os.environ.get("BENCH_KEEP_V2", "0.01"))   # (v2: stay near the last step on the walk up)          # (pull of the elbow toward its tucked spot at the touch)
# (v2, 2026-12-06) the touch sits on THIS body's chest: a deeper chest (0.55 plain 59 kg .. 1.09 every-stat-max 120 kg,
# (0.55 + 0.26 x stats) x class width) takes the bar that much higher; at 0.70 everywhere the bar sank 0.38 into the
# 120 kg max's chest and 0.11 into the 59 kg max's
# (2026-12-07, THICKNESS BY CLASS: the chest's front at the touch is 0.55 plain, 0.60 on the lean every-stat-max 59 kg
#  body and 0.93 on the big 120 kg one (0.81 before the whole-body rework); with the old 0.81 the bar hung 0.2 over the
#  lean chest and sank 0.12 into the big one)
CHEST_FRONT = body_dim(0.55, 0.60, 0.93)
# (2026-12-11, user: the chest "looks like boobs", picked "85% flatter": art/scripts/flatten_chest.py drew the part of
#  the chest in front of the stomach line 85% back toward it, so the fronts measured the same way are now 0.52 plain,
#  0.50 lean max, 0.69 big max. CHEST_OLD=1 for the old chest.)
if os.environ.get("CHEST_OLD") != "1":
    CHEST_FRONT = body_dim(0.52, 0.50, 0.69)
if RIG == "v2":
    # (2026-12-09, the fat body: its chest under the bar is a little thicker; the bar sat 0.04 inside the fat 120 kg
    #  body's chest at the touch, Studio, class width 1.35)
    CHEST_FRONT += 0.035 * FAT_V2
BENCH_CHEST_EXTRA = (CHEST_FRONT * _LH["CLASS_WIDTH"] - 0.55 + 0.03) if RIG == "v2" else 0.0
# (+ 0.03: the v2 bar is 0.10 thick, the touch was set for 0.07)
BENCH_GRIP_CHEST = Vector((-BENCH_GRIP_X, up_body(float(os.environ.get("BENCH_TOUCH_UP", "0.40"))),
                           -float(os.environ.get("BENCH_TOUCH_DEPTH", "0.70")) - BENCH_CHEST_EXTRA))
# (2026-11-30) the BenchGrip holds the bar 0.135 hand units nearer the wrist than the Grip did (BENCH_HOLE_DOWN below):
# the same arm reaches that much less, so the lockout bar sits that much lower (the same straight-armed hold) and the
# tucked elbow hangs that much deeper at the touch (the bar still ON the chest).
BENCH_HOLE_SHIFT = (0.34 - (0.34 if os.environ.get("BENCH_OLD_GRIP") == "1" else 0.205)) * 1.22
BENCH_GRIP_LOCKOUT = Vector((-BENCH_GRIP_X, up_body(0.75),
                             -float(os.environ.get("BENCH_LOCK_DEPTH", "2.45")) + BENCH_HOLE_SHIFT))


def bench_straight_wrist(lower3, inward):
    """The wrist turn (about the forearm only: the wrist straight) that lays the Grip hole's axis (the hand's -Z, the
    thumb's way) as near `inward` (toward the bar's middle, the lower arm's frame given as lower3) as it can go."""
    d = lower3.transposed() @ inward
    turn = ry(math.degrees(math.atan2(-d.x, -d.z)))
    if RIG == "v2" and BENCH_WRIST_TILT_V2 > 0:
        # (v2, 2026-12-09) a forearm that leans out under a grip wider than the shoulders leaves the tunnel that much
        # off the bar, and the bar then crosses the fist askew ("phasing through the bar"). As a real bencher's wrist
        # does, the hand tilts sideways by that lean (never more than BENCH_WRIST_TILT_V2) so the tunnel lies ALONG the
        # bar: a turn about the hand's own x, which takes its -Z toward the forearm's line and bends nothing forward or
        # back.
        dl = turn.to_3x3().transposed() @ d
        tilt = math.degrees(math.atan2(dl.y, -dl.z))
        tilt = max(-BENCH_WRIST_TILT_V2, min(BENCH_WRIST_TILT_V2, tilt))
        return turn @ rx(tilt)
    return turn


def bench_inward(side):
    return Vector((1.0, 0.0, 0.0)) if side == "Left" else Vector((-1.0, 0.0, 0.0))


# The bench holds the bar in the "BenchGrip" swap hand (2026-11-30, user: the Grip held the bench bar "too high", "hands
# are not fully wrapped around the bar"): a closed full grip with the bar LOW in the palm, over the forearm
# (build_cartoon_hands_04.BENCH_C (0, -0.197, -0.265), 0.135 hand units nearer the wrist than the Grip's GRIP_C), so
# the hole is GRIP_POINT moved up the hand by 0.135 x the hand size (HandShapeConfig.HoleDown.BenchGrip = 0.205).
# BENCH_OLD_GRIP=1 (a what-if): the Grip's hole, as before.
BENCH_HOLE_DOWN = 0.34 if os.environ.get("BENCH_OLD_GRIP") == "1" else 0.205
BENCH_GRIP_POINT = Vector((0.135 * 1.22 + 0.07, -(BENCH_HOLE_DOWN * 1.22 - 0.125), 0.0))


# (v2, user 2026-12-07: the muscle body's BenchGrip "just look like a bunch of bunched up fingers" - picked "Use deadlift
#  hand") the muscle bench holds the bar in the approved deadlift hand, the Grip, at its own bar point; the hand's shape
#  is untouched. BENCH_SHAPE_V2=BenchGrip for the old look.
BENCH_SHAPE_V2 = os.environ.get("BENCH_SHAPE_V2", "Grip")


def bench_grip_from_wrist(side):
    """The BenchGrip hole's centre from the wrist joint, in the hand part's frame."""
    if RIG == "v2":
        return muscle_grip_local(BENCH_SHAPE_V2, side) - Vector(JOINTS[side + "Wrist"][3])
    return Vector((BENCH_GRIP_POINT.x if side == "Left" else -BENCH_GRIP_POINT.x,
                   BENCH_GRIP_POINT.y - JOINTS[side + "Wrist"][3][1], 0.0))


def bench_hole_point(w, side):
    """Where this hand's BenchGrip hole is (the bar's centre), root part's frame, for a posed hand (torso rig)."""
    if RIG == "v2":
        return w[side + "Hand"] @ muscle_grip_local(BENCH_SHAPE_V2, side)
    return w[side + "Hand"] @ Vector((BENCH_GRIP_POINT.x if side == "Left" else -BENCH_GRIP_POINT.x,
                                      BENCH_GRIP_POINT.y, 0.0))


def bench_grip_of(w, side):
    """Where `side`'s BenchGrip hole is with the wrist straight (root part's frame), for an arm pose without wrist
    turns."""
    lower3 = w[side + "LowerArm"].to_3x3()
    hand3 = lower3 @ bench_straight_wrist(lower3, bench_inward(side)).to_3x3()
    return joint_point(w, side + "Wrist") + hand3 @ bench_grip_from_wrist(side)


def bench_wrists(pose, weight=1.0):
    """The straight wrists' turns for this arm pose (weight < 1: part way from the hand's rest turn)."""
    w = forward_kinematics(Matrix.Identity(4), pose)
    out = {}
    for side in ("Left", "Right"):
        full = bench_straight_wrist(w[side + "LowerArm"].to_3x3(), bench_inward(side)).to_quaternion()
        out[side + "Wrist"] = Quaternion().slerp(full, max(0.0, min(1.0, weight))).to_matrix().to_4x4()
    return out
# Legs: feet planted wide on the floor, knees out; shins tilt slightly down the body.
BENCH_STANCE_OUT, BENCH_TOES_OUT, BENCH_LEG_TWIST, BENCH_SHIN = 38.0, 20.0, 0.0, -80.0
BENCH_ANKLE_Z = BENCH_ROOT_HEIGHT - 0.252      # ankle 0.252 above the floor

def _bench_legs_at(thigh):
    return legs(0, thigh, BENCH_SHIN, BENCH_STANCE_OUT, BENCH_TOES_OUT, True, BENCH_LEG_TWIST)

def _bench_legs():
    """Thigh angle that puts the ankles on the floor (bisection), legs fixed for the rep."""
    lo, hi = -90.0, 0.0
    for _ in range(40):
        mid = (lo + hi) / 2
        w = forward_kinematics(Matrix.Identity(4), _bench_legs_at(mid))
        if joint_point(w, "LeftAnkle").z < BENCH_ANKLE_Z:   # not low enough yet
            hi = mid
        else:
            lo = mid
    return _bench_legs_at((lo + hi) / 2)

ELBOW_POINT = Vector((-1, 0, 1)).normalized()   # left elbow points out and down (to the floor)

def _bench_preference(w, a):
    # Elbows below the bar (toward the floor, +Z), flared out past the shoulders
    # (not through the chest), forearms close to vertical, and the point of the
    # elbow turned OUT and DOWN, never in (user review 2026-10-19). The elbow's
    # point is the upper arm's +Z side: the hinge folds the forearm toward -Z.
    elbow = joint_point(w, "LeftElbow")
    wrist = joint_point(w, "LeftWrist")
    hand = w["LeftHand"].to_translation()
    forearm = (wrist - elbow).normalized()
    point = (w["LeftUpperArm"].to_3x3() @ Vector((0, 0, 1))).normalized()
    return (max(0.0, hand.z + 0.3 - elbow.z)
            + max(0.0, elbow.x + 1.35)                 # left elbow at x <= -1.35
            + BENCH_FOREARM_UPRIGHT * (1 - abs(forearm.z))
            + 0.4 * (1 - point.dot(ELBOW_POINT)))

# (2026-11-30) how much a forearm off straight-up costs on the way down and at the touch (was 0.15: the forearms leaned
# 30-36 degrees with the elbows toward the head)
BENCH_FOREARM_UPRIGHT = 2.0

HAND_WEIGHT = 5.0                  # the hands must stay on the bar

def _bench_table(steps=20):
    """Arm angles from lockout (u=0) to the chest (u=1). The flared touch is solved
    first (multi-start, hands on the bar); then the rep is walked UP to lockout one
    small step at a time, the hand following the bar path and the elbow guided along
    a straight line to its lockout spot, with straight arms preferred near the top.
    Walking from the touch keeps the whole rep on one arm branch: no mid-rep flip."""
    body = _bench_legs()
    if MODERN:
        return body, _bench_grip_table(body, steps)

    def flare(w):
        return (joint_point(w, "LeftElbow") - BENCH_ELBOW_AT_CHEST).length

    touch = None
    for start in ({"raise": r, "swing": s, "twist": tw, "elbow": 98.0}
                  for r in (40, 60, 80) for s in (-30, -15, 0) for tw in (-60, -40, -20, 0)):
        a, cost = solve_arms(body, BENCH_CHEST, start,
                             lambda w, angles: _bench_preference(w, angles) + 0.6 * flare(w), HAND_WEIGHT)
        if touch is None or cost < touch[1]:
            touch = (a, cost)
    touch = touch[0]

    def elbow_of(angles):
        p = dict(body)
        p.update(arms(angles))
        return joint_point(forward_kinematics(Matrix.Identity(4), p), "LeftElbow")

    elbow_touch = elbow_of(touch)
    table = [touch]
    for i in range(steps - 1, -1, -1):
        u = smooth(i / steps)
        elbow_target = BENCH_ELBOW_AT_LOCKOUT.lerp(elbow_touch, u)

        def follow(w, angles, elbow_target=elbow_target, u=u):
            # (2026-11-30) and the forearm upright under the bar all the way down, more so the lower the bar
            forearm = (joint_point(w, "LeftWrist") - joint_point(w, "LeftElbow")).normalized()
            return ((joint_point(w, "LeftElbow") - elbow_target).length
                    + (1 - u) ** 2 * 0.006 * max(0.0, angles["elbow"])
                    + u * BENCH_FOREARM_UPRIGHT * (1 - abs(forearm.z)))

        a, _ = solve_arms(body, BENCH_LOCKOUT.lerp(BENCH_CHEST, u), table[-1], follow, 20.0,
                          steps=(8, 4, 2, 1, 0.5, 0.25))
        table.append(a)
    table.reverse()
    # (2026-11-30) the lockout stays the approved hold exactly: the set-up (Setup_Bench) and the re-rack end and start on
    # it, so the tucked touch must not move it (the walk up from the new touch lands within 0.05 of it)
    table[0] = dict(BENCH_LOCKOUT_ANGLES)
    return body, table


BENCH_LOCKOUT_ANGLES = {"raise": 70.75, "swing": 57.75, "twist": -35.0, "elbow": 10.75}


def _bench_grip_table(body, steps):
    """(torso rig) The rep with the hands LOCKED on the bar (the Grip hole on the bar, the wrist straight: bench_grip_of):
    the same walk as _bench_table, each arm solved for that grip point, the touch first, tucked with the forearm
    straight up, then step by step up to the straight-armed lockout."""
    def solve(grip, start, extra, steps_=(16, 8, 4, 2, 1, 0.5, 0.25)):
        def cost(w, angles):
            return 20.0 * (bench_grip_of(w, "Left") - grip).length + extra(w, angles)
        return solve_arms(body, grip, start, cost, 0.0, steps=steps_)

    def forearm_up(w):
        # upright seen from the side (the elbow under the bar along the body, never toward the head), a little lean
        # out or in allowed seen from the feet (the long cartoon forearm can't stand straight under a wide grip)
        f = (joint_point(w, "LeftWrist") - joint_point(w, "LeftElbow")).normalized()
        return abs(f.y) + BENCH_SQUARE * abs(f.x)

    # the tucked elbow at the touch: under the bar along the body, the forearm and hand hanging from the bar, and 0.4 in
    # from the hand (straight under the hand is out of the upper arm's reach, and aiming there flared the elbows up)
    elbow_chest = BENCH_GRIP_CHEST + Vector((0.4, 0.0, 1.45 + BENCH_HOLE_SHIFT))

    def too_deep(elbow):
        # (anim_qa elbow_back: 0.77-0.79 on Muscular and BigBuff, limit 0.75) the elbows no further than this behind the
        # shoulders toward the floor at the touch
        return 20.0 * max(0.0, elbow.z - BENCH_ELBOW_DEPTH)

    def touch_pref(w, angles):
        elbow = joint_point(w, "LeftElbow")
        point = (w["LeftUpperArm"].to_3x3() @ Vector((0, 0, 1))).normalized()
        return (BENCH_FOREARM_UPRIGHT * forearm_up(w) + BENCH_TUCK * (elbow - elbow_chest).length
                + max(0.0, elbow.x + 1.35) + 0.4 * (1 - point.dot(ELBOW_POINT)) + too_deep(elbow))
    touch = None
    for start in ({"raise": r, "swing": s, "twist": tw, "elbow": 98.0}
                  for r in (20, 40, 60, 80) for s in (-30, -15, 0, 15) for tw in (-60, -40, -20, 0, 20)):
        a, c = solve(BENCH_GRIP_CHEST, start, touch_pref)
        if touch is None or c < touch[1]:
            touch = (a, c)
    table = [touch[0]]
    elbow_touch = joint_point(forward_kinematics(Matrix.Identity(4), dict(body, **arms(touch[0]))), "LeftElbow")
    lockout = BENCH_GRIP_LOCKOUT
    if RIG == "v2" and BENCH_REACH_LOCK_V2:
        # (v2, 2026-12-07, user: the 59 kg's hands "slide into a different position of the bar instead of grabbing the
        #  same spot": its straight arms can't reach the lockout spot 2.2 out, so the nearest reach pulled the hands in
        #  along the bar to 1.84 at the top and out to 2.19 at the chest. The lockout spot comes toward the shoulder
        #  (same 2.2 out, only up/down and head/feet change) until the straight arms reach it: one spot on the bar all rep)
        shoulder = joint_point(forward_kinematics(Matrix.Identity(4), dict(body, **arms(touch[0]))), "LeftShoulder")
        start = dict(BENCH_LOCKOUT_ANGLES)
        # (2026-12-09: and UP to that reach too. 2.45 over the shoulders is the cartoon arm's lockout: the 120 kg
        #  body's longer arms reached it with the elbows still 53-64 degrees bent, a lockout that never locked out.
        #  The first aim is now far above every body, so each one ends just inside ITS OWN straight reach.)
        lockout = Vector((lockout.x, lockout.y, -9.0))
        for _ in range(6):
            a0, _c = solve(lockout, start, lambda w, angles: 0.0)
            g0 = bench_grip_of(forward_kinematics(Matrix.Identity(4), dict(body, **arms(a0))), "Left")
            miss = (g0 - lockout).length
            print("BENCH LOCKOUT REACH target %s reached %s miss %.3f" % (tuple(round(v, 3) for v in lockout),
                                                                         tuple(round(v, 3) for v in g0), miss))
            if miss < 0.01:
                break
            reach = (g0 - shoulder).length - BENCH_REACH_MARGIN_V2
            dx = lockout.x - shoulder.x
            yz = Vector((0.0, lockout.y - shoulder.y, lockout.z - shoulder.z))
            k = math.sqrt(max(0.0, reach * reach - dx * dx)) / max(1e-6, yz.length)
            lockout = Vector((lockout.x, shoulder.y + yz.y * k, shoulder.z + yz.z * k))
            start = a0
    for i in range(steps - 1, -1, -1):
        u = smooth(i / steps)

        prev = table[-1]

        def follow(w, angles, u=u, prev=prev):
            # the elbow keeps under the bar (forearm upright) and straightens toward the top
            elbow = joint_point(w, "LeftElbow")
            c = (u * BENCH_FOREARM_UPRIGHT * forearm_up(w) + 0.3 * u * (elbow - elbow_touch).length
                 + (1 - u) ** 2 * 0.01 * max(0.0, angles["elbow"]) + too_deep(elbow))
            if RIG == "v2":
                # (v2, 2026-12-06: with the arm straight at lockout its twist is free and the 59 kg max's last step
                #  flipped the shoulder 220 degrees in one frame: stay near the step before)
                c += BENCH_KEEP_V2 * sum(abs(angles[k] - prev[k]) for k in ARM_KEYS)
            return c
        a, _ = solve(lockout.lerp(BENCH_GRIP_CHEST, u), table[-1], follow, (8, 4, 2, 1, 0.5, 0.25))
        table.append(a)
    table.reverse()
    return table


_BENCH = None

def bench_pose(t):
    global _BENCH
    if _BENCH is None:
        _BENCH = _bench_table()
    body, table = _BENCH
    a, b, c, d = BENCH_PHASES
    u = 0.0 if t < a or t >= d else (t - a) / (b - a) if t < b else 1.0 if t < c else 1.0 - (t - c) / (d - c)
    pose = dict(body)
    pose.update(arms(lerp_angles(table, max(0.0, min(1.0, u)))))
    if MODERN:
        pose.update(bench_wrists(pose))
    return pose

# ---- Deadlift. The lifter stands behind the floor bar facing it (StationPoses):
# root at standing height, the bar's centre 0.6 in front (-Z) and 2.0 down.
DEADLIFT_LENGTH = 6.0
# Phases (s): stand, hinge down to the bar, set, pull, hold at lockout,
# lower, let go, stand up, rest. The bar is in the hands from grip to release.
DEADLIFT_PHASES = (0.5, 1.5, 1.8, 2.9, 3.3, 4.2, 4.4, 5.2)
DEADLIFT_BAR_HELD = (1.6, 4.3)
DEADLIFT_BAR = Vector((-1.5, 1.0 - HRP_STAND_Y, -0.6))      # left hand centre on the floor bar (its centre 1.0 up)
# v2 (the live muscle body, user 2026-12-06 "Earlier plan"): plates x1.15, the floor bar's centre 1.15 up (the 2026-12-04
# sweep: hips 0.63 over the knees, back 43 degrees; 1.3+ turns into a stiff-legged pull)
FLOOR_BAR_Y = 1.15 if RIG == "v2" else 1.0
# (2026-12-08, user after the Studio video: "going down with open hands, then gripping the bar, then sets up then the bar
#  moves") the v2 deadlift was solved for a bar 1.15 above the floor (bigger plates were planned for the bigger
#  skeleton), but the game's plates are 1.0 in radius on every body (BarLoad.FullPlateRadius; Barbell_02 kept the plate
#  sizes), so the bar lay 0.15 under the hands and slid up into them as they closed. The hands now go down to where the
#  bar really lies and it stays still until the pull. FLOOR_BAR_V2=1.15: the old height.
if RIG == "v2":
    FLOOR_BAR_Y = float(os.environ.get("FLOOR_BAR_V2", "1.0"))
DEADLIFT_BAR = Vector((-1.5 * _LH["CLASS_WIDTH"], FLOOR_BAR_Y - HRP_STAND_Y, -0.6))   # (the grip wider with the class)
# (2026-12-09, tried and taken out: widening this by the fat body's 0.14 x fat arm shift. The hands' spot on the bar
#  comes from the set position's solve, not from this x, so the arms stayed where they were, and the wider band only
#  made the bar stand 0.08-0.11 off the fat belly at the lockout instead of 0.01. The fat 120 kg body's arms still
#  press 0.5 into its sides on the way down: anim_qa on the fat preview body, open.)
DEADLIFT_TOES_OUT = 10.0

# (v2, 2026-12-08, user: "Let's start with all of those": the 120 kg every-stat-max body's arms pressed into its own
#  lats through the whole deadlift) A THICK BODY'S ARMS HANG WIDER. The arms hung straight down from the shoulders, so
#  the forearms of the big 120 kg body sat 0.15 inside its lats standing and 0.35 at the set position (probe: "arm
#  inside UpperTorso"; the lean and the untrained bodies 0.00). A big lifter's arms are pushed out by his back and he
#  grips the bar wider: both arms are raised DL_ARM_OUT_BIG degrees out from the sides on the big every-stat-max
#  body, in every deadlift pose (set-up, pull, lockout, the walk-up's grip), nothing on the lean or untrained ones.
#  Measured on the 120 kg every-stat-max body (forearm and hand inside the torso, worst moment = the set position):
#  the angle alone helps slowly (0 deg 0.355, 8 deg 0.293, 16 deg 0.235: the forearm also lies on the outer chest), so
#  the shoulder joints also slide out DL_SHOULDER_OUT_BIG x class width (as SQUAT_RETRACT slides them back in the
#  squat): 8 deg + 0.25 leaves 0.073 (limit 0.15), 0 standing; the delts still overlap the torso (no gap, pictures).
DL_ARM_OUT_BODY = body_dim(0.0, 0.0, float(os.environ.get("DL_ARM_OUT_BIG", "8"))) if RIG == "v2" else 0.0
DL_SHOULDER_OUT = (body_dim(0.0, 0.0, float(os.environ.get("DL_SHOULDER_OUT_BIG", "0.25"))) * _LH["CLASS_WIDTH"]) if RIG == "v2" else 0.0


def _deadlift_body(torso, thigh, shin, swing=None, forward=None, grip=0.0, swing_right=None, arm_out=0.0):
    """swing: arms' forward angle relative to the torso; default hangs them straight down.
    forward: how far the whole lifter stands closer to the bar than the root part (torso rig: deadlift_forward()).
    grip (torso rig, 0..1): how far the hands have turned into the MIXED GRIP; swing_right: the right arm's own swing
    (a mixed grip puts the two hands on opposite sides of the bar, so the arms differ by a few degrees).
    arm_out (opt-in, default 0 = unchanged): both arms raised that many degrees out from the sides."""
    pose = {"Root": rx(torso), "Neck": rx(-torso * 0.45)}
    pose.update(legs(torso, thigh, shin, 0.0, DEADLIFT_TOES_OUT))
    arm_out = arm_out + DL_ARM_OUT_BODY        # (v2: a thick body's arms hang wider, round its lats; 0 elsewhere)
    pose.update(arms({"raise": arm_out, "swing": -torso if swing is None else swing, "twist": 0.0, "elbow": 0.0}))
    if swing_right is not None:
        pose["RightShoulder"] = rz(arm_out) @ rx(swing_right) if arm_out else rx(swing_right)
    if DL_SHOULDER_OUT:                        # (v2: a thick body's shoulder joints slide out round its chest and lats)
        pose["LeftShoulder"] = T((-DL_SHOULDER_OUT, 0, 0)) @ pose["LeftShoulder"]
        pose["RightShoulder"] = T((DL_SHOULDER_OUT, 0, 0)) @ pose["RightShoulder"]
    if grip:
        pose.update(mixed_grip_wrists(grip))
    pose = plant_feet(pose)
    f = deadlift_forward() if forward is None else forward
    if f:
        pose["Root"] = T((0, 0, -f)) @ pose["Root"]
    return pose


# ---- The deadlift's MIXED GRIP (torso rig; user 2026-11-13: "make sure one hand is facing forward other is back ...
# the fingers are actually wrapped around grabbing it"). The hands hang palm-in; a quarter turn of each wrist (the
# same turn, the hands being mirrored) turns the LEFT palm forward (under-hand, thumb out) and the RIGHT palm back
# (over-hand, thumb in). The bar then sits in the fingers (the "Grip" hand swap's hole, build_cartoon_hands_04.py:
# hand space (0, -0.197, -0.40)), not at the hand's centre: GRIP_POINT is that hole in the hand part's own frame (palm
# side +X on the left hand, -X on the right; down -Y), at the middle build's hand size (Fit, 1.22). Each build's own
# hand size moves it by up to ~0.1 (Skinny 1.05 ... Big and buff 1.58): the game's per-build hand IK takes that up.
GRIP_HAND_SIZE = 1.22
GRIP_POINT = Vector((0.135 * GRIP_HAND_SIZE + 0.07, -(0.34 * GRIP_HAND_SIZE - 0.125), 0.0))


def mixed_grip_wrists(g):
    return {"LeftWrist": ry(90.0 * g), "RightWrist": ry(90.0 * g)}


def grip_point(w, side):
    """Where this hand holds the bar (torso rig: the Grip hole; other rigs: the hand's centre), root part's frame."""
    if not MODERN:
        return w[side + "Hand"].to_translation()
    if RIG == "v2":
        return w[side + "Hand"] @ muscle_grip_local("Grip", side)
    return w[side + "Hand"] @ Vector((GRIP_POINT.x if side == "Left" else -GRIP_POINT.x, GRIP_POINT.y, 0.0))


DEADLIFT_BAR_RIGHT = Vector((-DEADLIFT_BAR.x, DEADLIFT_BAR.y, DEADLIFT_BAR.z))


def _right_swing_onto(torso, thigh, shin, swing, fwd, target_z=None, grip=1.0, arm_out=0.0):
    """The right arm's swing that puts its grip on the bar (target_z: only on that bar path line, by bisection)."""
    def body(s):
        return forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin, swing, fwd, grip, s, arm_out))
    if target_z is not None:
        lo, hi = -torso - 60.0, -torso + 80.0
        for _ in range(40):
            mid = (lo + hi) / 2
            if grip_point(body(mid), "Right").z > target_z:
                lo = mid
            else:
                hi = mid
        return (lo + hi) / 2
    miss = lambda s: (grip_point(body(s), "Right") - DEADLIFT_BAR_RIGHT).length
    s = min(range(-60, 121, 4), key=miss) + 0.0
    for step in (2, 1, 0.5, 0.25, 0.1, 0.05):
        s = min((s - step, s, s + step), key=miss)
    return s


# ---- The torso rig's deadlift set-up (2026-11-13, References/Character Animation Quality.md "Deadlift").
# The block rig's solve (arms hanging straight down onto the bar, hips above the knees) on the torso rig (torso x1.35,
# arms x1.2, block legs) leaned the SHINS BACKWARD (knees 0.49 behind the ankles), sat the hips 1.23 behind the feet and
# left the bar 0.48 ahead of the midfoot: the "sitting back, hips out" set-up. Measured: with this torso, these arms
# and these legs no pose has upright shins, hips above the knees AND the shoulders just over the bar (the arms were too
# short for the torso; the user then chose arms x1.5, lifter_heights.py). This solve asks for real technique - the
# bar against the shins over the midfoot, shins angled slightly forward, hips above the knees, straight arms, the
# shoulders just over the bar - and gets as close as the skeleton allows. With arms x1.5 and the bar held in the
# fingers (the mixed grip below): shins upright, the bar 0.25 ahead of the midfoot (the thick cartoon shins never let
# it sit exactly over it), hips 0.44 above the knees (at most 0.45: higher reads as a stiff-legged pull), back 31
# degrees, arms near vertical (left 9 back, right 1), shoulders 0.20 over the bar. (Without the midfoot rule the shins
# lean forward and the bar ends up over the toes, 0.52 ahead: it read as a squat, 2026-11-13 comparison.)
# deadlift_forward() (0.23) moves the whole lifter that much closer to the bar than the root part (the game's floor bar
# stays 0.6 in front of the root part; no game change).
DEADLIFT_SHIN_CLEARANCE = 0.36    # the thickest shin's front (Fat 0.25, CartoonBodies_05) + bar radius 0.07 + a hair
if RIG == "v2":
    DEADLIFT_SHIN_CLEARANCE = 0.30 * _LH["CLASS_WIDTH"] + 0.11    # (the Max muscle body's shin front 0.30 + the v2 bar 0.10 + 0.01)
    # (2026-12-07, THICKNESS BY CLASS: this body's own shin front: plain 0.27, lean every-stat-max 0.21, big 0.32)
    DEADLIFT_SHIN_CLEARANCE = body_dim(0.27, 0.21, 0.32) * _LH["CLASS_WIDTH"] + 0.11
    # (2026-12-09, the fat body: its shin's front at the floor bar's height is 0.106 further forward at full fat,
    #  fat01.npz LeftLowerLeg; in Studio the bar sat 0.03-0.05 inside the fat 120 kg shin at the floor)
    DEADLIFT_SHIN_CLEARANCE += 0.106 * FAT_V2 * _LH["CLASS_WIDTH"]
DEADLIFT_MIDFOOT = 0.12            # half way from heel to toe, ahead of the ankle (all six CartoonBodies_05 feet)
if RIG == "v2":
    DEADLIFT_MIDFOOT = 0.195 * _LH["CLASS_WIDTH"]   # (the muscle body's feet: heel 0.22 behind, toe 0.61 ahead of the ankle)
DEADLIFT_BAR_OVER_FOOT = 0.25      # the bar at most this far ahead of the midfoot (thick cartoon shins: never exactly over it)
DEADLIFT_WANT = {"shin_lean": 0.15, "hip_above_knee": 0.3, "shoulder_ahead": 0.15}
DEADLIFT_HIPS_HIGHEST = 0.45       # hips above the knees by at most this (higher reads as a stiff-legged deadlift)
_DL_FIT = None


def _dl_numbers(w):
    """Set-up numbers of a posed body (root part's frame; the lifter faces -Z)."""
    ank, knee, hip = joint_point(w, "LeftAnkle"), joint_point(w, "LeftKnee"), joint_point(w, "LeftHip")
    bar_y = DEADLIFT_BAR.y
    u = (bar_y - ank.y) / max(1e-6, knee.y - ank.y)
    shin_z = ank.z + (knee.z - ank.z) * u                       # the shin's line at the bar's height
    top = w["LeftUpperArm"] @ Vector((0, JOINTS["LeftShoulder"][3][1], 0))     # top of the upper arm
    return {"shin_lean": ank.z - knee.z, "hip_above_knee": hip.y - knee.y,
            "bar_gap": (shin_z - DEADLIFT_SHIN_CLEARANCE) - DEADLIFT_BAR.z,    # + = the bar clear of the shin
            "shoulder_ahead": DEADLIFT_BAR.z - top.z, "bar_ahead_of_midfoot": (ank.z - DEADLIFT_BAR.z) - DEADLIFT_MIDFOOT}


def _solve_deadlift_torso():
    """(torso, thigh, shin, swing, forward) of the torso rig's set-up: the hands on the bar (straight arms), the bar
    against the shins, then as close to DEADLIFT_WANT as the body allows (upright shins first)."""
    def complete(torso, thigh, shin):
        # forward: the bar exactly against the shins (bar_gap 0); swing: the straight arm closest to the bar
        w0 = forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin, None, 0.0))
        fwd = _dl_numbers(w0)["bar_gap"]                 # (the body moving forward closes the gap one for one)
        miss = lambda s: (grip_point(forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin, s, fwd, 1.0)),
                                     "Left") - DEADLIFT_BAR).length
        s = min(range(-60, 121, 4), key=miss) + 0.0
        for step in (2, 1, 0.5, 0.25, 0.1, 0.05):
            s = min((s - step, s, s + step), key=miss)
        return [torso, thigh, shin, s, fwd]

    def cost(v):
        full = complete(*v)
        w = forward_kinematics(Matrix.Identity(4), _deadlift_body(*full, 1.0))
        n = _dl_numbers(w)
        c = 20 * (grip_point(w, "Left") - DEADLIFT_BAR).length
        c += 3 * abs(n["shin_lean"] - DEADLIFT_WANT["shin_lean"])
        c += 5 * max(0.0, DEADLIFT_WANT["hip_above_knee"] - n["hip_above_knee"])
        c += 3 * max(0.0, n["hip_above_knee"] - DEADLIFT_HIPS_HIGHEST)       # (not a stiff-legged pull either)
        c += 2 * abs(n["shoulder_ahead"] - DEADLIFT_WANT["shoulder_ahead"])
        c += 6 * max(0.0, n["bar_ahead_of_midfoot"] - DEADLIFT_BAR_OVER_FOOT)
        return c
    # the hand-on-bar term couples all three angles, so single-angle steps stall: steps along every direction of the
    # 3 angles (26), from a few starts; the best wins
    moves = [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if (a, b, c) != (0, 0, 0)]
    found = []
    for start in ([-60.0, 68.0, -5.0], [-45.0, 60.0, -15.0], [-35.0, 70.0, -20.0], [-52.0, 55.0, -10.0]):
        v, best = start, cost(start)
        for step in (8, 4, 2, 1, 0.5, 0.25, 0.1):
            improved = True
            while improved:
                improved = False
                for m in moves:
                    w = [v[i] + m[i] * step for i in range(3)]
                    c = cost(w)
                    if c < best - 1e-7:
                        v, best, improved = w, c, True
        found.append((best, v))
    best, v = min(found)
    full = complete(*v)
    full.append(_right_swing_onto(full[0], full[1], full[2], full[3], full[4]))     # [5]: the right arm (mixed grip)
    return full, best


def _dl_fit():
    global _DL_FIT
    if _DL_FIT is None:
        _DL_FIT = _solve_deadlift_torso()[0]
    return _DL_FIT


def deadlift_forward():
    """How far the lifter stands closer to the floor bar than the root part (torso rig only; 0 elsewhere)."""
    return _dl_fit()[4] if MODERN else 0.0

# ---- (v2, 2026-12-07, user: "Yes, fix it" on the heavy bodies' bar running through the thighs at the lockout) THE BAR
# STAYS IN FRONT OF THIS BODY'S OWN LEGS AND HIPS. The bar's path was one straight line up, DEADLIFT_BAR.z in front of
# the root part: right against the shins, but the thighs and hips stand further forward than the shins (the 120 kg
# every-stat-max thigh 0.84 against a 0.43 shin), so higher up the bar's surface ran 0.12-0.19 inside the hips of every
# body at the lockout and up to 0.30 inside the thighs of the 83-120 kg every-stat-max bodies (anim_qa QA_BAR_GAP
# "[LEGGAP]"). Now the bar comes forward round the knees and slides up the thighs as a real bar does: at each moment
# the solver takes this body's real thigh and hip points (the installed key shapes, the lean and the big set blended by
# class as the game blends them, moved rigidly with their parts as the game moves them), finds the front-most point at
# the bar's height between the hands and keeps the bar's surface DL_BAR_CLEAR in front of it. Nothing changes at the
# floor (the push fades in over the first DL_PUSH_RAMP studs of the pull), so the set position and Setup_Deadlift stay
# exactly as they were; only the straight arms swing a little further forward higher up. DL_THIGH_PUSH=0: the old path.
DL_THIGH_PUSH = RIG == "v2" and os.environ.get("DL_THIGH_PUSH", "1") == "1"
DL_BAR_CLEAR = float(os.environ.get("DL_BAR_CLEAR", "0.012"))
DL_PUSH_RAMP = float(os.environ.get("DL_PUSH_RAMP", "0.25"))
DL_BAND = float(os.environ.get("DL_BAND", "0.06"))          # (the bar's radius + this, above and below its centre)
_DL_BODY = None
# (v2, 2026-12-09, user, on the fat 120 kg body's lockout: "one arm is all the way going foward this is not like a normal
# deadlift, you know what a normal deadlift looks like fix it") A fat body's belly and thighs reach far further forward
# than its arms are long: held clear in front of all of it, the bar stood so far out that the straight arms reached
# 35-40 degrees forward. A real heavy lifter's bar PRESSES INTO the soft belly and thighs and his arms hang near
# straight down. DL_FAT_PRESS: the share of the fat layer the bar may press into (the path is kept clear of the body
# with only the rest of its fat on); 0 = clear of all of it, as before.
# Measured on the fat 120 kg body at the lockout (arms forward of straight down / the bar's back edge inside the fat):
# clear of everything and leaning back 12 degrees 46 / 0; upright (DL_FAT_LEAN 2) 36 / 0; upright with 0.35 pressed
# 28 / 0.10; with 0.8 belly, 0.5 thighs 23 / 0.16. A thin 59 kg body's arms are 29 forward. Chosen: thighs 0.35, belly
# 0.5: about a regular body's arms, the bar about half its thickness into the fat.
# DL_FAT_PRESS is the thighs' share, DL_FAT_PRESS_BELLY the belly's (the LowerTorso piece): the belly hangs OVER a
# heavy lifter's bar, so the bar goes further into it.
DL_FAT_PRESS = float(os.environ.get("DL_FAT_PRESS", "0.35")) if RIG == "v2" else 0.0
DL_FAT_PRESS_BELLY = float(os.environ.get("DL_FAT_PRESS_BELLY", "0.5")) if RIG == "v2" else 0.0


def _dl_body():
    """(v2) this body's hip and thigh points, each relative to its part's joint (Roblox axes, the class's size)."""
    global _DL_BODY
    if _DL_BODY is None:
        _DL_BODY = []
        key = "g%s_%s_%s.npz" % ((min(("0", "0.5", "1"), key=lambda v: abs(float(v) - MUSCLE_STATS)),) * 3)
        big_f, lean_f = os.path.join(r"D:/ClaudeScratch/keys_v3", key), os.path.join(r"D:/ClaudeScratch/keys_v3_lean", key)
        if DL_THIGH_PUSH and os.path.exists(big_f):
            import numpy as np
            big = np.load(big_f)
            lean = np.load(lean_f) if os.path.exists(lean_f) else big
            th = _LH["CLASS_THICK"]
            size = np.array((_LH["CLASS_WIDTH"], _LH["CLASS_HEIGHT"], _LH["CLASS_WIDTH"]))
            # (2026-12-09, the fat body: its belly and thighs, the same points moved by the fat offsets x this body's
            #  fat amount, as the game adds them before the class size; without it the bar ran 0.20-0.26 inside the
            #  fat 120 kg body's belly from mid-thigh to the lockout, Studio)
            fat_f = r"D:/ClaudeScratch/fatbody/fat01.npz"
            fat = np.load(fat_f) if FAT_V2 > 0 and os.path.exists(fat_f) else None
            if FAT_V2 > 0 and fat is None:
                print("WARNING: no fat offsets at %s; the deadlift path is the thin body's" % fat_f)
            for part_, joint_ in (("LowerTorso", "Root"), ("LeftUpperLeg", "LeftHip"), ("RightUpperLeg", "RightHip")):
                p = lean[part_ + "_P"] * (1.0 - th) + big[part_ + "_P"] * th - big["J_" + joint_]
                if fat is not None:
                    p = p + fat[part_ + "_D"] * FAT_V2 * (1.0 - (DL_FAT_PRESS_BELLY if part_ == "LowerTorso" else DL_FAT_PRESS))
                _DL_BODY.append((part_, joint_, np.stack((-p[:, 0], p[:, 2], p[:, 1]), axis=1) * size))
    return _DL_BODY


def _dl_posed_points(w):
    """Those points where the posed body `w` has them (root part's frame): rigid parts, as in the game."""
    import numpy as np
    out = []
    for part_, joint_, rel in _dl_body():
        r = np.array(w[part_].to_3x3())
        out.append(rel @ r.T + np.array(joint_point(w, joint_)[:]))
    return np.concatenate(out) if out else None


# ---- (v2, 2026-12-09) THE BENCH BAR COMES DOWN ONTO THIS BODY'S OWN CHEST. The touch was a rule (0.70 under the
# shoulders' plane + the chest's front from three measured bodies): in the game the bar stopped 0.14 studs ABOVE the
# chest of the untrained 53 and 59 kg bodies and 0.10 above the untrained 83 kg one (Studio, the chest's real points
# under the bar), and 0.04 inside the fat 120 kg chest. Now, as the deadlift does with the thighs, the solver takes the
# body's real chest and belly points (key shapes, lean and big blended by class, plus the fat offsets) as they lie on
# the bench, finds the highest one under the bar between the hands and rests the bar's surface BENCH_TOUCH_CLEAR_V2
# above it. BENCH_TOUCH_BODY_V2=0: the old rule.
BENCH_TOUCH_CLEAR_V2 = float(os.environ.get("BENCH_TOUCH_CLEAR_V2", "0.005"))


def _bench_chest_bar_z():
    """(v2) the bar's centre at the touch (root part's frame: up to the ceiling is -Z), or None without the key shapes."""
    key = "g%s_%s_%s.npz" % ((min(("0", "0.5", "1"), key=lambda v: abs(float(v) - MUSCLE_STATS)),) * 3)
    big_f, lean_f = os.path.join(r"D:/ClaudeScratch/keys_v3", key), os.path.join(r"D:/ClaudeScratch/keys_v3_lean", key)
    if not os.path.exists(big_f):
        return None
    import numpy as np
    big = np.load(big_f)
    lean = np.load(lean_f) if os.path.exists(lean_f) else big
    fat_f = r"D:/ClaudeScratch/fatbody/fat01.npz"
    fat = np.load(fat_f) if FAT_V2 > 0 and os.path.exists(fat_f) else None
    th = _LH["CLASS_THICK"]
    size = np.array((_LH["CLASS_WIDTH"], _LH["CLASS_HEIGHT"], _LH["CLASS_WIDTH"]))
    w = forward_kinematics(Matrix.Identity(4), _bench_legs())
    pts = []
    for part_, joint_ in (("UpperTorso", "Waist"), ("LowerTorso", "Root")):
        p = lean[part_ + "_P"] * (1.0 - th) + big[part_ + "_P"] * th - big["J_" + joint_]
        if fat is not None:
            p = p + fat[part_ + "_D"] * FAT_V2
        rel = np.stack((-p[:, 0], p[:, 2], p[:, 1]), axis=1) * size
        pts.append(rel @ np.array(w[part_].to_3x3()).T + np.array(joint_point(w, joint_)[:]))
    pts = np.concatenate(pts)
    # (the round bar resting on the chest: for each point under it, how high the bar's centre must be to just clear
    #  that point, sqrt(r^2 - d^2) above it for a point d along the body from the bar's line; the highest of those.
    #  A flat band r + 0.06 wide, tried first, left the bar 0.06-0.07 above the chest in the game.)
    along = near_y = pts[:, 1] - BENCH_GRIP_CHEST.y
    under = (abs(along) < BAR_R_V2) & (abs(pts[:, 0]) <= BENCH_GRIP_X)
    if not under.any():
        return None
    centre_up = float((-pts[under, 2] + np.sqrt(BAR_R_V2 ** 2 - along[under] ** 2)).max())
    # (2026-12-12, the in-game chest (pass 3 + real pec slabs, MuscleBody.shapeChest) is not in the key shapes: the old
    #  pec pieces there stand further forward. BENCH_TOUCH_DROP = how far the chest's front under the bar moved back in
    #  the game for this class and training (measured in Studio, studs); the bar comes down that much further.)
    return -(centre_up + BENCH_TOUCH_CLEAR_V2 - float(os.environ.get("BENCH_TOUCH_DROP", "0")))


if RIG == "v2" and os.environ.get("BENCH_TOUCH_BODY_V2", "1") == "1":
    _z = _bench_chest_bar_z()
    if _z is None:
        print("WARNING: no key shapes for the bench touch; the old rule's height is used")
    else:
        print("BENCH TOUCH v2: bar centre %.3f above the root (the old rule: %.3f)" % (-_z, -BENCH_GRIP_CHEST.z))
        BENCH_GRIP_CHEST = Vector((BENCH_GRIP_CHEST.x, BENCH_GRIP_CHEST.y, _z))


def _dl_bar_z(pts, grip):
    """Where the bar's centre may be (z; the lifter faces -Z) with the hand's bar point at `grip`: on the old straight
    path, or in front of the legs and hips at that height if they reach further forward."""
    if pts is None:
        return DEADLIFT_BAR.z
    near = pts[(abs(pts[:, 1] - grip.y) <= BAR_R_V2 + DL_BAND) & (abs(pts[:, 0]) <= abs(DEADLIFT_BAR.x))]
    if not len(near):
        return DEADLIFT_BAR.z
    z = min(DEADLIFT_BAR.z, float(near[:, 2].min()) - BAR_R_V2 - DL_BAR_CLEAR)
    return DEADLIFT_BAR.z + (z - DEADLIFT_BAR.z) * smooth(max(0.0, min(1.0, (grip.y - DEADLIFT_BAR.y) / DL_PUSH_RAMP)))


# (v2, 2026-12-08) THE HANDS STAY ON ONE SPOT OF THE BAR (user 2026-12-07, on the bench: the arms "slide into a different
# position of the bar instead of grabbing the same spot continuously"; found in the Studio play test of the deadlift:
# the hands were 4.62 apart at the floor and 5.19 at the lockout on the 120 kg body, 0.29 along the bar each). The arms'
# angle out from the sides was a fixed number (5 degrees more at the lockout, for the cartoon body's shorts), and an arm
# raised out swings its hand sideways as it swings forward. Now, while the bar is held, the angle is whatever keeps the
# left hand's bar point exactly as far from the middle as at the set position (DL_KEEP_X=0: the old fixed angle).
DL_KEEP_X = RIG == "v2" and os.environ.get("DL_KEEP_X", "1") == "1"
_DL_SET_X = None


def _deadlift_on_bar_path(torso, thigh, shin, arm_out=0.0):
    """(v2) the bar path pose with the hands kept on their spot of the bar: see _deadlift_on_bar_path_at."""
    global _DL_SET_X
    if not DL_KEEP_X:
        return _deadlift_on_bar_path_at(torso, thigh, shin, arm_out)

    def left_x(pose):
        return abs(grip_point(forward_kinematics(Matrix.Identity(4), pose), "Left").x)
    if _DL_SET_X is None:
        _DL_SET_X = left_x(_deadlift_on_bar_path_at(*list(_dl_fit()[:3]), 0.0))      # (the set position's own grip)
    lo, hi = -DL_ARM_OUT_BODY - 6.0, 24.0             # (the extra angle out; more = the hands further apart)
    pose = None
    for _ in range(14):
        mid = (lo + hi) / 2
        pose = _deadlift_on_bar_path_at(torso, thigh, shin, mid)
        if left_x(pose) < _DL_SET_X:
            lo = mid
        else:
            hi = mid
    return pose


def _deadlift_on_bar_path_at(torso, thigh, shin, arm_out=0.0):
    """While the bar is held: straight arms swung just enough to keep the hands (the
    bar) on a vertical path DEADLIFT_BAR.z in front of the feet, so the bar slides up
    the front of the shins and thighs instead of passing through them (bisection).
    arm_out (opt-in, default 0 = unchanged): the arms that many degrees out from the sides (Station_Deadlift's lockout).
    (v2: the path bends forward round this body's own thighs and hips, _dl_bar_z.)"""
    lo, hi = -torso - 5.0, -torso + 80.0          # more swing = hands further forward (-z)
    grip = 0.0
    if MODERN:
        lo = -torso - 60.0                        # (torso rig: the arms slant back onto the bar at the bottom)
        grip = 1.0                                # (and hold it in the mixed grip, by the Grip hole)
    pts = None
    if DL_THIGH_PUSH:
        pts = _dl_posed_points(forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin, None, None, grip,
                                                                                    None, arm_out)))
    target = DEADLIFT_BAR.z
    for _ in range(40):
        mid = (lo + hi) / 2
        w = forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin, mid, None, grip, None, arm_out))
        g = grip_point(w, "Left")
        if pts is not None:
            target = _dl_bar_z(pts, g)
        if g.z > target:
            lo = mid
        else:
            hi = mid
    left = (lo + hi) / 2
    if not MODERN:
        return _deadlift_body(torso, thigh, shin, left)
    right = _right_swing_onto(torso, thigh, shin, left, None, target, 1.0, arm_out)
    return _deadlift_body(torso, thigh, shin, left, None, 1.0, right, arm_out)

def _solve_deadlift_bottom():
    """Hip hinge that puts the straight-armed hands on the floor bar, hips above the knees. (torso rig: the set-up
    above; returns its (torso, thigh, shin))"""
    if MODERN:
        return list(_dl_fit()[:3]), 0.0

    def cost(v):
        torso, thigh, shin = v
        w = forward_kinematics(Matrix.Identity(4), _deadlift_body(torso, thigh, shin))
        c = (w["LeftHand"].to_translation() - DEADLIFT_BAR).length
        hip, knee = joint_point(w, "LeftHip"), joint_point(w, "LeftKnee")
        c += max(0.0, knee.y + 0.25 - hip.y)            # hips clearly above the knees
        c += 0.01 * abs(torso + 50)                      # prefer a ~50 degree back angle
        return c
    v, best = [-50.0, 60.0, -15.0], None
    best = cost(v)
    for step in (8, 4, 2, 1, 0.5, 0.25):
        improved = True
        while improved:
            improved = False
            for i in range(3):
                for d in (step, -step):
                    w = list(v)
                    w[i] += d
                    c = cost(w)
                    if c < best - 1e-7:
                        v, best, improved = w, c, True
    return v, best

_DEADLIFT = None

def deadlift_depth(t):
    s, down, sett, pull, hold, lower, release, up = DEADLIFT_PHASES
    if t < s or t >= up:
        return 0.0
    if t < down:
        return smooth((t - s) / (down - s))
    if t < sett:
        return 1.0
    if t < pull:
        return 1.0 - smooth((t - sett) / (pull - sett))
    if t < hold:
        return 0.0
    if t < lower:
        return smooth((t - hold) / (lower - hold))
    if t < release:
        return 1.0
    return 1.0 - smooth((t - release) / (up - release))

# Lockout with the bar: knees STRAIGHT (thigh = shin, the whole leg tilted 3 degrees
# so the hips sit just in front of the feet) and the shoulders leaning back
# (user reviews 2026-10-19). Torso + = leans back.
DEADLIFT_LOCKOUT = (12.0, -3.0, -3.0)
if RIG == "v2" and FAT_V2 > 0:
    # (v2, 2026-12-09) and a fat lifter stands UP at the lockout rather than leaning back: every degree of lean puts
    # the shoulders further behind the bar that his belly and thighs hold out in front, and the arms reach forward
    # for it. DL_FAT_LEAN: the lean left at full fat (12 at none).
    DEADLIFT_LOCKOUT = (12.0 + (float(os.environ.get("DL_FAT_LEAN", "2.0")) - 12.0) * FAT_V2, -3.0, -3.0)

# (2026-11-16, clothes count as the body, rule 17) Station_Deadlift ONLY: whenever he is upright (standing, and the bar
# at the lockout) the arms hang this many degrees out from the sides, easing to 0 as he goes down to the floor bar (the
# set position is unchanged), so the hands stay outside the singlet shorts where they flare at the hip (Skinny: the
# underhand left hand's back sank 0.15 into them at the lockout, the hanging hand 0.09 standing up; 4 degrees still left
# 0.02 at mid-thigh in the pull). Setup_Deadlift's hanging arms: setup_animations.DL_HANG_OUT. Other scripts calling
# deadlift_pose(t) / _deadlift_on_bar_path keep the old arms (default 0).
DEADLIFT_STATION_ARM_OUT = 5.0

def deadlift_pose(t, arm_out=0.0):
    global _DEADLIFT
    if _DEADLIFT is None:
        _DEADLIFT = _solve_deadlift_bottom()[0]
    u = deadlift_depth(t)
    # The top of the movement is the leaned-back lockout while the bar is held,
    # and a relaxed neutral stand before the grip and after letting go.
    held = deadlift_bar_held(t)
    top = DEADLIFT_LOCKOUT if held else (0.0, 0.0, 0.0)
    torso, thigh, shin = (blend(top[i], _DEADLIFT[i], u) for i in range(3))
    if held:
        return _deadlift_on_bar_path(torso, thigh, shin, arm_out * (1.0 - u))
    if MODERN and u > 0:
        # (torso rig) the arms reach for the bar on the way down (and leave it on the way up): at the bottom they hang
        # slanted onto the bar, not straight down
        reach = _dl_fit()[3] + (_DEADLIFT[0] - torso)            # the bottom's slant, kept as the torso turns
        reach_right = _dl_fit()[5] + (_DEADLIFT[0] - torso)
        g = smooth(u)                                             # (the hands turn into the mixed grip as they reach)
        return _deadlift_body(torso, thigh, shin, blend(-torso, reach, g), None, g, blend(-torso, reach_right, g),
                              arm_out * (1.0 - u))
    return _deadlift_body(torso, thigh, shin, arm_out=arm_out * (1.0 - u))

def deadlift_bar_held(t):
    return DEADLIFT_BAR_HELD[0] <= t < DEADLIFT_BAR_HELD[1]

# Each animation: length (s), pose(t), and when the bar is in the hands (else it
# stays where it rests). The bar's centre is the midpoint of the hands.
ANIMATIONS = {
    "Squat": {"length": SQUAT_LENGTH, "pose": squat_pose, "held": lambda t: True},
    "Bench": {"length": BENCH_LENGTH, "pose": bench_pose, "held": lambda t: True},
    "Deadlift": {"length": DEADLIFT_LENGTH, "pose": lambda t: deadlift_pose(t, DEADLIFT_STATION_ARM_OUT),
                 "held": deadlift_bar_held},
}

# ---------------------------------------------------------------- Roblox KeyframeSequence writer
def _cframe_xml(m):
    p = m.to_translation()
    r = m.to_3x3()
    vals = [p.x, p.y, p.z] + [r[i][j] for i in range(3) for j in range(3)]
    tags = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return "".join(f"<{tag}>{v:.6f}</{tag}>" for tag, v in zip(tags, vals))

def export(name):
    """Writes art/animations/Station_<name>.rbxmx (a looping KeyframeSequence, Action priority)."""
    anim = ANIMATIONS[name]
    refs = iter(range(1, 1_000_000))
    out = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" '
           'xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
           'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
           f'<Item class="KeyframeSequence" referent="RBX{next(refs)}"><Properties>'
           f'<float name="AuthoredHipHeight">{AUTHORED_HIP_HEIGHT:g}</float><bool name="Loop">true</bool>'
           f'<string name="Name">Station_{name}</string><token name="Priority">2</token>'
           f'</Properties>']
    children = {}
    for joint, (parent, child, c0, c1) in JOINTS.items():
        children.setdefault(parent, []).append((child, joint))

    def pose_xml(part, transforms):
        joint = CHILD_JOINT.get(part)
        m = transforms.get(joint, Matrix.Identity(4)) if joint else Matrix.Identity(4)
        s = (f'<Item class="Pose" referent="RBX{next(refs)}"><Properties>'
             f'<CoordinateFrame name="CFrame">{_cframe_xml(m)}</CoordinateFrame>'
             f'<token name="EasingDirection">0</token><token name="EasingStyle">0</token>'
             f'<string name="Name">{part}</string><float name="Weight">1</float></Properties>')
        for child, _ in children.get(part, []):
            s += pose_xml(child, transforms)
        return s + "</Item>"

    steps = int(round(anim["length"] / SAMPLE_STEP))
    for i in range(steps + 1):
        t = i * SAMPLE_STEP
        out.append(f'<Item class="Keyframe" referent="RBX{next(refs)}"><Properties>'
                   f'<string name="Name">Keyframe</string><float name="Time">{t:.3f}</float></Properties>')
        out.append(pose_xml("HumanoidRootPart", anim["pose"](t)))
        out.append("</Item>")
    out.append("</Item></roblox>")
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, f"Station_{name}.rbxmx")
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    return path, steps + 1

# ---------------------------------------------------------------- Blender preview
TO_BLENDER = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

def preview(name, base, shift=Matrix.Identity(4)):
    """Keyframes a preview rig (collection PREVIEW_<name>, objects <name>_<Part>) for one
    loop of the animation. base: the root part's matrix, rack-local Roblox (see
    PREVIEW_BASES). shift: a Blender-space offset, to line several stations up."""
    import bpy, bmesh
    anim = ANIMATIONS[name]
    coll_name = "PREVIEW_" + name
    old = bpy.data.collections.get(coll_name)
    if old:
        for o in list(old.objects):
            bpy.data.objects.remove(o, do_unlink=True)
        bpy.data.collections.remove(old)
    coll = bpy.data.collections.new(coll_name)
    bpy.context.scene.collection.children.link(coll)

    def mat(nm, rgb):
        m = bpy.data.materials.get(nm) or bpy.data.materials.new(nm)
        m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        m.diffuse_color = (*rgb, 1)
        return m
    colours = {"Torso": mat("Rig_Torso", (0.15, 0.35, 0.75)), "Limb": mat("Rig_Limb", (0.85, 0.85, 0.82)),
               "Head": mat("Rig_Head", (0.95, 0.8, 0.2)), "Leg": mat("Rig_Leg", (0.1, 0.25, 0.6))}
    objs = {}
    for part, size in SIZES.items():
        if part == "HumanoidRootPart":
            continue
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((*size, 1)))
        me = bpy.data.meshes.new("Rig_" + part)
        bm.to_mesh(me); bm.free()
        kind = "Torso" if "Torso" in part else "Head" if part == "Head" else "Leg" if ("Leg" in part or "Foot" in part) else "Limb"
        me.materials.append(colours[kind])
        o = bpy.data.objects.new(f"{name}_{part}", me)
        o.rotation_mode = "QUATERNION"
        coll.objects.link(o)
        objs[part] = o

    scene = bpy.context.scene
    scene.render.fps = FPS
    frames = int(round(anim["length"] * FPS))
    scene.frame_start, scene.frame_end = 1, frames
    for f in range(0, frames + 1, 3):
        t = f / FPS
        world = forward_kinematics(base, anim["pose"](t))
        for part, o in objs.items():
            m = shift @ TO_BLENDER @ world[part]
            o.matrix_world = m
            o.keyframe_insert("location", frame=f + 1)
            o.keyframe_insert("rotation_quaternion", frame=f + 1)
    return coll, objs

# Where StationPoses puts the root part (rack-local, Roblox), and where the bar
# rests when not held (StationVisuals / StationLayout). Keep in step with those.
FACE_RACK = Matrix.Rotation(math.pi, 4, "Y")
BENCH_HEAD_UP = forward_kinematics(Matrix.Identity(4), {})["Head"].to_translation().y   # head centre above the root
                                                                                       # (1.886 taller, 1.586 block)
PREVIEW_BASES = {
    "Squat": T((0, HRP_STAND_Y, -1.0)) @ FACE_RACK,
    "Bench": T((0, BENCH_ROOT_HEIGHT, -0.3 - BENCH_HEAD_UP)) @ rx(90),
    "Deadlift": T((0, HRP_STAND_Y, -4.8)) @ FACE_RACK,
}
# Where the cartoon lifters' J-cups hold the bar (the rack's holes are 0.175 apart; game code: StationLayout).
#   taller (2026-11-12): the squat cups 0.70 higher (4 holes, bar 4.365), the bench cups 0.175 higher (3.315).
#   torso (2026-11-13): the squat cups 0.525 higher (3 holes, bar 4.19): the bar on this rig's back stands at 4.31,
#     so 4.365 would sit above it (they could only lift it on tiptoe); 4.19 is just under it, a slight knee bend
#     (user 2026-11-08: "the height of their shoulder blades"; the block rig's bar was 0.05 under its back, 3.715).
#     The bench cups stay 1 hole up (3.315, just under the longer arms' lockout, 3.47).
#   StationLayout's tallSquatJCupRaise is still 0.70 (taller): the torso bodies need 0.525 (Phase 4, game code).
# (v2, 2026-12-06: the squat cups the same 0.11 under the bar's spot on the back (4.42); the bench cups 0.53 lower: the
# arms reach 0.53 less from the shoulders at lockout (straight-arm reach 1.83 vs 2.36))
# (v2, 2026-12-06 fix: the bar's spot on the back moved down to the shoulder blades (SQUAT_BAR_REST 4.25) but the cups
#  stayed at 4.42 - 0.11 = 4.31, above it: the racked bar stood at the lifter's throat (user: "in what way is this
#  realistic"). The cups go the same 0.11 under the bar's spot on the back as on every rig: upper-chest height)
BAR_REST_SQUAT_Y = {"torso": 4.19, "taller": 4.365, "v2": SQUAT_BAR_REST.y - 0.11}.get(RIG, 3.665)
BAR_REST_BENCH_Y = {"torso": 3.315, "taller": 3.315, "v2": 1.7 + 1.09 * _LH["CLASS_HEIGHT"]}.get(RIG, 3.14)
if RIG == "v2":
    # (v2, 2026-12-09) THE BENCH HOOKS SIT JUST UNDER THIS BODY'S OWN LOCKOUT. The old 1.7 + 1.09 x height went with a
    # lockout that never locked out (elbows 24-64 degrees bent, the cartoon arm's fixed height); now that every body
    # presses to its own straight reach the bar tops out 0.6 (53 kg) to 1.1 (120 kg max) higher, and hooks left down
    # there would have the lifter press the bar a forearm's length out of the rack. The bar rests BENCH_HOOK_BELOW_V2
    # under the lockout bar (as before: 0.22-0.27). The game reads the same number per set: the line printed here goes
    # into art/animations/Muscle/bench_bar_rest.txt, make_muscle_lift_config.py writes it into MuscleLiftAnimations
    # (benchBarRest) and StationVisuals.hookRaise uses it. Change them together.
    BENCH_HOOK_BELOW_V2 = float(os.environ.get("BENCH_HOOK_BELOW_V2", "0.25"))
    _wl = forward_kinematics(Matrix.Identity(4), bench_pose(0.0))
    BENCH_LOCKOUT_BAR_Y_V2 = BENCH_ROOT_HEIGHT - (bench_hole_point(_wl, "Left").z + bench_hole_point(_wl, "Right").z) / 2
    BAR_REST_BENCH_Y = BENCH_LOCKOUT_BAR_Y_V2 - BENCH_HOOK_BELOW_V2
    print("BENCH REST v2 %.3f (lockout bar %.3f)" % (BAR_REST_BENCH_Y, BENCH_LOCKOUT_BAR_Y_V2))
# (v2 weight classes: the J-cups move with each lifter, like a real rack; the floor bar never moves)
PREVIEW_BAR_REST = {"Squat": (0, BAR_REST_SQUAT_Y, -0.28), "Bench": (0, BAR_REST_BENCH_Y, -0.28), "Deadlift": (0, 1.0, -4.2)}
DISPLAY_LOAD = ("Plate_25", "Plate_25", "Collar_Lock")   # TrainingStationConfig + collar

STATION_SPACING = 12.0             # Blender X between the preview stations

def preview_all(names=("Squat", "Bench", "Deadlift")):
    """Fresh scene with one station per lift side by side (Blender X 0, 12, 24): the
    rack (linked from ComboRack_01.blend, shown as collection instances; bench only at
    the Bench station), a loaded bar (Barbell_01.blend meshes) following the hands,
    and the keyframed rig. Nothing here is saved or exported."""
    import bpy
    bpy.ops.wm.read_homefile(use_empty=True)
    scene_coll = bpy.context.scene.collection
    with bpy.data.libraries.load(os.path.join(ROOT_DIR, "art", "blender", "ComboRack_01.blend"), link=True) as (src, dst):
        dst.objects = list(src.objects)
    rack = bpy.data.collections.new("PREVIEW_Rack")
    bench = bpy.data.collections.new("PREVIEW_Bench")
    for o in dst.objects:
        (bench if o.name.startswith("Bench_") else rack).objects.link(o)
    with bpy.data.libraries.load(os.path.join(ROOT_DIR, "art", "blender", "Barbell_01.blend"), link=True) as (src, dst):
        dst.objects = list(src.objects)
    kit = {o.name: o for o in dst.objects}
    stations = bpy.data.collections.new("PREVIEW_Stations")
    scene_coll.children.link(stations)

    for i, name in enumerate(names):
        shift = Matrix.Translation((i * STATION_SPACING, 0, 0))
        for coll in ([rack, bench] if name == "Bench" else [rack]):
            inst = bpy.data.objects.new(f"{name}_{coll.name}", None)
            inst.instance_type = "COLLECTION"
            inst.instance_collection = coll
            inst.matrix_world = shift
            stations.objects.link(inst)
        bar = bpy.data.objects.new(f"{name}_Bar", None)
        stations.objects.link(bar)

        def piece(src, m):
            c = bpy.data.objects.new(f"{name}_Bar_{src.name}", src.data)
            c.parent = bar
            c.matrix_basis = m
            stations.objects.link(c)
        piece(kit["Bar_Shaft"], Matrix.Identity(4))
        piece(kit["Bar_Sleeves"], Matrix.Identity(4))
        for side in (1, -1):
            x = 3.31
            for n in DISPLAY_LOAD:
                w = kit[n].dimensions.x
                m = Matrix.Translation((side * (x + w / 2), 0, kit[n].location.z))
                if side < 0:
                    m = m @ Matrix.Scale(-1, 4, (1, 0, 0))
                piece(kit[n], m)
                x += w

        base, rest = PREVIEW_BASES[name], PREVIEW_BAR_REST[name]
        preview(name, base, shift)
        frames = int(round(ANIMATIONS[name]["length"] * FPS))
        for f in range(0, frames + 1, 3):
            bar.matrix_world = shift @ TO_BLENDER @ bar_world(name, f / FPS, base, rest) @ TO_BLENDER.inverted()
            bar.keyframe_insert("location", frame=f + 1)
            bar.keyframe_insert("rotation_euler", frame=f + 1)

def bar_world(name, t, base, rest):
    """Where the bar is (Roblox rack-local) at time t: the midpoint of the hands while
    held, else its rest position. It stays level, along the rack's X."""
    anim = ANIMATIONS[name]
    if not anim["held"](t):
        return T(rest)
    world = forward_kinematics(base, anim["pose"](t))
    return T(hands_mid(world))
