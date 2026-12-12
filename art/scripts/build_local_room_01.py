# Builds LocalRoom_01: the Local & Regional meet ROOM's building (GAME_DESIGN §46), a SPORTS CENTRE hall (user
# 2026-12-12: "Can we just rebuild the entire room? ... it looks a little weird, its just a black box. Maby more details?
# like a actual venue, like a sports center kind of"). It replaces the plain dark box LocalRoomVenue built from parts.
#
#   - a maple SPORTS FLOOR with painted court lines (two courts across the front half, white and yellow)
#   - navy PADDED panels round the lower walls (0 to 4.5) under a red stripe, light painted block walls above with steel
#     PILASTERS, a band of frosted CLERESTORY windows high on both long walls (lit, as daylight)
#   - the front: the glass ENTRANCE (double doors, side lights, steel frame) where players come in
#   - the back: a TIMBER SLAT feature wall behind the zones' screens, big CENTRAL letters on the gable above it
#   - the roof: pitched (no flat roofs), a white deck on white-painted steel TRUSSES with purlins, two big round spiral
#     air DUCTS down the hall, rows of long LED strip lights
#   - v2 after the user's reference photo (References/Local Meet Room/Sports_centre_interior_ref.webp, 2026-12-12): royal
#     blue padding, white steel, the ducts and strip lights, four ceiling-hung BASKETBALL HOOPS over the two courts, a
#     black LOGO PANELS
#     with CENTRAL in blue on the side walls (the photo's own centre name is not copied)
#
# The floor, walls, gables and roof deck are NOT in the model: the game builds them from textured parts (Poly Haven /
# ambientCG MaterialVariants); this script draws them only for its previews.
#
# Coordinates: 1 unit = 1 stud, the doors toward -Y (the game's -Z), the interior x -84..84, y -50..56, floor top z = 0,
# eaves 26, ridge 40 (the game's LocalRoomVenue uses the same numbers). Objects are "LocalRoom_<Piece>", ONE material
# each; the game paints them (StarterGymConfig.PropColourways.LocalRoom). The meshes are decor: LocalRoomVenue adds the
# hidden collision.
#
#   blender -b --gpu-backend opengl --python art/scripts/build_local_room_01.py -- <out.blend> <out.glb> <preview.png>
# Then, before uploading: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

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

B = H.Builder("LocalRoom_01")
# The big plain surfaces (floor, walls, gables, roof deck) are built in the GAME from textured parts (user 2026-12-12:
# "use the assets we have" from Poly Haven / ambientCG: the project's MaterialVariants only tile on parts, as in the meet
# halls); here they are drawn only for the previews and are not exported.
P = H.Builder("LocalRoom_01_PreviewOnly")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours (the game paints every piece the same way).
MAPLE = mat("LR_Maple", (214, 166, 106), roughness=0.4)
LINE_W = mat("LR_LineWhite", (240, 240, 236))
LINE_Y = mat("LR_LineYellow", (242, 190, 30))
PAD = mat("LR_Pad", (28, 84, 196), roughness=0.6)  # royal blue, as the photo
STRIPE = mat("LR_Stripe", (200, 30, 38))
BLOCK = mat("LR_Block", (222, 222, 216), roughness=0.9)
STEEL = mat("LR_Steel", (236, 238, 240), metallic=0.2, roughness=0.5)  # white-painted steel, as the photo
DECK = mat("LR_Deck", (236, 236, 232), roughness=0.9)
GLOWWIN = mat("LR_WindowGlow", (206, 228, 246), emission=(200, 226, 250))
LAMP = mat("LR_Lamp", (255, 250, 236), emission=(255, 248, 230))
TIMBER = mat("LR_Timber", (178, 124, 78), roughness=0.7)
BAFFLE_R = mat("LR_BaffleRed", (200, 30, 38), roughness=0.9)
BAFFLE_N = mat("LR_BaffleNavy", (30, 48, 98), roughness=0.9)
BAFFLE_T = mat("LR_BaffleTeal", (0, 138, 140), roughness=0.9)
DUCT = mat("LR_Duct", (244, 244, 242), metallic=0.3, roughness=0.4)
BACKBOARD = mat("LR_Backboard", (220, 236, 245), roughness=0.05, alpha=0.35)
RIM = mat("LR_Rim", (236, 96, 30), metallic=0.4, roughness=0.4)
NET = mat("LR_Net", (210, 212, 214), roughness=0.9, alpha=0.45)
BLACK = mat("LR_Black", (20, 22, 26), roughness=0.7)
GLASS = mat("LR_Glass", (190, 214, 228), roughness=0.05, alpha=0.4)
LETTERS = mat("LR_Letters", (240, 240, 236))

