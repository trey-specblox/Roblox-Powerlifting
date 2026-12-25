# The world round the Lava set's forge scene (user 2026-12-23: "the dimension just looks extremely boring, its just one
# volcano and a floor"): the giant's own land, a titan's gym in ruins on a sea of lava. Goes with build_lava_forge_01.py.
#   Land_Near, Land_Far   the ground: black plates of rock with lava running between them, rising into mesas at the sides
#   Sea_Lava              the lava they float on (UVs in the Lava gear's picture, so it is really molten)
#   Spire_Rock            jagged spikes of rock            Arch_Rock      the arch the eruption pours through
#   Island_Rock           a rock hanging in the sky         Fall_Lava      the lava pouring out of it
#   Titan_Bar             a colossal barbell                Titan_Plate    one colossal weight plate
#   Titan_Chain           ten links, holding the islands    Ash_Cloud      one heap of storm cloud, lit red from below
# Everything but the lava has its colours painted on its corners (vertex colours): dark rock that glows where it meets the
# lava. No pictures to upload. Units: studs, Z up, +Y ahead of the player (Roblox -Z), the player at (0, 0, 0).
# Run: blender -b --gpu-backend opengl --python art/scripts/build_lava_world_01.py -- <text folder or none>
import json, math, os, sys
import bmesh, bpy
import numpy as np
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
bpy.ops.wm.read_factory_settings(use_empty=True)
from prop_helpers import Builder, lathe_z, material

rng = np.random.default_rng(23)
B = Builder("LavaWorld", sharp_angle=math.radians(34))
ROCK = material("World_Rock", (0.05, 0.045, 0.055), 0, 0.9)
LAVA = material("World_Lava", (1.0, 0.25, 0.02), 0, 0.5, emission=(1.0, 0.25, 0.02))
IRON = material("World_Iron", (0.12, 0.12, 0.14), 0.7, 0.5)
SEA = -24.0
VOLCANO, VOLCANO_FOOT = Vector((0, 430)), 268.0
# the way the eruption runs (LavaForgeConfig.Run): kept clear of rock
RUN = [Vector(p) for p in ((-3, 260), (-14, 228), (-24, 197), (-18, 150), (-6, 104), (0, 74), (0, 50))]
MELT = (528 / 1024, 944 / 1024)
objects = []

BLACK, GREY, PALE = Vector((0.18, 0.155, 0.20)), Vector((0.31, 0.27, 0.32)), Vector((0.50, 0.43, 0.48))
RED, HOT = Vector((0.55, 0.10, 0.05)), Vector((1.0, 0.42, 0.10))


def mix(a, b, t):
    t = min(1, max(0, t))
    return a * (1 - t) + b * t


def glow(colour, t):
    """`t` 0 = plain rock .. 1 = as hot as the lava."""
    return mix(colour, RED, t * 1.7) if t < 0.59 else mix(RED, HOT, (t - 0.59) / 0.41)


def paint(o, colour):
    me = o.data
    layer = me.color_attributes.new("Col", "BYTE_COLOR", "POINT")
    me.color_attributes.active_color = layer
    for v in me.vertices:
        c = colour(v.co + o.matrix_world.translation, v.normal)
        layer.data[v.index].color_srgb = (min(1, c.x), min(1, c.y), min(1, c.z), 1)
    objects.append(o)
    return o


def solid(bm):
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    if bm.calc_volume(signed=True) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces[:])


def to_run(p):
    best = 1e9
    for a, b in zip(RUN, RUN[1:]):
        d = b - a
        u = min(1, max(0, (p - a).dot(d) / d.length_squared))
        best = min(best, (p - a - d * u).length)
    return best


# ---- the land: a cell round each of these points, drawn in a little, so lava shows in every gap
def scatter(count, inside, gap):
    kept = []
    for _ in range(count * 60):
        p = Vector((rng.uniform(-620, 620), rng.uniform(-360, 640)))
        if inside(p) and all((p - q).length > gap(p) for q in kept):
            kept.append(p)
            if len(kept) >= count:
                break
    return kept


def spacing(p):
    return 25 + 0.13 * max(0, (p - Vector((0, 90))).length - 60)


