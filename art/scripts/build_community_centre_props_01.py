# Builds CommProps_01: the Community Center's furniture and visuals (2026-12-02, campus redo step 3; user: "a huge
# community center full of visuals, and Trading areas"). Placed by src/server/World/CommunityCentre.luau from
# CommunityCentreConfig.
#
#   MediaWall     40 x 20 screen wall on the atrium's back wall (the game draws on MediaWall_Screen): the landmark
#                 seen through the glass front from the plaza
#   HangCube      four-sided screen cube hanging over the CENTRAL floor ring (one screen box, the game draws on four
#                 faces), with a glowing ring under it
#   TradeBooth    one-on-one trading table: two stools face each other across it, an arch with a TRADE sign and a
#                 glow strip, a coloured floor pad (each booth its own colour). Ready for the trading system (later)
#   TradeBoard    the trading floor's wall board: "TRADING FLOOR" over a screen
#   Showcase      a lit glass case on a plinth (rare gear goes in it later)
#   LoungeSofa, CoffeeTable, BarStool, JuiceBar (CENTRAL on the counter, a low back bar with bottles), MenuBoard
#   HelpDesk      the round INFO desk by the entrance
#   InfoTotem     a two-sided screen kiosk (way-finding, events)
#   PhotoWall     a CENTRAL step-and-repeat backdrop with a podium and two soft lights (a picture spot)
#   Banner        a hanging cloth banner with CENTRAL down it (hung from the trusses, many colours)
#   RingBench     a round bench round a round planter (a tree goes in it)
#   SignTrading / SignLounge   hanging zone signs over the arcades
#
# 1 unit = 1 stud; each item stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game
# paints them (StarterGymConfig.PropColourways: many colours, CENTRAL on labels).
#
#   blender -b --python art/scripts/build_community_centre_props_01.py -- <out.blend> <out.glb> <preview.png>
# Then: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("CommProps_01")
EDGE = 0.08


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours only.
DARK = mat("CP_Dark", (34, 36, 42), metallic=0.4, roughness=0.4)
SCREEN = mat("CP_Screen", (18, 22, 30), roughness=0.2)
GLOW = mat("CP_Glow", (120, 230, 255), emission=(120, 230, 255))
WARMGLOW = mat("CP_WarmGlow", (255, 214, 160), emission=(255, 214, 160))
WHITE = mat("CP_White", (238, 236, 230))
OAK = mat("CP_Oak", (198, 152, 102))
TEAL = mat("CP_Teal", (0, 138, 140))
MUSTARD = mat("CP_Mustard", (214, 160, 38))
TERRA = mat("CP_Terra", (196, 98, 62))
NAVY = mat("CP_Navy", (30, 48, 98))
FABRIC = mat("CP_Fabric", (70, 96, 120), roughness=0.95)
CREAM = mat("CP_Cream", (236, 224, 196), roughness=0.9)
GLASS = mat("CP_Glass", (190, 220, 230), roughness=0.05, alpha=0.3)
STEEL = mat("CP_Steel", (176, 180, 186), metallic=0.8, roughness=0.3)
SOIL = mat("CP_Soil", (62, 44, 32), roughness=1.0)
STONE = mat("CP_Stone", (190, 184, 172), roughness=0.85)
PINK = mat("CP_Pink", (232, 92, 150))
LIME = mat("CP_Lime", (150, 210, 60))
ORANGE = mat("CP_Orange", (246, 146, 40))

objects = []


def rbox(bm, low, high, bevel=EDGE, segments=1):
    low, high = Vector(map(min, low, high)), Vector(map(max, low, high))
    H.rounded_box(bm, (low + high) / 2, high - low, bevel, segments)


def prism_y(bm, outline_xz, y0, y1):
    tmp = bmesh.new()
    face = tmp.faces.new([tmp.verts.new((x, y0, z)) for x, z in outline_xz])
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, y1 - y0, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def front_text(bm, text, size, x, y_front, z, extrude=0.03):
    """Text on a face looking toward -Y (readable from the front)."""
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x + tx, y_front - d, z + up)))


def back_text(bm, text, size, x, y_back, z, extrude=0.03):
    """Text on a face looking toward +Y (readable from behind)."""
    B.add_text(bm, text, size, extrude, lambda tx, up, d: Vector((x - tx, y_back + d, z + up)))


