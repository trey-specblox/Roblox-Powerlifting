# Animation quality check (References/Character Animation Quality.md, "Validation"): plays ONE animation on the
# production bodies (art/blender/CartoonBodies_05_Rigged.blend: <Build>Rig + <Build>_<Part>, swap fists in
# SwapHands05) and
#   - renders the chosen moments from the front, side, three-quarter and back, the three representative builds side by
#     side (Skinny, Fat, Muscular by default), one ROW PER ANIMATION FOLDER, so a "before" and an "after" folder give a
#     before/after comparison of the same moment from the same cameras;
#   - measures EVERY keyframe on every build and prints/writes a table:
#       arm_in_body   deepest point of a lower arm / hand inside the torso, head or legs (studs; contact on purpose,
#                     like a chest slap, shows here too: read it with the picture)
#       upper_in_head deepest point of an upper arm (away from its shoulder) inside the head or the torso's top
#       bar_in_body   deepest point of the bar shaft inside the body (hands excluded)
#       hand_to_bar   while a hand grips: its centre's distance from the bar's axis
#       elbow         elbow bend (degrees; 0 = straight) of each arm
#       elbow_back    how far an elbow sits behind its shoulder, along the chest's back (studs)
#       elbow_hyper   a bent forearm folding toward the BACK of its upper arm, i.e. the wrong way (degrees)
#     ending with PASS or FAIL against FAIL_LIMITS (a FAIL gets fixed, not explained away)
#       foot_floor    lowest foot point below the floor; foot_slide: a planted ankle moving between keyframes
#       pop           the fastest joint turn between keyframes (degrees per second): a jump/hitch in the motion
#     and for lifts the mechanics (from the joints): shin lean (+ = knee ahead of the ankle), hip above knee, back angle
#     from vertical, arm angle from vertical (+ = hand behind the shoulder), shoulder ahead of the bar, bar ahead of the
#     midfoot, body's centre (surface-weighted) ahead of the midfoot.
#   PASS numbers never replace a look at the pictures.
# READ-ONLY: the .blend is opened and NOT saved.
#   set QA_ANIM=Setup_Deadlift
#   set QA_FOLDERS=Before=D:\some\folder;After=D:\Powerlifting Roblox\art\animations   (default: Now=art/animations)
#   set QA_TIMES=2.0:hinging down,2.6:grip,3.3:set      (default: start, middle, hardest, end)
#   (optional) QA_BUILDS=Skinny,Fat,Muscular  QA_VIEWS=front,side,threequarter,back  QA_BAR=deadlift|none
#   blender -b art/blender/CartoonBodies_05_Rigged.blend --python art/scripts/anim_qa.py -- <out_dir>
import math
import glob
import os
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT = sys.argv[sys.argv.index("--") + 1]
TILES = os.path.join(OUT, "tiles")
os.makedirs(TILES, exist_ok=True)
ANIM = os.environ["QA_ANIM"]
FOLDERS = [tuple(f.split("=", 1)) for f in os.environ.get(
    "QA_FOLDERS", "Now=" + os.path.join(ROOT, "art", "animations")).split(";") if f]
BUILDS = os.environ.get("QA_BUILDS", "Skinny,Fat,Muscular").split(",")
VIEWS = os.environ.get("QA_VIEWS", "front,side,threequarter,back").split(",")
BAR_MODE = os.environ.get("QA_BAR", "bar" if ("Deadlift" in ANIM or "Squat" in ANIM) else "none")
# when the game draws the bar in the hands (StationAnimationConfig / setup_animations.BAR_HELD_AT); else it rests
HELD = {"Station_Deadlift": (1.6, 4.3), "Station_Squat": (0.0, 99.0), "Setup_Squat": (3.1, 99.0),
        "Station_DeadliftSumo": (1.6, 4.3)}.get(ANIM)     # (sumo_animations.SUMO_BAR_HELD)
if os.environ.get("QA_HELD"):                             # (optional "from,to" for another clip; default unchanged)
    HELD = tuple(float(v) for v in os.environ["QA_HELD"].split(","))
# where it rests otherwise, from the root's floor point (Roblox: up, and -Z = in front): the deadlift's floor bar 1.0 up
# and 0.6 in front; the squat's J-cups (torso rig: StationLayout + tallSquatJCupRaise 0.525 -> 4.19 up) 1.32 in front
# of where the setup ends (setup_animations BAR_SQUAT z -0.28, SQUAT_FINAL_Z -1.6)
BAR_REST = Vector((0, 4.19, -1.32)) if "Squat" in ANIM else Vector((0, 1.0, -0.6))
# (v2 equipment, the live muscle body 2026-12-06: QA_V2_GEAR=1 draws plates x1.15, the floor bar 1.15 up, the squat cups
# at 4.31; defaults unchanged)
V2_GEAR = os.environ.get("QA_V2_GEAR") == "1"
if V2_GEAR:
    _qa_h = (int(os.environ.get("QA_CLASS", "59")) / 59.0) ** 0.30      # (QA_CLASS: a weight class, GAME_DESIGN 38.2, 2026-12-11)
    if int(os.environ.get("QA_CLASS", "59")) < 59:      # (the 53 kg starter: x kg / 59 in every direction, 2026-12-07)
        _qa_h = max(int(os.environ.get("QA_CLASS", "59")), 53) / 59.0
    BAR_REST = Vector((0, 4.25 * _qa_h - 0.11, -1.32)) if "Squat" in ANIM else Vector((0, 1.0, -0.6))   # (2026-12-08: the game's bar lies 1.0 up on every body; was 1.15)

# WHAT-IF ONLY: QA_ARM_STRETCH=1.25 makes every upper and lower arm that much longer IN MEMORY (bones and skin below the
# shoulder joint; hands keep their size) to preview a proportion change on the real bodies. Never saved.
ARM_STRETCH = float(os.environ.get("QA_ARM_STRETCH", "0") or 0)
# EXTRA ROWS: QA_EXTRA_ROWS=Tag=<tiles folder of another run> adds that run's tiles of the same moments as more rows
EXTRA = [tuple(f.split("=", 1)) for f in os.environ.get("QA_EXTRA_ROWS", "").split(";") if f]

G = {"__name__": "gear_fit_03"}
exec(open(os.path.join(SCRIPTS, "gear_fit_03.py")).read(), G)
TO_B, PARENT = G["TO_B"], G["PARENT"]
rigs = {b: bpy.data.objects[b + "Rig"] for b in BUILDS}
others = [o for o in bpy.data.objects if o.type == "ARMATURE" and o.name.endswith("Rig") and o.name[:-3] not in BUILDS]
for o in others:
    o.location = (500, 500, 0)                # (the other builds out of every picture)


def stretch_arms(b, k):
    rig = rigs[b]
    G["rest_rig"](rig)
    for side in ("Left", "Right"):
        top = rig.data.bones[side + "UpperArm"].head_local.z
        wrist = rig.data.bones[side + "Hand"].head_local.z
        drop = (top + (wrist - top) * k) - wrist

        def f(p, top=top, wrist=wrist, drop=drop):
            p = Vector(p)
            if p.z >= top:
                return p
            if p.z >= wrist:
                return Vector((p.x, p.y, top + (p.z - top) * k))
            return p + Vector((0, 0, drop))
        moved = {}
        for name in ("UpperArm", "LowerArm", "Hand"):
            o = bpy.data.objects["%s_%s%s" % (b, side, name)]
            m = rig.matrix_world.inverted() @ o.matrix_world
            mi = m.inverted()
            for v in o.data.vertices:
                p = m @ v.co
                moved[tuple(round(c, 4) for c in p)] = f(p)
                v.co = mi @ f(p)
        # the torso's side of the arm seam (the same points, split into another part) moves with the arm: no crack
        for name in ("UpperTorso", "LowerTorso"):
            o = bpy.data.objects["%s_%s" % (b, name)]
            m = rig.matrix_world.inverted() @ o.matrix_world
            mi = m.inverted()
            for v in o.data.vertices:
                key = tuple(round(c, 4) for c in (m @ v.co))
                if key in moved:
                    v.co = mi @ moved[key]
        bpy.context.view_layer.objects.active = rig
        bpy.ops.object.mode_set(mode="EDIT")
        for name in ("UpperArm", "LowerArm", "Hand"):
            eb = rig.data.edit_bones[side + name]
            eb.head, eb.tail = f(eb.head), f(eb.tail)
        bpy.ops.object.mode_set(mode="OBJECT")
    bpy.context.view_layer.update()


if ARM_STRETCH:
    for b in BUILDS:
        stretch_arms(b, ARM_STRETCH)
J = {b: {bone.name: TO_B @ bone.head_local for bone in rigs[b].data.bones} for b in BUILDS}   # rest joints, Roblox
coll = bpy.data.collections.new("AnimQA")
bpy.context.scene.collection.children.link(coll)

# ---------------------------------------------------------------- the worn outfit (2026-11-16, user rules 16-17: clothes
# and gear count as the body for clipping). The meet look straight from the game's exports (art/exports
# CartoonClothes05_<Build>.glb, CartoonGear05_<Build>.glb: the same skeleton and bone names as this file's rigs), each
# piece moved onto its build's rig so every pose bends it exactly as the game does. Shown in the pictures too.
# QA_OUTFIT=none: bare bodies; QA_OUTFIT=<item,item,...> another outfit (item = the export's name before "__").
OUTFIT_SPEC = os.environ.get("QA_OUTFIT", "Tee,WornSinglet_Black,WornSinglet_Red,WornSinglet_Shorts,WornSinglet_Trim,"
                                          "WornLeverBelt_Outer,WornLeverBelt_Lining,WornLeverBelt_Lever")
