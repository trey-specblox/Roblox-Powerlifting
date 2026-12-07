# Builds Barbell_02: a thicker, detailed power bar (user 2026-12-06: the old bar "looks like a stick with no details
# like an actual weight bar", make it thicker; reference photos: chrome sleeves, black end caps with a round logo, a
# collar ring where the sleeve meets the shaft, knurled shaft with smooth sections and knurl rings).
#
#   blender -b --factory-startup --python art/scripts/build_barbell_02.py
#   (writes art/blender/Barbell_02.blend and art/blender/textures/Barbell_02_Shaft_*.png)
#
# Same conventions as build_barbell_01.py (which stays as it is): 1 Blender unit = 1 stud, 0.225 m per stud, Blender
# Z-up, the bar along X with its centre at the world origin, every object's origin at its own bounds centre, one
# material per object, and EVERY part name Barbell_01 has (Bar_Shaft, Bar_Sleeves, Plate_25 ... Plate_1_25,
# Collar_Lock), so code that finds the parts by name keeps working. New parts: Bar_EndCaps, Bar_EndCapLogos.
#
# Sizes (studs; was -> now):
#   shaft radius        0.07 -> 0.10   (still x -3.25 .. 3.25; the cartoon lifters' big hands want a chunkier bar)
#   sleeve radius       0.13 -> 0.17   (a real bar's 50 mm sleeve on a 29 mm shaft is 1.72x; this is 1.70x)
#   inner collar flange 0.17 -> 0.23   (x 3.25 .. 3.31, unchanged)
#   plate bore          0.14 -> 0.18   (just over the sleeve)
#   plates' diameters and thicknesses, the sleeve's length (plates load x 3.31 .. 4.95) and the lock's size: unchanged.
#
# Details:
#   KNURL (texture, not geometry): a diamond knurl is far too fine to model (thousands of triangles per grip), so the
#   shaft carries a baked 1024x1024 texture set: colour (dark grooves between bright diamonds), normal (the pyramids'
#   relief), roughness (knurl matte, smooth steel satin) and metalness. The shaft is cut into 8 lengths of 0.8125
#   studs stacked as 8 rows of the image, each quarter of the circumference sharing the same strip, so the UVs stay
#   inside 0..1 (no reliance on texture tiling) at ~1240 x 710 pixels per stud. Pattern: IPF power bar layout, centre
#   knurl |x| < 0.36, smooth to 0.95, grip knurl 0.95 .. 3.03 with a smooth knurl mark (0.05 wide) at |x| = 1.80
#   (81 cm apart at 0.225 m per stud). The geometry follows the same layout cheaply: knurled bands sit 0.004 lower than
#   the smooth bands, so the smooth rings and marks show even without the texture.
#   COLLAR / BUSHING: each sleeve starts with a bushing housing round the shaft (r 0.14, a snap-ring groove), then the
#   flange, then the loadable sleeve (two thin grooves near its end, a chamfered lip and a recess for the end cap).
#   FINISH: shaft satin steel (darker, rougher), sleeves polished chrome (brighter, shinier).
#   END CAPS: black discs in the sleeve ends; on each a white ring with CENTRAL across it (modelled, no texture).
#   PLATES (2026-12-06, user: "remake the Plates to match the quality of the barbell"): art/scripts/plates_02.py, the
#   CENTRAL competition plates (rim lip, hub, steel insert, lettering, back channels and badges), one shared texture
#   atlas art/blender/textures/Barbell_02_Plates_*.png.
import math
import os
import sys

import bpy

if bpy.app.background:
    bpy.ops.wm.read_factory_settings(use_empty=True)

import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

ROOT = os.path.dirname(os.path.dirname(HERE))
BLEND = os.path.join(ROOT, "art", "blender", "Barbell_02.blend")
TEX_DIR = os.path.join(ROOT, "art", "blender", "textures")
COLL = "Barbell_02"

# ---------------------------------------------------------------- sizes (studs)
SHAFT_R, SHAFT_X = 0.10, 3.25
KNURL_DEPTH = 0.004                 # knurled bands are this much under the smooth radius
KNURL_R = SHAFT_R - KNURL_DEPTH
COLLAR_X1, COLLAR_R = 3.31, 0.23    # inner collar flange x 3.25 .. 3.31
SLEEVE_R, SLEEVE_X1 = 0.17, 4.95    # loadable sleeve x 3.31 .. 4.95
PLATE_BORE = 0.18
HOUSING_X0, HOUSING_R = 3.08, 0.14  # bushing housing round the shaft, x 3.08 .. 3.25
CAP_R, CAP_BACK, CAP_FRONT = 0.14, 4.925, 4.97   # end cap plug: sits in a 0.145 recess, 0.02 proud of the sleeve
RECESS_R, RECESS_X = 0.145, 4.92

