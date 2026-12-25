# The Lava set's forge scene (GAME_DESIGN 40.3, user 2026-11-19 and 2026-12-23): the place a crate pulls you into.
#   Volcano_Rock    the volcano, its flanks carved by gullies          Volcano_Lava   the lava in its crater and gullies
#   Ledge_Columns   the ledge you stand on: six-sided basalt columns, flat where people stand, stepping down round it
#   Ridge_Far       a broken ridge round the horizon                   Surge_Lava     one rolling mass of lava (a train of them is the eruption)
#   Tunnel_Rock     the burning throat you are pulled through
#   Boulder_Rock    one rock, reused for everything the volcano throws and the rock the giant picks up
# Units: studs, Blender Z up; +Y here is AHEAD of the player in the game (Roblox -Z). The player stands at (0, 0, 0).
# Roblox gives them its own Basalt material (client World/LavaForge); the surge and the tunnel wear the Lava gear's picture. Nothing else to upload.
# Run: blender -b --gpu-backend opengl --python art/scripts/build_lava_forge_01.py -- <text folder or none>
import json, math, os, sys
import bmesh, bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
bpy.ops.wm.read_factory_settings(use_empty=True)
from prop_helpers import Builder, material

rng = np.random.default_rng(7)
B = Builder("LavaForge", sharp_angle=math.radians(32))
ROCK = material("Forge_Rock", (0.055, 0.045, 0.045), 0, 0.9)
LAVA = material("Forge_Lava", (1.0, 0.25, 0.02), 0, 0.5, emission=(1.0, 0.25, 0.02))


def wave_noise(seed, n, fmax):
    r = np.random.default_rng(seed)
    f, p, a = r.integers(1, fmax, n), r.uniform(0, 2 * math.pi, n), r.uniform(0.3, 1, n)
    return lambda t: sum(a[i] / f[i] ** 0.6 * math.sin(f[i] * t + p[i]) for i in range(n))


# ---- the volcano: height by distance from its middle, gullies where the lava runs
CENTRE = Vector((0, 430, -34))
CRATER, BASE, TOP = 40.0, 300.0, 215.0
RINGS, AROUND = 27, 84
# rivers: the angle each starts at, its wander, how far down it gets (0 crater .. 1 foot). Toward the player = -90 degrees
RIVERS = [(-94, 0.16, 1.0, 9), (-72, 0.22, 0.80, 6), (-118, 0.20, 0.86, 7), (-48, 0.15, 0.62, 5), (-141, 0.18, 0.66, 5), (-105, 0.30, 0.45, 4)]
rough = [wave_noise(11 + k, 9, 26) for k in range(4)]
lip = wave_noise(5, 7, 9)


def river_angle(k, s):
    a, wander, _, _ = RIVERS[k]
    return math.radians(a) + wander * math.sin(s * 5.2 + k * 1.7) * s


def ground(r, ang):
    s = min(1.0, max(0.0, (r - CRATER) / (BASE - CRATER)))
    if r < CRATER:
        return TOP - 26 * (1 - (r / CRATER) ** 3) + lip(ang) * 5 * (r / CRATER) ** 3
    h = TOP * ((1 - s) ** 1.9 * 0.86 + (1 - s) * 0.14)
    h += lip(ang) * 5 * (1 - s) ** 6
    ribs = rough[0](ang + s * 0.5) * 0.6 + rough[1](ang * 2 - s) * 0.4
    h += ribs * 9 * math.sin(math.pi * min(1, s * 1.15 + 0.03)) ** 0.8
    for k, (_, _, end, w) in enumerate(RIVERS):
        if s < end + 0.05:
            d = (ang - river_angle(k, s) + math.pi) % (2 * math.pi) - math.pi
            across = abs(d) * r / (w * (0.8 + 0.7 * s) + 5)
            h -= 7 * math.exp(-across * across) * min(1, s * 6)
    return h


def at(r, ang, up=0.0):
    return Vector((r * math.cos(ang), r * math.sin(ang), ground(r, ang) + up)) + CENTRE


bm = bmesh.new()
radii = [0, 14, 27, 36, 41] + [CRATER + (BASE - CRATER) * ((i / (RINGS - 5)) ** 1.35) for i in range(1, RINGS - 4)]
grid = []
for r in radii[1:]:
    ring = []
    for j in range(AROUND):
        ang = 2 * math.pi * (j + 0.35 * math.sin(r * 0.4 + j * 2.3) * (r > 45)) / AROUND
        ring.append(bm.verts.new(at(r * (1 + 0.012 * math.sin(j * 5.1 + r)), ang)))
    grid.append(ring)
mid = bm.verts.new(at(0.001, 0))
for j in range(AROUND):
    bm.faces.new((mid, grid[0][j], grid[0][(j + 1) % AROUND]))
