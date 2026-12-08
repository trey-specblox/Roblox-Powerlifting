"""
build_duffel_shop_01.py: pictures for the rare strongman's Stat Gain Booster shop (user 2026-12-07).

The shop screen is "a look inside a big duffel bag" (the user's reference: a black quilted duffel seen from above,
unzipped, chunky zips round the opening, red trim and stitching, a mesh side pocket, two handles at the top). This is
an ORIGINAL model with the same idea: no copied art, no real brands, the only word is CENTRAL.

  DuffelBagOpen   the open bag straight from above (orthographic), filling a 16:9 frame. The lining inside is calm and
                  dark (charcoal, subtle red piping) and mostly empty: the game draws its cards and buttons on it.
                  Lining (world units, frame = 16 x 9, x -8..8, y -4.5..4.5):
                    opening     x -6.8..6.8, y -3.15..2.75
                    category    x -6.6..-4.5 (a faint red piping seam at x -4.35 marks the column)
                    card area   x -4.3..6.7, y -2.9..2.5 (about 70% x 60% of the frame), left clear
                    mesh pocket bottom-left corner of the lining (x -6.55..-4.55, y -3.08..-1.92)
  BoosterSmall / BoosterBig / BoosterHuge
                  "EXPERIMENT 861", the boosters the strongman sells: glowing lab glass (a fun game potion): a tiny
                  test tube in a wooden holder green +15% (EXP 861), a medium conical flask blue +30% (EXP 862), a
                  large conical flask gold +50% with a crown (EXP 863); corks, white labels with CENTRAL. (The first version's supplement tubs were
                  replaced 2026-12-07.) Never pills, needles, dosage marks, skulls or hazard signs (Roblox rules).
                  Icons: one shared camera framing so the sizes show, a soft glow halo added round each flask.

Rendered pictures only: nothing here is exported or uploaded as a Roblox mesh (check_models.py still runs on the file).
Object names "<Item>_<Piece>", one material each; built with prop_helpers.Builder (checks every piece's faces).

Run (Blender MUST use --gpu-backend opengl here: the Vulkan default crashes when rendering; TEMP/TMP on D:):
  blender --gpu-backend opengl -b --factory-startup --python art/scripts/build_duffel_shop_01.py -- build
      -> art/blender/DuffelShop_01.blend
  blender -b art/blender/DuffelShop_01.blend --python art/scripts/check_models.py      (must say CHECK PASSED)
  blender --gpu-backend opengl -b art/blender/DuffelShop_01.blend --python art/scripts/build_duffel_shop_01.py -- render
      -> art/images/DuffelShop/DuffelBag_Background.png (1920x1080, opaque) + DuffelBag_Background_720.png,
         Booster_Small.png / Booster_Big.png / Booster_Huge.png (512x512, transparent)
  blender --gpu-backend opengl -b --factory-startup --python art/scripts/build_duffel_shop_01.py -- preview
      -> art/images/DuffelShop/_preview.png (the background with the three icons where the cards go; approval only)
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

BLEND = os.path.join(ROOT, "art", "blender", "DuffelShop_01.blend")
IMAGES = os.path.join(ROOT, "art", "images", "DuffelShop")
MODE = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "build"


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def rgb(r, g, b):
    return (linear(r), linear(g), linear(b))


# ---------------------------------------------------------------------------------------------------------- materials
def _nodes(mat):
    nt = mat.node_tree
    return nt, next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def _math(nt, op, a, b=None):
    n = nt.nodes.new("ShaderNodeMath")
    n.operation = op
    for i, v in enumerate((a, b)):
        if v is None:
            continue
        if isinstance(v, (int, float)):
            n.inputs[i].default_value = v
        else:
            nt.links.new(v, n.inputs[i])
    return n.outputs[0]


def _mix_colour(nt, factor, a, b):
    n = nt.nodes.new("ShaderNodeMix")
    n.data_type = "RGBA"
    nt.links.new(factor, n.inputs["Factor"] if "Factor" in n.inputs else n.inputs[0])
    ins = [i for i in n.inputs if i.type == "RGBA"]
    ins[0].default_value = (*a, 1)
    ins[1].default_value = (*b, 1)
    return next(o for o in n.outputs if o.type == "RGBA")


def _coords(nt):
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    return tc, sep


def _bump(nt, bsdf, height, strength, distance):
    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = strength
    bump.inputs["Distance"].default_value = distance
    nt.links.new(height, bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])


def _noise(nt, tc, scale, detail=6.0):
    n = nt.nodes.new("ShaderNodeTexNoise")
    n.inputs["Scale"].default_value = scale
    n.inputs["Detail"].default_value = detail
    nt.links.new(tc.outputs["Object"], n.inputs["Vector"])
    return n.outputs["Fac"]


def _diamonds(nt, sep, cells):
    """|sin(pi u)| * |sin(pi v)| on a 45-degree grid: 1 in the middle of each diamond, 0 on its seams."""
    x, y = sep.outputs["X"], sep.outputs["Y"]
    u = _math(nt, "MULTIPLY", _math(nt, "ADD", x, y), cells)
    v = _math(nt, "MULTIPLY", _math(nt, "SUBTRACT", x, y), cells)
    su = _math(nt, "ABSOLUTE", _math(nt, "SINE", _math(nt, "MULTIPLY", u, math.pi)))
    sv = _math(nt, "ABSOLUTE", _math(nt, "SINE", _math(nt, "MULTIPLY", v, math.pi)))
    return _math(nt, "MULTIPLY", su, sv)


def quilted(name, base, cells=1.55, roughness=0.42):
    """Padded black bag fabric: diamond quilting (puffy cells, dark seams) and a fine leather grain."""
    mat = H.material(name, base, roughness=roughness)
    nt, bsdf = _nodes(mat)
    tc, sep = _coords(nt)
    pillow = _math(nt, "POWER", _diamonds(nt, sep, cells), 0.45)
    grain = _noise(nt, tc, 70.0)
    height = _math(nt, "ADD", pillow, _math(nt, "MULTIPLY", grain, 0.08))
    _bump(nt, bsdf, height, 0.75, 0.06)
    seam = _math(nt, "POWER", pillow, 0.35)
    nt.links.new(_mix_colour(nt, seam, tuple(c * 0.35 for c in base), base), bsdf.inputs["Base Color"])
    return mat


def fabric(name, base, roughness=0.8, weave=90.0, strength=0.25):
    """Woven fabric: a fine noise grain (lining, zip tape, handles)."""
    mat = H.material(name, base, roughness=roughness)
    nt, bsdf = _nodes(mat)
    tc, _ = _coords(nt)
    _bump(nt, bsdf, _noise(nt, tc, weave, 4.0), strength, 0.02)
    return mat


def leather(name, base, roughness=0.5):
    mat = H.material(name, base, roughness=roughness)
    nt, bsdf = _nodes(mat)
    tc, _ = _coords(nt)
    _bump(nt, bsdf, _noise(nt, tc, 45.0), 0.18, 0.02)
    return mat


def mesh_net(name, strand, backing, cells=7.0):
    """The side pocket's mesh: black strands in a diamond net over a dark red backing."""
    mat = H.material(name, strand, roughness=0.6)
    nt, bsdf = _nodes(mat)
    tc, sep = _coords(nt)
    hole = _math(nt, "GREATER_THAN", _diamonds(nt, sep, cells), 0.3)
    nt.links.new(_mix_colour(nt, hole, strand, backing), bsdf.inputs["Base Color"])
    _bump(nt, bsdf, _math(nt, "SUBTRACT", 1.0, hole), 0.5, 0.02)
    return mat