OUTFIT_ITEMS = [] if OUTFIT_SPEC.strip().lower() == "none" else [x.strip() for x in OUTFIT_SPEC.split(",") if x.strip()]
# The outfit's pieces over the torso and thighs: what a forearm or hand must stay outside of (arm_in_outfit).
OUTFIT_BODY_PARTS = ("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg")
OUTFIT_FROM_ELBOW = 0.6     # arm points at least this far from the elbow are judged (hand + the forearm's far half)
OUTFIT_FIRST = 0.15         # the first layer starts within this of the skin (tee 0.035, belt 0.10 in the v5 gear)
OUTFIT_GAP = 0.08           # each next layer within this of the last (fabric, the singlet over the tee, belt thickness)
OUTFIT_MAX = 0.35           # never thicker than this (the belt's outside ~0.22-0.25)
outfit = {b: [] for b in BUILDS}
for _b in (BUILDS if OUTFIT_ITEMS else []):
    _before = set(bpy.data.objects)
    for _kind in ("Clothes", "Gear"):
        # the newest outfit export (gear v6 2026-11-16, else v5)
        _found = sorted(glob.glob(os.path.join(ROOT, "art", "exports", "Cartoon%s[0-9][0-9]_%s.glb" % (_kind, _b))))
        _path = _found[-1] if _found else ""      # (the highest version number on disk)
        if os.path.exists(_path):
            bpy.ops.import_scene.gltf(filepath=_path)
    _kept = []
    for _o in [o for o in bpy.data.objects if o not in _before]:
        _item, _, _part = _o.name.partition("__")
        if _o.type == "MESH" and _item in OUTFIT_ITEMS:
            # Hung on the rig exactly like the build's own body parts (same parent inverse and basis, the mesh moved
            # into their frame), so place() moves them together. (2026-11-16: hung with an identity parent inverse, the
            # pieces lagged the build's original spot, e.g. 9.2 studs on Fat, when place() lined the builds up: the
            # outfit was really measured on Skinny only.)
            _ref = bpy.data.objects[_b + "_UpperTorso"]
            _rel = _ref.matrix_parent_inverse @ _ref.matrix_basis
            _o.data.transform(_rel.inverted() @ _o.matrix_world)   # (the import's armature stands at the origin)
            _o.parent = rigs[_b]
            _o.matrix_parent_inverse = _ref.matrix_parent_inverse.copy()
            _o.matrix_basis = _ref.matrix_basis.copy()
            _kept.append(_o)
            for _m in _o.modifiers:
                if _m.type == "ARMATURE":
                    _m.object = rigs[_b]
            if _part.split(".")[0] in OUTFIT_BODY_PARTS:
                outfit[_b].append(_o)
        else:
            bpy.data.objects.remove(_o, do_unlink=True)
    # The exports store each build's pieces where that build stood in the gear file (Fat 9.2 studs over, ...) while
    # its skeleton stands at the centre: line them up on the build's centre line (the outfit is left-right symmetric;
    # its torso pieces' middle) before anything is measured. (2026-11-16: missed, the outfit hung beside Fat, Muscular
    # and BigBuff and only Skinny was really checked.)
    _torso = [v.co.x for o in _kept if o.name.partition("__")[2].split(".")[0] == "UpperTorso" for v in o.data.vertices]
    if _torso:
        _mid = (min(_torso) + max(_torso)) / 2
        _body = [v.co.x for v in bpy.data.objects[_b + "_UpperTorso"].data.vertices]
        _shift = (min(_body) + max(_body)) / 2 - _mid
        _shift = _shift if abs(_shift) > 0.5 else 0.0     # (a build already in place: a mesh's own slight asymmetry)
        for _o in _kept:
            _o.data.transform(Matrix.Translation(Vector((_shift, 0, 0))))
        print("[AnimQA] outfit on %s: lined up by %.3f" % (_b, _shift))
    print("[AnimQA] outfit on %s: %d pieces over the torso and thighs" % (_b, len(outfit[_b])))


def material(name, rgba):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = rgba
    return m


def cylinder(name, radius, depth, rgba, verts=20):
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=depth, vertices=verts)
    o = bpy.context.active_object
    o.name = name
    o.data.materials.append(material(name + "Mat", rgba))
    for c in o.users_collection:
        c.objects.unlink(o)
    coll.objects.link(o)
    return o


# ---------------------------------------------------------------- the bar (shaft 7.2 long, plates 1.0 in radius
# so the bar's centre sits 1.0 up when they stand on the floor; small end markers for the side view)
bars = {}
# (bench, 2026-11-30: the short bar put its plates at the hands and the user read the grip as "going through the red
# plates") the bench bar as the game's Barbell_01: inner collars at +-3.25, the first plate's middle at +-3.42
GAME_BAR = "Bench" in ANIM or V2_GEAR       # (v2: every lift on the game bar, collars +-3.25: the wide grips of the big classes)
PLATE_X = 3.42 if GAME_BAR else 2.35
for b in BUILDS:
    shaft = cylinder(b + "_QABar", 0.10 if V2_GEAR else 0.07, 6.5 if GAME_BAR else 5.0, (0.6, 0.61, 0.65, 1),
                     24 if V2_GEAR else 16)   # (else cut short; v2: the thicker Barbell_02 shaft, 2026-12-06)
    plates = [cylinder("%s_QAPlate%d" % (b, i), 1.0, 0.22, (0.75, 0.12, 0.1, 1), 40) for i in range(2)]
    marks = [cylinder("%s_QAMark%d" % (b, i), 0.13, 0.05, (0.85, 0.15, 0.1, 1), 16) for i in range(2)]
    bars[b] = (shaft, plates, marks)
floor = cylinder("QAFloor", 60, 0.02, (0.34, 0.35, 0.38, 1), 8)
floor.location = (0, 0, -0.011)

