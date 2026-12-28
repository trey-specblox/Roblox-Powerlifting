"""What Brunhild's scenes are played with (References/Brunhild Study.md): the giant shield four men can hardly carry, the ring of
fire that opens like a gate, and the crown of flame petals that shuts and opens round her.

1 unit = 1 stud, Z up, front toward -Y. The shield's and the gate's zero = their own middle (radius SHIELD, GATE); the flames'
zero = the floor under their middle.

    blender -b --gpu-backend opengl --python art/scripts/build_queen_scene_01.py
    blender -b art/blender/QueenScene_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/QueenScene_01.blend --python art/scripts/export_lava_01.py -- art/exports/QueenScene_01.glb
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "QueenScene_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "QueenScene_01.png")
AT = {"QueenShield": 0.0, "QueenGate": 14.0, "QueenFlames": 28.0}
SHIELD, GATE = 3.4, 4.6

for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("QueenScene")
collection = build.coll
M = {n: ph.material("Queen" + n, c, roughness=0.45) for n, c in (
    ("Enamel", (0.7, 0.05, 0.12)), ("Gold", (0.95, 0.72, 0.30)), ("Ivory", (0.96, 0.92, 0.84)), ("Wood", (0.35, 0.2, 0.12)),
    ("Fire", (1.0, 0.5, 0.3)), ("Core", (1, 0.96, 0.85)))}
rng = random.Random(800)
TAU = 2 * math.pi


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def grid(bm, rows, closed=True, caps=True, bulge=0.0):
    made = [[bm.verts.new(p) for p in row] for row in rows]
    n = len(rows[0])
    faces = []
    for a, b in zip(made, made[1:]):
        for k in range(n if closed else n - 1):
            faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
    if caps:
        for row, flip in ((made[0], True), (made[-1], False)):
            mid = bm.verts.new(sum((v.co for v in row), Vector()) / n)
            if bulge:                                      # (a rounded end)
                other = made[1] if flip else made[-2]
                mid.co += (mid.co - sum((v.co for v in other), Vector()) / n).normalized() * bulge
            for k in range(n):
                a, b = row[k], row[(k + 1) % n]
                faces.append(bm.faces.new((mid, b, a) if flip else (mid, a, b)))
    outward(bm, faces)


def outward(bm, faces):
    """Every face of one closed piece looks out of it (told by its volume: a thin curled leaf fools Blender's own guess)."""
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    volume = 0.0
    for f in faces:
        v = [q.co for q in f.verts]
        volume += sum(v[0].dot(v[i].cross(v[i + 1])) for i in range(1, len(v) - 1))
    if volume < 0:
        bmesh.ops.reverse_faces(bm, faces=faces)


def smooth(points, steps):
    fine, n = [], len(points)
    for i in range(n - 1):
        p0, p1, p2, p3 = points[max(i - 1, 0)], points[i], points[i + 1], points[min(i + 2, n - 1)]
        for s in range(steps):
            t = s / steps
            fine.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
    return fine + [points[-1]]


def tube(bm, fine, width, sides=6, flat=0.5, up=None):
    """A band along `fine`; `up` = the way its thin side faces."""
    rows, side = [], None
    for k, p in enumerate(fine):
        t = k / (len(fine) - 1)
        along = (fine[min(k + 1, len(fine) - 1)] - fine[max(k - 1, 0)]).normalized()
        if up is not None:
            side = along.cross(up)
        elif side is None:
            side = along.cross(Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0)))
        side = (side - along * side.dot(along)).normalized()
        top = side.cross(along).normalized()
        w = width(t)
        rows.append([p + side * w * math.cos(a) + top * w * flat * math.sin(a) for a in (TAU * j / sides for j in range(sides))])
    grid(bm, rows)


