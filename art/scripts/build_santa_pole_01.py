"""THE NORTH POLE outside Santa's factory: the first two shots of the Winter Crate's cutscene (SantaFactoryConfig, client
World/SantaFactory; user 2026-12-27: "the cutscene pans to like a north pole and goes inside a huge Christmas factory").

    blender -b --gpu-backend opengl --factory-startup --python art/scripts/build_santa_pole_01.py
    blender -b art/blender/SantaPole_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/SantaPole_01.blend --python art/scripts/export_lava_01.py -- art/exports/SantaPole_01.glb
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from santa_factory_kit import *  # noqa: E402,F403

K = Kit("SantaPole")
rng = random.Random(25)
FRONT = 95.0                         # the front wall; the hall inside starts at 99
DOOR_W, DOOR_H = 26.0, 39.0


def roof_z(x, low=54.0, peak=88.0, half=38.0):
    return peak - (peak - low) * abs(x) / half


WINDOWS = []                         # x, foot z, width, height, wall y
for x in (-27, 27):
    WINDOWS += [(x, 9, 6, 12, FRONT), (x, 27, 6, 13, FRONT)]
for x in (-15, 0, 15):
    WINDOWS.append((x, 48, 6, 13 if x else 17, FRONT))
for side in (-1, 1):
    for x in (42, 52, 62):
        WINDOWS += [(side * x, 7, 5, 11, FRONT + 8), (side * x, 23, 5, 11, FRONT + 8)]
TOWERS = [(-82, 104, 10, 0, 62), (82, 104, 10, 0, 62), (-44, 150, 10, 40, 104), (40, 172, 11, 60, 122), (0, 205, 13, 60, 138)]


def brick(p):
    d = DOOR_W / 2
    arc = [(d * math.cos(math.pi * k / 16), DOOR_H - d + d * math.sin(math.pi * k / 16)) for k in range(17)]
    p.slab((1, 1, 1), [(-36, -2), (-d, -2)] + arc[::-1] + [(d, -2), (36, -2), (36, 54), (0, 86), (-36, 54)], FRONT, FRONT + 4)
    for s in (-1, 1):
        p.box((1, 1, 1), (s * 35, FRONT - 0.1, 27), (4, 5.8, 58))                  # (the corners stand out)


def brick_back(p):
    """The wings and towers: put away once the camera is inside (they stand where the hall is)."""
    for s in (-1, 1):
        p.box((1, 1, 1), (s * 55, FRONT + 14, 18), (40, 12, 40))
    towers(p, TOWERS[:2])


def towers(p, these):
    for x, y, r, low, high in these:
        p.rod((1, 1, 1), (x, y, -2), (x, y, high), r, 12)
        p.rod((1, 1, 1), (x, y, high - 3), (x, y, high), r * 1.12, 12)


def barn(p):
    """The hall from outside, seen from the sky only: put away before the doors open."""
    p.slab((1, 1, 1), [(-34, 0), (34, 0), (34, 53), (0, 83), (-34, 53)], FRONT + 6, FRONT + 150)
    towers(p, TOWERS[2:])                                                           # (these stand where the hall is)


def slope(p, a, b, y0, y1, thick):
    """A roof slab of snow from a (x, z) up to b, fat and round at its foot."""
    a, b = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
    way = b - a
    turn = Matrix.Rotation(-math.atan2(way.z, way.x), 4, "Y")
    p.box(SNOW, ((a.x + b.x) / 2, (y0 + y1) / 2, (a.z + b.z) / 2), (way.length + 3, y1 - y0, thick), 1.1, turn, 2)


def snow(p):
    for s in (-1, 1):
        slope(p, (s * 41, 51.5), (0, 88.5), FRONT - 4, FRONT + 9, 3.0)
    snow_on(p, [w for w in WINDOWS if w[4] == FRONT])
    p.ball(SNOW, (0, FRONT - 1.4, DOOR_H + 5.0), 1, (9, 1.8, 1.6), 12, 6)
    # icicles along the big roof's edge
    for k in range(26):
        u = rng.random()
        s = 1 if k % 2 else -1
        x = s * (4 + 36 * u)
        z = 88.5 - (88.5 - 51.5) * abs(x) / 41 - 1.6
        p.rod((0.75, 0.88, 1.0), (x, FRONT - 3.3, z + 0.5), (x, FRONT - 3.3, z - 1.2 - 2.4 * rng.random()), 0.42, 5, 0.03)


def snow_on(p, windows):
    for x, z, w, h, y in windows:                                                   # a heap on every sill
        p.ball(SNOW, (x, y - 0.8, z - 0.1), 1, (w * 0.62, 1.1, 0.75), 10, 6)


def snow_back(p):
    for s in (-1, 1):
        slope(p, (s * 40.5, 50.5), (0, 86.5), FRONT + 6, FRONT + 152, 2.2)
    for s in (-1, 1):                                                               # the wings' roofs lean back
        turn = Matrix.Rotation(math.radians(34), 4, "X")
        p.box(SNOW, (s * 56, FRONT + 13, 42), (44, 22, 3), 1.1, turn, 2)
    for x, y, r, low, high in TOWERS:
        p.lathe(lambda q: mix(SHADE, SNOW, (q.z - high) / 6), [(0, high - 0.5), (r * 1.3, high - 0.5), (r * 1.36, high + 0.8), (r * 1.05, high + 3.4),
                (r * 0.62, high + r * 1.0), (r * 0.25, high + r * 1.75), (0, high + r * 2.3)], 14, (x, y, 0))
    snow_on(p, [w for w in WINDOWS if w[4] != FRONT])
    for k in range(24):
        x = (1 if k % 2 else -1) * (38 + 36 * rng.random())
        p.rod((0.75, 0.88, 1.0), (x, FRONT + 5.6, 37.0), (x, FRONT + 5.6, 34.6 - 1.6 * rng.random()), 0.4, 5, 0.03)


def panes(p, windows):
    for x, z, w, h, y in windows:
        p.slab((1, 1, 1), p.arch(x, z, w, h, 8), y - 0.35, y + 0.2)


def glow(p):
    panes(p, [w for w in WINDOWS if w[4] == FRONT])


def glow_back(p):
    panes(p, [w for w in WINDOWS if w[4] != FRONT])
    for x, y, r, low, high in TOWERS:
        for k in range(8):                                                          # (only what the front can see)
            a = TAU * (k + 0.5) / 12 + math.pi
            for z in range(int(max(low, 6)) + 6, int(high) - 10, 15):
                at = Vector((x + math.cos(a) * r * 0.96, y + math.sin(a) * r * 0.96, z + 3))
                p.box((1, 1, 1), at, (0.8, 2.7, 6.2), 0, Matrix.Rotation(a, 4, "Z"))


def trim(p):
    for x, z, w, h, y in WINDOWS:
        p.box(DARKWOOD, (x, y - 0.45, z + h / 2), (0.4, 0.5, h))
        for f in (0.3, 0.62):
            p.box(DARKWOOD, (x, y - 0.45, z + h * f), (w, 0.5, 0.4))
        p.box(CREAM, (x, y - 0.5, z - 0.5), (w + 1.8, 1.6, 0.9))
        for s in (-1, 1):
            p.box(CREAM, (x + s * (w / 2 + 0.35), y - 0.35, z + (h - w / 2) / 2), (0.7, 0.8, h - w / 2))
        r = w / 2 + 0.35
        for k in range(8):                                                          # the arch of the frame
            a, b = math.pi * k / 8, math.pi * (k + 1) / 8
            top = z + h - w / 2
            p.rod(CREAM, (x + r * math.cos(a), y - 0.35, top + r * math.sin(a)), (x + r * math.cos(b), y - 0.35, top + r * math.sin(b)), 0.42, 4)
    d = DOOR_W / 2 + 0.9
    for s in (-1, 1):
        p.box(CREAM, (s * d, FRONT - 0.6, (DOOR_H - 13) / 2), (2.2, 2.4, DOOR_H - 13), 0.2)
    p.striped_hoop((0, FRONT - 0.6, DOOR_H - 13), d, 1.35, 17)
    # a garland over the door, with a gold star at its top
    for k in range(40):
        a = math.pi * (k + 0.5) / 40
        at = Vector(((d + 2.6) * math.cos(a), FRONT - 0.8, DOOR_H - 13 + (d + 2.6) * math.sin(a)))
        p.ball(mix(GREEN, (0.10, 0.50, 0.24), rng.random()), at, 1.25 + 0.3 * rng.random(), (1, 0.8, 1), 7, 5)
        if k % 4 == 1:
            p.ball(RED if k % 8 == 1 else GOLD, at + Vector((0, -1.0, 0)), 0.62, (1, 1, 1), 8, 6)
    star = [((4.6 if k % 2 == 0 else 1.9) * math.sin(TAU * k / 10), 71 + (4.6 if k % 2 == 0 else 1.9) * math.cos(TAU * k / 10)) for k in range(10)]
    p.slab(GOLD, star, FRONT - 1.4, FRONT + 0.2)
    for s in (-1, 1):                                                               # wood under the roof's edge
        a, b = Vector((s * 39, FRONT - 2.4, 50.6)), Vector((0, FRONT - 2.4, 85.6))
        p.rod(DARKWOOD, a, b, 0.9, 4)


def chimneys(p):
    for x, y, r, low, high in ((-56, 112, 3.0, 34, 76), (58, 112, 3.0, 34, 72), (-22, 120, 3.4, 54, 108), (22, 126, 3.4, 54, 98), (68, 116, 2.4, 32, 64)):
        p.candy((x, y), r, low, high, 1.5)
        p.lathe(SNOW, [(0, high - 0.4), (r * 1.25, high - 0.4), (r * 1.3, high + 0.8), (r * 0.7, high + 1.5), (0, high + 1.5)], 12, (x, y, 0))


def bulbs(p):
    """Lights along the roofs' edges."""
    hues = ((1.0, 0.25, 0.2), (1.0, 0.8, 0.25), (0.3, 0.9, 0.4), (0.35, 0.65, 1.0))
    n = 0
    for s in (-1, 1):
        for k in range(17):
            x = s * (1.2 + 39 * k / 16)
            p.ball(hues[n % 4], (x, FRONT - 4.5, 86.6 - (88.5 - 51.5) * abs(x) / 41), 0.62, (1, 1, 1.25), 7, 5)
            n += 1
        for k in range(13):
            p.ball(hues[n % 4], (s * (37 + 37 * k / 12), FRONT + 5.0, 35.2), 0.6, (1, 1, 1.25), 7, 5)
            n += 1


