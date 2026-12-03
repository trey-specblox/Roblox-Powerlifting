# Preview of the gym's new outside (GymExterior_02.blend) on a stand-in gym (grey walls, the old roof slabs, the
# lobby's glass front), with the forecourt and lawn, rendered in EEVEE with one-sided faces (as Roblox draws them).
# Game coordinates: a game point (X, Y, Z) is Blender (-X, Z, Y).
#
#   blender -b --python art/scripts/preview_gym_exterior.py -- <out_dir>

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
out_dir = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out_dir, exist_ok=True)
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

with bpy.data.libraries.load(os.path.join(ROOT, "art", "blender", "GymExterior_02.blend"), link=False) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith("Gym")]
scene = bpy.context.scene
coll = bpy.data.collections.new("Preview")
scene.collection.children.link(coll)
for ob in dst.objects:
    if ob is not None:
        coll.objects.link(ob)
        ob.matrix_world = ob.matrix_basis


def G(x, y, z):
    return Vector((-x, z, y))


def material(name, rgb, alpha=1.0, emission=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*[(c / 255) ** 2.2 for c in rgb], 1)
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    m.use_backface_culling = True
    return m


def block(name, lo, hi, mat):
    a, b = G(*lo), G(*hi)
    lo_b = Vector(map(min, a, b))
    hi_b = Vector(map(max, a, b))
    mesh = bpy.data.meshes.new(name)
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((lo_b + hi_b) / 2) @ Matrix.Diagonal((*(hi_b - lo_b), 1)))
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(mat)
    ob = bpy.data.objects.new(name, mesh)
    coll.objects.link(ob)
    return ob


grey = material("PrevWall", (200, 200, 196))
lobby = material("PrevLobbyGlass", (190, 214, 226), alpha=0.5)
lawn = material("PrevLawn", (96, 140, 70))
slab = material("PrevSlab", (210, 208, 202))
# The stand-in gym: walls (just inside the skin), the lobby's glass front, a floor, and the forecourt and lawn.
block("PreviewWallFront", (-126, 0, -37), (126, 28, -36), grey)
block("PreviewWallBack", (-126, 0, 106.1), (126, 28, 107.1), grey)
block("PreviewWallL", (125, 0, -37), (126, 28, 107.1), grey)
block("PreviewWallR", (-126, 0, -37), (-125, 28, 107.1), grey)
block("PreviewLobbyHole", (-45, 0, -37.05), (45, 13, -36.95), lobby)
block("PreviewLawn", (-400, -1, -300), (400, 0, 300), lawn)
block("PreviewForecourt", (-80, 0, -110), (80, 0.16, -37.06), slab)

for m in bpy.data.materials:
    if m.name in ("GE_Glass", "GE_Sky"):
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Alpha"].default_value = 0.9 if m.name == "GE_Glass" else 0.45
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
    m.use_backface_culling = True

try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.eevee.taa_render_samples = 32
scene.render.resolution_x, scene.render.resolution_y = 1400, 800
scene.view_settings.view_transform = "AgX"
world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.62, 0.68, 0.8, 1)
bg.inputs["Strength"].default_value = 0.8
sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
sun.data.energy = 3.2
sun.data.color = (1.0, 0.88, 0.74)
sun.rotation_euler = (math.radians(58), 0, math.radians(-150))
coll.objects.link(sun)
camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
coll.objects.link(camera)
scene.camera = camera
camera.data.clip_end = 3000


def shot(name, eye, target, lens=24):
    camera.location = G(*eye)
    camera.data.lens = lens
    camera.rotation_euler = (G(*target) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)


shot("GE_Front", (0, 9, -125), (0, 20, 0), lens=22)
shot("GE_Entrance", (-30, 6, -78), (0, 14, -37), lens=24)
shot("GE_Corner", (-230, 110, -175), (0, 20, 30), lens=28)
shot("GE_Roof", (160, 150, 230), (0, 30, 30), lens=26)
shot("GE_Side", (-220, 10, 20), (-126, 18, 35), lens=24)
print("DONE")
