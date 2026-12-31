# TITAN FUEL's can (user 2026-12-30: "For the Titan fuel show the character drinking it"), after its picture in the strongman's bag
# (art/ui/store/StoreTitanFuel.png): a gold jerry can with a handle, a ribbed screw cap on a slanted neck and a window full of
# glowing orange fuel with a flexed arm on it. Held and drunk from in client Meet/ShowMoves (TheTitanLift).
#
#   blender -b --gpu-backend opengl --python art/scripts/build_titan_can_01.py -- art/blender/TitanCan_01.blend art/exports/TitanCan_01.glb
#
# 1 unit = 1 stud. Front toward -Y. The can stands on z = 0, 1.5 studs tall; the cap is an object of its own (it flies off).
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector as V

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as H  # noqa: E402

bpy.ops.wm.read_factory_settings(use_empty=True)
B = H.Builder("TitanCan_01")
GOLD = H.material("Gold", (0.86, 0.55, 0.10), 0.9, 0.28)
DEEP = H.material("DeepGold", (0.45, 0.24, 0.03), 0.8, 0.4)
FUEL = H.material("Fuel", (1.0, 0.42, 0.02), 0.0, 0.2, emission=(1.0, 0.45, 0.05))
ARM = H.material("Arm", (1.0, 0.80, 0.16), 0.3, 0.35)

W, T, D = 0.54, 1.12, 0.25  # half width, the body's height, half depth


def prism(bm, points, y0, y1, bevel=0.0, segments=2):
    """A flat outline (x, z), counter-clockwise, made solid from y0 (front) to y1, its rims rounded."""
    tmp = bmesh.new()
    front = [tmp.verts.new((x, y0, z)) for x, z in points]
    back = [tmp.verts.new((x, y1, z)) for x, z in points]
    tmp.faces.new(front)
    tmp.faces.new(list(reversed(back)))
    n = len(points)
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new((front[j], front[i], back[i], back[j]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    if bevel:
        rims = [e for e in tmp.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6]
        bmesh.ops.bevel(tmp, geom=rims, offset=bevel, segments=segments, profile=0.6, affect="EDGES", clamp_overlap=True)
    bmesh.ops.triangulate(tmp, faces=[f for f in tmp.faces if len(f.verts) > 4])
    H._merge(bm, tmp)


def ring(bm, outer, inner, y0, y1):
    """A frame: two outlines with the same number of points, solid between them."""
    tmp = bmesh.new()
    loops = [[tmp.verts.new((x, y, z)) for x, z in pts] for y in (y0, y1) for pts in (outer, inner)]
    n = len(outer)
    for i in range(n):
        j = (i + 1) % n
        for a, b in ((loops[0], loops[1]), (loops[1], loops[3]), (loops[3], loops[2]), (loops[2], loops[0])):
            tmp.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    bmesh.ops.bevel(tmp, geom=[e for e in tmp.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6], offset=0.022, segments=2, profile=0.6,
                    affect="EDGES", clamp_overlap=True)
    H._merge(bm, tmp)


def rounded(x0, z0, x1, z1, r, steps=5):
    out = []
    for cx, cz, a0 in ((x1 - r, z0 + r, -90), (x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180)):
        for k in range(steps + 1):
            a = math.radians(a0 + 90 * k / steps)
            out.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return out


NECK = V((0.33, 0, T - 0.03))
TILT = math.radians(24)
UP = V((math.sin(TILT), 0, math.cos(TILT)))


def along(bm, build):
    """Built standing on zero, then put on the slanted neck."""
    tmp = bmesh.new()
    build(tmp)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(NECK) @ Matrix.Rotation(TILT, 4, "Y"), verts=tmp.verts[:])
    H._merge(bm, tmp)


def body(bm):
    # the outline: cut corners, two bites in the left side to grip, the right shoulder sloping up to the neck
    pts = [(-W + 0.13, 0), (W - 0.13, 0), (W, 0.13), (W, T - 0.34), (W - 0.12, T - 0.14), (0.20, T), (-W + 0.10, T), (-W, T - 0.12),
           (-W, 0.86), (-W + 0.07, 0.80), (-W + 0.07, 0.68), (-W, 0.62), (-W, 0.50), (-W + 0.07, 0.44), (-W + 0.07, 0.32), (-W, 0.26), (-W, 0.13)]
    prism(bm, pts, -D, D, 0.055, 3)
    # the handle: a loop over the left of the top
    ring(bm, [(-0.47, T - 0.03), (0.13, T - 0.03), (0.13, T + 0.12), (0.03, T + 0.30), (-0.34, T + 0.30), (-0.47, T + 0.14)],
         [(-0.35, T + 0.045), (0.02, T + 0.045), (0.02, T + 0.10), (-0.03, T + 0.185), (-0.30, T + 0.185), (-0.35, T + 0.12)], -0.095, 0.095)
    along(bm, lambda t: H.cylinder(t, V((0, 0, 0.05)), 0.135, 0.18, segments=24))
    along(bm, lambda t: H.torus(t, V((0, 0, 0.10)), 0.135, 0.028, segments=24, sides=8))


def frame(bm):
    for y0, y1 in ((-D - 0.035, -D + 0.03), (D - 0.03, D + 0.035)):
        ring(bm, rounded(-0.40, 0.12, 0.42, 0.90, 0.10), rounded(-0.33, 0.19, 0.35, 0.83, 0.07), y0, y1)


def fuel(bm):
    for y0, y1 in ((-D - 0.012, -D + 0.03), (D - 0.03, D + 0.012)):
        prism(bm, rounded(-0.345, 0.175, 0.365, 0.845, 0.075), y0, y1)
    # (the fuel standing in the open neck)
    along(bm, lambda t: H.cylinder(t, V((0, 0, 0.132)), 0.095, 0.02, segments=20))


# The picture's flexed arm (its own pixels, x right, y down): elbow bottom left, the shoulder's end right, the fist on top.
ARM_LINE = [(200, 377), (245, 380), (290, 374), (330, 372), (352, 338), (338, 298), (305, 286), (278, 298), (262, 292), (244, 286), (232, 284), (240, 264),
            (252, 246), (276, 246), (300, 236), (305, 208), (288, 184), (256, 178), (232, 188), (218, 206), (216, 226), (200, 254), (184, 296), (176, 340)]


def smooth(points, steps=4):
    out, n = [], len(points)
    for i in range(n):
        a, b, c, d = (V(points[(i + k) % n]) for k in (-1, 0, 1, 2))
        for k in range(steps):
            t = k / steps
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out


def arm_outline(grow):
    """In studs on the window, `grow` studs fatter all round, counter-clockwise."""
    pts = [V((0.01 + (p.x - 264) * 0.0031, 0.51 - (p.y - 280) * 0.0031)) for p in smooth(ARM_LINE)]
    if sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1])) < 0:
        pts.reverse()
    n, out = len(pts), []
    for i in range(n):
        way = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        out.append(pts[i] + V((way.y, -way.x)) * grow)
    return [(p.x, p.y) for p in out]


