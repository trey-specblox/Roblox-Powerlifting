# StateCrowd_01: the fake spectators filling the State arena's round stands (user 2026-12-28: "also we need to add a crowd to
# state"). The blocky seated figures of the Nationals' crowd (build_nationals_arena_02.py), sitting on the State bowl's own
# curved rows (build_state_arena_01.py: 24 wedges of 15 degrees, each with a lower and an upper tier of 10 rows).
#
#   StateCrowdLowerA / B   one wedge's lower tier: about 70 triangles a figure, fewer from the sixth row up, fuller near the front.
#   StateCrowdUpper        one wedge's upper tier, far off: about 35 triangles a figure (no eyes, legs in one piece).
#
# The aisle at each wedge's side stays free, so do the walkway between the tiers and the suites. No real players' avatars.
# The game colours them from a colourway (StarterGymConfig.PropColourways), four in turn round the bowl.
#
# It prints each item's bounds: StateArenaVenue needs them, because a prop's pivot is the bottom centre of its bounds.
#   blender -b --gpu-backend opengl --python art/scripts/build_state_crowd_01.py -- <out.blend> <out.glb> <preview.png>

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as H  # noqa: E402

bpy.ops.wm.read_factory_settings(use_empty=True)
B = H.Builder("StateCrowd_01")

# The bowl, as in build_state_arena_01.py.
WEDGE = math.radians(15)
HALF = WEDGE / 2
LOWER_ROWS, LOWER_R0, LOWER_Z0, LOWER_RISE = 10, 82.0, 4.0, 1.6
UPPER_ROWS, UPPER_R0, UPPER_Z0, UPPER_RISE = 10, 116.0, 26.0, 2.0
DEPTH, SEAT_PITCH, AISLE = 3.0, 2.0, 3.0


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb):
    return H.material("SC_" + name, tuple(linear(c) for c in rgb), 0.0, 0.7)


COLOURS = {
    "Skin1": (232, 190, 160), "Skin2": (190, 136, 96), "Skin3": (112, 72, 50),
    "Shirt1": (200, 30, 38), "Shirt2": (30, 92, 205), "Shirt3": (242, 190, 30), "Shirt4": (236, 236, 232), "Shirt5": (0, 138, 140),
    "Pants1": (30, 48, 98), "Pants2": (46, 48, 54), "Hair1": (30, 24, 20), "Hair2": (110, 74, 40), "Eyes": (20, 20, 24),
}
MATS = {name: mat(name, rgb) for name, rgb in COLOURS.items()}
TORSO = Vector((1.5, 0.8, 1.8))
HEAD = 1.0