def turned(bm, outline, segments):
    """Turned on a lathe about the shield's own axis: outline = (radius, how far toward the front), closed."""
    n = len(outline)
    rows = [[Vector((r * math.cos(a), -front, r * math.sin(a))) for r, front in outline] for a in (TAU * k / segments for k in range(segments))]
    made = [[bm.verts.new(p) for p in row] for row in rows]
    faces = [bm.faces.new((made[k][j], made[k][(j + 1) % n], made[(k + 1) % segments][(j + 1) % n], made[(k + 1) % segments][j]))
             for k in range(segments) for j in range(n)]
    outward(bm, faces)


def dome(r):
    """How far the face of the shield stands out, r studs from its middle."""
    return 0.16 + 0.42 * math.sqrt(max(0.0, 1 - (r / 4.0) ** 2))


# ================================================================ THE SHIELD: a rose as wide as a lifter is tall
def petal(bm, turn, near, far, wide, lift, curl):
    """One petal of the rose: a thick leaf that starts under the heart, stands off the face and rolls back at its edge."""
    across, long = 9, 8
    front, back = [], []
    for i in range(long + 1):
        u = i / long
        r = near + (far - near) * u
        half = wide * (0.42 + 0.58 * math.sin(math.pi * min(1, 0.10 + 0.62 * u))) * (1 - 0.62 * max(0, u - 0.72) / 0.28)
        row, under = [], []
        for j in range(across + 1):
            v = 2 * j / across - 1
            dip = -0.06 * math.cos(v * math.pi / 2) * u                     # (its middle a little proud)
            rr = r - (far - near) * 0.20 * v * v * u * u             # (rounder at its two shoulders)
            x, z = half * v, rr
            y = dome(math.hypot(x, z)) + lift * (0.25 + 0.75 * u) - dip + curl * max(0, u - 0.7) ** 2 * 4
            m = Matrix.Rotation(turn, 3, "Y")
            row.append(m @ Vector((x, -y, z)))
            under.append(m @ Vector((x * 0.97, -(y - 0.20), z - 0.02)))
        front.append(row)
        back.append(under)
    # (its edge rounded: a sharp one also fools the check that every face looks out)
    def edge(f, b, k, inner):
        mid = (f[k] + b[k]) / 2
        return mid + (mid - (f[inner] + b[inner]) / 2).normalized() * 0.07
    rows = [f + [edge(f, b, -1, -2)] + list(reversed(b)) + [edge(f, b, 0, 1)] for f, b in zip(front, back)]
    grid(bm, rows, bulge=0.10)


def rose(bm):
    # the ground of the face, then three rounds of petals, each lying between two of the round under it
    turned(bm, [(0.02, 0.50)] + [(r, dome(r)) for r in (0.8, 1.5, 2.1, 2.62)] + [(2.62, 0.06), (0.02, 0.06)], 48)
    for k in range(5):
        petal(bm, TAU * k / 5, 0.55, 2.50, 1.34, 0.12, 0.16)
    for k in range(5):
        petal(bm, TAU * (k + 0.5) / 5, 0.35, 1.72, 0.98, 0.34, 0.18)
    for k in range(4):
        petal(bm, TAU * (k + 0.2) / 4, 0.12, 1.02, 0.64, 0.56, 0.20)
    # the heart: a bud wound shut
    wound = []
    for i in range(46):
        t = i / 45
        a, r = TAU * 2.6 * t, 0.50 * (1 - t) + 0.05
        wound.append(Vector((r * math.cos(a), -(1.02 + 0.30 * t), r * math.sin(a))))
    tube(bm, wound, lambda t: 0.17 - 0.06 * t, 6, 1.5, Vector((0, -1, 0)))


