# Builds Campus_Trees: the campus trees and planting, made of leaf cards (2026-12-02, campus redo step 2;
# References/Realistic Map Study.md step 18: "blobs -> crowns of leaf cards"; the user: trees and planting that block
# the view of open sky and flat ground, "I want players to want to step outside just to look").
#
#   ShadeTree   36-stud broadleaf: a trunk splitting into spreading limbs, a wide crown of leaf-twig cards.
#   RoundTree   24-stud broadleaf with a short trunk and a rounder, denser crown (paths, the plaza, planters).
#   PineTree    34-stud conifer: whorls of drooping branches carrying needle-spray cards (the treeline).
#   Hedge       8 x 2.6 x 3 clipped hedge: a dark core box covered in small-leaf cards (laid end to end).
#   Shrub       round bush: a dark core with small-leaf cards all round.
#   BedPlants   the flower bed's planting: tufts of strap leaves and flowers on crossed cards (fits FlowerBed).
#
# Branches are grown with the Roblox Maps kit's tree grower (fwjelaa: kit/blender/tree.py, the user's kit in
# D:\Powerlifting Roblox Extras\RobloxKits). Leaves, needles and bark are our own drawings
# (art/scripts/make_foliage_textures.py -> art/materials/campus_foliage). Every card is two faces back to back, as
# Roblox draws one side only. Pieces: "<Item>_Bark" (the game gives it the Campus_Bark MaterialVariant),
# "<Item>_Leaves"/"<Item>_Needles" (the game puts a see-through SurfaceAppearance on them, ServerStorage.CampusLooks),
# "<Item>_Core" (plain dark green). The exported GLB carries plain colours only (no pictures).
#
#   blender -b --python art/scripts/build_campus_trees.py -- <out.blend> <out.glb> <preview.png>
# Then, before uploading: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
KIT = r"D:\Powerlifting Roblox Extras\RobloxKits\Roblox-Maps-by-fwjelaa\Roblox-Maps-by-fwjelaa\kit\blender"
sys.path.insert(0, KIT)
import tree as kit_tree  # noqa: E402

TEX = os.path.join(ROOT, "art", "materials", "campus_foliage")

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
coll = bpy.data.collections.get("Campus_Trees") or bpy.data.collections.new("Campus_Trees")
if coll.name not in bpy.context.scene.collection.children:
    bpy.context.scene.collection.children.link(coll)


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def flat_mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*[linear(c) for c in rgb], 1)
    bsdf.inputs["Roughness"].default_value = 0.9
    m.diffuse_color = (*[linear(c) for c in rgb], 1)
    return m


