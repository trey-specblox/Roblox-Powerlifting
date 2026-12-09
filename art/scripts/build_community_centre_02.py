# Builds CommCentre_02: the campus Community Center as ONE main building (2026-12-03, campus stage 3, GAME_DESIGN 44.6;
# user: "I just want one main building. you can make it huge, I want the upstairs of the main building to have the hall
# of fame, i want the hall of fame to be an actual hall, where i could put statues, photos"; plan approved:
# D:\ClaudeScratch\campus\stage3\CC_OneBuilding_Plan.png). Replaces CommCentre_01 (a tall atrium with two timber wings).
#
#   - ONE design, the old atrium's (user: "give it one design, the midle building. just make it one big building"):
#     a big glass hall, 120 x 96, eaves 30, ridge 52: the whole front a glass gable on a dark frame grid (the entrance
#     under a timber-soffit canopy), both sides glass curtain walls on the same grid, dark corner piers, a dark
#     transom at the upper floor's line, a dark standing-seam roof, the back in stone with pilasters and windows
#   - inside: the ATRIUM behind the glass open to the roof; the UPPER FLOOR (top 16.12) everywhere else: the Hall of
#     Fame across the back (y 46..95) and a gallery over each side (x +-22..59, y 1..46), glass balconies round the
#     atrium on three sides, steel columns under the balcony edges; twin grand timber stairs (x +-14..22) rise from the
#     atrium floor to the Hall of Fame (two flights of 11 risers with a landing each)
#   - side doors (y 41..49) onto the park's loop paths, exposed timber trusses
#
# Coordinates: 1 unit = 1 stud, the building's front (glass) toward -Y, front wall's outer face at y = 0, back wall's
# outer face at y = 96, x from -60 to 60, floor top at z = 0.12. In the game the model is turned 180 degrees so the
# front faces the plaza (CommunityCentreConfig). Objects are "CommCentre_<Piece>" with ONE material each; the game
# paints them (StarterGymConfig.PropColourways). Hidden collision comes from CommunityCentreConfig (the meshes are decor).
#
#   blender -b --python art/scripts/build_community_centre_02.py -- <out.blend> <out.glb> <preview.png>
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

B = H.Builder("CommCentre_02")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours only (the game paints every piece).
RENDER = mat("CC_Render", (236, 232, 222), roughness=0.9)
STONE = mat("CC_Stone", (196, 188, 172), roughness=0.9)
TIMBER = mat("CC_Timber", (178, 124, 78), roughness=0.7)
ROOF = mat("CC_Roof", (58, 62, 68), metallic=0.4, roughness=0.5)
FRAME = mat("CC_Frame", (40, 44, 50), metallic=0.6, roughness=0.4)
GLASS = mat("CC_Glass", (150, 190, 205), roughness=0.05, alpha=0.35)
FLOOR = mat("CC_Floor", (214, 210, 200), roughness=0.5)
OAKFLOOR = mat("CC_OakFloor", (170, 120, 76), roughness=0.6)
CEILING = mat("CC_Ceiling", (204, 160, 112), roughness=0.7)
BEAMS = mat("CC_Beams", (120, 80, 50), roughness=0.7)
GLOW = mat("CC_Glow", (255, 220, 170), emission=(255, 214, 160))
NAVY = mat("CC_Navy", (30, 48, 98))
TEAL = mat("CC_Teal", (0, 138, 140))
WARM = mat("CC_Warm", (196, 98, 62))

# ------------------------------------------------------------------------------------------------- dimensions
W = 60.0  # half the width
D = 96.0  # depth (front outer face y = 0, back outer face y = 96)
T = 1.0  # wall thickness
RA, HA = 52.0, 30.0  # the roof's ridge and eave line (top of the roof at x = 0 and x = +-60)
OV = 1.5  # eave overhang at the sides
GOV = 1.0  # gable overhang front and back
RT = 1.2  # roof thickness
FL = 0.12  # floor top
SA = (RA - HA) / W  # the roof's slope
GX = 22.0  # the glass gable's half width (the atrium behind it)
VOID_Y = 46.0  # the atrium runs from the front to here (the Hall of Fame's balcony edge)
UF_BOT, UF_TOP = 15.32, 16.12  # the upper floor slab (ground storey 16, the Hall of Fame above)
DOOR_W, DOOR_H = 20.0, 12.0  # the front entrance (open, no glass)
SIDE_DOOR = (41.0, 49.0)  # the side doors' y range (onto the park's loop paths)
SIDE_DOOR_H = 12.0
LANTERN = (0.0, 0.0, 0.0, 0.0)  # (no ridge lantern: the middle building's plain roof)
# The twin stairs (x 13..21 and mirrored): 22 risers in two flights of 11 with a 4-deep landing, 1-stud treads.
STAIR_X = (13.0, 21.0)  # (a stud inside the balcony's column line at x 22)
RISE = (UF_TOP - FL) / 22
# The stairs reach the floor exactly at the atrium's back edge (y 46): 10 treads, a 4-deep landing, 10 treads.
STAIR_Y0 = VOID_Y - 24.0  # the first riser, y 22
LANDING = (STAIR_Y0 + 10.0, STAIR_Y0 + 14.0)  # y 32..36
COLUMNS = [(sx * GX, y) for sx in (1, -1) for y in (12.0, 24.0, 35.0)] + [(sx * 7.3, VOID_Y) for sx in (1, -1)] \
    + [(sx * GX, VOID_Y) for sx in (1, -1)]


