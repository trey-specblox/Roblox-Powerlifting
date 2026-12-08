# Builds StrongmanBeach_01: the props for a strongman event on the beach (2026-12-07): the event implements, the
# competition dressing and the beach filler around it. Modelled on build_champions_walk_01.py.
#
# NOT rebuilt here (they already exist, the game reuses them): Tyre, Sandbag, Yoke, FarmerHandle (RoomProps_05),
# AtlasStone, AtlasStand, StrongLog (RoomProps_04), Pallet and WoodCrate (RoomProps_06). The Hercules hold is made by
# another job. RoomProps_05's Sandbag has one size only, so SandbagSmall and SandbagLarge are new.
#
# Implements (plates are 2.0 across, a 450 mm plate, so 1 stud is about 0.225 m here):
#   AxleBar           a thick axle (no knurl), 9.7 long, the shaft 0.22 across at z 0.2; sleeves x 3.07..4.77 each side
#   AxlePlate         ONE bumper plate (2.0 across, 0.36 thick, axis along X, bore 0.125): the game clones and stacks
#                     it on the axle's sleeves; CENTRAL is on its -X face (turn it half round for the other side)
#   Keg               a steel keg (1.75 across, 2.75 tall) with a painted band and CENTRAL
#   SandbagSmall      a short training bag with a carry handle (1.9 long); SandbagLarge a big loose bag (3.6 long)
#   BigTyre           a flip tyre lying flat, 9.1 across, 3.4 tall, block tread (the Tyre has chevrons)
#   Sled              a push/pull sled: runners, deck, plate horn, push post with two grips, a strap ring at the front
#   FrameCarry        a carry frame, 3.05 wide x 9 long, two raised handles in the middle
#   SilverDollarFrame the 18-inch deadlift: a floor frame with two saddles holding its bar at z 2.1
#   PullHarness       a pulling harness and a coiled rope lying on the sand
#   DuckWalk          the duck-walk implement: T handle, post, beam, horns and two plates under it
#   LoadingPlatform   a low loading-race podium (7 x 4.5 x 1.2)
# Competition: Barrier, Cone, LaneMarker (8 long along Y, tiles end to end), DistanceMarker (A-frame, its _Screen
#   carries the number), StartFinishSign, JudgeStand, Scoreboard, EventBoard, TimerDisplay, MegaphoneTable,
#   AwardsTable, SponsorBanner (the game writes CENTRAL on its _Screen), StrongmanArch (16 wide, 12.4 tall), BeachFlag.
#   Every <Item>_Screen is a dark flat slab standing 0.06 proud of the surface behind it (no flicker).
# Beach filler: CanopyTent, FoldingTable, FoldingChair, Speaker, LightPole (LightPole_Lamp = the four lenses, where
#   the game adds its light), Generator, RopePost (its rope runs +X to the next post: posts go every ROPE_SPACING =
#   6.0 studs along X, each post has a ring on both sides), StorageBin, Trailer, UtilityCart, BoardwalkPlank (8 x 4,
#   tiles along Y; nothing reaches the tile's edges, so tiled copies never overlap), PortableRestroom, FirstAidTent,
#   CoolerStation, TrashBin, RecycleBin.
#
# 1 unit = 1 stud; each item stands on z = 0 with its front toward -Y; "<Item>_<Piece>", ONE material each; the game
# paints them (StarterGymConfig.PropColourways: COLOURWAYS below, the first colourway is what this file shows; the
# names are StarterGymConfig.PropPaints).
#
#   blender -b --python art/scripts/build_strongman_beach_01.py -- <out.blend> <out.glb> <preview_dir_or.png> [colourways.lua]
# (add --gpu-backend opengl before --python if the preview renders crash in Vulkan; set SB_TILE_DIR to keep the
#  single preview tiles out of the preview folder, only the contact sheets belong there)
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

B = H.Builder("StrongmanBeach_01")
BRAND = H.BRAND
PI = math.pi
ROPE_SPACING = 6.0

# StarterGymConfig.PropPaints (sRGB 0-255) used here, and which read as metal or light in the preview.
PAINT = {
    "Black": (22, 22, 24), "Charcoal": (46, 48, 54), "Red": (200, 30, 38), "White": (236, 236, 232),
    "LightGrey": (176, 180, 186), "Blue": (30, 92, 205), "Navy": (30, 48, 98), "Yellow": (242, 190, 30),
    "Mustard": (214, 160, 38), "Green": (95, 222, 60), "Forest": (34, 98, 62), "Sage": (140, 164, 134),
    "Mint": (172, 218, 196), "Teal": (0, 138, 140), "Purple": (128, 52, 190), "Lavender": (184, 170, 222),
    "Orange": (245, 130, 30), "Terracotta": (196, 98, 62), "Pink": (240, 125, 172), "Cream": (236, 224, 196),
    "Kraft": (184, 142, 98), "Oak": (198, 152, 102), "Chocolate": (94, 52, 32), "Silver": (190, 192, 198),
    "Brass": (200, 160, 82), "Bronze": (176, 110, 60), "Coral": (238, 112, 92), "Lime": (170, 214, 60),
    "Sky": (120, 178, 224), "Slate": (78, 82, 88), "Granite": (150, 150, 146), "Concrete": (120, 122, 128),
    "SuiteDark": (20, 22, 30), "GlowWhite": (255, 250, 240), "WarmGlow": (255, 205, 150), "RedGlow": (230, 40, 40),
    "KitStainless": (206, 210, 216), "KitRope": (128, 92, 52), "KitBurlap": (184, 144, 92), "CwGold": (255, 204, 72),
    "CcTimber": (178, 120, 74), "WcMaple": (214, 172, 120), "WaterBlue": (150, 200, 235), "MatGrey": (128, 130, 136),
}
METAL = {"Silver", "Brass", "Bronze", "KitStainless", "CwGold"}
GLOW = {"GlowWhite", "WarmGlow", "RedGlow"}


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


MAT = {}


def mat_of(paint):
    if paint not in MAT:
        rgb = tuple(linear(c) for c in PAINT[paint])
        MAT[paint] = H.material("SB_" + paint, rgb, 1.0 if paint in METAL else 0.0, 0.35 if paint in METAL else 0.6,
                                emission=rgb if paint in GLOW else None)
    return MAT[paint]


COLOURWAYS = {}
objects = []


def part(item, piece, build, smooth=True):
    ob = B.piece(f"{item}_{piece}", mat_of(COLOURWAYS[item][0][piece]), build, smooth)
    objects.append(ob)
    return ob


def text_part(item, lines, piece="Text"):
    """<Item>_Text: lines = [(words, size, place)]."""
    def build(bm):
        for words, size, place in lines:
            B.add_text(bm, words, size, 0.015, place)
    return part(item, piece, build, smooth=False)


# ------------------------------------------------------------------------------------------------ shape helpers
V = Vector


def rbox(bm, low, high, bevel=0.06, segments=1):
    low, high = V(map(min, low, high)), V(map(max, low, high))
    H.rounded_box(bm, (low + high) / 2, high - low, bevel, segments)


span = H.span


def tube(bm, p0, p1, r, seg=8):
    """A capped cylinder from p0 to p1."""
    p0, p1 = V(p0), V(p1)
    d = p1 - p0
    rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=seg, radius1=r, radius2=r, depth=d.length,
                          matrix=Matrix.Translation((p0 + p1) / 2) @ rot)


def merged(bm, build, matrix):
    """Runs build(tmp) and merges it into bm, moved by `matrix`."""
    tmp = bmesh.new()
    build(tmp)
    bmesh.ops.transform(tmp, matrix=matrix, verts=tmp.verts[:])
    H._merge(bm, tmp)


AXIS_ROT = {"Z": Matrix.Identity(4), "X": Matrix.Rotation(PI / 2, 4, "Y"), "Y": Matrix.Rotation(-PI / 2, 4, "X")}


def lathe(bm, outline, seg, centre=(0, 0, 0), axis="Z"):
    """H.lathe_z turned so its axis runs along `axis` (outline z runs along +axis)."""
    merged(bm, lambda t: H.lathe_z(t, outline, seg), Matrix.Translation(centre) @ AXIS_ROT[axis])


def hull(bm, pts, matrix=None):
    """The convex hull of the points: tapered boxes, wedges, gabled shells."""
    tmp = bmesh.new()
    verts = [tmp.verts.new(V(p)) for p in pts]
    res = bmesh.ops.convex_hull(tmp, input=verts)
    junk = [g for g in res["geom_interior"] + res["geom_unused"] if isinstance(g, bmesh.types.BMVert)]
    if junk:
        bmesh.ops.delete(tmp, geom=junk, context="VERTS")
    bmesh.ops.dissolve_limit(tmp, angle_limit=math.radians(0.5), verts=tmp.verts[:], edges=tmp.edges[:])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    if matrix is not None:
        bmesh.ops.transform(tmp, matrix=matrix, verts=tmp.verts[:])
    H._merge(bm, tmp)


def prism(bm, pts, a0, a1, axis="Y", matrix=None):
    """A solid from a flat outline [(u, z)] pushed along `axis` from a0 to a1 (axis Y: u is x; axis X: u is y)."""
    tmp = bmesh.new()

    def at(u, z, a):
        return V((u, a, z)) if axis == "Y" else V((a, u, z))
    face = tmp.faces.new([tmp.verts.new(at(u, z, a0)) for u, z in pts])
    ext = bmesh.ops.extrude_face_region(tmp, geom=[face])
    moved = [g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)]
    bmesh.ops.translate(tmp, verts=moved, vec=(0, a1 - a0, 0) if axis == "Y" else (a1 - a0, 0, 0))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    if matrix is not None:
        bmesh.ops.transform(tmp, matrix=matrix, verts=tmp.verts[:])
    H._merge(bm, tmp)