def leaf(p):
    """One leaf of the door, hinge at x = 13; the same on both sides, so turned round it is the other one."""
    d = DOOR_W / 2
    arc = [(d * math.cos(math.pi / 2 * k / 10), DOOR_H - d + d * math.sin(math.pi / 2 * k / 10)) for k in range(11)]
    p.slab(GREEN, [(0.06, 0), (d, 0)] + arc[:-1] + [(0.06, DOOR_H - 0.02)], -0.7, 0.7)
    for y in (-0.8, 0.8):
        for x in (2.4, 5.0, 7.6, 10.2):                                             # planks
            top = DOOR_H - d + math.sqrt(d * d - x * x) - 0.7
            p.box(mix(GREEN, (0, 0, 0), 0.35), (x, y * 0.92, top / 2), (0.22, 0.3, top))
        for z in (4, 20):
            p.box(GOLD, (6.8, y, z), (12.2, 0.4, 1.3), 0.12)
            for x in (1.6, 4.4, 7.2, 10.0, 12.2):
                p.ball(GOLD, (x, y * 1.25, z), 0.36, (1, 1, 1), 6, 4)
        p.ring(GOLD, (1.9, y * 1.5, 13), 1.1, 0.24, "XZ", 14, 6)
        r2 = random.Random(4)
        for k in range(22):                                                          # the wreath
            a = TAU * k / 22
            at = Vector((6.6 + 3.3 * math.cos(a), y * 1.5, 28.4 + 3.3 * math.sin(a)))
            p.ball(mix(GREEN, (0.16, 0.62, 0.30), 0.3 + 0.7 * r2.random()), at, 1.05, (1, 0.8, 1), 7, 5)
            if k % 4 == 0:
                p.ball(RED, at + Vector((0, 0.8 * (1 if y > 0 else -1), 0)), 0.5, (1, 1, 1), 7, 5)
        for s in (-1, 1):
            p.ball(RED, (6.6 + s * 1.35, y * 2.3, 25.2), 1, (1.35, 0.45, 0.85), 10, 6)
            p.rod(RED, (6.6, y * 2.3, 25.2), (6.6 + s * 1.3, y * 2.1, 22.4), 0.42, 5, 0.6)
        p.ball(RED, (6.6, y * 2.5, 25.2), 0.62, (1, 0.8, 1), 8, 6)


