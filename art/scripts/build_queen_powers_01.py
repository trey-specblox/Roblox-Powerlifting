"""What rises round Brunhild as she drives a weight up (References/Brunhild Study.md, client World/QueenPowers): a cluster of rose quartz
that blooms out of the floor (squat) and one big swan feather (deadlift). The bench's northern lights are only light.

1 unit = 1 stud, Z up, front toward -Y. The cluster stands on z = 0, about 3 high; the feather's zero = its middle, 2 long, its tip up.
The cluster at x = 0, the feather at x = 6.

    blender -b --gpu-backend opengl --python art/scripts/build_queen_powers_01.py
    blender -b art/blender/QueenPowers_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/QueenPowers_01.blend --python art/scripts/export_lava_01.py -- art/exports/QueenPowers_01.glb
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "QueenPowers_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "QueenPowers_01.png")
AT = 6.0
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("QueenPowers")
M = {n: ph.material("Queen" + n, c, roughness=r) for n, c, r in (("Bloom", (0.95, 0.5, 0.7), 0.15), ("Plume", (0.98, 0.96, 0.92), 0.6))}
rng = random.Random(5)


def shard(bm, foot, way, long, fat, turn):
    """A six-sided crystal, a little fatter above its foot, cut to a slanted point."""
    side = way.cross(Vector((0.3, 0.8, 0.1))).normalized()
    top = way.cross(side).normalized()
    rows = []
    for t, w in ((-0.05, 0.72), (0.35, 1.0), (0.76, 0.86)):
        rows.append([bm.verts.new(foot + way * long * t + (side * math.cos(a) + top * math.sin(a)) * fat * w) for a in (turn + math.tau * k / 6 for k in range(6))])
    faces = [bm.faces.new((p[k], p[(k + 1) % 6], q[(k + 1) % 6], q[k])) for p, q in zip(rows, rows[1:]) for k in range(6)]
    for row, at in ((rows[0], foot - way * long * 0.10), (rows[-1], foot + way * long + side * fat * 0.3)):
        tip = bm.verts.new(at)
        faces += [bm.faces.new((row[k], row[(k + 1) % 6], tip)) for k in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def bloom(bm):
    # one tall point, three beside it, five short ones leaning out: a flower of crystal
    shard(bm, Vector((0, 0, 0)), Vector((0.05, -0.04, 1)).normalized(), 3.0, 0.40, 0.2)
    for ring, count, long, lean, out, fat in ((1, 3, 1.95, 0.34, 0.34, 0.29), (2, 6, 1.10, 0.80, 0.56, 0.21)):
        for k in range(count):
            a = math.tau * (k + 0.5 * ring + rng.uniform(-0.12, 0.12)) / count
            away = Vector((math.cos(a), math.sin(a), 0))
            shard(bm, away * out, (away * lean * rng.uniform(0.85, 1.15) + Vector((0, 0, 1))).normalized(), long * rng.uniform(0.85, 1.15), fat, rng.uniform(0, 1))


def plume(bm):
    # a swan's feather: long and slim with a round tip, bent over like a sail, a bare quill, downy at its foot, two narrow splits
    cuts = {0.50: -1, 0.72: 1}                                      # (how far up, which edge)
    stops = sorted([i / 17 for i in range(18)] + [c + d for c in cuts for d in (-0.022, 0.0, 0.022)])
    lines = []
    for t in stops:
        z = -1.0 + 2.0 * t
        v = max(0.0, (t - 0.16) / 0.84)
        wide = 0.30 * min(1.0, v / 0.30) ** 0.6 * (max(0.0, 1.0 - (max(0.0, v - 0.55) / 0.45) ** 2.4)) ** 0.5
        mid = Vector((0.22 * (t - 0.3) ** 2, 0.34 * (t - 0.35) ** 2, z))
        thick, w = 0.040 * (1 - 0.7 * t), max(wide, 0.026 * (1 - 0.5 * t))
        left, right = (w * (0.42 if cuts.get(t) == side else 1.0) for side in (-1, 1))
        dip = 0.22 * wide
        # (the barbs point up: the edges stand higher than the quill)
        lines.append([bm.verts.new(Vector((AT, 0, 0)) + mid + Vector(p)) for p in ((-left, dip, 0.32 * left), (0, -thick, 0), (right * 0.8, dip, 0.32 * right), (0, thick, 0))])
    for a, b in zip(lines, lines[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(lines[0])
    bm.faces.new(lines[-1])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


build.piece("QueenBloom_Quartz", M["Bloom"], bloom)
build.piece("QueenPlume_Feather", M["Plume"], plume)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


HOW = {"QueenBloom_Quartz": lambda p, n: mix(mix((0.62, 0.06, 0.32), (1.0, 0.42, 0.68), p.z / 1.1), (1.0, 0.90, 0.95), (p.z - 0.9) / 1.5 + 0.12 * n.x),
       "QueenPlume_Feather": lambda p, n: mix((1.0, 0.74, 0.48), (1.0, 0.985, 0.95), (p.z + 1.0) / 0.9)}
for o in list(build.coll.objects):
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*(max(0.0, min(1.0, c)) ** 2.2 for c in HOW[o.name](o.matrix_basis @ v.co, v.normal)), 1.0)
    o.data.color_attributes.active_color = layer
    o.data.polygons.foreach_set("use_smooth", [False] * len(o.data.polygons))
for m in M.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    m.use_backface_culling = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

scene = bpy.context.scene
scene.world = bpy.data.worlds.new("Preview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.35, 0.35, 0.42, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 9
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 900, 420
scene.view_settings.view_transform = "Standard"
middle = Vector((3.2, 0, 1.0))
for name, eye in (("front", (-2, -12, 3)), ("back", (4, 12, 3))):
    camera.location = middle + Vector(eye)
    camera.rotation_euler = (-Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
