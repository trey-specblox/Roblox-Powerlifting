# Builds Barbell_Xmas_01: the first plate DESIGN for the battle pass (user 2026-11-28): every plate wrapped like a
# Christmas present (wrapping paper, a ribbon crossing over both faces and the rim) and the lock collar turned into the
# bow (a ribbon knot round the sleeve, two loops, two tails and a CENTRAL gift tag).
#
# DROP-IN TEMPLATE. Same part names as Barbell_01 (art/scripts/build_barbell_01.py): Plate_25, Plate_20, Plate_15,
# Plate_10, Plate_5, Plate_2_5, Plate_1_25 and Collar_Lock. The game (StationVisuals.setLoad) clones one part per plate
# and sets its Size to BarLoad.Plates' (thickness, diameter, diameter), so each plate here is built at exactly that
# size (no stretch) with its bounding box centred on the bore. The collar keeps Barbell_01's width along the bar
# (0.222 = BarLoad.CollarWidth) and its bounding box is centred on the bar's line, so its "lift" is 0.
#
# ONE TEXTURE for the whole set: every part uses the same 1024 x 1024 atlas (XmasPlates_Atlas_01.png), generated
# here procedurally: each plate's face disc, its rim strip, a satin ribbon swatch per plate, the bow's ribbon, the gift
# tag and two solid swatches. One material ("XmasPlates_Atlas"), one image, so a loaded bar costs one texture.
#
# Plates are symmetric (both faces alike), so they work unturned on both sleeves, as today. The bow has an outer side
# (+X here, away from the plate): on the LEFT sleeve the game must turn the collar half a turn round the vertical
# (the only placement change it needs; see the report / DEVELOPMENT_STATUS).
#
# Units: 1 Blender unit = 1 Roblox stud. Blender is Z-up; the bar lies along X; a plate's faces look along X.
#
#   set TEMP/TMP to D:\ClaudeScratch\...   (C: is nearly full)
#   blender -b --factory-startup --python art/scripts/build_xmas_plates_01.py -- <out folder> [--no-render]
# Writes <out>/Barbell_Xmas_01.blend, <out>/Barbell_Xmas_01.glb, <out>/textures/XmasPlates_Atlas_01.png and the
# preview pictures in <out>/pics/ (EEVEE, backface culling on, as Roblox draws).
# Then: blender -b <out>/Barbell_Xmas_01.blend --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = os.path.abspath(argv[0]) if argv and not argv[0].startswith("--") else "D:/ClaudeScratch/xmasplates"
RENDER = "--no-render" not in argv
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BARBELL_BLEND = os.path.join(REPO, "art", "blender", "Barbell_01.blend")
TEX_PATH = os.path.join(OUT, "textures", "XmasPlates_Atlas_01.png")
PICS = os.path.join(OUT, "pics")
for folder in (OUT, os.path.dirname(TEX_PATH), PICS):
    os.makedirs(folder, exist_ok=True)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

COLL = "Barbell_Xmas_01"
B = H.Builder(COLL)

# ------------------------------------------------------------------------------------------------ sizes (BarLoad.luau)
SLEEVE_START = 3.31          # BarLoad.SleeveStart
SLEEVE_R = 0.17              # Barbell_02's sleeve radius
BORE = 0.18                  # plate hole radius, as Barbell_02 (2026-12-27: every size below is Barbell_02's now)
HUB_E = 0.012                # chamfer where the paper tucks into the hole
RIB_T = 0.007                # how far the ribbon stands proud of the paper
RIB_SINK = 0.0045            # how far its underside sinks into the paper (no gap, no coplanar faces)
COLLAR_W = 0.222             # BarLoad.CollarWidth
COLLAR_SCALE = 0.82          # BarLoad.CollarScale: the game shrinks the collar's height and depth by this

# Each plate: BarLoad.Plates' size, its wrapping paper and its ribbon. Colours are sRGB 0-255.
# cross "+" = ribbon bands up/down and front/back, "x" = turned 45 degrees (the stack alternates, for fun).
DESIGNS = [
    dict(name="Plate_25", d=2.0, t=0.12, paper="snowflakes", base=(196, 26, 42), ink=(255, 255, 255), ink2=(255, 206, 96),
         ribbon=(232, 176, 40), accent=(255, 246, 214), cross="+", rw=0.18),
    dict(name="Plate_20", d=2.0, t=0.0978, paper="trees", base=(20, 38, 100), ink=(40, 160, 84), ink2=(255, 214, 70),
         ribbon=(212, 30, 50), accent=(255, 212, 84), cross="x", rw=0.18),
    dict(name="Plate_15", d=1.7778, t=0.0933, paper="stars", base=(16, 124, 70), ink=(255, 202, 56), ink2=(255, 255, 255),
         ribbon=(246, 244, 236), accent=(212, 30, 50), cross="+", rw=0.17),
    dict(name="Plate_10", d=1.4444, t=0.0933, paper="candy", base=(250, 247, 240), ink=(212, 28, 46), ink2=(28, 138, 68),
         ribbon=(24, 138, 64), accent=(255, 212, 84), cross="x", rw=0.15),
    dict(name="Plate_5", d=1.0133, t=0.1156, paper="frost", base=(108, 50, 172), ink=(240, 240, 255), ink2=(140, 214, 255),
         ribbon=(238, 66, 148), accent=(255, 255, 255), cross="+", rw=0.13),
    dict(name="Plate_2_5", d=0.8444, t=0.0844, paper="dots", base=(248, 188, 36), ink=(204, 28, 44), ink2=(255, 255, 255),
         ribbon=(34, 80, 204), accent=(255, 255, 255), cross="x", rw=0.11),
    dict(name="Plate_1_25", d=0.7111, t=0.0667, paper="dots", base=(24, 168, 166), ink=(255, 255, 255), ink2=(255, 214, 84),
         ribbon=(212, 30, 50), accent=(255, 212, 84), cross="+", rw=0.07),
]
BOW = dict(ribbon=(236, 178, 36), accent=(255, 246, 210))
TAG = dict(card=(252, 244, 222), ink=(200, 28, 44), string=(246, 244, 238))