def rubber_floor(name):
    mat = H.material(name, rgb(22, 22, 24), roughness=0.9)
    nt, bsdf = _nodes(mat)
    tc, _ = _coords(nt)
    fleck = _math(nt, "GREATER_THAN", _noise(nt, tc, 160.0, 2.0), 0.68)
    nt.links.new(_mix_colour(nt, fleck, rgb(22, 22, 24), rgb(60, 60, 64)), bsdf.inputs["Base Color"])
    return mat


# ----------------------------------------------------------------------------------------------- shape helpers
def rrect_path(cx, cy, hx, hy, r, seg=14):
    """A rounded rectangle, anticlockwise: [(point, outward normal)] (2D Vectors)."""
    out = []
    corners = [((cx + hx - r, cy + hy - r), 0), ((cx - hx + r, cy + hy - r), 90),
               ((cx - hx + r, cy - hy + r), 180), ((cx + hx - r, cy - hy + r), 270)]
    for (ccx, ccy), a0 in corners:
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            n = Vector((math.cos(a), math.sin(a)))
            out.append((Vector((ccx, ccy)) + n * r, n))
    return out


def resample(path, d, pitch):
    """Evenly spaced points along the path pushed out by d: [(point, tangent, normal)]."""
    pts = [(p + n * d, n) for p, n in path]
    seglen = [(pts[(i + 1) % len(pts)][0] - pts[i][0]).length for i in range(len(pts))]
    total = sum(seglen)
    count = max(1, round(total / pitch))
    step = total / count
    out, i, acc = [], 0, 0.0
    for k in range(count):
        s = k * step
        while acc + seglen[i] < s:
            acc += seglen[i]
            i += 1
        t = (s - acc) / seglen[i] if seglen[i] else 0.0
        p0, n0 = pts[i]
        p1, n1 = pts[(i + 1) % len(pts)]
        p = p0.lerp(p1, t)
        n = n0.lerp(n1, t).normalized()
        tangent = Vector((-n.y, n.x))
        out.append((p, tangent, n))
    return out


def _outward(tmp):
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])


def sweep(bm, path, profile, caps=False):
    """Sweeps a (d, z) profile round a closed path (d = outward offset). A closed profile makes a ring; caps=True
    treats the profile as open and closes its first and last loops with flat faces (a solid with a filled middle)."""
    tmp = bmesh.new()
    rings = [[tmp.verts.new((p.x + n.x * d, p.y + n.y * d, z)) for d, z in profile] for p, n in path]
    np_, nk = len(rings), len(profile)
    kmax = nk if not caps else nk - 1
    for i in range(np_):
        a, b = rings[i], rings[(i + 1) % np_]
        for k in range(kmax):
            k1 = (k + 1) % nk
            tmp.faces.new((a[k], b[k], b[k1], a[k1]))
    if caps:
        tmp.faces.new([r[0] for r in rings])
        tmp.faces.new([r[-1] for r in rings])
    bmesh.ops.remove_doubles(tmp, verts=tmp.verts[:], dist=1e-6)
    _outward(tmp)
    H._merge(bm, tmp)


def circle_profile(radius, centre_d, centre_z, sides=8):
    return [(centre_d + radius * math.cos(2 * math.pi * k / sides), centre_z + radius * math.sin(2 * math.pi * k / sides))
            for k in range(sides)]


def along(bm, samples, size, z, offset=0.0):
    """One box per sample (size = along, across, height), standing on z, pushed out by offset."""
    for p, t, n in samples:
        c = p + n * offset
        rot = Matrix.Rotation(math.atan2(t.y, t.x), 4, "Z")
        H.box(bm, Vector((c.x, c.y, z + size[2] / 2)), size, rot)


def flat_place(cx, cy, z):
    """place() for text lying on a face that looks straight up (+Z), reading along +X."""
    def place(x, up, depth):
        return Vector((cx + x, cy + up, z + depth))
    return place


def cyl_place(centre, radius, z_mid, facing):
    """place() for a label graphic wrapped round a vertical cylinder, centred at angle `facing` (0 = -Y front)."""
    def place(x, up, depth):
        a = facing + x / radius
        r = radius + depth
        return Vector((centre[0] + r * math.sin(a), centre[1] - r * math.cos(a), z_mid + up))
    return place


def fitted_text(bm, font, text, max_w, max_h, depth, place, shear=0.0):
    """Text (Montserrat Black) scaled to fit max_w x max_h, centred, standing `depth` proud (0..depth), italic by
    `shear`; place(x, up, depth) puts it on the surface."""
    curve = bpy.data.curves.new("_text", "FONT")
    curve.body = text
    curve.font = font
    curve.size = 1.0
    curve.extrude = 1.0
    curve.resolution_u = 4
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    obj = bpy.data.objects.new("_text", curve)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(curve)
    tmp = bmesh.new()
    tmp.from_mesh(mesh)
    bpy.data.meshes.remove(mesh)
    xs = [v.co.x for v in tmp.verts]
    ys = [v.co.y for v in tmp.verts]
    w, h = max(xs) - min(xs), max(ys) - min(ys)
    s = min(max_w / (w + abs(shear) * h), max_h / h)
    cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    for v in tmp.verts:
        x, y = (v.co.x - cx) * s, (v.co.y - cy) * s
        v.co = place(x + shear * y, y, (v.co.z + 1.0) / 2 * depth)
    H._merge(bm, tmp)


