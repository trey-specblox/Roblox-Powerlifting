# BAR SKINS from the WINTER CRATE (GAME_DESIGN 35.2; the user, 2026-12-27: "add bar skins to the crate").
#
#   CandyCane    CANDY CANE     red and white twist, a peppermint on each end
#   FairyLights  FAIRY LIGHTS   evergreen garland with glowing lamps, a wreath at each collar, a gold star on each end
#   Icicle       ICICLE         cracked ice, a roll of snow at each collar, ice crystals on each end
#   YuleLog      YULE LOG       bark, a red ribbon at each collar, a cut log with holly and snow on each end
#
# LOOKS ONLY, AND THE SAME BAR: the shaft (0.10) and the sleeves (0.17) keep Barbell_02's own radius and length exactly, so
# hands, backs, racks and plates touch it as before. Only the inner flange (away from the hands, inside of the plates) and
# the bar's ends carry real 3D pieces. The pattern is in the bar's own surface, nothing is stuck on.
# ONE mesh part, ONE 1024 picture set a bar (server StationVisuals hides the plain bar's parts and lays this on them).
#
#   blender -b --gpu-backend opengl --factory-startup --python art/scripts/build_bar_skins_01.py -- <skin> [--no-render]
# Writes art/bars/<skin>/Bar_<skin>_01.blend, .glb and the four pictures (Color, Roughness, Metal, Normal; Glow too for FairyLights).
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as H  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
SKIN = argv[0]
OUT = os.path.join(HERE, "..", "bars", SKIN)
os.makedirs(OUT, exist_ok=True)
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

