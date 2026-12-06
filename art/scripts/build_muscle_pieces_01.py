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
    size = STATS[m["stat"]]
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
        r_fist = fr[int(len(fr) * 0.8)] * (1.0 + 0.62 * A_)      # (the fist is grown later by the same factor)
        R_u = r_u0 * (1.0 + 1.25 * A_)      # (the game's big arms: thicker than the head at the top level)
        R_f = r_f0 * (1.0 + 1.15 * A_)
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
        R1, R2 = 1.08 * R_u, R_u
        R3 = 0.90 * R_u                              # (the forearm's ball one size smaller, not a thin tube)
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
        def env(t, ph):
            f = (ph + math.pi) / (2 * math.pi) * NB - 0.5; j0 = int(math.floor(f)); wf = f - j0
            su = sh_u[j0 % NB] * (1 - wf) + sh_u[(j0 + 1) % NB] * wf
            sf = sh_f[j0 % NB] * (1 - wf) + sh_f[(j0 + 1) % NB] * wf
            m = ss((t - 0.85) / 0.25)
            shp = su * (1 - m) + sf * m
            plain_r = prof(t) * shp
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
        if os.environ.get("PIECES_UNFOLD", "1") == "1":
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
                              ("LeftUpperArm", "RightUpperArm", False), ("LeftLowerArm", "RightLowerArm", False),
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
k = 1.0 + 0.62 * STATS["arms"]       # (2026-12-05: the sculpted forearm is thicker; 0.40 left a disc of wrist showing)       # (0.85 made a fist twice the forearm's width; the game's is about as wide)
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
ang = math.radians(float(os.environ.get("PIECES_ARM_OUT", "-1")) if float(os.environ.get("PIECES_ARM_OUT", "-1")) >= 0 else 4 + 13 * max(STATS["deadlift"], STATS["bench"], STATS["arms"]))   # (22 pulled the shoulders away from the body)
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
    bpy.ops.render.render(write_still=True)
if SAVE:
    bpy.ops.wm.save_as_mainfile(filepath=SAVE)
print("[Pieces] done", OUT, flush=True)
