# Builds Campus_02: the campus street furniture and planting kit (2026-12-02, campus redo step 2; References/Realistic
# Map Study.md step 19: "empty streets look like a model": lamps, benches, bins, bollards, planters, signs along every
# path, made in Blender at real size; step 15: every hard edge rounded a little so it catches the light).
# One mesh per repeated object; the game paints each piece from StarterGymConfig.PropColourways (many colours, never
# just red and black) and places them along the paths (src/server/World/CampusDressing.luau).
#
#   StreetLamp    15-stud post-top lantern on a slim tapered pole, with a hanging CENTRAL banner on a bracket.
#   ParkBench     7.5-stud timber-slat bench on three cast end frames (seat 2 studs up, as the pavilion bench).
#   LitterBin     round street bin with a domed lid and a coloured band.
#   Bollard       short round bollard with a glowing ring near the top.
#   Planter       6 x 6 raised planter box with soil inside (a shrub or small tree goes in it).
#   Hedge         8-stud clipped hedge, lumpy so it does not read as a box (laid end to end, turned at random).
#   Shrub         round bush of leafy lumps for beds and building fronts.
#   FlowerBed     8 x 4 bed: stone edge, soil, low leaves and three colours of flowers (each bed its own colours).
#   CafeSet       round table, four chairs and a market umbrella (the plaza's seating).
#   Fingerpost    way-finding post; FingerArrow is one blank arrow board the game turns per direction and writes on.
#   BikeRack      three steel hoops.
#
# Scale as the gym's props (1 unit = 1 stud; the blocky lifters are about 5.5 studs tall). Axes and names as in
# prop_helpers.py: each item stands on z = 0 with its front toward -Y; objects are "<Item>_<Piece>" with ONE material.
#
#   blender -b --python art/scripts/build_campus_02.py -- <out.blend> <out.glb> <preview.png>
# Then, before uploading: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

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

B = H.Builder("Campus_02")
EDGE = 0.1  # the rounded edge on every box (2.5 cm at 0.225 m a stud)


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours only: the game paints every piece from StarterGymConfig.PropColourways.
IRON = mat("C2_Iron", (38, 52, 46), metallic=0.5, roughness=0.45)  # dark green-black street iron
STEEL = mat("C2_Steel", (176, 180, 186), metallic=0.8, roughness=0.3)
GLASS = mat("C2_Glass", (255, 226, 170), emission=(255, 214, 150))
NAVY = mat("C2_Navy", (30, 48, 98))
WHITE = mat("C2_White", (236, 234, 228))
TIMBER = mat("C2_Timber", (168, 116, 70))
CONCRETE = mat("C2_Concrete", (196, 192, 184), roughness=0.85)
SOIL = mat("C2_Soil", (62, 44, 32), roughness=1.0)
LEAF = mat("C2_Leaf", (64, 108, 48), roughness=0.9)
LEAF_DARK = mat("C2_LeafDark", (44, 84, 40), roughness=0.9)
STONE = mat("C2_Stone", (150, 146, 138), roughness=0.9)
PINK = mat("C2_Pink", (232, 92, 150))
YELLOW = mat("C2_Yellow", (246, 204, 58))
LILAC = mat("C2_Lilac", (160, 120, 220))
CREAM = mat("C2_Cream", (240, 228, 200))
TEAL = mat("C2_Teal", (36, 140, 140))

objects = []
rng = random.Random(20261202)


def rbox(bm, low, high, bevel=EDGE, segments=1):
    """A box between two corners with lightly rounded edges."""
    low, high = Vector(map(min, low, high)), Vector(map(max, low, high))
    H.rounded_box(bm, (low + high) / 2, high - low, bevel, segments)


def prism_y(bm, outline_xz, y0, y1):
    """A flat shape (x, z outline, any winding) pushed from y0 to y1, faces outward."""
    tmp = bmesh.new()
    front = [tmp.verts.new((x, y0, z)) for x, z in outline_xz]
    face = tmp.faces.new(front)
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, y1 - y0, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


# ---------------------------------------------------------------------------------------------- StreetLamp
POLE_H = 13.6


def lamp_pole(bm):
    rbox(bm, (-0.7, -0.7, 0), (0.7, 0.7, 1.0), 0.15, 2)  # base plinth
    H.cylinder(bm, (0, 0, 1.0 + 0.3), 0.42, 0.6, segments=12)  # collar
    H.cylinder(bm, (0, 0, 1.6 + (POLE_H - 1.6) / 2), 0.3, POLE_H - 1.6, segments=12, radius2=0.2)
    H.cylinder(bm, (0, 0, POLE_H + 0.15), 0.42, 0.3, segments=12)  # the lantern's seat
    # The banner bracket: two short arms out toward +X.
    for z in (8.2, 12.4):
        H.cylinder(bm, (1.05, 0, z), 0.08, 1.9, axis="X", segments=6)


