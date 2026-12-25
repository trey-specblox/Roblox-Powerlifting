# Pictures of a gym person's clothes (build_gym_looks_01.py) from four sides, on their body, one-sided faces as in Roblox.
#   blender -b --gpu-backend opengl art/blender/GymLook_<LOOK>_01.blend --python art/scripts/preview_gym_look.py -- <out.png>
import math
import sys

import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1]
scene = bpy.context.scene
for m in bpy.data.materials:
    m.use_backface_culling = True
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_backface_culling = True
scene.display.shading.show_cavity = True
camera = bpy.data.objects.new("LookCamera", bpy.data.cameras.new("LookCamera"))
camera.data.type, camera.data.ortho_scale = "ORTHO", 6.4
scene.collection.objects.link(camera)
scene.camera = camera
scene.render.resolution_x, scene.render.resolution_y = 520, 760
for i, a in enumerate((0, 40, 90, 180)):
    way = Vector((math.sin(math.radians(a)), -math.cos(math.radians(a)), 0.08))
    camera.location = Vector((0, 0, 2.9)) + way * 20
    camera.rotation_euler = (-way).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = out.replace(".png", "%d.png" % i)
    bpy.ops.render.render(write_still=True)
