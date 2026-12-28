# PLATE DESIGNS for the battle pass (GAME_DESIGN 35.2 / 35.3), first round, 2026-12-27: PICTURES FOR THE USER TO PICK
# FROM. Nothing here is approved or uploaded.
#
#   Ice      DEEP FREEZE    chunky ice with a snowflake frozen inside, frosted numbers; the collar is a ring of crystals
#   Cookies  FRESH BAKED    a different giant cookie per weight, the numbers piped in icing; the collar is a donut
#   Meteor   SPACE ROCK     cratered rock split by glowing cracks, the numbers burnt in; the collar is molten slag
#   Sweater  UGLY SWEATER   knitted plates, the numbers knitted in; the collar is a ribbed cuff with pom-poms
#
# DROP-IN for Barbell_02: the same part names (Plate_25 ... Plate_1_25, Collar_Lock) at exactly the same diameters and
# thicknesses (plates_02.PLATES), bore 0.18, the collar 0.30 long. Both faces are alike and every face is the same after a
# half turn (so a face stores only its top half); the rim's strip repeats round the plate. ONE 1024 atlas per set.
# PERFORMANCE: each plate 1,000-1,400 triangles, as Barbell_02's.
#
#   blender -b --gpu-backend opengl --factory-startup --python art/scripts/build_plate_skins_01.py -- <set> <out folder> [--no-render]
# Then: blender -b <out>/Plates_<set>_01.blend --python art/scripts/check_models.py (CHECK PASSED).
import importlib
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import plates_02 as P2  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)
importlib.reload(P2)
argv = sys.argv[sys.argv.index("--") + 1:]
SET, OUT = argv[0], os.path.abspath(argv[1])
RENDER = "--no-render" not in argv
BARBELL = os.path.join(HERE, "..", "blender", "Barbell_02.blend")
os.makedirs(os.path.join(OUT, "pics"), exist_ok=True)
for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)
B = H.Builder("Plates_%s_01" % SET)
FONT = B.font
TEX, PAD, SS = 1024, 5, 2
BORE, SLEEVE_START, COLLAR_W = 0.18, 3.31, 0.30
SIZES = [(n, P2.studs(d) / 2, P2.studs(t), label) for n, d, t, label, *_ in P2.PLATES]


# ------------------------------------------------------------------------------------------------ noise and shapes
def smooth(t):
    return t * t * t * (t * (t * 6 - 15) + 10)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def perlin(x, y, seed, per=None):
    """2-D gradient noise, about -0.7..0.7; per = whole number of cells after which it repeats along x."""
    rng = np.random.default_rng(seed)
    table = rng.permutation(4096)
    ang = rng.uniform(0, 2 * math.pi, 4096)
    xi, yi = np.floor(x).astype(np.int64), np.floor(y).astype(np.int64)
    xf, yf = x - xi, y - yi

    def g(ix, iy, dx, dy):
        if per:
            ix = np.mod(ix, per)
        a = ang[table[(table[ix & 4095] + iy) & 4095]]
        return np.cos(a) * dx + np.sin(a) * dy
    u, v = smooth(xf), smooth(yf)
    top = g(xi, yi, xf, yf) * (1 - u) + g(xi + 1, yi, xf - 1, yf) * u
    bot = g(xi, yi + 1, xf, yf - 1) * (1 - u) + g(xi + 1, yi + 1, xf - 1, yf - 1) * u
    return top * (1 - v) + bot * v


class Face:
    """The top half of a plate's face, as plate coordinates; everything it draws is the same after a half turn."""
    def __init__(self, U, V, R):
        self.U, self.V, self.R, self.r, self.a = U, V, R, np.hypot(U, V), np.arctan2(V, U)
        self.rim = False

    def noise(self, f, seed, octaves=3):
        out, amp = np.zeros(self.U.shape), 1.0
        for k in range(octaves):
            s = f * 2 ** k
            out += amp * 0.72 * (perlin(self.U * s + 50, self.V * s + 50, seed + k) + perlin(-self.U * s + 50, -self.V * s + 50, seed + k))
            amp *= 0.5
        return out

    def scatter(self, n, size, seed, gap=1.05, inner=0.24, outer=0.93):
        """n pairs of spots (x, y, radius, random 0..1), apart from each other."""
        rng, pts = np.random.default_rng(seed), []
        for _ in range(n * 60):
            if len(pts) >= 2 * n:
                break
            q = size * rng.uniform(0.7, 1.25)
            lo, hi = inner + q, self.R * outer - q * 0.5
            if hi <= lo:
                break
            rr, a = math.sqrt(rng.uniform(lo * lo, hi * hi)), rng.uniform(0, math.pi)
            x, y, w = rr * math.cos(a), rr * math.sin(a), rng.uniform()
            if all(math.hypot(x - p[0], y - p[1]) > (q + p[2]) * gap for p in pts) and rr > q * gap:
                pts += [(x, y, q, w), (-x, -y, q, w)]
        return pts

    def cells(self, n, seed, inner=0.0, warp=0.0):
        rng = np.random.default_rng(seed)
        r = np.sqrt(rng.uniform(inner ** 2, (self.R * 1.1) ** 2, n))
        a = rng.uniform(0, 2 * math.pi, n)
        p = np.stack([r * np.cos(a), r * np.sin(a)], 1)
        X, Y = self.U, self.V
        if warp:
            X, Y = X + warp * self.noise(5, seed + 5, 2), Y + warp * self.noise(5, seed + 9, 2) * np.sign(Y + 1e-9)
        return voronoi(X, Y, np.concatenate([p, -p]), np.tile(np.arange(n), 2))


class Rim:
    """The strip round the edge: S along the edge (repeats every `period`), T across it, 0..width."""
    def __init__(self, S, T, period, width, R):
        self.U, self.V, self.S, self.T, self.period, self.w, self.R, self.rim = S, T, S, T, period, width, R, True

    def noise(self, f, seed, octaves=3):
        out, amp = np.zeros(self.S.shape), 1.0
        for k in range(octaves):
            per = max(1, round(f * 2 ** k * self.period))
            out += amp * 1.02 * perlin(self.S / self.period * per, self.T * per / self.period + 9.5, seed + k, per)
            amp *= 0.5
        return out

    def scatter(self, n, size, seed, gap=1.05, **_):
        rng, pts = np.random.default_rng(seed), []
        for _ in range(n * 40):
            if len(pts) >= 3 * n:
                break
            q = size * rng.uniform(0.7, 1.25)
            x, y, w = rng.uniform(0, self.period), rng.uniform(0.15, 0.85) * self.w, rng.uniform()
            if all(math.hypot(x - p[0], y - p[1]) > (q + p[2]) * gap for p in pts):
                pts += [(x + k * self.period, y, q, w) for k in (-1, 0, 1)]
        return pts

    def cells(self, n, seed, inner=0.0, warp=0.0, across=False):
        rng = np.random.default_rng(seed)
        p = np.stack([rng.uniform(0, self.period, n), rng.uniform(-0.3, 1.3, n) * self.w], 1)
        if across:           # one after another along the edge, so every line between them runs across it
            p = np.stack([(np.arange(n) + rng.uniform(0.2, 0.8, n)) / n * self.period, rng.uniform(0.3, 0.7, n) * self.w], 1)
        X, Y = self.S, self.T
        if warp:
            X, Y = X + warp * self.noise(5, seed + 5, 2), Y + warp * self.noise(5, seed + 9, 2)
        return voronoi(X, Y, np.concatenate([p + [k * self.period, 0] for k in (-1, 0, 1)]), np.tile(np.arange(n), 3))


