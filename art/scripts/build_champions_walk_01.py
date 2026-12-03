# Builds CampusWalk_01: the Champions Walk's pieces (2026-12-03, campus stage 4a, GAME_DESIGN 44.6; user: "We need a
# leaderboard for every weight class, and a top 3 podium of the users characters, for each weightclass ... We can make
# the walk to the center a pathway, and the path has the leaderboards and statues"; plan approved:
# D:\ClaudeScratch\campus\stage4\Champions_Walk_Plan.png). Placed by src/server/World/ChampionsWalk.luau.
#
#   ChampPodium      a stepped top-3 podium on a granite base: 1st (middle, highest), 2nd (left), 3rd (right), brass
#                    numbers on the fronts, a terracotta band under each top. The class's top 3 lifters' characters
#                    stand on the tops (champion trophies until the saved-leaderboards job). Tops: 1st 2.25, 2nd 1.75,
#                    3rd 1.35 up, each 3.0 x 3.0, at x 0, -3.4, +3.4.
#   ClassBoard       a freestanding leaderboard: two stone posts, a timber frame, a screen (ClassBoard_Screen: the game
#                    draws the class's board on it), a terracotta cap with a brass line, a finished stone back; 14.0
#                    tall (the user asked for longer boards: a top-10 list fits)
#   FloatBarbell     the loaded barbell that floats over every board (user 2026-12-03: "just put a barbell on top of the
#                    leaderboards", then "Make the barbell float, and give it vfx", then "make it a golden barbell"):
#                    all gold, the plates alternating bright and deep gold so each reads, 10.0 long so it can turn over a board (11.4 apart) without touching
#                    the next; its own item so the game can bob and turn it (client PodiumFloatSpin)
#   SinglePodium     the walk's middle at the entrance (user 2026-12-03: "replace the big sbd central thing with another
#                    Leaderboard ... the 'most robux spent' ... It will just be one person"): one tall stone step on a
#                    granite base, a brass star on its front, a brass trim; its one statue stands on the top, 2.9 up.
#                    (The first build's SBD CENTRAL pillar is gone.)
#
# 1 unit = 1 stud; each item stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game
# paints them (StarterGymConfig.PropColourways).
#
#   blender -b --python art/scripts/build_champions_walk_01.py -- <out.blend> <out.glb> <preview.png>
# Then: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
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

B = H.Builder("CampusWalk_01")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


GRANITE = mat("CW_Granite", (58, 56, 62), roughness=0.5)
STONE = mat("CW_Stone", (214, 206, 190), roughness=0.85)
BRASS = mat("CW_Brass", (214, 170, 84), metallic=0.9, roughness=0.3)
BRONZE = mat("CW_Bronze", (150, 102, 56), metallic=0.85, roughness=0.35)
OAK = mat("CW_Oak", (176, 124, 78), roughness=0.7)
TERRA = mat("CW_Terra", (181, 69, 27))
SCREEN = mat("CW_Screen", (40, 30, 24), roughness=0.3)
WARMGLOW = mat("CW_WarmGlow", (255, 214, 160), emission=(255, 214, 160))
GOLD = mat("CW_Gold", (255, 204, 72), metallic=0.95, roughness=0.25)  # (the golden barbell: StarterGymConfig CwGold)
GOLD_DEEP = mat("CW_GoldDeep", (226, 160, 34), metallic=0.95, roughness=0.3)  # (CwGoldDeep: the plates alternate)

objects = []


def rbox(bm, low, high, bevel=0.08, segments=1):
    low, high = Vector(map(min, low, high)), Vector(map(max, low, high))
    H.rounded_box(bm, (low + high) / 2, high - low, bevel, segments)


def front_text(bm, text, size, x, y_front, z, extrude=0.03):
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x + tx, y_front - d, z + up)))


def back_text(bm, text, size, x, y_back, z, extrude=0.03):
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x - tx, y_back + d, z + up)))


# ---------------------------------------------------------------------------------------------- ChampPodium
BASE_H = 0.25
STEPS = [(-3.4, 1.5, "2"), (0.0, 2.0, "1"), (3.4, 1.1, "3")]  # (x, height above the base, number)