def image_mat(name, file, alpha):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    img = nodes.new("ShaderNodeTexImage")
    img.image = bpy.data.images.load(os.path.join(TEX, file), check_existing=True)
    links.new(img.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha:
        links.new(img.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.85
    m.use_backface_culling = True
    return m


LEAF_MAT = image_mat("Campus_LeafCards", "LeafCards.png", True)
NEEDLE_MAT = image_mat("Campus_NeedleCards", "NeedleCards.png", True)
BARK_MAT = image_mat("Campus_Bark", "Bark.png", False)
CORE_MAT = flat_mat("Campus_LeafCore", (40, 70, 34))
# What the GLB carries instead (Roblox gets plain colours; the game adds the pictures).
EXPORT_COLOURS = {"Campus_LeafCards": (78, 118, 46), "Campus_NeedleCards": (46, 76, 40), "Campus_Bark": (96, 78, 64),
                  "Campus_LeafCore": (40, 70, 34)}

QUAD = {0: (0.0, 0.5), 1: (0.5, 0.5), 2: (0.0, 0.0), 3: (0.5, 0.0)}  # atlas square -> (u0, v0), each 0.5 wide


def card(bm, uvl, centre, normal, up, width, height, uv_rect):
    """A see-through card: two faces back to back. `up` is the picture's up (the twig's base at the bottom)."""
    side = normal.cross(up)
    if side.length < 1e-4:
        side = normal.orthogonal()
    side.normalize()
    top = side.cross(normal).normalized()
    w, h = width / 2, height / 2
    corners = [centre - side * w - top * h, centre + side * w - top * h, centre + side * w + top * h,
               centre - side * w + top * h]
    u0, v0, du, dv = uv_rect
    uvs = [(u0, v0), (u0 + du, v0), (u0 + du, v0 + dv), (u0, v0 + dv)]
    vs = [bm.verts.new(c) for c in corners]
    f = bm.faces.new(vs)
    for loop, uv in zip(f.loops, uvs):
        loop[uvl].uv = uv
    vs2 = [bm.verts.new(c) for c in reversed(corners)]
    f2 = bm.faces.new(vs2)
    for loop, uv in zip(f2.loops, list(reversed(uvs))):
        loop[uvl].uv = uv


def quad_rect(q):
    u0, v0 = QUAD[q]
    return (u0, v0, 0.5, 0.5)


def finish(name, bm, mat, smooth):
    bm.normal_update()
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    coll.objects.link(obj)
    return obj


def tris(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


objects = []

# ---------------------------------------------------------------------------------------------- broadleaf trees
SHADE_LEVELS = [
    {"sides": 10, "segs": 9, "kids": 5, "len": 0.78, "rad": 0.6, "gnarl": 0.1, "taper": 0.55, "from": 0.45},
    {"sides": 7, "segs": 7, "kids": 4, "len": 0.6, "rad": 0.55, "gnarl": 0.22, "taper": 0.75, "from": 0.3},
    {"sides": 4, "segs": 4, "kids": 3, "len": 0.5, "rad": 0.5, "gnarl": 0.3, "taper": 0.8, "from": 0.3},
    {"sides": 3, "segs": 3, "kids": 0, "len": 0.0, "rad": 0.0, "gnarl": 0.35, "taper": 0.9, "from": 0.0},
]
ROUND_LEVELS = [
    {"sides": 9, "segs": 7, "kids": 6, "len": 0.7, "rad": 0.6, "gnarl": 0.12, "taper": 0.6, "from": 0.35},
    {"sides": 6, "segs": 6, "kids": 4, "len": 0.55, "rad": 0.55, "gnarl": 0.25, "taper": 0.75, "from": 0.25},
    {"sides": 4, "segs": 4, "kids": 3, "len": 0.5, "rad": 0.5, "gnarl": 0.3, "taper": 0.8, "from": 0.3},
    {"sides": 3, "segs": 3, "kids": 0, "len": 0.0, "rad": 0.0, "gnarl": 0.35, "taper": 0.9, "from": 0.0},
]


def broadleaf(item, seed, height, levels, trunk_frac, cards_wanted, card_scale, bark_tris):
    detail = 1.0
    while True:
        rng = random.Random(seed)
        kit_tree.LEVELS = levels
        out = []
        radius = height * 0.035
        kit_tree.grow(rng, Vector((0, 0, 0)), Vector((0, 0, 1)), height * trunk_frac, radius, 0, detail, out)
        kit_tree.roots(rng, radius, height, out)
        bark = bmesh.new()
        buv = bark.loops.layers.uv.new("UVMap")
        for pts, rad, sides, cap in out:
            kit_tree.tube(bark, buv, pts, rad, sides, 7.0, cap)
        if sum(len(f.verts) - 2 for f in bark.faces) <= bark_tris or detail < 0.3:
            break
        bark.free()
        detail *= 0.85
    spots = []
    for pts, rad, _sides, _cap in out:
        if rad[0] < radius * 0.22 and pts[-1].z > height * 0.2:  # the twigs: leaves along their outer part
            for i in range(len(pts) // 3, len(pts)):
                spots.append(pts[i])
    leaves = bmesh.new()
    luv = leaves.loops.layers.uv.new("UVMap")
    crown_mid = Vector((0, 0, sum(p.z for p in spots) / max(1, len(spots))))
    for _ in range(cards_wanted):
        p = rng.choice(spots) + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.6, 1))) * height * 0.04
        outward = p - crown_mid
        outward = outward.normalized() if outward.length > 1e-3 else Vector((1, 0, 0))
        nrm = (outward + Vector((rng.uniform(-1, 1), rng.uniform(-1, 1), rng.uniform(-0.3, 1.0)))).normalized()
        up = (Vector((0, 0, 1)) + outward * 0.6).normalized()
        s = height * card_scale * rng.uniform(0.8, 1.15)
        card(leaves, luv, p, nrm, up, s, s, quad_rect(rng.choice((0, 1))))
    # exact height, bottom-centre at the origin (both pieces moved together)
    allv = list(bark.verts) + list(leaves.verts)
    zs = [v.co.z for v in allv]
    sc = height / (max(zs) - min(zs))
    for v in allv:
        v.co *= sc
    lo = Vector((min(v.co.x for v in allv), min(v.co.y for v in allv), min(v.co.z for v in allv)))
    hi = Vector((max(v.co.x for v in allv), max(v.co.y for v in allv), max(v.co.z for v in allv)))
    shift = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    for v in allv:
        v.co -= shift
    return [finish(f"{item}_Bark", bark, BARK_MAT, True), finish(f"{item}_Leaves", leaves, LEAF_MAT, False)]


objects += broadleaf("ShadeTree", 11, 36.0, SHADE_LEVELS, 0.5, 620, 0.14, 1700)
objects += broadleaf("RoundTree", 7, 24.0, ROUND_LEVELS, 0.36, 520, 0.17, 1300)

# ---------------------------------------------------------------------------------------------- PineTree


def pine(item, seed, height, whorls):
    rng = random.Random(seed)
    out = []
    radius = height * 0.028
    trunk = [Vector((rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), height * i / 12)) for i in range(13)]
    out.append((trunk, [radius * (1 - 0.92 * i / 12) for i in range(13)], 8, False))
    kit_tree.roots(rng, radius, height, out)
    sprays = []
    for w in range(whorls):
        z = height * (0.2 + 0.75 * w / whorls)
        length = height * (0.06 + 0.3 * (1 - (z / height)) ** 1.1)
        n = rng.randint(4, 6)
        spin = rng.uniform(0, 2 * math.pi)
        for k in range(n):
            a = spin + 2 * math.pi * k / n + rng.uniform(-0.2, 0.2)
            d = Vector((math.cos(a), math.sin(a), -rng.uniform(0.05, 0.3))).normalized()
            start = Vector((0, 0, z))
            pts = [start + d * length * t + Vector((0, 0, -length * 0.15 * t * t)) for t in (0, 0.5, 1)]
            r0 = radius * 0.18 * (1 - z / height) + 0.04
            out.append((pts, [r0, r0 * 0.6, 0.03], 4, False))
            sprays.append((start, d, length))
    bark = bmesh.new()
    buv = bark.loops.layers.uv.new("UVMap")
    for pts, rad, sides, cap in out:
        kit_tree.tube(bark, buv, pts, rad, sides, 7.0, cap)
    needles = bmesh.new()
    nuv = needles.loops.layers.uv.new("UVMap")
    for start, d, length in sprays:
        for t in (0.3, 0.55, 0.8, 1.0):  # crossed cards along each branch: one lying flat, one standing
            c = start + d * length * t + Vector((0, 0, -length * 0.15 * t * t))
            half = (rng.choice((0.0, 0.5)), 0.0, 0.5, 1.0)
            flat = Quaternion(d, rng.uniform(-0.4, 0.4)) @ Vector((0, 0, 1))
            card(needles, nuv, c, flat, d, length * 0.6, length * 0.95, half)
            stand = Quaternion(d, math.pi / 2 + rng.uniform(-0.3, 0.3)) @ Vector((0, 0, 1))
            card(needles, nuv, c, stand, d, length * 0.48, length * 0.8, half)
    top = Vector((0, 0, height * 0.96))
    for k in range(3):  # the leader at the very top
        a = k * math.pi / 3
        card(needles, nuv, top - Vector((0, 0, height * 0.05)), Vector((math.cos(a), math.sin(a), 0)),
             Vector((0, 0, 1)), height * 0.07, height * 0.14, (0.0, 0.0, 0.5, 1.0))
    # A dark cone inside the branches, so the tree reads dense and you cannot see the sky through its middle.
    core = bmesh.new()
    base_z, top_z = height * 0.2, height * 0.93
    bmesh.ops.create_cone(core, cap_ends=True, cap_tris=False, segments=10, radius1=height * 0.12, radius2=0.2,
                          depth=top_z - base_z, matrix=Matrix.Translation((0, 0, (base_z + top_z) / 2 - height * 0.02)))
    return [finish(f"{item}_Bark", bark, BARK_MAT, True), finish(f"{item}_Needles", needles, NEEDLE_MAT, False),
            finish(f"{item}_Core", core, CORE_MAT, True)]