def prism(bm, outline, depth, place, steps=1):
    """A flat 2D outline [(x, up)] extruded 0..depth and laid on a surface by place (small shapes only)."""
    tmp = bmesh.new()
    back = [tmp.verts.new(place(x, u, 0.0)) for x, u in outline]
    front = [tmp.verts.new(place(x, u, depth)) for x, u in outline]
    tmp.faces.new(back)
    tmp.faces.new(front)
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        tmp.faces.new((back[i], back[j], front[j], front[i]))
    _outward(tmp)
    H._merge(bm, tmp)


def bent_tag(bm, width, height, depth, place, slant=0.22, columns=24):
    """A slanted tag (parallelogram, the game's UI tag shape) built in columns so it bends round a cylinder."""
    tmp = bmesh.new()
    cols = []
    for i in range(columns + 1):
        x = -width / 2 + width * i / columns
        cols.append([tmp.verts.new(place(x + slant * u, u, d)) for u, d in
                     ((-height / 2, 0.0), (height / 2, 0.0), (height / 2, depth), (-height / 2, depth))])
    for i in range(columns):
        a, b = cols[i], cols[i + 1]
        for k in range(4):
            k1 = (k + 1) % 4
            tmp.faces.new((a[k], b[k], b[k1], a[k1]))
    tmp.faces.new(cols[0])
    tmp.faces.new(cols[-1])
    _outward(tmp)
    H._merge(bm, tmp)


# ------------------------------------------------------------------------------------------------------- the bag
def build_bag():
    B = H.Builder("DuffelBagOpen")
    BLACK = quilted("DB_QuiltBlack", rgb(30, 30, 33))
    LIP = leather("DB_LipBlack", rgb(24, 24, 27), roughness=0.45)
    LINING = fabric("DB_Lining", rgb(30, 30, 34), roughness=0.9, weave=110.0, strength=0.2)
    TAPE = fabric("DB_ZipTape", rgb(14, 14, 16), roughness=0.7, weave=160.0, strength=0.3)
    STEEL = H.material("DB_ZipSteel", rgb(132, 135, 142), metallic=0.9, roughness=0.36)
    RED = leather("DB_RedTrim", rgb(176, 16, 22), roughness=0.45)
    THREAD = H.material("DB_RedThread", rgb(225, 40, 40), roughness=0.75)
    PIPING_DIM = H.material("DB_LiningPiping", rgb(110, 16, 18), roughness=0.6)
    WEBBING = fabric("DB_Webbing", rgb(20, 20, 22), roughness=0.65, weave=120.0, strength=0.35)
    WHITE = H.material("DB_LogoWhite", rgb(240, 240, 240), roughness=0.45)
    NET = mesh_net("DB_MeshNet", rgb(12, 12, 14), rgb(120, 14, 18))
    FLOOR = rubber_floor("DB_RubberFloor")

    TOP = 1.6  # the bag's top face
    body = rrect_path(0.0, 0.025, 7.87, 4.33, 1.3, seg=18)
    opening = rrect_path(0.0, -0.2, 6.8, 2.95, 0.85, seg=16)

    B.piece("DuffelShop_Floor", FLOOR, lambda bm: H.box(bm, Vector((0, 0, -0.05)), (19.0, 11.0, 0.1)), smooth=False)
    # the padded body: flat top, a fat rounded edge all round (the quilting is in the material)
    B.piece("DuffelBag_Body", BLACK, lambda bm: sweep(bm, body, [
        (-1.2, TOP), (-0.45, TOP), (-0.27, TOP - 0.02), (-0.12, TOP - 0.08), (-0.02, TOP - 0.2), (0.05, TOP - 0.4),
        (0.08, TOP - 0.7), (0.06, 0.4), (0.0, 0.12), (-0.12, 0.0), (-1.2, 0.0)], caps=True))
    # the lining (the inside floor of the open bag): calm, dark, mostly empty
    B.piece("DuffelBag_Lining", LINING, lambda bm: H.rounded_box(bm, Vector((0, -0.2, TOP - 0.045)), (13.7, 6.0, 0.11),
                                                                 0.9, segments=16))
    # the padded lip round the opening: a sloped inner wall (shows the depth from above) and a flat top for the zip
    B.piece("DuffelBag_Lip", LIP, lambda bm: sweep(bm, opening, [
        (-0.02, TOP - 0.02), (0.02, TOP + 0.1), (0.1, TOP + 0.23), (0.2, TOP + 0.32), (0.28, TOP + 0.35),
        (0.55, TOP + 0.35), (0.63, TOP + 0.31), (0.68, TOP + 0.2), (0.7, TOP + 0.02), (0.7, TOP - 0.02)]))
    LIPTOP = TOP + 0.35
    B.piece("DuffelBag_ZipTape", TAPE, lambda bm: sweep(bm, opening, [
        (0.24, LIPTOP - 0.01), (0.56, LIPTOP - 0.01), (0.56, LIPTOP + 0.015), (0.24, LIPTOP + 0.015)]))
    # chunky silver teeth all round the opening (one row: the lid's row went with the flap)
    teeth = resample(opening, 0.36, 0.13)
    B.piece("DuffelBag_ZipTeeth", STEEL, lambda bm: along(bm, teeth, (0.075, 0.2, 0.055), LIPTOP + 0.012), smooth=False)
    # red piping on the lip's outer edge and round the body's top edge
    B.piece("DuffelBag_PipingRim", RED, lambda bm: sweep(bm, opening, circle_profile(0.045, 0.62, LIPTOP - 0.04)))
    B.piece("DuffelBag_PipingOuter", RED, lambda bm: sweep(bm, body, circle_profile(0.045, -0.42, TOP - 0.005)))
    # the lining's subtle red piping: a seam ring just inside the wall and the category column's seam on the left
    B.piece("DuffelBag_PipingLining", PIPING_DIM, lambda bm: (
        sweep(bm, rrect_path(0.0, -0.2, 6.45, 2.6, 0.55, seg=12), circle_profile(0.028, 0.0, TOP + 0.005, sides=6)),
        H.cylinder(bm, Vector((-4.35, -0.2, TOP + 0.005)), 0.028, 5.2, axis="Y", segments=6)))
    # red stitching: a dashed row just outside the outer piping and one along the lip's outer foot
    stitch_body = resample(body, -0.27, 0.15)
    stitch_lip = resample(opening, 0.82, 0.15)
    B.piece("DuffelBag_StitchingOuter", THREAD, lambda bm: along(bm, stitch_body, (0.075, 0.022, 0.014), TOP - 0.004),
            smooth=False)
    B.piece("DuffelBag_StitchingLip", THREAD, lambda bm: along(
        bm, [s for s in stitch_lip if 1.5 < abs(s[0].x) < 5.4 or (s[0].y < 0 and abs(s[0].x) < 5.4)], (0.075, 0.022, 0.014), TOP - 0.004),
        smooth=False)

    # two zip sliders pulled to the top corners, red pull tabs lying out on the band
    def sliders(bm, part):
        for side in (1, -1):
            a = math.radians(45 if side > 0 else 135)
            n = Vector((math.cos(a), math.sin(a)))
            corner = Vector((side * (6.8 - 0.85), -0.2 + 2.95 - 0.85))
            p = corner + n * (0.85 + 0.36)
            rot = Matrix.Rotation(a, 4, "Z")
            if part == "slider":
                H.rounded_box(bm, Vector((p.x, p.y, LIPTOP + 0.09)), (0.3, 0.34, 0.12), 0.04, segments=2, rotation=rot)
                q = p + n * 0.24
                H.torus(bm, (q.x, q.y, LIPTOP + 0.1), 0.07, 0.022, plane="XY", segments=16, sides=6)
            else:
                q = p + n * 0.52
                H.rounded_box(bm, Vector((q.x, q.y, LIPTOP + 0.06)), (0.46, 0.17, 0.045), 0.03, segments=2,
                              rotation=rot)
    B.piece("DuffelBag_ZipSliders", STEEL, lambda bm: sliders(bm, "slider"))
    B.piece("DuffelBag_ZipPulls", RED, lambda bm: sliders(bm, "pull"))

    # two webbing handles sewn to the top band, looping up out of the frame
    def handles(bm):
        for xc in (-3.4, 3.4):
            tmp = bmesh.new()
            H.torus(tmp, (xc, 3.78, TOP + 0.12), 0.9, 0.2, plane="XY", segments=28, sides=10, arc=math.pi, start=0.0)
            bmesh.ops.scale(tmp, vec=(1, 1, 0.55), space=Matrix.Translation((-xc, -3.78, -(TOP + 0.12))),
                            verts=tmp.verts[:])
            H._merge(bm, tmp)
    B.piece("DuffelBag_Handles", WEBBING, handles)
    B.piece("DuffelBag_HandleTabs", RED, lambda bm: [
        H.rounded_box(bm, Vector((x, 3.72, TOP + 0.04)), (0.56, 0.62, 0.08), 0.1, segments=3)
        for x in (-4.3, -2.5, 2.5, 4.3)])
    # box-and-cross stitches on the tabs
    def tab_stitches(bm):
        for x in (-4.3, -2.5, 2.5, 4.3):
            c = Vector((x, 3.72, TOP + 0.08))
            for (dx, dy, ln, ang) in ((0, 0.2, 0.38, 0), (0, -0.2, 0.38, 0), (0.18, 0, 0.42, 90), (-0.18, 0, 0.42, 90),
                                      (0, 0, 0.5, 49), (0, 0, 0.5, -49)):
                H.box(bm, c + Vector((dx, dy, 0.006)), (ln, 0.022, 0.012), Matrix.Rotation(math.radians(ang), 4, "Z"))
    B.piece("DuffelBag_TabStitches", THREAD, tab_stitches, smooth=False)
    # the CENTRAL patch on the top flap, between the handles
    B.piece("DuffelBag_Patch", RED, lambda bm: H.rounded_box(bm, Vector((0, 3.74, TOP + 0.035)), (2.5, 0.5, 0.07), 0.12,
                                                             segments=4))
    B.piece("DuffelBag_PatchBorder", THREAD, lambda bm: sweep(bm, rrect_path(0, 3.74, 1.16, 0.18, 0.06, seg=4),
                                                              [(-0.012, TOP + 0.07), (0.012, TOP + 0.07),
                                                               (0.012, TOP + 0.082), (-0.012, TOP + 0.082)]))
    B.piece("DuffelBag_PatchLogo", WHITE, lambda bm: fitted_text(bm, B.font, H.BRAND, 1.95, 0.26, 0.02,
                                                                 flat_place(0, 3.74, TOP + 0.07)), smooth=False)
    # the mesh side pocket in the lining's bottom-left corner, with a red elastic band along its top
    B.piece("DuffelBag_MeshPocket", NET, lambda bm: H.rounded_box(bm, Vector((-5.55, -2.5, TOP + 0.08)),
                                                                   (2.0, 1.15, 0.16), 0.07, segments=3))
    B.piece("DuffelBag_PocketBand", RED, lambda bm: H.rounded_box(bm, Vector((-5.55, -1.93, TOP + 0.11)),
                                                                   (2.04, 0.18, 0.22), 0.06, segments=3))
    B.piece("DuffelBag_PocketStitches", THREAD, lambda bm: [
        H.box(bm, Vector((-6.5 + 0.12 * i, -1.93, TOP + 0.226)), (0.07, 0.02, 0.012)) for i in range(17)], smooth=False)