seeds = scatter(420, lambda p: True, spacing)
print("SEEDS", len(seeds))
near, far = bmesh.new(), bmesh.new()
for index, p in enumerate(seeds):
    if (p - VOLCANO).length < VOLCANO_FOOT - 10 or p.length < 52 or to_run(p) < 30:
        continue
    lake = noise.noise(Vector((p.x / 150, p.y / 150, 4.2)))
    if lake < -0.30 and p.length < 420:
        continue                                                    # (an open lake here)
    size = spacing(p)
    poly = [p + Vector((math.cos(k * math.pi / 8), math.sin(k * math.pi / 8))) * size * 1.25 for k in range(16)]
    for q in seeds:
        d = q - p
        if q is p or d.length > size * 4:
            continue
        mid, cut = p + d * 0.5, []
        for a, b in zip(poly, poly[1:] + poly[:1]):
            da, db = (a - mid).dot(d), (b - mid).dot(d)
            if da <= 0:
                cut.append(a)
            if da * db < 0:
                cut.append(a + (b - a) * (da / (da - db)))
        poly = cut
        if len(poly) < 3:
            break
    if len(poly) < 3:
        continue
    # (an even walk round it, roughened)
    count = 11
    edges = [(b - a).length for a, b in zip(poly, poly[1:] + poly[:1])]
    total, rim = sum(edges), []
    for k in range(count):
        s = total * k / count
        for (a, b), e in zip(zip(poly, poly[1:] + poly[:1]), edges):
            if s <= e:
                rim.append(a + (b - a) * (s / max(e, 1e-6)))
                break
            s -= e
    if len(rim) < count:
        continue
    away = max(0, abs(p.x) - 130) / 300
    back = max(0, p.length - 330) / 260
    high = 3.5 + 7 * rng.random() + min(1, away + 0.5 * back) ** 1.3 * (34 + 60 * max(0, noise.noise(Vector((p.x / 120, p.y / 120, 9)))+0.25))
    # (nothing tall between you and the mountain)
    if p.y > 0 and abs(p.x) < 0.42 * p.y + 40:
        high = min(high, 9)
    tilt = Vector((rng.uniform(-1, 1), rng.uniform(-1, 1))) * 0.10
    bm = near if (p - Vector((0, 60))).length < 300 else far
    rings = []
    for shrink, z, rough in ((0.60, 1.0, 0.10), (0.80, 0.93, 0.05), (0.90, 0.40, 0.04), (0.97, None, 0.02)):
        ring = []
        for k, q in enumerate(rim):
            d = (q - p) * (shrink * (1 + rough * rng.uniform(-1, 1))) * (1 - 3.4 / size)
            top = SEA + high + tilt.dot(d) + rng.uniform(-0.05, 0.05) * high
            ring.append(bm.verts.new((p.x + d.x, p.y + d.y, SEA - 3 if z is None else SEA + (top - SEA) * z)))
        rings.append(ring)
    middle = bm.verts.new((p.x, p.y, SEA + high * 1.06))
    for k in range(count):
        n = (k + 1) % count
        bm.faces.new((middle, rings[0][k], rings[0][n]))
        for a, b in zip(rings, rings[1:]):
            bm.faces.new((a[k], b[k], b[n], a[n]))
    bm.faces.new(rings[-1][::-1])


def land_colour(co, normal):
    up = co.z - SEA
    grain = noise.noise(co / 9) * 0.5 + noise.noise(co / 31) * 0.5
    base = mix(BLACK, GREY, 0.5 + grain) if normal.z > 0.6 else mix(BLACK, GREY, 0.2 + 0.4 * grain)
    base = mix(base, PALE, 0.35 * max(0, normal.z - 0.85) / 0.15 * min(1, up / 40))
    return glow(base, max(0, 1 - up / 9) ** 1.6 * 0.95)


for name, bm in (("Land_Near", near), ("Land_Far", far)):
    solid(bm)
    paint(B.finish(name, bm, ROCK, smooth=False), land_colour)


# ---- the lava under it all, and what pours from the islands: rows of the picture's melt, folded back and forth
def quad(bm, uv, vs, uvs):
    f = bm.faces.new(vs)
    for loop, a in zip(f.loops, uvs):
        loop[uv].uv = (a[0], 1 - a[1])


def melt(k):
    return MELT[0] + 0.012 if k % 2 == 0 else MELT[1] - 0.012


bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
xs, ys = np.linspace(-900, 900, 31), np.linspace(-700, 1000, 35)
grid = [[bm.verts.new((x + 14 * noise.noise(Vector((x / 50, y / 50, 1))), y + 14 * noise.noise(Vector((x / 50, y / 50, 8))), SEA)) for x in xs] for y in ys]
for i in range(len(ys) - 1):
    for j in range(len(xs) - 1):
        a, b, c, d = grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]
        quad(bm, uv, (a, b, c, d), [(v.co.x / 118 + 0.12 * math.sin(v.co.y / 60), melt(i + e)) for v, e in ((a, 0), (b, 0), (c, 1), (d, 1))])
