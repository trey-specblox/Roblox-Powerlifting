"""INSIDE SANTA'S FACTORY: the hall, the line the Christmas gear is made on, the elves, the gifts, the tree, and what the scene's
Santa wears that is not the game's own gear (his beard, his boots' fur). See build_santa_pole_01.py for the outside.

The hall runs ahead from y = 99 (the inside of the front wall) to y = 315, x -46..46, its floor at 0. The line's belt runs along
x = BELT_X; you walk beside it. The scene's code puts every repeated piece in its place (client World/SantaFactory).

    blender -b --gpu-backend opengl --factory-startup --python art/scripts/build_santa_factory_01.py
    blender -b art/blender/SantaFactory_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/SantaFactory_01.blend --python art/scripts/export_lava_01.py -- art/exports/SantaFactory_01.glb
"""
import math
import os
import random
import sys

from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from santa_factory_kit import *  # noqa: E402,F403

K = Kit("SantaFactory")
BAY, HIGH = 36.0, 58.0
RY = lambda d: Matrix.Rotation(math.radians(d), 4, "Y")  # noqa: E731
RX = lambda d: Matrix.Rotation(math.radians(d), 4, "X")  # noqa: E731
RZ = lambda d: Matrix.Rotation(math.radians(d), 4, "Z")  # noqa: E731


# ================================================================ THE HALL (a bay of its wall faces -Y, its middle x = 0, foot z = 0)
def bay_brick(p):
    w, foot, high = 16.0, 27.0, 25.0
    outline = p.arch(0, foot, w, high, 12)
    p.slab((1, 1, 1), [(-BAY / 2, 0), (BAY / 2, 0), (BAY / 2, foot), (-BAY / 2, foot)], 0, 2)
    arc = outline[2:]                                                                # right foot of the arc .. left
    p.slab((1, 1, 1), [(w / 2, foot), (BAY / 2, foot), (BAY / 2, HIGH), (0, HIGH), arc[6]] + arc[:6][::-1], 0, 2)
    p.slab((1, 1, 1), [(-BAY / 2, foot), (-w / 2, foot)] + arc[7:][::-1] + [arc[6], (0, HIGH), (-BAY / 2, HIGH)], 0, 2)


def bay_wood(p):
    w, foot, high = 16.0, 27.0, 25.0
    for s in (-1, 1):
        p.box(WOOD, (s * BAY / 2, -0.8, HIGH / 2), (2.6, 2.4, HIGH), 0.2)
        p.box(CREAM, (s * (w / 2 + 0.3), -0.3, foot + (high - w / 2) / 2), (1.2, 1.2, high - w / 2))
        p.box(DARKWOOD, (s * w / 6, 0.8, foot + high / 2 - 0.6), (0.45, 0.6, high - 1.4))
    for z in (5.5, 11, 16.5):
        p.box(DARKWOOD, (0, 0.8, foot + z), (w, 0.6, 0.45))
    r = w / 2 + 0.3
    for k in range(10):
        a, b = math.pi * k / 10, math.pi * (k + 1) / 10
        top = foot + high - w / 2
        p.rod(CREAM, (r * math.cos(a), -0.3, top + r * math.sin(a)), (r * math.cos(b), -0.3, top + r * math.sin(b)), 0.72, 5)
    p.box(CREAM, (0, -0.6, foot - 0.6), (w + 3, 2.2, 1.2), 0.2)
    p.ball(SNOW, (0, 0.9, foot + 0.2), 1, (7.6, 0.9, 1.3), 12, 6)                   # snow lying against the glass
    p.box(DARKWOOD, (0, -0.4, 22.2), (BAY, 1.2, 1.4))
    p.box(WOOD, (0, -0.35, 4), (BAY, 0.8, 8))
    for k in range(8):
        p.box(DARKWOOD, (-BAY / 2 + (k + 0.5) * BAY / 8, -0.8, 4), (0.4, 0.3, 7.6))
    # a garland hung in two swags under the sill
    rng = random.Random(3)
    for k in range(34):
        u = k / 33
        x = -BAY / 2 + 1.6 + (BAY - 3.2) * u
        z = 20.4 - 3.2 * math.sin(math.pi * ((2 * u) % 1.0))
        p.ball(mix(GREEN, (0.14, 0.56, 0.27), rng.random()), (x, -1.4, z), 0.95, (1.1, 0.8, 1), 6, 4)
        if k % 5 == 2:
            p.ball(RED if k % 2 else GOLD, (x, -2.0, z - 0.3), 0.5, (1, 1, 1), 7, 5)


def bay_glass(p):
    p.slab((1, 1, 1), p.arch(0, 27.0, 16.0, 25.0, 12), 1.2, 1.5)