# ---------------------------------------------------------------------------------------------------- the flasks
# EXPERIMENT 861 (user 2026-12-07: the boosters are lab flasks, not tubs; "Glowing flask by the way"): a fun game
# potion, never medicine: no pills, needles, dosage marks, skulls or hazard signs. Glass, bright glowing liquid,
# a cork, a small white label (a coloured band with CENTRAL, "EXP 861", the percent), glowing bubbles.
#   BoosterSmall  a tiny test tube in a wooden holder (the label on the holder), green, +15%, EXP 861
#   BoosterBig    a medium conical (Erlenmeyer) flask, blue, +30%, EXP 862
#   BoosterHuge   a large conical flask, gold/orange, +50%, a little gold crown on the label, EXP 863
# The three icons share ONE camera framing (set on the large flask), so the sizes show.
FACING = math.radians(-24)  # the label faces the icon camera


def round_flask_outline(R, rn, neck, lip):
    """Outer glass of a round-bottom flask (a ball of radius R on z = 0, a neck of radius rn), bottom to top."""
    t1 = math.acos(rn / R)
    pts = [(0.0, 0.0)]
    for k in range(1, 15):
        t = -math.pi / 2 + (t1 + math.pi / 2) * k / 14
        pts.append((R * math.cos(t), R + R * math.sin(t)))
    top = R + R * math.sin(t1) + neck
    pts += [(rn, top - 0.035), (rn * lip, top - 0.03), (rn * lip, top), (0.0, top)]
    return pts