def voronoi(X, Y, pts, ids):
    """Distance to the nearest cell edge, and the nearest cell's number."""
    d1 = np.full(X.shape, 9.0)
    d2 = np.full(X.shape, 9.0)
    who = np.zeros(X.shape, np.int64)
    for (px, py), i in zip(pts, ids):
        d = np.hypot(X - px, Y - py)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, i, who)
        d1 = np.where(near, d, d1)
    return (d2 - d1) / 2, who


def blur(a, px):
    k = max(0, int(round(px)))
    return P2.blur(P2.blur(a, k), k) if k else a


def rgb(*c):
    return np.array(c, np.float64) / 255


def mix(img, colour, m):
    m = np.clip(m, 0, 1)[..., None]
    img[:] = img * (1 - m) + (colour if isinstance(colour, np.ndarray) and colour.ndim == 3 else np.array(colour)) * m


def lettering(R, label):
    """The words on a face, as triangles: the weight on the right, CENTRAL over the hub (both again, turned round)."""
    big = R >= 0.6
    if big:
        hw = min(0.17 * R, 0.98 * R / P2.glyphs(FONT, "CENTRAL")[1])
        tris = [P2.straight(FONT, "CENTRAL", 0, 0.47 * R + hw / 2, hw), P2.straight(FONT, label, 0.62 * R, 0.0, 0.24 * R)]
    else:
        lo, hi = 0.235, R * 0.9
        ht = 0.5 * (hi - lo)
        while True:
            r0 = lo + (hi - lo - ht) / 2
            if (P2.arc_span(FONT, "CENTRAL", r0, ht) + P2.arc_span(FONT, label, r0, ht)) / 2 + math.radians(16) <= math.pi / 2:
                break
            ht *= 0.96
        tris = [P2.arc(FONT, "CENTRAL", math.pi / 2, r0, ht), P2.arc(FONT, label, 0.0, r0, ht)]
    t = np.concatenate(tris)
    return np.concatenate([t, -t])


# ------------------------------------------------------------------------------------------------ the four materials
# Each returns colour (0..1), roughness, height (studs, for the bumps) and glow (0..1) for a Face or a Rim. `w` = the
# words' mask (0..1), `px` = pixels per stud at this sampling.
ICE = {"Plate_25": ((14, 74, 158), (92, 188, 240)), "Plate_20": ((22, 52, 140), (96, 150, 240)),
       "Plate_15": ((12, 112, 150), (120, 226, 236)), "Plate_10": ((10, 96, 128), (110, 220, 214)),
       "Plate_5": ((104, 160, 206), (222, 242, 255)), "Plate_2_5": ((30, 44, 104), (120, 146, 226)),
       "Plate_1_25": ((120, 176, 214), (230, 246, 255))}


def ice(D, name, w, px):
    deep, light = (rgb(*c) for c in ICE[name])
    seed = hash_of(name)
    n = 26 if not D.rim else 7
    edge, who = D.cells(n, seed, warp=0.02)
    rng = np.random.default_rng(seed)
    tone, tx, ty = rng.uniform(0, 1, n), rng.uniform(-1, 1, n), rng.uniform(-1, 1, n)
    # big clear facets, each tilted its own way, over a deep middle
    slope = (D.U * tx[who] + D.V * ty[who]) * (1 if D.rim else np.sign(D.V + 1e-9))
    height = 0.020 * slope + 0.010 * tone[who] - 0.004 * step(0.012, 0, edge)
    k = 0.15 + 0.50 * tone[who] + 0.22 * D.noise(2.2, seed + 3, 3)
    img = np.empty(D.U.shape + (3,))
    img[:] = deep
    mix(img, light, k)
    # fine white cracks deep inside, and trapped bubbles
    crack, _ = D.cells(n * 2, seed + 40, warp=0.10)
    mix(img, rgb(214, 240, 255), 0.34 * step(0.006, 0.001, crack))
    for x, y, q, a in D.scatter(24 if not D.rim else 8, 0.012, seed + 7, inner=0.2):
        d = np.hypot(D.U - x, D.V - y)
        mix(img, rgb(230, 248, 255), 0.55 * step(q * 0.35, 0, np.abs(d - q * 0.75)))
    mix(img, rgb(236, 249, 255), 0.75 * step(0.010, 0.001, edge))
    rough = np.full(D.U.shape, 0.10)
    frost = np.clip(0.55 + 1.1 * D.noise(9, seed + 11, 4), 0, 1)
    if D.rim:
        f = 0.40 * frost
    else:
        # the snowflake frozen in the middle, a soft light behind it
        s = D.R * 0.98
        fl = flake(D.U, D.V, s)
        mix(img, light, 0.55 * step(0.10 * D.R, 0, fl))
        mix(img, rgb(240, 251, 255), 0.92 * step(0.004, -0.004, fl))
        height += 0.006 * step(0.006, -0.012, fl)
        f = np.maximum(step(0.84 * D.R, 0.99 * D.R, D.r + 0.05 * D.R * D.noise(6, seed + 13, 3)), step(0.27, 0.19, D.r)) * (0.45 + 0.55 * frost)
    mix(img, rgb(244, 251, 255), f)
    rough += 0.55 * f
    height += 0.004 * f * frost
    if w is not None:
        halo = np.clip(blur(w, 0.022 * px) * 1.6, 0, 1)
        mix(img, deep * 0.55, 0.85 * halo)
        mix(img, rgb(250, 254, 255), w)
        rough = rough * (1 - w) + 0.6 * w
        height = height * (1 - halo) + 0.010 * blur(w, 0.005 * px)
    return img, rough, height, None


def flake(x, y, s):
    """Signed distance to a six-armed snowflake reaching s."""
    r, a = np.hypot(x, y), np.arctan2(y, x) + math.pi / 6
    a = np.mod(a + math.pi / 6, math.pi / 3) - math.pi / 6
    u, v = r * np.cos(a), np.abs(r * np.sin(a))
    th = 0.030 * s + 0.004

    def seg(ax, ay, bx, by, t):
        dx, dy = bx - ax, by - ay
        q = np.clip(((u - ax) * dx + (v - ay) * dy) / (dx * dx + dy * dy), 0, 1)
        return np.hypot(u - ax - q * dx, v - ay - q * dy) - t * (1 - 0.35 * q)
    d = seg(0, 0, 0.93 * s, 0, th)
    for at, ln in ((0.40, 0.20), (0.58, 0.24), (0.76, 0.15)):
        d = np.minimum(d, seg(at * s, 0, (at + ln * 0.55) * s, ln * 0.83 * s, th * 0.8))
    return d


