# Builds GymExterior_02 (02, 2026-12-03: real windows, see WINDOWS; 01 had no openings): Elite Prep Gym's new outside (2026-12-03, campus master plan v4 stage 2; user: "It is supposed
# to be a high-tech, futureized luxury fancy gym. It does not look good or make sense for it to be full brick, I also
# think the roof just looks very plain"; the luxury-gym front in the reference video x_gcuRLfIVw: a smooth stone wall
# with lit letters, wide steps, warm hidden light). A SKIN over the code-built gym (StarterGymBuilder): nothing inside
# changes (the hall, the rooms, the roof's underside and its 12 skylights stay as they are).
#
#   GymSkin_*   walls all round: Plinth (dark granite, 0..3), Panels (white, with the WINDOWS left open), Glass (two
#               ribbons of tinted privacy glass, not over the windows), Window (clear glass in the windows), Fins (dark
#               aluminium, every 6), Led (a cool line at the floor level), Gable (the glazed gable ends), GableSeams.
#   GymEntry_*  the entrance: Portal (dark metal frame round the lobby's glass front), Curtain (glass above it),
#               Mullions, Canopy (a thin cantilever), CanopyGlow, Fin (two smooth stone fins either side, taller than
#               the roof's edge), Letters (ELITE and PREP, lit, warm).
#   GymRoof_*   the roof: Skin (dark standing-seam metal over both slopes, with the 12 skylights left open), Seams,
#               Glass (the skylights), Lantern (a glazed ridge lantern's frame and cap), LanternGlass, Fascia (white
#               edges round the eaves and the gable rakes), FasciaGlow (LED lines under them).
#
# Coordinates: built straight in GAME coordinates (studs): a game point (X, Y, Z) is Blender (-X, Z, Y), the same turn
# the importer makes, so the uploaded model needs no turning in the game. Gym: x -126..126, front wall's outer face
# z -37, back 107.1, walls 0..28, eaves y ~29.1 at z -37 / 107, ridge at z 35 (rise 21 over 72).
#
#   blender -b --python art/scripts/build_gym_exterior_01.py -- <out.blend> <out.glb> <preview_dir>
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

B = H.Builder("GymExterior_02")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


# Preview colours (the game paints every piece: StarterGymConfig.PropColourways).
PANEL = mat("GE_Panel", (236, 236, 232), roughness=0.5)
PLINTH = mat("GE_Plinth", (52, 54, 58), roughness=0.5)
GLASS = mat("GE_Glass", (40, 54, 68), metallic=0.3, roughness=0.08)
FIN = mat("GE_Fin", (44, 48, 56), metallic=0.7, roughness=0.35)
LED = mat("GE_Led", (215, 238, 255), emission=(215, 238, 255))
WARM = mat("GE_Warm", (255, 214, 160), emission=(255, 214, 160))
STONE = mat("GE_Stone", (232, 228, 220), roughness=0.7)
ROOF = mat("GE_Roof", (50, 54, 62), metallic=0.5, roughness=0.45)
SKY = mat("GE_Sky", (150, 190, 210), roughness=0.05, alpha=0.4)

# ------------------------------------------------------------------------------------------------- the gym's numbers
X_HALF = 126.0
FRONT_Z, BACK_Z = -37.0, 107.1
WALL_TOP = 28.0
RIDGE_Z = 35.0
SLOPE = 21.0 / 72.0  # the roof's rise over run
COS = 1 / math.sqrt(1 + SLOPE * SLOPE)
EAVE_Y = 29.09  # the existing roof slabs' top at the walls' faces
OVER = 1.2  # eave overhang past the walls
LOBBY_HALF = 45.0  # the lobby's glass front: x -45..45, y 0..13
SKY_XS = (-75.8, -45.5, -15.2, 15.2, 45.5, 75.8)
SKY_HALF_W = 24.3 / 2
SKY_Z_FRONT = (7.9, 28.9)  # the front skylights' band (horizontal z)
SKY_Z_BACK = (2 * RIDGE_Z - 28.9, 2 * RIDGE_Z - 7.9)


