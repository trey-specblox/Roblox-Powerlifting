# An icon of a plate design for the Inventory and the battle pass: its 25 plate turned three-quarter with a small one in
# front, on nothing (transparent). Backface culling on, as Roblox draws.
#   blender -b --gpu-backend opengl art/plates/Ice/Plates_Ice_01.blend --python art/scripts/render_plate_icons_01.py -- <out.png>
import math
import sys

import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
scene = bpy.context.scene
for ob in scene.objects:
    ob.hide_render = True


def copy(name, loc, rot):
    ob = bpy.data.objects.new("Icon", bpy.data.objects[name].data)
    ob.location, ob.rotation_euler = loc, rot
    scene.collection.objects.link(ob)
    return ob


# (the lettered face looks toward -X in the mesh; the camera stands there)
copy("Plate_25", (0, 0, 0), (0, 0, math.radians(-24)))
copy("Plate_5", (-0.75, -0.62, -0.58), (0, 0, math.radians(-24)))
for m in bpy.data.materials:
    m.use_backface_culling = True
for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
    try:
        scene.render.engine = eng
        break
    except TypeError:
        continue
scene.view_settings.view_transform = "Standard"
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.eevee.taa_render_samples = 64
world = bpy.data.worlds.new("IconWorld")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.6, 0.66, 0.76, 1)
bg.inputs[1].default_value = 0.75


def look(ob, at):
    ob.rotation_euler = (Vector(at) - ob.location).to_track_quat("-Z", "Y").to_euler()


for energy, loc, size in ((420, (-4, -3, 5), 2.5), (180, (-3, 5, 1), 3.0)):
    d = bpy.data.lights.new("IconLamp", "AREA")
    d.energy, d.size = energy, size
    ob = bpy.data.objects.new("IconLamp", d)
    ob.location = loc
    scene.collection.objects.link(ob)
    look(ob, (0, 0, 0))
cam = bpy.data.objects.new("IconCam", bpy.data.cameras.new("IconCam"))
cam.location = (-6.5, 0, 0.7)
scene.collection.objects.link(cam)
look(cam, (0, -0.06, -0.06))
cam.data.type = "ORTHO"
cam.data.ortho_scale = 2.35
scene.camera = cam
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.filepath = out
bpy.ops.render.render(write_still=True)