objects += pine("PineTree", 5, 34.0, 18)

# ---------------------------------------------------------------------------------------------- Hedge
HL, HW, HH = 8.0, 2.6, 3.0
hrng = random.Random(31)


def hedge():
    core = bmesh.new()
    bmesh.ops.create_cube(core, size=1.0, matrix=Matrix.Translation((0, 0, (HH - 0.3) / 2))
                          @ Matrix.Diagonal((HL - 0.5, HW - 0.5, HH - 0.3, 1)))
    leaves = bmesh.new()
    luv = leaves.loops.layers.uv.new("UVMap")
    # Cards over the top and both long sides (the ends meet the next hedge), each turned a little.
    for k in range(9):
        x = -HL / 2 + 0.45 + k * (HL - 0.9) / 8
        for j in (-0.5, 0.5):
            c = Vector((x + hrng.uniform(-0.3, 0.3), j * 1.0, HH - 0.1 + hrng.uniform(-0.1, 0.1)))
            n = Vector((hrng.uniform(-0.3, 0.3), hrng.uniform(-0.3, 0.3), 1)).normalized()
            card(leaves, luv, c, n, Vector((1, 0, 0)), 2.0, 2.0, quad_rect(2))
        for side in (-1, 1):
            for z in (0.55, 1.45, 2.35):
                c = Vector((x + hrng.uniform(-0.3, 0.3), side * (HW / 2 - 0.05), z + hrng.uniform(-0.15, 0.15)))
                n = Vector((hrng.uniform(-0.3, 0.3), side, hrng.uniform(-0.2, 0.4))).normalized()
                card(leaves, luv, c, n, Vector((0, 0, 1)), 2.0, 1.9, quad_rect(2))
    for side in (-1, 1):  # the two ends, so a hedge on its own is closed
        for y in (-0.6, 0.6):
            for z in (0.7, 1.9):
                c = Vector((side * (HL / 2 - 0.05), y, z))
                card(leaves, luv, c, Vector((side, hrng.uniform(-0.2, 0.2), 0.1)).normalized(), Vector((0, 0, 1)),
                     1.8, 1.8, quad_rect(2))
    return [finish("Hedge_Core", core, CORE_MAT, False), finish("Hedge_Leaves", leaves, LEAF_MAT, False)]