bmesh.ops.triangulate(bm, faces=bm.faces[:])
for f in bm.faces:
    f.normal_update()
    if f.normal.z < 0:
        f.normal_flip()
objects.append(B.finish("Sea_Lava", bm, LAVA))

# (it repeats every 40 studs down: the scene slides it down by up to that much and starts over, and it runs for ever)
bm = bmesh.new()
uv = bm.loops.layers.uv.new("UVMap")
rows, AROUND = [], 9
for i in range(17):
    z = -20.0 * i
    beat = math.sin(math.pi * i) + 0.0
    rows.append([bm.verts.new((math.cos(2 * math.pi * k / AROUND) * (7.5 + 1.2 * (i % 2)), math.sin(2 * math.pi * k / AROUND) * (4.2 + 0.8 * (i % 2)), z)) for k in range(AROUND)])
for i in range(16):
    for k in range(AROUND):
        n = (k + 1) % AROUND
        quad(bm, uv, (rows[i][k], rows[i + 1][k], rows[i + 1][n], rows[i][n]), ((k / 9, melt(i)), (k / 9, melt(i + 1)), ((k + 1) / 9, melt(i + 1)), ((k + 1) / 9, melt(i))))
quads = [((0, MELT[0] + 0.02),) * AROUND]
quad(bm, uv, rows[0], quads[0])
quad(bm, uv, rows[-1][::-1], quads[0])
solid(bm)
objects.append(B.finish("Fall_Lava", bm, LAVA))


# ---- a spike of rock: a tapering, leaning, faceted shard, with two smaller ones at its foot (100 tall)
def shard(bm, foot, height, radius, lean, seed, sides=7, levels=6):
    r = np.random.default_rng(seed)
    faceted = [1 + r.uniform(-0.28, 0.28) for _ in range(sides)]
    rings = []
    for i in range(levels):
        u = i / levels
        wide = radius * (1 - u) ** 0.8 * (1 + 0.10 * r.uniform(-1, 1))
        c = foot + Vector((lean[0] * u ** 1.4, lean[1] * u ** 1.4, height * u))
        rings.append([bm.verts.new(c + Vector((math.cos(2 * math.pi * k / sides + 0.25 * u) * wide * faceted[k], math.sin(2 * math.pi * k / sides + 0.25 * u) * wide * faceted[k],
                                               height * 0.035 * r.uniform(-1, 1) * (i > 0)))) for k in range(sides)])
    tip = bm.verts.new(foot + Vector((lean[0], lean[1], height)))
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            n = (k + 1) % sides
            bm.faces.new((a[k], a[n], b[n], b[k]))
    for k in range(sides):
        bm.faces.new((rings[-1][k], rings[-1][(k + 1) % sides], tip))
    bm.faces.new(rings[0][::-1])


def rock_colour(foot, reach):
    def colour(co, normal):
        base = mix(BLACK, GREY, 0.45 + 0.6 * noise.noise(co / 13) + 0.35 * normal.x)
        return glow(mix(base, PALE, 0.3 * max(0, normal.z)), max(0, 1 - (co.z - foot) / reach) ** 1.5 * 0.95)
    return colour


bm = bmesh.new()
shard(bm, Vector((0, 0, 0)), 100, 15, (13, 5), 1)
shard(bm, Vector((-15, 5, 0)), 58, 10, (-14, 3), 2, 6, 5)
shard(bm, Vector((13, -10, 0)), 40, 9, (13, -9), 3, 6, 4)
solid(bm)
paint(B.finish("Spire_Rock", bm, ROCK, smooth=False), rock_colour(0, 15))

# ---- the arch
bm = bmesh.new()
rings, STEPS, SIDES = [], 26, 9
for i in range(STEPS + 1):
    a = math.pi * i / STEPS
    c = Vector((-math.cos(a) * 60, 0, max(0.0, math.sin(a)) ** 0.8 * 78 - 6))
    out = Vector((-math.cos(a) / 60, 0, max(0.0, math.sin(a)) / 78)).normalized()
    thick = 11 + 9 * abs(math.cos(a)) ** 2 + 3 * noise.noise(Vector((i * 0.45, 2, 5)))
    rings.append([bm.verts.new(c + (out * math.cos(b) + Vector((0, 1, 0)) * math.sin(b) * 1.15) * thick * (1 + 0.30 * noise.noise(Vector((i * 0.8, math.cos(b) * 2, math.sin(b) * 2)))))
                  for b in (2 * math.pi * k / SIDES for k in range(SIDES))])
