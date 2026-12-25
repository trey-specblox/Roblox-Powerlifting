"""Sun Wukong (Goku)'s solid things: his silver mane, the mane risen and burning white, the gold circlet, the monkey's tail,
the staff and the cloud he rides. From References/Sun Wukong Study.md and art/ui/wukong/wukong_concept_02.png: the old
novel's Monkey King in our own shapes.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X; for the head's things zero = the middle of a head
1.35 tall; the tail's zero = where it grows from the back; the staff's = its middle.

    blender -b --gpu-backend opengl --python art/scripts/build_wukong_props_01.py
    blender -b art/blender/WukongProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "WukongProps_01.blend")
GLB = os.path.join(HERE, "..", "exports", "WukongProps_01.glb")
PREVIEW = os.path.join(HERE, "..", "previews", "WukongProps_01.png")
AT = {"MonkeyHair": 0.0, "MonkeyFire": 5.0, "GoldCirclet": 10.0, "MonkeyTail": 15.0, "KingStaff": 20.0, "KingCloud": 27.0}

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("WukongProps")
collection = build.coll
M = {n: ph.material("Wukong" + n, c, roughness=0.6) for n, c in (
    ("Hair", (0.80, 0.80, 0.86)), ("Fire", (1.0, 0.95, 0.85)), ("Gold", (0.95, 0.65, 0.16)), ("Fur", (0.30, 0.14, 0.06)),
    ("Iron", (0.03, 0.03, 0.035)), ("Cloud", (0.98, 0.94, 0.86)))}
rng = random.Random(500)


def grid(bm, rows, closed=True, caps=True):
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


def smooth(points, steps):
    fine, n = [], len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        for s in range(steps):
            t = s / steps
            fine.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return fine + [points[-1]]


def tube(bm, fine, width, sides=5, flat=0.5):
    rows, side = [], None
    for k, p in enumerate(fine):
        t = k / (len(fine) - 1)
        along = (fine[min(k + 1, len(fine) - 1)] - fine[max(k - 1, 0)]).normalized()
        if side is None:
            side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0)))
        side = (side - along * side.dot(along)).normalized()
        top = side.cross(along).normalized()
        w = width(t)
        rows.append([p + side * w * math.cos(a) + top * w * flat * math.sin(a) for a in (2 * math.pi * j / sides for j in range(sides))])
    grid(bm, rows)


def lock(bm, points, fat, sides=5, flat=0.5, steps=3):
    """One pointed lock of hair, thickest a third of the way."""
    tube(bm, smooth([Vector(p) for p in points], steps), lambda t: fat * (1 - t ** 3.0) * (0.46 + 0.62 * math.sin(math.pi * min(1, t * 1.25 + 0.04))) + 0.006, sides, flat)


def cap(bm, at, low, front, deep=0.735):
    """Over the skull and down the back to the neck, open at the face."""
    rows = []
    for i in range(1, 8):
        t = i / 7 * math.radians(low)
        row = []
        for k in range(24):
            a = 2 * math.pi * k / 24
            f = max(0.0, -math.sin(a)) ** 0.8
            tt = min(t, math.radians(low) - math.radians(front) * f)
            row.append(at + Vector((deep * math.sin(tt) * math.cos(a), (deep + 0.06 * max(0.0, math.sin(a))) * math.sin(tt) * math.sin(a), 0.03 + 0.755 * math.cos(tt))))
        rows.append(row)
    grid(bm, list(reversed(rows)))


def on_skull(x, y, r=0.68):
    return Vector((x, y, 0.03 + r * math.sqrt(max(0.03, 1 - (x * x + y * y) / r ** 2))))


# ================================================================ THE MANE: thick, swept off the brow and back, wild ends to the shoulders
def mane(bm, at=Vector((0, 0, 0))):
    cap(bm, at, 120, 64)

    def grow(root, way1, way2, long, fat, flat=0.5):
        way1, way2 = Vector(way1).normalized(), Vector(way2).normalized()
        long *= rng.uniform(0.92, 1.10)
        lock(bm, [at + root - way1 * 0.10, at + root + way1 * long * 0.40, at + root + way1 * long * 0.62 + way2 * long * 0.22, at + root + way1 * long * 0.66 + way2 * long * 0.52], fat, 5, flat)
    # over the top: up off the brow, then back and out
    for x, y, fat, long in ((-0.42, -0.36, 0.17, 0.80), (-0.22, -0.48, 0.19, 0.95), (0.00, -0.52, 0.20, 1.02), (0.23, -0.47, 0.19, 0.95), (0.43, -0.34, 0.17, 0.80),
                            (-0.34, -0.10, 0.20, 0.95), (-0.10, -0.18, 0.21, 1.05), (0.14, -0.16, 0.21, 1.05), (0.36, -0.08, 0.20, 0.95),
                            (-0.26, 0.20, 0.21, 0.98), (0.02, 0.18, 0.22, 1.05), (0.28, 0.22, 0.21, 0.98)):
        grow(on_skull(x, y), (x * 0.7 + rng.uniform(-0.1, 0.1), 0.30, 1.0), (x * 1.3 + rng.uniform(-0.2, 0.2), 1.0, 0.10 + rng.uniform(-0.15, 0.2)), long, fat)
    # the sides: back past the ears, the ends flicked out
    for side in (-1, 1):
        for y, z, long, drop in ((-0.24, 0.40, 0.74, 0.15), (-0.12, 0.20, 0.72, -0.25), (0.00, 0.00, 0.70, -0.65), (0.20, 0.32, 0.86, -0.05), (0.26, 0.06, 0.82, -0.60), (0.28, -0.20, 0.76, -1.1)):
            r = 0.72 * math.sqrt(max(0.2, 1 - ((z - 0.03) / 0.755) ** 2))
            root = Vector((side * math.sqrt(max(0.02, r * r - y * y)) * 0.95, y, z))
            grow(root, (side * 0.42, 0.90, drop * 0.5), (side * 0.30, 0.85, drop + rng.uniform(-0.1, 0.15)), long, 0.19)
        # one long lock falls in front of each ear
        lock(bm, [at + Vector(p) for p in ((side * 0.60, -0.34, 0.36), (side * 0.74, -0.42, 0.10), (side * 0.70, -0.43, -0.20), (side * 0.80, -0.36, -0.48))], 0.10)
    # behind: three rows down to the shoulders
    for row, (z, long, down, count) in enumerate(((0.42, 0.95, -0.35, 5), (0.12, 0.98, -0.95, 6), (-0.22, 0.88, -1.7, 6))):
        for k in range(count):
            a = math.radians(90 + (k / (count - 1) - 0.5) * 118)
            r = 0.75 * math.sqrt(max(0.25, 1 - ((z - 0.03) / 0.80) ** 2))
            o = Vector((math.cos(a), math.sin(a), 0))
            grow(o * r * 0.94 + Vector((0, 0, z)), (o.x * 0.8, o.y, down * 0.5), (o.x * 0.45 + rng.uniform(-0.2, 0.2), o.y * 0.7, down + rng.uniform(0, 0.3)), long, 0.205)
    # the fringe: three locks fall over the circlet, to his right
    for pts, fat in ((((-0.10, -0.52, 0.62), (-0.24, -0.76, 0.68), (-0.40, -0.80, 0.46), (-0.46, -0.76, 0.22)), 0.125),
                     (((0.06, -0.54, 0.62), (0.02, -0.80, 0.72), (-0.12, -0.86, 0.52), (-0.17, -0.82, 0.30)), 0.115),
                     (((0.26, -0.48, 0.58), (0.36, -0.72, 0.66), (0.42, -0.76, 0.48), (0.38, -0.74, 0.32)), 0.10)):
        lock(bm, [at + Vector(p) for p in pts], fat)


build.piece("MonkeyHair_Hair", M["Hair"], mane, smooth=True)


# ================================================================ THE MANE RISEN: every lock straight up like a white fire
def fire(bm):
    at = Vector((AT["MonkeyFire"], 0, 0))
    cap(bm, at, 118, 64)
    count = 40
    for i in range(count):
        t = math.acos(1 - (1 - math.cos(math.radians(112))) * (i + 0.5) / count)
        a = i * 2.399963
        o = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
        if o.y < -0.30 and o.z < 0.42:                              # (the face)
            continue
        root = Vector((o.x * 0.66, o.y * 0.66, 0.03 + o.z * 0.70))
        high = 0.72 + 0.62 * max(0.0, o.z) + rng.uniform(-0.10, 0.18)
        sway = Vector((rng.uniform(-0.10, 0.10), rng.uniform(-0.04, 0.10), 0))
        p1 = root + Vector((o.x * 0.34, o.y * 0.30 + 0.03, 0.30)) * high
        p2 = p1 + Vector((o.x * 0.06, o.y * 0.05 + 0.05, 0.42)) * high + sway
        p3 = p2 + Vector((-o.x * 0.12, -o.y * 0.06 + 0.06, 0.44)) * high - sway * 0.6
        lock(bm, [at + root - o * 0.06, at + p1, at + p2, at + p3], 0.25 * rng.uniform(0.9, 1.15), 5, 0.55)
    for x, high, fat in ((-0.42, 0.86, 0.17), (-0.20, 1.10, 0.20), (0.04, 1.24, 0.21), (0.27, 1.05, 0.19), (0.46, 0.84, 0.16)):    # up off the brow
        y = -math.sqrt(max(0.03, 0.62 ** 2 - (x * 0.95) ** 2))
        lock(bm, [at + Vector(p) for p in ((x * 0.9, y * 0.84, 0.46), (x * 1.05, y * 1.12, 0.78), (x * 1.02, y * 0.92, 0.46 + (high - 0.2) * 0.8), (x * 0.92, y * 0.55, 0.46 + high))], fat)


build.piece("MonkeyFire_Hair", M["Fire"], fire, smooth=True)

# ================================================================ THE CIRCLET: a thin gold band that meets over the brow in two cloud curls
CX, CR, CZ = AT["GoldCirclet"], 0.755, 0.36


def around(a, d=0.0, up=0.0):
    """`a` radians round from the brow."""
    return Vector((CX + (CR + d) * math.sin(a), -(CR + 0.02 + d) * math.cos(a), CZ + 0.05 * math.cos(a) + up))


def circlet(bm):
    n, sides = 48, 8
    rows = []
    for k in range(n):
        a = 2 * math.pi * k / n
        rows.append([around(a, 0.020 * math.cos(b), 0.042 * math.sin(b)) for b in (2 * math.pi * j / sides for j in range(sides))])
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = [bm.faces.new((made[k][j], made[k][(j + 1) % sides], made[(k + 1) % n][(j + 1) % sides], made[(k + 1) % n][j])) for k in range(n) for j in range(sides)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for side in (-1, 1):                                             # the two curls, winding in over the brow
        pts = []
        for i in range(27):
            t = i / 26
            turn = math.radians(-90 + 480 * t)
            r = 0.115 * (1 - 0.74 * t)
            pts.append(around((side * (0.135 - r * math.cos(turn + math.pi / 2) * 0.95 + 0.0)) / CR, 0.034, 0.075 + r * math.sin(turn + math.pi / 2) - 0.02))
        tube(bm, pts, lambda t: 0.030 * (1 - 0.25 * t), 6, 0.8)
        ph.sphere(bm, pts[-1], 0.036, (1, 0.8, 1), 8, 6)
        tube(bm, [around(side * a, 0.024, 0.052 + 0.02 * math.sin(a * 9)) for a in (0.24 + 0.05 * i for i in range(9))], lambda t: 0.020 * (1 - 0.75 * t), 5, 0.8)
    ph.sphere(bm, around(0, 0.045, 0.045), 0.045, (0.9, 0.7, 1.25), 10, 8)


build.piece("GoldCirclet_Gold", M["Gold"], circlet, smooth=True)


# ================================================================ THE TAIL: out from the small of the back, down, then up in a curl
def tail(bm):
    at = Vector((AT["MonkeyTail"], 0, 0))
    path = smooth([at + Vector(p) for p in ((0, -0.12, 0.02), (0.04, 0.35, -0.10), (0.22, 0.85, -0.42), (0.55, 1.35, -0.55), (0.95, 1.65, -0.10), (1.12, 1.62, 0.60), (0.98, 1.42, 1.18), (0.66, 1.26, 1.36), (0.46, 1.20, 1.10), (0.58, 1.22, 0.88))], 4)
    n = len(path)
    rows, side = [], None
    for k, p in enumerate(path):
        t = k / (n - 1)
        along = (path[min(k + 1, n - 1)] - path[max(k - 1, 0)]).normalized()
        if side is None:
            side = along.cross(Vector((0, 0, 1)))
        side = (side - along * side.dot(along)).normalized()
        top = side.cross(along).normalized()
        w = (0.135 + 0.055 * math.sin(math.pi * min(1, t * 1.1))) * (1 if t < 0.93 else math.sqrt(max(0.05, 1 - ((t - 0.93) / 0.07) ** 2)))
        ring = []
        for j in range(10):
            a = 2 * math.pi * j / 10
            r = w * (1.0 + 0.10 * (-1) ** (j + k) + 0.10 * noise.noise(Vector((j * 1.7, k * 0.9, 3))))      # (fur: ruffled, not a pipe)
            ring.append(p + side * r * math.cos(a) + top * r * math.sin(a))
        rows.append(ring)
    grid(bm, rows)
    side = None
    for k in range(2, n - 2):                                        # tufts lying along it
        p = path[k]
        along = (path[k + 1] - path[k - 1]).normalized()
        if side is None:
            side = along.cross(Vector((0, 0, 1)))
        side = (side - along * side.dot(along)).normalized()
        top = side.cross(along).normalized()
        for j in range(5):
            a = 2 * math.pi * (j + 0.5 * (k % 2)) / 5 + rng.uniform(-0.2, 0.2)
            o = side * math.cos(a) + top * math.sin(a)
            r = 0.135 + 0.055 * math.sin(math.pi * k / n)
            lock(bm, [p + o * r * 0.80, p + o * (r * 1.12) + along * 0.10, p + o * (r * 1.30) + along * 0.26], 0.068, 4, 0.6, 1)


build.piece("MonkeyTail_Fur", M["Fur"], tail, smooth=True)

# ================================================================ THE STAFF: black iron, 7.4 long, its gold ends turned and banded
SX, HALF = AT["KingStaff"], 3.7


def turned(bm, profile, sides=16):
    grid(bm, [[Vector((SX + r * math.cos(a), r * math.sin(a), z)) for a in (2 * math.pi * j / sides for j in range(sides))] for z, r in profile])


build.piece("KingStaff_Iron", M["Iron"], lambda bm: turned(bm, [(-HALF + 0.85, 0.088), (-1.2, 0.092), (0, 0.094), (1.2, 0.092), (HALF - 0.85, 0.088)]), smooth=True)


def ends(bm):
    for s in (-1, 1):
        rows = [(0.80, 0.094), (0.80, 0.130), (0.84, 0.142), (0.90, 0.142), (0.94, 0.122), (1.00, 0.116), (1.40, 0.120), (1.44, 0.138), (1.50, 0.138), (1.54, 0.120), (1.62, 0.132), (1.68, 0.132), (1.72, 0.118), (1.76, 0.08)]
        # (from the middle outward: the last ring is the end)
        turned(bm, [(s * (HALF - 1.76 + z), r) for z, r in (rows if s > 0 else list(reversed(rows)))])
        for turn in range(2):                                        # a cloud band winding round each end
            pts = []
            for i in range(25):
                t = i / 24
                a = turn * math.pi + t * 2.4 * math.pi
                pts.append(Vector((SX + 0.128 * math.cos(a), 0.128 * math.sin(a), s * (HALF - 1.76 + 1.02 + 0.36 * t))))
            tube(bm, pts, lambda t: 0.022, 5, 0.8)


build.piece("KingStaff_Gold", M["Gold"], ends, smooth=True)


# ================================================================ THE CLOUD: a low heap of curls, 3.6 wide, flat enough to stand on
def cloud(bm):
    at = Vector((AT["KingCloud"], 0, 0))
    balls = [((0, 0, 0), 0.95, (1.55, 1.15, 0.42))]
    for k in range(11):
        a = 2 * math.pi * k / 11 + rng.uniform(-0.1, 0.1)
        r = rng.uniform(0.40, 0.56)
        balls.append(((1.28 * math.cos(a), 0.92 * math.sin(a), rng.uniform(-0.10, 0.04)), r, (1.1, 1.0, 0.72)))
    for k in range(6):
        a = 2 * math.pi * k / 6 + 0.4
        balls.append(((0.72 * math.cos(a), 0.50 * math.sin(a), -0.28), rng.uniform(0.42, 0.52), (1.2, 1.0, 0.7)))
    for k, (x, y, z, r) in enumerate(((0.3, 1.45, -0.05, 0.34), (0.1, 1.95, 0.02, 0.25), (0.28, 2.32, 0.10, 0.16))):   # its tail, behind
        balls.append(((x, y, z), r, (1.0, 1.35, 0.8)))
    for middle, r, shape in balls:
        ph.sphere(bm, at + Vector(middle), r, shape, 12, 8)
    for side in (-1, 1):                                             # a curl on each side of the front
        pts = []
        for i in range(23):
            t = i / 22
            turn = math.radians(-60 + 470 * t)
            r = 0.40 * (1 - 0.72 * t)
            pts.append(at + Vector((side * (0.72 + r * math.cos(turn)), -1.12 - 0.14 * t, -0.02 + r * 0.8 * math.sin(turn))))
        tube(bm, pts, lambda t: 0.115 * (1 - 0.35 * t), 7, 0.9)


build.piece("KingCloud_Cloud", M["Cloud"], cloud, smooth=True)


# ---------------------------------------------------------------- paint
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def wander(p, scale, seed=0.0):
    return 0.5 + 0.5 * noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


def hair_paint(p, n):
    c = mix((0.60, 0.60, 0.70), (0.90, 0.90, 0.95), 0.2 + 0.9 * wander((p.x * 3, p.y * 1.4, p.z * 2.4), 1.6, 4))
    c = mix(c, (0.98, 0.98, 1.0), 0.6 * max(0, n.z))
    return mix(c, (0.40, 0.39, 0.52), 0.55 * max(0.0, -n.z) + 0.25 * max(0.0, min(1.0, (-0.1 - p.z) / 0.5)))


def fire_paint(p, n):
    up = max(0.0, min(1.0, (p.z - 0.5) / 1.6))
    c = mix((1.0, 0.97, 0.90), (1.0, 0.86, 0.55), up ** 1.4)
    c = mix(c, (1.0, 0.62, 0.42), 0.7 * max(0.0, up - 0.55) / 0.45)
    return mix(c, (1.0, 0.80, 0.52), 0.35 * max(0.0, -n.z) + 0.25 * wander((p.x * 4, p.y * 4, p.z * 1.5), 1.0, 9))


def fur_paint(p, n):
    c = mix((0.22, 0.095, 0.035), (0.46, 0.24, 0.10), wander((p.x * 3, p.y * 3, p.z * 3), 2.2, 2))
    return mix(c, (0.56, 0.32, 0.15), 0.35 * max(0, n.z))


HOW = {"WukongHair": hair_paint, "WukongFire": fire_paint, "WukongFur": fur_paint,
       "WukongGold": lambda p, n: mix((0.74, 0.42, 0.07), (1.0, 0.80, 0.34), 0.45 + 0.5 * n.z + 0.35 * (wander(p, 5, 3) - 0.5)),
       "WukongIron": lambda p, n: mix((0.022, 0.022, 0.028), (0.07, 0.07, 0.085), wander((p.x * 4, p.y * 4, p.z * 1.2), 1.0, 6)),
       "WukongCloud": lambda p, n: mix((0.95, 0.72, 0.42), (1.0, 0.97, 0.90), 0.55 + 0.6 * n.z)}
for o in list(collection.objects):
    colour_at = HOW[o.data.materials[0].name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    off = Vector((AT[o.name.split("_")[0]], 0, 0))
    for v in o.data.vertices:
        layer.data[v.index].color = (*colour_at(o.matrix_basis @ v.co - off, v.normal), 1.0)
    o.data.color_attributes.active_color = layer
for m in M.values():
    nodes = m.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], bsdf.inputs["Base Color"])

bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in collection.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])
bpy.ops.export_scene.gltf(filepath=os.path.abspath(GLB), export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)

# ---------------------------------------------------------------- pictures (one-sided, as Roblox draws)
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("WukongPreview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.30, 0.33, 0.40, 1)
skin = ph.material("PreviewSkin", (0.75, 0.48, 0.32), roughness=0.8)
ring = bpy.data.objects["GoldCirclet_Gold"]
for x in (0, AT["MonkeyFire"]):
    twin = ring.copy()
    twin.location.x += x - CX
    scene.collection.objects.link(twin)
for x in (0, AT["MonkeyFire"], CX):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=1, location=(x, 0, 0))
    ball = bpy.context.object
    ball.scale = (0.625, 0.63, 0.675)
    ball.data.materials.append(skin)
    for dx in (-0.22, 0.22):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.07, location=(x + dx, -0.585, 0.10))
        bpy.context.object.data.materials.append(M["Iron"])
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
camera.data.clip_end = 6.5
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 460, 460
scene.view_settings.view_transform = "Standard"
ROUND = ((0, -3, 0.3), (-2.2, -2.2, 0.9), (3, 0.4, 0.3), (1.6, 2.6, 1.2))
shots = [(f"hair{i}", e, (0, 0.25, 0.05), 3.0) for i, e in enumerate(ROUND)]
shots += [(f"fire{i}", (5 + e[0], e[1], e[2]), (5, 0.1, 0.75), 3.8) for i, e in enumerate(ROUND)]
shots += [("circlet", (CX - 0.6, -3, 0.7), (CX, 0, 0.35), 1.9), ("tail", (AT["MonkeyTail"] - 1.0, 4.6, 1.4), (AT["MonkeyTail"] + 0.5, 0.9, 0.35), 2.9),
          ("staff", (SX, -5, 0.5), (SX, 0, 0), 7.8), ("cloud", (AT["KingCloud"] - 2, -4.5, 2.4), (AT["KingCloud"], 0.3, 0), 4.6)]
for name, eye, at, wide in shots:
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
