"""What the people in the gym train and work with (GymPeopleConfig, user 2026-12-26: "start filling in rooms with stuff that the
npcs can be doing"): Ryo's straw roll on its stand (in two pieces, so a cut top slides off), Haruki's rope-bound punching post,
a rack of wooden swords, and a notebook and pencil for the classroom.

1 unit = 1 stud, Z up, front toward -Y. Each one's zero = the floor under its middle (the notebook's: the table; the pencil's: its
grip). StrawTop has the stand's zero: put both at the same place and they are one whole roll.

    blender -b --gpu-backend opengl --python art/scripts/build_training_props_01.py
    blender -b art/blender/TrainingProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/TrainingProps_01.blend --python art/scripts/export_lava_01.py -- art/exports/TrainingProps_01.glb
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

OUT = os.path.join(HERE, "..", "blender", "TrainingProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "TrainingProps_01.png")
AT = {"StrawStand": 0.0, "StrawTop": 5.0, "PunchPost": 10.0, "BladeRack": 17.0, "Notebook": 24.0, "Pencil": 27.0}
TAU = math.tau
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("TrainingProps")
MATS = {n: ph.material("Training" + n, c, roughness=0.8) for n, c in (("Straw", (0.78, 0.62, 0.30)), ("Wood", (0.36, 0.22, 0.12)),
        ("Rope", (0.86, 0.78, 0.60)), ("Paper", (0.95, 0.94, 0.90)))}
rng = random.Random(26)

# ------------------------------------------------------------------------------------------- the straw roll
R, FOOT, CUT, SLOPE, TOP = 0.50, 0.42, 3.95, 0.80, 5.55
N = 28
RIB = [1 + rng.uniform(-0.035, 0.03) for _ in range(N)]
LOWER_TIES, UPPER_TIES = (1.15, 2.25, 3.2), (4.75, 5.25)


def girth(z, k):
    pinch = sum(0.085 * math.exp(-((z - t) / 0.13) ** 2) for t in LOWER_TIES + UPPER_TIES)
    return R * (RIB[k] - pinch)


def tube(bm, rows):
    made = [[bm.verts.new(p) for p in row] for row in rows]
    n = len(rows[0])
    faces = [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for a, b in zip(made, made[1:]) for k in range(n)]
    for row, points in ((made[0], rows[0]), (made[-1], rows[-1])):          # (the ends: a ring inside, then the middle)
        mid = sum(points, Vector()) / n
        inner = [bm.verts.new(mid.lerp(p, 0.5)) for p in points]
        core = bm.verts.new(mid)
        faces += [bm.faces.new((row[k], row[(k + 1) % n], inner[(k + 1) % n], inner[k])) for k in range(n)]
        faces += [bm.faces.new((inner[k], inner[(k + 1) % n], core)) for k in range(n)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def roll(z_low, z_high, steps):
    rows = []
    for i in range(steps + 1):
        t, row = i / steps, []
        for k in range(N):
            a = TAU * k / N
            low, high = z_low(math.cos(a)), z_high(math.cos(a))
            z = low + (high - low) * t
            r = girth(z, k)
            row.append(Vector((r * math.cos(a), r * math.sin(a), z)))
        rows.append(row)
    return rows


def plane(c):
    return CUT + SLOPE * R * c


def ties(bm, heights, thick=0.055):
    for h in heights:
        for turn in (-0.05, 0.05):
            ring(bm, h + turn, R * 0.955, thick)


def ring(bm, z, r, thick, n=20, lean=0.0):
    made = []
    for k in range(n):
        a = TAU * k / n
        out = Vector((math.cos(a), math.sin(a), 0))
        c = out * r + Vector((0, 0, z + lean * math.cos(a)))
        made.append([bm.verts.new(c + out * thick * math.cos(b) + Vector((0, 0, thick * math.sin(b)))) for b in (TAU * j / 6 for j in range(6))])
    faces = [bm.faces.new((made[k][j], made[(k + 1) % n][j], made[(k + 1) % n][(j + 1) % 6], made[k][(j + 1) % 6])) for k in range(n) for j in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def box(bm, middle, size, turn=None, bevel=0.03):
    ph.rounded_box(bm, Vector(middle), Vector(size), bevel, 1, turn or Matrix.Identity(4))


def bar(bm, a, b, r0, r1, n=12, cap=0.0):
    a, b = Vector(a), Vector(b)
    way = (b - a).normalized()
    side = way.orthogonal().normalized()
    up = way.cross(side)
    stops = [(0, r0 * 0.8), (0.02, r0), (0.98, r1), (1, r1 * 0.8)]
    tube(bm, [[a.lerp(b, t) + (side * math.cos(TAU * k / n) + up * math.sin(TAU * k / n)) * r for k in range(n)] for t, r in stops])


def stand_wood(bm):
    for turn in (45, 135):
        box(bm, (0, 0, 0.15 if turn == 45 else 0.17), (2.7, 0.36, 0.26), Matrix.Rotation(math.radians(turn), 4, "Z"))
    box(bm, (0, 0, 0.36), (0.9, 0.9, 0.16), bevel=0.05)


# ------------------------------------------------------------------------------------------- the punching post
def post_wood(bm):
    rows = []
    for i in range(15):
        z = 0.2 + 5.0 * i / 14
        rows.append([Vector((r * math.cos(TAU * k / 18), r * math.sin(TAU * k / 18), z)) for k in range(18)
                     for r in (0.40 * (1 + 0.03 * math.sin(3 * TAU * k / 18 + z * 1.3)) * (1 if i < 14 else 0.86),)])
    tube(bm, rows)
    for turn in (0, 90):
        box(bm, (0, 0, 0.17 if turn else 0.15), (3.0, 0.5, 0.30), Matrix.Rotation(math.radians(turn), 4, "Z"), 0.04)
    for k in range(4):                                                     # (a brace from each foot up to the post)
        out = Matrix.Rotation(TAU * k / 4, 4, "Z") @ Vector((1, 0, 0))
        bar(bm, out * 1.25 + Vector((0, 0, 0.30)), out * 0.32 + Vector((0, 0, 1.35)), 0.10, 0.10, 8)


def post_rope(bm):
    z = 2.75
    while z < 4.55:
        ring(bm, z, 0.415, 0.072, 18, 0.03)
        z += 0.128
    ring(bm, 1.45, 0.41, 0.06, 18)
    ring(bm, 1.57, 0.41, 0.06, 18)


# ------------------------------------------------------------------------------------------- the rack of wooden swords
def rack_wood(bm):
    for x in (-1.9, 1.9):
        box(bm, (x, 0, 1.6), (0.24, 0.42, 3.0), bevel=0.04)
        box(bm, (x, 0, 0.10), (0.34, 1.5, 0.20), bevel=0.04)
        for h in (1.1, 1.95, 2.8):
            box(bm, (x, -0.36, h), (0.20, 0.40, 0.14))
            box(bm, (x, -0.54, h + 0.14), (0.20, 0.09, 0.26))
    box(bm, (0, 0, 0.55), (3.7, 0.16, 0.24), bevel=0.04)


def rack_swords(bm):
    for h, flip in ((1.1, 1), (1.95, -1), (2.8, 1)):
        rows = []
        for i in range(13):                                                # (a gentle curve, the grip end thicker)
            t = i / 12
            x = flip * (-2.5 + 5.0 * t)
            z = h + 0.17 + 0.20 * (2 * t - 1) ** 2 * 0.8
            r = 0.095 if t < 0.27 else 0.075 - 0.03 * max(0, (t - 0.8) / 0.2)
            rows.append([Vector((x, -0.34 + r * 0.8 * math.cos(TAU * k / 10), z + r * math.sin(TAU * k / 10))) for k in range(10)])
        tube(bm, rows)
        ring_x = flip * (-2.5 + 5.0 * 0.28)
        bar(bm, (ring_x - 0.035, -0.34, h + 0.20), (ring_x + 0.035, -0.34, h + 0.20), 0.17, 0.17, 14)


# ------------------------------------------------------------------------------------------- the notebook and pencil
def notebook(bm):
    for side in (-1, 1):
        rows = []
        for i in range(9):
            t = i / 8
            x = side * (0.012 + 0.62 * t)
            z = 0.035 + 0.055 * math.sin(math.pi * min(1, t * 1.15)) ** 0.8 * (1 - 0.35 * t)
            rows.append([Vector(p) for p in ((x, -0.46, 0.012), (x, 0.46, 0.012), (x, 0.46, z), (x, 0.15, z), (x, -0.15, z), (x, -0.46, z))])
        tube_open(bm, rows)


def tube_open(bm, rows):
    made = [[bm.verts.new(p) for p in row] for row in rows]
    n = len(rows[0])
    faces = [bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])) for a, b in zip(made, made[1:]) for k in range(n)]
    faces += [bm.faces.new(made[0]), bm.faces.new(made[-1])]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def pencil(bm):
    rows = [[Vector((r * math.cos(TAU * k / 6), r * math.sin(TAU * k / 6), z)) for k in range(6)]
            for z, r in ((-0.42, 0.008), (-0.30, 0.045), (-0.29, 0.046), (0.42, 0.046), (0.43, 0.050), (0.54, 0.050), (0.56, 0.040))]
    tube_open(bm, rows)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


STRAW, PALE, DARK = (0.70, 0.53, 0.22), (0.93, 0.83, 0.55), (0.42, 0.29, 0.11)
tone = [rng.random() for _ in range(4096)]


def paint(name, p, i):
    if name.endswith("Straw"):
        r = math.hypot(p.x, p.y)
        if r < 0.40:                                                       # (the cut ends: rings of pale stalks)
            return mix(PALE, STRAW, 0.45 * (tone[i % 4096]) + (0.25 if r > 0.15 else 0))
        k = round(math.atan2(p.y, p.x) / TAU * N) % N
        near = abs(p.z - (CUT + SLOPE * p.x))
        streak = mix(STRAW, DARK, 0.55 * tone[k * 7] + 0.12 * tone[i % 4096])
        return mix(mix(streak, PALE, 0.35 * tone[k * 13]), PALE, 0.5 * max(0, 1 - near / 0.10))
    if name.endswith("Rope"):
        return mix((0.90, 0.82, 0.64), (0.66, 0.54, 0.36), 0.8 * tone[(i // 6) * 3 % 4096] * (1 if i % 6 in (4, 5) else 0.5))
    if name == "Notebook_Paper":
        return (0.10, 0.28, 0.55) if p.z < 0.02 else mix((0.97, 0.96, 0.92), (0.80, 0.84, 0.90), 0.5 * tone[i % 4096])
    if name == "Pencil_Wood":
        return (0.12, 0.12, 0.14) if p.z < -0.40 else (0.90, 0.72, 0.48) if p.z < -0.295 else (0.92, 0.45, 0.48) if p.z > 0.425 else (0.98, 0.76, 0.14)
    if name == "BladeRack_Swords":
        return mix((0.80, 0.58, 0.34), (0.62, 0.40, 0.20), tone[i % 4096])
    base = (0.30, 0.17, 0.09) if name.startswith("BladeRack") else (0.44, 0.28, 0.16)
    return mix(base, (0.22, 0.13, 0.07), 0.6 * tone[(i * 5) % 4096])


build.piece("StrawStand_Straw", MATS["Straw"], lambda bm: tube(bm, roll(lambda c: FOOT, plane, 16)))
build.piece("StrawStand_Rope", MATS["Rope"], lambda bm: ties(bm, LOWER_TIES))
build.piece("StrawStand_Wood", MATS["Wood"], stand_wood)
build.piece("StrawTop_Straw", MATS["Straw"], lambda bm: tube(bm, roll(plane, lambda c: TOP, 8)))
build.piece("StrawTop_Rope", MATS["Rope"], lambda bm: ties(bm, UPPER_TIES))
build.piece("PunchPost_Wood", MATS["Wood"], post_wood)
build.piece("PunchPost_Rope", MATS["Rope"], post_rope)
build.piece("BladeRack_Wood", MATS["Wood"], rack_wood)
build.piece("BladeRack_Swords", MATS["Wood"], rack_swords)
build.piece("Notebook_Paper", MATS["Paper"], notebook)
build.piece("Pencil_Wood", MATS["Wood"], pencil)

for o in build.coll.objects:
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*paint(o.name, o.matrix_basis @ v.co, v.index), 1.0)
    o.data.color_attributes.active_color = layer
    o.location.x += AT[o.name.split("_")[0]]
    if o.name.split("_")[1] in ("Straw", "Rope"):
        for f in o.data.polygons:
            f.use_smooth = True
for m in MATS.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("P")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.42, 0.45, 0.52, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy, sun.rotation_euler = 3.0, (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1500, 440
scene.view_settings.view_transform = "Standard"
camera.location = Vector((9.6, -20, 9))
camera.rotation_euler = (Vector((9.6, 0, 2.6)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.ortho_scale = 24
scene.render.filepath = os.path.abspath(PREVIEW)
bpy.ops.render.render(write_still=True)
camera.location = Vector((25.5, -4, 3))
camera.rotation_euler = (Vector((25.5, 0, 0)) - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.ortho_scale = 5
scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_small.png"))
bpy.ops.render.render(write_still=True)
