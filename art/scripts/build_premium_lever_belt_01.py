"""
build_premium_lever_belt_01.py: a real 10 mm powerlifting LEVER belt, for the battle pass's PREMIUM badge picture.

User 2026-11-28 (three SBD lever-belt photos): "why is the premium pass a fucking normal clothing belt? ... REMEMBER IT"
(memory: powerlifting-lever-belt). 2026-11-29 (eight more photos): v1 looked "like a bowl"; v2 (a front strip, cropped)
"take[s] away the whole belt look", its lever "still looks unrealistic", and "the belt does not look like it is attached
to any holes". Version 3 is measured from the photos (the SBD close-ups, in belt heights H, from the buckle's left end):

  THE STRAP is ONE strip that goes once round the waist and overlaps itself at the front: the end with the holes (B)
  runs under, the buckle's end (A) lies over it and finishes at 0.835 H, under the middle of the buckle (its square tip
  shows above and below the lever). Double stitching along both edges all the way.
  THE HOLES are on end B in two even rows (top row 0.22 H above the middle, bottom row 0.165 H below), 0.08 H across,
  0.2 H apart, running right up to and UNDER the lever (its catch is screwed into them): the first free hole is just
  past the lever body. Cut through the leather (tan walls).
  THE LEVER is one unit, a little below the belt's middle:
    base plate   0 .. 0.76 H wide, +0.30 .. -0.33 H tall, with a raised border round a recessed panel (open on its right)
                 and an oval badge on the panel (bright rim, CENTRAL)
    lever body   0.73 .. 1.52 H, +0.27 .. -0.33 H, standing out further than the base plate
    arm          1.04 .. 1.92 H, +0.15 .. -0.235 H, lying on the body and running past it over the holes, rounded end
    finger tab   1.04 .. 1.42 H, +0.05 .. -0.13 H, a raised tab in a groove at the arm's left end

For RENDERED PICTURES only (render_ui_icons_01.py, icon_lever_belt); not exported to Roblox as a mesh (too dense, and
it has boolean-cut holes; it would need rebuilding for the game).
Run: blender -b --factory-startup --python build_premium_lever_belt_01.py   (saves art/blender/PremiumLeverBelt_01.blend)
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as P  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "blender", "PremiumLeverBelt_01.blend")

for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)

B = P.Builder("PremiumLeverBelt")

LEATHER = P.material("LBP_Leather", (0.02, 0.02, 0.022), roughness=0.38)
SUEDE = P.material("LBP_Suede", (0.45, 0.012, 0.02), roughness=0.95)
STITCH = P.material("LBP_Stitch", (0.035, 0.032, 0.03), roughness=0.75)
HOLE_WALL = P.material("LBP_HoleWall", (0.42, 0.22, 0.1), roughness=0.85)
METAL = P.material("LBP_Metal", (0.2, 0.21, 0.215), metallic=0.65, roughness=0.32)  # (gunmetal, as the photos)
METAL_DARK = P.material("LBP_MetalDark", (0.09, 0.092, 0.1), metallic=0.7, roughness=0.45)
BRIGHT = P.material("LBP_Bright", (0.85, 0.86, 0.87), metallic=1.0, roughness=0.18)

H = 1.1           # belt height (10 cm)
T = 0.12          # strap thickness (10 mm)
GAP = 0.004
SUEDE_T = 0.025
# The waist: a rounded loop, flat enough at the front for the steel to sit on.
A, BB, EXP = 1.95, 1.35, 4.0


def loop_point(a):
    c, s = math.cos(a), math.sin(a)
    x = A * math.copysign(abs(c) ** (2 / EXP), c)
    y = BB * math.copysign(abs(s) ** (2 / EXP), s)
    nx = math.copysign(abs(x / A) ** (EXP - 1), x) / A
    ny = math.copysign(abs(y / BB) ** (EXP - 1), y) / BB
    return Vector((x, y, 0)), Vector((nx, ny, 0)).normalized()


def angle_at_x(x_target):
    """The angle on the front of the loop whose x is x_target (between -pi and 0)."""
    lo, hi = -math.pi + 1e-4, -1e-4
    for _ in range(60):
        mid = (lo + hi) / 2
        if loop_point(mid)[0].x < x_target:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


# The buckle sits centred on the front; X0 is its left end.
X0 = -1.05


def bx(h):
    return X0 + h * H


X_END_B = bx(-0.32)          # end B (holes), hidden under end A left of the base plate
X_END_A = bx(0.835)          # end A (buckle), under the middle of the buckle
A_START = angle_at_x(X_END_B)
A_END = angle_at_x(X_END_A) + 2 * math.pi
A_RISE = A_START + 2 * math.pi   # where end A passes over end B
RAMP = 0.16


def offset(a):
    """How far the strip stands out from the loop at angle a: 0 on its first pass, T + GAP once it lies over end B."""
    if a <= A_RISE - RAMP:
        return 0.0
    if a >= A_RISE:
        return T + GAP
    u = (a - (A_RISE - RAMP)) / RAMP
    return (T + GAP) * u * u * (3 - 2 * u)


def section(inner, outer, height, r):
    pts = []
    corners = [(outer - r, height / 2 - r, 0), (inner + r, height / 2 - r, 90), (inner + r, -height / 2 + r, 180),
               (outer - r, -height / 2 + r, 270)]
    for cx, cz, start in corners:
        for k in range(4):
            ang = math.radians(start + k * 30)
            pts.append((cx + r * math.cos(ang), cz + r * math.sin(ang)))
    return pts


def strip(bm, inner, outer, height, r, count):
    sec = section(inner, outer, height, r)
    rings = []
    for i in range(count):
        a = A_START + (A_END - A_START) * i / (count - 1)
        p, n = loop_point(a)
        off = offset(a)
        rings.append([bm.verts.new(p + n * (o + off) + Vector((0, 0, z))) for o, z in sec])
    m = len(sec)
    for i in range(count - 1):
        ra, rb = rings[i], rings[i + 1]
        for k in range(m):
            bm.faces.new((ra[k], ra[(k + 1) % m], rb[(k + 1) % m], rb[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


COUNT = 520
leather = B.piece("LeverBeltPremium_Leather", LEATHER, lambda bm: strip(bm, 0.0, T, H, 0.04, COUNT))
B.piece("LeverBeltPremium_Suede", SUEDE, lambda bm: strip(bm, -SUEDE_T, 0.002, H - 0.012, 0.01, COUNT))


def frame_at(a, out):
    """A right-handed frame on the strip's outer face at angle a: X along the belt, Y out, Z up."""
    p, n = loop_point(a)
    tangent = Vector((n.y, -n.x, 0))
    m = Matrix((tangent, n, Vector((0, 0, 1)))).transposed().to_4x4()
    m.translation = p + n * (T + offset(a) + out)
    return m


