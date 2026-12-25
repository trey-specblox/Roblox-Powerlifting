"""Ryo Tachi (Ichigo)'s FINAL form, what the player's set wears: long black hair in the wind and the bandage round the lower
face. From References/Ryo Tachi (Ichigo) Study.md, second study (Mugetsu).

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X; zero = the middle of a head 1.35 tall.

    blender -b --gpu-backend opengl --python art/scripts/build_ryo_props_02.py
    blender -b art/blender/RyoProps_02.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "RyoProps_02.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "RyoProps_02.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("RyoProps2")
collection = build.coll
HAIR = ph.material("DarkHair", (0.02, 0.02, 0.026), roughness=0.6)
WRAP = ph.material("DarkWrap", (0.20, 0.25, 0.29), roughness=0.95)
LINE = ph.material("DarkLine", (0.012, 0.016, 0.022), roughness=0.95)


def grid(bm, rows, closed=True, caps=True):
    """A skin over rows of points (each row the same length, going round); capped with a middle point at both ends."""
    made = [[bm.verts.new(p) for p in row] for row in rows]
    n = len(rows[0])
    faces = []
    for a, b in zip(made, made[1:]):
        for k in range(n if closed else n - 1):
            faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
    if caps:
        for row, flip in ((made[0], True), (made[-1], False)):
            mid = bm.verts.new(sum((v.co for v in row), Vector()) / n)
            for k in range(n):
                a, b = row[k], row[(k + 1) % n]
                faces.append(bm.faces.new((mid, b, a) if flip else (mid, a, b)))
    bmesh.ops.recalc_face_normals(bm, faces=faces)


rng = random.Random(33)


def lock(bm, points, fat, sides=5, flat=0.5):
    """One pointed lock along a curve through `points`, thickest a third of the way, ending in a point."""
    fine = []
    n = len(points)
    for i in range(n - 1):                                   # (a smooth curve through them)
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        for s in range(3 if n < 5 else 2):
            t = s / (3 if n < 5 else 2)
            fine.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    fine.append(points[-1])
    rows, side = [], None
    for k, p in enumerate(fine):
        t = k / (len(fine) - 1)
        along = (fine[min(k + 1, len(fine) - 1)] - fine[max(k - 1, 0)]).normalized()
        if side is None:
            side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0)))
        side = (side - along * side.dot(along)).normalized()
        up = side.cross(along).normalized()
        w = fat * (1.0 - t ** 2.0) * (0.70 + 0.42 * math.sin(math.pi * min(1, t * 1.5))) + 0.006
        rows.append([p + side * w * math.cos(a) + up * w * flat * math.sin(a) for a in (2 * math.pi * j / sides for j in range(sides))])
    grid(bm, rows)


def hair(bm):
    # the cap: over the skull, down the back to the neck, open at the face
    rows = []
    for i in range(1, 8):
        t = i / 7 * math.radians(132)
        row = []
        for k in range(24):
            a = 2 * math.pi * k / 24
            front = max(0.0, -math.sin(a)) ** 0.8
            tt = min(t, math.radians(132) - math.radians(76) * front)
            row.append(Vector((0.735 * math.sin(tt) * math.cos(a), (0.735 + 0.075 * max(0.0, math.sin(a))) * math.sin(tt) * math.sin(a), 0.03 + 0.755 * math.cos(tt))))
        rows.append(row)
    grid(bm, list(reversed(rows)))
    # the crown: rough points blown back and to his left (+X), lying over one another
    count = 31
    for i in range(count):
        t = math.acos(1 - (1 - math.cos(math.radians(100))) * (i + 0.5) / count)
        a = i * 2.399963 + rng.uniform(-0.12, 0.12)
        tilt, facing = math.degrees(t), -math.sin(a)
        if (tilt > 46 and facing > 0.45) or (tilt > 84 and facing > 0.10):
            continue
        s = min(1.0, tilt / 100)
        out = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
        along = Vector((math.cos(t) * math.cos(a), math.cos(t) * math.sin(a), -math.sin(t)))
        root = Vector((0, 0, 0.03)) + Vector((out.x * 0.62, out.y * 0.62, out.z * 0.66))
        long = (0.62 + 0.10 * s) * rng.uniform(0.85, 1.25)
        way = (out * (0.80 - 0.40 * s) + along * (0.25 + 0.75 * s) + Vector((0.16, 0.42, 0))).normalized()
        end = root + way * long + Vector((0.10, 0.12, -0.10 - 0.10 * s))
        lock(bm, [root, root + way * long * 0.5 + out * 0.05, end], (0.24 - 0.03 * s) * rng.uniform(0.9, 1.1))
    # the fringe: long thin points over the brow and between the eyes, longest beside the face
    for x, low, lean, fat in ((-0.62, -0.62, -0.05, 0.13), (-0.47, 0.06, 0.02, 0.12), (-0.31, 0.24, -0.02, 0.12), (-0.14, 0.34, 0.03, 0.11), (0.02, 0.04, -0.02, 0.085),
                              (0.17, 0.36, -0.02, 0.11), (0.33, 0.22, 0.03, 0.12), (0.48, 0.04, 0.02, 0.12), (0.62, -0.70, 0.07, 0.13)):
        y = -math.sqrt(max(0.03, 0.66 ** 2 - (x * 0.92) ** 2))
        root = Vector((x * 0.70, y * 0.45, 0.60))
        lock(bm, [root, Vector((x * 0.95, y - 0.10, 0.47)), Vector((x + lean * 0.5, y - 0.13, (0.47 + low) / 2)), Vector((x + lean, y - 0.06, low))], fat)
    # (the mane is its own piece: it goes away for a lift, the rest stays)


def mane(bm):
    # long locks off the back and the sides, down and away behind him, the wind taking them to his left
    count = 20
    for i in range(count):
        u = -1 + 2 * (i + 0.5) / count                       # -1 his right side, 1 his left
        layer = i % 3
        a = math.radians(90 - u * 88)
        out = Vector((math.cos(a), math.sin(a), 0))
        root = out * 0.60 + Vector((0, 0.02, 0.34 - 0.26 * layer))
        long = (3.5 + 0.9 * math.cos(u * 2.2 - 0.5)) * rng.uniform(0.82, 1.12) * (1 - 0.13 * layer)
        wave = rng.uniform(-0.16, 0.16)
        blow = 0.75 + 0.55 * (u + 1) / 2 + rng.uniform(-0.15, 0.15)
        path = [root]
        for k in range(1, 6):
            t = k / 5
            path.append(Vector((
                root.x * (1 + 0.15 * t) + blow * t ** 1.5 * 1.25 + wave * math.sin(t * 5.0) + u * 0.22 * t,
                max(root.y, 0.15) + 0.95 * t ** 0.75 + 1.10 * t ** 2.2 + 0.10 * math.sin(t * 6 + i),
                root.z - long * (0.95 * t - 0.30 * t ** 3) + 0.05 * math.sin(t * 7 + i * 1.3))))
        for k, share in ((3, 0.12), (4, 0.42), (5, 1.0)):    # (the tips swing up, softly)
            path[k] += Vector((0.26, 0.16, 0.34)) * share
        lock(bm, path, 0.215 * rng.uniform(0.85, 1.15), 5, 0.42)


build.piece("DarkHair_Hair", HAIR, hair, smooth=True)
build.piece("DarkMane_Hair", HAIR, mane, smooth=True)

# ---------------------------------------------------------------- the face wrap: eight strips round the lower face, crossing one another
FX = 4.0
STRIPS = [   # middle height at the front, how much higher at the back, tilt to one side, half its height, how far out
    (-0.86, 0.10, 0.02, 0.10, 0.020), (-0.70, 0.08, -0.04, 0.11, 0.005),
    (-0.55, 0.10, 0.03, 0.11, 0.000), (-0.44, 0.14, -0.05, 0.105, 0.012), (-0.33, 0.16, 0.05, 0.10, 0.020),
    (-0.23, 0.20, -0.04, 0.10, 0.030), (-0.13, 0.24, 0.035, 0.095, 0.040), (-0.36, 0.05, 0.17, 0.075, 0.048)]


def skull(a, z):
    """How far out the lower face is, `a` degrees from straight ahead (0) round to the back (180)."""
    t = math.radians(a)
    r = 0.672 + 0.018 * math.cos(t) ** 8 * math.exp(-((z + 0.12) / 0.14) ** 2)
    return r - 0.17 * min(1.0, max(0.0, (-z - 0.36) / 0.36)) ** 1.5


def wrap(bm):
    strips(bm, ((1, -0.045), (1, 0.022), (-0.55, 0.036), (-1, 0.030), (-1, -0.045)))


def lines(bm):
    # the dark line under each strip
    strips(bm, ((-0.90, -0.03), (-0.90, 0.020), (-1.16, 0.026), (-1.16, -0.03)))


def strips(bm, profile):
    n = 44
    for index, (z0, back, tilt, half, off) in enumerate(STRIPS):
        rows = [[] for _ in profile]
        for k in range(n):
            a = 360 * k / n - 180
            t = math.radians(a)
            z = z0 + back * (1 - math.cos(t)) / 2 + tilt * math.sin(t) + 0.012 * math.sin(3 * t + index)
            top = 0.0
            if index == 6:                                   # (the top strip: a small point up on each cheek)
                top = 0.15 * math.exp(-((abs(a) - 50) / 9.0) ** 2)
            for q, (h, d) in enumerate(profile):
                zz = z + h * half + (top if h == 1 else 0)
                r = skull(a, zz) + off + d
                rows[q].append(Vector((FX + r * math.sin(t), -r * math.cos(t), zz)))
        made = [[bm.verts.new(p) for p in row] for row in rows]
        faces = []
        for q in range(len(profile)):
            for k in range(n):
                a, b = made[q], made[(q + 1) % len(profile)]
                faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
        bmesh.ops.recalc_face_normals(bm, faces=faces)


build.piece("FaceWrap_Wrap", WRAP, wrap, smooth=True)
build.piece("FaceWrap_Lines", LINE, lines, smooth=True)

# ---------------------------------------------------------------- paint
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def wander(p, scale, seed=0.0):
    return 0.5 + 0.5 * noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


def paint(name, colour_at):
    o = bpy.data.objects[name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*colour_at(o.matrix_basis @ v.co, v.normal), 1.0)


def hair_paint(p, n):
    shine = max(0.0, wander((p.x * 5, p.y * 5, p.z * 0.9), 1.0, 4) - 0.35) * 1.5
    return mix((0.010, 0.010, 0.014), (0.060, 0.062, 0.085), 0.25 * shine + 0.45 * max(0, n.z) * shine)


def wrap_paint(p, n):
    if n.z < -0.45:
        return (0.012, 0.016, 0.022)
    return mix((0.105, 0.140, 0.170), (0.270, 0.330, 0.375), 0.25 + 0.5 * wander((p.x * 3, p.y * 3, p.z * 14), 1.0, 7) + 0.3 * max(0, n.z))


HOW = {"DarkHair": hair_paint, "DarkWrap": wrap_paint, "DarkLine": lambda p, n: (0.012, 0.016, 0.022)}
for o in list(collection.objects):
    paint(o.name, HOW[o.data.materials[0].name])
for m in bpy.data.materials:
    if m.name.startswith("Ryo"):
        nodes = m.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        reader = nodes.new("ShaderNodeAttribute")
        reader.attribute_name = "Paint"
        m.node_tree.links.new(reader.outputs["Color"], bsdf.inputs["Base Color"])

bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in collection.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("RyoPreview2")
scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.42, 0.46, 0.54, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1300, 800
scene.view_settings.view_transform = "Standard"
for name, eye, at, wide in (("_front", (-3, -14, 0.6), (0.5, 0.8, -0.9), 5.6), ("_side", (-14, -2, 0.6), (0, 1.2, -1.2), 5.6), ("_back", (3, 14, 1.5), (0.6, 0, -1.2), 5.6), ("_wrap", (2.0, -12, 1.0), (4.0, 0, -0.2), 2.4)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