def lamp_head(bm):
    # A tapered cap with a small finial, over the glass, and a ring under it.
    H.cylinder(bm, (0, 0, POLE_H + 0.4), 0.95, 0.2, segments=16)
    H.cylinder(bm, (0, 0, POLE_H + 2.15), 1.35, 0.3, segments=16)
    H.cylinder(bm, (0, 0, POLE_H + 2.7), 1.25, 0.8, segments=16, radius2=0.35)
    H.cylinder(bm, (0, 0, POLE_H + 3.25), 0.16, 0.3, segments=8)
    # Four slim frame bars round the glass.
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        H.cylinder(bm, (0.98 * math.cos(a), 0.98 * math.sin(a), POLE_H + 1.25), 0.07, 1.6, segments=6)


def lamp_glass(bm):
    H.cylinder(bm, (0, 0, POLE_H + 1.25), 0.85, 1.5, segments=16, radius2=1.05)


def lamp_banner(bm):
    # A hanging banner between the bracket arms, its bottom cut into a V.
    prism_y(bm, [(0.35, 12.3), (2.05, 12.3), (2.05, 8.4), (1.2, 7.8), (0.35, 8.4)], -0.06, 0.06)


def banner_text(bm):
    # CENTRAL up the banner on both faces, reading bottom to top from each side.
    size, mid_x, mid_z = 0.7, 1.2, 10.45
    B.add_text(bm, "CENTRAL", size, 0.02, lambda x, up, depth: Vector((mid_x - up, -0.06 - depth, mid_z + x)))
    B.add_text(bm, "CENTRAL", size, 0.02, lambda x, up, depth: Vector((mid_x + up, 0.06 + depth, mid_z + x)))


objects += [
    B.piece("StreetLamp_Pole", IRON, lamp_pole),
    B.piece("StreetLamp_Head", IRON, lamp_head),
    B.piece("StreetLamp_Glass", GLASS, lamp_glass),
    B.piece("StreetLamp_Banner", NAVY, lamp_banner, smooth=False),
    B.piece("StreetLamp_BannerText", WHITE, banner_text, smooth=False),
]

# ---------------------------------------------------------------------------------------------- ParkBench
BL, SEAT_Z = 7.5, 2.0


def bench_slats(bm):
    for k in range(3):  # seat slats, front to back
        y = -0.85 + k * 0.62
        rbox(bm, (-BL / 2, y - 0.25, SEAT_Z - 0.18), (BL / 2, y + 0.25, SEAT_Z))
    for k in range(2):  # back slats, leaning back a little
        z = SEAT_Z + 0.75 + k * 0.75
        y = 0.75 + 0.12 * k
        rbox(bm, (-BL / 2, y - 0.1, z - 0.26), (BL / 2, y + 0.12, z + 0.26))


def bench_frames(bm):
    for x in (-BL / 2 + 0.5, 0.0, BL / 2 - 0.5):
        rbox(bm, (x - 0.14, -1.05, 0), (x + 0.14, -0.75, SEAT_Z - 0.18))  # front leg
        rbox(bm, (x - 0.14, 0.55, 0), (x + 0.14, 0.95, SEAT_Z + 1.9))  # back leg, up behind the back slats
        rbox(bm, (x - 0.14, -1.05, SEAT_Z - 0.4), (x + 0.14, 0.95, SEAT_Z - 0.18))  # seat rail
        if x != 0.0:  # arm rests on the ends
            rbox(bm, (x - 0.16, -1.1, SEAT_Z + 0.9), (x + 0.16, 0.7, SEAT_Z + 1.12))
            rbox(bm, (x - 0.12, -1.0, SEAT_Z - 0.18), (x + 0.12, -0.8, SEAT_Z + 0.9))


objects += [
    B.piece("ParkBench_Slats", TIMBER, bench_slats, smooth=False),
    B.piece("ParkBench_Frame", IRON, bench_frames, smooth=False),
]

# ---------------------------------------------------------------------------------------------- LitterBin


def bin_body(bm):
    H.lathe_z(bm, [(0.0, 0.0), (0.8, 0.0), (0.92, 0.15), (0.98, 2.6), (0.0, 2.6)], 20)


def bin_lid(bm):
    H.lathe_z(bm, [(0.0, 2.55), (1.08, 2.55), (1.08, 2.8), (0.8, 3.05), (0.3, 3.2), (0.0, 3.22)], 20)


