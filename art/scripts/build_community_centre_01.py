# Builds CommCentre_01: the campus Community Center's building (2026-12-02, campus redo step 3; user: change the
# Trading Center into "a huge community center full of visuals, and Trading areas", "I want players to want to step
# outside just to look"). It stands on the Trading market slab south of the Central Plaza, its glass front facing the
# plaza (north).
#
#   - a tall central hall (the atrium, 60 wide, ridge 46) with a fully glazed front gable: from the plaza you look
#     straight in at the big screen wall on its back wall (the landmark, a "weenie" in level-design terms: the
#     Realistic Map Study and the Maps kit's research/04 3.2)
#   - two lower timber wings (36 wide, ridge 27) with their own pitched roofs: the west one is the TRADING FLOOR, the
#     east one the LOUNGE; three gables face the plaza (no flat roof, no plain box)
#   - open arcades between the hall and the wings, clerestory windows above the wing roofs, exposed timber trusses
#   - an entrance canopy on the plaza side (20-stud opening), side doors where the east and west paths arrive
#   - a CENTRAL ring and band inlays in the terrazzo floor
#
# Coordinates: 1 unit = 1 stud, the building's front (glass) toward -Y, front wall's outer face at y = 0, back wall's
# outer face at y = 56, x from -66 to 66, floor top at z = 0.12 (0.06 above the paving slab it stands on). In the game
# the model is turned 180 degrees so the front faces north: game Z = -172 - y, game X = x (CommunityCentreConfig).
# Objects are "CommCentre_<Piece>" with ONE material each; the game paints them (StarterGymConfig.PropColourways).
# Hidden collision blocks come from CommunityCentreConfig (the meshes are decor).
#
#   blender -b --python art/scripts/build_community_centre_01.py -- <out.blend> <out.glb> <preview.png>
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

B = H.Builder("CommCentre_01")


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
CEILING = mat("CC_Ceiling", (204, 160, 112), roughness=0.7)
BEAMS = mat("CC_Beams", (120, 80, 50), roughness=0.7)
GLOW = mat("CC_Glow", (255, 220, 170), emission=(255, 214, 160))
NAVY = mat("CC_Navy", (30, 48, 98))
TEAL = mat("CC_Teal", (0, 138, 140))
WARM = mat("CC_Warm", (196, 98, 62))

# ------------------------------------------------------------------------------------------------- dimensions
W = 66.0  # half the width
D = 56.0  # depth (front outer face y = 0, back outer face y = 56)
T = 1.0  # wall thickness
A = 30.0  # the atrium's half width (its side walls at x = +-29.5..30.5)
RA, HA = 46.0, 30.0  # the atrium roof's ridge and eave line (top of the roof at x = +-30)
XR, RW, HW = 48.0, 27.0, 18.0  # the wings' ridge x, ridge and eave line (top at x = 30 and x = 66)
OV = 1.5  # eave overhang at the sides
GOV = 1.0  # gable overhang front and back
RT = 1.2  # roof thickness
FL = 0.12  # floor top
SA = (RA - HA) / A  # the atrium roof's slope
SW = (RW - HW) / (XR - A)  # the wings' slope

ARCH_TOP = 16.0  # the arcades between the atrium and the wings (the clerestory wall starts here)
DOOR_W, DOOR_H = 20.0, 12.0  # the front entrance (open, no glass)
SIDE_DOOR = (12.0, 20.0)  # the side doors' y range (game z -184..-192: the east and west paths)
SIDE_DOOR_H = 12.0


def atrium_top(x):
    return RA - SA * abs(x)


def atrium_under(x):
    return atrium_top(x) - RT


def wing_top(x):
    return RW - SW * abs(abs(x) - XR)


def wing_under(x):
    return wing_top(x) - RT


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