def frame_ring(bm, x0, x1, z0, z1, y0, y1, t):
    """A rectangular frame (four bars) in the XZ plane."""
    rbox(bm, (x0, y0, z0), (x1, y1, z0 + t))
    rbox(bm, (x0, y0, z1 - t), (x1, y1, z1))
    rbox(bm, (x0, y0, z0 + t - 0.02), (x0 + t, y1, z1 - t + 0.02))
    rbox(bm, (x1 - t, y0, z0 + t - 0.02), (x1, y1, z1 - t + 0.02))


# ---------------------------------------------------------------------------------------------- MediaWall
MW, MH = 40.0, 20.0  # the screen


def media_frame(bm):
    # A deep dark frame round the screen, with a plinth band under it. The frame's back is at y = 0 (the wall).
    frame_ring(bm, -MW / 2 - 1.0, MW / 2 + 1.0, 0.0, MH + 2.0, -1.4, 0.0, 1.0)
    rbox(bm, (-MW / 2, -0.6, 1.0 - 0.02), (MW / 2, 0.0, MH + 1.02))  # the panel behind the screen


def media_screen(bm):
    H.span(bm, (-MW / 2 + 0.02, -0.9, 1.0), (MW / 2 - 0.02, -0.6, MH + 1.0))


def media_glow(bm):
    # A thin strip round the outside of the frame.
    t, y0, y1 = 0.18, -1.2, -0.2
    H.span(bm, (-MW / 2 - 1.18, y0, -0.18), (MW / 2 + 1.18, y1, 0.0))
    H.span(bm, (-MW / 2 - 1.18, y0, MH + 2.0), (MW / 2 + 1.18, y1, MH + 2.18))
    H.span(bm, (-MW / 2 - 1.18, y0, 0.0), (-MW / 2 - 1.0, y1, MH + 2.0))
    H.span(bm, (MW / 2 + 1.0, y0, 0.0), (MW / 2 + 1.18, y1, MH + 2.0))
    _ = t