# dough, its browned edge, the chips' colour, how the top is dressed
DOUGH = {"Plate_25": ((206, 142, 78), (150, 88, 40), (62, 32, 18), "chips"), "Plate_20": ((150, 22, 30), (96, 10, 18), (250, 240, 222), "chips"),
         "Plate_15": ((238, 196, 122), (196, 138, 66), None, "pink"), "Plate_10": ((118, 190, 132), (72, 136, 84), (52, 28, 20), "chips"),
         "Plate_5": ((246, 240, 228), (222, 206, 178), None, "sugar"), "Plate_2_5": ((44, 30, 28), (26, 17, 16), None, "sandwich"),
         "Plate_1_25": ((232, 192, 122), (190, 134, 66), None, "short")}
SPRINKLES = [rgb(255, 78, 92), rgb(255, 214, 64), rgb(70, 178, 255), rgb(255, 255, 255), rgb(104, 214, 118), rgb(164, 96, 240)]


def cookie(D, name, w, px):
    base, brown, chip, kind = DOUGH[name]
    base, brown = rgb(*base), rgb(*brown)
    seed = hash_of(name)
    lump, grain = D.noise(3.2, seed, 3), D.noise(26, seed + 4, 3)
    height = 0.016 * lump + 0.0028 * grain
    img = np.empty(D.U.shape + (3,))
    img[:] = base
    mix(img, brown, 0.42 - 0.75 * lump)
    img *= (1 + 0.13 * grain)[..., None]
    rough = np.full(D.U.shape, 0.86)
    iced = None
    if kind in ("chips", "sugar"):
        # the crackled top: pale splits between darker plates of crust
        e, _ = D.cells(26 if not D.rim else 7, seed + 20, warp=0.10)
        c = step(0.020, 0.002, e + 0.010 * D.noise(9, seed + 21, 2)) * step(-0.25, 0.25, D.noise(2.4, seed + 22, 2) + (0.12 if kind == "chips" else 0.4))
        height -= 0.012 * c
        mix(img, np.clip(base * 1.18, 0, 1) if kind == "chips" else rgb(196, 158, 112), 0.75 * c)
        mix(img, brown, 0.5 * step(0.012, 0.004, np.abs(e - 0.018)) * (c > 0.02))
    if D.rim:
        mix(img, brown, 0.55 * step(0.30, 0.0, np.minimum(D.T, D.w - D.T) / D.w) + 0.12)
    else:
        mix(img, brown, 0.85 * step(0.80, 1.0, D.r / D.R) + 0.6 * step(0.27, 0.18, D.r))
    if kind == "sandwich":       # two dark wafers with the cream showing round the edge; a pressed pattern on top
        if D.rim:
            t = np.abs(D.T / D.w - 0.5) + 0.03 * D.noise(8, seed + 2, 2)
            m = step(0.20, 0.17, t)
            mix(img, rgb(252, 246, 234), m)
            height += 0.012 * m
            rough -= 0.35 * m
        else:
            spokes = 0.5 + 0.5 * np.cos(D.a * 36)
            band = step(0.86, 0.88, D.r / D.R) * step(0.985, 0.97, D.r / D.R)
            height += 0.014 * band * step(0.35, 0.65, spokes)
            ring = step(0.012, 0.004, np.abs(D.r - 0.845 * D.R)) + step(0.012, 0.004, np.abs(D.r - 0.235))
            height += 0.010 * ring
            img *= (1 + 1.1 * (band * step(0.35, 0.65, spokes) + ring))[..., None]
    if kind == "short" and not D.rim:   # shortbread: pricked with a fork, sugar on top
        for x, y, q, _ in D.scatter(9, 0.012, seed + 8, gap=2.4, outer=0.95):
            m = step(q, q * 0.4, np.hypot(D.U - x, D.V - y))
            height -= 0.012 * m
            mix(img, brown * 0.7, 0.8 * m)
    if kind == "pink":           # thick pink icing that ran to a wavy edge, with sprinkles
        if D.rim:
            iced = np.zeros(D.U.shape)
            for side in (D.T, D.w - D.T):
                iced = np.maximum(iced, step(0.006, -0.006, side - 0.20 * D.w * (0.8 + 1.6 * D.noise(4.5, seed + 31, 2))))
        else:
            iced = step(0.010, -0.010, D.r - D.R * (0.97 + 0.05 * D.noise(3, seed + 30, 2))) * step(0.215, 0.235, D.r + 0.02 * D.noise(6, seed + 33, 2))
        mix(img, rgb(255, 142, 184), iced)
        img *= (1 + 0.10 * lump * iced)[..., None]
        height = height * (1 - 0.8 * iced) + 0.016 * blur(iced, 0.010 * px)
        rough = rough * (1 - iced) + 0.22 * iced
    if kind == "chips":
        clear = blur(w, 0.055 * px) if w is not None else None
        for x, y, q, a in D.scatter(26 if not D.rim else 4, 0.062 if not D.rim else 0.034, seed + 8, gap=1.12, outer=0.97):
            if clear is not None:       # (none under the words: white chips ran into the white icing)
                s = 1 if y >= 0 else -1
                i, j = int((s * x - D.U[0, 0]) * px), int((s * y - D.V[0, 0]) * px)
                if clear[min(max(j, 0), clear.shape[0] - 1), min(max(i, 0), clear.shape[1] - 1)] > 0.04:
                    continue
            dx, dy = D.U - x, D.V - y
            ang = np.arctan2(dy, dx) - np.arctan2(y, x) * (0 if D.rim else 1)
            d = np.hypot(dx, dy) / (q * (1 + 0.10 * np.cos(3 * ang + a * 6) + 0.06 * np.cos(5 * ang + a * 11)))
            ring = step(1.30, 1.02, d) * (d > 0.9)
            mix(img, brown * 0.8, 0.7 * ring)
            m = step(1.05, 0.95, d)
            dome = np.sqrt(np.clip(1 - np.minimum(d, 1) ** 2, 0, 1))
            c = rgb(*chip) * 1.0
            mix(img, c, m)
            mix(img, np.clip(c * 1.35 + 0.10, 0, 1), m * 0.6 * step(0.55, 0.1, np.hypot(dx * np.sign(y + 1e-9) + 0.3 * q, dy * np.sign(y + 1e-9) - 0.35 * q) / q))
            height = height * (1 - m) + m * (0.004 + 0.026 * dome) - 0.006 * ring
            rough = rough * (1 - m) + 0.24 * m
    if kind in ("pink", "sugar"):
        n, size = (52, 0.026) if kind == "pink" else (60, 0.010)
        for i, (x, y, q, a) in enumerate(D.scatter(n if not D.rim else 10, size, seed + 50, gap=1.02, outer=0.94)):
            half = 1 if D.rim or i % 2 == 0 else -1
            dx, dy = (D.U - x) * half, (D.V - y) * half
            if kind == "pink":
                c, s = math.cos(a * math.pi), math.sin(a * math.pi)
                u, v = dx * c + dy * s, -dx * s + dy * c
                d = np.hypot(np.maximum(np.abs(u) - q * 0.62, 0), v) / (q * 0.36)
                m = step(1.05, 0.9, d) * (iced if iced is not None else 1)
                mix(img, SPRINKLES[int(a * 997) % 6], m)
            else:
                d = np.hypot(dx, dy) / q
                m = step(1.05, 0.8, d)
                mix(img, rgb(255, 255, 255), m)
            height += 0.009 * m * np.sqrt(np.clip(1 - np.minimum(d, 1) ** 2, 0, 1))
            rough = rough * (1 - m) + 0.3 * m
    if w is not None:            # the words are piped on in thick icing
        fat = step(0.25, 0.60, blur(w, 0.008 * px))
        dome = np.clip(blur(w, 0.014 * px) * 1.5, 0, 1)
        shade = np.clip(blur(w, 0.026 * px) * 1.5, 0, 1)
        img *= (1 - 0.45 * shade * (1 - fat))[..., None]
        ink = rgb(150, 26, 40) if name == "Plate_5" else rgb(255, 250, 240)
        mix(img, ink, fat)
        height = height * (1 - fat) + fat * (0.012 + 0.018 * dome)
        rough = rough * (1 - fat) + 0.25 * fat
    return img, rough, height, None


