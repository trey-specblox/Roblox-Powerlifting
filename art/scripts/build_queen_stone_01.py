"""Brunhild's stone (References/Brunhild Study.md: in the old legend she throws a stone many men can hardly carry): a hewn boulder,
its breaks grown over with rose quartz, so it is hers and no builder's rock. Client Meet/QueenMoves plays with it.

1 unit = 1 stud, Z up, front toward -Y, zero = its middle, RADIUS across half.

    blender -b --gpu-backend opengl --python art/scripts/build_queen_stone_01.py
    blender -b art/blender/QueenStone_01.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
    blender -b art/blender/QueenStone_01.blend --python art/scripts/export_lava_01.py -- art/exports/QueenStone_01.glb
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

OUT = os.path.join(HERE, "..", "blender", "QueenStone_01.blend")
PREVIEW = os.path.join(HERE, "..", "previews", "QueenStone_01.png")
RADIUS = 2.5
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("QueenStone")
M = {n: ph.material("Queen" + n, c, roughness=r) for n, c, r in (("Rock", (0.45, 0.42, 0.46), 0.9), ("Quartz", (0.95, 0.5, 0.65), 0.2))}
rng = random.Random(12)

# hewn: a ball cut by flat breaks; three big ones hold the quartz. Straight down it is a flat break too: her palm's rest.
BREAKS = [(Vector((-0.50, -0.78, 0.36)), 0.80), (Vector((0.80, 0.15, 0.58)), 0.80), (Vector((-0.25, 0.85, 0.46)), 0.80)]
CUTS = [(n.normalized(), far) for n, far in BREAKS] + [(Vector((0, 0, -1)), 0.90)]
while len(CUTS) < 30:
    n = Vector([rng.gauss(0, 1) for _ in range(3)]).normalized()
    if all(n.dot(m) < 0.86 for m, _ in CUTS):
        CUTS.append((n, rng.uniform(0.88, 0.97)))


def reach(d):
    """How far out the rock goes in the direction d."""
    return RADIUS * min(min((far / d.dot(n) for n, far in CUTS if d.dot(n) > 0.05), default=1.02), 1.02)


def rock(bm):
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=RADIUS * 1.02)
    for n, far in CUTS:
        cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * far * RADIUS, plane_no=n, clear_outer=True)
        bmesh.ops.contextual_create(bm, geom=[e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)])
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.14)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(6), verts=bm.verts[:], edges=bm.edges[:])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=0.075, segments=1, affect="EDGES", profile=0.6, clamp_overlap=True)
    big = [f for f in bm.faces if f.calc_area() > 0.25]
    bmesh.ops.poke(bm, faces=big)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


def shard(bm, foot, way, long, fat, turn):
    side = way.cross(Vector((0.3, 0.8, 0.5))).normalized()
    top = way.cross(side).normalized()
    rows = []
    for t, w in ((-0.45, 0.80), (0.10, 1.0), (0.70, 0.92)):
        rows.append([bm.verts.new(foot + way * long * t + (side * math.cos(a) + top * math.sin(a)) * fat * w) for a in (turn + math.tau * k / 6 for k in range(6))])
    faces = [bm.faces.new((p[k], p[(k + 1) % 6], q[(k + 1) % 6], q[k])) for p, q in zip(rows, rows[1:]) for k in range(6)]
    for row, at in ((rows[0], foot - way * long * 0.5), (rows[-1], foot + way * long + side * fat * 0.25)):
        tip = bm.verts.new(at)
        faces += [bm.faces.new((row[k], row[(k + 1) % 6], tip)) for k in range(6)]
    bmesh.ops.recalc_face_normals(bm, faces=faces)


def quartz(bm):
    # a tight cluster grows out of each big break: one long point, shorter ones leaning away round it
    for (n, far), big in zip(CUTS[:3], (1.0, 0.85, 0.9)):
        side = n.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(n)
        for k in range(12):
            b, out = k * 2.4, 0.0 if k == 0 else 0.16 + 0.215 * math.sqrt(k)
            lean = side * math.cos(b) + up * math.sin(b)
            long = big * (1.25 if k == 0 else rng.uniform(0.85, 1.15) * (1.0 - 0.065 * k))
            shard(bm, n * (far * RADIUS - 0.05) + lean * out * big, (n + lean * 0.95 * out).normalized(), long * 0.8, big * (0.30 if k == 0 else rng.uniform(0.19, 0.27)), rng.uniform(0, 1))


build.piece("QueenStone_Rock", M["Rock"], rock)["tri_budget"] = 5200
build.piece("QueenStone_Quartz", M["Quartz"], quartz)


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def stone(p, n):
    """Dark in the breaks, pale on the worn edges, rose where the quartz has grown in."""
    edge = max(0.0, min(1.0, (p.length / reach(p.normalized()) - 0.0)))
    flat = max(n.dot(m) for m, _ in CUTS)
    c = mix((0.80, 0.74, 0.79), (0.40, 0.36, 0.43), (flat - 0.94) / 0.055) if edge else (0, 0, 0)
    c = mix(c, tuple(v * 0.72 for v in c), 0.5 - 0.5 * n.z)
    for m, far in CUTS[:3]:
        off = (p - m * p.dot(m)).length if p.dot(m) > far * RADIUS - 0.12 else 9
        c = mix((0.86, 0.36, 0.52), c, (off - 0.75) / 0.7)
    return c


HOW = {"QueenStone_Rock": stone, "QueenStone_Quartz": lambda p, n: mix((0.80, 0.22, 0.42), (1.0, 0.80, 0.87), (p.length - RADIUS * 0.84) / 0.85 + 0.18 * n.z)}
for o in list(build.coll.objects):
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*(max(0.0, min(1.0, c)) ** 2.2 for c in HOW[o.name](o.matrix_basis @ v.co, v.normal)), 1.0)
    o.data.color_attributes.active_color = layer
for o in build.coll.objects:
    o.data.polygons.foreach_set("use_smooth", [False] * len(o.data.polygons))          # (hewn: every break is flat)
for m in M.values():
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
    m.use_backface_culling = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
for o in build.coll.objects:
    print("PIECE", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(v, 2) for v in o.dimensions])

scene = bpy.context.scene
scene.world = bpy.data.worlds.new("Preview")
scene.world.use_nodes = True
next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.5, 0.5, 0.55, 1)
sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
sun.data.energy = 3.0
sun.rotation_euler = (math.radians(50), math.radians(12), math.radians(25))
scene.collection.objects.link(sun)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 7
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x = scene.render.resolution_y = 520
scene.view_settings.view_transform = "Standard"
for name, eye in (("front", (-3, -12, 3)), ("back", (5, 12, 2)), ("low", (2, -10, -7))):
    camera.location = Vector(eye)
    camera.rotation_euler = (-Vector(eye)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.abspath(PREVIEW.replace(".png", "_" + name + ".png"))
    bpy.ops.render.render(write_still=True)