def cone_flask_outline(Rb, Ht, rn, lip):
    """Outer glass of a conical (Erlenmeyer) flask: flat bottom, cone, short neck, a lip; bottom to top."""
    return [(0.0, 0.0), (Rb * 0.93, 0.0), (Rb * 0.99, 0.012 * Ht), (Rb, 0.04 * Ht), (Rb * 0.98, 0.075 * Ht),
            (rn * 1.25, 0.64 * Ht), (rn * 1.04, 0.68 * Ht), (rn, 0.71 * Ht), (rn, 0.955 * Ht),
            (rn * lip, 0.962 * Ht), (rn * lip, Ht), (0.0, Ht)]


def radius_at(outline, z):
    """The outline's radius at height z (outer side, first match from the bottom)."""
    for (r0, z0), (r1, z1) in zip(outline, outline[1:]):
        if z0 <= z <= z1 and z1 > z0:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return outline[-2][0]


def liquid_outline(outline, fill_z, inset):
    pts = [(max(r - inset, 0.0), max(z, inset)) for r, z in outline if z < fill_z]
    pts[0] = (0.0, inset)
    pts.append((radius_at(outline, fill_z) - inset, fill_z))
    pts.append((0.0, fill_z))
    return pts


def surface_place(centre, outline, z_mid, facing, ball=None):
    """place() for a label graphic on the flask: wrapped round a cone (by its radius at each height) or, with
    ball = (R, centre z), round a sphere."""
    if ball:
        R, cz = ball
        e0 = math.asin(max(-1.0, min(1.0, (z_mid - cz) / R)))

        def place(x, up, depth):
            e = e0 + up / R
            a = facing + x / (R * math.cos(e0))
            r = R + depth
            return Vector((centre[0] + r * math.cos(e) * math.sin(a), centre[1] - r * math.cos(e) * math.cos(a),
                           cz + r * math.sin(e)))
        return place
    r_mid = radius_at(outline, z_mid)

    def place(x, up, depth):
        z = z_mid + up
        r = radius_at(outline, z) + depth
        a = facing + x / r_mid
        return Vector((centre[0] + r * math.sin(a), centre[1] - r * math.cos(a), z))
    return place


def bent_panel(bm, width, height, depth, place, cols=16, rows=6):
    """A thin rectangular panel built as a grid, so it follows a curved surface in both directions."""
    tmp = bmesh.new()
    def grid(d):
        return [[tmp.verts.new(place(-width / 2 + width * i / cols, -height / 2 + height * j / rows, d))
                 for j in range(rows + 1)] for i in range(cols + 1)]
    back, front = grid(0.0), grid(depth)
    for i in range(cols):
        for j in range(rows):
            tmp.faces.new((back[i][j], back[i + 1][j], back[i + 1][j + 1], back[i][j + 1]))
            tmp.faces.new((front[i][j], front[i][j + 1], front[i + 1][j + 1], front[i + 1][j]))
    rim = [(i, 0) for i in range(cols)] + [(cols, j) for j in range(rows)] + \
          [(i, rows) for i in range(cols, 0, -1)] + [(0, j) for j in range(rows, 0, -1)]
    for k in range(len(rim)):
        (i0, j0), (i1, j1) = rim[k], rim[(k + 1) % len(rim)]
        tmp.faces.new((back[i0][j0], back[i1][j1], front[i1][j1], front[i0][j0]))
    _outward(tmp)
    H._merge(bm, tmp)


def glass_material(name):
    """Clear glass for a transparent icon: nearly see-through face-on, brighter and more solid at the edges."""
    mat = H.material(name, (0.9, 0.95, 1.0), roughness=0.04)
    nt, bsdf = _nodes(mat)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.35
    edge = _math(nt, "POWER", lw.outputs["Facing"], 2.0)
    nt.links.new(_math(nt, "ADD", _math(nt, "MULTIPLY", edge, 0.6), 0.07), bsdf.inputs["Alpha"])
    for attr, value in (("surface_render_method", "BLENDED"), ("use_transparent_shadow", True)):
        try:
            setattr(mat, attr, value)
        except (AttributeError, TypeError):
            pass
    return mat


def glow_material(name, colour, core=1.9, edge=0.7):
    """The glowing potion: emission in its colour, brightest where it faces the camera."""
    mat = H.material(name, colour, roughness=0.2)
    nt, bsdf = _nodes(mat)
    bsdf.inputs["Emission Color"].default_value = (*colour, 1)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    facing = _math(nt, "SUBTRACT", 1.0, lw.outputs["Facing"])
    nt.links.new(_math(nt, "ADD", _math(nt, "MULTIPLY", facing, core - edge), edge), bsdf.inputs["Emission Strength"])
    return mat


def tube_outline(rt, z0, top, lip):
    """Outer glass of a test tube: a round bottom (a half ball of radius rt from z0) and a straight tube."""
    pts = [(0.0, z0)]
    for k in range(1, 9):
        t = -math.pi / 2 + (math.pi / 2) * k / 8
        pts.append((rt * math.cos(t), z0 + rt + rt * math.sin(t)))
    pts += [(rt, top - 0.03), (rt * lip, top - 0.025), (rt * lip, top), (0.0, top)]
    return pts


FLASKS = [
    # name, base x, kind, liquid colour (glow), label band / percent colour, percent, crown, number
    ("BoosterSmall", 40.0, "tube", rgb(20, 230, 70), rgb(18, 150, 60), "+15%", False, "EXP 861"),
    ("BoosterBig", 44.0, "cone_medium", rgb(20, 110, 255), rgb(22, 92, 210), "+30%", False, "EXP 862"),
    ("BoosterHuge", 48.0, "cone_large", rgb(255, 120, 0), rgb(214, 112, 0), "+50%", True, "EXP 863"),
]
# (user 2026-12-07: the small one is a tiny test tube standing in a wooden block, its label on the block's front so
# it reads at 128 px; each booster has its own number)


