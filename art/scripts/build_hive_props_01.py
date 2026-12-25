"""The GOLDEN HIVE set's props (our own character Posy Hexham, References/Golden Hive Set Design.md): the great honey
dipper, the keeper's hat, the bee charm, and what her moves and her corner of the gym are made of: bees, a comb pillar,
running honey, a hive box, a frame of comb, a smoker.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X.

    blender -b --gpu-backend opengl --python art/scripts/build_hive_props_01.py
    blender -b art/blender/HiveProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "HiveProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "HiveProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("HiveProps")
collection = build.coll

WOOD = ph.material("HiveWood", (0.55, 0.36, 0.18), roughness=0.6)
HONEY = ph.material("HiveHoney", (0.75, 0.30, 0.02), roughness=0.08)
WAX = ph.material("HiveWax", (0.75, 0.50, 0.18), roughness=0.5)
STRAW = ph.material("HiveStraw", (0.75, 0.60, 0.33), roughness=0.9)
NET = ph.material("HiveNet", (0.82, 0.80, 0.72), roughness=1.0)
GREEN = ph.material("HiveRibbon", (0.10, 0.25, 0.07), roughness=0.9)
FUR = ph.material("HiveFur", (0.80, 0.45, 0.05), roughness=1.0)
DARK = ph.material("HiveDark", (0.05, 0.025, 0.012), roughness=0.5)
WING = ph.material("HiveWing", (0.85, 0.88, 0.85), roughness=0.3)
BRASS = ph.material("HiveBrass", (0.55, 0.34, 0.09), metallic=0.9, roughness=0.3)
PAINTED = ph.material("HivePaint", (0.80, 0.74, 0.60), roughness=0.7)
TIN = ph.material("HiveTin", (0.45, 0.46, 0.47), metallic=0.8, roughness=0.4)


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


rng = random.Random(6)

# ---------------------------------------------------------------- the great honey dipper: 7.7 tall, its head at the top
BX = -4.0
build.piece("GreatDipper_Shaft", WOOD, turned((BX, 0, 0), [
    (0.0, 0.05), (0.03, 0.13), (0.14, 0.17), (0.30, 0.16), (0.42, 0.11), (1.9, 0.115), (4.0, 0.105), (5.9, 0.10), (6.0, 0.15), (6.08, 0.10), (6.2, 0.10)], 14))
DISCS = ((0.34, 0.0), (0.52, 0.28), (0.62, 0.56), (0.64, 0.84), (0.56, 1.12), (0.38, 1.40))
outline = []
for r, z in DISCS:
    outline += [(z, 0.20), (z + 0.01, r - 0.04), (z + 0.06, r), (z + 0.13, r), (z + 0.18, r - 0.04), (z + 0.19, 0.20)]
outline += [(1.60, 0.19), (1.68, 0.15), (1.72, 0.06)]
build.piece("GreatDipper_Head", WOOD, turned((BX, 0, 6.12), outline, 24))


def dipper_honey(bm):
    for (r0, z0), (r1, z1) in zip(DISCS, DISCS[1:]):
        z, r = (z0 + z1) / 2 + 0.095, min(r0, r1) - 0.02
        rows = []
        for dz, w in ((-0.075, 0.72), (-0.05, 1.0), (0.0, 1.05), (0.05, 1.0), (0.075, 0.72)):
            rows.append([Vector((BX + r * w * math.cos(a), r * w * math.sin(a), 6.12 + z + dz)) for a in (2 * math.pi * k / 24 for k in range(24))])
        grid(bm, rows)
    for a, r, z, long in ((0.4, 0.60, 6.90, 0.62), (1.5, 0.50, 6.42, 0.75), (2.7, 0.62, 6.72, 0.50), (3.6, 0.50, 6.44, 0.95), (4.7, 0.61, 6.88, 0.80), (5.6, 0.50, 6.42, 0.55), (4.3, 0.33, 6.16, 0.70)):
        drip(bm, (BX + r * math.cos(a), r * math.sin(a), z), long, 0.10)


build.piece("GreatDipper_Honey", HONEY, dipper_honey)


def dipper_ribbon(bm):
    path = []
    for i in range(9 * 12 + 1):
        a = 2 * math.pi * i / 12
        path.append(Vector((BX + 0.118 * math.cos(a), 0.118 * math.sin(a), 0.62 + 1.1 * i / 108)))
    tube(bm, path, 0.055, 6)
    ph.torus(bm, Vector((BX, 0, 5.72)), 0.12, 0.055, "XY", 16, 6)
    bow(bm, (BX, -0.16, 5.72), 0.36)


build.piece("GreatDipper_Ribbon", GREEN, dipper_ribbon)

# ---------------------------------------------------------------- the keeper's hat: zero in the middle of its brim, on the head
HX = 0.0
CROWN = [(0.0, 0.80), (0.10, 0.80), (0.34, 0.765), (0.56, 0.68), (0.71, 0.52), (0.79, 0.30), (0.81, 0.10)]
HZ = 1.0
build.piece("KeeperHat_Straw", STRAW, turned((HX, 0, HZ), [(z - 0.06 if z > 0.6 else z, r - 0.055) for z, r in reversed(CROWN)]
    + [(-0.055, 0.86), (-0.055, 1.05), (-0.075, 1.25), (-0.115, 1.45), (-0.165, 1.62), (-0.150, 1.68), (-0.105, 1.68), (-0.060, 1.45), (-0.015, 1.25), (0.005, 1.05), (0.01, 0.90)]
    + CROWN[1:], 40))


def rolled_net(bm):
    """The bee net, rolled up and laid on the brim, tied down in four places."""
    n, rows = 72, []
    for k in range(n):
        a = 2 * math.pi * k / n
        tied = min(abs(math.remainder(a - (math.pi / 4 + math.pi / 2 * j), 2 * math.pi)) for j in range(4))
        fat = 0.075 + 0.075 * min(1.0, tied / 0.28) ** 0.6 + 0.012 * noise.noise(Vector((math.cos(a) * 4, math.sin(a) * 4, 0)))
        out = Vector((math.cos(a), math.sin(a), 0))
        rows.append([Vector((HX, 0, HZ + 0.02 + fat * 0.8)) + out * (0.99 + fat * math.cos(t)) + Vector((0, 0, fat * math.sin(t))) for t in (2 * math.pi * j / 10 for j in range(10))])
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    for a, b in zip(made, made[1:] + made[:1]):
        for k in range(10):
            faces.append(bm.faces.new((a[k], a[(k + 1) % 10], b[(k + 1) % 10], b[k])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)


build.piece("KeeperHat_Net", NET, rolled_net)


def hat_ribbon(bm):
    rows = []
    for dz, r in ((0.17, 0.79), (0.18, 0.815), (0.36, 0.785), (0.37, 0.755)):
        rows.append([Vector((HX + r * math.cos(a), r * math.sin(a), HZ + dz)) for a in (2 * math.pi * k / 40 for k in range(40))])
    grid(bm, rows, caps=False)
    for j in range(4):
        a = math.pi / 4 + math.pi / 2 * j
        rot = Matrix.Rotation(a, 3, "Z")
        ph.torus(bm, Vector((HX, 0, HZ + 0.09)) + rot @ Vector((0.99, 0, 0)), 0.10, 0.028, "XZ" if abs(math.sin(2 * a)) < 0.5 else "XZ", 12, 6)
    bow(bm, (HX, 0.86, HZ + 0.27), 0.34, Matrix.Rotation(math.pi, 3, "Z"))


build.piece("KeeperHat_Ribbon", GREEN, hat_ribbon)


# ---------------------------------------------------------------- bees. They look toward -Y, their zero in their middle
def bee_body(bm, x, z, s):
    ball(bm, (x, 0.24 * s, z - 0.03 * s), (0.23 * s, 0.33 * s, 0.22 * s), 16, 12, Matrix.Rotation(math.radians(8), 3, "X"))
    ball(bm, (x, -0.12 * s, z + 0.02 * s), (0.21 * s, 0.20 * s, 0.205 * s), 14, 9)
    ball(bm, (x, -0.36 * s, z + 0.01 * s), (0.165 * s, 0.145 * s, 0.16 * s), 12, 8)


def bee_dark(bm, x, z, s):
    for side in (-1, 1):
        ball(bm, (x + side * 0.088 * s, -0.460 * s, z + 0.02 * s), (0.060 * s, 0.050 * s, 0.088 * s), 10, 7)
        tube(bm, [Vector((x + side * 0.05 * s, -0.37 * s, z + 0.13 * s)), Vector((x + side * 0.075 * s, -0.40 * s, z + 0.28 * s)), Vector((x + side * 0.15 * s, -0.46 * s, z + 0.36 * s))], 0.016 * s, 5)
        ball(bm, (x + side * 0.155 * s, -0.465 * s, z + 0.365 * s), (0.032 * s,) * 3, 7, 5)
        for y in (-0.20, -0.08, 0.04):
            tube(bm, [Vector((x + side * 0.12 * s, y * s, z - 0.12 * s)), Vector((x + side * 0.20 * s, (y + 0.02) * s, z - 0.22 * s)), Vector((x + side * 0.17 * s, (y + 0.05) * s, z - 0.31 * s))], 0.020 * s, 5)
    tube(bm, [Vector((x, 0.54 * s, z - 0.07 * s)), Vector((x, 0.62 * s, z - 0.09 * s))], 0.022 * s, 5)


def wing(side, x, z, s):
    """Two rounded blades from the shoulder, up and back."""
    def make(bm):
        for long, wide, back, rise in ((0.62, 0.20, 32, 30), (0.42, 0.15, 62, 22)):
            root = Vector((x + side * 0.06 * s, -0.06 * s, z + 0.17 * s))
            out = Matrix.Rotation(math.radians(rise) * -side, 3, "Y") @ (Matrix.Rotation(math.radians(back) * side, 3, "Z") @ Vector((side, 0, 0)))
            across = Matrix.Rotation(math.radians(back) * side, 3, "Z") @ Vector((0, 1, 0))
            up = out.cross(across).normalized() * 0.012 * s
            top, low = [], []
            for k in range(14):
                a = 2 * math.pi * k / 14
                p = root + out * (long * s * (0.5 - 0.5 * math.cos(a))) + across * (wide * s * 0.5 * math.sin(a) * (0.75 + 0.35 * (0.5 - 0.5 * math.cos(a))))
                top.append(p + up)
                low.append(p - up)
            grid(bm, [top, low])
    return make


build.piece("Bee_Fur", FUR, lambda bm: bee_body(bm, 2.4, 0.7, 1.0))
build.piece("Bee_Dark", DARK, lambda bm: bee_dark(bm, 2.4, 0.7, 1.0))
build.piece("Bee_Left", WING, wing(1, 2.4, 0.7, 1.0))
build.piece("Bee_Right", WING, wing(-1, 2.4, 0.7, 1.0))


# (one of a swarm: a single light piece, its wings always spread)
def small_bee(bm):
    ball(bm, (3.8, 0.16, 0.7), (0.17, 0.27, 0.17), 9, 7)
    ball(bm, (3.8, -0.18, 0.72), (0.15, 0.17, 0.15), 8, 6)
    for side in (-1, 1):
        root, tip = Vector((3.8 + side * 0.05, -0.05, 0.84)), Vector((3.8 + side * 0.46, 0.16, 1.05))
        wide = Vector((side * -0.05, 0.12, 0))
        mid = (root + tip) / 2
        up = Vector((0, 0, 0.012))
        ring = [root, mid - wide * 0.9, tip - wide * 0.5, tip + wide * 0.5, mid + wide * 0.9]
        grid(bm, [[p + up for p in ring], [p - up for p in ring]])


build.piece("SmallBee_All", FUR, small_bee)

# ---------------------------------------------------------------- the bee charm on its ring, 1.0 tall, hangs at the belt
CX = 5.0


def charm(bm):
    ph.torus(bm, Vector((CX, 0, 0.93)), 0.085, 0.026, "XZ", 18, 8)
    rot = Matrix.Rotation(math.pi / 2, 3, "X")
    at = Vector((CX, 0, 0.42))
    # (seen from above, its head up, its back to the front)
    ball(bm, at + Vector((0, 0, -0.17)), (0.165, 0.10, 0.24), 14, 10)
    ball(bm, at + Vector((0, 0, 0.13)), (0.155, 0.10, 0.15), 14, 8)
    ball(bm, at + Vector((0, 0, 0.31)), (0.115, 0.085, 0.11), 12, 8)
    for side in (-1, 1):
        for long, wide, down in ((0.44, 0.19, 18), (0.31, 0.14, 48)):
            out = Matrix.Rotation(math.radians(down) * side, 3, "Y") @ Vector((side, 0, 0))
            across = Vector((-out.z, 0, out.x))
            ring = [at + Vector((side * 0.06, -0.07, 0.12)) + out * long * (0.5 - 0.5 * math.cos(a)) + across * wide * 0.5 * math.sin(a) for a in (2 * math.pi * k / 14 for k in range(14))]
            grid(bm, [[p + Vector((0, -0.025, 0)) for p in ring], [p + Vector((0, 0.025, 0)) for p in ring]])


def charm_dark(bm):
    for dz, r in ((-0.06, 0.150), (-0.18, 0.168), (-0.30, 0.130)):
        rows = []
        for z, w in ((-0.028, 0.93), (-0.02, 1.04), (0.02, 1.04), (0.028, 0.93)):
            rows.append([Vector((CX + r * w * math.cos(a), r * 0.62 * w * math.sin(a), 0.42 + dz + z)) for a in (2 * math.pi * k / 18 for k in range(18))])
        grid(bm, rows)
    for side in (-1, 1):
        ball(bm, (CX + side * 0.07, -0.065, 0.76), (0.034, 0.03, 0.042), 8, 6)


build.piece("BeeCharm_Brass", BRASS, charm)
build.piece("BeeCharm_Dark", DARK, charm_dark)

# ---------------------------------------------------------------- a pillar of comb, 5 tall, a cell 2.2 across; its zero on the floor
PX = 8.0


def hexagon(x, r, z, turn=0.0):
    return [Vector((x + r * math.cos(a), r * math.sin(a), z)) for a in (turn + math.pi / 3 * k for k in range(6))]


def pillar_wax(bm):
    grid(bm, [hexagon(PX, r, z) for r, z in ((1.02, 0.0), (1.02, 4.72), (1.10, 4.80), (1.12, 5.0), (1.04, 5.08), (0.94, 5.08), (0.86, 5.0), (0.86, 4.5))])
    for k in range(6):
        a = math.pi / 3 * k
        p = Vector((PX + 1.03 * math.cos(a), 1.03 * math.sin(a), 0))
        ph.cylinder(bm, p + Vector((0, 0, 2.4)), 0.085, 4.8, "Z", 8)
        # a small cell on each side, at its own height
        b = a + math.pi / 6
        out, side = Vector((math.cos(b), math.sin(b), 0)), Vector((-math.sin(b), math.cos(b), 0))
        for z in (3.7 - 0.55 * (k % 2), 2.5 - 0.55 * (k % 2), 1.3 - 0.55 * (k % 2)):
            c = Vector((PX, 0, z)) + out * 0.89
            path = [c + side * 0.36 * math.cos(t) + Vector((0, 0, 0.46 * math.sin(t))) for t in (math.pi / 6 + math.pi / 3 * j for j in range(6))]
            tube(bm, path, 0.065, 5, closed=False)
            tube(bm, [path[5], path[0]], 0.065, 5)


def pillar_honey(bm):
    grid(bm, [hexagon(PX, r, z) for r, z in ((0.80, 4.6), (0.88, 4.88), (0.66, 4.98), (0.30, 5.03))])
    for k in range(6):
        a = math.pi / 3 * k
        b = a + math.pi / 6
        out, side = Vector((math.cos(b), math.sin(b), 0)), Vector((-math.sin(b), math.cos(b), 0))
        for z in (3.7 - 0.55 * (k % 2), 2.5 - 0.55 * (k % 2), 1.3 - 0.55 * (k % 2)):
            c = Vector((PX, 0, z)) + out * 0.90
            ring = lambda s, d: [c + out * d + side * 0.36 * s * math.cos(t) + Vector((0, 0, 0.46 * s * math.sin(t))) for t in (math.pi / 6 + math.pi / 3 * j for j in range(6))]
            grid(bm, [ring(0.95, -0.06), ring(0.95, 0.0), ring(0.55, 0.055)])
    for a, long in ((0.3, 1.3), (1.35, 0.8), (2.5, 1.7), (3.8, 1.0), (5.2, 1.4)):
        r = 1.10 * math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6)
        drip(bm, (PX + r * math.cos(a), r * math.sin(a), 4.98), long, 0.14)


build.piece("HexPillar_Wax", WAX, pillar_wax)
build.piece("HexPillar_Honey", HONEY, pillar_honey)

# ---------------------------------------------------------------- running honey: one sixth of a ring 2.9 out, its zero in the ring's middle
AX = 11.5


def arc(bm):
    rows = []
    for k in range(13):
        a = math.radians(-33 + 66 * k / 12)
        fat = 0.17 + 0.05 * math.sin(k * 1.7)
        c = Vector((AX + 2.9 * math.cos(a), 2.9 * math.sin(a), 1.5 + 0.05 * math.sin(k * 0.9)))
        out = Vector((math.cos(a), math.sin(a), 0))
        rows.append([c + out * fat * 0.75 * math.cos(t) + Vector((0, 0, fat * 1.35 * math.sin(t))) for t in (2 * math.pi * j / 10 for j in range(10))])
    grid(bm, rows)
    for a, long in ((-20, 0.75), (2, 1.05), (22, 0.6)):
        a = math.radians(a)
        drip(bm, (AX + 2.9 * math.cos(a), 2.9 * math.sin(a), 1.40), long, 0.13)


build.piece("HoneyArc_Honey", HONEY, arc)

# the crown it becomes: 1.7 across
RX = 17.0


def crown(bm):
    rows, n = [], 48
    for k in range(n):
        a = 2 * math.pi * k / n
        rows.append([Vector((RX + (0.80 + 0.085 * math.cos(t)) * math.cos(a), (0.80 + 0.085 * math.cos(t)) * math.sin(a), 1.0 + 0.15 * math.sin(t))) for t in (2 * math.pi * j / 8 for j in range(8))])
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    for a, b in zip(made, made[1:] + made[:1]):
        for k in range(8):
            faces.append(bm.faces.new((a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for k in range(6):
        a = 2 * math.pi * k / 6 + math.pi / 6
        out, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        rows = []
        for z, w in ((0.05, 0.24), (0.18, 0.17), (0.36, 0.085), (0.50, 0.055), (0.56, 0.085), (0.63, 0.105), (0.70, 0.08), (0.73, 0.03)):
            c = Vector((RX, 0, 1.0 + z)) + out * (0.80 + 0.07 * z)
            rows.append([c + side * w * math.cos(t) + out * min(w, 0.09) * math.sin(t) for t in (2 * math.pi * j / 8 for j in range(8))])
        grid(bm, rows)
        b = a + math.pi / 6
        drip(bm, (RX + 0.86 * math.cos(b), 0.86 * math.sin(b), 0.95), 0.30 + 0.12 * (k % 3), 0.065)


build.piece("HoneyCrown_Honey", HONEY, crown)

# a puddle 2.8 across, and one falling drop
UX = 20.0


def puddle(bm):
    rows = []
    n = 36
    for r, z in ((1.0, 0.0), (1.05, 0.05), (1.0, 0.10), (0.90, 0.125), (0.6, 0.13), (0.25, 0.13)):
        rows.append([Vector((UX + 1.35 * r * k2 * math.cos(a), 1.35 * r * k2 * math.sin(a), z)) for a, k2 in
                     ((2 * math.pi * k / n, 1 + 0.10 * math.sin(3 * 2 * math.pi * k / n + 1) + 0.07 * math.sin(5 * 2 * math.pi * k / n)) for k in range(n))])
    grid(bm, rows)


build.piece("HoneyPuddle_Honey", HONEY, puddle)
build.piece("HoneyDrop_Honey", HONEY, turned((22.6, 0, 0), [(0.0, 0.10), (0.04, 0.22), (0.16, 0.32), (0.30, 0.34), (0.44, 0.28), (0.60, 0.17), (0.78, 0.08), (0.92, 0.03)], 14))
build.piece("WaxBar_Wax", WAX, lambda bm: ph.rounded_box(bm, Vector((24.6, 0, 0.13)), (2.42, 0.30, 0.26), 0.09))

# ---------------------------------------------------------------- her corner: the hive (its zero on the floor), a frame of comb, the smoker
VX = 28.0


def hive_box(bm):
    for x in (-0.95, 0.95):
        for y in (-0.65, 0.65):
            ph.rounded_box(bm, Vector((VX + x, y, 0.30)), (0.20, 0.20, 0.60), 0.03)
    ph.rounded_box(bm, Vector((VX, -0.12, 0.66)), (2.36, 1.94, 0.12), 0.03)
    for z, tall in ((1.24, 1.00), (2.22, 0.90)):
        for x in (-1.04, 1.04):
            ph.rounded_box(bm, Vector((VX + x, 0, z)), (0.12, 1.60, tall), 0.025)
        for y in (-0.74, 0.74):
            ph.rounded_box(bm, Vector((VX, y, z)), (2.08, 0.12, tall), 0.025)


def hive_green(bm):
    for z in (1.75, 2.69):
        for x in (-1.09, 1.09):
            ph.rounded_box(bm, Vector((VX + x, 0, z)), (0.10, 1.74, 0.12), 0.025)
        for y in (-0.82, 0.82):
            ph.rounded_box(bm, Vector((VX, y, z)), (2.28, 0.10, 0.12), 0.025)
    # the hand holds, and six cells painted on the front
    for z in (1.42, 2.34):
        for x in (-1.10, 1.10):
            ph.rounded_box(bm, Vector((VX + x, 0, z)), (0.10, 0.60, 0.13), 0.03)
    for dx, dz in ((0, 0), (0.30, 0.0), (-0.30, 0.0), (0.15, 0.26), (-0.15, 0.26)):
        rows = [[Vector((VX + dx + 0.155 * math.cos(a), y, 2.12 + dz + 0.155 * math.sin(a))) for a in (math.pi / 6 + math.pi / 3 * k for k in range(6))] for y in (-0.79, -0.835)]
        grid(bm, rows)


def hive_dark(bm):
    ph.rounded_box(bm, Vector((VX, -0.795, 0.84)), (1.30, 0.05, 0.13), 0.015)


def hive_frames(bm):
    for k in range(9):
        if k == 4:
            continue  # (the one she has in her hand)
        x = VX - 0.80 + 0.2 * k
        ph.rounded_box(bm, Vector((x, 0, 2.58)), (0.12, 1.40, 0.10), 0.02)
        ph.rounded_box(bm, Vector((x, 0, 2.22)), (0.07, 1.28, 0.66), 0.02)


build.piece("HiveBox_Box", PAINTED, hive_box)
build.piece("HiveBox_Green", GREEN, hive_green)
build.piece("HiveBox_Dark", DARK, hive_dark)
build.piece("HiveBox_Frames", WAX, hive_frames)

FX, FZ = 32.0, 0.9


def frame_wood(bm):
    ph.rounded_box(bm, Vector((FX, 0, FZ + 0.50)), (1.86, 0.13, 0.12), 0.025)
    ph.rounded_box(bm, Vector((FX, 0, FZ - 0.50)), (1.52, 0.11, 0.09), 0.02)
    for side in (-1, 1):
        ph.rounded_box(bm, Vector((FX + side * 0.72, 0, FZ)), (0.10, 0.13, 1.00), 0.02)


CELL = 0.115


def frame_cells(bm, honey):
    for face in (-1, 1):
        for r in range(5):
            for c in range(7):
                x = (c - 3) * CELL * 1.732 + (r % 2 - 0.5) * CELL * 0.866
                z = (r - 2) * CELL * 1.5
                full = noise.noise(Vector((c * 0.45, r * 0.5, 2.0))) + 0.25 * (2 - r) / 2 < 0.02
                if full != honey or abs(x) > 0.62:
                    continue
                ring = lambda s, d: [Vector((FX + x + CELL * s * math.cos(a), face * d, FZ + z + CELL * s * math.sin(a))) for a in (math.pi / 6 + math.pi / 3 * k for k in range(6))]
                grid(bm, [ring(0.90, 0.02), ring(0.90, 0.058), ring(0.55, 0.080)])


def frame_wax(bm):
    ph.rounded_box(bm, Vector((FX, 0, FZ)), (1.38, 0.08, 0.92), 0.015)
    frame_cells(bm, False)


build.piece("CombFrame_Wood", WOOD, frame_wood)
build.piece("CombFrame_Wax", WAX, frame_wax)
build.piece("CombFrame_Honey", HONEY, lambda bm: frame_cells(bm, True))

SX = 34.6


def smoker_tin(bm):
    outline = [(0.0, 0.30), (0.02, 0.33), (0.10, 0.33), (0.12, 0.31), (0.78, 0.31), (0.80, 0.34), (0.90, 0.34), (0.92, 0.31), (1.10, 0.20), (1.22, 0.13)]
    turned((SX, 0, 0), outline, 20)(bm)
    tube(bm, [Vector((SX, 0, 1.14)), Vector((SX, -0.10, 1.26)), Vector((SX, -0.30, 1.34)), Vector((SX, -0.46, 1.33))], 0.095, 10)


def smoker_bellows(bm):
    ph.rounded_box(bm, Vector((SX, 0.62, 0.52)), (0.56, 0.07, 0.86), 0.025)
    ph.rounded_box(bm, Vector((SX, 0.40, 0.50)), (0.56, 0.07, 0.86), 0.025)


def smoker_leather(bm):
    for k in range(3):
        s = 0.94 if k % 2 else 0.82
        ph.rounded_box(bm, Vector((SX, 0.455 + 0.055 * k, 0.51)), (0.56 * s, 0.05, 0.86 * s), 0.012)


build.piece("Smoker_Tin", TIN, smoker_tin)
build.piece("Smoker_Wood", WOOD, smoker_bellows)
build.piece("Smoker_Leather", GREEN, smoker_leather)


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


def wood(p, n):
    return mix((0.30, 0.16, 0.065), (0.62, 0.40, 0.19), wander((p.x * 9, p.y * 9, p.z * 0.9), 1.0, 3))


def honey(p, n):
    return mix(mix((0.50, 0.135, 0.004), (0.90, 0.38, 0.02), 0.35 + 0.5 * wander(p, 2.2, 4) + 0.25 * n.z), (1.0, 0.72, 0.22), 0.8 * max(0.0, n.z * 0.7 - n.y * 0.45) ** 4)


def wax(p, n):
    return mix((0.50, 0.255, 0.050), (0.88, 0.64, 0.26), 0.30 + 0.45 * wander(p, 3.0, 8) + 0.30 * n.z)


def straw(p, n):
    r = math.hypot(p.x - HX, p.y)
    ring = 0.5 + 0.5 * math.sin(r * 60 + p.z * 60)
    a = math.atan2(p.y, p.x - HX)
    return mix((0.42, 0.29, 0.125), (0.80, 0.63, 0.34), 0.35 * ring + 0.55 * wander((math.cos(a) * 7, math.sin(a) * 7, p.z * 9 + r * 6), 1.0, 2) + 0.12)


def net(p, n):
    return mix((0.52, 0.50, 0.43), (0.88, 0.86, 0.78), 0.2 + 0.8 * wander(p, 9, 1))


def green(p, n):
    return mix((0.035, 0.105, 0.024), (0.135, 0.315, 0.085), 0.3 + 0.5 * wander(p, 6, 9) + 0.25 * n.z)


def striped(x):
    def at(p, n):
        y = p.y
        base = mix((0.62, 0.27, 0.015), (0.95, 0.56, 0.07), 0.3 + 0.6 * wander(p, 9, 2) + 0.2 * n.z)
        dark = max(math.exp(-((y - c) / 0.048) ** 4) for c in (0.17, 0.33, 0.49))
        return mix(base, (0.05, 0.022, 0.010), dark)
    return at


def small(p, n):
    if p.z > 0.842 and abs(p.x - 3.8) > 0.10:
        return (0.86, 0.88, 0.84)
    dark = max(math.exp(-((p.y - c) / 0.05) ** 4) for c in (0.13, 0.29)) if p.y > 0.02 else (1.0 if p.y < -0.25 and abs(p.x - 3.8) > 0.04 and 0.66 < p.z < 0.80 else 0.0)
    return mix((0.95, 0.52, 0.05), (0.05, 0.022, 0.010), dark)


def black(p, n):
    return mix((0.016, 0.008, 0.004), (0.14, 0.09, 0.06), max(0.0, n.z * 0.7 - n.y * 0.5) ** 3)


def wingy(p, n):
    return mix((0.70, 0.76, 0.76), (0.95, 0.96, 0.93), wander(p, 7, 5))


def brass(p, n):
    return mix(mix((0.24, 0.125, 0.026), (0.68, 0.42, 0.11), 0.30 + 0.35 * wander(p, 4, 7) + 0.38 * n.z), (0.92, 0.72, 0.34), 0.7 * max(0.0, n.z * 0.6 - n.y * 0.5) ** 3)


def painted(p, n):
    worn = max(0.0, wander(p, 4.5, 3) - 0.70) * 3.0
    return mix(mix((0.62, 0.56, 0.42), (0.86, 0.81, 0.68), 0.4 + 0.5 * wander(p, 2, 6)), (0.36, 0.22, 0.10), worn)


def tin(p, n):
    return mix(mix((0.16, 0.165, 0.17), (0.56, 0.57, 0.58), 0.4 + 0.5 * wander((p.x, p.y, p.z * 3), 2.5, 6)), (0.10, 0.07, 0.05), max(0.0, p.z - 1.0) * 1.2)


HOW = {"HiveWood": wood, "HiveHoney": honey, "HiveWax": wax, "HiveStraw": straw, "HiveNet": net, "HiveRibbon": green, "HiveDark": black,
       "HiveWing": wingy, "HiveBrass": brass, "HivePaint": painted, "HiveTin": tin}
for o in list(collection.objects):
    name = o.data.materials[0].name
    paint(o.name, small if o.name.startswith("SmallBee") else striped(2.4) if name == "HiveFur" else HOW[name])
for m in bpy.data.materials:
    if m.name.startswith("Hive"):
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
scene.world = bpy.data.worlds.new("HivePreview")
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
for name, eye, at, wide in (("", (6.0, -30, 10), (6.0, 0, 3.0), 26.0), ("_small", (2.6, -12, 4.5), (2.6, 0, 0.9), 7.0), ("_right", (28.0, -30, 12), (27.0, 0, 1.2), 18.0)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
