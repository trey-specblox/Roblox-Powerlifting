"""Haruki Senpu (Naruto)'s solid things: his hair, the loose golden hair of GOLD GALE, the whirl headband, and what his
moves are played with (the spinning ball, the dome of wind lines, the wind that winds round him, the whirl on the floor).
From References/Haruki Senpu (Naruto) Study.md: his colours, our own shapes. The emblem is a three-bladed whirl.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X; zero = the middle of a head 1.35 tall.

    blender -b --gpu-backend opengl --python art/scripts/build_senpu_props_01.py
    blender -b art/blender/SenpuProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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
import senpu_mark

OUT = os.path.join(HERE, "..", "blender", "SenpuProps_01.blend")
GLB = os.path.join(HERE, "..", "exports", "SenpuProps_01.glb")
PREVIEW = os.path.join(HERE, "..", "previews", "SenpuProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("SenpuProps")
collection = build.coll
M = {n: ph.material("Senpu" + n, c, roughness=0.6) for n, c in (
    ("Hair", (0.85, 0.52, 0.09)), ("Gale", (1.0, 0.62, 0.08)), ("Cloth", (0.02, 0.02, 0.025)), ("Steel", (0.55, 0.57, 0.62)),
    ("Mark", (0.02, 0.02, 0.025)), ("Core", (0.75, 0.93, 1.0)), ("Wind", (0.45, 0.80, 1.0)), ("Gold", (1.0, 0.66, 0.10)))}
rng = random.Random(27)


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


def tube(bm, fine, width, sides=5, flat=0.5, up=None):
    """A closed tube along `fine`, `width(t)` wide, `flat` as thick; `up(p)` = which way its thin side faces."""
    rows, side = [], None
    for k, p in enumerate(fine):
        t = k / (len(fine) - 1)
        along = (fine[min(k + 1, len(fine) - 1)] - fine[max(k - 1, 0)]).normalized()
        if up:
            side = along.cross(up(p)).normalized()
        else:
            if side is None:
                side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0)))
            side = (side - along * side.dot(along)).normalized()
        top = side.cross(along).normalized()
        w = width(t)
        rows.append([p + side * w * math.cos(a) + top * w * flat * math.sin(a) for a in (2 * math.pi * j / sides for j in range(sides))])
    grid(bm, rows)


def lock(bm, points, fat, sides=5, flat=0.5, steps=3):
    """One pointed lock of hair, thickest a third of the way."""
    tube(bm, smooth([Vector(p) for p in points], steps), lambda t: fat * (1 - t ** 2.0) * (0.34 + 0.78 * math.sin(math.pi * min(1, t * 1.45 + 0.04))) + 0.006, sides, flat)


def cap(bm, low=128, front=74, deep=0.735):
    """Over the skull and down the back to the neck, open at the face."""
    rows = []
    for i in range(1, 8):
        t = i / 7 * math.radians(low)
        row = []
        for k in range(24):
            a = 2 * math.pi * k / 24
            f = max(0.0, -math.sin(a)) ** 0.8
            tt = min(t, math.radians(low) - math.radians(front) * f)
            row.append(Vector((deep * math.sin(tt) * math.cos(a), (deep + 0.06 * max(0.0, math.sin(a))) * math.sin(tt) * math.sin(a), 0.03 + 0.755 * math.cos(tt))))
        rows.append(row)
    grid(bm, list(reversed(rows)))


def edge(a, low=128, front=74, deep=0.735, up=0.0):
    """A point on the cap's lower edge, `a` radians round (-90 deg = the brow), `up` radians further up."""
    f = max(0.0, -math.sin(a)) ** 0.8
    t = math.radians(low) - math.radians(front) * f - up
    return Vector((deep * math.sin(t) * math.cos(a), (deep + 0.06 * max(0.0, math.sin(a))) * math.sin(t) * math.sin(a), 0.03 + 0.755 * math.cos(t)))


def hairline(bm, back, long, fat, start=-172, end=-8, count=17, lift=0.05, low=128, front=74):
    def rim(a, up=0.0):
        return edge(a, low, front, up=up)

    """Short locks out of the cap's front edge, brushed back: no hood's rim round the face."""
    for i in range(count):
        a = math.radians(start + (end - start) * i / (count - 1))
        root, inner = rim(a, up=0.10) * 0.90, rim(a, up=-0.02) * 1.0
        over = rim(a, up=0.30) + Vector((0, back * 0.5, lift))
        tip = rim(a, up=0.55) + Vector((0, back, lift * 1.3)) if abs(math.cos(a)) < 0.75 else rim(a, up=0.16) + Vector((0, back * 1.5, 0.02))
        lock(bm, [root, inner, inner.lerp(over, 0.55) * 1.05, inner.lerp(tip, long)], fat * rng.uniform(0.85, 1.1), 5, 0.45, 2)