def gold(bm):
    # the rim, the two bands beside the ivory, the thorned vine on it, and the studs
    ph.torus(bm, Vector((0, -0.16, 0)), 3.22, 0.18, "XZ", 56, 9)
    ph.torus(bm, Vector((0, -0.40, 0)), 2.62, 0.095, "XZ", 56, 7)
    vine = []
    n = 120
    for i in range(n):
        a = TAU * i / n
        r = 2.88 + 0.10 * math.sin(a * 10)
        vine.append(Vector((r * math.cos(a), -0.42, r * math.sin(a))))
    rows = []
    for i, p in enumerate(vine):
        along = (vine[(i + 1) % n] - vine[i - 1]).normalized()
        side = along.cross(Vector((0, -1, 0))).normalized()
        rows.append([p + side * 0.045 * math.cos(b) + Vector((0, -0.045 * math.sin(b), 0)) for b in (TAU * j / 5 for j in range(5))])
    grid(bm, rows + [rows[0]], True, False)
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
    for k in range(20):                                    # (leaves, left and right of it by turns)
        a = TAU * (k + 0.5) / 20
        o, s = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
        out = 1 if k % 2 else -1
        base = o * (2.88 + 0.02 * out) + Vector((0, -0.43, 0))
        tube(bm, smooth([base, base + o * 0.10 * out + s * 0.10, base + o * 0.14 * out + s * 0.27], 3), lambda t: 0.085 * math.sin(math.pi * min(1, 0.18 + 0.8 * t)) + 0.006, 5, 0.4, Vector((0, -1, 0)))
    for k in range(20):
        a = TAU * k / 20
        ph.sphere(bm, Vector((3.22 * math.cos(a), -0.36, 3.22 * math.sin(a))), 0.10, (1, 0.8, 1), 8, 5)
    # behind: two bands across the boards, and the ring that holds them
    for turn in (0, math.pi / 2):
        ph.box(bm, Vector((0, 0.17, 0)), Vector((6.0, 0.10, 0.34)), Matrix.Rotation(turn, 4, "Y"))


def ivory(bm):
    turned(bm, [(2.60, 0.10), (2.60, 0.36), (2.88, 0.40), (3.14, 0.32), (3.14, 0.02), (2.60, 0.02)], 56)


def boards(bm):
    # seven planks, cut round
    for k in range(7):
        x0, x1 = -3.12 + k * 6.24 / 7 + 0.02, -3.12 + (k + 1) * 6.24 / 7 - 0.02
        half = [math.sqrt(max(0.05, 3.14 ** 2 - x * x)) for x in (x0, (x0 + x1) / 2, x1)]
        xs = (x0, (x0 + x1) / 2, x1)
        ring = [Vector((x, 0, h)) for x, h in zip(xs, half)] + [Vector((x, 0, -h)) for x, h in reversed(list(zip(xs, half)))]
        grid(bm, [[p + Vector((0, y, 0)) for p in ring] for y in (0.12, -0.02)])
    # the grip in the middle
    tube(bm, smooth([Vector(p) for p in ((0, 0.20, -0.62), (0, 0.52, -0.40), (0, 0.58, 0), (0, 0.52, 0.40), (0, 0.20, 0.62))], 4), lambda t: 0.10, 7, 1.0)


# (the scene's centrepiece, as wide as a lifter is tall: GAME_DESIGN 44.3)
build.piece("QueenShield_Enamel", M["Enamel"], rose)["tri_budget"] = 7500
build.piece("QueenShield_Gold", M["Gold"], gold)["tri_budget"] = 6000
build.piece("QueenShield_Ivory", M["Ivory"], ivory)
build.piece("QueenShield_Wood", M["Wood"], boards)


# ================================================================ THE GATE: a ring of flame petals round a rose of light
def licks(at, count, tall, fat, lean, start):
    """Flames shaped like petals, all round the ring, leaning the way it turns."""
    def made(bm):
        for k in range(count):
            a = TAU * (k + rng.uniform(-0.2, 0.2)) / count
            o, side = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a)))
            h = tall * rng.choice((0.5, 0.75, 1.0, 1.3)) * rng.uniform(0.85, 1.1)
            front = Vector((0, -rng.uniform(-0.25, 0.25), 0))
            base = Vector((at, 0, 0)) + o * start + front
            pts = [base - side * 0.25, base + o * h * 0.30 + side * lean * 0.25, base + o * h * 0.65 + side * lean * 0.75, base + o * h * 0.9 + side * lean * 1.55]
            tube(bm, smooth(pts, 4), lambda t: fat * math.sin(math.pi * min(1, 0.16 + 0.84 * t)) ** 0.8 + 0.012, 6, 0.42, Vector((0, -1, 0)))
    return made