for i in range(len(grid) - 1):
    for j in range(AROUND):
        n = (j + 1) % AROUND
        bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][n], grid[i][n]))
bmesh.ops.triangulate(bm, faces=bm.faces[:])
objects = [B.finish("Volcano_Rock", bm, ROCK)]

# ---- its lava: a pool in the crater, and a ribbon down each gully
bm = bmesh.new()
pool = [bm.verts.new(CENTRE + Vector((33 * math.cos(2 * math.pi * k / 28), 33 * math.sin(2 * math.pi * k / 28), TOP - 9))) for k in range(28)]
bm.faces.new(pool)
for k, (_, _, end, w) in enumerate(RIVERS):
    rows = []
    n = int(30 * end) + 6
    for i in range(n + 1):
        s = -0.04 + (end + 0.04) * i / n
        r = CRATER + (BASE - CRATER) * s
        ang = river_angle(k, max(s, 0))
        width = w * (0.55 + 0.5 * max(s, 0) + 0.18 * math.sin(i * 1.9 + k)) * (1 if i < n else 0.25)
        across = width / max(r, 1)
        rows.append([bm.verts.new(at(r, ang + across * u, 1.6 + 1.1 * (1 - u * u))) for u in (-1, -0.4, 0.4, 1)])
    for a, b in zip(rows, rows[1:]):
        for m in range(3):
            bm.faces.new((a[m], b[m], b[m + 1], a[m + 1]))
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
for f in bm.faces:
    if f.normal.z < 0:
        f.normal_flip()
objects.append(B.finish("Volcano_Lava", bm, LAVA))

# ---- the ledge: basalt columns
bm = bmesh.new()
R, GAP = 2.75, 0.10
for q in range(-12, 13):
    for t in range(-12, 13):
        x, y = R * math.sqrt(3) * (q + t / 2), R * 1.5 * t + 9
        d = math.hypot(x, (y - 9) * 0.92) + 2.2 * math.sin(math.atan2(y - 9, x) * 3 + 1)
        if d > 38:
            continue
        flat = d < 29.5
        top = 0.0 if flat else -((d - 29.5) * 0.75 + rng.uniform(0, 3.2))
        tall = -25 - top if flat else -26 - top
        turn = math.pi / 6
        ring = lambda rad, z, dz=0: [bm.verts.new((x + rad * math.cos(turn + math.pi / 3 * i), y + rad * math.sin(turn + math.pi / 3 * i), z)) for i in range(6)]
        inner, outer, foot = ring(R - GAP - 0.16, top), ring(R - GAP, top - 0.16), None
        bm.faces.new(inner)
        for i in range(6):
            bm.faces.new((outer[i], outer[(i + 1) % 6], inner[(i + 1) % 6], inner[i]))
        # (columns inside the ledge hide each other's sides: only a short skirt there)
        foot = ring(R - GAP, top - 1.4 if d < 26 else top + tall)
        for i in range(6):
            bm.faces.new((foot[i], foot[(i + 1) % 6], outer[(i + 1) % 6], outer[i]))
bmesh.ops.triangulate(bm, faces=bm.faces[:])
objects.append(B.finish("Ledge_Columns", bm, ROCK))

# ---- the far ridge: a broken line of peaks all round
bm = bmesh.new()
jag, n = wave_noise(31, 14, 40), 120
rows = []
for j in range(n):
    a = 2 * math.pi * j / n
    peak = 40 + 26 * abs(jag(a)) + 14 * math.sin(a * 23)
    dirn = Vector((math.cos(a), math.sin(a), 0))
    base = Vector((0, 200, -40))
    rows.append([bm.verts.new(base + dirn * r + Vector((0, 0, z))) for r, z in ((560, 0), (615, peak * 0.55), (650, peak))])
for j in range(n):
    a, b = rows[j], rows[(j + 1) % n]
    for m in range(2):
        bm.faces.new((a[m], a[m + 1], b[m + 1], b[m]))
bmesh.ops.triangulate(bm, faces=bm.faces[:])
for f in bm.faces:                       # seen from inside the ring
    c = f.calc_center_median() - Vector((0, 200, 0))
    f.normal_update()
    if f.normal.dot(Vector((c.x, c.y, 0))) > 0:
        f.normal_flip()
objects.append(B.finish("Ridge_Far", bm, ROCK))

# ---- the surge: one rolling, billowing mass of lava. The scene runs a train of them out of the crater and down the
# mountain, so what comes at the player is plainly the eruption. It wears the Lava gear's picture (art/ui/lava: rock in
# the top half, melt below), so it has UVs: folds of melt, with broken plates of black crust riding on top.
from mathutils import noise
MELT = (528 / 1024, 944 / 1024)


def pingpong(d):
    d = abs(d) % 2
    return 2 - d if d > 1 else d


bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
uv = bm.loops.layers.uv.new("UVMap")
crust = {}
for v in bm.verts:
    n = v.co.normalized()
    big = noise.noise(n * 1.7 + Vector((3, 1, 7)))
    fold = 1 - abs(noise.noise(n * 3.1 + Vector((big, 5, 2)))) * 2.2
    fine = 1 - abs(noise.noise(n * 6.3 + Vector((9, big, 4)))) * 2
    plate = noise.cell(n * 3.4 + Vector((1.3, 2.1, 0.4)))
    crust[v] = plate if n.z > -0.15 else -1
    r = 1 + 0.20 * big + 0.15 * fold + 0.06 * fine + (0.05 if plate > 0.15 and n.z > -0.15 else 0)
    # (its front leans forward and hangs over: +Y is ahead of the player, so it rolls toward -Y)
    v.co = Vector((n.x * r * 24, n.y * r * 21 - max(0, n.z) ** 2 * 7, n.z * r * (17 if n.z > 0 else 9)))
for f in bm.faces:
    c = f.calc_center_median()
    dark = sum(crust[v] > 0.15 for v in f.verts) == 3
    for loop in f.loops:
        p = loop.vert.co
        if dark:
            loop[uv].uv = (0.5 + p.x / 60, 1 - (0.03 + 0.43 * pingpong(p.y / 40 + p.z / 60)))
        else:
            loop[uv].uv = (0.5 + p.x / 52, 1 - (MELT[0] + 0.01 + pingpong((p.z + 0.5 * p.y) / 22) * (MELT[1] - MELT[0] - 0.02)))
objects.append(B.finish("Surge_Lava", bm, LAVA))

# ---- the tunnel you are pulled through: a rough throat of the same cracked rock, open at both ends, its wall thick
AROUND_T, LONG_T, REACH_T, WIDE_T = 30, 34, 300.0, 15.0
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
inner, outer = [], []
for i in range(LONG_T + 1):
    y = REACH_T * i / LONG_T
    ring_i, ring_o = [], []
    for j in range(AROUND_T):
        a = 2 * math.pi * j / AROUND_T
        d = Vector((math.cos(a), math.sin(a), 0))
        r = WIDE_T * (1 + 0.30 * noise.noise(Vector((d.x * 1.6, d.y * 1.6, y / 17))) + 0.16 * noise.noise(Vector((d.x * 4, d.y * 4, y / 7))))
        ring_i.append(bm.verts.new((d.x * r, y, d.y * r)))
        ring_o.append(bm.verts.new((d.x * 26, y, d.y * 26)))
    inner.append(ring_i)
    outer.append(ring_o)


def quad(vs, uvs):
    f = bm.faces.new(vs)
    for loop, at_ in zip(f.loops, uvs):
        loop[uv].uv = (at_[0], 1 - at_[1])


for i in range(LONG_T):
    for j in range(AROUND_T):
        n = (j + 1) % AROUND_T
        u0, u1 = i * 0.21, (i + 1) * 0.21
        v0, v1 = 0.02 + 0.46 * pingpong(j / AROUND_T * 4), 0.02 + 0.46 * pingpong((j + 1) / AROUND_T * 4)
        quad((inner[i][j], inner[i + 1][j], inner[i + 1][n], inner[i][n]), ((u0, v0), (u1, v0), (u1, v1), (u0, v1)))
        quad((outer[i][n], outer[i + 1][n], outer[i + 1][j], outer[i][j]), ((0, 0.1), (0.1, 0.1), (0.1, 0.2), (0, 0.2)))
for row, end in ((0, False), (LONG_T, True)):
    for j in range(AROUND_T):
        n = (j + 1) % AROUND_T
        vs = (inner[row][j], inner[row][n], outer[row][n], outer[row][j])
        quad(vs[::-1] if end else vs, ((0, 0.1), (0.1, 0.1), (0.1, 0.2), (0, 0.2)))
bmesh.ops.triangulate(bm, faces=bm.faces[:])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
if bm.calc_volume(signed=True) < 0:
    bmesh.ops.reverse_faces(bm, faces=bm.faces[:])
objects.append(B.finish("Tunnel_Rock", bm, ROCK, smooth=False))

# ---- one rock
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
cuts = [Vector(rng.normal(size=3)).normalized() for _ in range(9)]
for v in bm.verts:
    n = v.co.normalized()
    v.co = n * min(min(0.80 / max(n.dot(c), 0.05) for c in cuts), 1.12) * (1 + 0.03 * rng.uniform(-1, 1))
objects.append(B.finish("Boulder_Rock", bm, ROCK, smooth=False))