def bin_band(bm):
    H.lathe_z(bm, [(0.0, 1.7), (1.02, 1.7), (1.02, 2.15), (0.0, 2.15)], 20)


objects += [
    B.piece("LitterBin_Body", IRON, bin_body),
    B.piece("LitterBin_Lid", STEEL, bin_lid),
    B.piece("LitterBin_Band", TEAL, bin_band),
]

# ---------------------------------------------------------------------------------------------- Bollard


def bollard_post(bm):
    H.lathe_z(bm, [(0.0, 0.0), (0.5, 0.0), (0.5, 0.15), (0.42, 0.3), (0.42, 1.9), (0.0, 1.9)], 14)
    H.lathe_z(bm, [(0.0, 2.2), (0.42, 2.2), (0.42, 2.45), (0.3, 2.62), (0.0, 2.68)], 14)


def bollard_glow(bm):
    H.lathe_z(bm, [(0.0, 1.9), (0.4, 1.9), (0.4, 2.2), (0.0, 2.2)], 14)


objects += [
    B.piece("Bollard_Post", IRON, bollard_post),
    B.piece("Bollard_Glow", GLASS, bollard_glow),
]

# ---------------------------------------------------------------------------------------------- Planter
PS, PH = 6.0, 2.4


def planter_box(bm):
    t = 0.45
    rbox(bm, (-PS / 2, -PS / 2, 0), (PS / 2, -PS / 2 + t, PH), 0.12, 2)
    rbox(bm, (-PS / 2, PS / 2 - t, 0), (PS / 2, PS / 2, PH), 0.12, 2)
    rbox(bm, (-PS / 2, -PS / 2 + t - 0.05, 0), (-PS / 2 + t, PS / 2 - t + 0.05, PH), 0.12, 2)
    rbox(bm, (PS / 2 - t, -PS / 2 + t - 0.05, 0), (PS / 2, PS / 2 - t + 0.05, PH), 0.12, 2)


def planter_soil(bm):
    # Fills the box up to 0.35 below the rim (its edges tucked 0.05 into the walls, its top its own plane).
    H.span(bm, (-PS / 2 + 0.4, -PS / 2 + 0.4, 0.1), (PS / 2 - 0.4, PS / 2 - 0.4, PH - 0.35))


objects += [
    B.piece("Planter_Box", CONCRETE, planter_box),
    B.piece("Planter_Soil", SOIL, planter_soil, smooth=False),
]

# ---------------------------------------------------------------------------------------------- FlowerBed
FL, FW = 8.0, 4.0


def bed_edge(bm):
    # A ring of rounded edging stones round the bed.
    n_long, n_short = 8, 4
    for k in range(n_long):
        x0 = -FL / 2 + k * FL / n_long
        for y in (-FW / 2, FW / 2 - 0.4):
            rbox(bm, (x0 + 0.04, y, 0), (x0 + FL / n_long - 0.04, y + 0.4, 0.5), 0.1, 1)
    for k in range(n_short):
        y0 = -FW / 2 + 0.4 + k * (FW - 0.8) / n_short
        for x in (-FL / 2, FL / 2 - 0.4):
            rbox(bm, (x, y0 + 0.04, 0), (x + 0.4, y0 + (FW - 0.8) / n_short - 0.04, 0.5), 0.1, 1)


def bed_soil(bm):
    H.span(bm, (-FL / 2 + 0.35, -FW / 2 + 0.35, 0.05), (FL / 2 - 0.35, FW / 2 - 0.35, 0.3))


objects += [
    B.piece("FlowerBed_Edge", STONE, bed_edge),
    B.piece("FlowerBed_Soil", SOIL, bed_soil, smooth=False),

    # (The bed's plants come from the leaf-card foliage set.)

]

# ---------------------------------------------------------------------------------------------- CafeSet
CHAIRS = [(math.cos(a), math.sin(a), a) for a in (math.pi / 4 + k * math.pi / 2 for k in range(4))]


def cafe_table(bm):
    H.cylinder(bm, (0, 0, 0.06), 1.0, 0.12, segments=16)
    H.cylinder(bm, (0, 0, 1.3), 0.14, 2.4, segments=10)


def cafe_top(bm):
    H.cylinder(bm, (0, 0, 2.6), 1.7, 0.16, segments=20)


