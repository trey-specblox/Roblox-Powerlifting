# Builds HerculesHold_01: the Hercules Hold on the strongman beach (user 2026-12-07, GAME_DESIGN §45; study
# References/Hercules Hold Study.md: two classic stone columns hinged at the ends of a low wooden platform, a chain from
# two thirds up each column to a steel handle, sandbags where they fall). Placed and moved by
# src/server/World/HerculesHold.luau and src/client/World/HerculesHoldRigs.luau.
#
#   HerculesPillar     one column (the game clones it twice): square plinth 2.0 x 2.0, a moulded foot, a round shaft
#                      narrowing upward, a flared top under a square block; a steel eye on its inner face (+X) at
#                      HerculesPillar_Eye height where the chain hooks on; 8.3 tall. The game turns it about its
#                      plinth's bottom OUTER edge, so it can only fall outward.
#   HerculesBase       the stage the whole rig stands on (34 x 10, 0.9 high): thick boards on joists, bolt heads, a
#                      steel frame, a black rubber mat in the middle, steel hinge plates with
#                      the knuckles at +-7.8, and two sandbags on the boards beyond each column where it lands.
#   HerculesHandle     the short steel handle held in each fist, with a ring at its top for the chain; 0.9 long.
#   HerculesChain      a straight run of 16 links, 3.6 long along X; the game stretches it from the handle's ring to
#                      the column's eye.
#   HerculesChainPile  a heap of loose chain on the floor (the rare NPC's bigger rig, user 2026-12-07: "chalk on the
#                      floor, or chains ... bigger and has the spotlight").
#   HerculesChalk      a flat irregular chalk patch for the floor of that rig (0.04 thick; the game lifts it 0.05).
#   HerculesSpot       a stage spotlight on a tripod; HerculesSpot_Lamp is the glowing lens the game puts a light on.
#
# 1 unit = 1 stud; each item stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game
# paints them (StarterGymConfig.PropColourways).
#
#   blender -b --python art/scripts/build_hercules_hold_01.py -- <out.blend> <out.glb> <preview.png>
# Then: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("HerculesHold_01")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


STONE = mat("HH_Stone", (222, 212, 192), roughness=0.85)
STEEL = mat("HH_Steel", (120, 124, 130), metallic=0.85, roughness=0.35)
DARKSTEEL = mat("HH_DarkSteel", (52, 54, 58), metallic=0.8, roughness=0.4)
WOOD = mat("HH_Wood", (184, 140, 92), roughness=0.75)
CANVAS = mat("HH_Canvas", (168, 150, 112), roughness=0.95)
GRIP = mat("HH_Grip", (30, 30, 32), roughness=0.8)
CHALK = mat("HH_Chalk", (245, 245, 240), roughness=1.0)
GLOW = mat("HH_Glow", (255, 236, 200), emission=(255, 236, 200))

objects = []

# ---------------------------------------------------------------- HerculesPillar
PLINTH = 2.0
PLINTH_H = 0.6
SHAFT_R0, SHAFT_R1 = 0.72, 0.6
SHAFT_Z0, SHAFT_Z1 = 0.9, 7.35
EYE_Z = 5.55          # two thirds up, where the chain hooks on (HerculesHoldConfig.eyeHeight)


def pillar_stone(bm):
    H.rounded_box(bm, Vector((0, 0, PLINTH_H / 2)), Vector((PLINTH, PLINTH, PLINTH_H)), 0.05, 1)
    # the moulded foot, the shaft (narrowing upward), the neck ring and the flared top: one lathe
    outline = [(0.0, PLINTH_H - 0.02), (0.92, PLINTH_H - 0.02), (0.92, 0.72), (0.82, SHAFT_Z0 - 0.05),
               (SHAFT_R0, SHAFT_Z0), (SHAFT_R1, SHAFT_Z1), (0.68, SHAFT_Z1 + 0.06), (0.68, SHAFT_Z1 + 0.14),
               (0.62, SHAFT_Z1 + 0.2), (0.95, 7.78), (0.0, 7.78)]
    H.lathe_z(bm, outline, 20)
    H.rounded_box(bm, Vector((0, 0, 8.04)), Vector((2.1, 2.1, 0.52)), 0.05, 1)