def end_brick(p):
    """The far wall, with a great round window."""
    r, z = 17.0, 38.0
    n = 32
    top = [(r * math.cos(math.pi * k / n), z + r * math.sin(math.pi * k / n)) for k in range(n + 1)]
    low = [(r * math.cos(math.pi * k / n), z - r * math.sin(math.pi * k / n)) for k in range(n + 1)]
    p.slab((1, 1, 1), [(r, z), (47, z), (47, 58), (0, 76), (-47, 58), (-47, z), (-r, z)] + top[1:-1][::-1], 0, 2)
    p.slab((1, 1, 1), [(-47, 0), (47, 0), (47, z), (r, z)] + low[1:-1] + [(-r, z), (-47, z)], 0, 2)


def front_brick(p):
    """The inside of the front wall, round the doors (26 wide, 39 high)."""
    d, top = 13.6, 39.6
    arc = [(d * math.cos(math.pi * k / 16), top - d + d * math.sin(math.pi * k / 16)) for k in range(17)]
    p.slab((1, 1, 1), [(-47, 0), (-d, 0)] + arc[::-1] + [(d, 0), (47, 0), (47, 58), (0, 76), (-47, 58)], 0, 1)


def front_wood(p):
    d = 14.6
    for s in (-1, 1):
        p.box(CREAM, (s * d, 1.3, 13), (2.3, 1.2, 26), 0.15)
        for x in (24, 46):
            p.box(WOOD, (s * x, 1.8, 30 if x > 30 else 33), (2.6, 2.4, 60 if x > 30 else 66), 0.2)
    p.striped_hoop((0, 1.3, 26), d, 1.2, 17)
    rng = random.Random(14)
    for k in range(34):
        a = math.pi * (k + 0.5) / 34
        p.ball(mix(GREEN, (0.14, 0.56, 0.27), rng.random()), (17 * math.cos(a), 1.6, 26 + 17 * math.sin(a)), 1.25, (1, 0.8, 1), 6, 4)
        if k % 4 == 1:
            p.ball(GOLD if k % 8 == 1 else RED, (17 * math.cos(a), 2.6, 26 + 17 * math.sin(a)), 0.62, (1, 1, 1), 7, 5)


def end_wood(p):
    r, z = 17.0, 38.0
    p.ring(GOLD, (0, -0.4, z), r + 0.6, 1.2, "XZ", 40, 8)
    p.ring(DARKWOOD, (0, 0.6, z), r * 0.5, 0.45, "XZ", 28, 6)
    for k in range(8):
        a = TAU * k / 8
        p.rod(DARKWOOD, (r * 0.5 * math.cos(a), 0.6, z + r * 0.5 * math.sin(a)), (r * math.cos(a), 0.6, z + r * math.sin(a)), 0.42, 5)
    for x in (-46, -24, 24, 46):
        p.box(WOOD, (x, -0.8, 30 if abs(x) > 30 else 33), (2.6, 2.4, 60 if abs(x) > 30 else 66), 0.2)
    p.box(DARKWOOD, (0, -0.8, 15), (94, 1.6, 1.8))


def end_glass(p):
    r, z = 17.0, 38.0
    p.slab((1, 1, 1), [(r * math.cos(TAU * k / 32), z + r * math.sin(TAU * k / 32)) for k in range(32)], 1.2, 1.5)


def roof(p):
    for s in (-1, 1):
        a, b = Vector((s * 48, 0, 57)), Vector((0, 0, 77))
        turn = Matrix.Rotation(-math.atan2(b.z - a.z, b.x - a.x), 4, "Y")
        for k in range(8):                                                           # (boards)
            at = a.lerp(b, (k + 0.5) / 8)
            p.box(mix(DARKWOOD, WOOD, 0.35 + 0.4 * ((k * 37) % 5) / 5), (at.x, 207, at.z), ((b - a).length / 8 - 0.12, 218, 1.2), 0, turn)


def truss(p):
    z = 55.0
    p.box(WOOD, (0, 0, z), (95, 2.2, 2.6), 0.2)
    for s in (-1, 1):
        p.rod(WOOD, (s * 47, 0, 56.4), (0, 0, 75.8), 1.25, 4)
        p.rod(WOOD, (s * 23, 0, z), (s * 11.5, 0, 70.6), 0.9, 4)
        p.rod(WOOD, (s * 23, 0, z), (s * 34, 0, 61.6), 0.9, 4)
        p.rod(WOOD, (s * 46, 0, 44), (s * 34, 0, z), 0.95, 4)
        for x in (23, 46.4):
            p.box(GOLD, (s * x, 0, z), (2.6, 2.7, 3.1), 0.12)
    p.box(WOOD, (0, 0, 65), (1.9, 1.9, 19), 0.15)
    p.box(GOLD, (0, 0, z), (3.4, 2.8, 3.2), 0.12)