# ------------------------------------------------------------------------------------------------- openings
# Wing fronts (y = 0..1): three tall windows each.
WING_FRONT_WINDOWS = [(c - 3.0, c + 3.0, 4.0, 14.0) for c in (36.0, 48.0, 60.0)]
# Side walls (x = +-65..66, u = y): the door and two tall windows.
SIDE_HOLES = [(SIDE_DOOR[0], SIDE_DOOR[1], 0.0, SIDE_DOOR_H), (28.0, 34.0, 4.0, 14.0), (40.0, 46.0, 4.0, 14.0)]
# The clerestory (the atrium's side walls above the wing roofs).
CLERESTORY = [(4.0 + 10 * k, 10.0 + 10 * k, 21.0, 27.0) for k in range(5)]
CLERE_TOP = 29.2  # into the atrium roof slab (hidden)
SIDE_TOP = 17.35  # into the wing roof slab at the side walls (hidden)
PIERS = [(0.6, 2.6), (13.0, 15.0), (26.5, 28.5), (40.0, 42.0), (53.0, 55.0)]


def mirrored(holes):
    return [(-ub, -ua, za, zb) for ua, ub, za, zb in holes]


# ------------------------------------------------------------------------------------------------- Render (cores)
def render_walls(bm):
    # Wing front walls: the gable top 0.3 into the roof slab.
    for sgn in (1, -1):
        holes = WING_FRONT_WINDOWS if sgn > 0 else mirrored(WING_FRONT_WINDOWS)
        u0, u1 = (A + 0.5, W) if sgn > 0 else (-W, -A - 0.5)
        wall(bm, "y", 0.0, T, u0, u1, 0.0, lambda u: wing_under(u) + 0.3, holes, splits=(sgn * XR,))
        # Side walls (x = +-65..66), u = y, from the front wall's back face to the back wall's front face.
        x0, x1 = (W - T, W) if sgn > 0 else (-W, -W + T)
        wall(bm, "x", x0, x1, T, D - T, 0.0, lambda u: SIDE_TOP, SIDE_HOLES)
        # Wing back walls (the same three windows as the front: no blank wall toward the lawn).
        wall(bm, "y", D - T, D, u0, u1, 0.0, lambda u: wing_under(u) + 0.3, holes, splits=(sgn * XR,))
        # The atrium's side wall above the arcades, with the clerestory windows (u = y).
        cx0, cx1 = (A - 0.5, A + 0.5) if sgn > 0 else (-A - 0.5, -A + 0.5)
        wall(bm, "x", cx0, cx1, 0.6, D - T, ARCH_TOP, lambda u: CLERE_TOP, CLERESTORY)
        # The arcade piers.
        for y0, y1 in PIERS:
            H.span(bm, (cx0, y0, 0.0), (cx1, y1, ARCH_TOP))
    # The atrium's back wall (the screen wall goes on its inside face).
    wall(bm, "y", D - T, D, -A - 0.5, A + 0.5, 0.0, lambda u: atrium_under(u) + 0.3, splits=(0.0,))


objects.append(B.piece("CommCentre_Render", RENDER, render_walls, smooth=False))


# ------------------------------------------------------------------------------------------------- Stone
def stone(bm):
    for sgn in (1, -1):
        u0, u1 = (A + 0.6, W + 0.25) if sgn > 0 else (-W - 0.25, -A - 0.6)
        # The plinth round the wings (front, side, back), 3 tall, 0.25 proud.
        prism(bm, [(u0, 0.0), (u1, 0.0), (u1, 3.0), (u0, 3.0)], "y", -0.25, 0.0)
        xs = (W, W + 0.25) if sgn > 0 else (-W - 0.25, -W)
        wall(bm, "x", xs[0], xs[1], 0.0, D, 0.0, lambda u: 3.0, [(SIDE_DOOR[0], SIDE_DOOR[1], 0.0, 3.0)])
    # The whole back in stone (over the render), 0.2 proud, under the roof, with the wings' windows.
    back_holes = WING_FRONT_WINDOWS + mirrored(WING_FRONT_WINDOWS)
    for u0, u1, top, split in ((-W - 0.25, -A - 0.5, lambda u: wing_under(u) + 0.2, -XR),
                               (-A - 0.5, A + 0.5, lambda u: atrium_under(u) + 0.2, 0.0),
                               (A + 0.5, W + 0.25, lambda u: wing_under(u) + 0.2, XR)):
        wall(bm, "y", D, D + 0.2, u0, u1, 0.0, top, back_holes, splits=(split,))
    # The atrium's back: stone pilasters and a band, so the tall gable is not a blank wall.
    for x in (-21.0, -8.0, 8.0, 21.0):
        H.span(bm, (x - 0.9, D + 0.2, 0.0), (x + 0.9, D + 0.6, atrium_under(abs(x) + 0.9) + 0.2))
    H.span(bm, (-A - 0.5, D + 0.2, 13.0), (A + 0.5, D + 0.5, 13.8))