# ================================================================ HARUKI'S HAIR: short sides, a wild top thrown to his left, a stub of a tail
def whirl_hair(bm):
    cap(bm, 113, 59)
    hairline(bm, 0.10, 0.45, 0.075, count=19, low=113, front=59)
    for i in range(12):                                             # the short sides: a few flat points behind each temple
        side = -1 if i % 2 else 1
        u, w = (i // 2 % 3) / 2, i // 6
        a = math.radians(-6 + 44 * u + 10 * w)
        o = Vector((side * math.cos(a), math.sin(a), 0))
        z = 0.24 - 0.25 * w
        r = 0.735 * math.sqrt(max(0.2, 1 - ((z - 0.03) / 0.755) ** 2))
        root = Vector((o.x * r * 0.96, o.y * (r + 0.04) * 0.97, z))
        lock(bm, [root, root + o * 0.065 + Vector((0, 0.10, -0.06)), root + o * 0.02 + Vector((0, 0.26, -0.18))], 0.11, 4, 0.35, 2)
    # the top: thick points, each its own way, all leaning to his left
    for x, y, dx, dy, dz, long, fat in (
            (-0.42, -0.20, -0.42, -0.10, 0.62, 0.50, 0.17), (-0.40, 0.14, -0.50, 0.22, 0.55, 0.52, 0.17), (-0.30, 0.44, -0.20, 0.70, 0.45, 0.58, 0.17),
            (-0.20, -0.34, 0.10, -0.20, 0.90, 0.60, 0.18), (-0.16, 0.02, 0.06, 0.12, 0.95, 0.62, 0.19), (-0.06, 0.34, 0.20, 0.60, 0.70, 0.64, 0.18),
            (0.04, -0.42, 0.48, -0.26, 0.72, 0.74, 0.18), (0.08, -0.12, 0.45, 0.02, 0.80, 0.72, 0.19), (0.16, 0.20, 0.52, 0.36, 0.66, 0.70, 0.18), (0.14, 0.50, 0.40, 0.80, 0.36, 0.60, 0.16),
            (0.28, -0.34, 0.80, -0.20, 0.42, 0.72, 0.17), (0.34, -0.02, 0.86, 0.10, 0.44, 0.70, 0.18), (0.40, 0.28, 0.76, 0.42, 0.34, 0.62, 0.16),
            (0.46, -0.24, 0.90, -0.12, 0.10, 0.52, 0.14), (0.50, 0.06, 0.92, 0.16, 0.08, 0.50, 0.14)):
        z = 0.03 + 0.66 * math.sqrt(max(0.05, 1 - (x * x + y * y) / 0.66 ** 2))
        root, way = Vector((x, y, z)), Vector((dx, dy, dz)).normalized()
        long *= rng.uniform(0.92, 1.12)
        lock(bm, [root - way * 0.10, root + way * long * 0.50 + Vector((-0.03, 0, 0.03)), root + way * long + Vector((0.13, 0.03, -0.10))], fat * 1.12)
    # the fringe: up off the brow and over to his left; two points fall across the headband
    for x, dx, top, tip, fat in ((-0.46, 0.10, 0.82, 0.92, 0.14), (-0.28, 0.24, 0.92, 0.84, 0.16), (-0.08, 0.34, 0.92, 0.62, 0.17), (0.12, 0.40, 0.86, 0.40, 0.16), (0.32, 0.34, 0.76, 0.30, 0.14)):
        y = -math.sqrt(max(0.03, 0.62 ** 2 - (x * 0.9) ** 2))
        lock(bm, [(x * 0.86, y * 0.80, 0.46), (x + dx * 0.20, y - 0.10, top - 0.10), (x + dx * 0.68, y - 0.20, (top + tip) / 2 + 0.03), (x + dx, y - 0.17, tip)], fat)
    for k in range(9):                                              # the nape
        u = -1 + 2 * k / 8
        a = math.radians(90 - u * 62)
        o = Vector((math.cos(a), math.sin(a), 0))
        low = abs(u) ** 1.4                                     # (short by the ears: long there it read as a bob, Studio 2026-12-24)
        lock(bm, [o * 0.64 + Vector((0, 0.05, -0.02 + 0.10 * low)), o * 0.75 + Vector((0, 0.05, -0.24 + 0.20 * low)), o * 0.66 + Vector((0, 0.05 + 0.10 * low, -0.56 + 0.36 * low))], 0.125, 5, 0.5, 2)
    for k in range(8):                                              # the stub of a tail
        a = 2 * math.pi * k / 8
        o = Vector((math.cos(a), 0, math.sin(a)))
        lock(bm, [Vector((0, 0.84, 0.12)) + o * 0.04, Vector((0.02, 1.06, 0.17)) + o * 0.15, Vector((0.10, 1.32, 0.05 + 0.06 * o.z)) + o * 0.27], 0.10)


def tie(bm):
    ph.torus(bm, (0, 0.865, 0.12), 0.09, 0.05, "XZ", 14, 6)


build.piece("WhirlHair_Hair", M["Hair"], whirl_hair, smooth=True)
build.piece("WhirlHair_Tie", M["Cloth"], tie, smooth=True)


# ================================================================ THE GOLDEN HAIR: loose, blown straight BACK, never standing up
def gale_hair(bm, X=5.0):
    at = Vector((X, 0, 0))
    tmp = bmesh.new()
    cap(tmp, 132, 78)
    hairline(tmp, 0.34, 0.95, 0.12, count=15, lift=0.10)
    count = 34
    for i in range(count):
        t = math.acos(1 - (1 - math.cos(math.radians(104))) * (i + 0.5) / count)
        a = i * 2.399963
        out = Vector((math.sin(t) * math.cos(a), math.sin(t) * math.sin(a), math.cos(t)))
        if out.y < -0.16 or out.z < -0.12:
            continue
        root = Vector((out.x * 0.62, out.y * 0.62, 0.03 + out.z * 0.67))
        wind = Vector((0.10 * out.x, 1.0, 0.0))
        along = wind - out * wind.dot(out)
        along = along.normalized() if along.length > 0.30 else Vector((out.x * 0.5, 0.45, -0.85)).normalized()
        long = rng.uniform(0.85, 1.25) * (0.85 + 0.30 * max(0, out.z))
        wave = rng.uniform(-0.10, 0.10)
        p1 = root + (along * 0.96 + out * 0.24).normalized() * long * 0.40
        p2 = p1 + Vector((0.14 * out.x + wave, 0.86, -0.22 - 0.20 * max(0, out.z))) * long * 0.38
        p3 = p2 + Vector((0.10 * out.x - wave, 0.84, 0.10 + 0.18 * rng.random())) * long * 0.38
        lock(tmp, [root, p1, p2, p3], 0.225 * rng.uniform(0.88, 1.15), 5, 0.40)
    for x, high, fat in ((-0.47, 0.58, 0.12), (-0.34, 0.71, 0.15), (-0.20, 0.79, 0.15), (-0.05, 0.82, 0.13), (0.11, 0.85, 0.16), (0.28, 0.75, 0.15), (0.45, 0.61, 0.12)):
        y = -math.sqrt(max(0.03, 0.62 ** 2 - (x * 0.95) ** 2))        # off the brow, over the top and away behind
        lock(tmp, [(x * 0.92, y * 0.92, 0.40), (x * 1.00, y * 0.86, high * 0.86), (x * 0.96 + 0.03, -0.12, high + 0.07), (x * 0.92 - 0.03, 0.42, high - 0.02), (x * 1.05 + 0.05, 0.98, high - 0.16)], fat, 5, 0.45, 2)
    for side in (-1, 1):                                             # two thin locks down beside each temple
        lock(tmp, [(side * 0.58, -0.36, 0.34), (side * 0.72, -0.44, 0.12), (side * 0.69, -0.46, -0.22), (side * 0.78, -0.34, -0.50)], 0.095)
        lock(tmp, [(side * 0.62, -0.22, 0.24), (side * 0.78, -0.24, 0.02), (side * 0.76, -0.22, -0.28), (side * 0.86, -0.06, -0.44)], 0.085)
    for v in tmp.verts:
        v.co += at
    ph._merge(bm, tmp)


build.piece("GaleHair_Hair", M["Gale"], gale_hair, smooth=True)

# ================================================================ THE WHIRL HEADBAND: band 0.70 round inside, its middle 0.40 up
BX, BR, BZ, BH = 10.0, 0.745, 0.40, 0.125


def band(bm):
    n, profile = 48, ((1, -0.02), (1, 0.022), (0.86, 0.034), (-0.86, 0.034), (-1, 0.022), (-1, -0.02))
    rows = [[] for _ in profile]
    for k in range(n):
        a = 2 * math.pi * k / n
        z = BZ + 0.05 * (math.sin(a) + 0) * -1 + 0.006 * math.sin(5 * a)   # (a little lower at the back)
        for q, (h, d) in enumerate(profile):
            rows[q].append(Vector((BX + (BR + d) * math.cos(a), (BR + 0.02 + d) * math.sin(a), z + h * BH)))
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = []
    for q in range(len(profile)):
        for k in range(n):
            a, b = made[q], made[(q + 1) % len(profile)]
            faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    back = Vector((BX, BR + 0.05, BZ - 0.05))
    ph.sphere(bm, back + Vector((0, 0.045, 0)), 0.105, (1.1, 0.8, 0.95), 12, 8)     # the knot
    for s, dz in ((-1, 0.03), (1, -0.03)):
        ph.sphere(bm, back + Vector((s * 0.11, 0.03, dz)), 0.085, (1.25, 0.6, 0.85), 10, 6)


def tails(bm):
    root = Vector((BX, BR + 0.12, BZ - 0.07))
    for s, long, up in ((-1, 1.45, 0.10), (1, 1.72, 0.26)):
        path = [root + Vector((s * 0.03, 0, 0)), root + Vector((s * 0.10, 0.26, -0.10 + up * 0.3)), root + Vector((s * 0.20, 0.62, -0.10 + up)),
                root + Vector((s * 0.22, 1.00, -0.30 + up)), root + Vector((s * 0.34, long, -0.34 + up))]
        tube(bm, smooth(path, 4), lambda t: 0.085 + 0.045 * min(1, t * 2.2), 4, 0.16, lambda p: Vector((1.0, 0.0, 0.25)))


def bent(x, up, depth, r=BR + 0.036):
    a = x / r
    return Vector((BX + (r + depth) * math.sin(a), -(r + 0.02 + depth) * math.cos(a), BZ + 0.05 + up))


def plate(bm):
    # a steel plate bent round the brow, its corners cut, a raised lip, two rivets each end
    n, half, high = 17, 0.36, 0.118
    outer, inner, back = [], [], []
    def outline(w, h, cut):
        pts = []
        for i in range(n):
            pts.append((-w + cut + (2 * w - 2 * cut) * i / (n - 1), h))
        pts += [(w, h - cut), (w, -h + cut)]
        for i in range(n):
            pts.append((w - cut - (2 * w - 2 * cut) * i / (n - 1), -h))
        pts += [(-w, -h + cut), (-w, h - cut)]
        return pts
    rows = [[bent(x, z, d) for x, z in outline(half - i, high - i, 0.045)] for i, d in ((0, -0.03), (0, 0.030), (0.008, 0.038), (0.020, 0.038), (0.028, 0.026))]
    made = [[bm.verts.new(p) for p in row] for row in rows]
    m = len(rows[0])
    faces = []
    for a, b in zip(made, made[1:]):
        for k in range(m):
            faces.append(bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k])))
    for row in (made[0], made[-1]):                                  # filled across, top edge to bottom edge
        for i in range(n - 1):
            faces.append(bm.faces.new((row[i], row[i + 1], row[2 * n + 1 - i - 1 + 0], row[2 * n + 1 - i])))
        faces.append(bm.faces.new((row[n - 1], row[n], row[n + 1], row[n + 2])))
        faces.append(bm.faces.new((row[2 * n + 1], row[2 * n + 2], row[2 * n + 3], row[0])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for x in (-0.305, 0.305):
        for z in (-0.055, 0.055):
            ph.sphere(bm, bent(x, z, 0.028), 0.017, (1, 1, 1), 8, 5)


def mark(bm):
    # three gusts of wind (senpu_mark.py), standing a little proud of the steel
    size, high = 0.108, 0.008
    for pts, wide in senpu_mark.strokes():
        rows = []
        for k, (x, y) in enumerate(pts):
            (x0, y0), (x1, y1) = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
            n = math.hypot(x1 - x0, y1 - y0)
            ox, oy = -(y1 - y0) / n, (x1 - x0) / n
            rows.append([bent((x + ox * wide[k] * q) * size, (y + oy * wide[k] * q) * size - high, d)
                         for q, d in ((1, 0.030), (0.8, 0.040), (-0.8, 0.040), (-1, 0.030), (-1, 0.018), (1, 0.018))])
        grid(bm, rows)


build.piece("WhirlBand_Band", M["Cloth"], band, smooth=True)
build.piece("WhirlBand_Tails", M["Cloth"], tails, smooth=True)
build.piece("WhirlBand_Plate", M["Steel"], plate)
build.piece("WhirlBand_Mark", M["Mark"], mark)


# ================================================================ THE BALL (radius 1): a bright heart and two nests of wind lines
def orbit(bm, middle, radius, tilt, spin, start, arc, wide):
    q = Matrix.Rotation(spin, 3, "Z") @ Matrix.Rotation(tilt, 3, "X")
    n = 22
    pts = []
    for k in range(n + 1):
        t = k / n
        a = start + arc * t
        r = radius * (1 + 0.03 * math.sin(a * 2 + spin))
        pts.append(q @ Vector((r * math.cos(a), r * math.sin(a), 0.10 * radius * math.sin(a * 1.5 + tilt))))
    pts = [middle + p for p in pts]
    tube(bm, pts, lambda t: wide * math.sin(math.pi * min(0.985, max(0.015, t))) ** 0.6, 4, 0.30, lambda p: (p - middle).normalized())


BALL = 16.0
build.piece("GaleBall_Heart", M["Core"], lambda bm: ph.sphere(bm, (BALL, 0, 0), 0.56, (1, 1, 1), 24, 14), smooth=True)


def nest(seed, radius, count, wide):
    r = random.Random(seed)
    def make(bm):
        for i in range(count):
            orbit(bm, Vector((BALL, 0, 0)), radius * r.uniform(0.86, 1.08), math.acos(r.uniform(-0.95, 0.95)), r.uniform(0, 6.28), r.uniform(0, 6.28), r.uniform(2.2, 4.4), wide * r.uniform(0.7, 1.2))
    return make


build.piece("GaleBall_Inner", M["Wind"], nest(3, 0.74, 15, 0.036), smooth=True)
build.piece("GaleBall_Outer", M["Wind"], nest(8, 0.96, 17, 0.030), smooth=True)

# ================================================================ THE DOME (radius 1): thin lines sweeping up and round
DOME = 20.0


def dome(bm):
    r = random.Random(5)
    for i in range(30):
        a0 = 2 * math.pi * (i + r.uniform(-0.3, 0.3)) / 30
        top, turn, low = r.uniform(0.62, 1.42), r.uniform(1.2, 2.2), r.uniform(0.0, 0.35) if i % 3 == 0 else 0.0
        pts = []
        for k in range(17):
            t = k / 16
            e = low + (top - low) * t
            a = a0 + turn * t
            pts.append(Vector((DOME + math.cos(e) * math.cos(a), math.cos(e) * math.sin(a), math.sin(e))))
        wide = r.uniform(0.008, 0.017)
        tube(bm, pts, lambda t: wide * (math.sin(math.pi * min(0.97, max(0.05, t))) ** 0.7) + 0.0012, 4, 0.35, lambda p: (p - Vector((DOME, 0, 0))).normalized())


build.piece("GaleDome_Lines", M["Wind"], dome, smooth=True)

# ================================================================ THE WIND ROUND HIM: three flat ribbons winding up, 1 round and 1 tall
COIL = 24.0


def coil(bm):
    for i in range(3):
        a0 = 2 * math.pi * i / 3
        pts = []
        for k in range(49):
            t = k / 48
            r = 1.0 - 0.30 * t + 0.05 * math.sin(t * 9 + i)
            a = a0 + t * 2 * math.pi * 1.35
            pts.append(Vector((COIL + r * math.cos(a), r * math.sin(a), t * 1.0)))
        tube(bm, pts, lambda t: 0.052 * math.sin(math.pi * min(0.985, max(0.015, t))) ** 0.55, 4, 0.12, lambda p: Vector((p.x - COIL, p.y, 0)).normalized())


build.piece("GaleCoil_Ribbon", M["Gold"], coil, smooth=True)

# ================================================================ THE WHIRL ON THE FLOOR (radius 1): nine flat arms curling out
FLOOR = 28.0


def whirl(bm):
    r = random.Random(11)
    for i in range(9):
        a0 = 2 * math.pi * i / 9
        far, turn = r.uniform(0.82, 1.0), r.uniform(1.5, 2.1)
        pts = []
        for k in range(21):
            t = k / 20
            q = 0.10 + (far - 0.10) * t
            a = a0 - turn * t ** 0.8
            pts.append(Vector((FLOOR + q * math.cos(a), q * math.sin(a), 0.012)))
        tube(bm, pts, lambda t: 0.050 * math.sin(math.pi * min(0.985, max(0.02, t * 0.92 + 0.08))) ** 0.8, 4, 0.10, lambda p: Vector((0, 0, 1)))


build.piece("FloorWhirl_Lines", M["Wind"], whirl, smooth=True)


# ---------------------------------------------------------------- paint
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def wander(p, scale, seed=0.0):
    return 0.5 + 0.5 * noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


def hair_paint(p, n):
    streak = wander((p.x * 3, p.y * 3, p.z * 2.0), 1.6, 4)
    c = mix((0.93, 0.62, 0.10), (1.0, 0.80, 0.20), 0.25 + 0.75 * streak)   # (bright blond: Roblox shows these numbers as they are)
    c = mix(c, (1.0, 0.91, 0.46), 0.55 * max(0, n.z) * streak)
    low = max(0.0, min(1.0, (0.62 - p.z) / 0.45)) * (0.0 if p.y > 0.86 else 1.0)
    c = mix(c, (0.78, 0.47, 0.07), 0.50 * low)
    return c


def gale_paint(p, n):
    far = max(0.0, min(1.0, (p.y - 0.35) / 1.25))
    c = mix((1.0, 0.72, 0.17), (0.95, 0.36, 0.025), far ** 1.2)
    return mix(c, (1.0, 0.86, 0.42), 0.45 * max(0, n.z) * wander((p.x * 4, p.y * 1.4, p.z * 4), 1.0, 9))


def wind_paint(p, n):
    return mix((0.22, 0.60, 1.0), (0.78, 0.95, 1.0), wander((p.x * 2, p.y * 2, p.z * 2), 1.5, 2) * 1.4 - 0.2)


HOW = {"SenpuHair": hair_paint, "SenpuGale": gale_paint, "SenpuCloth": lambda p, n: mix((0.010, 0.010, 0.013), (0.030, 0.029, 0.036), 0.5 * max(0, n.z) + 0.5 * wander(p, 6)),
       "SenpuSteel": lambda p, n: mix((0.30, 0.32, 0.36), (0.66, 0.69, 0.74), wander((p.x * 1.2, p.y, p.z * 22), 1.0, 3)),
       "SenpuMark": lambda p, n: (0.012, 0.012, 0.016), "SenpuCore": lambda p, n: (0.62, 0.90, 1.0), "SenpuWind": wind_paint,
       "SenpuGold": lambda p, n: mix((1.0, 0.50, 0.04), (1.0, 0.80, 0.25), wander((p.x * 2, p.y * 2, p.z * 6), 1.0, 5) * 1.4 - 0.2)}
for o in list(collection.objects):
    colour_at = HOW[o.data.materials[0].name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        p = o.matrix_basis @ v.co
        if o.name.startswith("GaleHair"):
            p = p - Vector((5.0, 0, 0))
        layer.data[v.index].color = (*colour_at(p, v.normal), 1.0)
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

scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("SenpuPreview")
scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.42, 0.46, 0.54, 1)
# (a plain head to judge the hair and the band on, not saved)
skin = ph.material("PreviewSkin", (0.75, 0.48, 0.32), roughness=0.8)
for o in [o for o in collection.objects if o.name.startswith("WhirlBand")]:
    for x in (0, 5.0):
        twin = o.copy()
        twin.location.x += x - BX
        scene.collection.objects.link(twin)
for x in (0, 5.0, 10.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=1, location=(x, 0, 0))
    ball = bpy.context.object
    ball.scale = (0.625, 0.63, 0.675)
    ball.data.materials.append(skin)
    for dx in (-0.22, 0.22):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=12, ring_count=8, radius=0.07, location=(x + dx, -0.585, 0.10))
        bpy.context.object.data.materials.append(M["Mark"])
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 520, 520
scene.view_settings.view_transform = "Standard"
shots = [(f"_{n}{i}", (x + ex, ey, ez), (x, 0.25, 0.05), 2.9) for n, x in (("whirl", 0), ("gale", 5.0)) for i, (ex, ey, ez) in
         enumerate(((0, -3, 0.3), (-2.2, -2.2, 0.9), (3, 0.4, 0.3), (1.6, 2.6, 1.2)))]
shots.append(("_mark", (BX, -3, BZ), (BX, 0, BZ + 0.05), 0.9))
for name, eye, at, wide in shots:
    camera.data.clip_end = 5.5
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