# ---------------------------------------------------------------- stitching (both edges, two rows, all the way)
A_COVERED = angle_at_x(X_END_A)  # end B's first pass is under end A up to here


def stitches(bm):
    rows = (H / 2 - 0.065, H / 2 - 0.125, -H / 2 + 0.065, -H / 2 + 0.125)
    step = 0.015  # radians (about 0.03 units at the front: tight, like the photos)
    a = A_START + 0.03
    while a < A_END - 0.03:
        if not (A_START <= a <= A_COVERED):  # hidden under end A
            m = frame_at(a, 0.002)
            turn = m.to_3x3().to_4x4() @ Matrix.Rotation(math.radians(22), 4, "Y")
            for z in rows:
                P.box(bm, m @ Vector((0, 0, z)), (0.022, 0.01, 0.011), rotation=turn)
        a += step


B.piece("LeverBeltPremium_Stitch", STITCH, stitches, smooth=False)

# ---------------------------------------------------------------- the holes, cut through end B
ROWS_Z = (0.22 * H, -0.165 * H)
HOLE_R = 0.04 * H  # (0.08 H across, measured side by side with the photo)
cutters = bpy.data.collections.new("HoleCutters")
bpy.context.scene.collection.children.link(cutters)
for k in range(0, 8):  # (from just past the lever body: under it, the top row peeked out above it)
    a = angle_at_x(bx(1.59 + 0.2 * k))
    p, n = loop_point(a)
    for z in ROWS_Z:
        bm = bmesh.new()
        P.cylinder(bm, Vector((0, 0, 0)), HOLE_R, T * 3, axis="Y", segments=20)
        mesh = bpy.data.meshes.new("Cut")
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(HOLE_WALL)
        cut = bpy.data.objects.new("HoleCut", mesh)
        tangent = Vector((n.y, -n.x, 0))
        mtx = Matrix((tangent, n, Vector((0, 0, 1)))).transposed().to_4x4()
        mtx.translation = p + n * (T / 2) + Vector((0, 0, z))
        cut.matrix_world = mtx
        cutters.objects.link(cut)

suede = bpy.data.objects["LeverBeltPremium_Suede"]
mod2 = suede.modifiers.new("Holes", "BOOLEAN")
mod2.operation = "DIFFERENCE"
mod2.operand_type = "COLLECTION"
mod2.collection = cutters
mod2.solver = "EXACT"
try:
    mod2.material_mode = "TRANSFER"
except Exception:
    pass
mod = leather.modifiers.new("Holes", "BOOLEAN")
mod.operation = "DIFFERENCE"
mod.operand_type = "COLLECTION"
mod.collection = cutters
mod.solver = "EXACT"
try:
    mod.material_mode = "TRANSFER"
except Exception:
    pass
bpy.context.view_layer.update()
cut_mesh = bpy.data.meshes.new_from_object(leather.evaluated_get(bpy.context.evaluated_depsgraph_get()))
leather.modifiers.remove(mod)
leather.data = cut_mesh
suede_mesh = bpy.data.meshes.new_from_object(suede.evaluated_get(bpy.context.evaluated_depsgraph_get()))
suede.modifiers.remove(mod2)
suede.data = suede_mesh
for obj in list(cutters.objects):
    bpy.data.objects.remove(obj, do_unlink=True)
