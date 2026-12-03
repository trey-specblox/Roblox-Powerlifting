# Builds CommProps_02: the Community Center's stage 3 pieces (2026-12-03, GAME_DESIGN 44.6; user: "Give the lounge a
# two story, The second story is where i can put more leaderboards and like a hall of fame ... The random trees are
# extremely out of place"). Placed by src/server/World/CommunityCentre.luau from CommunityCentreConfig (alongside
# CommProps_01, which is unchanged).
#
#   PlateSculpture   the centrepiece of each atrium ring bench (instead of the trees): a granite plinth with CENTRAL on
#                    two faces, a twisting tower of bronze bumper plates on it, a loaded bar resting on top
#   HallOfFame       the upper floor's back wall display: warm timber slats, a terracotta band with HALL OF FAME in
#                    brass, 12 gold portrait frames in two rows, each with a brass name plaque under it, picture lights.
#                    HallOfFame_Portrait1..12 and HallOfFame_Plaque1..12 are separate pieces: the game draws on them
#   BoardWide        a 12 x 7 leaderboard on the side wall: timber frame, terracotta cap with a brass trim line, a
#                    screen (the game draws the board), a warm light under it
#   BoardTall        the same, 5 x 7.5, for the walls between the front windows
#   SignHallOfFame   the zone sign under the Hall of Fame's balcony (like CommProps_01's SignTrading / SignLounge)
#   StatuePlinth     the Hall of Fame's statue stand: stepped granite, brass trim, a brass name plaque (the game writes on
#                    StatuePlinth_Plaque)
#
# 1 unit = 1 stud; each item stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game
# paints them (StarterGymConfig.PropColourways).
#
#   blender -b --python art/scripts/build_community_centre_props_02.py -- <out.blend> <out.glb> <preview.png>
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

B = H.Builder("CommProps_02")
EDGE = 0.08


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours only (the game paints every piece).
GRANITE = mat("CQ_Granite", (58, 56, 60), roughness=0.5)
BRONZE = mat("CQ_Bronze", (150, 102, 56), metallic=0.85, roughness=0.35)
BRASS = mat("CQ_Brass", (214, 170, 84), metallic=0.9, roughness=0.3)
OAK = mat("CQ_Oak", (176, 124, 78), roughness=0.7)
TERRA = mat("CQ_Terra", (181, 69, 27))
CREAM = mat("CQ_Cream", (243, 223, 185), roughness=0.8)
SCREEN = mat("CQ_Screen", (40, 30, 24), roughness=0.3)
SILHOUETTE = mat("CQ_Silhouette", (110, 82, 58), roughness=0.8)
ENGRAVE = mat("CQ_Engrave", (74, 42, 18), roughness=0.6)
WARMGLOW = mat("CQ_WarmGlow", (255, 214, 160), emission=(255, 214, 160))

objects = []


def rbox(bm, low, high, bevel=EDGE, segments=1):
    low, high = Vector(map(min, low, high)), Vector(map(max, low, high))
    H.rounded_box(bm, (low + high) / 2, high - low, bevel, segments)


def front_text(bm, text, size, x, y_front, z, extrude=0.03):
    """Text on a face looking toward -Y (readable from the front)."""
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x + tx, y_front - d, z + up)))


def back_text(bm, text, size, x, y_back, z, extrude=0.03):
    """Text on a face looking toward +Y (readable from behind)."""
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x - tx, y_back + d, z + up)))


def flat_y(bm, outline_xz, y0, y1):
    """A flat (x, z) outline pushed along y from y0 to y1 (a shape on a wall facing -Y), normals outward."""
    tmp = bmesh.new()
    face = tmp.faces.new([tmp.verts.new((x, y0, z)) for x, z in outline_xz])
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, y1 - y0, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def ellipse(cx, cz, rx, rz, n=20, a0=0.0, a1=2 * math.pi):
    return [(cx + rx * math.cos(a0 + (a1 - a0) * k / n), cz + rz * math.sin(a0 + (a1 - a0) * k / n))
            for k in range(n + (0 if a1 - a0 >= 2 * math.pi - 1e-6 else 1))]


