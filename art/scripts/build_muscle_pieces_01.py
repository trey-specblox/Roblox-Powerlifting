"""Muscle pieces on the skinny body (2026-12-05, PROTOTYPE, step 1: upper body). NOT approved, NOT in the game.

User 2026-12-05: build the body from the muscles in the anatomy charts, like the Power Lifters game does, each muscle
growing with the lifts (study: References/Power Lifters Study.md, "Muscle construction study"). What the references
show: every muscle is its own rounded mass laid ON the body and on the muscles under it, in a fixed overlap order;
the creases are simply where one mass sits on the next; beginners are the plain body.

How this builds it:
- The base is the approved Skinny body on skeleton v2 with straight arms (GeneratedBodies_02_V2_Jointed.blend),
  untouched.
- Each muscle is a closed piece: a grid laid over the muscle's outline from the chart (in a frame round the torso, the
  shoulders or a limb bone), found on the surface by rays from outside, then raised as a full rounded mass whose
  edges stay just under the surface below it. Pieces are built bottom layer first; each later piece is laid on the
  skin AND the pieces already there, so it really sits on top of them.
- Size per piece = its lift's value 0..1 (deadlift: back, traps, rear delts; bench: chest, front delts, triceps, abs,
  serratus; arms = (bench + deadlift) / 2: biceps, brachialis, forearms, side delts, fists). 0 = no piece at all.
- Each piece is parented to its bone, so it moves with the animations as one rigid mass (as the game's do).

  blender -b art/blender/GeneratedBodies_02_V2_Jointed.blend --python art/scripts/build_muscle_pieces_01.py --
      <out_prefix> <squat> <deadlift> <bench> [save.blend]
Renders <out_prefix>_front/_side/_back.png.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
STATS = dict(squat=float(argv[1]), deadlift=float(argv[2]), bench=float(argv[3]))
STATS["arms"] = 0.5 * (STATS["bench"] + STATS["deadlift"])
# BULK (2026-12-07, user: "a maxed out 59kg lifter should be 11.32% all around bigger then the beginner body but with the
# same styles muscle", then "Total size"): how much the body's own thickness grows with the lifts. 1 = the big bodies built
# so far (arms up to x2.25 thick). 0 = LEAN: the body keeps the beginner's thickness and the muscles are laid on it at
# full strength, so total size is set by the weight class alone. PROTOTYPE switch: the game data is built with 1.
BULK = float(os.environ.get("PIECES_BULK", "1.0"))
FIST_K = float(os.environ.get("PIECES_FIST_K", "0.62"))   # PROTOTYPE: how much the fist grows with the arms (0.62 = the game today)
SHOULDER_R = float(os.environ.get("PIECES_SHOULDER_R", "1.04"))   # PROTOTYPE: the shoulder ball's radius x the upper arm's (1.04 = today)
SAVE = argv[4] if len(argv) > 4 else None
B = "Skinny"
rig = bpy.data.objects[B + "Rig"]
SH, W, HJ = 4.327, 2.76, 2.3         # skeleton v2 heights (gen_body_skeleton_02.SKELETON_V2)


def bone_ends(name):
    b = rig.data.bones[name]
    return rig.matrix_world @ b.head_local, rig.matrix_world @ b.tail_local


# ------------------------------------------------------------------ frames: (a, b) coordinates -> ray direction + axis point
def frame_torso(theta, z):
    t = math.radians(theta)
    return Vector((0.0, 0.0, z)), Vector((math.sin(t), -math.cos(t), 0.0))


def frame_xcyl(x, phi, zc=SH - 0.30):
    p = math.radians(phi)
    return Vector((x, 0.0, zc)), Vector((0.0, -math.cos(p), math.sin(p)))


def frame_limb(bone, side):
    a, b = bone_ends(side + bone)
    u = (b - a).normalized()
    sx = 1.0 if side == "Left" else -1.0
    fwd = Vector((0, -1, 0)); fwd = (fwd - u * fwd.dot(u)).normalized()
    sd = Vector((sx, 0, 0)); sd = (sd - u * sd.dot(u)).normalized()

    def f(t, theta):
        th = math.radians(theta)
        return a + (b - a) * t, (fwd * math.cos(th) + sd * math.sin(th)).normalized()
    return f


# ------------------------------------------------------------------ the muscle table (left side; the right is mirrored)
# kind: "torso" (theta deg: 0 front middle, +90 the side, 180 back middle; z), "xcyl" (x out from the middle; phi:
# 0 front, 90 up, 180 back), or a bone ("UpperArm", "LowerArm": t 0 at the joint .. 1 at the next, theta 0 front,
# +90 outside, 180 back). map(u, v) -> the two coordinates; u, v in 0..1 across the outline.
# targets: base meshes the piece lies on (plus every piece built before it on the same targets).
# amp: thickness at full size (studs). prof: (pu, pv) dome sharpness (small = fuller, blockier), "taper": wrist end.
def lerp(a, b, t):
    return a + (b - a) * t


MUSCLES = [
    # ---- torso, bottom layer first. Footprints overlap their neighbours (test 1 left bare skin between pieces;
    # the references show none on a big body)
    dict(name="Obliques", stat="bench", kind="torso", amp=0.13, grid=(10, 8), targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(20, 92, v), lerp(W - 0.40, SH - 1.0, u))),
    dict(name="SerratusA", stat="bench", kind="torso", amp=0.09, grid=(7, 6), square=2.2, targets=("UpperTorso",),
         map=lambda u, v: (lerp(52, 76, u), lerp(SH - 1.16, SH - 0.96, v) + 0.06 * u)),
    dict(name="SerratusB", stat="bench", kind="torso", amp=0.09, grid=(7, 6), square=2.2, targets=("UpperTorso",),
         map=lambda u, v: (lerp(54, 78, u), lerp(SH - 0.99, SH - 0.80, v) + 0.06 * u)),
    dict(name="SerratusC", stat="bench", kind="torso", amp=0.09, grid=(7, 6), square=2.2, targets=("UpperTorso",),
         map=lambda u, v: (lerp(56, 80, u), lerp(SH - 0.83, SH - 0.64, v) + 0.06 * u)),
    # the abs are ONE structure (user 2026-12-05): a raised frame from the ribs to the hips with its centre line and
    # cross lines, the ab blocks sitting in it touching each other, the obliques and serratus framing its sides
    dict(name="RectusFrame", stat="bench", kind="torso", amp=0.08, grid=(10, 12), square=3.4, center=True,
         targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(-34, 34, u), lerp(HJ + 0.04, SH - 0.88, v))),
    dict(name="Abs1", stat="bench", kind="torso", amp=0.12, grid=(8, 7), square=3.0, targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(1.2, 31, u), lerp(SH - 1.20, SH - 0.94, v))),
    dict(name="Abs2", stat="bench", kind="torso", amp=0.12, grid=(8, 7), square=3.0, targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(1.2, 31, u), lerp(SH - 1.47, SH - 1.22, v))),
    dict(name="Abs3", stat="bench", kind="torso", amp=0.115, grid=(8, 7), square=3.0, targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(1.2, 30, u), lerp(SH - 1.74, SH - 1.49, v))),
    dict(name="Abs4", stat="bench", kind="torso", amp=0.10, grid=(8, 8), square=2.8, targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(1.2, 27 - 8 * v, u), lerp(HJ + 0.10, SH - 1.76, v))),
    dict(name="PecLower", stat="bench", kind="torso", amp=0.36, grid=(14, 9), peak=0.55, square=2.4,
         targets=("UpperTorso",),
         map=lambda u, v: (lerp(0.5, 76, u), lerp(SH - 1.02 + 0.50 * u ** 1.6, SH - 0.36 + 0.18 * u, v))),
    dict(name="PecUpper", stat="bench", kind="torso", amp=0.26, grid=(13, 7), peak=0.55, square=2.4,
         targets=("UpperTorso",),
         map=lambda u, v: (lerp(1.0, 80, u), lerp(SH - 0.56 + 0.16 * u, SH + 0.14 - 0.06 * u, v))),   # (up to the collarbone, out to the shoulder)
    # ---- THE BACK (user 2026-12-05, with the colour-coded back chart): ONE back first, a solid mass from the neck to
    # the hips, then each part of the chart sculpted into it, raised only a little above it with lines between them
    # (the separate mounds of test 3 left a crater between the upper and middle back and a pillow behind the neck)
    dict(name="BackMass", stat="deadlift", kind="torso", amp=0.17, grid=(16, 12), square=4.0, center=True,
         targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(96, 264, u), lerp(W - 0.32, SH + 0.18, v))),
    # latissimus dorsi (orange): a wide band from under the shoulder blade round the sides down to the waist
    dict(name="Lats", stat="deadlift", kind="torso", amp=0.13, grid=(13, 10), peak=0.45, square=2.0,
         targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(lerp(80, 112, u), lerp(156, 176, u), v), lerp(SH - 0.46, W - 0.02, u))),   # (wide wings round the side)
    # erector spinae (light blue): one broad lower back, the spine line down its middle
    dict(name="LowerBack", stat="deadlift", kind="torso", amp=0.09, grid=(12, 9), square=3.0, center=True,
         targets=("UpperTorso", "LowerTorso"),
         map=lambda u, v: (lerp(146, 214, u), lerp(HJ + 0.04, W + 0.22, v))),
    # teres major (teal) and infraspinatus (purple) on each shoulder blade
    # (a flat band from the shoulder blade toward the arm, blended in: as a round piece it stood out as a lump)
    dict(name="TeresMajor", stat="deadlift", kind="torso", amp=0.05, grid=(9, 6), square=2.0, targets=("UpperTorso",),
         map=lambda u, v: (lerp(108, 146, u), lerp(SH - 0.74, SH - 0.58, v) + 0.12 * (1 - u))),
    dict(name="Infraspinatus", stat="deadlift", kind="torso", amp=0.11, grid=(9, 8), square=2.4, targets=("UpperTorso",),
         map=lambda u, v: (lerp(128, 166, u), lerp(SH - 0.62, SH - 0.14, v))),
    # trapezius (green): ONE diamond from the neck out to both shoulders and down to a point in the middle of the back
    dict(name="Trapezius", stat="deadlift", kind="torso", amp=0.13, grid=(14, 12), square=2.4, center=True,
         targets=("UpperTorso",),
         map=lambda u, v: (180 + (v - 0.5) * 2 * (30 + 32 * min(1.0, u / 0.25) if u < 0.25 else 62 * (1 - (u - 0.25) / 0.75) ** 0.9 + 4),
                           lerp(SH + 0.34, SH - 1.15, u))),
    # the trap SLOPE (user 2026-12-05: "a gap between the trap surrounding the neck and the shoulder"): stays full out
    # over the top of the shoulder and runs on under the deltoid, so neck, trap and shoulder are one line
    dict(name="TrapsSlope", stat="deadlift", kind="xcyl", amp=0.24, grid=(12, 9), square=3.0, peak=0.35,
         targets=("UpperTorso", "UpperArm"),        # (past the torso's edge it lies on the top of the arm)
         map=lambda u, v: (lerp(0.40, 1.18, u), lerp(58, 146, v))),
    # the neck's front and sides (sternocleidomastoid): the neck rises out of the traps and chest, no gap
    dict(name="NeckFront", stat="deadlift", kind="torso", amp=0.06, grid=(12, 6), square=2.0, center=True,
         targets=("UpperTorso",), zmax=99, peak=0.35,
         map=lambda u, v: (lerp(-60, 60, u), lerp(SH - 0.02, SH + 0.30, v))),
    # ---- upper arm: under the deltoid first; together they wrap the whole arm
    # ONE arm first (user 2026-12-05: "the shoulder is so big like a big sphere ... it needs to be filled in"): a solid
    # mass all round the upper arm from the shoulder to the elbow, the arm's muscles sculpted into it
    dict(name="UpperArmMass", stat="arms", kind="UpperArm", amp=0.26, grid=(12, 16), square=5.0, targets=("UpperArm",), wrap=True,
         # (no end taper: the elbow cone, straight_elbow below, takes the arm into the forearm; a taper here as well left a step)
         map=lambda u, v: (lerp(-0.08, 1.02, u), lerp(-200, 200, v))),   # (ends at the elbow: past it, the arm's end poked out as a horn)
    # the triceps tendon: a flat plate on the lower back of the arm the two heads end on (the horseshoe)
    dict(name="TricepsTendon", stat="bench", kind="UpperArm", amp=0.04, grid=(8, 7), square=2.4, targets=("UpperArm",),
         map=lambda u, v: (lerp(0.55, 0.91, u), lerp(140, 235, v))),
    dict(name="TricepsLong", stat="bench", kind="UpperArm", amp=0.19, grid=(11, 9), peak=0.4, targets=("UpperArm",),
         map=lambda u, v: (lerp(0.08, 0.86, u), lerp(175 + 25 * u, 275 - 10 * u, v))),
    dict(name="TricepsLateral", stat="bench", kind="UpperArm", amp=0.18, grid=(11, 8), peak=0.35, targets=("UpperArm",),
         map=lambda u, v: (lerp(0.02, 0.78, u), lerp(92, 190 - 25 * u, v))),
    dict(name="Brachialis", stat="arms", kind="UpperArm", amp=0.08, grid=(8, 6), targets=("UpperArm",),
         map=lambda u, v: (lerp(0.45, 0.89, u), lerp(40, 115, v))),
    dict(name="Biceps", stat="arms", kind="UpperArm", amp=0.24, grid=(12, 9), peak=0.6, square=2.1, targets=("UpperArm",),
         map=lambda u, v: (lerp(0.18, 0.87, u), lerp(-75, 60, v))),   # (ends above the elbow: no lip over the forearm)
    # THE DELTOID AS THREE ROUND HEADS (user 2026-12-05: "multiple smooth, oval, sphere like structures ... instead of
    # one molded slab"; the side head wrapped 175 degrees round the shoulder and buried the other two: a slab with a brim)
    dict(name="DeltRear", stat="deadlift", kind="UpperArm", amp=0.19, grid=(11, 9), peak=0.42, square=2.0, targets=("UpperArm",),
         map=lambda u, v: (lerp(-0.34, 0.50, u), lerp(130, 200, v))),
    dict(name="DeltFront", stat="bench", kind="UpperArm", amp=0.20, grid=(11, 9), peak=0.42, square=2.0, targets=("UpperArm",),
         map=lambda u, v: (lerp(-0.34, 0.50, u), lerp(-62, 12, v))),
    dict(name="DeltSide", stat="arms", kind="UpperArm", amp=0.21, grid=(12, 9), peak=0.40, square=2.0,
         targets=("UpperArm",),
         map=lambda u, v: (lerp(-0.38, 0.58, u), lerp(30 + 18 * u ** 2, 112 - 18 * u ** 2, v))),   # (lateral, narrowing to the V)
    # ---- forearm
    dict(name="ForearmMass", stat="arms", kind="LowerArm", amp=0.22, grid=(12, 16), square=5.0, belly=(0.25, 0.92), nofade=True, full_start=True, wrap=True,
         targets=("LowerArm",),
         map=lambda u, v: (lerp(-0.24, 1.12, u), lerp(-200, 200, v))),   # (starts above the elbow, thick into the fist)   # (full from the elbow almost to the fist)
    dict(name="Flexors", stat="arms", kind="LowerArm", amp=0.11, grid=(11, 8), belly=(0.30, 0.75), targets=("LowerArm",),
         map=lambda u, v: (lerp(-0.16, 1.10, u), lerp(-160, -10, v))),
    dict(name="Extensors", stat="arms", kind="LowerArm", amp=0.09, grid=(11, 8), belly=(0.32, 0.75), targets=("LowerArm",),
         map=lambda u, v: (lerp(-0.16, 1.10, u), lerp(90, 215, v))),
    dict(name="Brachioradialis", stat="arms", kind="LowerArm", amp=0.09, grid=(11, 8), belly=(0.24, 0.55),
         targets=("LowerArm",),
         map=lambda u, v: (lerp(-0.24, 1.04, u), lerp(-25, 105, v))),   # (starts above the elbow, as in the charts)
]
RMAX = {"torso": 1.5, "xcyl": 1.0, "UpperArm": 0.85, "LowerArm": 0.7, "UpperLeg": 0.95, "LowerLeg": 0.7}   # how far a hit may be from the axis
GRID_MUL = 2.3
G_MAIN, G_LINE = 0.07, 0.05        # groove widths (in the piece's u/v): a split between heads, a fibre line
GROOVES = {
    "Obliques": [(0.0, 0.15, 0.55, 1.0, 0.070, G_LINE), (0.35, 0.0, 0.95, 0.9, 0.070, G_LINE)],
    "Lats": [(0.05, 0.10, 0.75, 0.30, 0.070, G_LINE), (0.0, 0.45, 0.9, 0.70, 0.060, G_LINE)],
    "LowerBack": [(0.5, 0.0, 0.5, 1.0, 0.45, G_MAIN)],
    "Trapezius": [(0.06, 0.5, 1.0, 0.5, 0.40, G_MAIN), (0.30, 0.18, 0.75, 0.42, 0.070, G_LINE), (0.30, 0.82, 0.75, 0.58, 0.070, G_LINE)],
    "BackMass": [],
    "GluteMaximus": [(0.15, 0.5, 0.95, 0.5, 0.050, G_LINE)],
    "Hamstrings": [(0.1, 0.55, 0.9, 0.45, 0.070, G_LINE)],
    "VastusLateralis": [(0.1, 0.45, 0.85, 0.55, 0.060, G_LINE)],
    "TeresMajor": [(0.0, 0.5, 1.0, 0.5, 0.050, G_LINE)],
    "Infraspinatus": [(0.0, 0.2, 1.0, 0.8, 0.29, G_MAIN), (0.0, 0.62, 0.6, 1.0, 0.050, G_LINE)],
    "PecLower": [(0.05, 0.25, 0.95, 0.70, 0.055, G_LINE), (0.05, 0.55, 0.95, 0.72, 0.055, G_LINE),
                 (0.10, 0.85, 0.95, 0.74, 0.045, G_LINE)],
    "PecUpper": [(0.05, 0.30, 0.95, 0.5, 0.050, G_LINE), (0.05, 0.70, 0.95, 0.52, 0.050, G_LINE)],
    "TricepsLong": [(0.40, 0.5, 1.0, 0.5, 0.29, G_MAIN)],
    "TricepsLateral": [(0.1, 0.62, 0.9, 0.40, 0.060, G_LINE)],
    "Biceps": [(0.12, 0.5, 0.88, 0.5, 0.32, G_MAIN), (0.2, 0.25, 0.8, 0.3, 0.035, G_LINE), (0.2, 0.75, 0.8, 0.7, 0.035, G_LINE)],
    # "DeltRear": grooves removed 2026-12-05 (a straight cut along the head; the three heads now separate by themselves)
    # "DeltFront": grooves removed 2026-12-05 (a straight cut along the head; the three heads now separate by themselves)
    # "DeltSide": grooves removed 2026-12-05 (a straight cut along the head; the three heads now separate by themselves)
    "Flexors": [(0.08, 0.45, 0.6, 0.55, 0.080, G_LINE)],
    "Extensors": [(0.08, 0.5, 0.6, 0.45, 0.070, G_LINE)],
    "Brachioradialis": [(0.05, 0.5, 0.95, 0.5, 0.045, G_LINE)],
    # the ab frame: the centre line (linea alba) and the three cross lines between the ab rows
    "RectusFrame": [(0.5, 0.0, 0.5, 1.0, 0.9, 0.035)] + [(0.08, v, 0.92, v, 0.55, 0.035) for v in (0.214, 0.458, 0.702)],
}
MUSCLES += [
    # ---- LEGS (squat; user 2026-12-05 "squat can be all the legs"; the anatomy charts): ONE thigh and ONE calf first,
    # each a solid mass, the chart's muscles carved into it
    dict(name="ThighMass", stat="squat", kind="UpperLeg", amp=0.20, grid=(14, 16), square=4.0, peak=0.4, targets=("UpperLeg",),
         map=lambda u, v: (lerp(-0.10, 1.00, u), lerp(-200, 200, v))),
    dict(name="Adductors", stat="squat", kind="UpperLeg", amp=0.08, grid=(9, 7), targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.00, 0.58, u), lerp(-135, -55, v))),
    dict(name="Hamstrings", stat="squat", kind="UpperLeg", amp=0.12, grid=(11, 8), peak=0.45, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.10, 0.90, u), lerp(118, 182, v))),
    dict(name="Semitendinosus", stat="squat", kind="UpperLeg", amp=0.11, grid=(11, 8), peak=0.45, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.10, 0.90, u), lerp(178, 248, v))),
    dict(name="VastusLateralis", stat="squat", kind="UpperLeg", amp=0.14, grid=(12, 8), peak=0.45, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.04, 0.86, u), lerp(42, 122, v))),
    dict(name="RectusFemoris", stat="squat", kind="UpperLeg", amp=0.13, grid=(12, 7), peak=0.45, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.00, 0.82, u), lerp(-22, 34, v))),
    # the teardrop above the inner knee
    dict(name="VastusMedialis", stat="squat", kind="UpperLeg", amp=0.16, grid=(10, 8), peak=0.68, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.52, 0.98, u), lerp(-80, -14, v))),
    # the sartorius: a strap across the front of the thigh, outer hip to inner knee
    dict(name="Sartorius", stat="squat", kind="UpperLeg", amp=0.05, grid=(14, 5), square=2.0, targets=("UpperLeg",),
         map=lambda u, v: (lerp(0.02, 0.96, u), lerp(48, -98, u) + (v - 0.5) * 20)),
    # glutes: maximus over the back of the hip, medius above it at the side
    dict(name="GluteMedius", stat="squat", kind="UpperLeg", amp=0.08, grid=(9, 7), targets=("UpperLeg",),
         map=lambda u, v: (lerp(-0.55, -0.22, u), lerp(88, 150, v))),
    dict(name="GluteMaximus", stat="squat", kind="UpperLeg", amp=0.16, grid=(12, 10), peak=0.45, targets=("UpperLeg",),
         map=lambda u, v: (lerp(-0.45, 0.14, u), lerp(112, 248, v))),
    # calf
    dict(name="ShinMass", stat="squat", kind="LowerLeg", amp=0.10, grid=(12, 16), square=4.0, belly=(0.30, 0.55), nofade=True,
         targets=("LowerLeg",), map=lambda u, v: (lerp(-0.08, 1.00, u), lerp(-200, 200, v))),
    dict(name="Soleus", stat="squat", kind="LowerLeg", amp=0.07, grid=(10, 8), targets=("LowerLeg",),
         map=lambda u, v: (lerp(0.30, 0.82, u), lerp(118, 242, v))),
    dict(name="Tibialis", stat="squat", kind="LowerLeg", amp=0.06, grid=(10, 6), peak=0.35, targets=("LowerLeg",),
         map=lambda u, v: (lerp(0.04, 0.72, u), lerp(8, 62, v))),
    # the two calf heads (the diamond)
    dict(name="GastrocLateral", stat="squat", kind="LowerLeg", amp=0.13, grid=(10, 8), peak=0.4, targets=("LowerLeg",),
         map=lambda u, v: (lerp(0.00, 0.46, u), lerp(108, 176, v))),
    dict(name="GastrocMedial", stat="squat", kind="LowerLeg", amp=0.16, grid=(10, 8), peak=0.42, targets=("LowerLeg",),
         map=lambda u, v: (lerp(0.00, 0.52, u), lerp(180, 252, v))),
]
BONE_OF = {"torso": "UpperTorso", "xcyl": "UpperTorso", "UpperArm": "UpperArm", "LowerArm": "LowerArm",
           "UpperLeg": "UpperLeg", "LowerLeg": "LowerLeg"}
LIFT_OVER_SKIN = -0.022    # a piece's edge sits this far under the surface below it (so no rim shows)
BOTTOM_IN = 0.08           # the hidden underside, this far under the surface (thicker than the fuse grid, or thin edges broke into holes)


def world_mesh(names, zmax=99.0):
    """zmax: leave out faces above that height (the neck stub hidden inside the head, for the upper traps)."""
    vs, fs = [], []
    dg = bpy.context.evaluated_depsgraph_get()
    for n in names:
        o = bpy.data.objects[n]
        me = o.evaluated_get(dg).to_mesh()
        off = len(vs)
        vs += [o.matrix_world @ v.co for v in me.vertices]
        fs += [tuple(off + i for i in p.vertices) for p in me.polygons
               if min(vs[off + i].z for i in p.vertices) <= zmax]
        o.evaluated_get(dg).to_mesh_clear()
    return vs, fs


def profile(m, u, v, size=1.0):
    """Full rounded mass: an ellipse cross-section over a rounded-rectangle footprint (test 1's product of sines gave
    thin plates with diamond corners). peak moves the fullest point along u; taper = forearm (full to the fist)."""
    pk = m.get("peak", 0.5)
    uu = u ** (math.log(0.5) / math.log(pk)) if 0 < pk < 1 else u
    x, y = 2 * uu - 1, 2 * v - 1
    if m.get("taper"):
        x = (u / 0.14 - 1) if u < 0.14 else (0.0 if u < 0.86 else (u - 0.86) / 0.14)
    belly = m.get("belly")
    if belly:                   # (peak, end): full at u = peak, down to `end` of that at the wrist
        pk_, end_ = belly
        x = (u / pk_ - 1) * 1.0 if u < pk_ else 0.0
        if u < 0.10:
            x = -1 + u / 0.10 * (1 + (0.10 / pk_ - 1))
        if m.get("full_start"):          # (the forearm mass full from the elbow: thin there, the upper arm hung over it)
            x = 0.0
    if m.get("wrap"):         # (a mass wrapped all round a limb: no side edges; its two thinning ends overlapped in a
        y = 0.0               # groove, crumpled on the inner arm next to the chest)
    if m.get("end_taper"):
        x = min(x, 0.0)          # (no end dome: end_taper thins it instead)
    e = m.get("square", 2.6)                       # footprint roundness: 2 = ellipse, higher = squarer
    r = (abs(x) ** e + abs(y) ** e) ** (1.0 / e)
    if r >= 1:
        return 0.0
    # small muscles blend into the skin (soft edge), big ones stand out as blocks with hard creases (the game's look
    # at the top; its beginners show only faint shapes). Exponent 0.5 = ellipse at full size, 1.6 = soft at 0
    h = (1 - r ** 2) ** (0.5 + 1.1 * (1 - size)) * ((1 - 0.25 * u) if m.get("taper") else 1.0)
    if belly and u > belly[0]:
        h *= 1 - (1 - belly[1]) * (u - belly[0]) / (1 - belly[0])
        if u > 0.96 and not m.get("nofade"):      # (the forearm mass runs on into the fist: no gap at the wrist)
            h *= max(0.0, (1 - u) / 0.04)
    et = m.get("end_taper")
    if et:      # (u0, left): from u0 the mass thins GRADUALLY to `left` of its height at the end (an end dome dropped
        u0, left = et   # the arm's thickness all at once just above the elbow: the horn the user saw as a flare)
        if u > u0:
            s_ = (u - u0) / (1 - u0); s_ = s_ * s_ * (3 - 2 * s_)
            h *= 1 - (1 - left) * s_
    # LINES OF SEPARATION on the muscle (user 2026-12-05: "lines on the muscle to separate them", as the anatomy
    # charts and the game show): grooves along the fibre directions and between heads, deeper as the muscle grows
    for (u0, v0, u1, v1, depth, width) in GROOVES.get(m["name"], ()):
        du, dv = u1 - u0, v1 - v0
        L2 = du * du + dv * dv
        t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((u - u0) * du + (v - v0) * dv) / L2))
        d = math.hypot(u - (u0 + t * du), v - (v0 + t * dv))
        h *= 1.0 - depth * (0.35 + 0.65 * size) * math.exp(-(d / width) ** 2)
    return h


def build_piece(m, side, layer):
    """layer: dict target-name -> (verts, faces) of the pieces already built on it."""
    size = STATS[m["stat"]] * BULK
    if size <= 0.001:
        return None
    sx = 1.0 if side == "Left" else -1.0
    kind = m["kind"]
    tnames = [B + "_" + (side + t if t in ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg") else t) for t in m["targets"]]
    vs, fs = world_mesh(tnames, m.get("zmax", 99.0))
    for t in tnames:
        lv, lf = layer.get(t, ([], []))
        off = len(vs)
        vs += lv
        fs += [tuple(off + i for i in f) for f in lf]
    tree = BVHTree.FromPolygons(vs, fs)
    limb = frame_limb(kind, side) if kind in ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg") else None
    nu, nv = (max(4, round(g * GRID_MUL)) for g in m["grid"])   # (fine enough for the lines)
    misses = []
    P = [[None] * nv for _ in range(nu)]
    AX = [[None] * nv for _ in range(nu)]
    DD = [[None] * nv for _ in range(nu)]
    Nn = [[None] * nv for _ in range(nu)]
    amp = m["amp"] * size ** 0.85
    for i in range(nu):
        u = i / (nu - 1)
        rt, rb = [], []
        for j in range(nv):
            v = j / (nv - 1)
            a, b = m["map"](u, v)
            if kind == "torso":
                th = a if m.get("center") else a * sx
                ax, d = frame_torso(th, b)
            elif kind == "xcyl":
                ax, d = frame_xcyl(a if m.get("center") else a * sx, b)
            else:
                ax, d = limb(a, b)
            AX[i][j], DD[i][j] = ax, d
            hit = tree.ray_cast(ax + d * 4.0, -d, 8.0)
            # a hit further from the muscle's own axis than its part can be is another body part (the front
            # deltoid's rays reached the middle of the chest and drew a long spike, test 2)
            if hit[0] is not None and 4.0 - hit[3] > RMAX[kind]:
                hit = (None,)
            if hit[0] is None:
                misses.append((i, j))          # (filled from its neighbours below; never the body's centre line)
                P[i][j], Nn[i][j] = None, d
                continue
            p, n = hit[0], hit[1]
            if n.dot(d) < 0.15:            # hit the INSIDE of the skin (through the open neck top) or a grazing face
                misses.append((i, j))
                P[i][j], Nn[i][j] = None, d
                continue
            n = (n * 0.5 + d * 0.5).normalized()
            P[i][j], Nn[i][j] = p, n
    # points that jump away from their grid neighbours (grazing hits) are treated as misses too
    import statistics
    gaps = [(P[i][j] - P[i + 1][j]).length for i in range(nu - 1) for j in range(nv)
            if P[i][j] is not None and P[i + 1][j] is not None] +            [(P[i][j] - P[i][j + 1]).length for i in range(nu) for j in range(nv - 1)
            if P[i][j] is not None and P[i][j + 1] is not None]
    if gaps:
        lim = 3.0 * statistics.median(gaps)
        for i in range(nu):
            for j in range(nv):
                if P[i][j] is None:
                    continue
                nb = [P[i + a][j + b] for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1))
                      if 0 <= i + a < nu and 0 <= j + b < nv and P[i + a][j + b] is not None]
                if nb and min((P[i][j] - q).length for q in nb) > lim:
                    misses.append((i, j))
        for (i, j) in misses:
            P[i][j] = None
    if len(misses) > 0.5 * nu * nv:
        print("[Pieces] %s %s: %d of %d rays missed, skipped" % (m["name"], side, len(misses), nu * nv), flush=True)
        return None
    if kind in ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg"):
        # on a limb a missed ray (past the end of the skin, e.g. the forearm running on into the fist) keeps going
        # at the same distance from the bone as the nearest good point in its column (averaging squashed it back)
        for (i, j) in list(misses):
            col = [(abs(k - i), k) for k in range(nu) if P[k][j] is not None]
            if col:
                k = min(col)[1]
                P[i][j] = AX[i][j] + DD[i][j] * (P[k][j] - AX[k][j]).length
                Nn[i][j] = DD[i][j]
        misses = [(i, j) for (i, j) in misses if P[i][j] is None]
    for _ in range(nu + nv):
        left = []
        for (i, j) in misses:
            nb = [P[i + a][j + b] for a, b in ((-1, 0), (1, 0), (0, -1), (0, 1))
                  if 0 <= i + a < nu and 0 <= j + b < nv and P[i + a][j + b] is not None]
            if nb:
                P[i][j] = sum(nb, Vector()) / len(nb)
            else:
                left.append((i, j))
        misses = left
        if not misses:
            break
    if misses:
        return None
    for _ in range(4):                     # smooth the surface grid and its normals (rays graze the armpit)
        P2 = [[P[i][j] if i in (0, nu - 1) or j in (0, nv - 1) else
               (P[i - 1][j] + P[i + 1][j] + P[i][j - 1] + P[i][j + 1] + P[i][j] * 4) / 8 for j in range(nv)] for i in range(nu)]
        N2 = [[(sum((Nn[i + a][j + b] for a, b in ((0, 0), (-1, 0), (1, 0), (0, -1), (0, 1))
                    if 0 <= i + a < nu and 0 <= j + b < nv), Vector())).normalized() for j in range(nv)] for i in range(nu)]
        P, Nn = P2, N2
    top, bot = [], []
    for i in range(nu):
        u = i / (nu - 1)
        rt, rb = [], []
        for j in range(nv):
            v = j / (nv - 1)
            h = amp * profile(m, u, v, size)
            rt.append(P[i][j] + Nn[i][j] * (h + LIFT_OVER_SKIN))
            rb.append(P[i][j] - Nn[i][j] * BOTTOM_IN)
        top.append(rt)
        bot.append(rb)
    bm = bmesh.new()
    T = [[bm.verts.new(p) for p in r] for r in top]
    Bv = [[bm.verts.new(p) for p in r] for r in bot]
    for i in range(nu - 1):
        for j in range(nv - 1):
            bm.faces.new((T[i][j], T[i + 1][j], T[i + 1][j + 1], T[i][j + 1]))
            bm.faces.new((Bv[i][j + 1], Bv[i + 1][j + 1], Bv[i + 1][j], Bv[i][j]))
    ring = [(i, 0) for i in range(nu)] + [(nu - 1, j) for j in range(1, nv)] + \
           [(i, nv - 1) for i in range(nu - 2, -1, -1)] + [(0, j) for j in range(nv - 2, 0, -1)]
    for k in range(len(ring)):
        (i0, j0), (i1, j1) = ring[k], ring[(k + 1) % len(ring)]
        bm.faces.new((T[i1][j1], T[i0][j0], Bv[i0][j0], Bv[i1][j1]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new("Muscle_%s_%s%s" % (B, side if not m.get("center") else "", m["name"]))
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(o)
    # stack: later pieces on the same targets lie on this one (its top surface only)
    tv = [p for r in top for p in r]
    tf = [(i * nv + j, (i + 1) * nv + j, (i + 1) * nv + j + 1, i * nv + j + 1) for i in range(nu - 1) for j in range(nv - 1)]
    ci, cj = (nu - 1) // 2, (nv - 1) // 2
    fn = (top[ci + 1][cj] - top[ci][cj]).cross(top[ci][cj + 1] - top[ci][cj])
    if fn.dot(Nn[ci][cj]) < 0:          # wind the stacking surface outward (the mirrored side's grid runs the other way)
        tf = [tuple(reversed(f)) for f in tf]
    for t in tnames:
        lv, lf = layer.setdefault(t, ([], []))
        off = len(lv)
        lv += tv
        lf += [tuple(off + x for x in f) for f in tf]
    # parent to its bone, keeping it where it is
    bone = BONE_OF[kind] if kind in ("torso", "xcyl") else side + BONE_OF[kind]
    mw = o.matrix_world.copy()
    o.parent, o.parent_type, o.parent_bone = rig, "BONE", bone
    bpy.context.view_layer.update()
    o.matrix_world = mw
    return o


# ------------------------------------------------------------------ build
for o in list(bpy.data.objects):
    if o.type == "MESH" and not o.name.startswith(B + "_"):
        o.hide_render = True
    if o.type == "ARMATURE" and o is not rig:
        o.hide_render = True
# the beginner is a PLAIN body (Power Lifters: untrained = the default body; user 2026-12-05: "why does an untrained
# person have abs"): the faint pec/ab/arm lines carved into the Skinny mesh are smoothed out (Taubin: no shrinking),
# open edges (where the pieces meet) held
def plain(o, iters=25):
    bm_ = bmesh.new(); bm_.from_mesh(o.data)
    held = {v.index for v in bm_.verts if v.is_boundary}
    co = [v.co.copy() for v in bm_.verts]
    nb = [[e.other_vert(v).index for e in v.link_edges] for v in bm_.verts]
    for _ in range(iters):
        for lam in (0.5, -0.53):
            new = []
            for i, c in enumerate(co):
                if i in held or not nb[i]:
                    new.append(c)
                    continue
                avg = sum((co[k] for k in nb[i]), Vector()) / len(nb[i])
                new.append(c + (avg - c) * lam)
            co = new
    for v, c in zip(bm_.verts, co):
        v.co = c
    bm_.to_mesh(o.data); bm_.free(); o.data.update()


for part in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"):
    plain(bpy.data.objects[B + "_" + part])
pieces = []
layer = {}
for m in MUSCLES:
    sides = ("Left",) if m.get("center") else ("Left", "Right")
    for s in sides:
        p = build_piece(m, s, layer)
        if p:
            pieces.append(p)
# SCULPT (2026-12-05, user: "the whole torso and arms are a sculpture ... every inch of the arm has a muscle ... the
# whole body should be connected"): the muscle pieces are only the SHAPE GUIDE now. Each body part's own skin is made
# finer, then every point of it is pushed out to the outer surface of the muscles over it, so the part becomes ONE
# continuous sculpted skin in the shape of all its muscles; the lines are the dips where two muscle shapes meet. The
# pieces themselves are hidden. Seams and joint flaps of the body are untouched (only positions move).
import os as _os
if _os.environ.get("PIECES_SCULPT", "1") == "1":   # (also with no pieces: the beginner still gets the straight elbow)
    # ONE direction field for the whole body (the body is a single skin cut into parts along stepped seams; a push that
    # depended on each part's own normals opened every seam): all base parts welded at their seams, smooth normals,
    # looked up by position, so both sides of a seam move exactly together
    def skin_copy(ob):
        """A world-space copy of a part with only its main skin: filler shells (the upper arm's shoulder ball sits on
        the skin's stitched patch edge) welded into the shading surface drew a dark oval of cracks on the inner arm."""
        mt = ob.data.copy(); mt.transform(ob.matrix_world)
        bt = bmesh.new(); bt.from_mesh(mt)
        isl, seen = {}, set()
        for v0 in bt.verts:
            if v0 in seen:
                continue
            grp = [v0]; seen.add(v0); st = [v0]
            while st:
                x = st.pop()
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if y not in seen:
                        seen.add(y); st.append(y); grp.append(y)
            for g in grp:
                isl[g] = len(grp)
        mx = max(isl.values()) if isl else 0
        bmesh.ops.delete(bt, geom=[v0 for v0 in bt.verts if isl[v0] < mx], context="VERTS")
        bt.to_mesh(mt); bt.free()
        return mt
    _wb = bmesh.new()
    for _nm in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
                "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"):
        _ob = bpy.data.objects[B + "_" + _nm]
        _mt = skin_copy(_ob); _wb.from_mesh(_mt); bpy.data.meshes.remove(_mt)
    bmesh.ops.remove_doubles(_wb, verts=_wb.verts[:], dist=1e-4)
    bmesh.ops.triangulate(_wb, faces=_wb.faces[:])
    _wb.normal_update(); _wb.faces.ensure_lookup_table()
    _wtree = BVHTree.FromBMesh(_wb)

    def normal_at(pw):
        loc, fn, fi, _d = _wtree.find_nearest(pw)
        if fi is None:
            return None
        f = _wb.faces[fi]
        a_, b_, c_ = (v.co for v in f.verts)
        from mathutils.geometry import barycentric_transform
        w = barycentric_transform(loc, a_, b_, c_, Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
        n_ = f.verts[0].normal * w.x + f.verts[1].normal * w.y + f.verts[2].normal * w.z
        return n_.normalized() if n_.length > 1e-8 else fn

    PRE, PREN = {}, {}
    def sculpt(part_name, guides, cuts=int(os.environ.get("PIECES_CUTS", "2")), under_above=None, tuck_edge=False, covered_by=None, zmin=None, sub_above=None,
               split_x=None, inset=None, radial=None, soft=5, polish=None, fade=None, covered_if=None, own_below=None,
               polish_all_if=None):
        o = bpy.data.objects[part_name]
        mw = o.matrix_world
        bm_ = bmesh.new(); bm_.from_mesh(o.data)
        for _ in range(cuts if sub_above is None else max(1, cuts)):      # finer skin, so the muscle shapes and lines show
            es = bm_.edges[:] if sub_above is None else [e for e in bm_.edges
                                                          if min((mw @ v.co).z for v in e.verts) > sub_above]
            bmesh.ops.subdivide_edges(bm_, edges=es, cuts=1, use_grid_fill=True, smooth=0.0)
        bmesh.ops.triangulate(bm_, faces=bm_.faces[:]) if False else None
        bm_.normal_update()
        mw, mwi = o.matrix_world, o.matrix_world.inverted()
        gv, gf = [], []
        dg = bpy.context.evaluated_depsgraph_get()
        for g in guides:
            me_ = g.evaluated_get(dg).to_mesh()
            off = len(gv)
            gv += [g.matrix_world @ v.co for v in me_.vertices]
            gf += [tuple(off + i for i in p_.vertices) for p_ in me_.polygons]
            g.evaluated_get(dg).to_mesh_clear()
        tree_ = BVHTree.FromPolygons(gv, gf) if gf else None
        verts = list(bm_.verts)
        # ONLY THE MAIN SKIN is sculpted: the upper arm also holds a separate shoulder-ball shell (a joint filler, from
        # the jointing step) that pokes out on the inner side into the chest; sculpted too, it met the grown arm skin at
        # its own angle in cracks round an oval on the inner arm (the "jagged armpit")
        _isl = {}
        _seen = set()
        for _v in verts:
            if _v in _seen:
                continue
            _grp = [_v]; _seen.add(_v); _st = [_v]
            while _st:
                _x = _st.pop()
                for _e in _x.link_edges:
                    _y = _e.other_vert(_x)
                    if _y not in _seen:
                        _seen.add(_y); _st.append(_y); _grp.append(_y)
            for _g in _grp:
                _isl[_g] = len(_grp)
        _main = max(_isl.values()) if _isl else 0
        PRE[part_name] = [mw @ v.co for v in verts]     # (the clean skin before sculpting: the elbow is rebuilt from it)
        PREN[part_name] = [(mw.to_3x3() @ v.normal).normalized() for v in verts]
        own = BVHTree.FromBMesh(bm_)            # (in the part's own space) to find points hidden inside its own skin
        disp = []
        dirs = {}
        for v in verts:
            pw = mw @ v.co
            n = normal_at(pw) or (mw.to_3x3() @ v.normal).normalized()
            # a point covered by the part's own skin (the joint ball inside each arm) stays where it is: pushed out, it
            # landed on the same surface as the skin and the two flickered in squares
            # (only points really INSIDE count: the ray leaves through a face pointing the same way. "Any skin within
            # 0.6 studs" also held the inner upper arm, which faces the chest: it never grew, so from the front the
            # arm was thinner than the forearm and the elbow looked flared, user 2026-12-05)
            _h = own.ray_cast(v.co + v.normal * 0.004, v.normal, 0.6) if (covered_if is None or covered_if(pw)) else (None,)
            # (upper arm: only near the shoulder ball; lower down, inner-arm skin inside the ball's shell was held and
            # crumpled next to the chest)
            if _h[0] is not None and _h[1].dot(v.normal) > 0:
                disp.append(0.0)
                continue
            # a point under another part (the lower torso under the upper torso) stays hidden under it
            if covered_by is not None and not v.is_boundary and (covered_if is None or covered_if(pw)):
                _h = covered_by.ray_cast(pw + n * 0.004, n, 0.6)
                if _h[0] is not None and _h[1].dot(n) > 0:
                    disp.append(0.0)
                    continue
            if zmin is not None and pw.z < zmin:
                disp.append(0.0)
                continue
            if _isl.get(v, _main) < _main:        # (a filler shell, not the skin)
                disp.append(0.0)
                continue
            if radial is not None:      # (origin, axis, length): near the top end grow straight OUT from the limb's
                _t = (pw - radial[0]).dot(radial[1]) / radial[2]   # line, never up along it; the wrist end as usual
                _w = max(0.0, min(1.0, (1.25 - _t) / 0.15)) if len(radial) < 4 else max(0.0, min(1.0, (_t - radial[3]) / 0.30))   # (upper arm: a long
                # switch from t 0.30 to 0.60; a short one ending at 0.70 slid points down past their neighbours: a folded strip)
                if _w > 0:
                    _nr = n - radial[1] * n.dot(radial[1])
                    if _nr.length < 0.25 and _w >= 1:   # (the top end's middle: it would climb up inside the upper arm and poke out)
                        disp.append(0.0)
                        continue
                    n = (n * (1 - _w) + _nr.normalized() * _w).normalized() if _nr.length > 1e-6 else n
            dirs[v] = n
            tr_ = tree_ if split_x is None else (split_x[0] if pw.x >= 0 else split_x[1])
            if own_below is not None and own_below[1](pw):    # (the arm below the shoulder: only its own muscles)
                tr_ = own_below[0]
            hit = tr_.ray_cast(pw + n * 0.9, -n, 0.9) if tr_ is not None else (None,)   # the outermost muscle surface over this point
            d = 0.0
            if hit[0] is not None:
                d = max(0.0, (hit[0] - pw).dot(n))
            if under_above is not None and pw.z > under_above:   # overlap with the part above: stay just under it
                d = max(0.0, d - 0.004 * min(1.0, (pw.z - under_above) / 0.08))
            if inset is not None:                                # (the same, along a limb: the forearm under the upper arm)
                d = max(0.0, d - inset(pw))
            if fade is not None:                                 # (the upper arm below the shoulder: the guides fade out)
                _f = fade(pw)
                d *= _f
                if radial is None and _f < 1.0:
                    # as the push fades it also turns straight OUT from the arm's line (sliding along the arm while
                    # fading, points passed their neighbours: folds and slits round the arm)
                    _ax3 = fade.axis
                    n = (n - _ax3 * n.dot(_ax3) * (1.0 - _f)).normalized()
                    dirs[v] = n
            disp.append(d)
        # soften the steps a little (two passes): carved, not torn
        idx = {v: i for i, v in enumerate(verts)}
        nbr = [[idx[e.other_vert(v)] for e in v.link_edges] for v in verts]
        bnd = [v.is_boundary for v in verts]
        # NEIGHBOUR CHECK (median of the point and its neighbours, twice): along stitched patch edges the thin triangles
        # gave points a wrong outward direction, they barely grew, and a ring of them showed as dark cracks (the oval
        # on the inner upper arm). Held points (disp 0 by a rule) and seam points are left as they are
        for _ in range(2):
            new_ = list(disp)
            for i in range(len(verts)):
                if bnd[i] or verts[i] not in dirs or not nbr[i]:
                    continue
                vals = sorted([disp[i]] + [disp[k] for k in nbr[i] if verts[k] in dirs])
                new_[i] = vals[len(vals) // 2]
            disp = new_
        # smoothing FADES OUT over the last rows of points before a seam (seam points keep their raw value so both parts
        # meet; fully smoothed right up to them, the points beside the stepped waist seam wrinkled at every step)
        hop = [0 if bnd[i] else 99 for i in range(len(verts))]
        frontier = [i for i in range(len(verts)) if bnd[i]]
        for h_ in range(1, 6):
            nxt = []
            for i in frontier:
                for k in nbr[i]:
                    if hop[k] > h_:
                        hop[k] = h_; nxt.append(k)
            frontier = nxt
        swt = [min(1.0, hop[i] / 5.0) for i in range(len(verts))]
        for _ in range(soft):       # (the guides' flat faces showed as quilted squares with 2; the upper body more:
            # user 2026-12-05 "the whole upper area has a lot of random points and pinches ... smooth like the game")
            disp = [disp[i] if bnd[i] else disp[i] + 0.5 * swt[i] * ((sum(disp[k] for k in nbr[i]) / len(nbr[i]) if nbr[i] else disp[i]) - disp[i])
                    if disp[i] > 0 or any(disp[k] > 0 for k in nbr[i]) else 0.0 for i in range(len(verts))]
        if tuck_edge:
            edge_z = [v.co.z for v in verts if v.is_boundary and (mw @ v.co).z < 3.0]
            if edge_z:
                zb = max(edge_z)
                disp = [max(0.0, d - 0.012) if (mw @ v.co).z < zb + 0.06 else d for v, d in zip(verts, disp)]
        for v, d in zip(verts, disp):
            if d > 0:
                n_ = dirs.get(v) or (mw.to_3x3() @ v.normal).normalized()
                v.co = v.co + (mwi.to_3x3() @ (n_ * d))
        # final gentle smoothing (Taubin, no shrinking; seam points held): small points and pinches out, shapes kept
        moved_v = [v for v, d in zip(verts, disp) if (d > 0 or (polish_all_if is not None and polish_all_if(mw @ v.co)))
                   and not v.is_boundary and _isl.get(v, _main) == _main]   # (polish_all_if: held points there too, so held and grown skin blend)
        for _ in range(polish if polish is not None else int(os.environ.get("PIECES_POLISH", "8"))):
            for lam in (0.45, -0.47):
                newp = {}
                for v in moved_v:
                    nb_ = [e.other_vert(v).co for e in v.link_edges]
                    if nb_:
                        avg = sum(nb_, Vector()) / len(nb_)
                        newp[v] = v.co + (avg - v.co) * lam
                for v, c in newp.items():
                    v.co = c
        bm_.to_mesh(o.data); bm_.free(); o.data.update()
        if o.data.has_custom_normals:          # (stale custom normals from the jointing step drew quilted squares)
            with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        for f_ in o.data.polygons:
            f_.use_smooth = True
        return sum(1 for d in disp if d > 0)
    by_bone = {}
    for p_ in pieces:
        by_bone.setdefault(p_.parent_bone, []).append(p_)
    torso_g = by_bone.get("UpperTorso", [])
    # the torso next to the shoulder also follows the front deltoid (the chest flows into the shoulder, no fold)
    torso_sculpt_g = torso_g + [p_ for p_ in pieces if p_.name.endswith("DeltFront")]
    def tree_of(names):
        bmt = bmesh.new()
        for nm in names:
            ob = bpy.data.objects[nm]
            mt = ob.data.copy(); mt.transform(ob.matrix_world); bmt.from_mesh(mt); bpy.data.meshes.remove(mt)
        tr = BVHTree.FromBMesh(bmt); bmt.free()
        return tr
    # the body's own layering, kept: at the hips the TOPS OF THE LEGS lie over the torso (their flaps hide its stepped
    # bottom edge), so they are shaped by the torso muscles first and every torso point under them stays put
    # ONE guide set for every part (feet included): both sides of every seam meet the same muscle surfaces, so they
    # move exactly together (legs shaped by their own muscles only opened the knee, ankle, crotch and hip seams)
    # (the arms join the torso with ball joints, not seams: they keep their own set, plus the trap slope; the torso
    # also follows the front deltoid next to the shoulder)
    leg_bones = ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
    body_g = torso_sculpt_g + [p_ for p_ in pieces if p_.parent_bone in leg_bones]
    arms_tree = tree_of([B + "_LeftUpperArm", B + "_RightUpperArm"])
    moved = 0
    for sd in ("Left", "Right"):     # (each leg only its own side's muscles: seeing both legs webbed the gap between them)
        side_g = torso_sculpt_g + [p_ for p_ in pieces if p_.parent_bone in (sd + "UpperLeg", sd + "LowerLeg")]
        for nm in ("UpperLeg", "LowerLeg", "Foot"):
            moved += sculpt(B + "_" + sd + nm, side_g)
    # (each half of the hips only its own leg's muscles, like the legs: reaching for the other leg drew slivers)
    def guide_tree(gs):
        dg_ = bpy.context.evaluated_depsgraph_get(); gv_, gf_ = [], []
        for g in gs:
            me_ = g.evaluated_get(dg_).to_mesh(); off = len(gv_)
            gv_ += [g.matrix_world @ v.co for v in me_.vertices]
            gf_ += [tuple(off + i for i in p_.vertices) for p_ in me_.polygons]
            g.evaluated_get(dg_).to_mesh_clear()
        return BVHTree.FromPolygons(gv_, gf_) if gf_ else None
    _lt_split = tuple(guide_tree(torso_sculpt_g + [p_ for p_ in pieces if p_.parent_bone in (sd + "UpperLeg", sd + "LowerLeg")])
                      for sd in ("Left", "Right"))
    moved += sculpt(B + "_LowerTorso", body_g, split_x=_lt_split, soft=int(os.environ.get("PIECES_UP_SOFT", "14")),
                    polish=int(os.environ.get("PIECES_UP_POLISH", "16")))   # (as soft as the upper body: a fold at the waist)   # (points under the thighs stay: no flaps)
    UP_SOFT, UP_POLISH = int(os.environ.get("PIECES_UP_SOFT", "14")), int(os.environ.get("PIECES_UP_POLISH", "16"))
    moved += sculpt(B + "_UpperTorso", body_g, covered_by=arms_tree, soft=UP_SOFT, polish=UP_POLISH,
                    covered_if=lambda pw: pw.z > SH - 0.40)   # (held only up at the shoulder, where the chest follows the
    # front deltoid like the arm; held at the armpit, the lats folded against the inner arm in a jagged line)
    _torso_tree = tree_of([B + "_UpperTorso"])
    for sd in ("Left", "Right"):
        slope = [g for g in torso_g if g.name.endswith(sd + "TrapsSlope")]
        _ub = rig.data.bones[sd + "UpperArm"]
        _ua, _ue = rig.matrix_world @ _ub.head_local, rig.matrix_world @ _ub.tail_local
        _ax, _L = (_ue - _ua).normalized(), (_ue - _ua).length
        # (the lower half grows straight out from the arm's line: along the narrowing end's own normals it rolled
        # under like a shirt cuff above the forearm)
        def _keep_end(pw, _ua=_ua, _ax=_ax, _L=_L):
            t_ = (pw - _ua).dot(_ax) / _L
            if os.environ.get("PIECES_UA_NOSCULPT") == "1":
                return 0.0
            x_ = max(0.0, min(1.0, (0.10 - t_) / 0.22)); return x_ * x_ * (3 - 2 * x_)   # (2026-12-05: the guides sculpt the shoulder; fading out over a
            # LONG stretch: a short fade slid points past each other into a dashed crack round the arm; the
            # rest of the arm is built muscle by muscle in sculpt_arm, and the guide sculpt there left folded strips)
        # (below the shoulder the arm sees only its OWN muscles: looking out from the inner arm into the chest it found
        # the trap-slope guide lying along the torso and crumpled against the lats)
        _own_ua = (guide_tree(by_bone.get(sd + "UpperArm", [])), lambda pw, _ua=_ua, _ax=_ax, _L=_L: (pw - _ua).dot(_ax) / _L > 0.25)
        _keep_end.axis = _ax
        moved += sculpt(B + "_" + sd + "UpperArm", by_bone.get(sd + "UpperArm", []) + slope, covered_by=_torso_tree, own_below=_own_ua,
                        polish_all_if=lambda pw, _ua=_ua, _ax=_ax, _L=_L: -0.05 < (pw - _ua).dot(_ax) / _L < 0.45,
                        radial=None if os.environ.get("PIECES_UA_RADIAL", "0") != "1" else (_ua, _ax, _L, 0.30),
                        soft=UP_SOFT, polish=UP_POLISH, fade=_keep_end,
                        covered_if=lambda pw, _ua=_ua, _ax=_ax, _L=_L: (pw - _ua).dot(_ax) / _L < 0.22)
        # (held only at the shoulder top, where arm and trap meet the same trap-slope surface; held lower down, the
        # inner arm under the armpit folded against the lats in a ragged line)
        # ONE SMOOTH ARM (user 2026-12-05: "slight flair in the elbow ... straight and aligned"): the forearm's top,
        # which runs up inside the upper arm, also follows the upper arm's muscles, so where the upper arm narrows the
        # forearm carries on from the SAME surface (its own rounded top end showed as a ring there). It stays just
        # under the upper arm while that is still around it (no flicker), then is its own surface below the elbow
        _ub = rig.data.bones[sd + "UpperArm"]
        _ua, _ue = rig.matrix_world @ _ub.head_local, rig.matrix_world @ _ub.tail_local
        _ax, _L = (_ue - _ua).normalized(), (_ue - _ua).length
        def _under_upper(pw, _ua=_ua, _ax=_ax, _L=_L):
            t_ = (pw - _ua).dot(_ax) / _L
            return 0.015 * max(0.0, min(1.0, (1.06 - t_) / 0.08))
        moved += sculpt(B + "_" + sd + "LowerArm", by_bone.get(sd + "LowerArm", []) + by_bone.get(sd + "UpperArm", []),
                        inset=_under_upper, radial=(_ua, _ax, _L), soft=UP_SOFT, polish=UP_POLISH,
                        cuts=int(os.environ.get("PIECES_FORE_CUTS", "3")))   # (one cut finer: its coarser skin drew the
                        # creases between the forearm muscles as small zigzags)
    # ONE STRAIGHT ELBOW (user 2026-12-05, again: "slight flair in the elbow area ... straight and aligned, not
    # flared"; "smooth like the game reference"). Two muscle masses meeting gave a thick upper arm sitting on a thick
    # forearm like a shirt cuff, whatever their ends did. So the elbow zone is reshaped directly: around the arm's
    # line, both skins follow ONE straight cone from the upper arm (t 0.70 of its length; the muscles' ends made a roll
    # just above a cone from 0.80) to mid-forearm (t 1.40),
    # blended in at both ends; the forearm stays a hair under the upper arm until they cross (no flicker), the
    # upper arm's end goes under the forearm
    # THE ARM, SCULPTED MUSCLE BY MUSCLE (user 2026-12-05 on v8: "why would I want the arm to be a block ... use that
    # square and sculpt it using the human anatomy ... each and every part of the arm"; the bodybuilder anatomy photos,
    # FLEX chart and the game's arms). The arm starts as one CLEAN SMOOTH TUBE (the plain body's arm, straight across
    # the elbow, no pinches); every muscle of the arm is then added as its own smooth rounded mass in its real place,
    # and where two masses meet they leave a soft crease: the lines of separation. Nothing is ray-cast or smoothed
    # afterwards, so the surface has no spikes or pinches by construction.
    # Angles round the arm (both arms the same way): 0 = outside, 90 = front, 180 = inside (body side), -90 = back.
    # t along the arm in upper-arm lengths: 0 shoulder joint, 1 elbow, 2 about the wrist.
    A_ = STATS["arms"]; BN_ = STATS["bench"]
    ARM_MUSCLES = [
        # name, stat, t0, t1, centre angle, half width (top, bottom) deg, height, peak (0..1 along), squareness
        # ROUND MUSCLE MASSES, OVALS AND BALLS (user 2026-12-05 on v9: "multiple smooth, oval, sphere like structures ...
        # instead of one molded slop slab"; "the structure does not just disappear the lower you go, it continues
        # until you get to the hand"; long tapered streaks pointed in different directions). Every mass is an oval
        # lined up with the arm, the same width top to bottom; neighbours meet in soft creases.
        # (every mass TALLER than wide, running along the arm: on the short arm the wide ones came out as flat
        # horizontal discs with an edge, the biceps "stretched point" the user circled)
        # (bulk CENTRED on the elbow line, not ending at it: ending there they left a valley under the line, a pinch)
        # (muscles run PAST the joint lines, user 2026-12-05: "you keep stopping at the line instead of expanding the
        # muscles past the line": biceps/brachialis/triceps over the elbow, forearm muscles from up on the upper arm,
        # the front deltoid over the chest line; the lines then sit inside a muscle, not at its edge)
        # the DELTOID: three big round heads (front, side, rear) like the anatomy chart and the game's shoulders
        # (the side head the big round ball; front and rear heads shorter rounds overlapping it, so the creases
        # between them are short and curved: running the full length side by side they cut a long straight crest)
        # (fullest near the TOP like a real deltoid, and sized to the shoulder cap above: bigger below the cap they made
        # a brim with a dip where they met it)
        ("DeltSide", A_, -0.36, 0.52, 20, (50, 50), 0.17, 0.50, 2.0),
        ("DeltFront", STATS["bench"], -0.30, 0.40, 110, (42, 42), 0.14, 0.50, 2.0),   # (kept off the chest: wider, its edge poked over the pec)
        ("DeltRear", STATS["deadlift"], -0.30, 0.36, -72, (36, 36), 0.12, 0.50, 2.0),
        # upper arm: a biceps ball on the front, brachialis beside it, three triceps lumps on the back
        ("Biceps", A_, 0.30, 1.12, 100, (36, 36), 0.27, 0.50, 2.0),   # (a big ball right up under the deltoid, like the references)
        ("Brachialis", A_, 0.55, 1.16, 40, (20, 20), 0.10, 0.50, 2.0),
        ("Coracobrachialis", A_, 0.18, 0.50, 165, (20, 20), 0.06, 0.50, 2.0),
        ("TricepsLateral", BN_, 0.22, 0.80, -30, (28, 28), 0.20, 0.50, 2.0),
        ("TricepsLong", BN_, 0.16, 0.84, -116, (32, 32), 0.21, 0.50, 2.0),
        ("TricepsMedial", BN_, 0.62, 1.10, -72, (26, 26), 0.09, 0.50, 2.0),
        # forearm: stacked rounds down every side, all the way to the wrist
        ("BrachioradialisUpper", A_, 0.66, 1.26, 55, (28, 28), 0.14, 0.50, 2.0),
        ("BrachioradialisLower", A_, 1.18, 1.74, 60, (22, 22), 0.07, 0.50, 2.0),
        ("ExtCarpiRadialis", A_, 0.70, 1.30, 10, (22, 22), 0.10, 0.50, 2.0),
        ("ExtensorUpper", A_, 0.74, 1.30, -45, (28, 28), 0.10, 0.50, 2.0),
        ("ExtensorLower", A_, 1.24, 1.90, -40, (26, 26), 0.07, 0.50, 2.0),
        ("Anconeus", A_, 0.80, 1.16, -80, (28, 28), 0.09, 0.50, 2.0),   # (the small round muscle ON the back of the elbow)
        ("ExtCarpiUlnaris", A_, 0.90, 1.60, -105, (20, 20), 0.07, 0.50, 2.0),
        ("FlexorUpper", A_, 0.72, 1.28, 150, (32, 32), 0.12, 0.50, 2.0),
        ("FlexorLower", A_, 1.22, 1.90, 155, (28, 28), 0.08, 0.50, 2.0),
        ("WristOuter", A_, 1.70, 1.98, 55, (26, 26), 0.04, 0.50, 2.0),
        ("WristBack", A_, 1.72, 1.98, -40, (26, 26), 0.04, 0.50, 2.0),
        ("WristInner", A_, 1.72, 1.98, 160, (26, 26), 0.04, 0.50, 2.0),
    ]
    ARM_MUSCLES = [m for m in ARM_MUSCLES if m[1] > 0.001]
    def ss(x):
        x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)
    def adiff(a, b):
        return (a - b + 180.0) % 360.0 - 180.0
    def dominant(t, ang):
        best, bi = 0.0, -1
        for i, (nm, size, t0, t1, a0, aw, h, pk, sq) in enumerate(ARM_MUSCLES):
            u = (t - t0) / (t1 - t0)
            if u <= 0.0 or u >= 1.0:
                continue
            uu = u ** (math.log(0.5) / math.log(pk)); x = 2 * uu - 1
            y = adiff(ang, a0) / (aw[0] + (aw[1] - aw[0]) * u)
            r = (abs(x) ** sq + abs(y) ** sq) ** (1.0 / sq)
            if r < 1.0:
                b = h * 0.5 * (1 - r * r) ** 1.2 * ss(size / 0.35) * ((1.0 + 1.25 * size) / 1.625)
                if b > best:
                    best, bi = b, i
        return bi
    def muscle_field(t, ang):
        """Soft maximum of the muscles at (t, angle): distinct rounded masses with creases where they meet."""
        acc = 0.0
        for (nm, size, t0, t1, a0, aw, h, pk, sq) in ARM_MUSCLES:
            u = (t - t0) / (t1 - t0)
            if u <= 0.0 or u >= 1.0:
                continue
            uu = u ** (math.log(0.5) / math.log(pk))
            x = 2 * uu - 1
            y = adiff(ang, a0) / (aw[0] + (aw[1] - aw[0]) * u)
            r = (abs(x) ** sq + abs(y) ** sq) ** (1.0 / sq)
            if r >= 1.0:
                continue
            # full round mass with a defined edge at full size (the game's look), softer on smaller arms
            # SAME STRUCTURE AT EVERY SIZE (user 2026-12-05: "the 50% is closer to what I want ... when it's a maxed player
            # they are just wider because the body gets bigger, not manipulated or changed"): the 50% shape is the
            # design; the muscle's profile never changes, it only scales with the arm's growth (the tube grows by the
            # same factor). Below 35% the muscle fades in (an untrained arm is plain)
            b = 1.15 * h * 0.5 * (1 - r * r) ** 1.2 * ss(size / 0.35) * ((1.0 + 1.25 * size) / 1.625)   # (round ball / oval cross-section; the creases between
            acc += b ** 4                                              # hard rim and looked like a flat panel)
        return acc ** 0.25
    ELBN = {}
    def sculpt_arm(sd):
        ub = rig.data.bones[sd + "UpperArm"]
        a0_, a1_ = rig.matrix_world @ ub.head_local, rig.matrix_world @ ub.tail_local
        ax_, L_ = (a1_ - a0_).normalized(), (a1_ - a0_).length
        e1 = ax_.cross(Vector((0, 1, 0))).normalized(); e2 = ax_.cross(e1)
        NB, TB = 36, 0.025
        objs = [bpy.data.objects[B + "_" + sd + n] for n in ("UpperArm", "LowerArm")]
        def polar(pw):
            d = pw - a0_; t = d.dot(ax_) / L_; r = d - ax_ * d.dot(ax_)
            return t, r.length, math.atan2(r.dot(e2), r.dot(e1)), r
        def anat(ph):
            a = math.degrees(ph)
            return adiff(a if sd == "Left" else 180.0 - a, 0.0)
        # the CLEAN TUBE, under control: a smooth straight profile (full upper arm, slightly narrower elbow, full
        # forearm, a wrist that fits inside the fist), with the plain arm's own cross-section shape round it. Taken
        # straight from the plain body, its forearm top was bulkier than its upper arm's end and showed as a ring
        def shape_and_r(o, t0, t1):
            acc = [0.0] * NB; cnt = [0] * NB
            for p0 in PRE[o.name]:
                t, rl, ph, _ = polar(p0)
                if t0 <= t <= t1:
                    b_ = int((ph + math.pi) / (2 * math.pi) * NB) % NB
                    acc[b_] = max(acc[b_], rl); cnt[b_] = 1
            vals = [a for a, c in zip(acc, cnt) if c]
            mean = sum(vals) / len(vals) if vals else 0.2
            sh = [acc[i] / mean if cnt[i] else 1.0 for i in range(NB)]
            for _ in range(3):
                sh = [0.25 * sh[i - 1] + 0.5 * sh[i] + 0.25 * sh[(i + 1) % NB] for i in range(NB)]
            return sh, mean
        sh_u, r_u0 = shape_and_r(objs[0], 0.45, 0.65)
        sh_f, r_f0 = shape_and_r(objs[1], 1.15, 1.35)
        fist = bpy.data.objects[B + "_Fist" + sd]
        fr = sorted(polar(fist.matrix_world @ v.co)[1] for v in fist.data.vertices)
        r_fist = fr[int(len(fr) * 0.8)] * (1.0 + FIST_K * A_)      # (the fist is grown later by the same factor)
        R_u = r_u0 * (1.0 + 1.25 * A_ * BULK)      # (the game's big arms: thicker than the head at the top level)
        R_f = r_f0 * (1.0 + 1.15 * A_ * BULK)
        R_e = 0.5 * (R_u + R_f)       # (no narrowing at the elbow: 0.96 of the thinner made a pinch at the line)
        R_w = min(0.75 * R_f, 0.68 * r_fist)     # (the wrist sits INSIDE the fist: wider, its end showed as a disc)
        KN = [(0.0, R_u), (0.60, R_u), (0.95, R_e), (1.25, R_f), (1.80, R_w), (2.3, R_w)]
        def prof(t):
            if t <= KN[0][0]:
                return KN[0][1]
            for i in range(len(KN) - 1):
                (ta, ra), (tb, rb) = KN[i], KN[i + 1]
                if t <= tb:
                    x = (t - ta) / (tb - ta)
                    return ra + (rb - ra) * ss(x)
            return KN[-1][1]
        def tube(t, ph):
            f = (ph + math.pi) / (2 * math.pi) * NB - 0.5; j0 = int(math.floor(f)); wf = f - j0
            su = sh_u[j0 % NB] * (1 - wf) + sh_u[(j0 + 1) % NB] * wf
            sf = sh_f[j0 % NB] * (1 - wf) + sh_f[(j0 + 1) % NB] * wf
            m = ss((t - 0.85) / 0.25)
            return prof(t) * (su * (1 - m) + sf * m)
        # THREE STACKED SECTIONS, CARVED INTO PARTS (user 2026-12-05 on v14, with the game's arms numbered: "the arms
        # are split into 3 different sections ... one large circle (shoulder), a medium one (upper arm), a smaller one
        # (forearm) ... these different parts add up together to still make the sphere"; "nothing is pointy, it just
        # bulges"; "the circumference is already determined"). Muscles ADDED on a tube stuck out as same-size pointy
        # ovals (and as lumps by the head). Now each section is one round barrel of a set size, getting smaller toward
        # the hand, and the parts are CUT into it: clean creases between parts of different sizes, every part's top
        # on the section's ball, rounded down into its creases like a pillow. Nothing can rise above the ball.
        FADE = ss(A_ / 0.35)                         # (an untrained arm is the plain arm)
        R1, R2 = ((1.04 + (SHOULDER_R - 1.04) * A_) * R_u, R_u) if os.environ.get("PIECES_ARM_STONES", "1") == "1" else (1.08 * R_u, R_u)
        R3 = (0.95 if os.environ.get("PIECES_ARM_STONES", "1") == "1" else 0.90) * R_u                              # (the forearm's ball one size smaller, not a thin tube)
        W1, W2 = 0.92 * R2, 0.90 * R3                # the waists where two sections meet (gentle: no pinch)
        print("[Pieces] %s arm sections: R1 %.3f R2 %.3f R3 %.3f wrist %.3f (plain fore %.3f) L %.3f" % (sd, R1, R2, R3, R_w, R_f, L_), flush=True)
        def sec_prof(t):
            if t <= T_EQ:
                return R1
            if t <= 0.40:
                x = (t - T_EQ) / (0.40 - T_EQ); return W1 + (R1 - W1) * (1 - x * x)
            if t <= 0.95:
                pk = 0.66
                x = (pk - t) / (pk - 0.40) if t < pk else (t - pk) / (0.95 - pk)
                return (W1 if t < pk else W2) + (R2 - (W1 if t < pk else W2)) * (1 - x * x)
            if t <= 1.80:
                pk = 1.14
                if t < pk:
                    x = (pk - t) / (pk - 0.95); return W2 + (R3 - W2) * (1 - x * x)
                x = (t - pk) / (1.80 - pk); return R_w + (R3 - R_w) * 0.5 * (1 + math.cos(math.pi * x))   # (flat into the wrist: a steep end made a ring)
            return R_w
        # STONES (2026-12-06, user on the three-section arm: "three piles of clay with a line directly separating each
        # pile ... JUST COPY IT", with the numbered game screenshots 274/275: shoulder 1-3, upper arm 4-6, forearm 7-9).
        # What the references show and the sections did not: there is NO groove round the arm between the rows; each
        # numbered muscle is its own big ROUND mass, highest in its middle and curving down all the way to its edges, and
        # a crease is only where one mass meets the next (so the line between two rows zigzags, and the arm's outline
        # shows the bumps). So: the envelope gets smaller toward the hand WITHOUT waists, and the relief is the soft
        # maximum of dome-shaped parts (every part's top touches the envelope), not a drop next to a crease.
        STONES = os.environ.get("PIECES_ARM_STONES", "1") == "1"
        ST_DEPTH = float(os.environ.get("PIECES_STONE_DEPTH", "0.32"))
        ST_LIFT = 1.0 + 0.45 * ST_DEPTH          # (the parts' tops a little over the old size: the creases take some off)
        def stone_prof(t):
            if t <= 0.28:
                return R1
            if t <= 0.55:
                return R1 + (R2 - R1) * ss((t - 0.28) / 0.27)
            if t <= 0.88:
                return R2
            if t <= 1.12:
                return R2 + (R3 - R2) * ss((t - 0.88) / 0.24)
            pk, te = 1.22, 1.95                    # (thick until low on the forearm, the wrist just where the fist's top is)
            if t < pk:
                return R3
            if t <= te:
                x = (t - pk) / (te - pk); return R_w + (R3 - R_w) * 0.5 * (1 + math.cos(math.pi * x))
            return R_w
        def env(t, ph):
            f = (ph + math.pi) / (2 * math.pi) * NB - 0.5; j0 = int(math.floor(f)); wf = f - j0
            su = sh_u[j0 % NB] * (1 - wf) + sh_u[(j0 + 1) % NB] * wf
            sf = sh_f[j0 % NB] * (1 - wf) + sh_f[(j0 + 1) % NB] * wf
            m = ss((t - 0.85) / 0.25)
            shp = su * (1 - m) + sf * m
            plain_r = prof(t) * shp
            if STONES:
                round_r = stone_prof(t) * ST_LIFT * (1.0 + 0.6 * (shp - 1.0))
            else:
                round_r = sec_prof(t) * (1.0 + 0.6 * (shp - 1.0))      # (the sections rounder than the plain arm)
            return plain_r + (round_r - plain_r) * FADE
        # the parts of each section (name, section, centre t, centre angle, half size along t, half size round, deg);
        # different sizes, like the numbered parts in the references
        PARTS = [
            ("DeltSide", 0, 0.05, 15, 0.34, 46),
            ("DeltFront", 0, 0.05, 105, 0.32, 48), ("DeltRear", 0, 0.08, -75, 0.30, 44),
            ("DeltInner", 0, 0.10, 175, 0.30, 40),
            ("Biceps", 1, 0.66, 100, 0.30, 46), ("BicepsInner", 1, 0.60, 150, 0.24, 26),
            ("Brachialis", 1, 0.80, 40, 0.18, 24), ("TricepsLateral", 1, 0.56, -25, 0.26, 36),
            ("TricepsLong", 1, 0.64, -110, 0.30, 42), ("TricepsMedial", 1, 0.84, -65, 0.14, 26),
            ("Brachioradialis", 2, 1.14, 55, 0.26, 36), ("ExtRadialis", 2, 1.16, 5, 0.22, 26),
            ("Extensors", 2, 1.20, -45, 0.28, 34), ("Anconeus", 2, 1.05, -95, 0.14, 30),
            ("Ulnaris", 2, 1.30, -110, 0.26, 26), ("Flexors", 2, 1.16, 150, 0.26, 44),
            ("FlexorsFront", 2, 1.20, 100, 0.22, 26),
            ("LowerOuter", 2, 1.58, 30, 0.32, 75), ("LowerInner", 2, 1.58, -150, 0.32, 75),
        ]
        def bnd1(an):        # shoulder | upper arm: lower on the outside, the deltoid's V
            return 0.34 + 0.12 * max(0.0, math.cos(math.radians(an))) ** 1.5
        BND2 = 0.945         # upper arm | forearm, at the elbow (the two parts' crossing sits in this crease)
        def relief(t, an, r):
            # each point belongs to the part it is most inside; its height drops toward the crease with the next
            # part in a round curve over most of the part, so every part is a dome whose top touches the section's
            # ball. (One ring crease all round the arm between sections made it look like stacked tyres; the rows
            # come from the parts' own creases, which zigzag, like the references.)
            b1 = bnd1(an)
            outside = (max(0.0, t - b1), max(0.0, b1 - t, t - BND2), max(0.0, BND2 - t))
            best = []
            for (nm, sc_, tc, ac, st, sa) in PARTS:
                n_ = math.hypot((t - tc) / st, adiff(an, ac) / sa)
                n_ += 4.0 * outside[sc_]          # (a part reaches only a little over its row's edge; growing smoothly:
                                                  # a sudden step there tore a jagged notch below the shoulder)
                s_ = math.sqrt(st * L_ * math.radians(sa) * r)
                best.append((n_, s_))
            best.sort()
            (n1, s1), (n2, s2) = best[0], best[1]
            sz = 0.5 * (s1 + s2)
            dp = (n2 - n1) * 0.5 * sz                         # distance to the crease (studs)
            dp = math.sqrt(dp * dp + 0.035 * 0.035) - 0.035   # (crease bottom rounded about two mesh points wide: a
                                                              # sharper V than the mesh drew as a jagged zigzag)
            wp = 0.55 * sz                                    # (the round falls over most of the part: a dome, not a tile)
            fade_low = 1.0 - 0.6 * ss((t - 1.45) / 0.30)      # (the lower forearm calmer toward the wrist)
            x = min(1.0, dp / wp)
            drop = 0.11 * r * fade_low * (1 - x) ** 2
            return -drop * FADE
        # the numbered parts of the references, as round masses (name, centre t, centre angle, half size along t, half
        # size round in deg). Rows overlap in t, so no line runs straight round the arm. Different sizes per part.
        STONE_PARTS = [
            # STACKED ROUND MASSES, copied from the user's numbered photos (274/275, 2026-12-07: "still nothing like the
            # references"): 3 shoulder heads (the side one biggest), about 4-5 big balls round the upper arm, 3-4 blocks
            # at the top of the forearm, the lower forearm smooth into the fist. Each part is a real ROUND BALL (a
            # spherical cap that bulges out of the arm's outline), and where two meet the higher one wins, so the
            # creases are deep and sharp like stones sitting on each other (soft dents on a tube read as "nothing").
            # (name, centre t, centre angle, half length in t, half width in deg, height 0..1: the big ones stand highest)
            # (rows SLANTED like the user's drawn lines: higher on the front of the arm, lower on the back; in each row
            # one or two HUGE masses (the side deltoid "2", the outer upper arm "5", the triceps' long head "6") with
            # small ones tucked between ("3", "6"/inner, "7"))
            ("DeltSide", 0.18, 15, 0.52, 72, 1.00), ("DeltFront", 0.06, 108, 0.38, 50, 0.95),
            ("DeltRear", 0.14, -80, 0.40, 52, 0.95), ("DeltInner", 0.02, 178, 0.32, 56, 0.80),
            ("Biceps", 0.52, 118, 0.36, 48, 0.95), ("BicepsInner", 0.50, 168, 0.24, 34, 0.80),
            ("Outer", 0.72, 40, 0.44, 58, 1.00), ("TricepsLateral", 0.58, -30, 0.30, 36, 0.90),
            ("TricepsLong", 0.74, -105, 0.44, 58, 1.00),
            ("Brachioradialis", 1.26, 58, 0.58, 58, 1.00), ("Flexors", 1.30, 158, 0.60, 60, 0.92),
            ("Extensors", 1.34, -48, 0.58, 52, 0.95), ("Ulnaris", 1.38, -118, 0.52, 40, 0.85),
        ]
        ST_P = float(os.environ.get("PIECES_STONE_P", "14"))
        ST_EXP = float(os.environ.get("PIECES_STONE_EXP", "1.0"))     # (the soft maximum's sharpness: high = crisp creases)
        # WRINKLED DETAIL ON EACH MASS (user 2026-12-07, with the tan Power Lifters character: "his muscles are kind of
        # wrinkled ... you can tell its making him look veiny and more like muscles"): each big mass is broken into
        # 4-6 smaller lobes with flat-ish faces (cone-shaped, so neighbouring lobes meet in short creases and the
        # surface reads faceted like the game's), only on the masses' tops; the big creases between masses stay.
        # Same lobes on every key (fixed seed per part), so the live blend and the left/right mirror stay exact.
        import random as _rnd
        SUB = []
        for _pi, (nm, tc, ac, st, sa, hh) in enumerate(STONE_PARTS):
            _rg = _rnd.Random(1000 + _pi)
            for _k in range(_rg.randint(6, 9)):
                _u = _rg.uniform(-0.65, 0.65); _w = _rg.uniform(-0.65, 0.65)
                SUB.append((tc + _u * st, ac + _w * sa, st * _rg.uniform(0.34, 0.50), sa * _rg.uniform(0.34, 0.50), _rg.uniform(0.85, 1.0)))
        ST_SUB = float(os.environ.get("PIECES_STONE_SUB", "0.11"))
        def sub_field(t, an):
            acc = 0.0
            for (tc, ac, st, sa, hh) in SUB:
                n_ = math.hypot((t - tc) / st, adiff(an, ac) / sa)
                if n_ < 1.0:
                    acc += (hh * (1.0 - n_)) ** 16.0
            return min(1.0, acc ** (1.0 / 16.0)) if acc > 0.0 else 0.0
        def relief_stones(t, an, r):
            acc = 0.0
            for (nm, tc, ac, st, sa, hh) in STONE_PARTS:
                q = 1.0 - ((t - tc) / st) ** 2 - (adiff(an, ac) / sa) ** 2
                if q > 0.0:
                    acc += (hh * q ** ST_EXP) ** ST_P              # (a round ball, curving all the way from its middle to its
                                                                   # edge: a sqrt cap this flat came out as plateaus)
            v = acc ** (1.0 / ST_P) if acc > 0.0 else 0.0
            fl = 0.0 * t                             # (the blocks run down INTO the fist: stopping above it, the
                                                                   # wrist popped back out as a band)
            v = 1.0 - (1.0 - min(1.0, v)) * (1.0 - fl)
            fade_end = 1.0   # (no fade at the wrist: lifting back to full width there poked a ring out of the fist top)
            v2 = sub_field(t, an) if ST_SUB > 0.0 else 1.0
            return -(ST_DEPTH * (1.0 - v) + ST_SUB * (1.0 - v2) * v) * r * FADE * fade_end
        if STONES:
            relief = relief_stones
        def relief_s(t, an, r):
            # averaged with close neighbours: every crease keeps a slightly ROUNDED bottom (a narrow cut drew slits)
            dT, dA = 0.02, 5.0
            return (4.0 * relief(t, an, r) + relief(t - dT, an, r) + relief(t + dT, an, r)
                    + relief(t, an - dA, r) + relief(t, an + dA, r)) / 8.0
        def surface(t, ph):
            e = env(t, ph)
            return e + relief_s(t, anat(ph), e)
        for o, part in zip(objs, ("upper", "fore")):
            pre = PRE[o.name]; pren = PREN[o.name]
            P0 = [polar(p_) for p_ in pre]
            ringr = {}
            for t, rl, ph, _ in P0:
                key = (int(math.floor(t / TB)), int((ph + math.pi) / (2 * math.pi) * NB) % NB)
                ringr[key] = max(ringr.get(key, 0.0), rl)
            def ring_at(t, ph):
                ti = t / TB - 0.5; i0 = int(math.floor(ti)); wt = ti - i0
                pb = int((ph + math.pi) / (2 * math.pi) * NB) % NB
                def at(i):
                    return max(ringr.get((i, (pb + k) % NB), 0.0) for k in (-1, 0, 1))
                r0, r1 = at(i0), at(i0 + 1)
                if r0 <= 0: r0 = r1
                if r1 <= 0: r1 = r0
                return r0 * (1 - wt) + r1 * wt
            mwi_ = o.matrix_world.inverted()
            # only the main skin (the upper arm's hidden shoulder-ball shell, moved too, stuck out of the shoulder as spikes)
            _bmi = bmesh.new(); _bmi.from_mesh(o.data); _bmi.verts.ensure_lookup_table()
            _lab = [-1] * len(_bmi.verts); _sizes = []
            for _v in _bmi.verts:
                if _lab[_v.index] >= 0:
                    continue
                _st = [_v]; _lab[_v.index] = len(_sizes); _n = 1
                while _st:
                    _x = _st.pop()
                    for _e in _x.link_edges:
                        _y = _e.other_vert(_x)
                        if _lab[_y.index] < 0:
                            _lab[_y.index] = len(_sizes); _st.append(_y); _n += 1
                _sizes.append(_n)
            _bmi.free()
            _mainlab = max(range(len(_sizes)), key=lambda i: _sizes[i])
            # THE SHOULDER AS A DOME (user 2026-12-05: "multiple smooth, oval, sphere like structures"; a cylinder round
            # the arm cut the shoulder top flat like a box, the guide-sculpted top made a slab and a brim): above the
            # upper arm the skin lies on a ball surface round a centre in the arm (C, on the line at t T_EQ), the
            # three deltoid heads raised on it; at its equator it is the same as the arm's cylinder
            T_EQ = 0.12
            DOMEN = [0]
            C_ = a0_ + ax_ * (L_ * T_EQ)
            def sph(p_):
                dv = p_ - C_; rho = dv.length
                if rho < 1e-6:
                    return None
                dn = dv / rho; up = -dn.dot(ax_)                      # 1 = straight up the arm (shoulder top)
                rr_ = dn + ax_ * up                                   # its part round the arm
                ph_ = math.atan2(rr_.dot(e2), rr_.dot(e1)) if rr_.length > 1e-6 else 0.0
                return rho, dn, up, ph_
            rhomax = {}
            if part == "upper":
                for vi0, p0_ in enumerate(pre):
                    if _lab[vi0] != _mainlab:
                        continue
                    q = sph(p0_)
                    if q is None or q[2] < -0.3:
                        continue
                    k_ = (int(math.degrees(math.acos(max(-1.0, min(1.0, q[2])))) // 8), int((q[3] + math.pi) / (2 * math.pi) * NB) % NB)
                    rhomax[k_] = max(rhomax.get(k_, 0.0), q[0])
            def dome_point(p0_, n0_):
                q = sph(p0_)
                if q is None:
                    return None
                rho, dn, up, ph_ = q
                if up <= 0.0:                  # (below its equator a ball curves back in, under the deltoid like a
                    return None                # shelf: there the arm's straight cylinder takes over)
                th = int(math.degrees(math.acos(max(-1.0, min(1.0, up)))) // 8); pb = int((ph_ + math.pi) / (2 * math.pi) * NB) % NB
                rm = max(rhomax.get((th + dt, (pb + k) % NB), 0.0) for dt in (-1, 0, 1) for k in (-1, 0, 1))
                if rm < 1e-4:
                    return None
                share_ = min(1.0, (rho / rm) / 0.85)
                if n0_.dot(dn) < -0.3:
                    share_ = min(share_, 0.9)
                R0 = env(T_EQ, ph_)
                tt = T_EQ - (R0 * max(0.0, up)) / L_                 # the height along the arm this point lands at
                an = anat(ph_)
                lob = relief_s(tt, an, R0)                           # (only creases cut INTO the ball, nothing on it)
                return C_ + dn * ((R0 + lob) * share_), up, an
            for vi, (v, p0, (tp, rlp, php, rvp)) in enumerate(zip(o.data.vertices, pre, P0)):
                if _lab[vi] != _mainlab:
                    continue
                cur = o.matrix_world @ v.co
                # place along the arm: the upper arm keeps its sculpted place (its shoulder is sculpted from the
                # guides; its hidden end was left unsculpted), the forearm takes the clean one
                # (upper arm below the shoulder: the clean place too; the sculpted one carried a folded strip at
                # t 0.46-0.61 that showed as a dashed crack across the back of the arm)
                # (upper arm: its sculpted place at the shoulder, the clean one once the built arm has taken over: on
                # the inner arm's stitched patch the fading shoulder sculpt pushed along bad directions into a slit)
                if part == "upper":
                    # its sculpted distance and direction out from the line, but at its ORIGINAL height along the arm:
                    # the guide sculpt slid points down past their neighbours (folds, a dark slit on the inner arm)
                    # (v15: the clean skin's own direction round the arm too: the guide-sculpted one spaced the points
                    # unevenly round the arm, and the crisp creases between parts came out as jagged zigzags)
                    bse = a0_ + ax_ * (L_ * tp) + rvp
                else:
                    bse = p0
                # anyway, and sculpted cap points near the arm's line were pushed out into spikes)
                if part == "fore" and tp > 1.78:     # (the wrist end reaches down INTO the fist; ending at 1.96 it sat
                    bse = bse + ax_ * L_ * ((tp - 1.78) * 0.9)   # on the fist's narrow top as a disc)
                t, rl, ph, rv = polar(bse)
                if rl < 1e-6:
                    continue
                if part == "upper":
                    w = 1.0                        # (the whole upper arm is built now, the shoulder as a dome; except the side in the chest: a
                    # sculpted top left a ridge and a ledge where it met the built deltoid)      # (the built deltoid lobes take over just below the shoulder top;
                    # the guide-sculpted deltoid was one slab with a brim, like armour)      # (the built deltoid heads take over by t 0.40: later, the
                    # sculpted deltoid's faded bottom edge stood out as a hard lip like a shoulder pad)            # (only the shoulder top stays as the guides sculpted it, where
                    # it joins the trap; the guide sculpt lower down folded the skin into a dashed crack)
                else:
                    w = 1.0
                target = surface(t, ph)
                kk = max(0.75, min(1.0, target / 0.45))   # (on thin arms smaller tucks, but not so small that the
                # two skins lie level and flicker into a ragged edge, as on the beginner)
                # the two skins cross at t ~0.95, on the elbow's flat stretch: the forearm's rounded top stays well
                # inside the upper arm above it (crossing higher, its rim peeked out as a cup), the upper arm's open
                # end slips under the forearm below it
                # (the forearm stays a little UNDER the arm's surface down to the elbow and the upper arm's end drops
                # steeply under it: one crisp crossing line; drifting through level they made a sawtooth edge)
                # (2026-12-05 v14, "remove the line in the middle of the arm": the crossing was a 58-degree crease 0.012
                # deep, the upper arm diving steeply onto a flat forearm. The upper arm's cut end is slanted (it ends at
                # t 0.964 on the inner front, 1.015 at the back) and the forearm's top reaches t 0.894, so the crossing
                # sits at t ~0.94: the forearm stays just 0.003 under the surface above it, the upper arm turns in
                # gently, so they cross in a notch under 0.003 deep; both ends are 0.033+ deep at their cut edges (an
                # edge left near the surface showed as a lip at the inner elbow), and the shading across it is the
                # surface's own (ELBN below), so no dark band)
                if part == "upper":
                    target -= 0.006 * ss((t - 0.935) / 0.015) + 0.029 * ss((t - 0.95) / 0.015)
                else:
                    target -= 0.003 * ss((0.96 - t) / 0.02) + 0.032 * ss((0.92 - t) / 0.03)
                tref = max(min(tp, 0.93), 0.20) if part == "upper" else max(min(tp, 1.80), 0.90)   # (wrist end kept round: from 1.88 it came out a flat disc)
                rr = ring_at(tref, php)
                share = 1.0 if rr < 1e-4 else min(1.0, (rlp / rr) / 0.85)
                if rvp.length > 1e-6 and pren[vi].dot(rvp.normalized()) < -0.3:
                    share = min(share, 0.9)
                clean = (bse - rv) + rv.normalized() * (target * share)
                if part == "upper" and tp < T_EQ + 0.12:
                    dpt = dome_point(p0, pren[vi])
                    DOMEN[0] += 1 if dpt is not None else 0
                    if dpt is not None:
                        wd = ss(dpt[1] / 0.30)        # (by height on the ball: none at its equator, where it meets the arm)
                        clean = clean + (dpt[0] - clean) * wd
                if part == "upper":
                    # on the side of the shoulder buried in the chest the sculpted skin stays (pushed straight out
                    # from the arm's line it went through the chest as spikes; stopped at the chest it tore)
                    w *= 1.0 - (1.0 - ss((abs(adiff(anat(ph), 180.0)) - 25.0) / 90.0)) * (1.0 - ss((t - 0.15) / 0.30)) * ss((tp - 0.02) / 0.14)   # (not on the dome; a wide,
                    # gentle edge: a narrow one drew a hard line across the front of the shoulder)
                newp = cur + (clean - cur) * w
                v.co = mwi_ @ newp
                if sd == "Left" and 0.30 < t < 2.6:      # (the right side's shading is the left's mirror)
                    # the clean surface's own direction (no tucks) for the shading: both skins then shade exactly alike
                    # across the crossing (each one's own bent end drew a dark line round the elbow); over the whole
                    # built arm, not just the elbow (blending the plain body's shading in drew a ring on the beginner's
                    # upper arm where the clean tube leaves the plain shape)
                    def _P(tt, pp):
                        return a0_ + ax_ * (L_ * tt) + (e1 * math.cos(pp) + e2 * math.sin(pp)) * surface(tt, pp)
                    _nE = (_P(t, ph + 0.03) - _P(t, ph - 0.03)).cross(_P(t + 0.01, ph) - _P(t - 0.01, ph)).normalized()
                    if _nE.dot(rv) < 0:
                        _nE = -_nE
                    ELBN.setdefault(o.name, {})[vi] = (_nE, ss((t - 0.30) / 0.12))   # (to the end in the fist: the wrist end shaded with its own crumpled normals)
                if os.environ.get("PIECES_DEBUG") == "1":
                    for _k, _val in (("dbg_tp", tp), ("dbg_share", share), ("dbg_w", w), ("dbg_rl", rl), ("dbg_tgt", target)):
                        _at = o.data.attributes.get(_k) or o.data.attributes.new(_k, "FLOAT", "POINT")
                        _at.data[vi].value = _val
                    _ca = o.data.color_attributes.get("dbg_muscle") or o.data.color_attributes.new("dbg_muscle", "FLOAT_COLOR", "POINT")
                    _i = dominant(t, anat(ph)) if w > 0.5 else -1
                    _pal = [(0.85, 0.3, 0.3), (0.3, 0.45, 0.95), (0.95, 0.75, 0.2), (0.6, 0.9, 0.4), (0.7, 0.35, 0.85),
                            (0.3, 0.85, 0.85), (0.95, 0.5, 0.75), (0.9, 0.55, 0.2), (0.45, 0.7, 0.35), (0.5, 0.5, 0.9), (0.8, 0.8, 0.5)]
                    _c = _pal[_i % len(_pal)] if _i >= 0 else (0.75, 0.75, 0.75)
                    _ca.data[vi].color = (_c[0], _c[1], _c[2], 1.0)
            o.data.update()
            if part == "upper":
                print("[Pieces] %s shoulder dome points: %d" % (sd, DOMEN[0]), flush=True)
        if CLEAN_ARMS:
            if BLOBS:
                # (the shoulder dome keeps the old shoulder's full size; the plain arm sinks under the pieces only
                # below it, gradually; a plain arm (FADE 0): no inset at all)
                _env_b = lambda tt, pp: env(tt, pp) * (1.0 - BLOB_BASE_IN * FADE * ss((tt - T_EQ) / 0.25))
                _bi = BLOB_BASE_IN * FADE
                # (user 2026-12-07 on v6: "the gap fill on top of the shoulder is flat": the game's deltoid is one
                # ROUND ball over the top (refs 142, 145, 165, 166), so the dome's top rises with the muscle, highest
                # in the middle and rolling down into the side pieces; a plain arm (FADE 0) keeps the old shoulder)
                _lift = lambda th: 1.0 + BLOB_TOP_LIFT * FADE * (1.0 - cap_inset_w(th)) ** BLOB_TOP_EXP
                # (v8, user on v7: "from a front view you can see how flat on top of the shoulder is": measured, the
                # max shoulder reached 0.55 up but 0.85 out (a squashed ball). The top now follows a round ARC: an
                # ellipse whose side is the muscle's outer size there and whose top is BLOB_ROUND of that, so the
                # front outline is one curve from the neck side over the top and down the outside)
                _ph8 = [math.radians(a_) for a_ in range(-180, 180, 10)]
                _side = lambda ph: env(T_EQ, ph) * (1.0 + BLOB_H * FADE * BLOB_ROUND_SIDE)
                _atop = BLOB_ROUND * sum(_side(p_) for p_ in _ph8) / len(_ph8)
                def _round(th, ph, rb):
                    a_s = _side(ph)
                    e_ = 1.0 / math.sqrt((math.cos(th) / _atop) ** 2 + (math.sin(th) / a_s) ** 2)
                    a_ = FADE * (1.0 - cap_inset_w(th)) ** BLOB_TOP_EXP
                    return rb + (max(rb, e_) - rb) * a_
                clean_arm_mesh(sd, objs, a0_, ax_, L_, e1, e2, _env_b, T_EQ, _mainlab_of(objs[0]), _env_b,
                               lambda tt, an, rr: 0.0, anat, na=BLOB_BASE_NA, step=0.035,
                               cap_lift=_lift if (BLOB_TOP_LIFT > 0 and BLOB_ROUND <= 0) else None,
                               cap_round=_round if BLOB_ROUND > 0 else None)
                add_blobs(sd, objs, a0_, ax_, L_, e1, e2, env, T_EQ, STONE_PARTS, FADE)
            else:
                clean_arm_mesh(sd, objs, a0_, ax_, L_, e1, e2, surface, T_EQ, _mainlab_of(objs[0]), env, relief_s, anat)
    # CLEAN ARM MESH (2026-12-06, user: "three piles of clay with a line directly separating each pile", "the bodies
    # should be cartoony, cartoony and smooth"): the arm skins were the generated body's uneven points pushed onto the
    # shape and patched (folds, spikes, a shelf under the shoulder that no shape change could fix). Each arm piece is now
    # REBUILT as an even grid of rings round the arm that lies exactly on the shape (surface(t, angle)): the upper arm =
    # a shoulder cap (its outline taken from the sculpted shoulder just built, so it still meets the chest and traps the
    # same way) + the tube down to the elbow, closed under the forearm; the forearm = a closed top inside the upper arm
    # (export_body_morph's elbow_cap rounds it about the joint) + the tube down into the fist. The skins cross at the
    # elbow exactly as before (the same tucks). The right arm is the exact mirror of the left. Both pieces are closed
    # shells (they were before too: nothing is stitched to the torso).
    CLEAN_ARMS = os.environ.get("PIECES_ARM_CLEAN", "1") == "1"
    # MUSCLE PIECES ON A PLAIN ARM (2026-12-07, after studying all ~90 game screenshots: "still looks like neither
    # references"): the game's muscles are each their OWN low-poly oval piece (flat facets that catch the light = the
    # "wrinkled/veiny" look in the tan and orange close-ups), laid on a plain limb and overlapping, so the creases are
    # simply where one piece goes into the next; long ovals along the arm, different sizes. So the arm skin is now
    # PLAIN (the clean grid at a crease's depth, coarse) and every part of STONE_PARTS is a separate low-poly dome
    # piece (UV sphere 14 x 9, the bottom half buried) in the same mesh, parented to the same bone. Far fewer triangles
    # than the finely sculpted skin.
    BLOBS = os.environ.get("PIECES_ARM_BLOBS", "1") == "1"
    BLOB_BASE_IN = float(os.environ.get("PIECES_BLOB_BASE_IN", "0.10"))   # the plain arm this far under the muscles' tops
    # (user 2026-12-07 on v5: "fill those gaps": pieces bigger so they always overlap, the plain arm higher so a spot
    # where three pieces meet can't show a deep hole, the shoulder top solid like the old one)
    BLOB_ST = float(os.environ.get("PIECES_BLOB_ST", "1.10"))
    BLOB_SA = float(os.environ.get("PIECES_BLOB_SA", "1.15"))
    BLOB_EXP = float(os.environ.get("PIECES_BLOB_EXP", "0.85"))   # (pillow: full top, steep sides, so neighbours meet high up at
                                                                 # a steep angle and the crease is clean; meeting low near their
                                                                 # thin edges, the crossing line came out jagged)
    def cap_inset_w(th):
        """How much of the inset the shoulder cap gets at angle th from the top: none at the top (the old solid
        shoulder), all of it from 60 deg down."""
        return ss((math.degrees(th) - 35.0) / 40.0)   # (the whole top is the old smooth shoulder: from 22 deg the pieces'
                                                      # top edges stood up round it like the rim of a bowl)
    BLOB_TOP_LIFT = float(os.environ.get("PIECES_BLOB_TOP_LIFT", "0.24"))   # the shoulder top's rise (x radius, full muscle)
    BLOB_TOP_EXP = float(os.environ.get("PIECES_BLOB_TOP_EXP", "0.5"))
    BLOB_ROUND = float(os.environ.get("PIECES_BLOB_ROUND", "0.88"))          # shoulder top height / its side width (0 = off)
    BLOB_ROUND_SIDE = float(os.environ.get("PIECES_BLOB_ROUND_SIDE", "0.85"))
    BLOB_ON_DOME = os.environ.get("PIECES_BLOB_ON_DOME", "1") == "1"
    BLOB_DOME_SINK = float(os.environ.get("PIECES_BLOB_DOME_SINK", "0.05"))   # extra depth under the dome near its top
    BLOB_H = float(os.environ.get("PIECES_BLOB_H", "0.24"))               # each piece's height over the plain arm (x env)
    BLOB_BASE_NA = int(os.environ.get("PIECES_BLOB_BASE_NA", "36"))
    BLOB_NU, BLOB_NV = int(os.environ.get("PIECES_BLOB_NU", "20")), int(os.environ.get("PIECES_BLOB_NV", "12"))
    # MUSCLE PIECES ON THE TORSO AND LEGS TOO (2026-12-07, user after approving the arms: "Now rework the whole body
    # using the same references"): the torso and leg skins become plain smooth shells (no carved creases) a little
    # under the muscles' tops, and every muscle is its own low-poly dome piece laid on them (add_body_blobs below)
    BODY_BLOBS = os.environ.get("PIECES_BODY_BLOBS", "1") == "1"
    TORSO_BASE_IN = float(os.environ.get("PIECES_TORSO_BASE_IN", "0.045"))   # the torso shell this far (studs) under its old size
    LEG_BASE_IN = float(os.environ.get("PIECES_LEG_BASE_IN", "0.045"))        # the leg shell this far (x radius) under its old size
    BODY_H = float(os.environ.get("PIECES_BODY_H", "1.0"))                   # all torso/leg piece heights x this
    BODY_EXP = float(os.environ.get("PIECES_BODY_EXP", "0.6"))
    PIECE_START = {}
    HIPS_HEM = [2.21]     # the hips' bottom edge at the front middle, measured by clean_lower_body (2.21 = the lean body)
    CLEAN_DONE = {}
    CLEAN_ARM_NAMES = {B + "_" + s_ + n_ for s_ in ("Left", "Right") for n_ in ("UpperArm", "LowerArm")}
    NA_ = int(os.environ.get("PIECES_ARM_NA", "80"))   # (80 round: the wrinkle lobes need the finer grid)
    def _mainlab_of(o):
        bt = bmesh.new(); bt.from_mesh(o.data); bt.verts.ensure_lookup_table()
        lab = [-1] * len(bt.verts); sizes = []
        for v0 in bt.verts:
            if lab[v0.index] >= 0:
                continue
            st = [v0]; lab[v0.index] = len(sizes); n_ = 1
            while st:
                x = st.pop()
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if lab[y.index] < 0:
                        lab[y.index] = len(sizes); st.append(y); n_ += 1
            sizes.append(n_)
        bt.free()
        mainl = max(range(len(sizes)), key=lambda i: sizes[i])
        return [l == mainl for l in lab]
    CLEAN_N = {}
    def _write_shell(o, rows, poles, bone, nrows=None):
        """rows: list of rings (world points, NA_ each), top to bottom; poles: (top point, bottom point); nrows: per row
        the shading normals (world) or None (the mesh's own)."""
        mwi = o.matrix_world.inverted()
        bt = bmesh.new()
        dl = bt.verts.layers.deform.verify()
        gi = o.vertex_groups[bone].index
        top = bt.verts.new(mwi @ poles[0]); vr = [[bt.verts.new(mwi @ p) for p in r] for r in rows]
        bot = bt.verts.new(mwi @ poles[1])
        n = len(rows[0])
        for j in range(n):
            bt.faces.new((top, vr[0][(j + 1) % n], vr[0][j]))
            bt.faces.new((bot, vr[-1][j], vr[-1][(j + 1) % n]))
        for i in range(len(vr) - 1):
            for j in range(n):
                bt.faces.new((vr[i][j], vr[i][(j + 1) % n], vr[i + 1][(j + 1) % n], vr[i + 1][j]))
        for v in bt.verts:
            v[dl][gi] = 1.0
        bmesh.ops.recalc_face_normals(bt, faces=bt.faces[:])
        bt.to_mesh(o.data); bt.free()
        o.data.update()
        if nrows is not None:
            CLEAN_N[o.name] = [None] + [n_ for r_, nr_ in zip(rows, nrows) for n_ in (nr_ if nr_ is not None else [None] * len(r_))] + [None]
        PRE[o.name] = [o.matrix_world @ v.co for v in o.data.vertices]
        PREN[o.name] = [(o.matrix_world.to_3x3() @ v.normal).normalized() for v in o.data.vertices]
        ELBN.pop(o.name, None)
    def _append_island(o, pts_world, faces, bone):
        mwi = o.matrix_world.inverted()
        bt = bmesh.new(); bt.from_mesh(o.data); bt.verts.ensure_lookup_table()
        dl = bt.verts.layers.deform.verify(); gi = o.vertex_groups[bone].index
        nv0 = len(bt.verts)
        vs = [bt.verts.new(mwi @ p) for p in pts_world]
        for v in vs:
            v[dl][gi] = 1.0
        newf = [bt.faces.new([vs[i] for i in f]) for f in faces]
        bmesh.ops.recalc_face_normals(bt, faces=newf)
        bt.to_mesh(o.data); bt.free(); o.data.update()
        PRE[o.name] = [o.matrix_world @ v.co for v in o.data.vertices]
        PREN[o.name] = [(o.matrix_world.to_3x3() @ v.normal).normalized() for v in o.data.vertices]
        if o.name in CLEAN_N:
            CLEAN_N[o.name] = CLEAN_N[o.name] + [None] * len(pts_world)
    BLOB_DONE = {}
    DOME_R = {}
    def dome_r(sd, th, ph):
        """The shoulder dome's real radius (as built) at angle th from its top and angle ph round the arm."""
        r_pole, R_, nc, na = DOME_R[sd]
        f = th / (math.pi / 2) * nc - 1.0            # row k (1..nc) sits at th = 90 deg * k / nc
        g = (ph + math.pi) / (2 * math.pi) * na - 0.5
        j0 = int(math.floor(g)); wj = g - j0; j0 %= na; j1 = (j0 + 1) % na
        def at(i):
            return R_[i][j0] * (1 - wj) + R_[i][j1] * wj
        if f < 0.0:
            w = f + 1.0
            return r_pole * (1 - w) + at(0) * w
        i0 = min(nc - 1, int(math.floor(f))); i1 = min(nc - 1, i0 + 1); w = min(1.0, f - i0)
        return at(i0) * (1 - w) + at(i1) * w
    def add_blobs(sd, objs, a0_, ax_, L_, e1, e2, env, T_EQ, STONE_PARTS, FADE):
        ua_o, fa_o = objs
        if sd == "Right" and "Left" in BLOB_DONE:
            for o, key, bone in ((ua_o, "ua", "RightUpperArm"), (fa_o, "fa", "RightLowerArm")):
                for pts, faces in BLOB_DONE["Left"][key]:
                    _append_island(o, [Vector((-p.x, p.y, p.z)) for p in pts], [list(reversed(f)) for f in faces], bone)
            print("[Pieces] Right arm muscle pieces: mirror of the left", flush=True)
            return
        C_ = a0_ + ax_ * (L_ * T_EQ)
        NU, NV = BLOB_NU, BLOB_NV
        store = {"ua": [], "fa": []}
        for (nm, tc, ac, st, sa, hh) in STONE_PARTS:
            upper = tc < 0.95
            st, sa = st * BLOB_ST, sa * BLOB_SA
            ph_c = math.radians(ac)
            # STACKING ORDER like stones (the game's pieces always have one clearly on top: two pieces at the same
            # height overlapping drew a wandering, torn-looking crease): shoulder row on top, the upper-arm row under
            # it, the forearm row under the upper arm at the elbow
            layer = 1.0 if tc < 0.35 else (0.86 if tc < 0.95 else 0.80)
            H = hh * layer * BLOB_H * FADE * env(min(max(tc, T_EQ), 1.9), ph_c)
            SINK = 0.03 + 0.06 * (1.0 - FADE)      # (a plain arm keeps its pieces fully inside: no flicker on the skin)
            def place(x, y, z):
                t = tc + st * x
                t = min(t, 1.04) if upper else max(t, 0.86)      # (past the elbow: stopping flat at it left a notch)
                t = max(t, -0.45)
                ph = math.radians(ac + sa * y)
                dirr = e1 * math.cos(ph) + e2 * math.sin(ph)
                if t >= T_EQ:
                    Rb = env(t, ph) * (1.0 - BLOB_BASE_IN * FADE * ss((t - T_EQ) / 0.25))
                    h = -SINK * Rb + (H + 0.03 * Rb * FADE) * max(z, 0.0) ** BLOB_EXP if z >= 0 else -SINK * Rb - 0.05 * Rb * (-z)
                    return a0_ + ax_ * (L_ * t) + dirr * (Rb + h)
                R0 = env(T_EQ, ph) * (1.0 - BLOB_BASE_IN * FADE)
                c = max(-0.99, min(0.99, (T_EQ - t) * L_ / R0))
                dn = (-ax_) * c + dirr * math.sqrt(1.0 - c * c)
                wtop = cap_inset_w(math.acos(c))
                R0 = env(T_EQ, ph)                                    # (on the full-size shoulder dome)
                if BLOB_ON_DOME and sd in DOME_R:
                    # (v7: the pieces sit ON the round dome as built and grow out of it gradually toward the side, so
                    # the top is one smooth ball and the creases run down between the heads; sunk a fixed depth under
                    # a flatter ball, their top edges came out of the dome as a ring round the top)
                    D = dome_r(sd, math.acos(c), ph)
                    sk = SINK + BLOB_DOME_SINK * (1.0 - wtop)
                    Ht = H * wtop
                    h = -sk * R0 + (Ht + 0.03 * R0 * FADE * wtop) * max(z, 0.0) ** BLOB_EXP if z >= 0 else -sk * R0 - 0.05 * R0 * (-z)
                    return C_ + dn * (D + h)
                # (near the top the pieces sink into the one smooth dome, like the old shoulder: standing on it, their
                # top edges made a rim like a cup with a dip inside)
                Ht = H * wtop
                deep = 0.45 * (1.0 - wtop) * R0     # (near the top the whole piece goes deep inside: the old shoulder is flatter
                                                    # on top than a ball, and pieces sitting just under a ball poked through it
                                                    # as a thin ring)
                h = (-SINK * R0 + (Ht + 0.03 * R0 * FADE * wtop) * max(z, 0.0) ** BLOB_EXP if z >= 0 else -SINK * R0 - 0.05 * R0 * (-z)) - deep
                return C_ + dn * (R0 + h)
            pts = [place(0.0, 0.0, 1.0)]
            for iv in range(1, NV):
                v = math.pi * iv / NV; zz = math.cos(v); sv = math.sin(v)
                for iu in range(NU):
                    u = 2 * math.pi * iu / NU
                    pts.append(place(sv * math.cos(u), sv * math.sin(u), zz))
            pts.append(place(0.0, 0.0, -1.0))
            faces = []
            for iu in range(NU):
                faces.append([0, 1 + iu, 1 + (iu + 1) % NU])
            for iv in range(NV - 2):
                b0, b1 = 1 + iv * NU, 1 + (iv + 1) * NU
                for iu in range(NU):
                    faces.append([b0 + iu, b1 + iu, b1 + (iu + 1) % NU, b0 + (iu + 1) % NU])
            last = len(pts) - 1; bl = 1 + (NV - 2) * NU
            for iu in range(NU):
                faces.append([last, bl + (iu + 1) % NU, bl + iu])
            o, key, bone = (ua_o, "ua", sd + "UpperArm") if upper else (fa_o, "fa", sd + "LowerArm")
            _append_island(o, pts, faces, bone)
            store[key].append((pts, faces))
        BLOB_DONE[sd] = store
        print("[Pieces] %s arm muscle pieces: %d on the upper arm, %d on the forearm" % (sd, len(store["ua"]), len(store["fa"])), flush=True)
    def clean_arm_mesh(sd, objs, a0_, ax_, L_, e1, e2, surface, T_EQ, main_mask, env, relief_s, anat, na=None, step=0.0185, cap_lift=None, cap_round=None):
        ua_o, fa_o = objs
        if sd == "Right" and "Left" in CLEAN_DONE:
            # the exact mirror of the left arm (x -> -x), ring order reversed so the faces still point out
            for o, key, bone in ((ua_o, "ua", "RightUpperArm"), (fa_o, "fa", "RightLowerArm")):
                rows, poles, nrows = CLEAN_DONE["Left"][key]
                mrows = [[Vector((-p.x, p.y, p.z)) for p in reversed(r)] for r in rows]
                mn = [None if nr is None else [(Vector((-q.x, q.y, q.z)), w_) for (q, w_) in reversed(nr)] for nr in nrows]
                _write_shell(o, mrows, tuple(Vector((-p.x, p.y, p.z)) for p in poles), bone, mn)
            print("[Pieces] Right arm: clean mirror of the left", flush=True)
            return
        NA = na or NA_
        PH = [-math.pi + (j + 0.5) * 2 * math.pi / NA for j in range(NA)]
        def ring(t, off=0.0, scale=1.0):
            c = a0_ + ax_ * (L_ * t)
            return [c + (e1 * math.cos(ph) + e2 * math.sin(ph)) * max(0.02, (surface(t, ph) - off) * scale) for ph in PH]
        def _P(tt, pp):
            return a0_ + ax_ * (L_ * tt) + (e1 * math.cos(pp) + e2 * math.sin(pp)) * surface(tt, pp)
        def nring(t, w=1.0):                       # the shape's own direction (the same on both skins at the elbow)
            out = []
            for ph in PH:
                n_ = (_P(t, ph + 0.03) - _P(t, ph - 0.03)).cross(_P(t + 0.01, ph) - _P(t - 0.01, ph)).normalized()
                rv_ = e1 * math.cos(ph) + e2 * math.sin(ph)
                out.append((-n_ if n_.dot(rv_) < 0 else n_, w))
            return out
        # the shoulder cap: the sculpted shoulder's own outline round the ball centre C (max distance per direction),
        # holes filled, smoothed (cartoony), joined to the tube's own shape at the ball's equator
        C_ = a0_ + ax_ * (L_ * T_EQ)
        NT = 30
        cap = [[0.0] * NA for _ in range(NT)]
        mw = ua_o.matrix_world
        for vi, v in enumerate(ua_o.data.vertices):
            if not main_mask[vi]:
                continue
            dv = mw @ v.co - C_; rho = dv.length
            if rho < 1e-6:
                continue
            dn = dv / rho; up = -dn.dot(ax_)
            if up <= 0.0:
                continue
            th = math.acos(min(1.0, up)); rr = dn + ax_ * up
            ph = math.atan2(rr.dot(e2), rr.dot(e1)) if rr.length > 1e-6 else 0.0
            i = min(NT - 1, int(th / (math.pi / 2) * NT)); j = int((ph + math.pi) / (2 * math.pi) * NA) % NA
            cap[i][j] = max(cap[i][j], rho)
        for _ in range(60):                       # (holes: the side inside the chest has no outer skin)
            empty = [(i, j) for i in range(NT) for j in range(NA) if cap[i][j] <= 0.0]
            if not empty:
                break
            for (i, j) in empty:
                nb = [cap[i2][j2 % NA] for i2, j2 in ((i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1)) if 0 <= i2 < NT and cap[i2][j2 % NA] > 0]
                if nb:
                    cap[i][j] = sum(nb) / len(nb)
        for _ in range(int(os.environ.get("PIECES_ARM_CAP_SMOOTH", "24"))):
            cap = [[(4 * cap[i][j] + cap[max(0, i - 1)][j] + cap[min(NT - 1, i + 1)][j] + cap[i][(j - 1) % NA] + cap[i][(j + 1) % NA]) / 8.0
                    for j in range(NA)] for i in range(NT)]
        # (the sculpted shoulder is up to 10% narrower than the new arm at the ball's equator, which left a ledge under
        # it: each direction is widened to meet the arm there, fading to nothing at the top, so the top still sits under
        # the traps where it was)
        _eq = [cap[NT - 1][j] for j in range(NA)]
        _fac = [surface(T_EQ, ph) / max(1e-4, _eq[j]) for j, ph in enumerate(PH)]
        for i in range(NT):
            th_ = (i + 0.5) / NT * (math.pi / 2); w_ = math.sin(th_) ** 2
            cap[i] = [cap[i][j] * (1.0 + (_fac[j] - 1.0) * w_) for j in range(NA)]
        def capr(th, j):
            f = th / (math.pi / 2) * NT - 0.5; i0 = max(0, min(NT - 1, int(math.floor(f)))); i1 = min(NT - 1, i0 + 1); w = max(0.0, min(1.0, f - i0))
            return cap[i0][j] * (1 - w) + cap[i1][j] * w
        rows = []
        NCAP = 14
        # (the ball with the shape's own creases, as the old dome had them; the sculpted outline only keeps the top from
        # rising over the traps: as a SMOOTHED ratio, so there is no line where the limit takes over)
        ANA, QQ = [], []
        for k in range(1, NCAP + 1):
            th = (math.pi / 2) * k / NCAP
            a_r, q_r = [], []
            for j, ph in enumerate(PH):
                R0 = env(T_EQ, ph)
                tt_ = T_EQ - (R0 * math.cos(th)) / L_
                ana = R0 + relief_s(tt_, anat(ph), R0)
                a_r.append(ana); q_r.append(min(1.0, capr(th, j) / max(1e-4, ana)))
            ANA.append(a_r); QQ.append(q_r)
        for _ in range(16):
            QQ = [[(4 * QQ[i][j] + QQ[max(0, i - 1)][j] + QQ[min(NCAP - 1, i + 1)][j] + QQ[i][(j - 1) % NA] + QQ[i][(j + 1) % NA]) / 8.0
                   for j in range(NA)] for i in range(NCAP)]
        for k in range(1, NCAP + 1):              # the cap, from near the pole to the equator
            th = (math.pi / 2) * k / NCAP
            r_ = []
            for j, ph in enumerate(PH):
                dirr = e1 * math.cos(ph) + e2 * math.sin(ph)
                dn = (-ax_) * math.cos(th) + dirr * math.sin(th)
                wq = ss((th - math.radians(45)) / math.radians(45))   # (a long, gentle blend: a short one drew a faint band on the plain arm)
                # (blend the RADIUS along the dome toward the arm's own size at the equator; blending toward one fixed
                # point on the equator bunched these rows into a little ledge that showed as a line on the plain arm)
                tube_pt = C_ + dn * surface(T_EQ, ph)
                _rb = ANA[k - 1][j] * QQ[k - 1][j] * (cap_lift(th) if cap_lift else 1.0)
                if cap_round:
                    _rb = cap_round(th, ph, _rb)
                cap_pt = C_ + dn * _rb
                r_.append(cap_pt + (tube_pt - cap_pt) * wq)
            rows.append(r_)
        pole_top = C_ + (-ax_) * (sum(cap[0]) / NA * (cap_lift(0.0) if cap_lift else 1.0))
        if cap_round:
            pole_top = C_ + (-ax_) * (sum(cap_round(0.0, ph, cap[0][j]) for j, ph in enumerate(PH)) / NA)
        DOME_R[sd] = ((pole_top - C_).length, [[(p - C_).length for p in r_] for r_ in rows[:NCAP]], NCAP, NA)
        if os.environ.get("PIECES_DEBUG_DOME") == "1" and sd == "Left":
            for jj in range(0, NA, NA // 8):
                print("[Dome] ph %4.0f env %.3f pole %.3f | %s" % (math.degrees(PH[jj]), env(T_EQ, PH[jj]), (pole_top - C_).length,
                      " ".join("%.3f" % (rows[k][jj] - C_).length for k in range(NCAP))), flush=True)
            print("[Dome] C", tuple(round(x, 3) for x in C_), "ax", tuple(round(x, 3) for x in ax_), "e1", tuple(round(x, 3) for x in e1), "e2", tuple(round(x, 3) for x in e2), flush=True)
        nrows = [None] * len(rows)
        tt = T_EQ + 0.02
        while tt < 0.935:                          # the tube to the elbow
            rows.append(ring(tt)); nrows.append(nring(tt, ss((tt - 0.70) / 0.15)) if tt > 0.70 else None); tt += step
        # (the end: just under the forearm where they cross at the elbow, then ROUNDED like the back of an elbow, as one
        # smooth curve: a bent arm shows it behind the elbow, where a flat or stepped end drew rings and a ledge; on a
        # straight arm it all sits inside the forearm)
        T_S = 0.935
        Rm_ = sum(surface(T_S, ph) for ph in PH) / NA
        Dz_ = 0.62 * Rm_ / L_
        def tuck_u(t):
            return 0.006 * ss((t - 0.935) / 0.015) + 0.016 * ss((t - 0.95) / 0.03)
        for k in range(0, 17):                     # (rows close together where it turns under: sparse, the turn drew a line)
            be = (math.pi / 2) * (k / 17.0) ** 1.6
            t_ = T_S + Dz_ * math.sin(be)
            rr = []
            for ph in PH:
                a_ = surface(min(t_, 1.25), ph) - tuck_u(t_)
                b_ = surface(T_S, ph) * math.cos(be)
                hq = max(0.0, min(1.0, 0.5 + 0.5 * (b_ - a_) / 0.03))
                rr.append(max(0.01, b_ * (1 - hq) + a_ * hq - 0.03 * hq * (1 - hq)))
            rows.append([a0_ + ax_ * (L_ * t_) + (e1 * math.cos(ph) + e2 * math.sin(ph)) * rr[j] for j, ph in enumerate(PH)])
            nrows.append(nring(t_, 1.0 - ss(k / 4.0)) if k <= 3 else None)
        pole_bot = a0_ + ax_ * (L_ * (T_S + Dz_))
        _write_shell(ua_o, rows, (pole_top, pole_bot), sd + "UpperArm", nrows)
        ua_rows = (rows, (pole_top, pole_bot), nrows)
        # the forearm: a closed top inside the upper arm, then the tube down into the fist
        def tuck_f(t):
            return 0.003 * ss((0.96 - t) / 0.02) + 0.032 * ss((0.92 - t) / 0.03)
        T0 = 0.89
        r_eq = [surface(T0, ph) - tuck_f(T0) for ph in PH]
        h_ = 0.55 * (sum(r_eq) / NA) / L_
        rows = []
        for k in range(1, 7):
            al = (math.pi / 2) * k / 6
            c = a0_ + ax_ * (L_ * (T0 - h_ * math.cos(al)))
            rows.append([c + (e1 * math.cos(ph) + e2 * math.sin(ph)) * (r_eq[j] * math.sin(al)) for j, ph in enumerate(PH)])
        pole_ftop = a0_ + ax_ * (L_ * (T0 - h_))
        nrows = [None] * len(rows)
        tt = T0 + 0.0185
        # (down INTO the fist and narrowing inside it: the fist's rounded top sits up in the forearm's end; a straight
        # tube stopping there showed as a cuff over the fist)
        while tt < 2.22:
            rows.append(ring(tt, tuck_f(tt), 1.0 - 0.45 * ss((tt - 1.98) / 0.24))); nrows.append(nring(tt, 1.0 - ss((tt - 1.0) / 0.15)) if tt < 1.15 else None); tt += step
        rows.append(ring(2.23, 0.0, 0.40)); rows.append(ring(2.24, 0.0, 0.2)); nrows += [None, None]
        pole_fbot = a0_ + ax_ * (L_ * 2.245)
        _write_shell(fa_o, rows, (pole_ftop, pole_fbot), sd + "LowerArm", nrows)
        CLEAN_DONE[sd] = {"ua": ua_rows, "fa": (rows, (pole_ftop, pole_fbot), nrows)}
        print("[Pieces] %s arm: clean meshes, upper %d points, forearm %d points" % (sd, len(ua_o.data.vertices), len(fa_o.data.vertices)), flush=True)
    DBG = {} if os.environ.get("PIECES_DEBUG") == "1" else None
    def unfold(sd):
        """Fold cleanup: faces of the arm's OUTER skin turned inside out (a point slid past its neighbours where the
        shoulder sculpt fades out; it showed as a dashed crack round the arm) get their points relaxed, only there."""
        ub = rig.data.bones[sd + "UpperArm"]
        a0_, a1_ = rig.matrix_world @ ub.head_local, rig.matrix_world @ ub.tail_local
        ax_ = (a1_ - a0_).normalized(); L_ = (a1_ - a0_).length
        o = bpy.data.objects[B + "_" + sd + "UpperArm"]
        mw = o.matrix_world; m3 = mw.to_3x3(); mwi = mw.inverted()
        bm2 = bmesh.new(); bm2.from_mesh(o.data); bm2.verts.ensure_lookup_table()
        def tr(p):
            d = p - a0_; t = d.dot(ax_) / L_; r = d - ax_ * d.dot(ax_)
            return t, r
        fixed = 0
        for _round in range(6):
            bm2.normal_update()
            rmax = {}
            for v2 in bm2.verts:
                t, r = tr(mw @ v2.co)
                k = (round(t * 40), int((math.atan2(r.y, r.x) + math.pi) / (2 * math.pi) * 36))
                rmax[k] = max(rmax.get(k, 0.0), r.length)
            bad = set()
            for f in bm2.faces:
                c = mw @ f.calc_center_median(); t, r = tr(c)
                if not (0.25 < t < 0.88) or r.length < 1e-6:
                    continue
                k = (round(t * 40), int((math.atan2(r.y, r.x) + math.pi) / (2 * math.pi) * 36))
                if r.length > 0.9 * rmax.get(k, 0.0) and (m3 @ f.normal).normalized().dot(r.normalized()) < -0.3:
                    for v2 in f.verts:
                        bad.add(v2)
                        for e in v2.link_edges:
                            bad.add(e.other_vert(v2))
            if not bad:
                break
            fixed += len(bad)
            for _ in range(4):
                newp = {}
                for v2 in bad:
                    nb_ = [e.other_vert(v2).co for e in v2.link_edges]
                    if nb_:
                        newp[v2] = v2.co * 0.4 + (sum(nb_, Vector()) / len(nb_)) * 0.6
                for v2, c in newp.items():
                    v2.co = c
        bm2.to_mesh(o.data); bm2.free(); o.data.update()
        print("[Pieces] %s arm fold cleanup: %d points relaxed" % (sd, fixed), flush=True)
    def lobe_cap(sd):
        """The shoulder top keeps its sculpted shape (where it meets the trap), and the round deltoid heads are added ON
        it as raised lobes along its own outward direction (left plain it stuck up as a cone above the lobes below)."""
        ub = rig.data.bones[sd + "UpperArm"]
        a0_, a1_ = rig.matrix_world @ ub.head_local, rig.matrix_world @ ub.tail_local
        ax_, L_ = (a1_ - a0_).normalized(), (a1_ - a0_).length
        e1 = ax_.cross(Vector((0, 1, 0))).normalized(); e2 = ax_.cross(e1)
        o = bpy.data.objects[B + "_" + sd + "UpperArm"]; mw = o.matrix_world; m3 = mw.to_3x3(); mwi = mw.inverted()
        pre = PRE[o.name]
        bm2 = bmesh.new(); bm2.from_mesh(o.data); bm2.verts.ensure_lookup_table(); bm2.normal_update()
        lab = [-1] * len(bm2.verts); sizes = []
        for v0 in bm2.verts:
            if lab[v0.index] >= 0:
                continue
            st = [v0]; lab[v0.index] = len(sizes); n_ = 1
            while st:
                x = st.pop()
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if lab[y.index] < 0:
                        lab[y.index] = len(sizes); st.append(y); n_ += 1
            sizes.append(n_)
        main = max(range(len(sizes)), key=lambda i: sizes[i])
        delts = [m for m in ARM_MUSCLES if m[0].startswith("Delt")]
        moves = {}
        for v2 in bm2.verts:
            if lab[v2.index] != main:
                continue
            d = pre[v2.index] - a0_; tp = d.dot(ax_) / L_
            if not (-0.45 < tp < 0.12):
                continue
            pw = mw @ v2.co; dd = pw - a0_; r = dd - ax_ * dd.dot(ax_)
            if r.length < 1e-6:
                continue
            ph = math.atan2(r.dot(e2), r.dot(e1)); a = math.degrees(ph)
            an = adiff(a if sd == "Left" else 180.0 - a, 0.0)
            nrm = (m3 @ v2.normal).normalized()
            facing = nrm.dot(r.normalized())
            if facing < 0.2:
                continue
            medial = ss((abs(adiff(an, 180.0)) - 35.0) / 40.0)     # (not on the side buried in the chest)
            acc = 0.0
            for (nm, size, t0, t1, a0, aw, h, pk, sq) in delts:
                u = (tp - t0) / (t1 - t0)
                if u <= 0.0 or u >= 1.0:
                    continue
                uu = u ** (math.log(0.5) / math.log(pk)); x = 2 * uu - 1
                y = adiff(an, a0) / aw[0]
                rr = (abs(x) ** sq + abs(y) ** sq) ** (1.0 / sq)
                if rr < 1.0:
                    acc += (0.75 * h * size * (1 - rr * rr) ** (0.8 + 0.8 * (1 - size))) ** 4
            capw = 1.0 - ss((tp + 0.38) / 0.24)
            grow_cap = float(os.environ.get("PIECES_CAP_GROW", "0.0")) * A_
            lobe = (acc ** 0.25 / 0.75 * float(os.environ.get("PIECES_CAP_LOBE", "1.15")) + grow_cap) * medial * ss((facing - 0.2) / 0.3) * capw
            if lobe > 1e-5:
                moves[v2] = v2.co + mwi.to_3x3() @ (nrm * lobe)
        for v2, c in moves.items():
            v2.co = c
        # the shoulder top smoothed gently (the guide sculpt left a hard crest across it, read as a brim)
        cap = {}
        for v2 in bm2.verts:
            if lab[v2.index] != main or v2.is_boundary:
                continue
            tp = (pre[v2.index] - a0_).dot(ax_) / L_
            if -0.6 < tp < 0.15:
                cap[v2] = 1.0 - ss((tp + 0.05) / 0.2)
        for _ in range(10):
            for lam in (0.5, -0.52):
                newp = {}
                for v2, wt in cap.items():
                    nb_ = [e.other_vert(v2).co for e in v2.link_edges]
                    if nb_:
                        newp[v2] = v2.co + (sum(nb_, Vector()) / len(nb_) - v2.co) * lam * wt
                for v2, c in newp.items():
                    v2.co = c
        bm2.to_mesh(o.data); bm2.free(); o.data.update()
    def sculpt_leg(sd):
        """THE LEGS IN THE SAME STYLE as the arms (user 2026-12-05, "yes, keep going" on the three-section arm): the
        thigh one big round section, the calf a smaller one, the parts CUT into them (quads, hamstrings, adductors;
        kneecap, calves, shin), getting smaller toward the foot. The new shape is a function of each point's clean
        position only, so the two sides of the knee seam land on the same spot; at the hip and ankle seams (and the
        glutes) it fades back into the guide-sculpted shape, which the hips and feet still match."""
        SQ = STATS["squat"]; FADEL = ss(SQ / 0.35)
        if FADEL <= 1e-4 or os.environ.get("PIECES_LEG_SECTIONS", "1") != "1":
            return
        hb = rig.data.bones[sd + "UpperLeg"]; lb = rig.data.bones[sd + "LowerLeg"]
        h0 = rig.matrix_world @ hb.head_local; L_ = (rig.matrix_world @ hb.tail_local - h0).length
        ax_ = (rig.matrix_world @ lb.tail_local - h0).normalized()
        e1 = ax_.cross(Vector((0, 1, 0))).normalized(); e2 = ax_.cross(e1)
        NB = 36
        objs = [bpy.data.objects[B + "_" + sd + n] for n in ("UpperLeg", "LowerLeg")]
        def polar(pw):
            d = pw - h0; t = d.dot(ax_) / L_; r = d - ax_ * d.dot(ax_)
            return t, r.length, math.atan2(r.dot(e2), r.dot(e1)), r
        def anat(ph):
            a = math.degrees(ph); return adiff(a if sd == "Left" else 180.0 - a, 0.0)
        CUR = {o.name: [o.matrix_world @ v.co for v in o.data.vertices] for o in objs}
        def slice_(t0, t1, which):
            acc = [0.0] * NB; cnt = [0] * NB
            for o in which:
                for pw in CUR[o.name]:
                    t, rl, ph, _ = polar(pw)
                    if t0 <= t <= t1:
                        k = int((ph + math.pi) / (2 * math.pi) * NB) % NB
                        acc[k] = max(acc[k], rl); cnt[k] = 1
            vals = [x for x, c in zip(acc, cnt) if c]
            mean = sum(vals) / len(vals) if vals else 0.3
            sh = [acc[i] / mean if cnt[i] else 1.0 for i in range(NB)]
            for _ in range(6):                       # (a smooth oval: the old muscle bumps not carried over)
                sh = [0.25 * sh[i - 1] + 0.5 * sh[i] + 0.25 * sh[(i + 1) % NB] for i in range(NB)]
            return sh, mean
        sh_th, R_th = slice_(0.30, 0.50, objs[:1])
        # front and back of the thigh equally full (user 2026-12-05: "make sure legs are even, the front side is more
        # muscular than the back"): its outline mostly evened between front and back (the bin of -angle mirrors it)
        sh_th = [0.3 * sh_th[i] + 0.7 * 0.5 * (sh_th[i] + sh_th[NB - 1 - i]) for i in range(NB)]
        _, R_k = slice_(0.96, 1.04, objs)
        sh_c, R_c = slice_(1.15, 1.30, objs[1:])
        _, R_a = slice_(1.80, 1.86, objs[1:])
        _, R_hip = slice_(0.02, 0.08, objs[:1])
        R_top = min(R_hip, 0.82 * R_th)              # (the thigh ball rounds over under the hip: held at full
        R_k = 0.90 * R_c                             # size up to the hip it stuck out under it as a ledge)
        # (a gentle knee: dropping the thigh to 0.8 of the calf made a deep V that crumpled at the knee)                   # (the knee a gentle waist between the two balls)
        print("[Pieces] %s leg sections: thigh %.3f knee %.3f calf %.3f ankle %.3f" % (sd, R_th, R_k, R_c, R_a), flush=True)
        def prof_(t):
            if t <= 0.0:
                return R_top
            if t <= 0.40:
                x = (0.40 - t) / 0.40; return R_top + (R_th - R_top) * (1 - x * x)
            if t <= 1.0:
                x = (t - 0.40) / 0.60; return R_k + (R_th - R_k) * (1 - x * x)
            if t <= 1.22:
                x = (1.22 - t) / 0.22; return R_k + (R_c - R_k) * (1 - x * x)
            if t <= 1.85:
                x = (t - 1.22) / 0.63; return R_a + (R_c - R_a) * 0.5 * (1 + math.cos(math.pi * x))
            return R_a
        # the profile smoothed along the leg (the corner where the thigh's curve met the calf's was a sharp V)
        _TT = [-0.6 + i * 0.01 for i in range(281)]
        _raw = [prof_(t) for t in _TT]
        _ker = [math.exp(-0.5 * (k * 0.01 / 0.045) ** 2) for k in range(-12, 13)]
        _sm = []
        for i in range(len(_TT)):
            acc_, wsum = 0.0, 0.0
            for k, kw in zip(range(-12, 13), _ker):
                j = min(len(_TT) - 1, max(0, i + k)); acc_ += _raw[j] * kw; wsum += kw
            _sm.append(acc_ / wsum)
        def prof_s(t):
            f = (t + 0.6) / 0.01; i = max(0, min(len(_TT) - 2, int(math.floor(f)))); w_ = min(1.0, max(0.0, f - i))
            return _sm[i] * (1 - w_) + _sm[i + 1] * w_
        def env(t, ph):
            f = (ph + math.pi) / (2 * math.pi) * NB - 0.5; j0 = int(math.floor(f)); wf = f - j0
            a_ = sh_th[j0 % NB] * (1 - wf) + sh_th[(j0 + 1) % NB] * wf
            c_ = sh_c[j0 % NB] * (1 - wf) + sh_c[(j0 + 1) % NB] * wf
            m = ss((t - 0.80) / 0.30)
            return prof_s(t) * (a_ * (1 - m) + c_ * m)
        LEG_PARTS = [
            # (rounder parts of different sizes: running the whole thigh they read as long stripes)
            ("TFL", 0, 0.12, 15, 0.15, 40), ("VastusLateralis", 0, 0.45, 25, 0.30, 38),
            ("VastusLateralisLow", 0, 0.82, 35, 0.16, 28), ("RectusFemoris", 0, 0.40, 88, 0.30, 26),
            ("VastusMedialis", 0, 0.80, 135, 0.18, 30), ("Adductors", 0, 0.30, 165, 0.30, 34),
            # the back as built up as the front (user 2026-12-05: "the front side is more muscular than the back
            # side"; one big hamstring dome each side read as plain): upper and lower heads, like the quads
            # (staggered up/down: level pairs met in a four-way star of creases, which read as a pinch)
            ("BicepsFemorisUpper", 0, 0.42, -50, 0.22, 30), ("BicepsFemorisLower", 0, 0.77, -42, 0.18, 26),
            ("SemitendinosusUpper", 0, 0.33, -125, 0.24, 30), ("Semimembranosus", 0, 0.66, -135, 0.20, 28),
            ("HamstringLow", 0, 0.88, -90, 0.12, 40), ("OuterHamstring", 0, 0.55, -12, 0.30, 14),
            ("Kneecap", 1, 1.02, 90, 0.10, 32), ("InnerKnee", 1, 1.05, 165, 0.12, 35),
            ("GastrocMedial", 1, 1.30, -125, 0.24, 40), ("GastrocLateral", 1, 1.28, -55, 0.22, 34),
            ("Soleus", 1, 1.60, -95, 0.20, 75), ("Tibialis", 1, 1.40, 65, 0.34, 30),
            ("Peroneus", 1, 1.42, 5, 0.30, 24), ("Shin", 1, 1.42, 125, 0.40, 24),
        ]
        KNEE = 0.98
        def relief(t, an, r):
            outside = (max(0.0, t - KNEE), max(0.0, KNEE - t))
            best = []
            for (nm, sc_, tc, ac, st, sa) in LEG_PARTS:
                n_ = math.hypot((t - tc) / st, adiff(an, ac) / sa) + 4.0 * outside[sc_]
                best.append((n_, math.sqrt(st * L_ * math.radians(sa) * r)))
            best.sort()
            (n1, s1), (n2, s2) = best[0], best[1]
            sz = 0.5 * (s1 + s2)
            dp = (n2 - n1) * 0.5 * sz
            dp = math.sqrt(dp * dp + 0.035 * 0.035) - 0.035
            x = min(1.0, dp / (0.55 * sz))
            calm = 1.0 - 0.6 * ss((t - 1.55) / 0.25)          # (calmer down at the ankle)
            return -0.11 * r * calm * (1 - x) ** 2
        def relief_s(t, an, r):
            dT, dA = 0.02, 5.0
            return (4.0 * relief(t, an, r) + relief(t - dT, an, r) + relief(t + dT, an, r)
                    + relief(t, an - dA, r) + relief(t, an + dA, r)) / 8.0
        # the seams that must not move: hips (lower torso) and ankle (foot)
        from mathutils.kdtree import KDTree as _KDl
        fixed = []
        for o, other in ((objs[0], B + "_LowerTorso"), (objs[1], B + "_" + sd + "Foot")):
            kdo = _KDl(len(PRE[other]))
            for i, q in enumerate(PRE[other]):
                kdo.insert(q, i)
            kdo.balance()
            fixed += [q for q in PRE[o.name] if kdo.find(q)[2] < 1e-4]
        kdf = _KDl(max(1, len(fixed)))
        for i, q in enumerate(fixed):
            kdf.insert(q, i)
        kdf.balance()
        for o in objs:
            pre = PRE[o.name]; pren = PREN[o.name]; cur = CUR[o.name]; mwi = o.matrix_world.inverted()
            ringr = {}
            for p0 in pre:
                t, rl, ph, _ = polar(p0)
                k = (int(math.floor(t / 0.025)), int((ph + math.pi) / (2 * math.pi) * NB) % NB)
                ringr[k] = max(ringr.get(k, 0.0), rl)
            for vi, v in enumerate(o.data.vertices):
                p0 = pre[vi]
                t, rl, ph, rv = polar(p0)
                if rl < 1e-6:
                    continue
                dfix = kdf.find(p0)[2] if fixed else 9.0
                w = ss(dfix / 0.25) * ss(t / 0.18) * ss((1.90 - t) / 0.10)
                if w <= 0.0:
                    continue
                k = (int(math.floor(t / 0.025)), int((ph + math.pi) / (2 * math.pi) * NB) % NB)
                rr = max(ringr.get((k[0], (k[1] + j) % NB), 0.0) for j in (-1, 0, 1))
                share = 1.0 if rr < 1e-4 else min(1.0, (rl / rr) / 0.85)
                if pren[vi].dot(rv.normalized()) < -0.3:
                    share = min(share, 0.9)
                e_ = env(t, ph)
                target = e_ + relief_s(t, anat(ph), e_) * FADEL
                if BODY_BLOBS:                # (a plain shell under the muscle pieces: no carved creases)
                    target = e_ * (1.0 - LEG_BASE_IN * FADEL * ss((t - 0.20) / 0.25))   # (not at the hip: the leg tops' flaps cover the hip seam, and shrunk they opened it in a deep squat)
                if t < 0.40:                  # (near the hip never wider than the shape the hip meets: the thigh ball
                    _rc = (cur[vi] - h0 - ax_ * (cur[vi] - h0).dot(ax_)).length    # stuck out there as a bump)
                    _cap = min(target, _rc / max(share, 1e-3))
                    target = _cap + (target - _cap) * ss((t - 0.22) / 0.18)
                clean = h0 + ax_ * (L_ * t) + rv.normalized() * (target * share)
                newp = cur[vi] + (clean - cur[vi]) * (w * FADEL)
                # the inner thighs press flat against each other at the middle instead of passing through
                sx = 1.0 if sd == "Left" else -1.0
                xi = newp.x * sx; m_, s_ = 0.012, 0.03
                if xi < m_ + 6 * s_:          # (faded out toward the crotch seam, which stays put: flattened right up
                    fx = sx * (m_ + s_ * math.log1p(math.exp((xi - m_) / s_)))   # to it, the pinned seam showed as a nub)
                    newp.x = newp.x + (fx - newp.x) * ss((dfix - 0.10) / 0.40)
                v.co = mwi @ newp
            o.data.update()
    def sculpt_torso():
        """THE TORSO IN THE SAME STYLE (user 2026-12-05, "legs right, do torso"): first a smooth SHELL laid over the
        torso's outer shape (it only fills the dips, so its size is set by the tops and nothing can rise above it),
        then the parts CUT into it with clean creases: pecs, an eight-pack, serratus, obliques, lats, teres, shoulder
        blades, traps, lower back. Upper and lower torso are worked as one welded skin, so the waist seam stays closed;
        the hip seams (the legs hold them) and the neck are held still."""
        import numpy as np
        BN_, DL_ = STATS["bench"], STATS["deadlift"]
        if max(BN_, DL_) < 1e-4 or os.environ.get("PIECES_TORSO_SECTIONS", "1") != "1":
            return
        objs = [bpy.data.objects[B + "_UpperTorso"], bpy.data.objects[B + "_LowerTorso"]]
        from mathutils.kdtree import KDTree as _KDt
        allp = []
        for oi, o in enumerate(objs):
            for vi, v in enumerate(o.data.vertices):
                allp.append((oi, vi, o.matrix_world @ v.co))
        kd = _KDt(len(allp))
        for j, (_, _, pw) in enumerate(allp):
            kd.insert(pw, j)
        kd.balance()
        gid = [-1] * len(allp); G = 0
        for j, (_, _, pw) in enumerate(allp):
            if gid[j] >= 0:
                continue
            for (_c, k, _d) in kd.find_range(pw, 1e-4):
                if gid[k] < 0:
                    gid[k] = G
            G += 1
        off = [0, len(objs[0].data.vertices)]
        def g_of(oi, vi):
            return gid[off[oi] + vi]
        C = np.zeros((G, 3)); N = np.zeros((G, 3))
        for j, (_, _, pw) in enumerate(allp):
            C[gid[j]] = (pw.x, pw.y, pw.z)
        edges = {}; nb = [set() for _ in range(G)]
        for oi, o in enumerate(objs):
            m3 = o.matrix_world.to_3x3()
            for f in o.data.polygons:
                gs = [g_of(oi, vi) for vi in f.vertices]
                fn = (m3 @ f.normal) * f.area
                for g in gs:
                    N[g] += (fn.x, fn.y, fn.z)
                for i in range(len(gs)):
                    a_, b_ = gs[i], gs[(i + 1) % len(gs)]
                    if a_ == b_:
                        continue
                    e = (min(a_, b_), max(a_, b_)); edges[e] = edges.get(e, 0) + 1
                    nb[a_].add(b_); nb[b_].add(a_)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        bnd = np.zeros(G, bool)
        for (a_, b_), c in edges.items():
            if c == 1:
                bnd[a_] = bnd[b_] = True
        # main skin only (filler shells inside stay put)
        lab = [-1] * G; sizes = []
        for g0 in range(G):
            if lab[g0] >= 0:
                continue
            st = [g0]; lab[g0] = len(sizes); n_ = 1
            while st:
                x = st.pop()
                for y in nb[x]:
                    if lab[y] < 0:
                        lab[y] = len(sizes); st.append(y); n_ += 1
            sizes.append(n_)
        main = max(range(len(sizes)), key=lambda i: sizes[i])
        active = np.array([lab[g] == main for g in range(G)]) & ~bnd
        # the SHELL, like the limbs: the torso's outline all round at every height (distance out from its centre
        # line), smoothed into one full round surface that keeps the volume of the tops (a soft maximum, power 6:
        # smoothing the skin itself flattened the pecs; filling only the dips kept the old boxy ab blocks)
        mainidx = np.array([g for g in range(G) if lab[g] == main])
        zs = C[mainidx, 2]
        Z0, DZ = float(zs.min()) - 0.05, 0.025
        NZ = int((float(zs.max()) + 0.05 - Z0) / DZ) + 1
        NT, DT = 144, 2.5
        yc = np.zeros(NZ); ycn = np.zeros(NZ)
        rowi = np.clip(((C[:, 2] - Z0) / DZ).astype(int), 0, NZ - 1)
        for g in mainidx:
            yc[rowi[g]] += C[g, 1]; ycn[rowi[g]] += 1
        yc = np.where(ycn > 0, yc / np.maximum(ycn, 1), 0.0)
        for _ in range(3):
            yc = np.convolve(np.pad(yc, 4, mode="edge"), np.ones(9) / 9, mode="valid")
        def yc_at(zf):                                    # (the centre line smooth, not stepped row by row: stepped,
            zz = (zf - Z0) / DZ - 0.5                     # the points moved out from a jumping centre in stripes)
            z0 = min(NZ - 2, max(0, int(math.floor(zz)))); wz = min(1.0, max(0.0, zz - z0))
            return yc[z0] * (1 - wz) + yc[z0 + 1] * wz
        def cyl(p):
            zi = min(NZ - 1, max(0, int((p[2] - Z0) / DZ)))
            dx, dy = p[0], p[1] - yc_at(p[2])
            return math.degrees(math.atan2(dx, -dy)), math.hypot(dx, dy), zi
        RM = np.zeros((NZ, NT))
        for g in mainidx:
            th, r, zi = cyl(C[g])
            ti = int((th + 180.0) / DT) % NT
            RM[zi, ti] = max(RM[zi, ti], r)
        filled = RM > 0
        for _ in range(40):                              # (empty cells from their neighbours)
            if filled.all():
                break
            P_ = np.pad(np.where(filled, RM, 0.0), ((1, 1), (0, 0)), mode="edge")
            F_ = np.pad(filled.astype(float), ((1, 1), (0, 0)), mode="edge")
            acc = P_[:-2] + P_[2:] + np.roll(P_[1:-1], 1, 1) + np.roll(P_[1:-1], -1, 1)
            fac = F_[:-2] + F_[2:] + np.roll(F_[1:-1], 1, 1) + np.roll(F_[1:-1], -1, 1)
            upd = (~filled) & (fac > 0)
            RM = np.where(upd, acc / np.maximum(fac, 1), RM); filled = filled | upd
        # (each cell the highest of its 3x3 neighbours first: cells that happened to hold fewer points read low and
        # rippled the shell like contour lines)
        RD = RM.copy()
        for dz_ in (-1, 0, 1):
            for dt_ in (-1, 0, 1):
                RD = np.maximum(RD, np.roll(np.pad(RM, ((1, 1), (0, 0)), mode="edge")[1 + dz_:1 + dz_ + NZ], dt_, 1))
        PW = 6.0
        A_ = np.power(np.maximum(RD, 1e-3), PW)
        def gblur(arr, sig, axis, wrap):
            k = np.arange(-int(3 * sig) - 1, int(3 * sig) + 2); ker = np.exp(-0.5 * (k / sig) ** 2); ker /= ker.sum()
            out = np.zeros_like(arr)
            for kk, w_ in zip(k, ker):
                if wrap:
                    out += w_ * np.roll(arr, kk, axis)
                else:
                    idx_ = np.clip(np.arange(arr.shape[axis]) + kk, 0, arr.shape[axis] - 1)
                    out += w_ * np.take(arr, idx_, axis)
            return out
        A_ = gblur(A_, float(os.environ.get("PIECES_TORSO_SIGT", "3.0")), 1, True)
        A_ = gblur(A_, float(os.environ.get("PIECES_TORSO_SIGZ", "3.0")), 0, False)
        ENV = np.power(A_, 1.0 / PW)
        def env_at(th, zf):
            tf = (th + 180.0) / DT - 0.5; t0 = int(math.floor(tf)); wt = tf - t0
            zz = (zf - Z0) / DZ - 0.5; z0 = min(NZ - 2, max(0, int(math.floor(zz)))); wz = min(1.0, max(0.0, zz - z0))
            a0 = ENV[z0, t0 % NT] * (1 - wt) + ENV[z0, (t0 + 1) % NT] * wt
            a1 = ENV[z0 + 1, t0 % NT] * (1 - wt) + ENV[z0 + 1, (t0 + 1) % NT] * wt
            return a0 * (1 - wz) + a1 * wz
        print("[Pieces] torso shell: %d x %d outline grid, z %.2f-%.2f" % (NZ, NT, Z0, Z0 + NZ * DZ), flush=True)
        # the parts (left side; the right side is the mirror): name, stat, centre angle (0 front, 90 the side, 180 the
        # back), centre height, half height, half width (deg)
        TP = [
            # (the pec one big mass, its upper head a smaller part up by the shoulder: split level across the whole
            # chest it drew one long line like a shelf)
            ("PecUpper", BN_, 52, 4.18, 0.14, 20), ("PecLower", BN_, 28, 3.76, 0.36, 34),
            ("Abs1", BN_, 15, 3.26, 0.13, 14), ("Abs2", BN_, 15, 2.98, 0.13, 14),
            ("Abs3", BN_, 15, 2.71, 0.13, 13), ("Abs4", BN_, 13, 2.47, 0.10, 12),
            ("SerratusA", BN_, 66, 3.27, 0.09, 12), ("SerratusB", BN_, 68, 3.44, 0.09, 12),
            ("SerratusC", BN_, 70, 3.60, 0.09, 12),
            ("Obliques", max(BN_, DL_), 48, 2.75, 0.30, 16), ("ObliqueLow", max(BN_, DL_), 40, 2.45, 0.12, 14),
            ("Lats", DL_, 110, 3.25, 0.40, 22), ("LatsLow", DL_, 130, 2.85, 0.25, 18),
            ("Teres", DL_, 125, 3.68, 0.10, 18), ("Infraspinatus", DL_, 145, 3.92, 0.20, 16),
            ("TrapUpper", DL_, 150, 4.40, 0.20, 30), ("TrapMid", DL_, 168, 3.95, 0.25, 12),
            ("TrapLow", DL_, 170, 3.45, 0.22, 10), ("Erector", DL_, 168, 2.75, 0.38, 11),
            ("LowerBackSide", DL_, 148, 2.55, 0.15, 12),
        ]
        TP = TP + [(nm + "_R", stt, -tc, zc, hz, wa) for (nm, stt, tc, zc, hz, wa) in TP]
        def drop_at(p):
            th = math.degrees(math.atan2(p[0], -p[1])); z = p[2]; r = max(0.3, math.hypot(p[0], p[1]))
            best = []
            for (nm, stt, tc, zc, hz, wa) in TP:
                n_ = math.hypot((z - zc) / hz, adiff(th, tc) / wa)
                best.append((n_, math.sqrt(hz * math.radians(wa) * r), stt))
            best.sort()
            (n1, s1, st1), (n2, s2, st2) = best[0], best[1]
            sz = 0.5 * (s1 + s2)
            dp = (n2 - n1) * 0.5 * sz
            dp = math.sqrt(dp * dp + 0.035 * 0.035) - 0.035
            x = min(1.0, dp / (0.55 * sz))
            grow = ss(min(st1, st2) / 0.35)          # (a crease only as deep as the less grown of its two parts: with
                                                     # the more grown one, a deadlift-only body got stray lines on a plain chest)
            return 0.055 * r * grow * (1 - x) ** 2
        def drop_s(p):
            # averaged with close neighbours: crease bottoms slightly rounded
            e = 0.02
            return (4 * drop_at(p) + drop_at(p + np.array((e, 0, 0))) + drop_at(p - np.array((e, 0, 0)))
                    + drop_at(p + np.array((0, 0, e))) + drop_at(p - np.array((0, 0, e)))) / 8.0
        # held still near the open edges (hips, neck), faded in over 0.18 studs
        bpts = [i for i in range(G) if bnd[i]]
        kdb = _KDt(max(1, len(bpts)))
        for i, g in enumerate(bpts):
            kdb.insert(Vector(C[g]), i)
        kdb.balance()
        NEW = C.copy()
        ZTOP = float(os.environ.get("PIECES_TORSO_ZTOP", "4.40"))
        for g in mainidx:
            if bnd[g]:
                continue
            d0 = kdb.find(Vector(C[g]))[2] if bpts else 9.0
            th, r, zi = cyl(C[g])
            ti = int((th + 180.0) / DT) % NT
            # only the outer skin (points well inside, like flaps under the thighs, stay), faded out at the open
            # edges and over the shoulder tops (where a line out from the centre no longer meets the skin once)
            share = min(1.0, (r / max(RM[zi, ti], 1e-4)) / 0.85)
            w = ss(d0 / 0.18) * ss((ZTOP - C[g, 2]) / 0.45) * ss((share - 0.9) / 0.1) * ss(max(BN_, DL_) / 0.35)
            if w <= 0.0:
                continue
            ycg = yc_at(C[g, 2])
            dirv = np.array((C[g, 0], C[g, 1] - ycg, 0.0)); dirv /= max(np.linalg.norm(dirv), 1e-9)
            base = np.array((0.0, ycg, C[g, 2]))
            e_ = env_at(th, C[g, 2])
            sp = base + dirv * e_
            tgt = sp - dirv * drop_s(sp)
            if BODY_BLOBS:                    # (a plain shell under the muscle pieces: no carved creases)
                tgt = sp - dirv * (TORSO_BASE_IN * ss(max(BN_, DL_) / 0.35) * ss((C[g, 2] - 2.55) / 0.35))   # (not at the hips, which the leg tops must keep covering)
            NEW[g] = C[g] + (tgt - C[g]) * w
        for oi, o in enumerate(objs):
            mwi = o.matrix_world.inverted()
            for vi, v in enumerate(o.data.vertices):
                g = g_of(oi, vi)
                v.co = mwi @ Vector(NEW[g])
            o.data.update()
    for sd in ("Left", "Right"):
        sculpt_arm(sd)
        sculpt_leg(sd)
        if os.environ.get("PIECES_LOBE_CAP", "0") == "1":
            lobe_cap(sd)
        if os.environ.get("PIECES_UNFOLD", "1") == "1" and not CLEAN_ARMS:   # (clean arm grids have no folds)
            unfold(sd)
    sculpt_torso()
    # EVEN (user 2026-12-05: "the chest area is uneven, make sure everything is even from now on"): the generated body
    # itself is up to 5 cm lopsided at the chest and shoulders and the sculpt grew that to 7-9 cm. Every right-side
    # point now takes the left side's mirror image: its clean position is mirrored onto the left part's clean skin,
    # and it takes the sculpted position (and later the shading) found there. Points that started together on the
    # seams are kept together afterwards
    from mathutils.geometry import barycentric_transform as _bary
    def _islands(me):
        bt = bmesh.new(); bt.from_mesh(me); bt.verts.ensure_lookup_table()
        lab = [-1] * len(bt.verts); sizes = []
        for v0 in bt.verts:
            if lab[v0.index] >= 0:
                continue
            st = [v0]; lab[v0.index] = len(sizes); n_ = 1
            while st:
                x = st.pop()
                for e in x.link_edges:
                    y = e.other_vert(x)
                    if lab[y.index] < 0:
                        lab[y.index] = len(sizes); st.append(y); n_ += 1
            sizes.append(n_)
        bt.free()
        order = sorted(range(len(sizes)), key=lambda i: -sizes[i]); rank = {g: r for r, g in enumerate(order)}
        return [rank[l] for l in lab]
    def mirror_map(src, dst, selfm):
        so, do_ = bpy.data.objects[src], bpy.data.objects[dst]
        sp, dp = PRE.get(src), PRE.get(dst)
        if sp is None or dp is None or len(sp) != len(so.data.vertices) or len(dp) != len(do_.data.vertices):
            print("[Pieces] EVEN: skipped %s -> %s (no clean skin to match)" % (src, dst), flush=True)
            return {}
        sl, dl = _islands(so.data), _islands(do_.data)
        so.data.calc_loop_triangles()
        tris = {}
        for lt in so.data.loop_triangles:
            a, b, c = lt.vertices
            if selfm and min(sp[a].x, sp[b].x, sp[c].x) < -1e-4:
                continue
            tris.setdefault(sl[a], []).append((a, b, c))
        trees = {k: BVHTree.FromPolygons(sp, tl) for k, tl in tris.items()}
        out = {}
        for i, p in enumerate(dp):
            if selfm and p.x >= -1e-4:
                continue
            k = dl[i] if dl[i] in trees else 0
            loc, _n, fi, _d = trees[k].find_nearest(Vector((-p.x, p.y, p.z)))
            if fi is None:
                continue
            a, b, c = tris[k][fi]
            wv = _bary(loc, sp[a], sp[b], sp[c], Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)))
            out[i] = (a, b, c, wv.x, wv.y, wv.z)
        return out
    SYMMAP = {}
    if os.environ.get("PIECES_SYM", "1") == "1":
        _sym_parts = ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
                      "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot")
        _snap = {B + "_" + n: [bpy.data.objects[B + "_" + n].matrix_world @ v.co for v in bpy.data.objects[B + "_" + n].data.vertices]
                 for n in _sym_parts}
        for s_, d_, selfm in (("UpperTorso", "UpperTorso", True), ("LowerTorso", "LowerTorso", True),
                              *((("LeftUpperArm", "RightUpperArm", False), ("LeftLowerArm", "RightLowerArm", False))
                                if not CLEAN_ARMS else ()),     # (clean arms: the right is already the exact mirror)
                              ("LeftUpperLeg", "RightUpperLeg", False), ("LeftLowerLeg", "RightLowerLeg", False),
                              ("LeftFoot", "RightFoot", False)):
            S_, D_ = B + "_" + s_, B + "_" + d_
            mp = mirror_map(S_, D_, selfm)
            SYMMAP[D_] = (S_, mp)
            do_ = bpy.data.objects[D_]; mwi_d = do_.matrix_world.inverted(); sw = _snap[S_]
            for i, (a, b, c, wa, wb, wc) in mp.items():
                q = sw[a] * wa + sw[b] * wb + sw[c] * wc
                do_.data.vertices[i].co = mwi_d @ Vector((-q.x, q.y, q.z))
            if selfm:
                for i, p in enumerate(PRE[D_]):
                    if abs(p.x) < 1e-4:                       # (the middle line exactly in the middle)
                        wq = do_.matrix_world @ do_.data.vertices[i].co; wq.x = 0.0
                        do_.data.vertices[i].co = mwi_d @ wq
            print("[Pieces] EVEN: %s takes the mirror of %s (%d points)" % (D_, S_, len(mp)), flush=True)
        # seams: points that started at the same place end at the same place
        from mathutils.kdtree import KDTree as _KDs
        _all = [(B + "_" + n, i, p) for n in _sym_parts if (B + "_" + n) in PRE for i, p in enumerate(PRE[B + "_" + n])]
        _kds = _KDs(len(_all))
        for j, (_n, _i, _p) in enumerate(_all):
            _kds.insert(_p, j)
        _kds.balance()
        _done = set(); _welded = 0
        for D_, (S_, mp) in SYMMAP.items():
            for i in mp:
                if (D_, i) in _done:
                    continue
                grp = [(_all[j][0], _all[j][1]) for (_c, j, _d) in _kds.find_range(PRE[D_][i], 2e-4)]
                for g in grp:
                    _done.add(g)
                if len(grp) < 2:
                    continue
                pts = [bpy.data.objects[g[0]].matrix_world @ bpy.data.objects[g[0]].data.vertices[g[1]].co for g in grp]
                avg = sum(pts, Vector()) / len(pts)
                for g in grp:
                    ob_ = bpy.data.objects[g[0]]
                    ob_.data.vertices[g[1]].co = ob_.matrix_world.inverted() @ avg
                _welded += 1
        for n in _sym_parts:
            bpy.data.objects[B + "_" + n].data.update()
        print("[Pieces] EVEN: %d seam points kept together" % _welded, flush=True)
    # ---------------------------------------------------------------- MUSCLE PIECES ON THE TORSO AND LEGS
    # (2026-12-07, user: "Now rework the whole body using the same references"; the approved arm method.) What the
    # references show (125, 127, 131, 141-145, 222-235, 243-251, 273-275): a pec is ONE big plate each side with a small
    # upper part by the collarbone; the abs are blocks in two columns; small slanted pieces down the ribs; the back is
    # a trap diamond on the spine with long slanted pieces running out to the shoulders, big lat wings under them and
    # two columns down the lower back; the thigh is a few LONG pieces (outer sweep, middle, teardrop above the knee,
    # two hamstrings), the calf two heads. Each is its own low-poly dome on the plain shell: a fan of rings from its
    # top down to a rim sunk under the skin (open underneath: never seen, and half the triangles of a full ball).
    # A piece's size follows the skin it sits on (its width is an angle round the body, its height a share of the
    # radius there), so it grows with the body. On a plain body every piece is flat and sunk inside the skin; the
    # point count is the same on every key. The right side is the exact mirror of the left.
    def _append_dome(o, pts_world, faces, bone):
        mwi = o.matrix_world.inverted()
        bt = bmesh.new(); bt.from_mesh(o.data); bt.verts.ensure_lookup_table()
        dl = bt.verts.layers.deform.verify()
        vg = o.vertex_groups.get(bone) or o.vertex_groups.new(name=bone)
        PIECE_START.setdefault(o.name, len(bt.verts))
        vs = [bt.verts.new(mwi @ p) for p in pts_world]
        for v in vs:
            v[dl][vg.index] = 1.0
        for f in faces:
            nf = bt.faces.new([vs[i] for i in f]); nf.smooth = True
        bt.to_mesh(o.data); bt.free(); o.data.update()
    # name, stat, centre along (torso: height; leg: share of the thigh's length from the hip), centre angle round
    # (torso: 0 front, 90 the side, 180 the back; leg: 0 outside, 90 front, 180 inside, -90 back), half length along
    # (studs), half width round (degrees), slant (degrees: the long axis leans toward growing angles going up),
    # height (x the radius there), rings (round, down)
    BIG, MID, SMALL = (20, 6), (16, 5), (12, 4)
    TORSO_PIECES = [
        # ---- front (bench)
        ("Pec", "bench", 3.84, 30, 0.40, 36, 0, 0.22, BIG),
        ("PecUpper", "bench", 4.20, 38, 0.15, 27, -15, 0.14, MID),
        ("Abs1", "bench", 3.36, 11.5, 0.15, 14, 0, 0.17, SMALL),
        ("Abs2", "bench", 3.11, 11.5, 0.15, 14, 0, 0.17, SMALL),
        ("Abs3", "bench", 2.87, 11.0, 0.14, 13.5, 0, 0.16, SMALL),
        # (no fourth abs row: it lay on the HIPS part, below the waist seam, so it could never touch the row above it.
        #  User 2026-12-07 on both builds: "two loose abs ... connected to the Abs or removed ... loose it looks really weird")
        ("SerratusA", "bench", 3.47, 47, 0.085, 15, 30, 0.11, SMALL),
        ("SerratusB", "bench", 3.33, 53, 0.085, 15, 30, 0.11, SMALL),
        ("SerratusC", "bench", 3.19, 59, 0.085, 15, 30, 0.11, SMALL),
        ("Oblique", "bench", 2.95, 50, 0.27, 25, 0, 0.14, MID),
        # ---- back (deadlift)
        ("TrapUpper", "deadlift", 4.55, 152, 0.24, 34, 0, 0.17, MID),
        ("TrapMid", "deadlift", 3.92, 165, 0.46, 18, -6, 0.17, BIG),
        ("TrapLow", "deadlift", 3.40, 171, 0.27, 13, 0, 0.13, SMALL),
        ("Infraspinatus", "deadlift", 3.98, 140, 0.34, 17, -40, 0.16, MID),
        ("Teres", "deadlift", 3.70, 128, 0.27, 13, -45, 0.14, SMALL),
        ("Lats", "deadlift", 3.36, 127, 0.52, 34, -24, 0.24, BIG),
        ("Flank", "deadlift", 2.95, 118, 0.22, 28, 0, 0.13, SMALL),
        ("ErectorUpper", "deadlift", 3.02, 166, 0.40, 19, 0, 0.25, MID),
        ("ErectorLower", "deadlift", 2.57, 166, 0.27, 15, 0, 0.17, MID),
        # the glute: on the HIPS (they stay still when the thigh swings forward in a squat)
        # (2026-12-07: bigger and squarer, down to the hips' bottom edge and in to the middle: at 0.21 x 24 degrees the two
        #  read as eggs on a flat seat; refs 142, 235: two big round cheeks that fill the seat)
        ("GluteMaximus", "squat", 2.47, 153, 0.25, 29, 0, 0.26, BIG),
        # THE HIPS FILLED IN (user 2026-12-07 on both builds: "the hips they have no muscle so it's just nothing and it
        # makes it look weird, look at the references"; refs 169 and 125: the abs carry on down into a V at the groin, a
        # diagonal strap each side of it, muscle round the side and the back of the hip). All on the HIPS part; the top
        # ends reach under the upper body's lowest pieces, so none is loose.
        # (the lower abs END WELL ABOVE THE CROTCH: reaching 2.38, the pair hung between the thighs in a deep squat; the two
        #  straps meet under them and close the V instead)
        ("AbsLower", "bench", 2.67, 9.5, 0.17, 11, 5, 0.13, MID),
        ("Inguinal", "bench", 2.58, 33.5, 0.32, 9.5, 47, 0.13, MID),
        ("ObliqueLower", "bench", 2.66, 60, 0.15, 19, 0, 0.12, SMALL),
        ("HipSide", "squat", 2.58, 95, 0.20, 24, 0, 0.15, MID),
        ("GluteMedius", "squat", 2.70, 126, 0.13, 20, -25, 0.14, SMALL),
    ]
    LEG_PIECES = [
        # ---- thigh
        ("VastusLateralis", "squat", 0.50, 15, 0.50, 50, -6, 0.24, BIG),
        ("RectusFemoris", "squat", 0.45, 82, 0.48, 36, 0, 0.26, BIG),
        ("VastusMedialis", "squat", 0.72, 135, 0.32, 36, 10, 0.23, MID),
        ("Adductors", "squat", 0.32, 170, 0.38, 40, 0, 0.17, MID),
        ("BicepsFemoris", "squat", 0.56, -48, 0.46, 42, 0, 0.23, MID),
        ("Semitendinosus", "squat", 0.55, -128, 0.46, 42, 0, 0.23, MID),
        # ---- lower leg
        ("GastrocMedial", "squat", 1.27, -130, 0.27, 44, 0, 0.28, MID),
        ("GastrocLateral", "squat", 1.25, -52, 0.25, 42, 0, 0.26, MID),
        ("Soleus", "squat", 1.60, -92, 0.20, 60, 0, 0.14, SMALL),
        ("Tibialis", "squat", 1.36, 58, 0.34, 40, 0, 0.17, MID),
        ("Peroneus", "squat", 1.42, 0, 0.30, 34, 0, 0.14, SMALL),
    ]
    PIECE_STIFF = {"ErectorLower": 0.5}
    # blocky outlines (a rounded square, not an oval) for the plates and blocks of the references
    PIECE_SQ = {"Pec": 3.5, "Abs1": 3.5, "Abs2": 3.5, "Abs3": 3.5, "AbsLower": 3.0, "GluteMaximus": 2.7, "TrapMid": 2.6, "Lats": 2.6,
                "RectusFemoris": 2.4, "VastusLateralis": 2.4}
    def add_body_blobs():
        from mathutils.bvhtree import BVHTree as _BV
        def _tree(names):
            bt = bmesh.new()
            for n in names:
                o = bpy.data.objects[n]; mt = o.data.copy(); mt.transform(o.matrix_world)
                bt.from_mesh(mt); bpy.data.meshes.remove(mt)
            tr = _BV.FromBMesh(bt); bt.free()
            return tr
        FAR = 6.0
        def _ray(tr, org, d):
            hit = tr.ray_cast(org + d * FAR, -d)
            if hit[0] is None:
                return None
            r = FAR - hit[3]
            return r if r > 0.05 else None
        ST_ = dict(STATS); ST_["both"] = max(STATS["bench"], STATS["deadlift"])
        only = [x for x in os.environ.get("PIECES_BODY_ONLY", "").split(",") if x]
        def dome(tr, frame, uscale, spec, clamp, edge=None):
            nm, stat, u0, v0, hu, hv, slant, hh, (NU, NR) = spec
            # PROTOTYPE (user 2026-12-07 on the lean 59 kg chest, next to the big body's: "add chest muscles ... Right now
            # its just flat"): the chest pieces' height, roundness and squareness can be set apart from the rest
            bexp = BODY_EXP
            if nm == "Pec" and os.environ.get("PIECES_PEC_GEO"):     # "centre height, centre angle, half height (studs), half width (deg)"
                u0, v0, hu, hv = (float(x) for x in os.environ["PIECES_PEC_GEO"].split(","))
            if nm in ("Pec", "PecUpper"):
                hh = hh * float(os.environ.get("PIECES_PEC_H", "1.0"))
                bexp = float(os.environ.get("PIECES_PEC_EXP", str(BODY_EXP)))
            # (2026-12-12, user: "its too boxy needs to be smaller ... use the references": the pec's tilt and the upper
            #  part's height can be set apart; refs 125/58: the pec wider than tall, its outer side riding higher so the
            #  lower edge sweeps up toward the armpit, the upper part low under the collarbone)
            if nm == "Pec" and os.environ.get("PIECES_PEC_SLANT"):
                slant = float(os.environ["PIECES_PEC_SLANT"])
            # (2026-12-12, user on the rebuilt chest: "its just a pad ... does not look like my reference"; every size
            #  in the refs shows the pec's TOP blending into the collarbone and only the lower edge as a hard line)
            wedge = None
            if nm == "Pec" and os.environ.get("PIECES_PEC_WEDGE"):   # "full below x, thin from x, top height share, lower-edge exponent"
                wedge = tuple(float(x) for x in os.environ["PIECES_PEC_WEDGE"].split(","))
            if nm == "PecUpper" and os.environ.get("PIECES_PECUP_GEO"):   # "height factor, slant"
                _f, slant = (float(x) for x in os.environ["PIECES_PECUP_GEO"].split(","))
                hh = hh * _f
            sv = ST_[stat]
            f = ss(sv / 0.35); g = f * (0.55 + 0.45 * sv)
            if only and nm not in only:
                f = g = 0.0
            o0, d0 = frame(u0, v0)
            R0 = _ray(tr, o0, d0)
            lost = R0 is None
            if lost:
                print("[Pieces] WARNING: no skin under the piece %s: kept hidden" % nm, flush=True)
                R0, f, g = 0.25, 0.0, 0.0
            H = hh * BODY_H * g * R0
            # (a piece that has not grown yet is smaller and well inside its own part: just under the skin, its edge
            # showed where a joint bent the neighbouring part away from over it)
            sink = (0.035 + 0.125 * (1.0 - f)) * R0 + (0.15 * R0 if lost else 0.0)
            shr = 0.6 + 0.4 * f
            hu = hu * shr
            hvs = math.radians(hv) * R0 * shr          # the half width in studs, on this body
            ca, sa = math.cos(math.radians(slant)), math.sin(math.radians(slant))
            def place(x, y, z, rp):
                du = x * hu * ca - y * hvs * sa
                dv = x * hu * sa + y * hvs * ca
                u = clamp(u0 + du / uscale); v = v0 + math.degrees(dv / R0)
                org, d = frame(u, v)
                R = _ray(tr, org, d)
                # (near the upper body's ragged bottom edge the skin is not trusted: a piece's end followed its tears and
                #  came out torn, with open notches and slivers on the hips. User 2026-12-07: the waist chips)
                near = edge is not None and u < edge + 0.14
                if R is None or abs(R - rp) > (0.05 if near else 0.35):   # (off the skin's edge, or onto another surface: its inner neighbour's size)
                    R = rp
                R = R + (R0 - R) * stiff * max(z, 0.0) ** 0.7   # (a stiff piece's TOP keeps its own round shape over the skin's steps; its rim stays on the skin)
                if wedge is None:
                    h = -sink + (H + 0.03 * R0 * f) * max(z, 0.0) ** bexp
                else:
                    # (PEC WEDGE: thick low down with a steep lower shelf, thinning to almost nothing at the top so it
                    #  blends into the collarbone; x is the piece's own up axis, -1 bottom .. +1 top)
                    xb, xt, tmin, ebot = wedge
                    w_ = tmin + (1.0 - tmin) * ss((xt - x) / (xt - xb))
                    e_ = ebot + (bexp - ebot) * ss((x + 1.0) / 1.0)
                    h = -sink + (H + 0.03 * R0 * f) * w_ * max(z, 0.0) ** e_
                if edge is not None:                 # (and its end tucks in under the hips' top, like a pillow under a belt)
                    h -= 0.06 * f * ss((edge + 0.08 - u) / 0.08)
                return org + d * (R + h), R
            nsq = PIECE_SQ.get(nm, 2.0)
            if nm == "Pec" and os.environ.get("PIECES_PEC_SQ"):           # (the pec's squareness: 3.5 read as a box)
                nsq = float(os.environ["PIECES_PEC_SQ"])
            if nm == "Pec" and os.environ.get("PIECES_PEC_SQ"):
                nsq = float(os.environ["PIECES_PEC_SQ"])
            stiff = PIECE_STIFF.get(nm, 0.0)
            p0, _r = place(0.0, 0.0, 1.0, R0)
            pts = [p0]; rprev = [R0] * NU
            for ir in range(1, NR + 1):
                a = 0.5 * math.pi * ir / NR; zz = math.cos(a) if ir < NR else 0.0; rho = math.sin(a)
                for iu in range(NU):
                    b = 2 * math.pi * iu / NU
                    k_ = rho / (abs(math.cos(b)) ** nsq + abs(math.sin(b)) ** nsq) ** (1.0 / nsq)
                    q, rprev[iu] = place(k_ * math.cos(b), k_ * math.sin(b), zz, rprev[iu])
                    pts.append(q)
            faces = [[0, 1 + iu, 1 + (iu + 1) % NU] for iu in range(NU)]
            for ir in range(NR - 1):
                b0, b1 = 1 + ir * NU, 1 + (ir + 1) * NU
                for iu in range(NU):
                    faces.append([b0 + iu, b1 + iu, b1 + (iu + 1) % NU, b0 + (iu + 1) % NU])
            # (open underneath on purpose: a closed underside showed from inside the leg tops' flaps when a deep squat
            # opened them; a piece lies on its OWN part's skin, so its rim never leaves it)
            # faces point out (along the piece's own direction): checked on the first one, not guessed
            n0 = (pts[1] - pts[0]).cross(pts[2] - pts[0])
            if n0.dot(d0) < 0:
                faces = [list(reversed(fc)) for fc in faces]
            return pts, faces, (H, R0)
        mirror = lambda pts: [Vector((-p.x, p.y, p.z)) for p in pts]
        flip = lambda faces: [list(reversed(fc)) for fc in faces]
        # ---- torso
        ZCAP, RREF, WAIST = 4.05, 0.80, 2.76
        def tframe(s, th):
            a = math.radians(th); hd = Vector((math.sin(a), -math.cos(a), 0.0))
            if s <= ZCAP:
                return Vector((0.0, 0.0, s)), hd
            el = min(math.radians(86.0), (s - ZCAP) / RREF)     # (over the shoulders: round a point, like a dome)
            return Vector((0.0, 0.0, ZCAP)), (hd * math.cos(el) + Vector((0.0, 0.0, math.sin(el)))).normalized()
        ut, lt = bpy.data.objects[B + "_UpperTorso"], bpy.data.objects[B + "_LowerTorso"]
        ttree = {False: _tree([ut.name]), True: _tree([lt.name])}   # (each piece on its OWN part's skin)
        log = []
        made = {}
        # (a big body's hips reach lower: the new hip pieces stretch down with them, or a bare strip was left under them)
        _hk = min(1.35, max(1.0, ((2.84 - HIPS_HEM[0]) / 0.63) ** 1.6))
        for spec in TORSO_PIECES:
            if spec[0] in ("AbsLower", "Inguinal", "ObliqueLower", "HipSide", "GluteMedius"):
                spec = spec[:2] + (2.84 - (2.84 - spec[2]) * _hk, spec[3], spec[4] * _hk) + spec[5:]
            _cl = (lambda s_: max(2.24, min(s_, WAIST + 0.08))) if spec[2] < WAIST else (lambda s_: max(WAIST - 0.04, s_))
            pts, faces, (H, R0) = dome(ttree[spec[2] < WAIST], tframe, 1.0, spec, _cl, None if spec[2] < WAIST else WAIST - 0.04)
            made[spec[0]] = (pts, faces, spec[2] < WAIST)
            log.append("%s %.2f/%.2f" % (spec[0], H, R0))
        for nm, (pts, faces, low) in made.items():
            o, bone = (lt, "LowerTorso") if low else (ut, "UpperTorso")
            _append_dome(o, pts, faces, bone)
            _append_dome(o, mirror(pts), flip(faces), bone)
        print("[Pieces] torso muscle pieces (height/radius): " + ", ".join(log), flush=True)
        # ---- legs (the left leg; the right is its mirror)
        hb = rig.data.bones["LeftUpperLeg"]; lb = rig.data.bones["LeftLowerLeg"]
        h0 = rig.matrix_world @ hb.head_local; L_ = (rig.matrix_world @ hb.tail_local - h0).length
        ax_ = (rig.matrix_world @ lb.tail_local - h0).normalized()
        e1 = ax_.cross(Vector((0, 1, 0))).normalized(); e2 = ax_.cross(e1)
        def lframe(t, ph):
            a = math.radians(ph)
            return h0 + ax_ * (L_ * t), e1 * math.cos(a) + e2 * math.sin(a)
        ltree = {True: _tree([B + "_LeftUpperLeg"]), False: _tree([B + "_LeftLowerLeg"])}
        KNEE = 0.98
        log = []
        for spec in LEG_PIECES:
            upper = spec[2] < KNEE
            cl = (lambda t: max(0.04, min(t, 1.00))) if upper else (lambda t: max(1.0, min(t, 1.70)))   # (a piece stays on its own part: reaching far past a joint, its end swung off the body when the joint bent)
            pts, faces, (H, R0) = dome(ltree[upper], lframe, L_, spec, cl)
            part = "UpperLeg" if upper else "LowerLeg"
            _append_dome(bpy.data.objects[B + "_Left" + part], pts, faces, "Left" + part)
            _append_dome(bpy.data.objects[B + "_Right" + part], mirror(pts), flip(faces), "Right" + part)
            log.append("%s %.2f/%.2f" % (spec[0], H, R0))
        print("[Pieces] leg muscle pieces (height/radius): " + ", ".join(log), flush=True)
    # ---------------------------------------------------------------- CLOSED LEGS AND HIPS (2026-12-07)
    # User on the whole-body v1 pose pictures: "IS there no way to fix all of those insane holes? Like the knee caps
    # just disappear and the butt look like it got exploded". Cause: the thigh, shin and hip parts were OPEN skins cut
    # along ragged edges (the thigh's top a flap lying over the hips, the knee two open tube ends), and the game moves
    # each part RIGIDLY, so a deep squat swung the flaps off the hips and opened the knee. Each part is now REBUILT as
    # a clean CLOSED shell lying on the old skin's outer surface (found by rays), with a ROUND END CENTRED ON ITS JOINT
    # (like the elbow): a ball turns into itself when the joint bends, so a bent knee shows a ball and a bent hip the
    # thigh's ball under the hips. The hips' whole outline (what the thigh flaps drew) now belongs to the hip part,
    # which stays still when the thighs move. The upper torso's open bottom gets a rounded plug.
    CLEAN_LOWER = os.environ.get("PIECES_CLEAN_LOWER", "1") == "1"
    CLEAN_LOWER_NAMES = set()
    def clean_lower_body():
        from mathutils.bvhtree import BVHTree as _BV
        N_ = lambda n: B + "_" + n
        def _tree(names):
            bt = bmesh.new()
            for n in names:
                o = bpy.data.objects[n]; mt = o.data.copy(); mt.transform(o.matrix_world)
                bt.from_mesh(mt); bpy.data.meshes.remove(mt)
            bt.normal_update(); bt.faces.ensure_lookup_table()
            return (_BV.FromBMesh(bt), bt)
        from mathutils.interpolate import poly_3d_calc as _p3
        FAR = 6.0
        NH = {}                                       # the old skin's shading direction at the hits
        NW = {}                                       # how far a point left the old skin (0..1): its shading turns to the grid's own
        def _ray(tr, org, d, key=None):
            hit = tr[0].ray_cast(org + d * FAR, -d)
            if hit[0] is None:
                return None
            r = FAR - hit[3]
            if r <= 0.03:
                return None
            if key is not None:
                f = tr[1].faces[hit[2]]
                ws = _p3([v.co for v in f.verts], hit[0])
                n_ = sum((v.normal * w for v, w in zip(f.verts, ws)), Vector())
                if n_.length > 1e-9 and n_.dot(d) > 0.2:
                    NH[key] = n_.normalized()
            return r
        def _fill(G, wrap=True):
            """Empty cells (a ray that met no skin) from their neighbours."""
            ni, nj = len(G), len(G[0])
            for _ in range(ni + nj):
                todo = [(i, j) for i in range(ni) for j in range(nj) if G[i][j] is None]
                if not todo:
                    break
                new = {}
                for (i, j) in todo:
                    nb_ = []
                    for (a, b) in ((i - 1, j), (i + 1, j), (i, j - 1), (i, j + 1)):
                        if wrap:
                            b %= nj
                        if 0 <= a < ni and 0 <= b < nj and G[a][b] is not None:
                            nb_.append(G[a][b])
                    if nb_:
                        new[(i, j)] = sum(nb_) / len(nb_)
                for (i, j), v in new.items():
                    G[i][j] = v
            return [[0.3 if x is None else x for x in r] for r in G]
        mean = lambda r: sum(r) / len(r)
        up = Vector((0.0, 0.0, 1.0))
        def grid_normals(P, out_of):
            """The surface's own direction at every point of a ring grid P[i][j] (rings i, round j), from the grid itself
            and never from the round ends beyond it: two parts laid on the same surface then shade alike where they
            meet, so the join shows no line. out_of(i, j) = a direction pointing out there."""
            ni, nj = len(P), len(P[0]); out = []
            for i in range(ni):
                a, b = max(0, i - 1), min(ni - 1, i + 1); row = []
                for j in range(nj):
                    n_ = (P[i][(j + 1) % nj] - P[i][j - 1]).cross(P[b][j] - P[a][j])
                    if n_.length < 1e-12:
                        n_ = out_of(i, j).copy()
                    n_.normalize()
                    row.append((-n_ if n_.dot(out_of(i, j)) < 0 else n_, 1.0))
                out.append(row)
            return out
        def skin_normals(P, tag, out_of):
            """Every grid point's shading direction: the OLD skin's own there (so the new skin shades exactly like the
            old one and two parts on the same surface shade alike where they meet), else the grid's own."""
            G = grid_normals(P, out_of)
            out = []
            for i in range(len(P)):
                row = []
                for j in range(len(P[0])):
                    n_ = NH.get((tag, i, j)); w_ = NW.get((tag, i, j), 0.0)
                    if n_ is None:
                        n_ = G[i][j][0]
                    elif w_ > 0.0:                    # (where the new skin bridges over a step in the old one)
                        n_ = (n_ * (1.0 - w_) + G[i][j][0] * w_).normalized()
                    row.append((n_, 1.0))
                out.append(row)
            return out
        # ---- the old skins, read before anything is replaced
        t_leg = _tree([N_("LeftUpperLeg"), N_("LeftLowerLeg")])
        t_shin = _tree([N_("LeftLowerLeg")]); t_foot = _tree([N_("LeftFoot")])
        t_pel = _tree([N_("UpperTorso"), N_("LowerTorso"), N_("LeftUpperLeg"), N_("RightUpperLeg")])
        t_cro = _tree([N_("LowerTorso"), N_("LeftUpperLeg"), N_("RightUpperLeg")])
        t_ut = _tree([N_("UpperTorso")])
        hb = rig.data.bones["LeftUpperLeg"]; lb = rig.data.bones["LeftLowerLeg"]
        Hj = rig.matrix_world @ hb.head_local; Kj = rig.matrix_world @ lb.head_local; Aj = rig.matrix_world @ lb.tail_local
        L_ = (Kj - Hj).length; ax_ = (Aj - Hj).normalized()
        e1 = ax_.cross(Vector((0, 1, 0))).normalized(); e2 = ax_.cross(e1)
        NA = 32
        PH = [-math.pi + (j + 0.5) * 2 * math.pi / NA for j in range(NA)]
        dv = [e1 * math.cos(p) + e2 * math.sin(p) for p in PH]
        axp = lambda t: Hj + ax_ * (L_ * t)
        def ball(c, ring, rp, els, sgn):
            """Rows of a round end about c: from the ring (radius per direction) to a pole of radius rp; sgn -1 = toward
            the hip, +1 = toward the foot."""
            rows = []
            for el in els:
                a = math.radians(el); w = math.sin(a) ** 2
                rows.append([c + (dv[j] * math.cos(a) + ax_ * (sgn * math.sin(a))) * (ring[j] * (1 - w) + rp * w) for j in range(NA)])
            return rows
        # ---- thigh: hip ball + tube (a short sleeve past the knee, like the elbow) + knee ball
        TS = [0.02 + i * (1.01 / 21) for i in range(22)]
        Rt = [[_ray(t_leg, axp(t), d, ("th", i, j)) for j, d in enumerate(dv)] for i, t in enumerate(TS)]
        MISS_T = [[x is None for x in r] for r in Rt]   # (where the old thigh had no skin of its own: its inner top)
        Rt = _fill(Rt)
        # (the thigh's rows are put together below, once the hips' outline is known)
        # ---- shin: knee dome + tube + heel (its own old surface where it shows; inside the foot where the foot covers it)
        TS2 = [1.0 + i * 0.045 for i in range(16)]
        Rs = _fill([[_ray(t_leg, axp(t), d, ("sh", i, j)) for j, d in enumerate(dv)] for i, t in enumerate(TS2)])
        # (FLUSH with the thigh's end, both on the old skin and shaded alike, so a straight knee shows no join)
        ring_d = [0.93 * x for x in Rs[0]]
        rb_d = 0.85 * mean(ring_d)
        cap_ = 1.12 * mean(Rs[-1])
        TS3 = [1.72, 1.77, 1.82, 1.87, 1.92, 1.96, 1.99, 2.012]
        Rf = []
        prev_ = list(Rs[-1])
        for i3, t in enumerate(TS3):
            row = []
            for j, d in enumerate(dv):
                rl, rf = _ray(t_shin, axp(t), d, ("tmp", 0, 0)), _ray(t_foot, axp(t), d)
                if rl is not None and (rf is None or rl >= rf - 0.004) and ("tmp", 0, 0) in NH:
                    NH[("sh", len(TS2) + i3, j)] = NH[("tmp", 0, 0)]
                NH.pop(("tmp", 0, 0), None)
                if t < 1.80:                           # (above the foot proper: the old outline, shin or foot tab)
                    row.append(max(x for x in (rl, rf, 0.9 * prev_[j]) if x is not None))
                elif rl is not None and (rf is None or rl >= rf - 0.004):
                    row.append(rl)
                elif rl is None and rf is None:
                    row.append(prev_[j])              # (under the heel's rounded edge)
                else:
                    row.append(min(x for x in (rl, None if rf is None else 0.93 * rf, cap_) if x is not None))
            Rf.append(row); prev_ = row
        top_sh = ball(axp(1.0), ring_d, rb_d, (72, 54, 36, 18), -1)
        tube_sh = ([[axp(t) + dv[j] * Rs[i][j] for j in range(NA)] for i, t in enumerate(TS2)]
                   + [[axp(t) + dv[j] * Rf[i][j] for j in range(NA)] for i, t in enumerate(TS3)])
        rows_sh = top_sh + tube_sh
        nrm_sh = [None] * len(top_sh) + skin_normals(tube_sh, "sh", lambda i, j: dv[j])
        poles_sh = (axp(1.0) - ax_ * rb_d, axp(2.02))
        # ---- hips: a closed tub on the old outline (torso + the thighs' old flaps), even left to right
        NP = 48
        TH = [math.radians(-180.0 + (j + 0.5) * 360.0 / NP) for j in range(NP)]
        hd = [Vector((math.sin(a), -math.cos(a), 0.0)) for a in TH]
        ZT, ZB = 2.92, 2.30
        ZS = [ZT - i * ((ZT - ZB) / 14) for i in range(15)] + [2.26, 2.22]   # (the last two: a hem over the thighs' tops)
        # (the hem dips at the front and back middle, down between the thighs, as the old crotch did: level all round,
        # its edge crossed the thighs' inner tops at the groin in notches)
        # Its edge is put just BELOW the old groin seam, found from the thigh itself: every spot where the old thigh had no
        # skin of its own (MISS_T) must lie under the hips, so that all of the thigh that shows is its own old skin
        ZHEM = [2.22] * NP
        for i, t in enumerate(TS):
            if t > 0.40:
                break
            for j in range(NA):
                if MISS_T[i][j]:
                    q_ = axp(t) + dv[j] * Rt[i][j]
                    for sg_ in (1.0, -1.0):          # (and its mirror on the other leg)
                        fj = (math.degrees(math.atan2(sg_ * q_.x, -q_.y)) + 180.0) / (360.0 / NP) - 0.5
                        for jj in (int(math.floor(fj)) - 1, int(math.floor(fj)), int(math.floor(fj)) + 1, int(math.floor(fj)) + 2):
                            ZHEM[jj % NP] = min(ZHEM[jj % NP], q_.z - 0.03)
        # (a SMOOTH dip: level across the front and the back, rising to the hip line at the sides, and never below the
        # old crotch itself. Taken spot by spot the edge zigzagged and the groin crumpled; dipping below the crotch it
        # hung between the legs like a cloth)
        ZN = min(min(ZHEM), 2.20)
        zcr = 2.30
        while zcr > 1.90:                              # (the old crotch: the lowest height with skin at the front and back middle)
            if any(t_cro[0].ray_cast(Vector((0.0, 0.0, zcr - 0.01)) + d_ * FAR, -d_)[0] is None for d_ in (Vector((0.0, -1.0, 0.0)), Vector((0.0, 1.0, 0.0)))):
                break
            zcr -= 0.01
        # (never deeper than 2.10 and only near the middle: on a big body a deep, wide dip stayed behind as a flap under
        # the glutes when the thighs swung forward in a squat)
        zc0 = max(zcr + 0.02, min(ZN - 0.02, 2.12), 2.10)
        ZHEM = [2.22 - (2.22 - zc0) * ss((abs(math.cos(TH[j])) - 0.55) / 0.35) for j in range(NP)]
        HIPS_HEM[0] = zc0
        print("[Pieces] hips' hem: %.2f at the middle (old crotch %.2f, lowest spot without thigh skin %.2f)" % (zc0, zcr, ZN), flush=True)
        def zrow(i, j):
            if i <= 14:
                return ZS[i]
            return ZB - (ZB - ZHEM[j]) * (0.5 if i == 15 else 1.0)
        Rp = _fill([[_ray(t_pel, Vector((0.0, 0.0, zrow(i, j))), d, ("pe", i, j)) for j, d in enumerate(hd)] for i in range(len(ZS))])
        Rp = [[0.5 * (r[j] + r[NP - 1 - j]) for j in range(NP)] for r in Rp]
        for (tg, i, j) in [k for k in NH if k[0] == "pe"]:      # (the shading even left to right too)
            a_, b_ = NH.get(("pe", i, j)), NH.get(("pe", i, NP - 1 - j))
            if a_ is not None and b_ is not None and j < NP // 2:
                m_ = (a_ + Vector((-b_.x, b_.y, b_.z))).normalized()
                NH[("pe", i, j)] = m_; NH[("pe", i, NP - 1 - j)] = Vector((-m_.x, m_.y, m_.z))
        # (the low rings bridge the gap between the thighs at the back and front: following it in, they were jagged there)
        for i, z in enumerate(ZS):
            if z <= 2.35:
                for _ in range(4):
                    r = Rp[i]
                    Rp[i] = [max(r[j], 0.25 * r[j - 1] + 0.5 * r[j] + 0.25 * r[(j + 1) % NP]) for j in range(NP)]
        # (the thighs' old flaps ended in ragged edges on the hips; the tub bridges over those steps instead of copying
        # them, and where it does, it shades by its own shape)
        _Rp0 = [list(r) for r in Rp]
        for _ in range(int(os.environ.get("PIECES_HIP_BRIDGE", "3"))):
            Rb_ = [[0.25 * r[j - 1] + 0.5 * r[j] + 0.25 * r[(j + 1) % NP] for j in range(NP)] for r in Rp]
            Rb_ = [[0.25 * Rb_[max(0, i - 1)][j] + 0.5 * Rb_[i][j] + 0.25 * Rb_[min(len(Rb_) - 1, i + 1)][j] for j in range(NP)] for i in range(len(Rb_))]
            Rp = [[max(Rp[i][j], Rb_[i][j]) if ZS[i] < 2.72 else Rp[i][j] for j in range(NP)] for i in range(len(Rp))]
        for i in range(len(Rp)):
            for j in range(NP):
                if Rp[i][j] - _Rp0[i][j] > 0.0:
                    NW[("pe", i, j)] = min(1.0, (Rp[i][j] - _Rp0[i][j]) / 0.012)
        # (a hair OVER the upper torso's ragged bottom edge so it is covered, under its skin at the very top. Over the
        # thighs' tops the hips lie FLUSH on the same old skin with the same shading (user 2026-12-07 on the hem standing a
        # hair proud: "this new skin thing at the crotch area ... is there way to hide it better?"): proud, it read as a
        # fold of skin on a skinny body)
        def _pf(i, z):
            if i == 0:
                return 0.97
            if i == len(ZS) - 1:                      # (the hem's edge dives just under the thighs' skin: no edge to see)
                return 0.955
            return 1.0 + 0.008 * ss((z - 2.62) / 0.08)
        Rp = [[x * _pf(i, z) for x in r] for i, (r, z) in enumerate(zip(Rp, ZS))]
        # (between the legs there is no thigh to dive under: there the hem keeps its size and rounds into the underside,
        # or its edge showed as a little shelf across the crotch)
        Rp[-1] = [Rp[-1][j] / 0.955 * (1.0 - 0.045 * ss((abs(math.sin(TH[j])) * Rp[-1][j] / 0.955 - 0.10) / 0.08)) for j in range(NP)]
        # the thigh's top stays UNDER the hips' hem all round. (Its tube is a full round there, also on the inner side
        # where the old leg had no skin of its own, and that side came out through the hem at the groin in notches)
        def pel_R(z, th_deg):
            """The hips' radius at height z in direction th (None below the hem there)."""
            fj = (th_deg + 180.0) / (360.0 / NP) - 0.5; j0 = int(math.floor(fj)); wj = fj - j0
            out = 0.0
            for jj, w_ in ((j0 % NP, 1 - wj), ((j0 + 1) % NP, wj)):
                zc_ = [zrow(i, jj) for i in range(len(ZS))]
                if z < zc_[-1] - 0.004:
                    return None
                i0 = 0
                while i0 < len(zc_) - 2 and z < zc_[i0 + 1]:
                    i0 += 1
                wi = min(1.0, max(0.0, (zc_[i0] - z) / max(1e-6, zc_[i0] - zc_[i0 + 1])))
                out += w_ * (Rp[i0][jj] * (1 - wi) + Rp[i0 + 1][jj] * wi)
            return out
        def _under(q_):
            lim = pel_R(q_.z, math.degrees(math.atan2(q_.x, -q_.y)))
            return lim is None or math.hypot(q_.x, q_.y) <= 0.96 * lim
        for i, t in enumerate(TS):
            c_ = axp(t)
            if c_.z < 2.0:
                continue
            for j in range(NA):
                if not MISS_T[i][j]:                  # (its own old skin: left exactly where it was, flush with the hips)
                    continue
                lo_, hi_ = 0.04, Rt[i][j]
                if _under(c_ + dv[j] * hi_):
                    continue
                for _ in range(14):
                    m_ = 0.5 * (lo_ + hi_)
                    if _under(c_ + dv[j] * m_):
                        lo_ = m_
                    else:
                        hi_ = m_
                Rt[i][j] = lo_
                NH.pop(("th", i, j), None)
        rb_h, rb_k = 0.92 * mean(Rt[0]), 0.90 * mean(Rt[-1])
        _Rk = list(Rt[-1])
        Rt[-1] = [0.97 * x for x in Rt[-1]]             # (the sleeve's end just under the shin's skin: no edge to see)
        tube_th = [[axp(t) + dv[j] * Rt[i][j] for j in range(NA)] for i, t in enumerate(TS)]
        # (the balls start well inside the tube's end: starting at its full size, a ball lay on the neighbouring part's
        # skin and crossed it in a ragged line)
        top_th = ball(axp(TS[0]), [0.92 * x for x in Rt[0]], 0.92 * rb_h, (75, 60, 45, 30, 15), -1)
        bot_th = ball(axp(TS[-1]), [0.92 * x for x in _Rk], 0.92 * rb_k, (18, 36, 54, 72), 1)
        rows_th = top_th + tube_th + bot_th
        nrm_th = [None] * len(top_th) + skin_normals(tube_th, "th", lambda i, j: dv[j]) + [None] * len(bot_th)
        poles_th = (axp(TS[0]) - ax_ * (0.92 * rb_h), axp(TS[-1]) + ax_ * (0.92 * rb_k))
        tube_pe = [[Vector((0.0, 0.0, zrow(i, j))) + hd[j] * Rp[i][j] for j in range(NP)] for i in range(len(ZS))]
        top_pe = []
        for el in (60, 30):
            a = math.radians(el)
            top_pe.append([Vector((0.0, 0.0, ZT)) + hd[j] * (Rp[0][j] * math.cos(a)) + up * (0.10 * math.sin(a)) for j in range(NP)])
        # the underside: a shallow bowl hung from the hem, well inside the thighs' tops (each thigh's own ball fills its
        # socket, so the hips need no more underneath)
        last_ = tube_pe[-1]
        zc = min(q.z for q in last_) - 0.02
        bot_pe = []
        for el in (6, 15, 30, 45, 60, 75):
            # (rounding in from the hem's edge: starting well inside it, the hem stood out as a thin brim when a thigh
            # swung away from under it)
            a = math.radians(el); k_ = (1.0 - 0.14 * ss(el / 30.0)) * math.cos(a)
            # (rounded DOWN under each hip, inside the thigh's top, and shallow in the middle between the legs: flat all
            # over, the hips ended in a shelf under the glutes when the thighs swung forward; deep in the middle, it hung
            # between a skinny body's legs)
            bot_pe.append([Vector((q.x * k_, q.y * k_, q.z + (zc - q.z) * math.sin(a)
                                   - 0.30 * mean(Rt[0]) * ss((abs(math.sin(TH[j])) - 0.75) / 0.20) * (math.sin(3 * a) if el <= 60 else 0.0)))
                           for j, q in enumerate(last_)])   # (only straight under each hip, as deep as the thigh is thick: wider or deeper, it showed between a skinny body's legs)
        rows_pe = top_pe + tube_pe + bot_pe
        nrm_pe = [None] * len(top_pe) + skin_normals(tube_pe, "pe", lambda i, j: hd[j]) + [None] * len(bot_pe)
        poles_pe = (Vector((0.0, 0.0, ZT + 0.10)), Vector((0.0, 0.0, zc)))
        # ---- the upper torso's plug: its open bottom closed by a rounded end that goes down inside the hips
        ZR, HPL = 2.96, 0.52
        Rr = [_ray(t_ut, Vector((0.0, 0.0, ZR)), d) for d in hd]
        for tr_ in (t_leg, t_shin, t_foot, t_pel, t_cro, t_ut):
            tr_[1].free()
        Rr = _fill([Rr])[0]
        Rr = [0.5 * (Rr[j] + Rr[NP - 1 - j]) for j in range(NP)]
        ELS = (0, 20, 40, 60, 78)
        plug = []
        for el in ELS:
            a = math.radians(el)
            plug += [Vector((0.0, 0.0, ZR)) + hd[j] * (0.96 * Rr[j] * math.cos(a)) - up * (HPL * math.sin(a)) for j in range(NP)]
        plug.append(Vector((0.0, 0.0, ZR - HPL)))
        pf = []
        for i in range(len(ELS) - 1):
            for j in range(NP):
                pf.append([i * NP + j, (i + 1) * NP + j, (i + 1) * NP + (j + 1) % NP, i * NP + (j + 1) % NP])
        bl_ = (len(ELS) - 1) * NP
        pf += [[len(plug) - 1, bl_ + (j + 1) % NP, bl_ + j] for j in range(NP)]
        q0, q1, q2 = plug[pf[0][0]], plug[pf[0][1]], plug[pf[0][2]]
        if (q1 - q0).cross(q2 - q0).dot((q0 + q1 + q2) / 3 - Vector((0.0, 0.0, ZR))) < 0:
            pf = [list(reversed(f)) for f in pf]
        # ---- write (the right leg = the exact mirror of the left)
        mir = lambda rows: [[Vector((-p.x, p.y, p.z)) for p in reversed(r)] for r in rows]
        mpo = lambda poles: tuple(Vector((-p.x, p.y, p.z)) for p in poles)
        mnr = lambda nr: [None if r is None else [(Vector((-q.x, q.y, q.z)), w_) for (q, w_) in reversed(r)] for r in nr]
        _write_shell(bpy.data.objects[N_("LeftUpperLeg")], rows_th, poles_th, "LeftUpperLeg", nrm_th)
        _write_shell(bpy.data.objects[N_("RightUpperLeg")], mir(rows_th), mpo(poles_th), "RightUpperLeg", mnr(nrm_th))
        _write_shell(bpy.data.objects[N_("LeftLowerLeg")], rows_sh, poles_sh, "LeftLowerLeg", nrm_sh)
        _write_shell(bpy.data.objects[N_("RightLowerLeg")], mir(rows_sh), mpo(poles_sh), "RightLowerLeg", mnr(nrm_sh))
        _write_shell(bpy.data.objects[N_("LowerTorso")], rows_pe, poles_pe, "LowerTorso", nrm_pe)
        for n in ("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LowerTorso"):
            CLEAN_LOWER_NAMES.add(N_(n))              # (shaded by the surface's own direction, like the clean arms)
            SYMMAP.pop(N_(n), None)                   # (the old skins' mirror pairs no longer apply)
            for f in bpy.data.objects[N_(n)].data.polygons:
                f.use_smooth = True
        # (the upper torso's old bottom edge is cut in little steps; under the hips' top they stood a hair proud and showed
        # as chips along the waist, user 2026-12-07. Its lowest band is tucked in under the hips)
        _uo = bpy.data.objects[N_("UpperTorso")]
        _mi = _uo.matrix_world.inverted()
        for v in _uo.data.vertices:
            pw = _uo.matrix_world @ v.co
            if pw.z < 2.90:
                k_ = 1.0 - 0.07 * ss((2.90 - pw.z) / 0.08)
                v.co = _mi @ Vector((pw.x * k_, pw.y * k_, pw.z))
        _append_dome(bpy.data.objects[N_("UpperTorso")], plug, pf, "UpperTorso")
        # the feet: their open top (the ankle cut) closed with a flat lid, so a bent ankle shows a solid foot, not a rim
        for sd in ("Left", "Right"):
            fo = bpy.data.objects[N_(sd + "Foot")]
            bt = bmesh.new(); bt.from_mesh(fo.data); bt.verts.ensure_lookup_table()
            # (the foot's rim stood up round the ankle in tabs made to hide under the old shin skin; a bent ankle swung
            # them out. They are tucked down and in, inside the shin's end)
            sx_ = 1.0 if sd == "Left" else -1.0
            ztab = axp(1.80).z
            for v in bt.verts:
                pw = fo.matrix_world @ v.co
                hgt = pw.z - ztab
                if hgt > 0.0:
                    k_ = 1.0 - 0.45 * ss(hgt / 0.05)
                    axx = sx_ * Hj.x
                    pw = Vector((axx + (pw.x - axx) * k_, Hj.y + (pw.y - Hj.y) * k_, ztab + 0.4 * hgt))
                    v.co = fo.matrix_world.inverted() @ pw
            be = [e for e in bt.edges if e.is_boundary]
            if be:
                dl = bt.verts.layers.deform.verify()
                rim = {v for e in be for v in e.verts}
                cen = sum((v.co for v in rim), Vector()) / len(rim)
                body_ = sum((v.co for v in bt.verts), Vector()) / len(bt.verts)
                cen = cen + (body_ - cen) * 0.45        # (sunk toward the foot's middle: level with the rim, the lid stood out through the shin)
                PIECE_START.setdefault(fo.name, len(bt.verts))
                cv = bt.verts.new(cen)
                vg = fo.vertex_groups.get(sd + "Foot")
                if vg is not None:
                    cv[dl][vg.index] = 1.0
                for e in be:
                    lp = e.link_loops[0]
                    bt.faces.new((lp.link_loop_next.vert, lp.vert, cv)).smooth = True
                bt.to_mesh(fo.data); fo.data.update()
            bt.free()
        print("[Pieces] closed legs and hips: thigh %d, shin %d, hips %d points; hip ball %.2f, knee ball %.2f, shin dome %.2f"
              % (len(rows_th) * NA + 2, len(rows_sh) * NA + 2, len(rows_pe) * NP + 2, rb_h, rb_k, rb_d), flush=True)
    if CLEAN_LOWER:
        clean_lower_body()
    if BODY_BLOBS:
        add_body_blobs()
    if DBG:
        for _nm, _d in DBG.items():
            _me = bpy.data.objects[_nm].data
            for _k, _ix in (("dbg_dot", 0), ("dbg_share", 1), ("dbg_ratio", 2), ("dbg_w", 3)):
                _at = _me.attributes.get(_k) or _me.attributes.new(_k, "FLOAT", "POINT")
                for _vi, _vals in _d.items():
                    _at.data[_vi].value = _vals[_ix]
    # FACETS (user's close-ups of the game: muscles carved like stone, flat faces meeting at sharp edges): each part
    # is reduced to far fewer triangles with its seam points kept exactly where they are (so both sides of a seam stay
    # identical), then faces meeting at a sharp angle get a hard edge, gentle areas stay smooth
    FACET = os.environ.get("PIECES_FACET", "0") == "1"   # (2026-12-05 test: reduced + sharp edges lost the lines; off until a normal-map bake)
    _all_parts = [B + "_" + n for n in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
                                        "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
                                        "LeftFoot", "RightFoot")]
    if FACET:
        RATIO = float(os.environ.get("PIECES_FACET_RATIO", "0.55"))
        # (gentle: only the seams are held; holding every overlap zone forced all the reduction elsewhere into fans)
        for _nm in _all_parts:
            _ob = bpy.data.objects[_nm]
            _bm = bmesh.new(); _bm.from_mesh(_ob.data); _bm.verts.ensure_lookup_table()
            keep = [0.0 if v.is_boundary else 1.0 for v in _bm.verts]
            _bm.free()
            vg = _ob.vertex_groups.get("FacetKeep") or _ob.vertex_groups.new(name="FacetKeep")
            for i_, w_ in enumerate(keep):
                vg.add([i_], w_, "REPLACE")
            dm = _ob.modifiers.new("Facet", "DECIMATE")
            dm.decimate_type = "COLLAPSE"; dm.ratio = RATIO; dm.vertex_group = "FacetKeep"; dm.vertex_group_factor = 1000.0
            # (apply the decimate under the armature: move it first in the stack)
            with bpy.context.temp_override(object=_ob, active_object=_ob, selected_objects=[_ob]):
                bpy.ops.object.modifier_move_to_index(modifier="Facet", index=0)
                bpy.ops.object.modifier_apply(modifier="Facet")
            _ob.vertex_groups.remove(_ob.vertex_groups["FacetKeep"])
    # one shading across the seams: every part gets its normals from the whole sculpted body welded together (each
    # part working out its own drew light patches along the seams)
    _parts = [B + "_" + n for n in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
                                    "RightLowerArm", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
                                    "LeftFoot", "RightFoot")]
    _sb = bmesh.new()
    for _nm in _parts:
        _ob = bpy.data.objects[_nm]
        _mt = skin_copy(_ob)
        _sb.from_mesh(_mt); bpy.data.meshes.remove(_mt)
    bmesh.ops.remove_doubles(_sb, verts=_sb.verts[:], dist=2e-4)
    _sb.normal_update()
    from mathutils.kdtree import KDTree as _KD
    _kd = _KD(len(_sb.verts))
    for _i, _v in enumerate(_sb.verts):
        _kd.insert(_v.co, _i)
    _kd.balance()
    _sn = [v.normal.copy() for v in _sb.verts]
    _sb.free()
    for _nm in (_parts if FACET else []):
        _ob = bpy.data.objects[_nm]
        with bpy.context.temp_override(object=_ob, active_object=_ob, selected_objects=[_ob], selected_editable_objects=[_ob]):
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(float(os.environ.get("PIECES_FACET_ANGLE", "24"))))
    WN = {}
    for _nm in ([] if FACET else _parts):
        _ob = bpy.data.objects[_nm]
        _m3 = _ob.matrix_world.to_3x3()
        _inv = _m3.inverted()
        vn = []
        _eln = ELBN.get(_nm, {})
        for v in _ob.data.vertices:
            pw_ = _ob.matrix_world @ v.co
            co, i, dist = _kd.find(pw_)
            ns_ = _sn[i] if dist < 3e-4 else (_m3 @ v.normal).normalized()
            loc_, _fn, _fi, d0 = _wtree.find_nearest(pw_)
            nf_ = normal_at(pw_) or ns_
            w_ = min(1.0, d0 / 0.02)                 # 0 = not moved: the plain body's smooth shading
            own_n = (_m3 @ v.normal).normalized()    # (a borrowed direction far off the skin's own is wrong: it drew
            if ns_.dot(own_n) < 0.5:                 # a dark oval of cracks on the inner upper arm)
                ns_ = own_n
            if nf_.dot(own_n) < 0.5:
                nf_ = own_n
            nw_ = (ns_ * w_ + nf_ * (1 - w_)).normalized()
            if (CLEAN_ARMS and _nm in CLEAN_ARM_NAMES) or _nm in CLEAN_LOWER_NAMES:  # (clean grids: the shape's own direction, else the mesh's)
                _cn = CLEAN_N.get(_nm)
                _q = _cn[len(vn)] if _cn is not None and len(vn) < len(_cn) else None
                nw_ = own_n if _q is None else (own_n * (1 - _q[1]) + _q[0] * _q[1]).normalized()
            if len(vn) >= PIECE_START.get(_nm, 1 << 30):   # (torso/leg muscle pieces: their own shading)
                nw_ = own_n
            if len(vn) in _eln:
                _ne, _wz = _eln[len(vn)]
                nw_ = (nw_ * (1 - _wz) + _ne * _wz).normalized()
            vn.append(nw_)
        WN[_nm] = vn
    for D_, (S_, mp) in SYMMAP.items():          # (the right side's shading is the left side's mirror too)
        if D_ in WN and S_ in WN:
            for i, (a, b, c, wa, wb, wc) in mp.items():
                q = WN[S_][a] * wa + WN[S_][b] * wb + WN[S_][c] * wc
                WN[D_][i] = Vector((-q.x, q.y, q.z)).normalized()
    for _nm, vn in WN.items():
        _ob = bpy.data.objects[_nm]
        _inv = _ob.matrix_world.to_3x3().inverted()
        _ob.data.normals_split_custom_set_from_vertices([(_inv @ n_).normalized() for n_ in vn])
    for p_ in pieces:
        p_.hide_render = True
    print("[Pieces] sculpted the body's skin into the muscles (%d points moved)" % moved, flush=True)
