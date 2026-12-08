# RobuxSymbol_01: the big golden Robux symbol that floats over the Champions Walk's "MOST ROBUX SPENT" board in place
# of the golden barbell (user 2026-12-08: "for the Roblox leaderboard have the barbell be replaced with a big robux
# symbol that has robux vfx"; ChampionsWalk.luau floats and turns it, the Robux that fly out of it are particles).
#
#   RobuxSymbol   a thick medallion standing upright, the Robux mark on both faces: a hexagon ring with rounded
#                 corners (Ring), a smaller solid hexagon inside it with a square hole right through (Core), and a
#                 thin sunk plate joining the two (Web), so nothing hangs loose. 6.0 tall, 5.3 wide, 0.9 thick.
#
# 1 unit = 1 stud; it stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game paints
# it (StarterGymConfig.PropColourways.RobuxSymbol).
#
#   blender -b --python art/scripts/build_robux_symbol_01.py -- <out.blend> <out.glb> <preview.png>
# Then: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("RobuxSymbol_01")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness)


GOLD = mat("RS_Gold", (255, 204, 72), metallic=0.95, roughness=0.25)  # (StarterGymConfig CwGold)
GOLD_DEEP = mat("RS_GoldDeep", (226, 160, 34), metallic=0.95, roughness=0.3)  # (CwGoldDeep: the sunk plate)

MID_Z = 3.0  # the symbol's middle: it stands on z = 0 (it floats in the game)
HALF = 3.0  # the ring's point above the middle (the hexagon stands on a point, like the Robux mark)
RING_WALL = 0.44
RING_R = 0.5  # the ring's outer corner rounding
CORE_HALF = 1.95
CORE_R = 0.36
HOLE = 1.16  # the square hole's side
RING_T, CORE_T, WEB_T = 0.7, 0.9, 0.26  # thicknesses, front to back
CORNER_STEPS = 6


def hexagon(half, corner, inset=0.0):
    """The outline (x, z) of a hexagon standing on a point, `half` from its middle to a point, its corners rounded
    with radius `corner`; `inset` moves every side that far inward (the rounding shrinks with it)."""
    cos30 = math.cos(math.radians(30))
    apothem = (half - corner) * cos30 + corner - inset
    corner = max(corner - inset, 0.06)
    reach = (apothem - corner) / cos30  # the middle of each corner's arc
    points = []
    for k in range(6):
        middle = math.radians(90 + 60 * k)
        cx, cz = reach * math.cos(middle), reach * math.sin(middle)
        for step in range(CORNER_STEPS + 1):
            a = middle + math.radians(-30 + 60 * step / CORNER_STEPS)
            points.append((cx + corner * math.cos(a), cz + corner * math.sin(a)))
    return points


def square(side):
    h = side / 2
    return [(-h, -h), (h, -h), (h, h), (-h, h)]


def slab(bm, loops, thickness):
    """A flat piece `thickness` thick (centred on y = 0) whose face is the area between the (x, z) outlines in
    `loops`: one outline is a solid shape, two make a shape with a hole."""
    tmp = bmesh.new()
    edges = []
    for loop in loops:
        verts = [tmp.verts.new((x, -thickness / 2, MID_Z + z)) for x, z in loop]
        edges += [tmp.edges.new((verts[i], verts[(i + 1) % len(verts)])) for i in range(len(verts))]
    filled = bmesh.ops.triangle_fill(tmp, edges=edges, use_beauty=True)
    faces = [g for g in filled["geom"] if isinstance(g, bmesh.types.BMFace)]
    ext = bmesh.ops.extrude_face_region(tmp, geom=faces)
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, thickness, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def ring(bm):
    slab(bm, [hexagon(HALF, RING_R), hexagon(HALF, RING_R, RING_WALL)], RING_T)


def core(bm):
    slab(bm, [hexagon(CORE_HALF, CORE_R), square(HOLE)], CORE_T)


def web(bm):
    # From just inside the core's edge to just inside the ring's wall: its ends are hidden in both.
    slab(bm, [hexagon(HALF, RING_R, RING_WALL - 0.12), hexagon(CORE_HALF, CORE_R, 0.12)], WEB_T)


objects = [
    B.piece("RobuxSymbol_Ring", GOLD, ring),
    B.piece("RobuxSymbol_Core", GOLD, core),
    B.piece("RobuxSymbol_Web", GOLD_DEEP, web),
]

for ob in objects:
    print("PIECE %s: %d triangles, size %s" % (ob.name, sum(len(p.vertices) - 2 for p in ob.data.polygons),
                                              tuple(round(d, 2) for d in ob.dimensions)))

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    # Pictures on the processor (Cycles): this PC's graphics-card renders crash. Drawn one-sided, as Roblox draws: a
    # face seen from behind is left out, so an inside-out piece would show as a hole.
    scene = bpy.context.scene
    for m in (GOLD, GOLD_DEEP):
        tree = m.node_tree
        bsdf = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        geometry = tree.nodes.new("ShaderNodeNewGeometry")
        clear = tree.nodes.new("ShaderNodeBsdfTransparent")
        mix = tree.nodes.new("ShaderNodeMixShader")
        tree.links.new(geometry.outputs["Backfacing"], mix.inputs[0])
        tree.links.new(bsdf.outputs[0], mix.inputs[1])
        tree.links.new(clear.outputs[0], mix.inputs[2])
        tree.links.new(mix.outputs[0], out.inputs["Surface"])
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64
    scene.cycles.use_denoising = True
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (0.42, 0.5, 0.62, 1)
    background.inputs[1].default_value = 1.0
    for name, rot, energy in (("Key", (55, 0, -35), 3.5), ("Fill", (70, 0, 150), 1.2), ("Top", (0, 0, 0), 1.0)):
        light = bpy.data.objects.new(name, bpy.data.lights.new(name, "SUN"))
        light.data.energy = energy
        light.rotation_euler = tuple(math.radians(a) for a in rot)
        scene.collection.objects.link(light)
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 50
    scene.render.resolution_x, scene.render.resolution_y = 760, 760
    root, ext = os.path.splitext(argv[2])
    target = Vector((0, 0, MID_Z))
    for suffix, eye in (("_Front", (0, -16, 3.4)), ("_Quarter", (10, -12, 5)), ("_Side", (16, -1.5, 3.6)),
                        ("_Back", (-9, 13, 2))):
        camera.location = Vector(eye)
        camera.rotation_euler = (target - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