def plate(bm, centre, radius, thick, axis="Z", segments=16):
    """A bumper plate: a disc with a raised rim and hub (lathe), lying along `axis` (Z = flat on the ground)."""
    r, t = radius, thick
    outline = [(0.25, -t / 2), (r * 0.32, -t / 2), (r * 0.36, -t * 0.38), (r * 0.9, -t * 0.38), (r, -t / 2),
               (r, t / 2), (r * 0.9, t * 0.38), (r * 0.36, t * 0.38), (r * 0.32, t / 2), (0.25, t / 2)]
    tmp = bmesh.new()
    H.lathe_z(tmp, outline, segments)
    if axis == "X":
        bmesh.ops.rotate(tmp, verts=tmp.verts[:], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi / 2, 3, "Y"))
    bmesh.ops.translate(tmp, verts=tmp.verts[:], vec=Vector(centre))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


# ---------------------------------------------------------------------------------------------- PlateSculpture
PLINTH_H = 1.4
# The tower: (radius, thickness, x offset, y offset): the stack twists and leans a little as it rises.
TOWER = [(1.75, 0.6, 0.0, 0.0), (1.75, 0.6, 0.12, 0.08), (1.6, 0.55, 0.24, 0.22), (1.5, 0.5, 0.26, 0.42),
         (1.4, 0.48, 0.14, 0.6), (1.3, 0.45, -0.04, 0.68), (1.15, 0.42, -0.22, 0.6), (1.0, 0.4, -0.3, 0.42)]


def tower_top():
    return PLINTH_H + sum(t for _, t, _, _ in TOWER)


def sculpture_plinth(bm):
    # Half 1.8: its corners (2.55 out) stay inside the ring bench's soil (radius 2.65) at any turn.
    rbox(bm, (-1.8, -1.8, 0.0), (1.8, 1.8, PLINTH_H), 0.3, 2)


def sculpture_letters(bm):
    front_text(bm, "CENTRAL", 0.5, 0.0, -1.8, 0.45, 0.03)
    back_text(bm, "CENTRAL", 0.5, 0.0, 1.8, 0.45, 0.03)


def sculpture_bronze(bm):
    z = PLINTH_H
    for r, t, ox, oy in TOWER:
        plate(bm, (ox, oy, z + t / 2), r, t)
        z += t
    # The bar through the stack's middle (a short post), and the loaded bar lying across the top.
    H.cylinder(bm, (0.0, 0.3, (PLINTH_H + z) / 2), 0.22, z - PLINTH_H + 0.2, segments=12)
    top = z + 0.25
    H.cylinder(bm, (-0.3, 0.4, top), 0.12, 7.4, axis="X", segments=10)
    for sgn in (1, -1):
        H.cylinder(bm, (-0.3 + sgn * 2.95, 0.4, top), 0.2, 1.4, axis="X", segments=10)  # the sleeves
        plate(bm, (-0.3 + sgn * 2.6, 0.4, top), 1.15, 0.32, axis="X")
        plate(bm, (-0.3 + sgn * 2.95, 0.4, top), 0.95, 0.28, axis="X")
        H.cylinder(bm, (-0.3 + sgn * 3.25, 0.4, top), 0.26, 0.14, axis="X", segments=10)  # the collars


objects += [
    B.piece("PlateSculpture_Plinth", GRANITE, sculpture_plinth),
    B.piece("PlateSculpture_Letters", BRASS, sculpture_letters, smooth=False),
    B.piece("PlateSculpture_Bronze", BRONZE, sculpture_bronze),
]

# ---------------------------------------------------------------------------------------------- HallOfFame
HW, HH = 26.0, 10.5  # width, height (the upper floor's back wall between the stair's arrival and the arcade)
COLS = [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]
ROWS = [5.0, 1.45]  # the frames' bottoms; each frame 2.8 x 2.6, its plaque 0.65 under it
FW, FH = 2.8, 2.6


def hof_panel(bm):
    H.span(bm, (-HW / 2, 0.0, 0.0), (HW / 2, 0.3, HH))
    # Vertical slats over the board (warm timber texture).
    x = -HW / 2 + 0.3
    while x < HW / 2 - 0.3:
        H.span(bm, (x - 0.18, -0.12, 0.0), (x + 0.18, 0.0, 8.3))
        x += 0.8


def hof_band(bm):
    rbox(bm, (-HW / 2, -0.3, 8.3), (HW / 2, 0.0, 10.0), 0.06)


def hof_letters(bm):
    front_text(bm, "HALL OF FAME", 1.15, 0.0, -0.3, 9.15, 0.04)


