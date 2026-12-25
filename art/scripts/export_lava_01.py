"""Exports the Lava cutscene's models for uploading: one GLB from one .blend, every mesh under its own name, with its painted
colours (the rock's scorch marks and the lava's glow are painted on its points; there are no pictures).

    blender -b art/blender/LavaForge_01.blend --python art/scripts/export_lava_01.py -- art/exports/LavaForge_01.glb
ROBLOX TURNS a GLB half a turn about the vertical as it takes it in (seen 2026-12-08 and again 2026-12-23), so the whole
file is turned half a turn here first, and arrives the way the scene's code expects.
ROBLOX READS A GLB'S PAINTED COLOURS AS THEY STAND, without the conversion the format asks for, so they arrive about four
times too dark (measured in Studio 2026-12-23): they are written here as the numbers Roblox should show.
Run check_models.py on the .blend first. Upload: art/scripts/upload_group_images.py art/ui/lava/lava_uploads.json
"""
import math
import os
import sys

import bpy
from mathutils import Matrix

out = os.path.abspath(sys.argv[sys.argv.index("--") + 1])
bpy.ops.object.select_all(action="DESELECT")
names = []
for o in bpy.data.objects:
    if o.type == "MESH":
        o.hide_set(False)
        o.select_set(True)
        names.append(o.name)
        if o.data.color_attributes:
            o.data.color_attributes.active_color_index = 0
            for point in o.data.color_attributes[0].data:
                point.color = tuple(point.color_srgb)
turn = Matrix.Rotation(math.pi, 4, "Z")
seen = set()
for o in bpy.context.selected_objects:
    assert o.data not in seen, o.name + " shares its mesh"
    seen.add(o.data)
    o.data.transform(turn)
    o.matrix_world = turn @ o.matrix_world @ turn.inverted()
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True, export_materials="NONE",
                          export_vertex_color="ACTIVE", export_texcoords=True)
print("EXPORTED", len(names), ", ".join(names))
