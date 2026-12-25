"""The FULL VOLUME set's props (our own character Rorik Drumm, References/Full Volume Set Design.md): the big beater, a
drumstick, the drum key, an ear cup, and what his celebration is played on: a rope drum, a cymbal, the great drumhead.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X.

    blender -b --gpu-backend opengl --python art/scripts/build_drum_props_01.py
    blender -b art/blender/DrumProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "DrumProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "DrumProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("DrumProps")
collection = build.coll

HICKORY = ph.material("DrumHickory", (0.55, 0.36, 0.18), roughness=0.5)
FELT = ph.material("DrumFelt", (0.78, 0.70, 0.55), roughness=1.0)
BRASS = ph.material("DrumBrass", (0.55, 0.34, 0.09), metallic=0.9, roughness=0.3)
SHELL = ph.material("DrumShell", (0.40, 0.02, 0.17), roughness=0.25)
SKIN = ph.material("DrumSkin", (0.80, 0.70, 0.52), roughness=0.7)
CORD = ph.material("DrumCord", (0.85, 0.82, 0.78), roughness=0.9)
LEATHER = ph.material("DrumLeather", (0.06, 0.02, 0.07), roughness=0.8)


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


def turned(at, outline, count, axis="Z"):
    """A body turned on a lathe: outline = (how far along the axis, radius), its zero at `at`."""
    def make(bm):
        rows = []
        for z, r in outline:
            row = []
            for k in range(count):
                a = 2 * math.pi * k / count
                p = Vector((r * math.cos(a), r * math.sin(a), z))
                if axis == "Y":
                    p = Vector((p.x, -p.z, p.y))
                row.append(Vector(at) + p)
            rows.append(row)
        grid(bm, rows)
    return make


def tube(bm, path, radius, sides=6, closed=False):
    """A cord along `path`."""
    rows, n = [], len(path)
    up = None
    for i, p in enumerate(path):
        a = path[(i - 1) % n] if closed or i > 0 else p
        b = path[(i + 1) % n] if closed or i < n - 1 else p
        along = (b - a).normalized()
        if up is None:
            up = along.orthogonal().normalized()
        up = (up - along * up.dot(along)).normalized()
        side = along.cross(up)
        rows.append([p + (up * math.cos(t) + side * math.sin(t)) * radius for t in (2 * math.pi * k / sides for k in range(sides))])
    grid(bm, rows)


# ---------------------------------------------------------------- the big beater: 7.8 tall, its felt head at the top
BX = -4.0
build.piece("BigBeater_Shaft", HICKORY, turned((BX, 0, 0), [
    (0.0, 0.05), (0.03, 0.13), (0.14, 0.16), (0.30, 0.15), (0.40, 0.105), (1.9, 0.115), (4.0, 0.105), (6.05, 0.092), (6.5, 0.09)], 14))


def beater_grip(bm):
    path = []
    turns = 11
    for i in range(turns * 12 + 1):
        a = 2 * math.pi * i / 12
        path.append(Vector((BX + 0.118 * math.cos(a), 0.118 * math.sin(a), 0.62 + 1.25 * i / (turns * 12))))
    tube(bm, path, 0.05, 6)


build.piece("BigBeater_Grip", LEATHER, beater_grip)
# (the felt: a fat turnip shape, pressed a little flat where it strikes)
build.piece("BigBeater_Head", FELT, turned((BX, 0, 6.95), [
    (-0.62, 0.12), (-0.56, 0.36), (-0.40, 0.58), (-0.18, 0.70), (0.08, 0.74), (0.32, 0.68), (0.52, 0.52), (0.64, 0.30), (0.69, 0.10)], 26))


def beater_bands(bm):
    for z, r, t in ((6.18, 0.13, 0.055), (6.30, 0.17, 0.06)):
        ph.torus(bm, Vector((BX, 0, z)), r, t, "XY", 20, 8)
    # two brass straps over the felt, crossing on top
    for turn in (0.0, math.pi / 2):
        path = []
        for k in range(23):
            z = -0.60 + 1.30 * k / 22 if k < 22 else 0.70
            prof = [(-0.62, 0.12), (-0.56, 0.36), (-0.40, 0.58), (-0.18, 0.70), (0.08, 0.74), (0.32, 0.68), (0.52, 0.52), (0.64, 0.30), (0.71, 0.0)]
            for (z0, r0), (z1, r1) in zip(prof, prof[1:]):
                if z0 <= z <= z1:
                    r = r0 + (r1 - r0) * (z - z0) / (z1 - z0)
                    break
            else:
                r = 0.0
            path.append(Vector((r + 0.01, 0, z)))
        full = path + [Vector((-p.x, 0, p.z)) for p in reversed(path[:-1])]
        rot = Matrix.Rotation(turn + math.pi / 4, 3, "Z")
        tube(bm, [rot @ p + Vector((BX, 0, 6.95)) for p in full], 0.042, 6)


build.piece("BigBeater_Bands", BRASS, beater_bands)

# ---------------------------------------------------------------- a drumstick, 2.3 long, tip up
SX = -2.4
build.piece("DrumStick_Wood", HICKORY, turned((SX, 0, 0), [
    (0.0, 0.03), (0.03, 0.075), (0.10, 0.085), (1.35, 0.082), (1.95, 0.050), (2.05, 0.040), (2.10, 0.045), (2.17, 0.070), (2.25, 0.068), (2.30, 0.030)], 12))
build.piece("DrumStick_Tape", LEATHER, turned((SX, 0, 0), [(0.14, 0.086), (0.15, 0.094), (0.62, 0.094), (0.63, 0.084)], 12))

# ---------------------------------------------------------------- the drum key on its ring, 1.0 tall
KX = -1.2


def key(bm):
    ph.torus(bm, Vector((KX, 0, 0.93)), 0.085, 0.026, "XZ", 18, 8)
    ph.cylinder(bm, Vector((KX, 0, 0.50)), 0.060, 0.70, "Z", 14)
    ph.cylinder(bm, Vector((KX, 0, 0.13)), 0.105, 0.22, "Z", 4)
    for z, r in ((0.27, 0.085), (0.60, 0.085)):
        ph.torus(bm, Vector((KX, 0, z)), r - 0.02, 0.026, "XY", 16, 6)
    # the two wings you turn it by, each a flat ring
    for side in (-1, 1):
        ph.torus(bm, Vector((KX + side * 0.205, 0, 0.72)), 0.135, 0.042, "XZ", 20, 8)


build.piece("DrumKey_Brass", BRASS, key)

# ---------------------------------------------------------------- an ear cup: outside toward -Y, cushion against the head at y = 0
EX = 0.0
EZ = 0.6
build.piece("EarCup_Shell", SHELL, turned((EX, 0, EZ), [(0.10, 0.43), (0.16, 0.45), (0.27, 0.43), (0.36, 0.36), (0.42, 0.25), (0.445, 0.10)], 24, "Y"))
build.piece("EarCup_Cushion", LEATHER, turned((EX, 0, EZ), [(-0.04, 0.30), (-0.02, 0.40), (0.04, 0.44), (0.10, 0.42), (0.13, 0.30)], 24, "Y"))


def cup_brass(bm):
    ph.torus(bm, Vector((EX, -0.15, EZ)), 0.445, 0.036, "XZ", 28, 8)
    ph.torus(bm, Vector((EX, -0.405, EZ)), 0.20, 0.028, "XZ", 22, 8)
    # the yoke the band runs into
    tube(bm, [Vector((EX + 0.47 * math.cos(a), -0.15, EZ + 0.47 * math.sin(a))) for a in (math.radians(20 + 140 * k / 14) for k in range(15))], 0.045, 8)
    ph.cylinder(bm, Vector((EX, -0.15, EZ + 0.56)), 0.07, 0.18, "Z", 12)


build.piece("EarCup_Brass", BRASS, cup_brass)

# ---------------------------------------------------------------- the rope drum, 2.5 tall, 1.25 across the shell's half
DX, R, LOW, HIGH = 3.0, 1.25, 0.22, 2.42


def around(a, r, z):
    return Vector((DX + r * math.cos(a), r * math.sin(a), z))


build.piece("RopeDrum_Shell", SHELL, turned((DX, 0, 0), [(LOW, R - 0.02), (0.8, R + 0.05), (1.32, R + 0.075), (1.9, R + 0.05), (HIGH, R - 0.02)], 40))
build.piece("RopeDrum_Skin", SKIN, turned((DX, 0, HIGH), [(0.0, R), (0.045, R - 0.02), (0.050, R * 0.6), (0.052, R * 0.25)], 40))


def drum_hoops(bm):
    for z in (LOW + 0.04, HIGH - 0.10):
        ph.torus(bm, Vector((DX, 0, z)), R + 0.085, 0.095, "XY", 40, 8)
    for k in range(3):
        a = 2 * math.pi * k / 3 + 0.4
        ph.cylinder(bm, around(a, R + 0.05, 0.13), 0.075, 0.26, "Z", 10)


build.piece("RopeDrum_Hoops", BRASS, drum_hoops)
PAIRS = 9


def lace(k):
    """The cord's place: k in steps, two to a V."""
    a = math.pi * k / PAIRS
    top = k % 2 == 0
    return a, (HIGH - 0.16 if top else LOW + 0.12)