# FUSE (2026-12-05, user: "lines of separation ... muscle structure"; the game's top bodies are one sculpted skin with a
# clean crease at every muscle boundary, not loose lumps): each body part and the muscles on it are fused into ONE skin
# (voxel remesh = the union), lightly smoothed so every place two muscles meet becomes a crisp line, then reduced.
# The parts stay separate (torso, each upper arm, each forearm), so they still move with the R15 joints.
import os as _os
if _os.environ.get("PIECES_FUSE", "0") == "1" and pieces:
    def fuse(name, base_names, bone, members):
        objs = [bpy.data.objects[n] for n in base_names] + members
        dg = bpy.context.evaluated_depsgraph_get()
        bm_ = bmesh.new()
        for o in objs:
            me_ = o.evaluated_get(dg).to_mesh()
            tmp = me_.copy(); tmp.transform(o.matrix_world)
            bm_.from_mesh(tmp); bpy.data.meshes.remove(tmp)
            o.evaluated_get(dg).to_mesh_clear()
            o.hide_render = True
        # the base parts are open at the neck, hips and joint sockets: close every opening first, or the union
        # leaves holes there (test 1 of the fuse)
        bmesh.ops.holes_fill(bm_, edges=[e for e in bm_.edges if e.is_boundary], sides=0)
        bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces)
        me_ = bpy.data.meshes.new(name); bm_.to_mesh(me_); bm_.free()
        fo = bpy.data.objects.new(name, me_); bpy.context.scene.collection.objects.link(fo)
        r = fo.modifiers.new("Union", "REMESH"); r.mode = "VOXEL"; r.voxel_size = float(_os.environ.get("PIECES_VOXEL", "0.016"))
        sm = fo.modifiers.new("Soften", "SMOOTH"); sm.factor = 0.4; sm.iterations = 1   # (3 shrank the torso off the hip part)
        dc = fo.modifiers.new("Reduce", "DECIMATE"); dc.ratio = float(_os.environ.get("PIECES_DECIMATE", "0.15"))
        bpy.context.view_layer.objects.active = fo
        for mname in ("Union", "Soften", "Reduce"):
            bpy.ops.object.modifier_apply(modifier=mname)
        for f_ in fo.data.polygons:
            f_.use_smooth = True
        mw_ = fo.matrix_world.copy()
        fo.parent, fo.parent_type, fo.parent_bone = rig, "BONE", bone
        bpy.context.view_layer.update()
        fo.matrix_world = mw_
        return fo
    by_bone = {}
    for p_ in pieces:
        by_bone.setdefault(p_.parent_bone, []).append(p_)
    # (upper AND lower torso: left out, the hips showed the fused torso's stepped edge and a gap at the waist)
    # ONLY the muscles are fused (one clean shell per part); the plain body stays exactly as it is underneath. Fusing
    # the body too dropped its thin flaps over the joint seams (the legs' cut rims and the waist showed through)
    fused = [fuse("Fused_TorsoMuscles", [], "UpperTorso", by_bone.get("UpperTorso", []))]
    for sd in ("Left", "Right"):
        fused.append(fuse("Fused_%sUpperArmMuscles" % sd, [], sd + "UpperArm", by_bone.get(sd + "UpperArm", [])))
        fused.append(fuse("Fused_%sLowerArmMuscles" % sd, [], sd + "LowerArm", by_bone.get(sd + "LowerArm", [])))
    print("[Pieces] fused into %d parts, %d triangles" % (len(fused), sum(sum(len(f_.vertices) - 2 for f_ in o.data.polygons) for o in fused)), flush=True)
