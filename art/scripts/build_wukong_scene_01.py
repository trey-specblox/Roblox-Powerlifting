"""What Sun Wukong (Goku)'s scenes are played with (References/Sun Wukong Study.md): the golden giant that stands up behind the
lifter, the mountain that comes down on them and its rocks, the slabs of floor that lift, the aura, the ring that runs out over
the floor and the curl of cloud that snaps shut.

1 unit = 1 stud, Z up, front toward -Y; each model's zero = the floor under its middle. The giant's four arm pieces have their
zero at their own joint (JOINTS below; client Meet/WukongKit has the same numbers).

    blender -b --gpu-backend opengl --python art/scripts/build_wukong_scene_01.py
    blender -b art/blender/WukongScene_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "WukongScene_01.blend")
GLB = os.path.join(HERE, "..", "exports", "WukongScene_01.glb")
PREVIEW = os.path.join(HERE, "..", "previews", "WukongScene_01.png")
AT = {"KingGiant": 0.0, "KingMountain": 24.0, "MountainRocks": 42.0, "FloorSlabs": 58.0, "KingAura": 70.0, "KingRing": 80.0, "CloudCurl": 90.0}
# (the giant's joints, right side = -X seen from the front; mirrored for the left)
SHOULDER, ELBOW = Vector((3.05, 0.10, 5.95)), Vector((3.75, 0.15, 3.55))

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("WukongScene")
collection = build.coll
M = {n: ph.material("Scene" + n, c, roughness=0.6) for n, c in (
    ("Spirit", (0.95, 0.62, 0.16)), ("Eyes", (0.85, 1.0, 0.9)), ("Dark", (0.25, 0.02, 0.02)), ("Rock", (0.4, 0.38, 0.36)),
    ("Crack", (1.0, 0.75, 0.25)), ("Slab", (0.8, 0.8, 0.8)), ("Flame", (1.0, 0.75, 0.3)), ("Core", (1, 0.97, 0.88)), ("Cloud", (0.98, 0.94, 0.86)))}
rng = random.Random(108)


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
    tube(bm, smooth([Vector(p) for p in points], steps), lambda t: fat * (1 - t ** 3.0) * (0.46 + 0.62 * math.sin(math.pi * min(1, t * 1.25 + 0.04))) + 0.01, sides, flat)


def sculpt(name, mat, blobs, most, extra=None, voxel=0.085, soft=6, detail=None):
    """Blobs (middle, radii, turn) melted into one skin; `extra(bm)`: hard pieces laid into it afterwards, not melted."""
    bm = bmesh.new()
    for middle, radii, *turn in blobs:
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=20, v_segments=14, radius=1)
        m = Matrix.Translation(Vector(middle)) @ (Matrix.Rotation(math.radians(turn[0][0]), 4, turn[0][1]) if turn else Matrix()) @ Matrix.Diagonal((*radii, 1))
        tmp.transform(m)
        me = bpy.data.meshes.new("t")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name + "_raw", me)
    bpy.context.scene.collection.objects.link(o)
    r = o.modifiers.new("r", "REMESH")
    r.mode, r.voxel_size = "VOXEL", voxel
    s = o.modifiers.new("s", "SMOOTH")
    s.factor, s.iterations = 0.5, soft
    bpy.context.view_layer.update()
    fine = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o, do_unlink=True)
    if detail:
        fine.update()
        moved = [v.co + v.normal * detail(v.co, v.normal) for v in fine.vertices]
        for v, p in zip(fine.vertices, moved):
            v.co = p
    o = bpy.data.objects.new(name + "_fine", fine)
    bpy.context.scene.collection.objects.link(o)
    d = o.modifiers.new("d", "DECIMATE")
    d.ratio = most / sum(len(p.vertices) - 2 for p in fine.polygons)
    bpy.context.view_layer.update()
    low = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o, do_unlink=True)

    def made(bm):
        bm.from_mesh(low)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        if extra:
            extra(bm)
    return build.piece(name, mat, made, smooth=True)


def both(*blobs):
    out = []
    for middle, radii, *turn in blobs:
        for s in (-1, 1):
            t = [(turn[0][0] * s, turn[0][1])] if turn else []
            out.append(((middle[0] * s, middle[1], middle[2]), radii, *t))
    return out


def dent(p, centre, radii):
    d = Vector(((p.x - centre[0]) / radii[0], (p.y - centre[1]) / radii[1], (p.z - centre[2]) / radii[2]))
    return max(0.0, 1 - d.length_squared) ** 2


def plate(bm, middle, radii, turn, thick=0.13, low=-0.15, segments=16, rings=6):
    """A curved plate of armour: the cap of an ellipsoid with an inside and a rolled edge."""
    m = Matrix.Translation(Vector(middle)) @ turn
    rows = []
    for shell in (1.0, 0.0):
        for i in range(rings):
            t = i / (rings - 1)
            t = t if shell else 1 - t
            polar = math.acos(1 - (1 - low) * (0.02 + 0.98 * t))
            grow = 1 + thick * (1 if shell else 0) + (0.05 if shell and t > 0.86 else 0)
            rows.append([m @ Vector((radii[0] * grow * math.sin(polar) * math.cos(a), radii[1] * grow * math.sin(polar) * math.sin(a), radii[2] * grow * math.cos(polar)))
                         for a in (2 * math.pi * k / segments for k in range(segments))])
    grid(bm, rows)


# ================================================================ THE GIANT: the king himself, in gold light, from the waist up
def chest_dents(p, n):
    out = 0.0
    if p.y < 0:
        out -= 0.20 * math.exp(-(p.x / 0.13) ** 2) * (1 if 2.0 < p.z < 5.9 else 0) * min(1, (p.z - 1.9) * 2, (6.0 - p.z) * 2)      # down the middle
        for z in (2.45, 3.05, 3.65):
            out -= 0.13 * math.exp(-((p.z - z) / 0.10) ** 2) * (1 if abs(p.x) < 1.15 else 0)                       # the belly's rows
    else:
        out -= 0.25 * math.exp(-(p.x / 0.2) ** 2)
    return out


def armour(bm):
    # the collar and the round mirror on the chest, and the belt with its great boss
    ph.torus(bm, Vector((0, -0.12, 6.42)), 1.28, 0.20, "XY", 24, 7)
    plate(bm, (0, -1.62, 4.95), (0.80, 0.80, 0.34), Matrix.Rotation(math.radians(84), 4, "X"), 0.2, -0.05, 20, 5)
    ph.torus(bm, Vector((0, -1.86, 4.95)), 0.62, 0.09, "XZ", 24, 6)
    for z, r in ((1.45, 0.17), (1.05, 0.24), (0.62, 0.17)):
        pts = [Vector((2.18 * math.cos(a), 0.02 + 1.52 * math.sin(a), z)) for a in (2 * math.pi * k / 36 for k in range(26))]
        rows = []
        for k, p in enumerate(pts):
            out = Vector((p.x / 2.18, (p.y - 0.02) / 1.52, 0)).normalized()
            rows.append([p + out * r * math.cos(b) + Vector((0, 0, r * math.sin(b))) for b in (2 * math.pi * j / 7 for j in range(7))])
        grid(bm, rows + [rows[0]], True, False)
    plate(bm, (0, -1.60, 1.05), (0.62, 0.62, 0.30), Matrix.Rotation(math.radians(90), 4, "X"), 0.2, 0.0, 18, 5)
    # straps from the collar down to the mirror
    for s in (-1, 1):
        tube(bm, smooth([Vector(p) for p in ((s * 1.05, -0.85, 6.30), (s * 1.02, -1.50, 5.75), (s * 0.62, -1.80, 5.35))], 4), lambda t: 0.17, 6, 0.6)


body = [((0, 0, 4.75), (2.35, 1.35, 1.45)), ((0, 0.05, 3.0), (1.78, 1.12, 1.6)), ((0, 0.05, 1.3), (1.85, 1.22, 1.1)), ((0, -0.15, 6.35), (1.0, 0.9, 1.0)), ((0, 0.45, 5.9), (1.9, 0.95, 0.75))]
body += both(((1.12, -0.86, 5.10), (1.22, 0.72, 0.86), (-14, "Y")), ((1.55, 0.35, 6.20), (1.15, 0.75, 0.62), (24, "Y")), ((1.85, 0.35, 4.3), (0.62, 0.95, 1.35)),
             ((0.52, -1.02, 3.68), (0.56, 0.32, 0.36)), ((0.52, -1.02, 3.05), (0.55, 0.32, 0.36)), ((0.50, -0.98, 2.42), (0.52, 0.32, 0.36)), ((1.42, -0.45, 3.0), (0.42, 0.7, 1.1)), ((2.6, 0.1, 5.75), (0.72, 0.8, 0.7)))
sculpt("KingGiant_Body", M["Spirit"], body, 2280, armour, 0.09, 5, chest_dents)

HEAD = Vector((0, -0.75, 7.95))


def face_dents(p, n):
    q = p - HEAD
    out = 0.0
    for s in (-1, 1):
        out -= 0.42 * dent(q, (s * 0.47, -1.18, 0.10), (0.42, 0.6, 0.25))                                 # the eyes' hollows
        out -= 0.10 * dent(q, (s * 0.15, -2.02, -0.22), (0.12, 0.3, 0.10))                                  # nostrils
    # a snarl: the mouth is cut in, wide, its corners up
    if q.y < -0.7:
        z = -0.72 + 0.30 * (q.x / 0.95) ** 2
        out -= 0.55 * math.exp(-((q.z - z) / 0.17) ** 2) * max(0.0, 1 - (abs(q.x) / 0.98) ** 4)
    return out


def crown(bm):
    # the circlet, its two curls, and the two long plumes
    ph.torus(bm, HEAD + Vector((0, 0.02, 0.62)), 1.22, 0.13, "XY", 32, 7)
    for s in (-1, 1):
        pts = []
        for i in range(17):
            a, r = math.radians(-90 + 400 * i / 16), 0.34 * (1 - 0.68 * i / 16)
            pts.append(HEAD + Vector((s * (0.30 + r * math.cos(a)), -1.26, 0.86 + r * math.sin(a))))
        tube(bm, pts, lambda t: 0.09, 6, 0.8)
        for x, z, long in ((0.62, -0.20, 0.42), (0.40, -0.33, 0.26)):                                       # fangs, up from the jaw; down from the lip
            base = HEAD + Vector((s * x, -1.72 + 0.28 * x, -0.98))
            lock(bm, [base, base + Vector((0, -0.05, long * 0.6)), base + Vector((s * 0.03, 0.02, long))], 0.12, 5, 0.9, 2)
    for x in (-0.36, -0.12, 0.12, 0.36):                                                                   # the upper teeth
        base = HEAD + Vector((x, -1.70 + 0.35 * x * x, -0.50))
        ph.box(bm, base, (0.20, 0.14, 0.22))


head = [((HEAD.x, HEAD.y, HEAD.z), (1.12, 1.18, 1.22)), ((0, HEAD.y - 1.02, HEAD.z - 0.42), (0.86, 0.92, 0.62)), ((0, HEAD.y - 0.82, HEAD.z - 1.00), (0.80, 0.86, 0.42)),
        ((0, HEAD.y - 0.98, HEAD.z + 0.38), (1.00, 0.42, 0.24)), ((0, HEAD.y - 1.78, HEAD.z - 0.16), (0.34, 0.28, 0.22))]
head += both(((0.46, HEAD.y - 1.08, HEAD.z + 0.40), (0.52, 0.36, 0.19), (-20, "Y")), ((0.78, HEAD.y - 0.72, HEAD.z - 0.28), (0.44, 0.50, 0.38)), ((1.22, HEAD.y + 0.08, HEAD.z - 0.02), (0.30, 0.14, 0.46), (16, "Y")))
sculpt("KingGiant_Head", M["Spirit"], head, 2900, crown, 0.06, 4, face_dents)


def eyes(bm):
    for s in (-1, 1):
        m = Matrix.Translation(HEAD + Vector((s * 0.47, -1.13, 0.10))) @ Matrix.Rotation(math.radians(-17 * s), 4, "Y") @ Matrix.Rotation(math.radians(20 * s), 4, "Z") @ Matrix.Diagonal((0.32, 0.12, 0.115, 1))
        tmp = bmesh.new()
        bmesh.ops.create_uvsphere(tmp, u_segments=14, v_segments=8, radius=1)
        tmp.transform(m)
        me = bpy.data.meshes.new("t")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)


build.piece("KingGiant_Eyes", M["Eyes"], eyes, smooth=True)


def giant_mane(bm):
    def grow(root, way1, way2, long, fat):
        way1, way2 = Vector(way1).normalized(), Vector(way2).normalized()
        long *= rng.uniform(0.88, 1.14)
        p = HEAD + Vector(root)
        lock(bm, [p - way1 * 0.25, p + way1 * long * 0.40, p + way1 * long * 0.70 + way2 * long * 0.16, p + way1 * long * 0.80 + way2 * long * 0.48], fat, 5, 0.55)
    for ring, (z, r, count, up, long, fat) in enumerate(((0.95, 0.55, 7, 1.7, 2.7, 0.44), (0.72, 0.95, 11, 0.95, 2.6, 0.42), (0.25, 1.08, 10, 0.25, 2.1, 0.40), (-0.35, 1.02, 9, -0.35, 1.8, 0.38))):
        for k in range(count):
            # (all round but the face)
            open_ = (0, 62, 78, 66)[ring]
            a = math.radians(-90 + open_ + (360 - 2 * open_) * (k + (0.5 if open_ == 0 else 0)) / (count if open_ == 0 else count - 1))
            o = Vector((math.cos(a), math.sin(a), 0))
            grow((o.x * r, o.y * r + 0.08, z), (o.x, o.y + 0.25, up), (o.x * 0.5, o.y * 0.4 + 0.5, 1.3), long, fat)
    for s in (-1, 1):                                                                                      # whiskers off the jaw, and the plumes
        for y, z, long in ((-0.75, -0.55, 1.05), (-0.45, -0.85, 1.15), (-0.15, -1.05, 1.1)):
            grow((s * 0.95, y, z), (s, 0.35, -0.25), (s * 0.6, 0.6, 0.35), long, 0.26)
        pts = [HEAD + Vector(p) for p in ((s * 0.62, -0.95, 0.80), (s * 1.10, -0.95, 2.3), (s * 2.0, -0.3, 4.1), (s * 3.4, 1.2, 5.0), (s * 5.0, 3.0, 4.6))]
        tube(bm, smooth(pts, 6), lambda t: 0.10 + 0.20 * math.sin(math.pi * min(1, t * 1.05)) * (1 - 0.4 * t), 6, 0.35)


build.piece("KingGiant_Mane", M["Core"], giant_mane, smooth=True)


def arm(side, s):
    def at(p):                                                                                              # (built hanging, about its own joint, then set at the joint)
        return (p[0] * s, p[1], p[2])
    low = ELBOW - SHOULDER
    sh, el = Vector((SHOULDER.x * s, SHOULDER.y, SHOULDER.z)), Vector((ELBOW.x * s, ELBOW.y, ELBOW.z))
    way = Vector((low.x * s, low.y, low.z))
    long = way.length
    turn = Vector((0, 0, -1)).rotation_difference(way).to_matrix().to_4x4()

    def upper_armour(bm):
        for i, (z, r) in enumerate(((0.10, 1.12), (-0.34, 1.06), (-0.78, 0.96))):
            tilt = Matrix.Rotation(math.radians(24 * s), 4, "Y")
            plate(bm, sh + turn @ Vector((s * (0.14 + 0.02 * i), 0, z + 0.05)), (r, r * 1.02, r * 0.86), tilt, 0.09, 0.32 + 0.05 * i, 18, 5)

    def pt(z, x=0.0, y=0.0):
        q = turn @ Vector((x * s, y, -z * long))
        return tuple(sh + q)
    sculpt("KingGiant_Upper" + side, M["Spirit"], [(pt(0.02), (0.98, 0.98, 0.98)), (pt(0.45, 0.02, -0.18), (0.74, 0.74, 0.95)), (pt(0.55, 0.05, 0.22), (0.70, 0.66, 0.95)), (pt(1.0), (0.56, 0.58, 0.58))],
           1000, upper_armour, 0.08, 4)

    def bracer(bm):
        c = el
        for z, r in ((-0.95, 0.80), (-1.85, 0.62)):
            ph.torus(bm, c + Vector((0, 0, z)), r, 0.12, "XY", 20, 6)
        # the fist: four fingers rolled in, the thumb over them
        f = c + Vector((0, -0.02, -2.95))
        for j in range(4):
            y = -0.42 + 0.28 * j
            ph.sphere(bm, f + Vector((-s * 0.30, y, -0.10)), 0.20, (1.9, 0.86, 1.6), 10, 8)
            ph.sphere(bm, f + Vector((s * 0.12, y, -0.42)), 0.20, (1.8, 0.88, 1.15), 10, 8)
        ph.sphere(bm, f + Vector((-s * 0.46, -0.44, 0.16)), 0.20, (1.0, 1.7, 1.5), 10, 8)

    def ep(z, x=0.0, y=0.0):
        return (el.x + x * s, el.y + y, el.z - z)
    sculpt("KingGiant_Fore" + side, M["Spirit"], [(ep(0.0), (0.60, 0.62, 0.62)), (ep(0.72, 0.06), (0.74, 0.72, 0.86)), (ep(1.5), (0.54, 0.54, 0.95)), (ep(2.35), (0.44, 0.46, 0.5)), (ep(2.92), (0.46, 0.62, 0.52))], 900, bracer, 0.08, 4)


arm("R", -1)
arm("L", 1)


# ================================================================ THE MOUNTAIN: a steep peak of folded rock, and the light in its cracks
def rocky(x, y, seed):
    p = Vector((x * 0.55, y * 0.55, seed))
    return abs(noise.noise(p)) * 1.0 + 0.55 * abs(noise.noise(p * 2.1 + Vector((3, 1, 4)))) + 0.25 * noise.noise(p * 4.5)


MX = AT["KingMountain"]
TALL, WIDE = 12.0, 5.6


def mountain_point(t, a):
    """t 0 the foot .. 1 the top"""
    fold = 1 + 0.20 * math.cos(5 * a + 1.1) + 0.10 * math.cos(11 * a + 2)
    r = WIDE * (1 - t) ** 0.80 * fold
    # cliffs: steep, then a ledge, at another height on every side
    ledge = (t * 5.5 + 1.6 * noise.noise(Vector((math.cos(a) * 1.1, math.sin(a) * 1.1, 2)))) % 1
    r *= 1.10 - 0.20 * ledge
    q = Vector((math.cos(a) * 2.3, math.sin(a) * 2.3, t * 6.5))
    r += (1 - 0.75 * t) * (1.5 * noise.noise(q * 0.8) + 0.8 * noise.noise(q * 2.1 + Vector((7, 0, 0))))
    r = max(0.16, r)
    side = 1.7 * max(0.0, math.cos(a - 0.5)) ** 6 * max(0.0, 1 - abs(t - 0.55) / 0.3)            # a lower peak on one side
    return Vector((MX + (r + side) * math.cos(a) + 0.7 * t * t, (r + side) * math.sin(a), t ** 0.92 * TALL + (0.5 * noise.noise(q * 1.3 + Vector((0, 5, 0))) if 0 < t < 1 else 0)))


def mountain(bm):
    rows = [[mountain_point(i / 23, 2 * math.pi * (k + 0.3 * noise.noise(Vector((k * 1.7, i * 0.9, 1)))) / 46) for k in range(46)] for i in range(24)]
    grid(bm, rows)


rock = build.piece("KingMountain_Rock", M["Rock"], mountain, smooth=False)


def cracks(bm):
    for j in range(11):
        a, t = 2 * math.pi * j / 11 + rng.uniform(-0.15, 0.15), rng.uniform(0.72, 0.9)
        pts = [mountain_point(t, a)]
        while t > 0.06:
            t -= rng.uniform(0.045, 0.085)
            a += rng.uniform(-0.16, 0.16)
            pts.append(mountain_point(max(t, 0.02), a))
        out = [((p - Vector((MX, 0, p.z))).normalized() + Vector((0, 0, 0.4))).normalized() for p in pts]
        fat = rng.uniform(0.11, 0.17)
        tube(bm, [p + o * 0.03 for p, o in zip(pts, out)], lambda t_: fat * (0.35 + 0.9 * math.sin(math.pi * (0.1 + 0.9 * t_))), 5, 0.9)


build.piece("KingMountain_Cracks", M["Crack"], cracks, smooth=True)

RX = AT["MountainRocks"]
for j, name in enumerate("ABCDEFGHIJ"):
    middle = Vector((RX + (j % 5 - 2) * 3.0, (j // 5) * 3.4 - 1.7, 1.4))

    def chunk(bm, middle=middle, j=j):
        tmp = bmesh.new()
        bmesh.ops.create_icosphere(tmp, subdivisions=2, radius=1)
        shape = Vector((rng.uniform(0.85, 1.35), rng.uniform(0.8, 1.2), rng.uniform(0.7, 1.15)))
        for v in tmp.verts:
            n = v.co.normalized()
            r = 1.0 + 0.42 * noise.noise(n * 1.5 + Vector((j * 3.7, 0, 0))) + 0.16 * noise.noise(n * 3.6 + Vector((0, j * 2.3, 0)))
            for c in range(5):                                                                             # flat broken sides
                d = Vector((math.cos(c * 2.4 + j), math.sin(c * 2.4 + j), math.sin(c * 1.7 + j * 2))).normalized()
                r = min(r, 0.80 / max(0.05, n.dot(d))) if n.dot(d) > 0.3 else r
            v.co = Vector((n.x * r * shape.x, n.y * r * shape.y, n.z * r * shape.z))
        tmp.transform(Matrix.Translation(middle))
        me = bpy.data.meshes.new("t")
        tmp.to_mesh(me)
        tmp.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    build.piece("MountainRocks_" + name, M["Rock"], chunk, smooth=False)


# ================================================================ THE FLOOR: a broken disc of slabs, each its own piece
SX = AT["FloorSlabs"]
cuts = []
for ring, (r0, r1, count) in enumerate(((0.0, 1.55, 3), (1.55, 3.7, 7))):
    turn = rng.uniform(0, 1)
    edges = [2 * math.pi * (k + rng.uniform(-0.2, 0.2)) / count + turn for k in range(count)]
    for k in range(count):
        a0, a1 = edges[k], edges[(k + 1) % count] + (2 * math.pi if k == count - 1 else 0)
        cuts.append((r0, r1, a0, a1))
for name, (r0, r1, a0, a1) in zip("ABCDEFGHIJ", cuts):
    def slab(bm, r0=r0, r1=r1, a0=a0, a1=a1):
        outline = []
        steps = 4
        for i in range(steps + 1):
            a = a0 + (a1 - a0) * i / steps
            r = r1 * (1 + 0.14 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, r1))))
            outline.append((r * math.cos(a), r * math.sin(a)))
        if r0 == 0:
            outline.append((0.0, 0.0))
        else:
            for i in range(steps, -1, -1):
                a = a0 + (a1 - a0) * i / steps
                r = r0 * (1 + 0.14 * noise.noise(Vector((math.cos(a) * 3, math.sin(a) * 3, r0))))
                outline.append((r * math.cos(a), r * math.sin(a)))
        cx, cy = sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline)
        rows = []
        for z, shrink in ((-0.42, 0.72), (-0.20, 0.93), (0.0, 0.985)):
            rows.append([Vector((SX + cx + (x - cx) * shrink, cy + (y - cy) * shrink, z)) for x, y in outline])
        grid(bm, rows)
    build.piece("FloorSlabs_" + name, M["Slab"], slab, smooth=False)


# ================================================================ THE AURA: tall tongues of light round the body, gold outside, white within
def tongues(at, count, radius, tall, fat, lean):
    def made(bm):
        for k in range(count):
            a = 2 * math.pi * (k + rng.uniform(-0.25, 0.25)) / count
            o, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            h = tall * rng.uniform(0.45, 1.15)
            wave = rng.uniform(0.2, 0.5) * (1 if k % 2 else -1)
            base = Vector((at, 0, 0))
            out = rng.uniform(0.9, 1.25)
            pts = [base + o * radius * 0.86, base + o * radius * 1.16 * out + side * wave * 0.8 + Vector((0, 0, h * 0.24)), base + o * radius * 1.06 * out - side * wave * 1.1 + Vector((0, 0, h * 0.55)),
                   base + o * radius * (0.86 + lean) + side * wave * 0.9 + Vector((0, 0, h * 0.82)), base + o * radius * (0.66 + lean) - side * wave * 0.8 + Vector((0, 0, h))]
            tube(bm, smooth(pts, 4), lambda t: fat * (0.35 + 0.95 * math.sin(math.pi * min(1, 0.12 + t * 0.86))) * (1 - t ** 4) + 0.01, 6, 0.38)
    return made


build.piece("KingAura_Outer", M["Flame"], tongues(AT["KingAura"], 15, 2.35, 8.6, 0.42, 0.14), smooth=True)
build.piece("KingAura_Inner", M["Core"], tongues(AT["KingAura"], 11, 1.80, 6.4, 0.30, 0.08), smooth=True)


# ================================================================ THE RING: a crest of light that runs out over the floor, 1 stud in radius
def ring(bm):
    x0 = AT["KingRing"]
    rows = []
    for k in range(56):
        a = 2 * math.pi * k / 56
        high = 0.16 + 0.10 * abs(math.sin(a * 9)) + 0.05 * math.sin(a * 23)
        o = Vector((math.cos(a), math.sin(a), 0))
        base = Vector((x0, 0, 0))
        rows.append([base + o * 0.86, base + o * 1.0, base + o * 1.03 + Vector((0, 0, high)), base + o * 0.965 + Vector((0, 0, high * 0.45))])
    grid(bm, rows + [rows[0]], True, False)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))


build.piece("KingRing_Crest", M["Flame"], ring, smooth=True)


# ================================================================ THE CURL: half a shell of cloud, tall as a lifter; two of them shut on him
CLOUD = Vector((AT["CloudCurl"], 0, 0))
puffs = []
for tier, (z, r_, count, fat) in enumerate(((0.55, 1.95, 7, 0.78), (1.75, 2.15, 8, 0.84), (3.05, 2.12, 8, 0.84), (4.3, 1.85, 7, 0.78), (5.4, 1.20, 5, 0.74))):
    for k in range(count):
        a = math.radians(6 + 168 * (k + 0.5 * (tier % 2)) / (count - 0.5))
        f = fat * rng.uniform(0.86, 1.18)
        puffs.append((tuple(CLOUD + Vector((r_ * math.cos(a), r_ * math.sin(a), z + rng.uniform(-0.15, 0.15)))), (f, f, f * 0.86)))


def curls(bm):
    for s, z, big in ((1, 1.2, 0.80), (1, 3.7, 0.70), (-1, 2.4, 0.82), (-1, 4.7, 0.62)):                      # spirals where the two halves meet
        pts = []
        for i in range(17):
            t = i / 16
            turn = math.radians(90 + 470 * t)
            rr = big * (1 - 0.74 * t)
            pts.append(CLOUD + Vector((s * (2.15 + 0.35 * t), -0.30 - rr * math.cos(turn), z + rr * math.sin(turn))))
        tube(bm, pts, lambda t: 0.27 * big / 0.7 * (1 - 0.4 * t), 7, 0.95)


sculpt("CloudCurl_Cloud", M["Cloud"], puffs, 2700, curls, 0.11, 2)


# ---------------------------------------------------------------- paint
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def wander(p, scale, seed=0.0):
    return 0.5 + 0.5 * noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


giant = [o for o in collection.objects if o.name.startswith("KingGiant")]
bpy.context.view_layer.update()
trees = [(o, BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get()), o.matrix_basis.inverted()) for o in giant]
WAYS = [Vector((math.cos(i * 2.399963) * math.sqrt(1 - z * z), math.sin(i * 2.399963) * math.sqrt(1 - z * z), z)) for i in range(26) for z in [1 - 2 * (i + 0.5) / 26]]


def open_sky(p, n):
    seen, total = 0.0, 0.0
    for w in WAYS:
        c = w.dot(n)
        if c > 0.1:
            total += c
            hit = False
            for o, tree, back in trees:
                if tree.ray_cast(back @ (p + n * 0.05), back.to_3x3() @ w, 1.6)[0] is not None:
                    hit = True
                    break
            seen += 0 if hit else c
    return seen / max(total, 0.01)


def spirit(p, n):
    ao = open_sky(p, n)
    lit = 0.5 + 0.5 * n.dot(Vector((-0.35, -0.55, 0.75)).normalized())
    v = ao ** 2.0 * (0.12 + 0.92 * lit)
    c = mix((0.36, 0.035, 0.03), (0.90, 0.36, 0.05), v * 1.9)
    c = mix(c, (1.0, 0.72, 0.20), (v - 0.42) * 2.6)
    c = mix(c, (1.0, 0.95, 0.70), (v - 0.76) * 3.4)
    return mix(c, (1.0, 0.80, 0.32), 0.35 * max(0.0, 1 - abs(n.y) * 1.6) * ao)


def flame(p, n, tall):
    up = max(0.0, min(1.0, p.z / tall))
    return mix(mix((1.0, 0.93, 0.62), (1.0, 0.66, 0.16), up * 1.7), (0.92, 0.10, 0.10), (up - 0.52) * 2.1)


def rock_paint(p, n):
    c = mix((0.17, 0.155, 0.15), (0.47, 0.44, 0.41), wander((p.x, p.y, p.z * 2.2), 0.7, 3))
    c = mix(c, (0.66, 0.63, 0.58), 0.6 * max(0, n.z) ** 1.5)
    return mix(c, (0.10, 0.09, 0.10), 0.6 * max(0.0, -n.z))


def mane_paint(p, n):
    far = min(1.0, max(0.0, ((p - HEAD).length - 1.1) / 3.2))
    c = mix((1.0, 0.98, 0.90), (1.0, 0.82, 0.42), far)
    return mix(c, (1.0, 0.45, 0.16), 0.75 * max(0.0, far - 0.55) / 0.45 + 0.30 * max(0.0, -n.z))


HOW = {"KingGiant_Mane": mane_paint, "KingGiant_Eyes": lambda p, n: (0.88, 1.0, 0.93), "KingMountain_Rock": rock_paint, "MountainRocks": rock_paint,
       "KingMountain_Cracks": lambda p, n: mix((1.0, 0.55, 0.10), (1.0, 0.90, 0.55), wander(p, 1.2, 5)), "KingGiant": spirit,
       "FloorSlabs": lambda p, n: mix((0.32, 0.31, 0.30), (0.97, 0.97, 0.97), 1.0 if p.z > -0.02 else 0.25 + 0.3 * wander(p, 2, 1)),
       "KingAura_Outer": lambda p, n: flame(p, n, 8.6), "KingAura_Inner": lambda p, n: mix((1, 1, 0.97), (1.0, 0.90, 0.60), p.z / 6.5),
       "KingRing": lambda p, n: mix((1.0, 0.72, 0.22), (1.0, 0.96, 0.78), p.z / 0.25), "CloudCurl": lambda p, n: mix((0.95, 0.72, 0.42), (1.0, 0.97, 0.90), 0.55 + 0.6 * n.z)}
for o in list(collection.objects):
    colour_at = HOW.get(o.name) or HOW[o.name.split("_")[0]]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    off = Vector((AT[o.name.split("_")[0]] if not o.name.startswith("KingMountain") else 0, 0, 0))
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
total = 0
for o in collection.objects:
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    total += n
    print("PIECE", o.name, n, [round(v, 2) for v in o.dimensions], [round(v, 2) for v in o.matrix_basis.translation])
print("TOTAL", total)
bpy.ops.export_scene.gltf(filepath=os.path.abspath(GLB), export_format="GLB", export_yup=True, export_apply=True, export_animations=False,
                          export_vertex_color="ACTIVE", export_all_vertex_colors=False)

# ---------------------------------------------------------------- pictures (one-sided, as Roblox draws)
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
# (light, not lit: as Neon shows it)
for n in ("Spirit", "Core", "Eyes", "Flame", "Crack"):
    nodes = M[n].node_tree.nodes
    glow = nodes.new("ShaderNodeEmission")
    M[n].node_tree.links.new(next(x for x in nodes if x.type == "ATTRIBUTE").outputs["Color"], glow.inputs["Color"])
    M[n].node_tree.links.new(glow.outputs[0], next(x for x in nodes if x.type == "OUTPUT_MATERIAL").inputs["Surface"])
scene.world = bpy.data.worlds.new("Preview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.10, 0.11, 0.15, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 560, 560
scene.view_settings.view_transform = "Standard"
shots = [("giant0", (0, -30, 5), (0, 0, 6.2), 15), ("giant1", (-17, -22, 9), (0, 0, 6.2), 15), ("head", (-2, -12, 7.6), (0, -0.7, 8.2), 5.4), ("giantback", (12, 22, 8), (0, 0, 6.2), 15),
         ("mountain", (MX - 8, -26, 12), (MX, 0, 5.6), 15), ("rocks", (RX, -16, 14), (RX, 0, 1), 17), ("slabs", (SX - 5, -12, 11), (SX, 0, 0), 9),
         ("aura", (AT["KingAura"] - 5, -20, 9), (AT["KingAura"], 0, 4.2), 11), ("curl", (AT["CloudCurl"] - 7, -12, 7), (AT["CloudCurl"], 0.5, 2.9), 8.5), ("ring", (AT["KingRing"], -5, 4), (AT["KingRing"], 0, 0), 3)]
for name, eye, at, wide in shots:
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