def roof_top(x):
    return RA - SA * abs(x)


def roof_under(x):
    return roof_top(x) - RT


objects = []


def prism(bm, outline_uz, axis, w0, w1):
    """A flat (u, z) shape pushed along the wall's normal from w0 to w1: axis "y" = a wall facing +-Y (u = x),
    axis "x" = a wall facing +-X (u = y). Faces come out pointing outward whatever the winding."""
    tmp = bmesh.new()
    if axis == "y":
        front = [tmp.verts.new((u, w0, z)) for u, z in outline_uz]
        vec = (0, w1 - w0, 0)
    else:
        front = [tmp.verts.new((w0, u, z)) for u, z in outline_uz]
        vec = (w1 - w0, 0, 0)
    face = tmp.faces.new(front)
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=vec)
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def wall(bm, axis, w0, w1, u0, u1, zb, top, holes=(), splits=()):
    """A wall from u0 to u1, bottom zb, top line top(u) (straight between split points), with rectangular holes
    (ua, ub, za, zb). Built from convex strips, so nothing is folded."""
    cuts = {u0, u1}
    for ua, ub, _, _ in holes:
        cuts.update((ua, ub))
    cuts.update(s for s in splits if u0 < s < u1)
    cuts = sorted(c for c in cuts if u0 <= c <= u1)
    for s0, s1 in zip(cuts, cuts[1:]):
        if s1 - s0 < 1e-6:
            continue
        over = sorted((za, zb2) for ua, ub, za, zb2 in holes if ua <= s0 + 1e-6 and ub >= s1 - 1e-6)
        z = zb
        for za, zb2 in over:
            if za > z + 1e-6:
                prism(bm, [(s0, z), (s1, z), (s1, za), (s0, za)], axis, w0, w1)
            z = max(z, zb2)
        t0, t1 = top(s0), top(s1)
        if min(t0, t1) > z + 1e-6:
            prism(bm, [(s0, z), (s1, z), (s1, t1), (s0, t0)], axis, w0, w1)


def battens(bm, axis, w0, w1, u0, u1, zb, top, holes=(), pitch=1.1, width=0.36):
    """Vertical timber battens over a cladding board, stopping at the holes."""
    n = int((u1 - u0 - width) / pitch)
    start = u0 + (u1 - u0 - n * pitch) / 2
    for k in range(n + 1):
        uc = start + k * pitch
        a, b = uc - width / 2, uc + width / 2
        if a < u0 or b > u1:
            continue
        z = zb
        zt = min(top(a), top(b))
        cuts = sorted((za, zb2) for ua, ub, za, zb2 in holes if ub > a - 0.25 and ua < b + 0.25)
        for za, zb2 in cuts:
            if za - 0.3 > z + 0.2:
                prism(bm, [(a, z), (b, z), (b, za - 0.3), (a, za - 0.3)], axis, w0, w1)
            z = max(z, zb2 + 0.3)
        if zt > z + 0.2:
            prism(bm, [(a, z), (b, z), (b, zt), (a, zt)], axis, w0, w1)