ROCK = {"Plate_25": (74, 62, 60), "Plate_20": (58, 60, 74), "Plate_15": (92, 74, 58), "Plate_10": (62, 68, 60), "Plate_5": (124, 118, 114),
        "Plate_2_5": (40, 37, 42), "Plate_1_25": (112, 100, 98)}


def meteor(D, name, w, px):
    seed = hash_of(name)
    lump, grain = D.noise(2.6, seed, 4), D.noise(18, seed + 4, 4)
    height = 0.045 * lump + 0.008 * grain
    img = np.empty(D.U.shape + (3,))
    img[:] = rgb(*ROCK[name])
    img *= (1 + 0.55 * lump + 0.42 * grain)[..., None]
    glow = np.zeros(D.U.shape)
    k = 1.0 if D.R > 0.6 else 0.62
    # craters: big ones first, small ones over them; each a bowl with a raised, paler lip
    for n, size, s in ((5, 0.125 * k, 1), (12, 0.055 * k, 2), (26, 0.024 * k, 3)):
        wobble = 1 + 0.10 * D.noise(8, seed + 70 + s, 2)
        for x, y, q, a in D.scatter(n if not D.rim else max(2, n // 5), size if not D.rim else size * 0.42, seed + 60 + s, gap=1.15, outer=1.0):
            d = np.hypot(D.U - x, D.V - y) / q * wobble
            bowl = np.clip(1 - d ** 2, 0, 1)
            lip = np.exp(-((d - 1.05) / 0.16) ** 2)
            height += q * (0.13 * lip - 0.42 * bowl)
            img *= (1 - 0.48 * step(1.0, 0.75, d) + 0.38 * lip)[..., None]
    # the cracks: thin and few, white-hot in the middle, the rock round them baked red
    e, who = D.cells(9 if D.R > 0.6 else 5, seed + 90, warp=0.20) if not D.rim else D.cells(4, seed + 90, warp=0.05, across=True)
    wide = np.clip(0.6 + 1.3 * D.noise(3, seed + 91, 2), 0.12, 1.4) * (1 if D.R > 0.6 else 0.45)
    heat = np.exp(-(e / (0.034 * wide)) ** 2)
    core = step(0.012, 0.004, e / wide)
    height -= 0.030 * step(0.022, 0.0, e / wide)
    if not D.rim:
        heat = np.maximum(heat, step(0.27, 0.18, D.r))
        core = np.maximum(core, step(0.212, 0.186, D.r + 0.03 * D.noise(8, seed + 3, 2)))
    mix(img, rgb(150, 26, 8), 0.75 * heat)
    mix(img, rgb(255, 104, 14), core)
    mix(img, rgb(255, 214, 96), step(0.006, 0.001, e / wide) * core)
    glow = np.maximum(core, 0.45 * heat ** 2)
    rough = np.full(D.U.shape, 0.82) - 0.3 * core
    if w is not None:            # the words are burnt in
        halo = np.clip(blur(w, 0.022 * px) * 1.7, 0, 1)
        img *= (1 - 0.72 * halo)[..., None]
        mix(img, rgb(170, 30, 8), 0.7 * halo * (1 - w))
        mix(img, rgb(255, 176, 56), w)
        height = height * (1 - 0.8 * halo) - 0.018 * blur(w, 0.004 * px)
        glow = np.maximum(glow * (1 - halo), np.maximum(w, 0.35 * halo))
    return np.clip(img, 0, 1), rough, height, glow


# main wool, second wool, third; the pattern bands from the hub outwards
WOOL = {"Plate_25": ((186, 24, 38), (250, 244, 232), (28, 106, 62)), "Plate_20": ((26, 52, 126), (250, 244, 232), (214, 40, 52)),
        "Plate_15": ((232, 172, 40), (120, 26, 36), (250, 244, 232)), "Plate_10": ((22, 104, 62), (250, 244, 232), (222, 48, 56)),
        "Plate_5": ((244, 238, 226), (196, 32, 46), (30, 110, 66)), "Plate_2_5": ((44, 44, 54), (240, 236, 226), (214, 40, 52)),
        "Plate_1_25": ((150, 156, 168), (250, 250, 250), (196, 32, 46))}
STITCH = 0.040
MOTIF = {   # little knitted pictures, one letter a stitch: . main, o second, x third
    "tree": ["....o....", "....x....", "...xxx...", "..xxoxx..", "...xxx...", "..xxxxx..", ".xxoxxxx.", "..xxxxx..", ".xxxxxox.", "xxxxxxxxx", "....o....", "....o...."],
    "flake": ["....o....", "..o.o.o..", "...ooo...", ".o..o..o.", "..o.o.o..", "ooooooooo", "..o.o.o..", ".o..o..o.", "...ooo...", "..o.o.o..", "....o...."],
}


def sweater(D, name, w, px):
    main, second, third = (rgb(*c) for c in WOOL[name])
    seed = hash_of(name)
    st = STITCH
    img = np.empty(D.U.shape + (3,))
    if D.rim:                    # a ribbed band across the edge
        n = max(4, 2 * round(D.period / st / 2))
        cw = D.period / n
        col, fx = np.floor(D.S / cw).astype(int), np.mod(D.S / cw, 1)
        rows = max(2, round(D.w / (st * 0.8)))
        rh = D.w / rows
        slant = np.mod(D.T / rh + 0.9 * np.abs(fx - 0.5), 1)
        img[:] = main
        alt = np.floor(D.T / D.w * 3).astype(int) == 1
        mix(img, second, (alt & (col % 4 < 2)).astype(float))
        rib = np.sin(np.pi * fx)
        yarn = np.sqrt(np.clip(1 - (2 * slant - 1) ** 2, 0, 1)) * np.clip(1 - 0.75 * np.exp(-((fx - 0.5) / 0.09) ** 2), 0, 1)
        height = 0.016 * rib + 0.010 * yarn
    else:
        cw, rh = st, st * 0.84
        cx = D.U / cw + 0.5
        col, fx = np.floor(cx).astype(int), np.mod(cx, 1)
        vv = np.abs(D.V) / rh + 0.75 * np.abs(fx - 0.5)     # each stitch is a V
        row, fy = np.floor(vv).astype(int), np.mod(vv, 1)
        yarn = np.sqrt(np.clip(1 - (2 * fy - 1) ** 2, 0, 1)) * np.sqrt(np.clip(1 - (2 * np.abs(2 * fx - 1) - 1) ** 2 * 0.9, 0, 1))
        height = 0.020 * yarn
        X, Y = col * cw, (row + 0.5) * rh
        r = np.hypot(X, Y)
        pick = np.zeros(D.U.shape, int)
        band = lambda a, b: (r >= a * D.R) & (r < b * D.R)  # noqa: E731
        pick[band(0.90, 0.95)] = 1
        if D.R > 0.4:
            pick[band(0.83, 0.87) & ((col + row) % 2 == 0)] = 2
        if D.R > 0.8:
            pick[band(0.27, 0.31)] = 2
        elif D.R > 0.6:                    # (no room for CENTRAL here: a tree over the hole)
            for which, ax, ay in (("tree", 0.0, 0.60),):
                pat = MOTIF[which]
                c0, r0 = round(ax * D.R / cw), round(ay * D.R / rh)
                for j, line in enumerate(pat):
                    for i, ch in enumerate(line):
                        if ch != ".":
                            pick[(col == c0 + i - len(line) // 2) & (row == r0 + len(pat) // 2 - j)] = 1 if ch == "o" else 2
        if w is not None:                  # the words, one stitch at a time: a stitch is the letter's if most of it is
            pick = knit_words(D, pick, col, row, name)
        img[:] = main
        mix(img, second, (pick == 1).astype(float))
        mix(img, third, (pick == 2).astype(float))
        height += 0.004 * (pick > 0)
    fuzz = D.noise(60, seed + 5, 2)
    shade = 0.52 + 0.60 * np.clip(height / (0.026 if D.rim else 0.022), 0, 1)
    img *= (shade * (1 + 0.16 * fuzz))[..., None]
    height += 0.002 * fuzz
    if not D.rim:
        height -= 0.03 * step(0.90, 1.0, D.r / D.R)
    return np.clip(img, 0, 1), np.full(D.U.shape, 0.95), height, None


DIGITS = {"0": ["111", "101", "101", "101", "111"], "1": ["010", "110", "010", "010", "111"], "2": ["111", "001", "111", "100", "111"],
          "5": ["111", "100", "111", "001", "111"], ".": ["0", "0", "0", "0", "1"], "C": ["111", "100", "100", "100", "111"],
          "E": ["111", "100", "110", "100", "111"], "N": ["1001", "1101", "1011", "1001", "1001"], "T": ["111", "010", "010", "010", "010"],
          "R": ["110", "101", "110", "101", "101"], "A": ["010", "101", "111", "101", "101"], "L": ["100", "100", "100", "100", "111"]}

# Rounder numbers. The left number is the right one turned round, and a square 2 turned round IS a 5: "25" read as "52".
BIG = {"0": [".xxxx.", "xxxxxx", "xx..xx", "xx..xx", "xx..xx", "xx..xx", "xx..xx", "xx..xx", "xxxxxx", ".xxxx."],
       "1": ["..xx", ".xxx", "xxxx", "xxxx", "..xx", "..xx", "..xx", "..xx", "..xx", "..xx"],
       "2": [".xxxx.", "xxxxxx", "xx..xx", "....xx", "...xxx", "..xxx.", ".xxx..", "xxx...", "xxxxxx", "xxxxxx"],
       "5": ["xxxxxx", "xxxxxx", "xx....", "xxxxx.", "xxxxxx", "....xx", "....xx", "xx..xx", "xxxxxx", ".xxxx."]}
SMALL = {"2": [".xx.", "x..x", "...x", "..x.", ".x..", "xxxx"], "5": ["xxxx", "x...", "xxx.", "...x", "x..x", ".xx."],
         ".": ["..", "..", "..", "..", "xx", "xx"]}   # (six rows: a seventh put the point inside the hole)


def knit_words(D, pick, col, row, name):
    """The weight on both sides of the hole (across the middle line, the left one turned round) and CENTRAL over it, a
    stitch at a time. A stitch below the middle line is the upper half's, turned: hence `c, r`."""
    label = next(s[3] for s in SIZES if s[0] == name)
    right = D.U >= 0
    c, r = np.where(right, col, -col), np.where(right, row, -1 - row)

    def stamp(text, c0, r0, kx, ky, cc, rr, font=None):
        if font:
            lines = [("." * (2 if font is BIG else 1)).join(font[ch][j] for ch in text) for j in range(len(font["2"]))]
            lines = [ln.replace("x", "1").replace(".", "0") for ln in lines]
        else:
            lines = ["0".join(DIGITS[ch][j] for ch in text) for j in range(5)]
        lines = ["".join(ch * kx for ch in ln) for ln in lines for _ in range(ky)]
        W, Hh = len(lines[0]), len(lines)
        c0, r0 = c0 - W // 2, r0 + Hh // 2 - 1
        pick[(cc >= c0 - 1) & (cc <= c0 + W) & (rr <= r0 + 1) & (rr >= r0 - Hh)] = 0
        for j, ln in enumerate(lines):
            for i, ch in enumerate(ln):
                if ch == "1":
                    pick[(cc == c0 + i) & (rr == r0 - j)] = 1
    cw, rh = STITCH, STITCH * 0.84
    if D.R > 0.6:
        if D.R > 0.8:
            stamp(label, round(0.565 * D.R / cw), 0, 1, 1, c, r, BIG)
        else:
            stamp(label, round(0.60 * D.R / cw), 0, 1, 2, c, r)
        if D.R > 0.8:
            stamp("CENTRAL", 0, round(0.565 * D.R / rh), 1, 1, col, row)
    elif D.R > 0.4:
        stamp(label, 0, round(0.62 * D.R / rh), 1, 1, col, row, SMALL)
    return pick


MAKE = {"Ice": ice, "Cookies": cookie, "Meteor": meteor, "Sweater": sweater}[SET]
BUMP = {"Ice": 1.0, "Cookies": 1.0, "Meteor": 1.0, "Sweater": 1.0}[SET]


def hash_of(name):
    return 100 * (1 + [s[0] for s in SIZES].index(name)) + {"Ice": 7, "Cookies": 13, "Meteor": 29, "Sweater": 31}[SET]


# ------------------------------------------------------------------------------------------------ the atlas
def rim_shape(R, t):
    """Rounded edge from face to face: how far in the rounding starts, and the strip's length across."""
    c = min(0.42 * t, 0.045)
    return c, 2 * (math.pi / 2) * c + (t - 2 * c)


def repeats(R):
    return 5 if R > 0.8 else 4


COLLAR_CELL = (300, 120)     # the collar's own patch: round the ring x across it


def cells_at(s):
    out = []
    for name, R, t, _ in SIZES:
        out.append((("F", name), math.ceil(2 * R * s) + 2 * PAD, math.ceil(R * s) + 2 * PAD))
        out.append((("E", name), math.ceil(2 * math.pi * R / repeats(R) * s) + 2 * PAD, math.ceil(rim_shape(R, t)[1] * s) + 2 * PAD))
    out.append((("C", ""), COLLAR_CELL[0] + 2 * PAD, COLLAR_CELL[1] + 2 * PAD))
    out.append((("W", ""), 60, 60))
    return out


def pack(s):
    """Shelves, tallest first; a cell goes on the first shelf with room."""
    shelves, out, y = [], {}, 0
    for key, w, h in sorted(cells_at(s), key=lambda c: -c[2]):
        for sh in shelves:
            if sh[0] + w <= TEX and h <= sh[2]:
                out[key] = (sh[0], sh[1])
                sh[0] += w
                break
        else:
            if w > TEX:
                return None
            out[key] = (0, y)
            shelves.append([w, y, h])
            y += h
    return out if y <= TEX else None


S = 480.0
while pack(S) is None:
    S -= 2
LAYOUT = pack(S)
print(f"{SET}: {S:.0f} pixels a stud")
maps = {"Color": np.full((TEX, TEX, 3), 0.5), "Roughness": np.full((TEX, TEX), 0.6), "Normal": np.tile([0.5, 0.5, 1.0], (TEX, TEX, 1)),
        "Glow": np.zeros((TEX, TEX))}


def down(a, h, w):
    return a.reshape(h, SS, w, SS, *a.shape[2:]).mean(axis=(1, 3))


def bake(key, w, h, make, px):
    img, rough, height, glow = make
    # the bumps shade the colour a little (Roblox's light alone leaves small relief flat)
    ao = np.clip((blur(height, 0.03 * px) - height) * 14 * BUMP, -0.22, 0.45)
    img = np.clip(img * (1 - ao)[..., None], 0, 1)
    dv, du = np.gradient(height * px * BUMP)
    n = np.stack([-du, -dv, np.ones_like(height)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    x, y = LAYOUT[key]
    sl = (slice(y, y + h), slice(x, x + w))
    maps["Color"][sl], maps["Roughness"][sl], maps["Normal"][sl] = down(img, h, w), down(np.clip(rough, 0.05, 1), h, w), down(n, h, w) * 0.5 + 0.5
    if glow is not None:
        maps["Glow"][sl] = down(np.clip(glow, 0, 1), h, w)


px = S * SS
for name, R, t, label in SIZES:
    w, h = math.ceil(2 * R * S) + 2 * PAD, math.ceil(R * S) + 2 * PAD
    U, V = np.meshgrid((np.arange(w * SS) + 0.5) / px - PAD / S - R, (np.arange(h * SS) + 0.5) / px - PAD / S)
    words = np.zeros(U.shape, bool)
    P2.raster(words, lettering(R, label), -PAD / S - R, -PAD / S, 1 / px)
    bake(("F", name), w, h, MAKE(Face(U, V, R), name, words.astype(float), px), px)
    period, width = 2 * math.pi * R / repeats(R), rim_shape(R, t)[1]
    w, h = math.ceil(period * S) + 2 * PAD, math.ceil(width * S) + 2 * PAD
    U, V = np.meshgrid((np.arange(w * SS) + 0.5) / px - PAD / S, (np.arange(h * SS) + 0.5) / px - PAD / S)
    bake(("E", name), w, h, MAKE(Rim(U, V, period, width, R), name, None, px), px)

# the collar's patch
w, h = COLLAR_CELL[0] + 2 * PAD, COLLAR_CELL[1] + 2 * PAD
CP = 300.0
U, V = np.meshgrid((np.arange(w * SS) + 0.5) / (CP * SS) - PAD / CP, (np.arange(h * SS) + 0.5) / (CP * SS) - PAD / CP)
CW, CH = COLLAR_CELL[0] / CP, COLLAR_CELL[1] / CP


def collar_look():
    D = Rim(U, V, CW, CH, 0.5)
    if SET == "Cookies":     # a donut: dough at the bottom half of the patch, chocolate icing with sprinkles over the rest
        lump = D.noise(5, 5, 3)
        img = np.empty(U.shape + (3,))
        img[:] = rgb(222, 160, 88)
        img *= (1 + 0.16 * lump)[..., None]
        height = 0.006 * lump
        rough = np.full(U.shape, 0.7)
        edge = np.minimum(np.abs(V - CH * 0.5), 9)
        m = step(0.012, -0.012, edge - CH * (0.25 + 0.07 * np.cos(U / CW * 2 * math.pi * 7) + 0.05 * D.noise(6, 8, 2)))
        mix(img, rgb(104, 56, 30), 0.6 * step(0.03, 0.0, np.abs(edge - CH * 0.25)))
        mix(img, rgb(255, 128, 176), m)
        height = height * (1 - m) + 0.014 * blur(m, 0.012 * CP * SS)
        rough = rough * (1 - m) + 0.18 * m
        for x, y, q, a in D.scatter(34, 0.024, 3, gap=1.05):
            c, s = math.cos(a * math.pi), math.sin(a * math.pi)
            u, v = (U - x) * c + (V - y) * s, -(U - x) * s + (V - y) * c
            d = np.hypot(np.maximum(np.abs(u) - q * 0.6, 0), v) / (q * 0.34)
            k = step(1.05, 0.9, d) * m
            mix(img, SPRINKLES[int(a * 997) % 6], k)
            height += 0.008 * k
        return img, rough, height, None
    if SET == "Sweater":
        img, rough, height, glow = sweater(D, "Plate_25", None, CP * SS)
        return img, rough, height, glow
    return MAKE(D, "Plate_25", None, CP * SS)


bake(("C", ""), w, h, collar_look(), CP * SS)
if SET == "Sweater":         # loose cream wool, for the pom-poms
    fluff = np.random.default_rng(3).uniform(0.74, 1.0, (60, 60))
    x, y = LAYOUT[("W", "")]
    maps["Color"][y:y + 60, x:x + 60] = rgb(252, 246, 236) * fluff[..., None]
    maps["Roughness"][y:y + 60, x:x + 60] = 0.95

images = {}
for key, a in maps.items():
    if key == "Glow" and SET != "Meteor":
        continue
    a = a if a.ndim == 3 else np.repeat(a[..., None], 3, -1)
    im = bpy.data.images.new(f"Plates_{SET}_01_{key}.png", TEX, TEX)
    if key != "Color":
        im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.concatenate([np.clip(a, 0, 1), np.ones((TEX, TEX, 1))], -1).astype(np.float32).ravel())
    im.filepath_raw = os.path.join(OUT, im.name)
    im.file_format = "PNG"
    im.save()
    images[key] = im

MAT = bpy.data.materials.new(f"Plates_{SET}_Atlas")
MAT.use_nodes = True
nt = MAT.node_tree
bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")


def tex(key):
    n = nt.nodes.new("ShaderNodeTexImage")
    n.image = images[key]
    return n.outputs["Color"]


nt.links.new(tex("Color"), bsdf.inputs["Base Color"])
nt.links.new(tex("Roughness"), bsdf.inputs["Roughness"])
nm = nt.nodes.new("ShaderNodeNormalMap")
nt.links.new(tex("Normal"), nm.inputs["Color"])
nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
if "Glow" in images:
    g = nt.nodes.new("ShaderNodeMix")
    g.data_type = "RGBA"
    g.blend_type = "MULTIPLY"
    fac = next(i for i in g.inputs if i.type == "VALUE")
    fac.default_value = 1.0
    a, b = [i for i in g.inputs if i.type == "RGBA"][:2]
    nt.links.new(tex("Color"), a)
    nt.links.new(tex("Glow"), b)
    nt.links.new(next(o for o in g.outputs if o.type == "RGBA"), bsdf.inputs["Emission Color"])
    bsdf.inputs["Emission Strength"].default_value = 2.2


# ------------------------------------------------------------------------------------------------ the plates' shapes
def vnoise(p, f, seed):
    """Smooth 3-D-ish noise at a point, for moving vertices (-1..1)."""
    a = perlin(np.array([p[0] * f + 31.3]), np.array([p[1] * f + 17.7]), seed)[0]
    b = perlin(np.array([p[1] * f + 11.1]), np.array([p[2] * f + 23.9]), seed + 1)[0]
    c = perlin(np.array([p[2] * f + 7.7]), np.array([p[0] * f + 5.3]), seed + 2)[0]
    return (a + b + c) * 0.9


def outline(name, R, th, k):
    """The plate's own edge: the radius at angle th (segment k), never over R."""
    if SET == "Ice":           # struck ice: a many-sided block, some corners snapped short
        rng = np.random.default_rng(hash_of(name) + 5)
        far = rng.uniform(0.925, 1.0, 64)
        n = 20 if R > 0.6 else 12
        a = th / (2 * math.pi) * n
        i, f = int(math.floor(a)) % n, a - math.floor(a)
        r0, r1 = far[i], far[(i + 1) % n]
        q = 2 * math.pi / n      # the straight line between two corners
        return R * (r0 * r1 * math.sin(q)) / (r0 * math.sin(f * q) + r1 * math.sin((1 - f) * q))
    amp = {"Cookies": 0.030, "Meteor": 0.060, "Sweater": 0.006}[SET]
    if SET == "Cookies" and name == "Plate_2_5":
        return R * (0.985 + 0.015 * math.cos(th * 16))
    v = vnoise((math.cos(th) * 1.0, math.sin(th) * 1.0, 0.4), {"Cookies": 1.6, "Meteor": 2.3, "Sweater": 1}[SET], hash_of(name))
    return R * (1 - amp * (0.5 + 0.5 * max(-1, min(1, v * 1.6))))


def outward(bm):
    """Turns every loose piece so its faces look outwards (each piece is closed and wound one way)."""
    bm.verts.index_update()
    left = set(bm.faces)
    while left:
        piece, todo = [], [left.pop()]
        while todo:
            f = todo.pop()
            piece.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g in left:
                        left.remove(g)
                        todo.append(g)
        bmesh.ops.recalc_face_normals(bm, faces=piece)
        vol = 0.0
        for f in piece:
            v = [q.vert.co for q in f.loops]
            for i in range(1, len(v) - 1):
                vol += v[0].dot(v[i].cross(v[i + 1]))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=piece)


def build_plate(name, R, t, label):
    big = R >= 0.6
    seg = 40 if big else 24
    rep = repeats(R)
    while seg % rep:
        seg += 1
    h = t / 2
    c, width = rim_shape(R, t)
    n_arc = 2
    # one side's rings from the hole to where the rounding starts, as shares of the way out
    ins = [0.0, 0.10, 0.34, 0.62, 0.88, 1.0] if big else [0.0, 0.2, 0.6, 1.0]
    seed = hash_of(name)
    dish = {"Ice": 0.10, "Cookies": 0.30, "Meteor": 0.34, "Sweater": 0.30}[SET] * h
    rings, meta = [], []

    def ring(fn, m):
        rings.append([fn(2 * math.pi * k / seg, k) for k in range(seg)])
        meta.append(m)

    def face_x(r, th, side, edge):
        """How far out the face stands at this place (0..h)."""
        q = (r - BORE) / (R - BORE)
        lump = vnoise((r * math.cos(th), r * math.sin(th), side * 0.7), {"Ice": 2.8, "Cookies": 2.2, "Meteor": 3.0, "Sweater": 1.5}[SET], seed + 7)
        fall = (max(0, q - 0.70) / 0.30) ** 2 * {"Ice": 0.15, "Cookies": 0.9, "Meteor": 0.5, "Sweater": 1.0}[SET]
        return h - dish * (0.35 * (0.5 + 0.5 * max(-1, min(1, lump * 1.5))) + 0.65 * fall)

    for side in (1, -1):
        order = ins if side == 1 else ins[::-1]
        for q in order:
            def at(th, k, q=q, side=side):
                Ro = outline(name, R, th, k) - c
                r = BORE + (Ro - BORE) * q
                return (side * face_x(r, th, side, q == 1.0), r * math.cos(th), r * math.sin(th))
            ring(at, ("face", side, 0.0 if side == 1 else width) if q == 1.0 else ("face", side, None))
        if side == 1:          # the rounded edge between the two faces
            for i in range(1, 2 * n_arc + 2):
                if i <= n_arc:
                    phi, s = math.pi / 2 * i / n_arc, 1
                else:
                    phi, s = math.pi / 2 * (2 * n_arc + 1 - i) / n_arc, -1

                def at(th, k, phi=phi, s=s):
                    Ro = outline(name, R, th, k)
                    fx = face_x(Ro - c, th, s, True)
                    return (s * (fx - c * (1 - math.cos(phi))), (Ro - c + c * math.sin(phi)) * math.cos(th), (Ro - c + c * math.sin(phi)) * math.sin(th))
                along = c * phi if s == 1 else width - c * phi
                ring(at, ("rim", s, along))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    vs = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(vs)
    x0, y0 = LAYOUT[("F", name)]
    ex, ey = LAYOUT[("E", name)]
    period = 2 * math.pi * R / rep

    def face_uv(co, side, cv):
        u, v = (co.y if side == 1 else -co.y), co.z
        if cv < 0:
            u, v = -u, -v
        return ((x0 + PAD + (u + R) * S) / TEX, (y0 + PAD + v * S) / TEX)
    for i in range(n):
        j = (i + 1) % n
        a, b = meta[i], meta[j]
        for k in range(seg):
            m = (k + 1) % seg
            f = bm.faces.new([vs[i][k], vs[j][k], vs[j][m], vs[i][m]])
            mid = (vs[i][k].co.z + vs[i][m].co.z + vs[j][k].co.z + vs[j][m].co.z) / 4
            is_rim = a[2] is not None and b[2] is not None and (a[0] == "rim" or b[0] == "rim")
            for loop, (row, kk) in zip(f.loops, ((i, k), (j, k), (j, k + 1), (i, k + 1))):
                if is_rim:
                    s0 = (k % (seg // rep) + (kk - k)) / (seg / rep) * period
                    loop[uv].uv = ((ex + PAD + s0 * S) / TEX, (ey + PAD + meta[row][2] * S) / TEX)
                else:
                    side = a[1] if a[1] == b[1] else 1     # (the hole's wall takes the front face's middle)
                    loop[uv].uv = face_uv(loop.vert.co, side, mid)
    bm.normal_update()
    outward(bm)
    # exactly the plate's size: the game sizes parts by their box
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    want = (t, 2 * R, 2 * R)
    for v in bm.verts:
        for i in range(3):
            v.co[i] = ((v.co[i] - (lo[i] + hi[i]) / 2) * want[i] / (hi[i] - lo[i]))
    return finish(name, bm)


def finish(name, bm):
    obj = B.finish(name, bm, MAT, smooth=True)
    obj.data.set_sharp_from_angle(angle=math.radians({"Ice": 14, "Cookies": 60, "Meteor": 38, "Sweater": 60}[SET]))
    return obj


plates, x = {}, SLEEVE_START
for name, R, t, label in SIZES:
    ob = build_plate(name, R, t, label)
    ob.location = (x + t / 2, 0, 0)
    x += t
    plates[name] = ob


# ------------------------------------------------------------------------------------------------ the collar
def collar_uv(u, v):
    cx, cy = LAYOUT[("C", "")]
    return ((cx + PAD + u * COLLAR_CELL[0]) / TEX, (cy + PAD + v * COLLAR_CELL[1]) / TEX)


def closed_ring(bm, uv, prof, seg, wob, reps=1):
    """Spins a closed (x, r) outline round the bar; wob(i, th) moves a point's radius."""
    n = len(prof)
    vs = []
    for k in range(seg):
        th = 2 * math.pi * k / seg
        vs.append([bm.verts.new((px_, (pr + wob(i, th)) * math.cos(th), (pr + wob(i, th)) * math.sin(th))) for i, (px_, pr) in enumerate(prof)])
    faces = []
    for k in range(seg):
        m = (k + 1) % seg
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new([vs[k][i], vs[k][j], vs[m][j], vs[m][i]])
            per = seg // reps
            u0 = (k % per) / per
            for loop, (kk, ii) in zip(f.loops, ((0, i), (0, i + 1), (1, i + 1), (1, i))):
                loop[uv].uv = collar_uv(u0 + kk / per, ii / n)
            faces.append(f)
    return faces


def build_collar():
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    W = COLLAR_W
    if SET == "Cookies":     # the donut, its icing facing outward (+X)
        n = 14
        # (the patch's middle, where the icing is, falls on the outward side)
        prof = [(W / 2 - W / 2 * math.cos(2 * math.pi * i / n), 0.335 + 0.155 * math.sin(2 * math.pi * i / n)) for i in range(n)]
        closed_ring(bm, uv, prof, 32, lambda i, th: 0.0, reps=2)
    elif SET == "Meteor":
        prof = [(0.0, 0.19), (0.0, 0.34), (0.05, 0.42), (0.15, 0.45), (0.24, 0.40), (0.30, 0.30), (0.30, 0.19)]
        closed_ring(bm, uv, prof, 24, lambda i, th: 0.0 if i in (0, 6) else 0.055 * vnoise((math.cos(th) * 1.3, math.sin(th) * 1.3, i * 0.5), 2.4, 77), reps=2)
    elif SET == "Sweater":
        prof = [(0.0, 0.19), (0.0, 0.29), (0.035, 0.325), (0.12, 0.31), (0.18, 0.31), (0.265, 0.325), (0.30, 0.29), (0.30, 0.19)]
        closed_ring(bm, uv, prof, 32, lambda i, th: 0.0, reps=2)
        for th in (math.radians(62), math.radians(118)):      # two pom-poms sitting on the cuff
            c = Vector((0.15, 0.43 * math.cos(th), 0.43 * math.sin(th)))
            geom = bmesh.ops.create_icosphere(bm, subdivisions=3, radius=0.125, matrix=Matrix.Translation(c))
            tuft = np.random.default_rng(8)
            for v in geom["verts"]:
                v.co = c + (v.co - c) * tuft.uniform(0.86, 1.12)
                v.co.x = min(max(v.co.x, 0.004), 0.296)
            for f in {f for v in geom["verts"] for f in v.link_faces}:
                for loop in f.loops:
                    d = (loop.vert.co - c).normalized()
                    q = white_uv(d)
                    loop[uv].uv = q
    else:                    # ice: a frozen ring with crystals bursting out of it
        prof = [(0.0, 0.19), (0.0, 0.30), (0.07, 0.335), (0.20, 0.32), (0.27, 0.26), (0.27, 0.19)]
        closed_ring(bm, uv, prof, 16, lambda i, th: 0.0 if i in (0, 5) else 0.02 * math.sin(th * 5 + i * 2), reps=2)
        rng = np.random.default_rng(12)
        for k in range(11):
            th = 2 * math.pi * k / 11 + rng.uniform(-0.12, 0.12)
            ln, wd, lean = rng.uniform(0.17, 0.33), rng.uniform(0.042, 0.066), rng.uniform(0.05, 0.42)
            axis = Vector((math.sin(lean), math.cos(lean) * math.cos(th), math.cos(lean) * math.sin(th)))
            base = Vector((0.09, 0.26 * math.cos(th), 0.26 * math.sin(th)))
            crystal(bm, uv, base, axis, ln + 0.05, wd, rng.uniform(0, 1))
        lo = min(v.co.x for v in bm.verts)
        hi = max(v.co.x for v in bm.verts)
        for v in bm.verts:
            v.co.x = (v.co.x - lo) * W / (hi - lo)
    outward(bm)
    return finish("Collar_Lock", bm)


def white_uv(d):
    """The loose cream wool's patch."""
    x0, y0 = LAYOUT[("W", "")]
    return ((x0 + 30 + 24 * d.y) / TEX, (y0 + 30 + 24 * d.z) / TEX)


def crystal(bm, uv, base, axis, ln, wd, u):
    side = axis.cross(Vector((1, 0.2, 0.1))).normalized()
    up = axis.cross(side).normalized()
    ang = [i * math.pi / 3 for i in range(6)]
    a = [bm.verts.new(base + (side * math.cos(t) + up * math.sin(t)) * wd) for t in ang]
    b = [bm.verts.new(base + axis * ln * 0.72 + (side * math.cos(t) + up * math.sin(t)) * wd * 0.86) for t in ang]
    tip = bm.verts.new(base + axis * ln + side * wd * 0.2)
    faces = [bm.faces.new(a)]
    for i in range(6):
        j = (i + 1) % 6
        faces += [bm.faces.new([a[i], b[i], b[j], a[j]]), bm.faces.new([b[i], tip, b[j]])]
    for f in faces:
        for loop in f.loops:
            q = loop.vert.co - base
            loop[uv].uv = collar_uv(0.05 + 0.6 * u + 0.25 * (q.dot(side) / wd * 0.5 + 0.5), 0.1 + 0.8 * max(0, min(1, q.dot(axis) / ln)))


collar = build_collar()
OFFSET = Vector((collar.location.x, collar.location.y, collar.location.z))
collar.location = (x + OFFSET.x, OFFSET.y, OFFSET.z)
TEMPLATE = list(B.coll.objects)
print("triangles", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in TEMPLATE}, "sizes",
      {o.name: [round(v, 3) for v in o.dimensions] for o in TEMPLATE})
bpy.ops.object.select_all(action="DESELECT")
for o in TEMPLATE:
    o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f"Plates_{SET}_01.glb"), export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, f"Plates_{SET}_01.blend"))


# ------------------------------------------------------------------------------------------------ pictures
def pictures():
    import plate_pictures
    importlib.reload(plate_pictures)
    plate_pictures.shoot(plates, collar, OFFSET, os.path.join(OUT, "pics"), SET, BARBELL)


if RENDER:
    pictures()
print("DONE", SET)
