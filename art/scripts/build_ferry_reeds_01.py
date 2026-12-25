"""The LAST FERRY set's reeds (References/Last Ferry Set Design.md): what the Night Crossing's wave breaks into, and what
stands in the mist of the walk out. Two clumps of bent leaves and bulrush heads, each about 5 studs tall.

1 unit = 1 stud, Z up. Pieces "<Clump>_<Piece>", each clump's foot on the ground at its own spot along X.

    blender -b --gpu-backend opengl --python art/scripts/build_ferry_reeds_01.py
    blender -b art/blender/FerryReeds_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/FerryReeds_01.blend --python art/scripts/export_lava_01.py -- art/exports/FerryReeds_01.glb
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

OUT = os.path.join(HERE, "..", "blender", "FerryReeds_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "FerryReeds_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("FerryReeds")
LEAF = ph.material("FerryReedLeaf", (0.12, 0.26, 0.10), roughness=0.8)
HEAD = ph.material("FerryReedHead", (0.16, 0.075, 0.03), roughness=0.95)


def tube(bm, line, radii, sides, flat=1.0, spin=0.0):
    """A closed skin round a line of points; `flat` < 1 squashes it into a leaf, `spin` turns that flat side."""
    rows = []
    for i, p in enumerate(line):
        way = (line[min(i + 1, len(line) - 1)] - line[max(i - 1, 0)]).normalized()
        a = way.cross(Vector((math.cos(spin), math.sin(spin), 0.05))).normalized()
        b = way.cross(a)
        rows.append([bm.verts.new(p + a * math.cos(k / sides * 2 * math.pi) * radii[i]
                                  + b * math.sin(k / sides * 2 * math.pi) * radii[i] * flat) for k in range(sides)])
    faces = []
    for low, high in zip(rows, rows[1:]):
        for k in range(sides):
            faces.append(bm.faces.new((low[k], low[(k + 1) % sides], high[(k + 1) % sides], high[k])))
    faces.append(bm.faces.new(rows[0][::-1]))
    faces.append(bm.faces.new(rows[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def bent(foot, way, tall, out, steps):
    """A stem from `foot` that leans over `way`, more toward its tip."""
    return [Vector((foot[0] + way.x * out * (i / steps) ** 2.2, foot[1] + way.y * out * (i / steps) ** 2.2,
                    tall * (i / steps) - 0.25 * out * (i / steps) ** 3)) for i in range(steps + 1)]


def clump(name, x, seed, leaves, stems):
    rng = random.Random(seed)
    plan = []
    for k in range(leaves):
        a = k * 2.399 + rng.uniform(-0.3, 0.3)
        r = 0.55 * math.sqrt((k + 0.5) / leaves)
        plan.append(((x + r * math.cos(a), r * math.sin(a)), Vector((math.cos(a), math.sin(a), 0)), rng.uniform(2.6, 4.9), rng.uniform(0.5, 1.7), a))
    heads = []
    for k in range(stems):
        a = k * 2.399 + 1.1
        r = 0.32 * math.sqrt((k + 0.5) / stems)
        heads.append(((x + r * math.cos(a), r * math.sin(a)), Vector((math.cos(a), math.sin(a), 0)), rng.uniform(4.3, 5.3), rng.uniform(0.15, 0.5)))

    def make_leaves(bm):
        for foot, way, tall, out, a in plan:
            line = bent(foot, way, tall, out, 7)
            tube(bm, line, [0.065, 0.085, 0.090, 0.085, 0.072, 0.055, 0.034, 0.006], 4, 0.34, a)
        for foot, way, tall, out in heads:
            tube(bm, bent(foot, way, tall, out, 5), [0.045, 0.042, 0.038, 0.034, 0.028, 0.012], 5)

    def make_heads(bm):
        for foot, way, tall, out in heads:
            line = bent(foot, way, tall, out, 20)[14:19]
            tube(bm, line, [0.055, 0.125, 0.135, 0.125, 0.045], 8)
    build.piece(name + "_Leaves", LEAF, make_leaves)
    build.piece(name + "_Heads", HEAD, make_heads)


clump("ReedsOne", -1.8, 4, 15, 4)
clump("ReedsTwo", 1.8, 11, 11, 3)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def paint(name, ask):
    mesh = bpy.data.objects[name].data
    layer = mesh.color_attributes.new("Paint", "BYTE_COLOR", "POINT")
    for v in mesh.vertices:
        layer.data[v.index].color = (*ask(v.co, v.normal), 1.0)


for c in ("ReedsOne", "ReedsTwo"):
    paint(c + "_Leaves", lambda p, n: mix(mix((0.028, 0.085, 0.052), (0.13, 0.27, 0.10), p.z / 3.2), (0.46, 0.42, 0.17), (p.z - 2.8) / 2.2))
    paint(c + "_Heads", lambda p, n: mix((0.12, 0.052, 0.02), (0.30, 0.16, 0.07), 0.5 + 0.5 * math.sin(p.z * 23) * 0.5))
for m in bpy.data.materials:
    if m.name.startswith("Ferry"):
        nodes = m.node_tree.nodes
        reader = nodes.new("ShaderNodeAttribute")
        reader.attribute_name = "Paint"
        m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions],
          "MIDDLE", [round(sum(c[i] for c in o.bound_box) / 8, 3) for i in range(3)])
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("Reeds")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.4, 0.45, 0.55, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 9.5
camera.location = (0, -20, 4.5)
camera.rotation_euler = (Vector((0, 0, 2.6)) - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1000, 620
scene.render.filepath = os.path.abspath(PREVIEW)
bpy.ops.render.render(write_still=True)
print("SAVED", os.path.abspath(OUT))