# fists grow with the arms (the game's fist is nearly as wide as the forearm)
k = 1.0 + FIST_K * STATS["arms"]       # (2026-12-05: the sculpted forearm is thicker; 0.40 left a disc of wrist showing)       # (0.85 made a fist twice the forearm's width; the game's is about as wide)
for s in ("Left", "Right"):
    bpy.data.objects[B + "_" + s + "Hand"].hide_render = True
    o = bpy.data.objects[B + "_Fist" + s]              # the game's lifters stand with blocky fists
    o.hide_render = False
    hb = rig.data.bones[s + "Hand"]
    lb = rig.data.bones[s + "LowerArm"]
    fa, fb = rig.matrix_world @ lb.head_local, rig.matrix_world @ lb.tail_local
    fax = (fb - fa).normalized()
    # STRAIGHT AND ALIGNED (user 2026-12-05: "the wrist area ... straight and aligned, not flared"): the source fist sat
    # 0.19 studs outward from the forearm's centre line (and growing it pushed it further out, leaving a gap in front
    # view). Its wrist end is moved onto the forearm's line first, so the arm runs straight into the fist
    fw = [o.matrix_world @ v.co for v in o.data.vertices]
    ft = [(p - fa).dot(fax) for p in fw]
    t0 = min(ft); span = max(ft) - t0
    band = [p - fa - fax * (p - fa).dot(fax) for p, t in zip(fw, ft) if t < t0 + 0.25 * span]
    off = Vector([(min(q[i] for q in band) + max(q[i] for q in band)) / 2 for i in range(3)])
    off -= fax * off.dot(fax)
    # grown about a point a little ABOVE the wrist, so the bigger fist grows up into the forearm, not away from it
    wr = rig.matrix_world @ (hb.head_local - (hb.tail_local - hb.head_local).normalized() * 0.20)   # (grows up over the forearm's end: no gap)
    M = (o.matrix_world.inverted() @ Matrix.Translation(wr) @ Matrix.Scale(k, 4) @ Matrix.Translation(-wr)
         @ Matrix.Translation(-off) @ o.matrix_world)
    o.data.transform(M)