def pillar_eye(bm):
    r = SHAFT_R1 + (SHAFT_R0 - SHAFT_R1) * (1 - (EYE_Z - SHAFT_Z0) / (SHAFT_Z1 - SHAFT_Z0))
    H.box(bm, Vector((r + 0.02, 0, EYE_Z)), Vector((0.12, 0.42, 0.42)))           # the plate, sunk into the shaft
    H.torus(bm, (r + 0.24, 0, EYE_Z), 0.14, 0.045, plane="XZ", segments=10, sides=6)


def pillar_bracket(bm):
    # the steel shoe round the plinth's bottom on its outer side (-X), with the hinge knuckle the game turns about
    H.span(bm, (-PLINTH / 2 - 0.08, -0.7, 0.0), (-PLINTH / 2 + 0.02, 0.7, 0.42))
    H.cylinder(bm, Vector((-PLINTH / 2 - 0.08, 0, 0.12)), 0.12, 1.5, axis="Y", segments=10)


objects += [
    B.piece("HerculesPillar_Stone", STONE, pillar_stone),
    B.piece("HerculesPillar_Eye", STEEL, pillar_eye, smooth=False),
    B.piece("HerculesPillar_Bracket", DARKSTEEL, pillar_bracket),
]

# ---------------------------------------------------------------- HerculesBase
# The deck is a stage under the whole rig (user 2026-12-07: "deck too small" twice, then "Stage under all of it"):
# the columns keep their spacing (hinges at +-HINGE_X), and the boards run on under the sandbags so the columns fall
# onto the stage.
HINGE_X = 7.8         # the hinge knuckles (each column's plinth stands just inside one)
DECK_X = 17.0         # the stage's ends
DECK_Y = 5.0
DECK_H = 0.9
PLANK_T = 0.3         # thick boards (user 2026-12-07: "deck too plain": a sturdier strongman platform)
HINGE_Z = DECK_H + 0.12
JOISTS = tuple(-DECK_X + 0.6 + i * (2 * DECK_X - 1.2) / 8 for i in range(9))
PLANKS = 14


def base_deck(bm):
    width = 2 * DECK_Y / PLANKS
    for i in range(PLANKS):
        y0 = -DECK_Y + i * width
        H.rounded_box(bm, Vector((0, y0 + width / 2, DECK_H - PLANK_T / 2)),
                      Vector((2 * DECK_X - 0.44, width - 0.06, PLANK_T)), 0.04, 1)
    for x in JOISTS:                                                          # the joists under the planks
        H.span(bm, (x - 0.3, -DECK_Y + 0.15, 0.0), (x + 0.3, DECK_Y - 0.15, DECK_H - PLANK_T))


def base_steel(bm):
    for s in (-1, 1):
        x = s * DECK_X
        H.span(bm, (x - s * 0.22, -DECK_Y - 0.1, 0.0), (x, DECK_Y + 0.1, DECK_H + 0.04))    # the end frame
        h = s * HINGE_X
        H.span(bm, (h - s * 0.3, -1.25, DECK_H), (h + s * 0.3, 1.25, DECK_H + 0.06))          # the hinge base plate
        for y in (-0.95, 0.95):                                              # the two knuckles either side of the shoe
            H.cylinder(bm, Vector((h, y, HINGE_Z)), 0.15, 0.4, axis="Y", segments=10)
            H.span(bm, (h - 0.12, y - 0.18, DECK_H + 0.06), (h + 0.12, y + 0.18, HINGE_Z))
    for s in (-1, 1):                                                        # the steel frame along both long sides
        y = s * DECK_Y
        H.span(bm, (-DECK_X + 0.2, y - s * 0.02, 0.0), (DECK_X - 0.2, y + s * 0.1, DECK_H - 0.02))
    width = 2 * DECK_Y / PLANKS
    for x in JOISTS:                                                         # bolt heads where boards meet the joists
        for i in range(PLANKS):
            yy = -DECK_Y + (i + 0.5) * width
            if abs(x) < 2.6 and abs(yy) < 2.4:
                continue                                                     # (under the mat)
            if abs(abs(x) - HINGE_X) < 1.4 and abs(yy) < 1.4:
                continue                                                     # (under a column)
            H.cylinder(bm, Vector((x, yy, DECK_H + 0.03)), 0.07, 0.06, segments=6)


