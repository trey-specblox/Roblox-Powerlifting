# CLASSIC MUSCLE BODIES, prototype 01 (user 2026-12-03, after a Power Lifters video: "a normal Roblox build with
# muscles", not R6; "Yes, prototype it"). Our own design: the classic Roblox block silhouette (box torso, box arms
# and legs, the player's own head) with sculpted muscle on it, at three strength levels. On the game's CURRENT R15
# skeleton (hips 2.0, knee 1.00, waist 2.54, shoulder 4.38, neck 4.70, elbow 3.287, wrist 2.148), so every animation,
# lift and celebration keeps working. NOT a production body: pictures for the user's look first.
#
# Not run on its own: build_cartoon_body_05.py, build_cartoon_rig_05.py and check_bodies_05.py read it when
# BODY05_BUILDS points at this file (it replaces their six builds with these three), e.g.
#   set BODY05_BUILDS=D:\Powerlifting Roblox\art\scripts\classic_body_builds_01.py
#   blender -b --python art/scripts/build_cartoon_body_05.py                 -> art/blender/ClassicBodies_01.blend
#   set RIG05_OUT=D:\Powerlifting Roblox\art\blender\ClassicBodies_01_Rigged.blend
#   blender -b art/blender/ClassicBodies_01.blend --python art/scripts/build_cartoon_rig_05.py
#   set CHECK05_ANIMS=D:\Powerlifting Roblox\art\animations
#   blender -b art/blender/ClassicBodies_01_Rigged.blend --python art/scripts/check_bodies_05.py -- <out> Classic_
#
# Look rules (from the reference and our own standards):
#   - Box first: every part is a rounded box (small corner radius) so it reads as a Roblox block; muscle is melted
#     onto the box faces with SMALL blends (crisp, never balloons), definition carved as shallow grooves.
#   - Growth goes to the upper body first (delts, chest, arms, traps), legs grow least; the waist stays a block.
#   - The neck shows (user 2026-11-20); the head is the player's own (stand-in 1.2-stud head in pictures).
#   - Gaps of at least 0.10 stud between the arms and the torso and between the legs, so nothing fuses when meshed.
# Coordinates: studs, x = the character's left, -y = front, z = up; arm and leg shapes for the +x side only.
A_, K_, HJ_, W_, N_, SH_, E__, WR_ = (L[k] for k in ("A", "K", "HJ", "W", "N", "SH", "E", "WR"))

TORSO_BOTTOM = HJ_ - 0.16          # the block torso's lower edge (under the shorts)
TORSO_TOP = SH_ + 0.04             # the classic shoulder line, low enough that the neck shows under the head


def _torso_box(half_w, half_d, rad=0.15):
    h = (TORSO_TOP - TORSO_BOTTOM) / 2
    return BX((0, 0, TORSO_BOTTOM + h), (half_w, half_d, h), rad, mirror=False)


def _neck(r):
    return C((0, 0.03, N_ - 0.30), (0, 0.03, N_ + 0.14), r, r * 0.94, blend=0.10, mirror=False)


def _abs(front_y, half_w, rows, depth, blend=0.06):
    """A six-pack: the centre line and `rows` cross lines on the stomach's front face."""
    out = [C((0, front_y, W_ + 0.80), (0, front_y, W_ - 0.25), depth, depth, blend=blend, op="carve", mirror=False)]
    for z in rows:
        out.append(C((-half_w, front_y, z), (half_w, front_y, z), depth * 0.9, depth * 0.9, blend=blend, op="carve",
                     mirror=False))
    return out


def _box_arm(arm_x, upper, fore, rad=0.13):
    """Two blocks: the upper arm (top under the delt cap) and a slimmer forearm, so the elbow reads and the hand is
    not dwarfed by the arm. upper / fore: (half width, half depth)."""
    top, bot = SH_ + 0.02, E__ - 0.06
    h = (top - bot) / 2
    up = BX((arm_x, 0, bot + h), (upper[0], upper[1], h), rad, blend=0.08)
    top2, bot2 = E__ + 0.06, WR_ + 0.02
    h2 = (top2 - bot2) / 2
    lo = BX((arm_x, 0, bot2 + h2), (fore[0], fore[1], h2), rad * 0.9, blend=0.10)
    return [up, lo]


def _box_leg(leg_x, half_w, half_d, rad=0.13):
    top = HJ_ + 0.06
    return BX((leg_x, 0, top / 2), (half_w, half_d, top / 2), rad, blend=0.08)