def sweep(bm, pts, radius, sides=6, closed=False, phase=0.0):
    """A tube along the points (rope, poles, straps). radius = r or (r across the path's normal, r across its side);
    the first normal is world up (or X for a path that starts vertical) and is carried along the path."""
    rn, rb = (radius, radius) if isinstance(radius, (int, float)) else radius
    pts = [V(p) for p in pts]
    n = len(pts)
    tmp = bmesh.new()
    rings, normal = [], None
    for i, p in enumerate(pts):
        if closed:
            t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        else:
            t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = normal if normal is not None else (V((0, 0, 1)) if abs(t.z) < 0.9 else V((1, 0, 0)))
        normal = (ref - t * ref.dot(t)).normalized()
        side = t.cross(normal)
        rings.append([tmp.verts.new(p + rn * math.cos(phase + 2 * PI * k / sides) * normal
                                    + rb * math.sin(phase + 2 * PI * k / sides) * side) for k in range(sides)])
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            tmp.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if not closed:
        tmp.faces.new(rings[0][::-1])
        tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def ring_arc(bm, r0, r1, z0, z1, a0, a1, steps):
    """A slice of a thick ring round Z (r0..r1, z0..z1) from angle a0 to a1."""
    tmp = bmesh.new()
    rows = []
    for k in range(steps + 1):
        a = a0 + (a1 - a0) * k / steps
        c, s = math.cos(a), math.sin(a)
        rows.append([tmp.verts.new((r * c, r * s, z)) for r, z in ((r0, z0), (r1, z0), (r1, z1), (r0, z1))])
    for k in range(steps):
        a, b = rows[k], rows[k + 1]
        for i in range(4):
            tmp.faces.new((a[i], a[(i + 1) % 4], b[(i + 1) % 4], b[i]))
    tmp.faces.new(rows[0])
    tmp.faces.new(rows[-1][::-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def tyre(bm, centre, r, w, axis="X", seg=16):
    """A wheel's tyre (a ring with rounded shoulders, hole 0.62 r) round `axis`."""
    lathe(bm, [(r * 0.62, -w / 2), (r * 0.86, -w / 2), (r, -w * 0.28), (r, w * 0.28), (r * 0.86, w / 2),
               (r * 0.62, w / 2)], seg, centre, axis)


def hub(bm, centre, r, w, axis="X", seg=12):
    """The wheel's rim inside tyre(): a little wider than the hole, its faces 0.1 w inside the tyre's sides."""
    H.cylinder(bm, centre, r * 0.64, w * 0.8, axis, seg)


def screen_y(bm, x0, x1, z0, z1, y_face):
    """A screen on a face looking toward -Y at y_face: 0.01 into it, its face 0.06 proud."""
    span(bm, (x0, y_face + 0.01, z0), (x1, y_face - 0.06, z1))


def on_neg_y(x, y, z):
    """Text on a face looking toward -Y at y (starts 0.005 inside it)."""
    return lambda tx, up, d: V((x + tx, y + 0.005 - d, z + up))


def on_neg_x(x, y, z):
    """Text on a face looking toward -X at x."""
    return lambda tx, up, d: V((x + 0.005 - d, y - tx, z + up))


def up_neg_y(x, y, z):
    """Text reading upward (bottom to top) on a face looking toward -Y."""
    return lambda tx, up, d: V((x - up, y + 0.005 - d, z + tx))


def folding_legs(bm, hx, hy, top):
    """A folding table's legs: a U frame at each end (feet bar on the ground), a rail under the top, a brace."""
    for sx in (-1, 1):
        x = sx * hx
        for sy in (-1, 1):
            tube(bm, (x, sy * hy, 0.06), (x, sy * hy, top + 0.02), 0.06, 8)
        tube(bm, (x, -hy - 0.06, 0.06), (x, hy + 0.06, 0.06), 0.06, 8)
        tube(bm, (x, -hy, top - 0.08), (x, hy, top - 0.08), 0.05, 8)
        tube(bm, (x, 0, top - 0.1), (sx * (hx - 1.1), 0, top - 0.035), 0.04, 6)


# =============================================================================================== IMPLEMENTS
# ------------------------------------------------------------------------------------------------ AxleBar
AX_Z = 0.2
COLOURWAYS["AxleBar"] = [
    {"Shaft": "Silver", "Collars": "Black", "Sleeves": "Silver", "Caps": "Black"},
    {"Shaft": "Charcoal", "Collars": "Orange", "Sleeves": "Silver", "Caps": "Orange"},
    {"Shaft": "Silver", "Collars": "Teal", "Sleeves": "Silver", "Caps": "Teal"},
]
part("AxleBar", "Shaft", lambda bm: H.cylinder(bm, (0, 0, AX_Z), 0.11, 6.0, "X", 16))
part("AxleBar", "Collars", lambda bm: [H.cylinder(bm, (s * 3.02, 0, AX_Z), 0.2, 0.14, "X", 16) for s in (-1, 1)])
part("AxleBar", "Sleeves", lambda bm: [H.cylinder(bm, (s * 3.92, 0, AX_Z), 0.118, 1.7, "X", 16) for s in (-1, 1)])
part("AxleBar", "Caps", lambda bm: [H.cylinder(bm, (s * 4.79, 0, AX_Z), 0.14, 0.08, "X", 16) for s in (-1, 1)])

# ------------------------------------------------------------------------------------------------ AxlePlate
PL_Z = 1.0
COLOURWAYS["AxlePlate"] = [
    {"Rubber": "Black", "Hub": "Silver", "Text": "White"},
    {"Rubber": "Blue", "Hub": "Silver", "Text": "White"},
    {"Rubber": "Yellow", "Hub": "Silver", "Text": "Black"},
    {"Rubber": "Green", "Hub": "Silver", "Text": "Black"},
    {"Rubber": "Red", "Hub": "Silver", "Text": "White"},
]
part("AxlePlate", "Rubber", lambda bm: lathe(bm, [
    (0.30, -0.14), (0.84, -0.14), (0.9, -0.18), (0.985, -0.17), (1.0, -0.12), (1.0, 0.12), (0.985, 0.17),
    (0.9, 0.18), (0.84, 0.14), (0.30, 0.14)], 28, (0, 0, PL_Z), "X"))
part("AxlePlate", "Hub", lambda bm: lathe(bm, [(0.125, -0.2), (0.34, -0.2), (0.34, 0.2), (0.125, 0.2)], 16,
                                          (0, 0, PL_Z), "X"))
text_part("AxlePlate", [(BRAND, 0.18, on_neg_x(-0.14, 0, PL_Z + 0.57))])

# ------------------------------------------------------------------------------------------------ Keg
COLOURWAYS["Keg"] = [
    {"Body": "KitStainless", "Chimes": "KitStainless", "Valve": "Charcoal", "Band": "Teal", "Text": "White"},
    {"Body": "KitStainless", "Chimes": "KitStainless", "Valve": "Charcoal", "Band": "Orange", "Text": "Black"},
    {"Body": "KitStainless", "Chimes": "KitStainless", "Valve": "Charcoal", "Band": "Purple", "Text": "White"},
    {"Body": "Slate", "Chimes": "KitStainless", "Valve": "Black", "Band": "Yellow", "Text": "Black"},
]
part("Keg", "Body", lambda bm: lathe(bm, [
    (0, 0.1), (0.72, 0.1), (0.8, 0.18), (0.84, 0.4), (0.84, 0.66), (0.875, 0.72), (0.84, 0.78), (0.85, 1.3),
    (0.84, 1.82), (0.875, 1.88), (0.84, 1.94), (0.84, 2.2), (0.8, 2.4), (0.72, 2.46), (0, 2.46)], 24))


def keg_chimes(bm):
    lathe(bm, [(0.76, 0.0), (0.83, 0.0), (0.83, 0.3), (0.76, 0.3)], 24)  # the foot ring
    lathe(bm, [(0.74, 2.3), (0.81, 2.3), (0.81, 2.52), (0.74, 2.52)], 24)  # the top ring, with handle openings
    for a0 in (math.radians(25), math.radians(205)):
        ring_arc(bm, 0.75, 0.80, 2.5, 2.62, a0, a0 + math.radians(130), 10)
    lathe(bm, [(0.74, 2.6), (0.81, 2.6), (0.81, 2.74), (0.74, 2.74)], 24)


part("Keg", "Chimes", keg_chimes)
part("Keg", "Valve", lambda bm: [H.cylinder(bm, (0, 0, 2.53), 0.17, 0.16, "Z", 12),
                                 H.cylinder(bm, (0, 0, 2.64), 0.08, 0.1, "Z", 10)])
part("Keg", "Band", lambda bm: lathe(bm, [(0.83, 1.05), (0.885, 1.05), (0.885, 1.55), (0.83, 1.55)], 24))
text_part("Keg", [(BRAND, 0.28, H.on_cylinder((0, 0, 0), 0.875, 1.3))])


# ------------------------------------------------------------------------------------------------ Sandbags
def sandbag(item, length, radius, squash, seg, handle):
    lie = Matrix.Translation((0, 0, radius * squash)) @ Matrix.Diagonal((1, 1, squash, 1)) @ Matrix.Rotation(PI / 2, 4, "Y")
    end = radius * 0.38
    part(item, "Body", lambda bm: merged(bm, lambda t: H.lathe_z(t, [
        (0, -length / 2), (radius * 0.75, -length / 2 + 0.02), (radius, -length / 2 + end), (radius, length / 2 - end),
        (radius * 0.75, length / 2 - 0.02), (0, length / 2)], seg), lie))

    def straps(bm):
        if handle:  # a carry handle sewn on the top (a band round the middle crossed the CENTRAL text: removed)
            H.torus(bm, (0, 0, 2 * radius * squash - 0.05), 0.3, 0.05, "XZ", 12, 6, arc=PI)
        else:  # two stitched seams near the ends
            for x in (-length / 2 + end + 0.15, length / 2 - end - 0.15):
                merged(bm, lambda t: H.torus(t, (0, 0, 0), radius, 0.04, "XY", seg, 6), lie @ Matrix.Translation((0, 0, x)))
    part(item, "Strap" if handle else "Seam", straps)

    def on_bag(x, up, d):
        front = radius * math.sqrt(max(0.0, 1 - (up / (radius * squash)) ** 2)) * math.cos(PI / seg)
        return V((x, -(front - 0.004 + d), radius * squash + up))
    text_part(item, [(BRAND, radius * 0.5, on_bag)])


COLOURWAYS["SandbagSmall"] = [
    {"Body": "KitBurlap", "Strap": "Black", "Text": "Black"},
    {"Body": "Forest", "Strap": "Black", "Text": "White"},
    {"Body": "Coral", "Strap": "Charcoal", "Text": "White"},
    {"Body": "Sky", "Strap": "Navy", "Text": "Navy"},
]
COLOURWAYS["SandbagLarge"] = [
    {"Body": "Terracotta", "Seam": "Chocolate", "Text": "White"},
    {"Body": "KitBurlap", "Seam": "Chocolate", "Text": "Black"},
    {"Body": "Navy", "Seam": "Black", "Text": "Yellow"},
    {"Body": "Sage", "Seam": "Charcoal", "Text": "Black"},
]
sandbag("SandbagSmall", 1.9, 0.55, 0.85, 20, True)
sandbag("SandbagLarge", 3.6, 1.05, 0.72, 20, False)

# ------------------------------------------------------------------------------------------------ BigTyre
BT_IN, BT_OUT, BT_H = 2.2, 4.5, 3.4
COLOURWAYS["BigTyre"] = [{"Rubber": "Black", "Text": "Yellow"}, {"Rubber": "Black", "Text": "White"},
                         {"Rubber": "Charcoal", "Text": "Orange"}]


def big_tyre(bm):
    lathe(bm, [(BT_IN + 0.12, 0.25), (3.0, 0.0), (4.1, 0.06), (BT_OUT, 0.6), (BT_OUT + 0.05, BT_H / 2),
               (BT_OUT, BT_H - 0.6), (4.1, BT_H - 0.06), (3.0, BT_H), (BT_IN + 0.12, BT_H - 0.25), (BT_IN, BT_H / 2)], 48)
    lugs = 24  # block tread: two staggered rows of square blocks
    for row, z in ((0, BT_H / 2 - 0.55), (1, BT_H / 2 + 0.55)):
        for k in range(lugs):
            a = 2 * PI * (k + 0.5 * row) / lugs
            H.box(bm, V((math.cos(a) * (BT_OUT + 0.06), math.sin(a) * (BT_OUT + 0.06), z)), (0.3, 0.7, 0.85),
                  Matrix.Rotation(a, 4, "Z"))


part("BigTyre", "Rubber", big_tyre)


def on_tyre_top(x, up, d, radius=3.4, z=BT_H - 0.035):
    a = -PI / 2 + x / radius
    r = radius - up
    return V((r * math.cos(a), r * math.sin(a), z + d))


text_part("BigTyre", [(BRAND, 0.6, on_tyre_top)])

# ------------------------------------------------------------------------------------------------ Sled
COLOURWAYS["Sled"] = [
    {"Base": "Charcoal", "Post": "Orange", "Grip": "Black", "Horn": "Silver", "Ring": "Silver"},
    {"Base": "Black", "Post": "Yellow", "Grip": "Black", "Horn": "Silver", "Ring": "Silver"},
    {"Base": "Navy", "Post": "LightGrey", "Grip": "Black", "Horn": "Silver", "Ring": "Silver"},
]


def sled_base(bm):
    runner = [(2.0, 0.0), (-1.3, 0.0), (-1.75, 0.25), (-2.0, 0.65), (-1.82, 0.7), (-1.58, 0.33), (-1.25, 0.2), (2.0, 0.2)]
    for sx in (-1, 1):
        prism(bm, runner, sx * 1.15, sx * 1.4, "X")
    span(bm, (-1.35, -1.2, 0.18), (1.35, 2.0, 0.3))  # the deck


part("Sled", "Base", sled_base, smooth=False)
part("Sled", "Post", lambda bm: [span(bm, (sx * 1.0 - 0.11, 1.4, 0.25), (sx * 1.0 + 0.11, 1.62, 4.2)) for sx in (-1, 1)],
     smooth=False)
part("Sled", "Grip", lambda bm: [H.cylinder(bm, (0, 1.51, z), 0.1, 2.5, "X", 12) for z in (2.4, 4.0)])
part("Sled", "Horn", lambda bm: [H.cylinder(bm, (0, 0.2, 0.975), 0.14, 1.45, "Z", 12),
                                 H.cylinder(bm, (0, 0.2, 0.325), 0.3, 0.07, "Z", 16),
                                 H.cylinder(bm, (0, 0.2, 1.7), 0.17, 0.06, "Z", 12)])
part("Sled", "Ring", lambda bm: [H.torus(bm, (0, -1.33, 0.6), 0.22, 0.05, "XZ", 16, 6),
                                 span(bm, (-0.08, -1.36, 0.28), (0.08, -1.0, 0.42))])

# ------------------------------------------------------------------------------------------------ FrameCarry
COLOURWAYS["FrameCarry"] = [{"Frame": "Black", "Handles": "Silver"}, {"Frame": "Red", "Handles": "Silver"},
                            {"Frame": "Teal", "Handles": "Black"}]


def carry_frame(bm):
    for sx in (-1, 1):
        x = sx * 1.4
        span(bm, (x - 0.125, -4.5, 0.625), (x + 0.125, 4.5, 0.875))  # the rails
        for sy in (-1, 1):
            span(bm, (x - 0.1, sy * 3.9 - 0.15, 0.0), (x + 0.1, sy * 3.9 + 0.15, 0.64))  # feet
            span(bm, (x - 0.08, sy * 0.85 - 0.08, 0.85), (x + 0.08, sy * 0.85 + 0.08, 1.3))  # handle uprights
    for sy in (-1, 1):
        span(bm, (-1.4, sy * 4.2 - 0.105, 0.645), (1.4, sy * 4.2 + 0.105, 0.855))  # cross bars, a little thinner


part("FrameCarry", "Frame", carry_frame, smooth=False)
part("FrameCarry", "Handles", lambda bm: [H.cylinder(bm, (sx * 1.4, 0, 1.3), 0.1, 2.0, "Y", 12) for sx in (-1, 1)])

# ------------------------------------------------------------------------------------------------ SilverDollarFrame
SD_Z = 2.1
COLOURWAYS["SilverDollarFrame"] = [
    {"Frame": "Navy", "Saddles": "Yellow", "Bar": "Silver", "Sleeves": "Silver", "Collars": "Black"},
    {"Frame": "Black", "Saddles": "Red", "Bar": "Silver", "Sleeves": "Silver", "Collars": "Black"},
    {"Frame": "Forest", "Saddles": "Cream", "Bar": "Silver", "Sleeves": "Silver", "Collars": "Black"},
]


def dollar_frame(bm):
    for y in (-0.5, 0.5):
        span(bm, (-3.0, y - 0.14, 0.02), (3.0, y + 0.14, 0.22))  # the floor rails
        for x in (-2.6, 2.6):
            span(bm, (x - 0.12, y - 0.12, 0.2), (x + 0.12, y + 0.12, 1.95))  # the posts
    for x in (-2.6, 2.6):
        span(bm, (x - 0.1, -0.4, 0.04), (x + 0.1, 0.4, 0.2))  # ties between the rails
    for x in (-3.0, 3.0):
        span(bm, (x - 0.15, -0.9, 0.0), (x + 0.15, 0.9, 0.1))  # end feet


def dollar_saddles(bm):
    for x in (-2.6, 2.6):
        span(bm, (x - 0.2, -0.66, 1.9), (x + 0.2, 0.66, 2.06))
        for sy in (-1, 1):
            span(bm, (x - 0.18, sy * 0.1, 2.0), (x + 0.18, sy * 0.22, 2.22))


part("SilverDollarFrame", "Frame", dollar_frame, smooth=False)
part("SilverDollarFrame", "Saddles", dollar_saddles, smooth=False)
part("SilverDollarFrame", "Bar", lambda bm: H.cylinder(bm, (0, 0, SD_Z), 0.07, 6.6, "X", 12))
part("SilverDollarFrame", "Sleeves", lambda bm: [H.cylinder(bm, (s * 4.13, 0, SD_Z), 0.12, 1.54, "X", 16) for s in (-1, 1)])
part("SilverDollarFrame", "Collars", lambda bm: [H.cylinder(bm, (s * 3.32, 0, SD_Z), 0.18, 0.12, "X", 16) for s in (-1, 1)])

# ------------------------------------------------------------------------------------------------ PullHarness
COLOURWAYS["PullHarness"] = [
    {"Belt": "Black", "Pad": "Red", "Straps": "Charcoal", "Ring": "Silver", "Rope": "KitRope"},
    {"Belt": "Navy", "Pad": "Yellow", "Straps": "Navy", "Ring": "Silver", "Rope": "KitRope"},
    {"Belt": "Black", "Pad": "Teal", "Straps": "Black", "Ring": "Silver", "Rope": "Cream"},
]
part("PullHarness", "Belt", lambda bm: sweep(bm, [(1.0 * math.cos(2 * PI * k / 32), 0.7 * math.sin(2 * PI * k / 32), 0.035)
                                                  for k in range(32)], (0.05, 0.24), 4, True, PI / 4))
part("PullHarness", "Pad", lambda bm: rbox(bm, (-0.55, 0.49, 0.01), (0.55, 0.91, 0.12), 0.04, 2))


def harness_straps(bm):
    sweep(bm, [(-0.45, -0.62, 0.08), (-0.25, -0.3, 0.05), (0, 0, 0.035), (0.25, 0.3, 0.05), (0.45, 0.62, 0.08)],
          (0.028, 0.17), 4, False, PI / 4)
    sweep(bm, [(0.45, -0.62, 0.085), (0.25, -0.3, 0.085), (0, 0, 0.085), (-0.25, 0.3, 0.085), (-0.45, 0.62, 0.085)],
          (0.028, 0.17), 4, False, PI / 4)


part("PullHarness", "Straps", harness_straps)
part("PullHarness", "Ring", lambda bm: H.torus(bm, (0, -0.93, 0.035), 0.16, 0.035, "XY", 16, 6))


def harness_rope(bm):
    cx, cy, r0, gap, turns, per = -0.55, -3.1, 0.3, 0.2, 4, 16
    pts = []
    for k in range(turns * per + 1):
        a = 2 * PI * k / per
        r = r0 + gap * a / (2 * PI)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a), 0.09))
    pts += [(0.78, -2.6, 0.09), (0.66, -1.95, 0.09), (0.25, -1.35, 0.09), (0.0, -1.1, 0.09)]
    sweep(bm, pts, 0.09, 6)