def base_mat(bm):
    # the black rubber mat in the middle where the lifter stands, lying on the boards
    H.rounded_box(bm, Vector((0, 0, DECK_H + 0.05)), Vector((5.0, 4.6, 0.1)), 0.04, 1)


def base_sandbags(bm):
    for s in (-1, 1):
        for i, dx in enumerate((3.4, 6.4)):
            c = Vector((s * (HINGE_X + dx), 0.15 * (-1) ** i, DECK_H + 0.42))
            H.rounded_box(bm, c, Vector((2.5, 1.7, 0.84)), 0.32, 2,
                          rotation=Matrix.Rotation(math.radians(8 * (-1) ** i), 4, "Z"))


objects += [
    B.piece("HerculesBase_Deck", WOOD, base_deck, smooth=False),
    B.piece("HerculesBase_Steel", DARKSTEEL, base_steel),
    B.piece("HerculesBase_Mat", GRIP, base_mat),
    B.piece("HerculesBase_Sandbags", CANVAS, base_sandbags),
]

# ---------------------------------------------------------------- HerculesHandle / HerculesChain


def handle_steel(bm):
    H.cylinder(bm, Vector((0, 0, 0.45)), 0.1, 0.9, segments=10)
    H.torus(bm, (0, 0, 1.02), 0.13, 0.04, plane="XZ", segments=10, sides=6)
    H.cylinder(bm, Vector((0, 0, 0.0)), 0.16, 0.08, segments=10)               # the end cap under the fist


def handle_grip(bm):
    H.cylinder(bm, Vector((0, 0, 0.45)), 0.125, 0.56, segments=10)


objects += [
    B.piece("HerculesHandle_Steel", STEEL, handle_steel),
    B.piece("HerculesHandle_Grip", GRIP, handle_grip),
]

LINKS = 16
CHAIN_LEN = 3.6


def link(bm, centre, upright, yaw=0.0, roll=0.0):
    tmp = bmesh.new()
    H.torus(tmp, (0, 0, 0), 0.085, 0.032, plane="XY", segments=8, sides=4)
    bmesh.ops.scale(tmp, vec=(1.55, 1.0, 1.0), verts=tmp.verts[:])
    turn = Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(roll, 3, "X") @ (
        Matrix.Rotation(math.pi / 2, 3, "X") if upright else Matrix.Identity(3))
    for v in tmp.verts:
        v.co = turn @ v.co + Vector(centre)
    H._merge(bm, tmp)


def chain(bm):
    pitch = CHAIN_LEN / LINKS
    for i in range(LINKS):
        link(bm, (pitch * (i + 0.5), 0, 0.06), i % 2 == 1)


def chain_pile(bm):
    random.seed(3)
    for ring in range(3):
        n = 12 - ring * 3
        for i in range(n):
            a = 2 * math.pi * i / n + ring * 0.4
            rr = n * 0.2 / (2 * math.pi)  # (links touching all round)
            link(bm, (rr * math.cos(a), rr * math.sin(a), 0.06 + ring * 0.07), i % 2 == 1, yaw=a + math.pi / 2,
                 roll=random.uniform(-0.25, 0.25))


objects += [
    B.piece("HerculesChain_Steel", STEEL, chain, smooth=False),
    B.piece("HerculesChainPile_Steel", STEEL, chain_pile, smooth=False),
]

# ---------------------------------------------------------------- HerculesChalk


def chalk(bm):
    random.seed(11)
    n = 18
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        r = 2.0 * (0.8 + 0.25 * random.random())
        pts.append(Vector((r * math.cos(a) * 1.25, r * math.sin(a) * 0.8, 0)))
    top = [bm.verts.new(p + Vector((0, 0, 0.04))) for p in pts]
    bot = [bm.verts.new(p) for p in pts]
    bm.faces.new(top)
    bm.faces.new(list(reversed(bot)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot[i], bot[j], top[j], top[i]))


objects.append(B.piece("HerculesChalk_Chalk", CHALK, chalk, smooth=False))

# ---------------------------------------------------------------- HerculesSpot