# IPF power bar knurl layout along |x|: (start, end) of each knurled band
CENTRE_KNURL = 0.36
GRIP_KNURL = (0.95, 3.03)
MARK_X, MARK_W = 1.80, 0.05         # knurl mark: 81 cm apart (0.405 m from the centre = 1.80 studs)
KNURL_BANDS = [(0.0, CENTRE_KNURL), (GRIP_KNURL[0], MARK_X - MARK_W / 2), (MARK_X + MARK_W / 2, GRIP_KNURL[1])]
STEP = 0.006                        # length of the slope between a smooth and a knurled band

SHAFT_SEG = 32                      # round the shaft (must be a multiple of 4: see the UV layout)
SLEEVE_SEG = 32
CAP_SEG = 48

M_PER_STUD = 0.225


def studs(mm):
    return mm / 1000 / M_PER_STUD


# The plates (IPF calibrated sizes, as Barbell_01) are built by art/scripts/plates_02.py: see the plates section.
LOCK_R, LOCK_LEN = studs(110) / 2, studs(50)   # 2.5 kg competition lock collar, as Barbell_01


# ---------------------------------------------------------------- shaft texture layout
TEX = 1024
ROWS = 8                            # the shaft cut into 8 lengths, one per row of the image
ROW_H = TEX // ROWS
PAD_U, PAD_V = 8, 8                 # pixels of padding round each strip (mipmaps)
CHUNK = 2 * SHAFT_X / ROWS          # 0.8125 studs per row
QUARTER = math.pi / 2               # each quarter of the circumference shares its row
KNURL_PER_QUARTER = 5
KNURL_PITCH = (QUARTER * KNURL_R) / KNURL_PER_QUARTER   # 0.0302: 20 diamonds round the bar, a whole number


def shaft_uv(x, theta_local, row):
    """UV of a shaft point: x along the bar, theta_local its angle within its quarter (0 .. QUARTER).
    V runs with -theta so the UV frame is right-handed (tangent x bitangent = outward normal)."""
    u = (PAD_U + (x - (-SHAFT_X + row * CHUNK)) / CHUNK * (TEX - 2 * PAD_U)) / TEX
    v = (row * ROW_H + PAD_V + (1 - theta_local / QUARTER) * (ROW_H - 2 * PAD_V)) / TEX
    return u, v


def knurl_weight(ax):
    """1 on a knurled band, 0 on smooth steel, a short ramp between (ax = |x|)."""
    w = np.zeros_like(ax)
    for a, b in KNURL_BANDS:
        lo = np.clip((ax - a) / STEP + 0.5, 0, 1) if a > 0 else np.ones_like(ax)
        hi = np.clip((b - ax) / STEP + 0.5, 0, 1)
        w = np.maximum(w, np.minimum(lo, hi))
    return w