def drum_cords(bm):
    path = []
    for k in range(2 * PAIRS):
        a0, z0 = lace(k)
        a1, z1 = lace(k + 1)
        for s in range(6):
            t = s / 6
            z = z0 + (z1 - z0) * t
            swell = 0.075 * (1 - ((z - 1.32) / 1.1) ** 2)
            path.append(around(a0 + (a1 - a0) * t, R + 0.045 + swell, z))
    path.append(path[0].copy())
    tube(bm, path, 0.040, 6)


def drum_ears(bm):
    for k in range(PAIRS):
        a = math.pi * (2 * k + 1) / PAIRS
        rows = []
        for z, wide in ((0.52, 0.060), (0.62, 0.085), (0.86, 0.130), (0.95, 0.120)):
            swell = 0.075 * (1 - ((z - 1.32) / 1.1) ** 2)
            c = around(a, R + 0.05 + swell, z)
            out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            rows.append([c + side * wide * math.cos(t) + out * 0.062 * math.sin(t) for t in (2 * math.pi * j / 10 for j in range(10))])
        grid(bm, rows)


build.piece("RopeDrum_Cords", CORD, drum_cords)
build.piece("RopeDrum_Ears", LEATHER, drum_ears)

# ---------------------------------------------------------------- a cymbal, 2.6 across, its bell up, zero at its middle
CX = 6.6