def hoop(bm):
    c = Vector((AT["QueenGate"], 0, 0))
    ph.torus(bm, c, GATE, 0.17, "XZ", 64, 7)
    licks(AT["QueenGate"], 26, 1.5, 0.22, 0.45, GATE)(bm)


SPIRAL, ARMS, RINGS, AROUND = 1.15, 9, 26, 81


def swirl(r, a):
    """0..1 across one petal of light, the petals wound round the middle."""
    return ((a / TAU) * ARMS + SPIRAL * 1.9 * (r / GATE) ** 0.75) % 1


def veil(bm):
    x0 = AT["QueenGate"]
    front, back = [], []
    for i in range(RINGS + 1):
        r = 0.05 + (GATE - 0.05) * (i / RINGS)
        row, under = [], []
        for k in range(AROUND):
            # (the mesh is wound as the petals are, so their edges are clean lines)
            a = TAU * (k + 0.02) / AROUND - TAU / ARMS * SPIRAL * 1.9 * (r / GATE) ** 0.75
            y = 0.10 + 0.30 * swirl(r, a) * math.sin(math.pi * min(1, r / GATE + 0.02)) ** 0.6 + 0.25 * (1 - r / GATE)
            row.append(Vector((x0 + r * math.cos(a), -y, r * math.sin(a))))
            under.append(Vector((x0 + r * math.cos(a), 0.10, r * math.sin(a))))
        front.append(row)
        back.append(under)
    grid(bm, front + [back[-1], back[0]])


build.piece("QueenGate_Flames", M["Fire"], licks(AT["QueenGate"], 30, 2.7, 0.42, 1.25, GATE - 0.05))
build.piece("QueenGate_Hoop", M["Core"], hoop)
build.piece("QueenGate_Veil", M["Core"], veil)


# ================================================================ THE CROWN OF FLAME: petals standing round her, 1 = as tall as she is
def crown(count, radius, tall, fat, bulge):
    def made(bm):
        for k in range(count):
            a = TAU * (k + rng.uniform(-0.2, 0.2)) / count
            o, side = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
            h = tall * (rng.uniform(0.55, 0.75) if k % 2 else rng.uniform(0.9, 1.15))
            base = Vector((AT["QueenFlames"], 0, 0)) + o * radius
            pts = [base - o * 0.35, base + o * bulge * 0.7 + side * 0.15 + Vector((0, 0, h * 0.26)), base + o * bulge * 0.75 + side * 0.45 + Vector((0, 0, h * 0.58)),
                   base + o * bulge * 0.15 + side * 0.95 + Vector((0, 0, h * 0.86)), base - o * 0.30 + side * 1.35 + Vector((0, 0, h))]
            tube(bm, smooth(pts, 4), lambda t: fat * math.sin(math.pi * min(1, 0.14 + 0.86 * t)) ** 0.8 + 0.012, 6, 0.26, o)
    return made


build.piece("QueenFlames_Outer", M["Fire"], crown(15, 2.1, 7.4, 0.62, 0.75))
build.piece("QueenFlames_Inner", M["Core"], crown(11, 1.75, 5.2, 0.50, 0.55))


# ---------------------------------------------------------------- the paint
def enamel(p, n):
    r = math.hypot(p.x, p.z)
    high = (-p.y - dome(r)) / 0.6
    # deep in the folds, rose at the edges, blush on the innermost
    c = mix((0.36, 0.0, 0.05), (0.80, 0.03, 0.13), 0.35 + 1.6 * high)
    c = mix(c, (0.98, 0.42, 0.50), 0.55 * max(0, high - 0.30) / 0.5 + 0.35 * max(0, -n.y - 0.9) * 10 * max(0, high))
    return c if n.y < 0.5 else (0.45, 0.0, 0.06)