objects.append(B.piece("CommCentre_Stone", STONE, stone, smooth=False))


# ------------------------------------------------------------------------------------------------- Timber
def timber(bm):
    for sgn in (1, -1):
        holes = WING_FRONT_WINDOWS if sgn > 0 else mirrored(WING_FRONT_WINDOWS)
        u0, u1 = (A + 0.6, W) if sgn > 0 else (-W, -A - 0.6)
        top = lambda u: wing_under(u) + 0.2  # noqa: E731
        # Front: a board layer above the plinth, battens over it.
        wall(bm, "y", -0.12, 0.0, u0, u1, 3.0, top, holes, splits=(sgn * XR,))
        battens(bm, "y", -0.32, -0.12, u0 + 0.3, u1 - 0.3, 3.0, top, holes)
        # Sides.
        xb = (W, W + 0.12) if sgn > 0 else (-W - 0.12, -W)
        xt = (W + 0.12, W + 0.32) if sgn > 0 else (-W - 0.32, -W - 0.12)
        side_top = lambda u: SIDE_TOP  # noqa: E731
        wall(bm, "x", xb[0], xb[1], 0.0, D, 3.0, side_top, SIDE_HOLES)
        battens(bm, "x", xt[0], xt[1], 0.4, D - 0.4, 3.0, lambda u: SIDE_TOP - 0.1, SIDE_HOLES)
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


def roof(bm):
    y0, y1 = -GOV, D + GOV
    xe = A + OV
    for sgn in (1, -1):
        # The atrium: ridge at x = 0 to the eave 1.5 out.
        slope_slab(bm, 0.0, RA, sgn * xe, atrium_top(xe), y0, y1, RT)
        seams(bm, 0.0, RA, sgn * xe, atrium_top(xe), y0, y1)
        # The wing: from inside the atrium's wall up to its ridge and down past the side wall.
        xi, xo = sgn * (A + 0.3), sgn * (W + OV)
        slope_slab(bm, xi, wing_top(xi), sgn * XR, RW, y0, y1, RT)
        slope_slab(bm, sgn * XR, RW, xo, wing_top(xo), y0, y1, RT)
        seams(bm, sgn * (A + 0.6), wing_top(A + 0.6), sgn * XR, RW, y0, y1)
        seams(bm, sgn * XR, RW, xo, wing_top(xo), y0, y1)
        # Ridge caps.
        H.box(bm, (sgn * XR, (y0 + y1) / 2, RW + 0.12), (1.2, y1 - y0 + 0.2, 0.5), Matrix.Identity(4))
        # The side doors' canopies (a small lean-to over each door).
        xd0, xd1 = (W + 0.3, W + 4.5) if sgn > 0 else (-W - 4.5, -W - 0.3)
        zin, zout = 14.2, 13.4  # higher at the wall, lower outward
        x_in, x_out = (xd0, xd1) if sgn > 0 else (xd1, xd0)
        prism(bm, [(x_in, zin), (x_out, zout), (x_out, zout - 0.5), (x_in, zin - 0.5)], "y",
              SIDE_DOOR[0] - 1.5, SIDE_DOOR[1] + 1.5)
    H.box(bm, (0.0, (y0 + y1) / 2, RA + 0.12), (1.4, y1 - y0 + 0.2, 0.5), Matrix.Identity(4))
    # The entrance canopy's top.
    prism(bm, [(0.6, 13.6), (-8.0, 14.4), (-8.0, 14.9), (0.6, 14.1)], "x", -16.0, 16.0)


objects.append(B.piece("CommCentre_Roof", ROOF, roof, smooth=False))


