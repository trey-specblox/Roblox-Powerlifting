"""Brunhild's strap (References/Brunhild Study.md: in the old legend she ties the king up with her girdle and carries him off):
rose leather with gold edges, as her belt is. Client Meet/QueenLeaves plays with it.

    QueenStrap  at x 0   three turns round a man's chest and arms, buckled in front; zero = the middle, up his spine = +Z, front = -Y.
                         Half as wide as WIDE, half as deep as DEEP (the scene sizes it to the man).
    QueenLash   at x 6   one stud of it, straight along Y from zero: stretched between her hand and him

    blender -b --gpu-backend opengl --python art/scripts/build_queen_strap_01.py
    blender -b art/blender/QueenStrap_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/QueenStrap_01.blend --python art/scripts/export_lava_01.py -- art/exports/QueenStrap_01.glb
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "QueenStrap_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "QueenStrap_01.png")
WIDE, DEEP, TURNS, RISE, BAND, THICK = 1.5, 0.9, 3, 0.37, 0.31, 0.07
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("QueenStrap")
M = {n: ph.material("QueenStrap" + n, c, metallic=m, roughness=r) for n, c, m, r in (("Leather", (0.44, 0.05, 0.13), 0.0, 0.45), ("Gold", (0.93, 0.74, 0.40), 1.0, 0.3))}
LEATHER, DARK, GOLD = (0.52, 0.07, 0.17), (0.26, 0.02, 0.07), (0.95, 0.74, 0.36)
# across the band: how far (-1..1), how far out of its thickness (0..1), what colour
ACROSS = [(-1.0, 0.0, DARK), (-1.0, 0.75, DARK), (-0.90, 1.0, GOLD), (-0.70, 1.0, GOLD), (-0.64, 0.86, DARK), (-0.40, 1.0, LEATHER), (0.0, 1.06, LEATHER),
          (0.40, 1.0, LEATHER), (0.64, 0.86, DARK), (0.70, 1.0, GOLD), (0.90, 1.0, GOLD), (1.0, 0.75, DARK), (1.0, 0.0, DARK)]
paint = {}


def band(bm, line, closed_ends=True):
    """A strap along `line`: (point, outward, up) for each step."""
    rows = []
    for p, out, up in line:
        row = []
        for a, o, c in ACROSS:
            v = bm.verts.new(p + up * a * BAND / 2 + out * o * THICK)
            row.append(v)
        rows.append(row)
    n = len(ACROSS)
    faces = [bm.faces.new((p[k], p[(k + 1) % n], q[(k + 1) % n], q[k])) for p, q in zip(rows, rows[1:]) for k in range(n)]
    faces += [bm.faces.new(rows[0]), bm.faces.new(rows[-1])]
    bmesh.ops.triangulate(bm, faces=faces[-2:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def round_him(a):
    """Where the strap runs at the angle a (0 = the middle of his front), and which way is out."""
    q = 2 / 2.7
    c, s = math.cos(a), math.sin(a)
    p = Vector((WIDE * math.copysign(abs(s) ** q, s), -DEEP * math.copysign(abs(c) ** q, c), 0))
    out = Vector((math.copysign(abs(s) ** (2 - q), s) / WIDE, -math.copysign(abs(c) ** (2 - q), c) / DEEP, 0)).normalized()
    return p, out


def coil(bm):
    line, n = [], 30 * TURNS
    for i in range(n + 1):
        t = i / n * TURNS
        a = t * math.tau
        p, out = round_him(a)
        # (each turn lies a little askew, and the ends go in under the next)
        z = (t - TURNS / 2) * RISE + 0.05 * math.sin(a + 0.6) + 0.02 * math.sin(2 * a)
        line.append((p + Vector((0, 0, z)), out, Vector((0, 0, 1))))
    band(bm, line)


def lash(bm):
    band(bm, [(Vector((6, y / 6, -THICK / 2)), Vector((0, 0, 1)), Vector((1, 0, 0))) for y in range(7)])


def buckle(bm):
    y = -(DEEP + THICK + 0.03)
    for z0 in (-RISE / 2, ):
        for x in (-0.21, 0.21):
            ph.rounded_box(bm, Vector((x, y, z0)), Vector((0.08, 0.09, 0.50)), 0.025, 2)
        for z in (-0.21, 0.21):
            ph.rounded_box(bm, Vector((0, y, z0 + z)), Vector((0.50, 0.09, 0.08)), 0.025, 2)
        ph.rounded_box(bm, Vector((0.02, y - 0.035, z0)), Vector((0.42, 0.06, 0.06)), 0.02, 2)


build.piece("QueenStrap_Leather", M["Leather"], coil)
build.piece("QueenStrap_Gold", M["Gold"], buckle)
build.piece("QueenLash_Leather", M["Leather"], lash)


def across(o, v):
    """How far across the band a point is, by the order it was made in."""
    return ACROSS[v.index % len(ACROSS)][2]


for o in list(build.coll.objects):
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        c = GOLD if o.name.endswith("Gold") else across(o, v)
        layer.data[v.index].color = (*(x ** 2.2 for x in c), 1.0)
    o.data.color_attributes.active_color = layer
for m in M.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    m.use_backface_culling = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions], [round(v, 2) for v in o.location])

scene = bpy.context.scene
scene.world = bpy.data.worlds.new("Preview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.5, 0.55, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 4.2
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x = scene.render.resolution_y = 480
scene.view_settings.view_transform = "Standard"
for name, eye, aim in (("front", (-2, -12, 4), (0, 0, 0)), ("back", (5, 12, 3), (0, 0, 0)), ("lash", (2, -8, 8), (6, 0.5, 0))):
    camera.location = Vector(aim) + Vector(eye)
    camera.rotation_euler = (-Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