def hole_frame(bm, axis, w0, w1, ua, ub, za, zb, t=0.3, transom=None, mullion=None):
    """A frame round a hole (inside its edges), optional cross bars."""
    prism(bm, [(ua, za), (ua + t, za), (ua + t, zb), (ua, zb)], axis, w0, w1)
    prism(bm, [(ub - t, za), (ub, za), (ub, zb), (ub - t, zb)], axis, w0, w1)
    prism(bm, [(ua + t - 0.05, za), (ub - t + 0.05, za), (ub - t + 0.05, za + t), (ua + t - 0.05, za + t)], axis, w0, w1)
    prism(bm, [(ua + t - 0.05, zb - t), (ub - t + 0.05, zb - t), (ub - t + 0.05, zb), (ua + t - 0.05, zb)], axis, w0, w1)
    if transom is not None:
        prism(bm, [(ua + t - 0.05, transom - t / 2), (ub - t + 0.05, transom - t / 2), (ub - t + 0.05, transom + t / 2),
                   (ua + t - 0.05, transom + t / 2)], axis, w0 + 0.05, w1 - 0.05)
    if mullion is not None:
        prism(bm, [(mullion - t / 2, za + t - 0.05), (mullion + t / 2, za + t - 0.05), (mullion + t / 2, zb - t + 0.05),
                   (mullion - t / 2, zb - t + 0.05)], axis, w0 + 0.05, w1 - 0.05)


def hole_glass(bm, axis, wmid, ua, ub, za, zb, t=0.3):
    prism(bm, [(ua + t - 0.05, za + t - 0.05), (ub - t + 0.05, za + t - 0.05), (ub - t + 0.05, zb - t + 0.05),
               (ua + t - 0.05, zb - t + 0.05)], axis, wmid - 0.05, wmid + 0.05)


def beam_between(bm, p, q, y, width=0.6, depth=0.8, below=0.0):
    """A beam in the XZ plane at a fixed y, from p to q (each (x, z))."""
    p, q = Vector((p[0], y, p[1] - below)), Vector((q[0], y, q[1] - below))
    ang = math.atan2(q.z - p.z, q.x - p.x)
    H.box(bm, (p + q) / 2, ((q - p).length, width, depth), Matrix.Rotation(-ang, 4, "Y"))


def beam_along_y(bm, p, q, x, width=0.6, depth=0.8, below=0.0):
    """Like beam_between, but running along y (p, q = (y, z)) at a fixed x."""
    p, q = Vector((x, p[0], p[1] - below)), Vector((x, q[0], q[1] - below))
    ang = math.atan2(q.z - p.z, q.y - p.y)
    H.box(bm, (p + q) / 2, (width, (q - p).length, depth), Matrix.Rotation(ang, 4, "X"))


# ------------------------------------------------------------------------------------------------- openings
CENTRES = (30.0, 40.0, 50.0)  # the window columns either side of the glass gable (front and back)
FRONT_GROUND = [(c - 3.0, c + 3.0, 4.0, 12.0) for c in CENTRES]
FRONT_UPPER = [(c - 3.0, c + 3.0, 19.5, 27.5) for c in CENTRES]
# The back: the same columns, a pair under the Hall of Fame's middle, and three high in the gable over its photo wall.
BACK_GROUND = FRONT_GROUND + [(-15.0, -9.0, 4.0, 12.0), (9.0, 15.0, 4.0, 12.0)]
BACK_GABLE = [(-18.0, -12.0, 32.0, 42.0), (-3.0, 3.0, 33.0, 44.0), (12.0, 18.0, 32.0, 42.0)]
# Side walls (x = +-59..60, u = y): six windows a storey and the side door (a window over it upstairs).
SIDE_CENTRES = (10.0, 22.0, 34.0, 58.0, 70.0, 82.0)
SIDE_HOLES = [(SIDE_DOOR[0], SIDE_DOOR[1], 0.0, SIDE_DOOR_H)] + [(c - 3.0, c + 3.0, 4.0, 12.0) for c in SIDE_CENTRES]
SIDE_UPPER = [(c - 3.0, c + 3.0, 19.5, 27.5) for c in SIDE_CENTRES + (45.0,)]
SIDE_TOP = roof_under(W) + 0.35  # into the roof slab at the side walls (hidden)
BAND = (15.3, 16.5)  # the stone floor band outside
PILASTERS = (4.0, 16.0, 28.0, 40.0, 50.0, 64.0, 76.0, 88.0)  # stone pilasters along the sides (between the windows)


def mirrored(holes):
    return [(-ub, -ua, za, zb) for ua, ub, za, zb in holes]


def both_sides(holes):
    return holes + mirrored(holes)


# ------------------------------------------------------------------------------------------------- Render (cores)
def render_walls(bm):
    gable = lambda u: roof_under(u) + 0.3  # noqa: E731
    # The back gable, whole width (the front and the sides are glass).
    wall(bm, "y", D - T, D, -W + 0.6, W - 0.6, 0.0, gable, both_sides(FRONT_GROUND) + BACK_GROUND[3:] + BACK_GABLE,
         splits=(0.0,))


objects.append(B.piece("CommCentre_Render", RENDER, render_walls, smooth=False))