for a, b in zip(rings, rings[1:]):
    for k in range(SIDES):
        n = (k + 1) % SIDES
        bm.faces.new((a[k], a[n], b[n], b[k]))
bm.faces.new(rings[0])
bm.faces.new(rings[-1][::-1])
solid(bm)
paint(B.finish("Arch_Rock", bm, ROCK, smooth=False), rock_colour(-8, 17))

# ---- a rock in the sky: flat and broken on top, a long root below
bm = bmesh.new()
rings, SIDES = [], 15
wide = [1 + 0.26 * noise.noise(Vector((math.cos(2 * math.pi * k / SIDES) * 1.4, math.sin(2 * math.pi * k / SIDES) * 1.4, 3))) + 0.08 * rng.uniform(-1, 1) for k in range(SIDES)]
for z, r in ((5, 0.55), (2.5, 0.84), (-2, 1.0), (-13, 0.88), (-30, 0.62), (-48, 0.36), (-66, 0.15)):
    rings.append([bm.verts.new((math.cos(2 * math.pi * k / SIDES) * 46 * r * (wide[k] + 0.09 * rng.uniform(-1, 1)), math.sin(2 * math.pi * k / SIDES) * 46 * r * (wide[k] + 0.09 * rng.uniform(-1, 1)),
                                z + (4 if z < -10 else 1.2) * rng.uniform(-1, 1))) for k in range(SIDES)])
top, tip = bm.verts.new((0, 0, 7)), bm.verts.new((3, -2, -84))
for k in range(SIDES):
    n = (k + 1) % SIDES
    bm.faces.new((top, rings[0][k], rings[0][n]))
    bm.faces.new((tip, rings[-1][n], rings[-1][k]))
    for a, b in zip(rings, rings[1:]):
        bm.faces.new((a[k], b[k], b[n], a[n]))
solid(bm)


def island_colour(co, normal):
    base = mix(BLACK, GREY, 0.5 + 0.7 * noise.noise(co / 14))
    base = mix(base, PALE, 0.5 * max(0, normal.z))
    vein = 1 - abs(noise.noise(co / 19 + Vector((5, 5, 5)))) * 9          # (hot cracks through the root)
    return glow(base, max(0, vein) * (0.85 if co.z < -6 else 0.0) + 0.25 * max(0, -normal.z))


paint(B.finish("Island_Rock", bm, ROCK, smooth=False), island_colour)


# ---- the titan's barbell and plates (100 across a plate): turned on a lathe, like the real thing
def plate(bm, z, r=50.0, half=8.0):
    lathe_z(bm, [(7, z - half * 0.8), (15, z - half * 0.8), (17, z - half * 0.45), (36, z - half * 0.40), (39, z - half), (r - 1.6, z - half), (r, z - half + 1.6),
                 (r, z + half - 1.6), (r - 1.6, z + half), (39, z + half), (36, z + half * 0.40), (17, z + half * 0.45), (15, z + half * 0.8), (7, z + half * 0.8)], 32)


def iron(co, normal):
    worn = 0.5 + 0.9 * noise.noise(co / 12) + 0.4 * noise.noise(co / 3.5)
    edge = math.hypot(co.x, co.y)
    c = mix(Vector((0.30, 0.29, 0.34)), Vector((0.52, 0.49, 0.54)), worn)
    if edge > 47:
        c = mix(c, Vector((0.72, 0.68, 0.72)), 0.55)
    return mix(c, Vector((0.44, 0.20, 0.12)), max(0, noise.noise(co / 14 + Vector((9, 2, 4)))) * 0.9)   # (rust)


bm = bmesh.new()
plate(bm, 0)
objects_plate = paint(B.finish("Titan_Plate", bm, IRON), iron)
bm = bmesh.new()
lathe_z(bm, [(0, -165), (6.4, -165), (6.8, -164), (6.8, -98), (10, -97), (10, -91), (3.4, -90), (3.4, 90), (10, 91), (10, 97), (6.8, 98), (6.8, 164), (6.4, 165), (0, 165)], 16)
for side in (-1, 1):
    for i, r in enumerate((50, 50, 38)):
        plate(bm, side * (106.5 + 17.5 * i), r) if r == 50 else lathe_z(bm, [(7, side * 141.5 - 6), (r - 1.5, side * 141.5 - 6), (r, side * 141.5 - 4.5), (r, side * 141.5 + 4.5), (r - 1.5, side * 141.5 + 6), (7, side * 141.5 + 6)], 26)
