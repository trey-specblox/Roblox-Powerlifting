"""The LAST FERRY set's props (our own character Halden Reed, References/Last Ferry Set Design.md): the bound oar, the oar
with its river-glass blade, the otter half mask, the brass lantern, the ferry token.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X, its handle or fixing point over its own spot.

    blender -b --gpu-backend opengl --python art/scripts/build_ferry_props_01.py
    blender -b art/blender/FerryProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "FerryProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "FerryProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("FerryProps")
collection = build.coll

TIMBER = ph.material("FerryTimber", (0.105, 0.062, 0.036), roughness=0.55)
ROPE = ph.material("FerryRope", (0.20, 0.125, 0.06), roughness=0.9)
SAIL = ph.material("FerrySail", (0.74, 0.67, 0.50), roughness=0.95)
GLASS = ph.material("FerryRiverGlass", (0.22, 0.56, 0.43), roughness=0.12)
PALE = ph.material("FerryPaleWood", (0.62, 0.45, 0.28), roughness=0.7)
MARK = ph.material("FerryMaskMarks", (0.07, 0.20, 0.17), roughness=0.7)
BRASS = ph.material("FerryBrass", (0.50, 0.31, 0.09), metallic=0.9, roughness=0.35)
LIGHT = ph.material("FerryLanternLight", (1.0, 0.55, 0.16), emission=(1.0, 0.5, 0.12))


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
    # (Roblox draws one side only: every closed skin faces outward, whichever way its rows run)
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def ring(centre, rx, ry, count, squash=1.0):
    """Points round an upright shape at `centre`; squash < 1 makes the edges sharper (a blade)."""
    out = []
    for k in range(count):
        a = 2 * math.pi * k / count
        c, s = math.cos(a), math.sin(a)
        out.append(Vector(centre) + Vector((rx * c, ry * s * (abs(s) ** (1 - squash) if s else 1), 0)))
    return out


def blade_half(t):
    """Half the width of the oar's blade, t from its neck (0) to its tip (1): a long leaf, fullest low down."""
    return 0.10 + 0.40 * math.sin(math.pi * min(1.0, t * 0.92 + 0.04)) ** 0.8 * (0.72 + 0.38 * t)


# ---------------------------------------------------------------- the oar: grip at the top, blade at the bottom, 8.4 tall
NECK, FOOT, TOP = 3.5, 0.0, 8.4


def shaft(x):
    def make(bm):
        outline = [(NECK - 0.10, 0.060), (NECK + 0.2, 0.115), (5.0, 0.120), (6.9, 0.108), (7.3, 0.098), (7.42, 0.135),
                   (7.62, 0.150), (8.18, 0.140), (8.34, 0.110), (TOP, 0.045)]
        grid(bm, [ring((x, 0, z), r, r, 14) for z, r in outline])
    return make


def coils(x, low, high, radius, tube):
    """Rope wound round an upright: one long strand."""
    def make(bm):
        turns = max(2, round((high - low) / (tube * 1.9)))
        steps, sides = turns * 14, 6
        rows = []
        for i in range(steps + 1):
            a = 2 * math.pi * turns * i / steps
            z = low + (high - low) * i / steps
            out = Vector((math.cos(a), math.sin(a), 0))
            centre = Vector((x, 0, z)) + out * radius
            rows.append([centre + out * tube * math.cos(b) + Vector((0, 0, 1)) * tube * math.sin(b)
                         for b in (2 * math.pi * k / sides for k in range(sides))])
        grid(bm, rows)
    return make


def leaf(x, grow=0.0, thick=0.075):
    def make(bm):
        rows = []
        for i in range(25):
            t = i / 24
            z = NECK - (NECK - FOOT) * t
            wide = max(0.02, blade_half(t) * (1 if t < 0.93 else math.sqrt(max(0.0, 1 - ((t - 0.93) / 0.075) ** 2))))
            rows.append(ring((x, 0, z), wide + grow, thick * (1 - 0.55 * t) + grow, 16, 0.8))
        grid(bm, rows)
    return make


