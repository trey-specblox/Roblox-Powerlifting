# CLASSIC MUSCLE BODIES, LOOK PROTOTYPE 02 (user 2026-12-03). Prototype 01 (classic_body_builds_01.py, boxes with
# muscle melted on) was rejected: "what you made just looks iffy", and its top stage was really a mid stage. The user's
# five screenshots (gym-game bodies they like) set the ladder:
#   Beginner = the plain default Roblox block body.
#   Novice   = normal Roblox proportions with a sculpted torso (pec slabs, an 8-pack, obliques), round delts, real
#              biceps/forearms, shaped legs on block feet.
#   Top      = enormous: traps the head sinks into, stacked delts (front/side/rear), slab pecs, an 8-pack with serratus,
#              arms hanging far out with huge forearms, teardrop quads, diamond calves.
# Our own design in that style (not a copy of any game's meshes): every muscle is its own rounded mass with CRISP creases
# (small blends) in an anatomical layout, inside a strong silhouette.
#
# LOOK ONLY: each body is meshed straight from its distance field at high resolution for pictures. Production (if the
# user approves) = a game-budget body on the shared rig with this detail baked into a normal map.
# On the live skeleton's heights (hips 2.0, knee 1.00, shoulder 4.38, neck 4.70, elbow 3.287, wrist 2.148).
#
#   blender -b --python art/scripts/build_classic_body_02.py -- <picture folder>
# Writes art/blender/ClassicBodies_02_Look.blend and <folder>/Classic02_{Front,Back,Threequarter,Side}.png.
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "ClassicBodies_02_Look.blend")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PICS = argv[0] if argv else os.path.join(ROOT, "art", "previews", "ClassicBody02")
ONLY = os.environ.get("CLASSIC02_ONLY", "")
VOXEL = float(os.environ.get("CLASSIC02_VOXEL", "0.012"))
SPACING = 5.2
SKIN = (0.93, 0.74, 0.58, 1)

B = {"__name__": "body05_lib", "BODY05_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_body_05.py")).read(), B)
L, E, C, BX, lerp = B["L"], B["E"], B["C"], B["BX"], B["lerp"]
A, K, HJ, W, N, SH, EL, WR = (L[k] for k in ("A", "K", "HJ", "W", "N", "SH", "E", "WR"))


def block_foot(x, half_w, half_d=0.40, h=0.15, fwd=-0.10):
    return BX((x, fwd, h), (half_w, half_d, h), 0.08, blend=0.06)


# ----------------------------------------------------------------------------------------------- beginner
def beginner():
    """The plain default block body: rounded boxes, no muscle."""
    torso = [BX((0, 0, (HJ - 0.12 + SH + 0.10) / 2), (1.0, 0.5, (SH + 0.10 - HJ + 0.12) / 2), 0.10, mirror=False),
             C((0, 0.0, SH), (0, 0.0, N + 0.10), 0.26, 0.25, blend=0.08, mirror=False)]          # neck
    ax = 1.50
    arm = [BX((ax, 0, (SH + 0.10 + WR) / 2), (0.42, 0.45, (SH + 0.10 - WR) / 2), 0.10, blend=0.06)]
    leg = [BX((0.5, 0, (HJ + 0.05) / 2 + 0.0), (0.45, 0.48, (HJ + 0.05) / 2), 0.10, blend=0.06)]
    return dict(name="Beginner", torso=torso, arm=arm, leg=leg, arm_x=ax, pivot_x=1.0, hand=1.75,
                k_shoulder=0.05, k_hip=0.06)


# ----------------------------------------------------------------------------------------------- helpers
def groove(a, b, r, blend=0.025):
    """A crisp crease between two muscles (carved)."""
    return C(a, b, r, r, blend=blend, op="carve")


def groove_c(a, b, r, blend=0.025):
    """A crease on the centre line (not mirrored)."""
    return C(a, b, r, r, blend=blend, op="carve", mirror=False)


def six_pack(front_y, half_w, top_z, rows, plate, r=0.042):
    """An ab plate (slightly proud of the stomach) cut into lumps by a centre line, cross lines and the outer edges."""
    cx, cy, cz, rx, ry, rz = plate
    out = [E((cx, cy, cz), (rx, ry, rz), blend=0.12, mirror=False),
           groove_c((0, front_y, top_z + 0.10), (0, front_y, rows[-1] - 0.32), r)]
    for z in rows[:-1]:
        out.append(groove_c((-half_w, front_y + 0.02, z), (half_w, front_y + 0.02, z), r * 0.92))
    out.append(groove((half_w + 0.02, front_y + 0.04, top_z), (half_w - 0.04, front_y + 0.04, rows[-1] - 0.28), r))
    return out


