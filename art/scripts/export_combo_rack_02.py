# Exports art/blender/ComboRack_02.blend as the GLB that is uploaded to Roblox (models.ComboRack_02 in
# art/materials/materials.json).
#
#   blender -b art/blender/ComboRack_02.blend --python art/scripts/export_combo_rack_02.py -- art/exports/ComboRack_02.glb
#
# The .blend is NOT changed (nothing is saved). NO turn is applied: Roblox's own GLB import turns a model half a turn
# about the vertical (measured 2026-12-08 on the first upload, which was turned here as well and so arrived the wrong
# way round), so Blender X / Y / Z arrive as Roblox -X / Z / Y with unrotated parts: exactly the rack's own frame
# (StationLayout: the open front is -Z), as ComboRack_01. RackConfigurator takes the rack's frame from its centre posts'
# own CFrame, so the parts must arrive unrotated; any rotation an object has is therefore put into its mesh first.
import sys

import bpy
from mathutils import Matrix

out = sys.argv[sys.argv.index("--") + 1]
for o in bpy.data.objects:
    o.select_set(o.type == "MESH")
    if o.type == "MESH":
        world = o.matrix_world.copy()
        o.data.transform(Matrix.Translation(-world.translation) @ world)
        o.matrix_world = Matrix.Translation(world.translation)
bpy.context.view_layer.update()
r = bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True, export_yup=True,
                              export_cameras=False, export_lights=False, export_animations=False)
print("EXPORT", r, out)