def swag(p):
    """Lights on a wire between two trusses, along x."""
    hues = ((1.0, 0.76, 0.32), (1.0, 0.30, 0.24), (1.0, 0.76, 0.32), (0.36, 0.86, 0.42))
    last = None
    for k in range(41):
        u = k / 40
        x = -44 + 88 * u
        z = 52.5 - 6.0 * math.sin(math.pi * ((4 * u) % 1.0 if k < 40 else 0))
        at = Vector((x, 0, z))
        if last is not None:
            p.rod(DARKWOOD, last, at, 0.12, 3)
        last = at
        if k % 2:
            p.ball(hues[(k // 2) % 4], at - Vector((0, 0, 0.75)), 0.62, (1, 1, 1.3), 7, 5)


def column(p):
    p.candy((0, 0), 1.9, 2.4, 54, 3, 6, 26)
    p.lathe(GOLD, [(0, 0), (3.2, 0), (3.2, 1.2), (2.5, 1.8), (2.3, 2.7), (0, 2.7)], 14)
    p.lathe(GOLD, [(0, 52.4), (2.3, 52.4), (3.0, 53.8), (3.0, 55.0), (0, 55.0)], 14)
    for z in (17, 34):
        p.ring(GREEN, (0, 0, z), 2.1, 0.62, "XY", 16, 6)
        for k in range(5):
            a = TAU * k / 5
            p.ball(GOLD if k % 2 else RED, (2.75 * math.cos(a), 2.75 * math.sin(a), z), 0.42, (1, 1, 1), 6, 4)


def gallery(p):
    """A bay of the upper floor along the wall (at y = 0; it comes out to -12), floor at 22, full of gifts and cloth."""
    p.box(WOOD, (0, -6, 21.5), (BAY, 12, 1.0))
    for x in (-BAY / 2 + 1, 0, BAY / 2 - 1):
        p.box(DARKWOOD, (x, -5.8, 20.35), (1.4, 11.6, 1.4))                           # (set back from the floor's edge)
        p.rod(DARKWOOD, (x, -11, 20.2), (x, -1, 12.5), 0.6, 4)
    p.box(PALEWOOD, (0, -11.6, 25.6), (BAY, 0.7, 0.6), 0.1)
    for k in range(13):
        p.rod(RED if k % 2 else CREAM, (-BAY / 2 + (k + 0.5) * BAY / 13, -11.6, 22), (-BAY / 2 + (k + 0.5) * BAY / 13, -11.6, 25.4), 0.28, 5)
    rng = random.Random(12)
    for x, w in ((-13.5, 4.2), (-8.6, 3.0), (3.0, 4.6), (8.4, 3.2), (13.4, 3.8)):      # gifts
        base, tie = rng.choice(((RED, GOLD), (GREEN, GOLD), (CREAM, RED)))
        turn = RZ(rng.uniform(-20, 20))
        z = 22
        for size in (w, w * 0.66):
            p.box(base, (x, -6, z + size * 0.4), (size, size, size * 0.8), 0.12, turn)
            p.box(tie, (x, -6, z + size * 0.4), (size * 1.03, size * 0.18, size * 0.82), 0, turn)
            p.box(tie, (x, -6, z + size * 0.4), (size * 0.18, size * 1.03, size * 0.82), 0, turn)
            z += size * 0.8
            base, tie = rng.choice(((RED, GOLD), (GREEN, GOLD), (CREAM, RED)))
    for k in range(3):                                                                # rolls of velvet
        p.rod((0.62, 0.05, 0.08), (-4.6 + k * 1.9, -3, 23), (-4.6 + k * 1.9, -9, 23), 0.92, 10)
    p.rod((0.62, 0.05, 0.08), (-3.65, -3, 24.6), (-3.65, -9, 24.6), 0.92, 10)


def gear(p):
    """A great brass wheel, its axle along y."""
    r, teeth = 9.0, 18
    outline = []
    for k in range(teeth):
        for f, rr in ((0.06, r - 1.3), (0.24, r), (0.56, r), (0.74, r - 1.3)):
            a = TAU * (k + f) / teeth
            outline.append((rr * math.cos(a), rr * math.sin(a)))
    n = len(outline)
    inner = [(5.9 * math.cos(TAU * (k + 0.5) / n), 5.9 * math.sin(TAU * (k + 0.5) / n)) for k in range(n)]
    rings = [[p.bm.verts.new((x, y, z)) for x, z in shape] for shape, y in ((outline, -0.8), (outline, 0.8), (inner, 0.8), (inner, -0.8))]
    for a, b in zip(rings, rings[1:] + rings[:1]):
        for k in range(n):
            p.bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    fresh = [f for f in p.bm.faces]
    vol = sum(f.verts[0].co.dot(f.verts[i].co.cross(f.verts[i + 1].co)) for f in fresh for i in range(1, len(f.verts) - 1))
    if vol < 0:
        bmesh.ops.reverse_faces(p.bm, faces=fresh)
    p.tint(lambda q: mix((0.70, 0.45, 0.14), GOLD, (math.hypot(q.x, q.z) - 5.5) / 3.5))
    for k in range(6):
        a = TAU * k / 6
        p.rod((0.80, 0.54, 0.18), (1.6 * math.cos(a), 0, 1.6 * math.sin(a)), (6.3 * math.cos(a), 0, 6.3 * math.sin(a)), 0.72, 6, 0.55)
    p.rod(GOLD, (0, -1.2, 0), (0, 1.2, 0), 2.1, 16)
    p.rod(RED, (0, -1.5, 0), (0, 1.5, 0), 1.1, 12)


# ================================================================ THE LINE (its belt runs along y; every piece's middle x = 0)
def belt_frame(p):
    for s in (-1, 1):
        p.box((0.55, 0.06, 0.08), (s * 2.7, 0, 2.5), (0.5, 24, 1.5), 0.08)
        p.box(GOLD, (s * 2.75, 0, 3.35), (0.7, 24, 0.28), 0.06)
        for y in (-9, -3, 3, 9):
            p.ball(GOLD, (s * 2.98, y, 2.5), 0.34, (0.6, 1, 1), 7, 5)
        for y in (-8, 8):
            p.box(IRON, (s * 2.4, y, 1.0), (0.8, 1.2, 2.2), 0.08)
            p.box(IRON, (s * 2.4, y, 0.14), (1.6, 2.0, 0.28), 0.05)
    p.box((0.10, 0.10, 0.13), (0, 0, 2.5), (4.9, 24, 0.7))


def belt_slats(p):
    for k in range(16):
        p.box(mix(IRON, STEEL, 0.25 if k % 2 else 0.12), (0, -12 + 1.5 * (k + 0.5), 3.05), (4.8, 1.36, 0.3), 0.06)


def press_body(p):
    """The stamping press: two pillars over the belt, a great brass drum on top that its head comes out of."""
    for s in (-1, 1):
        p.box((0.60, 0.06, 0.08), (s * 4.7, 0, 7.6), (2.6, 5.2, 15.2), 0.3)
        p.box(GOLD, (s * 4.7, 0, 1.0), (3.3, 6.0, 2.0), 0.2)
        p.box(GOLD, (s * 4.7, 0, 15.2), (3.2, 5.8, 1.2), 0.2)
        for z in (5, 8, 11):
            p.box(CREAM, (s * 4.7, -2.7, z), (1.5, 0.3, 1.5), 0.05, RY(45))
    p.box((0.48, 0.05, 0.07), (0, 0, 17.6), (14, 6.6, 4.4), 0.5)
    p.rod(GOLD, (0, 0, 19.6), (0, 0, 24.4), 3.7, 20)
    p.ring((0.75, 0.48, 0.16), (0, 0, 20.6), 3.8, 0.35, "XY", 24, 6)
    p.ring((0.75, 0.48, 0.16), (0, 0, 23.4), 3.8, 0.35, "XY", 24, 6)
    p.ball(GOLD, (0, 0, 24.3), 1, (3.6, 3.6, 1.8), 20, 8)
    for s in (-1, 1):                                                                 # dials and pipes
        p.rod(CREAM, (s * 4.2, -3.2, 17.8), (s * 4.2, -3.7, 17.8), 1.25, 16)
        p.ring(GOLD, (s * 4.2, -3.65, 17.8), 1.3, 0.2, "XZ", 18, 6)
        p.rod(RED, (s * 4.2, -3.75, 17.8), (s * 4.2 + 0.6, -3.75, 18.5), 0.12, 4)
        p.rod((0.75, 0.48, 0.16), (s * 6.0, 1.0, 19.6), (s * 6.0, 1.0, 25.5), 0.62, 10)
        p.rod((0.75, 0.48, 0.16), (s * 6.0, 1.0, 25.2), (s * 2.6, 1.0, 26.4), 0.6, 10)
    p.ball(RED, (0, -3.4, 18), 0.95, (1, 0.6, 1), 12, 8)


def flake(p, colour, y, r, z, thick=0.3):
    for k in range(6):
        a = TAU * k / 6
        d = Vector((math.cos(a), 0, math.sin(a)))
        at = Vector((0, y, z))
        p.rod(colour, at, at + d * r, thick, 5)
        for t in (0.5, 0.78):
            for s in (-1, 1):
                b = a + s * 0.9
                p.rod(colour, at + d * r * t, at + d * r * t + Vector((math.cos(b), 0, math.sin(b))) * r * 0.28, thick * 0.8, 4)


def press_head(p):
    """Comes down on the belt; its foot is z = 0."""
    p.rod(GOLD, (0, 0, 0), (0, 0, 3.2), 2.35, 20)
    p.rod((0.70, 0.45, 0.14), (0, 0, 0.5), (0, 0, 1.0), 2.5, 20)
    p.rod(STEEL, (0, 0, 3.2), (0, 0, 13.5), 1.35, 14)
    flake(p, CREAM, -2.36, 1.05, 2.05, 0.14)


def striper(p):
    """What comes out of it has candy cane stripes: a long red box over the belt, open at both ends, a hopper of sweets on top."""
    for s in (-1, 1):
        p.box((0.07, 0.36, 0.20), (s * 4.0, 0, 5.4), (1.8, 11, 10.8), 0.25)
        p.box(GOLD, (s * 4.0, 0, 0.8), (2.4, 11.8, 1.6), 0.15)
        for y in (-3.6, 0, 3.6):
            p.rod(CREAM, (s * 4.8, y, 7.2), (s * 5.1, y, 7.2), 1.15, 14)
            p.rod(RED, (s * 5.0, y, 7.2), (s * 5.25, y, 7.2), 0.6, 10)
    p.box((0.07, 0.36, 0.20), (0, 0, 11.6), (10.2, 11.4, 2.6), 0.4)
    for y in (-5.7, 5.7):                                                             # arches of candy round its mouths
        p.striped_hoop((0, y, 5.8), 3.6, 0.6, 11, 8, 0.06)
    p.lathe(GOLD, [(0, 13), (1.5, 13), (1.7, 14.2), (4.6, 18.6), (4.6, 19.4), (4.0, 19.4), (1.2, 14.8), (0, 14.8)], 20)
    rng = random.Random(8)
    for k in range(26):
        a, r = rng.uniform(0, TAU), 3.4 * math.sqrt(rng.random())
        p.ball((RED, CREAM, (0.30, 0.78, 0.42))[k % 3], (r * math.cos(a), r * math.sin(a), 18.9 + 1.1 * (1 - r / 3.4)), 0.72, (1, 1, 1), 7, 5)
    for s in (-1, 1):
        p.rod((0.75, 0.48, 0.16), (s * 3.6, 3.6, 12.8), (s * 3.6, 3.6, 17.2), 0.55, 8)
        p.rod((0.75, 0.48, 0.16), (s * 3.6, 3.6, 17.0), (s * 1.2, 1.2, 16.2), 0.5, 8)


def roller(p):
    """The striper's candy cane rollers, turning over the belt (its axle along x)."""
    rows, lobes, r = 16, 8, 1.0
    for k in range(lobes):
        made = []
        for i in range(rows + 1):
            u = i / rows
            made.append([p.bm.verts.new((-3.2 + 6.4 * u, r * math.cos(TAU * ((k + j / 2) / lobes + 1.2 * u)), r * math.sin(TAU * ((k + j / 2) / lobes + 1.2 * u)))) for j in range(3)])
        for a, b in zip(made, made[1:]):
            for j in range(2):
                p.bm.faces.new((a[j], a[j + 1], b[j + 1], b[j]))
        p.tint(RED if k % 2 else CREAM)
    for s in (-1, 1):
        p.rod(GOLD, (s * 2.95, 0, 0), (s * 3.6, 0, 0), 1.2, 14)                               # (out of the striper's wall, not level with it)


def hammer(p):
    """A mallet as long as a lifter is tall, swinging about (0, 0, 0): its head is ahead at -x."""
    p.rod(WOOD, (0.8, 0, 0), (-7.4, 0, 0), 0.42, 8)
    p.rod((0.62, 0.05, 0.08), (-7.4, 0, -2.0), (-7.4, 0, 2.0), 1.55, 16)
    for z in (-2.0, 2.0):
        s = 1 if z > 0 else -1
        p.rod(GOLD, (-7.4, 0, z - 0.35 * s), (-7.4, 0, z + 0.3 * s), 1.68, 16)
    p.rod(GOLD, (0, -0.9, 0), (0, 0.9, 0), 0.95, 12)


def hammer_post(p):
    p.box(DARKWOOD, (0, 0, 0.5), (3.6, 5.0, 1.0), 0.15)
    for s in (-1, 1):
        p.box(WOOD, (0, s * 1.7, 5.4), (1.7, 0.9, 10), 0.12)
        p.box(GOLD, (0, s * 1.7, 9.55), (2.0, 1.1, 2.0), 0.12)
        p.rod(WOOD, (1.6, s * 1.7, 1), (0.2, s * 1.7, 6.5), 0.35, 5)


# ================================================================ GIFTS, TREE, TOOLS
def bow(p, colour, z, r):
    for s in (-1, 1):
        for q in (0, 1):
            turn = RZ(90 * q)
            mid = turn @ Vector((s * r * 0.62, 0, z + r * 0.34))
            p.ring(colour, mid, r * 0.42, r * 0.15, "XZ" if q == 0 else "YZ", 9, 5)
    p.ball(colour, (0, 0, z + r * 0.2), r * 0.3, (1, 1, 0.9), 10, 6)


def gift(base, tie):
    def make(p):
        p.box(base, (0, 0, 1.0), (2.2, 2.2, 2.0), 0.06)
        p.box(mix(base, (1, 1, 1), 0.10), (0, 0, 2.12), (2.42, 2.42, 0.5), 0.06)
        for size in ((2.32, 0.44, 2.02), (0.44, 2.32, 2.02)):
            p.box(tie, (0, 0, 1.0), size)
        for size in ((2.54, 0.46, 0.60), (0.46, 2.54, 0.60)):
            p.box(tie, (0, 0, 2.12), size)
        bow(p, tie, 2.38, 1.0)
    return make


def box_base(p):
    """The gift Santa gives you: open at the top, hollow, gold inside."""
    w, h, t = 2.0, 2.6, 0.18
    for s in (-1, 1):
        p.box(RED, (s * (w - t / 2), 0, h / 2), (t, 2 * w, h))
        p.box(RED, (0, s * (w - t / 2), h / 2), (2 * w - 2 * t, t, h))
        p.box(GOLD, (s * (w - t * 1.4), 0, h / 2 + 0.05), (t * 0.5, 2 * w - 3 * t, h - 0.1))
        p.box(GOLD, (0, s * (w - t * 1.4), h / 2 + 0.05), (2 * w - 3 * t, t * 0.5, h - 0.1))
        p.box(GOLD, (s * w, 0, h / 2), (0.1, 0.8, h + 0.02))
        p.box(GOLD, (0, s * w, h / 2), (0.8, 0.1, h + 0.02))
    p.box(GOLD, (0, 0, 0.1), (2 * w - 0.1, 2 * w - 0.1, 0.2))


def box_lid(p):
    w = 2.16
    p.box(mix(RED, (1, 1, 1), 0.08), (0, 0, 0.4), (2 * w, 2 * w, 0.8), 0.1)
    p.box(GOLD, (0, 0, 0.4), (2 * w + 0.08, 0.84, 0.86))
    p.box(GOLD, (0, 0, 0.4), (0.84, 2 * w + 0.08, 0.86))
    bow(p, GOLD, 0.8, 1.7)


def tree(p):
    p.rod(DARKWOOD, (0, 0, 0), (0, 0, 7), 1.8, 10)
    p.lathe(RED, [(0, 0), (4.0, 0), (4.6, 3.6), (0, 3.6)], 16)
    for k in range(7):
        z, r = 5 + 5.6 * k, 14.5 * (1 - k / 7.6)
        n = 26
        foot = [p.bm.verts.new((r * (1 if j % 2 else 0.82) * math.cos(TAU * j / n + k), r * (1 if j % 2 else 0.82) * math.sin(TAU * j / n + k), z - (1.0 if j % 2 else 0))) for j in range(n)]
        waist = [p.bm.verts.new((r * 0.55 * math.cos(TAU * j / n + k), r * 0.55 * math.sin(TAU * j / n + k), z + 4.0)) for j in range(n)]
        tip, under = p.bm.verts.new((0, 0, z + 9)), p.bm.verts.new((0, 0, z + 0.6))
        for j in range(n):
            q = (j + 1) % n
            p.bm.faces.new((foot[j], foot[q], waist[q], waist[j]))
            p.bm.faces.new((waist[j], waist[q], tip))
            p.bm.faces.new((foot[q], foot[j], under))
        p.tint(lambda c, z=z: mix((0.03, 0.20, 0.10), (0.10, 0.44, 0.21), (c.z - z + 1) / 6))
        count = max(4, int(15 * (1 - k / 7.6)))
        for j in range(count):
            a = TAU * (j + 0.37 * k) / count
            p.ball((RED, GOLD, CREAM, BLUE)[(j + k) % 4], (r * 0.93 * math.cos(a), r * 0.93 * math.sin(a), z - 1.3), 0.92, (1, 1, 1), 8, 6)


def tree_lights(p):
    star = [((3.8 if k % 2 == 0 else 1.6) * math.sin(TAU * k / 10), 50.5 + (3.8 if k % 2 == 0 else 1.6) * math.cos(TAU * k / 10)) for k in range(10)]
    p.slab((1, 1, 1), star, -0.7, 0.7)
    for k in range(66):                                                               # a string wound round it
        u = k / 65
        a, z = TAU * 6.5 * u, 6.5 + 37 * u
        r = 13.0 * (1 - u * 0.93) + 0.4
        p.ball((1, 1, 1), (r * math.cos(a), r * math.sin(a), z), 0.42, (1, 1, 1), 6, 4)


def roll(c):
    def make(p):
        p.rod(c, (0, -2.6, 1), (0, 2.6, 1), 1.0, 14)
        for s in (-1, 1):
            p.rod(PALEWOOD, (0, s * 2.6, 1), (0, s * 2.9, 1), 0.38, 8)
    return make


# ================================================================ THE ELVES (3.4 studs tall, looking toward -Y, feet at 0)
ELF, ELF_DARK = (0.10, 0.52, 0.24), (0.05, 0.30, 0.14)


def elf(p):
    for s in (-1, 1):
        p.rod(CREAM if s < 0 else CREAM, (s * 0.30, 0, 0.28), (s * 0.30, 0, 0.95), 0.21, 8)
        p.ring(RED, (s * 0.30, 0, 0.62), 0.20, 0.07, "XY", 10, 5)
        p.ball(ELF_DARK, (s * 0.31, -0.13, 0.17), 1, (0.25, 0.44, 0.19), 10, 6)
        p.rod(ELF_DARK, (s * 0.31, -0.48, 0.17), (s * 0.31, -0.66, 0.42), 0.12, 6, 0.05)
        p.ball(GOLD, (s * 0.31, -0.68, 0.45), 0.09, (1, 1, 1), 6, 4)
    p.lathe(ELF, [(0, 0.86), (0.74, 0.86), (0.62, 1.15), (0.54, 1.5), (0.50, 1.86), (0.30, 2.0), (0, 2.0)], 14)
    for k in range(8):                                                                # the coat's pointed hem
        a = TAU * k / 8
        p.rod(ELF, (0.60 * math.cos(a), 0.60 * math.sin(a), 0.98), (0.72 * math.cos(a), 0.72 * math.sin(a), 0.66), 0.20, 5, 0.03)
    p.lathe(RED, [(0, 1.22), (0.63, 1.22), (0.60, 1.40), (0, 1.40)], 14)
    p.box(GOLD, (0, -0.63, 1.31), (0.26, 0.08, 0.2))
    p.lathe(RED, [(0, 1.84), (0.60, 1.84), (0.50, 2.02), (0, 2.02)], 12)
    p.box(SKIN, (0, 0, 2.46), (0.98, 0.90, 0.88), 0.24, None, 3)
    for s in (-1, 1):
        p.rod(SKIN, (s * 0.46, 0.02, 2.44), (s * 0.94, 0.10, 2.66), 0.17, 6, 0.03)
        p.ball((0.05, 0.05, 0.07), (s * 0.20, -0.45, 2.52), 1, (0.062, 0.04, 0.115), 8, 5)
        p.ball((0.93, 0.50, 0.44), (s * 0.33, -0.43, 2.34), 1, (0.09, 0.03, 0.06), 7, 4)
    for k in range(7):                                                                # a smile
        a, b = math.pi * (1.17 + 0.66 * k / 7), math.pi * (1.17 + 0.66 * (k + 1) / 7)
        p.rod((0.05, 0.05, 0.07), (0.25 * math.cos(a), -0.455, 2.45 + 0.22 * math.sin(a)), (0.25 * math.cos(b), -0.455, 2.45 + 0.22 * math.sin(b)), 0.028, 4)
    # the hat, falling back
    keys = [(0, 0, 2.78, 0.60), (0, 0.02, 3.05, 0.50), (0, 0.12, 3.36, 0.33), (0, 0.34, 3.58, 0.19), (0, 0.60, 3.56, 0.09)]
    for a, b in zip(keys, keys[1:]):
        p.rod(ELF, a[:3], b[:3], a[3], 12, b[3])
    p.ring(RED, (0, 0, 2.80), 0.55, 0.12, "XY", 16, 6)
    p.ball(GOLD, (0, 0.70, 3.50), 0.14, (1, 1, 1), 7, 5)


def elf_arm(p):
    """Hangs down from the shoulder (0, 0, 0)."""
    p.rod(ELF, (0, 0, 0.04), (0, 0, -0.78), 0.17, 8, 0.20)
    p.ball(ELF, (0, 0, 0), 0.19, (1, 1, 1), 8, 6)
    p.rod(RED, (0, 0, -0.74), (0, 0, -0.86), 0.23, 8)
    p.ball(SKIN, (0, 0, -1.0), 0.19, (1, 1, 1), 8, 6)


def mallet(p):
    """In an elf's hand: held at (0, 0, 0), its head up."""
    p.rod(PALEWOOD, (0, 0, -0.3), (0, 0, 1.1), 0.07, 6)
    p.rod((0.62, 0.05, 0.08), (0, -0.42, 1.2), (0, 0.42, 1.2), 0.27, 10)


# ================================================================ SANTA (fitted to a head 1.2 studs wide, its middle at 0, looking toward -Y)
def beard(p):
    rng = random.Random(6)

    def lock(root, way, long, fat, bend):
        root, way = Vector(root), Vector(way).normalized()
        made = []
        steps, sides = 6, 7
        side = way.cross(Vector((0, 1, 0)))
        side = side.normalized() if side.length > 0.01 else Vector((1, 0, 0))
        for i in range(steps + 1):
            t = i / steps
            at = root + way * long * t + Vector((bend * math.sin(t * 2.6), -0.05 * math.sin(t * math.pi), 0))
            r = fat * (0.30 + 0.95 * math.sin(math.pi * min(1, 0.22 + 0.72 * t))) * (1 - 0.93 * max(0, t - 0.72) / 0.28)
            made.append([p.bm.verts.new(at + side * r * math.cos(TAU * k / sides) + Vector((0, 0.72 * r * math.sin(TAU * k / sides), 0))) for k in range(sides)])
        faces = []
        for a, b in zip(made, made[1:]):
            for k in range(sides):
                faces.append(p.bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k])))
        for row, flip in ((made[0], True), (made[-1], False)):
            faces.append(p.bm.faces.new(row[::-1] if flip else row))
        vol = sum(f.verts[0].co.dot(f.verts[i].co.cross(f.verts[i + 1].co)) for f in faces for i in range(1, len(f.verts) - 1))
        if vol < 0:
            bmesh.ops.reverse_faces(p.bm, faces=faces)
        p.tint(lambda q: mix((0.80, 0.83, 0.90), (1, 1, 1), 0.35 + 0.65 * noise.noise(q * 5) + 0.5 * (-q.y - 0.4)))

    # from ear to ear in three layers, longest at the chin
    for layer, (y, z, long, fat) in enumerate(((-0.40, -0.42, 1.05, 0.17), (-0.52, -0.34, 0.82, 0.16), (-0.60, -0.27, 0.56, 0.14))):
        n = 11 - layer * 2
        for k in range(n):
            u = 2 * k / (n - 1) - 1
            a = u * (1.45 - 0.22 * layer)
            root = (0.60 * math.sin(a), 0.10 + (y - 0.10) * math.cos(a), z + 0.42 * abs(u) ** 2.2)
            lock(root, (0.30 * math.sin(a), -0.16 * math.cos(a), -1), long * (1 - 0.45 * abs(u) ** 1.6) * rng.uniform(0.92, 1.08), fat, 0.09 * u + rng.uniform(-0.04, 0.04))
    # the moustache, and brows
    for s in (-1, 1):
        lock((s * 0.03, -0.66, -0.13), (s * 1.0, -0.10, -0.42), 0.56, 0.125, s * 0.03)
        lock((s * 0.03, -0.67, -0.10), (s * 1.0, -0.06, -0.16), 0.46, 0.10, 0)