# ------------------------------------------------------------------------------------------------- Stone
def stone(bm):
    # The whole back in stone (over the render), 0.2 proud, under the roof, with its windows; a band at the floor.
    wall(bm, "y", D, D + 0.2, -W + 0.6, W - 0.6, 0.0, lambda u: roof_under(u) + 0.2,
         both_sides(FRONT_GROUND) + BACK_GROUND[3:] + BACK_GABLE, splits=(0.0,))
    H.span(bm, (-W + 0.6, D + 0.2, BAND[0]), (W - 0.6, D + 0.55, BAND[1]))
    # Stone pilasters (between the back's windows; the middle one stops under the high gable window).
    for x in (-55.0, -45.0, -35.0, -20.0, 0.0, 20.0, 35.0, 45.0, 55.0):
        top = 31.0 if x == 0.0 else roof_under(abs(x) + 0.8) - 0.3
        H.span(bm, (x - 0.8, D + 0.2, 3.0), (x + 0.8, D + 0.7, top))


objects.append(B.piece("CommCentre_Stone", STONE, stone, smooth=False))


# ------------------------------------------------------------------------------------------------- Timber
def timber(bm):
    # The entrance canopy's soffit (warm timber under the dark top), sloping up outward.
    prism(bm, [(0.6, 13.0), (-8.0, 13.8), (-8.0, 14.4), (0.6, 13.6)], "x", -16.0, 16.0)


objects.append(B.piece("CommCentre_Timber", TIMBER, timber, smooth=False))


# ------------------------------------------------------------------------------------------------- Roof
def slope_slab(bm, xa, za, xb, zb, y0, y1, thick):
    prism(bm, [(xa, za), (xb, zb), (xb, zb - thick), (xa, za - thick)], "y", y0, y1)


def seams(bm, xa, za, xb, zb, y0, y1, pitch=2.4):
    """Standing seams down a roof slope (thin ribs on top)."""
    length = math.hypot(xb - xa, zb - za)
    ang = math.atan2(zb - za, xb - xa)
    rot = Matrix.Rotation(-ang, 4, "Y")
    mid = Vector(((xa + xb) / 2, 0, (za + zb) / 2))
    normal = Vector((-math.sin(ang), 0, math.cos(ang)))
    n = int((y1 - y0) / pitch)
    for k in range(1, n):
        y = y0 + k * (y1 - y0) / n
        H.box(bm, mid + normal * 0.09 + Vector((0, y, 0)), (length - 0.2, 0.14, 0.18), rot)


ROOF_SPANS = ((-GOV, D + GOV, 0.0),)


def roof(bm):
    xe = W + OV
    for sgn in (1, -1):
        for y0, y1, xi in ROOF_SPANS:
            slope_slab(bm, sgn * xi, roof_top(xi), sgn * xe, roof_top(xe), y0, y1, RT)
            seams(bm, sgn * (xi + 0.3), roof_top(xi + 0.3), sgn * xe, roof_top(xe), y0, y1)
        # The side doors' canopies (a small lean-to over each door).
        xd0, xd1 = (W + 0.3, W + 4.5) if sgn > 0 else (-W - 4.5, -W - 0.3)
        zin, zout = 14.2, 13.4
        x_in, x_out = (xd0, xd1) if sgn > 0 else (xd1, xd0)
        prism(bm, [(x_in, zin), (x_out, zout), (x_out, zout - 0.5), (x_in, zin - 0.5)], "y",
              SIDE_DOOR[0] - 1.5, SIDE_DOOR[1] + 1.5)
    # The ridge cap.
    H.box(bm, (0.0, D / 2, RA + 0.12), (1.4, D + 2 * GOV + 0.2, 0.5), Matrix.Identity(4))
    # The entrance canopy's top.
    prism(bm, [(0.6, 13.6), (-8.0, 14.4), (-8.0, 14.9), (0.6, 14.1)], "x", -16.0, 16.0)


objects.append(B.piece("CommCentre_Roof", ROOF, roof, smooth=False))


# ------------------------------------------------------------------------------------------------- Ceiling
def ceiling(bm):
    for sgn in (1, -1):
        for y0, y1, xi in ROOF_SPANS:
            ya, yb = max(y0, 0.6), min(y1, D - T)
            xa = sgn * xi
            slope_slab(bm, xa, roof_under(xi), sgn * (W - T), roof_under(W - T), ya, yb, 0.1)


objects.append(B.piece("CommCentre_Ceiling", CEILING, ceiling, smooth=False))


# ------------------------------------------------------------------------------------------------- Beams
TRUSS_Y = (12.0, 24.0, 36.0, 48.0, 60.0, 72.0, 84.0)