def strips(x):
    """Sailcloth wound round the blade: slanting turns, each lying over the one below, no two quite the same."""
    def make(bm):
        rng = random.Random(7)
        turns, sides = 11, 20
        for n in range(turns):
            mid = 0.30 + (NECK - 0.12 - 0.30) * n / (turns - 1)
            tall, slope = 0.40 + rng.uniform(-0.03, 0.04), rng.uniform(0.10, 0.20) * (1 if n % 2 else -1)
            rows = []
            for up, out in ((-0.5, 0.050), (-0.46, 0.085), (0.0, 0.070), (0.46, 0.045), (0.5, 0.015)):
                row = []
                for k in range(sides):
                    a = 2 * math.pi * k / sides
                    z = mid + tall * up + slope * math.cos(a)
                    t = min(1.0, max(0.0, (NECK - z) / (NECK - FOOT)))
                    wide = max(0.16, blade_half(t) * (1 if t < 0.93 else 0.8))
                    row.append(Vector((x + (wide + out) * math.cos(a), (0.10 + out) * math.sin(a), z)))
                rows.append(row)
            grid(bm, rows)
    return make


def tail(x):
    """The loose end of the cloth, hanging from the neck."""
    def make(bm):
        rows = []
        for i in range(9):
            t = i / 8
            at = Vector((x + 0.17 + 0.16 * t + 0.05 * math.sin(t * 6), -0.10 - 0.07 * math.sin(t * 4), NECK + 0.05 - 1.15 * t))
            w, d = 0.105 - 0.02 * t, 0.016
            rows.append([at + Vector(p) for p in ((-w, -d, 0), (w, -d, 0), (w, d, 0), (-w, d, 0))][::1])
        grid(bm, rows)
    return make


for x, bound in ((-3.0, True), (-1.2, False)):
    name = "BoundOar" if bound else "GlassOar"
    build.piece(name + "_Shaft", TIMBER, shaft(x))
    build.piece(name + "_GripRope", ROPE, coils(x, 6.2, 6.95, 0.135, 0.040))
    build.piece(name + "_NeckRope", ROPE, coils(x, NECK - 0.16, NECK + 0.30, 0.165, 0.050))
    if bound:
        build.piece(name + "_Cloth", SAIL, strips(x))
        build.piece(name + "_Tail", SAIL, tail(x))
    else:
        build.piece(name + "_Blade", GLASS, leaf(x))


# ---------------------------------------------------------------- the otter half mask: broad low head, puffed cheeks, small ears
MX = 0.9
EYE_U, EYE_V, EYE_W, EYE_H = 0.40, 0.06, 0.155, 0.125


def bump(u, v, cu, cv, su, sv):
    return math.exp(-((u - cu) / su) ** 2 - ((v - cv) / sv) ** 2)


def mask_point(x, u, v):
    """The carved face: u across (-1..1), v up (-1..1). Returns the outside point and the way out of the head."""
    a = u * 1.32
    top, low = 0.52 - 0.30 * u * u, -0.50 + 0.26 * abs(u) ** 1.7
    z = low + (top - low) * (v + 1) / 2
    lean = 0.16 * max(0.0, v) ** 2  # the brow rolls back over the head
    out = Vector((math.sin(a), -math.cos(a), 0.30 * max(0.0, v))).normalized()
    side = abs(u)
    raise_ = (0.150 * bump(side, v, 0.13, -0.62, 0.15, 0.26)        # the two cheeks either side of the nose
              + 0.105 * bump(side, v, 0.0, -0.42, 0.20, 0.36)       # the bridge down to the nose
              - 0.030 * bump(side, v, 0.0, -0.80, 0.035, 0.24)      # the groove between the cheeks
              + 0.050 * bump(side, v, 0.40, 0.34, 0.26, 0.12)       # brows
              - 0.045 * bump(side, v, EYE_U, EYE_V, 0.24, 0.22)     # eye hollows
              + 0.030 * bump(side, v, 0.74, -0.30, 0.18, 0.30))     # cheekbones
    p = Vector((x + 0.68 * math.sin(a), -0.60 * math.cos(a) + lean, 1.0 + z)) + out * raise_
    return p, out


def eye_reach(u, v):
    """Under 1 inside the eye hole: an almond, its outer corner a little higher."""
    du, dv = (abs(u) - EYE_U) / EYE_W, (v - EYE_V - 0.22 * (abs(u) - EYE_U)) / EYE_H
    return math.sqrt(du * du + (dv * (1 + 0.55 * du * du)) ** 2)