part("PullHarness", "Rope", harness_rope)

# ------------------------------------------------------------------------------------------------ DuckWalk
COLOURWAYS["DuckWalk"] = [
    {"Frame": "Charcoal", "Handle": "Black", "Horns": "Silver", "Plates": "Black"},
    {"Frame": "Orange", "Handle": "Black", "Horns": "Silver", "Plates": "Charcoal"},
    {"Frame": "Purple", "Handle": "Black", "Horns": "Silver", "Plates": "Black"},
]
part("DuckWalk", "Frame", lambda bm: [span(bm, (-1.15, -0.14, 0.86), (1.15, 0.14, 1.14)),
                                      span(bm, (-0.12, -0.12, 1.1), (0.12, 0.12, 3.45))], smooth=False)
part("DuckWalk", "Handle", lambda bm: H.cylinder(bm, (0, 0, 3.5), 0.1, 1.9, "X", 12))
part("DuckWalk", "Horns", lambda bm: [[H.cylinder(bm, (s * 1.675, 0, 1.0), 0.11, 1.15, "X", 12),
                                       H.cylinder(bm, (s * 1.21, 0, 1.0), 0.2, 0.1, "X", 16)] for s in (-1, 1)])
part("DuckWalk", "Plates", lambda bm: [lathe(bm, [
    (0.105, -0.15), (0.85, -0.15), (0.95, -0.12), (1.0, -0.08), (1.0, 0.08), (0.95, 0.12), (0.85, 0.15), (0.105, 0.15)],
    24, (s * 1.45, 0, 1.0), "X") for s in (-1, 1)])

# ------------------------------------------------------------------------------------------------ LoadingPlatform
COLOURWAYS["LoadingPlatform"] = [
    {"Base": "Navy", "Top": "Charcoal", "Fascia": "Yellow", "Text": "Navy", "Bumpers": "Black"},
    {"Base": "Oak", "Top": "Black", "Fascia": "Teal", "Text": "White", "Bumpers": "Black"},
    {"Base": "Charcoal", "Top": "MatGrey", "Fascia": "Orange", "Text": "Black", "Bumpers": "Black"},
]
part("LoadingPlatform", "Base", lambda bm: rbox(bm, (-3.5, -2.25, 0.0), (3.5, 2.25, 1.15), 0.08, 2))
part("LoadingPlatform", "Top", lambda bm: rbox(bm, (-3.4, -2.15, 1.1), (3.4, 2.15, 1.2), 0.03))
part("LoadingPlatform", "Fascia", lambda bm: span(bm, (-3.1, -2.24, 0.2), (3.1, -2.31, 0.95)), smooth=False)
text_part("LoadingPlatform", [(BRAND, 0.42, on_neg_y(0, -2.31, 0.575))])
part("LoadingPlatform", "Bumpers", lambda bm: [H.cylinder(bm, (sx * 3.45, sy * 2.2, 0.575), 0.16, 1.11, "Z", 12)
                                               for sx in (-1, 1) for sy in (-1, 1)])

# =============================================================================================== COMPETITION
# ------------------------------------------------------------------------------------------------ Barrier
COLOURWAYS["Barrier"] = [
    {"Frame": "Silver", "Bars": "Silver", "Feet": "Charcoal", "Panel": "Navy", "Text": "Yellow"},
    {"Frame": "Silver", "Bars": "Silver", "Feet": "Charcoal", "Panel": "Yellow", "Text": "Navy"},
    {"Frame": "White", "Bars": "White", "Feet": "Charcoal", "Panel": "Teal", "Text": "White"},
    {"Frame": "Orange", "Bars": "Orange", "Feet": "Black", "Panel": "Charcoal", "Text": "Orange"},
]


def barrier_frame(bm):
    for z in (0.55, 3.4):
        tube(bm, (-3.9, 0, z), (3.9, 0, z), 0.07, 8)
    for x in (-3.9, 3.9):
        tube(bm, (x, 0, 0.06), (x, 0, 3.47), 0.07, 8)


part("Barrier", "Frame", barrier_frame)
part("Barrier", "Bars", lambda bm: [tube(bm, (-3.3 + 0.55 * k, 0, 0.55), (-3.3 + 0.55 * k, 0, 3.4), 0.035, 6)
                                    for k in range(13)])
part("Barrier", "Feet", lambda bm: [span(bm, (x - 0.06, -0.9, 0.0), (x + 0.06, 0.9, 0.08)) for x in (-3.9, 3.9)],
     smooth=False)
part("Barrier", "Panel", lambda bm: span(bm, (-3.6, -0.03, 1.0), (3.6, -0.06, 2.6)), smooth=False)
text_part("Barrier", [(BRAND, 0.75, on_neg_y(0, -0.06, 1.8))])

# ------------------------------------------------------------------------------------------------ Cone
COLOURWAYS["Cone"] = [{"Base": "Black", "Body": "Orange", "Band": "White"},
                      {"Base": "Black", "Body": "Yellow", "Band": "Black"},
                      {"Base": "Charcoal", "Body": "Lime", "Band": "White"}]
part("Cone", "Base", lambda bm: rbox(bm, (-0.75, -0.75, 0.0), (0.75, 0.75, 0.12), 0.15, 2))
part("Cone", "Body", lambda bm: lathe(bm, [(0, 0.08), (0.6, 0.08), (0.12, 2.2), (0.08, 2.24), (0, 2.24)], 16))
part("Cone", "Band", lambda bm: lathe(bm, [(0.33, 1.15), (0.385, 1.15), (0.305, 1.5), (0.25, 1.5)], 16))

# ------------------------------------------------------------------------------------------------ LaneMarker
COLOURWAYS["LaneMarker"] = [{"Strip": "Charcoal", "Dashes": "Yellow"}, {"Strip": "White", "Dashes": "Blue"},
                            {"Strip": "Navy", "Dashes": "White"}]
part("LaneMarker", "Strip", lambda bm: prism(bm, [(-0.3, 0.0), (0.3, 0.0), (0.24, 0.06), (-0.24, 0.06)], -3.98, 3.98),
     smooth=False)
part("LaneMarker", "Dashes", lambda bm: [prism(bm, [(-0.1, 0.04), (0.1, 0.04), (0.08, 0.11), (-0.08, 0.11)], c - 0.6, c + 0.6)
                                         for c in (-3.0, -1.0, 1.0, 3.0)], smooth=False)

# ------------------------------------------------------------------------------------------------ DistanceMarker
DM_A, DM_L, DM_T, DM_W = math.radians(13), 2.6, 0.08, 1.8
DM_FRONT = Matrix.Translation((0, -0.6 + DM_L / 2 * math.sin(DM_A), DM_L / 2 * math.cos(DM_A))) @ Matrix.Rotation(-DM_A, 4, "X")
DM_BACK = Matrix.Translation((0, 0.6 - DM_L / 2 * math.sin(DM_A), DM_L / 2 * math.cos(DM_A))) @ Matrix.Rotation(DM_A, 4, "X")
COLOURWAYS["DistanceMarker"] = [{"Boards": "White", "Hinge": "Charcoal", "Screen": "SuiteDark"},
                                {"Boards": "Yellow", "Hinge": "Black", "Screen": "SuiteDark"},
                                {"Boards": "Orange", "Hinge": "Black", "Screen": "SuiteDark"}]
part("DistanceMarker", "Boards", lambda bm: [merged(bm, lambda t: rbox(t, (-DM_W / 2, -DM_T / 2, -DM_L / 2),
                                                                       (DM_W / 2, DM_T / 2, DM_L / 2), 0.03), m)
                                             for m in (DM_FRONT, DM_BACK)])