bpy.data.collections.remove(cutters)

# What shows through the holes: a dark patch inside the loop behind them (a worn belt has the body behind it; through
# the holes the photos show the tan cut walls and darkness, never the red of the far side).
BACK_DARK = P.material("LBP_Backing", (0.012, 0.012, 0.014), roughness=0.9)


def backing(bm):
    a0, a1 = angle_at_x(bx(1.3)), angle_at_x(bx(3.4)) if bx(3.4) < A * 0.99 else -0.05
    sec = section(-SUEDE_T - 0.07, -SUEDE_T - 0.03, H * 0.82, 0.01)
    rings = []
    count = 40
    for i in range(count):
        a = a0 + (a1 - a0) * i / (count - 1)
        p, n = loop_point(a)
        rings.append([bm.verts.new(p + n * o + Vector((0, 0, z))) for o, z in sec])
    m = len(sec)
    for i in range(count - 1):
        for k in range(m):
            bm.faces.new((rings[i][k], rings[i][(k + 1) % m], rings[i + 1][(k + 1) % m], rings[i + 1][k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])


B.piece("LeverBeltPremium_Backing", BACK_DARK, backing)

# ---------------------------------------------------------------- the lever (flat, on the front)
SURFACE_A = -(BB + 2 * T + GAP)  # the front face of end A at the middle of the front


def slab(bm, x0h, x1h, ztop_h, zbot_h, back_y, thick, bevel):
    """A rounded slab from x0h..x1h (in H from the buckle's left end), ztop_h..zbot_h (in H), its back at back_y."""
    x0, x1 = bx(x0h), bx(x1h)
    zt, zb = ztop_h * H, zbot_h * H
    P.rounded_box(bm, Vector(((x0 + x1) / 2, back_y - thick / 2, (zt + zb) / 2)), (x1 - x0, thick, zt - zb), bevel)


BASE_T, BORDER_T, BODY_T, ARM_T = 0.045, 0.028, 0.082, 0.06  # (body only just prouder than the border: one casting)
BASE_BACK = SURFACE_A + 0.005


def base(bm):
    slab(bm, 0.0, 0.76, 0.30, -0.33, BASE_BACK, BASE_T, 0.05)
    front = BASE_BACK - BASE_T + 0.004
    # the raised border round the recessed panel: top, bottom, left (open on the right, where the body meets it)
    slab(bm, 0.0, 0.76, 0.30, 0.15, front, BORDER_T, 0.03)
    slab(bm, 0.0, 0.76, -0.18, -0.33, front, BORDER_T, 0.03)
    slab(bm, 0.0, 0.1, 0.30, -0.33, front, BORDER_T, 0.03)


B.piece("LeverBeltPremium_Base", METAL, base)

BODY_BACK = SURFACE_A + 0.005


def body(bm):
    slab(bm, 0.70, 1.52, 0.29, -0.33, BODY_BACK, BODY_T, 0.035)


B.piece("LeverBeltPremium_Body", METAL, body)

ARM_BACK = BODY_BACK - BODY_T + 0.004


def arm(bm):
    slab(bm, 1.04, 1.92, 0.15, -0.235, ARM_BACK, ARM_T, 0.05)


B.piece("LeverBeltPremium_Arm", METAL, arm)
ARM_FRONT = ARM_BACK - ARM_T
B.piece("LeverBeltPremium_TabGroove", METAL_DARK,
        lambda bm: slab(bm, 1.06, 1.42, 0.06, -0.14, ARM_FRONT + 0.003, 0.008, 0.035))
B.piece("LeverBeltPremium_Tab", METAL,
        lambda bm: slab(bm, 1.08, 1.4, 0.04, -0.12, ARM_FRONT - 0.003, 0.016, 0.03))

PANEL_FRONT = BASE_BACK - BASE_T
B.piece("LeverBeltPremium_BadgeRim", BRIGHT,
        lambda bm: slab(bm, 0.18, 0.68, 0.075, -0.155, PANEL_FRONT + 0.002, 0.014, 0.12))
B.piece("LeverBeltPremium_Badge", METAL_DARK,
        lambda bm: slab(bm, 0.21, 0.65, 0.05, -0.13, PANEL_FRONT, 0.018, 0.1))
B.piece("LeverBeltPremium_BadgeText", BRIGHT,
        lambda bm: B.add_text(bm, P.BRAND, 0.1, 0.008,
                              P.on_front((bx(0.43), 0, 0), PANEL_FRONT - 0.018, -0.04 * H)), smooth=False)

os.makedirs(os.path.dirname(OUT), exist_ok=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
print("BUILT", os.path.abspath(OUT), len(bpy.data.objects), "objects", len(leather.data.polygons), "leather faces",
      [m.name for m in leather.data.materials])