def hof_frames(bm):
    for z0 in ROWS:
        for x in COLS:
            x0, x1, z1 = x - FW / 2, x + FW / 2, z0 + FH
            t = 0.22
            rbox(bm, (x0, -0.32, z0), (x1, -0.12, z0 + t), 0.04)
            rbox(bm, (x0, -0.32, z1 - t), (x1, -0.12, z1), 0.04)
            rbox(bm, (x0, -0.32, z0 + t - 0.02), (x0 + t, -0.12, z1 - t + 0.02), 0.04)
            rbox(bm, (x1 - t, -0.32, z0 + t - 0.02), (x1, -0.12, z1 - t + 0.02), 0.04)
    # Two brass stars at the ends of the band (champions' marks).
    for x in (-HW / 2 + 1.3, HW / 2 - 1.3):
        pts = []
        for k in range(10):
            r = 0.55 if k % 2 == 0 else 0.23
            a = math.pi / 2 + k * math.pi / 5
            pts.append((x + r * math.cos(a), 9.15 + r * math.sin(a)))
        tmp = bmesh.new()
        face = tmp.faces.new([tmp.verts.new((px, -0.3, pz)) for px, pz in pts])
        ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
        moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
        bmesh.ops.translate(tmp, verts=moved, vec=(0, -0.06, 0))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        H._merge(bm, tmp)


def hof_glow(bm):
    # A slim picture light over each frame.
    for z0 in ROWS:
        for x in COLS:
            H.span(bm, (x - 0.9, -0.5, z0 + FH + 0.12), (x + 0.9, -0.2, z0 + FH + 0.24))


objects += [
    B.piece("HallOfFame_Panel", OAK, hof_panel, smooth=False),
    B.piece("HallOfFame_Band", TERRA, hof_band, smooth=False),
    B.piece("HallOfFame_Letters", BRASS, hof_letters, smooth=False),
    B.piece("HallOfFame_Frames", BRASS, hof_frames, smooth=False),
    B.piece("HallOfFame_Glow", WARMGLOW, hof_glow, smooth=False),
]
n = 0
for z0 in ROWS:
    for x in COLS:
        n += 1

        def portrait(bm, x=x, z0=z0):
            H.span(bm, (x - FW / 2 + 0.2, -0.16, z0 + 0.2), (x + FW / 2 - 0.2, -0.12, z0 + FH - 0.2))

        def plaque(bm, x=x, z0=z0):
            rbox(bm, (x - 1.2, -0.24, z0 - 0.62), (x + 1.2, -0.12, z0 - 0.12), 0.03)

        objects += [
            B.piece("HallOfFame_Portrait%d" % n, SCREEN, portrait, smooth=False),
            B.piece("HallOfFame_Plaque%d" % n, BRASS, plaque, smooth=False),
        ]


# The placeholders until there are champions (modelled, not screens: 108 screens were far over the world-screen budget,
# Studio 2026-12-03): a cream oval with a silhouette in every frame (the plaques stay plain: engraved writing on all 12 was 17,736 triangles).
def hof_ovals(bm):
    for z0 in ROWS:
        for x in COLS:
            flat_y(bm, ellipse(x, z0 + 1.3, 0.85, 1.0), -0.2, -0.16)


def hof_silhouettes(bm):
    for z0 in ROWS:
        for x in COLS:
            flat_y(bm, ellipse(x, z0 + 1.62, 0.3, 0.3, 14), -0.24, -0.2)
            flat_y(bm, ellipse(x, z0 + 0.55, 0.5, 0.5, 12, 0.0, math.pi), -0.24, -0.2)


objects += [
    B.piece("HallOfFame_Ovals", CREAM, hof_ovals, smooth=False),
    B.piece("HallOfFame_Silhouettes", SILHOUETTE, hof_silhouettes, smooth=False),
]


# ---------------------------------------------------------------------------------------------- StatuePlinth
# The Hall of Fame's statue stand (the user: "an actual hall, where i could put statues"): a stepped granite base, a
# tall plinth, a brass trim at its top and a brass name plaque on its front (StatuePlinth_Plaque: the game writes the
# name on it). The statue (or a champion's trophy until there is one) stands on its top, 3.2 up.
SP_TOP = 3.2


def plinth_stone(bm):
    rbox(bm, (-2.1, -2.1, 0.0), (2.1, 2.1, 0.45), 0.08)
    rbox(bm, (-1.7, -1.7, 0.45), (1.7, 1.7, SP_TOP - 0.25), 0.12, 2)
    rbox(bm, (-1.9, -1.9, SP_TOP - 0.25), (1.9, 1.9, SP_TOP), 0.08)