part("DistanceMarker", "Hinge", lambda bm: H.cylinder(bm, (0, 0, 2.5), 0.09, 1.9, "X", 10))
part("DistanceMarker", "Screen", lambda bm: merged(bm, lambda t: span(t, (-0.75, -DM_T / 2 + 0.01, -0.35),
                                                                      (0.75, -DM_T / 2 - 0.06, 0.95)), DM_FRONT),
     smooth=False)

# ------------------------------------------------------------------------------------------------ StartFinishSign
COLOURWAYS["StartFinishSign"] = [
    {"Posts": "Silver", "Bases": "Orange", "Banner": "Navy", "Screen": "SuiteDark"},
    {"Posts": "White", "Bases": "Blue", "Banner": "Yellow", "Screen": "SuiteDark"},
    {"Posts": "Charcoal", "Bases": "Teal", "Banner": "White", "Screen": "SuiteDark"},
]
part("StartFinishSign", "Posts", lambda bm: [[H.cylinder(bm, (x, 0, 4.75), 0.18, 8.9, "Z", 12),
                                              H.sphere(bm, (x, 0, 9.2), 0.24, (1, 1, 1), 12, 6)] for x in (-6, 6)])
part("StartFinishSign", "Bases", lambda bm: [rbox(bm, (x - 0.8, -0.8, 0.0), (x + 0.8, 0.8, 0.5), 0.1, 2) for x in (-6, 6)])
part("StartFinishSign", "Banner", lambda bm: rbox(bm, (-5.88, -0.06, 6.4), (5.88, 0.06, 8.8), 0.04))
part("StartFinishSign", "Screen", lambda bm: screen_y(bm, -5.5, 5.5, 6.6, 8.6, -0.06), smooth=False)

# ------------------------------------------------------------------------------------------------ JudgeStand
COLOURWAYS["JudgeStand"] = [
    {"Deck": "Oak", "Frame": "Charcoal", "Steps": "Oak", "Rail": "Silver", "Skirt": "Teal", "Chair": "Black"},
    {"Deck": "Charcoal", "Frame": "White", "Steps": "Charcoal", "Rail": "Silver", "Skirt": "Navy", "Chair": "Red"},
    {"Deck": "WcMaple", "Frame": "Navy", "Steps": "WcMaple", "Rail": "Silver", "Skirt": "Yellow", "Chair": "Navy"},
]
part("JudgeStand", "Deck", lambda bm: rbox(bm, (-1.7, -1.7, 2.6), (1.7, 1.7, 2.8), 0.04))


def judge_frame(bm):
    c = [(-1.5, -1.5), (1.5, -1.5), (1.5, 1.5), (-1.5, 1.5)]
    for x, y in c:
        span(bm, (x - 0.1, y - 0.1, 0.0), (x + 0.1, y + 0.1, 2.62))
    for i in range(4):
        (x0, y0), (x1, y1) = c[i], c[(i + 1) % 4]
        tube(bm, (x0, y0, 0.3), (x1, y1, 2.3), 0.05, 6)
    for sx in (-1, 1):  # the stair's stringers
        tube(bm, (sx * 0.79, 1.65, 2.62), (sx * 0.79, 3.75, 0.05), 0.07, 8)


part("JudgeStand", "Frame", judge_frame, smooth=False)
part("JudgeStand", "Steps", lambda bm: [rbox(bm, (-0.78, y0, z - 0.1), (0.78, y0 + 0.6, z), 0.02)
                                        for y0, z in ((1.7, 1.95), (2.3, 1.3), (2.9, 0.65))])


def judge_rail(bm):
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(bm, (sx * 1.62, sy * 1.62, 2.78), (sx * 1.62, sy * 1.62, 4.22), 0.05, 8)
    for z in (3.5, 4.2):
        for sx in (-1, 1):
            tube(bm, (sx * 1.62, -1.62, z), (sx * 1.62, 1.62, z), 0.045, 8)
        tube(bm, (-1.62, -1.62, z), (1.62, -1.62, z), 0.045, 8)
    for sx in (-1, 1):  # the chair's legs
        tube(bm, (sx * 0.5, 0.05, 2.78), (sx * 0.5, 0.05, 4.12), 0.04, 6)
        tube(bm, (sx * 0.5, 0.95, 2.78), (sx * 0.5, 0.98, 5.35), 0.04, 6)


part("JudgeStand", "Rail", judge_rail)
part("JudgeStand", "Skirt", lambda bm: span(bm, (-1.65, -1.59, 1.6), (1.65, -1.65, 2.62)), smooth=False)
part("JudgeStand", "Chair", lambda bm: [rbox(bm, (-0.55, 0.0, 4.1), (0.55, 1.0, 4.22), 0.04),
                                        rbox(bm, (-0.55, 0.95, 4.5), (0.55, 1.05, 5.4), 0.04)])

# ------------------------------------------------------------------------------------------------ Scoreboard
COLOURWAYS["Scoreboard"] = [
    {"Posts": "Charcoal", "Cabinet": "Navy", "Screen": "SuiteDark", "Cap": "Yellow", "Text": "Navy"},
    {"Posts": "Silver", "Cabinet": "Black", "Screen": "SuiteDark", "Cap": "Teal", "Text": "White"},
    {"Posts": "White", "Cabinet": "Charcoal", "Screen": "SuiteDark", "Cap": "Orange", "Text": "Black"},
]
part("Scoreboard", "Posts", lambda bm: [[span(bm, (x - 0.2, -0.2, 0.1), (x + 0.2, 0.2, 9.0)),
                                         rbox(bm, (x - 0.5, -0.6, 0.0), (x + 0.5, 0.6, 0.3), 0.05)] for x in (-4.6, 4.6)])
part("Scoreboard", "Cabinet", lambda bm: rbox(bm, (-4.45, -0.4, 3.6), (4.45, 0.4, 8.6), 0.08))
part("Scoreboard", "Screen", lambda bm: screen_y(bm, -4.1, 4.1, 3.9, 8.3, -0.4), smooth=False)
part("Scoreboard", "Cap", lambda bm: rbox(bm, (-4.95, -0.5, 8.55), (4.95, 0.5, 9.1), 0.06))
text_part("Scoreboard", [(BRAND, 0.42, on_neg_y(0, -0.5, 8.83))])

# ------------------------------------------------------------------------------------------------ EventBoard
EB_A = math.atan(0.9 / 5.38)
EB_O = V((0, -0.55, 0))
EB_U = V((0, math.sin(EB_A), math.cos(EB_A)))
EB_M = Matrix.Translation(EB_O) @ Matrix.Rotation(-EB_A, 4, "X")
COLOURWAYS["EventBoard"] = [{"Legs": "Oak", "Board": "White", "Ledge": "Oak", "Screen": "SuiteDark"},
                            {"Legs": "Black", "Board": "Yellow", "Ledge": "Black", "Screen": "SuiteDark"},
                            {"Legs": "Chocolate", "Board": "Cream", "Ledge": "Chocolate", "Screen": "SuiteDark"}]


def easel_legs(bm):
    for sx in (-1, 1):
        tube(bm, EB_O + V((sx * 1.5, 0, 0.03)), EB_O + V((sx * 1.2, 0, 0)) + 5.45 * EB_U, 0.07, 8)
    tube(bm, (0, 1.5, 0.03), EB_O + 5.2 * EB_U, 0.07, 8)
    tube(bm, EB_O + V((-1.25, 0, 0)) + 5.3 * EB_U, EB_O + V((1.25, 0, 0)) + 5.3 * EB_U, 0.07, 8)


part("EventBoard", "Legs", easel_legs)
part("EventBoard", "Board", lambda bm: merged(bm, lambda t: rbox(t, (-1.8, -0.17, 1.1), (1.8, -0.05, 5.5), 0.04), EB_M))
part("EventBoard", "Ledge", lambda bm: merged(bm, lambda t: rbox(t, (-1.95, -0.45, 0.98), (1.95, -0.05, 1.12), 0.03), EB_M))
part("EventBoard", "Screen", lambda bm: merged(bm, lambda t: span(t, (-1.6, -0.16, 1.35), (1.6, -0.23, 5.25)), EB_M),
     smooth=False)

# ------------------------------------------------------------------------------------------------ TimerDisplay
COLOURWAYS["TimerDisplay"] = [{"Base": "Black", "Stand": "Silver", "Box": "Navy", "Screen": "SuiteDark"},
                              {"Base": "Charcoal", "Stand": "Silver", "Box": "Black", "Screen": "SuiteDark"},
                              {"Base": "Charcoal", "Stand": "Black", "Box": "Orange", "Screen": "SuiteDark"}]
part("TimerDisplay", "Base", lambda bm: lathe(bm, [(0, 0), (1.0, 0), (1.0, 0.08), (0.8, 0.2), (0, 0.2)], 20))
part("TimerDisplay", "Stand", lambda bm: [H.cylinder(bm, (0, 0, 2.7), 0.1, 5.1, "Z", 12),
                                          span(bm, (-0.25, -0.25, 4.7), (0.25, 0.25, 5.05))])
part("TimerDisplay", "Box", lambda bm: rbox(bm, (-2.1, -0.5, 5.0), (2.1, 0.5, 6.6), 0.1, 2))
part("TimerDisplay", "Screen", lambda bm: screen_y(bm, -1.85, 1.85, 5.2, 6.4, -0.5), smooth=False)

# ------------------------------------------------------------------------------------------------ MegaphoneTable
COLOURWAYS["MegaphoneTable"] = [{"Top": "White", "Legs": "Charcoal", "Horn": "White", "Handle": "Red"},
                                {"Top": "Charcoal", "Legs": "Silver", "Horn": "Yellow", "Handle": "Black"},
                                {"Top": "Sky", "Legs": "Charcoal", "Horn": "White", "Handle": "Navy"}]
part("MegaphoneTable", "Top", lambda bm: rbox(bm, (-2.5, -1.2, 2.5), (2.5, 1.2, 2.65), 0.05))
part("MegaphoneTable", "Legs", lambda bm: folding_legs(bm, 2.1, 0.95, 2.5))
part("MegaphoneTable", "Horn", lambda bm: lathe(bm, [(0, 0.1), (0.48, 0.02), (0.56, 0.0), (0.57, 0.07), (0.2, 1.2),
                                                     (0.19, 1.3), (0, 1.3)], 16, (-1.25, 0.2, 3.21), "X"))
part("MegaphoneTable", "Handle", lambda bm: [H.cylinder(bm, (0.45, 0.2, 3.21), 0.21, 0.9, "X", 12),
                                             span(bm, (0.35, 0.08, 2.64), (0.6, 0.32, 3.05))])

# ------------------------------------------------------------------------------------------------ AwardsTable
COLOURWAYS["AwardsTable"] = [
    {"Cloth": "Navy", "Runner": "Yellow", "Bases": "Black", "TrophyGold": "CwGold", "TrophySilver": "Silver",
     "TrophyBronze": "Bronze"},
    {"Cloth": "White", "Runner": "Teal", "Bases": "Chocolate", "TrophyGold": "CwGold", "TrophySilver": "Silver",
     "TrophyBronze": "Bronze"},
    {"Cloth": "Charcoal", "Runner": "Orange", "Bases": "Black", "TrophyGold": "CwGold", "TrophySilver": "Silver",
     "TrophyBronze": "Bronze"},
]
part("AwardsTable", "Cloth", lambda bm: hull(bm, [(sx * 3.5, sy * 1.3, 2.7) for sx in (-1, 1) for sy in (-1, 1)]
                                             + [(sx * 3.6, sy * 1.4, 0.0) for sx in (-1, 1) for sy in (-1, 1)]))


def awards_runner(bm):
    span(bm, (-0.9, -1.33, 2.68), (0.9, 1.3, 2.75))

    def yface(z):
        return -1.4 + 0.1 * z / 2.7
    hull(bm, [(sx * 0.9, yface(z) + off, z) for sx in (-1, 1) for z in (1.1, 2.74) for off in (0.01, -0.05)])


part("AwardsTable", "Runner", awards_runner, smooth=False)
TROPHIES = [("TrophyGold", 0.0, 1.35, 3.23), ("TrophySilver", -2.3, 1.1, 3.08), ("TrophyBronze", 2.3, 0.95, 3.08)]
part("AwardsTable", "Bases", lambda bm: [rbox(bm, (-0.45, -0.45, 2.74), (0.45, 0.45, 3.24), 0.04)]
     + [rbox(bm, (x - 0.38, -0.38, 2.69), (x + 0.38, 0.38, 3.09), 0.04) for x in (-2.3, 2.3)])