def plate_geometry(dz):
    """The plate's paper outline numbers: half thickness of the paper, paper radius, rim rounding."""
    h, R = dz["t"] / 2, dz["d"] / 2
    hf = h - RIB_T                                   # the ribbon on the faces makes the full thickness
    Rp = R - RIB_T if dz["cross"] == "+" else R      # "+" ribbons on the rim make the full diameter
    c = min(0.85 * hf, 0.05)
    return h, R, hf, Rp, c


def rim_outline(hf, Rp, c, n_arc=4):
    """(x, r) points and outward normals over the rim: from the -X face's edge, round, to the +X face's edge."""
    pts, nrm = [], []
    for k in range(n_arc + 1):
        phi = math.pi - (math.pi / 2) * k / n_arc
        pts.append((-hf + c + c * math.cos(phi), Rp - c + c * math.sin(phi)))
        nrm.append((math.cos(phi), math.sin(phi)))
    for k in range(n_arc + 1):
        phi = math.pi / 2 - (math.pi / 2) * k / n_arc
        pts.append((hf - c + c * math.cos(phi), Rp - c + c * math.sin(phi)))
        nrm.append((math.cos(phi), math.sin(phi)))
    return pts, nrm


def path_length(pts):
    out = [0.0]
    for a, b in zip(pts, pts[1:]):
        out.append(out[-1] + math.dist(a, b))
    return out


# ------------------------------------------------------------------------------------------------ the atlas
ATLAS = 1024
PX = 160          # atlas pixels per stud on the plates
TAGPX = 560       # on the gift tag (small, so denser)
PAD = 6
TAG_W, TAG_H, TAG_CLIP = 0.26, 0.14, 0.04
RIB_CELL = (24, 60)

cells = []        # (key, w, h)
for dz in DESIGNS:
    h, R, hf, Rp, c = plate_geometry(dz)
    disc = math.ceil(2 * Rp * PX) + 2 * PAD
    cells.append(("disc_" + dz["name"], disc, disc))
    rim_len = path_length(rim_outline(hf, Rp, c)[0])[-1]
    cells.append(("rim_" + dz["name"], math.ceil(2 * math.pi * Rp * PX) + 2 * PAD, math.ceil(rim_len * PX) + 2 * PAD))
    cells.append(("rib_" + dz["name"], *RIB_CELL))
cells.append(("rib_Bow", *RIB_CELL))
cells.append(("tag", math.ceil(TAG_W * TAGPX) + 2 * PAD, math.ceil(TAG_H * TAGPX) + 2 * PAD))
cells.append(("solid_ink", 16, 16))
cells.append(("solid_string", 16, 16))

LAYOUT = {}
x = y = row_h = 0
for key, w, hgt in sorted(cells, key=lambda c: -c[2]):
    if x + w > ATLAS:
        x, y, row_h = 0, y + row_h, 0
    LAYOUT[key] = (x, y, w, hgt)
    x += w
    row_h = max(row_h, hgt)
assert y + row_h <= ATLAS, f"atlas overflow: {y + row_h} px"
print(f"atlas: {len(cells)} cells, {y + row_h} of {ATLAS} rows used")


def srgb(c):
    return np.array(c, dtype=np.float32) / 255.0


def cover(sdf, px):
    return np.clip(0.5 - sdf / px, 0.0, 1.0)


def paint(img, rgb, alpha):
    a = alpha[..., None]
    img[:] = img * (1 - a) + srgb(rgb) * a


def hash2(a, b, seed=0.0):
    v = np.sin(a * 127.1 + b * 311.7 + seed * 74.7) * 43758.5453
    return v - np.floor(v)


def tile(X, Y, cell, stagger=True):
    row = np.floor(Y / cell)
    Xs = X + (np.mod(row, 2) * 0.5 * cell if stagger else 0.0)
    col = np.floor(Xs / cell)
    return Xs - (col + 0.5) * cell, Y - (row + 0.5) * cell, col, row


def rotate(qx, qy, ang):
    c, s = np.cos(ang), np.sin(ang)
    return qx * c - qy * s, qx * s + qy * c


def seg_sdf(px_, py_, ax, ay, bx, by, th):
    dx, dy = bx - ax, by - ay
    t = np.clip(((px_ - ax) * dx + (py_ - ay) * dy) / (dx * dx + dy * dy), 0, 1)
    return np.hypot(px_ - ax - t * dx, py_ - ay - t * dy) - th


def snowflake_sdf(qx, qy, s):
    r = np.hypot(qx, qy)
    a = np.arctan2(qy, qx)
    a6 = np.mod(a + math.pi / 6, math.pi / 3) - math.pi / 6
    u, v = r * np.cos(a6), np.abs(r * np.sin(a6))
    th = 0.07 * s
    d = seg_sdf(u, v, 0, 0, s, 0, th)
    for u0, ln in ((0.42 * s, 0.30 * s), (0.70 * s, 0.20 * s)):
        d = np.minimum(d, seg_sdf(u, v, u0, 0, u0 + ln * 0.5, ln * 0.866, th * 0.85))
    return np.minimum(d, r - 0.16 * s)


def star5_sdf(px_, py_, r, rf=0.45):
    k1x, k1y = 0.809016994375, -0.587785252292
    px_ = np.abs(px_)
    py_ = py_.copy()
    d = np.maximum(k1x * px_ + k1y * py_, 0)
    px_, py_ = px_ - 2 * d * k1x, py_ - 2 * d * k1y
    d = np.maximum(-k1x * px_ + k1y * py_, 0)
    px_, py_ = px_ + 2 * d * k1x, py_ - 2 * d * k1y
    px_ = np.abs(px_)
    py_ = py_ - r
    bax, bay = rf * -k1y, rf * k1x - 1
    hh = np.clip((px_ * bax + py_ * bay) / (bax * bax + bay * bay), 0, r)
    return np.hypot(px_ - bax * hh, py_ - bay * hh) * np.sign(py_ * bax - px_ * bay)