objects += hedge()

# ---------------------------------------------------------------------------------------------- Shrub
srng = random.Random(41)


def shrub():
    core = bmesh.new()
    bmesh.ops.create_icosphere(core, subdivisions=2, radius=1.0,
                               matrix=Matrix.Translation((0, 0, 1.15)) @ Matrix.Diagonal((1.7, 1.6, 1.2, 1)))
    leaves = bmesh.new()
    luv = leaves.loops.layers.uv.new("UVMap")
    golden = math.pi * (3 - math.sqrt(5))
    n = 44
    for k in range(n):  # spread evenly over the upper part of an egg shape
        zf = 1 - (k + 0.5) / n * 1.25
        if zf < -0.35:
            continue
        r = math.sqrt(max(0.0, 1 - zf * zf))
        a = k * golden
        nrm = Vector((r * math.cos(a), r * math.sin(a), zf)).normalized()
        c = Vector((nrm.x * 1.85, nrm.y * 1.75, 1.15 + nrm.z * 1.35)) + nrm * srng.uniform(-0.1, 0.15)
        card(leaves, luv, c, (nrm + Vector((srng.uniform(-0.3, 0.3), srng.uniform(-0.3, 0.3), 0.2))).normalized(),
             Vector((0, 0, 1)), srng.uniform(1.6, 2.0), srng.uniform(1.6, 2.0), quad_rect(2))
    return [finish("Shrub_Core", core, CORE_MAT, True), finish("Shrub_Leaves", leaves, LEAF_MAT, False)]