# ---- the rock's colours, on its corners (as in build_lava_world_01.py): black stone, hot where it is near the lava
BLACK, GREY, PALE = Vector((0.18, 0.155, 0.20)), Vector((0.31, 0.27, 0.32)), Vector((0.50, 0.43, 0.48))
RED, HOT = Vector((0.55, 0.10, 0.05)), Vector((1.0, 0.42, 0.10))


def mix(a, b, t):
    t = min(1, max(0, t))
    return a * (1 - t) + b * t


def glow(colour, t):
    return mix(colour, RED, t * 1.7) if t < 0.59 else mix(RED, HOT, (t - 0.59) / 0.41)


def volcano_colour(co, normal):
    p = co - CENTRE
    r, ang = math.hypot(p.x, p.y), math.atan2(p.y, p.x)
    s = min(1, max(0, (r - CRATER) / (BASE - CRATER)))
    hot = 0.0
    for k, (_, _, end, w) in enumerate(RIVERS):
        if s < end + 0.05:
            d = abs((ang - river_angle(k, s) + math.pi) % (2 * math.pi) - math.pi) * r
            hot = max(hot, math.exp(-((d / (w * 1.5 + 5)) ** 2)))
    hot = max(hot, 1.0 if r < CRATER else math.exp(-(r - CRATER) / 11), 0.9 * max(0, 1 - (co.z + 24) / 11) if co.z < -13 else 0)
    base = mix(BLACK, GREY, 0.5 + 0.9 * noise.noise(co / 24) + 0.5 * noise.noise(co / 9))
    return glow(mix(base, PALE, 0.45 * max(0, noise.noise(co / 40 + Vector((3, 3, 3)))) + 0.2 * normal.x), 0.8 * hot)


def ledge_colour(co, normal):
    base = mix(GREY, PALE, 0.35 + 0.9 * noise.noise(co / 7)) if normal.z > 0.5 else mix(BLACK, GREY, 0.6)
    return glow(base, 0.95 * max(0, 1 - (co.z + 24) / 14) ** 1.4)


def ridge_colour(co, normal):
    return mix(Vector((0.36, 0.13, 0.13)), Vector((0.16, 0.10, 0.16)), (co.z + 40) / 60)


for o in objects:
    rule = {"Volcano_Rock": volcano_colour, "Ledge_Columns": ledge_colour, "Ridge_Far": ridge_colour}.get(o.name)
    if rule:
        layer = o.data.color_attributes.new("Col", "BYTE_COLOR", "POINT")
        for v in o.data.vertices:
            c = rule(v.co + o.matrix_world.translation, v.normal)
            layer.data[v.index].color_srgb = (min(1, c.x), min(1, c.y), min(1, c.z), 1)

out = os.path.join(HERE, "..", "blender", "LavaForge_01.blend")
for o in objects:
    o["tri_budget"] = 9000 if o.name in ("Volcano_Rock", "Ledge_Columns") else 5000
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(out))
info = {}
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for o in objects:
    me = o.data
    c = o.matrix_world.translation
    info[o.name] = {"centre": [round(c.x, 3), round(c.z, 3), round(-c.y, 3)], "tris": sum(len(p.vertices) - 2 for p in me.polygons),
                    "size": [round(o.dimensions.x, 2), round(o.dimensions.z, 2), round(o.dimensions.y, 2)]}
    if args and args[0] != "none":      # (a play test's copy, before the models are uploaded)
        me.calc_loop_triangles()
        nums = " ".join(f"{v.co.x:.2f} {v.co.z:.2f} {-v.co.y:.2f}" for v in me.vertices)
        tris = " ".join(f"{t.vertices[0]} {t.vertices[1]} {t.vertices[2]}" for t in me.loop_triangles)
        where, cols = "", ""
        if me.color_attributes:
            cols = " ".join("%02x%02x%02x" % tuple(int(255 * x + 0.5) for x in p.color_srgb[:3]) for p in me.color_attributes[0].data)
        if me.uv_layers:
            d = me.uv_layers[0].data
            where = " ".join(f"{d[l].uv.x:.4f} {1 - d[l].uv.y:.4f}" for t in me.loop_triangles for l in t.loops)
        text = "|".join((nums, tris, where, cols))
        for i in range(0, len(text), 180000):
            open(os.path.join(args[0], f"w_{o.name}_{i // 180000}.txt"), "w").write(text[i:i + 180000])
# (the way the lava runs: down the first gully, for LavaForgeConfig.Run)
run = []
for i in range(9):
    s_ = i / 8
    p = at(CRATER + (BASE - CRATER) * s_, river_angle(0, s_), 2.0)
    run.append([round(p.x, 1), round(p.z, 1), round(-p.y, 1)])
print("RUN", run)
json.dump(info, open(os.path.join(HERE, "..", "blender", "LavaForge_01.json"), "w"), indent=1)
print("INFO", json.dumps(info))