def plinth_trim(bm):
    H.span(bm, (-1.72, -1.72, SP_TOP - 0.45), (1.72, 1.72, SP_TOP - 0.38))


def plinth_plaque(bm):
    rbox(bm, (-1.25, -1.78, 1.2), (1.25, -1.68, 2.2), 0.03)


def plinth_text(bm):
    front_text(bm, "CHAMPION", 0.36, 0.0, -1.78, 1.53, 0.02)


objects += [
    B.piece("StatuePlinth_Stone", GRANITE, plinth_stone),
    B.piece("StatuePlinth_Trim", BRASS, plinth_trim, smooth=False),
    B.piece("StatuePlinth_Plaque", BRASS, plinth_plaque, smooth=False),
    B.piece("StatuePlinth_Text", ENGRAVE, plinth_text, smooth=False),
]


# ---------------------------------------------------------------------------------------------- Boards
def board(item, w, h):
    def frame(bm):
        rbox(bm, (-w / 2, 0.0, 0.0), (w / 2, 0.35, h), 0.12, 2)

    def screen(bm):
        H.span(bm, (-w / 2 + 0.35, -0.04, 0.35), (w / 2 - 0.35, 0.0, h - 0.95))

    def cap(bm):
        rbox(bm, (-w / 2 - 0.2, -0.25, h - 0.8), (w / 2 + 0.2, 0.4, h + 0.15), 0.1, 2)

    def trim(bm):
        H.span(bm, (-w / 2 - 0.1, -0.29, h - 0.5), (w / 2 + 0.1, -0.25, h - 0.42))

    def glow(bm):
        H.span(bm, (-w / 2 + 0.4, -0.3, -0.18), (w / 2 - 0.4, 0.2, -0.06))

    return [
        B.piece(item + "_Frame", OAK, frame),
        B.piece(item + "_Screen", SCREEN, screen, smooth=False),
        B.piece(item + "_Cap", TERRA, cap),
        B.piece(item + "_Trim", BRASS, trim, smooth=False),
        B.piece(item + "_Glow", WARMGLOW, glow, smooth=False),
    ]


objects += board("BoardWide", 12.0, 7.0)
objects += board("BoardTall", 5.0, 7.5)


# ---------------------------------------------------------------------------------------------- SignHallOfFame
def sign_board(bm):
    rbox(bm, (-8.0, -0.4, 0.0), (8.0, 0.0, 2.8), 0.15, 2)


def sign_words(bm):
    front_text(bm, "HALL OF FAME", 1.45, 0.0, -0.4, 1.45)


def sign_glow(bm):
    H.span(bm, (-7.6, -0.44, 0.28), (7.6, -0.4, 0.4))


objects += [
    B.piece("SignHallOfFame_Board", TERRA, sign_board, smooth=False),
    B.piece("SignHallOfFame_Text", CREAM, sign_words, smooth=False),
    B.piece("SignHallOfFame_Glow", WARMGLOW, sign_glow, smooth=False),
]

# Lay the items out for the previews (the game places each item by its own bounds).
layout = {"PlateSculpture": (-22, 0), "HallOfFame": (8, 10), "BoardWide": (-8, -12), "BoardTall": (8, -12),
          "SignHallOfFame": (30, 0), "StatuePlinth": (-34, 0)}
for ob in objects:
    item = ob.name.split("_")[0]
    dx, dy = layout[item]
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
    camera.data.clip_end = 2000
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
    shots = (
        ("_All", (0, -48, 20), (2, 4, 5)),
        ("_Sculpture", (-16, -9, 6), (-22, 0, 5)),
        ("_HallOfFame", (8, -8, 6), (8, 10, 5)),
        ("_Boards", (0, -26, 5), (0, -12, 4)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {}
for ob in objects:
    item = ob.name.split("_")[0]
    tris[item] = tris.get(item, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("CommProps_02 triangles per item:", tris, "total", sum(tris.values()))
for item in sorted({ob.name.split("_")[0] for ob in objects}):
    obs = [ob for ob in objects if ob.name.startswith(item + "_")]
    lo = [min((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    hi = [max((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    print("SIZE", item, [round(hi[i] - lo[i], 2) for i in range(3)], "centre",
          [round((hi[i] + lo[i]) / 2 - (layout[item] + (0,))[i], 3) for i in range(3)])
print("DONE")