def bake_shaft_textures():
    """The knurl as four images (colour, normal, roughness, metalness), saved beside the blend."""
    os.makedirs(TEX_DIR, exist_ok=True)
    py, px = np.mgrid[0:TEX, 0:TEX].astype(np.float64)          # row 0 = the image's bottom (v = 0), as Blender
    row = np.floor(py / ROW_H)
    frac_v = (py - row * ROW_H + 0.5 - PAD_V) / (ROW_H - 2 * PAD_V)
    frac_u = (px + 0.5 - PAD_U) / (TEX - 2 * PAD_U)
    x = -SHAFT_X + row * CHUNK + frac_u * CHUNK
    arc = (1 - frac_v) * QUARTER * KNURL_R
    ax = np.abs(x)
    w = knurl_weight(ax)

    # Pyramids between two families of 45-degree grooves; tops slightly flattened, as a cut knurl.
    def groove_dist(t):
        return np.abs(t - np.round(t))
    m = 2 * np.minimum(groove_dist((x + arc) / KNURL_PITCH), groove_dist((x - arc) / KNURL_PITCH))
    h = np.clip(m / 0.8, 0, 1)                                  # 0 in a groove, 1 on a diamond's top
    relief = 0.0045                                             # studs of relief the normal map shows
    height = w * relief * (h - 1)

    # Normal map (tangent space, OpenGL/Y+): gradients per stud along U (x) and along V (the image's rows).
    px_per_u = (TEX - 2 * PAD_U) / CHUNK
    px_per_v = (ROW_H - 2 * PAD_V) / (QUARTER * KNURL_R)
    dh_dv, dh_du = np.gradient(height)
    dh_du *= px_per_u
    dh_dv *= px_per_v
    n = np.stack([-dh_du, -dh_dv, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)

    # Faint lengthwise polishing streaks on the smooth steel (so it is not a flat CG grey).
    rng = np.random.default_rng(7)
    streak = np.repeat(rng.normal(0, 1, (TEX, 1)), TEX, axis=1)
    streak = (streak - streak.min()) / (streak.max() - streak.min())

    smooth_col = np.array([0.64, 0.65, 0.67]) + (streak[..., None] - 0.5) * 0.04
    top_col = np.array([0.58, 0.59, 0.61])
    groove_col = np.array([0.25, 0.255, 0.265])
    knurl_col = groove_col + (top_col - groove_col) * (h[..., None] ** 0.6)
    colour = smooth_col * (1 - w[..., None]) + knurl_col * w[..., None]       # sRGB values
    rough = (0.30 + streak * 0.06) * (1 - w) + (0.78 - 0.33 * h) * w
    metal = 1.0 - 0.12 * w * (1 - h)

    def save(name, rgb, non_color):
        path = os.path.join(TEX_DIR, f"Barbell_02_Shaft_{name}.png")
        img = bpy.data.images.get(os.path.basename(path)) or bpy.data.images.new(os.path.basename(path), TEX, TEX)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones(rgb.shape[:2] + (1,))], axis=-1).astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()                  # (save_as_mainfile's relative_remap stores it as //textures/...)
        return img

    grey = lambda a: np.repeat(a[..., None], 3, axis=-1)  # noqa: E731
    return {"Color": save("Color", colour, False), "Normal": save("Normal", n * 0.5 + 0.5, True),
            "Roughness": save("Roughness", grey(rough), True), "Metalness": save("Metalness", grey(metal), True)}


# ---------------------------------------------------------------- materials
def material(name, color, metallic, roughness):
    return H.material(name, color, metallic, roughness)