for name, make, placed, budget in (
        ("Hall_Brick", bay_brick, False, None), ("Hall_Wood", bay_wood, False, None), ("Hall_Glass", bay_glass, False, None),
        ("End_Brick", end_brick, False, None), ("End_Wood", end_wood, False, None), ("End_Glass", end_glass, False, None), ("Front_Brick", front_brick, False, None), ("Front_Wood", front_wood, False, None),
        ("Hall_Roof", roof, True, None), ("Hall_Truss", truss, False, None), ("Hall_Swag", swag, False, None), ("Hall_Column", column, False, None),
        ("Hall_Gallery", gallery, False, None), ("Gear_Brass", gear, False, None),
        ("Belt_Frame", belt_frame, False, None), ("Belt_Slats", belt_slats, False, None), ("Press_Body", press_body, False, None), ("Press_Head", press_head, False, None),
        ("Striper_Body", striper, False, None), ("Striper_Roller", roller, False, None), ("Hammer_Arm", hammer, False, None), ("Hammer_Post", hammer_post, False, None),
        ("Gift_Red", gift(RED, GOLD), False, None), ("Gift_Green", gift((0.07, 0.40, 0.20), GOLD), False, None), ("Gift_White", gift(CREAM, RED), False, None),
        ("Box_Base", box_base, False, None), ("Box_Lid", box_lid, False, None), ("Tree_Big", tree, False, 7000), ("Tree_Lights", tree_lights, False, None),
        ("Roll_Velvet", roll((0.62, 0.05, 0.08)), False, None), ("Roll_Snow", roll(CREAM), False, None),
        ("Elf_Body", elf, False, None), ("Elf_Arm", elf_arm, False, None), ("Elf_Mallet", mallet, False, None), ("Santa_Beard", beard, False, None)):
    K.part(name, make, placed, budget)
# (what a piece is placed by, from the middle of its mesh: the scene's code asks for it)
for n in K.placed:
    o = bpy.data.objects[n]
    K.placed[n]["off"] = [round(o.location.x, 3), round(o.location.z, 3), round(-o.location.y, 3)]
K.save("SantaFactory_01")