CUP = [(0, 0), (0.3, 0), (0.3, 0.07), (0.1, 0.14), (0.06, 0.26), (0.06, 0.55), (0.14, 0.64), (0.38, 0.8), (0.42, 1.15),
       (0.4, 1.22), (0.33, 1.22), (0.31, 1.16), (0, 1.16)]


def trophy(x, s, z0):
    def build(bm):
        lathe(bm, [(r * s, z * s) for r, z in CUP], 12, (x, 0, z0))
        for side, start in ((1, -PI / 2), (-1, PI / 2)):
            H.torus(bm, (x + side * 0.38 * s, 0, z0 + 0.95 * s), 0.14 * s, 0.03 * s, "XZ", 8, 6, arc=PI, start=start)
    return build


for name, x, s, z0 in TROPHIES:
    part("AwardsTable", name, trophy(x, s, z0))

# ------------------------------------------------------------------------------------------------ SponsorBanner
COLOURWAYS["SponsorBanner"] = [{"Fence": "Silver", "Feet": "Charcoal", "Banner": "Yellow", "Screen": "SuiteDark"},
                               {"Fence": "Silver", "Feet": "Black", "Banner": "Navy", "Screen": "SuiteDark"},
                               {"Fence": "Silver", "Feet": "Charcoal", "Banner": "Teal", "Screen": "SuiteDark"},
                               {"Fence": "Silver", "Feet": "Black", "Banner": "White", "Screen": "SuiteDark"}]


def sponsor_fence(bm):
    for x in (-4.0, 4.0):
        tube(bm, (x, 0, 0.3), (x, 0, 4.1), 0.06, 8)
    for z in (0.6, 3.85):
        tube(bm, (-4.0, 0, z), (4.0, 0, z), 0.05, 8)


part("SponsorBanner", "Fence", sponsor_fence)
part("SponsorBanner", "Feet", lambda bm: [rbox(bm, (x - 0.3, -0.9, 0.0), (x + 0.3, 0.9, 0.38), 0.05) for x in (-4.0, 4.0)])
part("SponsorBanner", "Banner", lambda bm: span(bm, (-3.9, -0.04, 0.75), (3.9, -0.09, 3.7)), smooth=False)
part("SponsorBanner", "Screen", lambda bm: screen_y(bm, -3.7, 3.7, 0.9, 3.55, -0.09), smooth=False)

# ------------------------------------------------------------------------------------------------ StrongmanArch
ARCH_X, ARCH_HALF = 7.4, 0.55
ARCH_LEVELS = [0.4 + 1.3 * k for k in range(8)]
COLOURWAYS["StrongmanArch"] = [
    {"Truss": "Silver", "Base": "Charcoal", "Banner": "Navy", "Screen": "SuiteDark", "SideBanners": "Yellow", "Text": "Navy"},
    {"Truss": "Black", "Base": "Charcoal", "Banner": "Orange", "Screen": "SuiteDark", "SideBanners": "Charcoal", "Text": "Orange"},
    {"Truss": "Silver", "Base": "Charcoal", "Banner": "Teal", "Screen": "SuiteDark", "SideBanners": "White", "Text": "Teal"},
]