# THE REAL BAR (2026-12-06, tests): QA_BARBELL=<barbell .blend> draws that model (shaft, sleeves, end caps, one red 25
# on each sleeve, x1.15 with QA_V2_GEAR) instead of the plain QA cylinder.
BARBELL = {}
if os.environ.get("QA_BARBELL"):
    _want = ("Bar_Shaft", "Bar_Sleeves", "Bar_EndCaps", "Bar_EndCapLogos", "Bar_Collars", "Plate_25")
    with bpy.data.libraries.load(os.environ["QA_BARBELL"], link=False) as (_src, _dst):
        _dst.objects = [n for n in _src.objects if n.startswith(_want)]
    _root = bpy.data.objects.new("QABarbell", None)
    coll.objects.link(_root)
    for _o in _dst.objects:
        if _o is None:
            continue
        coll.objects.link(_o)
        if _o.name.startswith("Plate_25"):
            _ps = 1.0      # (2026-12-08: the game's plates are 1.0 in radius on every body; v2 drew them x1.15)
            _x = _o.matrix_basis.to_translation().x
            _o.parent = _root
            _o.matrix_parent_inverse = Matrix.Identity(4)
            _o.matrix_basis = Matrix.Translation((_x, 0, 0)) @ Matrix.Diagonal((1, _ps, _ps, 1))
            _m = _o.copy()
            coll.objects.link(_m)
            _m.matrix_basis = Matrix.Translation((-_x, 0, 0)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Diagonal((1, _ps, _ps, 1))
            _m.parent = _root
            _m.matrix_parent_inverse = Matrix.Identity(4)
        else:
            _mw = _o.matrix_basis.copy()
            _o.parent = _root
            _o.matrix_parent_inverse = Matrix.Identity(4)
            _o.matrix_basis = _mw
    BARBELL["root"] = _root

# THE REAL RACK (2026-12-06, tests): QA_RACK=<rack .blend> appends its collection (ComboRack_01: the bench part hidden)
# around the first build, the squat J-cups moved to the bar's rest height, so a set-up / re-rack reads as in the game.
# Rack model (Blender) -> rack-local Roblox (-x, z, y) -> the set-up's root frame (x, y, z) -> (-x, y, -(z + 1.6)).
if os.environ.get("QA_RACK"):
    with bpy.data.libraries.load(os.environ["QA_RACK"], link=False) as (_src, _dst):
        _dst.objects = list(_src.objects)
    _M = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, -1.6), (0, 0, 0, 1)))
    _cup_dz = BAR_REST.y - (3.59 + (0.10 if V2_GEAR else 0.07))     # (the model's liner bottom + the bar's radius)
    _bench_rack = bool(os.environ.get("QA_BASE") and os.environ.get("QA_REST"))
    if _bench_rack:
        # (tests, 2026-12-07: the bench on a based rig: the rack in the set-up's own world (rack-local Roblox = (-x, z, y)
        #  of the model), the bench shown, the J-cups at the resting bar's height QA_REST)
        _M = Matrix(((-1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
        _cup_dz = float(os.environ["QA_REST"].split(",")[1]) - (3.59 + (0.10 if V2_GEAR else 0.07))
    for _o in _dst.objects:
        if _o is None or _o.type != "MESH" or (_o.name.startswith("Bench_") and not _bench_rack):
            continue
        coll.objects.link(_o)
        _mw = _o.matrix_basis.copy()        # (appended, not evaluated yet: matrix_world would read as the origin)
        if _o.name.startswith("JCup"):
            _mw = Matrix.Translation((0, 0, _cup_dz)) @ _mw
        _o.matrix_world = (TO_B.to_4x4() @ _M @ _mw) if _bench_rack else (rigs[BUILDS[0]].matrix_world @ TO_B @ _M @ _mw)


def place_bar(b, centre_b, shown, view):
    """centre_b: the bar's centre in Blender world; the bar runs along the rig's X."""
    shaft, plates, marks = bars[b]
    rot = rigs[b].matrix_world.to_3x3() @ Matrix.Rotation(math.radians(90), 3, "Y")
    for o in [shaft] + plates + marks:
        o.hide_render = not shown
    if BARBELL and b == BUILDS[0]:
        for o in [shaft] + plates + marks:
            o.hide_render = True
        for o in BARBELL["root"].children:
            o.hide_render = not shown
        if shown:
            BARBELL["root"].matrix_world = Matrix.Translation(centre_b) @ rigs[b].matrix_world.to_3x3().to_4x4()
        return
    if not shown:
        return
    shaft.matrix_world = Matrix.Translation(centre_b) @ rot.to_4x4()
    side = rigs[b].matrix_world.to_3x3() @ Vector((1, 0, 0))
    for i, s in enumerate((-1, 1)):
        plates[i].matrix_world = Matrix.Translation(centre_b + side * s * PLATE_X) @ rot.to_4x4()
        marks[i].matrix_world = Matrix.Translation(centre_b + side * s * 1.95) @ rot.to_4x4()
        plates[i].hide_render = view in ("side", "inside")   # (a plate would hide the shins from the side)
        marks[i].hide_render = view not in ("side", "inside") or bool(FOCUS)


# ---------------------------------------------------------------- posing and the joint frames
def frames_of(b, transforms):
    """Every part's frame (rig-local ROBLOX space) as gear_fit_03.pose_rig poses it: a rest point p of a part goes
    to world[part] @ (p - J[part])."""
    j = J[b]
    world = {"HumanoidRootNode": Matrix.Translation(j["HumanoidRootNode"])}
    for part in ["LowerTorso", "UpperTorso"] + [s + p for s in ("Left", "Right") for p in
                                                 ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot")]:
        par = PARENT[part]
        world[part] = world[par] @ Matrix.Translation(j[part] - j[par]) @ transforms.get(part, Matrix.Identity(4))
    return world


def at(b, world, part, rest_point):
    return world[part] @ (Vector(rest_point) - J[b][part])


def axis(world, part):
    return (world[part].to_3x3() @ Vector((0, -1, 0))).normalized()     # a limb's long axis (it hangs down at rest)


def to_blender(b, v):
    return rigs[b].matrix_world @ (TO_B @ Vector(v))


def to_roblox(b, v):
    return TO_B @ (rigs[b].matrix_world.inverted() @ Vector(v))


def hand_centre(b, world, side):
    return at(b, world, side + "Hand", J[b][side + "Hand"] + Vector((0, -0.125, 0)))


# Where a hand holds the bar: the "Grip" swap's hole (build_cartoon_hands_04.py hand space (0, -0.197, -0.40)) at each
# build's OWN hand size (build_cartoon_body_05.py), so a shared animation's per-build mismatch shows in hand_to_bar.
# QA_GRIP_POINT=0 measures from the hand's centre instead (the old fist).
HAND_SIZE = {"Skinny": 1.05, "SkinnyFat": 1.12, "Fit": 1.22, "Fat": 1.30, "Muscular": 1.50, "BigBuff": 1.58,
             "Champion": 1.9}   # (Champion: GeneratedBodies_02_Champ_specs.json, experimental 2026-12-04)
USE_GRIP_POINT = os.environ.get("QA_GRIP_POINT", "1") != "0"


# LIVE MUSCLE BODY (2026-12-06): QA_MUSCLE=1 (+ QA_ARMS = its arms level, QA_CLASS = its weight class) on a muscle body
# built by make_class_body.py: its resting hand is the fist, and the bar sits at the grip shape's bar point exactly as
# the game puts it (export_body_morph shapes: the shape grown k = 1 + 0.62 x arms about a point above the wrist, then
# the class size)
MUSCLE = os.environ.get("QA_MUSCLE") == "1"
if MUSCLE:
    import json as _json
    _HS = _json.load(open(r"D:/ClaudeScratch/anims_v2/handshapes.json"))
    # (QA_SHAPES_FILE: another shapes file, e.g. the hands before a change, for a "before" row)
    _SH = __import__("numpy").load(os.environ.get("QA_SHAPES_FILE") or r"D:/ClaudeScratch/keys_v3/shapes.npz")
    _ARMS = float(os.environ.get("QA_ARMS", "0"))
    _kg = int(os.environ.get("QA_CLASS", "59"))
    # (2026-12-07, THICKNESS BY CLASS, MuscleBody: the fist grows x1.20 on the lean 59 kg body, x1.62 on the big 120 kg
    #  one; QA_FIST_GROW=0.62 draws the old rule for a "before")
    _K = 1.0 + float(os.environ.get("QA_FIST_GROW") or 0.20 + 0.42 * max(0.0, min(1.0, (_kg - 59) / 61.0))) * _ARMS
    _GRP = os.environ.get("QA_GRIPS") or r"D:/ClaudeScratch/keys_v3/grips.npz"
    _GR = __import__("numpy").load(_GRP) if os.path.exists(_GRP) else None
    _kg = int(os.environ.get("QA_CLASS", "59"))
    _ch = (_kg / 59.0) ** 0.30                           # (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))
    _cw = (_kg / 59.0) ** 0.56
    if _kg < 59:                                        # (the 53 kg starter: one factor, MuscleBody.classSize)
        _ch = _cw = max(_kg, 53) / 59.0


if MUSCLE and os.environ.get("QA_GAME_HEAD", "1") == "1":
    # THE GAME'S HEAD DOES NOT GROW WITH THE WEIGHT CLASS (measured in a Studio play test 2026-12-10: the Head part is
    # 1.2 x 1.2 x 1.2 with HeadScale 1 on the 59, 83 and 120 kg bodies alike), but the preview bodies' stand-in head
    # does: 1.39 across at 83 kg, 1.62 at 120 kg. Against that head a 120 kg arm read 0.23 "inside the head" just
    # swinging in a walk. So the stand-in is drawn at the game's size here, standing on the same neck.
    # (QA_GAME_HEAD=0: the preview's own head, for a "before".)
    bpy.context.view_layer.update()
    for _o in [o for o in bpy.data.objects if o.name.endswith("_StandInHead") and o.type == "MESH"]:
        _mw = _o.matrix_world.copy()
        _pts = [_mw @ v.co for v in _o.data.vertices]
        _lo = [min(p[i] for p in _pts) for i in range(3)]
        _hi = [max(p[i] for p in _pts) for i in range(3)]
        # (either way: the 53 kg starter's stand-in is 1.08 across, SMALLER than the game's head, so hands that looked
        #  fine on it sank into the real head; found by the lifts session, 2026-12-10)
        _kh = 1.0 if _kg < 59 else (_kg / 59.0) ** 0.30        # (the game's head grows with the class, 2026-12-11)
        if abs((_hi[0] - _lo[0]) - 1.2 * _kh) > 0.02:
            _base = Vector(((_lo[0] + _hi[0]) / 2, (_lo[1] + _hi[1]) / 2, _lo[2]))
            _k = (1.2 * _kh / (_hi[0] - _lo[0]), 1.02 * _kh / (_hi[1] - _lo[1]), 1.2 * _kh / (_hi[2] - _lo[2]))
            _inv = _mw.inverted()
            for v, p in zip(_o.data.vertices, _pts):
                v.co = _inv @ (_base + Vector(((p[0] - _base[0]) * _k[0], (p[1] - _base[1]) * _k[1], (p[2] - _base[2]) * _k[2])))
            _o.data.update()
            print("[AnimQA] stand-in head drawn at the game's size: %s was %.2f across" % (_o.name, _hi[0] - _lo[0]))


def muscle_hole(side, shape):
    """The bar point of `shape` on `side`, rest pose, rig-local Roblox."""
    wr = _HS[side + "_0"]["wr"]                                    # (Roblox)
    hb = _SH["Shape_%s_%s_H" % (shape, side)]                       # (Blender, k = 1)
    if _GR is not None and ("Shape_%s_%s_H0" % (shape, side)) in _GR.files:
        # (2026-12-06: the grips fitted to the bar, build_muscle_grips_01.py: this body's blend of the four keys)
        a, c = max(0.0, min(1.0, _ARMS)), max(0.0, min(1.0, (_kg - 59) / 61.0))
        ww = ((1 - a) * (1 - c), a * (1 - c), (1 - a) * c, a * c)
        hb = sum(_GR["Shape_%s_%s_H%d" % (shape, side, i)] * ww[i] for i in range(4))
    h = Vector((-hb[0], hb[2], hb[1]))
    w = Vector(wr)
    p = w + (h - w) * _K
    # (2026-12-06: the hand grows evenly with the class about its wrist joint, MuscleBody.handScale)
    wj = Vector((-1.24188 if side == "Left" else 1.24188, 2.64485, 0.0))
    u = (_cw * _cw * _ch) ** (1.0 / 3.0)
    return Vector((wj.x * _cw, wj.y * _ch, wj.z * _cw)) + (p - wj) * u


def grip_at(b, world, side):
    if MUSCLE and ("Shape_%s_%s_H" % (GRIP_SHAPE, side)) in _SH.files:
        return at(b, world, side + "Hand", muscle_hole(side, GRIP_SHAPE))
    if not USE_GRIP_POINT:
        return hand_centre(b, world, side)
    size = HAND_SIZE.get(b, 1.22)
    d, h = 0.135 * size + 0.07, HOLE_DOWN.get(GRIP_SHAPE, 0.34) * size - 0.125   # (squat: palm heel; bench: low palm)
    local = Vector((d if side == "Left" else -d, -0.125 - h, 0))
    return at(b, world, side + "Hand", J[b][side + "Hand"] + local)


def bar_centre(b, world, t):
    """The bar's centre (rig-local Roblox) as the game draws it: in the hands while held, else resting."""
    if BAR_MODE == "none":
        return None
    if HELD and HELD[0] <= t < HELD[1]:
        return (grip_at(b, world, "Left") + grip_at(b, world, "Right")) / 2      # (the game: grip attachments, Phase 4)
    if QA_BASE and os.environ.get("QA_REST"):
        # (tests: the resting bar at a spot in the set-up's world, e.g. the bench J-cups, on a based rig)
        y, z, hrp = QA_BASE
        base_r = Matrix.Translation((0, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Translation((0, -hrp, 0))
        return base_r.inverted() @ Vector([float(v) for v in os.environ["QA_REST"].split(",")])
    return BAR_REST - Vector((0, 0, body_shift(b)))      # (the bar stays put when a body is shifted)


def gripping(b, world, side, bar):
    if bar is None:
        return False
    h = grip_at(b, world, side)
    return Vector((0, h.y - bar.y, h.z - bar.z)).length < 0.35


# ---------------------------------------------------------------- PER-BODY HAND CORRECTION (preview of the game's IK)
# A folder given as "<path>@ik" plays the animation, then moves each body's hands onto ITS OWN targets, as the game's
# per-build hand IK will (References/Character Animation Quality.md §3.3): the squat bar on that body's own upper back
# (its back depth) at a grip outside its own shoulders, and on the setup's J-cup bar the body stands its own back depth
# closer/further so the bar meets its back. The arm turns by the least that does it; the hand keeps its turn.
SQUAT_BACK = {"Skinny": 0.39, "SkinnyFat": 0.437, "Fat": 0.58, "Fit": 0.556, "Muscular": 0.621, "BigBuff": 0.72}
SQUAT_DELT = {"Skinny": 1.23, "SkinnyFat": 1.34, "Fat": 1.73, "Fit": 1.55, "Muscular": 1.85, "BigBuff": 2.03}
SQUAT_BAR_Y, SHARED_BACK = 4.30, 0.556
IK_ON = [False]
# (tests, default off) QA_IK_TUCK=<weight>: the @ik arms prefer the elbow tucked beside the body (see build_ik);
# QA_IK_TUCK_X / QA_IK_TUCK_BACK: how far out past the shoulder / behind it an elbow may go before that costs.
IK_TUCK = float(os.environ.get("QA_IK_TUCK", "0") or 0)
IK_TUCK_X = float(os.environ.get("QA_IK_TUCK_X", "0.1"))
IK_TUCK_BACK = float(os.environ.get("QA_IK_TUCK_BACK", "0.35"))
if os.environ.get("QA_IK_MEASURE") == "1":
    # (tests) other bodies than the live set (e.g. the generated muscle bodies): their outer delt and back depth are
    # measured from the loaded meshes instead of the tables above
    for _b in BUILDS:
        def _pts(name, _b=_b):
            o = bpy.data.objects["%s_%s" % (_b, name)]
            m = rigs[_b].matrix_world.inverted() @ o.matrix_world
            return [TO_B @ (m @ v.co) for v in o.data.vertices]
        _sy = J[_b]["LeftUpperArm"].y
        SQUAT_DELT[_b] = max(abs(p.x) for p in _pts("LeftUpperArm") if _sy - 0.7 < p.y < _sy + 0.4)
        SQUAT_BACK[_b] = max(p.z for p in _pts("UpperTorso") if abs(p.y - SQUAT_BAR_Y) < 0.15 and abs(p.x) < 0.6)
        print("[AnimQA] measured %s: outer delt %.2f, back %.2f" % (_b, SQUAT_DELT[_b], SQUAT_BACK[_b]), flush=True)


EXTRA_BACK = {}            # per body: how much further out the bar must sit, measured on the posed back (calibrate)


def bar_spot_z(b):
    return SQUAT_BACK.get(b, SHARED_BACK) + 0.08 + EXTRA_BACK.get(b, 0.0)


def body_shift(b):
    """Roblox +Z (backward) shift of the whole body so the setup's J-cup bar meets this body's back."""
    return ((SHARED_BACK + 0.08) - bar_spot_z(b)) if (IK_ON[0] and ANIM == "Setup_Squat") else 0.0


def _rot(ax, ay, az):
    return (Matrix.Rotation(math.radians(ax), 4, "X") @ Matrix.Rotation(math.radians(ay), 4, "Y")
            @ Matrix.Rotation(math.radians(az), 4, "Z"))


def build_ik(b, frames, t, force_held=False):
    if not (IK_ON[0] or force_held) or "Squat" not in ANIM or b not in SQUAT_BACK:
        return frames
    world = frames_of(b, frames)
    held = force_held or (HELD and HELD[0] <= t < HELD[1])
    size = HAND_SIZE.get(b, 1.22)
    d, h = 0.135 * size + 0.07, HOLE_DOWN.get(GRIP_SHAPE, 0.34) * size - 0.125   # (squat: palm heel; bench: low palm)
    out = dict(frames)
    for side, s in (("Left", -1), ("Right", 1)):
        gx = SQUAT_DELT[b] + (0.32 if b in ("Fat", "BigBuff", "Champion") else 0.12)   # (grip: a little outside the delts; wide only 105kg+ builds, user 2026-11-14)
        if held:
            goal = at(b, world, "UpperTorso", Vector((s * gx, SQUAT_BAR_Y, bar_spot_z(b))))
        else:
            goal = BAR_REST - Vector((0, 0, body_shift(b))) + Vector((s * gx, 0, 0))
        cur = grip_at(b, world, side)
        w = max(0.0, min(1.0, (0.7 - (cur - goal).length) / 0.3))          # (only once the hand is at the bar)
        if w <= 0:
            continue
        goal = cur.lerp(goal, w)
        rot = world[side + "Hand"].to_3x3()
        local = Vector((d if side == "Left" else -d, -0.125 - h, 0))
        sh0, el0 = out.get(side + "UpperArm", Matrix.Identity(4)), out.get(side + "LowerArm", Matrix.Identity(4))

        def apply(q, want_world=False):
            f = dict(out)
            f[side + "UpperArm"] = sh0 @ _rot(q[0], q[1], q[2])
            f[side + "LowerArm"] = el0 @ Matrix.Rotation(math.radians(q[3]), 4, "X")
            wf = frames_of(b, f)
            lower = wf[side + "LowerArm"].to_3x3()
            f[side + "Hand"] = (lower.transposed() @ rot).to_4x4()
            if want_world:
                return f, wf[side + "Hand"].to_translation() + rot @ local, wf
            return f, wf[side + "Hand"].to_translation() + rot @ local

        def cost(q):
            if IK_TUCK <= 0:
                _f, grip = apply(q)
                return 20.0 * (grip - goal).length + 0.002 * sum(abs(v) for v in q)
            # TUCKED ELBOWS (2026-12-04 test, user: the upper arms "aligned with the back", not out to the side and not
            # poking out behind): the elbow is pulled in toward the shoulder's line and kept from going far behind it;
            # turning the upper arm round its own length costs extra (no twisted, inside-out shoulder).
            _f, grip, wf = apply(q, True)
            ut = wf["UpperTorso"].inverted()
            e, s_ = ut @ wf[side + "LowerArm"].to_translation(), ut @ wf[side + "UpperArm"].to_translation()
            flare = max(0.0, abs(e.x) - abs(s_.x) - IK_TUCK_X)
            behind = max(0.0, (e.z - s_.z) - IK_TUCK_BACK)
            return (20.0 * (grip - goal).length + 0.002 * sum(abs(v) for v in q) + 0.02 * abs(q[1])
                    + IK_TUCK * (flare + behind))
        q, best = [0.0, 0.0, 0.0, 0.0], cost([0.0, 0.0, 0.0, 0.0])
        for step in ((32, 16) if IK_TUCK > 0 else ()) + (8, 4, 2, 1, 0.5, 0.25, 0.1):
            improved = True
            while improved:
                improved = False
                for i in range(4):
                    for dv in (step, -step):
                        r = list(q)
                        r[i] += dv
                        c = cost(r)
                        if c < best - 1e-7:
                            q, best, improved = r, c, True
        out = apply(q)[0]
    return out


GRIP_SHAPE = "Grip" if bpy.data.objects.get("%s_GripLeft" % BUILDS[0]) else "Fist"      # (the Grip swap once it exists)
if "Squat" in ANIM and bpy.data.objects.get("%s_SquatGripLeft" % BUILDS[0]) and os.environ.get("QA_OLD_SQUAT_HAND") != "1":
    GRIP_SHAPE = "SquatGrip"            # (the squat's thumbless palm-heel grip, 2026-11-14; QA_OLD_SQUAT_HAND=1: the Grip)
if "Bench" in ANIM and bpy.data.objects.get("%s_BenchGripLeft" % BUILDS[0]) and os.environ.get("BENCH_OLD_GRIP") != "1":
    GRIP_SHAPE = "BenchGrip"            # (the bench's full grip, bar low in the palm, 2026-11-30)
    if MUSCLE and os.environ.get("BENCH_SHAPE_V2", "Grip") != "BenchGrip":
        GRIP_SHAPE = "Grip"             # (the muscle bench holds the bar in the deadlift hand, user 2026-12-07)
if MUSCLE:
    # (user 2026-12-08: "make sure the hands and body are the same skin color": the muscle body's hand swaps are drawn
    #  in the body's own colour in the check pictures too, as its fists already are)
    _body = bpy.data.objects.get("%s_UpperTorso" % BUILDS[0])
    if _body is not None and _body.data.materials:
        for _o in bpy.data.objects:
            if (_o.type == "MESH" and _o.name.startswith(BUILDS[0] + "_") and _o.data.materials
                    and _o.data.materials[0] is not None and _o.data.materials[0].name == "CartoonSkin"):
                _o.data.materials.clear()
                _o.data.materials.append(_body.data.materials[0])
HOLE_DOWN = {"SquatGrip": 0.13, "BenchGrip": 0.205}     # (HandShapeConfig.HoleDown; the Grip and the fist: 0.34)


# QA_SHAPES="Right:Point:2.4:2.85;Left:Fist:0.2:1.0": the game's other hand swaps (HandShapeConfig) in those spans
SHAPE_SPANS = [(f.split(":")[0], f.split(":")[1], float(f.split(":")[2]), float(f.split(":")[3]))
               for f in os.environ.get("QA_SHAPES", "").split(";") if f]


def set_hands(b, fist, t=None):
    for side in ("Left", "Right"):
        shape = GRIP_SHAPE if fist[side] else None
        for sd, sh, t0, t1 in SHAPE_SPANS:
            if sd == side and t is not None and t0 <= t < t1:
                shape = sh
        if MUSCLE and shape is None:
            shape = "Fist"                    # (the muscle body's own hand is its fist)
        if shape == "Open":
            # (QA_SHAPES "Open": the body's own open hand, which the game shows when no swap is on. Without this the
            #  own hand was hidden and nothing drawn in its place: arms with no hands, user 2026-12-10)
            shape = None
        bpy.data.objects["%s_%sHand" % (b, side)].hide_render = shape is not None
        for s in ("Fist", "Grip", "SquatGrip", "BenchGrip", "Point", "ThumbsUp"):
            o = bpy.data.objects.get("%s_%s%s" % (b, s, side))
            if o:
                o.hide_render = s != shape


def visible_hand(b, side):
    for s in ("SquatGrip", "Grip", "Fist", "Point", "ThumbsUp"):
        o = bpy.data.objects.get("%s_%s%s" % (b, s, side))
        if o and not o.hide_render:
            return o
    return bpy.data.objects["%s_%sHand" % (b, side)]


# ---------------------------------------------------------------- mesh tests
def surface(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    verts, polys = [], []
    for o in objs:
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        base = len(verts)
        verts += [o.matrix_world @ v.co for v in me.vertices]
        polys += [tuple(base + i for i in p.vertices) for p in me.polygons]
        ev.to_mesh_clear()
    return BVHTree.FromPolygons(verts, polys) if polys else None, verts


def deepest(points, tree, reach=0.6):
    """How deep the deepest of these points sits under the tree's surface (its outward normals; parts are open at the
    joint cuts, so only points within reach of the surface count)."""
    worst = 0.0
    if tree is None:
        return worst
    for p in points:
        loc, nrm, _i, d = tree.find_nearest(p, reach)
        if loc is not None and (p - loc).dot(nrm) < 0:
            worst = max(worst, d)
    return worst


RAY_DIRS = [Vector(d).normalized() for d in ((0.31, 0.93, 0.19), (-0.27, -0.35, 0.9), (0.12, -0.95, -0.29))]


def inside_depth(points, tree, skip=None):
    """The deepest of `points` INSIDE the closed-ish surface `tree` (ray parity, majority of three directions: robust
    next to thin parts, unlike a nearest-normal test), as its distance to the surface. skip(p) -> True ignores a point."""
    worst = 0.0
    if tree is None:
        return worst
    # (MUSCLE BODY, 2026-12-10: `tree` may be a LIST, one tree a body piece. Its pieces are separate closed shells
    #  that overlap, with closing faces inside one another, so counting ray hits through all of them at once called a
    #  point "inside" that hung in clear air: a fist in front of the thighs of the 59 kg body read 0.64, then 0.40
    #  deep, more than any limb of that body is thick. Counted one closed piece at a time the test is exact.)
    trees = [t for t in tree if t is not None] if isinstance(tree, list) else [tree]
    for p in points:
        if skip and skip(p):
            continue
        for tr in trees:
            votes = 0
            for d in RAY_DIRS:
                o, n = p, 0
                for _ in range(24):
                    hit = tr.ray_cast(o, d, 20.0)
                    if hit[0] is None:
                        break
                    n += 1
                    o = hit[0] + d * 1e-4
                votes += n % 2
            if votes >= 2:
                loc, _n, _i, dist = tr.find_nearest(p, 2.0)
                if loc is not None:
                    worst = max(worst, dist)
    return worst


def part(b, name):
    return bpy.data.objects["%s_%s" % (b, name)]


def arm_in_outfit(b, world):
    """How far a forearm or hand sinks into the worn outfit over the torso and thighs (tee, singlet, belt): at each arm
    point near the body, the outfit's outermost surface along the body's normal there, less how far the point is out
    from the skin. 0 when nothing is worn there or the arm stays outside it (rule 17, 2026-11-16)."""
    if not outfit[b]:
        return 0.0
    body_t, _v = surface([part(b, n) for n in OUTFIT_BODY_PARTS])
    out_t, _w = surface(outfit[b])
    if os.environ.get("QA_OUTFIT_DEBUG") == "place":
        print("[AnimQA] place %s: torso x %.2f..%.2f, outfit x %.2f..%.2f" % (
            b, min(v.x for v in _v), max(v.x for v in _v), min(v.x for v in _w), max(v.x for v in _w)))
        for _o in outfit[b]:
            _t2, _ww = surface([_o])
            print("[AnimQA] piece %s %s x %.2f..%.2f parent %s pinv %s" % (b, _o.name, min(v.x for v in _ww),
                  max(v.x for v in _ww), _o.parent.name if _o.parent else None,
                  tuple(round(x, 2) for x in _o.matrix_parent_inverse.translation)))
    worst = 0.0
    names = ["UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
             "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftFoot", "RightFoot"]
    head = bpy.data.objects.get(b + "_StandInHead")
    for side in ("Left", "Right"):
        # inside or outside the skin: ray parity against the whole body less this forearm (as arm_in_body: the parts
        # are open at their joint cuts, so the nearest face's normal lied next to the shoulders, 2026-11-16)
        rest_t, _r = surface([part(b, n) for n in names if n != side + "LowerArm"] + ([head] if head else []))
        _t, pts = surface([part(b, side + "LowerArm"), visible_hand(b, side)])
        elbow = to_blender(b, at(b, world, side + "LowerArm", J[b][side + "LowerArm"]))
        for p in pts[::2]:
            # the hand and the forearm's half by it: where hands phase through the clothes (the elbow tucked against
            # a big build's side is arm_in_body's, and from the armpit the ray found the SLEEVE as "the layer")
            if (p - elbow).length < OUTFIT_FROM_ELBOW:
                continue
            loc, nrm, _i, d = body_t.find_nearest(p, 0.6)
            if loc is None:
                continue
            depth = inside_depth([p], rest_t)
            if depth > 0 and d > depth + 0.05:
                continue        # (inside an arm or a leg, not the torso: arm_in_body's, e.g. the squat grip's hand)
            out_from_skin = -depth if depth > 0 else d
            # the outfit's layers stacked on the skin there: the first within OUTFIT_FIRST of the skin, each next one
            # within OUTFIT_GAP of the last (the tee, the singlet over it, the belt over that), nothing further out
            layer, q = 0.0, loc + nrm * 0.002
            for _ in range(8):
                hit = out_t.ray_cast(q, nrm, OUTFIT_FIRST if layer == 0.0 else OUTFIT_GAP)
                if hit[0] is None:
                    break
                layer = (hit[0] - loc).dot(nrm)
                q = hit[0] + nrm * 1e-4
                if layer > OUTFIT_MAX:
                    break
            if layer > 0 and layer - out_from_skin > worst:
                worst = layer - out_from_skin
                if os.environ.get("QA_OUTFIT_DEBUG"):
                    print("[AnimQA] outfit worst %s %s %.3f: layer %.3f, out from skin %.3f, elbow %.2f, point %s" % (
                        b, side, worst, layer, out_from_skin, (p - elbow).length, tuple(round(c, 2) for c in p)))
    return worst


def mesh_numbers(b, world, bar_r):
    body = [part(b, n) for n in ("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
                                 "RightLowerLeg")]
    head = bpy.data.objects.get(b + "_StandInHead")
    torso_head, _v = surface(body[:2] + ([head] if head else []))
    legs_t, _l = surface(body[2:])
    out = {}
    worst = 0.0
    names = ["UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg",
             "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftFoot", "RightFoot"]
    for side in ("Left", "Right"):
        other = "Right" if side == "Left" else "Left"
        rest = [part(b, n) for n in names if n != side + "LowerArm"] + [visible_hand(b, other)] + ([head] if head else [])
        tree, _r = surface(rest)
        if MUSCLE:
            tree = [surface([o])[0] for o in rest]         # (one closed piece at a time: inside_depth)
        _t, pts = surface([part(b, side + "LowerArm"), visible_hand(b, side)])
        elbow = to_blender(b, at(b, world, side + "LowerArm", J[b][side + "LowerArm"]))
        fold = 0.45
        if MUSCLE:
            # (2026-12-08) the elbow fold on the muscle body: its forearm ends in a ball that sits INSIDE the upper arm's
            # end by design (export_body_morph elbow_cap), and any two thick limbs overlap within about one limb radius
            # of their joint when it bends. 0.45 is the cartoon arm's radius; a 120 kg every-stat-max forearm is 0.83
            # thick there, so even standing with straight arms it read 0.46-0.70 "inside the body". The skipped zone
            # is this body's own forearm radius at the elbow (+10%), never less than 0.45; beyond it everything counts.
            wrist = to_blender(b, at(b, world, side + "Hand", J[b][side + "Hand"]))
            ax = wrist - elbow
            length = ax.length
            if length > 1e-6:
                ax = ax / length
                _fa, fpts = surface([part(b, side + "LowerArm")])
                near = [(q - elbow) - ax * (q - elbow).dot(ax) for q in fpts if abs((q - elbow).dot(ax)) <= 0.1 * length]
                if near:
                    fold = max(fold, 1.1 * max(v.length for v in near))
        worst = max(worst, inside_depth(pts[::2], tree, lambda q, e=elbow, f=fold: (q - e).length < f))   # (elbow fold)
    out["arm_in_body"] = worst
    out["arm_in_outfit"] = arm_in_outfit(b, world)
    up = 0.0
    for side in ("Left", "Right"):
        sh = to_blender(b, at(b, world, side + "UpperArm", J[b][side + "UpperArm"]))
        _t, pts = surface([part(b, side + "UpperArm")])
        far = [p for p in pts if (p - sh).length > 0.75]
        top, _x = surface([head] if head else [])
        up = max(up, deepest(far, top))
    out["upper_in_head"] = up
    if bar_r is not None:
        whole, _w = surface(body + [part(b, s + n) for s in ("Left", "Right") for n in ("UpperArm", "LowerArm", "Foot")])
        side = rigs[b].matrix_world.to_3x3() @ Vector((1, 0, 0))
        c = to_blender(b, bar_r)
        shaft = [c + side * (x / 20.0) for x in range(-36, 37)]
        out["bar_in_body"] = deepest(shaft, whole, 0.4)
        if os.environ.get("QA_BAR_GAP") == "1":
            # (bench) the bar's surface to the nearest skin over the chest, so the game's push-out (barSpot: 0.07 of
            # fabric over the chest's front) can be judged: printed, not limited
            torso, _tt = surface([part(b, "UpperTorso"), part(b, "LowerTorso")])
            gap = min(torso.find_nearest(p)[3] for p in shaft[24:49]) - (0.10 if V2_GEAR else 0.07)   # (the bar's radius)
            print("[GAP] %s bar surface to chest skin %.3f" % (b, gap))
            # (deadlift, 2026-12-07) the bar's surface against the legs and hips at this bar height: + = clear of them,
            # - = that deep inside (the bar must slide up the shins and thighs, never through them); printed only
            legs, _lt = surface([part(b, n) for n in ("LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
                                                      "RightLowerLeg")])
            clear = 9.0
            for p_ in shaft:
                loc, nrm, _i, d = legs.find_nearest(p_, 1.5)
                if loc is not None:
                    clear = min(clear, d if (p_ - loc).dot(nrm) >= 0 else -d)
            print("[LEGGAP] %s bar height %.3f clearance %.3f" % (b, c.z, clear - (0.10 if V2_GEAR else 0.07)))
    else:
        out["bar_in_body"] = 0.0
    _f, fv = surface([part(b, "LeftFoot"), part(b, "RightFoot")])
    out["foot_floor"] = max(0.0, -min(v.z for v in fv))
    return out


def angle_of(m):
    return math.degrees(m.to_quaternion().angle)


def mechanics(b, world, bar_r):
    j = J[b]
    p = lambda name: at(b, world, name, j[name])
    mid = lambda a, c: (a + c) / 2
    ankle, knee, hip = mid(p("LeftFoot"), p("RightFoot")), mid(p("LeftLowerLeg"), p("RightLowerLeg")), \
        mid(p("LeftUpperLeg"), p("RightUpperLeg"))
    shoulder = mid(p("LeftUpperArm"), p("RightUpperArm"))
    fwd = Vector((0, 0, -1))                  # the body faces -Z (Roblox)
    out = {"shin_lean": (knee - ankle).dot(fwd), "hip_above_knee": hip.y - knee.y,
           "back": math.degrees(math.atan2((shoulder - hip).dot(fwd), (shoulder - hip).y))}
    arm = 0.0
    elbows = []
    for side in ("Left", "Right"):
        ua, la = axis(world, side + "UpperArm"), axis(world, side + "LowerArm")
        elbows.append(math.degrees(ua.angle(la)))
        arm += math.degrees(math.atan2(-((ua + la).dot(fwd)), -(ua + la).y)) / 2
    out["elbow"] = max(elbows)
    out["arm_from_vertical"] = arm
    # (user 2026-11-14: "elbows are going a unrealistic, bad way ... physically impossible to go backwards")
    back = (world["UpperTorso"].to_3x3() @ Vector((0, 0, 1))).normalized()     # the chest's back (it faces -Z)
    eb, ebr, hyper = 0.0, 0.0, 0.0
    up_dir = (world["UpperTorso"].to_3x3() @ Vector((0, 1, 0))).normalized()
    for side in ("Left", "Right"):
        sh, el = p(side + "UpperArm"), p(side + "LowerArm")
        wr = p(side + "Hand")
        eb = max(eb, (el - sh).dot(back))
        if (wr - sh).dot(up_dir) > 0.3:          # hand raised above the shoulder (on the head, a fist up, ...)
            ebr = max(ebr, (el - sh).dot(back))
        u, v = (el - sh).normalized(), (wr - el).normalized()
        if math.degrees(u.angle(v)) > 25.0:
            front = (world[side + "UpperArm"].to_3x3() @ Vector((0, 0, -1))).normalized()   # the biceps side
            bend = (v - u * v.dot(u)).normalized()
            hyper = max(hyper, math.degrees(math.asin(max(0.0, min(1.0, -bend.dot(front))))))
    out["elbow_back"] = eb             # elbow behind the shoulder, along the chest's back (studs)
    out["elbow_back_raised"] = ebr     # the same while that hand is raised above the shoulder
    out["elbow_hyper"] = hyper         # the forearm bending toward the BACK of the upper arm (degrees; 0 = fine)
    if bar_r is not None:
        top = mid(at(b, world, "LeftUpperArm", j["LeftUpperArm"] + Vector((-0.5, 0, 0))),
                  at(b, world, "RightUpperArm", j["RightUpperArm"] + Vector((0.5, 0, 0))))
        out["shoulder_ahead_of_bar"] = (top - bar_r).dot(fwd)
        out["bar_ahead_of_midfoot"] = (bar_r - ankle).dot(fwd) - FOOT_MID[b]
    return out


# the midfoot (half way from heel to toe) relative to the ankle joint, from each build's foot at rest
FOOT_MID = {}
for b in BUILDS:
    G["rest_rig"](rigs[b])
    _f, fv = surface([part(b, "LeftFoot")])
    zs = [to_roblox(b, v).z for v in fv]
    FOOT_MID[b] = -((min(zs) + max(zs)) / 2 - J[b]["LeftFoot"].z)      # + = ahead of the ankle


def centre_ahead(b):
    pts = []
    for n in ("UpperTorso", "LowerTorso") + tuple(s + q for s in ("Left", "Right") for q in
                                                  ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot")):
        _t, v = surface([part(b, n)])
        pts += v
    head = bpy.data.objects.get(b + "_StandInHead")
    c = sum((to_roblox(b, v) for v in pts), Vector()) / len(pts)
    return c


# ---------------------------------------------------------------- pictures
sc = bpy.context.scene
try:
    sc.render.engine = "BLENDER_WORKBENCH"
except TypeError as e:
    print("engine", e)
sh = sc.display.shading
sh.light, sh.color_type, sh.show_backface_culling, sh.show_cavity = "STUDIO", "MATERIAL", True, True
sh.cavity_type = "WORLD"
sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.6, 1.0
sh.background_type = "VIEWPORT"
sh.background_color = (0.16, 0.17, 0.2)
sc.render.image_settings.file_format = "PNG"
cd = bpy.data.cameras.new("AnimQACam")
cd.type = "ORTHO"
cd.clip_end = 300
cam = bpy.data.objects.new("AnimQACam", cd)
coll.objects.link(cam)
sc.camera = cam
label_curve = bpy.data.curves.new("AnimQALabel", "FONT")
label = bpy.data.objects.new("AnimQALabel", label_curve)
label_curve.size = 0.4
label.data.materials.append(material("AnimQALabelMat", (0.95, 0.95, 0.9, 1)))
coll.objects.link(label)
label.parent = cam
TILE = (900, 470)
# (optional, a single build framed whole: QA_TILE=600,800 QA_VIEW_SCALE=4.5 QA_VIEW_Z=2.9; defaults unchanged)
if os.environ.get("QA_TILE"):
    TILE = tuple(int(v) for v in os.environ["QA_TILE"].split(","))
# CLOSE-UP: QA_FOCUS=Left|Right frames that hand of the FIRST build (QA_BUILDS=Muscular for one build), QA_FOCUS_SCALE
# the picture's width in studs (default 1.4); extra views "top" and "below" for grips
FOCUS = os.environ.get("QA_FOCUS", "")
FOCUS_AT = []
if FOCUS:
    TILE = (640, 640)
GAP = 8.5 if GAME_BAR else 5.3        # (bench: the full-length bar, each figure clear of its neighbours' plates)
VIEW = {  # direction from the target to the camera (Blender: the lifters face -Y), how builds are spread
    "front": ((0.0, -1.0, 0.16), "x"), "back": ((0.0, 1.0, 0.22), "x"),
    "threequarter": ((-0.75, -1.0, 0.3), "x"), "side": ((-1.0, 0.0, 0.06), "y"),
    "inside": ((1.0, 0.0, 0.06), "y"), "top": ((0.05, -0.3, 1.0), "x"), "below": ((0.05, -0.4, -1.0), "x")}


# (tests, 2026-12-07) QA_BASE="y,z,hrp_y": the bench's lying base as the game places the root part (setup_animations
# FINAL["Bench"] = T(0, y, z) @ rx(90)); the rig's rest root part stands at hrp_y. Default: standing, unchanged.
QA_BASE = [float(v) for v in os.environ["QA_BASE"].split(",")] if os.environ.get("QA_BASE") else None


def place(view):
    spread = VIEW[view][1]
    base = Matrix.Identity(4)
    if QA_BASE:
        y, z, hrp = QA_BASE
        tb = TO_B.to_4x4()
        base_r = Matrix.Translation((0, y, z)) @ Matrix.Rotation(math.radians(90), 4, "X") @ Matrix.Translation((0, -hrp, 0))
        base = tb @ base_r @ tb.inverted()
    for i, b in enumerate(BUILDS):
        rigs[b].matrix_world = Matrix.Translation(Vector((i * GAP, 0, 0) if spread == "x" else (0, -i * GAP * 1.05, 0))
                                                  + TO_B.to_3x3() @ Vector((0, 0, body_shift(b)))) @ base


def shoot(path, text, view):
    direction, spread = VIEW[view]
    if os.environ.get("QA_VIEW_DIR"):          # (tests: any camera direction, "x,y,z" from the target, Blender)
        direction = tuple(float(v) for v in os.environ["QA_VIEW_DIR"].split(","))
    n = len(BUILDS) - 1
    target = Vector((n * GAP / 2, 0, 2.3)) if spread == "x" else Vector((0, -n * GAP * 1.05 / 2 - 0.7, 2.3))
    scale = n * GAP + 5.4
    if os.environ.get("QA_VIEW_SCALE"):
        scale = float(os.environ["QA_VIEW_SCALE"])
        target.z = float(os.environ.get("QA_VIEW_Z", "2.9"))
        target.x = float(os.environ.get("QA_VIEW_X", str(target.x)))
        target.y = float(os.environ.get("QA_VIEW_Y", str(target.y)))
    floor.hide_render = view == "below"
    if FOCUS_AT:                                   # (close-up: QA_FOCUS)
        target, scale = FOCUS_AT[0], float(os.environ.get("QA_FOCUS_SCALE", "1.4"))
    cd.ortho_scale = scale
    sc.render.resolution_x, sc.render.resolution_y = TILE
    cam.location = target + Vector(direction).normalized() * 60
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    label_curve.body = text
    label_curve.size = 0.4 if not FOCUS_AT else scale * 0.035
    label.location = (-scale / 2 + scale * 0.015, scale * TILE[1] / TILE[0] / 2 - label_curve.size * 1.35, -5)
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    return path


def pose_all(folder, t, view):
    IK_ON[0] = folder.endswith("@ik")
    G["ANIMS"] = folder[:-3] if IK_ON[0] else folder
    G["_ANIM_CACHE"].clear()
    frames0 = G["anim_at"](ANIM, t)
    place(view)
    for b in BUILDS:
        frames = build_ik(b, frames0, t)
        G["pose_rig"](rigs[b], frames)
        world = frames_of(b, frames)
        bar = bar_centre(b, world, t)
        if os.environ.get("QA_SEQ_GRIPS") == "1" and bar is not None:     # (tests: where each hand holds the bar)
            _gl, _gr = grip_at(b, world, "Left"), grip_at(b, world, "Right")
            print("GRIPS %s t %.3f L %s R %s bar %s" % (ANIM, t, tuple(round(v, 3) for v in _gl),
                                                         tuple(round(v, 3) for v in _gr), tuple(round(v, 3) for v in bar)))
        set_hands(b, {s: gripping(b, world, s, bar) for s in ("Left", "Right")}, t)
        place_bar(b, to_blender(b, bar) if bar is not None else None, bar is not None, view)
        if FOCUS and b == BUILDS[0]:
            FOCUS_AT[:] = [to_blender(b, grip_at(b, world, FOCUS))]
    bpy.context.view_layer.update()


# ---------------------------------------------------------------- the numbers over every keyframe
MESH_EVERY = max(1, int(os.environ.get("QA_MESH_EVERY", "1")))


def all_numbers(folder):
    IK_ON[0] = folder.endswith("@ik")
    G["ANIMS"] = folder[:-3] if IK_ON[0] else folder
    G["_ANIM_CACHE"].clear()
    keys = G["read_anim"](ANIM)
    place("front")
    rows = []
    prev = {}
    mesh_was = {}
    for t, frames0 in keys:
        row = {"t": t}
        for b in BUILDS:
            frames = build_ik(b, frames0, t)
            G["pose_rig"](rigs[b], frames)
            world = frames_of(b, frames)
            bar = bar_centre(b, world, t)
            fist = {s: gripping(b, world, s, bar) for s in ("Left", "Right")}
            set_hands(b, fist, t)
            bpy.context.view_layer.update()
            # (QA_MESH_EVERY=3, for checking hundreds of files: how deep anything is in the body is measured on every third
            #  keyframe only, the rest of the numbers on every one; the default measures every keyframe)
            if len(rows) % MESH_EVERY == 0 or b not in mesh_was:
                mesh_was[b] = mesh_numbers(b, world, bar)
            n = dict(mesh_was[b])
            n.update(mechanics(b, world, bar))
            n["hand_to_bar"] = max([Vector((0, (grip_at(b, world, s) - bar).y, (grip_at(b, world, s) - bar).z)).length
                                    for s in ("Left", "Right") if fist[s]] or [0.0])
            c = centre_ahead(b)
            ankle = (at(b, world, "LeftFoot", J[b]["LeftFoot"]) + at(b, world, "RightFoot", J[b]["RightFoot"])) / 2
            n["centre_ahead_of_midfoot"] = -(c.z - ankle.z) - FOOT_MID[b]
            slide, pop = 0.0, 0.0
            if b in prev:
                pt, pw, pf = prev[b]
                for s in ("Left", "Right"):
                    a0, a1 = at(b, pw, s + "Foot", J[b][s + "Foot"]), at(b, world, s + "Foot", J[b][s + "Foot"])
                    if a0.y < 0.3 and a1.y < 0.3:
                        slide = max(slide, Vector((a1.x - a0.x, 0, a1.z - a0.z)).length)
                dt = max(1e-3, t - pt)
                for k, m in frames.items():
                    if k in pf:
                        turn = math.degrees((pf[k].to_quaternion().rotation_difference(m.to_quaternion())).angle)
                        pop = max(pop, min(turn, 360.0 - turn) / dt)      # (q and -q are the same turn)
            n["foot_slide"], n["pop"] = slide, pop
            prev[b] = (t, world, frames)
            row[b] = n
        rows.append(row)
    return rows


def calibrate_squat_backs(folder):
    """Per body: push the squat bar out from the back until it no longer sinks into the POSED back (raised arms bunch
    the delts and traps up past the rest-pose depth). Uses Station_Squat standing from `folder`."""
    G["ANIMS"] = folder
    G["_ANIM_CACHE"].clear()
    if not os.path.exists(os.path.join(folder, "Station_Squat.rbxmx")):
        return
    frames0 = G["anim_at"]("Station_Squat", 0.0)
    place("front")
    for b in BUILDS:
        EXTRA_BACK[b] = 0.0
        for _ in range(4):
            fr = build_ik(b, frames0, 0.0, force_held=True)
            G["pose_rig"](rigs[b], fr)
            bpy.context.view_layer.update()
            world = frames_of(b, fr)
            bar = to_blender(b, (grip_at(b, world, "Left") + grip_at(b, world, "Right")) / 2)
            body = [part(b, n) for n in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm")]
            tree, _v = surface(body)
            side = rigs[b].matrix_world.to_3x3() @ Vector((1, 0, 0))
            shaft = [bar + side * (x / 20.0) for x in range(-30, 31)]
            sunk = deepest(shaft, tree, 0.4)
            if sunk < 0.01:
                break
            EXTRA_BACK[b] += sunk + 0.005
        print("[AnimQA] squat bar depth", b, "back %.3f + bar 0.08 + posed %.3f = %.3f" % (
            SQUAT_BACK[b], EXTRA_BACK[b], bar_spot_z(b)))


if "Squat" in ANIM and any(f.endswith("@ik") for _t, f in FOLDERS):
    calibrate_squat_backs(next(f for _t, f in FOLDERS if f.endswith("@ik"))[:-3])


# Hard limits (a FAIL is fixed, never explained away; user 2026-11-14 after an arm-in-chest slap and backward elbows).
# QA_FAIL_LIMITS="arm_in_body=0.2" overrides one for a move with real, wanted contact (say why in the move's notes).
# Calibrated 2026-11-14 on approved moves: arms hanging put the elbows ~0.55 behind the shoulders (normal); the approved
# entrance ChestSlap reaches pop 1250 and arm_in_body 0.20-0.25 on the big builds (their per-build fit = game IK, §3.3).
# arm_in_body: 0.15 on the first (slimmest) build, BIG_BUILD_ARM on the others.
FAIL_LIMITS = {"arm_in_body": 0.15, "upper_in_head": 0.12, "elbow_back": 0.75, "elbow_back_raised": 0.4,
               "elbow_hyper": 10.0, "foot_slide": 0.1,
               "pop": 1300.0, "arm_in_outfit": 0.03}   # (arm_in_outfit: a palm may rest ON the outfit, not sink in)
BIG_BUILD_ARM = 0.26        # (the approved entrance ChestSlap sits at 0.25 on Muscular)
# Two documented exceptions (2026-11-15), applied by the animation's name:
#  - a squat bar on the back: the APPROVED hold is "elbows back and down" (squat-hold-rules): 0.80-0.89 behind on the
#    builds, so elbow_back allows 0.95 in any squat animation (raised elbows still use elbow_back_raised);
#  - an in-place walk cycle (Entrance_Walk_*): the game moves the body and the stance foot slides back under it BY
#    DESIGN at the walk's speed, so foot_slide is not judged there.
if "Squat" in ANIM:
    FAIL_LIMITS["elbow_back"] = 0.95
    # The same APPROVED hold and duck-under on the biggest builds (user 2026-11-16, "Keep it as approved"): BigBuff's
    # elbows 0.96 back in the hold, its wrist rising past the shoulder in the duck (elbow_back_raised 0.61, the same
    # elbows-back hold counted only because that wrist rises), and the forearm folding into its OWN thick upper arm at
    # the duck's tightest moment (arm_in_body Muscular 0.27, BigBuff 0.31). Not to be "fixed" by changing the hold.
    FAIL_LIMITS["elbow_back"] = 0.97
    FAIL_LIMITS["elbow_back_raised"] = 0.62
    BIG_BUILD_ARM = 0.32
if ANIM.startswith("Entrance_Walk_"):
    FAIL_LIMITS["foot_slide"] = 99.0
# (2026-11-30) lying on the bench, "behind the shoulder along the chest's back" is DOWN toward the floor: at the touch a
# bencher's tucked elbows hang below the torso, and with the wrist straight and the bar in the fingers (the user's
# rules that day) they hang ~0.85 there on the biggest builds. Allowed to 0.95 in bench animations.
if "Bench" in ANIM:
    FAIL_LIMITS["elbow_back"] = 0.95
for _f in os.environ.get("QA_FAIL_LIMITS", "").split(";"):
    if "=" in _f:
        FAIL_LIMITS[_f.split("=")[0].strip()] = float(_f.split("=")[1])
KEYS = ["arm_in_body", "arm_in_outfit", "upper_in_head", "bar_in_body", "hand_to_bar", "elbow", "elbow_back", "elbow_back_raised", "elbow_hyper",
        "foot_floor", "foot_slide", "pop",
        "shin_lean", "hip_above_knee", "back", "arm_from_vertical", "shoulder_ahead_of_bar", "bar_ahead_of_midfoot",
        "centre_ahead_of_midfoot"]
report = ["# %s quality numbers (anim_qa.py, %s)\n" % (ANIM, ", ".join(BUILDS)),
          "Studs and degrees. Every keyframe was measured; the moments below are the pictured ones, then the worst "
          "over the whole animation. Numbers flag problems; only the pictures say whether it looks right.\n"]
# SEQUENCE (2026-12-06, tests): QA_SEQUENCE="<clip>@<held from>-<held to>@<from>-<to>;..." renders the clips one after
# another (same folder, the first view of QA_VIEWS) as numbered frames in <out>/seq at QA_SEQ_FPS, then stops: a whole
# lift as a video (the user: walk up, grip, under the bar, unrack, step out, squat, walk back, rack).
if os.environ.get("QA_SEQUENCE"):
    _fps = float(os.environ.get("QA_SEQ_FPS", "12"))
    _seq = os.path.join(OUT, "seq")
    os.makedirs(_seq, exist_ok=True)
    _n = 0
    for _clip in os.environ["QA_SEQUENCE"].split(";"):
        _name, _held, _span = _clip.split("@")
        ANIM = _name
        HELD = tuple(float(v) for v in _held.split("-"))
        _t0, _t1 = (float(v) for v in _span.split("-"))
        _t = _t0
        while _t <= _t1 + 1e-6:
            pose_all(FOLDERS[0][1], _t, VIEWS[0])
            if os.environ.get("QA_SEQ_GRIPS") == "1":
                _n += 1
                _t += 1.0 / _fps
                continue
            shoot(os.path.join(_seq, "frame_%04d.png" % _n), "%s  t %.2f" % (_name, _t), VIEWS[0])
            _n += 1
            _t += 1.0 / _fps
    for b in BUILDS:
        G["rest_rig"](rigs[b])
    print("[AnimQA] SEQUENCE %d frames -> %s" % (_n, _seq))
    raise SystemExit(0)
moments = None
for tag, folder in FOLDERS:
    rows = all_numbers(folder)
    if moments is None:
        spec = os.environ.get("QA_TIMES", "")
        if spec:
            moments = [(float(s.split(":")[0]), s.split(":", 1)[1] if ":" in s else "") for s in spec.split(",")]
        else:
            ts = [r["t"] for r in rows]
            moments = [(ts[0], "start"), (ts[len(ts) // 2], "middle"), (G["extreme_time"](ANIM), "hardest"), (ts[-1], "end")]
    report.append("\n## %s (%s)\n" % (tag, folder))
    for t, note in moments:
        r = min(rows, key=lambda x: abs(x["t"] - t))
        report.append("\n**t %.2f %s**\n\n| | %s |\n|---|%s\n" % (r["t"], note, " | ".join(KEYS), "---|" * len(KEYS)))
        for b in BUILDS:
            report.append("| %s | %s |\n" % (b, " | ".join("%.2f" % r[b].get(k, float("nan")) if k in r[b] else "-" for k in KEYS)))
    report.append("\n**worst over the animation**\n\n| | arm_in_body | arm_in_outfit | upper_in_head | bar_in_body | hand_to_bar | "
                  "foot_floor | foot_slide | pop (deg/s) | elbow_back | elbow_back_raised | elbow_hyper |\n"
                  "|---|---|---|---|---|---|---|---|---|---|---|---|\n")
    fails = []
    for bi, b in enumerate(BUILDS):
        w = {k: max(rows, key=lambda r: r[b].get(k, 0.0)) for k in ("arm_in_body", "arm_in_outfit", "upper_in_head", "bar_in_body",
                                                                   "hand_to_bar", "foot_floor", "foot_slide", "pop",
                                                                   "elbow_back", "elbow_back_raised", "elbow_hyper")}
        report.append("| %s | %s |\n" % (b, " | ".join("%.2f (t %.2f)" % (w[k][b].get(k, 0.0), w[k]["t"]) for k in w)))
        for k, limit in FAIL_LIMITS.items():
            if k == "arm_in_body" and bi > 0:
                limit = max(limit, BIG_BUILD_ARM)
            if k in w and w[k][b].get(k, 0.0) > limit:
                fails.append("%s %s %.2f at t %.2f (limit %.2f)" % (b, k, w[k][b][k], w[k]["t"], limit))
    report.append("\n**%s**\n" % ("FAIL: " + "; ".join(fails) if fails else "PASS (limits)"))
    print("[AnimQA] " + ("FAIL " + " | ".join(fails) if fails else "PASS (limits)"))
open(os.path.join(OUT, ANIM + "_qa.md"), "w", encoding="utf-8").write("".join(report))
print("".join(report))

# ---------------------------------------------------------------- the pictures: one sheet per moment
for t, note in moments:
    tiles = []
    for tag, folder in FOLDERS:
        for view in VIEWS:
            pose_all(folder, t, view)
            text = "%s  -  %s  t %.2f %s  -  %s view" % (
                tag.upper(), ANIM, t, note, view)
            tiles.append(shoot(os.path.join(TILES, "%s_%s_%.2f_%s.png" % (ANIM, tag, t, view)), text, view))
    extra = [os.path.join(folder, "%s_%s_%.2f_%s.png" % (ANIM, tag, t, view)) for tag, folder in EXTRA for view in VIEWS]
    extra = [p for p in extra if os.path.exists(p)]
    tiles = extra + tiles if os.environ.get("QA_EXTRA_FIRST") else tiles + extra     # (QA_EXTRA_FIRST=1: on top)
    path = os.path.join(OUT, "%s_%.2f.png" % (ANIM, t))
    G["contact_sheet"]([(None, None, p) for p in tiles], path, len(VIEWS))
    print("[AnimQA] sheet", path)
for b in BUILDS:
    G["rest_rig"](rigs[b])
print("[AnimQA] DONE (nothing saved)")
