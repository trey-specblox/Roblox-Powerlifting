# Builds LocalMeetHouse_01: the OUTSIDE of the Local & Regional meet building on the campus (GAME_DESIGN §46), after the
# user's photo of a real sports centre's front (References/Local Meet Room/Sports_centre_exterior_ref.png, 2026-12-12:
# "for the outside building"); the photo's centre name is not copied: the lettering is the game's own (CENTRAL).
#
#   - a long low brick building (the brick walls and the low-pitched standing-seam roof are textured PARTS in the game:
#     Poly Haven red_brick_03, the corrugated deck; drawn here only for the previews)
#   - in the middle the ENTRANCE BAY standing forward: clad in light ribbed metal up to its own front gable, two windows
#     high in it and the big blue letters CENTRAL / SPORTS CENTRE / LOCAL & REGIONAL MEETS
#   - a long cream CANOPY across the front on white columns, over two pairs of glass double doors with white frames
#   - windows along both brick wings, white fascia boards along the eaves, white gutters and downpipes
#
# Coordinates: 1 unit = 1 stud, the front toward -Y; the brick front wall's outer face at y = 0, the bay standing out to
# y = -7; x -65..65, depth to y = 96, ground z = 0. Objects "LocalMeetHouse_<Piece>", ONE material each; the game paints them.
#
#   blender -b --gpu-backend opengl --python art/scripts/build_local_meet_house_01.py -- <out.blend> <out.glb> <preview.png>
# Then: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("LocalMeetHouse_01")
P = H.Builder("LocalMeetHouse_01_PreviewOnly")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


BRICK = mat("LH_Brick", (150, 78, 58), roughness=0.9)
ROOF = mat("LH_Roof", (196, 200, 204), metallic=0.5, roughness=0.4)
CLAD = mat("LH_Cladding", (192, 196, 200), metallic=0.4, roughness=0.5)
CREAM = mat("LH_Cream", (232, 224, 198))
WHITE = mat("LH_White", (240, 240, 236))
GLASS = mat("LH_Glass", (120, 150, 170), roughness=0.05, alpha=0.6)
BLUE = mat("LH_Blue", (32, 86, 200))
CONCRETE = mat("LH_Concrete", (190, 188, 182), roughness=0.9)

W = 65.0  # half width
D = 96.0  # depth
EAVE, RIDGE = 28.0, 36.0  # the main roof: eaves front and back, ridge along X at y = D / 2
BAY_W = 22.0  # the entrance bay's half width
BAY_OUT = 7.0  # how far it stands forward
BAY_EAVE, BAY_RIDGE = 44.0, 52.0  # its front gable
CANOPY_Z = 15.0
DOOR_H = 12.0


# ------------------------------------------------------------------------------------------------- preview-only body
def build_body(bm):
    H.span(bm, (-W, 0, 0), (W, D, EAVE))
    H.span(bm, (-BAY_W, -BAY_OUT, 0), (BAY_W, 0.1, BAY_EAVE))


def build_roof(bm):
    for y0, y1 in ((0, D / 2), (D / 2, D)):
        steps = 6
        for k in range(steps):
            ya = y0 + (y1 - y0) * k / steps
            yb = y0 + (y1 - y0) * (k + 1) / steps
            za = EAVE + (RIDGE - EAVE) * (1 - abs(ya - D / 2) / (D / 2))
            zb = EAVE + (RIDGE - EAVE) * (1 - abs(yb - D / 2) / (D / 2))
            H.span(bm, (-W - 1, ya, min(za, zb)), (W + 1, yb, max(za, zb) + 0.6))


P.piece("Preview_Body", BRICK, build_body, smooth=False)
P.piece("Preview_Roof", ROOF, build_roof, smooth=False)


# ------------------------------------------------------------------------------------------------- the entrance bay
def build_cladding(bm):
    # ribbed metal over the bay's front above the canopy and its sides, ribs every 1.5 standing 0.15 proud
    y = -BAY_OUT - 0.05
    H.span(bm, (-BAY_W, y - 0.1, CANOPY_Z + 1.5), (BAY_W, y, BAY_EAVE))
    x = -BAY_W + 0.75
    while x < BAY_W:
        H.span(bm, (x - 0.12, y - 0.25, CANOPY_Z + 1.5), (x + 0.12, y - 0.1, BAY_EAVE))
        x += 1.5
    # the front gable triangle, in slices
    steps = 12
    for k in range(steps):
        xa = -BAY_W + 2 * BAY_W * k / steps
        xb = -BAY_W + 2 * BAY_W * (k + 1) / steps
        top = BAY_RIDGE - (BAY_RIDGE - BAY_EAVE) * min(abs(xa), abs(xb)) / BAY_W if xa * xb > 0 else BAY_RIDGE
        H.span(bm, (xa, y - 0.1, BAY_EAVE), (xb, y, top))
    # the bay's sides (cladding over the brick, from the canopy up)
    for s in (-1, 1):
        H.span(bm, (s * BAY_W, -BAY_OUT, CANOPY_Z + 1.5), (s * (BAY_W + 0.1), 0, BAY_EAVE))