# arms out as the back and chest grow (the game's big lifters stand with their arms far out)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="POSE")
ang = math.radians(float(os.environ.get("PIECES_ARM_OUT", "-1")) if float(os.environ.get("PIECES_ARM_OUT", "-1")) >= 0 else 4 + 13 * (0.3 + 0.7 * BULK) * max(STATS["deadlift"], STATS["bench"], STATS["arms"]))   # (22 pulled the shoulders away from the body)
for s, sg in (("Left", -1), ("Right", 1)):
    pb = rig.pose.bones[s + "UpperArm"]
    head = rig.data.bones[s + "UpperArm"].head_local
    R = Matrix.Translation(head) @ Matrix.Rotation(sg * ang, 4, "Y") @ Matrix.Translation(-head)
    pb.matrix = R @ rig.data.bones[s + "UpperArm"].matrix_local
    bpy.context.view_layer.update()
    lo = rig.pose.bones[s + "LowerArm"]                # keep the forearm straight in line (no elbow bend)
    lo.matrix = R @ rig.data.bones[s + "LowerArm"].matrix_local
    bpy.context.view_layer.update()
bpy.ops.object.mode_set(mode="OBJECT")
print("[Pieces] built %d pieces, %d triangles" % (len(pieces), sum(sum(len(f.vertices) - 2 for f in p.data.polygons) for p in pieces)), flush=True)