def tri_sdf(px_, py_, apex_y, half_w, height):
    """Isosceles triangle pointing up, apex at (0, apex_y)."""
    qx, qy = half_w, height
    x_ = np.abs(px_)
    y_ = apex_y - py_
    t = np.clip((x_ * qx + y_ * qy) / (qx * qx + qy * qy), 0, 1)
    ax, ay = x_ - qx * t, y_ - qy * t
    bx, by = x_ - qx * np.clip(x_ / qx, 0, 1), y_ - qy
    s = -1.0
    d1 = np.minimum(ax * ax + ay * ay, bx * bx + by * by)
    d2 = np.minimum(s * (x_ * qy - y_ * qx), s * (y_ - qy))
    return -np.sqrt(d1) * np.sign(d2)


def box_sdf(px_, py_, bx, by):
    dx, dy = np.abs(px_) - bx, np.abs(py_) - by
    return np.hypot(np.maximum(dx, 0), np.maximum(dy, 0)) + np.minimum(np.maximum(dx, dy), 0)


def crinkle(X, Y, seed):
    rng = np.random.default_rng(seed)
    n = np.zeros_like(X)
    for _ in range(7):
        ang, f, ph = rng.uniform(0, math.pi), rng.uniform(16, 60), rng.uniform(0, 2 * math.pi)
        n += np.sin((X * math.cos(ang) + Y * math.sin(ang)) * f + ph)
    return n / 7


def paper(dz, X, Y, cell, px, seed):
    """The wrapping paper's pattern at paper coordinates X, Y (studs). cell = motif spacing."""
    img = np.empty(X.shape + (3,), np.float32)
    img[:] = srgb(dz["base"])
    kind, ink, ink2 = dz["paper"], dz["ink"], dz["ink2"]
    if kind in ("snowflakes", "frost"):
        qx, qy, col, row = tile(X, Y, cell)
        rnd = hash2(col, row, seed)
        qx, qy = rotate(qx, qy, rnd * 1.0)
        size = cell * (0.30 + 0.08 * rnd) * (0.85 if kind == "frost" else 1.0)
        paint(img, ink, cover(snowflake_sdf(qx, qy, size), px))
        qx, qy, col, row = tile(X + cell * 0.25, Y + cell * 0.5, cell)
        paint(img, ink2, cover(np.hypot(qx, qy) - cell * (0.045 if kind == "snowflakes" else 0.06), px))
        if kind == "frost":
            qx, qy, col, row = tile(X + cell * 0.75, Y + cell * 0.25, cell * 0.5)
            paint(img, ink, cover(np.hypot(qx, qy) - cell * 0.025, px) * 0.8)
    elif kind == "trees":
        qx, qy, col, row = tile(X, Y, cell)
        s = cell * 0.92
        tree = np.minimum(np.minimum(tri_sdf(qx, qy, 0.36 * s, 0.15 * s, 0.24 * s), tri_sdf(qx, qy, 0.22 * s, 0.22 * s, 0.28 * s)),
                          tri_sdf(qx, qy, 0.06 * s, 0.29 * s, 0.31 * s))
        paint(img, (120, 72, 36), cover(box_sdf(qx, qy + 0.30 * s, 0.045 * s, 0.06 * s), px))
        paint(img, ink, cover(tree, px))
        inside = cover(tree + 0.01 * s, px)
        # a garland of lights wound round each tier: a thin gold line with coloured bulbs on it
        lights = [(255, 64, 64), (255, 226, 80), (90, 210, 255), (255, 120, 210)]
        n_bulb = 0
        for y0, slope in ((0.20, 0.55), (0.04, 0.45), (-0.13, 0.40)):
            line = np.abs(qy - (y0 * s + slope * qx)) - 0.012 * s
            paint(img, (250, 214, 110), cover(line, px) * inside)
            for bx in (-0.16, -0.05, 0.06, 0.17):
                if abs(bx) > 0.22 + (0.06 - y0) * 0.7:
                    continue
                by = y0 + slope * bx
                bulb = np.hypot(qx - bx * s, qy - by * s) - 0.032 * s
                paint(img, lights[n_bulb % 4], cover(bulb, px) * cover(tree - 0.005 * s, px))
                n_bulb += 1
        paint(img, ink2, cover(star5_sdf(qx, qy - 0.385 * s, 0.075 * s), px))
        qx, qy, col, row = tile(X + cell * 0.5, Y + cell * 0.1, cell * 0.5)
        rnd = hash2(col, row, seed + 3)
        paint(img, (235, 240, 255), cover(np.hypot(qx - (rnd - 0.5) * cell * 0.3, qy) - cell * 0.018, px) * (1 - inside))
    elif kind == "stars":
        qx, qy, col, row = tile(X, Y, cell)
        rnd = hash2(col, row, seed)
        qx, qy = rotate(qx, qy, (rnd - 0.5) * 0.9)
        paint(img, (120, 88, 20), cover(star5_sdf(qx + 0.012 * cell, qy - 0.012 * cell, cell * 0.24), px) * 0.5)
        paint(img, ink, cover(star5_sdf(qx, qy, cell * 0.24), px))
        qx, qy, col, row = tile(X + cell * 0.5, Y + cell * 0.5, cell * 0.5)
        paint(img, ink2, cover(np.hypot(qx, qy) - cell * 0.03, px))
    elif kind == "candy":
        sd = (X + Y) / math.sqrt(2)
        period = cell * 0.55
        f = np.mod(sd, period) / period
        paint(img, ink, cover((np.abs(f - 0.22) - 0.20) * period, px))
        paint(img, ink2, cover(np.abs(f - 0.70) * period - 0.035 * period, px))
    elif kind == "dots":
        qx, qy, col, row = tile(X, Y, cell * 0.6)
        paint(img, ink, cover(np.hypot(qx, qy) - cell * 0.13, px))
        qx, qy, col, row = tile(X + cell * 0.3, Y + cell * 0.3, cell * 0.6)
        paint(img, ink2, cover(np.hypot(qx, qy) - cell * 0.05, px))
    elif kind == "pinstripe":
        f = np.mod(X - Y, cell * 0.5) / (cell * 0.5)
        paint(img, ink, cover(np.abs(f - 0.5) * cell * 0.5 - cell * 0.03, px))
        qx, qy, col, row = tile(X + Y, Y, cell * 0.5)
        paint(img, ink2, cover(np.hypot(qx, qy) - cell * 0.05, px) * cover(-(np.abs(f - 0.5) * cell * 0.5 - cell * 0.09), px))
    img *= (1.0 + 0.03 * crinkle(X, Y, seed))[..., None]
    return img