def beams(bm):
    under = 0.1 + 0.4
    collar = 43.5  # the open trusses' collar tie (over the atrium)
    cx = (roof_under(0.0) - under - collar - 0.4) / SA  # where the collar meets the rafters
    for y in TRUSS_Y:
        open_truss = y < VOID_Y  # over the atrium: no tie beam across it (Studio 2026-12-03: the tie beams cut across
        # the screen wall seen from the entrance), only over the galleries either side, and a high collar instead
        if open_truss:
            for sgn in (1, -1):
                x0, x1 = (GX + 0.5, W - T) if sgn > 0 else (-W + T, -GX - 0.5)
                H.span(bm, (x0, y - 0.4, HA - 0.6), (x1, y + 0.4, HA + 0.3))
            H.span(bm, (-cx, y - 0.35, collar - 0.4), (cx, y + 0.35, collar + 0.4))
        else:
            H.span(bm, (-W + T, y - 0.4, HA - 0.6), (W - T, y + 0.4, HA + 0.3))
        for sgn in (1, -1):
            xa = sgn * (W - T)
            beam_between(bm, (0.0, roof_under(0.0)), (xa, roof_under(W - T)), y, 0.6, 0.8, below=under)
            if not open_truss:
                beam_between(bm, (sgn * 2.0, HA + 0.3), (sgn * 24.0, roof_under(24.0) - under * 2), y, 0.45, 0.5)
        H.span(bm, (-0.35, y - 0.35, collar + 0.4 if open_truss else HA + 0.3), (0.35, y + 0.35, roof_under(0.0) - 0.6))
    # Joists under the upper floor (the ground floor's ceiling): across the back band and the side galleries.
    for y in (50.0, 56.0, 62.0, 68.0, 74.0, 80.0, 86.0, 92.0):
        H.span(bm, (-W + T, y - 0.3, UF_BOT - 0.6), (W - T, y + 0.3, UF_BOT))
    for sgn in (1, -1):
        x0, x1 = (GX, W - T) if sgn > 0 else (-W + T, -GX)
        for y in (6.0, 12.0, 18.0, 24.0, 30.0, 36.0, 42.0):
            H.span(bm, (x0, y - 0.3, UF_BOT - 0.6), (x1, y + 0.3, UF_BOT))
    # The balcony beams round the atrium (deeper than the joists), with the floor's edge on them.
    for sgn in (1, -1):
        H.span(bm, (sgn * GX - 0.35, T, UF_BOT - 1.1), (sgn * GX + 0.35, VOID_Y + 0.35, UF_TOP))
    H.span(bm, (-GX, VOID_Y - 0.35, UF_BOT - 1.1), (GX, VOID_Y + 0.35, UF_TOP))


objects.append(B.piece("CommCentre_Beams", BEAMS, beams, smooth=False))


# ------------------------------------------------------------------------------------------------- Frame + Glass
FRONT_MULLIONS = [x * 5.0 - 57.5 for x in range(24)]  # every 5 across the front (x -57.5..57.5)
SIDE_MULLIONS = [y * 6.0 for y in range(1, 16)]  # every 6 along each side (y 6..90)
TRANSOMS = (DOOR_H, UF_TOP, 24.0, 32.0, 40.0, 47.0)  # the front's bars (the upper floor's line among them)
SIDE_TRANSOMS = (DOOR_H, UF_TOP, 23.0)
EAVE_IN = roof_under(W - 0.6) + 0.3  # the curtain's top at the sides (into the roof slab)


def front_glass_top(x):
    return roof_under(abs(x)) - 0.05