def cafe_chairs(bm):
    for cx, cy, a in CHAIRS:
        centre = Vector((cx * 2.6, cy * 2.6, 0))
        turn = Matrix.Rotation(a + math.pi / 2, 4, "Z")  # each chair faces the table
        # seat, back, four legs (in the chair's own frame: front toward the table)
        parts = [((0, 0, 1.85), (1.5, 1.4, 0.16)), ((0, -0.66, 2.75), (1.5, 0.14, 1.6))]
        for lx in (-0.62, 0.62):
            for ly in (-0.58, 0.58):
                parts.append(((lx, ly, 0.9), (0.12, 0.12, 1.8)))
        for c, s in parts:
            H.rounded_box(bm, centre + (turn @ Vector(c)), s, 0.05, 1, turn)


def cafe_pole(bm):
    H.cylinder(bm, (0, 0, 2.7 + 3.4), 0.1, 6.8, segments=8)
    H.cylinder(bm, (0, 0, 9.85), 0.16, 0.4, segments=8)


def cafe_canopy(bm):
    # An eight-sided umbrella: a shallow cone over a short skirt.
    tmp = bmesh.new()
    n, r, z0, z1 = 8, 4.6, 8.3, 9.6
    rim = [tmp.verts.new((r * math.cos(2 * math.pi * k / n), r * math.sin(2 * math.pi * k / n), z0)) for k in range(n)]
    skirt = [tmp.verts.new((v.co.x, v.co.y, z0 - 0.45)) for v in rim]
    top = tmp.verts.new((0, 0, z1))
    under = tmp.verts.new((0, 0, z0 - 0.2))
    for k in range(n):
        a, b = rim[k], rim[(k + 1) % n]
        sa, sb = skirt[k], skirt[(k + 1) % n]
        tmp.faces.new((a, b, top))
        tmp.faces.new((sa, sb, b, a))
        tmp.faces.new((sb, sa, under))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


objects += [
    B.piece("CafeSet_Table", IRON, cafe_table),
    B.piece("CafeSet_Top", WHITE, cafe_top),
    B.piece("CafeSet_Chairs", TEAL, cafe_chairs, smooth=False),
    B.piece("CafeSet_Pole", STEEL, cafe_pole),
    B.piece("CafeSet_Canopy", CREAM, cafe_canopy, smooth=False),
]

# ---------------------------------------------------------------------------------------------- Fingerpost


def finger_post(bm):
    rbox(bm, (-0.3, -0.3, 0), (0.3, 0.3, 11.0), 0.08, 1)
    H.cylinder(bm, (0, 0, 11.15), 0.42, 0.3, segments=12)
    H.sphere(bm, (0, 0, 11.45), 0.3, segments=10, rings=6)


def finger_arrow(bm):
    # One blank board 6.4 long, its point toward +X, starting at the post (x = 0); the game writes on both faces.
    prism_y(bm, [(0.3, -0.6), (5.6, -0.6), (6.4, 0.0), (5.6, 0.6), (0.3, 0.6)], -0.14, 0.14)


objects += [
    B.piece("Fingerpost_Post", IRON, finger_post, smooth=False),
    B.piece("FingerArrow_Board", NAVY, finger_arrow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- BikeRack


def bike_hoops(bm):
    for y in (-2.4, 0.0, 2.4):
        H.torus(bm, (0, y, 1.4), 1.3, 0.1, plane="XZ", segments=14, sides=8, arc=math.pi)
        for x in (-1.3, 1.3):
            H.cylinder(bm, (x, y, 0.7), 0.1, 1.42, segments=8)


objects += [B.piece("BikeRack_Hoops", STEEL, bike_hoops)]

# Lay the items out in a row for the previews (the game splits the file into items by name and places each by its
# own bounds, so these positions do not matter there).
layout = {"StreetLamp": 0, "ParkBench": 7, "LitterBin": 14, "Bollard": 18, "Planter": 24,
          "FlowerBed": 36, "CafeSet": 65, "Fingerpost": 78, "FingerArrow": 78, "BikeRack": 90}
for ob in objects:
    item = ob.name.split("_")[0]
    ob.location.x += layout[item]
    if item == "FingerArrow":
        ob.location.z += 8.6

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    # Previews as Roblox draws it: one-sided faces.
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 35
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.55, 0.57, 0.6)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 700
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_All", (45, -105, 30), (45, 0, 5)),
        ("_LampBench", (9, -26, 10), (5, 0, 7)),
        ("_Banner", (1.2, -7, 10.5), (1.2, 0, 10.4)),
        ("_PostRack", (86, -20, 8), (84, 0, 5)),
        ("_Planting", (44, -18, 8), (42, 0, 1.5)),
        ("_Cafe", (78, -20, 10), (72, 0, 4)),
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
print("Campus_02 triangles per item:", tris, "total", sum(tris.values()))
print("DONE")
