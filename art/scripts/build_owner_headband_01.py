# The Gym Owner's headband (user 2026-12-02: "Make ur own headband"), from References/Coach Concepts/GymOwner_Turnaround:
# a red sweatband with a thin navy stripe along the top, a black CENTRAL patch on the front, tied at the back in a knot
# with two tails hanging down.
#
# Fitted to the head the game really shows: the Owner's standard head at HeadScale 1.21 (a 1.447 x 1.456 x 1.450 part)
# drawn as a CLASSIC head shape (MeetFigures.coachHead). Measured in Studio 2026-12-02 with marker grids: a cylinder of
# radius ~0.724, straight sides up to 0.475 above the middle, then a rounded edge (radius ~0.255) to the flat top at
# 0.728; the face drawing's eyebrows reach 0.41. So the band runs 0.43 to 0.61, over the forehead where it starts to
# round, following that curve with a small gap.
#
# Units: 1 Blender unit = 1 stud; the HEAD'S CENTRE is the origin, Z up, the face toward -Y. The tiny "Headband_HeadRef"
# cube marks the head's centre: the game welds every piece to the head by its offset from that cube, so no axis maths.
# Each piece is one MeshPart, coloured in the game by its name (CoachLookConfig).
#
#   blender -b --python art/scripts/build_owner_headband_01.py
#   -> art/blender/CoachHeadband_01.blend, art/exports/CoachHeadband01_Owner.glb (then check_models.py)
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as H  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BLEND = os.path.join(ROOT, "blender", "CoachHeadband_01.blend")
GLB = os.path.join(ROOT, "exports", "CoachHeadband01_Owner.glb")

# The head (measured, see the top).
R = 0.724
STRAIGHT_TO = 0.475
CORNER = 0.255

# The band.
GAP = 0.008          # off the skin, so nothing flickers
THICK = 0.05         # a thick terry sweatband, like the sheet
Z_LOW, Z_STRIPE, Z_HIGH = 0.43, 0.575, 0.61
SEGMENTS = 56


def head_r(z):
    if z <= STRAIGHT_TO:
        return R
    dz = min(z - STRAIGHT_TO, CORNER)
    return R - CORNER + math.sqrt(CORNER * CORNER - dz * dz)


def band_outline(z0, z1, round_low, round_high, steps=6):
    """(r, z) outline of a band slice between z0 and z1 hugging the head, outer edges rounded where asked."""
    inner = [(head_r(z0 + (z1 - z0) * i / steps) + GAP, z0 + (z1 - z0) * i / steps) for i in range(steps + 1)]
    outer = []
    for i in range(steps, -1, -1):
        z = z0 + (z1 - z0) * i / steps
        t = THICK
        edge = 0.018
        if round_high and z1 - z < edge:
            t -= (edge - (z1 - z)) * 0.9
        if round_low and z - z0 < edge:
            t -= (edge - (z - z0)) * 0.9
        outer.append((head_r(z) + GAP + t, z))
    return inner + outer


def outer_r(z):
    return head_r(z) + GAP + THICK


def mapped(bm, build_flat, place):
    """Builds a flat piece in (x, up, depth) and wraps it onto the band with place()."""
    tmp = bmesh.new()
    build_flat(tmp)
    for v in tmp.verts:
        v.co = place(v.co.x, v.co.y, v.co.z)
    H._merge(bm, tmp)