objects += [
    B.piece("MediaWall_Frame", DARK, media_frame, smooth=False),
    B.piece("MediaWall_Screen", SCREEN, media_screen, smooth=False),
    B.piece("MediaWall_Glow", GLOW, media_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- HangCube
CS, CH, CZ = 12.0, 7.0, 1.2  # the screen box's width, height, bottom


def cube_frame(bm):
    for z0 in (CZ - 0.6, CZ + CH):
        frame = [((-CS / 2 - 0.3, -CS / 2 - 0.3), (CS / 2 + 0.3, -CS / 2 + 0.3)),
                 ((-CS / 2 - 0.3, CS / 2 - 0.3), (CS / 2 + 0.3, CS / 2 + 0.3)),
                 ((-CS / 2 - 0.3, -CS / 2 + 0.28), (-CS / 2 + 0.3, CS / 2 - 0.28)),
                 ((CS / 2 - 0.3, -CS / 2 + 0.28), (CS / 2 + 0.3, CS / 2 - 0.28))]
        for (xa, ya), (xb, yb) in frame:
            rbox(bm, (xa, ya, z0), (xb, yb, z0 + 0.6))
    for sx in (-1, 1):
        for sy in (-1, 1):
            rbox(bm, (sx * CS / 2 - 0.3, sy * CS / 2 - 0.3, CZ - 0.02), (sx * CS / 2 + 0.3, sy * CS / 2 + 0.3, CZ + CH + 0.02))
    # The cables up to one truss's tie beam (0.7 wide, along X): a bar across the top, four cables up.
    rbox(bm, (-CS / 2 - 0.3, -0.3, CZ + CH + 0.6), (CS / 2 + 0.3, 0.3, CZ + CH + 1.0))
    for sx in (-1, 1):
        for sy in (-1, 1):
            H.cylinder(bm, (sx * 4.5, sy * 0.22, CZ + CH + 1.0 + 1.5), 0.06, 3.0, segments=6)


def cube_screen(bm):
    H.span(bm, (-CS / 2 + 0.25, -CS / 2 + 0.25, CZ), (CS / 2 - 0.25, CS / 2 - 0.25, CZ + CH))


def cube_glow(bm):
    H.lathe_z(bm, [(CS * 0.36, 0.0), (CS * 0.42, 0.0), (CS * 0.42, CZ - 0.6), (CS * 0.36, CZ - 0.6)], 32)


objects += [
    B.piece("HangCube_Frame", DARK, cube_frame, smooth=False),
    B.piece("HangCube_Screen", SCREEN, cube_screen, smooth=False),
    B.piece("HangCube_Glow", GLOW, cube_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- TradeBooth
TL, TD, TZ = 5.6, 2.6, 3.2  # the table's length, depth, top
STOOL_Y = 2.75


def booth_table(bm):
    rbox(bm, (-1.0, -0.7, 0.0), (1.0, 0.7, TZ - 0.25), 0.1, 2)  # pedestal
    rbox(bm, (-1.8, -1.1, 0.0), (1.8, 1.1, 0.3), 0.1, 2)  # foot


def booth_top(bm):
    rbox(bm, (-TL / 2, -TD / 2, TZ - 0.25), (TL / 2, TD / 2, TZ), 0.1, 2)


def booth_stools(bm):
    for y in (-STOOL_Y, STOOL_Y):
        H.cylinder(bm, (0, y, 2.15), 0.85, 0.3, segments=16)  # seat
        H.cylinder(bm, (0, y, 1.0), 0.12, 2.0, segments=8)  # pole
        H.cylinder(bm, (0, y, 0.06), 0.65, 0.12, segments=14)  # base
        H.lathe_z(bm, [(0.5, 0.9), (0.6, 0.9), (0.6, 1.0), (0.5, 1.0)], 14, Vector((0, y, 0)))  # foot ring


def booth_frame(bm):
    for x in (-3.7, 3.7):
        rbox(bm, (x - 0.25, -0.25, 0.0), (x + 0.25, 0.25, 10.2), 0.08, 1)
        rbox(bm, (x - 0.55, -0.55, 0.0), (x + 0.55, 0.55, 0.4), 0.08, 1)
    rbox(bm, (-4.0, -0.35, 9.4), (4.0, 0.35, 10.2), 0.08, 1)


def booth_sign(bm):
    rbox(bm, (-2.4, -0.2, 10.2), (2.4, 0.2, 11.8), 0.12, 2)


def booth_sign_text(bm):
    front_text(bm, "TRADE", 1.0, 0.0, -0.2, 11.0)
    back_text(bm, "TRADE", 1.0, 0.0, 0.2, 11.0)


def booth_glow(bm):
    H.span(bm, (-3.4, -0.2, 9.25), (3.4, 0.2, 9.4))
    H.span(bm, (-2.2, -0.24, 10.25), (2.2, -0.2, 10.33))
    H.span(bm, (-2.2, 0.2, 10.25), (2.2, 0.24, 10.33))


def booth_pad(bm):
    rbox(bm, (-4.3, -3.8, 0.0), (4.3, 3.8, 0.05), 0.02, 1)


objects += [
    B.piece("TradeBooth_Table", DARK, booth_table),
    B.piece("TradeBooth_Top", OAK, booth_top),
    B.piece("TradeBooth_Stools", TEAL, booth_stools),
    B.piece("TradeBooth_Frame", DARK, booth_frame, smooth=False),
    B.piece("TradeBooth_Sign", TEAL, booth_sign),
    B.piece("TradeBooth_SignText", WHITE, booth_sign_text, smooth=False),
    B.piece("TradeBooth_Glow", GLOW, booth_glow, smooth=False),
    B.piece("TradeBooth_Pad", TEAL, booth_pad, smooth=False),
]

# ---------------------------------------------------------------------------------------------- TradeBoard


def tboard_frame(bm):
    frame_ring(bm, -6.4, 6.4, 0.0, 7.0, -0.5, 0.0, 0.4)
    rbox(bm, (-6.0, -0.3, 0.38), (6.0, 0.0, 6.62))
    rbox(bm, (-6.0, -0.45, 4.9), (6.0, -0.3, 6.62))  # the header band


def tboard_screen(bm):
    H.span(bm, (-5.7, -0.45, 0.7), (5.7, -0.35, 4.6))


def tboard_text(bm):
    front_text(bm, "TRADING FLOOR", 1.05, 0.0, -0.45, 5.76)


def tboard_glow(bm):
    H.span(bm, (-6.4, -0.4, -0.15), (6.4, -0.1, 0.0))


objects += [
    B.piece("TradeBoard_Frame", DARK, tboard_frame, smooth=False),
    B.piece("TradeBoard_Screen", SCREEN, tboard_screen, smooth=False),
    B.piece("TradeBoard_Text", WHITE, tboard_text, smooth=False),
    B.piece("TradeBoard_Glow", GLOW, tboard_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- Showcase


def case_plinth(bm):
    rbox(bm, (-1.4, -1.4, 0.3), (1.4, 1.4, 3.4), 0.12, 2)
    rbox(bm, (-1.25, -1.25, 0.0), (1.25, 1.25, 0.32), 0.05, 1)


def case_glass(bm):
    H.span(bm, (-1.2, -1.2, 3.4), (1.2, 1.2, 6.0))


def case_glow(bm):
    H.span(bm, (-1.3, -1.3, 0.06), (1.3, 1.3, 0.24))
    H.span(bm, (-0.9, -0.9, 3.4), (0.9, 0.9, 3.5))  # the lit floor of the case


def case_cap(bm):
    rbox(bm, (-1.4, -1.4, 6.0), (1.4, 1.4, 6.35), 0.08, 1)


objects += [
    B.piece("Showcase_Plinth", WHITE, case_plinth),
    B.piece("Showcase_Glass", GLASS, case_glass, smooth=False),
    B.piece("Showcase_Glow", WARMGLOW, case_glow, smooth=False),
    B.piece("Showcase_Cap", DARK, case_cap, smooth=False),
]

# ---------------------------------------------------------------------------------------------- LoungeSofa
SL = 8.0


def sofa_frame(bm):
    rbox(bm, (-SL / 2, -1.6, 0.3), (SL / 2, 1.6, 1.3), 0.15, 2)  # base
    rbox(bm, (-SL / 2, 0.8, 1.2), (SL / 2, 1.6, 3.6), 0.25, 2)  # back
    for x in (-SL / 2, SL / 2 - 0.8):
        rbox(bm, (x, -1.6, 1.2), (x + 0.8, 1.6, 2.5), 0.25, 2)  # arms
    for x in (-SL / 2 + 0.4, SL / 2 - 0.4):
        for y in (-1.3, 1.3):
            H.cylinder(bm, (x, y, 0.15), 0.12, 0.3, segments=8)


def sofa_cushions(bm):
    w = (SL - 1.6) / 3
    for k in range(3):
        x0 = -SL / 2 + 0.8 + k * w
        rbox(bm, (x0 + 0.05, -1.55, 1.25), (x0 + w - 0.05, 0.85, 1.95), 0.25, 2)  # seat
        rbox(bm, (x0 + 0.05, 0.3, 1.9), (x0 + w - 0.05, 0.85, 3.4), 0.25, 2)  # back cushion


objects += [
    B.piece("LoungeSofa_Frame", FABRIC, sofa_frame),
    B.piece("LoungeSofa_Cushions", CREAM, sofa_cushions),
]

# ---------------------------------------------------------------------------------------------- CoffeeTable


def ctable_base(bm):
    for x in (-1.6, 1.6):
        rbox(bm, (x - 0.15, -1.0, 0.0), (x + 0.15, 1.0, 1.45), 0.05, 1)
    rbox(bm, (-1.6, -0.1, 0.3), (1.6, 0.1, 0.5), 0.05, 1)


def ctable_top(bm):
    rbox(bm, (-2.1, -1.3, 1.45), (2.1, 1.3, 1.7), 0.1, 2)


objects += [
    B.piece("CoffeeTable_Base", DARK, ctable_base),
    B.piece("CoffeeTable_Top", OAK, ctable_top),
]

# ---------------------------------------------------------------------------------------------- BarStool


def stool_frame(bm):
    H.cylinder(bm, (0, 0, 1.5), 0.12, 2.8, segments=8)
    H.cylinder(bm, (0, 0, 0.06), 0.75, 0.12, segments=14)
    H.lathe_z(bm, [(0.55, 1.2), (0.66, 1.2), (0.66, 1.3), (0.55, 1.3)], 14)


def stool_seat(bm):
    H.cylinder(bm, (0, 0, 3.05), 0.9, 0.3, segments=16)


objects += [
    B.piece("BarStool_Frame", STEEL, stool_frame),
    B.piece("BarStool_Seat", TERRA, stool_seat),
]

# ---------------------------------------------------------------------------------------------- JuiceBar
JL = 14.0


def bar_counter(bm):
    rbox(bm, (-JL / 2, -1.2, 0.0), (JL / 2, 1.5, 3.9), 0.1, 1)  # body
    rbox(bm, (-JL / 2 + 0.3, -1.3, 0.0), (JL / 2 - 0.3, -1.15, 0.4), 0.04, 1)  # kick plate
    rbox(bm, (-JL / 2, 4.2, 0.0), (JL / 2, 6.2, 3.4), 0.1, 1)  # the low back bar


def bar_top(bm):
    rbox(bm, (-JL / 2 - 0.3, -1.9, 3.9), (JL / 2 + 0.3, 1.6, 4.2), 0.08, 1)
    rbox(bm, (-JL / 2 - 0.1, 4.1, 3.4), (JL / 2 + 0.1, 6.3, 3.6), 0.06, 1)


def bar_front(bm):
    # Vertical slats on the customers' side.
    n = 22
    for k in range(n):
        x = -JL / 2 + 0.35 + k * (JL - 0.7) / (n - 1)
        H.span(bm, (x - 0.16, -1.42, 0.5), (x + 0.16, -1.2, 3.75))


def bar_text(bm):
    front_text(bm, "CENTRAL", 1.2, 0.0, -1.42, 2.15, 0.04)


def bottles(colour_index):
    def build(bm):
        for k in range(12):
            if k % 3 != colour_index:
                continue
            x = -JL / 2 + 0.8 + k * (JL - 1.6) / 11
            H.cylinder(bm, (x, 5.2, 3.6 + 0.55), 0.22, 1.1, segments=8)
            H.cylinder(bm, (x, 5.2, 3.6 + 1.25), 0.1, 0.3, segments=6)
    return build


objects += [
    B.piece("JuiceBar_Counter", WHITE, bar_counter, smooth=False),
    B.piece("JuiceBar_Top", OAK, bar_top, smooth=False),
    B.piece("JuiceBar_Front", TERRA, bar_front, smooth=False),
    B.piece("JuiceBar_Text", WHITE, bar_text, smooth=False),
    B.piece("JuiceBar_BottlesA", PINK, bottles(0)),
    B.piece("JuiceBar_BottlesB", LIME, bottles(1)),
    B.piece("JuiceBar_BottlesC", ORANGE, bottles(2)),
]

# ---------------------------------------------------------------------------------------------- MenuBoard


def menu_board(bm):
    rbox(bm, (-6.0, -0.4, 0.0), (6.0, 0.0, 5.0), 0.15, 2)


def menu_text(bm):
    front_text(bm, "JUICE BAR", 1.7, 0.0, -0.4, 3.1)
    front_text(bm, "SHAKES  -  SMOOTHIES", 0.7, 0.0, -0.4, 1.2)


def menu_glow(bm):
    H.span(bm, (-5.2, -0.44, 2.0), (5.2, -0.4, 2.12))


objects += [
    B.piece("MenuBoard_Board", NAVY, menu_board, smooth=False),
    B.piece("MenuBoard_Text", WHITE, menu_text, smooth=False),
    B.piece("MenuBoard_Glow", WARMGLOW, menu_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- HelpDesk


def arc_ring(bm, r0, r1, z0, z1, a0, a1, n):
    """A thick ring segment (from angle a0 to a1) as convex blocks."""
    for k in range(n):
        t0 = a0 + (a1 - a0) * k / n
        t1 = a0 + (a1 - a0) * (k + 1) / n
        pts = [(r0 * math.cos(t0), r0 * math.sin(t0)), (r1 * math.cos(t0), r1 * math.sin(t0)),
               (r1 * math.cos(t1), r1 * math.sin(t1)), (r0 * math.cos(t1), r0 * math.sin(t1))]
        tmp = bmesh.new()
        bottom = [tmp.verts.new((x, y, z0)) for x, y in pts]
        face = tmp.faces.new(bottom)
        ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
        moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
        bmesh.ops.translate(tmp, verts=moved, vec=(0, 0, z1 - z0))
        bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
        H._merge(bm, tmp)


# The desk's open side faces +Y (the staff stand inside); its front (-Y) faces the entrance.
DESK_A0, DESK_A1 = math.radians(-200), math.radians(20)


def desk_body(bm):
    arc_ring(bm, 3.0, 4.0, 0.0, 3.5, DESK_A0, DESK_A1, 14)


def desk_top(bm):
    arc_ring(bm, 2.8, 4.3, 3.5, 3.8, DESK_A0, DESK_A1, 14)


def desk_plaque(bm):
    # A flat plaque set into the curved front (its back buried in the desk), INFO on it.
    rbox(bm, (-2.0, -4.25, 1.15), (2.0, -3.6, 2.85), 0.06, 1)


def desk_text(bm):
    front_text(bm, "INFO", 1.1, 0.0, -4.25, 2.0, 0.03)


def desk_glow(bm):
    arc_ring(bm, 4.0, 4.06, 0.3, 0.45, DESK_A0, DESK_A1, 14)


objects += [
    B.piece("HelpDesk_Body", WHITE, desk_body, smooth=False),
    B.piece("HelpDesk_Top", OAK, desk_top, smooth=False),
    B.piece("HelpDesk_Plaque", NAVY, desk_plaque, smooth=False),
    B.piece("HelpDesk_Text", WHITE, desk_text, smooth=False),
    B.piece("HelpDesk_Glow", GLOW, desk_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- InfoTotem


def totem_body(bm):
    rbox(bm, (-1.6, -0.6, 0.0), (1.6, 0.6, 8.6), 0.3, 2)


def totem_screen(bm):
    H.span(bm, (-1.25, -0.64, 1.6), (1.25, 0.64, 7.6))


def totem_glow(bm):
    H.span(bm, (-1.3, -0.62, 8.0), (1.3, 0.62, 8.2))
    H.span(bm, (-1.3, -0.62, 0.5), (1.3, 0.62, 0.62))


objects += [
    B.piece("InfoTotem_Body", WHITE, totem_body),
    B.piece("InfoTotem_Screen", SCREEN, totem_screen, smooth=False),
    B.piece("InfoTotem_Glow", GLOW, totem_glow, smooth=False),
]

# ---------------------------------------------------------------------------------------------- PhotoWall
PW, PH = 7.4, 9.0  # (fits the lounge's side wall between the door and a window)


def photo_board(bm):
    rbox(bm, (-PW / 2, 0.0, 0.0), (PW / 2, 0.6, PH), 0.1, 1)


def photo_logos(bm):
    # CENTRAL step-and-repeat: rows of two and one, staggered.
    for row in range(4):
        z = 1.5 + row * 2.0
        for x in ((-1.75, 1.75) if row % 2 == 0 else (0.0,)):
            front_text(bm, "CENTRAL", 0.6, x, 0.0, z, 0.02)


def photo_podium(bm):
    H.lathe_z(bm, [(0.0, 0.0), (2.6, 0.0), (2.6, 0.45), (0.0, 0.45)], 28, Vector((0, -3.2, 0)))


def photo_stands(bm):
    for x in (-4.6, 4.6):
        H.cylinder(bm, (x, -4.6, 3.4), 0.08, 6.8, segments=6)
        for k in range(3):
            a = k * 2 * math.pi / 3
            p = Vector((x + 0.9 * math.cos(a), -4.6 + 0.9 * math.sin(a), 0.5))
            q = Vector((x, -4.6, 1.6))
            d = q - p
            H.box(bm, (p + q) / 2, (0.1, 0.1, d.length), d.to_track_quat("Z", "Y").to_matrix().to_4x4())


def photo_lamps(bm):
    for x in (-4.6, 4.6):
        rot = Matrix.Rotation(math.radians(-35 if x < 0 else 35), 4, "Z")
        H.box(bm, (x, -4.6, 7.4), (2.0, 0.5, 2.0), rot)


objects += [
    B.piece("PhotoWall_Board", WHITE, photo_board, smooth=False),
    B.piece("PhotoWall_Logos", NAVY, photo_logos, smooth=False),
    B.piece("PhotoWall_Podium", TERRA, photo_podium, smooth=False),
    B.piece("PhotoWall_Stands", DARK, photo_stands, smooth=False),
    B.piece("PhotoWall_Lamps", WARMGLOW, photo_lamps, smooth=False),
]

# ---------------------------------------------------------------------------------------------- Banner


def banner_cloth(bm):
    prism_y(bm, [(-1.8, 0.8), (1.8, 0.8), (1.8, 12.0), (-1.8, 12.0)], -0.05, 0.05)
    prism_y(bm, [(-1.8, 0.8), (0.0, 0.0), (1.8, 0.8)], -0.05, 0.05)


def banner_text(bm):
    # Reading top to bottom from each side (the letters' tops toward the viewer's right).
    B.add_text(bm, "CENTRAL", 1.3, 0.02, lambda x, up, d: Vector((up, -0.05 - d, 6.4 - x)))
    B.add_text(bm, "CENTRAL", 1.3, 0.02, lambda x, up, d: Vector((-up, 0.05 + d, 6.4 - x)))


def banner_rod(bm):
    H.cylinder(bm, (0, 0, 12.15), 0.12, 4.4, axis="X", segments=8)
    for x in (-1.9, 1.9):
        H.cylinder(bm, (x, 0, 13.4), 0.03, 2.5, segments=4)


objects += [
    B.piece("Banner_Cloth", TEAL, banner_cloth, smooth=False),
    B.piece("Banner_Text", WHITE, banner_text, smooth=False),
    B.piece("Banner_Rod", DARK, banner_rod, smooth=False),
]

# ---------------------------------------------------------------------------------------------- RingBench


def ring_curb(bm):
    H.lathe_z(bm, [(2.6, 0.0), (3.3, 0.0), (3.3, 2.4), (2.6, 2.4)], 32)


def ring_soil(bm):
    H.lathe_z(bm, [(0.0, 0.1), (2.65, 0.1), (2.65, 2.05), (0.0, 2.05)], 24)


def ring_seat(bm):
    H.lathe_z(bm, [(3.3, 1.75), (5.2, 1.75), (5.2, 2.15), (3.3, 2.15)], 32)


def ring_base(bm):
    H.lathe_z(bm, [(3.3, 0.0), (4.7, 0.0), (4.7, 1.75), (3.3, 1.75)], 32)


objects += [
    B.piece("RingBench_Curb", STONE, ring_curb),
    B.piece("RingBench_Soil", SOIL, ring_soil),
    B.piece("RingBench_Seat", OAK, ring_seat),
    B.piece("RingBench_Base", DARK, ring_base),
]

# ---------------------------------------------------------------------------------------------- Zone signs


def zone_sign(text):
    def board(bm):
        rbox(bm, (-8.0, -0.4, 0.0), (8.0, 0.0, 2.8), 0.15, 2)

    def words(bm):
        front_text(bm, text, 1.45, 0.0, -0.4, 1.45)

    def glow(bm):
        H.span(bm, (-7.6, -0.44, 0.28), (7.6, -0.4, 0.4))

    return board, words, glow


for item, text, colour in (("SignTrading", "TRADING FLOOR", TEAL), ("SignLounge", "LOUNGE", TERRA)):
    board, words, glow = zone_sign(text)
    objects += [
        B.piece(item + "_Board", colour, board, smooth=False),
        B.piece(item + "_Text", WHITE, words, smooth=False),
        B.piece(item + "_Glow", WARMGLOW, glow, smooth=False),
    ]

# Lay the items out for the previews (the game places each item by its own bounds).
layout = {"MediaWall": (0, 40), "HangCube": (0, 10), "TradeBooth": (-30, 0), "TradeBoard": (-30, 12),
          "Showcase": (-18, 0), "LoungeSofa": (16, 0), "CoffeeTable": (16, -4), "BarStool": (30, -4),
          "JuiceBar": (36, 4), "MenuBoard": (36, 14), "HelpDesk": (-44, 0), "InfoTotem": (-54, 0),
          "PhotoWall": (54, 0), "Banner": (-62, 0), "RingBench": (0, -12), "SignTrading": (-20, 24),
          "SignLounge": (20, 24)}
for ob in objects:
    item = ob.name.split("_")[0]
    dx, dy = layout[item]
    ob.location.x += dx
    ob.location.y += dy

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 30
    camera.data.clip_end = 2000
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.55, 0.57, 0.6)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_All", (0, -95, 45), (0, 12, 6)),
        ("_Trade", (-24, -16, 9), (-30, 4, 5)),
        ("_Lounge", (26, -20, 9), (28, 2, 3)),
        ("_Desk", (-50, -16, 8), (-50, 0, 4)),
        ("_Photo", (54, -14, 6), (54, 0, 4)),
        ("_Screens", (0, -20, 18), (0, 30, 12)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {}
for ob in objects:
    item = ob.name.split("_")[0]
    tris[item] = tris.get(item, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("CommProps_01 triangles per item:", tris, "total", sum(tris.values()))
for item in sorted({ob.name.split("_")[0] for ob in objects}):
    obs = [ob for ob in objects if ob.name.startswith(item + "_")]
    lo = [min((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    hi = [max((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    print("SIZE", item, [round(hi[i] - lo[i], 2) for i in range(3)])
print("DONE")