def frame(bm):
    # The four corners: dark piers, front corners full height into the roof's edge.
    for sgn in (1, -1):
        H.span(bm, (sgn * W - 0.6, -0.2, 0.0), (sgn * W + 0.6, 1.2, roof_under(W - 0.6) + 0.3))
        H.span(bm, (sgn * W - 0.6, D - 1.4, 0.0), (sgn * W + 0.6, D + 0.4, roof_under(W - 0.6) + 0.3))
    # The front glass gable: mullions every 5 (none across the door), transoms, the sloped heads under the roof.
    for x in FRONT_MULLIONS:
        z0 = DOOR_H if abs(x) < DOOR_W / 2 - 0.01 else 0.0
        H.span(bm, (x - 0.2, 0.0, z0), (x + 0.2, 0.6, roof_under(abs(x) + 0.2) + 0.3))
    for z in TRANSOMS:
        half = min(W - 0.6, (roof_under(0.0) - z) / SA)
        if half > 1.0:
            depth = (0.0, 0.7) if z == UF_TOP else (0.05, 0.55)
            hh = 0.45 if z == UF_TOP else 0.2
            H.span(bm, (-half, depth[0], z - hh), (half, depth[1], z + hh))
    for sgn in (1, -1):
        xa = sgn * (W - 0.6)
        beam_between(bm, (0.0, roof_under(0.0)), (xa, roof_under(W - 0.6)), 0.3, width=0.6, depth=0.5, below=0.25)
    for x in (-DOOR_W / 2, DOOR_W / 2):
        H.span(bm, (x - 0.5, -0.4, 0.0), (x + 0.5, 0.8, DOOR_H + 0.5))
    H.span(bm, (-DOOR_W / 2 - 0.5, -0.4, DOOR_H), (DOOR_W / 2 + 0.5, 0.8, DOOR_H + 0.7))
    # The sides: mullions every 6, transoms (the upper floor's line deeper), a head under the eave; the side doors open.
    for sgn in (1, -1):
        x0, x1 = (W - 0.6, W) if sgn > 0 else (-W, -W + 0.6)
        for y in SIDE_MULLIONS:
            z0 = SIDE_DOOR_H if SIDE_DOOR[0] - 0.01 < y < SIDE_DOOR[1] + 0.01 else 0.0
            H.span(bm, (x0, y - 0.2, z0), (x1, y + 0.2, EAVE_IN))
        for z in SIDE_TRANSOMS:
            xd = (x0 - 0.1, x1 + 0.1) if z == UF_TOP else (x0 + 0.05, x1 - 0.05)
            hh = 0.45 if z == UF_TOP else 0.2
            H.span(bm, (xd[0], 0.6, z - hh), (xd[1], D - 1.4, z + hh))
        H.span(bm, (x0 - 0.05, 0.6, EAVE_IN - 0.6), (x1 + 0.05, D - 1.4, EAVE_IN))
        H.span(bm, (x0, 0.6, 0.0), (x1, D - 1.4, 0.4))  # the sill along the floor
        xw = (x0 - 0.1, x1 + 0.1)
        for y in SIDE_DOOR:
            H.span(bm, (xw[0], y - 0.25, 0.0), (xw[1], y + 0.25, SIDE_DOOR_H + 0.5))
        H.span(bm, (xw[0], SIDE_DOOR[0] - 0.25, SIDE_DOOR_H), (xw[1], SIDE_DOOR[1] + 0.25, SIDE_DOOR_H + 0.6))
    # The back's window frames.
    for ua, ub, za, zb in both_sides(FRONT_GROUND) + BACK_GROUND[3:]:
        hole_frame(bm, "y", D - 0.6, D + 0.35, ua, ub, za, zb, transom=9.0)
    for ua, ub, za, zb in BACK_GABLE:
        hole_frame(bm, "y", D - 0.6, D + 0.35, ua, ub, za, zb, mullion=(ua + ub) / 2)
    # The entrance canopy: fascia and two posts.
    H.span(bm, (-16.3, -8.4, 13.55), (16.3, -8.0, 15.0))
    for x in (-14.0, 14.0):
        H.cylinder(bm, (x, -7.0, 6.9), 0.35, 13.8, segments=12)
    # The balconies round the atrium: a steel handrail 3.5 over the floor, posts every few studs.
    rail = UF_TOP + 3.5
    for sgn in (1, -1):
        x = sgn * GX
        H.span(bm, (x - 0.25, T + 0.2, rail - 0.25), (x + 0.25, VOID_Y, rail))
        y = T + 0.5
        while y < VOID_Y - 0.2:
            H.span(bm, (x - 0.1, y - 0.1, UF_TOP), (x + 0.1, y + 0.1, rail - 0.25))
            y += 5.0
    H.span(bm, (-STAIR_X[0], VOID_Y - 0.25, rail - 0.25), (STAIR_X[0], VOID_Y + 0.25, rail))
    for x in (-STAIR_X[0], -7.0, 0.0, 7.0, STAIR_X[0]):
        H.span(bm, (x - 0.1, VOID_Y - 0.1, UF_TOP), (x + 0.1, VOID_Y + 0.1, rail - 0.25))
    # The stairs: a steel stringer under each flight on both sides, handrails 3.2 over the treads' noses.
    for sgn in (1, -1):
        for xs in (STAIR_X[0], STAIR_X[1]):
            # (0.10, not 0.15: the stringer's outer side face stands 0.05 PROUD of the treads' ends at x 13 / 21. At 0.15
            #  the two lay in one plane and flickered between timber and steel; user 2026-12-08. The uploaded model
            #  still has 0.15: CommunityCentre.luau narrows the treads a hair until the next upload)
            x = sgn * xs + (-0.10 if xs == STAIR_X[1] else 0.10) * sgn
            for y0, z0 in ((STAIR_Y0, FL), (LANDING[1], FL + 11 * RISE)):
                y1, z1 = y0 + 10.0, z0 + 10 * RISE
                beam_along_y(bm, (y0 + 1.0, z0 + RISE), (y1 + 1.0, z1 + RISE), x, width=0.3, depth=0.9, below=0.2)
                for k in range(0, 11, 2):
                    yk, zk = y0 + k + 0.5, z0 + (k + 1) * RISE
                    H.span(bm, (x - 0.1, yk - 0.08, zk), (x + 0.1, yk + 0.08, zk + 3.2))
                beam_along_y(bm, (y0 + 0.5, z0 + RISE + 3.2), (y1 + 0.5, z1 + RISE + 3.2), x, width=0.25, depth=0.25)