eye_ring = []  # the points round the eye holes, for the paint


def mask_shell(x):
    def make(bm):
        nu, nv = 44, 24
        at = {(i, j): (-1 + 2 * i / nu, -1 + 2 * j / nv) for i in range(nu + 1) for j in range(nv + 1)}
        gone = {(i, j) for i in range(nu) for j in range(nv)
                if eye_reach(sum(at[i + a, j + b][0] for a in (0, 1) for b in (0, 1)) / 4,
                             sum(at[i + a, j + b][1] for a in (0, 1) for b in (0, 1)) / 4) < 1}
        # The points round a hole move onto the almond itself, so its edge is a clean line and not a stair.
        for i, j in list(at):
            near = [(i + a, j + b) in gone for a in (-1, 0) for b in (-1, 0)]
            if any(near) and not all(near):
                u, v = at[i, j]
                side = 1 if u > 0 else -1
                for _ in range(12):
                    r = eye_reach(u, v)
                    u = side * (EYE_U + (abs(u) - EYE_U) / r)
                    v = EYE_V + (v - EYE_V) / r
                at[i, j] = (u, v)
                eye_ring.append(mask_point(x, u, v)[0])
        front, back = {}, {}
        for key, (u, v) in at.items():
            point, out = mask_point(x, u, v)
            front[key], back[key] = bm.verts.new(point), bm.verts.new(point - out * 0.060)
        solid = {(i, j) for i in range(nu) for j in range(nv)} - gone
        faces = []
        for i, j in solid:
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            faces.append(bm.faces.new([front[k] for k in q]))
            faces.append(bm.faces.new([back[k] for k in reversed(q)]))
            for n, step in enumerate(((0, -1), (1, 0), (0, 1), (-1, 0))):
                if (i + step[0], j + step[1]) not in solid:
                    k0, k1 = q[n], q[(n + 1) % 4]
                    faces.append(bm.faces.new((front[k1], front[k0], back[k0], back[k1])))
        for v in [v for v in bm.verts if not v.link_faces]:
            bm.verts.remove(v)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return make


def ears(x):
    """Small round ears set low on the sides, each with a hollow in front."""
    def make(bm):
        for side in (-1, 1):
            centre = Vector((x + side * 0.585, -0.13, 1.285))
            rows = []
            for r, d in ((0.02, 0.012), (0.055, -0.004), (0.085, -0.040), (0.112, -0.052), (0.130, -0.030), (0.128, 0.020), (0.095, 0.060)):
                rows.append([centre + Vector((r * math.cos(t), d, r * 0.95 * math.sin(t))) for t in (2 * math.pi * k / 16 for k in range(16))])
            grid(bm, rows)
    return make


def nose(x):
    def make(bm):
        tip = mask_point(x, 0.0, -0.44)[0]
        rows = []
        for r, d in ((0.045, -0.085), (0.095, -0.066), (0.118, -0.030), (0.112, 0.02), (0.08, 0.06)):
            rows.append([tip + Vector((r * 1.12 * math.cos(t), d, r * (0.74 if math.sin(t) > 0 else 0.92 - 0.25 * abs(math.cos(t))) * math.sin(t)))
                         for t in (2 * math.pi * k / 18 for k in range(18))])
        grid(bm, rows)
    return make


def whiskers(x):
    """Three inlaid lines a side, following the cheek."""
    def make(bm):
        for side in (-1, 1):
            for n in range(3):
                rows = []
                for k in range(8):
                    t = k / 7
                    u, v = side * (0.21 + 0.30 * t), -0.52 - 0.13 * n + (0.16 - 0.05 * n) * t * t
                    point, out = mask_point(x, u, v)
                    w = 0.013 * (1 - 0.75 * t)
                    rows.append([point + out * 0.010 + Vector((0, 0, w)), point + out * 0.017, point + out * 0.010 - Vector((0, 0, w)),
                                 point - out * 0.012])
                grid(bm, rows)
    return make


build.piece("OtterMask_Shell", PALE, mask_shell(MX))
build.piece("OtterMask_Ears", PALE, ears(MX))
build.piece("OtterMask_Nose", MARK, nose(MX))
build.piece("OtterMask_Whiskers", MARK, whiskers(MX))


