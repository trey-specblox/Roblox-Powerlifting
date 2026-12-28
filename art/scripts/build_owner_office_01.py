"""The Gym Owner's office and what the coaches work with (user 2026-12-26: "have gym owner sitting down behind a big desk with his
legs kicked up or something. Do that for all the other rooms they cant just be boring"): his big desk with a gold barbell on
its front, his leather chair, a plate for a rug, a gold barbell for the wall; a big trophy, a polishing cloth, a tub of popcorn,
a marker and a piece of chalk.

1 unit = 1 stud, Z up, the front toward -Y, every piece's own zero on its floor (the wall piece: its middle, its back at y 0; what
is held: its middle).

    blender -b --gpu-backend opengl --python art/scripts/build_owner_office_01.py
    blender -b art/blender/OwnerOffice_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/OwnerOffice_01.blend --python art/scripts/export_lava_01.py -- art/exports/OwnerOffice_01.glb
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "OwnerOffice_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "OwnerOffice_01.png")
AT = {"OwnerDesk": 0.0, "OwnerChair": 16.0, "OwnerRug": 32.0, "OwnerWall": 48.0, "BigTrophy": 60.0, "Popcorn": 66.0, "Marker": 70.0, "ChalkStick": 73.0,
      "PolishCloth": 76.0}
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("OwnerOffice")
MATS = {n: ph.material("Own" + n, (0.8, 0.8, 0.8), roughness=0.6) for n in ("Wood", "Gold", "Leather", "Things", "Cloth")}
rng = random.Random(27)


def part(bm, colour, fill):
    """fill(bm) adds geometry; every new vertex gets `colour` (or colour(p))."""
    layer = bm.verts.layers.float_color.get("Paint") or bm.verts.layers.float_color.new("Paint")
    done = bm.verts.layers.int.get("Painted") or bm.verts.layers.int.new("Painted")
    fill(bm)
    for v in bm.verts:
        if not v[done]:
            v[layer], v[done] = (*(colour(v.co) if callable(colour) else colour), 1.0), 1


def box(bm, colour, x0, x1, y0, y1, z0, z1, bevel=0.0, turn=None, steps=2):
    mid, size = Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)), Vector((x1 - x0, y1 - y0, z1 - z0))
    turn = turn or Matrix.Identity(4)
    part(bm, colour, lambda b: ph.rounded_box(b, mid, size, bevel, steps, turn) if bevel else ph.box(b, mid, size, turn))


def rod(bm, colour, at, radius, length, axis="X", segments=20, radius2=None):
    part(bm, colour, lambda b: ph.cylinder(b, Vector(at), radius, length, axis, segments, radius2))


WALNUT, WALNUT2, BLACK = (0.115, 0.050, 0.026), (0.165, 0.075, 0.038), (0.018, 0.018, 0.022)
GOLD, GOLD2 = (0.86, 0.56, 0.12), (0.70, 0.40, 0.06)
TAN, TAN2 = (0.40, 0.150, 0.050), (0.30, 0.105, 0.034)
RED, NAVY, WHITE = (0.62, 0.030, 0.035), (0.020, 0.045, 0.190), (0.90, 0.89, 0.85)
TOP = 2.8


# ---------------------------------------------------------------- the desk: 12.4 x 4.6, its top 2.8 up
def desk_wood(bm):
    box(bm, WALNUT2, -6.2, 6.2, -2.3, 2.3, TOP - .30, TOP, 0.09, steps=3)
    for s in (-1, 1):
        a, b = sorted((s * 3.3, s * 5.9))
        box(bm, WALNUT, a, b, -2.0, 2.0, 0.24, TOP - .31, 0.05)
        box(bm, BLACK, a + .12, b - .12, -1.88, 1.88, 0.003, 0.235)
        box(bm, WALNUT2, a + .22, b - .22, -2.10, -1.99, 0.46, TOP - .52, 0.05)          # a raised panel to the door
        for k in range(3):                                                                 # drawers on his side
            box(bm, WALNUT2, a + .16, b - .16, 1.99, 2.09, .38 + k * .72, .38 + k * .72 + .62, 0.04)
        side = s * 5.9
        box(bm, WALNUT2, *sorted((side, side + s * .09)), -1.55, 1.55, 0.46, TOP - .52, 0.04)
    box(bm, WALNUT, -3.295, 3.295, -1.72, -1.48, 0.34, TOP - .31, 0.0)                    # the front between them


def desk_gold(bm):
    box(bm, GOLD, -6.235, 6.235, -2.335, 2.335, TOP - .20, TOP - .12)                   # a line round the top
    # the barbell on its front, loaded
    rod(bm, GOLD, (0, -1.98, 1.42), .085, 5.9)
    for s in (-1, 1):
        rod(bm, GOLD2, (s * 2.72, -1.98, 1.42), .15, .16)
        for k in range(3):
            rod(bm, GOLD, (s * 4.6, 2.14, .69 + k * .72), .05, .9, "X", 10)                # drawer pulls
    for x in (-1.0, 1.0):                                                                   # what holds it
        box(bm, GOLD2, x - .10, x + .10, -1.92, -1.70, 1.28, 1.56)
    # the name plate: a wedge with the words on it, to the door
    part(bm, GOLD, lambda b: ph.rounded_box(b, Vector((-3.9, -1.55, TOP + .24)), Vector((2.7, .22, .46)), .04, 2, Matrix.Rotation(math.radians(-18), 4, "X")))
    # a gold dumbbell for a paperweight
    rod(bm, GOLD, (5.05, .35, TOP + .30), .075, .95)
    for s in (-1, 1):
        rod(bm, GOLD, (5.05 + s * .48, .35, TOP + .30), .29, .34, "X", 6)


def desk_things(bm):
    for s in (-1, 1):                                                                      # red, blue, yellow on the bar
        for x, r, c in ((1.86, .82, RED), (2.13, .82, RED), (2.38, .62, (0.02, 0.10, 0.50))):
            part(bm, c, lambda b, s=s, x=x, r=r: ph.cylinder(b, Vector((s * x, -1.98, 1.42)), r, .22, "X", 32))
    turn = Matrix.Rotation(math.radians(-18), 3, "X")

    def words(x, up, depth):
        return Vector((-3.9, -1.55, TOP + .24)) + turn @ Vector((x, -.111 - depth, up))
    part(bm, BLACK, lambda b: build.add_text(b, "THE BOSS", .40, .012, words))
    # papers, a folder and a pen
    for k in range(5):
        a = math.radians(rng.uniform(-7, 7))
        part(bm, WHITE if k % 2 else (0.80, 0.80, 0.78), lambda b, k=k, a=a: ph.box(b, Vector((-4.3, .75, TOP + .025 + k * .045)), Vector((1.25, 1.65, .04)), Matrix.Rotation(a, 4, "Z")))
    part(bm, NAVY, lambda b: ph.box(b, Vector((-2.75, .95, TOP + .045)), Vector((1.2, 1.6, .08)), Matrix.Rotation(math.radians(12), 4, "Z")))
    part(bm, BLACK, lambda b: ph.cylinder(b, Vector((-4.2, .7, TOP + .265)), .035, .9, "X", 8))
    # a red telephone
    box(bm, RED, 2.75, 3.85, .15, 1.15, TOP + .003, TOP + .34, .12, steps=3)
    box(bm, BLACK, 2.98, 3.62, .30, .82, TOP + .335, TOP + .385, .02)
    box(bm, RED, 2.60, 4.0, .86, 1.14, TOP + .47, TOP + .67, .09, steps=3)
    for x in (2.74, 3.86):
        box(bm, RED, x - .16, x + .16, .80, 1.2, TOP + .33, TOP + .60, .07)


# ---------------------------------------------------------------- the chair: its seat 2.25 up, leaning back
LEAN = math.radians(13)
HINGE = Vector((0, 1.35, 2.0))


def back(at):
    return HINGE + Matrix.Rotation(-LEAN, 3, "X") @ Vector(at)


def chair_leather(bm):
    box(bm, TAN2, -2.1, 2.1, -1.45, 1.5, 1.62, 1.94, .12, steps=3)
    box(bm, TAN, -2.05, 2.05, -1.50, 1.45, 1.90, 2.25, .16, steps=4)
    tilt = Matrix.Rotation(-LEAN, 4, "X")
    part(bm, TAN2, lambda b: ph.rounded_box(b, back((0, .42, 2.55)), Vector((4.3, .42, 5.3)), .19, 4, tilt))
    # the cushions: three across, five up, each its own puff
    for i in range(3):
        for j in range(5):
            part(bm, TAN, lambda b, i=i, j=j: ph.rounded_box(b, back(((i - 1) * 1.30, .16, .62 + j * .94)), Vector((1.27, .46, .91)), .20, 3, tilt))
    for s in (-1, 1):                                                                      # arm rests, low, outside the legs
        box(bm, TAN, s * 2.42 - .2, s * 2.42 + .2, -1.1, 1.35, 2.95, 3.25, .13, steps=3)


def chair_gold(bm):
    for i in (-.65, .65):
        for j in range(4):
            part(bm, GOLD, lambda b, i=i, j=j: ph.sphere(b, back((i, -.02, 1.09 + j * .94)), .085, (1, .6, 1), 10, 6))
    for s in (-1, 1):
        box(bm, GOLD2, s * 2.42 - .07, s * 2.42 + .07, -.55, -.35, 1.72, 2.97)
        box(bm, GOLD2, s * 2.42 - .07, s * 2.42 + .07, .75, .95, 1.72, 2.97)
        a, b_ = sorted((s * 2.0, s * 2.48))
        box(bm, GOLD2, a, b_, -.56, .96, 1.66, 1.78)
    rod(bm, GOLD2, (0, 0, 1.15), .16, 1.0, "Z", 16)
    for k in range(5):
        a = math.tau * k / 5 + .3
        d = Vector((math.cos(a), math.sin(a), 0))
        part(bm, GOLD2, lambda b, a=a, d=d: ph.rounded_box(b, d * .85 + Vector((0, 0, .52)), Vector((1.7, .22, .18)), .05, 2, Matrix.Rotation(a, 4, "Z")))
        part(bm, BLACK, lambda b, d=d: ph.sphere(b, d * 1.62 + Vector((0, 0, .22)), .215, segments=14, rings=8))


# ---------------------------------------------------------------- a round rug like a competition plate
def rug(bm):
    for r, z, c in ((6.0, .05, (0.36, 0.018, 0.022)), (5.6, .062, RED), (4.3, .074, (0.40, 0.020, 0.025)), (4.1, .086, RED), (1.9, .098, (0.62, 0.62, 0.64)),
                    (1.65, .11, (0.40, 0.020, 0.025))):
        part(bm, c, lambda b, r=r, z=z: ph.cylinder(b, Vector((0, 0, z / 2 + .003)), r, z, "Z", 56))
    for s in (1, -1):
        def round_words(x, up, depth, s=s):
            a = x / 3.0
            r = 3.0 + up
            return Vector((s * r * math.sin(a), s * r * math.cos(a), .088 + depth))
        part(bm, WHITE, lambda b, f=round_words: build.add_text(b, "CENTRAL", 1.05, .008, f))


# ---------------------------------------------------------------- the wall: a loaded gold barbell on a board
def wall_wood(bm):
    box(bm, WALNUT, -5.6, 5.6, -.22, -.004, -1.45, 1.45, .06)
    box(bm, BLACK, -5.25, 5.25, -.27, -.215, -1.12, 1.12)


def wall_gold(bm):
    for a, b, c, d in ((-5.4, 5.4, 1.12, 1.24), (-5.4, 5.4, -1.24, -1.12), (-5.4, -5.26, -1.118, 1.118), (5.26, 5.4, -1.118, 1.118)):
        box(bm, GOLD, a, b, -.32, -.18, c, d)
    rod(bm, GOLD, (0, -.80, 0), .09, 9.4, "X", 16)
    for s in (-1, 1):
        rod(bm, GOLD2, (s * 3.0, -.80, 0), .19, .16, "X", 18)
        for x, r, w in ((3.28, 1.0, .30), (3.62, 1.0, .30), (3.94, .74, .26)):
            part(bm, GOLD, lambda b, s=s, x=x, r=r, w=w: ph.cylinder(b, Vector((s * x, -.80, 0)), r, w, "X", 36))
        rod(bm, GOLD2, (s * 4.2, -.80, 0), .17, .22, "X", 18)
        box(bm, GOLD2, s * 2.5 - .1, s * 2.5 + .1, -.86, -.26, -.2, -.07)
        box(bm, GOLD2, s * 2.5 - .1, s * 2.5 + .1, -1.0, -.87, -.2, .1)
    part(bm, GOLD, lambda b: build.add_text(b, "CENTRAL", .84, .03, lambda x, up, depth: Vector((x, -.268 - depth, up + .56))))


# ---------------------------------------------------------------- the big trophy, 3.5 high
def trophy_gold(bm):
    part(bm, GOLD, lambda b: ph.lathe_z(b, [(0, .92), (.62, .92), (.56, 1.06), (.22, 1.22), (.15, 1.5), (.24, 1.62), (.15, 1.74), (.30, 1.92), (.72, 2.24), (.90, 2.72),
                                            (.94, 3.36), (1.02, 3.5), (.92, 3.5), (.84, 3.34), (.78, 2.72), (.55, 2.32), (0, 2.2)], 36))
    for s in (-1, 1):
        start = -math.pi / 2 if s > 0 else math.pi / 2
        part(bm, GOLD2, lambda b, s=s, start=start: ph.torus(b, Vector((s * .82, 0, 2.86)), .42, .085, "XZ", 18, 10, math.pi, start))


def trophy_base(bm):
    box(bm, BLACK, -.85, .85, -.85, .85, .003, .5, .05)
    box(bm, (0.05, 0.05, 0.06), -.68, .68, -.68, .68, .505, .915, .05)


def trophy_plate(bm):
    box(bm, GOLD, -.5, .5, -.75, -.685, .58, .84)


# ---------------------------------------------------------------- small things to hold: their zero in their middle
def tub(bm):
    def stripes(p):
        k = int((math.atan2(p.y, p.x) / math.tau % 1) * 12 + .5) % 2
        return WHITE if k else RED
    n = 24
    layer = bm.verts.layers.float_color.get("Paint") or bm.verts.layers.float_color.new("Paint")
    done = bm.verts.layers.int.get("Painted") or bm.verts.layers.int.new("Painted")
    # (each stripe its own vertices, so its edge is sharp)
    for k in range(12):
        c = WHITE if k % 2 else RED
        a0, a1 = math.tau * k / 12, math.tau * (k + 1) / 12
        rows = []
        for a in (a0, (a0 + a1) / 2, a1):
            d = Vector((math.cos(a), math.sin(a), 0))
            rows.append([bm.verts.new(d * (r + k % 2 * .004) + Vector((0, 0, z))) for r, z in ((.34, -.48), (.50, .48), (.44, .48), (.44, .30))])
        for v in [v for row in rows for v in row]:
            v[layer], v[done] = (*c, 1), 1
        for p, q in zip(rows, rows[1:]):
            for i in range(3):
                bm.faces.new((p[i], q[i], q[i + 1], p[i + 1]))
    low = [bm.verts.new((.34 * math.cos(math.tau * k / n), .34 * math.sin(math.tau * k / n), -.48)) for k in range(n)]
    for v in low:
        v[layer], v[done] = (*WHITE, 1), 1
    bm.faces.new(low[::-1])


def corn(bm):
    cream, butter = (0.93, 0.86, 0.62), (0.90, 0.68, 0.22)
    part(bm, cream, lambda b: ph.sphere(b, Vector((0, 0, .36)), .43, (1, 1, .42), 18, 8))
    for k in range(34):
        a, r = k * 2.4, .40 * math.sqrt((k + .5) / 34)
        z = .50 + .20 * (1 - (r / .42) ** 2) + rng.uniform(-.03, .05)
        c = butter if rng.random() < .3 else cream
        part(bm, c, lambda b, a=a, r=r, z=z: ph.sphere(b, Vector((r * math.cos(a), r * math.sin(a), z)), rng.uniform(.075, .11), (1, 1, .85), 7, 5))


def marker(bm):
    rod(bm, WHITE, (0, 0, -.06), .075, .52, "Z", 14)
    rod(bm, RED, (0, 0, -.40), .078, .14, "Z", 14)
    rod(bm, RED, (0, 0, .235), .045, .07, "Z", 10, .03)


def chalk(bm):
    rod(bm, (0.96, 0.95, 0.92), (0, 0, 0), .055, .46, "Z", 12)


def cloth(bm):
    n = 12
    layer = bm.verts.layers.float_color.get("Paint") or bm.verts.layers.float_color.new("Paint")
    done = bm.verts.layers.int.get("Painted") or bm.verts.layers.int.new("Painted")

    def z(u, v):
        return .045 * math.sin(u * 5 + v * 2) + .035 * math.sin(v * 7 - u * 3) - .16 * max(0, abs(u) - .62) - .12 * max(0, abs(v) - .62)
    sides = []
    for off in (.028, -.028):
        sides.append([[bm.verts.new((u * .52, v * .46, z(u, v) + off)) for v in [j / n * 2 - 1 for j in range(n + 1)]] for u in [i / n * 2 - 1 for i in range(n + 1)]])
    for row in sides:
        for i, line in enumerate(row):
            for j, vert in enumerate(line):
                edge = i in (1, n - 1) or j in (1, n - 1)
                vert[layer], vert[done] = (*((0.80, 0.55, 0.12) if edge else (0.88, 0.80, 0.60)), 1), 1
    up, low = sides
    for i in range(n):
        for j in range(n):
            bm.faces.new((up[i][j], up[i + 1][j], up[i + 1][j + 1], up[i][j + 1]))
            bm.faces.new((low[i][j + 1], low[i + 1][j + 1], low[i + 1][j], low[i][j]))
        bm.faces.new((up[i][0], low[i][0], low[i + 1][0], up[i + 1][0]))
        bm.faces.new((up[i + 1][n], low[i + 1][n], low[i][n], up[i][n]))
        bm.faces.new((up[0][i + 1], low[0][i + 1], low[0][i], up[0][i]))
        bm.faces.new((up[n][i], low[n][i], low[n][i + 1], up[n][i + 1]))


for name, mat, fill, smooth in (("OwnerDesk_Wood", "Wood", desk_wood, True), ("OwnerDesk_Gold", "Gold", desk_gold, True), ("OwnerDesk_Things", "Things", desk_things, True),
                                ("OwnerChair_Leather", "Leather", chair_leather, True), ("OwnerChair_Gold", "Gold", chair_gold, True), ("OwnerRug_Cloth", "Cloth", rug, True),
                                ("OwnerWall_Wood", "Wood", wall_wood, True), ("OwnerWall_Gold", "Gold", wall_gold, True), ("BigTrophy_Gold", "Gold", trophy_gold, True),
                                ("BigTrophy_Things", "Things", trophy_base, True), ("BigTrophy_Plate", "Gold", trophy_plate, False), ("Popcorn_Things", "Things", tub, True),
                                ("Popcorn_Cloth", "Cloth", corn, True), ("Marker_Things", "Things", marker, True), ("ChalkStick_Things", "Things", chalk, True),
                                ("PolishCloth_Cloth", "Cloth", cloth, True)):
    build.piece(name, MATS[mat], fill, smooth)
for o in build.coll.objects:
    if "Painted" in o.data.attributes:
        o.data.attributes.remove(o.data.attributes["Painted"])
    o.data.color_attributes.active_color = o.data.color_attributes["Paint"]
    o.location.x += AT[o.name.split("_")[0]]
for n, m in MATS.items():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    shader = next(x for x in nodes if x.type == "BSDF_PRINCIPLED")
    m.node_tree.links.new(reader.outputs["Color"], shader.inputs["Base Color"])
    if n == "Gold":
        shader.inputs["Roughness"].default_value = .35
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
PLACES = {"OwnerChair": (0, 4.0, 0), "OwnerRug": (0, -7.5, 0), "OwnerWall": (0, 7.5, 8.2), "BigTrophy": (8.6, 2, 0), "Popcorn": (8.5, -3.2, .9), "Marker": (7.0, -3.4, .5),
          "ChalkStick": (6.4, -3.4, .5), "PolishCloth": (10.4, -3.2, .5), "OwnerDesk": (0, 0, 0)}
for o in build.coll.objects:
    key = o.name.split("_")[0]
    o.location.x -= AT[key]
    o.location += Vector(PLACES[key])
scene.world = bpy.data.worlds.new("P")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.75, 0.75, 0.8, 1)
light = bpy.data.objects.new("L", bpy.data.lights.new("L", "POINT"))
light.data.energy, light.location = 2500, (-4, -8, 12)
scene.collection.objects.link(light)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.lens = 30
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 1100, 700
try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
for tag, eye, look in (("", (5, -19, 9), (1, 1, 3.2)), ("_b", (-9, 11, 9), (0, 1, 2.4)), ("_c", (9, -9.5, 4.2), (8.6, -1, 1.2))):
    camera.location = eye
    camera.rotation_euler = (Vector(look) - Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW).replace(".png", tag + ".png")
    bpy.ops.render.render(write_still=True)
print("DONE")