objects.append(B.piece("CommCentre_Frame", FRAME, frame, smooth=False))


def columns(bm):
    for x, y in COLUMNS:
        H.cylinder(bm, (x, y, (FL + UF_BOT - 1.1) / 2), 0.45, UF_BOT - 1.1 - FL, segments=12)


objects.append(B.piece("CommCentre_Columns", FRAME, columns, smooth=False))


def glass(bm):
    g = front_glass_top
    for sgn in (1, -1):
        xa, xb = sgn * (W - 0.6), sgn * DOOR_W / 2
        lo, hi = min(xa, xb), max(xa, xb)
        # Each side of the door: the gable's slope from the door to the corner (the corner's top is lower).
        prism(bm, [(lo, 0.0), (hi, 0.0), (hi, g(hi)), (lo, g(lo))], "y", 0.25, 0.35)
    xb = DOOR_W / 2
    prism(bm, [(-xb, DOOR_H), (xb, DOOR_H), (xb, g(xb)), (0.0, g(0.0)), (-xb, g(xb))], "y", 0.25, 0.35)
    for sgn in (1, -1):
        xm = sgn * (W - 0.3)
        H.span(bm, (xm - 0.05, 0.6, 0.0), (xm + 0.05, SIDE_DOOR[0], EAVE_IN - 0.3))
        H.span(bm, (xm - 0.05, SIDE_DOOR[1], 0.0), (xm + 0.05, D - 1.4, EAVE_IN - 0.3))
        H.span(bm, (xm - 0.05, SIDE_DOOR[0], SIDE_DOOR_H), (xm + 0.05, SIDE_DOOR[1], EAVE_IN - 0.3))
    for ua, ub, za, zb in both_sides(FRONT_GROUND) + BACK_GROUND[3:] + BACK_GABLE:
        hole_glass(bm, "y", D - 0.3, ua, ub, za, zb)
    # The balconies' glass under the handrails.
    rail = UF_TOP + 3.25
    for sgn in (1, -1):
        H.span(bm, (sgn * GX - 0.05, T + 0.3, UF_TOP + 0.05), (sgn * GX + 0.05, VOID_Y - 0.2, rail))
    H.span(bm, (-STAIR_X[0] + 0.2, VOID_Y - 0.05, UF_TOP + 0.05), (STAIR_X[0] - 0.2, VOID_Y + 0.05, rail))


objects.append(B.piece("CommCentre_Glass", GLASS, glass, smooth=False))


# ------------------------------------------------------------------------------------------------- Floors + stairs
def floor(bm):
    H.span(bm, (-W + 0.5, 0.0, 0.0), (W - 0.5, D - 0.5, FL))
    H.span(bm, (-16.0, -8.0, 0.0), (16.0, 0.0, FL))
    for sgn in (1, -1):
        x0, x1 = (W - 0.5, W + 4.5) if sgn > 0 else (-W - 4.5, -W + 0.5)
        H.span(bm, (x0, SIDE_DOOR[0] - 1.5, 0.0), (x1, SIDE_DOOR[1] + 1.5, FL))


def upper_floor(bm):
    # The Hall of Fame floor (warm oak): the back band and the two side galleries round the atrium.
    H.span(bm, (-W + T, VOID_Y, UF_BOT), (W - T, D - T, UF_TOP))
    for sgn in (1, -1):
        x0, x1 = (GX, W - T) if sgn > 0 else (-W + T, -GX)
        H.span(bm, (x0, T, UF_BOT), (x1, VOID_Y, UF_TOP))