def satin(q, rgb, accent):
    """A satin ribbon across its width, q = 0..1: dark rims, an accent pinstripe each side, a soft sheen."""
    col = np.empty(q.shape + (3,), np.float32)
    col[:] = srgb(rgb)
    sheen = 0.38 * np.exp(-((q - 0.40) / 0.12) ** 2)
    col += (1 - col) * sheen[..., None]
    col *= (1 - 0.12 * np.exp(-((q - 0.74) / 0.10) ** 2))[..., None]
    stripe = np.clip(1 - (np.minimum(np.abs(q - 0.12), np.abs(q - 0.88)) - 0.018) / 0.012, 0, 1)
    col = col * (1 - stripe[..., None]) + srgb(accent) * stripe[..., None]
    col *= np.where((q < 0.035) | (q > 0.965), 0.62, 1.0)[..., None]
    return col


img = np.zeros((ATLAS, ATLAS, 3), np.float32)
img[:] = srgb((128, 128, 128))


def cell_grid(key, scale, centred=True):
    x0, y0, w, hgt = LAYOUT[key]
    i = np.arange(w) + 0.5
    j = np.arange(hgt) + 0.5
    if centred:
        X, Y = np.meshgrid((i - w / 2) / scale, (j - hgt / 2) / scale)
    else:
        X, Y = np.meshgrid((i - PAD) / scale, (j - PAD) / scale)
    return x0, y0, w, hgt, X, Y


for n, dz in enumerate(DESIGNS):
    h, R, hf, Rp, c = plate_geometry(dz)
    cell = 0.09 + 0.16 * dz["d"]
    # the face disc, with the paper gathered into soft pleats where it tucks into the hole
    x0, y0, w, hgt, X, Y = cell_grid("disc_" + dz["name"], PX)
    face = paper(dz, X, Y, cell, 1 / PX, n * 11)
    r = np.hypot(X, Y)
    th = np.arctan2(Y, X)
    near = np.clip(1 - (r - BORE) / 0.17, 0, 1) ** 1.6
    face *= (1 - near * (0.10 + 0.12 * (0.5 + 0.5 * np.sin(th * 22))))[..., None]
    img[y0:y0 + hgt, x0:x0 + w] = face
    # the rim strip: s round the circumference, t over the rounded edge; the motif row centred on the edge, its spacing
    # fitted so the pattern repeats exactly once round (no seam)
    rim_pts = rim_outline(hf, Rp, c)[0]
    rim_len = path_length(rim_pts)[-1]
    circ = 2 * math.pi * Rp
    rcell = min(cell, max(rim_len * 1.25, 0.12))
    rcell = circ / max(1, round(circ / rcell))
    x0, y0, w, hgt, S, T = cell_grid("rim_" + dz["name"], PX, centred=False)
    # (a tree would lie on its side round the rim, so the tree paper's rim gets its gold stars and snow instead)
    rim_dz = dict(dz, paper="stars", ink=dz["ink2"], ink2=(235, 240, 255)) if dz["paper"] == "trees" else dz
    img[y0:y0 + hgt, x0:x0 + w] = paper(rim_dz, S, T - rim_len / 2 + rcell / 2, rcell, 1 / PX, n * 11 + 5)
    # the ribbon swatch
    x0, y0, w, hgt, _, Q = cell_grid("rib_" + dz["name"], 1, centred=False)
    img[y0:y0 + hgt, x0:x0 + w] = satin(np.clip(Q / (hgt - 2 * PAD), 0, 1), dz["ribbon"], dz["accent"])

x0, y0, w, hgt, _, Q = cell_grid("rib_Bow", 1, centred=False)
img[y0:y0 + hgt, x0:x0 + w] = satin(np.clip(Q / (hgt - 2 * PAD), 0, 1), BOW["ribbon"], BOW["accent"])

# the gift tag: cream card, a red inset border, the string's eyelet (CENTRAL itself is modelled, in the ink colour)
x0, y0, w, hgt, X, Y = cell_grid("tag", TAGPX)
card = np.empty(X.shape + (3,), np.float32)
card[:] = srgb(TAG["card"])
card *= (1.0 + 0.025 * crinkle(X * 3, Y * 3, 99))[..., None]
inset = np.maximum(box_sdf(X, Y, TAG_W / 2 - 0.014, TAG_H / 2 - 0.014),
                   (X * np.sign(X) * 0.7071 + Y * 0.7071) - (TAG_W / 2 + TAG_H / 2 - TAG_CLIP - 0.02) * 0.7071)
paint(card, TAG["ink"], cover(np.abs(inset) - 0.004, 1 / TAGPX))
eye = np.hypot(X, Y - (TAG_H / 2 - 0.026))
paint(card, (226, 180, 60), cover(eye - 0.013, 1 / TAGPX))
paint(card, (70, 50, 40), cover(eye - 0.007, 1 / TAGPX))
img[y0:y0 + hgt, x0:x0 + w] = card
for key, rgb in (("solid_ink", TAG["ink"]), ("solid_string", TAG["string"])):
    x0, y0, w, hgt = LAYOUT[key]
    img[y0:y0 + hgt, x0:x0 + w] = srgb(rgb)