def curved_slab(bm, w, h, t, corner, place, cols=16, rows=3):
    """A rounded-corner slab (w x h, t deep) built as a grid, so it really follows a curved surface when wrapped
    with place(x, up, depth) (a flat panel bent round only at its edges would cut a chord and sink in the middle)."""
    tmp = bmesh.new()

    def half_width(up):
        # the corners: the row's width shrinks along a quarter circle near the top and bottom edges
        d = h / 2 - abs(up)
        if d >= corner:
            return w / 2
        return w / 2 - corner + math.sqrt(max(corner * corner - (corner - d) ** 2, 0.0))

    ups = [-h / 2 + h * j / rows for j in range(rows + 1)]
    ups = sorted(set(ups + [-h / 2 + corner * f for f in (0.3, 0.7)] + [h / 2 - corner * f for f in (0.3, 0.7)]))
    grids = []
    for depth in (0.0, t):
        grid = []
        for up in ups:
            hw = half_width(up)
            grid.append([tmp.verts.new(place(-hw + 2 * hw * i / cols, up, depth)) for i in range(cols + 1)])
        grids.append(grid)
    back, front = grids
    nr = len(ups)
    for j in range(nr - 1):
        for i in range(cols):
            tmp.faces.new((front[j][i], front[j][i + 1], front[j + 1][i + 1], front[j + 1][i]))
            tmp.faces.new((back[j][i], back[j + 1][i], back[j + 1][i + 1], back[j][i + 1]))
    ring_f = [front[0][i] for i in range(cols + 1)] + [front[j][cols] for j in range(1, nr)] + \
             [front[nr - 1][i] for i in range(cols - 1, -1, -1)] + [front[j][0] for j in range(nr - 2, 0, -1)]
    ring_b = [back[0][i] for i in range(cols + 1)] + [back[j][cols] for j in range(1, nr)] + \
             [back[nr - 1][i] for i in range(cols - 1, -1, -1)] + [back[j][0] for j in range(nr - 2, 0, -1)]
    n = len(ring_f)
    for k in range(n):
        tmp.faces.new((ring_b[k], ring_b[(k + 1) % n], ring_f[(k + 1) % n], ring_f[k]))
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def strip(bm, path, width, thick):
    """A ribbon along `path` (points), `width` wide across X-ish, `thick` deep, closed at both ends."""
    tmp = bmesh.new()
    rings = []
    for i, p in enumerate(path):
        a = path[max(i - 1, 0)]
        b = path[min(i + 1, len(path) - 1)]
        along = (Vector(b) - Vector(a)).normalized()
        across = Vector((1, 0, 0))
        across = (across - along * across.dot(along)).normalized()
        depth = along.cross(across).normalized()
        w = width[i] if isinstance(width, (list, tuple)) else width
        c = Vector(p)
        ring = [tmp.verts.new(c + across * sx * w / 2 + depth * sy * thick / 2)
                for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        rings.append(ring)
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(4):
            tmp.faces.new((r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]))
    tmp.faces.new(rings[0][::-1])
    tmp.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def main():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    b = H.Builder("Headband")
    red = H.material("Headband_Red", (0.80, 0.08, 0.10))
    navy = H.material("Headband_Navy", (0.06, 0.08, 0.22))
    black = H.material("Headband_Black", (0.02, 0.02, 0.025))
    white = H.material("Headband_White", (0.95, 0.95, 0.95))

    b.piece("Headband_Band", red, lambda bm: H.lathe_z(bm, band_outline(Z_LOW, Z_STRIPE, True, False), SEGMENTS))
    b.piece("Headband_Stripe", navy, lambda bm: H.lathe_z(bm, band_outline(Z_STRIPE, Z_HIGH, False, True, 3),
                                                          SEGMENTS))

    # The CENTRAL patch on the front, wrapped round the band.
    z_mid = (Z_LOW + Z_STRIPE) / 2
    r_front = outer_r(z_mid)
    patch_w, patch_h, patch_t = 0.44, 0.115, 0.014

    def wrap(r, z):
        def place(x, up, depth):
            a = x / r
            rr = r + depth
            return Vector((rr * math.sin(a), -rr * math.cos(a), z + up))
        return place

    # A white rim (a slightly bigger white slab) under the black patch, like the sheet's label. Both start just under
    # the band's surface (-0.004) so no gap shows at their edges; r_front is the band's outer radius at the patch's
    # LOWEST edge (the band only gets narrower higher up), so nothing pokes through.
    r_front = outer_r(z_mid - 0.06)
    rim_t = 0.010
    b.piece("Headband_PatchRim", white, lambda bm: curved_slab(
        bm, patch_w + 0.024, patch_h + 0.022, rim_t + 0.004, 0.038,
        lambda x, up, depth: wrap(r_front, z_mid)(x, up, depth - 0.004)))
    b.piece("Headband_Patch", black, lambda bm: curved_slab(
        bm, patch_w, patch_h, patch_t + 0.004, 0.03,
        lambda x, up, depth: wrap(r_front, z_mid)(x, up, depth - 0.004)))
    b.piece("Headband_Text", white, lambda bm: b.add_text(
        bm, H.BRAND, 0.07, 0.003, lambda x, up, depth: wrap(r_front, z_mid)(x, up, patch_t - 0.002 + depth)),
        smooth=False)

    # The knot at the back and its two tails.
    r_back = outer_r(z_mid)
    knot_c = Vector((0, r_back + 0.025, z_mid - 0.005))
    b.piece("Headband_Knot", red, lambda bm: H.sphere(bm, knot_c, 0.06, (1.15, 0.7, 1.0), 16, 10))

    def tails(bm):
        for side in (-1, 1):
            path = []
            for i in range(7):
                t = i / 6
                z = knot_c.z - 0.03 - t * 0.36
                x = side * (0.035 + 0.075 * t + 0.02 * math.sin(t * math.pi))
                y = max(head_r(z), R) + GAP + 0.05 + 0.04 * t
                path.append((x, y, z))
            strip(bm, path, [0.075 - 0.01 * (i / 6) for i in range(7)], 0.022)
    b.piece("Headband_Tails", red, tails)

    ref = b.piece("Headband_HeadRef", black, lambda bm: H.box(bm, Vector((0, 0, 0)), (0.02, 0.02, 0.02)), smooth=False)
    assert ref.location.length < 1e-6

    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    bpy.ops.object.select_all(action="DESELECT")
    for o in b.coll.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=GLB, use_selection=True, export_format="GLB", export_yup=True,
                              export_skins=False, export_animations=False, export_morph=False,
                              export_image_format="NONE")
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in b.coll.objects}
    print("[Headband] saved", BLEND, GLB)
    print("[Headband] triangles", tris, "total", sum(tris.values()))


main()