def fire(low, high):
    def at(p, n, t):
        t = (t - low) / (high - low)
        c = mix((1.0, 0.62, 0.52), (0.98, 0.28, 0.32), t * 2.4)
        return mix(c, (0.80, 0.02, 0.20), (t - 0.38) * 2.0)
    return at


def veil_colour(p, n):
    r, a = math.hypot(p.x, p.z), math.atan2(p.z, p.x) % TAU
    s = swirl(r, a)
    c = mix((1.0, 0.78, 0.66), (1.0, 0.50, 0.48), r / GATE * 1.6)
    c = mix(c, (0.96, 0.24, 0.34), (r / GATE - 0.35) * 1.7)
    return mix(mix(c, (0.66, 0.0, 0.14), 0.80 * (0.25 + r / GATE)), c, s * 1.5 + 0.1)


gate_fire, crown_fire = fire(GATE, GATE + 2.9), fire(0.0, 7.0)
HOW = {"QueenShield_Enamel": enamel, "QueenShield_Gold": lambda p, n: mix((0.80, 0.50, 0.14), (1.0, 0.84, 0.46), 0.5 - 0.6 * n.y),
       "QueenShield_Ivory": lambda p, n: (0.97, 0.93, 0.85), "QueenShield_Wood": lambda p, n: mix((0.26, 0.13, 0.07), (0.42, 0.25, 0.14), 0.5 + 0.5 * math.sin(p.x * 9 + math.sin(p.z * 1.7) * 0.6)),
       "QueenGate_Flames": lambda p, n: gate_fire(p, n, math.hypot(p.x, p.z)), "QueenGate_Hoop": lambda p, n: mix((1.0, 0.60, 0.46), (0.96, 0.32, 0.34), math.hypot(p.x, p.z) - GATE),
       "QueenGate_Veil": veil_colour, "QueenFlames_Outer": lambda p, n: crown_fire(p, n, p.z), "QueenFlames_Inner": lambda p, n: mix((1.0, 0.94, 0.80), (1.0, 0.62, 0.52), p.z / 5)}
for o in list(collection.objects):
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    off = Vector((AT[o.name.split("_")[0]], 0, 0))
    for v in o.data.vertices:
        # (the paint is written as it should LOOK; Blender keeps it as light)
        layer.data[v.index].color = (*(max(0.0, min(1.0, c)) ** 2.2 for c in HOW[o.name](o.matrix_basis @ v.co - off, v.normal)), 1.0)
    o.data.color_attributes.active_color = layer
for m in M.values():
    nodes = m.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], bsdf.inputs["Base Color"])

bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in collection.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions], [round(v, 2) for v in o.matrix_basis.translation])

# ---------------------------------------------------------------- pictures (one-sided, as Roblox draws)
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
for n in ("Fire", "Core"):
    nodes = M[n].node_tree.nodes
    glow = nodes.new("ShaderNodeEmission")
    M[n].node_tree.links.new(next(x for x in nodes if x.type == "ATTRIBUTE").outputs["Color"], glow.inputs["Color"])
    M[n].node_tree.links.new(glow.outputs[0], next(x for x in nodes if x.type == "OUTPUT_MATERIAL").inputs["Surface"])
scene.world = bpy.data.worlds.new("Preview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.35, 0.36, 0.40, 1)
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
g, f = AT["QueenGate"], AT["QueenFlames"]
for name, eye, at, wide in (("shield", (-3, -12, 2), (0, 0, 0), 7.6), ("shieldback", (4, 12, 2), (0, 0, 0), 7.6), ("gate", (g - 5, -16, 1), (g, 0, 0), 15), ("crown", (f, -16, 6), (f, 0, 3.8), 10)):
    camera.location = Vector(eye)
    camera.rotation_euler = (Vector(at) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = wide
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
