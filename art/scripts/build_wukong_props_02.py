"""Sun Wukong (Goku) at his table in the cafe: the tower of bowls he has emptied, and a peach.
1 unit = 1 stud, Z up, front toward -Y. The tower's zero = the table under it; the peach's = its middle.

    blender -b --gpu-backend opengl --python art/scripts/build_wukong_props_02.py
    blender -b art/blender/WukongProps_02.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "WukongProps_02.blend")
GLB = os.path.join(HERE, "..", "exports", "WukongProps_02.glb")
PREVIEW = os.path.join(HERE, "..", "previews", "WukongProps_02.png")
AT = {"BowlTower": 0.0, "KingPeach": 5.0}
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("WukongProps")
rng = random.Random(8)
CREAM, JADE, PINK, RIPE, LEAF = (0.93, 0.89, 0.80), (0.05, 0.42, 0.26), (0.98, 0.45, 0.36), (1.0, 0.76, 0.42), (0.16, 0.45, 0.12)
M = {n: ph.material("Wukong" + n, c, roughness=0.5) for n, c in (("Bowl", CREAM), ("Peach", PINK), ("Leaf", LEAF))}
OUTSIDE = [(0.15, 0.0), (0.16, 0.05), (0.27, 0.11), (0.37, 0.21), (0.415, 0.32), (0.42, 0.335)]
INSIDE = [(0.385, 0.335), (0.34, 0.22), (0.24, 0.13)]


def bowls(bm):
    z = 0.0
    for i in range(9):
        lean = Matrix.Rotation(math.radians(rng.uniform(-5, 5) if i else 0), 4, "X") @ Matrix.Rotation(math.radians(rng.uniform(-5, 5) if i else 0), 4, "Y")
        at = Matrix.Translation((rng.uniform(-0.035, 0.035) * (i > 0), rng.uniform(-0.035, 0.035) * (i > 0), z)) @ lean
        rows = [[bm.verts.new(at @ Vector((r * math.cos(a), r * math.sin(a), h))) for a in (2 * math.pi * k / 18 for k in range(18))]
                for r, h in OUTSIDE + INSIDE]
        faces = [bm.faces.new((a[k], a[(k + 1) % 18], b[(k + 1) % 18], b[k])) for a, b in zip(rows, rows[1:]) for k in range(18)]
        faces += [bm.faces.new(list(reversed(rows[0]))), bm.faces.new(rows[-1])]
        bmesh.ops.recalc_face_normals(bm, faces=faces)
        z += 0.125


def peach(bm):
    rows = []
    for j in range(1, 12):
        t = math.pi * j / 12
        row = []
        for k in range(20):
            a = 2 * math.pi * k / 20
            crease = 1 - 0.10 * math.exp(-((math.remainder(a + math.pi / 2, 2 * math.pi)) / 0.22) ** 2) * math.sin(t)
            tip = 0.07 * max(0.0, -math.cos(t)) ** 8                       # (its point, at the bottom)
            row.append(bm.verts.new((0.27 * math.sin(t) * math.cos(a) * crease, 0.27 * math.sin(t) * math.sin(a) * crease, 0.25 * math.cos(t) - tip)))
        rows.append(row)
    faces = [bm.faces.new((a[k], b[k], b[(k + 1) % 20], a[(k + 1) % 20])) for a, b in zip(rows, rows[1:]) for k in range(20)]
    faces += [bm.faces.new(rows[0]), bm.faces.new(list(reversed(rows[-1])))]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def leaf(bm):
    for turn in (0.4, 2.6):
        rows = []
        for i in range(6):
            t = i / 5
            w = 0.085 * math.sin(math.pi * min(1, 0.12 + 0.86 * t)) + 0.004
            c = Vector((0.03 + 0.30 * t, 0, 0.235 + 0.10 * math.sin(math.pi * t * 0.8)))
            rows.append([Matrix.Rotation(turn, 4, "Z") @ (c + Vector(p)) for p in ((0, -w, 0.012), (0, 0, -0.006), (0, w, 0.012), (0, 0, 0.022))])
        made = [[bm.verts.new(p) for p in row] for row in rows]
        faces = [bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])) for a, b in zip(made, made[1:]) for k in range(4)]
        faces += [bm.faces.new(list(reversed(made[0]))), bm.faces.new(made[-1])]
        bmesh.ops.recalc_face_normals(bm, faces=faces)


def paint(name, p, index):
    if name.endswith("Bowls"):                                             # (18 points a ring, 9 rings a bowl: the rim's three)
        return JADE if index % 162 // 18 in (4, 5, 6) else CREAM
    if name.endswith("Leaf"):
        return LEAF
    s = max(0.0, min(1.0, 0.5 + p.x * 1.6 + p.z * 0.9))
    return tuple(RIPE[i] + (PINK[i] - RIPE[i]) * s for i in range(3))


for name, mat, maker in (("BowlTower_Bowls", "Bowl", bowls), ("KingPeach_Flesh", "Peach", peach), ("KingPeach_Leaf", "Leaf", leaf)):
    build.piece(name, M[mat], maker)
for o in build.coll.objects:
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*paint(o.name, o.matrix_basis @ v.co, v.index), 1.0)
    o.data.color_attributes.active_color = layer
    o.location.x += AT[o.name.split("_")[0]]
    if not o.name.endswith("Leaf"):
        for f in o.data.polygons:
            f.use_smooth = True
for m in M.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])
bpy.ops.export_scene.gltf(filepath=os.path.abspath(GLB), export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("P")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.30, 0.33, 0.40, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy, sun.rotation_euler = 3.0, (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x = scene.render.resolution_y = 420
scene.view_settings.view_transform = "Standard"
for name, eye, at, wide in (("tower", (-1.2, -3, 2.4), (0, 0, 0.6), 1.9), ("peach", (4.4, -3, 1.2), (5, 0, 0.05), 0.95)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