# ---------------------------------------------------------------- the lantern, 1.5 tall, hanging point at the top
LX = 2.7


def lantern_frame(bm):
    for z, r, h in ((0.06, 0.36, 0.12), (0.17, 0.29, 0.10), (0.98, 0.29, 0.08), (1.06, 0.34, 0.08)):
        ph.cylinder(bm, Vector((LX, 0, z)), r, h, "Z", 20)
    ph.cylinder(bm, Vector((LX, 0, 1.19)), 0.30, 0.18, "Z", 20, 0.10)
    ph.sphere(bm, Vector((LX, 0, 1.31)), 0.085, (1, 1, 1), 12, 8)
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        ph.cylinder(bm, Vector((LX + 0.265 * math.cos(a), 0.265 * math.sin(a), 0.58)), 0.026, 0.78, "Z", 8)
    ph.torus(bm, Vector((LX, 0, 0.58)), 0.268, 0.020, "XY", 24, 6)


def lantern_light(bm):
    grid(bm, [ring((LX, 0, z), r, r, 16) for z, r in ((0.23, 0.13), (0.34, 0.20), (0.58, 0.225), (0.82, 0.19), (0.93, 0.12))])


build.piece("Lantern_Frame", BRASS, lantern_frame)
build.piece("Lantern_Handle", BRASS, lambda bm: ph.torus(bm, Vector((LX, 0, 1.36)), 0.15, 0.024, "XZ", 24, 8))
build.piece("Lantern_Light", LIGHT, lantern_light)


# ---------------------------------------------------------------- the ferry token: a boat and two waves on a round tag
TX, TZ = 4.2, 0.55


def token_disc(bm):
    ph.cylinder(bm, Vector((TX, 0, TZ)), 0.40, 0.07, "Y", 32)
    ph.torus(bm, Vector((TX, -0.035, TZ)), 0.375, 0.035, "XZ", 32, 8)
    ph.torus(bm, Vector((TX, 0, TZ + 0.47)), 0.085, 0.026, "XZ", 18, 8)


def token_marks(bm):
    y = -0.055
    hull = [(-0.21, 0.05), (0.21, 0.05), (0.13, -0.06), (-0.13, -0.06)]
    rows = [[Vector((TX + px, y + d, TZ + pz)) for px, pz in hull] for d in (-0.022, 0.030)]
    grid(bm, rows)
    ph.box(bm, Vector((TX, y, TZ + 0.14)), Vector((0.030, 0.045, 0.18)))
    for n, half in ((0, 0.24), (1, 0.17)):
        for k in range(6):
            t0, t1 = k / 6, (k + 1) / 6
            wave = lambda t: Vector((TX - half + 2 * half * t, y, TZ - 0.13 - 0.085 * n + 0.018 * math.sin(t * 4 * math.pi)))
            a, b = wave(t0), wave(t1)
            ph.box(bm, (a + b) / 2, Vector(((b - a).length * 1.12, 0.040, 0.026)),
                   Matrix.Rotation(-math.atan2(b.z - a.z, b.x - a.x), 4, "Y"))


build.piece("FerryToken_Disc", BRASS, token_disc)
build.piece("FerryToken_Marks", MARK, token_marks)

# ---------------------------------------------------------------- paint: grain, wear and shade on every point
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def wander(p, scale, seed=0.0):
    """Soft noise, 0..1."""
    return 0.5 + 0.5 * noise.noise(Vector(p) * scale + Vector((seed, seed * 1.7, -seed)))


def paint(name, colour_at):
    o = bpy.data.objects[name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*colour_at(o.matrix_basis @ v.co, v.normal), 1.0)


def timber(p, n):
    grain = wander((p.x * 9, p.y * 9, p.z * 0.9), 1.0, 3)
    worn = 1 if 5.0 < p.z < 6.1 or p.z > 7.5 else 0.35  # where the hands go
    return mix(mix((0.030, 0.019, 0.012), (0.115, 0.066, 0.036), grain), (0.26, 0.17, 0.10), worn * wander(p, 3.1, 8) ** 3)


def rope(p, n):
    return mix((0.050, 0.030, 0.015), (0.26, 0.17, 0.085), 0.25 + 0.55 * wander(p, 14, 5) + 0.25 * n.z)