atlas = bpy.data.images.new("XmasPlates_Atlas_01", ATLAS, ATLAS, alpha=False)
rgba = np.concatenate([np.clip(img, 0, 1), np.ones((ATLAS, ATLAS, 1), np.float32)], axis=2)
atlas.pixels.foreach_set(rgba.ravel())
atlas.filepath_raw = TEX_PATH
atlas.file_format = "PNG"
atlas.save()
atlas.filepath = TEX_PATH
print("texture saved:", TEX_PATH)

MAT = bpy.data.materials.new("XmasPlates_Atlas")
MAT.use_nodes = True
nodes = MAT.node_tree.nodes
bsdf = next(nd for nd in nodes if nd.type == "BSDF_PRINCIPLED")
tex = nodes.new("ShaderNodeTexImage")
tex.image = atlas
tex.interpolation = "Linear"
MAT.node_tree.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
bsdf.inputs["Roughness"].default_value = 0.5
MAT.diffuse_color = (0.8, 0.2, 0.2, 1)


def uv_px(key, px_x, px_y):
    x0, y0, _, _ = LAYOUT[key]
    return ((x0 + px_x) / ATLAS, (y0 + px_y) / ATLAS)


def rib_uv(key, q):
    x0, y0, w, hgt = LAYOUT[key]
    return ((x0 + w / 2) / ATLAS, (y0 + PAD + q * (hgt - 2 * PAD)) / ATLAS)


# ------------------------------------------------------------------------------------------------ geometry helpers
def make_piece(bm, uvl, polys):
    """polys: [(verts, uvs)] of ONE closed piece, consistently wound. Turns the whole piece outward (by its signed
    volume) and makes the faces with their UVs."""
    vol = 0.0
    for verts, _ in polys:
        p0 = verts[0].co
        for i in range(1, len(verts) - 1):
            vol += p0.dot(verts[i].co.cross(verts[i + 1].co))
    faces = []
    for verts, uvs in polys:
        if vol < 0:
            verts, uvs = verts[::-1], uvs[::-1]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, uvs):
            loop[uvl].uv = uv
        faces.append(f)
    return faces


def lathe(bm, uvl, profile, segments, uv_of):
    """Spins a closed (x, r) profile round the X axis. uv_of(i_point, i_edge, k_ring, theta) gives a corner's UV for
    the face along profile edge i_edge (point i_edge to i_edge + 1)."""
    n = len(profile)
    rings = []
    for k in range(segments):
        a = 2 * math.pi * k / segments
        rings.append([bm.verts.new((x_, r_ * math.cos(a), r_ * math.sin(a))) for x_, r_ in profile])
    polys = []
    for k in range(segments):
        k1 = (k + 1) % segments
        a0, a1 = 2 * math.pi * k / segments, 2 * math.pi * (k + 1) / segments
        for i in range(n):
            j = (i + 1) % n
            polys.append(([rings[k][i], rings[k][j], rings[k1][j], rings[k1][i]],
                          [uv_of(i, i, k, a0), uv_of(j, i, k, a0), uv_of(j, i, k + 1, a1), uv_of(i, i, k + 1, a1)]))
    return make_piece(bm, uvl, polys)


def tube(bm, uvl, sections, closed, uv_rib_key):
    """A ribbon: sections are [top-left, top-right, bottom-right, bottom-left] corners along its length."""
    q_of = [0.0, 1.0, 1.0, 0.0]
    verts = [[bm.verts.new(p) for p in sec] for sec in sections]
    n = len(sections)
    polys = []
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
            polys.append(([verts[i][a], verts[i][b], verts[j][b], verts[j][a]],
                          [rib_uv(uv_rib_key, q_of[a]), rib_uv(uv_rib_key, q_of[b]), rib_uv(uv_rib_key, q_of[b]),
                           rib_uv(uv_rib_key, q_of[a])]))
    if not closed:
        polys.append(([verts[0][3], verts[0][2], verts[0][1], verts[0][0]], [rib_uv(uv_rib_key, 0.5)] * 4))
        polys.append(([verts[-1][0], verts[-1][1], verts[-1][2], verts[-1][3]], [rib_uv(uv_rib_key, 0.5)] * 4))
    return make_piece(bm, uvl, polys)


def prism(bm, uvl, outline, origin, ax1, ax2, normal, z0, z1, uv_of):
    """Extrudes a 2D outline (in the plane origin + u*ax1 + v*ax2) from z0 to z1 along normal. uv_of(u, v) per corner."""
    origin, ax1, ax2, normal = Vector(origin), Vector(ax1), Vector(ax2), Vector(normal)
    bot = [bm.verts.new(origin + u * ax1 + v * ax2 + z0 * normal) for u, v in outline]
    top = [bm.verts.new(origin + u * ax1 + v * ax2 + z1 * normal) for u, v in outline]
    uvs = [uv_of(u, v) for u, v in outline]
    n = len(outline)
    polys = [(top, uvs), (bot[::-1], uvs[::-1])]
    for i in range(n):
        j = (i + 1) % n
        polys.append(([bot[i], bot[j], top[j], top[i]], [uvs[i], uvs[j], uvs[j], uvs[i]]))
    return make_piece(bm, uvl, polys)


