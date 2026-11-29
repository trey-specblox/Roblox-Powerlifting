# build_item_gear_01.py: close-up ITEM models of the knee sleeve and the wrist wrap, for the INVENTORY's item pictures
# (user 2026-11-29: "Work on inventory item renders"). The shop's ShopGear_01 sleeve and wrap were too plain close up
# (the sleeve's stripe a flat strip floating off it, the rolled wrap like a foam mat), as its belt was. Only pictures are
# made from these (render_ui_icons_01.py "item:<id>"); nothing here is uploaded as a model.
#
#   ItemKneeSleeve   Body (a 7 mm neoprene tube, a slight hourglass, its thick top edge showing), Stripes (two bands
#                    printed onto it), Patch (CENTRAL printed on the front)
#   ItemWristWrap    Body (the rolled wrap lying on its side, the coil showing on its ends), Tail (the loose end out in
#                    front), Stripes (an edge stripe each side, round the roll and along the tail), Text (CENTRAL on the
#                    tail), Velcro (the grey hook patch at the tail's end)
#
# Part names match ShopConfig's colour keys (ShopConfig.Items colours), so each item is coloured as in the game.
# Units: centimetres. Front is -Y.
#   blender -b --factory-startup --python art/scripts/build_item_gear_01.py
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as P  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "blender", "ItemGear_01.blend")

for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)

B = P.Builder("ItemGear")
NEO = P.material("Item_Neoprene", (0.02, 0.02, 0.022), roughness=0.8)
PRINT = P.material("Item_Print", (0.6, 0.02, 0.03), roughness=0.6)
INK = P.material("Item_Ink", (0.9, 0.9, 0.9), roughness=0.5)
CLOTH = P.material("Item_Cloth", (0.02, 0.02, 0.022), roughness=0.85)
VELCRO = P.material("Item_Velcro", (0.32, 0.32, 0.34), roughness=0.95)


def interp(points, z):
    """r at height z on an (r, z) list."""
    for (r0, z0), (r1, z1) in zip(points, points[1:]):
        if z0 <= z <= z1:
            u = (z - z0) / (z1 - z0) if z1 != z0 else 0
            return r0 + (r1 - r0) * u
    return points[-1][0] if z > points[-1][1] else points[0][0]


# ================================================================ ItemKneeSleeve
# 30 cm tall; 7.6 cm round at the knee's narrowest (40 % up), 8.3 at the bottom, 8.9 at the thigh end.
WALL = 0.7
OUTER = [(8.3, 0.0), (8.0, 4.0), (7.65, 9.0), (7.6, 12.0), (7.8, 17.0), (8.3, 23.0), (8.9, 30.0)]


def sleeve_body(bm):
    outline = [(r, z) for r, z in OUTER]
    # round the top and bottom edges: out along the outside, over the rim, back down the inside
    top_r, bottom_r = OUTER[-1][0], OUTER[0][0]
    rim = [(top_r - WALL / 2 + WALL / 2 * math.cos(a), 30.0 + WALL / 2 * math.sin(a) * 0.9)
           for a in [math.radians(d) for d in range(0, 181, 30)]]
    inner = [(r - WALL, z) for r, z in reversed(OUTER)]
    base = [(bottom_r - WALL / 2 - WALL / 2 * math.cos(a), -WALL / 2 * math.sin(a) * 0.9)
            for a in [math.radians(d) for d in range(0, 181, 30)]]
    P.lathe_z(bm, outline[:-1] + rim + inner[1:-1] + base, 64)


B.piece("ItemKneeSleeve_Body", NEO, sleeve_body)


def band(z0, z1, lift=0.06, steps=6):
    """A printed band between two heights: a thin shell just proud of the sleeve, closed (so Roblox and the winding
    check can judge it)."""
    def build(bm):
        zs = [z0 + (z1 - z0) * i / steps for i in range(steps + 1)]
        out = [(interp(OUTER, z) + lift, z) for z in zs]
        back = [(interp(OUTER, z) - 0.05, z) for z in reversed(zs)]
        P.lathe_z(bm, out + back, 64)
    return build


def sleeve_stripes(bm):
    band(26.0, 27.4)(bm)
    band(2.6, 4.0)(bm)


B.piece("ItemKneeSleeve_Stripes", PRINT, sleeve_stripes)


TEXT_TURN = math.radians(-15)  # (centred where the pictures' camera looks from: render_ui_icons_01.py KneeSleeve az)


def sleeve_patch(bm):
    z_mid = 15.0

    def place(x, up, depth):
        z = z_mid + up
        r = interp(OUTER, z) + 0.05 + depth
        angle = x / r + TEXT_TURN
        return Vector((r * math.sin(angle), -r * math.cos(angle), z))
    B.add_text(bm, P.BRAND, 3.0, 0.06, place)


