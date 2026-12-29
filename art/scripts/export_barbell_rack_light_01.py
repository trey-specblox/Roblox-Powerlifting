# Exports art/blender/Barbell_RackLight.blend as the GLB that is uploaded to Roblox (models.Barbell_RackLight in
# art/materials/materials.json).
#
#   blender -b art/blender/Barbell_RackLight.blend --python art/scripts/export_barbell_rack_light_01.py -- art/exports/Barbell_RackLight.glb
#
# The .blend is NOT changed (nothing is saved). The GLB has the same part names, places and directions as
# Barbell_02B.glb, so the game can use either bar the same way.
import sys

import bpy

out = sys.argv[sys.argv.index("--") + 1]
for o in bpy.data.objects:
    o.select_set(o.type == "MESH")
    if o.type == "MESH":
        print("PART", o.name, [round(v, 3) for v in o.location], [m.name for m in o.data.materials if m])
r = bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_cameras=False, export_lights=False, export_animations=False)
print("EXPORT", r, out)