def podium_base(bm):
    rbox(bm, (-5.3, -1.9, 0.0), (5.3, 1.9, BASE_H), 0.06)


def podium_steps(bm):
    for x, h, _ in STEPS:
        rbox(bm, (x - 1.5, -1.5, BASE_H), (x + 1.5, 1.5, BASE_H + h), 0.1, 2)


def podium_bands(bm):
    for x, h, _ in STEPS:
        H.span(bm, (x - 1.45, -1.55, BASE_H + h - 0.32), (x + 1.45, -1.5, BASE_H + h - 0.2))


def podium_numbers(bm):
    for x, h, n in STEPS:
        size = min(0.8, (h - 0.32) * 0.85)  # (the first build's numbers were too small, the 3 hardly showed)
        front_text(bm, n, size, x, -1.55, BASE_H + (h - 0.32) / 2, 0.04)  # (the text is centred on z)


objects += [
    B.piece("ChampPodium_Base", GRANITE, podium_base),
    B.piece("ChampPodium_Steps", STONE, podium_steps),
    B.piece("ChampPodium_Bands", TERRA, podium_bands, smooth=False),
    B.piece("ChampPodium_Numbers", BRASS, podium_numbers, smooth=False),
]

# ---------------------------------------------------------------------------------------------- ClassBoard
# The board's width (10.8 with its posts: 4 a side fit between the ring and the building), bottom, top. Taller since
# 2026-12-03 (user: "Make the leaderboard longer", picked "Taller" for all 9: room for a top-10 list): top 8.6 -> 13.6.
BW, BZ0, BZ1 = 8.2, 2.6, 13.6


def board_posts(bm):
    for x in (-BW / 2 - 0.6, BW / 2 + 0.6):
        rbox(bm, (x - 0.45, -0.45, 0.0), (x + 0.45, 0.45, BZ1 + 0.4), 0.08)
        rbox(bm, (x - 0.7, -0.7, 0.0), (x + 0.7, 0.7, 0.5), 0.06)


def board_frame(bm):
    rbox(bm, (-BW / 2, -0.25, BZ0), (BW / 2, 0.15, BZ1), 0.12, 2)


def board_screen(bm):
    H.span(bm, (-BW / 2 + 0.35, -0.29, BZ0 + 0.35), (BW / 2 - 0.35, -0.25, BZ1 - 0.85))


def board_back(bm):
    H.span(bm, (-BW / 2 + 0.2, 0.15, BZ0 + 0.2), (BW / 2 - 0.2, 0.22, BZ1 - 0.2))


def board_cap(bm):
    rbox(bm, (-BW / 2 - 0.3, -0.45, BZ1 - 0.7), (BW / 2 + 0.3, 0.42, BZ1 + 0.25), 0.1, 2)


def board_trim(bm):
    H.span(bm, (-BW / 2 - 0.2, -0.49, BZ1 - 0.42), (BW / 2 + 0.2, -0.45, BZ1 - 0.34))


def board_glow(bm):
    H.span(bm, (-BW / 2 + 0.4, -0.5, BZ0 - 0.18), (BW / 2 - 0.4, 0.0, BZ0 - 0.06))


# ---------------------------------------------------------------------------------------------- FloatBarbell
BAR_Z = 0.9  # the bar's middle: the big plates' radius, so the item stands on z = 0 (it floats in the game)
PLATES = [  # (inner x, thickness, radius, piece)
    (3.08, 0.22, 0.9, "PlatesBig"), (3.31, 0.2, 0.9, "PlatesMid"), (3.52, 0.16, 0.7, "PlatesSmall")]


def board_bar(bm):
    H.cylinder(bm, (0, 0, BAR_Z), 0.09, 6.0, "X", 16)  # the shaft
    for side in (-1, 1):
        H.cylinder(bm, (side * 4.03, 0, BAR_Z), 0.15, 1.94, "X", 16)  # the sleeve (3.06 .. 5.0)


def board_plates(which):
    def make(bm):
        for x0, t, r, name in PLATES:
            if name != which:
                continue
            for side in (-1, 1):
                H.cylinder(bm, (side * (x0 + t / 2), 0, BAR_Z), r, t, "X", 24)
    return make