def shoe(x, half_w, half_d=0.48, h=0.17, fwd=-0.12):
    return BX((x, fwd, h), (half_w, half_d, h), 0.12, blend=0.10)


# ----------------------------------------------------------------------------------------------- novice
def novice():
    """Normal Roblox proportions with a sculpted torso and limbs (the camilovel99-type body): a soft-cornered block
    torso with pec slabs and an 8-pack cut into it, round delts, thick rounded arms with biceps, thick near-block legs
    on rounded block feet."""
    ax = 1.47
    torso = [
        BX((0, 0.0, 3.78), (1.00, 0.50, 0.70), 0.30, mirror=False),                           # chest block, soft
        BX((0, 0.0, 2.62), (0.88, 0.46, 0.72), 0.28, blend=0.26, mirror=False),              # waist block
        C((0, 0.03, SH - 0.1), (0, 0.03, N + 0.10), 0.27, 0.26, blend=0.10, mirror=False),   # neck
        C((0.22, 0.06, N - 0.08), (0.84, 0.06, SH + 0.02), 0.16, 0.14, blend=0.10),          # trap slope
        E((0.46, -0.40, 4.00), (0.52, 0.16, 0.36), blend=0.10, rot=(0, -6, 0)),             # pec slab
        E((1.10, 0.0, SH - 0.06), (0.36, 0.44, 0.40), blend=0.09),                           # round delt
        E((0.40, 0.42, HJ + 0.06), (0.38, 0.12, 0.30), blend=0.10),                          # glute
        E((0.70, 0.36, 3.60), (0.30, 0.16, 0.60), blend=0.12),                               # lat
        groove((0.04, -0.58, 3.66), (0.86, -0.50, 3.72), 0.040),                             # pec lower edge
        groove_c((0, -0.58, 4.28), (0, -0.58, 3.70), 0.038),                                 # sternum
        groove((0.86, -0.42, SH + 0.10), (0.82, -0.48, 3.72), 0.034),                        # delt / pec line
        groove_c((0, 0.56, 4.30), (0, 0.50, 2.40), 0.040),                                   # spine
    ] + six_pack(-0.52, 0.30, 3.58, (3.32, 3.06, 2.80, 2.54), (0, -0.40, 2.96, 0.40, 0.14, 0.66), 0.036)
    arm = [C((ax, 0, SH - 0.05), (ax, 0, EL + 0.05), 0.35, 0.31, blend=0.06),
           E((ax - 0.03, -0.22, EL + 0.48), (0.27, 0.22, 0.38), blend=0.08),                  # biceps
           E((ax + 0.03, 0.22, EL + 0.56), (0.28, 0.22, 0.44), blend=0.08),                   # triceps
           groove((ax + 0.36, 0.0, EL + 0.95), (ax + 0.33, 0.0, EL + 0.25), 0.032),          # biceps/triceps line
           C((ax, 0, EL - 0.04), (ax, 0, WR + 0.06), 0.32, 0.23, blend=0.06),                 # forearm
           E((ax + 0.08, -0.12, EL - 0.24), (0.26, 0.24, 0.32), blend=0.08)]                  # brachioradialis
    leg = [BX((0.52, 0.0, 1.48), (0.43, 0.46, 0.60), 0.26, blend=0.06),                       # thigh, rounded block
           E((0.70, -0.20, 1.50), (0.24, 0.26, 0.48), blend=0.10),                            # quad sweep
           groove((0.30, -0.44, 1.06), (0.48, -0.48, 1.40), 0.030),                           # teardrop line
           BX((0.52, 0.0, 0.58), (0.38, 0.42, 0.46), 0.24, blend=0.12),                       # shin, rounded block
           E((0.52, 0.22, 0.72), (0.26, 0.18, 0.30), blend=0.10),                             # calf
           shoe(0.52, 0.36)]
    return dict(name="Novice", torso=torso, arm=arm, leg=leg, arm_x=ax, pivot_x=0.95, hand=1.85,
                k_shoulder=0.07, k_hip=0.09)