def build_bay_roof(bm):
    # the bay's own pitched roof, ridge front to back, running back into the main roof
    length = BAY_OUT + 26
    for s in (-1, 1):
        span = math.hypot(BAY_W + 1, BAY_RIDGE - BAY_EAVE)
        tilt = math.atan2(BAY_RIDGE - BAY_EAVE, BAY_W + 1)
        from mathutils import Matrix
        rot = Matrix.Rotation(s * tilt, 4, "Y")  # (falls from the ridge toward the side)
        centre = Vector((s * (BAY_W + 1) / 2, -BAY_OUT - 0.8 + length / 2, (BAY_EAVE + BAY_RIDGE) / 2 + 0.3))
        H.box(bm, centre, (span + 0.6, length, 0.6), rot)


def build_bay_back(bm):
    # (the bay's walls above the main roof, behind its cladded front: brick-coloured, closing the bay's box)
    for s in (-1, 1):
        H.span(bm, (s * BAY_W, 0, EAVE), (s * (BAY_W - 0.6), 26, BAY_EAVE))
    H.span(bm, (-BAY_W, 25.4, EAVE), (BAY_W, 26, BAY_EAVE))


B.piece("LocalMeetHouse_Cladding", CLAD, build_cladding, smooth=False)
B.piece("LocalMeetHouse_BayRoof", ROOF, build_bay_roof, smooth=False)
B.piece("LocalMeetHouse_BayBack", BRICK, build_bay_back, smooth=False)


def build_letters(bm):
    y = -BAY_OUT - 0.4

    def at(z):
        return H.on_front((0, 0, 0), y, z)
    B.add_text(bm, "CENTRAL", 6.5, 0.2, at(37.0))
    B.add_text(bm, "SPORTS CENTRE", 3.2, 0.15, at(31.5))
    B.add_text(bm, "LOCAL & REGIONAL MEETS", 2.0, 0.12, at(27.8))


B.piece("LocalMeetHouse_Letters", BLUE, build_letters, smooth=False)


def window(bm_glass, bm_frame, cx, y, z0, w, h, mullions=1, facing=-1):
    """A window on a face looking toward -Y (facing -1) at y: glass 0.1 proud, a white frame round it."""
    gy = y + facing * 0.12
    H.span(bm_glass, (cx - w / 2, gy - 0.05, z0), (cx + w / 2, gy + 0.05, z0 + h))
    fy0, fy1 = sorted((y + facing * 0.05, y + facing * 0.35))
    t = 0.35
    H.span(bm_frame, (cx - w / 2 - t, fy0, z0 - t), (cx + w / 2 + t, fy1, z0))
    H.span(bm_frame, (cx - w / 2 - t, fy0, z0 + h), (cx + w / 2 + t, fy1, z0 + h + t))
    H.span(bm_frame, (cx - w / 2 - t, fy0, z0), (cx - w / 2, fy1, z0 + h))
    H.span(bm_frame, (cx + w / 2, fy0, z0), (cx + w / 2 + t, fy1, z0 + h))
    for k in range(1, mullions + 1):
        mx = cx - w / 2 + w * k / (mullions + 1)
        H.span(bm_frame, (mx - 0.15, fy0, z0), (mx + 0.15, fy1, z0 + h))


import bmesh  # noqa: E402

glass_bm, frame_bm = bmesh.new(), bmesh.new()
# two windows high in the bay
for cx in (-7.5, 7.5):
    window(glass_bm, frame_bm, cx, -BAY_OUT - 0.25, 19.0, 9.0, 6.5, mullions=1)
# the wings' windows along the brick front, two storeys of them
for s in (-1, 1):
    for cx in (s * 30, s * 44, s * 58):
        window(glass_bm, frame_bm, cx, 0.0, 5.0, 7.0, 7.0, mullions=1)
        window(glass_bm, frame_bm, cx, 0.0, 18.0, 7.0, 6.0, mullions=1)