# ------------------------------------------------------------------------------------------------ the plates
def build_plate(dz):
    name = dz["name"]
    h, R, hf, Rp, c = plate_geometry(dz)
    segments = 40 if R >= 0.6 else (32 if R >= 0.35 else 24)
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    rim_pts, rim_nrm = rim_outline(hf, Rp, c)
    rim_t = path_length(rim_pts)
    rim_len = rim_t[-1]
    # paper: -X face (hub to rim), the rim, +X face (rim to hub), the hole (chamfer, bore, chamfer)
    profile = [(-hf, BORE + HUB_E)] + rim_pts + [(hf, BORE + HUB_E), (hf - HUB_E, BORE), (-hf + HUB_E, BORE)]
    n_rim = len(rim_pts)
    region = ["face"] + ["rim"] * (n_rim - 1) + ["face", "bore", "bore", "bore"]
    t_of = {1 + i: rim_t[i] for i in range(n_rim)}
    t_of.update({0: 0.0, n_rim + 1: rim_len, n_rim + 2: rim_len * 0.66, n_rim + 3: rim_len * 0.33})
    circ_px = 2 * math.pi * Rp * PX
    dkey, rkey = "disc_" + name, "rim_" + name
    _, _, dw, dh = LAYOUT[dkey]

    def uv_of(i_pt, i_edge, k, a):
        x_, r_ = profile[i_pt]
        if region[i_edge] in ("face", "bore"):   # the hole takes the disc's shaded middle
            return uv_px(dkey, dw / 2 + r_ * math.cos(a) * PX, dh / 2 + r_ * math.sin(a) * PX)
        return uv_px(rkey, PAD + a / (2 * math.pi) * circ_px, PAD + t_of[i_pt] * PX)

    lathe(bm, uvl, profile, segments, uv_of)

    # the ribbon: four arms from the hole over each face and round the rim (two bands crossing at the hub)
    r_s = BORE + HUB_E + 0.008
    path = [(-hf, r_s)] + rim_pts + [(hf, r_s)]
    nrm = [(-1.0, 0.0)] + rim_nrm + [(1.0, 0.0)]
    half_w = dz["rw"] / 2
    start = 0.0 if dz["cross"] == "+" else math.pi / 4
    for arm in range(4):
        theta = start + arm * math.pi / 2
        sections = []
        for (px_, pr), (nx, nr) in zip(path, nrm):
            sec = []
            for off in (RIB_T, -RIB_SINK):
                # a straight band: each edge half the ribbon's width from the arm's centre line (on the rim the edges
                # stand a hair further out than the centre, so the underside sinks a little deeper)
                xx, rr = px_ + nx * off, pr + nr * off
                sec.append([Vector((xx, rr * math.cos(theta) - s * half_w * math.sin(theta),
                                    rr * math.sin(theta) + s * half_w * math.cos(theta))) for s in (1, -1)])
            (tl, tr), (bl, br) = sec
            sections.append([tl, tr, br, bl])
        tube(bm, uvl, sections, False, "rib_" + name)
    obj = B.finish(name, bm, MAT)
    return obj, segments


plates = {}
x_stack = SLEEVE_START
for dz in DESIGNS:
    obj, seg = build_plate(dz)
    obj.location = (x_stack + dz["t"] / 2, 0, 0)     # stacked on the right sleeve in loading order, as Barbell_01
    x_stack += dz["t"]
    plates[dz["name"]] = obj
    size = obj.dimensions
    want = (dz["t"], dz["d"], dz["d"])
    assert all(abs(a - b) < 2e-4 for a, b in zip(size, want)), f"{obj.name} is {tuple(size)}, BarLoad wants {want}"