def arch_truss(bm):
    h = ARCH_HALF
    for cx in (-ARCH_X, ARCH_X):
        corners = [(cx - h, -h), (cx + h, -h), (cx + h, h), (cx - h, h)]
        for x, y in corners:
            tube(bm, (x, y, 0.1), (x, y, 11.95), 0.08, 6)
        for z in ARCH_LEVELS:
            for i in range(4):
                (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
                tube(bm, (x0, y0, z), (x1, y1, z), 0.055, 6)
        for k in range(len(ARCH_LEVELS) - 1):
            z0, z1 = ARCH_LEVELS[k], ARCH_LEVELS[k + 1]
            for i in range(4):
                (x0, y0), (x1, y1) = corners[i], corners[(i + 1) % 4]
                if k % 2:
                    (x0, y0), (x1, y1) = (x1, y1), (x0, y0)
                tube(bm, (x0, y0, z0), (x1, y1, z1), 0.045, 6)
    xs = [-ARCH_X + k * (2 * ARCH_X) / 11 for k in range(12)]
    for y in (-h, h):
        for z in (10.9, 11.9):
            tube(bm, (-7.95, y, z), (7.95, y, z), 0.085, 6)
    for x in xs:
        for y in (-h, h):
            tube(bm, (x, y, 10.9), (x, y, 11.9), 0.055, 6)
        for z in (10.9, 11.9):
            tube(bm, (x, -h, z), (x, h, z), 0.055, 6)
    for k in range(11):
        for y in (-h, h):
            z0, z1 = (10.9, 11.9) if k % 2 == 0 else (11.9, 10.9)
            tube(bm, (xs[k], y, z0), (xs[k + 1], y, z1), 0.045, 6)


arch = part("StrongmanArch", "Truss", arch_truss, smooth=False)
arch["tri_budget"] = 8000  # (a hero piece: the arch's whole truss, two 12-stud towers and a 16-stud beam, as one mesh)
part("StrongmanArch", "Base", lambda bm: [rbox(bm, (cx - 0.9, -0.9, 0.0), (cx + 0.9, 0.9, 0.15), 0.03)
                                          for cx in (-ARCH_X, ARCH_X)])
part("StrongmanArch", "Banner", lambda bm: span(bm, (-6.6, -0.62, 10.4), (6.6, -0.70, 12.35)), smooth=False)
part("StrongmanArch", "Screen", lambda bm: screen_y(bm, -6.3, 6.3, 10.65, 12.1, -0.70), smooth=False)
part("StrongmanArch", "SideBanners", lambda bm: [span(bm, (cx - 0.5, -0.62, 1.2), (cx + 0.5, -0.70, 9.4))
                                                 for cx in (-ARCH_X, ARCH_X)], smooth=False)
text_part("StrongmanArch", [(BRAND, 0.62, up_neg_y(cx, -0.70, 5.3)) for cx in (-ARCH_X, ARCH_X)])

# ------------------------------------------------------------------------------------------------ BeachFlag
COLOURWAYS["BeachFlag"] = [{"Pole": "Silver", "Base": "Charcoal", "Flag": "Teal", "Text": "White"},
                           {"Pole": "Silver", "Base": "Charcoal", "Flag": "Yellow", "Text": "Navy"},
                           {"Pole": "Silver", "Base": "Charcoal", "Flag": "Coral", "Text": "White"},
                           {"Pole": "Silver", "Base": "Charcoal", "Flag": "Navy", "Text": "Yellow"}]
part("BeachFlag", "Pole", lambda bm: sweep(bm, [(0, 0, 0.2), (0, 0, 4.0), (0, 0, 8.8), (0.12, 0, 10.0), (0.55, 0, 11.05),
                                                (1.25, 0, 11.75), (2.0, 0, 11.97), (2.55, 0, 11.85)], 0.07, 8))
part("BeachFlag", "Base", lambda bm: [span(bm, (-1.2, -0.12, 0.0), (1.2, 0.12, 0.12)),
                                      span(bm, (-0.12, -1.2, 0.01), (0.12, 1.2, 0.15)),
                                      H.cylinder(bm, (0, 0, 0.285), 0.15, 0.53, "Z", 12)], smooth=False)
FLAG = [(0.05, 2.6), (1.3, 2.6), (1.8, 4.6), (2.15, 7.0), (2.42, 9.5), (2.5, 11.0), (2.45, 11.84), (2.0, 11.94),
        (1.25, 11.72), (0.55, 11.02), (0.12, 9.97), (0.05, 9.0)]
part("BeachFlag", "Flag", lambda bm: prism(bm, FLAG, -0.025, 0.025), smooth=False)
text_part("BeachFlag", [(BRAND, 0.85, up_neg_y(1.2, -0.025, 6.6))])

# =============================================================================================== BEACH FILLER
# ------------------------------------------------------------------------------------------------ CanopyTent
COLOURWAYS["CanopyTent"] = [{"Frame": "Silver", "Roof": "Teal", "Valance": "Teal", "Text": "White"},
                            {"Frame": "Silver", "Roof": "White", "Valance": "Navy", "Text": "White"},
                            {"Frame": "Charcoal", "Roof": "Yellow", "Valance": "Yellow", "Text": "Navy"},
                            {"Frame": "Silver", "Roof": "Coral", "Valance": "White", "Text": "Coral"}]


def canopy_frame(bm):
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 4.85, sy * 4.85
            span(bm, (x - 0.125, y - 0.125, 0.05), (x + 0.125, y + 0.125, 7.0))
            span(bm, (x - 0.3, y - 0.3, 0.0), (x + 0.3, y + 0.3, 0.07))
            tube(bm, (x, y, 7.0), (0, 0, 9.1), 0.06, 6)  # rafters up to the peak
    for sy in (-1, 1):
        span(bm, (-4.85, sy * 4.85 - 0.1, 6.85), (4.85, sy * 4.85 + 0.1, 7.05))
    for sx in (-1, 1):
        span(bm, (sx * 4.85 - 0.1, -4.85, 6.87), (sx * 4.85 + 0.1, 4.85, 7.03))
    H.cylinder(bm, (0, 0, 9.025), 0.15, 0.25, "Z", 8)


def pyramid_shell(bm, hx, hy, z_eave, z_apex, thick):
    """A thin pitched roof: an outer and an inner pyramid joined round the eaves (a closed shell)."""
    tmp = bmesh.new()
    outer = [tmp.verts.new((sx * hx, sy * hy, z_eave)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    inner = [tmp.verts.new((v.co.x, v.co.y, z_eave - thick)) for v in outer]
    top, bottom = tmp.verts.new((0, 0, z_apex)), tmp.verts.new((0, 0, z_apex - thick))
    for i in range(4):
        j = (i + 1) % 4
        tmp.faces.new((outer[i], outer[j], top))
        tmp.faces.new((inner[j], inner[i], bottom))
        tmp.faces.new((outer[j], outer[i], inner[i], inner[j]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def canopy_valance(bm):
    for sy in (-1, 1):
        span(bm, (-5.17, sy * 5.13, 6.4), (5.17, sy * 5.18, 7.06))
    for sx in (-1, 1):
        span(bm, (sx * 5.13, -5.17, 6.4), (sx * 5.18, 5.17, 7.06))


part("CanopyTent", "Frame", canopy_frame, smooth=False)
part("CanopyTent", "Roof", lambda bm: pyramid_shell(bm, 5.15, 5.15, 7.05, 9.2, 0.06), smooth=False)
part("CanopyTent", "Valance", canopy_valance, smooth=False)
text_part("CanopyTent", [(BRAND, 0.42, on_neg_y(0, -5.18, 6.73))])

# ------------------------------------------------------------------------------------------------ FoldingTable
COLOURWAYS["FoldingTable"] = [{"Top": "White", "Legs": "Charcoal"}, {"Top": "LightGrey", "Legs": "Black"},
                              {"Top": "Oak", "Legs": "Charcoal"}, {"Top": "Sky", "Legs": "Silver"}]
part("FoldingTable", "Top", lambda bm: rbox(bm, (-3.0, -1.25, 2.5), (3.0, 1.25, 2.66), 0.06, 2))
part("FoldingTable", "Legs", lambda bm: folding_legs(bm, 2.55, 1.0, 2.5))

# ------------------------------------------------------------------------------------------------ FoldingChair
COLOURWAYS["FoldingChair"] = [{"Seat": "Navy", "Frame": "Silver"}, {"Seat": "Teal", "Frame": "Charcoal"},
                              {"Seat": "Coral", "Frame": "Silver"}, {"Seat": "Charcoal", "Frame": "Black"},
                              {"Seat": "White", "Frame": "Silver"}]
part("FoldingChair", "Seat", lambda bm: [rbox(bm, (-0.75, -0.7, 1.85), (0.75, 0.7, 1.97), 0.05, 2),
                                         rbox(bm, (-0.76, 0.72, 2.55), (0.76, 0.84, 3.35), 0.04)])


def chair_frame(bm):
    for sx in (-1, 1):
        tube(bm, (sx * 0.78, 0.78, 0.04), (sx * 0.78, 0.82, 3.45), 0.055, 8)
        tube(bm, (sx * 0.72, -0.72, 0.04), (sx * 0.72, -0.6, 1.86), 0.05, 8)
        tube(bm, (sx * 0.72, -0.65, 1.81), (sx * 0.72, 0.8, 1.81), 0.045, 6)
    tube(bm, (-0.72, -0.71, 0.15), (0.72, -0.71, 0.15), 0.04, 6)
    tube(bm, (-0.78, 0.785, 0.15), (0.78, 0.785, 0.15), 0.04, 6)


part("FoldingChair", "Frame", chair_frame)

# ------------------------------------------------------------------------------------------------ Speaker
COLOURWAYS["Speaker"] = [{"Stand": "Black", "Cabinet": "Charcoal", "Grille": "Black", "Handle": "Black"},
                         {"Stand": "Black", "Cabinet": "Navy", "Grille": "Charcoal", "Handle": "Black"},
                         {"Stand": "Silver", "Cabinet": "White", "Grille": "Charcoal", "Handle": "Charcoal"}]


def speaker_stand(bm):
    H.cylinder(bm, (0, 0, 3.625), 0.07, 3.45, "Z", 10)
    H.cylinder(bm, (0, 0, 2.15), 0.13, 0.5, "Z", 10)
    for k in range(3):
        a = PI / 2 + 2 * PI * k / 3
        tube(bm, (0.08 * math.cos(a), 0.08 * math.sin(a), 2.15), (1.4 * math.cos(a), 1.4 * math.sin(a), 0.045), 0.05, 6)


part("Speaker", "Stand", speaker_stand)
part("Speaker", "Cabinet", lambda bm: hull(bm, [(sx * 0.8, -0.65, z) for sx in (-1, 1) for z in (5.2, 7.8)]
                                           + [(sx * 0.55, 0.65, z) for sx in (-1, 1) for z in (5.35, 7.65)]))
part("Speaker", "Grille", lambda bm: span(bm, (-0.7, -0.64, 5.35), (0.7, -0.71, 7.65)), smooth=False)
part("Speaker", "Handle", lambda bm: [H.cylinder(bm, (0, 0, 7.95), 0.06, 0.8, "X", 8)]
     + [span(bm, (sx * 0.35 - 0.05, -0.05, 7.6), (sx * 0.35 + 0.05, 0.05, 7.98)) for sx in (-1, 1)])

# ------------------------------------------------------------------------------------------------ LightPole
LP_LAMPS = (-1.25, -0.42, 0.42, 1.25)
COLOURWAYS["LightPole"] = [
    {"Base": "Yellow", "Wheels": "Black", "Legs": "Charcoal", "Mast": "Silver", "Head": "Charcoal", "Lamp": "GlowWhite"},
    {"Base": "Orange", "Wheels": "Black", "Legs": "Charcoal", "Mast": "Silver", "Head": "Charcoal", "Lamp": "GlowWhite"},
    {"Base": "White", "Wheels": "Black", "Legs": "Charcoal", "Mast": "Silver", "Head": "Black", "Lamp": "WarmGlow"},
]
part("LightPole", "Base", lambda bm: rbox(bm, (-1.5, -2.3, 1.0), (1.5, 2.3, 2.6), 0.12, 2))
part("LightPole", "Wheels", lambda bm: [tyre(bm, (sx * 1.68, 0.3, 0.75), 0.75, 0.4) for sx in (-1, 1)])


def light_legs(bm):
    for sx in (-1, 1):
        hub(bm, (sx * 1.68, 0.3, 0.75), 0.75, 0.4)
        for sy in (-1, 1):
            tube(bm, (sx * 1.55, sy * 2.0, 0.1), (sx * 1.55, sy * 2.0, 2.0), 0.09, 8)
            span(bm, (sx * 1.55 - 0.25, sy * 2.0 - 0.25, 0.0), (sx * 1.55 + 0.25, sy * 2.0 + 0.25, 0.12))
    tube(bm, (0, -2.25, 1.3), (0, -3.8, 1.3), 0.1, 8)
    H.cylinder(bm, (0, -3.85, 1.3), 0.18, 0.2, "Y", 10)
    tube(bm, (0, -3.4, 0.1), (0, -3.4, 1.35), 0.07, 8)
    span(bm, (-0.2, -3.6, 0.0), (0.2, -3.2, 0.12))


part("LightPole", "Legs", light_legs)
part("LightPole", "Mast", lambda bm: H.cylinder(bm, (0, 1.4, 8.225), 0.24, 11.35, "Z", 12, radius2=0.12))
part("LightPole", "Head", lambda bm: [span(bm, (-1.8, 1.3, 13.7), (1.8, 1.5, 13.92))]
     + [rbox(bm, (x - 0.38, 1.15, 13.9), (x + 0.38, 1.6, 14.6), 0.06) for x in LP_LAMPS])
part("LightPole", "Lamp", lambda bm: [span(bm, (x - 0.3, 1.16, 13.98), (x + 0.3, 1.09, 14.52)) for x in LP_LAMPS],
     smooth=False)

# ------------------------------------------------------------------------------------------------ Generator
COLOURWAYS["Generator"] = [
    {"Body": "Yellow", "Frame": "Black", "Wheels": "Black", "Panel": "Charcoal", "Controls": "Red"},
    {"Body": "Orange", "Frame": "Black", "Wheels": "Black", "Panel": "Charcoal", "Controls": "Black"},
    {"Body": "Forest", "Frame": "Charcoal", "Wheels": "Black", "Panel": "Black", "Controls": "Yellow"},
]
part("Generator", "Body", lambda bm: rbox(bm, (-1.2, -0.8, 0.55), (1.2, 0.8, 2.05), 0.1, 2))


def generator_frame(bm):
    for z in (0.45, 2.2):
        for sy in (-1, 1):
            tube(bm, (-1.3, sy * 0.88, z), (1.3, sy * 0.88, z), 0.06, 8)
        for sx in (-1, 1):
            tube(bm, (sx * 1.3, -0.88, z), (sx * 1.3, 0.88, z), 0.06, 8)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(bm, (sx * 1.3, sy * 0.88, 0.45), (sx * 1.3, sy * 0.88, 2.2), 0.06, 8)
        tube(bm, (sx * 0.8, -0.88, 0.5), (sx * 0.8, 0.88, 0.5), 0.06, 8)
    tube(bm, (1.0, -1.0, 0.45), (1.0, 1.0, 0.45), 0.05, 8)  # the axle
    for sy in (-1, 1):
        span(bm, (-1.18, sy * 0.88 - 0.08, 0.0), (-1.02, sy * 0.88 + 0.08, 0.45))  # feet


part("Generator", "Frame", generator_frame)
part("Generator", "Wheels", lambda bm: [tyre(bm, (1.0, sy * 1.06, 0.45), 0.45, 0.26, "Y") for sy in (-1, 1)])
part("Generator", "Panel", lambda bm: span(bm, (-1.0, -0.79, 0.85), (0.3, -0.85, 1.8)), smooth=False)
part("Generator", "Controls", lambda bm: [H.cylinder(bm, (x, -0.9, 1.5), 0.08, 0.1, "Y", 10) for x in (-0.75, -0.4)]
     + [span(bm, (x - 0.12, -0.84, 1.0), (x + 0.12, -0.88, 1.25)) for x in (-0.65, -0.1)]
     + [H.cylinder(bm, (0.6, 0.2, 2.1), 0.15, 0.1, "Z", 10), span(bm, (1.2, -0.25, 1.4), (1.36, 0.25, 1.52))])

# ------------------------------------------------------------------------------------------------ RopePost
COLOURWAYS["RopePost"] = [{"Base": "Charcoal", "Pole": "Silver", "Cap": "Silver", "Rope": "KitRope"},
                          {"Base": "Black", "Pole": "Brass", "Cap": "Brass", "Rope": "Navy"},
                          {"Base": "Charcoal", "Pole": "White", "Cap": "White", "Rope": "Red"},
                          {"Base": "Charcoal", "Pole": "Silver", "Cap": "Silver", "Rope": "Teal"}]
part("RopePost", "Base", lambda bm: lathe(bm, [(0, 0), (0.72, 0), (0.72, 0.07), (0.55, 0.16), (0.2, 0.24), (0, 0.24)], 20))
part("RopePost", "Pole", lambda bm: H.cylinder(bm, (0, 0, 1.8), 0.09, 3.2, "Z", 12))
part("RopePost", "Cap", lambda bm: [lathe(bm, [(0, 3.35), (0.14, 3.38), (0.17, 3.5), (0.12, 3.62), (0, 3.66)], 12)]
     + [H.torus(bm, (s * 0.2, 0, 3.15), 0.09, 0.03, "XZ", 12, 6) for s in (-1, 1)])
part("RopePost", "Rope", lambda bm: sweep(bm, [(0.27 + (ROPE_SPACING - 0.54) * k / 12, 0,
                                                3.12 - 0.55 * (1 - (2 * k / 12 - 1) ** 2)) for k in range(13)], 0.06, 6))

# ------------------------------------------------------------------------------------------------ StorageBin
COLOURWAYS["StorageBin"] = [{"Body": "Charcoal", "Lid": "Yellow", "Clips": "Black"},
                            {"Body": "Blue", "Lid": "Blue", "Clips": "Yellow"},
                            {"Body": "Forest", "Lid": "Charcoal", "Clips": "Orange"},
                            {"Body": "LightGrey", "Lid": "Red", "Clips": "Charcoal"}]


def bin_body(bm):
    hull(bm, [(sx * 1.3, sy * 0.85, 0.0) for sx in (-1, 1) for sy in (-1, 1)]
         + [(sx * 1.45, sy * 1.0, 1.55) for sx in (-1, 1) for sy in (-1, 1)])
    for z0 in (0.5, 1.0):  # two ribs round it
        z1 = z0 + 0.1
        hull(bm, [(sx * (1.3 + 0.15 * z / 1.55 + 0.03), sy * (0.85 + 0.15 * z / 1.55 + 0.03), z)
                  for sx in (-1, 1) for sy in (-1, 1) for z in (z0, z1)])


part("StorageBin", "Body", bin_body, smooth=False)
part("StorageBin", "Lid", lambda bm: rbox(bm, (-1.55, -1.1, 1.52), (1.55, 1.1, 1.7), 0.05, 2))
part("StorageBin", "Clips", lambda bm: [span(bm, (s * 1.5, -0.25, 1.3), (s * 1.62, 0.25, 1.66)) for s in (-1, 1)],
     smooth=False)

# ------------------------------------------------------------------------------------------------ Trailer
COLOURWAYS["Trailer"] = [
    {"Body": "White", "Trim": "Silver", "Doors": "White", "Wheels": "Black", "Hubs": "Silver", "Tongue": "Charcoal",
     "Lights": "RedGlow", "Text": "Navy"},
    {"Body": "Navy", "Trim": "Silver", "Doors": "Navy", "Wheels": "Black", "Hubs": "Silver", "Tongue": "Charcoal",
     "Lights": "RedGlow", "Text": "Yellow"},
    {"Body": "Charcoal", "Trim": "Silver", "Doors": "Charcoal", "Wheels": "Black", "Hubs": "Silver", "Tongue": "Black",
     "Lights": "RedGlow", "Text": "Orange"},
]
part("Trailer", "Body", lambda bm: hull(bm, [(sx * 3.0, y, z) for sx in (-1, 1) for y in (5.0, -4.6) for z in (1.4, 7.4)]
                                        + [(0, y, 7.75) for y in (5.0, -4.6)]
                                        + [(sx * 1.1, -6.0, z) for sx in (-1, 1) for z in (1.4, 7.4)] + [(0, -6.0, 7.7)]))


def trailer_trim(bm):
    for sx in (-1, 1):
        x0, x1 = sx * 2.99, sx * 3.06
        for y0, y1 in ((-4.6, -0.6), (1.8, 5.0)):
            span(bm, (x0, y0, 1.4), (x1, y1, 1.75))  # the side rub rails, around the wheel
        span(bm, (sx * 2.88, 4.96, 1.4), (sx * 3.08, 5.08, 7.4))  # rear corner posts
        rbox(bm, (sx * 2.95, -0.7, 2.35), (sx * 3.62, 1.9, 2.55), 0.04)  # fenders
        span(bm, (sx * 2.42, -5.6, 1.12), (sx * 2.12, 5.0, 1.42))  # chassis rails
    span(bm, (-3.0, 4.99, 1.4), (3.0, 5.06, 1.75))  # the rear sill
    for x in (-1.0, 1.0):
        span(bm, (x - 0.05, 5.04, 2.0), (x + 0.05, 5.11, 7.0))  # the door's lock bars


part("Trailer", "Trim", trailer_trim, smooth=False)
part("Trailer", "Doors", lambda bm: [span(bm, (-2.7, 4.99, 1.8), (2.7, 5.05, 7.2)),
                                     span(bm, (2.99, -3.6, 1.85), (3.05, -1.6, 6.4))], smooth=False)
part("Trailer", "Wheels", lambda bm: [tyre(bm, (sx * 3.28, 0.6, 1.05), 1.05, 0.6) for sx in (-1, 1)])
part("Trailer", "Hubs", lambda bm: [hub(bm, (sx * 3.28, 0.6, 1.05), 1.05, 0.6) for sx in (-1, 1)])


def trailer_tongue(bm):
    for sx in (-1, 1):
        tube(bm, (sx * 2.27, -5.5, 1.27), (0, -8.6, 1.27), 0.1, 8)
    H.cylinder(bm, (0, -8.75, 1.27), 0.2, 0.6, "Y", 10)
    tube(bm, (1.24, -7.0, 0.2), (1.24, -7.0, 2.1), 0.09, 8)
    H.cylinder(bm, (1.24, -7.0, 0.1), 0.25, 0.2, "Z", 10)


part("Trailer", "Tongue", trailer_tongue)
part("Trailer", "Lights", lambda bm: [span(bm, (sx * 2.72, 4.99, 2.0), (sx * 2.86, 5.06, 2.5)) for sx in (-1, 1)],
     smooth=False)
text_part("Trailer", [(BRAND, 1.3, on_neg_x(-3.0, 0.4, 4.8))])

# ------------------------------------------------------------------------------------------------ UtilityCart
COLOURWAYS["UtilityCart"] = [
    {"Body": "White", "Seat": "Charcoal", "Bed": "Charcoal", "Roof": "Teal", "Posts": "Black", "Wheels": "Black",
     "Hubs": "Silver", "Lights": "GlowWhite"},
    {"Body": "Forest", "Seat": "Cream", "Bed": "Black", "Roof": "Cream", "Posts": "Black", "Wheels": "Black",
     "Hubs": "Silver", "Lights": "GlowWhite"},
    {"Body": "Red", "Seat": "Black", "Bed": "Charcoal", "Roof": "White", "Posts": "Black", "Wheels": "Black",
     "Hubs": "Silver", "Lights": "WarmGlow"},
    {"Body": "Sky", "Seat": "White", "Bed": "Navy", "Roof": "White", "Posts": "Charcoal", "Wheels": "Black",
     "Hubs": "Silver", "Lights": "GlowWhite"},
]


def cart_body(bm):
    rbox(bm, (-2.0, -3.8, 0.8), (2.0, 4.0, 1.6), 0.15, 2)
    hull(bm, [(sx * 1.9, y, 0.9) for sx in (-1, 1) for y in (-4.15, -2.4)]
         + [(sx * 1.8, -4.15, 2.2) for sx in (-1, 1)] + [(sx * 1.8, -2.4, 2.75) for sx in (-1, 1)])
    span(bm, (-1.8, 0.4, 1.58), (1.8, 1.8, 2.4))  # the seat's base


part("UtilityCart", "Body", cart_body)
part("UtilityCart", "Seat", lambda bm: [rbox(bm, (-1.85, 0.3, 2.38), (1.85, 1.85, 2.72), 0.1, 2),
                                        rbox(bm, (-1.85, 1.75, 2.7), (1.85, 2.1, 3.9), 0.1, 2)])


def cart_bed(bm):
    span(bm, (-1.85, 2.35, 1.58), (1.85, 3.95, 1.75))
    for sx in (-1, 1):
        span(bm, (sx * 1.8, 2.32, 1.58), (sx * 1.9, 3.98, 2.5))
    span(bm, (-1.85, 2.3, 1.58), (1.85, 2.4, 2.5))
    span(bm, (-1.85, 3.9, 1.58), (1.85, 4.0, 2.5))


part("UtilityCart", "Bed", cart_bed, smooth=False)
part("UtilityCart", "Roof", lambda bm: hull(bm, [(sx * 2.1, y, z) for sx in (-1, 1) for y in (-3.1, 2.6) for z in (6.08, 6.22)]
                                            + [(0, y, 6.38) for y in (-3.1, 2.6)]))
CART_WHEEL_TILT = Matrix.Translation((-0.9, -1.95, 3.3)) @ Matrix.Rotation(-math.atan(0.55 / 0.75), 4, "X")


def cart_posts(bm):
    for sx in (-1, 1):
        tube(bm, (sx * 1.75, -2.5, 2.6), (sx * 1.75, -2.75, 6.12), 0.07, 8)
        tube(bm, (sx * 1.85, 2.2, 1.58), (sx * 1.85, 2.2, 6.12), 0.07, 8)
    tube(bm, (-0.9, -2.55, 2.5), (-0.9, -2.0, 3.25), 0.06, 8)  # the steering column and wheel
    merged(bm, lambda t: [H.torus(t, (0, 0, 0), 0.36, 0.05, "XY", 14, 6), H.box(t, V((0, 0, 0)), (0.72, 0.08, 0.04))],
           CART_WHEEL_TILT)


part("UtilityCart", "Posts", cart_posts)
CART_WHEELS = [(sx * 1.98, y, 0.6) for sx in (-1, 1) for y in (-2.85, 2.9)]
part("UtilityCart", "Wheels", lambda bm: [tyre(bm, c, 0.6, 0.45) for c in CART_WHEELS])
part("UtilityCart", "Hubs", lambda bm: [hub(bm, c, 0.6, 0.45) for c in CART_WHEELS])
part("UtilityCart", "Lights", lambda bm: [H.cylinder(bm, (sx * 1.3, -4.17, 1.8), 0.18, 0.1, "Y", 12) for sx in (-1, 1)])

# ------------------------------------------------------------------------------------------------ BoardwalkPlank
COLOURWAYS["BoardwalkPlank"] = [{"Planks": "CcTimber", "Joists": "Chocolate"}, {"Planks": "Kraft", "Joists": "Chocolate"},
                                {"Planks": "WcMaple", "Joists": "Chocolate"}, {"Planks": "Granite", "Joists": "Charcoal"}]
part("BoardwalkPlank", "Planks", lambda bm: [rbox(bm, (-3.97, c - 0.37, 0.4), (3.97, c + 0.37, 0.55), 0.03)
                                             for c in (-1.6, -0.8, 0.0, 0.8, 1.6)])
part("BoardwalkPlank", "Joists", lambda bm: [span(bm, (x - 0.15, -1.99, 0.0), (x + 0.15, 1.99, 0.42)) for x in (-3.3, 0.0, 3.3)],
     smooth=False)

# ------------------------------------------------------------------------------------------------ PortableRestroom
COLOURWAYS["PortableRestroom"] = [
    {"Shell": "Sky", "Base": "Charcoal", "Roof": "White", "Door": "Blue", "Vent": "Charcoal", "Latch": "Red"},
    {"Shell": "Forest", "Base": "Charcoal", "Roof": "Cream", "Door": "Forest", "Vent": "Charcoal", "Latch": "Red"},
    {"Shell": "Orange", "Base": "Charcoal", "Roof": "White", "Door": "Orange", "Vent": "Charcoal", "Latch": "Red"},
]
part("PortableRestroom", "Shell", lambda bm: rbox(bm, (-2.1, -2.1, 0.4), (2.1, 2.1, 8.0), 0.12, 2))
part("PortableRestroom", "Base", lambda bm: span(bm, (-2.25, -2.25, 0.0), (2.25, 2.25, 0.45)), smooth=False)
part("PortableRestroom", "Roof", lambda bm: hull(bm, [(sx * 2.25, sy * 2.25, z) for sx in (-1, 1) for sy in (-1, 1)
                                                      for z in (7.95, 8.15)] + [(sx * 2.25, 0, 8.8) for sx in (-1, 1)]),
     smooth=False)
part("PortableRestroom", "Door", lambda bm: span(bm, (-1.5, -2.09, 0.6), (1.5, -2.16, 7.2)), smooth=False)
part("PortableRestroom", "Vent", lambda bm: [H.cylinder(bm, (1.3, 1.3, 8.85), 0.18, 1.1, "Z", 10),
                                             H.cylinder(bm, (1.3, 1.3, 9.475), 0.26, 0.15, "Z", 10)])
part("PortableRestroom", "Latch", lambda bm: [span(bm, (1.0, -2.15, 3.6), (1.2, -2.26, 4.1)),
                                              span(bm, (0.8, -2.15, 4.6), (1.25, -2.21, 4.8))], smooth=False)

# ------------------------------------------------------------------------------------------------ FirstAidTent
COLOURWAYS["FirstAidTent"] = [{"Walls": "White", "Roof": "White", "Cross": "Red", "Door": "LightGrey", "Poles": "Silver"},
                              {"Walls": "Cream", "Roof": "White", "Cross": "Red", "Door": "White", "Poles": "Silver"}]
part("FirstAidTent", "Walls", lambda bm: hull(bm, [(sx * 3.6, sy * 3.6, z) for sx in (-1, 1) for sy in (-1, 1) for z in (0.0, 5.0)]
                                              + [(0, sy * 3.6, 7.15) for sy in (-1, 1)]), smooth=False)
part("FirstAidTent", "Roof", lambda bm: prism(bm, [(-4.0, 4.85), (0, 7.3), (4.0, 4.85), (4.0, 4.75), (0, 7.2), (-4.0, 4.75)],
                                              -3.9, 3.9), smooth=False)
CROSS_W, CROSS_L = 0.32, 0.95
CROSS = [(-CROSS_W, -CROSS_L), (CROSS_W, -CROSS_L), (CROSS_W, -CROSS_W), (CROSS_L, -CROSS_W), (CROSS_L, CROSS_W),
         (CROSS_W, CROSS_W), (CROSS_W, CROSS_L), (-CROSS_W, CROSS_L), (-CROSS_W, CROSS_W), (-CROSS_L, CROSS_W),
         (-CROSS_L, -CROSS_W), (-CROSS_W, -CROSS_W)]
part("FirstAidTent", "Cross", lambda bm: [prism(bm, [(u, z + 4.75) for u, z in CROSS], a0, a1)
                                          for a0, a1 in ((-3.59, -3.66), (3.59, 3.66))], smooth=False)
part("FirstAidTent", "Door", lambda bm: span(bm, (-1.2, -3.59, 0.02), (1.2, -3.66, 3.5)), smooth=False)
part("FirstAidTent", "Poles", lambda bm: [tube(bm, (sx * 3.62, sy * 3.62, 0.0), (sx * 3.62, sy * 3.62, 5.05), 0.08, 8)
                                          for sx in (-1, 1) for sy in (-1, 1)])

# ------------------------------------------------------------------------------------------------ CoolerStation
COLOURWAYS["CoolerStation"] = [
    {"Top": "White", "Legs": "Charcoal", "CoolerA": "Red", "CoolerB": "Blue", "Lids": "White", "Jug": "Orange", "Spigot": "White"},
    {"Top": "Oak", "Legs": "Charcoal", "CoolerA": "Teal", "CoolerB": "Yellow", "Lids": "White", "Jug": "Green", "Spigot": "White"},
    {"Top": "LightGrey", "Legs": "Black", "CoolerA": "Navy", "CoolerB": "Coral", "Lids": "White", "Jug": "Orange", "Spigot": "Black"},
]
part("CoolerStation", "Top", lambda bm: rbox(bm, (-2.5, -1.2, 2.45), (2.5, 1.2, 2.6), 0.05))
part("CoolerStation", "Legs", lambda bm: folding_legs(bm, 2.1, 0.95, 2.45))
COOLERS = {"CoolerA": (-2.25, -0.75), "CoolerB": (-0.6, 0.9)}
for name, (x0, x1) in COOLERS.items():
    part("CoolerStation", name, lambda bm, x0=x0, x1=x1: rbox(bm, (x0, -0.5, 2.58), (x1, 0.5, 3.45), 0.08, 2))
part("CoolerStation", "Lids", lambda bm: [rbox(bm, (x0 - 0.04, -0.54, 3.42), (x1 + 0.04, 0.54, 3.62), 0.06, 2)
                                          for x0, x1 in COOLERS.values()])
part("CoolerStation", "Jug", lambda bm: lathe(bm, [(0, 2.58), (0.42, 2.58), (0.45, 2.65), (0.45, 3.6), (0.38, 3.75),
                                                   (0.2, 3.82), (0, 3.82)], 16, (1.7, 0, 0)))
part("CoolerStation", "Spigot", lambda bm: [H.cylinder(bm, (1.7, -0.5, 2.85), 0.06, 0.25, "Y", 8),
                                            span(bm, (1.65, -0.66, 2.8), (1.75, -0.58, 3.0)),
                                            H.cylinder(bm, (1.7, 0, 3.86), 0.22, 0.12, "Z", 12)])

# ------------------------------------------------------------------------------------------------ TrashBin
COLOURWAYS["TrashBin"] = [{"Body": "Forest", "Band": "Sage", "Lid": "Charcoal", "Flap": "Black"},
                          {"Body": "Charcoal", "Band": "Yellow", "Lid": "Black", "Flap": "Black"},
                          {"Body": "Terracotta", "Band": "Cream", "Lid": "Charcoal", "Flap": "Black"}]
part("TrashBin", "Body", lambda bm: lathe(bm, [(0, 0), (0.72, 0), (0.78, 0.08), (0.88, 2.85), (0.94, 2.92), (0.94, 3.0),
                                               (0, 3.0)], 20))
part("TrashBin", "Band", lambda bm: lathe(bm, [(0.79, 1.2), (0.86, 1.2), (0.87, 1.5), (0.8, 1.5)], 20))
part("TrashBin", "Lid", lambda bm: lathe(bm, [(0, 2.97), (0.97, 2.97), (0.97, 3.12), (0.8, 3.5), (0.4, 3.78), (0, 3.82)], 20))
part("TrashBin", "Flap", lambda bm: H.box(bm, V((0, -0.905, 3.31)), (0.9, 0.06, 0.34),
                                          Matrix.Rotation(-math.atan(0.17 / 0.38), 4, "X")), smooth=False)

# ------------------------------------------------------------------------------------------------ RecycleBin
RB_TILT = math.atan(0.1 / 3.0)
RB_M = Matrix.Translation((0, -(0.75 + 0.1 * 2.2 / 3.0), 2.2)) @ Matrix.Rotation(RB_TILT, 4, "X")
COLOURWAYS["RecycleBin"] = [{"Body": "Blue", "Lid": "Navy", "Slot": "Black", "Band": "White", "Symbol": "White"},
                            {"Body": "Green", "Lid": "Forest", "Slot": "Black", "Band": "White", "Symbol": "White"},
                            {"Body": "Sky", "Lid": "Blue", "Slot": "Black", "Band": "Navy", "Symbol": "Navy"}]


def rb_frustum(bm, z0, z1, grow):
    hull(bm, [(sx * (0.75 + 0.1 * z / 3.0 + grow), sy * (0.75 + 0.1 * z / 3.0 + grow), z)
              for sx in (-1, 1) for sy in (-1, 1) for z in (z0, z1)])


part("RecycleBin", "Body", lambda bm: rb_frustum(bm, 0.0, 3.0, 0.0), smooth=False)
part("RecycleBin", "Band", lambda bm: rb_frustum(bm, 1.2, 1.8, 0.04), smooth=False)
part("RecycleBin", "Lid", lambda bm: rbox(bm, (-0.925, -0.925, 2.97), (0.925, 0.925, 3.17), 0.05, 2))
part("RecycleBin", "Slot", lambda bm: H.cylinder(bm, (0, 0, 3.185), 0.4, 0.05, "Z", 16))


def recycle_symbol(bm):
    """Three arrows round a triangle (the recycling mark), on the front face above the band."""
    def build(t):
        r = 0.3
        corners = [V((r * math.cos(a), 0, r * math.sin(a))) for a in (PI / 2, PI / 2 + 2 * PI / 3, PI / 2 + 4 * PI / 3)]
        for i in range(3):
            a, b = corners[i], corners[(i + 1) % 3]
            d = (b - a).normalized()
            p0, p1 = a + d * 0.1, b - d * 0.2
            n = V((-d.z, 0, d.x)) * 0.04
            prism(t, [((p0 - n).x, (p0 - n).z), ((p1 - n).x, (p1 - n).z), ((p1 + n).x, (p1 + n).z),
                      ((p0 + n).x, (p0 + n).z)], 0.01, -0.05)
            tip, w = p1 + d * 0.13, n * 2.4
            prism(t, [((p1 - w).x, (p1 - w).z), (tip.x, tip.z), ((p1 + w).x, (p1 + w).z)], 0.01, -0.05)
    merged(bm, build, RB_M)


part("RecycleBin", "Symbol", recycle_symbol, smooth=False)

# =============================================================================================== LAYOUT
ORDER = ["AxleBar", "AxlePlate", "Keg", "SandbagSmall", "SandbagLarge", "DuckWalk",
         "BigTyre", "Sled", "FrameCarry", "SilverDollarFrame", "PullHarness", "LoadingPlatform",
         "Cone", "LaneMarker", "DistanceMarker", "Barrier", "TimerDisplay", "MegaphoneTable",
         "AwardsTable", "StartFinishSign", "JudgeStand", "Scoreboard", "EventBoard", "SponsorBanner",
         "StrongmanArch", "BeachFlag", "CanopyTent", "LightPole", "FirstAidTent", "PortableRestroom",
         "FoldingTable", "FoldingChair", "Speaker", "Generator", "RopePost", "StorageBin",
         "TrashBin", "RecycleBin", "CoolerStation", "BoardwalkPlank", "UtilityCart", "Trailer"]
assert sorted(ORDER) == sorted(COLOURWAYS), set(ORDER) ^ set(COLOURWAYS)
by_item = {item: [ob for ob in objects if ob.name.split("_")[0] == item] for item in ORDER}


def bounds(obs):
    bpy.context.view_layer.update()
    lo = V([min((ob.matrix_world @ V(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)])
    hi = V([max((ob.matrix_world @ V(c))[i] for ob in obs for c in ob.bound_box) for i in range(3)])
    return lo, hi


# Every item is built round x = y = 0; stand it exactly on z = 0, then lay the items out in rows of six.
layout = {}
for row in range(7):
    x = 0.0
    for item in ORDER[row * 6:(row + 1) * 6]:
        lo, hi = bounds(by_item[item])
        dx = x - lo.x
        layout[item] = (dx, -row * 24.0)
        for ob in by_item[item]:
            ob.location += V((dx, -row * 24.0, -lo.z))
        x += (hi.x - lo.x) + 4.0

# =============================================================================================== REPORT
problems = []
tris = {}
for item in ORDER:
    obs = by_item[item]
    tris[item] = sum(sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in obs)
    lo, hi = bounds(obs)
    # The pieces must touch: a graph of pieces whose boxes meet (0.02 slack) must be one group.
    boxes = [bounds([ob]) for ob in obs]
    group, todo = {0}, [0]
    while todo:
        i = todo.pop()
        for j in range(len(obs)):
            if j not in group and all(boxes[i][0][k] - 0.02 <= boxes[j][1][k] and boxes[j][0][k] - 0.02 <= boxes[i][1][k]
                                      for k in range(3)):
                group.add(j)
                todo.append(j)
    if len(group) != len(obs):
        problems.append(f"{item}: pieces apart from the rest: " + ", ".join(obs[j].name for j in range(len(obs)) if j not in group))
    print("ITEM", item, "size", [round(hi[i] - lo[i], 2) for i in range(3)], "tris", tris[item], "pieces",
          ",".join(ob.name.split("_", 1)[1] for ob in obs))
print("StrongmanBeach_01 triangles:", sum(tris.values()), "in", len(ORDER), "items")
print("TOUCH PROBLEMS:", problems or "none")

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []

if len(argv) >= 4:  # the colourways, as Lua for StarterGymConfig.PropColourways
    lines = ["-- Suggested StarterGymConfig.PropColourways entries for StrongmanBeach_01",
             "-- (art/scripts/build_strongman_beach_01.py). Piece -> StarterGymConfig.PropPaints name; the RGB in each",
             "-- comment is that paint's colour. The first colourway of each item is the look of the .blend/.glb.",
             "-- Every paint named here already exists in StarterGymConfig.PropPaints (no new paints needed).",
             "-- *_Screen pieces stay dark (SuiteDark): the game draws its SurfaceGui on them.", "",
             "local StrongmanBeachColourways = {"]
    for item in ORDER:
        lines.append(f"\t{item} = {{")
        for way in COLOURWAYS[item]:
            lines.append("\t\t{")
            for piece, paint in way.items():
                r, g, b = PAINT[paint]
                lines.append(f'\t\t\t{piece} = "{paint}", -- ({r}, {g}, {b})')
            lines.append("\t\t},")
        lines.append("\t},")
    lines += ["}", "", "return StrongmanBeachColourways", ""]
    os.makedirs(os.path.dirname(argv[3]), exist_ok=True)
    with open(argv[3], "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    print("COLOURWAYS written to", argv[3])

if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)

if len(argv) >= 3:
    # Preview contact sheets (one-sided faces, as Roblox draws them): each item from the front-left and the back-right,
    # labelled, six items (12 tiles) per sheet; plus an overview of every item. Not saved in the .blend.
    out_dir = argv[2] if not argv[2].lower().endswith(".png") else os.path.dirname(argv[2])
    tile_dir = os.path.join(os.environ.get("SB_TILE_DIR", out_dir), "tiles")
    os.makedirs(tile_dir, exist_ok=True)
    scene = bpy.context.scene
    coll = bpy.data.collections.new("Preview")
    scene.collection.children.link(coll)
    scene.render.engine = "BLENDER_WORKBENCH"
    shading = scene.display.shading
    shading.light = "STUDIO"
    shading.color_type = "MATERIAL"
    shading.show_backface_culling = True
    shading.show_shadows = True
    shading.show_cavity = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.62, 0.7, 0.8)
    shading.background_type = "WORLD"
    sand = H.material("PreviewSand", (0.72, 0.6, 0.42))
    ink = H.material("PreviewInk", (0.02, 0.03, 0.08))
    ground_mesh = bpy.data.meshes.new("PreviewGround")
    ground_mesh.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)])
    ground_mesh.materials.append(sand)
    ground = bpy.data.objects.new("PreviewGround", ground_mesh)
    ground.location.z = -0.005
    coll.objects.link(ground)
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    coll.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 40
    camera.data.clip_start = 0.05
    camera.data.clip_end = 2000
    label_curve = bpy.data.curves.new("PreviewLabel", "FONT")
    label_curve.font = B.font
    label_curve.size = 0.05
    label_curve.align_x = "LEFT"
    label_curve.align_y = "BOTTOM"
    label = bpy.data.objects.new("PreviewLabel", label_curve)
    label.data.materials.append(ink)
    coll.objects.link(label)
    label.parent = camera
    label.location = (-0.43, -0.315, -1.0)
    TW, TH = 640, 480
    scene.render.resolution_x, scene.render.resolution_y = TW, TH
    scene.render.image_settings.file_format = "PNG"
    views = (("front", V((-0.55, -1.0, 0.62))), ("back", V((0.6, 1.0, 0.55))))
    tiles = []
    for item in ORDER:
        for ob in objects:
            ob.hide_render = ob.name.split("_")[0] != item
        lo, hi = bounds(by_item[item])
        centre = (lo + hi) / 2
        radius = (hi - lo).length / 2
        for view, direction in views:
            camera.location = centre + direction.normalized() * radius / math.sin(math.radians(17.5))
            camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
            label_curve.body = f"{item}  ({view})  {tris[item]} tris"
            scene.render.filepath = os.path.join(tile_dir, f"{item}_{view}.png")
            bpy.ops.render.render(write_still=True)
            tiles.append(scene.render.filepath)
    import numpy as np
    cols, rows = 4, 3
    per_sheet = cols * rows
    sheets = []
    for s in range(0, len(tiles), per_sheet):
        sheet = np.ones((rows * TH, cols * TW, 4), dtype=np.float32)
        for k, path in enumerate(tiles[s:s + per_sheet]):
            img = bpy.data.images.load(path)
            px = np.array(img.pixels[:], dtype=np.float32).reshape(TH, TW, 4)
            bpy.data.images.remove(img)
            r, c = divmod(k, cols)
            y0 = (rows - 1 - r) * TH
            sheet[y0:y0 + TH, c * TW:(c + 1) * TW] = px
            sheet[y0:y0 + TH, c * TW:c * TW + 2] = (0, 0, 0, 1)
            sheet[y0:y0 + 2, c * TW:(c + 1) * TW] = (0, 0, 0, 1)
        out = bpy.data.images.new(f"Sheet{s // per_sheet + 1}", cols * TW, rows * TH, alpha=False)
        out.pixels.foreach_set(sheet.ravel())
        out.filepath_raw = os.path.join(out_dir, f"StrongmanBeach01_Sheet{s // per_sheet + 1}.png")
        out.file_format = "PNG"
        out.save()
        sheets.append(out.filepath_raw)
    for ob in objects:
        ob.hide_render = False
    label.hide_render = True
    shading.show_shadows = False  # (Workbench's stencil shadows streak across a scene this wide)
    lo, hi = bounds(objects)
    centre = (lo + hi) / 2 + V((0, -10.0, 0))
    scene.render.resolution_x, scene.render.resolution_y = 1800, 1100
    camera.data.lens = 28
    camera.location = centre + V((0, -0.75, 1.0)).normalized() * (hi - lo).length * 0.95
    camera.rotation_euler = (centre - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out_dir, "StrongmanBeach01_Overview.png")
    bpy.ops.render.render(write_still=True)
    print("PREVIEWS", sheets + [scene.render.filepath])
print("DONE")