# ------------------------------------------------------------------------------------------------- Ceiling
def ceiling(bm):
    for sgn in (1, -1):
        # Under the atrium roof, between its side walls.
        xa = sgn * (A - 0.5)
        slope_slab(bm, 0.0, atrium_under(0.0), xa, atrium_under(xa), 0.6, D - T, 0.1)
        # Under the wing roofs, between the atrium's wall and the side wall.
        xi, xo = sgn * (A + 0.5), sgn * (W - T)
        slope_slab(bm, xi, wing_under(xi), sgn * XR, wing_under(XR), T, D - T, 0.1)
        slope_slab(bm, sgn * XR, wing_under(XR), xo, wing_under(xo), T, D - T, 0.1)


objects.append(B.piece("CommCentre_Ceiling", CEILING, ceiling, smooth=False))


# ------------------------------------------------------------------------------------------------- Beams
def beam_between(bm, p, q, y, width=0.6, depth=0.8, below=0.0):
    p, q = Vector((p[0], y, p[1] - below)), Vector((q[0], y, q[1] - below))
    ang = math.atan2(q.z - p.z, q.x - p.x)
    H.box(bm, (p + q) / 2, ((q - p).length, width, depth), Matrix.Rotation(-ang, 4, "Y"))


def beams(bm):
    under = 0.1 + 0.4  # half the rafter's depth under the ceiling lining
    for y in (8.0, 16.0, 24.0, 32.0, 40.0, 48.0):
        # The atrium's trusses: tie beam, two rafters, king post, two struts.
        H.span(bm, (-A + 0.5, y - 0.35, 26.6), (A - 0.5, y + 0.35, 27.5))
        for sgn in (1, -1):
            xa = sgn * (A - 0.5)
            beam_between(bm, (0.0, atrium_under(0.0)), (xa, atrium_under(xa)), y, below=under)
            beam_between(bm, (0.0, 27.5), (sgn * 12.0, atrium_under(12.0) - under * 2), y, width=0.45, depth=0.5)
        H.span(bm, (-0.3, y - 0.3, 27.5), (0.3, y + 0.3, atrium_under(0.0) - 0.6))
    # The wings' rafters.
    for y in (7.0, 14.0, 21.0, 28.0, 35.0, 42.0, 49.0):
        for sgn in (1, -1):
            xi, xo = sgn * (A + 0.5), sgn * (W - T)
            beam_between(bm, (xi, wing_under(xi)), (sgn * XR, wing_under(XR)), y, 0.5, 0.6, below=0.4)
            beam_between(bm, (sgn * XR, wing_under(XR)), (xo, wing_under(xo)), y, 0.5, 0.6, below=0.4)


objects.append(B.piece("CommCentre_Beams", BEAMS, beams, smooth=False))


# ------------------------------------------------------------------------------------------------- Frame + Glass
MULLIONS = [-25.0, -20.0, -15.0, -10.0, -5.0, 0.0, 5.0, 10.0, 15.0, 20.0, 25.0]