def textured_material(name, images, fallback):
    """Principled BSDF fed by the baked maps (the Roblox SurfaceAppearance set). viewport colour = fallback."""
    mat = H.material(name, fallback, 1.0, 0.4)
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(img, y):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.location = (-600, y)
        node.interpolation = "Linear"
        return node
    nt.links.new(tex(images["Color"], 300).outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex(images["Metalness"], 0).outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(tex(images["Roughness"], -300).outputs["Color"], bsdf.inputs["Roughness"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.location = (-250, -600)
    nt.links.new(tex(images["Normal"], -600).outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------- geometry helpers
def lathe_x(bm, profile, segments):
    """Spins an (x, r) polyline (every r > 0) round the X axis; both ends closed with one flat n-gon each.
    The first ring's vertex 0 is at angle 0 (+Y), so quarter turns fall on vertex columns."""
    tmp = bmesh.new()
    rings = []
    for x, r in profile:
        rings.append([tmp.verts.new((x, r * math.cos(2 * math.pi * j / segments), r * math.sin(2 * math.pi * j / segments)))
                      for j in range(segments)])
    for a, b in zip(rings, rings[1:]):
        for j in range(segments):
            k = (j + 1) % segments
            tmp.faces.new((a[j], a[k], b[k], b[j]))
    tmp.faces.new(rings[0])
    tmp.faces.new(list(reversed(rings[-1])))
    bmesh.ops.remove_doubles(tmp, verts=tmp.verts[:], dist=1e-7)
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def mirror_profile(profile):
    """The left-hand copy (x -> -x) of a right-hand (x, r) outline, still running in +x order."""
    return [(-x, r) for x, r in reversed(profile)]


def lathe_closed(bm, outline, segments):
    """Spins a closed (x, r) outline round the X axis (a ring-shaped solid), faces turned outward."""
    tmp = bmesh.new()
    verts = [tmp.verts.new((x, 0.0, r)) for x, r in outline]
    edges = [tmp.edges.new((verts[i], verts[(i + 1) % len(verts)])) for i in range(len(verts))]
    bmesh.ops.spin(tmp, geom=verts + edges, cent=(0, 0, 0), axis=(1, 0, 0), angle=2 * math.pi, steps=segments,
                   use_duplicate=False)
    bmesh.ops.remove_doubles(tmp, verts=tmp.verts[:], dist=1e-6)
    bmesh.ops.recalc_face_normals(tmp, faces=tmp.faces[:])
    H._merge(bm, tmp)


def add_weighted_normals(obj):
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.mode = "FACE_AREA"
    wn.keep_sharp = True


B = H.Builder(COLL)
parts = []

# ---------------------------------------------------------------- shaft
def shaft_profile():
    """Right half (x >= 0) of the shaft: knurled bands KNURL_R, smooth bands SHAFT_R, short slopes between,
    plus a ring at every texture row boundary (a face may not straddle two rows)."""
    keys = {0.0: KNURL_R, SHAFT_X: SHAFT_R}
    for a, b in KNURL_BANDS:
        if a > 0:
            keys[a - STEP / 2], keys[a + STEP / 2] = SHAFT_R, KNURL_R
        keys[b - STEP / 2], keys[b + STEP / 2] = KNURL_R, SHAFT_R
    k = 1
    while k * CHUNK < SHAFT_X - 1e-6:
        x = k * CHUNK
        inside = any(a < x < b for a, b in KNURL_BANDS)
        keys[x] = KNURL_R if inside else SHAFT_R
        k += 1
    return sorted(keys.items())


def build_shaft(bm):
    right = shaft_profile()
    full = mirror_profile(right[1:]) + right          # x = 0 once
    lathe_x(bm, full, SHAFT_SEG)


IMAGES = bake_shaft_textures()
MAT_SHAFT = textured_material("Steel_BarShaft_Knurl", IMAGES, (0.55, 0.56, 0.58))
MAT_CHROME = material("Steel_Chrome_Polished", (0.86, 0.865, 0.88), 1.0, 0.12)
MAT_CAP = material("Plastic_EndCap", (0.025, 0.025, 0.03), 0.0, 0.42)
MAT_LOGO = material("Paint_EndCapLogo", (0.92, 0.92, 0.92), 0.0, 0.5)

bm = bmesh.new()
build_shaft(bm)
shaft = B.finish("Bar_Shaft", bm, MAT_SHAFT)

# UVs (see the texture layout above): computed from each corner's place on the bar.
mesh = shaft.data
uv = mesh.uv_layers.new(name="UVMap")
off = shaft.location
for poly in mesh.polygons:
    cos = [mesh.vertices[i].co + off for i in poly.vertices]
    centre = sum(cos, Vector()) / len(cos)
    if abs(abs(centre.x) - SHAFT_X) < 1e-4 and abs(poly.normal.x) > 0.99:
        # The end discs are hidden inside the bushing housings: one smooth-steel texel for all of them.
        for li in poly.loop_indices:
            uv.data[li].uv = shaft_uv(SHAFT_X - 0.1, 0.5, ROWS - 1)
        continue
    row = min(ROWS - 1, max(0, int((centre.x + SHAFT_X) // CHUNK)))
    theta_c = math.atan2(centre.z, centre.y) % (2 * math.pi)
    quarter = int(theta_c // QUARTER) % 4
    for li, vi in zip(poly.loop_indices, poly.vertices):
        co = mesh.vertices[vi].co + off
        theta = math.atan2(co.z, co.y)
        d = (theta - theta_c + math.pi) % (2 * math.pi) - math.pi
        uv.data[li].uv = shaft_uv(co.x, theta_c - quarter * QUARTER + d, row)
parts.append(shaft)

# ---------------------------------------------------------------- sleeves (bushing housing, flange, loadable sleeve)
SLEEVE_PROFILE = [            # right side, (x, r)
    (HOUSING_X0, 0.128),      # the housing's inner face, round the shaft (r 0.10 passes through it)
    (HOUSING_X0 + 0.010, 0.140),
    (3.150, HOUSING_R),       # snap-ring groove
    (3.154, 0.132), (3.166, 0.132),
    (3.170, HOUSING_R),
    (3.226, HOUSING_R),
    (3.250, 0.160),           # fillet up into the flange
    (3.250, COLLAR_R - 0.008),
    (3.258, COLLAR_R),        # flange rim
    (3.302, COLLAR_R),
    (COLLAR_X1, COLLAR_R - 0.008),
    (COLLAR_X1, SLEEVE_R),    # the loadable sleeve
    (4.795, SLEEVE_R), (4.799, SLEEVE_R - 0.005), (4.807, SLEEVE_R - 0.005), (4.811, SLEEVE_R),
    (4.845, SLEEVE_R), (4.849, SLEEVE_R - 0.005), (4.857, SLEEVE_R - 0.005), (4.861, SLEEVE_R),
    (SLEEVE_X1 - 0.016, SLEEVE_R),
    (SLEEVE_X1, SLEEVE_R - 0.014),   # chamfered lip
    (SLEEVE_X1, RECESS_R),
    (RECESS_X, RECESS_R),     # the end cap's recess
]


def build_sleeves(bm):
    lathe_x(bm, SLEEVE_PROFILE, SLEEVE_SEG)
    lathe_x(bm, mirror_profile(SLEEVE_PROFILE), SLEEVE_SEG)


parts.append(B.piece("Bar_Sleeves", MAT_CHROME, build_sleeves))

# ---------------------------------------------------------------- end caps and their CENTRAL logo
CAP_PROFILE = [(CAP_BACK, CAP_R), (CAP_FRONT - 0.008, CAP_R), (CAP_FRONT, CAP_R - 0.008)]


def build_caps(bm):
    lathe_x(bm, CAP_PROFILE, CAP_SEG)
    lathe_x(bm, mirror_profile(CAP_PROFILE), CAP_SEG)


parts.append(B.piece("Bar_EndCaps", MAT_CAP, build_caps))

LOGO_FACE = CAP_FRONT - 0.0015      # the logo is sunk 0.0015 into the cap's face and stands 0.0025 out of it
LOGO_RING = (0.104, 0.118)          # white ring, inner and outer radius
LOGO_LINE = (0.12, 0.005)           # a short bar above and below the word (length, height)


def build_logos(bm):
    for side in (1, -1):
        face = side * LOGO_FACE                 # the logo's back, sunk into the cap
        x0, x1 = sorted((face, face + side * 0.004))
        lathe_closed(bm, [(x0, LOGO_RING[0]), (x0, LOGO_RING[1]), (x1, LOGO_RING[1]), (x1, LOGO_RING[0])], CAP_SEG)

        # Seen from outside the bar's end: +X end -> reading right is +Y; -X end -> reading right is -Y.
        # add_text hands over depth 0 .. 0.004 (its extrude both ways), measured outward from the logo's back.
        def place(tx, up, depth, side=side, face=face):
            return Vector((face + side * depth, side * tx, up))
        B.add_text(bm, H.BRAND, 0.038, 0.002, place)
        for z in (0.033, -0.033):
            lo = Vector((x0, -LOGO_LINE[0] / 2, z - LOGO_LINE[1] / 2))
            hi = Vector((x1, LOGO_LINE[0] / 2, z + LOGO_LINE[1] / 2))
            H.span(bm, lo, hi)


parts.append(B.piece("Bar_EndCapLogos", MAT_LOGO, build_logos))

# ---------------------------------------------------------------- plates, stacked on the right sleeve, fronts outward
# (art/scripts/plates_02.py: the CENTRAL competition plates, lettering and badges in one shared texture atlas)
import plates_02 as P  # noqa: E402

importlib.reload(P)
assert abs(P.BORE - PLATE_BORE) < 1e-9
plate_parts, x = P.build_plates(B, lathe_closed, lambda name, imgs: textured_material(name, imgs, (0.77, 0.11, 0.11)),
                                COLLAR_X1, TEX_DIR)
parts += plate_parts

# ---------------------------------------------------------------- lock collar (as Barbell_01, bored for the new sleeve)
def build_lock(bm):
    c = 0.025
    lathe_closed(bm, [(x, SLEEVE_R + 0.005), (x, LOCK_R - c), (x + c, LOCK_R), (x + LOCK_LEN - c, LOCK_R),
                      (x + LOCK_LEN, LOCK_R - c), (x + LOCK_LEN, SLEEVE_R + 0.005)], 32)
    # the clamp's hinge block and lever on top
    H.rounded_box(bm, (x + LOCK_LEN / 2, 0, LOCK_R + 0.02), (0.13, 0.11, 0.08), 0.015, 2)
    H.rounded_box(bm, (x + LOCK_LEN / 2, 0, LOCK_R + 0.10), (0.08, 0.08, 0.16), 0.02, 2)


parts.append(B.piece("Collar_Lock", MAT_CHROME, build_lock))

for p in parts:
    add_weighted_normals(p)

bpy.context.view_layer.update()
tris = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
print("built", len(parts), "parts")
print("triangles: total", sum(tris.values()), "|", tris)
print(f"loaded right sleeve ends at x = {x + LOCK_LEN:.3f} (sleeve end {SLEEVE_X1})")
print(f"radii: shaft {SHAFT_R} (knurled bands {KNURL_R}), sleeve {SLEEVE_R}, flange {COLLAR_R}, housing {HOUSING_R}, "
      f"plate bore {PLATE_BORE}, end cap {CAP_R}, lock {LOCK_R:.4f}; knurl pitch {KNURL_PITCH:.4f}")

if bpy.app.background:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, relative_remap=True)
    print("saved", BLEND)