def cymbal(bm):
    top = [(0.02, 0.24), (0.12, 0.235), (0.22, 0.19), (0.28, 0.12), (0.34, 0.105), (0.60, 0.085), (0.90, 0.050), (1.15, 0.015), (1.30, -0.015)]
    n = 44
    rows = []
    for r, z in top:
        rows.append([Vector((CX + r * math.cos(a), r * math.sin(a), 1.0 + z)) for a in (2 * math.pi * k / n for k in range(n))])
    for r, z in reversed(top):
        rows.append([Vector((CX + r * math.cos(a), r * math.sin(a), 1.0 + z - 0.035)) for a in (2 * math.pi * k / n for k in range(n))])
    grid(bm, rows)


build.piece("Cymbal_Brass", BRASS, cymbal)

# ---------------------------------------------------------------- the great drumhead he lands on: 9 across, a low ring round it
GX, GR = 13.0, 4.5
build.piece("GreatDrum_Skin", SKIN, turned((GX, 0, 0), [(0.0, GR), (0.16, GR), (0.172, GR * 0.86), (0.174, GR * 0.83), (0.175, GR * 0.80), (0.176, GR * 0.77), (0.177, GR * 0.74), (0.18, GR * 0.5), (0.18, GR * 0.35), (0.18, GR * 0.2)], 64))


