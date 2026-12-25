"""The props of Ryo Tachi (Ichigo), the first anime set's swordsman: spiky orange hair, a broken half
mask, a great curved blade and a slim black one. From References/Ryo Tachi (Ichigo) Study.md. The mask's pattern and the blade's shape are our own design.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X.

    blender -b --gpu-backend opengl --python art/scripts/build_ryo_props_01.py
    blender -b art/blender/RyoProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "RyoProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "RyoProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("RyoProps")
collection = build.coll

HAIR = ph.material("RyoHair", (0.80, 0.26, 0.03), roughness=0.75)
BONE = ph.material("RyoBone", (0.88, 0.87, 0.83), roughness=0.35)
RED = ph.material("RyoRed", (0.45, 0.01, 0.015), roughness=0.4)
BLACK = ph.material("RyoBlack", (0.015, 0.015, 0.018), roughness=0.45)
STEEL = ph.material("RyoSteel", (0.10, 0.10, 0.12), metallic=0.8, roughness=0.3)
WOOD = ph.material("RyoWood", (0.36, 0.17, 0.06), roughness=0.55)
GOLD = ph.material("RyoGold", (0.95, 0.62, 0.02), roughness=0.3)
CLOTH = ph.material("RyoCloth", (0.86, 0.85, 0.82), roughness=0.9)
EDGE = ph.material("RyoEdge", (0.75, 0.76, 0.80), metallic=0.8, roughness=0.2)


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


def ball(bm, at, size, segments=14, rings=9, turn=Matrix.Identity(3)):
    """An egg: `size` = its three half widths."""
    rows = []
    for i in range(1, rings):
        t = math.pi * i / rings
        rows.append([Vector(at) + turn @ Vector((size[0] * math.sin(t) * math.cos(a), size[1] * math.sin(t) * math.sin(a), -size[2] * math.cos(t)))
                     for a in (2 * math.pi * k / segments for k in range(segments))])
    grid(bm, rows)


def drip(bm, at, length, r, segments=8):
    """A run of honey hanging down from `at`, fat at its end."""
    rows = []
    for z, w in ((0.08, 0.55), (-0.1, 0.62), (-0.45, 0.50), (-0.72, 0.62), (-0.86, 0.95), (-0.96, 0.80), (-1.02, 0.35)):
        zz = z * length
        rows.append([Vector(at) + Vector((r * w * math.cos(a), r * w * math.sin(a), zz)) for a in (2 * math.pi * k / segments for k in range(segments))])
    grid(bm, rows)


def bow(bm, at, size, turn=Matrix.Identity(3)):
    """A ribbon bow facing -Y: two loops, a knot, two tails."""
    at = Vector(at)
    for side in (-1, 1):
        path = [at + turn @ Vector((side * size * x, 0, size * z)) for x, z in ((0, 0), (0.35, 0.30), (0.85, 0.38), (1.0, 0.08), (0.75, -0.18), (0.35, -0.12))]
        strip(bm, path, 0.16 * size, turn @ Vector((0, 1, 0)), 0.035 * size + 0.012, closed=True)
        tail = [at + turn @ Vector((side * size * x, -0.03 * size, size * z)) for x, z in ((0.02, 0), (0.22, -0.45), (0.30, -0.95), (0.48, -1.35))]
        strip(bm, tail, 0.17 * size, turn @ Vector((0, 1, 0)), 0.03 * size + 0.012)
    ball(bm, at + turn @ Vector((0, -0.06 * size, 0)), (0.16 * size, 0.20 * size, 0.17 * size), 10, 6, turn)


def strip(bm, path, half, wide, thick, closed=False):
    """A flat solid ribbon along `path`, `wide` its flat way."""
    rows, n = [], len(path)
    for i, p in enumerate(path):
        a = path[(i - 1) % n] if closed or i > 0 else p
        b = path[(i + 1) % n] if closed or i < n - 1 else p
        along = (b - a).normalized()
        w = (wide - along * wide.dot(along)).normalized()
        up = along.cross(w)
        rows.append([p + w * half + up * thick, p - w * half + up * thick, p - w * half - up * thick, p + w * half - up * thick])
    if closed:
        made = [[bm.verts.new(p) for p in row] for row in rows]
        faces = []
        for a, b in zip(made, made[1:] + made[:1]):
            for k in range(4):
                faces.append(bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k])))
        bmesh.ops.recalc_face_normals(bm, faces=faces)
    else:
        grid(bm, rows)


rng = random.Random(15)

# ---------------------------------------------------------------- the hair: zero in the middle of a head 1.35 tall
HX = 0.0


def lock(bm, root, way, curl, long, fat):
    """One pointed lock: starts inside the cap, grows along `way`, bends toward `curl`, ends in a point."""
    way, curl = Vector(way).normalized(), Vector(curl)
    rows, p, side = [], Vector(root) - way * 0.10, None
    steps = 5
    for k in range(steps + 1):
        t = k / steps
        along = (way + curl * t * 0.9).normalized()
        if k:
            p = p + along * (long + 0.10) / steps
        if side is None:
            side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0)))
        side = (side - along * side.dot(along)).normalized()  # (carried along the lock, so it never twists over)
        up = side.cross(along).normalized()
        w = fat * (1.0 - t ** 1.7) * (0.85 + 0.3 * math.sin(math.pi * min(1, t * 1.6))) + 0.006
        rows.append([p + side * w * math.cos(a) + up * w * 0.55 * math.sin(a) for a in (2 * math.pi * j / 7 for j in range(6))])
    grid(bm, rows)


def hair(bm):
    # the cap under the locks: over the skull, down the back and the sides to the ears, open at the face
    rows = []
    for i in range(1, 9):
        t = i / 8 * math.radians(108)
        row = []
        for k in range(28):
            a = 2 * math.pi * k / 28
            front = max(0.0, -math.sin(a)) ** 0.8
            tt = min(t, math.radians(108) - math.radians(50) * front)
            row.append(Vector((HX + 0.725 * math.sin(tt) * math.cos(a), 0.725 * math.sin(tt) * math.sin(a), 0.03 + 0.755 * math.cos(tt))))
        rows.append(row)
    grid(bm, list(reversed(rows)))
    # short layered points lying over one another, spread evenly over the skull (no rings: rings look like shelves)
    count = 74
    for i in range(count):
        t = math.acos(1 - (1 - math.cos(math.radians(116))) * (i + 0.5) / count)
        a = i * 2.399963 + rng.uniform(-0.10, 0.10)
        tilt, facing = math.degrees(t), -math.sin(a)  # (1 = straight ahead)
        if (tilt > 50 and facing > 0.50) or (tilt > 88 and facing > 0.18):
            continue
        s = min(1.0, tilt / 100)
        out = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
        along = Vector((math.cos(t) * math.cos(a), math.cos(t) * math.sin(a), -math.sin(t)))  # (down the skull)
        root = Vector((HX, 0, 0.03)) + Vector((out.x * 0.67, out.y * 0.67, out.z * 0.70))
        way = out * (0.95 - 0.50 * s) + along * (0.25 + 0.65 * s) + Vector((0, 0.18, 0))
        curl = out * 0.12 + Vector((rng.uniform(-0.25, 0.25), rng.uniform(-0.05, 0.18), rng.uniform(-0.12, 0.10)))
        lock(bm, root, way, curl, (0.53 - 0.15 * s) * rng.uniform(0.85, 1.18), (0.215 - 0.035 * s) * rng.uniform(0.9, 1.1))
    # the fringe: thin points over the brow, one long one down between the eyes, two beside the face
    for x, long, lean, fat in ((-0.60, 0.84, -0.02, 0.13), (-0.45, 0.62, 0.10, 0.13), (-0.28, 0.68, 0.16, 0.12), (-0.12, 0.56, 0.08, 0.11), (0.02, 0.82, -0.05, 0.10),
                               (0.17, 0.60, -0.16, 0.12), (0.32, 0.70, -0.12, 0.12), (0.47, 0.62, -0.05, 0.13), (0.60, 0.84, 0.03, 0.13)):
        high = 0.62 + 0.06 * math.sin(x * 19)
        y = -math.sqrt(max(0.04, 0.62 ** 2 - x * x)) * 0.66
        lock(bm, (HX + x * 0.92, y, high), (lean, -0.78, 0.05), (0.0, 0.42, -1.45), long, fat)


build.piece("SpikyHair_Hair", HAIR, hair, smooth=True)

# ---------------------------------------------------------------- the mask: zero in the middle of the head, its face toward -Y
MX = 3.0


def face_point(a, z, off):
    """A place on the mask: `a` = degrees round from straight ahead, `z` = height, `off` = studs out from its own surface."""
    t = math.radians(a)
    r = 0.655 + 0.035 * math.cos(t) ** 6                       # a ridge down the middle
    r += 0.030 * math.exp(-((abs(a) - 34) / 13) ** 2) * math.exp(-((z + 0.12) / 0.13) ** 2)   # cheekbones
    r += 0.040 * math.exp(-((abs(a) - 24) / 20) ** 2) * math.exp(-((z - 0.27) / 0.07) ** 2)   # brows
    r -= 0.045 * smoothstep((-z - 0.36) / 0.24)                # drawn in at the chin
    r += off
    return Vector((MX + r * math.sin(t), -r * math.cos(t), z))


def smoothstep(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


# the break down the middle: (height, degrees round), a jagged line from the forehead to the chin
BREAK = [(-0.62, 2), (-0.52, 7), (-0.44, -3), (-0.33, 3), (-0.24, -7), (-0.14, -1), (-0.06, -9), (0.05, -3), (0.12, -12), (0.21, -5), (0.27, -15), (0.35, -3), (0.41, -8), (0.48, 10), (0.56, 16), (0.60, 30)]


def break_at(z):
    for (z0, a0), (z1, a1) in zip(BREAK, BREAK[1:]):
        if z0 <= z <= z1:
            return a0 + (a1 - a0) * (z - z0) / (z1 - z0)
    return BREAK[0][1] if z < BREAK[0][0] else BREAK[-1][1]


def outline_at(z):
    """How far round the mask goes at this height, degrees: widest at the cheek, pointed at the chin."""
    if z > 0.1:
        return 66 - 26 * smoothstep((z - 0.1) / 0.5)
    return 66 - 52 * smoothstep((-z - 0.05) / 0.60) ** 1.2


def shell(bm):
    zs = sorted(set([z for z, _ in BREAK] + [-0.57, -0.48, -0.385, -0.285, -0.19, -0.10, 0.0, 0.085, 0.165, 0.24, 0.31, 0.38, 0.445, 0.52]))
    n = 20
    front, back = [], []
    for z in zs:
        lo, hi = break_at(z), outline_at(z)
        front.append([face_point(lo + (hi - lo) * k / n, z, 0.0) for k in range(n + 1)])
        back.append([face_point(lo + (hi - lo) * k / n, z, -0.060) for k in range(n + 1)])
    rows = [f + list(reversed(b)) for f, b in zip(front, back)]
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces, m = [], len(rows[0])
    for a, b in zip(made, made[1:]):
        for k in range(m):
            faces.append(bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k])))
    for row in (made[0], made[-1]):
        for k in range(n):
            faces.append(bm.faces.new((row[k], row[k + 1], row[m - 2 - k], row[m - 1 - k])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    # the teeth: tall rounded pegs along the jaw, standing off the shell
    for a, half, top, low in ((4.5, 2.7, -0.27, -0.45), (11, 2.8, -0.262, -0.45), (17.6, 2.7, -0.25, -0.435), (23.8, 2.5, -0.235, -0.41), (29.5, 2.2, -0.215, -0.375)):
        stroke(bm, [(a, top + 0.012, 0.6), (a, top, 0.95), (a, (top + low) / 2, 1.0), (a - 0.3, low + 0.02, 0.8), (a - 0.5, low, 0.45)], half, 0.045)


def stroke(bm, path, half, high=0.016):
    """A band laid on the mask along `path` = [(degrees, height, share of the half width)]; half in degrees."""
    fine = []
    for (a0, z0, w0), (a1, z1, w1) in zip(path, path[1:]):
        fine += [(a0 + (a1 - a0) * s / 4, z0 + (z1 - z0) * s / 4, w0 + (w1 - w0) * s / 4) for s in range(4)]
    path = (fine if half < 6 and high < 0.03 else path[:-1]) + [path[-1]]
    rows = []
    for k, (a, z, w) in enumerate(path):
        a0, z0, _ = path[max(k - 1, 0)]
        a1, z1, _ = path[min(k + 1, len(path) - 1)]
        da, dz = (a1 - a0) / 88.0, z1 - z0           # (one stud round the mask is about 88 degrees)
        size = math.hypot(da, dz) or 1.0
        na, nz = -dz / size, da / size
        r = half / 88.0 * w
        row = []
        for s, off in ((-1, -0.02), (-1, high * 0.7), (-0.4, high), (0.4, high), (1, high * 0.7), (1, -0.02)):
            row.append(face_point(a + na * r * s * 88, z + nz * r * s, off))
        rows.append(row)
    grid(bm, rows)


def patch(bm, points, high=0.014):
    """A flat shape laid on the mask: its corners as (degrees round, height), filled from its middle, a little raised."""
    fine = []
    for (a0, z0), (a1, z1) in zip(points, points[1:] + points[:1]):
        for k in range(5):
            fine.append((a0 + (a1 - a0) * k / 5, z0 + (z1 - z0) * k / 5))
    ca, cz = sum(p[0] for p in fine) / len(fine), sum(p[1] for p in fine) / len(fine)
    rows = []
    for s, off in ((1.0, -0.02), (1.0, high), (0.66, high), (0.33, high)):
        rows.append([face_point(ca + (a - ca) * s, cz + (z - cz) * s, off) for a, z in fine])
    grid(bm, rows)


def mirrored(points):
    return [(-a, z) for a, z in reversed(points)]


def eyes(bm):
    # the eye's dark: a slanted almond, wide and low; a dark line where the jaws meet, behind the teeth
    patch(bm, [(9, 0.045), (20, 0.005), (36, 0.045), (47, 0.150), (36, 0.165), (22, 0.135)], 0.012)
    stroke(bm, [(1.5, -0.345, 0.5), (10, -0.345, 1), (20, -0.33, 1), (29, -0.30, 1), (35, -0.265, 0.3)], 9.0, 0.010)


def iris(bm):
    patch(bm, [(27 + 6.2 * math.cos(2 * math.pi * k / 8), 0.080 + 0.058 * math.sin(2 * math.pi * k / 8)) for k in range(8)], 0.022)


def marks(bm):
    # our own strokes: like flames blown back from the brow and the cheek, over this side only
    flame = lambda *points: [(a, z, w) for a, z, w in points]
    stroke(bm, flame((2, 0.300, 0.15), (10, 0.325, 0.9), (22, 0.370, 1.0), (33, 0.430, 0.6), (40, 0.500, 0.05)), 3.4)
    stroke(bm, flame((6, 0.235, 0.15), (18, 0.250, 0.9), (32, 0.290, 1.0), (44, 0.350, 0.6), (51, 0.410, 0.05)), 3.4)
    stroke(bm, flame((20, 0.425, 0.1), (26, 0.470, 0.9), (31, 0.525, 0.6), (33, 0.570, 0.05)), 2.8)
    stroke(bm, flame((20, -0.070, 0.10), (32, -0.055, 0.9), (45, 0.000, 0.8), (57, 0.075, 0.05)), 3.2)
    stroke(bm, flame((24, -0.150, 0.10), (36, -0.135, 1.0), (48, -0.085, 0.8), (58, -0.015, 0.05)), 3.2)


build.piece("HalfMask_Shell", BONE, shell)
build.piece("HalfMask_Eye", BLACK, eyes)
build.piece("HalfMask_Iris", GOLD, iris)
build.piece("HalfMask_Marks", RED, marks)

# ---------------------------------------------------------------- the great blade: 7.6 tall, its point up, its flat side to the front
SX = 6.0
GRIP = 1.80
#           height, spine, edge
CURVE = [(0.00, -0.13, 0.13), (0.22, -0.17, 0.17), (0.34, -0.44, 0.30), (0.75, -0.50, 0.56), (1.5, -0.50, 0.64), (2.4, -0.46, 0.70), (3.2, -0.36, 0.76), (4.0, -0.18, 0.82), (4.7, 0.10, 0.85), (5.3, 0.45, 0.85), (5.75, 0.80, 0.84)]


def blade(bm):
    rows = []
    for z, a, e in CURVE:
        mid = a + (e - a) * 0.62
        flat = 0.085 if z > 0.3 else 0.10
        rows.append([Vector((SX + x, y, GRIP + z)) for x, y in ((a, -0.03), (a + 0.05 * (e - a), -flat), (mid, -flat), (mid, flat), (a + 0.05 * (e - a), flat), (a, 0.03))])
    grid(bm, rows)


def edge(bm):
    rows = []
    for z, a, e in CURVE[2:]:
        mid = a + (e - a) * 0.62
        rows.append([Vector((SX + x, y, GRIP + z)) for x, y in ((mid - 0.02, -0.075), (e, -0.006), (e, 0.006), (mid - 0.02, 0.075))])
    grid(bm, rows)


def cloth(bm):
    # the grip bound in white cloth, one turn over the next
    rows, turns = [], 13
    for i in range(turns * 2 + 1):
        z = 0.02 + 1.80 * i / (turns * 2)
        r = (0.150 if i % 2 else 0.118)
        rows.append([Vector((SX + r * math.cos(2 * math.pi * k / 12), r * math.sin(2 * math.pi * k / 12), z + 0.03 * math.cos(2 * math.pi * k / 12))) for k in range(12)])
    grid(bm, rows)


def tail(bm):
    # the cloth's loose ends: out of the grip's end, over and back along the grip (the blade hangs on the back point down)
    for lean, long, wave in ((0.42, 1.35, 0.0), (0.26, 0.90, 1.4)):
        middle = [Vector((SX + 0.02, 0, 0.12)), Vector((SX + 0.10, 0.02, -0.06)), Vector((SX + 0.22, 0.03, -0.05))]
        for k in range(1, 8):
            t = k / 7
            middle.append(Vector((SX + 0.24 + lean * t + 0.05 * math.sin(5 * t + wave) * t, 0.04 + 0.10 * math.sin(6 * t + wave) * t, 0.02 + long * t)))
        strip(bm, middle, 0.085, Vector((0, 1, 0)), 0.016)


build.piece("GreatBlade_Blade", STEEL, blade, smooth=False)
build.piece("GreatBlade_Edge", EDGE, edge, smooth=False)
build.piece("GreatBlade_Cloth", CLOTH, cloth)
build.piece("GreatBlade_Tail", CLOTH, tail)

# ---------------------------------------------------------------- the slim black blade of his second form: 6 long, the same way up
TX = 9.0


def slim(bm):
    rows = []
    for i in range(11):
        t = i / 10
        z = 1.62 + 4.35 * t
        lean = 0.30 * t * t
        wide = 0.115 if i < 10 else 0.012
        rows.append([Vector((TX + lean + x, y, z + (0.16 if x > 0 and i == 10 else 0))) for x, y in ((-wide, -0.022), (-wide, 0.022), (wide * 0.3, 0.040), (wide, 0.0), (wide * 0.3, -0.040))])
    grid(bm, rows)


def slim_red(bm):
    # a thin red light along the edge
    rows = []
    for i in range(10):
        t = i / 10
        z, lean = 1.66 + 4.35 * t, 0.30 * t * t
        rows.append([Vector((TX + lean + x, y, z)) for x, y in ((0.098, -0.014), (0.098, 0.014), (0.128, 0.0))])
    grid(bm, rows)


def slim_grip(bm):
    ph.cylinder(bm, Vector((TX, 0, 0.82)), 0.088, 1.44, "Z", 10)
    for k in range(9):
        ph.torus(bm, Vector((TX, 0, 0.20 + 0.155 * k)), 0.085, 0.022, "XY", 12, 6)
    ph.rounded_box(bm, Vector((TX, 0, 1.58)), (0.40, 0.20, 0.09), 0.03)
    # five links of a cut chain
    for k in range(5):
        ph.torus(bm, Vector((TX + 0.03 * k, 0, 0.03 - 0.135 * k)), 0.062, 0.020, "XZ" if k % 2 == 0 else "YZ", 12, 6)


build.piece("SlimBlade_Blade", STEEL, slim, smooth=False)
build.piece("SlimBlade_Edge", RED, slim_red, smooth=False)
build.piece("SlimBlade_Grip", BLACK, slim_grip)

# ---------------------------------------------------------------- the oath badge: a small wooden shield on a red cord, hung from its top
BX = 11.5


def badge(bm):
    shape = [(-0.36, -0.30), (0.36, -0.30), (0.42, -0.42), (0.36, -0.98), (0.0, -1.22), (-0.36, -0.98), (-0.42, -0.42)]
    cz = -0.72
    rows = [[Vector((BX + x * s, y, cz + (z - cz) * s)) for x, z in shape] for s, y in ((0.88, 0.075), (1.0, 0.04), (1.0, -0.04), (0.88, -0.075))]
    grid(bm, rows)


def badge_mark(bm):
    # our own mark: three strokes, as on the mask
    for z, long in ((-0.52, 0.25), (-0.70, 0.29), (-0.88, 0.21)):
        rows = []
        for k in range(7):
            t = k / 6
            x, h = -long + 2 * long * t, 0.050 * math.sin(math.pi * min(0.97, max(0.03, t))) + 0.004
            zz = z + 0.10 * t * t
            rows.append([Vector((BX + x, -0.060, zz - h)), Vector((BX + x, -0.092, zz - h * 0.8)), Vector((BX + x, -0.092, zz + h * 0.8)), Vector((BX + x, -0.060, zz + h))])
        grid(bm, rows)


def badge_cord(bm):
    ph.torus(bm, Vector((BX, 0, -0.14)), 0.115, 0.034, "XZ", 16, 6)
    ph.rounded_box(bm, Vector((BX, 0, -0.29)), (0.17, 0.20, 0.10), 0.03)


build.piece("OathBadge_Wood", WOOD, badge)
build.piece("OathBadge_Mark", BLACK, badge_mark)
build.piece("OathBadge_Cord", RED, badge_cord)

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
    far = (Vector((p.x - HX, p.y, p.z)).length - 0.70) / 0.50
    strand = wander((p.x * 7, p.y * 7, p.z * 2.5), 1.0, 3)
    return mix(mix((0.30, 0.040, 0.004), (0.86, 0.165, 0.010), 0.34 + 0.62 * far + 0.18 * strand), (1.0, 0.30, 0.035), 0.45 * max(0.0, n.z) ** 3)


def bone(p, n):
    return mix((0.62, 0.60, 0.55), (0.93, 0.92, 0.89), 0.55 + 0.35 * wander(p, 4, 2) + 0.15 * n.z)


def red(p, n):
    return mix((0.28, 0.004, 0.008), (0.62, 0.018, 0.022), wander(p, 6, 4))


def black(p, n):
    return mix((0.006, 0.006, 0.008), (0.05, 0.05, 0.06), 0.6 * wander(p, 5, 7) + 0.4 * max(0.0, n.z))


def steel(p, n):
    return mix((0.012, 0.012, 0.016), (0.075, 0.075, 0.090), 0.7 * wander((p.x * 6, p.y, p.z * 0.8), 1.0, 5))


def wooden(p, n):
    ring = 0.5 + 0.5 * math.sin((p.x * 9 + 0.9 * wander(p, 2.0, 6)) * 5)
    return mix((0.17, 0.065, 0.018), (0.46, 0.215, 0.075), 0.25 + 0.45 * ring + 0.3 * wander((p.x * 14, p.y, p.z * 1.5), 1.0, 9))


def gold(p, n):
    return (1.0, 0.42, 0.01)


def bandage(p, n):
    return mix((0.55, 0.53, 0.50), (0.90, 0.89, 0.86), 0.5 + 0.35 * wander(p, 5, 3) + 0.2 * n.z)


def bright(p, n):
    return mix((0.45, 0.46, 0.50), (0.92, 0.93, 0.96), wander(p, 3, 8))


HOW = {"RyoHair": hair_paint, "RyoBone": bone, "RyoRed": red, "RyoBlack": black, "RyoSteel": steel, "RyoEdge": bright, "RyoGold": gold, "RyoWood": wooden, "RyoCloth": bandage}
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
scene.world = bpy.data.worlds.new("RyoPreview")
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
for name, eye, at, wide in (("_front", (0, -14, 1.2), (0, 0, 0.1), 3.0), ("_side", (-12, -3, 1.4), (0, 0, 0.1), 3.0), ("_mask", (5.5, -12, 0.5), (3.15, -0.3, -0.02), 2.2), ("_blade", (10, -30, 4), (8.4, 0, 3.0), 14.5)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