def stairs(bm):
    for sgn in (1, -1):
        x0, x1 = sgn * STAIR_X[0], sgn * STAIR_X[1]
        lo, hi = min(x0, x1), max(x0, x1)
        for y0, z0 in ((STAIR_Y0, FL), (LANDING[1], FL + 11 * RISE)):
            for k in range(10):
                zt = z0 + (k + 1) * RISE
                H.span(bm, (lo, y0 + k, zt - 0.4), (hi, y0 + k + 1.05, zt))
        zl = FL + 11 * RISE
        H.span(bm, (lo, LANDING[0], zl - 0.5), (hi, LANDING[1], zl))
        for x in (lo + 0.4, hi - 0.4):
            H.span(bm, (x - 0.3, LANDING[0] + 1.7, FL), (x + 0.3, LANDING[0] + 2.3, zl - 0.5))


objects += [
    B.piece("CommCentre_Floor", FLOOR, floor, smooth=False),
    B.piece("CommCentre_UpperFloor", OAKFLOOR, upper_floor, smooth=False),
    B.piece("CommCentre_Stairs", TIMBER, stairs, smooth=False),
]

RING_Y = 13.0  # the CENTRAL floor ring near the door, under the screen cube (high, by the truss at y 12, so the view to the stairs and the Hall of Fame stays open)


def inlay_ring(bm):
    H.lathe_z(bm, [(9.0, FL - 0.02), (10.4, FL - 0.02), (10.4, FL + 0.05), (9.0, FL + 0.05)], 48,
              Vector((0, RING_Y, 0)))
    B.add_text(bm, "CENTRAL", 3.0, 0.035, lambda x, up, d: Vector((x, RING_Y + up, FL - 0.02 + d)))
    H.span(bm, (-0.8, 1.0, FL - 0.02), (0.8, RING_Y - 10.4 + 0.2, FL + 0.05))
    H.span(bm, (-0.8, RING_Y + 10.2, FL - 0.02), (0.8, VOID_Y + 8.0, FL + 0.05))


def inlay_west(bm):
    H.span(bm, (-W + 2.0, RING_Y - 0.8, FL - 0.02), (-10.4 + 0.2, RING_Y + 0.8, FL + 0.05))


def inlay_east(bm):
    H.span(bm, (10.4 - 0.2, RING_Y - 0.8, FL - 0.02), (W - 2.0, RING_Y + 0.8, FL + 0.05))


objects += [
    B.piece("CommCentre_InlayRing", NAVY, inlay_ring, smooth=False),
    B.piece("CommCentre_InlayWest", TEAL, inlay_west, smooth=False),
    B.piece("CommCentre_InlayEast", WARM, inlay_east, smooth=False),
]


def glow(bm):
    # Warm coves under the balcony beams (the atrium side) and under the canopy's front edge.
    for sgn in (1, -1):
        x0, x1 = (GX - 0.5, GX - 0.35) if sgn > 0 else (-GX + 0.35, -GX + 0.5)
        H.span(bm, (x0, 2.0, UF_BOT - 1.4), (x1, VOID_Y - 1.0, UF_BOT - 1.1))
    H.span(bm, (-GX + 1.0, VOID_Y - 0.5, UF_BOT - 1.4), (GX - 1.0, VOID_Y - 0.35, UF_BOT - 1.1))
    H.span(bm, (-15.5, -7.9, 13.62), (15.5, -7.6, 13.72))


objects.append(B.piece("CommCentre_Glow", GLOW, glow, smooth=False))

# Budgets: the shell is a hero piece (CLAUDE.md, GAME_DESIGN 44.3): pieces over 5,000 get a written budget.
BUDGETS = {"CommCentre_Timber": 16000, "CommCentre_Frame": 16000, "CommCentre_Roof": 12000, "CommCentre_Render": 8000,
           "CommCentre_Stone": 8000}
for ob in objects:
    if ob.name in BUDGETS:
        ob["tri_budget"] = BUDGETS[ob.name]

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
    camera.data.lens = 26
    camera.data.clip_end = 2000
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = True
    scene.display.shading.show_cavity = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.62, 0.66, 0.72)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_Front", (-70, -110, 30), (0, 30, 22)),
        ("_Back", (80, 170, 50), (0, 48, 16)),
        ("_Atrium", (0, 4, 8), (0, 46, 20)),
        ("_Stairs", (-6, 10, 6), (18, 40, 9)),
        ("_Hall", (-50, 50, 21), (40, 80, 20)),
        ("_Gallery", (52, 4, 21), (0, 40, 16)),
        ("_Top", (0, -40, 190), (0, 48, 0)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
lo = [min((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
hi = [max((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
print("CommCentre_02 triangles:", tris, "total", sum(tris.values()))
print("CommCentre_02 bounds:", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
print("DONE")