def classic_novice():
    """Level 1 (a beginner): the default Roblox block with a first hint of muscle: soft pec plates, small shoulder
    caps, faint abs, plain box arms and legs."""
    arm_x = 1.46                                 # upper arm inner face 1.10, torso side 1.00
    torso = [
        _torso_box(1.00, 0.50),
        _neck(0.27),
        E((0.46, -0.47, 3.92), (0.44, 0.09, 0.30), blend=0.10),                 # soft pec plate
        E((1.24, 0.0, SH_ - 0.10), (0.40, 0.40, 0.24), blend=0.08),            # small round shoulder cap
        C((0.18, 0.04, N_ - 0.16), (0.78, 0.04, TORSO_TOP - 0.04), 0.11, 0.09, blend=0.10),  # a hint of trap
        E((0.42, 0.47, HJ_ + 0.02), (0.36, 0.08, 0.28), blend=0.10),            # glute plate
        C((0.06, -0.55, 3.66), (0.80, -0.53, 3.68), 0.035, 0.03, blend=0.05, op="carve"),     # pec lower edge
    ] + _abs(-0.50, 0.30, (W_ + 0.36,), 0.028)
    arm = _box_arm(arm_x, (0.36, 0.38), (0.30, 0.32)) + [
           E((arm_x, -0.36, E__ + 0.46), (0.24, 0.08, 0.32), blend=0.08)]       # first biceps
    leg = [_box_leg(0.53, 0.43, 0.48)]
    return dict(name="ClassicNovice", torso=torso, arm=arm, leg=leg, arm_x=arm_x, pivot_x=arm_x - 0.50, hand=1.76,
                k_shoulder=0.07, k_hip=0.08)


def classic_strong():
    """Level 2 (a strong lifter, the base mesh): a wider chest block over a narrower waist block, square pec slabs,
    round delts over the arm tops, a trap slope to the neck, a clear six-pack, biceps and triceps on the box arms,
    a quad sweep on the box legs."""
    arm_x = 1.64
    torso = [
        BX((0, 0.0, TORSO_TOP - 0.70), (1.12, 0.56, 0.70), 0.16, mirror=False),  # chest block
        BX((0, 0.0, TORSO_BOTTOM + 0.70), (0.96, 0.50, 0.72), 0.15, blend=0.22, mirror=False),  # waist block
        _neck(0.30),
        E((0.50, -0.53, 3.92), (0.50, 0.15, 0.34), blend=0.09),                 # square-ish pec slab
        E((1.42, 0.0, SH_ - 0.04), (0.48, 0.50, 0.40), blend=0.09),             # round delt over the arm top
        C((0.22, 0.06, N_ - 0.10), (0.92, 0.06, TORSO_TOP - 0.02), 0.16, 0.13, blend=0.12),  # trap slope
        E((0.62, 0.48, 3.55), (0.42, 0.12, 0.62), blend=0.14),                  # lat plate on the back
        E((0.43, 0.50, HJ_ + 0.04), (0.40, 0.12, 0.30), blend=0.10),            # glutes
        C((0.06, -0.69, 3.60), (0.90, -0.62, 3.64), 0.05, 0.04, blend=0.06, op="carve"),      # pec lower edge
        C((0, -0.69, 4.24), (0, -0.69, 3.78), 0.040, 0.040, blend=0.06, op="carve", mirror=False),  # sternum
        C((0.98, -0.52, SH_ + 0.10), (0.92, -0.58, 3.70), 0.035, 0.035, blend=0.05, op="carve"),    # delt/pec line
        C((0.12, 0.57, 4.30), (0.12, 0.52, 2.60), 0.04, 0.04, blend=0.06, op="carve"),        # spine groove
    ] + _abs(-0.50, 0.34, (W_ + 0.62, W_ + 0.34, W_ + 0.06), 0.040)
    arm = _box_arm(arm_x, (0.42, 0.44), (0.33, 0.36)) + [
           E((arm_x - 0.02, -0.42, E__ + 0.48), (0.30, 0.13, 0.36), blend=0.08),  # biceps
           E((arm_x + 0.30, 0.04, E__ + 0.50), (0.14, 0.30, 0.36), blend=0.08),   # outer arm sweep (silhouette)
           E((arm_x + 0.02, 0.42, E__ + 0.52), (0.30, 0.13, 0.40), blend=0.08),   # triceps
           E((arm_x + 0.04, -0.14, E__ - 0.22), (0.36, 0.30, 0.28), blend=0.10)]  # forearm swell under the elbow
    leg = [_box_leg(0.54, 0.45, 0.52),
           E((0.62, -0.50, 1.50), (0.30, 0.12, 0.40), blend=0.10),              # quad sweep
           E((0.54, 0.50, 0.68), (0.28, 0.10, 0.30), blend=0.10)]               # calf
    return dict(name="ClassicStrong", torso=torso, arm=arm, leg=leg, arm_x=arm_x, pivot_x=arm_x - 0.56, hand=1.96,
                k_shoulder=0.08, k_hip=0.09)


