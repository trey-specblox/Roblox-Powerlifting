# Pictures of a bar skin. blender -b --gpu-backend opengl art/bars/<skin>/Bar_<skin>_01.blend --python art/scripts/render_bar_skins_01.py -- <check|icon> <out.png>
#   check: the whole bar with a red and a blue plate a side, its end up close, and the grip up close (stacked)
#   icon:  the Inventory's picture, the end of the bar three-quarter, on nothing
import math
import os
import sys

import bpy
from mathutils import Vector

mode, out = sys.argv[sys.argv.index("--") + 1:][:2]
scene = bpy.context.scene
HERE = os.path.dirname(os.path.abspath(__file__))
for m in bpy.data.materials:
    m.use_backface_culling = True
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.film_transparent = mode == "icon"
scene.eevee.taa_render_samples = 48
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.6, 0.66, 0.76, 1)
bg.inputs[1].default_value = 0.7


def look(ob, at):
    ob.rotation_euler = (Vector(at) - ob.location).to_track_quat("-Z", "Y").to_euler()


def lamp(energy, loc, size, at):
    d = bpy.data.lights.new("L", "AREA")
    d.energy, d.size = energy, size
    ob = bpy.data.objects.new("L", d)
    ob.location = loc
    scene.collection.objects.link(ob)
    look(ob, at)


cam = bpy.data.objects.new("C", bpy.data.cameras.new("C"))
scene.collection.objects.link(cam)
scene.camera = cam


def shot(path, loc, at, w, h, ortho=None, lens=50):
    cam.location = loc
    look(cam, at)
    cam.data.type = "ORTHO" if ortho else "PERSP"
    if ortho:
        cam.data.ortho_scale = ortho
    cam.data.lens = lens
    scene.render.resolution_x, scene.render.resolution_y = w, h
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


bar = bpy.data.objects["BarSkin"]
if mode == "check":
    with bpy.data.libraries.load(os.path.join(HERE, "..", "blender", "Barbell_02.blend")) as (src, dst):
        dst.objects = ["Plate_25", "Plate_20", "Collar_Lock"]
    x = 3.31
    for ob in dst.objects:
        wide = ob.dimensions.x
        for side in (1, -1):
            c = ob.copy()
            scene.collection.objects.link(c)
            c.location = (side * (x + wide / 2), 0, 0.056 if "Collar" in ob.name else 0)
            c.rotation_euler = (0, 0, math.pi if side == 1 else 0)
        x += wide
    lamp(900, (3, -7, 7), 4, (0, 0, 0))
    lamp(500, (9, -4, 4), 3, (4, 0, 0))
    lamp(300, (-4, 5, 3), 4, (0, 0, 0))
    shot(out.replace(".png", "_a.png"), (1.5, -15, 3), (0.2, 0, 0), 1400, 380, lens=46)
    shot(out.replace(".png", "_b.png"), (8.0, -3.6, 1.6), (4.2, 0, 0), 700, 520, lens=60)
    shot(out.replace(".png", "_c.png"), (2.2, -3.2, 1.3), (2.6, 0, 0), 700, 520, lens=50)
else:
    bar.rotation_euler = (0, math.radians(-24), math.radians(-52))
    bpy.context.view_layer.update()
    at = bar.matrix_world @ Vector((4.35, 0, 0))
    lamp(330, at + Vector((3, -4, 5)), 2.5, at)
    lamp(160, at + Vector((-4, -2, -1)), 3, at)
    shot(out, at + Vector((0, -7, 0.4)), at, 512, 512, ortho=2.05)
