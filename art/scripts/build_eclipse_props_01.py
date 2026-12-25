"""The scene pieces of the Last Eclipse set's moves: standing columns of black ink, the shroud that tears up round the lifter, the
night that comes down, the cut and the black blade. From References/Ryo Tachi (Ichigo) Study.md, second study (Mugetsu).

1 unit = 1 stud, Z up, front toward -Y. Each piece stands apart along X, zero on the floor (the blade: in the hand, its point
toward +Y). In the game they are flat black with thin violet edges (material Neon), scaled and turned by client Meet/EclipseMoves.

    blender -b --gpu-backend opengl --python art/scripts/build_eclipse_props_01.py
    blender -b art/blender/EclipseProps_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "EclipseProps_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "EclipseProps_01.png")

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("EclipseProps")
collection = build.coll
INK = ph.material("EclipseInk", (0.006, 0.006, 0.010), roughness=1.0)
RIM = ph.material("EclipseRim", (0.085, 0.05, 0.80), roughness=1.0)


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


rng = random.Random(77)
TAU = 2 * math.pi


def ribbon(bm, points, widths, flat, facing, sides=8):
    """A smooth solid tongue along `points`: `widths` its half width at each, `flat` its thickness as a share, its flat side to `facing(p)`."""
    rows, edges, n = [], [], len(points)
    for k, p in enumerate(points):
        along = (points[min(k + 1, n - 1)] - points[max(k - 1, 0)]).normalized()
        out = facing(p)
        out = (out - along * out.dot(along)).normalized()
        side = along.cross(out)
        w = max(widths[k], 0.012)
        rows.append([p + side * w * math.cos(a) + out * w * flat * math.sin(a) for a in (TAU * j / sides for j in range(sides))])
        edges.append((p + side * w, out, side, w))
    grid(bm, rows)
    return edges


def rim(bm, edges, first, last, thick):
    """A thin bright line on one edge of a tongue."""
    path = edges[first:last]
    rows = []
    for k, (p, out, side, w) in enumerate(path):
        t = k / (len(path) - 1)
        r = thick * math.sin(math.pi * min(1, 0.08 + 0.92 * t)) ** 0.6 + 0.004
        along = (path[min(k + 1, len(path) - 1)][0] - path[max(k - 1, 0)][0]).normalized()  # (square to its own way, not the tongue's)
        out = (out - along * out.dot(along)).normalized()
        side = along.cross(out)
        rows.append([p + side * r * math.cos(a) * 1.1 + out * r * 1.2 * math.sin(a) for a in (TAU * j / 3 for j in range(3))])
    grid(bm, rows)


def flat_out(x0):
    return lambda p: Vector((p.x - x0, p.y, 0.001)).normalized() if abs(p.x - x0) + abs(p.y) > 1e-3 else Vector((1, 0, 0))


# ---------------------------------------------------------------- two standing columns: a body of black flame, tongue over tongue,
# every tip pointing up (strands that wound and spread looked like bare trees)
def column(x0, seed, tall):
    r = random.Random(seed)
    strands = []
    # (how many, how far out, how high from and to, half width, steps, rim)
    for count, out, low, high, half, steps, line in ((4, 0.30, 0.74, 1.0, 0.60, 22, 0.030), (6, 0.62, 0.46, 0.72, 0.62, 18, 0.032), (7, 0.86, 0.20, 0.42, 0.58, 13, 0.034)):
        for i in range(count):
            a0 = TAU * (i + r.uniform(-0.2, 0.2)) / count + out * 3
            share = low + (high - low) * ((i * 2 % count) / (count - 1)) * r.uniform(0.9, 1.0) if count > 1 else high
            top, twist, ph_ = tall * share, r.uniform(0.5, 0.8), r.uniform(0, TAU)
            curl, off = r.choice((-1, 1)) * r.uniform(0.35, 0.75), r.uniform(0.12, 0.34)
            points, widths = [], []
            for k in range(steps + 1):
                t = k / steps
                loose = max(0.0, (t - 0.50) / 0.50) ** 1.6                      # (from half way up the tongue is on its own)
                a = a0 + twist * t + 0.20 * math.sin(t * 7.0 + ph_) + curl * loose
                far = out * (0.84 + 0.34 * math.sin(math.pi * min(1.0, t * 1.15)) - 0.30 * t) + off * math.sin(loose * 2.2)
                points.append(Vector((x0 + far * math.cos(a), far * math.sin(a), top * t - 0.1)))
                widths.append(half * (0.74 + 0.42 * math.sin(math.pi * t ** 0.65)) * (1 - t ** 1.5) ** 0.9 * (1 + 0.14 * math.sin(t * 11 + ph_)) + 0.008)
            strands.append((points, widths, 0.20, 6, line))
    return strands


def ink_of(strands, x0):
    def make(bm):
        for points, widths, flat, sides, _ in strands:
            ribbon(bm, points, widths, flat, flat_out(x0), sides)
    return make


def rims_of(strands, x0, every=1, both=False):
    def make(bm):
        spare = bmesh.new()
        for i, (points, widths, flat, sides, thick) in enumerate(strands):
            edges = ribbon(spare, points, widths, flat, flat_out(x0), sides)
            if i % every == 0 and thick > 0:
                rim(bm, edges, 2, len(edges) - 1, thick)
                if both:                                         # (the other edge too: the line runs up, over the tip and down)
                    rim(bm, [(p - side * w * 2, out, -side, w) for p, out, side, w in edges], 5, len(edges) - 1, thick * 0.8)
        spare.free()
    return make


for name, x0, seed, tall in (("InkOne", 0.0, 5, 12.0), ("InkTwo", 8.0, 23, 10.0)):
    strands = column(x0, seed, tall)
    build.piece(name + "_Ink", INK, ink_of(strands, x0))
    build.piece(name + "_Rim", RIM, rims_of(strands, x0, both=True))

# ---------------------------------------------------------------- the shroud: broad tongues all round, closing over the head
SX = 18.0


def shroud():
    r = random.Random(9)
    strands = []
    for ring in range(2):
        for i in range(9):
            a0 = TAU * (i + 0.5 * ring) / 9
            high = r.uniform(8.6, 10.2) if ring == 0 else r.uniform(7.4, 8.6)
            points, widths, steps = [], [], 16
            for k in range(steps + 1):
                t = k / steps
                a = a0 + 0.75 * t
                far = (2.25 - 0.16 * ring) * (1 + 0.28 * (1 - t) ** 5) * (1 - 0.80 * t ** 3.2) + 0.10 * math.sin(t * 8 + i)
                points.append(Vector((SX + far * math.cos(a), far * math.sin(a), high * (t - 0.06 * t ** 5) - 0.1)))
                widths.append(1.28 * (1 - t ** 2.4) * (1 - 0.18 * t) + 0.01)
            strands.append((points, widths, 0.10, 8 if ring == 0 else 7, 0.034 if ring == 0 else 0.0))
    return strands


SHROUD = shroud()
build.piece("InkShroud_Ink", INK, ink_of(SHROUD, SX))
build.piece("InkShroud_Rim", RIM, rims_of(SHROUD[:9], SX))

# ---------------------------------------------------------------- the night: a dome with a torn hem, 10 round and 8.2 high
DX = 36.0
AROUND = 60


def hem(c):
    big = 0.5 + 0.5 * math.sin(c * TAU / AROUND * 9 + 0.8 * math.sin(c * 0.7))
    return 0.15 + 1.5 * big ** 1.6 * (0.6 + 0.4 * math.sin(c * 1.9))


def dome_point(v, c, r):
    a = TAU * c / AROUND
    z = 8.2 * math.cos(v * math.pi / 2)
    if v > 0.99:
        z = -hem(c)
    return Vector((DX + r * math.sin(v * math.pi / 2) ** 0.75 * math.cos(a), r * math.sin(v * math.pi / 2) ** 0.75 * math.sin(a), z + (r - 10) * math.cos(v * math.pi / 2)))


def dome(bm):
    rows = [[dome_point(v, c, 10.0) for c in range(AROUND)] for v in (0.04, 0.15, 0.3, 0.45, 0.6, 0.75, 0.88, 0.96, 1.0)]
    inner = [[dome_point(v, c, 9.85) for c in range(AROUND)] for v in (1.0, 0.96, 0.88, 0.75, 0.6, 0.45, 0.3, 0.15, 0.04)]
    grid(bm, rows + inner)


def dome_rim(bm):
    path = [dome_point(1.0, c, 9.92) for c in range(AROUND)]
    rows = []
    for c, p in enumerate(path):
        along = (path[(c + 1) % AROUND] - path[c - 1]).normalized()
        out = Vector((p.x - DX, p.y, 0)).normalized()
        up = along.cross(out).normalized()
        rows.append([p + (out * math.cos(a) + up * math.sin(a)) * 0.10 for a in (TAU * j / 5 for j in range(5))])
    made = [[bm.verts.new(q) for q in row] for row in rows]
    faces = [bm.faces.new((a[j], a[(j + 1) % 5], b[(j + 1) % 5], b[j])) for a, b in zip(made, made[1:] + made[:1]) for j in range(5)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


build.piece("NightDome_Ink", INK, dome)
build.piece("NightDome_Rim", RIM, dome_rim)

# ---------------------------------------------------------------- the cut: a crescent leaving forward (-Y), 1 round, standing a little aslant
CX = 52.0
UPWARD = Vector((0.40, 0, 0.917))


def crescent_point(a, r):
    return Vector((CX, 0, 0)) + UPWARD * math.sin(a) * r * 1.15 + Vector((0, -math.cos(a) * r, 0))


def crescent(bm):
    rows = []
    across = UPWARD.cross(Vector((0, 1, 0))).normalized()
    for k in range(33):
        a = math.radians(-88 + 176 * k / 32)
        deep = 0.34 * math.cos(a * 0.98) ** 0.8 * (1 + 0.10 * math.sin(k * 1.7)) + 0.006
        o, i, m = crescent_point(a, 1.0), crescent_point(a * (1 - 0.05), 1.0 - deep), crescent_point(a, 1.0 - deep * 0.45)
        th = 0.05 * math.cos(a * 0.98) + 0.003
        rows.append([o, m + across * th, i, m - across * th])
    grid(bm, rows)


def crescent_rim(bm):
    rows = []
    across = UPWARD.cross(Vector((0, 1, 0))).normalized()
    for k in range(33):
        a = math.radians(-86 + 172 * k / 32)
        p, r = crescent_point(a, 1.004), 0.022 * math.cos(a * 0.98) ** 0.6 + 0.002
        out = (p - Vector((CX, 0, 0))).normalized()
        rows.append([p + (out * math.cos(b) + across * math.sin(b)) * r for b in (TAU * j / 5 for j in range(5))])
    grid(bm, rows)


build.piece("NightCut_Ink", INK, crescent, smooth=False)
build.piece("NightCut_Rim", RIM, crescent_rim)

# ---------------------------------------------------------------- the blade: out of the closed hand (zero), its point 5 studs along +Y
BX = 58.0


def spine(t):
    return Vector((BX, -0.42 + 5.42 * t, 0.42 * t * t))


def blade_half(t, side):
    base = 0.13 + 0.30 * math.sin(min(1, t * 1.12 + 0.02) * math.pi * 0.60)
    lick = (0.030 * math.sin(t * 31 + (0 if side > 0 else 2)) + 0.035 * abs(math.sin(t * 13 + side))) * math.sin(math.pi * t)
    return (base + lick) * (1 - t ** 4.5) + 0.004


def blade(bm):
    rows = []
    for k in range(37):
        t = k / 36
        p = spine(t)
        up, low, th = blade_half(t, 1), blade_half(t, -1), 0.075 * (1 - t ** 3) + 0.004
        rows.append([p + Vector((0, 0, up)), p + Vector((th, 0, 0.1 * up)), p - Vector((0, 0, low)), p + Vector((-th, 0, 0.1 * up))])
    grid(bm, rows)


def blade_rim(bm):
    for side in (1, -1):
        rows = []
        for k in range(3, 36):
            t = k / 36
            p, r = spine(t) + Vector((0, 0, side * blade_half(t, side))), (0.026 if side < 0 else 0.016) * (1 - t ** 4) + 0.003
            rows.append([p + Vector((math.cos(a) * r, 0, math.sin(a) * r)) for a in (TAU * j / 5 for j in range(5))])
        grid(bm, rows)


build.piece("ShadowBlade_Ink", INK, blade, smooth=False)
build.piece("ShadowBlade_Rim", RIM, blade_rim)

# ---------------------------------------------------------------- paint
def paint(name, colour_at):
    o = bpy.data.objects[name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*colour_at(o.matrix_basis @ v.co, v.normal), 1.0)


HOW = {"EclipseInk": lambda p, n: (0.006, 0.006, 0.010), "EclipseRim": lambda p, n: (0.085, 0.05, 0.80)}
for o in list(collection.objects):
    paint(o.name, HOW[o.data.materials[0].name])
for m in bpy.data.materials:
    if m.name.startswith("Ryo"):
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
scene.world = bpy.data.worlds.new("EclipsePreview")
scene.world.use_nodes = True
background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.62, 0.66, 0.74, 1)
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
for name, eye, at, wide in (("_columns", (4, -60, 9), (4, 0, 5.5), 20), ("_shroud", (18, -60, 14), (18, 0, 4.4), 16), ("_dome", (36, -60, 22), (36, 0, 3), 30), ("_blade", (70, -12, 7), (56.5, 1.6, 0.4), 11)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", name + ".png"))
    bpy.ops.render.render(write_still=True)