def classic_huge():
    """Level 3 (top stage): a big V of blocks, huge round delts, traps climbing the neck's sides, deep pec slabs, a
    deep six-pack, thick box arms with big biceps, thicker legs (still smaller than the upper body)."""
    arm_x = 1.94
    torso = [
        BX((0, 0.0, TORSO_TOP - 0.72), (1.30, 0.66, 0.72), 0.18, mirror=False),  # chest block
        BX((0, 0.0, TORSO_BOTTOM + 0.70), (1.04, 0.56, 0.72), 0.16, blend=0.26, mirror=False),  # waist block
        _neck(0.34),
        E((0.60, -0.62, 3.92), (0.62, 0.20, 0.40), blend=0.09),                 # deep pec slab
        E((1.72, 0.0, SH_ - 0.06), (0.58, 0.62, 0.50), blend=0.10),             # huge round delt
        C((0.26, 0.08, N_ + 0.02), (1.06, 0.08, TORSO_TOP + 0.02), 0.22, 0.20, blend=0.14),  # traps up the neck
        E((0.76, 0.58, 3.50), (0.52, 0.16, 0.70), blend=0.16),                  # wide lat plate
        E((0.48, 0.56, HJ_ + 0.04), (0.44, 0.14, 0.32), blend=0.10),            # glutes
        C((0.06, -0.84, 3.56), (1.06, -0.74, 3.62), 0.06, 0.05, blend=0.07, op="carve"),      # pec lower edge
        C((0, -0.84, 4.28), (0, -0.84, 3.76), 0.048, 0.048, blend=0.07, op="carve", mirror=False),  # sternum
        C((1.14, -0.62, SH_ + 0.14), (1.08, -0.70, 3.66), 0.04, 0.04, blend=0.05, op="carve"),      # delt/pec line
        C((0.14, 0.70, 4.36), (0.14, 0.58, 2.60), 0.05, 0.05, blend=0.07, op="carve"),        # spine groove
    ] + _abs(-0.56, 0.38, (W_ + 0.62, W_ + 0.34, W_ + 0.06), 0.048)
    arm = _box_arm(arm_x, (0.50, 0.52), (0.39, 0.42)) + [
           E((arm_x - 0.02, -0.50, E__ + 0.50), (0.36, 0.17, 0.40), blend=0.08),  # big biceps
           E((arm_x + 0.36, 0.04, E__ + 0.52), (0.16, 0.36, 0.40), blend=0.08),   # outer arm sweep (silhouette)
           E((arm_x + 0.02, 0.50, E__ + 0.54), (0.36, 0.17, 0.44), blend=0.08),   # triceps
           E((arm_x + 0.05, -0.16, E__ - 0.22), (0.44, 0.34, 0.30), blend=0.10)]  # thick forearm swell
    leg = [_box_leg(0.57, 0.48, 0.56),
           E((0.67, -0.55, 1.50), (0.34, 0.14, 0.44), blend=0.10),              # quad sweep
           E((0.57, 0.55, 0.68), (0.32, 0.12, 0.32), blend=0.10)]               # calf
    return dict(name="ClassicHuge", torso=torso, arm=arm, leg=leg, arm_x=arm_x, pivot_x=arm_x - 0.64, hand=2.16,
                k_shoulder=0.09, k_hip=0.10)


BUILDS = {"ClassicNovice": classic_novice, "ClassicStrong": classic_strong, "ClassicHuge": classic_huge}
ORDER = ("ClassicNovice", "ClassicStrong", "ClassicHuge")
BASE = "ClassicStrong"
LABELS = {"ClassicNovice": "Level 1", "ClassicStrong": "Level 2", "ClassicHuge": "Level 3"}
OUT_BLEND = os.path.join(ROOT, "art", "blender", "ClassicBodies_01.blend")


def body_spec(build):
    """These shapes are written straight on the built skeleton (L): no stretching (body_05's body_spec maps its own
    shapes from older heights)."""
    return BUILDS[build]()

# QuadriFlow's target for this base: many targets leave the remesh open on these shapes; 2100 closes and lands at
# 4,976 body triangles (under check_models.py's 5,000 per object).
BASE_QUADS = int(os.environ.get('CLASSIC_QUADS', '2100'))