# the doors: two pairs of glass double doors in the bay under the canopy
for cx in (-8.0, 8.0):
    H.span(glass_bm, (cx - 4.0, -BAY_OUT - 0.2, 0.1), (cx + 4.0, -BAY_OUT - 0.1, DOOR_H))
    for x in (cx - 4.2, cx - 0.15, cx + 3.9):
        H.span(frame_bm, (x, -BAY_OUT - 0.45, 0), (x + 0.3, -BAY_OUT - 0.05, DOOR_H + 0.3))
    H.span(frame_bm, (cx - 4.2, -BAY_OUT - 0.45, DOOR_H), (cx + 4.2, -BAY_OUT - 0.05, DOOR_H + 0.4))
    H.span(frame_bm, (cx - 4.0, -BAY_OUT - 0.45, 8.6), (cx + 4.0, -BAY_OUT - 0.05, 9.0))  # the transom bar
    for x in (cx - 1.4, cx + 1.4):  # push bars
        H.span(frame_bm, (x - 1.0, -BAY_OUT - 0.6, 3.8), (x + 1.0, -BAY_OUT - 0.45, 4.1))
B.finish("LocalMeetHouse_Glass", glass_bm, GLASS, smooth=False)
B.finish("LocalMeetHouse_Frames", frame_bm, WHITE, smooth=False)


# ------------------------------------------------------------------------------------------------- canopy and columns
CANOPY_OUT = 12.0  # how far the canopy reaches in front of the brick front


def build_canopy(bm):
    # the long cream canopy: a slab with a deep fascia, across the whole front, stepping out round the bay
    H.span(bm, (-W + 2, -CANOPY_OUT, CANOPY_Z), (W - 2, 0, CANOPY_Z + 0.8))
    H.span(bm, (-W + 2, -CANOPY_OUT - 0.4, CANOPY_Z - 0.3), (W - 2, -CANOPY_OUT, CANOPY_Z + 2.2))
    for s in (-1, 1):
        H.span(bm, (s * (W - 2), -CANOPY_OUT - 0.4, CANOPY_Z - 0.3), (s * (W - 2.4), 0, CANOPY_Z + 2.2))


def build_columns(bm):
    for x in (-56, -38, -20, 20, 38, 56):
        H.cylinder(bm, (x, -CANOPY_OUT + 1.2, CANOPY_Z / 2), 0.7, CANOPY_Z, segments=12)
        H.span(bm, (x - 1.1, -CANOPY_OUT + 0.1, 0), (x + 1.1, -CANOPY_OUT + 2.3, 0.6))  # the foot


B.piece("LocalMeetHouse_Canopy", CREAM, build_canopy, smooth=False)
B.piece("LocalMeetHouse_Columns", WHITE, build_columns)


# ------------------------------------------------------------------------------------------------- trims, gutters, step
def build_trims(bm):
    # white fascia along the main eaves (front and back) and the gutters, downpipes at the wings' ends and by the bay
    for y in (-0.4, D):
        H.span(bm, (-W - 1, y - 0.4, EAVE - 1.2), (W + 1, y + 0.4, EAVE))
    for x in (-W + 1, -BAY_W - 2, BAY_W + 2, W - 1):
        H.span(bm, (x - 0.3, -0.7, 0.4), (x + 0.3, -0.1, EAVE - 1.0))
    # the bay's own fascia boards up its gable
    for s in (-1, 1):
        a = Vector((s * (BAY_W + 1), -BAY_OUT - 0.9, BAY_EAVE - 0.6))
        b = Vector((0, -BAY_OUT - 0.9, BAY_RIDGE - 0.6))
        d = b - a
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        H.box(bm, (a + b) / 2, (0.5, 0.5, d.length), rot)


def build_landing(bm):
    # the concrete landing in front of the doors, under the canopy
    H.span(bm, (-W + 2, -CANOPY_OUT - 4, 0), (W - 2, 0, 0.3))


B.piece("LocalMeetHouse_Trims", WHITE, build_trims, smooth=False)
B.piece("LocalMeetHouse_Landing", CONCRETE, build_landing, smooth=False)

# ------------------------------------------------------------------------------------------------- export, previews
objects = [ob for ob in B.coll.objects]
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
    camera.data.lens = 28
    camera.data.clip_end = 3000
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_cavity = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.55, 0.68, 0.85)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    for suffix, eye, target in (("_Front", (0, -110, 14), (0, 0, 20)), ("_Corner", (-110, -90, 30), (0, 20, 16)),
                                ("_Doors", (0, -34, 7), (0, 0, 9))):
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
lo = [min((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
hi = [max((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
print("LocalMeetHouse_01 triangles:", tris, "total", sum(tris.values()))
print("LocalMeetHouse_01 bounds:", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
print("DONE")