paint(B.finish("Titan_Bar", bm, IRON), iron)

# ---- a hundred studs of chain
bm = bmesh.new()
LINKS, AROUND, SIDES = 9, 14, 6
for link in range(LINKS):
    z0 = -50 + 100 * (link + 0.5) / LINKS
    rings = []
    for i in range(AROUND):
        a = 2 * math.pi * i / AROUND
        d = Vector((math.cos(a) * 4.1, 0, math.sin(a) * 4.1 + (3.6 if math.sin(a) > 0.01 else -3.6 if math.sin(a) < -0.01 else 0)))
        n = Vector((math.cos(a), 0, math.sin(a)))
        ring = []
        for k in range(SIDES):
            b = 2 * math.pi * k / SIDES
            q = d + (n * math.cos(b) + Vector((0, 1, 0)) * math.sin(b)) * 1.45
            ring.append(bm.verts.new((q.x, q.y, q.z + z0) if link % 2 else (q.y, -q.x, q.z + z0)))
        rings.append(ring)
    for i in range(AROUND):
        a, b = rings[i], rings[(i + 1) % AROUND]
        for k in range(SIDES):
            n = (k + 1) % SIDES
            bm.faces.new((a[k], a[n], b[n], b[k]))
solid(bm)
paint(B.finish("Titan_Chain", bm, IRON), iron)

# ---- one heap of cloud (100 across): puffs run together, so there is one skin, dark above and lit by the lava below
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1.0)
puffs = [(Vector((rng.uniform(-1, 1), rng.uniform(-0.75, 0.75), rng.uniform(-0.25, 0.45))) * 26, rng.uniform(15, 25)) for _ in range(13)] + [(Vector((0, 0, 0)), 26)]
for v in bm.verts:
    n = v.co.normalized()
    reach = 0
    for c, r in puffs:
        along = c.dot(n)
        off = (c - n * along).length
        if off < r:
            reach = max(reach, along + math.sqrt(r * r - off * off))
    v.co = n * max(reach, 8) * (1 + 0.05 * noise.noise(n * 9))
    v.co.z *= 0.8 if v.co.z > 0 else 0.5


def cloud_colour(co, normal):
    lit = max(0, -normal.z * 0.8 + 0.15 + 0.3 * noise.noise(co / 13)) * (1 - min(1, max(0, co.z + 8) / 40))
    top = mix(Vector((0.13, 0.10, 0.18)), Vector((0.27, 0.20, 0.32)), 0.5 + 0.6 * normal.z)
    return mix(top, Vector((0.78, 0.24, 0.14)), lit)


paint(B.finish("Ash_Cloud", bm, ROCK), cloud_colour)

out = os.path.abspath(os.path.join(HERE, "..", "blender", "LavaWorld_01.blend"))
for o in objects:
    o["tri_budget"] = 12000 if o.name.startswith("Land") else 5000
bpy.ops.wm.save_as_mainfile(filepath=out)
info, args = {}, sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for o in objects:
    me, c = o.data, o.matrix_world.translation
    me.calc_loop_triangles()
    info[o.name] = {"centre": [round(c.x, 3), round(c.z, 3), round(-c.y, 3)], "tris": len(me.loop_triangles), "size": [round(o.dimensions.x, 2), round(o.dimensions.z, 2), round(o.dimensions.y, 2)]}
    if args and args[0] != "none":          # (a play test's copy, before the models are uploaded)
        nums = " ".join(f"{v.co.x:.2f} {v.co.z:.2f} {-v.co.y:.2f}" for v in me.vertices)
        tris = " ".join(f"{t.vertices[0]} {t.vertices[1]} {t.vertices[2]}" for t in me.loop_triangles)
        where, cols = "", ""
        if me.uv_layers:
            d = me.uv_layers[0].data
            where = " ".join(f"{d[l].uv.x:.3f} {1 - d[l].uv.y:.4f}" for t in me.loop_triangles for l in t.loops)
        if me.color_attributes:
            cols = " ".join("%02x%02x%02x" % tuple(int(255 * x + 0.5) for x in p.color_srgb[:3]) for p in me.color_attributes[0].data)
        text = "|".join((nums, tris, where, cols))
        for i in range(0, len(text), 180000):      # (longer than a text value may be: in pieces)
            open(os.path.join(args[0], f"w_{o.name}_{i // 180000}.txt"), "w").write(text[i:i + 180000])
json.dump(info, open(os.path.join(HERE, "..", "blender", "LavaWorld_01.json"), "w"), indent=1)
print("INFO", json.dumps(info))