objects += shrub()

# ---------------------------------------------------------------------------------------------- BedPlants
brng = random.Random(51)


def bed_plants():
    leaves = bmesh.new()
    luv = leaves.loops.layers.uv.new("UVMap")
    # Tufts over the bed's soil (FlowerBed: 8 x 4 with 0.35 edging), each three crossed cards.
    for i in range(7):
        for j in range(3):
            c = Vector((-3.0 + i * 1.0 + brng.uniform(-0.25, 0.25), -1.0 + j * 1.0 + brng.uniform(-0.2, 0.2), 0.25))
            h = brng.uniform(1.3, 1.8)
            spin = brng.uniform(0, math.pi)
            for k in range(3):
                a = spin + k * math.pi / 3
                n = Vector((math.cos(a), math.sin(a), 0))
                card(leaves, luv, c + Vector((0, 0, h / 2)), n, Vector((brng.uniform(-0.1, 0.1), 0, 1)).normalized(),
                     h * 1.0, h, quad_rect(3))
    return [finish("BedPlants_Leaves", leaves, LEAF_MAT, False)]


objects += bed_plants()

# Lay the items out in a row for the previews (the game places each by its own bounds).
layout = {"ShadeTree": 0, "RoundTree": 34, "PineTree": 62, "Hedge": 88, "Shrub": 100, "BedPlants": 110}
for ob in objects:
    ob.location.x += layout[ob.name.split("_")[0]]

counts = {}
for ob in objects:
    item = ob.name.split("_")[0]
    counts[item] = counts.get(item, 0) + tris(ob)
print("Campus_Trees triangles per item:", counts, "total", sum(counts.values()))

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 3:
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 35
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            pass
    sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
    sun.data.energy = 4.0
    sun.data.angle = math.radians(3)
    sun.rotation_euler = (math.radians(55), 0, math.radians(-35))
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.use_nodes = True
    bg = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs["Color"].default_value = (0.45, 0.6, 0.85, 1)
    bg.inputs["Strength"].default_value = 0.9
    ground = bpy.data.objects.new("PreviewGround", bpy.data.meshes.new("PreviewGround"))
    gbm = bmesh.new()
    bmesh.ops.create_grid(gbm, x_segments=1, y_segments=1, size=200)
    gbm.to_mesh(ground.data)
    gbm.free()
    ground.data.materials.append(flat_mat("PreviewGrass", (86, 128, 58)))
    ground.location = (60, 0, 0)
    scene.collection.objects.link(ground)
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 700
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_All", (56, -95, 26), (56, 0, 14)),
        ("_Shade", (2, -40, 12), (0, 0, 16)),
        ("_Round", (36, -30, 9), (34, 0, 11)),
        ("_Pine", (64, -40, 12), (62, 0, 16)),
        ("_Low", (100, -16, 6), (99, 0, 1.4)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
if len(argv) >= 2:
    # The GLB gets plain colours (Roblox paints the pieces; the pictures go on as MaterialVariant/SurfaceAppearance).
    for ob in objects:
        m = ob.data.materials[0]
        ob.data.materials[0] = flat_mat(m.name + "_Plain", EXPORT_COLOURS[m.name])
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
print("DONE")