def cloth(p, n):
    damp = max(0.0, 1 - p.z / 1.5)
    return mix(mix((0.33, 0.265, 0.165), (0.60, 0.505, 0.345), wander((p.x, p.y, p.z * 3), 2.6, 2)), (0.16, 0.135, 0.085),
               0.55 * damp + 0.35 * max(0.0, -n.z))


def glass(p, n):
    t = p.z / 3.5
    vein = 1 - min(1.0, abs(wander((p.x * 2.2, 0, p.z * 0.8), 1.6, 4) - 0.5) * 7)
    return mix(mix((0.055, 0.25, 0.17), (0.24, 0.60, 0.46), 1 - t), (0.62, 0.90, 0.74), 0.55 * vein + 0.5 * max(0.0, abs(p.x + 1.2) - 0.36) / 0.12)


def carved(p, n):
    x, z = p.x - MX, p.z - 1.0
    grain = wander((p.x * 1.2, p.y * 1.2, p.z * 11), 1.5, 6)
    # (an otter's coat: dark brown all over, cream round the muzzle. All pale, as it first
    # was, it was lost against light skin.)
    coat = mix((0.115, 0.050, 0.022), (0.235, 0.112, 0.050), grain)
    cream = mix((0.60, 0.44, 0.25), (0.80, 0.64, 0.42), 0.3 + 0.7 * grain)
    muzzle = 1.12 - math.hypot(x / 0.40, (z + 0.36) / 0.30)
    colour = mix(coat, cream, muzzle / 0.16)
    near = min((p - q).length for q in eye_ring)
    return mix((0.045, 0.026, 0.016), colour, (near - 0.012) / 0.05)


def ear_wood(p, n):
    return mix((0.075, 0.034, 0.016), (0.200, 0.095, 0.042), wander(p, 6, 9))


def mark(p, n):
    return mix((0.018, 0.075, 0.062), (0.045, 0.155, 0.125), 0.5 + 0.5 * n.z)


def brass(p, n):
    return mix(mix((0.20, 0.115, 0.032), (0.52, 0.33, 0.10), 0.35 + 0.4 * wander(p, 5, 7) + 0.3 * n.z), (0.05, 0.095, 0.07), 0.6 * wander(p, 3.3, 1) ** 4)


for oar in ("BoundOar", "GlassOar"):
    paint(oar + "_Shaft", timber)
    paint(oar + "_GripRope", rope)
    paint(oar + "_NeckRope", rope)
paint("BoundOar_Cloth", cloth)
paint("BoundOar_Tail", cloth)
paint("GlassOar_Blade", glass)
paint("OtterMask_Shell", carved)
bpy.data.objects["OtterMask_Shell"].data.set_sharp_from_angle(angle=math.radians(75))
paint("OtterMask_Ears", ear_wood)
paint("OtterMask_Nose", mark)
paint("OtterMask_Whiskers", mark)
paint("Lantern_Frame", brass)
paint("Lantern_Handle", brass)
paint("Lantern_Light", lambda p, n: mix((1.0, 0.42, 0.07), (1.0, 0.80, 0.42), 1 - abs(p.z - 0.55) / 0.36))
paint("FerryToken_Disc", brass)
paint("FerryToken_Marks", mark)
# (the preview shows the paint, as Roblox will)
for m in bpy.data.materials:
    if m.name.startswith("Ferry"):
        nodes = m.node_tree.nodes
        bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
        reader = nodes.new("ShaderNodeAttribute")
        reader.attribute_name = "Paint"
        m.node_tree.links.new(reader.outputs["Color"], bsdf.inputs["Base Color"])

# ---------------------------------------------------------------- save, then a picture of the front and of the back
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in collection.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("FerryPreview")
scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.30, 0.34, 0.42, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1400, 1100
for name, eye, at, wide in (("", (0.6, -20, 5.4), (0.6, 0, 4.1), 11.2), ("_small", (0.2, -12, 3.4), (2.45, 0, 0.85), 4.9), ("_mask", (0.0, -6, 1.7), (0.9, 0, 1.0), 1.9),
                            ("_back", (0.6, 20, 5.4), (0.6, 0, 4.1), 11.2)):
    camera.location = eye
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW).replace(".png", name + ".png")
    bpy.ops.render.render(write_still=True)
print("SAVED", os.path.abspath(OUT))
