"""
build_hud_backpack_01.py: a CENTRAL backpack, the INVENTORY button's picture on the bottom menu bar (HudBar).

User 2026-11-29: "replace inventory with like a central themed backpack". Black body with red panels and piping (the
game's CENTRAL gear colours), a front pocket with CENTRAL on it, a top grab handle, zips with pulls, shoulder straps
showing at the sides.

For a RENDERED PICTURE only (render_ui_icons_01.py icon_hud_inventory); not exported to Roblox as a mesh.
Front toward -Y. Run: blender -b --factory-startup --python build_hud_backpack_01.py  (saves art/blender/HudBackpack_01.blend)
"""
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as P  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "blender", "HudBackpack_01.blend")
for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)

B = P.Builder("HudBackpack")
BLACK = P.material("HB_Black", (0.035, 0.035, 0.04), roughness=0.55)
RED = P.material("HB_Red", (0.62, 0.03, 0.04), roughness=0.5)
WHITE = P.material("HB_White", (0.92, 0.92, 0.92), roughness=0.45)
STEEL = P.material("HB_Steel", (0.7, 0.71, 0.73), metallic=1.0, roughness=0.3)

W, D, H = 1.7, 0.85, 2.1  # body width, depth, height

# the body: a tall rounded bag, rounder on top
B.piece("IconPack_Body", BLACK, lambda bm: P.rounded_box(bm, Vector((0, 0, H / 2)), (W, D, H), 0.32, segments=5))
# red bottom panel and red side panels
B.piece("IconPack_Base", RED, lambda bm: P.rounded_box(bm, Vector((0, 0, 0.2)), (W + 0.04, D + 0.04, 0.42), 0.18, segments=4))
B.piece("IconPack_Sides", RED, lambda bm: (
    P.rounded_box(bm, Vector((-W / 2 - 0.005, 0, H * 0.55)), (0.06, D * 0.7, H * 0.7), 0.025),
    P.rounded_box(bm, Vector((W / 2 + 0.005, 0, H * 0.55)), (0.06, D * 0.7, H * 0.7), 0.025)))
# the front pocket, red, with CENTRAL in white
POCKET_Y = -D / 2 - 0.12
B.piece("IconPack_Pocket", RED, lambda bm: P.rounded_box(bm, Vector((0, -D / 2 - 0.06, 0.78)), (W * 0.78, 0.26, 0.95), 0.12,
                                                       segments=4))
B.piece("IconPack_Logo", WHITE, lambda bm: B.add_text(bm, P.BRAND, 0.21, 0.012, P.on_front((0, 0, 0), POCKET_Y - 0.075, 0.72)),
        smooth=False)
# zips: a line round the top of the main bag and one over the pocket, with pulls
B.piece("IconPack_Zips", STEEL, lambda bm: (
    P.box(bm, Vector((0, -D / 2 - 0.02, H - 0.42)), (W * 0.62, 0.03, 0.035)),
    P.box(bm, Vector((0, POCKET_Y - 0.065, 1.2)), (W * 0.6, 0.03, 0.03)),
    P.rounded_box(bm, Vector((W * 0.3, -D / 2 - 0.05, H - 0.5)), (0.07, 0.03, 0.17), 0.02),
    P.rounded_box(bm, Vector((W * 0.28, POCKET_Y - 0.09, 1.12)), (0.07, 0.03, 0.16), 0.02)))
# the grab handle on top
B.piece("IconPack_Handle", RED, lambda bm: P.torus(bm, (0, 0, H - 0.02), 0.32, 0.055, plane="XZ", segments=24, sides=10,
                                                   arc=math.pi, start=0))
# shoulder straps, showing at the back edges
B.piece("IconPack_Straps", BLACK, lambda bm: (
    P.rounded_box(bm, Vector((-W * 0.3, D / 2 + 0.07, H * 0.55)), (0.26, 0.12, H * 0.82), 0.05),
    P.rounded_box(bm, Vector((W * 0.3, D / 2 + 0.07, H * 0.55)), (0.26, 0.12, H * 0.82), 0.05)))

os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
print("BUILT", os.path.abspath(OUT), len(bpy.data.objects), "objects")