# ----------------------------------------------------------------------------------------------- top
def top():
    """The top stage: huge traps (the head sinks into them), three delt heads, slab pecs, an 8-pack and serratus,
    arms far out with huge forearms, quads with a teardrop, diamond calves, chunky rounded feet. Masses melt together;
    sharp creases separate them."""
    ax = 1.96
    torso = [
        E((0, 0.05, 3.80), (1.22, 0.66, 0.88), mirror=False),                                  # big rib cage
        E((0, -0.02, 2.86), (0.94, 0.56, 0.66), blend=0.30, mirror=False),                   # abdomen
        E((0, 0.05, 2.18), (0.90, 0.52, 0.36), blend=0.22, mirror=False),                    # pelvis
        C((0, 0.05, SH), (0, 0.05, N + 0.12), 0.33, 0.31, blend=0.10, mirror=False),         # neck (in the traps)
        E((0.46, 0.14, N - 0.02), (0.58, 0.46, 0.44), blend=0.12),                           # trap mass up the head
        C((0.40, 0.10, N + 0.08), (1.32, 0.06, SH + 0.10), 0.30, 0.27, blend=0.12),          # trap slope to the delt
        E((1.52, -0.30, SH - 0.02), (0.48, 0.40, 0.54), blend=0.08),                         # front delt
        E((1.82, 0.0, SH + 0.02), (0.44, 0.52, 0.56), blend=0.08),                           # side delt
        E((1.52, 0.34, SH - 0.02), (0.46, 0.40, 0.52), blend=0.08),                          # rear delt
        E((0, -0.42, 4.30), (0.98, 0.26, 0.30), blend=0.16, mirror=False),                   # upper chest fill
        E((0.56, -0.56, 3.98), (0.68, 0.28, 0.45), blend=0.10, rot=(0, -8, 0)),             # pec slab
        E((1.00, 0.38, 3.58), (0.48, 0.36, 0.86), blend=0.12),                               # lat wing
        E((0.0, 0.56, 4.12), (0.90, 0.30, 0.56), blend=0.12, mirror=False),                  # upper back
        E((0.32, 0.62, 4.14), (0.42, 0.18, 0.40), blend=0.08),                               # rhomboid / teres
        E((0.18, 0.56, 2.86), (0.18, 0.14, 0.58), blend=0.10),                               # erector
        E((0.46, 0.48, HJ + 0.06), (0.44, 0.18, 0.34), blend=0.10),                          # glute
        E((0.78, -0.32, 2.86), (0.24, 0.26, 0.44), blend=0.12),                              # oblique
        E((0.97, -0.40, 3.62), (0.18, 0.18, 0.11), blend=0.06),                              # serratus fingers
        E((0.94, -0.40, 3.42), (0.18, 0.18, 0.11), blend=0.06),
        E((0.90, -0.40, 3.22), (0.18, 0.18, 0.11), blend=0.06),
        groove((0.06, -0.84, 3.58), (1.06, -0.64, 3.70), 0.050),                             # pec lower edge
        groove_c((0, -0.84, 4.34), (0, -0.82, 3.62), 0.048),                                 # sternum
        groove((1.14, -0.70, SH + 0.16), (1.06, -0.70, 3.70), 0.045),                        # delt / pec line
        groove((1.60, -0.08, SH + 0.40), (1.66, -0.16, 3.92), 0.035),                        # front / side delt
        groove((1.62, 0.36, SH + 0.40), (1.68, 0.30, 3.92), 0.035),                          # side / rear delt
        groove_c((0, 0.86, 4.40), (0, 0.64, 2.40), 0.055),                                   # spine
        groove((0.80, 0.70, 4.20), (1.10, 0.62, 3.40), 0.040),                               # lat edge
    ] + six_pack(-0.62, 0.40, 3.62, (3.34, 3.06, 2.78, 2.50), (0, -0.50, 2.98, 0.50, 0.14, 0.70), 0.044)
    arm = [C((ax, 0, SH - 0.10), (ax, 0, EL + 0.05), 0.45, 0.38, blend=0.06),
           E((ax - 0.05, -0.30, EL + 0.50), (0.37, 0.30, 0.48), blend=0.08),                  # biceps
           E((ax + 0.04, 0.30, EL + 0.62), (0.39, 0.32, 0.58), blend=0.07),                   # triceps long head
           E((ax + 0.32, 0.12, EL + 0.72), (0.25, 0.30, 0.42), blend=0.07),                   # triceps lateral head
           E((ax + 0.34, -0.16, EL + 0.14), (0.20, 0.22, 0.28), blend=0.07),                  # brachialis
           groove((ax + 0.44, -0.02, EL + 1.00), (ax + 0.40, -0.04, EL + 0.24), 0.040),      # biceps/triceps line
           C((ax, 0, EL - 0.04), (ax, 0, WR + 0.06), 0.43, 0.28, blend=0.06),                 # forearm
           E((ax + 0.12, -0.16, EL - 0.26), (0.36, 0.32, 0.40), blend=0.07),                  # brachioradialis
           E((ax - 0.16, -0.04, EL - 0.36), (0.28, 0.29, 0.42), blend=0.07),                  # flexors
           groove((ax - 0.02, -0.46, EL - 0.10), (ax - 0.08, -0.36, WR + 0.30), 0.032)]      # forearm split
    leg = [C((0.60, 0.0, HJ + 0.02), (0.56, 0.0, K + 0.10), 0.58, 0.37, blend=0.05),
           E((0.92, -0.08, 1.54), (0.30, 0.38, 0.58), blend=0.08),                            # vastus lateralis
           E((0.62, -0.38, 1.58), (0.30, 0.26, 0.58), blend=0.08),                            # rectus femoris
           E((0.36, -0.32, 1.16), (0.27, 0.25, 0.30), blend=0.07),                            # teardrop
           E((0.62, 0.32, 1.56), (0.42, 0.30, 0.58), blend=0.09),                             # hamstrings
           E((0.30, 0.0, 1.62), (0.24, 0.32, 0.46), blend=0.10),                              # adductors
           groove((0.88, -0.44, 1.10), (0.80, -0.50, 1.98), 0.042),                           # lateralis / rectus
           groove((0.26, -0.52, 1.02), (0.50, -0.62, 1.40), 0.040),                           # teardrop line
           C((0.56, 0.0, K - 0.02), (0.55, 0.0, A + 0.14), 0.35, 0.25, blend=0.06),           # shin
           E((0.42, 0.20, 0.72), (0.26, 0.26, 0.34), blend=0.07),                             # calf, inner head
           E((0.74, 0.18, 0.76), (0.26, 0.24, 0.32), blend=0.07),                             # calf, outer head
           groove((0.58, 0.46, 1.00), (0.58, 0.40, 0.46), 0.036),                             # calf split
           shoe(0.56, 0.38, 0.50)]
    return dict(name="Top", torso=torso, arm=arm, leg=leg, arm_x=ax, pivot_x=1.20, hand=2.10,
                k_shoulder=0.08, k_hip=0.09)

