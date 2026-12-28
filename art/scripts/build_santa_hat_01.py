"""THE SANTA HAT of the Santa set (Winter Crate, picture art/ui/winter/santa_concept_01.png): dark red velvet slumped over to the
wearer's left, a thick fur brim, a fur pom-pom at its end. Laid on any head by server Economy/WornProps ("HeadTop").

1 unit = 1 stud, Z up, front toward -Y; its zero = the middle of the brim. Colours are painted on the points.

    blender -b --gpu-backend opengl --factory-startup --python art/scripts/build_santa_hat_01.py -- D:/ClaudeScratch/tmp/hat.png
    blender -b art/blender/SantaHat_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("SantaHat")
VELVET = ph.material("SantaVelvet", (0.4, 0.02, 0.03), roughness=0.9)
FUR = ph.material("SantaFur", (0.9, 0.9, 0.9), roughness=1.0)


def grid(bm, rows, caps=True, ring=False):
    made = [[bm.verts.new(p) for p in row] for row in rows]
    n, faces = len(rows[0]), []
    for a, b in zip(made, made[1:] + (made[:1] if ring else [])):
        for k in range(n):
            faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
    if caps and not ring:
        for row in (made[0], made[-1]):
            mid = bm.verts.new(sum((v.co for v in row), Vector()) / n)
            for k in range(n):
                faces.append(bm.faces.new((mid, row[k], row[(k + 1) % n])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def along(keys, t):
    """A smooth curve through `keys` (Catmull-Rom), t from 0 to 1."""
    q = t * (len(keys) - 1)
    i = min(int(q), len(keys) - 2)
    f = q - i
    a, b, c, d = (Vector(keys[max(0, min(len(keys) - 1, i + k))]) for k in (-1, 0, 1, 2))
    return 0.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3)


#        x     y     z     radius   (a tall cone that has fallen over to +X, the wearer's left)
SPINE = [(0.00, 0.00, 0.00, 0.84), (0.00, 0.00, 0.30, 0.84), (0.03, 0.01, 0.58, 0.76), (0.22, 0.03, 0.86, 0.56), (0.58, 0.05, 0.92, 0.385),
         (0.90, 0.05, 0.70, 0.27), (1.075, 0.03, 0.36, 0.19), (1.13, 0.00, 0.02, 0.12), (1.14, -0.01, -0.20, 0.09)]
ROWS, ROUND = 30, 30


def cloth(bm):
    rows = []
    for i in range(ROWS + 1):
        t = i / ROWS
        p = along(SPINE, t).to_3d() if False else along([s[:3] for s in SPINE], t)
        r = along([(s[3], 0, 0) for s in SPINE], t).x
        way = (along([s[:3] for s in SPINE], min(1, t + 0.02)) - along([s[:3] for s in SPINE], max(0, t - 0.02))).normalized()
        front = Vector((0, -1, 0))
        front = (front - way * front.dot(way)).normalized()
        side = way.cross(front)
        row = []
        for k in range(ROUND):
            a = 2 * math.pi * k / ROUND
            d = front * math.cos(a) + side * math.sin(a)
            # folds: they gather where the cone bends over, on its inner side
            fold = 0.055 * math.exp(-((t - 0.46) / 0.17) ** 2) * math.sin(t * 60 + 1.6 * math.sin(a * 2)) * (0.35 + 0.65 * max(0, math.sin(a) * (1 if side.x > 0 else -1)))
            soft = 0.05 * noise.noise(Vector((p + d * r) * 2.3)) * min(1, t * 6)
            row.append(p + d * r * (1 + fold + soft))
        rows.append(row)
    grid(bm, rows)


def brim(bm):
    rows, n = [], 60
    for k in range(n):
        a = 2 * math.pi * k / n
        out = Vector((math.cos(a), math.sin(a), 0))
        row = []
        for j in range(12):
            b = 2 * math.pi * j / 12
            lump = 1 + 0.16 * noise.noise(Vector((out.x * 5.5, out.y * 5.5, 3 * math.sin(b) + 7))) + 0.07 * math.sin(k * 2.6 + j * 1.9)
            row.append(Vector((0, 0, 0.13)) + out * (0.875 + 0.125 * math.cos(b) * lump) + Vector((0, 0, 0.21 * math.sin(b) * lump)))
        rows.append(row)
    grid(bm, rows, ring=True)


def pom(bm):
    rows, at = [], Vector((1.145, -0.01, -0.34))
    for i in range(1, 14):
        t = math.pi * i / 14
        row = []
        for k in range(20):
            a = 2 * math.pi * k / 20
            d = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), -math.cos(t)))
            row.append(at + d * 0.235 * (1 + 0.14 * noise.noise(d * 5.0 + Vector((9, 2, 4))) + 0.05 * math.sin(k * 2.7 + i * 1.9)))
        rows.append(row)
    grid(bm, rows)


build.piece("SantaHat_Velvet", VELVET, cloth)
build.piece("SantaHat_Fur", FUR, brim)
build.piece("SantaHat_Pom", FUR, pom)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


for o in list(build.coll.objects):
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        p, n = v.co, v.normal
        w = 0.5 + 0.5 * noise.noise(p * 3.0)
        if "Velvet" in o.name:
            c = mix((0.34, 0.004, 0.011), (0.66, 0.012, 0.026), 0.15 + 0.55 * w + 0.35 * n.z)
        else:
            fine = 0.5 + 0.5 * noise.noise(p * 11.0)
            c = mix((0.46, 0.45, 0.47), (0.76, 0.755, 0.75), 0.2 + 0.5 * fine + 0.35 * n.z)
        layer.data[v.index].color = (*c, 1)
    for poly in o.data.polygons:
        poly.use_smooth = True
for m in (VELVET, FUR):
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    reader = m.node_tree.nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], bsdf.inputs["Base Color"])
    m.use_backface_culling = True
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(HERE, "..", "blender", "SantaHat_01.blend")))
for o in bpy.data.objects:
    o.select_set(o.name.startswith("SantaHat_"))
bpy.ops.export_scene.gltf(filepath=os.path.abspath(os.path.join(HERE, "..", "exports", "SantaHat_01.glb")), export_format="GLB", use_selection=True, export_apply=True,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True)

scene = bpy.context.scene
scene.world = bpy.data.worlds.new("HatPreview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.42, 0.46, 0.54, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
head = bpy.data.objects.new("PreviewHead", bpy.data.meshes.new("PreviewHead"))
bm = bmesh.new()
bmesh.ops.create_uvsphere(bm, u_segments=24, v_segments=16, radius=0.72)
bm.to_mesh(head.data)
bm.free()
head.location = (0, 0, -0.25)
scene.collection.objects.link(head)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
camera.data.ortho_scale = 3.4
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x = scene.render.resolution_y = 520
scene.view_settings.view_transform = "Standard"
for i, eye in enumerate(((0, -9, 1.5), (5, -7, 2.5), (9, 0, 1), (0, 9, 2))):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector((0.15, 0, 0.25)) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = sys.argv[-1].replace(".png", f"_{i}.png")
    bpy.ops.render.render(write_still=True)