def spot_stand(bm):
    for k in range(3):
        a = 2 * math.pi * k / 3
        foot = Vector((1.1 * math.cos(a), 1.1 * math.sin(a), 0.05))
        top = Vector((0, 0, 3.2))
        d = top - foot
        tmp = bmesh.new()
        H.cylinder(tmp, Vector((0, 0, 0)), 0.06, d.length, segments=6)
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.transform(tmp, matrix=Matrix.Translation((foot + top) / 2) @ rot, verts=tmp.verts[:])
        H._merge(bm, tmp)
    H.cylinder(bm, Vector((0, 0, 4.2)), 0.07, 2.2, segments=8)
    H.span(bm, (-0.75, -0.06, 5.2), (0.75, 0.06, 5.32))                      # the yoke the head hangs in
    for x in (-0.72, 0.72):
        H.span(bm, (x - 0.06, -0.06, 5.32), (x + 0.06, 0.06, 6.0))


def spot_head(bm):
    tmp = bmesh.new()
    H.cylinder(tmp, Vector((0, 0, 0)), 0.55, 1.3, segments=14, radius2=0.62)
    rot = Matrix.Rotation(math.radians(-35), 4, "X")                          # tipped down toward the front (-Y)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation((0, 0, 5.85)) @ rot @ Matrix.Rotation(math.pi / 2, 4, "X"),
                        verts=tmp.verts[:])
    H._merge(bm, tmp)


def spot_lamp(bm):
    tmp = bmesh.new()
    H.cylinder(tmp, Vector((0, 0, 0)), 0.5, 0.04, segments=14)
    d = Matrix.Rotation(math.radians(-35), 4, "X") @ Matrix.Rotation(math.pi / 2, 4, "X")
    axis = (d.to_3x3() @ Vector((0, 0, 1))).normalized()
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(Vector((0, 0, 5.85)) + axis * -0.68) @ d, verts=tmp.verts[:])
    H._merge(bm, tmp)


objects += [
    B.piece("HerculesSpot_Stand", DARKSTEEL, spot_stand, smooth=False),
    B.piece("HerculesSpot_Head", DARKSTEEL, spot_head),
    B.piece("HerculesSpot_Lamp", GLOW, spot_lamp, smooth=False),
]

layout = {"HerculesBase": (0, 0), "HerculesPillar": (-(HINGE_X - 1.08), 0), "HerculesHandle": (0, -9), "HerculesChain": (3, -9),
          "HerculesChainPile": (10, -9), "HerculesChalk": (-8, -10), "HerculesSpot": (22, 0)}
# (the pillar's preview copy stands on the deck's left end; the right one is added only to the preview pictures)
for ob in objects:
    dx, dy = layout[ob.name.split("_")[0]]
    ob.location.x += dx
    ob.location.y += dy
    if ob.name.startswith("HerculesPillar"):
        ob.location.z += DECK_H

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    scene = bpy.context.scene
    prev = bpy.data.collections.new("Preview")
    scene.collection.children.link(prev)
    # a mirrored second column (preview only) so the picture shows the rig as the game builds it
    for ob in objects:
        if ob.name.startswith("HerculesPillar"):
            cp = ob.copy()
            cp.name = "Preview_" + ob.name
            cp.matrix_world = Matrix.Rotation(math.pi, 4, "Z") @ ob.matrix_world
            prev.objects.link(cp)
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    prev.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 30
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.55, 0.57, 0.6)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    for suffix, eye, target in (("_All", (4, -44, 15), (4, -3, 3)), ("_Rig", (0, -30, 9), (0, 0, 3)), ("_Deck", (5, -11, 7), (2, 0, 0.9)),
                                ("_Parts", (6, -16, 3), (6, -9, 0.5)), ("_Back", (0, 16, 6), (0, 0, 4)),
                                ("_Spot", (22, -7, 4), (22, 0, 4))):
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {}
for ob in objects:
    item = ob.name.split("_")[0]
    tris[item] = tris.get(item, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("HerculesHold_01 triangles per item:", tris, "total", sum(tris.values()))
for item in sorted({ob.name.split("_")[0] for ob in objects}):
    obs = [ob for ob in objects if ob.name.startswith(item + "_")]
    lo = [min((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    hi = [max((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    print("SIZE", item, [round(hi[i] - lo[i], 2) for i in range(3)], "lo", [round(v, 3) for v in lo],
          "hi", [round(v, 3) for v in hi])
print("DONE")