def seats(r):
    """The angles of one row's seats, as build_state_arena_01's seat_row, and the seats' radius."""
    rs = r + 1.6
    a0 = -HALF + AISLE / r
    usable = (HALF - a0) * rs
    n = int(usable // SEAT_PITCH)
    first = a0 + ((usable - n * SEAT_PITCH) / 2 + SEAT_PITCH / 2) / rs
    return rs, [first + k * SEAT_PITCH / rs for k in range(n)]


def figure(parts, rs, angle, z, rng, far, eyes):
    """One seated figure in a seat at radius rs, on a row whose top is at z, facing the middle."""
    rot = Matrix.Rotation(angle, 4, "Z")

    def add(piece, x, y, h, size):
        # (x along the row, y toward the middle, h above the row; the wedge's middle is -Y, the middle of the hall at 0)
        at = rot @ Vector((x, -rs + y, z + h))
        parts[piece].append((at, Vector(size), rot))

    skin = "Skin%d" % rng.choice((1, 1, 2, 3))
    shirt, pants, hair = "Shirt%d" % rng.randint(1, 5), "Pants%d" % rng.randint(1, 2), "Hair%d" % rng.randint(1, 2)
    x = rng.uniform(-0.1, 0.1)
    seat = 1.0  # the pan's top
    back = -0.05  # the body's middle, clear of the seat's back
    if far:
        add(pants, x, back + 0.55, seat + 0.35, (1.4, 1.5, 0.7))
    else:
        add(pants, x, back + 0.65, seat + 0.35, (1.4, 1.7, 0.7))
        add(pants, x, back + 1.2, seat - 0.5, (1.3, 0.6, 1.0))
    add(shirt, x, back, seat + 0.7 + TORSO.z / 2, TORSO)
    head = seat + 0.7 + TORSO.z + HEAD / 2 + 0.02
    add(skin, x, back, head, (HEAD, HEAD, HEAD))
    add(hair, x, back - 0.08, head + HEAD / 2 + 0.07, (HEAD + 0.08, HEAD, 0.18))
    if eyes:
        for side in (-1, 1):
            add("Eyes", x + side * 0.21, back + HEAD / 2 + 0.01, head + 0.08, (0.13, 0.04, 0.17))
    up = rng.random()
    if up < 0.18:
        for side in (-1, 1):
            add(shirt, x + side * 0.62, back, seat + 0.7 + TORSO.z + 0.75, (0.42, 0.5, 1.9))
    elif up < 0.38:
        add(shirt, x + rng.choice((-1, 1)) * 0.62, back, seat + 0.7 + TORSO.z + 0.75, (0.42, 0.5, 1.9))
    elif not far:
        add(shirt, x, back + 0.55, seat + 0.7 + 0.75, (1.7, 0.42, 0.42))  # the arms folded in front


def box(bm, centre, size, rot, far):
    """A box with no underside (nobody sees it), 10 triangles; faces outward."""
    sx, sy, sz = size.x / 2, size.y / 2, size.z / 2
    r3 = rot.to_3x3()
    v = [bm.verts.new(centre + r3 @ Vector((x * sx, y * sy, zz * sz))) for zz in (-1, 1) for y in (-1, 1) for x in (-1, 1)]
    for f in ((4, 5, 7, 6), (0, 1, 5, 4), (3, 2, 6, 7), (2, 0, 4, 6), (1, 3, 7, 5), (0, 2, 3, 1)):
        bm.faces.new([v[i] for i in f])


def build(item, rows, r0, z0, rise, seed, front, rear, far):
    rng = random.Random(seed)
    parts = {name: [] for name in COLOURS}
    count = 0
    for row in range(rows):
        rs, angles = seats(r0 + row * DEPTH)
        share = front + (rear - front) * row / (rows - 1)
        for angle in angles:
            if rng.random() < share:
                figure(parts, rs, angle, z0 + rise * (row + 1), rng, far or row >= 5, not far and row < 7)
                count += 1
    objects = []
    for name, boxes in parts.items():
        if not boxes:
            continue

        def make(bm, boxes=boxes):
            for centre, size, rot in boxes:
                box(bm, centre, size, rot, far)

        objects.append(B.piece("%s_%s" % (item, name), MATS[name], make, smooth=False))
    bpy.context.view_layer.update()
    points = [o.matrix_world @ v.co for o in objects for v in o.data.vertices]
    low = Vector([min(p[i] for p in points) for i in range(3)])
    high = Vector([max(p[i] for p in points) for i in range(3)])
    for o in objects:
        o.data.calc_loop_triangles()
    tris = sum(len(o.data.loop_triangles) for o in objects)
    print("BOUNDS %s figures=%d tris=%d pivot (roblox x, y, z) = (%.3f, %.3f, %.3f) size=(%.2f, %.2f, %.2f)" % (
        item, count, tris, (low.x + high.x) / 2, low.z, -(low.y + high.y) / 2, high.x - low.x, high.z - low.z, high.y - low.y))
    return objects


items = [build("StateCrowdLowerA", LOWER_ROWS, LOWER_R0, LOWER_Z0, LOWER_RISE, 5, 0.8, 0.42, False),
         build("StateCrowdLowerB", LOWER_ROWS, LOWER_R0, LOWER_Z0, LOWER_RISE, 31, 0.74, 0.38, False),
         build("StateCrowdUpper", UPPER_ROWS, UPPER_R0, UPPER_Z0, UPPER_RISE, 58, 0.5, 0.26, True)]
everything = [o for group in items for o in group]

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for o in everything:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 3:
    # A preview as Roblox draws them (one-sided faces): one wedge on its stand.
    with bpy.data.libraries.load(os.path.join(os.path.dirname(argv[0]), "StateArena_01.blend"), link=False) as (source, into):
        into.objects = [n for n in source.objects if n.startswith("StandWedge_")]
    for o in into.objects:
        bpy.context.scene.collection.objects.link(o)
    for o in items[1]:
        o.hide_render = True
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.render.resolution_x, scene.render.resolution_y = 1100, 700
    for index, (at, target, lens) in enumerate((((14, -58, 14), (0, -105, 20), 30), ((-16, -84, 18), (0, -95, 11), 26))):
        camera.location = Vector(at)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        camera.data.lens = lens
        scene.render.filepath = argv[2].replace(".png", "_%d.png" % (index + 1))
        bpy.ops.render.render(write_still=True)
print("DONE")