def great_hoop(bm):
    ph.torus(bm, Vector((GX, 0, 0.14)), GR + 0.14, 0.17, "XY", 72, 8)
    for k in range(12):
        a = 2 * math.pi * k / 12
        ph.cylinder(bm, Vector((GX + (GR + 0.36) * math.cos(a), (GR + 0.36) * math.sin(a), 0.13)), 0.11, 0.26, "Z", 10)


build.piece("GreatDrum_Hoop", BRASS, great_hoop)
build.piece("GreatDrum_Rim", SHELL, lambda bm: ph.torus(bm, Vector((GX, 0, 0.06)), GR + 0.36, 0.10, "XY", 72, 6))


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


def hickory(p, n):
    grain = wander((p.x * 10, p.y * 10, p.z * 0.8), 1.0, 3)
    return mix((0.36, 0.20, 0.085), (0.68, 0.45, 0.22), grain)


def felt(p, n):
    struck = max(0.0, 1 - abs(p.z - 6.97) / 0.22) * wander(p, 3, 4)
    return mix(mix((0.56, 0.47, 0.33), (0.82, 0.74, 0.58), wander(p, 7, 2)), (0.34, 0.25, 0.20), 0.55 * struck)


def brass(p, n):
    return mix(mix((0.24, 0.125, 0.026), (0.68, 0.42, 0.11), 0.30 + 0.35 * wander(p, 4, 7) + 0.38 * n.z), (0.92, 0.72, 0.34), 0.7 * max(0.0, n.z * 0.6 - n.y * 0.5) ** 3)


def shell(p, n):
    line = math.exp(-((n.z - 0.12) / 0.10) ** 2)
    return mix(mix((0.18, 0.006, 0.075), (0.46, 0.018, 0.20), 0.35 + 0.65 * wander(p, 1.6, 5)), (0.80, 0.16, 0.46), 0.45 * line)


def skin(middle, radius):
    def at(p, n):
        r = math.hypot(p.x - middle, p.y) / radius
        worn = math.exp(-(r / 0.34) ** 2) * (0.5 + 0.5 * wander(p, 2.2, 6))
        ring = math.exp(-((r - 0.80) / 0.035) ** 2)
        base = mix((0.60, 0.49, 0.32), (0.84, 0.75, 0.57), 0.35 + 0.65 * wander(p, 1.3, 2))
        return mix(mix(base, (0.38, 0.27, 0.19), 0.6 * worn), (0.50, 0.03, 0.22), 0.8 * ring)
    return at


def cordy(p, n):
    return mix((0.50, 0.46, 0.42), (0.90, 0.88, 0.84), 0.3 + 0.7 * wander(p, 12, 1))


def leather(p, n):
    return mix((0.032, 0.008, 0.038), (0.120, 0.036, 0.125), 0.6 * wander(p, 6, 9) + 0.3 * max(0.0, n.z))


for name, how in (("BigBeater_Shaft", hickory), ("BigBeater_Grip", leather), ("BigBeater_Head", felt), ("BigBeater_Bands", brass),
                  ("DrumStick_Wood", hickory), ("DrumStick_Tape", leather), ("DrumKey_Brass", brass), ("EarCup_Shell", shell),
                  ("EarCup_Cushion", leather), ("EarCup_Brass", brass), ("RopeDrum_Shell", shell), ("RopeDrum_Skin", skin(DX, R)),
                  ("RopeDrum_Hoops", brass), ("RopeDrum_Cords", cordy), ("RopeDrum_Ears", leather), ("Cymbal_Brass", brass),
                  ("GreatDrum_Skin", skin(GX, GR)), ("GreatDrum_Hoop", brass), ("GreatDrum_Rim", shell)):
    paint(name, how)
for m in bpy.data.materials:
    if m.name.startswith("Drum"):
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
scene.world = bpy.data.worlds.new("DrumPreview")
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
for name, eye, at, wide in (("", (5.0, -30, 14), (5.4, 0, 3.0), 25.0), ("_small", (-1.4, -12, 3.0), (-1.2, 0, 0.9), 4.2)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