def build_flasks():
    B = H.Builder("BoosterFlasks")
    GLASS = glass_material("BF_Glass")
    CORK = leather("BF_Cork", rgb(176, 128, 78), roughness=0.85)
    PAPER = H.material("BF_LabelWhite", rgb(246, 246, 242), roughness=0.55)
    INK = H.material("BF_InkDark", rgb(22, 26, 38), roughness=0.5)
    WHITE = H.material("BF_TextWhite", rgb(255, 255, 255), roughness=0.4)
    GOLD = H.material("BF_CrownGold", rgb(240, 150, 0), roughness=0.35)
    WOOD = leather("BF_HolderWood", rgb(122, 78, 44), roughness=0.6)
    for name, bx, kind, glow, band_rgb, pct, crown, number in FLASKS:
        c = Vector((bx, 0.0, 0.0))
        block = None
        if kind == "tube":
            # a classic long, slim science test tube (user: "make the tube longer, like a science one"): about five
            # times as tall as it is wide, filled most of the way, about as tall as the medium flask
            outline = tube_outline(0.13, 0.08, 1.45, 1.25)
            fill_z, ball = 1.15, None
            block = (0.94, 0.44, 0.4)  # the wooden holder (width, depth, height), turned to face the camera
            label_mid, label_w, label_h = 0.2, 0.84, 0.34
        elif kind == "round":
            R, rn = 0.4, 0.115
            outline = round_flask_outline(R, rn, 0.3, 1.32)
            fill_z, ball = R * 1.22, (R, R)
            label_mid, label_w, label_h = R * 0.92, 0.5, 0.36
        else:
            s = 1.0 if kind == "cone_medium" else 1.36
            Rb, Ht, rn = 0.5 * s, 1.36 * s, 0.135 * s
            outline = cone_flask_outline(Rb, Ht, rn, 1.3)
            fill_z, ball = 0.56 * Ht, None
            label_mid, label_w, label_h = 0.31 * Ht, 0.58 * s, (0.46 if crown else 0.4) * s
        top = outline[-1][1]
        LIQ = glow_material(f"BF_{name}Glow", glow)
        BAND = H.material(f"BF_{name}Band", band_rgb, roughness=0.45)
        PCT = H.material(f"BF_{name}Percent", band_rgb, roughness=0.45)
        BUBBLE = glow_material(f"BF_{name}Bubble", tuple(min(1.0, v * 0.5 + 0.5) for v in glow), core=3.0, edge=1.5)

        B.piece(f"{name}_Glass", GLASS, lambda bm: H.lathe_z(bm, outline, 48, centre=c))
        B.piece(f"{name}_Liquid", LIQ, lambda bm: H.lathe_z(bm, liquid_outline(outline, fill_z, 0.018), 40, centre=c))

        # glowing bubbles: a few rising through the glass above the liquid, a few at the front of the liquid
        def bubbles(bm):
            r_top = radius_at(outline, fill_z)
            for k, (fx, fz, fr) in enumerate(((-0.25, 0.05, 0.05), (0.2, 0.12, 0.035), (0.0, 0.22, 0.03),
                                              (0.3, 0.3, 0.022))):
                z = fill_z + fz * (top - fill_z)
                if z > top - 0.05:
                    continue
                rr = radius_at(outline, z) * 0.6
                H.sphere(bm, c + Vector((fx * rr * 2, -rr * 0.3, z)), fr * (r_top + 0.25), segments=10, rings=6)
            for fx, fz, fr in ((-0.35, 0.35, 0.035), (0.3, 0.6, 0.03), (0.05, 0.8, 0.025)):
                z = fz * fill_z
                rl = radius_at(outline, z) - 0.018
                a = FACING + fx
                H.sphere(bm, c + Vector((rl * math.sin(a), -rl * math.cos(a), z)), fr * (rl + 0.3), segments=10,
                         rings=6)
        B.piece(f"{name}_Bubbles", BUBBLE, bubbles)

        # the cork: a tapered plug in the neck, standing proud of the lip
        cork_r = radius_at(outline, top - 0.01)
        flare = 1.0 if block else 1.08  # (the test tube's cork stays slim)
        B.piece(f"{name}_Cork", CORK, lambda bm: H.lathe_z(bm, [
            (0, top - 0.09), (cork_r * 0.9, top - 0.09), (cork_r * flare, top + 0.01), (cork_r * flare * 1.06, top + 0.1),
            (cork_r * flare * 1.02, top + 0.13), (0, top + 0.13)], 28, centre=c))

        # the label: white, a coloured band on top with CENTRAL, then EXP 861 and the percent
        if block:
            turn = Matrix.Rotation(FACING, 4, "Z")
            bw, bd, bh = block
            B.piece(f"{name}_Holder", WOOD, lambda bm: H.rounded_box(bm, c + Vector((0, 0, bh / 2)), (bw, bd, bh), 0.05,
                                                                    segments=3, rotation=turn))
            right, normal = turn.to_3x3() @ Vector((1, 0, 0)), turn.to_3x3() @ Vector((0, -1, 0))

            def place(z, d=0.0):
                front = c + normal * (bd / 2) + Vector((0, 0, z))
                return lambda x, up, depth: front + right * x + Vector((0, 0, up)) + normal * depth
        else:
            place = lambda z, d=0.0: surface_place(c, outline, z, FACING, ball)  # noqa: E731
        r_off = 0.004
        band_h = label_h * 0.24
        def label_place(z, extra):
            p = place(z)
            return lambda x, up, d: p(x, up, r_off + extra + d)
        B.piece(f"{name}_Label", PAPER, lambda bm: bent_panel(bm, label_w, label_h, 0.006, label_place(label_mid, 0)))
        band_mid = label_mid + label_h / 2 - band_h / 2
        B.piece(f"{name}_LabelBand", BAND, lambda bm: bent_panel(bm, label_w, band_h, 0.004,
                                                                 label_place(band_mid, 0.005)))
        B.piece(f"{name}_Brand", WHITE, lambda bm: fitted_text(bm, B.font, H.BRAND, label_w * 0.7, band_h * 0.55, 0.004,
                                                               label_place(band_mid, 0.009)), smooth=False)
        rest = label_h - band_h  # the white part below the band
        slots = (0.17, 0.45, 0.77) if crown else (None, 0.24, 0.64)  # crown, EXP 861, percent (fractions from below)
        y0 = label_mid - label_h / 2
        def words(bm):
            fitted_text(bm, B.font, number, label_w * 0.8, rest * (0.2 if crown else 0.24), 0.004,
                        label_place(y0 + rest * (1 - slots[1]), 0.006))
        B.piece(f"{name}_ExpText", INK, words, smooth=False)
        B.piece(f"{name}_Percent", PCT, lambda bm: fitted_text(bm, B.font, pct, label_w * 0.8, rest * (0.34 if crown else 0.44), 0.005,
                                                               label_place(y0 + rest * (1 - slots[2]), 0.006),
                                                               shear=0.18), smooth=False)
        if crown:
            cs = rest * 0.26
            crown_outline = [(-0.5, 0.0), (0.5, 0.0), (0.5, 0.18), (0.66, 0.92), (0.27, 0.45), (0.0, 1.0),
                             (-0.27, 0.45), (-0.66, 0.92), (-0.5, 0.18)]
            cz = y0 + rest * (1 - slots[0])
            B.piece(f"{name}_Crown", GOLD, lambda bm: prism(bm, [(x * cs, (u - 0.5) * cs) for x, u in crown_outline],
                                                            0.006, label_place(cz, 0.006)))