BUILDS = [beginner, novice, top]
if ONLY:
    BUILDS = [b for b in BUILDS if b.__name__ in ONLY.split(",")]


def skin_mat():
    m = bpy.data.materials.get("Classic02Skin") or bpy.data.materials.new("Classic02Skin")
    m.diffuse_color = SKIN
    return m


def build(spec, x):
    fld = B["Field"](spec)
    o = B["field_to_mesh"]("Classic02_" + spec["name"], fld, (-2.9, -1.5, -0.10), (2.9, 1.5, N + 0.9), VOXEL)
    dec = o.modifiers.new("Fewer", "DECIMATE")
    dec.ratio = min(1.0, 90000 / max(1, len(o.data.polygons)))
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.object.modifier_apply(modifier=dec.name)
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.materials.append(skin_mat())
    o.location.x = x
    hand = HANDS["make_hand"]("Open", coll)
    for side in ("Left", "Right"):
        h = B["place_hand"](hand.data, side, spec, "Classic02_%s_%sHand" % (spec["name"], side), coll)
        h.data.materials.clear()
        h.data.materials.append(skin_mat())
        h.location.x = x
    bpy.data.objects.remove(hand, do_unlink=True)
    B["stand_in_head"]("Classic02_%s_Head" % spec["name"], x, coll)
    return o


bpy.ops.wm.read_factory_settings(use_empty=True)
HANDS = B["load_hands"]()
coll = B["new_collection"]("Classic02")
specs = [f() for f in BUILDS]
for i, s in enumerate(specs):
    o = build(s, i * SPACING)
    print("[Classic02]", s["name"], "triangles (look mesh)", sum(len(p.vertices) - 2 for p in o.data.polygons), flush=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

# pictures: backface culling on (as Roblox draws), studio light with cavity
os.makedirs(PICS, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light, sh.color_type, sh.show_backface_culling = "STUDIO", "MATERIAL", True
sh.show_cavity, sh.cavity_type = True, "BOTH"
sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.5, 1.2
sh.show_shadows = True
sc.world = bpy.data.worlds.new("W")
sc.world.color = (0.16, 0.17, 0.2)
cd = bpy.data.cameras.new("Cam")
cd.type = "ORTHO"
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
mid = Vector(((len(specs) - 1) * SPACING / 2, 0, 2.9))
for name, d in (("Front", (0, -1, 0.04)), ("Back", (0, 1, 0.04)), ("Threequarter", (-0.8, -1, 0.15)),
                ("Side", (1, 0, 0.04))):
    cd.ortho_scale = max(7.5, len(specs) * SPACING + 1.0) if name != "Side" else 7.5
    sc.render.resolution_x, sc.render.resolution_y = (2000 if name != "Side" else 900), 1100
    target = mid if name != "Side" else Vector((mid.x, 0, 2.9))
    cam.location = target + Vector(d).normalized() * 40
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(PICS, "Classic02_%s.png" % name)
    bpy.ops.render.render(write_still=True)
print("[Classic02] done", OUT_BLEND, flush=True)