# ------------------------------------------------------------------ render (as Roblox draws: one-sided faces)
sc = bpy.context.scene
mat = bpy.data.materials.new("Clay")
mat.diffuse_color = (0.93, 0.91, 0.89, 1.0)
for o in [x for x in bpy.data.objects if x.type == "MESH" and not x.hide_render]:
    o.data.materials.clear()
    o.data.materials.append(mat)
head = bpy.data.objects[B + "_StandInHead"]
hm = bpy.data.materials.new("Head"); hm.diffuse_color = (0.75, 0.68, 0.45, 1)
head.data.materials.clear(); head.data.materials.append(hm)
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light = "STUDIO"; sh.color_type = "MATERIAL"; sh.show_backface_culling = True
sh.show_cavity = True; sh.cavity_type = "BOTH"; sh.cavity_ridge_factor = 0.8; sh.cavity_valley_factor = 1.5
sh.show_specular_highlight = True
sc.render.resolution_x, sc.render.resolution_y = 700, 760
sc.render.film_transparent = False
cd = bpy.data.cameras.new("Cam"); cd.type = "ORTHO"; cd.ortho_scale = 7.6
cam = bpy.data.objects.new("Cam", cd); sc.collection.objects.link(cam); sc.camera = cam
tgt = Vector((0, 0, 3.0))
for name, d in (("front", (0, -1, 0.05)), ("side", (1, -0.05, 0.05)), ("back", (0, 1, 0.05)), ("threeq", (-0.8, -1, 0.15))):
    cam.location = tgt + Vector(d).normalized() * 30
    cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = "%s_%s.png" % (OUT, name)
    if os.environ.get("PIECES_NO_RENDER") != "1":   # (skip the preview pictures: 2026-12-07 the GPU driver crashed every render)
        bpy.ops.render.render(write_still=True)
if SAVE:
    bpy.ops.wm.save_as_mainfile(filepath=SAVE)
print("[Pieces] done", OUT, flush=True)