def height(x, y):
    """The snow's height: flat where you walk, rising into drifts and hills at the sides."""
    way = 7 + 0.05 * abs(y)
    side = max(0.0, abs(x) - way)
    soft = 1.6 * noise.noise(Vector((x / 26, y / 26, 3.3))) + 0.5 * noise.noise(Vector((x / 7, y / 7, 8.1)))
    near = min(1.0, side / 24)
    flat = 1 - min(1.0, max(0.0, (y - 70) / 20))                                  # (level at the wall)
    hill = 0.0
    if abs(x) > 60:
        hill = ((abs(x) - 60) / 60) ** 1.4 * 14 * (0.6 + 0.6 * noise.noise(Vector((x / 50, y / 50, 1))))
    behind = max(0.0, (-y - 30) / 60) * 10
    return near * (2.2 + soft) * (0.45 + 0.55 * flat) + hill + behind * near


def ground(p):
    nx, ny = 52, 44
    rows = []
    for j in range(ny + 1):
        y = -90 + 188 * j / ny
        row = []
        for i in range(nx + 1):
            u = 2 * i / nx - 1
            x = 190 * (0.35 * u + 0.65 * u ** 3)
            z = height(x, y)
            if abs(x) < 35 and y > 93:
                z = min(z, 0)
            row.append(p.bm.verts.new((x, y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(nx):
            p.bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))

    def paint(q):
        up = height(q.x + 1.5, q.y) - height(q.x - 1.5, q.y)
        trod = max(0.0, 1 - abs(q.x) / (6 + 0.05 * abs(q.y)))
        warm = max(0.0, 1 - (Vector((q.x, q.y - 95)).length) / 46)                 # (the doors' light on it)
        return mix(mix(mix(SNOW, SHADE, 0.35 + 0.28 * up), (0.70, 0.80, 0.95), 0.6 * trod), (1.0, 0.86, 0.62), 0.55 * warm)
    p.tint(paint)


def land(p):
    """The snow behind the factory, out to the mountains; low where the hall stands."""
    nx, ny = 52, 34
    rows = []
    for j in range(ny + 1):
        y = 97.5 + 420 * (j / ny) ** 1.3
        row = []
        for i in range(nx + 1):
            u = 2 * i / nx - 1
            x = 190 * (0.35 * u + 0.65 * u ** 3)
            z = height(x, y)
            if y < 330 and j > 0:
                z = -3 + (z + 3) * min(1.0, max(0.0, (abs(x) - 50) / 12))
            elif abs(x) < 50:
                z = min(z, -1)
            row.append(p.bm.verts.new((x, y, z)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for i in range(nx):
            p.bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    p.tint(lambda q: mix(SNOW, SHADE, 0.35 + 0.28 * (height(q.x + 1.5, q.y) - height(q.x - 1.5, q.y))))


def pine(p):
    p.rod(DARKWOOD, (0, 0, -1), (0, 0, 3), 0.8, 7)
    for k, (z, r, h) in enumerate(((2, 5.6, 7), (6, 4.6, 6.4), (10, 3.5, 5.6), (13.6, 2.3, 5.2))):
        n = 18
        foot = [p.bm.verts.new(((r * (1 if j % 2 else 0.74)) * math.cos(TAU * j / n + k), (r * (1 if j % 2 else 0.74)) * math.sin(TAU * j / n + k), z - (0.7 if j % 2 else 0)))
                for j in range(n)]
        waist = [p.bm.verts.new((0.52 * r * math.cos(TAU * j / n + k), 0.52 * r * math.sin(TAU * j / n + k), z + h * 0.42)) for j in range(n)]
        tip, under = p.bm.verts.new((0, 0, z + h)), p.bm.verts.new((0, 0, z + 0.4))
        for j in range(n):
            q = (j + 1) % n
            p.bm.faces.new((foot[j], foot[q], waist[q], waist[j]))
            p.bm.faces.new((waist[j], waist[q], tip))
            p.bm.faces.new((foot[q], foot[j], under))
        p.tint(lambda c: mix(mix((0.05, 0.24, 0.17), (0.10, 0.36, 0.24), (c.z - z) / h), SNOW, (0.95 if c.z > z + h * 0.3 else 0.0)))


def lamp(p):
    p.lathe(IRON, [(0, -0.5), (1.3, -0.5), (1.3, 0.5), (0.7, 1.0), (0.36, 2), (0.32, 11), (0, 11)], 10)
    p.lathe(IRON, [(0, 11), (0.9, 11), (1.05, 11.5), (0, 11.5)], 8)
    p.lathe(lambda q: SNOW if q.z > 15.3 else IRON, [(0, 15), (1.7, 15), (1.75, 15.35), (0.9, 16.4), (0, 16.9)], 8)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        p.rod(IRON, (0.95 * math.cos(a), 0.95 * math.sin(a), 11.4), (1.35 * math.cos(a), 1.35 * math.sin(a), 15.1), 0.12, 4)
    p.ball(RED, (0, -0.5, 9.6), 0.5, (1.9, 0.6, 1), 8, 6)


def nutcracker(p):
    for s in (-1, 1):
        p.rod(CREAM, (s * 1.05, 0, 1.6), (s * 1.05, 0, 7), 0.95, 10)
        p.box((0.08, 0.08, 0.10), (s * 1.05, -0.25, 1.4), (1.7, 2.6, 2.4), 0.3)
        p.rod(BLUE if s > 0 else BLUE, (s * 2.7, 0, 12.2), (s * 2.95, -0.2, 7.4), 0.72, 8)
        p.ball(CREAM, (s * 2.95, -0.2, 6.9), 0.8, (1, 1, 1), 8, 6)
        p.rod(GOLD, (s * 1.6, 0, 12.9), (s * 3.3, 0, 12.7), 0.95, 8, 0.8)
    p.box(DARKWOOD, (0, 0, 0.1), (5.2, 4.4, 0.8), 0.15)
    p.rod(RED, (0, 0, 6.6), (0, 0, 12.9), 2.1, 14, 2.25)
    p.rod(GOLD, (0, 0, 7.4), (0, 0, 8.2), 2.2, 14)
    for z in (9.2, 10.5, 11.8):
        p.box(GOLD, (0, -2.12, z), (2.6, 0.3, 0.32))
    p.rod(SKIN, (0, 0, 12.9), (0, 0, 16.6), 1.7, 12)
    for s in (-1, 1):
        p.ball((0.05, 0.05, 0.07), (s * 0.7, -1.55, 15.4), 0.28, (1, 0.6, 1.2), 7, 5)
        p.ball(CREAM, (s * 0.75, -1.65, 14.2), 0.5, (1.5, 0.6, 0.6), 8, 5)
    p.ball(SKIN, (0, -1.8, 14.8), 0.36, (1, 1, 1), 7, 5)
    p.ball(CREAM, (0, -1.35, 12.9), 1, (1.25, 0.75, 1.5), 10, 6)
    p.rod((0.06, 0.06, 0.08), (0, 0, 16.4), (0, 0, 20.2), 1.8, 14, 2.0)
    p.rod(GOLD, (0, 0, 16.25), (0, 0, 17.0), 1.95, 14)                                # (lower than the hat's own foot)
    p.ball(SNOW, (0, 0, 20.2), 1, (2.0, 2.0, 0.6), 12, 5)


def peaks(p):
    r2 = random.Random(9)
    n = 40
    foot, top = [], []
    for k in range(n + 1):
        a = math.radians(-20 + 220 * k / n)
        far = 560
        x, y = far * math.cos(a), 60 + far * math.sin(a)
        foot.append(p.bm.verts.new((x, y, -20)))
        z = (30 + 75 * r2.random()) if k % 2 else (18 + 22 * r2.random())
        top.append(p.bm.verts.new((x * 0.98, y * 0.98, z)))
    for k in range(n):
        p.bm.faces.new((foot[k + 1], foot[k], top[k], top[k + 1]))
    p.tint(lambda c: mix((0.10, 0.16, 0.34), (0.52, 0.66, 0.90), max(0, c.z) / 90))


K.part("Pole_Brick", brick, True)
K.part("Pole_Snow", snow, True)
K.part("Pole_Glow", glow, True)
K.part("Pole_BackBrick", brick_back, True)
K.part("Pole_BackSnow", snow_back, True)
K.part("Pole_BackGlow", glow_back, True)
K.part("Pole_Land", land, True)
K.part("Pole_Barn", barn, True)
K.part("Pole_Trim", trim, True, 14000)          # (every window's frame and the garland: the one building of the scene)
K.part("Pole_Chimneys", chimneys, True)
K.part("Pole_Bulbs", bulbs, True)
K.part("Pole_Door", leaf, False, 7000)
K.part("Pole_Ground", ground, True)
K.part("Pole_Pine", pine)
K.part("Pole_Lamp", lamp)
K.part("Pole_Nutcracker", nutcracker)
K.part("Pole_Peaks", peaks, True, None, False)
for n in K.placed:                              # (what a piece is placed by, from the middle of its mesh)
    o = bpy.data.objects[n]
    K.placed[n]["off"] = [round(o.location.x, 3), round(o.location.z, 3), round(-o.location.y, 3)]
K.save("SantaPole_01")