def arm(bm):
    prism(bm, arm_outline(0.0), -D - 0.066, -D - 0.005, 0.020, 3)


def arm_edge(bm):
    prism(bm, arm_outline(0.020), -D - 0.030, -D - 0.005, 0.004, 1)


def cap(bm):
    def build(t):
        H.cylinder(t, V((0, 0, 0.225)), 0.172, 0.17, segments=32)
        H.cylinder(t, V((0, 0, 0.318)), 0.172, 0.02, segments=32, radius2=0.145)
        for k in range(16):
            a = 2 * math.pi * k / 16
            H.box(t, V((0.172 * math.cos(a), 0.172 * math.sin(a), 0.225)), V((0.034, 0.030, 0.150)), Matrix.Rotation(a, 4, "Z"))
    along(bm, build)


def name(bm):
    # on the back, on the bottom strip under the window
    B.add_text(bm, "TITAN FUEL", 0.105, 0.008, lambda x, up, d: V((-x, D - 0.004 + d, 0.066 + up)))


B.piece("TitanCan_Body", GOLD, body)
B.piece("TitanCan_Frame", DEEP, frame)
B.piece("TitanCan_Fuel", FUEL, fuel)
B.piece("TitanCan_Arm", ARM, arm)
B.piece("TitanCan_Edge", DEEP, arm_edge)
B.piece("TitanCan_Text", DEEP, name)
B.piece("TitanCan_Cap", GOLD, cap)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
bpy.context.view_layer.update()
if argv:
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(argv[0]))
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in B.coll.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.abspath(argv[1]), export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
print("TITAN CAN BUILT:", {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in B.coll.objects})
print("MOUTH", NECK + UP * 0.15, "UP", UP, {ob.name: ([round(c, 3) for c in ob.location], [round(c, 3) for c in ob.dimensions]) for ob in B.coll.objects})

if len(argv) >= 3:  # a picture, backfaces culled as Roblox does
    scene = bpy.context.scene
    for m in (GOLD, DEEP, FUEL, ARM):
        m.use_backface_culling = True
    world = bpy.data.worlds.new("W"); scene.world = world; world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.37, 0.42, 1)
    for at, power in (((-3, -4, 5), 420), ((4, -3, 2), 200), ((0, 4, 4), 260)):
        lamp = bpy.data.lights.new("L", "AREA"); lamp.energy, lamp.size = power, 2.5
        ob = bpy.data.objects.new("L", lamp); ob.location = at; scene.collection.objects.link(ob)
        ob.rotation_euler = (V((0, 0, 0.7)) - V(at)).to_track_quat("-Z", "Y").to_euler()
    cam = bpy.data.objects.new("C", bpy.data.cameras.new("C")); scene.collection.objects.link(cam); scene.camera = cam
    cam.data.lens = 60
    scene.render.resolution_x = scene.render.resolution_y = 520
    for i, at in enumerate(((1.3, -4.2, 1.9), (-2.4, 3.6, 1.7))):
        cam.location = at
        cam.rotation_euler = (V((0, 0, 0.74)) - V(at)).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.abspath(argv[2]) + "_%d.png" % i
        bpy.ops.render.render(write_still=True)