def G(x, y, z):
    """A game point (x, y, z) in Blender."""
    return Vector((-x, z, y))


def gspan(bm, lo, hi):
    """A box between two game corners."""
    H.span(bm, G(*lo), G(*hi))


def roof_y(z):
    """The existing roof slabs' top at game z (both slopes: it rises from each eave to the ridge)."""
    return EAVE_Y + (RIDGE_Z - abs(z - RIDGE_Z) - FRONT_Z) * SLOPE


def sloped(bm, x0, x1, z0, z1, above, thick):
    """A box lying on the roof between game z0..z1 (one slope only), x0..x1 wide, `above` the slabs' top, `thick`."""
    zm = (z0 + z1) / 2
    front = zm < RIDGE_Z
    length = abs(z1 - z0) / COS
    angle = math.atan(SLOPE) * (1 if front else -1)
    centre = G((x0 + x1) / 2, roof_y(zm) + above + thick / 2 / COS, zm)
    rot = Matrix.Rotation(angle, 4, "X")
    H.box(bm, centre, (abs(x1 - x0), length, thick), rot)


def prism_x(bm, outline_zy, x0, x1):
    """A flat (z, y) game outline pushed across game x from x0 to x1, normals outward."""
    tmp = bmesh.new()
    verts = [tmp.verts.new(G(x0, y, z)) for z, y in outline_zy]
    face = tmp.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(-(x1 - x0), 0, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


objects = []

# ------------------------------------------------------------------------------------------------- the wall skin
# The four faces as (name, along-axis, fixed coordinate, outward sign, along range, openings along that range).
# Front wings skip the lobby (x -47..47: the portal frames it).
FACES = [
    ("front", "x", FRONT_Z, -1, [(-X_HALF, -47.0), (47.0, X_HALF)]),
    ("back", "x", BACK_Z, 1, [(-X_HALF, X_HALF)]),
    ("left", "z", X_HALF, 1, [(FRONT_Z, BACK_Z)]),
    ("right", "z", -X_HALF, -1, [(FRONT_Z, BACK_Z)]),
]


def face_box(bm, face, a0, a1, y0, y1, out0, out1):
    """A box on one face: along a0..a1, height y0..y1, out0..out1 outward from the face."""
    name, axis, fixed, sgn, _ = face
    if axis == "x":
        gspan(bm, (a0, y0, fixed + sgn * out0), (a1, y1, fixed + sgn * out1))
    else:
        gspan(bm, (fixed + sgn * out0, y0, a0), (fixed + sgn * out1, y1, a1))


RIBBONS = ((4.5, 11.5), (16.0, 25.0))


def fin_at(a0, a1, k):
    """The k-th fin's centre on a face run a0..a1 (skin_fins: n bays of about 6)."""
    n = int((a1 - a0) // 6)
    return a0 + k * (a1 - a0) / n


# The real windows (user 2026-12-03: "Make it see through like glass" -> "Windows where it fits"): openings in the
# panels with clear glass, where a furnished, non-private room has free outer wall: the café over its booths (ground
# floor) and the coach's office above it, both fin 6 to fin 9 of the front's west wing. The game cuts the old walls to
# match (StarterGymConfig.GymExterior.windows, same numbers); the mock meet room's windows sit behind the curtain.
# (face, run a0, run a1, along from, along to, y0, y1)
WEST_WING = (-X_HALF, -47.0)
WINDOWS = [
    ("front", WEST_WING, fin_at(*WEST_WING, 6), fin_at(*WEST_WING, 9), 4.5, 11.5),
    ("front", WEST_WING, fin_at(*WEST_WING, 6), fin_at(*WEST_WING, 9), 16.0, 25.0),
]
print("[GymExterior] windows:", [(w[0], round(w[2], 3), round(w[3], 3), w[4], w[5]) for w in WINDOWS])


def holes_on(face, run):
    return [(w[2], w[3], w[4], w[5]) for w in WINDOWS if w[0] == face[0] and w[1] == run]


def without_holes(a0, a1, y0, y1, holes):
    """The rectangle a0..a1 x y0..y1 cut into boxes round the holes (a grid of the holes' edges; cells inside a hole
    dropped; each row's neighbouring cells merged)."""
    as_ = sorted({a0, a1, *[h[0] for h in holes], *[h[1] for h in holes]})
    ys = sorted({y0, y1, *[h[2] for h in holes], *[h[3] for h in holes]})
    as_ = [a for a in as_ if a0 <= a <= a1]
    ys = [y for y in ys if y0 <= y <= y1]
    boxes = []
    for j in range(len(ys) - 1):
        row = []
        for i in range(len(as_) - 1):
            ca0, ca1, cy0, cy1 = as_[i], as_[i + 1], ys[j], ys[j + 1]
            inside = any(ca0 >= h[0] - 1e-6 and ca1 <= h[1] + 1e-6 and cy0 >= h[2] - 1e-6 and cy1 <= h[3] + 1e-6
                         for h in holes)
            if inside:
                row.append(None)
            elif row and row[-1] is not None:
                row[-1] = (row[-1][0], ca1)
            else:
                row.append((ca0, ca1))
        boxes += [(r[0], r[1], ys[j], ys[j + 1]) for r in row if r is not None]
    return boxes


def skin_plinth(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            face_box(bm, face, a0 - 0.4 if face[1] == "x" and a0 == -X_HALF else a0,
                     a1 + 0.4 if face[1] == "x" and a1 == X_HALF else a1, 0.0, 3.0, 0.0, 0.4)


def skin_panels(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            for b0, b1, y0, y1 in without_holes(a0, a1, 3.0, WALL_TOP, holes_on(face, (a0, a1))):
                face_box(bm, face, b0, b1, y0, y1, 0.0, 0.2)


def skin_glass(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            for y0, y1 in RIBBONS:
                for b0, b1, c0, c1 in without_holes(a0 + 1.0, a1 - 1.0, y0, y1, holes_on(face, (a0, a1))):
                    face_box(bm, face, b0, b1, c0, c1, 0.2, 0.25)


def skin_window(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            for h0, h1, y0, y1 in holes_on(face, (a0, a1)):
                face_box(bm, face, h0, h1, y0, y1, 0.2, 0.25)


def skin_led(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            face_box(bm, face, a0 + 0.5, a1 - 0.5, 13.6, 14.0, 0.2, 0.26)


def skin_fins(bm):
    for face in FACES:
        for a0, a1 in face[4]:
            n = int((a1 - a0) // 6)
            step = (a1 - a0) / n
            for k in range(n + 1):
                a = a0 + k * step
                w = 0.9 if k in (0, n) else 0.5  # thicker fins at the ends and corners
                lo, hi = max(a0, a - w / 2), min(a1, a + w / 2)
                face_box(bm, face, lo, hi, 3.0, WALL_TOP + 0.3, 0.2, 1.4)


def gable_outline():
    return [(FRONT_Z - 0.2, WALL_TOP), (BACK_Z + 0.2, WALL_TOP), (RIDGE_Z, roof_y(RIDGE_Z) - 0.1)]


def skin_gable(bm):
    for sgn in (1, -1):
        x0, x1 = (X_HALF, X_HALF + 0.25) if sgn > 0 else (-X_HALF - 0.25, -X_HALF)
        prism_x(bm, gable_outline(), x0, x1)


def skin_gable_seams(bm):
    # The glazed gable's mullions (every 6 along it) and two transoms, with a sill along its foot.
    for sgn in (1, -1):
        x0, x1 = (X_HALF + 0.25, X_HALF + 0.6) if sgn > 0 else (-X_HALF - 0.6, -X_HALF - 0.25)
        for k in range(1, 24):
            z = FRONT_Z + k * (BACK_Z - FRONT_Z) / 24
            top = roof_y(z) - 0.3
            if top <= WALL_TOP + 0.5:
                continue
            gspan(bm, (x0, WALL_TOP, z - 0.15), (x1, top, z + 0.15))
        for y in (34.5, 41.5):
            run = (y - EAVE_Y) / SLOPE
            za, zb = FRONT_Z + run + 0.6, BACK_Z - run - 0.6
            if zb > za:
                gspan(bm, (x0, y - 0.15, za), (x1, y + 0.15, zb))
        gspan(bm, (x0, WALL_TOP - 0.1, FRONT_Z), (x1, WALL_TOP + 0.4, BACK_Z))


objects += [
    B.piece("GymSkin_Plinth", PLINTH, skin_plinth, smooth=False),
    B.piece("GymSkin_Panels", PANEL, skin_panels, smooth=False),
    B.piece("GymSkin_Glass", GLASS, skin_glass, smooth=False),
    B.piece("GymSkin_Window", mat("GE_Window", (150, 182, 200), roughness=0.05, alpha=0.3), skin_window, smooth=False),
    B.piece("GymSkin_Led", LED, skin_led, smooth=False),
    B.piece("GymSkin_Fins", FIN, skin_fins, smooth=False),
    B.piece("GymSkin_Gable", GLASS, skin_gable, smooth=False),
    B.piece("GymSkin_GableSeams", FIN, skin_gable_seams, smooth=False),
]

# ------------------------------------------------------------------------------------------------- the entrance
CANOPY = (-24.0, 24.0, -51.0)  # x0, x1, its front edge z
FIN_X = (52.0, 64.0)  # the stone fins' x range (both sides)
FIN_FRONT = -46.0
FIN_TOP = 33.0


def entry_portal(bm):
    for sgn in (1, -1):
        gspan(bm, (sgn * LOBBY_HALF, 0.0, FRONT_Z - 1.5), (sgn * (LOBBY_HALF + 2.2), 14.6, FRONT_Z))
    gspan(bm, (-(LOBBY_HALF + 2.2), 13.0, FRONT_Z - 1.5), (LOBBY_HALF + 2.2, 14.6, FRONT_Z))


def entry_curtain(bm):
    gspan(bm, (-LOBBY_HALF, 14.6, FRONT_Z - 0.3), (LOBBY_HALF, WALL_TOP, FRONT_Z - 0.25))


def entry_mullions(bm):
    for k in range(-8, 9):
        x = k * 5.0
        gspan(bm, (x - 0.18, 14.6, FRONT_Z - 0.8), (x + 0.18, WALL_TOP, FRONT_Z - 0.3))
    for y in (21.2, WALL_TOP - 0.4):
        gspan(bm, (-LOBBY_HALF, y - 0.15, FRONT_Z - 0.7), (LOBBY_HALF, y + 0.15, FRONT_Z - 0.3))


def entry_canopy(bm):
    x0, x1, zf = CANOPY
    gspan(bm, (x0, 13.7, zf), (x1, 14.9, FRONT_Z - 1.5))


def entry_canopy_glow(bm):
    x0, x1, zf = CANOPY
    gspan(bm, (x0 + 0.3, 13.6, zf + 0.3), (x1 - 0.3, 13.7, zf + 0.8))  # the front edge's line underneath
    gspan(bm, (x0 + 0.3, 13.6, zf + 0.8), (x0 + 0.8, 13.7, FRONT_Z - 2.0))
    gspan(bm, (x1 - 0.8, 13.6, zf + 0.8), (x1 - 0.3, 13.7, FRONT_Z - 2.0))


def entry_soffit(bm):
    x0, x1, zf = CANOPY
    gspan(bm, (x0 + 0.9, 13.62, zf + 0.9), (x1 - 0.9, 13.7, FRONT_Z - 2.0))


def entry_fin_glow(bm):
    for sgn in (1, -1):
        xa, xb = sgn * (FIN_X[0] + 0.4), sgn * (FIN_X[1] - 0.4)
        gspan(bm, (min(xa, xb), 0.05, FIN_FRONT - 0.3), (max(xa, xb), 0.35, FIN_FRONT - 0.05))


def entry_fins(bm):
    for sgn in (1, -1):
        xa, xb = sgn * FIN_X[0], sgn * FIN_X[1]
        gspan(bm, (min(xa, xb), 0.0, FIN_FRONT), (max(xa, xb), FIN_TOP, FRONT_Z - 0.2))


def entry_letters(bm):
    # Upright letters stacked down each fin's front: ELITE on the +X fin (the viewer's left), PREP on the -X fin.
    for word, sgn in (("ELITE", 1), ("PREP", -1)):
        cx = sgn * (FIN_X[0] + FIN_X[1]) / 2
        size, gap = 4.4, 5.2
        top = FIN_TOP - 4.6
        for i, ch in enumerate(word):
            h = top - i * gap
            B.add_text(bm, ch, size, 0.08,
                       lambda tx, up, dd, cx=cx, h=h: G(cx - tx, h + up, FIN_FRONT - dd))


objects += [
    B.piece("GymEntry_Portal", FIN, entry_portal, smooth=False),
    B.piece("GymEntry_Curtain", GLASS, entry_curtain, smooth=False),
    B.piece("GymEntry_Mullions", FIN, entry_mullions, smooth=False),
    B.piece("GymEntry_Canopy", PANEL, entry_canopy, smooth=False),
    B.piece("GymEntry_CanopyGlow", WARM, entry_canopy_glow, smooth=False),
    B.piece("GymEntry_Soffit", mat("GE_Timber", (176, 124, 82), roughness=0.7), entry_soffit, smooth=False),
    B.piece("GymEntry_FinGlow", WARM, entry_fin_glow, smooth=False),
    B.piece("GymEntry_Fin", STONE, entry_fins, smooth=False),
    B.piece("GymEntry_Letters", WARM, entry_letters, smooth=False),
]

# ------------------------------------------------------------------------------------------------- the roof
ROOF_X = X_HALF + OVER + 0.3


def roof_bands(front):
    """The slope's horizontal z bands: (z0, z1, has skylights)."""
    if front:
        return [(FRONT_Z - OVER, SKY_Z_FRONT[0], False), (SKY_Z_FRONT[0], SKY_Z_FRONT[1], True),
                (SKY_Z_FRONT[1], RIDGE_Z, False)]
    return [(RIDGE_Z, SKY_Z_BACK[0], False), (SKY_Z_BACK[0], SKY_Z_BACK[1], True), (SKY_Z_BACK[1], BACK_Z + OVER, False)]


def solid_xs(has_sky):
    if not has_sky:
        return [(-ROOF_X, ROOF_X)]
    xs, last = [], -ROOF_X
    for c in SKY_XS:
        xs.append((last, c - SKY_HALF_W))
        last = c + SKY_HALF_W
    xs.append((last, ROOF_X))
    return xs


def roof_skin(bm):
    for front in (True, False):
        for z0, z1, has in roof_bands(front):
            for x0, x1 in solid_xs(has):
                sloped(bm, x0, x1, z0, z1, 0.15, 0.35)


def roof_seams(bm):
    n = 56
    for front in (True, False):
        for z0, z1, has in roof_bands(front):
            for k in range(n + 1):
                x = -ROOF_X + 1 + k * (2 * ROOF_X - 2) / n
                if has and any(abs(x - c) < SKY_HALF_W + 0.4 for c in SKY_XS):
                    continue
                sloped(bm, x - 0.13, x + 0.13, z0 + 0.05, z1 - 0.05, 0.5, 0.2)


def roof_glass(bm):
    for front in (True, False):
        z0, z1 = SKY_Z_FRONT if front else SKY_Z_BACK
        for c in SKY_XS:
            sloped(bm, c - SKY_HALF_W, c + SKY_HALF_W, z0, z1, 0.15, 0.1)


LANTERN = (-96.0, 96.0, 4.0, 3.4)  # x0, x1, half width (z), glass height


def lantern_frame(bm):
    x0, x1, hw, gh = LANTERN
    base = roof_y(RIDGE_Z) + 0.4
    # Posts along both long sides, the sill and the head, and a low pitched cap.
    for k in range(int((x1 - x0) // 8) + 1):
        x = x0 + k * 8
        for s in (-1, 1):
            gspan(bm, (x - 0.25, base - 0.6, RIDGE_Z + s * hw - 0.25), (x + 0.25, base + gh, RIDGE_Z + s * hw + 0.25))
    for s in (-1, 1):
        gspan(bm, (x0 - 0.25, base + gh, RIDGE_Z + s * hw - 0.3), (x1 + 0.25, base + gh + 0.35, RIDGE_Z + s * hw + 0.3))
    for xe in (x0, x1):
        gspan(bm, (xe - 0.25, base - 0.6, RIDGE_Z - hw), (xe + 0.25, base + gh, RIDGE_Z + hw))
    cap_top = base + gh + 1.4
    for s in (-1, 1):
        outline = [(RIDGE_Z + s * (hw + 0.8), base + gh + 0.2), (RIDGE_Z, cap_top), (RIDGE_Z, cap_top - 0.35),
                   (RIDGE_Z + s * (hw + 0.8), base + gh - 0.15)]
        if s < 0:
            outline = list(reversed(outline))
        prism_x(bm, outline, x0 - 0.8, x1 + 0.8)


def lantern_glass(bm):
    x0, x1, hw, gh = LANTERN
    base = roof_y(RIDGE_Z) + 0.4
    for s in (-1, 1):
        gspan(bm, (x0, base - 0.6, RIDGE_Z + s * hw - 0.08), (x1, base + gh, RIDGE_Z + s * hw + 0.08))


def roof_fascia(bm):
    # Eaves front and back: a white blade over the slab edges.
    for z, s in ((FRONT_Z - OVER, -1), (BACK_Z + OVER, 1)):
        gspan(bm, (-ROOF_X - 0.3, WALL_TOP - 0.4, z), (ROOF_X + 0.3, roof_y(z) + 0.75, z + s * 0.6))
    # Rakes along the gable edges (sloped blades, thin in x).
    for sx in (-1, 1):
        x0, x1 = sorted((sx * ROOF_X, sx * (ROOF_X + 0.6)))
        for front in (True, False):
            za, zb = (FRONT_Z - OVER, RIDGE_Z) if front else (RIDGE_Z, BACK_Z + OVER)
            sloped(bm, x0, x1, za, zb, -0.6, 1.4)


def roof_fascia_glow(bm):
    for z, s in ((FRONT_Z - OVER, -1), (BACK_Z + OVER, 1)):
        gspan(bm, (-ROOF_X, WALL_TOP - 0.55, z + s * 0.05), (ROOF_X, WALL_TOP - 0.4, z + s * 0.55))
    x0, x1, hw, gh = LANTERN
    base = roof_y(RIDGE_Z) + 0.4
    for s in (-1, 1):  # under the lantern cap's eaves
        gspan(bm, (x0, base + gh + 0.05, RIDGE_Z + s * (hw + 0.35)), (x1, base + gh + 0.18, RIDGE_Z + s * (hw + 0.65)))


objects += [
    B.piece("GymRoof_Skin", ROOF, roof_skin, smooth=False),
    B.piece("GymRoof_Seams", FIN, roof_seams, smooth=False),
    B.piece("GymRoof_Glass", SKY, roof_glass, smooth=False),
    B.piece("GymRoof_Lantern", FIN, lantern_frame, smooth=False),
    B.piece("GymRoof_LanternGlass", SKY, lantern_glass, smooth=False),
    B.piece("GymRoof_Fascia", PANEL, roof_fascia, smooth=False),
    B.piece("GymRoof_FasciaGlow", LED, roof_fascia_glow, smooth=False),
]

BUDGETS = {"GymSkin_Fins": 9000, "GymRoof_Seams": 12000, "GymRoof_Skin": 6000, "GymEntry_Letters": 9000,
           "GymSkin_Glass": 6000}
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
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
for prefix in ("GymSkin", "GymEntry", "GymRoof"):
    obs = [ob for ob in objects if ob.name.startswith(prefix)]
    lo = [min((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    hi = [max((ob.matrix_world @ Vector(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)]
    # Blender -> game: X = -x, Y = z, Z = y
    print(prefix, "game bounds x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (-hi[0], -lo[0], lo[2], hi[2], lo[1], hi[1]))
print("GymExterior_02 triangles:", tris, "total", sum(tris.values()))
print("DONE")