B.piece("ItemKneeSleeve_Patch", INK, sleeve_patch, smooth=False)

# ================================================================ ItemWristWrap
# An 8 cm wide wrap rolled to 7 cm across, its roll axis along X, lying on the floor (z = 0); the loose end runs out to
# the front (-Y) along the floor and finishes with the grey hook patch.
WIDTH, ROLL_R, THICK = 8.0, 3.5, 0.35
X0 = 4.0  # the roll sits at x = X0 (the tail is placed from it)
ROLL_C = Vector((X0, 0.0, ROLL_R))


def roll_body(bm):
    # a short lathe along X: the roll's ends dish in a little and show the coil as rings
    outline = [(0.0, -WIDTH / 2), (ROLL_R - 0.3, -WIDTH / 2), (ROLL_R, -WIDTH / 2 + 0.3), (ROLL_R, WIDTH / 2 - 0.3),
               (ROLL_R - 0.3, WIDTH / 2), (0.0, WIDTH / 2)]
    tmp = bmesh.new()
    P.lathe_z(tmp, outline, 48)
    bmesh.ops.transform(tmp, matrix=Matrix.Translation(ROLL_C) @ Matrix.Rotation(math.pi / 2, 4, "Y"), verts=tmp.verts[:])
    m = bpy.data.meshes.new("_t")
    tmp.to_mesh(m)
    tmp.free()
    bm.from_mesh(m)
    bpy.data.meshes.remove(m)
    # the coil's rings on both ends
    for side in (-1, 1):
        for k, r in enumerate((0.9, 1.6, 2.3, 3.0)):
            P.torus(bm, ROLL_C + Vector((side * (WIDTH / 2 + 0.02), 0, 0)), r, 0.09, plane="YZ", segments=40, sides=6)


B.piece("ItemWristWrap_Body", CLOTH, roll_body)

TAIL_LEN = 13.0


def tail(bm):
    # a flat strap on the floor from under the roll's front out to the front
    y_start, y_end = ROLL_C.y - ROLL_R * 0.6, ROLL_C.y - ROLL_R * 0.6 - TAIL_LEN
    P.rounded_box(bm, Vector((X0, (y_start + y_end) / 2, THICK / 2)), Vector((WIDTH, abs(y_end - y_start), THICK)), 0.15)
    # where it leaves the roll: a short sloped piece up onto the roll's front
    P.rounded_box(bm, Vector((X0, ROLL_C.y - ROLL_R * 0.55, ROLL_R * 0.45)), Vector((WIDTH, THICK, ROLL_R * 0.9)), 0.12,
                  rotation=Matrix.Rotation(math.radians(-30), 4, "X"))


B.piece("ItemWristWrap_Tail", CLOTH, tail)
TAIL_Y0 = ROLL_C.y - ROLL_R * 0.6
TAIL_Y1 = TAIL_Y0 - TAIL_LEN


def wrap_stripes(bm):
    for side in (-1, 1):
        x = X0 + side * (WIDTH / 2 - 0.9)
        # round the roll (a ring just proud of it)
        P.torus(bm, Vector((x, ROLL_C.y, ROLL_C.z)), ROLL_R + 0.02, 0.28, plane="YZ", segments=48, sides=6)
        # along the tail
        P.box(bm, Vector((x, (TAIL_Y0 + TAIL_Y1 + 2.4) / 2, THICK + 0.04)), Vector((0.55, abs(TAIL_Y1 - TAIL_Y0) - 2.4, 0.08)))


B.piece("ItemWristWrap_Stripes", PRINT, wrap_stripes)


def wrap_text(bm):
    y_mid = (TAIL_Y0 + TAIL_Y1) / 2 + 1.5

    def place(x, up, depth):
        # flat on top of the tail, reading across it (left to right), letters toward the viewer
        return Vector((X0 + x, y_mid + up, THICK + 0.05 + depth))
    B.add_text(bm, P.BRAND, 1.2, 0.04, place)


B.piece("ItemWristWrap_Text", INK, wrap_text, smooth=False)


def velcro(bm):
    P.box(bm, Vector((X0, TAIL_Y1 + 1.6, THICK + 0.06)), Vector((WIDTH - 1.0, 2.6, 0.12)))


B.piece("ItemWristWrap_Velcro", VELCRO, velcro, smooth=False)


# (no thumb loop: user 2026-11-29 "theres this hoop on top of the wrist wraps, remove that")

bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("SAVED", OUT)