def board_collars(bm):
    for side in (-1, 1):
        H.cylinder(bm, (side * 3.0, 0, BAR_Z), 0.27, 0.12, "X", 16)  # the sleeve's inner collar
        H.cylinder(bm, (side * 3.77, 0, BAR_Z), 0.24, 0.16, "X", 16)  # the clip outside the plates


objects += [
    B.piece("FloatBarbell_Bar", GOLD, board_bar),
    B.piece("FloatBarbell_PlatesBig", GOLD_DEEP, board_plates("PlatesBig")),
    B.piece("FloatBarbell_PlatesMid", GOLD, board_plates("PlatesMid")),
    B.piece("FloatBarbell_PlatesSmall", GOLD_DEEP, board_plates("PlatesSmall")),
    B.piece("FloatBarbell_Collars", GOLD, board_collars),
]

objects += [
    B.piece("ClassBoard_Posts", STONE, board_posts),
    B.piece("ClassBoard_Frame", OAK, board_frame),
    B.piece("ClassBoard_Screen", SCREEN, board_screen, smooth=False),
    B.piece("ClassBoard_Back", STONE, board_back, smooth=False),
    B.piece("ClassBoard_Cap", TERRA, board_cap),
    B.piece("ClassBoard_Trim", BRASS, board_trim, smooth=False),
    B.piece("ClassBoard_Glow", WARMGLOW, board_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- SinglePodium
SP_TOP = 2.9


def single_base(bm):
    rbox(bm, (-2.4, -2.4, 0.0), (2.4, 2.4, 0.3), 0.06)


def single_step(bm):
    rbox(bm, (-1.7, -1.7, 0.3), (1.7, 1.7, SP_TOP), 0.12, 2)


def single_band(bm):
    H.span(bm, (-1.65, -1.75, SP_TOP - 0.36), (1.65, -1.7, SP_TOP - 0.24))


def single_star(bm):
    pts = []
    for k in range(10):
        r = 0.62 if k % 2 == 0 else 0.26
        a = math.pi / 2 + k * math.pi / 5
        pts.append((r * math.cos(a), 1.35 + r * math.sin(a)))
    tmp = bmesh.new()
    face = tmp.faces.new([tmp.verts.new((px, -1.71, pz)) for px, pz in pts])
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, -0.06, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)
    H.span(bm, (-1.72, -1.72, SP_TOP - 0.1), (1.72, 1.72, SP_TOP - 0.04))  # the trim round the top


objects += [
    B.piece("SinglePodium_Base", GRANITE, single_base),
    B.piece("SinglePodium_Step", STONE, single_step),
    B.piece("SinglePodium_Band", TERRA, single_band, smooth=False),
    B.piece("SinglePodium_Brass", BRASS, single_star, smooth=False),
]

layout = {"ChampPodium": (-14, 0), "ClassBoard": (0, 0), "SinglePodium": (14, 0), "FloatBarbell": (28, 0)}
for ob in objects:
    dx, dy = layout[ob.name.split("_")[0]]
    ob.location.x += dx
    ob.location.y += dy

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
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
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
    for suffix, eye, target in (("_All", (0, -30, 10), (0, 0, 4)), ("_Single", (14, -9, 3), (14, 0, 1.5)),
                                ("_Podium", (-14, -9, 3.5), (-14, 0, 1)), ("_Back", (0, 18, 7), (0, 0, 5)),
                                ("_Barbell", (30, -9, 3.5), (28, 0, 0.9))):
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {}
for ob in objects:
    item = ob.name.split("_")[0]
    tris[item] = tris.get(item, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("CampusWalk_01 triangles per item:", tris, "total", sum(tris.values()))
for item in sorted({ob.name.split("_")[0] for ob in objects}):
    obs = [ob for ob in objects if ob.name.startswith(item + "_")]
    lo = [min((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    hi = [max((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    print("SIZE", item, [round(hi[i] - lo[i], 2) for i in range(3)], "centre",
          [round((hi[i] + lo[i]) / 2 - (layout[item] + (0,))[i], 3) for i in range(3)])
print("DONE")