def frame(bm):
    # The atrium's glass front: corner piers, mullions, transoms, the sloped head under the roof.
    for sgn in (1, -1):
        H.span(bm, (sgn * (A - 0.6), -0.2, 0.0), (sgn * (A + 0.6), T, atrium_under(A - 0.6) + 0.3))
    for x in MULLIONS:
        z0 = DOOR_H if abs(x) < DOOR_W / 2 - 0.01 else 0.0
        H.span(bm, (x - 0.2, 0.0, z0), (x + 0.2, 0.6, atrium_under(abs(x) + 0.2) + 0.3))
    for z in (DOOR_H, 20.0, 28.0, 36.0, 42.0):
        # Each transom spans the width the gable allows at that height.
        half = min(A - 0.6, (atrium_under(0.0) - z) / SA)
        if half > 1.0:
            H.span(bm, (-half, 0.05, z - 0.2), (half, 0.55, z + 0.2))
    for sgn in (1, -1):
        xa = sgn * (A - 0.6)
        beam_between(bm, (0.0, atrium_under(0.0)), (xa, atrium_under(xa)), 0.3, width=0.6, depth=0.5, below=0.25)
    # The entrance's jambs stand proud (dark portal round the opening).
    for x in (-DOOR_W / 2, DOOR_W / 2):
        H.span(bm, (x - 0.5, -0.4, 0.0), (x + 0.5, 0.8, DOOR_H + 0.5))
    H.span(bm, (-DOOR_W / 2 - 0.5, -0.4, DOOR_H), (DOOR_W / 2 + 0.5, 0.8, DOOR_H + 0.7))
    # Window frames: wing fronts, sides, clerestory.
    for sgn in (1, -1):
        holes = WING_FRONT_WINDOWS if sgn > 0 else mirrored(WING_FRONT_WINDOWS)
        for ua, ub, za, zb in holes:
            hole_frame(bm, "y", -0.45, 0.6, ua, ub, za, zb, transom=10.0)
            hole_frame(bm, "y", D - 0.6, D + 0.35, ua, ub, za, zb, transom=10.0)
        xw = (W - 0.6, W + 0.45) if sgn > 0 else (-W - 0.45, -W + 0.6)
        for ua, ub, za, zb in SIDE_HOLES[1:]:
            hole_frame(bm, "x", xw[0], xw[1], ua, ub, za, zb, transom=10.0)
        # The side door: jambs and head, open.
        ua, ub, _, zb = SIDE_HOLES[0]
        prism(bm, [(ua, 0.0), (ua + 0.5, 0.0), (ua + 0.5, zb), (ua, zb)], "x", xw[0] - 0.1, xw[1] + 0.1)
        prism(bm, [(ub - 0.5, 0.0), (ub, 0.0), (ub, zb), (ub - 0.5, zb)], "x", xw[0] - 0.1, xw[1] + 0.1)
        prism(bm, [(ua, zb - 0.6), (ub, zb - 0.6), (ub, zb), (ua, zb)], "x", xw[0] - 0.1, xw[1] + 0.1)
        xc = (A - 0.6, A + 0.6) if sgn > 0 else (-A - 0.6, -A + 0.6)
        for ua, ub, za, zb in CLERESTORY:
            hole_frame(bm, "x", xc[0], xc[1], ua, ub, za, zb, mullion=(ua + ub) / 2)
    # The entrance canopy: fascia and two posts.
    H.span(bm, (-16.3, -8.4, 13.55), (16.3, -8.0, 15.0))
    for x in (-14.0, 14.0):
        H.cylinder(bm, (x, -7.0, 6.9), 0.35, 13.8, segments=12)


objects.append(B.piece("CommCentre_Frame", FRAME, frame, smooth=False))


def glass(bm):
    g = atrium_under
    # The front: left and right of the door up to the gable, and the big pane over the door.
    for sgn in (1, -1):
        xa, xb = sgn * (A - 0.6), sgn * DOOR_W / 2
        lo, hi = min(xa, xb), max(xa, xb)
        prism(bm, [(lo, 0.0), (hi, 0.0), (hi, g(hi) - 0.05), (lo, g(lo) - 0.05)], "y", 0.25, 0.35)
    xb = DOOR_W / 2
    prism(bm, [(-xb, DOOR_H), (xb, DOOR_H), (xb, g(xb) - 0.05), (0.0, g(0.0) - 0.05), (-xb, g(xb) - 0.05)],
          "y", 0.25, 0.35)
    for sgn in (1, -1):
        holes = WING_FRONT_WINDOWS if sgn > 0 else mirrored(WING_FRONT_WINDOWS)
        for ua, ub, za, zb in holes:
            hole_glass(bm, "y", 0.3, ua, ub, za, zb)
            hole_glass(bm, "y", D - 0.3, ua, ub, za, zb)
        xm = sgn * (W - 0.4)
        for ua, ub, za, zb in SIDE_HOLES[1:]:
            hole_glass(bm, "x", xm, ua, ub, za, zb)
        for ua, ub, za, zb in CLERESTORY:
            hole_glass(bm, "x", sgn * A, ua, ub, za, zb)


objects.append(B.piece("CommCentre_Glass", GLASS, glass, smooth=False))


