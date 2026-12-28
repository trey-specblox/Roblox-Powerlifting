"""The bedroom a new player wakes up in after the dream of Nationals (GAME_DESIGN 52, client World/DreamScene): the room with its
furniture, and the pieces that move: the blanket (thrown off, then a heap on the floor), the alarm clock and phone (they shake),
the door (thrown open).

1 unit = 1 stud, Z up. The room: x -10..10, y -8..8 (the bed's head at the +Y wall), floor at z 0. Every moving piece has its own
zero: the blanket the middle of the bed's foot edge at the mattress top; the heap the floor; the clock and phone what they stand
on; the door its hinge on the floor.

    blender -b --gpu-backend opengl --python art/scripts/build_dream_bedroom_01.py
    blender -b art/blender/DreamBedroom_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/DreamBedroom_01.blend --python art/scripts/export_lava_01.py -- art/exports/DreamBedroom_01.glb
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

OUT = os.path.join(HERE, "..", "blender", "DreamBedroom_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "DreamBedroom_01.png")
AT = {"Bedroom": 0.0, "BedBlanket": 40.0, "BedHeap": 55.0, "BedClock": 65.0, "BedPhone": 70.0, "BedDoor": 80.0}
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("DreamBedroom")
MATS = {n: ph.material("Bed" + n, (0.8, 0.8, 0.8), roughness=0.8) for n in ("Shell", "Wood", "Cloth", "Things", "Glow")}
rng = random.Random(52)


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def part(bm, colour, fill):
    """fill(bm) adds geometry; every new vertex gets `colour` (or colour(p))."""
    layer = bm.verts.layers.float_color.get("Paint") or bm.verts.layers.float_color.new("Paint")
    done = bm.verts.layers.int.get("Painted") or bm.verts.layers.int.new("Painted")
    fill(bm)
    for v in bm.verts:
        if v[done]:            # (a bevel puts new corners in among the old, and a new corner's paint is already white: so a mark of its own)
            continue
        c = colour(v.co) if callable(colour) else colour
        v[layer], v[done] = (*c, 1.0), 1


def box(bm, colour, x0, x1, y0, y1, z0, z1, bevel=0.0, turn=None):
    mid, size = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), Vector((x1 - x0, y1 - y0, z1 - z0))
    turn = turn or Matrix.Identity(4)
    part(bm, colour, lambda b: ph.rounded_box(b, mid, size, bevel, 2, turn) if bevel else ph.box(b, mid, size, turn))


WALL, SKIRT, CEIL = (0.45, 0.60, 0.74), (0.93, 0.92, 0.88), (0.92, 0.92, 0.90)
OAK, PINE = (0.62, 0.42, 0.24), (0.80, 0.62, 0.40)
NAVY, WHITE = (0.10, 0.16, 0.38), (0.94, 0.94, 0.92)
WIN_Y, WIN_Z = (0.2, 5.2), (3.4, 8.2)      # the window in the -X wall
DOOR_Y = (-6.9, -3.1)                      # the door in the +X wall


def shell(bm):
    # floor boards, each its own shade
    for k in range(16):
        y0 = -8 + k
        for j, (a, b) in enumerate(((-10, -1.5 + (k % 3) * 2.4), (-1.5 + (k % 3) * 2.4, 10))):
            tone = mix(OAK, (0.44, 0.28, 0.15), rng.random() * 0.55)
            box(bm, tone, a + 0.015, b - 0.015, y0 + 0.015, y0 + 0.985, -0.3, 0)
    box(bm, (0.2, 0.13, 0.08), -10, 10, -8, 8, -0.5, -0.32)
    box(bm, CEIL, -10.4, 10.4, -8.4, 8.4, 10.5, 10.9)
    box(bm, WALL, -10.4, 10.4, 8, 8.4, -0.5, 10.498)
    box(bm, WALL, -10.4, 10.4, -8.4, -8, -0.5, 10.498)
    # the window's wall and the door's wall, built round their openings
    y0, y1, z0, z1 = *WIN_Y, *WIN_Z
    for a, b, c, d in ((-7.998, y0, -0.5, 10.497), (y1, 7.998, -0.5, 10.497), (y0 + .002, y1 - .002, -0.5, z0), (y0 + .002, y1 - .002, z1, 10.497)):
        box(bm, WALL, -10.4, -10, a, b, c, d)
    y0, y1 = DOOR_Y
    for a, b, c, d in ((-7.998, y0, -0.5, 10.497), (y1, 7.998, -0.5, 10.497), (y0 + .002, y1 - .002, 7.6, 10.497)):
        box(bm, WALL, 10, 10.4, a, b, c, d)


def trim(bm):
    for x0, x1, a, b in ((-10, 10, 7.85, 8.0), (-10, 10, -8.0, -7.85)):
        box(bm, SKIRT, x0 + .16, x1 - .16, a, b - .003, 0.003, 0.7)
        box(bm, SKIRT, x0 + .16, x1 - .16, a, b - .003, 10.1, 10.49)
    box(bm, SKIRT, -9.997, -9.85, -7.84, 7.84, 0.003, 0.7)
    box(bm, SKIRT, -9.997, -9.85, -7.84, 7.84, 10.1, 10.49)
    box(bm, SKIRT, 9.85, 9.997, DOOR_Y[1] + .35, 7.84, 0.003, 0.7)
    box(bm, SKIRT, 9.85, 9.997, -7.84, 7.84, 10.1, 10.49)
    # window frame, sill and cross
    y0, y1, z0, z1 = *WIN_Y, *WIN_Z
    for a, b, c, d in ((y0 - .3, y0 + .1, z0 - .1, z1 + .3), (y1 - .1, y1 + .3, z0 - .1, z1 + .3), (y0 + .1, y1 - .1, z1 - .1, z1 + .3)):
        box(bm, SKIRT, -10.3, -9.8, a + .001, b - .001, c, d, 0.05)
    box(bm, SKIRT, -10.3, -9.35, y0 - .5, y1 + .5, z0 - .3, z0 + .05, 0.06)
    box(bm, SKIRT, -10.22, -10.05, (y0 + y1) / 2 - .09, (y0 + y1) / 2 + .09, z0 + .06, z1 - .11)
    box(bm, SKIRT, -10.21, -10.06, y0 + .11, y1 - .11, 5.85, 6.0)
    # door frame
    y0, y1 = DOOR_Y
    for a, b, c, d in ((y0 - .35, y0 + .05, 0.003, 7.95), (y1 - .05, y1 + .35, 0.003, 7.95), (y0 + .06, y1 - .06, 7.55, 7.95)):
        box(bm, SKIRT, 9.8, 10.3, a, b, c, d, 0.05)


def wood(bm):
    # the bed: posts, headboard with slats, side rails, foot
    for x in (-5.75, -0.25):
        box(bm, PINE, x - .22, x + .22, 7.2, 7.64, 0.003, 5.0, 0.08)
        box(bm, PINE, x - .22, x + .22, -1.35, -0.91, 0.003, 2.7, 0.08)
        box(bm, PINE, x - .12, x + .12, -0.90, 7.19, 0.95, 1.6, 0.05)
    box(bm, PINE, -5.52, -0.48, 7.3, 7.54, 4.2, 4.85, 0.08)
    for k in range(6):
        x = -5.1 + k * 0.84
        box(bm, mix(PINE, OAK, .35), x - .16, x + .16, 7.34, 7.5, 1.6, 4.25, 0.04)
    box(bm, PINE, -5.52, -0.48, -1.25, -1.01, 0.95, 2.4, 0.08)
    # the nightstand
    box(bm, OAK, 0.6, 3.0, 5.7, 7.7, 0.35, 2.55, 0.06)
    box(bm, mix(OAK, PINE, .5), 0.5, 3.1, 5.6, 7.75, 2.56, 2.75, 0.05)
    for z in (0.55, 1.55):
        box(bm, mix(OAK, PINE, .7), 0.75, 2.85, 5.58, 5.72, z, z + .85, 0.04)
        part(bm, (0.85, 0.70, 0.30), lambda b, z=z: ph.sphere(b, Vector((1.8, 5.5, z + .42)), 0.09, segments=10, rings=6))
    for x in (0.75, 2.85):
        for y in (5.85, 7.5):
            box(bm, OAK, x - .1, x + .1, y - .1, y + .1, 0.003, 0.36)
    # a low dresser under the wall's picture
    box(bm, PINE, 4.6, 9.4, 5.9, 7.75, 0.3, 3.0, 0.06)
    box(bm, mix(PINE, WHITE, .25), 4.5, 9.5, 5.8, 7.78, 3.01, 3.2, 0.05)
    for i in range(2):
        for j in range(2):
            x, z = 4.8 + i * 2.25, 0.5 + j * 1.25
            box(bm, mix(PINE, WHITE, .3), x, x + 2.1, 5.8, 5.95, z, z + 1.1, 0.04)
            part(bm, (0.2, 0.2, 0.22), lambda b, x=x, z=z: ph.cylinder(b, Vector((x + 1.05, 5.74, z + .55)), 0.05, 0.6, "X", 10))
    for x in (4.85, 9.15):
        for y in (6.1, 7.55):
            box(bm, PINE, x - .1, x + .1, y - .1, y + .1, 0.003, 0.31)
    # a shelf over it
    box(bm, PINE, 7.0, 9.6, 7.0, 7.84, 6.2, 6.38, 0.04)


def pillow(bm, cx, cy, z, w, d, h, turn):
    n, m = 18, 12
    rows = {}
    for side in (1, -1):
        for i in range(n + 1):
            for j in range(m + 1):
                u, v = i / n * 2 - 1, j / m * 2 - 1
                edge = 0.22 + 0.78 * max(0.0, (1 - u ** 6) * (1 - v ** 6)) ** 0.5
                pinch = 1 - 0.07 * (1 - abs(v)) * abs(u) ** 4 - 0.07 * (1 - abs(u)) * abs(v) ** 4
                x, y = u * w / 2 * pinch, v * d / 2 * pinch
                dent = 0.35 * math.exp(-(x * x / 0.9 + y * y / 0.5)) if side > 0 else 0
                p = Matrix.Rotation(turn, 3, "Z") @ Vector((x, y, side * edge * h / 2 * (1 - dent)))
                rows[side, i, j] = bm.verts.new(p + Vector((cx, cy, z + h / 2)))
    faces = []
    for side in (1, -1):
        for i in range(n):
            for j in range(m):
                q = [rows[side, i, j], rows[side, i + 1, j], rows[side, i + 1, j + 1], rows[side, i, j + 1]]
                faces.append(bm.faces.new(q if side > 0 else q[::-1]))
    rim = [(i, 0) for i in range(n)] + [(n, j) for j in range(m)] + [(i, m) for i in range(n, 0, -1)] + [(0, j) for j in range(m, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        faces.append(bm.faces.new((rows[(1, *b)], rows[(1, *a)], rows[(-1, *a)], rows[(-1, *b)])))
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def cloth(bm):
    box(bm, WHITE, -5.55, -0.45, -0.85, 7.15, 1.3, 2.3, 0.28)                        # the mattress
    part(bm, (0.97, 0.96, 0.93), lambda b: pillow(b, -3.0, 6.15, 2.27, 3.5, 1.9, 0.8, 0.05))
    # the rug, round, with rings
    for r, z, c in ((3.6, .10, NAVY), (3.0, .115, (0.90, 0.72, 0.25)), (2.6, .13, NAVY), (1.3, .145, WHITE)):
        part(bm, c, lambda b, r=r, z=z: ph.cylinder(b, Vector((4.4, -0.6, z / 2 + .002)), r, z, "Z", 40))
    # curtains: two waved strips beside the window
    for y0, y1 in ((-1.3, 0.35), (5.05, 6.7)):
        n = 26

        def strip(b, y0=y0, y1=y1):
            front, back = [], []
            for i in range(n + 1):
                t = i / n
                x = -9.35 + 0.17 * math.sin(t * math.tau * 4)
                for row, off in ((front, 0.05), (back, -0.05)):
                    row.append([b.verts.new((x + off, y0 + (y1 - y0) * t, z)) for z in (1.4, 5.2, 9.0)])
            fs = []
            for i in range(n):
                for k in range(2):
                    fs.append(b.faces.new((front[i][k], front[i + 1][k], front[i + 1][k + 1], front[i][k + 1])))
                    fs.append(b.faces.new((back[i][k + 1], back[i + 1][k + 1], back[i + 1][k], back[i][k])))
                fs.append(b.faces.new((front[i][0], back[i][0], back[i + 1][0], front[i + 1][0])))
                fs.append(b.faces.new((front[i][2], front[i + 1][2], back[i + 1][2], back[i][2])))
            for e in (0, n):
                for k in range(2):
                    fs.append(b.faces.new((front[e][k], front[e][k + 1], back[e][k + 1], back[e][k])))
            bmesh.ops.recalc_face_normals(b, faces=fs)
        part(bm, (0.92, 0.60, 0.22), strip)
    # a gym bag by the dresser
    part(bm, NAVY, lambda b: ph.rounded_box(b, Vector((8.3, 1.6, .85)), Vector((1.7, 3.2, 1.6)), 0.6, 4))
    for y in (0.75, 2.45):
        part(bm, (0.90, 0.72, 0.25), lambda b, y=y: ph.torus(b, Vector((8.3, y, .85)), 0.86, 0.07, "XZ", 24, 6))


def plate(bm, x, y, r, w, colour, lean):
    turn = Matrix.Rotation(lean, 4, "Y")
    outline = [(0.12, -w / 2), (r * .3, -w / 2), (r * .34, -w * .3), (r * .78, -w * .3), (r * .82, -w / 2), (r, -w / 2 + .02), (r, w / 2 - .02), (r * .82, w / 2),
               (r * .78, w * .3), (r * .34, w * .3), (r * .3, w / 2), (0.12, w / 2)]

    def ring(b):
        n = 32
        made = [[b.verts.new(Vector((x, y, 0)) + turn @ Vector((z, q * math.cos(a), q * math.sin(a) + r))) for q, z in outline]
                for a in (math.tau * k / n for k in range(n))]
        fs = [b.faces.new((made[k][i], made[(k + 1) % n][i], made[(k + 1) % n][(i + 1) % len(outline)], made[k][(i + 1) % len(outline)]))
              for k in range(n) for i in range(len(outline))]
        bmesh.ops.recalc_face_normals(b, faces=fs)
    part(bm, colour, ring)


def things(bm):
    # two plates leaning on the wall, a dumbbell on the floor
    plate(bm, 9.35, 4.4, 1.15, .28, (0.80, 0.10, 0.12), .2)
    plate(bm, 8.85, 4.0, .95, .26, (0.10, 0.25, 0.70), .24)
    for s in (-1, 1):
        part(bm, (0.16, 0.16, 0.18), lambda b, s=s: ph.cylinder(b, Vector((-7.6 + s * .55, -3.2, .42)), .42, .5, "X", 8))
    part(bm, (0.75, 0.76, 0.8), lambda b: ph.cylinder(b, Vector((-7.6, -3.2, .42)), .1, .7, "X", 12))
    # on the dresser: a protein tub and a shaker, a small trophy; on the shelf: books and a cap of a trophy
    part(bm, (0.12, 0.12, 0.14), lambda b: ph.cylinder(b, Vector((5.4, 6.8, 3.85)), .55, 1.3, "Z", 24))
    part(bm, (0.90, 0.72, 0.25), lambda b: ph.cylinder(b, Vector((5.4, 6.8, 3.95)), .57, .6, "Z", 24))
    part(bm, (0.85, 0.12, 0.14), lambda b: ph.cylinder(b, Vector((5.4, 6.8, 4.62)), .6, .22, "Z", 24))
    part(bm, (0.55, 0.75, 0.85), lambda b: ph.cylinder(b, Vector((6.6, 6.6, 3.75)), .26, 1.1, "Z", 18, .32))
    part(bm, (0.85, 0.12, 0.14), lambda b: ph.cylinder(b, Vector((6.6, 6.6, 4.4)), .33, .22, "Z", 18))
    gold = (0.95, 0.74, 0.22)
    part(bm, (0.15, 0.12, 0.12), lambda b: ph.box(b, Vector((8.6, 6.9, 3.36)), Vector((.8, .8, .3))))
    part(bm, gold, lambda b: ph.lathe_z(b, [(0.0, 3.52), (.28, 3.52), (.1, 3.7), (.09, 4.0), (.36, 4.3), (.46, 4.9), (.40, 4.9), (.30, 4.4), (0.0, 4.3)], 20, Vector((8.6, 6.9, 0))))
    x = 7.2
    for w, h, c in ((.22, 1.0, (0.75, 0.15, 0.15)), (.3, 1.15, (0.15, 0.4, 0.3)), (.18, .95, (0.9, 0.8, 0.5)), (.26, 1.1, (0.2, 0.25, 0.55)), (.2, 1.02, (0.6, 0.3, 0.5))):
        box(bm, c, x, x + w, 7.08, 7.8, 6.385, 6.385 + h, 0.02)
        x += w + .015
    # the lamp on the nightstand: foot, stem (its shade glows)
    part(bm, gold, lambda b: ph.cylinder(b, Vector((2.6, 7.2, 2.82)), .3, .12, "Z", 20))
    part(bm, gold, lambda b: ph.cylinder(b, Vector((2.6, 7.2, 3.3)), .05, .9, "Z", 10))
    # picture frames: one on the wall over the dresser, one on the ceiling over the bed (the pictures are put in by code)
    dark = (0.16, 0.13, 0.12)
    for a, b_, c, d in ((3.55, 6.55, 5.1, 5.25), (3.55, 6.55, 7.0, 7.15), (3.55, 3.7, 5.251, 6.999), (6.4, 6.55, 5.251, 6.999)):
        box(bm, dark, a, b_, 7.8, 7.98, c, d)
    box(bm, dark, 3.7, 6.4, 7.9, 7.97, 5.25, 7.0)
    # slippers by the bed
    for x, y in ((1.2, .4), (1.9, .7)):
        part(bm, (0.75, 0.15, 0.15), lambda b, x=x, y=y: ph.rounded_box(b, Vector((x, y, .15)), Vector((.5, 1.1, .26)), .12, 3))
    # the ceiling's poster, taped at its corners
    box(bm, (0.97, 0.96, 0.93), -5.6, -0.4, 2.2, 5.2, 10.44, 10.47)


def glow(bm):
    part(bm, (1.0, 0.90, 0.70), lambda b: ph.lathe_z(b, [(.62, 3.7), (.40, 4.7), (.37, 4.7), (.58, 3.72)], 24, Vector((2.6, 7.2, 0))) )
    part(bm, (0.80, 0.92, 1.0), lambda b: ph.box(b, Vector((-10.32, 2.7, 5.8)), Vector((.06, 5.1, 4.9))))       # the morning sky in the window


def sheet(bm, w, l, top, thick, colour):
    """A closed cloth: top(u, v) -> point, u across -1..1, v along 0..1."""
    n, m = 34, 34
    layer = bm.verts.layers.float_color.get("Paint") or bm.verts.layers.float_color.new("Paint")
    grid = [[Vector(top(i / n * 2 - 1, j / m)) for j in range(m + 1)] for i in range(n + 1)]
    normal = [[None] * (m + 1) for _ in range(n + 1)]
    for i in range(n + 1):
        for j in range(m + 1):
            a = grid[min(i + 1, n)][j] - grid[max(i - 1, 0)][j]
            b = grid[i][min(j + 1, m)] - grid[i][max(j - 1, 0)]
            normal[i][j] = a.cross(b).normalized()
    up = [[bm.verts.new(grid[i][j]) for j in range(m + 1)] for i in range(n + 1)]
    low = [[bm.verts.new(grid[i][j] - normal[i][j] * thick) for j in range(m + 1)] for i in range(n + 1)]
    for i in range(n + 1):
        for j in range(m + 1):
            for v in (up[i][j], low[i][j]):
                v[layer] = (*colour(i / n * 2 - 1, j / m), 1)
    fs = []
    for i in range(n):
        for j in range(m):
            fs.append(bm.faces.new((up[i][j], up[i + 1][j], up[i + 1][j + 1], up[i][j + 1])))
            fs.append(bm.faces.new((low[i][j + 1], low[i + 1][j + 1], low[i + 1][j], low[i][j])))
    for i in range(n):
        fs.append(bm.faces.new((up[i][0], low[i][0], low[i + 1][0], up[i + 1][0])))
        fs.append(bm.faces.new((up[i + 1][m], low[i + 1][m], low[i][m], up[i][m])))
    for j in range(m):
        fs.append(bm.faces.new((up[0][j + 1], low[0][j + 1], low[0][j], up[0][j])))
        fs.append(bm.faces.new((up[n][j], low[n][j], low[n][j + 1], up[n][j + 1])))
    bmesh.ops.recalc_face_normals(bm, faces=fs)


def squares(u, v):
    k = (math.floor((u + 1) * 3.5) + math.floor(v * 7)) % 2
    fold = 0.12 * noise.noise(Vector((u * 5, v * 7, 1)))
    return mix((0.16, 0.30, 0.62), (0.24, 0.42, 0.76), max(0, min(1, k * .8 + fold))) if v < 0.86 else (0.94, 0.94, 0.92)


def blanket(bm):
    # from the bed's foot (y 0) to the sleeper's hips (y 4.4), over the legs, hanging down both sides
    def top(u, v):
        x = u * 3.35
        y = -0.12 + v * 4.6
        half = 2.62
        body = 1.18 * math.exp(-(x / 1.15) ** 4) * (0.72 + 0.28 * v) * min(1, max(0, (v - .02) / .12))
        z = 0.14 + body + 0.10 * noise.noise(Vector((x * 1.1, y * .9, 4)))
        over = abs(x) - half
        if over > 0:
            z = 0.14 - min(over, .73) * 1.5 + 0.05 * math.sin(y * 5)
            x = math.copysign(half + 0.10 + 0.05 * math.sin(y * 5 + 1), x)
        return (x, y, z)
    sheet(bm, 0, 0, top, 0.12, squares)


def heap(bm):
    def top(u, v):
        x, y = u * 2.0, (v * 2 - 1) * 1.6
        r = math.hypot(x / 2.0, y / 1.6)
        z = 0.14 + max(0, 1 - r) * 0.9 + 0.55 * max(0, 1.1 - r) * (0.5 + noise.noise(Vector((x * 1.7, y * 1.9, 9))))
        pull = 1 - 0.16 * noise.noise(Vector((x, y, 3)))
        return (x * pull, y * pull, max(z, .13))
    sheet(bm, 0, 0, top, 0.1, squares)


def clock(bm):
    red, steel = (0.88, 0.14, 0.14), (0.85, 0.80, 0.55)
    part(bm, red, lambda b: ph.cylinder(b, Vector((0, 0, .62)), .46, .36, "Y", 32))
    part(bm, (0.98, 0.97, 0.92), lambda b: ph.cylinder(b, Vector((0, -.17, .62)), .38, .06, "Y", 32))
    for s in (-1, 1):
        part(bm, steel, lambda b, s=s: ph.sphere(b, Vector((s * .27, 0, 1.12)), .2, (1, 1, .75), 16, 10))
        part(bm, steel, lambda b, s=s: ph.cylinder(b, Vector((s * .26, 0, .12)), .05, .24, "Z", 10))
    part(bm, steel, lambda b: ph.sphere(b, Vector((0, 0, 1.2)), .08, segments=10, rings=6))
    for a, l, w in ((math.radians(-62), .2, .05), (math.radians(30), .3, .035)):           # five minutes past ten: late
        turn = Matrix.Rotation(a, 4, "Y")
        mid = Vector((0, -.215, .62)) + turn @ Vector((0, 0, l / 2))
        part(bm, (0.08, 0.08, 0.1), lambda b, mid=mid, l=l, w=w, turn=turn: ph.box(b, mid, Vector((w, .02, l)), turn))
    for k in range(12):
        a = math.tau * k / 12
        part(bm, (0.2, 0.2, 0.24), lambda b, a=a: ph.box(b, Vector((.32 * math.sin(a), -.205, .62 + .32 * math.cos(a))), Vector((.035, .015, .035))))


def phone(bm):
    part(bm, (0.08, 0.08, 0.10), lambda b: ph.rounded_box(b, Vector((0, 0, .05)), Vector((.5, .95, .09)), .04, 2))


def phone_glow(bm):
    part(bm, (0.45, 0.85, 1.0), lambda b: ph.box(b, Vector((0, 0, .1)), Vector((.42, .84, .02))))


def door(bm):
    # hinge at y 0; the leaf reaches 3.7 along -Y
    box(bm, PINE, -.12, .12, -3.7, -0.02, .06, 7.5, .04)
    for z0, z1 in ((.6, 3.3), (3.9, 6.9)):
        for s in (-1, 1):
            box(bm, mix(PINE, OAK, .4), s * .14 - .03, s * .14 + .03, -3.2, -.55, z0, z1, .02)
    for s in (-1, 1):
        part(bm, (0.85, 0.72, 0.30), lambda b, s=s: ph.sphere(b, Vector((s * .32, -3.3, 3.6)), .16, segments=12, rings=8))


for name, mat, fill, smooth in (("Bedroom_Shell", "Shell", shell, False), ("Bedroom_Trim", "Shell", trim, True), ("Bedroom_Wood", "Wood", wood, True),
                                ("Bedroom_Cloth", "Cloth", cloth, True), ("Bedroom_Things", "Things", things, True), ("Bedroom_Glow", "Glow", glow, True),
                                ("BedBlanket_Cloth", "Cloth", blanket, True), ("BedHeap_Cloth", "Cloth", heap, True), ("BedClock_Things", "Things", clock, True),
                                ("BedPhone_Things", "Things", phone, True), ("BedPhone_Glow", "Glow", phone_glow, True), ("BedDoor_Wood", "Wood", door, True)):
    build.piece(name, MATS[mat], fill, smooth)
for o in build.coll.objects:
    if "Painted" in o.data.attributes:
        o.data.attributes.remove(o.data.attributes["Painted"])
    o.data.color_attributes.active_color = o.data.color_attributes["Paint"]
    o.location.x += AT[o.name.split("_")[0]]
for m in MATS.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

# the picture: the room from its near corner, with the blanket on the bed, the clock and the phone on the nightstand, the door shut
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
PLACES = {"BedBlanket": (-3.0, -0.95, 2.3), "BedHeap": (2.0, -3.6, 0), "BedClock": (1.35, 6.3, 2.75), "BedPhone": (2.2, 6.2, 2.75), "BedDoor": (10.1, DOOR_Y[1] - .06, 0)}
for o in build.coll.objects:
    key = o.name.split("_")[0]
    o.location.x -= AT[key]
    if key in PLACES:
        o.location += Vector(PLACES[key])
scene.world = bpy.data.worlds.new("P")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.5, 0.55, 1)
light = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
light.data.energy, light.location = 1500, (0, -2, 8.5)
scene.collection.objects.link(light)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.lens = 20
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1100, 620
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
for tag, eye, look in (("", (8.2, -6.6, 6.4), (-2.6, 4, 2.6)), ("_b", (-8.6, -6.8, 6.0), (4.5, 5, 3.0))):
    camera.location = eye
    camera.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW).replace(".png", tag + ".png")
    bpy.ops.render.render(write_still=True)
print("DONE")
