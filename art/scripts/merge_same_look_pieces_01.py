"""
merge_same_look_pieces_01.py  (performance pass 2026-12-20, user chose "Plan A")

Joins pieces of one item that the game ALWAYS paints the same (same colour, material, shadow and collision in every
placed copy and in every colourway of StarterGymConfig.PropColourways; found in Studio) into one piece, so the item
uses fewer different meshes. The look in the game does not change: the joined piece keeps the FIRST name of its group,
and the game paints that name exactly as it painted all of them.

    blender -b art/blender/<Pack>.blend --python art/scripts/merge_same_look_pieces_01.py -- <plan.json> <out.blend> <out.glb>

plan.json: {"merges": [["TricepPulldown_Bar", "TricepPulldown_Rod"], ...]}  (the first name of each group is kept)

Refuses (changes nothing, exit code 1) when a piece is missing, a group mixes Blender materials, or a joined piece
would show see-through gaps in Roblox (prop_helpers.check_winding). Writes a NEW .blend (the old one stays as it is)
and exports every mesh of the pack (not the "Preview" collection) to the .glb like the pack's build scripts do
(GLB, modifiers applied). Run check_models.py on the new .blend afterwards: it must end with CHECK PASSED.
"""
import json
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as H  # noqa: E402


def fail(message):
    print("MERGE FAILED:", message)
    sys.exit(1)


def recentre(ob):
    """Origin at the bounds centre (as prop_helpers.Builder.finish leaves every piece)."""
    mesh = ob.data
    lo = Vector([min(v.co[i] for v in mesh.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in mesh.vertices) for i in range(3)])
    centre = (lo + hi) / 2
    mesh.transform(Matrix.Translation(-centre))
    ob.matrix_world = ob.matrix_world @ Matrix.Translation(centre)


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    plan_path, out_blend, out_glb = args
    with open(plan_path, encoding="utf-8") as f:
        plan = json.load(f)
    groups = plan["merges"]
    # check everything before changing anything
    for group in groups:
        obs = [bpy.data.objects.get(name) for name in group]
        if any(ob is None or ob.type != "MESH" for ob in obs):
            fail(f"missing piece in {group}")
        mats = {tuple(s.material.name if s.material else "-" for s in ob.material_slots) for ob in obs}
        if len(mats) != 1:
            fail(f"{group} mix Blender materials {sorted(mats)}")
    view_layer = bpy.context.view_layer
    for group in groups:
        obs = [bpy.data.objects[name] for name in group]
        keep = obs[0]
        for ob in obs:
            if ob.data.users > 1:
                ob.data = ob.data.copy()
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        view_layer.objects.active = keep
        with bpy.context.temp_override(active_object=keep, selected_editable_objects=obs, selected_objects=obs):
            bpy.ops.object.join()
        keep.name = group[0]
        keep.data.name = group[0]
        recentre(keep)
        H.check_winding(keep)
        tris = sum(len(p.vertices) - 2 for p in keep.data.polygons)
        print(f"JOINED {' + '.join(group)} -> {keep.name} ({tris} triangles)")
    bpy.ops.wm.save_as_mainfile(filepath=out_blend, copy=False)
    # Some pack files keep their collection switched off in the view layer (SBarProps_01): an object outside the view
    # layer can't be selected, and the export would come out EMPTY. Switch them on (not saved) before selecting.
    def include(layer):
        layer.exclude = False
        for child in layer.children:
            include(child)

    include(view_layer.layer_collection)
    for coll in bpy.data.collections:
        coll.hide_viewport = False  # (SBarProps_01's collection is "disabled in viewports": nothing in it selects)
        coll.hide_select = False
    bpy.ops.object.select_all(action="DESELECT")
    exported = 0
    for ob in bpy.data.objects:
        if ob.type == "MESH" and not ob.name.startswith("Preview") and not any(c.name == "Preview" for c in ob.users_collection):
            if view_layer.objects.get(ob.name) is None:
                bpy.context.scene.collection.objects.link(ob)  # (its collection isn't in the scene)
            ob.hide_select = False
            ob.hide_set(False)
            ob.hide_viewport = False
            ob.select_set(True)
            if not ob.select_get():
                fail(f"{ob.name} could not be selected for the export")
            exported += 1
    bpy.ops.export_scene.gltf(filepath=out_glb, export_format="GLB", use_selection=True, export_apply=True)
    if os.path.getsize(out_glb) < 1024:
        fail(f"{out_glb} came out empty")
    print(f"MERGE DONE: {len(groups)} groups joined; {exported} pieces exported to {out_glb}; saved {out_blend}")


main()