# ------------------------------------------------------------------------------------------------- dimensions
X = 84.0  # interior half width
Y0, Y1 = -50.0, 56.0  # interior front and back
T = 1.0  # wall thickness
EAVE, RIDGE = 26.0, 40.0
PAD_H = 4.5
SLOPE = (RIDGE - EAVE) / X


def roof_z(x):
    return RIDGE - abs(x) * SLOPE


def beam(bm, a, b, t):
    """A square bar of side t from a to b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    H.box(bm, (a + b) / 2, (t, t, d.length), rot)


# ------------------------------------------------------------------------------------------------- floor
def build_floor(bm):
    H.span(bm, (-X - T, Y0 - T, -1.0), (X + T, Y1 + T, 0.0))


P.piece("Preview_Floor", MAPLE, build_floor, smooth=False)


def court(bm, cx, cy, half_w, half_d, t=0.35, centre_line=True):
    """A court outline with a centre line (lines 0.05 proud of the floor)."""
    z0, z1 = 0.0, 0.05
    H.span(bm, (cx - half_w, cy - half_d, z0), (cx + half_w, cy - half_d + t, z1))
    H.span(bm, (cx - half_w, cy + half_d - t, z0), (cx + half_w, cy + half_d, z1))
    H.span(bm, (cx - half_w, cy - half_d, z0), (cx - half_w + t, cy + half_d, z1))
    H.span(bm, (cx + half_w - t, cy - half_d, z0), (cx + half_w, cy + half_d, z1))
    if centre_line:
        H.span(bm, (cx - t / 2, cy - half_d, z0), (cx + t / 2, cy + half_d, z1))


def build_lines_white(bm):
    # two courts across the front half (the sign-up area), side by side
    court(bm, -42, -24, 36, 22)
    court(bm, 42, -24, 36, 22)
    for cx in (-42, 42):
        H.torus(bm, (cx, -24, 0.025), 7.0, 0.17, plane="XY", segments=40, sides=4)


def build_lines_yellow(bm):
    # a long outer boundary round the whole floor, 3 in from the walls
    court(bm, 0, (Y0 + Y1) / 2, X - 3, (Y1 - Y0) / 2 - 3, t=0.4, centre_line=False)


# (the court lines are PAINTED onto the game's floor part, flat, by LocalRoomVenue: as raised strips and tube circles they
# looked like "metal sticking out the floor", user 2026-12-12; drawn here for the previews only)
P.piece("Preview_LinesWhite", LINE_W, build_lines_white, smooth=False)
P.piece("Preview_LinesYellow", LINE_Y, build_lines_yellow, smooth=False)


# ------------------------------------------------------------------------------------------------- walls
def build_walls(bm):
    # long walls (x = +-X) and the front / back walls up to the eaves, above the padding
    for s in (-1, 1):
        H.span(bm, (s * X, Y0 - T, 0), (s * (X + T), Y1 + T, EAVE))
    # front wall with the doorway (x -9..9, up to 12)
    H.span(bm, (-X - T, Y0 - T, 0), (-9, Y0, EAVE))
    H.span(bm, (9, Y0 - T, 0), (X + T, Y0, EAVE))
    H.span(bm, (-9, Y0 - T, 12), (9, Y0, EAVE))
    H.span(bm, (-X - T, Y1, 0), (X + T, Y1 + T, EAVE))
    # the gables up to the roof (a triangle each: a fan of thin slices following the slope)
    steps = 14
    for wall_y0, wall_y1 in ((Y0 - T, Y0), (Y1, Y1 + T)):
        for k in range(steps):
            xa = -X + 2 * X * k / steps
            xb = -X + 2 * X * (k + 1) / steps
            # (the slice reaches the roof at its higher end; above the roof deck it is never seen)
            top = RIDGE if xa < 0 < xb else max(roof_z(xa), roof_z(xb))
            H.span(bm, (xa, wall_y0, EAVE), (xb, wall_y1, top + 1.0))


P.piece("Preview_Walls", BLOCK, build_walls, smooth=False)


def build_padding(bm):
    # padded panels 6 wide with 0.3 gaps along every wall, 0.3 proud of the block, 0 to PAD_H
    def run(axis, fixed, inward, start, end):
        n = int((end - start) // 6.3)
        for k in range(n):
            a = start + k * 6.3
            b = a + 6.0
            if axis == "y":
                H.span(bm, (fixed, a, 0.0), (fixed + inward * 0.3, b, PAD_H))
            else:
                if fixed < 0 and -9.5 < (a + b) / 2 < 9.5:
                    continue  # the doorway
                H.span(bm, (a, fixed, 0.0), (b, fixed + inward * 0.3, PAD_H))
    run("y", -X, 1, Y0 + 0.5, Y1 - 0.5)
    run("y", X, -1, Y0 + 0.5, Y1 - 0.5)
    run("x", Y0, 1, -X + 0.5, X - 0.5)


B.piece("LocalRoom_Padding", PAD, build_padding, smooth=False)


def build_stripe(bm):
    # the red competition stripe on top of the padding, 0.35 proud
    for s in (-1, 1):
        H.span(bm, (s * X, Y0, PAD_H), (s * (X - 0.35), Y1, PAD_H + 0.6))
    H.span(bm, (-X, Y0, PAD_H), (-9, Y0 + 0.35, PAD_H + 0.6))
    H.span(bm, (9, Y0, PAD_H), (X, Y0 + 0.35, PAD_H + 0.6))
    H.span(bm, (-X, Y1 - 0.35, PAD_H), (X, Y1, PAD_H + 0.6))


# (v2: no red stripe: the photo's padding runs plain to its top)


# ------------------------------------------------------------------------------------------------- steel
# (the last one 8 from the back wall, clear of the CENTRAL letters)
TRUSS_YS = [-42.0 + 15.0 * k for k in range(7)]  # -42 .. 48


def build_steel(bm):
    # pilasters on the long walls under every truss
    for y in TRUSS_YS:
        for s in (-1, 1):
            H.span(bm, (s * X, y - 0.6, PAD_H + 0.6), (s * (X - 0.9), y + 0.6, EAVE))
    # trusses across the room: bottom chord at the eaves, top chords under the roof, verticals and diagonals
    for y in TRUSS_YS:
        bottom = EAVE - 1.0
        beam(bm, (-X + 0.5, y, bottom), (X - 0.5, y, bottom), 0.7)
        for s in (-1, 1):
            beam(bm, (s * (X - 0.5), y, roof_z(X) - 1.4), (0, y, RIDGE - 1.4), 0.7)
        panels = 8
        for k in range(1, panels):
            x = -X + 2 * X * k / panels
            top = roof_z(x) - 1.4
            beam(bm, (x, y, bottom), (x, y, top), 0.45)
            if k < panels:
                xn = -X + 2 * X * (k + 1) / panels if x < 0 else -X + 2 * X * (k - 1) / panels
                beam(bm, (x, y, bottom), (xn, y, roof_z(xn) - 1.4), 0.4)
    # purlins along the roof between the trusses
    for s in (-1, 1):
        for k in range(1, 6):
            x = s * X * k / 6
            z = roof_z(x) - 1.0
            beam(bm, (x, Y0, z), (x, Y1, z), 0.6)


B.piece("LocalRoom_Steel", STEEL, build_steel, smooth=False)


def build_deck(bm):
    # the roof's underside: two slabs from the eaves to the ridge
    span = math.hypot(X + T, RIDGE - EAVE)
    tilt = math.atan2(RIDGE - EAVE, X + T)
    for s in (-1, 1):
        rot = Matrix.Rotation(s * tilt, 4, "Y")  # (falls from the ridge toward the side wall)
        centre = Vector((s * (X + T) / 2, (Y0 + Y1) / 2, (EAVE + RIDGE) / 2 + 0.6))
        H.box(bm, centre, (span + 1, Y1 - Y0 + 2 * T + 1, 1.0), rot)


P.piece("Preview_Deck", DECK, build_deck, smooth=False)


# ------------------------------------------------------------------------------------------------- windows
WIN_Z0, WIN_Z1 = 17.0, 23.0


def window_ys():
    ys = []
    for a, b in zip(TRUSS_YS[:-1], TRUSS_YS[1:]):
        ys.append(((a + 1.5), (b - 1.5)))
    return ys


def build_window_glow(bm):
    # frosted panes lit like daylight, 0.1 proud of the block (a window band between every pair of pilasters)
    for s in (-1, 1):
        for a, b in window_ys():
            H.span(bm, (s * (X - 0.1), a, WIN_Z0), (s * (X - 0.2), b, WIN_Z1))


def build_window_frames(bm):
    for s in (-1, 1):
        for a, b in window_ys():
            x0, x1 = s * (X - 0.15), s * (X - 0.55)
            H.span(bm, (x0, a - 0.3, WIN_Z0 - 0.4), (x1, b + 0.3, WIN_Z0))
            H.span(bm, (x0, a - 0.3, WIN_Z1), (x1, b + 0.3, WIN_Z1 + 0.4))
            H.span(bm, (x0, a - 0.3, WIN_Z0), (x1, a, WIN_Z1))
            H.span(bm, (x0, b, WIN_Z0), (x1, b + 0.3, WIN_Z1))
            n = 3
            for k in range(1, n):
                m = a + (b - a) * k / n
                H.span(bm, (x0, m - 0.15, WIN_Z0), (x1, m + 0.15, WIN_Z1))


B.piece("LocalRoom_WindowGlow", GLOWWIN, build_window_glow, smooth=False)
B.piece("LocalRoom_WindowFrames", STEEL, build_window_frames, smooth=False)


# ------------------------------------------------------------------------------------------------- entrance
def build_door_glass(bm):
    # glass doors and side lights filling the doorway (x -9..9, up to 12), and a transom, 0.2 thick at the wall's line
    H.span(bm, (-8.6, Y0 - 0.6, 0.05), (8.6, Y0 - 0.4, 11.6))


def build_door_frame(bm):
    y0, y1 = Y0 - 0.8, Y0 - 0.2
    for x in (-9.0, -4.6, 0.0, 4.6, 9.0):
        H.span(bm, (x - 0.35, y0, 0), (x + 0.35, y1, 12.0))
    H.span(bm, (-9.0, y0, 11.6), (9.0, y1, 12.3))
    H.span(bm, (-9.0, y0, 8.6), (9.0, y1, 9.1))
    # push bars on the two middle doors
    for x in (-2.3, 2.3):
        H.span(bm, (x - 1.4, Y0 - 0.2, 3.6), (x + 1.4, Y0 + 0.15, 3.9))


B.piece("LocalRoom_DoorGlass", GLASS, build_door_glass, smooth=False)
B.piece("LocalRoom_DoorFrame", STEEL, build_door_frame, smooth=False)


# ------------------------------------------------------------------------------------------------- back feature wall
def build_slats(bm):
    # vertical timber slats over the back wall from the stripe up to 22, 1.0 wide with 0.6 gaps, 0.4 proud
    x = -X + 1.0
    while x < X - 1.6:
        H.span(bm, (x, Y1 - 0.45, PAD_H + 0.6), (x + 1.0, Y1 - 0.05, 22.0))
        x += 1.6


B.piece("LocalRoom_Slats", TIMBER, build_slats, smooth=False)


def build_letters(bm):
    # CENTRAL across the back gable, facing the room (-Y), 0.4 proud of the gable's inner face
    B.add_text(bm, "CENTRAL", 7.0, 0.2, H.on_front((0, 0, 0), Y1 - 0.25, 29.5))


B.piece("LocalRoom_Letters", LETTERS, build_letters, smooth=False)


def build_front_letters(bm):
    # LOCAL & REGIONAL MEETS over the doors, facing into the room (+Y), 0.4 proud of the front wall
    def place(x, up, depth):
        return Vector((-x, Y0 + 0.05 + depth, 17.5 + up))
    B.add_text(bm, "LOCAL & REGIONAL MEETS", 3.6, 0.2, place)


B.piece("LocalRoom_FrontLetters", LINE_Y, build_front_letters, smooth=False)


# ------------------------------------------------------------------------------------------------- lights and ducts
def bay_ys():
    return [(a + b) / 2 for a, b in zip(TRUSS_YS[:-1], TRUSS_YS[1:])]


LIGHT_XS = (-70, -42, -14, 14, 42, 70)


def build_lamp_housings(bm):
    # long LED strip fittings along the hall (the photo's rows of linear lights), on short drop rods
    for y in bay_ys():
        for x in LIGHT_XS:
            z = roof_z(x) - 2.6
            H.span(bm, (x - 0.8, y - 4.5, z - 0.35), (x + 0.8, y + 4.5, z))
            for dy in (-3.5, 3.5):
                H.span(bm, (x - 0.06, y + dy - 0.06, z), (x + 0.06, y + dy + 0.06, roof_z(x) - 0.4))


def build_lamp_glow(bm):
    for y in bay_ys():
        for x in LIGHT_XS:
            z = roof_z(x) - 2.6
            H.span(bm, (x - 0.6, y - 4.3, z - 0.4), (x + 0.6, y + 4.3, z - 0.35))


B.piece("LocalRoom_LampHousings", STEEL, build_lamp_housings, smooth=False)
B.piece("LocalRoom_LampGlow", LAMP, build_lamp_glow, smooth=False)

DUCT_XS = (-30.0, 30.0)
DUCT_R = 2.4


def duct_z(x):
    return roof_z(abs(x) + DUCT_R) - DUCT_R - 4.0


def build_ducts(bm):
    # two big round spiral air ducts the length of the hall, with seam rings every 8
    for x in DUCT_XS:
        z = duct_z(x)
        H.cylinder(bm, (x, (Y0 + Y1) / 2, z), DUCT_R, Y1 - Y0 - 2, axis="Y", segments=20)
        y = Y0 + 4
        while y < Y1 - 3:
            H.cylinder(bm, (x, y, z), DUCT_R + 0.12, 0.35, axis="Y", segments=20)
            y += 8


def build_duct_hangers(bm):
    for x in DUCT_XS:
        z = duct_z(x)
        for y in TRUSS_YS:
            H.span(bm, (x - 0.08, y + 1.5 - 0.08, z + DUCT_R), (x + 0.08, y + 1.5 + 0.08, roof_z(abs(x)) - 0.4))


B.piece("LocalRoom_Ducts", DUCT, build_ducts)
B.piece("LocalRoom_DuctHangers", STEEL, build_duct_hangers, smooth=False)


# ------------------------------------------------------------------------------------------------- basketball hoops
# Four ceiling-hung hoops at the ends of the two courts across the front half (courts centred x = +-42, y = -24, 72 long),
# each backboard facing along its court; rim 10 up (a real 3.05 m at the game's scale).
HOOPS = ((-76.0, 1), (-8.0, -1), (8.0, 1), (76.0, -1))  # (x of the backboard, the way it faces)
HOOP_Y = -24.0
RIM_Z = 10.0


def build_hoop_frames(bm):
    for x, face in HOOPS:
        top = roof_z(abs(x)) - 0.6
        back = x - face * 2.5
        # the drop: a square mast from the roof to the board's back, two raking braces
        H.span(bm, (back - 0.25, HOOP_Y - 0.25, RIM_Z + 1.0), (back + 0.25, HOOP_Y + 0.25, top))
        for dy in (-3.0, 3.0):
            beam(bm, (back, HOOP_Y + dy, top), (back, HOOP_Y, RIM_Z + 5.0), 0.2)
        beam(bm, (back - face * 3.0, HOOP_Y, top), (back, HOOP_Y, RIM_Z + 3.5), 0.2)
        # the board's mount arm
        H.span(bm, (min(back, x), HOOP_Y - 0.15, RIM_Z + 2.2), (max(back, x), HOOP_Y + 0.15, RIM_Z + 2.5))


def build_backboards(bm):
    for x, face in HOOPS:
        H.span(bm, (x - 0.05, HOOP_Y - 3.0, RIM_Z - 0.5), (x + 0.05, HOOP_Y + 3.0, RIM_Z + 3.0))


def build_board_marks(bm):
    # the white edge round each board and the black shooter's square, 0.05 proud of the glass on its playing side
    for x, face in HOOPS:
        fx = x + face * 0.1
        for (a, b, c, d) in ((-3.0, -2.8, -0.5, 3.0), (2.8, 3.0, -0.5, 3.0), (-3.0, 3.0, -0.5, -0.3), (-3.0, 3.0, 2.8, 3.0)):
            H.span(bm, (fx - 0.05, HOOP_Y + a, RIM_Z + c), (fx + 0.05, HOOP_Y + b, RIM_Z + d))
        for (a, b, c, d) in ((-1.0, -0.85, 0.05, 1.5), (0.85, 1.0, 0.05, 1.5), (-1.0, 1.0, 1.35, 1.5), (-1.0, 1.0, 0.05, 0.2)):
            H.span(bm, (fx - 0.05, HOOP_Y + a, RIM_Z + c), (fx + 0.05, HOOP_Y + b, RIM_Z + d))


def build_rims(bm):
    for x, face in HOOPS:
        H.torus(bm, (x + face * 1.25, HOOP_Y, RIM_Z), 0.75, 0.06, plane="XY", segments=20, sides=6)
        H.span(bm, (min(x, x + face * 0.55), HOOP_Y - 0.2, RIM_Z - 0.06), (max(x, x + face * 0.55), HOOP_Y + 0.2, RIM_Z + 0.06))


B.piece("LocalRoom_HoopFrames", STEEL, build_hoop_frames, smooth=False)
B.piece("LocalRoom_Backboards", BACKBOARD, build_backboards, smooth=False)
B.piece("LocalRoom_BoardMarks", BLACK, build_board_marks, smooth=False)
B.piece("LocalRoom_Rims", RIM, build_rims)


# ------------------------------------------------------------------------------------------------- the divider net
# Across the hall between the courts and the zones (y = 1), from each side wall to the middle aisle (x +-12, open), as
# in the photo: a white pipe under the trusses, the see-through net, a blue vinyl skirt along the floor.
DIV_Y = 1.0
DIV_X0 = 12.0


def build_divider_net(bm):
    for s in (-1, 1):
        H.span(bm, (s * DIV_X0, DIV_Y - 0.04, 6.0), (s * (X - 0.4), DIV_Y + 0.04, EAVE - 2.0))


def build_divider_skirt(bm):
    for s in (-1, 1):
        H.span(bm, (s * DIV_X0, DIV_Y - 0.12, 0.0), (s * (X - 0.4), DIV_Y + 0.12, 6.0))


def build_divider_pipe(bm):
    for s in (-1, 1):
        mid = s * (DIV_X0 + X - 0.4) / 2
        H.cylinder(bm, (mid, DIV_Y, EAVE - 1.8), 0.25, X - 0.4 - DIV_X0, axis="X", segments=8)
        # vertical seams (white tapes) on the skirt every 8
        x = DIV_X0 + 4
        while x < X - 1:
            H.span(bm, (s * x - 0.12, DIV_Y - 0.16, 0.0), (s * x + 0.12, DIV_Y + 0.16, 6.0))
            x += 8


# (not built: the user did not want the dividers, 2026-12-12 "remove the blue dividers, i just wanted to send you a
# reference for the floors and stuff")


# ------------------------------------------------------------------------------------------------- logo panels
# Black padded panels with CENTRAL in blue on both side walls, behind the zones (the photo's logo wall pads).
LOGO_Y0, LOGO_Y1 = 10.0, 30.0


def build_logo_panels(bm):
    for s in (-1, 1):
        H.span(bm, (s * (X - 0.35), LOGO_Y0, 0.0), (s * (X - 0.75), LOGO_Y1, 6.5))


def build_logo_text(bm):
    for s in (-1, 1):
        def place(x, up, depth, s=s):
            # facing into the room: on the +X wall the text faces -X, on the -X wall +X
            return Vector((s * (X - 0.75 - depth), (LOGO_Y0 + LOGO_Y1) / 2 + (-x if s > 0 else x), 3.25 + up))
        B.add_text(bm, "CENTRAL", 3.0, 0.08, place)


B.piece("LocalRoom_LogoPanels", BLACK, build_logo_panels, smooth=False)
B.piece("LocalRoom_LogoText", PAD, build_logo_text, smooth=False)


# ------------------------------------------------------------------------------------------------- export, previews
objects = [ob for ob in B.coll.objects]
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
    camera.data.lens = 22
    camera.data.clip_end = 2000
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = False
    scene.display.shading.show_cavity = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.05, 0.05, 0.06)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_FromDoors", (0, Y0 + 4, 9), (0, Y1, 14)),
        ("_FromBack", (30, Y1 - 6, 14), (-10, Y0, 6)),
        ("_Side", (-70, Y0 + 6, 12), (40, 30, 14)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
lo = [min((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
hi = [max((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
print("LocalRoom_01 triangles:", tris, "total", sum(tris.values()))
print("LocalRoom_01 bounds:", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
print("DONE")