# ------------------------------------------------------------------------------------------------ the bow (Collar_Lock)
def build_bow():
    """Collar-local: x = 0 is the outermost plate's face, +X points away from it, the bar's line is y = z = 0."""
    bm = bmesh.new()
    uvl = bm.loops.layers.uv.new("UVMap")
    X = Vector((1, 0, 0))

    # the knot: a puffy ribbon cuff round the sleeve (it is what clamps the plates, like the lock collar)
    k_x0, k_x1, k_r0, k_r1, k_c = 0.0, 0.196, 0.178, 0.240, 0.024
    prof = []
    for cx, cr, a0 in ((k_x1 - k_c, k_r1 - k_c, 0.0), (k_x0 + k_c, k_r1 - k_c, 90.0), (k_x0 + k_c, k_r0 + k_c, 180.0),
                       (k_x1 - k_c, k_r0 + k_c, 270.0)):
        for s in range(4):
            a = math.radians(a0 + 30 * s)
            prof.append((cx + k_c * math.cos(a), cr + k_c * math.sin(a)))
    prof = prof[::-1]
    lathe(bm, uvl, prof, 28, lambda i, e, k, a: rib_uv("rib_Bow", (prof[i][0] - k_x0) / (k_x1 - k_x0)))

    # two loops: flattened petals of ribbon, rising from the knot up and out
    loop_w, loop_th, a0, L = 0.15, 0.012, 0.19, 0.34
    x_mid = 0.222 - 0.107
    ss = np.linspace(0, 2 * math.pi, 400)
    peak = float(np.max(np.abs(np.sin(ss) * (0.35 + 0.325 * (1 - np.cos(ss))))))
    hb = (0.107 - loop_th / 2) / peak
    for side in (1, -1):
        ang = math.radians(40)
        d = Vector((0, side * math.cos(ang), math.sin(ang)))
        e = X.cross(d).normalized()
        sections = []
        n = 44
        for i in range(n):
            s = 2 * math.pi * i / n
            a = a0 + L * (1 - math.cos(s)) / 2
            b = hb * math.sin(s) * (0.35 + 0.325 * (1 - math.cos(s)))
            da = L * math.sin(s) / 2
            db = hb * (math.cos(s) * (0.35 + 0.325 * (1 - math.cos(s))) + math.sin(s) * 0.325 * math.sin(s))
            p = d * a + X * (x_mid + b)
            nn = (d * db - X * da).normalized()
            sections.append([p + e * loop_w / 2 + nn * loop_th / 2, p - e * loop_w / 2 + nn * loop_th / 2,
                             p - e * loop_w / 2 - nn * loop_th / 2, p + e * loop_w / 2 - nn * loop_th / 2])
        tube(bm, uvl, sections, True, "rib_Bow")
    top = max(v.co.z for v in bm.verts)

    # two tails lying on the plate's face, curling a little, with fishtail (V-cut) ends
    t_a0, t_a1, notch = 0.17, 0.40, 0.05
    for side in (1, -1):
        beta = math.radians(32)
        d = Vector((0, side * math.sin(beta), -math.cos(beta)))
        e = Vector((0, side * math.cos(beta), side * math.sin(beta)))
        width = lambda a: 0.115 + 0.025 * (a - t_a0) / (t_a1 - t_a0)  # noqa: E731
        bend = lambda a: 0.02 * math.sin(math.pi * (a - t_a0) / (t_a1 - t_a0))  # noqa: E731
        aa = [t_a0 + (t_a1 - t_a0) * k / 6 for k in range(7)]
        outline = [(a, bend(a) + width(a) / 2) for a in aa]
        outline.append((t_a1 - notch, bend(t_a1)))
        outline += [(a, bend(a) - width(a) / 2) for a in reversed(aa)]
        prism(bm, uvl, outline, (0, 0, 0), d, e, X, 0.0015, 0.0135,
              lambda a, v: rib_uv("rib_Bow", min(1, max(0, 0.5 + (v - bend(a)) / width(a)))))
    tails_low = min(v.co.z for v in bm.verts)

    # the gift tag hangs straight down from the knot over the tails; its bottom matches the loops' top, so the
    # collar's bounding box is centred on the bar's line (the game then needs no offset for it)
    tag_bottom = -top
    assert tails_low > tag_bottom + 0.005, "the tails hang below the tag"
    zc = tag_bottom + TAG_H / 2
    tw, th_, k = TAG_W / 2, TAG_H / 2, TAG_CLIP
    outline = [(-tw, -th_), (tw, -th_), (tw, th_ - k), (tw - k, th_), (-tw + k, th_), (-tw, th_ - k)]
    tx0, ty0, tww, thh = LAYOUT["tag"]
    prism(bm, uvl, outline, (0, 0, zc), (0, 1, 0), (0, 0, 1), X, 0.016, 0.026,
          lambda u, v: uv_px("tag", tww / 2 + u * TAGPX, thh / 2 + v * TAGPX))
    # its string, up into the knot
    s_top, s_bot = -k_r0 - 0.03, zc + th_ - 0.026
    sx0, sy0, sw, sh = LAYOUT["solid_string"]
    string_uv = ((sx0 + sw / 2) / ATLAS, (sy0 + sh / 2) / ATLAS)
    prism(bm, uvl, [(-0.006, s_bot), (0.006, s_bot), (0.006, s_top), (-0.006, s_top)], (0, 0, 0), (0, 1, 0), (0, 0, 1), X,
          0.020, 0.030, lambda u, v: string_uv)

    # CENTRAL on the tag (the gear brand), modelled, in the tag's ink colour
    curve = bpy.data.curves.new("_tagtext", "FONT")
    curve.body = H.BRAND
    curve.font = B.font
    curve.size = 1.0
    curve.extrude = 0.5
    curve.resolution_u = 2
    curve.align_x, curve.align_y = "CENTER", "CENTER"
    tob = bpy.data.objects.new("_tagtext", curve)
    B.coll.objects.link(tob)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(tob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tob, do_unlink=True)
    bpy.data.curves.remove(curve)
    xs = [v.co.x for v in mesh.vertices]
    ys = [v.co.y for v in mesh.vertices]
    sc = 0.19 / (max(xs) - min(xs))
    mx, my = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    depth = 0.0045
    ix0, iy0, iw, ih = LAYOUT["solid_ink"]
    ink_uv = ((ix0 + iw / 2) / ATLAS, (iy0 + ih / 2) / ATLAS)
    # text x -> +Y, text up -> +Z, text depth -> +X (read from the outer side; a proper rotation, not a mirror)
    tverts = [bm.verts.new((0.0255 + (v.co.z + 0.5) * depth, (v.co.x - mx) * sc, zc - 0.014 + (v.co.y - my) * sc))
              for v in mesh.vertices]
    polys = [([tverts[i] for i in p.vertices], [ink_uv] * len(p.vertices)) for p in mesh.polygons]
    bpy.data.meshes.remove(mesh)
    make_piece(bm, uvl, polys)
    return B.finish("Collar_Lock", bm, MAT)


bow = build_bow()
# (Builder.finish puts the object at its own box centre, here still in collar-local space)
centre_err = max(abs(c) for c in (bow.location.y, bow.location.z))
assert centre_err < 1e-4, f"the bow's box is off the bar's line by {centre_err}"
bow.location = (x_stack + bow.dimensions.x / 2, 0, 0)
print(f"Collar_Lock size {tuple(round(v, 4) for v in bow.dimensions)}")
assert abs(bow.dimensions.x - COLLAR_W) < 1e-3, "the bow must keep the collar's width along the bar"

# The template's own parts are not drawn in the previews (copies are, below).
TEMPLATE = list(B.coll.objects)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in TEMPLATE}
print("triangles:", tris, "| total", sum(tris.values()))

# ------------------------------------------------------------------------------------------------ save + export
blend_path = os.path.join(OUT, "Barbell_Xmas_01.blend")
glb_path = os.path.join(OUT, "Barbell_Xmas_01.glb")
for ob in bpy.context.scene.objects:
    ob.select_set(ob in TEMPLATE)