# ------------------------------------------------------------------------------------------------- Floor + inlays
def floor(bm):
    H.span(bm, (-W + 0.5, 0.0, 0.0), (W - 0.5, D - 0.5, FL))
    # Under the front entrance and canopy (the porch) and the side doors' thresholds.
    H.span(bm, (-16.0, -8.0, 0.0), (16.0, 0.0, FL))
    for sgn in (1, -1):
        x0, x1 = (W - 0.5, W + 4.5) if sgn > 0 else (-W - 4.5, -W + 0.5)
        H.span(bm, (x0, SIDE_DOOR[0] - 1.5, 0.0), (x1, SIDE_DOOR[1] + 1.5, FL))


objects.append(B.piece("CommCentre_Floor", FLOOR, floor, smooth=False))

RING_Y = 32.0  # under the truss at y = 32 (the screen cube hangs from it)


def inlay_ring(bm):
    H.lathe_z(bm, [(10.5, FL - 0.02), (12.0, FL - 0.02), (12.0, FL + 0.05), (10.5, FL + 0.05)], 48,
              Vector((0, RING_Y, 0)))
    B.add_text(bm, "CENTRAL", 3.2, 0.035, lambda x, up, d: Vector((x, RING_Y + up, FL - 0.02 + d)))
    H.span(bm, (-0.8, 1.0, FL - 0.02), (0.8, RING_Y - 12.0 + 0.2, FL + 0.05))  # from the door to the ring


def inlay_west(bm):
    H.span(bm, (-A + 1.0, RING_Y - 0.8, FL - 0.02), (-12.0 + 0.2, RING_Y + 0.8, FL + 0.05))
    H.span(bm, (-W + 2.0, RING_Y - 0.8, FL - 0.02), (-A - 1.0, RING_Y + 0.8, FL + 0.05))


def inlay_east(bm):
    H.span(bm, (12.0 - 0.2, RING_Y - 0.8, FL - 0.02), (A - 1.0, RING_Y + 0.8, FL + 0.05))
    H.span(bm, (A + 1.0, RING_Y - 0.8, FL - 0.02), (W - 2.0, RING_Y + 0.8, FL + 0.05))


objects += [
    B.piece("CommCentre_InlayRing", NAVY, inlay_ring, smooth=False),
    B.piece("CommCentre_InlayWest", TEAL, inlay_west, smooth=False),
    B.piece("CommCentre_InlayEast", WARM, inlay_east, smooth=False),
]


# ------------------------------------------------------------------------------------------------- Glow
def glow(bm):
    for sgn in (1, -1):
        # A warm cove strip along the top of each arcade (atrium side).
        x0, x1 = (A - 0.62, A - 0.5) if sgn > 0 else (-A + 0.5, -A + 0.62)
        H.span(bm, (x0, 3.0, ARCH_TOP + 0.3), (x1, D - 3.0, ARCH_TOP + 0.6))
    # Under the canopy's front edge.
    H.span(bm, (-15.5, -7.9, 13.62), (15.5, -7.6, 13.72))


objects.append(B.piece("CommCentre_Glow", GLOW, glow, smooth=False))

# Budgets: the shell is a hero piece (CLAUDE.md, GAME_DESIGN 44.3): pieces over 5,000 get a written budget.
BUDGETS = {"CommCentre_Timber": 12000, "CommCentre_Frame": 12000, "CommCentre_Roof": 9000, "CommCentre_Render": 8000}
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
    camera.data.lens = 28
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
        ("_Front", (-55, -95, 28), (0, 20, 18)),
        ("_FrontLow", (12, -45, 6), (0, 20, 16)),
        ("_Back", (70, 120, 40), (0, 28, 12)),
        ("_Inside", (0, 6, 8), (0, 50, 12)),
        ("_InsideWing", (-12, 20, 9), (-55, 40, 8)),
        ("_Top", (0, -40, 170), (0, 28, 0)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
lo = [min((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
hi = [max((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
print("CommCentre_01 triangles:", tris, "total", sum(tris.values()))
print("CommCentre_01 bounds:", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
print("DONE")
