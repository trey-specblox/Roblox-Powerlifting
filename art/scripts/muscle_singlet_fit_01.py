"""The singlet (with its legs: the base shorts' shape) fitted to a muscle body (prototype, 2026-12-09).

    blender -b <rigid muscle preview body.blend> --python art/scripts/muscle_singlet_fit_01.py -- <out.blend>

The second garment of the muscle body's gear (GAME_DESIGN 38.2: muscle bodies only; the method: muscle_belt_fit_01.py
and the shared note muscle-gear-fit-method.md). The belt's look was approved the same day (user: "Yes, build the
singlet").

THE DESIGN is the approved singlet (memory suits-are-singlets-bench-shirt-not-tee, worn-gear-style, the v7 shape of
build_cartoon_gear_07.py): a high round neck, straps in the main colour edged with thin piping, high armholes, a side
panel from the armpit to the hip, the crotch covered, legs to mid-thigh, every edge a smooth curve. Colours are the
player's (previews: the user's own, red with black panels and piping).

THE FIT. A garment is cloth, never a copy of the skin (memory clothes-are-garments-bodies-untouched): it spans the
grooves between muscles and hangs clear of the groin (memory muscle-body-crotch-join-loose-clothes).
  1. THE OUTLINE: round the trunk (hips, seat and both thighs' tops included), at each height, the body's CONVEX outline
     as a radius at 72 angles; the same round each thigh. Up and down, hollows shorter than SPAN are bridged too (a
     closing of the radii along the height), so the cloth runs straight from the chest to the belly and over the
     abdominal muscles instead of tucking in under each one.
  2. THE SURFACE: the trunk is a grid of rings; at the crotch it divides into the two legs the way trousers are cut: each
     leg's top ring is its half of the trunk's lowest ring plus the line under the crotch (which hangs GROIN_EASE under
     the body), so the whole garment is ONE closed sheet, no pieces pushed through each other.
  3. THE CUTS: the neck hole and the two armholes are rounded solids (an oval tunnel for the neck, an egg at each
     shoulder) taken out of the sheet; the grid's faces are clipped along them, so every edge is a smooth curve whatever
     the grid. The piping and the panels are the same clipping with the colour changed instead of the face removed.
  4. It follows the UpperTorso, the LowerTorso and the two thighs (weights blended across the waist and the hips), for
     the game's bendable runtime meshes (EditableMesh with Bone instances in the body parts).

Like the belt, this works from the finished preview body to judge the look; in the game the same outline numbers come
from data blended like the body itself. Run check_models.py on the result before any export.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else None
PREFIX = os.environ.get("GEAR_BODY", "Skinny")


def env(name, default):
    return float(os.environ.get(name, default))


FRONT, BACK = -math.pi / 2, math.pi / 2                  # (the body faces -Y in the previews)
KF = 72                                                  # angles the outline is read at
DZ_FINE = 0.03                                           # heights the outline is read at
K = int(env("SINGLET_K", 32))                            # the garment's own columns round the trunk
M = int(env("SINGLET_GUSSET", 8))                        # its faces along the line under the crotch
EASE = env("SINGLET_EASE", 0.022)                        # the cloth off the outline
GROIN_EASE = env("SINGLET_GROIN_EASE", 0.05)             # the cloth hanging under the groin
SPAN = env("SINGLET_SPAN", 0.16)                         # hollows up to this tall (x class height) are bridged
PIPE = env("SINGLET_PIPE", 0.032)                        # piping width (x class height)
LEG_LENGTH = env("SINGLET_LEG", 0.50)                    # the hem, down the thigh from the hip to the knee
CUT = os.environ.get("SINGLET_CUT", "singlet")           # "shorts": the always-on shorts (see THE CUT below)
# (the shorts' legs are longer than the singlet's: user 2026-12-09, on the first shorts, which shared the singlet's
#  0.50: "also make shorts longer")
SHORTS_LEG = env("SHORTS_LEG", 0.75)
COLOURS = {"Main": (0.62, 0.035, 0.04, 1), "Panel": (0.03, 0.03, 0.035, 1), "Piping": (0.03, 0.03, 0.035, 1)}
for key in COLOURS:
    v = os.environ.get("SINGLET_" + key.upper())
    if v:
        COLOURS[key] = tuple(float(x) for x in v.split(",")) + (1,)


# ---------------------------------------------------------------- the body
# Two sources. A rigid preview body open in Blender (the pictures), or, with SINGLET_GAME="<kg>,<level>", the GAME's
# own body data read as src/server/Economy/MuscleBody.luau builds it (art/scripts/muscle_surface.py): no scene is
# touched and the result is written as JSON (the export_muscle_gear.py format), to hold against what
# src/server/Economy/MuscleGearFit.luau makes of the same body in the game. Both work in the preview's axes
# (z up, facing -Y, the lifter's left at +X); the game's (X, Y, Z) is (-x, z, y) here.
GAME = os.environ.get("SINGLET_GAME")
if GAME:
    import struct
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    import muscle_surface as _ms
    _kg, _level = float(GAME.split(",")[0]), float(GAME.split(",")[1])
    _surf = _ms.surface(_kg, _level)
    _size = _ms.class_size(_kg)
    _raw = _ms.M.folder_bytes(os.path.join(_ms.M.ECO, "MuscleBodyData"))
    _n, _nj = struct.unpack_from("<HB", _raw, 4)
    _joints, _p = {}, 7
    for _ in range(_nj):
        _len = _raw[_p]
        _joints[_raw[_p + 1:_p + 1 + _len].decode()] = np.array(struct.unpack_from("<3f", _raw, _p + 1 + _len)) * _size
        _p += 1 + _len + 12
    _fat = max(0.0, min(1.0, (_kg - 59) / 61.0)) * (1.0 - _level)
    for _side, _sign in (("Left", -1.0), ("Right", 1.0)):     # (a fat body's shoulders sit 0.015 further out: MuscleBody)
        _joints[_side + "Shoulder"] = _joints[_side + "Shoulder"] + np.array([_sign * 0.015 * _fat * _size[0], 0, 0])
    _JOINT_OF = {"UpperTorso": "Waist", "LeftUpperLeg": "LeftHip", "LeftLowerLeg": "LeftKnee", "LeftUpperArm": "LeftShoulder"}

    def joint(name):
        q = _joints[_JOINT_OF[name]]
        return Vector((-q[0], q[2], q[1]))

    # THE GAME'S BODY IS THINNED (22,249 triangles, not the previews' 61,024): its points alone no longer trace its
    # surface (the top of the shoulder is a few big triangles: read from the points, the shoulder's top came out 0.18
    # lower, 4.57 not 4.75 on the 59 kg body). So every triangle with a side longer than FILL is filled with points
    # FILL apart; the game's fitter does the same.
    FILL = 0.06
    _tris = _ms.M.parse_body(_raw)[1]

    def points(part):
        q = _surf[part][0]
        out = [q]
        for a, b, c in _tris[part]["T"]:
            pa, pb, pc = q[a], q[b], q[c]
            longest = max(np.linalg.norm(pb - pa), np.linalg.norm(pc - pb), np.linalg.norm(pa - pc))
            n = int(math.ceil(longest / FILL))
            if n > 1:
                add = []
                for i in range(n + 1):
                    for j in range(n + 1 - i):
                        if (i, j) not in ((0, 0), (n, 0), (0, n)):
                            add.append(pa + (pb - pa) * (i / n) + (pc - pa) * (j / n))
                out.append(np.array(add))
        q = np.concatenate(out)
        return np.stack([-q[:, 0], q[:, 2], q[:, 1]], axis=1)
    rig = None
else:
    rig = bpy.data.objects[PREFIX + "Rig"]
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    ORIGIN = rig.matrix_world.translation.copy()

    def joint(name):
        return rig.matrix_world @ rig.data.bones[name].head_local - ORIGIN

    def points(part):
        o = bpy.data.objects[PREFIX + "_" + part]
        mw = np.array(o.matrix_world)
        co = np.empty(len(o.data.vertices) * 3)
        o.data.vertices.foreach_get("co", co)
        return co.reshape(-1, 3) @ mw[:3, :3].T + mw[:3, 3] - np.array(ORIGIN)


WAIST = joint("UpperTorso").z
HF = WAIST / 2.76                                        # the class's height factor
HIP = joint("LeftUpperLeg")
KNEE = joint("LeftLowerLeg")
ARM = joint("LeftUpperArm")
S = ARM.x                                                # half the shoulder width (the arm's joint)
P_LOWER, P_UPPER = points("LowerTorso"), points("UpperTorso")
P_LEG = {"Left": points("LeftUpperLeg"), "Right": points("RightUpperLeg")}
NECK_Z = WAIST / 2.76 * 4.6


def hull(pts):
    """2D convex hull (monotone chain), counter-clockwise."""
    pts = sorted(set((round(float(x), 5), round(float(y), 5)) for x, y in pts))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def radial(poly, centre, angles):
    """The polygon's radius from `centre` along each angle."""
    out = []
    n = len(poly)
    for a in angles:
        dx, dy = math.cos(a), math.sin(a)
        best = 0.0
        for i in range(n):
            x1, y1 = poly[i][0] - centre[0], poly[i][1] - centre[1]
            x2, y2 = poly[(i + 1) % n][0] - centre[0], poly[(i + 1) % n][1] - centre[1]
            ex, ey = x2 - x1, y2 - y1
            den = dx * ey - dy * ex
            if abs(den) < 1e-9:
                continue
            t = (x1 * ey - y1 * ex) / den
            u = (x1 * dy - y1 * dx) / den
            if t > 0 and -1e-6 <= u <= 1 + 1e-6:
                best = max(best, t)
        out.append(best)
    return out


