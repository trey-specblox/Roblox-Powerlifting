"""Brunhild's hair and crown (picture art/ui/women/brunhild_outfits_03.png): honey-blonde hair parted in the middle with a braid all the
way round, long waves down the back and over her right shoulder (put away during a lift), and a gold crown with rubies.

1 unit = 1 stud, Z up, front toward -Y. Each prop stands apart along X; zero = the middle of a head 1.35 tall.

    blender -b --gpu-backend opengl --python art/scripts/build_queen_hair_01.py
    blender -b art/blender/QueenHair_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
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

OUT = os.path.join(HERE, "..", "blender", "QueenHair_01.blend")
GLB = os.path.join(HERE, "..", "exports", "QueenHair_01.glb")
PREVIEW = os.path.join(HERE, "..", "previews", "QueenHair_01.png")
AT = {"QueenBraid": 0.0, "QueenLocks": 5.0, "QueenCrown": 10.0}

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("QueenHair")
collection = build.coll
M = {n: ph.material("Queen" + n, c, roughness=r) for n, c, r in (("Hair", (0.80, 0.52, 0.24), 0.5), ("Gold", (0.95, 0.65, 0.16), 0.3), ("Ruby", (0.62, 0.01, 0.05), 0.15))}
rng = random.Random(77)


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



def skull(a, z, r=0.735):
    """On the hair over the head: `a` radians round from the face (positive = her left, +x), at height z."""
    q = r * math.sqrt(max(0.02, 1 - ((z - 0.03) / 0.775) ** 2))
    return Vector((q * math.sin(a), -q * math.cos(a) * 1.02 + 0.02, z))


# ================================================================ THE HAIR ON THE HEAD: combed back from a middle parting, a braid all the way round
def braid(bm):
    rows = []
    for i in range(1, 10):                                           # the smooth part, its strands combed in
        t = i / 9
        row = []
        for k in range(48):
            a = 2 * math.pi * k / 48
            f = max(0.0, math.cos(a)) ** 0.8                          # (1 = the face)
            tt = t * math.radians(130 - 72 * f)
            groove = 1 + 0.016 * math.sin(a * 12) * math.sin(math.pi * min(1, t * 1.05)) ** 0.6
            part = 1 - 0.05 * math.exp(-(math.sin(a) * math.sin(tt) / 0.05) ** 2) * (1 if math.cos(a) > -0.3 else 0)
            r = 0.735 * groove * part
            row.append(Vector((r * math.sin(tt) * math.sin(a), -(r + 0.06 * max(0.0, -math.cos(a))) * math.sin(tt) * math.cos(a), 0.03 + 0.755 * groove * part * math.cos(tt))))
        rows.append(row)
    grid(bm, list(reversed(rows)))
    for s in (-1, 1):                                                # swept from the parting over the temples and behind the ears
        for z0, y0, low, fat in ((0.70, -0.28, 0.10, 0.17), (0.74, -0.16, 0.24, 0.17), (0.62, -0.44, -0.06, 0.13)):
            pts = [Vector((s * 0.05, y0, z0 + 0.04)), skull(s * 0.55, (z0 + low) / 2 + 0.24, 0.755), skull(s * 1.05, low + 0.20, 0.775), skull(s * 1.55, low + 0.02, 0.765), skull(s * 2.0, low - 0.10, 0.745)]
            tube(bm, smooth(pts, 5), lambda t, fat=fat: fat * (0.40 + 0.60 * math.sin(math.pi * min(1, 0.12 + t * 0.82))), 7, 0.42)
        # one soft curl in front of each ear
        curl = [skull(s * 0.92, 0.44, 0.76) + Vector((0, -0.02, 0)), Vector((s * 0.68, -0.40, 0.18)), Vector((s * 0.76, -0.46, -0.10)), Vector((s * 0.66, -0.50, -0.36)), Vector((s * 0.76, -0.50, -0.58)), Vector((s * 0.70, -0.54, -0.74))]
        tube(bm, smooth(curl, 5), lambda t: 0.085 * (1 - t ** 2.6) * (0.6 + 0.5 * math.sin(math.pi * min(1, t * 1.2 + 0.05))) + 0.006, 6, 0.6)
    n, turns = 90, 9
    for strand in range(3):
        rows = []
        for k in range(n):
            a = 2 * math.pi * k / n
            q = 2 * math.pi * strand / 3 + a * turns / 1.0
            z = 0.38 + 0.145 * math.cos(a) - 0.02 + 0.100 * math.sin(q)
            c = skull(a, z, 0.775 + 0.040 * math.sin(2 * q))
            out = Vector((math.sin(a), -math.cos(a), 0.25)).normalized()
            c1 = skull(a + 0.02, 0.38 + 0.145 * math.cos(a + 0.02) - 0.02 + 0.100 * math.sin(q + 0.02 * turns), 0.775 + 0.040 * math.sin(2 * (q + 0.02 * turns)))
            along = (c1 - c).normalized()
            side = along.cross(out).normalized()
            up = side.cross(along).normalized()
            rows.append([c + side * 0.092 * math.cos(b) + up * 0.066 * math.sin(b) for b in (2 * math.pi * j / 5 for j in range(5))])
        made = [[bm.verts.new(p) for p in row] for row in rows]
        faces = [bm.faces.new((made[k][j], made[k][(j + 1) % 5], made[(k + 1) % n][(j + 1) % 5], made[(k + 1) % n][j])) for k in range(n) for j in range(5)]
        bmesh.ops.recalc_face_normals(bm, faces=faces)


build.piece("QueenBraid_Hair", M["Hair"], braid, smooth=True)
bpy.data.objects["QueenBraid_Hair"]["tri_budget"] = 9000            # (hair is a hero piece: one a player)


# ================================================================ THE LONG WAVES: down the back, and over her right shoulder in front
def locks(bm):
    at = Vector((AT["QueenLocks"], 0, 0))

    def wave(points, fat, amp, waves, phase, sides=5, steps=5):
        """A lock with a wave in it, growing toward its end, ending in a point."""
        fine = smooth([Vector(p) for p in points], steps)
        n, out = len(fine), []
        for k, p in enumerate(fine):
            t = k / (n - 1)
            along = (fine[min(k + 1, n - 1)] - fine[max(k - 1, 0)]).normalized()
            side = along.cross(Vector((0, 1, 0)))
            side = side.normalized() if side.length > 0.1 else Vector((1, 0, 0))
            q = phase + t * waves * 2 * math.pi
            out.append(at + p + side * amp * math.sin(q) * min(1, t * 2.2) + side.cross(along) * amp * 0.45 * math.cos(q) * min(1, t * 2.2))
        tube(bm, out, lambda t: fat * (1 - t ** 5) * (0.55 + 0.50 * math.sin(math.pi * min(1, t * 1.05 + 0.10))) + 0.006, sides, 0.62)
    # behind: a full under layer, then a looser one over it
    for layer, (count, spread, y, fat, long) in enumerate(((6, 0.58, 0.62, 0.175, 2.30), (8, 0.66, 0.80, 0.135, 2.10))):
        for k in range(count):
            x = (k / (count - 1) * 2 - 1)
            lean = -0.10                                             # (it falls a little to her right)
            z0 = 0.26 + 0.05 * layer
            a = math.pi - x * 1.15
            top = skull(a, z0, 0.70)
            drop = long * (1 - 0.13 * x * x) * rng.uniform(0.93, 1.05)
            wave([top, (x * 0.70 + lean * 0.3, y + 0.10 - 0.16 * x * x, -0.18), (x * spread + lean * 0.6, y + 0.16, -0.72), (x * spread * 0.95 + lean, y + 0.17, -0.72 - (drop - 0.9) * 0.55), (x * spread * 0.80 + lean * 1.6, y + 0.13, 0.18 - drop)],
                 fat, 0.115, 2.3 + rng.uniform(-0.15, 0.15), layer * 1.6 + k * 0.55)
    # in front: over her right shoulder (-x), three locks lying together
    for k, (dx, dy, fat, long) in enumerate(((0.0, 0.0, 0.185, 2.05), (0.18, -0.07, 0.150, 1.85), (-0.20, -0.02, 0.155, 1.80), (0.05, -0.15, 0.110, 1.60))):
        wave([skull(-1.75, 0.16, 0.70), (-0.74 + dx * 0.3, -0.18 + dy, -0.16), (-0.76 + dx, -0.62 + dy, -0.52), (-0.70 + dx, -0.82 + dy, -0.95), (-0.66 + dx * 0.8, -0.86 + dy, 0.10 - long)], fat, 0.120, 2.2, 0.9 + k * 0.8)


build.piece("QueenLocks_Hair", M["Hair"], locks, smooth=True)
bpy.data.objects["QueenLocks_Hair"]["tri_budget"] = 9000


# ================================================================ THE CROWN: a gold band, points rising to the middle of the front, rubies
CX, CR, CZ = AT["QueenCrown"], 0.605, 0.585


def ring(a, d=0.0, up=0.0):
    r = CR + d
    return Vector((CX + r * math.sin(a), -r * math.cos(a) * 1.02 + 0.02, CZ + 0.07 * math.cos(a) + up))


def closed(bm, rows, sides):
    n = len(rows)
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = [bm.faces.new((made[k][j], made[k][(j + 1) % sides], made[(k + 1) % n][(j + 1) % sides], made[(k + 1) % n][j])) for k in range(n) for j in range(sides)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


SPIRES = [(math.radians(d), h) for d, h in ((0, 0.40), (26, 0.29), (-26, 0.29), (50, 0.22), (-50, 0.22), (74, 0.16), (-74, 0.16), (98, 0.11), (-98, 0.11))]


def crown(bm):
    shape = [(0.034, -0.050), (0.046, -0.030), (0.030, -0.012), (0.030, 0.034), (0.046, 0.050), (0.030, 0.066), (-0.012, 0.060), (-0.012, -0.046)]
    closed(bm, [[ring(2 * math.pi * k / 40, d, u) for d, u in shape] for k in range(40)], len(shape))
    for a, h in SPIRES:
        def leaf(turn, high, wide):                                   # a flat pointed leaf standing on the band, thicker in its middle
            rows = []
            for i in range(6):
                t = i / 5
                w = wide * math.sin(math.pi * min(1, 0.10 + t * 0.90)) ** 0.8 + 0.004
                mid = ring(a + turn * t ** 1.3, 0.010 - 0.03 * t, 0.05 + high * t)
                sx = Vector((math.cos(a), math.sin(a), 0))
                o = Vector((math.sin(a), -math.cos(a), 0))
                rows.append([mid + sx * w * math.cos(b) + o * 0.024 * (1 - 0.5 * t) * math.sin(b) for b in (2 * math.pi * j / 4 for j in range(4))])
            grid(bm, rows)
        leaf(0.0, h, 0.040 + 0.07 * h)
        leaf(0.16, h * 0.62, 0.032)
        leaf(-0.16, h * 0.62, 0.032)
        ph.sphere(bm, ring(a, -0.02, 0.05 + h + 0.018), 0.026, (1, 1, 1), 6, 4)
    ends = sorted(SPIRES)
    for (a, h), (b, g) in zip(ends, ends[1:]):                        # a garland hanging between the points
        pts = [ring(a + (b - a) * i / 6, 0.018, 0.05 + (h * 0.55) * (1 - i / 6) + (g * 0.55) * i / 6 - 0.34 * min(h, g) * math.sin(math.pi * i / 6)) for i in range(7)]
        tube(bm, pts, lambda t: 0.015, 4, 1.0)


build.piece("QueenCrown_Gold", M["Gold"], crown, smooth=True)


def rubies(bm):
    ph.sphere(bm, ring(0, 0.046, 0.150), 0.062, (0.85, 0.45, 1.25), 12, 8)
    for a, h in SPIRES[1:]:
        o = ring(a, 0.040, 0.05 + h * 0.30)
        ph.sphere(bm, o, 0.024 + 0.055 * h, (0.8, 0.8, 1.15), 7, 5)
    for k in range(-5, 6):
        ph.sphere(bm, ring(math.radians(13 + 26 * k) if k < 5 else math.radians(180), 0.036, 0.010), 0.021, (1, 1, 1), 6, 4)


build.piece("QueenCrown_Ruby", M["Ruby"], rubies, smooth=True)


# ---------------------------------------------------------------- paint
def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(p + (q - p) * t for p, q in zip(a, b))


def hair_paint(p, n):
    s = 0.5 + 0.5 * noise.noise(Vector((p.x * 7, p.y * 7, p.z * 1.1)))
    s = max(0.0, min(1.0, (s - 0.5) * 1.9 + 0.5))
    # (paler than it should look: the game shows a painted colour deeper, and a first honey came out orange, Studio 2026-12-25)
    c = mix((0.60, 0.40, 0.19), (0.96, 0.78, 0.50), 0.10 + 0.90 * s)
    c = mix(c, (1.0, 0.92, 0.70), 0.55 * max(0.0, 0.6 * n.z + 0.4 * abs(n.y)) * s)
    return mix(c, (0.48, 0.30, 0.13), 0.55 * max(0.0, -n.z) + 0.06)


HOW = {"QueenHair": hair_paint, "QueenGold": lambda p, n: mix((0.70, 0.38, 0.06), (1.0, 0.80, 0.34), 0.5 + 0.5 * n.z),
       "QueenRuby": lambda p, n: mix((0.34, 0.0, 0.02), (0.86, 0.04, 0.10), 0.5 + 0.6 * n.z)}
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

# ---------------------------------------------------------------- one sheet of pictures (one-sided, as Roblox draws)
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.world = bpy.data.worlds.new("QueenPreview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.42, 0.42, 0.46, 1)
skin = ph.material("PreviewSkin", (0.80, 0.55, 0.40), roughness=0.8)
for name, dx in (("QueenLocks_Hair", -5.0), ("QueenCrown_Gold", -10.0), ("QueenCrown_Ruby", -10.0)):
    twin = bpy.data.objects[name].copy()
    twin.location.x += dx
    scene.collection.objects.link(twin)


def ball(at, size):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=20, radius=1, location=at)
    bpy.context.object.scale = size
    bpy.context.object.data.materials.append(skin)


ball((0, 0, 0), (0.625, 0.63, 0.675))
ball((0, 0, -1.75), (1.05, 0.62, 1.1))
for s in (-1, 1):
    ball((s * 1.15, 0, -1.15), (0.50, 0.50, 0.50))
    ball((s * 0.22, -0.585, 0.10), (0.06, 0.05, 0.09))
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type = "ORTHO"
camera.data.ortho_scale = 3.9
camera.data.clip_end = 4.9
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 620, 620
scene.view_settings.view_transform = "Standard"
for i, eye in enumerate(((0, -3, 0.2), (-2.3, -2.2, 0.6), (3, 0.2, 0.2), (0.8, 3, 0.6))):
    camera.location = Vector(eye) + Vector((0, 0, -0.55))
    camera.rotation_euler = (Vector((0, 0, -0.62)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", f"_{i}.png"))
    bpy.ops.render.render(write_still=True)