# --------------------------------------------------------------------------------------------------- rendering
# (icon lights: the rims sit off to the sides behind; straight behind, a rim showed as a white glare on flat tops)
def set_engine(scene):
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    for e in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        if e in engines:
            scene.render.engine = e
            break
    try:
        scene.eevee.taa_render_samples = 96
    except AttributeError:
        pass
    scene.render.image_settings.file_format = "PNG"
    scene.render.resolution_percentage = 100
    try:
        scene.view_settings.view_transform = "Standard"
        scene.view_settings.look = "None"
    except Exception:
        pass


def clear_rig():
    for ob in list(bpy.data.objects):
        if ob.type in ("CAMERA", "LIGHT"):
            bpy.data.objects.remove(ob, do_unlink=True)


def add_light(scene, name, kind, energy, colour, location, target, size=1.0, size_y=None):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = colour
    if kind == "AREA":
        if size_y:
            data.shape = "RECTANGLE"
            data.size, data.size_y = size, size_y
        else:
            data.size = size
    ob = bpy.data.objects.new(name, data)
    scene.collection.objects.link(ob)
    ob.location = location
    ob.rotation_euler = (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_euler()
    return ob


def show_only(prefixes):
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            keep = any(ob.name.startswith(p) for p in prefixes)
            ob.hide_render = not keep
            ob.hide_viewport = not keep


def render_bag(scene):
    clear_rig()
    show_only(("DuffelBag_", "DuffelShop_"))
    cam_data = bpy.data.cameras.new("BagCamera")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 16.0
    cam_data.clip_end = 100
    cam = bpy.data.objects.new("BagCamera", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0, 0, 30)
    scene.camera = cam
    # soft light from above (a big panel), a gentle key from the top left so the quilting and zip teeth read
    add_light(scene, "BagTopLight", "AREA", 1500, (1.0, 0.98, 0.95), (0, 0, 13), (0, 0, 0), size=20, size_y=12)
    add_light(scene, "BagKeyLight", "AREA", 1100, (1.0, 0.96, 0.9), (-9, 7, 9), (0, 0, 1.6), size=6)
    world = scene.world or bpy.data.worlds.new("DuffelWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.3, 0.3, 0.32, 1)
        bg.inputs["Strength"].default_value = 0.35
    set_engine(scene)
    scene.render.film_transparent = False
    scene.render.image_settings.color_mode = "RGB"
    scene.render.resolution_x, scene.render.resolution_y = 1920, 1080
    out = os.path.join(IMAGES, "DuffelBag_Background.png")
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(out)
    small = img.copy()
    small.scale(1280, 720)
    small.filepath_raw = os.path.join(IMAGES, "DuffelBag_Background_720.png")
    small.file_format = "PNG"
    small.save()
    print("RENDERED", out)


def frame_camera(scene, pts, view, lens, fill):
    """A camera looking along -view that fits pts in the square frame (fill = share of the frame)."""
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    cam_data = bpy.data.cameras.new("FlaskCamera")
    cam_data.lens = lens
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.clip_end = 200
    cam = bpy.data.objects.new("FlaskCamera", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    half = cam_data.sensor_width / 2 / lens * fill
    target, dist = (lo + hi) / 2, (hi - lo).length * 3
    for _ in range(6):
        cam.location = target + view * dist
        cam.rotation_euler = (-view).to_track_quat("-Z", "Y").to_euler()
        bpy.context.view_layer.update()
        inv = cam.matrix_world.inverted()
        us, vs = [], []
        for p in pts:
            q = inv @ p
            us.append(q.x / -q.z)
            vs.append(q.y / -q.z)
        mu, mv = (max(us) + min(us)) / 2, (max(vs) + min(vs)) / 2
        ext = max(max(us) - min(us), max(vs) - min(vs)) / 2
        target = target + cam.matrix_world.to_3x3() @ Vector((mu * dist, mv * dist, 0))
        dist *= ext / half
    cam.location = target + view * dist
    return cam, target, dist


def add_halo(path, colour_srgb, radius=16, strength=0.75):
    """A soft glow round the flask in its colour, put under the render (a transparent PNG keeps it)."""
    import numpy as np
    img = bpy.data.images.load(path)
    w, h = img.size
    a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    alpha = a[..., 3]

    def box(arr, r, axis):
        pad = [(0, 0), (0, 0)]
        pad[axis] = (r + 1, r)
        c = np.cumsum(np.pad(arr, pad), axis=axis)
        if axis == 0:
            return (c[2 * r + 1:] - c[:-2 * r - 1]) / (2 * r + 1)
        return (c[:, 2 * r + 1:] - c[:, :-2 * r - 1]) / (2 * r + 1)

    glow = alpha.copy()
    for _ in range(3):
        glow = box(box(glow, radius, 0), radius, 1)
    ha = np.clip(glow * 1.6, 0, 1) * strength
    out_a = alpha + ha * (1 - alpha)
    col = np.array(colour_srgb, dtype=np.float32)
    rgb = (a[..., :3] * alpha[..., None] + col * (ha * (1 - alpha))[..., None]) / np.maximum(out_a, 1e-6)[..., None]
    a[..., :3], a[..., 3] = rgb, out_a
    img.pixels[:] = a.ravel()
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render_flasks(scene, which):
    """All three flasks through ONE camera framing (fitted to the large one, glow included), so sizes show."""
    az, el, lens = FACING, math.radians(15), 70.0
    view = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))

    def parts(name):
        return [ob for ob in bpy.data.objects if ob.type == "MESH" and ob.name.startswith(name + "_")]

    def base(name):
        return Vector((next(f[1] for f in FLASKS if f[0] == name), 0.0, 0.0))

    big_pts = [ob.matrix_world @ v.co for ob in parts("BoosterHuge") for v in ob.data.vertices]
    for key, name, out_name in (("small", "BoosterSmall", "Booster_Small.png"), ("big", "BoosterBig", "Booster_Big.png"),
                                ("huge", "BoosterHuge", "Booster_Huge.png")):
        if key not in which:
            continue
        clear_rig()
        show_only((name + "_",))
        shift = base(name) - base("BoosterHuge")
        cam, target, dist = frame_camera(scene, [p + shift for p in big_pts], view, lens, 0.88)
        obs = parts(name)
        for ob in obs:  # the glow light inside must get out through the glass, liquid and bubbles
            if any(ob.name.endswith(s) for s in ("_Glass", "_Liquid", "_Bubbles")):
                ob.visible_shadow = False
        pts = [ob.matrix_world @ v.co for ob in obs for v in ob.data.vertices]
        lo = Vector([min(p[i] for p in pts) for i in range(3)])
        hi = Vector([max(p[i] for p in pts) for i in range(3)])
        centre, r = (lo + hi) / 2, 1.2  # (same lights for every size, set for the large flask)
        add_light(scene, "Key", "AREA", 150 * r * r, (1.0, 0.96, 0.9), centre + Vector((-r * 3, -r * 3, r * 1.8)),
                  centre, size=r * 2)
        add_light(scene, "Streak", "AREA", 90 * r * r, (1.0, 1.0, 1.0), centre + Vector((-r * 1.2, -r * 3.5, r * 0.4)),
                  centre, size=r * 0.25, size_y=r * 2.5)  # a tall thin light: the white streak down the glass
        add_light(scene, "Fill", "AREA", 60 * r * r, (0.85, 0.9, 1.0), centre + Vector((r * 3.5, -r * 2, r)), centre,
                  size=r * 2)
        add_light(scene, "Rim", "AREA", 300 * r * r, (1.0, 1.0, 1.0), centre + Vector((r * 3.6, r * 2.4, r * 0.9)),
                  centre, size=r * 2)
        add_light(scene, "RimLeft", "AREA", 180 * r * r, (0.9, 0.95, 1.0), centre + Vector((-r * 3.5, r * 3, r * 0.5)),
                  centre, size=r * 1.5)
        lc, glow, lr = FLASK_LIGHT_OF(name)
        inner = add_light(scene, "PotionGlow", "POINT", 60 * lr, glow, lc, lc)
        inner.data.shadow_soft_size = lr * 0.6
        world = scene.world or bpy.data.worlds.new("DuffelWorld")
        scene.world = world
        world.use_nodes = True
        bg = world.node_tree.nodes.get("Background")
        if bg:
            bg.inputs["Color"].default_value = (0.35, 0.35, 0.38, 1)
            bg.inputs["Strength"].default_value = 0.6
        set_engine(scene)
        scene.render.film_transparent = True
        scene.render.image_settings.color_mode = "RGBA"
        scene.render.resolution_x = scene.render.resolution_y = 512
        out = os.path.join(IMAGES, out_name)
        scene.render.filepath = out
        bpy.ops.render.render(write_still=True)
        srgb = [((v ** (1 / 2.4)) * 1.055 - 0.055) if v > 0.0031308 else v * 12.92 for v in glow]
        add_halo(out, srgb, radius=10 if key == "small" else 14)
        print("RENDERED", out)


def FLASK_LIGHT_OF(name):
    """(liquid centre, glow colour, liquid radius) read back from the built liquid object."""
    liquid = bpy.data.objects[name + "_Liquid"]
    pts = [liquid.matrix_world @ v.co for v in liquid.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    glow = next(f[3] for f in FLASKS if f[0] == name)
    return (lo + hi) / 2, glow, (hi.x - lo.x) / 2


def preview():
    """The background with three card panels in the card area and the icons on them (approval sheet only)."""
    import numpy as np

    def load(path):
        img = bpy.data.images.load(path)
        w, h = img.size
        a = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
        return img, a

    bg_img, canvas = load(os.path.join(IMAGES, "DuffelBag_Background.png"))
    h, w = canvas.shape[:2]

    def px(x, y):  # world -> pixel (rows count from the bottom, as Blender stores them)
        return int((x + 8) / 16 * w), int((y + 4.5) / 9 * h)

    def panel(x0, y0, x1, y1, colour, alpha, radius=18):
        (c0, r0), (c1, r1) = px(x0, y0), px(x1, y1)
        yy, xx = np.mgrid[r0:r1, c0:c1]
        dx = np.maximum(np.maximum(c0 + radius - xx, xx - (c1 - 1 - radius)), 0)
        dy = np.maximum(np.maximum(r0 + radius - yy, yy - (r1 - 1 - radius)), 0)
        mask = ((dx * dx + dy * dy) <= radius * radius).astype(np.float32)[..., None] * alpha
        canvas[r0:r1, c0:c1, :3] = canvas[r0:r1, c0:c1, :3] * (1 - mask) + np.array(colour) * mask

    def paste(path, cx, cy, size):
        img = bpy.data.images.load(path)
        img.scale(size, size)
        a = np.array(img.pixels[:], dtype=np.float32).reshape(size, size, 4)
        c, r = px(cx, cy)
        c0, r0 = c - size // 2, r - size // 2
        al = a[..., 3:4]
        canvas[r0:r0 + size, c0:c0 + size, :3] = canvas[r0:r0 + size, c0:c0 + size, :3] * (1 - al) + a[..., :3] * al

    # the category column (four faint buttons) and three cards in the card area (x -4.3..6.7, y -2.9..2.5)
    for i in range(4):
        panel(-6.6, 1.55 - i * 0.82, -4.55, 2.2 - i * 0.82, (0.06, 0.08, 0.13), 0.75, radius=10)
    card_w, gap = (11.0 - 2 * 0.25) / 3, 0.25
    for i, icon in enumerate(("Booster_Small.png", "Booster_Big.png", "Booster_Huge.png")):
        x0 = -4.3 + i * (card_w + gap)
        panel(x0, -2.9, x0 + card_w, 2.5, (0.05, 0.07, 0.12), 0.82)
        panel(x0 + 0.6, -2.55, x0 + card_w - 0.6, -1.95, (0.18, 0.62, 0.22), 0.95, radius=12)  # a BUY button
        paste(os.path.join(IMAGES, icon), x0 + card_w / 2, 0.6, 400)
    out = bpy.data.images.new("DuffelPreview", w, h, alpha=False)
    out.pixels[:] = canvas.ravel()
    out.filepath_raw = os.path.join(IMAGES, "_preview.png")
    out.file_format = "PNG"
    out.save()
    print("PREVIEW", out.filepath_raw)


# ------------------------------------------------------------------------------------------------------------ main
if MODE == "build":
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    build_bag()
    build_flasks()
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)
    print("BUILT", BLEND, len(bpy.data.objects), "objects")
elif MODE == "render":
    os.makedirs(IMAGES, exist_ok=True)
    which = sys.argv[sys.argv.index("--") + 2:] or ["bag", "small", "big", "huge"]
    scene = bpy.context.scene
    if "bag" in which:
        render_bag(scene)
    render_flasks(scene, which)
elif MODE == "preview":
    preview()