class Outline:
    """Radii round a vertical axis: table[row][angle], rows DZ_FINE apart from z0; hollows bridged along the height."""

    def __init__(self, pts, centre, z0, z1, mirror, lobes_below=None):
        """lobes_below: under this height the outline is NOT bridged round the axis (each angle takes the farthest
        point near it): the hips' piece ends there in two lobes, one inside each thigh."""
        self.centre, self.z0 = centre, z0
        self.angles = [2 * math.pi * k / KF for k in range(KF)]
        rows = []
        n = int(math.ceil((z1 - z0) / DZ_FINE)) + 1
        zs = pts[:, 2]
        for i in range(n):
            z = z0 + i * DZ_FINE
            sl = pts[np.abs(zs - z) <= DZ_FINE]
            if len(sl) >= 6 and lobes_below is not None and z < lobes_below:
                ang = np.arctan2(sl[:, 1] - centre[1], sl[:, 0] - centre[0])
                rad = np.hypot(sl[:, 0] - centre[0], sl[:, 1] - centre[1])
                row = []
                for a in self.angles:
                    near = np.abs((ang - a + math.pi) % (2 * math.pi) - math.pi) < math.radians(9)
                    row.append(float(rad[near].max()) if near.any() else 0.0)
                rows.append(row)
            elif len(sl) >= 6:
                rows.append(radial(hull(sl[:, :2]), centre, self.angles))
            else:
                rows.append(None)
        # (a height with no points: the nearest row that has some, so the table has no holes)
        known = [i for i, r in enumerate(rows) if r is not None]
        rows = [rows[min(known, key=lambda j: abs(j - i))] for i in range(n)]
        t = np.array(rows)
        if mirror:                                        # (memory bodies-always-even)
            idx = [(KF // 2 - k) % KF for k in range(KF)]
            t = np.maximum(t, t[:, idx])
        w = max(1, int(round(SPAN * HF / DZ_FINE / 2)))
        pad = np.pad(t, ((w, w), (0, 0)), mode="edge")
        dil = np.max(np.stack([pad[i:i + n] for i in range(2 * w + 1)]), axis=0)
        pad = np.pad(dil, ((w, w), (0, 0)), mode="edge")
        closed = np.min(np.stack([pad[i:i + n] for i in range(2 * w + 1)]), axis=0)
        # a light rounding round the axis, never under the bridged outline
        sm = (np.roll(closed, 1, axis=1) + 2 * closed + np.roll(closed, -1, axis=1)) / 4
        self.table = np.maximum(closed, sm)
        self.n = n

    def radius(self, angle, z):
        f = (angle / (2 * math.pi)) % 1.0 * KF
        k0 = int(f) % KF
        t = f - int(f)
        g = min(max((z - self.z0) / DZ_FINE, 0.0), self.n - 1.0)
        i0 = min(int(g), self.n - 2)
        s = g - i0
        tb = self.table
        return ((tb[i0][k0] * (1 - t) + tb[i0][(k0 + 1) % KF] * t) * (1 - s)
                + (tb[i0 + 1][k0] * (1 - t) + tb[i0 + 1][(k0 + 1) % KF] * t) * s)

    def point(self, angle, z, ease, da=0.0, dz=(0.0, 0.0), grow=1.0):
        """The cloth's point. With da / dz (half the way to the garment's neighbouring points round the axis, below
        and above) it takes the largest radius in that neighbourhood: the cloth's faces are flat between its points,
        and a bulge between two rings (the hip's widest height) otherwise stood through them."""
        r = self.radius(angle, z)
        if da or dz[0] or dz[1]:
            for ea in (-da, 0.0, da):
                for ez in (-dz[0], 0.0, dz[1]):
                    r = max(r, self.radius(angle + ea, z + ez))
        r = r * grow + ease
        return Vector((self.centre[0] + math.cos(angle) * r, self.centre[1] + math.sin(angle) * r, z))


# the groin: the body's lowest point between the legs
mid = P_LOWER[np.abs(P_LOWER[:, 0]) < 0.10 * HF]
GROIN_Z = float(mid[:, 2].min())
# the trunk's lowest ring, where the legs divide: at the groin itself. (first try 0.10 above it: the line under the
# crotch then had to drop steeply from the front of the thighs, and their inner fronts showed through beside it)
Z_C = GROIN_Z + 0.02 * HF
Z_HEM = HIP.z + (KNEE.z - HIP.z) * (SHORTS_LEG if CUT == "shorts" else LEG_LENGTH)
Z_TOP = float(P_UPPER[:, 2].max())
trunk_pts = np.concatenate([P_LOWER, P_UPPER] + [p[p[:, 2] > Z_C - 0.1] for p in P_LEG.values()])
CY = float(np.median(P_UPPER[np.abs(P_UPPER[:, 2] - (WAIST + 0.6 * HF)) < 0.2][:, 1]))
TRUNK = Outline(trunk_pts, (0.0, CY), Z_C - 0.1, Z_TOP, True)
LEGS = {}
for side, pts in P_LEG.items():
    low = pts[pts[:, 2] < Z_C + 0.1]
    cy = float((low[:, 1].min() + low[:, 1].max()) / 2)
    LEGS[side] = Outline(low, (HIP.x if side == "Left" else -HIP.x, cy), Z_HEM - 0.15, Z_C + 0.1, False)
# (the two thighs made even: the left one's radii mirrored onto the right)
idx = [(KF // 2 - k) % KF for k in range(KF)]
both = np.maximum(LEGS["Left"].table, LEGS["Right"].table[:, idx])
LEGS["Left"].table, LEGS["Right"].table = both, both[:, idx]
LEGS["Right"].centre = (LEGS["Right"].centre[0], LEGS["Left"].centre[1])

# ---------------------------------------------------------------- the cuts (each > 0 where the cloth stays, in studs)
if os.environ.get("SINGLET_PROBE"):
    z = ARM.z - 0.5 * HF
    while z <= Z_TOP:
        print("PROFILE z %.2f (arm joint %+.2f): side %.3f  front %.3f  back %.3f  45deg front %.3f back %.3f"
              % (z, z - ARM.z, TRUNK.radius(0.0, z), TRUNK.radius(FRONT, z), TRUNK.radius(BACK, z),
                 TRUNK.radius(-math.pi / 4, z), TRUNK.radius(math.pi / 4, z)))
        z += 0.06
# chest depth and width at the armpit's height, read off the outline itself
Z_PIT = ARM.z - env("SINGLET_PIT", 0.40) * HF            # the armhole's lowest point: just under the armpit
D_FRONT = TRUNK.radius(FRONT, ARM.z - 0.25 * HF)
D_BACK = TRUNK.radius(BACK, ARM.z - 0.25 * HF)
W_SIDE = TRUNK.radius(0.0, Z_PIT)
# The head sits low between the shoulders on this body (its underside is the neck joint, below the tops of the
# shoulders), so the neck hole is the head's own width and the strap lies on what shows of the shoulder between the
# head and the arm. (first try: a neck hole half the shoulders wide, measured off the shoulder's top: the straps ran
# up into the head)
# (the head in the game: its underside at the neck joint, 0.6 x the class's width to each side; the previews' stand-in
#  head is made to those numbers, so the two sources agree)
if GAME:
    R_HEAD, HEAD_Z = 0.6 * float(_size[0]), float(_joints["Neck"][1])
else:
    _head = bpy.data.objects.get(PREFIX + "_StandInHead")
    if _head is not None:
        _hp = points("StandInHead")
        R_HEAD, HEAD_Z = float(np.abs(_hp[:, 0]).max()), float(_hp[:, 2].min())
    else:
        R_HEAD, HEAD_Z = 0.75 * S, NECK_Z
# the strap's inner edge (the neck hole's half width): under the head's rim, so the strap comes out from under the
# head as it would from beside a neck (0.97, the head's own width: all that was left of the strap was its piping)
STRAP_IN = env("SINGLET_STRAP_IN", 0.78) * R_HEAD
STRAP_OUT = max(env("SINGLET_STRAP_OUT", 0.93) * S, STRAP_IN + 0.15 * S)   # its outer edge on top of the shoulder
x_mid = (STRAP_IN + STRAP_OUT) / 2
Z_SHOULDER = ARM.z                                        # the shoulder's top where the strap crosses it
for i in range(TRUNK.n - 1, 0, -1):
    if TRUNK.radius(0.0, TRUNK.z0 + i * DZ_FINE) >= x_mid:
        Z_SHOULDER = TRUNK.z0 + i * DZ_FINE
        break
NECK_FRONT = HEAD_Z - env("SINGLET_NECK_FRONT", 0.20) * HF   # the neckline's lowest point at the front: a high round neck
NECK_BACK = HEAD_Z - env("SINGLET_NECK_BACK", 0.06) * HF     # and at the back (higher)
NECK_C = max(Z_SHOULDER - 0.02 * HF, NECK_BACK + 0.08 * HF)  # the tunnel's middle height: above it, straight sides
# the armhole: an egg at the shoulder, leaning so that on the body's side line it passes through the strap's outer
# edge on top of the shoulder and through the armpit's point on the side of the chest; front and back it reaches
# round onto the chest and the shoulder blade.
ARM_CZ = (Z_SHOULDER + Z_PIT) / 2
ARM_RZ = (Z_SHOULDER - Z_PIT) / 2 * 1.15
ARM_D = env("SINGLET_ARM_OUT", 0.20) * S                 # how far outside those two points its middle line runs
ARM_RX = ARM_D / math.sqrt(1 - (1 / 1.15) ** 2)
ARM_RY_F = env("SINGLET_ARM_FRONT", 1.25) * D_FRONT
ARM_RY_B = env("SINGLET_ARM_BACK", 1.15) * D_BACK
PANEL_W = math.radians(env("SINGLET_PANEL", 21))          # the side panel's half width, as an angle round the trunk
PANEL_A0 = math.radians(env("SINGLET_PANEL_BACK", 0))     # its middle line, this far behind the side line
# its lower end, a point at the hip: above the thighs' tops, where the cloth rides on the hips alone (lower, a
# moving leg's under-cloth came through the panel in the main colour)
Z_PANEL = HIP.z + 0.32 * HF
PANEL_TAPER = env("SINGLET_PANEL_TAPER", 0.75) * HF       # the height over which it narrows to that point


def f_neck(p):
    y = p.y - CY
    t = (y + D_FRONT) / (D_FRONT + D_BACK)                # 0 at the front of the chest, 1 at the back
    low = NECK_FRONT + (NECK_BACK - NECK_FRONT) * min(max(t, 0.0), 1.0)
    rz = NECK_C - low
    dz = min(0.0, p.z - NECK_C) / rz
    return (math.sqrt((p.x / STRAP_IN) ** 2 + dz * dz) - 1.0) * min(STRAP_IN, rz)


def f_arm(p):
    y = p.y - CY
    ry = ARM_RY_F if y < 0 else ARM_RY_B
    xc = W_SIDE + ARM_D + (STRAP_OUT - W_SIDE) * (p.z - Z_PIT) / (Z_SHOULDER - Z_PIT)
    e = math.sqrt(((abs(p.x) - xc) / ARM_RX) ** 2 + (y / ry) ** 2 + ((p.z - ARM_CZ) / ARM_RZ) ** 2)
    return (e - 1.0) * min(ARM_RX, ARM_RZ)


# THE CUT. SINGLET_CUT="shorts" makes the always-on SHORTS instead (GAME_DESIGN 38.8, user 2026-12-09: "players will
# always have to have shorts on"): the singlet's own lower half, ended in a waistband just above the waist joint
# (under the belt's lower edge), with no side panel. Everything from the hips down is the same cloth, so a singlet
# replaces the shorts rather than going over them.
Z_BAND = WAIST + env("SHORTS_TOP", 0.02) * HF             # the top of the shorts' waistband
BAND = env("SHORTS_BAND", 0.07) * HF                      # the waistband's height


def f_edge(p):
    if CUT == "shorts":
        return Z_BAND - p.z
    return min(f_neck(p), f_arm(p))


def f_panel(p):
    """> 0 inside the side panel: a band down each side from the armhole, narrowing to a point at the hip."""
    r = math.hypot(p.x, p.y - CY)
    across = abs(math.atan2(p.y - CY, abs(p.x)) - PANEL_A0) * r
    t = min(max((p.z - Z_PANEL) / PANEL_TAPER, 0.0), 1.0)
    half = PANEL_W * r * math.sin(t * math.pi / 2)
    # (not above the armhole's middle: the strap on top of the shoulder lies on the same side line)
    return min(half - across, ARM_CZ - p.z, p.z - Z_PANEL)


# ---------------------------------------------------------------- the sheet: grids of points, clipped along the cuts
class Grid:
    def __init__(self, pts, wrap):
        self.pts, self.wrap = pts, wrap
        self.rows, self.cols = len(pts), len(pts[0])

    def pos(self, u, v):
        i0 = min(int(math.floor(u)), self.cols - (1 if self.wrap else 2))
        j0 = min(int(math.floor(v)), self.rows - 2)
        s, t = u - i0, v - j0
        i1 = (i0 + 1) % self.cols
        r0, r1 = self.pts[j0], self.pts[j0 + 1]
        return (r0[i0 % self.cols] * (1 - s) + r0[i1] * s) * (1 - t) + (r1[i0 % self.cols] * (1 - s) + r1[i1] * s) * t

    def quads(self, flip):
        out = []
        for j in range(self.rows - 1):
            for i in range(self.cols if self.wrap else self.cols - 1):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                out.append(q[::-1] if flip else q)
        return out


def split(grid, polys, field, level=0.0):
    """(the parts of each face where field > level, the parts where it is under), cut along the field's own line."""
    cache = {}

    def val(uv):
        if uv not in cache:
            cache[uv] = field(grid.pos(*uv)) - level
        return cache[uv]

    def cross(a, b):
        if b < a:                                         # (one answer per edge, whichever face asks)
            a, b = b, a
        fa = val(a)
        lo, hi = 0.0, 1.0
        for _ in range(14):                               # (halving: the field's own line, not a straight guess)
            t = (lo + hi) / 2
            fm = field(grid.pos(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)) - level
            if (fm > 0) == (fa > 0):
                lo = t
            else:
                hi = t
        t = (lo + hi) / 2
        return (round(a[0] + (b[0] - a[0]) * t, 6), round(a[1] + (b[1] - a[1]) * t, 6))
    keep, drop = [], []
    for poly in polys:
        vals = [val(p) for p in poly]
        if all(v > 0 for v in vals):
            keep.append(poly)
            continue
        if all(v <= 0 for v in vals):
            drop.append(poly)
            continue
        a_side, b_side = [], []
        n = len(poly)
        for i in range(n):
            p, q = poly[i], poly[(i + 1) % n]
            fp, fq = vals[i], vals[(i + 1) % n]
            (a_side if fp > 0 else b_side).append(p)
            if (fp > 0) != (fq > 0):
                c = cross(p, q)
                a_side.append(c)
                b_side.append(c)
        if len(a_side) >= 3:
            keep.append(a_side)
        if len(b_side) >= 3:
            drop.append(b_side)
    return keep, drop


HIP_EASE = env("SINGLET_HIP_EASE", 0.015)                 # extra room in the sheet over the hips and the thighs


def ease_at(z):
    """The sheet's distance off the outline: EASE on the chest, HIP_EASE more from the hips down (a garment is not
    skin-tight at the groin, and the under-cloth must stay hidden under it), snug again at the hem."""
    t = min(max((HIP.z + 0.55 * HF - z) / (0.25 * HF), 0.0), 1.0)
    h = min(max((z - Z_HEM) / (0.18 * HF), 0.0), 1.0)
    return EASE + HIP_EASE * t * t * (3 - 2 * t) * h * h * (3 - 2 * h)


CHORD_SAMPLES = 3
CHORD_KEEP = env("SINGLET_CHORD_KEEP", 0.009)             # how much of the sheet's ease a flat face may lose


def clear_chords(o, row, dzs):
    """Move a ring's points out until the FLAT FACES between them clear the outline too, from the hips down.
    A point sits on the outline plus its ease, but the face to the next point runs straight, and round the side of a
    big thigh (a tight curve far from the trunk's axis) it ran 0.02 inside the round: the hidden layers under the
    sheet, which follow the round, then stood through it as ragged lines at the hips' sides of the standing 83 and
    120 kg trained bodies (seen on the black shorts, 2026-12-09). Above the hips the sheet is left as it was."""
    cx, cy = o.centre
    n = len(row)
    ang = [math.atan2(p.y - cy, p.x - cx) for p in row]
    rad = [math.hypot(p.x - cx, p.y - cy) for p in row]
    scale = [1.0] * n
    for i in range(n):
        j = (i + 1) % n
        d = (ang[j] - ang[i]) % (2 * math.pi)
        if d < 1e-4 or d > math.pi / 2:
            continue
        need = 1.0
        for m in range(1, CHORD_SAMPLES + 1):
            f = d * m / (CHORD_SAMPLES + 1)
            flat = rad[i] * rad[j] * math.sin(d) / (rad[i] * math.sin(d - f) + rad[j] * math.sin(f))
            for q in (i, j):
                z = row[q].z
                r = max(o.radius(ang[i] + f, z + e) for e in (-dzs[0], 0.0, dzs[1]))
                need = max(need, (r + ease_at(z) - CHORD_KEEP) / flat)
        scale[i], scale[j] = max(scale[i], need), max(scale[j], need)
    out = []
    for p, k in zip(row, scale):
        t = min(max((HIP.z + 0.55 * HF - p.z) / (0.25 * HF), 0.0), 1.0)       # (the same height band as ease_at's)
        k = 1.0 + (k - 1.0) * t * t * (3 - 2 * t)
        out.append(Vector((cx + (p.x - cx) * k, cy + (p.y - cy) * k, p.z)))
    return out


# the trunk: rings from the crotch to above the shoulders (closer together over the shoulders, where the cloth turns
# from the chest onto the top of the body)
DZ = env("SINGLET_DZ", 0.14) * HF
zs = [Z_C]
while zs[-1] < Z_TOP - 1e-6:
    z = zs[-1]
    step = DZ if z < Z_PIT - DZ else (DZ * 0.55 if z < Z_SHOULDER - 0.18 * HF else DZ * 0.25)
    zs.append(min(z + step, Z_TOP))
    if CUT == "shorts" and zs[-1] > Z_BAND:               # (shorts: one ring above the waistband is enough)
        break
t_angles = [FRONT + 2 * math.pi * k / K for k in range(K)]
trunk_rows = [[TRUNK.point(a, z, ease_at(z), math.pi / K, ((z - zs[i - 1]) / 2 if i else 0.0,
                                                    (zs[i + 1] - z) / 2 if i + 1 < len(zs) else 0.0))
               for a in t_angles] for i, z in enumerate(zs)]
trunk_rows = [clear_chords(TRUNK, row, ((zs[i] - zs[i - 1]) / 2 if i else 0.0,
                                        (zs[i + 1] - zs[i]) / 2 if i + 1 < len(zs) else 0.0))
              if zs[i] < HIP.z + 0.55 * HF else row for i, row in enumerate(trunk_rows)]
trunk = Grid(trunk_rows, True)
# (SINGLET_DEBUG=1: the legs of the sheet orange, the thighs' covers green, the under-seat blue, to see which piece
#  a fault belongs to; never for a picture meant for the user)
DEBUG = os.environ.get("SINGLET_DEBUG") == "1"
COLOURS.update({"DebugLeg": (0.9, 0.5, 0.05, 1), "DebugCover": (0.1, 0.7, 0.2, 1), "DebugBowl": (0.1, 0.3, 0.9, 1)})
faces = {"Main": [], "Panel": [], "Piping": [], "DebugLeg": [], "DebugCover": [], "DebugBowl": []}
kept, _ = split(trunk, trunk.quads(False), f_edge)
body, pipe = split(trunk, kept, f_edge, BAND if CUT == "shorts" else PIPE * HF)
panel, main = ([], body) if CUT == "shorts" else split(trunk, body, f_panel)
faces["Piping"] += [(trunk, p) for p in pipe]
faces["Panel"] += [(trunk, p) for p in panel]
faces["Main"] += [(trunk, p) for p in main]

# the line under the crotch, from the trunk's front middle to its back middle
front_pt, back_pt = trunk_rows[0][0], trunk_rows[0][K // 2]
gusset = []
for m in range(1, M):
    t = m / M
    p = back_pt.lerp(front_pt, t)                         # (back to front: the left leg's own way round)
    p.x = 0.0
    p.z = Z_C - (Z_C - GROIN_Z + GROIN_EASE) * math.sin(math.pi * t) ** 0.7
    gusset.append(p)
DZL = env("SINGLET_DZ_LEG", 0.09) * HF
GRID_LEG = {}
leg_zs = []
z = Z_C - DZL
while z > Z_HEM + 0.4 * DZL:
    leg_zs.append(z)
    z -= DZL
leg_zs.append(Z_HEM)
for side in ("Left", "Right"):
    if side == "Left":
        top = [trunk_rows[0][k] for k in range(0, K // 2 + 1)] + gusset
    else:
        top = [trunk_rows[0][k % K] for k in range(K // 2, K + 1)] + gusset[::-1]
    o = LEGS[side]
    cx, cy = o.centre
    angs = [math.atan2(p.y - cy, p.x - cx) for p in top]
    for i in range(1, len(angs)):                         # (one way round, never stepping back)
        while angs[i] < angs[i - 1]:
            angs[i] += 2 * math.pi
    # further down each ring's points move toward an even spacing round the thigh
    even = [angs[0] + 2 * math.pi * i / len(angs) for i in range(len(angs))]
    rows = [top]
    for n, z in enumerate(leg_zs):
        # (each ring's points keep their own angle round the thigh all the way down: moved toward an even spacing they
        #  twisted the faces under the seat, and the seat showed through them, more on one leg than the other)
        b = 0.0
        c = min(1.0, n / 3.0)
        # the first rings hang from the top one point by point (the line under the crotch is lower than the trunk's
        # ring: a level ring right under it folded the cloth back up between the legs), levelling out by the fourth
        row = []
        for a, e, t in zip(angs, even, top):
            zz = min((1 - c) * (t.z - (n + 1) * DZL) + c * z, t.z - 0.3 * DZL)
            row.append(o.point(a * (1 - b) + e * b, zz, ease_at(zz), math.pi / len(angs),
                               (DZL / 2 if n + 1 < len(leg_zs) else 0.0, DZL / 2)))
        rows.append(clear_chords(o, row, (DZL / 2 if n + 1 < len(leg_zs) else 0.0, DZL / 2)))
    leg = Grid(rows, True)
    GRID_LEG[id(leg)] = side
    body, pipe = split(leg, leg.quads(True), lambda p: p.z - Z_HEM, PIPE * HF)
    faces["Piping"] += [(leg, p) for p in pipe]
    faces["DebugLeg" if DEBUG else "Main"] += [(leg, p) for p in body]

# ---------------------------------------------------------------- the under-cloth at the hips
# The body is made of RIGID pieces that overlap: the hips' piece is closed underneath, each thigh's piece is closed on
# top, and a thigh's top (the seat's lower half with it) turns about the hip joint inside the hips' piece. One sheet
# of cloth cannot stay over both when a leg moves: in a squat, a deadlift and a walk the seat and the thighs' tops
# came through it (tried 2026-12-09 with weights by height and by the nearest piece). Building the cloth as three
# overlapping closed pieces instead (D:/ClaudeScratch/gearfit/muscle_singlet_fit_01_shells.py) covered every pose but
# left ragged lines across the standing hips where the pieces ran through each other.
# So the sheet stays as the cloth you see standing, and UNDER it, hidden, each of the three pieces wears its own
# close cover in the main colour: one round the hips' piece, closed underneath, and one over each thigh's top, closed
# on top. They ride rigidly on their pieces. Where a moving leg pulls the sheet off a piece, its cover shows there
# instead of skin.
# (0.002 with its points set straight on the outline: its flat faces cut inside the round thigh and seat, and skin
#  showed through the under-cloth itself in the squat and the deadlift)
UNDER = env("SINGLET_UNDER", 0.014)                       # the under-cloth off its piece (the sheet is EASE off)
# (24 points round, not 16: the flat face between two points of a round thigh passes INSIDE the round, by more the
#  thicker the thigh. With 16 on the 120 kg trained body in the game, 0.8 across, that was 0.015, more than the
#  cover's whole 0.014: two spots of skin at the front of the hips, 2026-12-09. With 24 it is 0.007. Pushing the
#  cover's points out instead made it show through the sheet standing on the big bodies.)
KU = int(env("SINGLET_K_UNDER", 24))
COVER_STEP = env("SINGLET_COVER_STEP", 0.09) * HF         # its rings' spacing (hidden layers are kept coarse: triangles)
RIGID = {}                                                # grid -> the body piece it rides on
# THE HIPS' PIECE needs no cover of its own: all of it lies under the singlet, so the game gives the piece itself
# the singlet's main colour while one is worn (a MeshPart has one colour, and no skin of this piece is ever meant to
# show). A cover drawn round it (tried first) showed as a line between the standing legs and still let slivers of
# skin through its flat faces under the seat in a deadlift (user, 2026-12-09, on that picture: "you need to fix
# that"). Preview: the hips' piece is given the main colour below.
u_angles = [FRONT + 2 * math.pi * k / KU for k in range(KU)]
under_faces = []
HIDE = env("SINGLET_HIDE", 0.008)                         # the hidden layers stay this far under the standing sheet


def sheet_radius(angle, z):
    """How far from the trunk's axis the standing SHEET itself is, in this direction at this height (its flat faces,
    not the outline it was laid on). Only for heights on the trunk's rings."""
    i = 0
    while i + 2 < len(zs) and zs[i + 1] < z:
        i += 1
    s_ = min(max((z - zs[i]) / (zs[i + 1] - zs[i]), 0.0), 1.0)
    step = 2 * math.pi / K
    f = ((angle - FRONT) % (2 * math.pi)) / step
    k = int(f) % K
    f = (f - int(f)) * step
    out = []
    for row in (trunk_rows[i], trunk_rows[i + 1]):
        a, b = row[k], row[(k + 1) % K]
        ra, rb = math.hypot(a.x, a.y - CY), math.hypot(b.x, b.y - CY)
        out.append(ra * rb * math.sin(step) / (ra * math.sin(step - f) + rb * math.sin(f)))
    return out[0] * (1 - s_) + out[1] * s_


def tuck(rows):
    """Draw a hidden layer's points in under the standing sheet, above the legs' division. A thigh's side falls away
    steeply toward its top, and a hidden layer that reaches for the largest radius near each of its points (so its
    own flat faces do not cut the skin) came out past the sheet there: ragged lines at the hips' sides of the big
    trained bodies standing (seen on the black shorts, 2026-12-09)."""
    for row in rows:
        for q in row:
            if q.z < Z_C:
                continue
            r = math.hypot(q.x, q.y - CY)
            limit = sheet_radius(math.atan2(q.y - CY, q.x), q.z) - HIDE
            if r > limit > 0.0:
                q.x, q.y = q.x * limit / r, CY + (q.y - CY) * limit / r
    return rows

for side, pts in P_LEG.items():
    # (down to just above the hem, so it always reaches under the part of the leg that rides on the thigh: stopped
    #  higher, a line of skin showed between it and the leg on the big bodies, whose shorts legs are short. Near the
    #  hem, where the sheet draws in snug, it lies almost on the skin, or it would show through the sheet.)
    z_low, z_cap = Z_HEM + 0.05 * HF, float(pts[:, 2].max())
    low = pts[pts[:, 2] < HIP.z]
    centre = (HIP.x if side == "Left" else -HIP.x, LEGS[side].centre[1])
    o = Outline(pts[pts[:, 2] > z_low - 0.1], centre, z_low, z_cap, False)
    if side == "Right":                                   # (even: the left thigh's radii mirrored)
        o.table = cap_left[:, [(KF // 2 - k) % KF for k in range(KF)]]
    else:
        cap_left = o.table
    uz = [z_low]
    while uz[-1] < z_cap - 1e-6:
        uz.append(min(uz[-1] + COVER_STEP, z_cap))
    # (each point takes the largest radius round it and half a ring up and down: the cover's flat faces must not cut
    #  inside the round thigh, or skin shows through the cover itself)
    rows = [[o.point(a, z, 0.003 + (UNDER - 0.003) * min(max((z - Z_HEM - 0.05 * HF) / (0.2 * HF), 0.0), 1.0),
                     math.pi / KU, (COVER_STEP / 2, COVER_STEP / 2)) for a in u_angles] for z in uz]
    rows.append([Vector((centre[0], centre[1], z_cap + UNDER)) for _ in u_angles])
    g = Grid(tuck(rows), True)
    RIGID[id(g)] = side + "UpperLeg"
    under_faces += [(g, q) for q in g.quads(False)]
    if DEBUG:
        faces["DebugCover"] += [(g, q) for q in g.quads(False)]
# THE UNDER-SEAT. With the seat riding on the hips, a bent hip left a step under it: the seat's cloth ends at the
# crotch's height, and below it the thigh's own rear end showed, set forward of the seat, as a lump under each cheek
# (user 2026-12-09: "can you fix the shorts from deforming? maby just a little more smoother?"). A real seat rounds
# under into the back of the thigh. So under each cheek, riding on the hips, hangs half a bowl: the standing
# thigh's own back, from the crotch's height down, drawn in to a point HIP - BOWL_DEPTH below the hip. Standing it
# lies inside the leg of the sheet, never seen. When the thigh swings forward out of it, it is the rounded
# underside of the seat, and the thigh's rear end stays inside it.
# Its shape: the standing thigh's back, cut off by a ball round the hip joint just big enough to hold the thigh's
# top however far the thigh turns (the top swings round the joint, so a ball round the joint is what it sweeps).
# (first try: the thigh's back drawn in to a point 0.46 below the hip on a quarter-round: too shallow, the thigh's
#  rear end still came out under it in the deadlift, as ridged lumps on the 59 and 120 kg bodies)
# (it lies just under the sheet, and starts above the sheet's lowest ring: at 0.012 off the thigh and starting at
#  that ring it stood out under the bent seat as two separate balls with a groove above them, user 2026-12-09:
#  "Now its sticking out"; it must carry the seat's own surface on down, not hang under it)
BOWL_EASE = env("SINGLET_BOWL_EASE", 0.018)
KB = int(env("SINGLET_K_BOWL", 8))
for side in ("Left", "Right"):
    o = LEGS[side]
    cx, cy = o.centre
    top_block = P_LEG[side][P_LEG[side][:, 2] > HIP.z - 0.15 * HF]
    ball = float(np.hypot(top_block[:, 1] - HIP.y, top_block[:, 2] - HIP.z).max()) + env("SINGLET_BALL_EASE", 0.015)
    z_t, z_b = Z_C + 0.14 * HF, HIP.z - ball
    # the back half round the thigh, and a little past the side lines
    # ALL THE WAY ROUND the thigh, not only behind it: a leg swinging forward in a walk came out from under the
    # front of the shorts in one step, a fold with a ragged edge across its top (user 2026-12-09: "Yes, fix the
    # walking fold"). With the helper's layer in front as well, it comes out in two soft steps, front and back.
    BOWL_FULL = os.environ.get("SINGLET_BOWL_FULL", "1") == "1"
    if BOWL_FULL:
        b_angles = [math.radians(360.0 * k / (2 * KB)) for k in range(2 * KB)]
    else:
        b_angles = [math.radians(-20 + 220 * k / KB) for k in range(KB + 1)]
    rows = []
    for t in (0.0, 0.25, 0.5, 0.72, 0.9):
        z = z_t + (z_b - z_t) * t
        reach = math.sqrt(max(ball * ball - (z - HIP.z) ** 2, 0.0))
        row = []
        for a in b_angles:
            # (near the hem and below it the bowl runs UNDER the thigh's skin: on the big bodies the ball reaches past
            #  the hem, and a bowl standing off the skin there showed as a ragged red fringe on the bare thigh; cut
            #  short above the hem instead, it no longer held the thigh's top in the fat body's deadlift)
            k = min(max((z - Z_HEM) / (0.22 * HF), 0.0), 1.0)
            # (it reaches for the largest radius only as far round as the LEG OF THE SHEET over it does, half the angle
            #  between that leg's points: reaching further, half the angle between its own fewer points, it stood
            #  through the sheet on trained thighs, whose radius changes fast round the leg: ragged lines at the
            #  hips' sides of the standing 83 and 120 kg trained bodies, seen on the black shorts 2026-12-09)
            spread = math.pi / (K // 2 + M)
            r = min(max(o.radius(a + e, z) for e in (-spread, 0.0, spread)) + BOWL_EASE * k - 0.04 * HF * (1 - k), reach)
            row.append(Vector((cx + math.cos(a) * r, cy + math.sin(a) * r, z)))
        rows.append(row)
    rows.append([Vector((cx, cy, z_b)) for _ in b_angles])
    g_ = Grid(tuck(rows), BOWL_FULL)
    RIGID[id(g_)] = side + "HipHalf"
    under_faces += [(g_, q) for q in g_.quads(True)]
    if DEBUG:
        faces["DebugBowl"] += [(g_, q) for q in g_.quads(True)]
outer_faces = [fp for key in ("Main", "Panel", "Piping") for fp in faces[key]]
if not DEBUG:
    faces["Main"] += under_faces

# ---------------------------------------------------------------- the mesh, as plain lists
verts = {}
V_POS = []                                                # every point of the cloth
V_RIGID = []                                              # the one joint it rides on, or None (the trunk of the sheet)
V_RING = []                                               # a leg's point: which ring it is on, counted from the top
F_LIST = []                                               # (points, colour)


def vert(grid, uv):
    p = grid.pos(*uv)
    key = (round(p.x, 4), round(p.y, 4), round(p.z, 4), RIGID.get(id(grid)))   # (an under-cloth's point never joins the sheet's)
    if key not in verts:
        verts[key] = len(V_POS)
        V_POS.append(p)
        # a leg of the sheet rides on its thigh from its third ring down; its top ring is the trunk's
        leg_side = GRID_LEG.get(id(grid)) if uv[1] > 1e-6 else None
        V_RIGID.append(RIGID.get(id(grid)) or (leg_side + "UpperLeg" if leg_side else None))
        V_RING.append(uv[1] if leg_side else None)
    return verts[key]


order = ["Main", "Panel", "Piping"] + (["DebugLeg", "DebugCover", "DebugBowl"] if DEBUG else [])
_seen = set()
for slot, key in enumerate(order):
    for grid, poly in faces[key]:
        vs = []
        for uv in poly:
            v = vert(grid, uv)
            if not vs or (v != vs[-1] and v != vs[0]):
                vs.append(v)
        if len(vs) >= 3 and frozenset(vs) not in _seen:   # (never a face onto one already there)
            _seen.add(frozenset(vs))
            F_LIST.append((vs, slot))

# ---------------------------------------------------------------- what it follows
# THE HALF-TURN HIP. Between the hips and a thigh the cloth needs something that turns HALF as far as the thigh:
# riding on the hips alone the under-seat stood out behind a bent hip as a ball ("Now its sticking out"), riding on
# the thigh alone it swung away and left the thigh's top bare. So each hip gets a helper joint at the hip joint that
# copies half the thigh's turn (in the game: a Bone in the hips' part, turned every frame by
# src/client/World/MuscleGearJoints.luau). The under-seat rides on it, and the top of each leg of the sheet passes
# through it on the way from the hips to the thigh, so the cloth turns the corner in two steps instead of one.
JOINTS = ["LowerTorso", "UpperTorso", "LeftUpperLeg", "RightUpperLeg", "LeftHipHalf", "RightHipHalf"]


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


# WHAT THE SHEET FOLLOWS. The trunk of the sheet, the seat and the hips included, rides on the trunk: the hips' piece
# below the waist, the chest's above, shared across WAIST_BLEND either side of the waist joint (which bends little):
# it keeps the standing hips' shape like the seat of a pair of shorts, and the thighs turn inside it. Each leg of the
# sheet: its top ring on the hips, the next on the helper, the thigh from the third.
# (tried first: every point following the nearest body piece, so the seat's cloth followed the thighs' tops. In a
#  deadlift it swung under with them, the thighs' covers and the hips came out through the stretched faces as two
#  ridged lumps with slivers of skin under them: the user's picture, 2026-12-09, "you need to fix that")
# (the hips / chest share was by the nearer of the two pieces until the game's own fitter was written, 2026-12-09:
#  by height is the same to within the waist's blend and needs no search through the body's points)
WAIST_BLEND = env("SINGLET_WAIST_BLEND", 0.16) * HF
V_FOLLOW = []                                             # per point: {joint: share}
for i, p in enumerate(V_POS):
    if V_RIGID[i]:
        ring = V_RING[i]
        if ring is None or ring >= 2.0:
            V_FOLLOW.append({V_RIGID[i]: 1.0})
        else:
            half = V_RIGID[i].replace("UpperLeg", "HipHalf")
            w = {"LowerTorso": max(0.0, 1.0 - ring), half: 1.0 - abs(ring - 1.0), V_RIGID[i]: max(0.0, ring - 1.0)}
            V_FOLLOW.append({n: x for n, x in w.items() if x > 1e-3})
        continue
    upper = smooth((p.z - (WAIST - WAIST_BLEND)) / (2 * WAIST_BLEND))
    V_FOLLOW.append({n: x for n, x in (("UpperTorso", upper), ("LowerTorso", 1.0 - upper)) if x > 1e-3})

_tris = sum(len(vs) - 2 for vs, _ in F_LIST)
print("SINGLET BUILT %s: %d triangles, %d points; class height x%.3f, shoulder half width %.2f, groin %.2f, hem %.2f, "
      "armpit %.2f, shoulder top %.2f, neck front %.2f back %.2f, strap %.2f to %.2f"
      % (GAME or bpy.path.basename(bpy.data.filepath), _tris, len(V_POS), HF, S, GROIN_Z, Z_HEM, Z_PIT,
         Z_SHOULDER, NECK_FRONT, NECK_BACK, STRAP_IN, STRAP_OUT))
if GAME:
    # the game's own frame and the export_muscle_gear.py format (triangles as fans, as the game's fitter cuts them)
    import json
    g_points, g_faces, g_follow = [], [], []
    for p in V_POS:
        g_points += [round(-p.x, 4), round(p.z, 4), round(p.y, 4)]
    for vs, slot in F_LIST:
        for k in range(1, len(vs) - 1):
            g_faces += [vs[0], vs[k], vs[k + 1], slot]
    for w in V_FOLLOW:
        row = []
        for n, x in sorted(w.items(), key=lambda kv: -kv[1]):
            row += [JOINTS.index(n), round(x, 4)]
        g_follow.append(row)
    data = {"singlet": {"points": g_points, "follow": g_follow, "faces": g_faces, "colours": order},
            "joints": JOINTS,
            "helpers": {side + "HipHalf": {"in": "LowerTorso", "half_of": side + "UpperLeg",
                                           "at": [round((1 if side == "Right" else -1) * HIP.x, 4), round(HIP.z, 4), round(HIP.y, 4)]}
                        for side in ("Left", "Right")}}
    with open(OUT, "w", encoding="utf-8") as fh:
        json.dump(data, fh, separators=(",", ":"))
    print("SAVED", OUT)
    sys.exit(0)

bm = bmesh.new()
_bv = [bm.verts.new(p) for p in V_POS]
for vs, slot in F_LIST:
    f = bm.faces.new([_bv[i] for i in vs])
    f.material_index = slot
    f.smooth = True
me = bpy.data.meshes.new(PREFIX + "_MuscleSinglet")
bm.to_mesh(me)
bm.free()
ob = bpy.data.objects.new(PREFIX + "_MuscleSinglet", me)
bpy.context.scene.collection.objects.link(ob)
for key in order:
    m = bpy.data.materials.new("MuscleSinglet_" + key)
    m.diffuse_color = COLOURS[key]
    m.use_backface_culling = True
    me.materials.append(m)
bpy.context.view_layer.objects.active = rig
if "LeftHipHalf" not in rig.data.bones:
    bpy.ops.object.mode_set(mode="EDIT")
    for side in ("Left", "Right"):
        src = rig.data.edit_bones[side + "UpperLeg"]
        b = rig.data.edit_bones.new(side + "HipHalf")
        b.head, b.tail, b.roll = src.head.copy(), src.tail.copy(), src.roll
        b.parent = src.parent
        b.use_deform = True
    bpy.ops.object.mode_set(mode="POSE")
    for side in ("Left", "Right"):
        c = rig.pose.bones[side + "HipHalf"].constraints.new("COPY_ROTATION")
        c.target, c.subtarget = rig, side + "UpperLeg"
        c.target_space = c.owner_space = "LOCAL"
        c.influence = 0.5
    bpy.ops.object.mode_set(mode="OBJECT")
groups = {n: ob.vertex_groups.new(name=n) for n in JOINTS}
for i, w in enumerate(V_FOLLOW):
    for n, x in w.items():
        groups[n].add([i], x, "REPLACE")
mod = ob.modifiers.new("Armature", "ARMATURE")
mod.object = rig
ob.parent = rig
# (off by default: with the seat riding on the hips and the under-seat in place no skin of the hips' piece shows in
#  squat, deadlift or walk on the 59, 120 trained and 120 fat bodies, so the game need not recolour the piece)
if os.environ.get("SINGLET_COLOUR_HIPS", "0") == "1":
    _hips = bpy.data.objects[PREFIX + "_LowerTorso"]
    _hips.data.materials.clear()
    _hips.data.materials.append(me.materials[0])
    _hips["singlet_coloured"] = True

# ---------------------------------------------------------------- the checks
# the body against the cloth: how far any point of the trunk or a thigh stands outside the outline the cloth was
# drawn from (the cloth is EASE further out)
worst = 0.0
for p in trunk_pts[trunk_pts[:, 2] > Z_C]:
    a = math.atan2(p[1] - CY, p[0])
    worst = max(worst, math.hypot(p[0], p[1] - CY) - TRUNK.radius(a, p[2]))
for side, pts in P_LEG.items():
    o = LEGS[side]
    for p in pts[(pts[:, 2] < Z_C - 0.05) & (pts[:, 2] > Z_HEM)]:
        a = math.atan2(p[1] - o.centre[1], p[0] - o.centre[0])
        worst = max(worst, math.hypot(p[0] - o.centre[0], p[1] - o.centre[1]) - o.radius(a, p[2]))
print("SINGLET CLEARANCE: body outside the outline at most %.3f (the cloth is %.3f off the outline)" % (worst, EASE))
# the body against the finished cloth itself (its real faces, not the outline): any point of the trunk or a thigh
# that stands OUTSIDE the cloth where the cloth covers it, and how far
from mathutils.bvhtree import BVHTree  # noqa: E402
_vs, _fs = [], []
for grid, poly in outer_faces:                            # (the sheet alone: the under-cloth is not what is seen)
    _fs.append(tuple(range(len(_vs), len(_vs) + len(poly))))
    _vs += [grid.pos(*uv) for uv in poly]
bvh = BVHTree.FromPolygons(_vs, _fs)
through = []


def probe(pts, centre, label):
    for q in pts:
        dx, dy = q[0] - centre[0], q[1] - centre[1]
        r = math.hypot(dx, dy)
        if r < 0.05:
            continue
        hit = bvh.ray_cast(Vector((q[0], q[1], q[2])), Vector((-dx / r, -dy / r, 0.0)), r)
        if hit[0] is not None and hit[3] > 0.002:
            through.append((hit[3], label, q[2], math.degrees(math.atan2(dy, dx))))


probe(trunk_pts[trunk_pts[:, 2] > Z_C + 0.01], (0.0, CY), "trunk")
for side, pts in P_LEG.items():
    # (a big body's thighs run into each other past the middle line: what has crossed it is inside the other thigh,
    #  never seen, and is not counted)
    own = pts[:, 0] * (1 if side == "Left" else -1) > 0.02
    probe(pts[(pts[:, 2] < Z_C - 0.01) & (pts[:, 2] > Z_HEM + 0.02) & own], LEGS[side].centre, side + " thigh")
through.sort(reverse=True)
print("SINGLET SKIN-THROUGH: %d body points outside the cloth, worst %.3f" % (len(through), through[0][0] if through else 0.0))
for d, label, z, a in through[:8]:
    print("   %.3f out, %s, height %.2f, angle %.0f" % (d, label, z, a))
rig.data.pose_position = "POSE"
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT)
    print("SAVED", OUT)