T = 1024
TILE, SLEEVE_TILE = 6.5 / 4, 4.27  # studs along the bar for one width of the picture
SHAFT, SLEEVE = (0, 384), (384, 640)  # rows
DISC = (4, 644, 376)  # x, y, size
RING = (400, 1020, 648, 760)  # x0, x1, row0, row1: the flange's strip (three times round)
CELLS = [(400 + 124 * (i % 5), 776 + 124 * (i // 5), 116) for i in range(10)]  # small patches of one stuff each
rng = np.random.default_rng(sum(map(ord, SKIN)))


# ------------------------------------------------------------------------------------------------ the picture
def pnoise(h, w, size, seed, aspect=1.0):
    """Smooth noise about 0 +- 1 that repeats at all four edges. `aspect` > 1: drawn out along the bar."""
    r = np.random.default_rng(seed).standard_normal((h, w))
    fy, fx = np.fft.fftfreq(h)[:, None], np.fft.fftfreq(w)[None, :]
    g = np.exp(-2 * (np.pi * size) ** 2 * (fy ** 2 + (fx * aspect) ** 2))
    n = np.real(np.fft.ifft2(np.fft.fft2(r) * g))
    return n / (n.std() * 1.6 + 1e-9)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Patch:
    """h x w pixels: colour, roughness, metal, height (in pixels), glow."""

    def __init__(self, h, w, colour, rough=0.5, metal=0.0):
        self.c = np.ones((h, w, 3)) * np.array(colour, float)
        self.r, self.m, self.z, self.g = np.full((h, w), rough), np.full((h, w), metal), np.zeros((h, w)), np.zeros((h, w))
        self.y, self.x = np.meshgrid(np.arange(h) + 0.5, np.arange(w) + 0.5, indexing="ij")
        self.h, self.w = h, w

    def put(self, k, colour, rough=None, metal=None, glow=None):
        k = np.clip(k, 0, 1)
        self.c = self.c * (1 - k[..., None]) + np.array(colour, float) * k[..., None]
        for name, v in (("r", rough), ("m", metal), ("g", glow)):
            if v is not None:
                setattr(self, name, getattr(self, name) * (1 - k) + v * k)

    def shade(self, k):
        self.c *= np.asarray(k)[..., None]


def cracks(h, w, n, seed, stretch=1.0):
    """Distance in pixels to the borders of a repeating net of cells."""
    r = np.random.default_rng(seed)
    pts = np.stack([r.uniform(0, h, n), r.uniform(0, w, n)], -1)
    y, x = np.meshgrid(np.arange(h) + 0.5, np.arange(w) + 0.5, indexing="ij")
    y, x = y + 5 * pnoise(h, w, 9, seed + 1), x + 5 * pnoise(h, w, 9, seed + 2)
    a, b = np.full((h, w), 1e9), np.full((h, w), 1e9)
    for py, px in pts:
        dy, dx = np.abs(y - py) % h, np.abs(x - px) % w
        d = np.hypot(np.minimum(dy, h - dy), np.minimum(dx, w - dx) / stretch)
        b = np.minimum(b, np.maximum(d, a))
        a = np.minimum(a, d)
    return b - a


def twist(p, turns):
    """0 to 1 across one turn of a stripe winding round the bar (`turns` of them in one width of the picture)."""
    return (p.y / p.h + p.x / p.w * turns) % 1


def stripe(t, a, b, soft):
    d = np.abs((t - (a + b) / 2 + 0.5) % 1 - 0.5) - (b - a) / 2
    return ss(soft, -soft, d)


RED, WHITE, GREEN, GOLD = (176, 10, 26), (232, 226, 218), (10, 92, 44), (222, 160, 52)


def candy(h, w, turns, thin):
    p = Patch(h, w, WHITE, 0.16)
    t = twist(p, turns)
    p.shade(1 + 0.02 * pnoise(h, w, 30, 3))
    soft = 2.0 / h
    k = stripe(t, 0.02, 0.44, soft)
    p.put(k, RED)
    p.put(stripe(t, 0.60, 0.655, soft), RED)
    p.put(stripe(t, 0.81, 0.865, soft), thin)
    p.z = 1.6 * np.minimum(1, k)
    return p


def disc_xy(p):
    q = p.w / 2
    x, y = (p.x - q) / q, (q - p.y) / q
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def candycane():
    shaft, sleeve = candy(384, T, 2, RED), candy(256, T, 4, GREEN)
    d = Patch(376, 376, WHITE, 0.14)
    x, y, r, a = disc_xy(d)
    swirl = (a / (2 * np.pi) * 6 + 0.75 * r) % 1
    d.put(stripe(swirl, 0.0, 0.5, 0.012 / np.maximum(r, 0.08)), RED)
    d.put(stripe(swirl, 0.70, 0.76, 0.012 / np.maximum(r, 0.08)), GREEN)
    d.shade(1 - 0.14 * ss(0.75, 1.0, r))
    d.z = 5 * np.sqrt(np.clip(1 - r ** 2, 0, 1))
    ring = Patch(112, 620, WHITE, 0.16)
    ring.put(stripe((ring.x / ring.w * 6 + ring.y / ring.h * 0.6) % 1, 0, 0.5, 0.02), RED)
    return shaft, sleeve, d, ring, [Patch(116, 116, c, r) for c, r in ((WHITE, 0.14), (RED, 0.14), (GREEN, 0.3))]


LAMPS = [(255, 44, 30), (255, 190, 40), (40, 150, 255), (60, 230, 90), (255, 70, 190)]


def needles(h, w, seed, count=1500):
    """Fir: thousands of short needles lying over each other, all ways but mostly along the bar."""
    r = np.random.default_rng(seed)
    p = Patch(h, w, (10, 54, 28), 0.75)
    tone = pnoise(h, w, 40, seed)
    for i in range(count):
        cy, cx, long = r.uniform(0, h), r.uniform(0, w), r.uniform(12, 24)
        a = r.normal(0, 0.55) + (np.pi if r.random() < 0.5 else 0)
        n = int(long * 2)
        light = 0.45 + 0.55 * i / count + r.uniform(-0.1, 0.1)
        for wide in (-1, 0, 1):
            ys = (cy + np.sin(a) * np.linspace(0, long, n) + wide * np.cos(a) * 0.8).astype(int) % h
            xs = (cx + np.cos(a) * np.linspace(0, long, n) - wide * np.sin(a) * 0.8).astype(int) % w
            v = light * (1.0 if wide == 0 else 0.62) * (0.7 + 0.5 * np.linspace(0, 1, n))
            p.c[ys, xs] = np.array((44, 158, 74)) * v[:, None] + np.array((30, 34, 6)) * (r.random() < 0.2)
            p.z[ys, xs] = 2.4 * i / count + (0.8 if wide == 0 else 0)
    p.shade(1 + 0.14 * tone)
    return p


def lamp(p, cx, cy, R, colour):
    """A lit lamp: a bright drop with a halo on what is round it."""
    for ox in (-p.w, 0, p.w):
        for oy in (-p.h, 0, p.h):
            d = np.hypot(p.x - cx - ox, p.y - cy - oy)
            if d.min() > R * 4:
                continue
            halo = np.exp(-(d / (R * 1.9)) ** 2)
            p.put(0.75 * halo, colour, glow=0.5)
            k = ss(R + 0.8, R - 0.8, d)
            p.put(k, colour, 0.12, 0, 1.0)
            p.put(np.exp(-(d / (R * 0.45)) ** 2), tuple(0.45 * c + 140 for c in colour), 0.1, 0, 1.0)
            p.z = np.maximum(p.z, 6 * np.sqrt(np.clip(1 - (d / R) ** 2, 0, 1)))


def fairylights():
    shaft = needles(384, T, 5)
    t = twist(shaft, 2)
    d = np.abs((t - 0.25 + 0.5) % 1 - 0.5) * 384
    bead = 0.55 + 0.45 * np.cos(shaft.x / T * 2 * np.pi * 64)
    k = ss(6.5, 4.5, d + 1.5 * (1 - bead))
    shaft.shade(1 - 0.5 * np.exp(-(d / 11) ** 2) * (1 - k))
    shaft.put(k, tuple(c * 1.0 for c in GOLD), 0.28, 0.6)
    shaft.shade(1 + 0.35 * k * (bead - 0.5))
    shaft.z += 3 * k * bead
    for i in range(14):
        x = (i + 0.5) / 14 * T
        y = ((0.75 - x / T * 2) % 1) * 384
        lamp(shaft, x, y, 14, LAMPS[(i * 3 + i // 7) % 5])
    sleeve = Patch(256, T, (8, 74, 36), 0.22)
    sleeve.shade(1 + 0.05 * pnoise(256, T, 24, 9))
    t = twist(sleeve, 4)
    sleeve.put(stripe(t, 0.42, 0.58, 0.006), GOLD, 0.28, 0.6)
    sleeve.put(stripe(t, 0.36, 0.385, 0.006) + stripe(t, 0.615, 0.64, 0.006), GOLD, 0.28, 0.6)
    star = Patch(376, 376, GOLD, 0.26, 0.55)
    x, y, r, a = disc_xy(star)
    ray = np.abs(((a - np.pi / 2) / (2 * np.pi / 5)) % 1 - 0.5) * 2  # 1 on a point's own line
    star.shade(0.80 + 0.34 * (((a - np.pi / 2) / (2 * np.pi / 10)) % 2 < 1) + 0.05 * pnoise(376, 376, 3, 8))
    star.put(0.5 * ss(0.94, 1.0, ray) * (r < 0.98), (255, 224, 140), 0.2, 0.5)
    star.g[:] = 0.10
    ring = needles(112, 620, 15, 900)
    cells = [Patch(116, 116, c, 0.12) for c in LAMPS]
    for c in cells:
        c.g[:] = 1.0
        c.put(0.5 * np.exp(-((c.y - 40) / 26) ** 2), (255, 255, 255))
    red = Patch(116, 116, RED, 0.3)
    red.shade(1 - 0.18 * np.sin(red.x / 116 * np.pi * 4) ** 2)
    return shaft, sleeve, star, ring, cells + [red, Patch(116, 116, (190, 128, 34), 0.3, 0.55)]


def ice(h, w, seed, cells, deep, pale):
    p = Patch(h, w, deep, 0.12)
    n = pnoise(h, w, 34, seed, 0.6)
    p.put(ss(-0.9, 1.1, n), pale)
    p.put(0.35 * ss(0.2, 1.2, pnoise(h, w, 12, seed + 4)), (150, 200, 240))
    for k, (count, wide, strong) in enumerate(((cells, 2.2, 0.95), (cells * 3, 1.0, 0.45))):
        d = cracks(h, w, count, seed + 7 * k, 1.6)
        line = np.exp(-(d / wide) ** 2)
        p.put(0.45 * strong * np.exp(-(d / (wide * 6)) ** 2), (170, 214, 246), 0.3)
        p.put(strong * line, (226, 240, 252), 0.45)
        p.z -= 3 * strong * line
    frost = ss(0.55, 1.3, pnoise(h, w, 20, seed + 20)) * (0.7 + 0.3 * pnoise(h, w, 1.5, seed + 21))
    p.put(0.8 * np.clip(frost, 0, 1), (222, 234, 246), 0.85)
    p.z += 2 * np.clip(frost, 0, 1)
    return p


def snow(h, w, seed):
    p = Patch(h, w, (224, 230, 240), 0.92)
    n = pnoise(h, w, 10, seed)
    p.shade(1 + 0.05 * n + 0.03 * pnoise(h, w, 1.2, seed + 1))
    p.put(0.30 * ss(0.2, -1.4, n), (164, 188, 224))
    p.z = 5 * n + pnoise(h, w, 2, seed + 2)
    return p


def icicle():
    d = ice(376, 376, 31, 16, (30, 108, 190), (112, 184, 236))
    cells = []
    for i in range(6):
        c = Patch(116, 116, (52, 128, 206), 0.08)
        up = c.y / 116  # 0 at the point
        c.put(ss(0.75, 0.0, up), (176, 222, 250))
        c.put(0.5 * np.exp(-((c.x - 34 - 8 * i) / 9) ** 2), (220, 240, 255))
        c.put(0.6 * ss(0.78, 1.0, up), (214, 230, 244), 0.8)
        cells.append(c)
    return ice(384, T, 1, 26, (26, 100, 184), (104, 180, 234)), ice(256, T, 2, 16, (22, 86, 168), (84, 162, 224)), d, snow(112, 620, 5), cells


def yulelog():
    def bark(h, w, seed):
        p = Patch(h, w, (74, 46, 28), 0.88)
        n = pnoise(h, w, 9, seed, 6)
        ridge = np.abs(pnoise(h, w, 13, seed + 1, 7))
        p.shade(1 + 0.28 * n)
        p.put(0.85 * np.exp(-(ridge / 0.16) ** 2), (28, 16, 9))
        p.put(0.45 * ss(0.5, 1.5, pnoise(h, w, 5, seed + 2, 5)), (128, 88, 58))
        p.put(0.55 * ss(0.8, 1.5, pnoise(h, w, 22, seed + 3)), (86, 104, 46))  # (moss)
        p.z = 6 * np.clip(ridge, 0, 0.6) / 0.6 + 1.5 * n
        frost = np.clip(ss(0.75, 1.15, pnoise(h, w, 34, seed + 9) + 0.25 * pnoise(h, w, 4, seed + 7)) * (0.85 + 0.2 * pnoise(h, w, 1.3, seed + 8)), 0, 1)
        p.put(0.9 * frost, (222, 230, 240), 0.95)
        p.z += 2 * frost
        return p
    sleeve = Patch(256, T, (176, 124, 72), 0.6)
    g = pnoise(256, T, 5, 11, 9)
    sleeve.shade(1 + 0.13 * g)
    sleeve.put(0.4 * ss(0.6, 1.6, pnoise(256, T, 3, 12, 14)), (112, 68, 36))
    sleeve.z = 0.8 * g
    log = Patch(376, 376, (206, 156, 96), 0.7)
    x, y, r, a = disc_xy(log)
    rr = r + 0.022 * pnoise(376, 376, 26, 4) + 0.02 * np.sin(a * 3 + 1)
    rings = 0.5 + 0.5 * np.cos(rr * 2 * np.pi * 11 + 1.5 * rr * 6)
    log.shade(1 - 0.24 * rings ** 3)
    log.put(0.35 * ss(0.55, 0.0, r), (164, 104, 54))
    for q in (0.7, 2.6, 4.4, 5.4):  # (it dried and split a little)
        d = np.abs((a - q + np.pi) % (2 * np.pi) - np.pi) * r
        log.put(0.8 * ss(0.022, 0.006, d + 0.018 * r) * (r > 0.10) * (r < 0.62), (72, 40, 20))
    log.put(ss(0.90, 0.925, rr), (62, 38, 24), 0.9)
    log.z = -1.2 * rings
    ring = Patch(112, 620, (164, 12, 28), 0.45)
    ring.shade(1 + 0.05 * np.sin(ring.x * 1.1) + 0.03 * pnoise(112, 620, 20, 6))
    ring.put(ss(0.10, 0.085, np.abs(ring.y / 112 - 0.5) - 0.34) * (np.abs(ring.y / 112 - 0.5) > 0.36), GOLD, 0.3, 0.5)
    leaf = Patch(116, 116, (14, 92, 44), 0.35)
    leaf.put(np.exp(-((leaf.x - 58) / 3) ** 2), (110, 170, 90))
    leaf.shade(1 - 0.12 * np.abs(np.sin((leaf.y + np.abs(leaf.x - 58) * 0.8) / 116 * np.pi * 5)) ** 8)
    berry = Patch(116, 116, (196, 14, 26), 0.14)
    white = snow(116, 116, 9)
    return bark(384, T, 1), sleeve, log, ring, [leaf, berry, white, bark(116, 116, 7)]


shaft, sleeve, disc, ring, cells = {"CandyCane": candycane, "FairyLights": fairylights, "Icicle": icicle, "YuleLog": yulelog}[SKIN]()
C, R, M, Z, G = np.full((T, T, 3), 128.0), np.full((T, T), 0.6), np.zeros((T, T)), np.zeros((T, T)), np.zeros((T, T))
N = np.tile([0.0, 0.0, 1.0], (T, T, 1))


def lay(p, x, y, wrap=False):
    box = np.s_[y:y + p.h, x:x + p.w]
    C[box], R[box], M[box], G[box] = np.clip(p.c, 0, 255), np.clip(p.r, 0.04, 1), p.m, np.clip(p.g, 0, 1)
    if wrap:
        dx, dy = (np.roll(p.z, -1, 1) - np.roll(p.z, 1, 1)) / 2, (np.roll(p.z, -1, 0) - np.roll(p.z, 1, 0)) / 2
    else:
        dy, dx = np.gradient(p.z)
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    N[box] = n / np.linalg.norm(n, axis=-1, keepdims=True)


lay(shaft, 0, 0, True)
lay(sleeve, 0, 384, True)
lay(disc, DISC[0], DISC[1])
lay(ring, RING[0], RING[2])
for p, (x, y, _) in zip(cells, CELLS):
    lay(p, x, y)


def save(name, a):
    a = np.clip(a, 0, 1)
    if a.ndim == 2:
        a = np.repeat(a[..., None], 3, -1)
    im = bpy.data.images.new(f"Bar_{SKIN}_01_{name}", T, T, alpha=False)
    if name != "Color":
        im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.concatenate([a[::-1], np.ones((T, T, 1))], -1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, im.name + ".png")
    im.file_format = "PNG"
    im.save()
    return im


pics = {"Color": save("Color", C / 255), "Roughness": save("Roughness", R), "Metal": save("Metal", M), "Normal": save("Normal", N * 0.5 + 0.5)}
if G.max() > 0:
    pics["Glow"] = save("Glow", G)

mat = bpy.data.materials.new(f"Bar_{SKIN}")
mat.use_nodes = True
nt = mat.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def tex(name):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = pics[name]
    return n.outputs[0]


nt.links.new(tex("Color"), bsdf.inputs["Base Color"])
nt.links.new(tex("Roughness"), bsdf.inputs["Roughness"])
nt.links.new(tex("Metal"), bsdf.inputs["Metallic"])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("Normal"), nm.inputs["Color"])
nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])


# ------------------------------------------------------------------------------------------------ the mesh
# All of it is built for the +X end, along X; `both` lays it on the other end turned half round.
bm = bmesh.new()
uvl = bm.loops.layers.uv.new("UVMap")


def P(col, row):
    return col / T, 1 - row / T


def lathe(outline, seg, place, ends=(False, False), out=bm, bump=None):
    """(x, r) points spun round X. `place(k, turn, x, r)` -> picture pixels at outline point k, turn 0..1."""
    rows = []
    for k, (x, r) in enumerate(outline):
        row = []
        for s in range(seg):
            a = 2 * math.pi * s / seg
            q = r + (bump(k, a) if bump else 0)
            row.append(out.verts.new((x, q * math.sin(a), q * math.cos(a))))
        rows.append(row)
    lay_ = out.loops.layers.uv.active
    made = []
    for k in range(len(rows) - 1):
        for s in range(seg):
            n = (s + 1) % seg
            f = out.faces.new((rows[k][s], rows[k + 1][s], rows[k + 1][n], rows[k][n]))
            f.smooth = True
            for loop, (kk, t) in zip(f.loops, ((k, s), (k + 1, s), (k + 1, s + 1), (k, s + 1))):
                loop[lay_].uv = P(*place(kk, t / seg, *outline[kk]))
            made.append(f)
    for end, close in ((0, ends[0]), (-1, ends[1])):
        if close:
            f = out.faces.new(rows[end])
            for loop in f.loops:
                s = rows[end].index(loop.vert)
                loop[lay_].uv = P(*place(end % len(outline), s / seg, *outline[end]))
            made.append(f)
    return made


def outward(faces):
    """Closed pieces: all their faces outward."""
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    v = sum(f.verts[0].co.dot(f.verts[i].co.cross(f.verts[i + 1].co)) / 6 for f in faces for i in range(1, len(f.verts) - 1))
    if v < 0:
        bmesh.ops.reverse_faces(bm, faces=faces)


def both(make):
    """What `make` adds, and a copy of it on the other end (turned round the vertical, so never mirrored)."""
    before = set(bm.faces)
    make()
    new = [f for f in bm.faces if f not in before]
    made = bmesh.ops.duplicate(bm, geom=new + list({e for f in new for e in f.edges}) + list({v for f in new for v in f.verts}))
    bmesh.ops.rotate(bm, verts=[g for g in made["geom"] if isinstance(g, bmesh.types.BMVert)], cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"))


def strip(rows, tile, seg):
    def place(k, turn, x, r):
        return x / tile * T, rows[0] + turn * (rows[1] - rows[0])
    return place


def band(k, turn, n):
    """The flange's strip: three times round, `n` points across it."""
    lap = abs((turn * 6) % 2 - 1)
    return RING[0] + 6 + lap * (RING[1] - RING[0] - 12), RING[2] + 5 + k / (n - 1) * (RING[3] - RING[2] - 10)


def patch(i, u, v):
    x, y, s = CELLS[i]
    return x + 4 + u * (s - 8), y + 4 + v * (s - 8)


def face_place(size):
    def place(k, turn, x, r):
        a = 2 * math.pi * turn
        c = DISC[2] / 2
        q = min(0.985, r / size) * c
        return DISC[0] + c + q * math.sin(a), DISC[1] + c - q * math.cos(a)
    return place


def ball(centre, radius, cell, scale=(1, 1, 1), seg=12, rings=7):
    tmp = bmesh.new()
    bmesh.ops.create_uvsphere(tmp, u_segments=seg, v_segments=rings, radius=radius)
    add(tmp, Matrix.Translation(centre) @ Matrix.Diagonal((*scale, 1)), lambda co: patch(cell, 0.5 + co.x / radius * 0.45, 0.5 - co.z / radius * 0.45))


def add(tmp, matrix, uv):
    verts = {}
    for v in tmp.verts:
        verts[v] = bm.verts.new(matrix @ v.co)
    made = []
    for f in tmp.faces:
        g = bm.faces.new([verts[v] for v in f.verts])
        g.smooth = f.smooth
        for loop, old in zip(g.loops, f.loops):
            loop[uvl].uv = P(*uv(old.vert.co))
        made.append(g)
    tmp.free()
    outward(made)


# --- the bar itself: exactly Barbell_02's radii
xs = [-3.25 + 6.5 * i / 8 for i in range(9)]
lathe([(x, 0.100) for x in xs], 28, strip(SHAFT, TILE, 28))


def end_of_bar():
    lathe([(3.31, 0.170), (4.05, 0.170), (4.925, 0.170), (4.95, 0.150)], 28, strip(SLEEVE, SLEEVE_TILE, 28))
    lathe([(4.95, 0.150), (4.955, 0.0004)], 28, face_place(0.30))
    # (its slim neck and the flange the plates lean on)
    lathe([(3.08, 0.100), (3.085, 0.140), (3.235, 0.140)], 28, lambda k, t, x, r: band(k, t, 3))
    lathe([(3.226, 0.140), (3.250, 0.222), (3.258, 0.230), (3.302, 0.230), (3.310, 0.222), (3.3105, 0.168)], 32, lambda k, t, x, r: band(k, t, 6))


both(end_of_bar)


def lens(size, x0, thick, seg=40, back=True):
    """A thick round piece on the bar's end, its rounded face outward (the end's picture)."""
    c = min(0.045, thick * 0.4)
    prof = [(x0, 0.10), (x0, size - c)] + [(x0 + c - c * math.cos(q), size - c + c * math.sin(q)) for q in (0.5, 1.0, math.pi / 2)]
    prof += [(x0 + thick - c + c * math.sin(q), size - c + c * math.cos(q)) for q in (0.0, 0.5, 1.0, math.pi / 2)]
    prof += [(x0 + thick + 0.018, size * 0.5), (x0 + thick + 0.024, 0.0005)]
    outward(lathe(prof, seg, face_place(size), (True, True)))


def ends():
    if SKIN == "CandyCane":
        lens(0.275, 4.955, 0.11)
    elif SKIN == "YuleLog":
        lens(0.265, 4.955, 0.13)
        # snow lying on the top of the log
        tmp = bmesh.new()
        n = 21
        rows = []
        for i in range(n):
            a = math.radians(-62 + 124 * i / (n - 1))
            thick = 0.060 * math.sin(math.pi * (i + 0.5) / n) ** 0.8 * (1 + 0.16 * math.sin(i * 1.3 + 0.5)) + 0.004
            row = []
            for k in range(8):
                b = 2 * math.pi * k / 8
                r = 0.256 + thick * (0.5 + 0.5 * math.sin(b)) * 1.15
                row.append(tmp.verts.new((5.02 + 0.088 * math.cos(b) * (0.35 + 0.65 * math.sin(math.pi * (i + 0.5) / n) ** 0.5), r * math.sin(a), r * math.cos(a))))
            rows.append(row)
        for i in range(n - 1):
            for k in range(8):
                tmp.faces.new((rows[i][k], rows[i][(k + 1) % 8], rows[i + 1][(k + 1) % 8], rows[i + 1][k])).smooth = True
        tmp.faces.new(rows[0])
        tmp.faces.new(rows[-1])
        add(tmp, Matrix.Identity(4), lambda co: patch(2, 0.5 + co.y * 1.6, 0.5 + (co.x - 5.02) * 5))
        # holly at the foot of the face: two leaves and three berries
        for turn, tilt in ((-38, 14), (38, 14)):
            tmp = bmesh.new()
            edge = []
            for side in (1, -1):
                line = []
                for i in range(9):
                    t = i / 8
                    w = 0.052 * math.sin(math.pi * min(1, 0.06 + 0.94 * t)) ** 0.7 * (1.0 if i % 2 else 0.66) if 0 < i < 8 else 0.0
                    line.append((side * w, 0.165 * t))
                edge.append(line)
            loop2d = edge[0] + edge[1][-2:0:-1]
            front = [tmp.verts.new((0.014 + 0.010 * (abs(w) < 0.03), w, h)) for w, h in loop2d]
            back = [tmp.verts.new((0.0, w, h)) for w, h in loop2d]
            top = tmp.verts.new((0.030, 0, 0.085))
            m = len(loop2d)
            for i in range(m):
                j = (i + 1) % m
                tmp.faces.new((front[i], front[j], top))
                tmp.faces.new((back[j], back[i], front[i], front[j]) if False else (front[i], back[i], back[j], front[j]))
            tmp.faces.new(back)
            place = Matrix.Translation((5.100, 0, -0.165)) @ Matrix.Rotation(math.radians(turn * 1.55), 4, "X") @ Matrix.Rotation(math.radians(-tilt), 4, "Y")
            add(tmp, place, lambda co: patch(0, 0.5 + co.y / 0.12, 0.95 - co.z / 0.165 * 0.9))
        for y, z in ((-0.030, -0.170), (0.030, -0.166), (0.0, -0.122)):
            ball((5.125, y, z), 0.032, 1)
    elif SKIN == "FairyLights":
        # a solid five-pointed star, its middle ridge standing out
        tmp = bmesh.new()
        rim = []
        for i in range(10):
            a = math.pi / 5 * i
            r = 0.315 if i % 2 == 0 else 0.140
            rim.append((r * math.sin(a), r * math.cos(a)))
        f0 = [tmp.verts.new((4.955 + 0.030, y, z)) for y, z in rim]
        f1 = [tmp.verts.new((4.955 + 0.055, y, z)) for y, z in rim]
        a0, a1 = tmp.verts.new((4.950, 0, 0)), tmp.verts.new((5.075, 0, 0))
        for i in range(10):
            j = (i + 1) % 10
            tmp.faces.new((f0[i], f0[j], a0))
            tmp.faces.new((f1[i], f1[j], a1))
            tmp.faces.new((f0[i], f0[j], f1[j], f1[i]))
        c = DISC[2] / 2
        add(tmp, Matrix.Identity(4), lambda co: (DISC[0] + c + co.y / 0.325 * c, DISC[1] + c - co.z / 0.325 * c))
        # the wreath round the flange's inner side, its lamps, and a small red bow under it
        wide = 0.052

        def lump(k, a):
            return 0.010 * math.sin(a * 11 + k * 2.1) + 0.007 * math.sin(a * 17 - k * 1.3)
        prof = [(3.190 + wide * math.cos(2 * math.pi * k / 9), 0.236 + wide * math.sin(2 * math.pi * k / 9)) for k in range(10)]
        rows_before = len(bm.faces)
        made = lathe(prof, 40, lambda k, t, x, r: band(k, t, 10), bump=lambda k, a: lump(k % 9, a))
        bmesh.ops.remove_doubles(bm, verts=list({v for f in made for v in f.verts}), dist=1e-5)
        outward([f for f in made if f.is_valid])
        for i in range(9):
            a = 2 * math.pi * (i + 0.5) / 9
            ball((3.165 - 0.018, 0.262 * math.sin(a), 0.262 * math.cos(a)), 0.030, i % 5, (1, 1, 1), 10, 6)
    elif SKIN == "Icicle":
        # snow rolled up against the flange
        prof = [(3.185 + 0.050 * math.cos(2 * math.pi * k / 9), 0.205 + 0.052 * math.sin(2 * math.pi * k / 9)) for k in range(10)]
        made = lathe(prof, 36, lambda k, t, x, r: band(k, t, 10),
                     bump=lambda k, a: 0.012 * math.sin(a * 5 + 1) + 0.008 * math.sin(a * 9 + (k % 9) * 0.9))
        bmesh.ops.remove_doubles(bm, verts=list({v for f in made for v in f.verts}), dist=1e-5)
        outward([f for f in made if f.is_valid])
        r = np.random.default_rng(4)
        where = [(0.0, 0.0, 0.34, 0.075)] + [(0.105, 2 * math.pi * i / 6 + 0.3, r.uniform(0.17, 0.28), r.uniform(0.048, 0.062)) for i in range(6)]
        where += [(0.150, 2 * math.pi * i / 5 + 0.9, r.uniform(0.10, 0.17), 0.036) for i in range(5)]
        for i, (off, a, long, wide) in enumerate(where):
            tmp = bmesh.new()
            base, low, high = [], [], []
            for k in range(6):
                b = math.pi / 3 * k
                base.append(tmp.verts.new((0, wide * 0.92 * math.cos(b), wide * 0.92 * math.sin(b))))
                low.append(tmp.verts.new((long * 0.66 + 0.02 * math.sin(k * 2.0 + i), wide * math.cos(b), wide * math.sin(b))))
            tip = tmp.verts.new((long, wide * 0.18, 0))
            for k in range(6):
                j = (k + 1) % 6
                tmp.faces.new((base[k], base[j], low[j], low[k]))
                tmp.faces.new((low[k], low[j], tip))
            tmp.faces.new(base)
            lean = Matrix.Rotation(a, 4, "X") @ Matrix.Rotation(-off * 3.4, 4, "Y")
            place = Matrix.Translation((4.915, off * -math.sin(a), off * math.cos(a))) @ lean
            add(tmp, place, lambda co, i=i, long=long, wide=wide: patch(i % 6, 0.5 + 0.45 * co.y / wide + 0.0 * co.z, 1 - co.x / long))


both(ends)
bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
bm.normal_update()
mesh = bpy.data.meshes.new("BarSkin")
bm.to_mesh(mesh)
bm.free()
bar = bpy.data.objects.new("BarSkin", mesh)
mesh.materials.append(mat)
bar["tri_budget"] = 6000  # (a whole bar, both ends dressed; one on a rack at a time replaces 3,900 of the plain bar's)
bpy.context.scene.collection.objects.link(bar)
# (flat-cut pieces keep their edges)
try:
    bpy.context.view_layer.objects.active = bar
    bar.select_set(True)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(38))
except Exception as problem:
    print("shade by angle:", problem)
H.check_winding(bar)
tris = sum(len(p.vertices) - 2 for p in mesh.polygons)
print(f"BAR {SKIN}: {tris} triangles, {[round(v, 3) for v in bar.dimensions]}")
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f"Bar_{SKIN}_01.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
if "Glow" in pics:  # (only for the pictures here: the game's glow is GearLooks.Bar<skin>)
    nt.links.new(tex("Color"), bsdf.inputs["Emission Color"])
    nt.links.new(tex("Glow"), bsdf.inputs["Emission Strength"])
mat.use_backface_culling = True
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"Bar_{SKIN}_01.blend"))