bpy.ops.export_scene.gltf(filepath=glb_path, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
print("exported", glb_path)

# ------------------------------------------------------------------------------------------------ previews
preview = bpy.data.collections.new("Preview")
bpy.context.scene.collection.children.link(preview)
with bpy.data.libraries.load(BARBELL_BLEND, link=False) as (src, dst):
    dst.objects = [n for n in src.objects if n in ("Bar_Shaft", "Bar_Sleeves")]
bar_parts = []
for ob in dst.objects:
    ob.name = "Preview_" + ob.name
    preview.objects.link(ob)
    bar_parts.append(ob)
for ob in TEMPLATE:
    ob.hide_render = True


def copy(src_ob, loc, scale=(1, 1, 1), rot_z=0.0, tag=""):
    ob = bpy.data.objects.new(f"Preview_{src_ob.name}{tag}", src_ob.data)
    ob.location = loc
    ob.scale = scale
    ob.rotation_euler = (0, 0, rot_z)
    preview.objects.link(ob)
    return ob


# a loaded bar as StationVisuals.setLoad builds it: 2 x 25, 20, 10, 5 and the collar a side (195 kg), lying on the floor
BAR_Z = 1.0
load = ["Plate_25", "Plate_25", "Plate_20", "Plate_10", "Plate_5"]
bar_set = list(bar_parts)
for ob in bar_parts:
    ob.location.z += BAR_Z
for side in (1, -1):
    xx = SLEEVE_START
    for name in load:
        t = plates[name].dimensions.x
        bar_set.append(copy(plates[name], (side * (xx + t / 2), 0, BAR_Z), tag=f"_{side}_{xx:.2f}"))
        xx += t
    # the collar's height and depth shrink by BarLoad.CollarScale; on the left sleeve it is turned half a turn
    bar_set.append(copy(bow, (side * (xx + bow.dimensions.x / 2), 0, BAR_Z), (1, COLLAR_SCALE, COLLAR_SCALE),
                        0.0 if side > 0 else math.pi, tag=f"_{side}"))

# single plates standing on edge, for their own pictures, and a line-up of the set
singles = {}
lineup = []
for i, dz in enumerate(DESIGNS):
    singles[dz["name"]] = copy(plates[dz["name"]], (0, 40 + i * 10, dz["d"] / 2), tag="_single")
y_line = -40.0
for dz in DESIGNS:
    lineup.append(copy(plates[dz["name"]], (0, y_line + dz["d"] / 2, dz["d"] / 2), tag="_lineup"))
    y_line += dz["d"] + 0.35
line_mid = (-40.0 + y_line - 0.35) / 2

floor_mesh = bpy.data.meshes.new("Preview_Floor")
fbm = bmesh.new()
bmesh.ops.create_grid(fbm, x_segments=1, y_segments=1, size=200)
fbm.to_mesh(floor_mesh)
fbm.free()
floor = bpy.data.objects.new("Preview_Floor", floor_mesh)
floor.location.z = -0.0008
preview.objects.link(floor)
floor.data.materials.append(H.material("Preview_FloorRubber", (0.045, 0.045, 0.05), 0.0, 0.85))
platform = bpy.data.objects.new("Preview_PlatformWood", bpy.data.meshes.new("Preview_PlatformWood"))
pbm = bmesh.new()
bmesh.ops.create_grid(pbm, x_segments=1, y_segments=1, size=1)
pbm.transform(Matrix.Diagonal((6.5, 2.2, 1, 1)))
pbm.to_mesh(platform.data)
pbm.free()
platform.location.z = -0.0004
platform.data.materials.append(H.material("Preview_PlatformWoodMat", (0.42, 0.25, 0.12), 0.0, 0.6))
preview.objects.link(platform)

bpy.ops.wm.save_as_mainfile(filepath=blend_path)
print("saved", blend_path)

if RENDER:
    scene = bpy.context.scene
    for m in bpy.data.materials:
        m.use_backface_culling = True
        if hasattr(m, "use_backface_culling_shadow"):
            m.use_backface_culling_shadow = True
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.view_settings.view_transform = "Standard"
    scene.eevee.taa_render_samples = 64
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    bg = next(nd for nd in world.node_tree.nodes if nd.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.42, 0.44, 0.48, 1)
    bg.inputs[1].default_value = 0.75

    def sun(name, energy, direction, shadow):
        data = bpy.data.lights.new(name, "SUN")
        data.energy = energy
        data.use_shadow = shadow
        data.angle = math.radians(4)
        ob = bpy.data.objects.new(name, data)
        ob.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(ob)
        return ob

    key = sun("PreviewKey", 3.2, (-0.45, 0.55, -0.70), True)
    sun("PreviewFill", 0.9, (0.5, -0.4, -0.3), False)
    cam = bpy.data.objects.new("PreviewCam", bpy.data.cameras.new("PreviewCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam

    everything = [ob for ob in preview.objects]

    def show(objs):
        keep = set(objs) | {floor}
        for ob in everything:
            ob.hide_render = ob not in keep

    def shoot(fname, eye, target, lens, res=(1600, 900), key_dir=None, floor_on=True):
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        cam.data.clip_start = 0.02
        floor.hide_render = not floor_on
        platform.hide_render = not floor_on or platform.hide_render
        if key_dir:
            key.rotation_euler = Vector(key_dir).to_track_quat("-Z", "Y").to_euler()
        scene.render.resolution_x, scene.render.resolution_y = res
        scene.render.filepath = os.path.join(PICS, fname)
        bpy.ops.render.render(write_still=True)
        print("rendered", fname)

    # each plate: its face straight on, and its edge (rim and ribbon) from a raised three-quarter angle
    for dz in DESIGNS:
        ob = singles[dz["name"]]
        show([ob])
        platform.hide_render = True
        c0 = ob.location
        dist = dz["d"] * 1.6 + 0.25
        shoot(f"plate_{dz['name']}_face.png", c0 + Vector((dist, 0, 0)), c0, 50, (900, 900), (-0.75, 0.35, -0.55), False)
        shoot(f"plate_{dz['name']}_edge.png", c0 + Vector((dist * 0.55, -dist * 0.75, dist * 0.38)), c0, 50, (900, 900),
              (-0.45, 0.55, -0.70), False)

    show(lineup)
    platform.hide_render = True
    shoot("plates_lineup.png", (12.5, line_mid - 1.5, 2.6), (0, line_mid, 0.7), 34, (1600, 900), (-0.6, 0.45, -0.66))

    show(bar_set + [platform])
    shoot("bar_195kg_three_quarter.png", (7.4, -6.6, 3.6), (1.2, 0, 0.9), 30, key_dir=(-0.45, 0.55, -0.70))
    shoot("bar_195kg_lifter_view.png", (0, -6.6, 4.6), (0, 0, 1.0), 25, key_dir=(-0.25, 0.6, -0.75))
    shoot("bar_195kg_bow_right.png", (6.6, -2.3, 1.75), (4.05, 0, 1.0), 45, key_dir=(-0.6, 0.4, -0.65))
    shoot("bar_195kg_bow_left.png", (-6.6, -2.3, 1.75), (-4.05, 0, 1.0), 45, key_dir=(0.6, 0.4, -0.65))

print("DONE")
