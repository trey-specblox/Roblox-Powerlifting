"""
BRUNHILD'S THREE LIFTING DRESSES (References/Brunhild Study.md, picture art/ui/women/brunhild_outfits_03.png): the cloth.
    crystal   Crystal Princess, squat:   large flat facets with thin rose-gold seams, panels of clear pink crystal
    aurora    Winter Aurora, bench:      ice blue to lilac to mint satin, silver snowflake lace, tulle, white fur
    swan      Swan Maiden, deadlift:     white satin with gold feather thread, feathers white to coral to gold
Same layout as the Rose Queen's (make_rose_queen_textures_01.py): <name>_body_* is half a figure round the body, <name>_parts_* the rest.
The colours are deeper than the picture's: the gym floor's light washes pale cloth out.
Run: python art/scripts/make_queen_dresses_textures_01.py [crystal aurora swan] -> art/ui/brunhild/<name>_<body|parts>_<colour|metal|rough>.png
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_rose_queen_textures_01 import Cloth, N, OUT, noise, ramp, ss, wrap  # noqa: E402

S = 1024
GOLD, SILVER, ROSEGOLD = (214, 158, 70), (206, 214, 236), (206, 132, 104)


# ---------------------------------------------------------------- drawing tools
def stroke(v, a, b, wide, colour, metal=0.45, rough=0.36, thin=None, dent=0.25):
    """A thread from a to b in pixels, `wide` at a and `thin` at b, the cloth dented round it."""
    H, W = v.m.shape
    a, b = np.array(a, float), np.array(b, float)
    thin = wide if thin is None else thin
    pad = 4 * max(wide, thin) + 3
    x0, x1 = int(max(0, min(a[0], b[0]) - pad)), int(min(W, max(a[0], b[0]) + pad))
    y0, y1 = int(max(0, min(a[1], b[1]) - pad)), int(min(H, max(a[1], b[1]) + pad))
    if x1 <= x0 or y1 <= y0:
        return
    X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
    d = b - a
    t = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1]) / max(1e-6, d @ d), 0, 1)
    far = np.hypot(X - a[0] - d[0] * t, Y - a[1] - d[1] * t)
    w = wide + (thin - wide) * t
    k = np.clip(w - far + 0.7, 0, 1)
    box = np.s_[y0:y1, x0:x1]
    v.c[box] *= (1 - dent * np.exp(-(np.maximum(far - w, 0) / (1.5 + w * 0.5)) ** 2) * (1 - k))[..., None]
    v.c[box] = v.c[box] * (1 - k[..., None]) + np.array(colour, float) * (0.86 + 0.24 * np.clip(1 - far / np.maximum(w, 0.1), 0, 1))[..., None] * k[..., None]
    v.m[box] = v.m[box] * (1 - k) + metal * k
    v.r[box] = v.r[box] * (1 - k) + rough * k


def snowflake(v, x, y, R, colour=SILVER, wide=None, metal=0.25):
    w = wide or max(1.3, R * 0.045)
    for i in range(6):
        a = np.pi / 3 * i + np.pi / 6
        way, side = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)])
        at = np.array([x, y], float)
        stroke(v, at, at + way * R, w, colour, metal, 0.35, w * 0.8)
        for q, long in ((0.34, 0.20), (0.56, 0.30), (0.78, 0.20)):
            for s in (-1, 1):
                stroke(v, at + way * R * q, at + way * R * (q + long * 0.6) + side * s * R * long * 0.8, w * 0.85, colour, metal, 0.35, w * 0.6, 0.1)


def gold_feather(v, x, y, long, turn, bend=0.12, colour=GOLD, wide=0.30):
    """A feather in thread: a bent shaft and its barbs. x, y = its foot; `turn` radians from straight up, to the right."""
    up, side = np.array([np.sin(turn), -np.cos(turn)]), np.array([np.cos(turn), np.sin(turn)])

    def shaft(t):
        return np.array([x, y]) + up * long * t + side * long * bend * t * t
    # (the vane is filled in satin stitch: barbs alone read as an ear of wheat)
    sides = ([], [])
    for i in range(25):
        t = i / 24
        h = long * wide * np.sin(np.pi * min(1, t * 0.93 + 0.05)) ** 0.75 * (0 if t < 0.10 else min(1, (t - 0.10) / 0.10))
        for s, line in zip((-1, 1), sides):
            line.append(tuple((shaft(t) + side * s * h) * 2))
    H, W = v.m.shape
    im = Image.new("L", (W * 2, H * 2))
    ImageDraw.Draw(im).polygon(sides[0] + sides[1][::-1], fill=255)
    k = np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255
    v.shade(1 - 0.22 * np.asarray(im.filter(ImageFilter.GaussianBlur(8)).resize((W, H)), float) / 255 * (1 - k))
    v.mix(k, tuple(q * 0.90 for q in colour), 0.45, 0.42)
    dark = tuple(q * 0.66 for q in colour)
    w = max(1.0, long * 0.011)
    for i in range(10):
        stroke(v, shaft(i / 10), shaft((i + 1) / 10), w * (1.5 - 0.09 * i), tuple(min(255, q * 1.12) for q in colour), dent=0.3)
    M = 13
    for i in range(2, M):
        t = i / M
        h = long * wide * np.sin(np.pi * min(1, t * 0.92 + 0.06)) ** 0.7
        for s in (-1, 1):
            stroke(v, shaft(t) + side * s * h * 0.12, shaft(min(1.0, t + 0.13)) + side * s * h * 0.90, w * 0.55, dark, 0.45, 0.45, w * 0.35, 0)


def facets(h, w, size, colours, seed, seam, seam_wide, along):
    """Flat cut faces: a shaken grid of triangles, each its own shade. `along(y, x)` 0..1 = how pale it is there."""
    v = Cloth(h, w, colours[0], 0.22)
    r = np.random.default_rng(seed)
    nx, ny = max(1, round(w / size)), max(1, round(h / size))
    P = np.zeros((ny + 1, nx + 1, 2))
    for j in range(ny + 1):
        for i in range(nx + 1):
            P[j, i] = (i * w / nx + (0 if i in (0, nx) else r.uniform(-0.30, 0.30) * w / nx), j * h / ny + (0 if j in (0, ny) else r.uniform(-0.30, 0.30) * h / ny))
    lines = set()
    X, Y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
    for j in range(ny):
        for i in range(nx):
            q = [(j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i)]
            tris = ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if (i + j) % 2 else ((q[0], q[1], q[3]), (q[1], q[2], q[3]))
            for t in tris:
                a, b, c = (P[k] for k in t)
                for m, n in ((0, 1), (1, 2), (2, 0)):
                    lines.add(tuple(sorted((t[m], t[n]))))
                x0, x1 = int(max(0, min(a[0], b[0], c[0]) - 1)), int(min(w, max(a[0], b[0], c[0]) + 2))
                y0, y1 = int(max(0, min(a[1], b[1], c[1]) - 1)), int(min(h, max(a[1], b[1], c[1]) + 2))
                box = np.s_[y0:y1, x0:x1]
                x, y = X[box], Y[box]
                full = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
                s1 = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / full
                s2 = ((x - a[0]) * (c[1] - a[1]) - (y - a[1]) * (c[0] - a[0])) / full
                k = (s1 >= -0.01) & (s2 >= -0.01) & (s1 + s2 <= 1.01)
                mid = (a + b + c) / 3
                pale = float(along(mid[1] / h, mid[0] / w))
                pick = np.clip(pale + r.uniform(-0.30, 0.30), 0, 1) * (len(colours) - 1)
                base = ramp(np.array(pick / (len(colours) - 1)), [(i_ / (len(colours) - 1), col) for i_, col in enumerate(colours)])
                # (light runs across each face, as in cut glass)
                turn = r.uniform(0, 2 * np.pi)
                shine = 1 + 0.16 * ((x - mid[0]) * np.cos(turn) + (y - mid[1]) * np.sin(turn)) / size * 1.6 + r.uniform(-0.05, 0.05)
                v.c[box] = np.where(k[..., None], base * shine[..., None], v.c[box])
    for a, b in lines:
        if (a[1] == b[1] and a[1] in (0, nx)) or (a[0] == b[0] and a[0] in (0, ny)):
            continue
        stroke(v, P[a], P[b], seam_wide, seam, 0.5, 0.3, dent=0.12)
    return v


def heart_line(x):
    return np.where(x < 0.27, 0.485 - 0.115 * np.sin(np.clip(x / 0.27, 0, 1) * np.pi / 2) ** 0.8, 0.37 - 0.42 * (np.maximum(x - 0.27, 0) / 0.30) ** 1.8)


def sparkle(v, count, seed, colour=(244, 246, 255), top=1.0, size=(0.9, 2.0)):
    r = np.random.default_rng(seed)
    H, W = v.m.shape
    for _ in range(count):
        x, y, s = r.uniform(3, W - 3), r.uniform(3, H * top - 3), r.uniform(*size)
        for d in ((1, 0), (0, 1)):
            e = np.array(d) * s * 1.8
            stroke(v, (x - e[0], y - e[1]), (x + e[0], y + e[1]), s * 0.42, colour, 0.1, 0.3, dent=0)


def blank(h, w, colour=(128, 128, 128), rough=0.5):
    return Cloth(h, w, colour, rough)


def uv(h, w):
    y, x = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing="ij")
    return x, y


# ---------------------------------------------------------------- the bodice, front and back
def bodice(cloth, over, thread, below, edge, spot, dark=1.0):
    """`cloth(back, x, d)` -> Cloth; `over(x, d)` -> the colour above the heart; `thread(v, back)` sews; `below` = the shorts."""
    x, d = np.meshgrid(np.linspace(0, 1, S), np.linspace(0, 1.25, int(S * 1.25)), indexing="xy")
    sides = []
    for back in (False, True):
        v = cloth(back, x, d)
        thread(v, back)
        v.shade(1.06 - 0.24 * dark * ss(0.55, 1.0, x) - 0.13 * dark * ss(0.80, 1.0, d) * (d < 1.0))
        if not back:
            v.shade(1 + 0.14 * np.exp(-(((x - 0.36) / 0.20) ** 2 + ((d - 0.47) / 0.13) ** 2)) - 0.12 * np.exp(-(((x - 0.36) / 0.26) ** 2 + ((d - 0.66) / 0.05) ** 2)))
            line = heart_line(x)
            k = ss(0.004, -0.004, d - line)
            v.c = v.c * (1 - k[..., None]) + over(x, d) * k[..., None]
            v.m, v.r = v.m * (1 - k), v.r * (1 - k) + 0.5 * k
            v.mix(np.exp(-((d - line) / 0.009) ** 2), edge[0], edge[1], edge[2])
            v.shade(1 - 0.30 * np.exp(-((d - line - 0.024) / 0.012) ** 2))
        v.mix(ss(1.0, 1.02, d), below, 0, 0.8)
        sides.append(v)
    return wrap(sides, edge, spot)


# ---------------------------------------------------------------- the rest: same places as the Rose Queen's
def sheet(petals, long, blouse, knees, boot, wrists, small, flats):
    c, m, r = np.zeros((N, N, 3)), np.zeros((N, N)), np.full((N, N), 0.6)

    def put(x, y, v):
        h, w = v.m.shape
        c[y:y + h, x:x + w], m[y:y + h, x:x + w], r[y:y + h, x:x + w] = v.c, v.m, v.r
    for k in range(3):
        put(k * 256, 0, petals[k])
    put(768, 0, long)
    put(0, 384, blouse)
    put(384, 384, knees)
    put(704, 384, boot)
    put(0, 768, wrists)
    put(384, 768, small)
    for i, (rgb, metal, rough) in enumerate(flats):
        put(512 + i * 64, 768, blank(64, 64, rgb, rough))
        m[768:832, 512 + i * 64:576 + i * 64] = metal
    return c, m, r


def banded(h, w, base, line, rough=0.6, metal=0.45, seed=1):
    """A knee sleeve's or wrap's cloth with two thin lines at each end."""
    v = blank(h, w, base, rough)
    x, y = uv(h, w)
    v.shade(1 + 0.04 * noise(h, w, 4, seed) + 0.05 * noise(h, w, 60, seed + 1))
    for q, wide in ((0.05, 0.011), (0.95, 0.011), (0.09, 0.005), (0.91, 0.005)):
        v.mix(np.exp(-((y - q) / wide) ** 2), line, metal, 0.36)
    return v


def squeezed(v, w):
    """The same cloth, narrower: an emblem drawn round stays round on a knee, which is wider than its place in the picture."""
    H = v.m.shape[0]
    v.c = np.stack([np.asarray(Image.fromarray(v.c[..., i].astype(np.float32)).resize((w, H), Image.LANCZOS)) for i in range(3)], -1).astype(float)
    v.m, v.r = (np.asarray(Image.fromarray(a.astype(np.float32)).resize((w, H), Image.LANCZOS)).astype(float) for a in (v.m, v.r))
    return v


def rich(v, colour, dark):
    """Stronger colours, a little deeper: the lights over the racks wash pastel out to white (Studio 2026-12-25)."""
    grey = v.c.mean(-1, keepdims=True)
    v.c = np.clip((grey + (v.c - grey) * colour) * dark, 0, 255)
    return v


def boot(base, side, line, lace, rough=0.45):
    """The shaft: laced in front (left edge), another cloth round the sides and back."""
    v = blank(384, 320, base, rough)
    u, y = uv(384, 320)
    v.shade(1 + 0.03 * noise(384, 320, 6, 51))
    v.mix(ss(0.36, 0.38, u), side, 0, rough)
    v.mix(np.exp(-((u - 0.37) / 0.010) ** 2), line, 0.45, 0.36)
    z = np.abs(((y * 3) % 1) - 0.5) * 2
    v.shade(1 - 0.35 * np.exp(-((u - z * 0.17 - 0.012) / 0.034) ** 2) * (u < 0.26))
    v.mix(np.exp(-((u - z * 0.20) / 0.022) ** 2) * (u < 0.25), lace, 0.3, 0.36)
    return v


def kite(v, x, y, R, colour, w):
    """The squat's sign: a cut crystal in outline."""
    P = {"t": (0, -1), "b": (0, 1), "l": (-0.62, -0.18), "r": (0.62, -0.18), "m": (0, -0.02)}
    at = {k: (x + q[0] * R, y + q[1] * R) for k, q in P.items()}
    for a, b in ("tl", "tr", "lb", "rb", "lm", "rm", "tm", "mb"):
        stroke(v, at[a], at[b], w if "m" not in a + b else w * 0.7, colour, 0.5, 0.32)


# ================================================================ CRYSTAL PRINCESS
def crystal():
    pinks = [(146, 70, 92), (190, 106, 132), (214, 142, 164), (222, 170, 190), (232, 200, 212)]

    def cloth(back, x, d):
        return blank(*x.shape, (255, 255, 255), 1.0) # (the facets are cut after it is laid round: drawn flat, they bent into arches at her sides)

    def over(x, d):
        return ramp(0.55 + 0.20 * noise(*x.shape, 60, 3) + 0.05 * np.sin(x * 160), [(0, (178, 116, 134)), (1, (218, 164, 178))])

    def thread(v, back):
        pass
    body = bodice(cloth, over, thread, (122, 58, 76), (ROSEGOLD, 0.5, 0.32), ((206, 146, 162), 0, 0.5), 0.8)
    f = facets(int(N * 0.955 * 0.81), N, 118, pinks, 5, ROSEGOLD, 2.2, lambda j, i: 0.74 - 0.40 * j)
    h = f.m.shape[0]
    k = np.clip((body[2][:h] - 0.8) / 0.2, 0, 1)
    body[0][:h] = body[0][:h] * (1 - k[..., None]) + f.c * body[0][:h] / 255 * k[..., None]
    body[1][:h] = body[1][:h] * (1 - k) + f.m * k
    body[2][:h] = body[2][:h] * (1 - k) + f.r * k
    petals = []
    for k in range(3):
        # (long flat faces running to the point, clearer toward it)
        pale = [[(158, 74, 98), (198, 116, 142), (222, 162, 182)], [(188, 108, 134), (214, 150, 172), (228, 186, 202)], [(206, 138, 160), (222, 172, 190), (220, 200, 222)]][k]
        v = blank(384, 256, pale[0], 0.16)
        u, y = uv(384, 256)
        w = u * 2 - 1
        face = (w > 0).astype(float)
        cut = y - 0.30 - 0.16 * np.abs(w)
        low = y - 0.66 + 0.20 * np.abs(w)
        side = (np.abs(w) > 0.50).astype(float) * (cut > 0) * (low < 0)
        t = 0.10 + 0.62 * y + 0.16 * face - 0.14 * side + 0.14 * (cut > 0) - 0.16 * (low > 0) * (1 - face)
        v.c = ramp(t, [(0, pale[0]), (0.5, pale[1]), (1, pale[2])])
        v.shade(1 + 0.10 * (w * (1 - 2 * face)) + 0.05 * np.sin(y * 9 + 3 * face))
        # (a breath of lilac and mint, as light breaks in clear stone)
        v.mix(0.30 * np.exp(-((y - 0.52 + 0.3 * w) / 0.10) ** 2), (176, 164, 226))
        v.mix(0.24 * np.exp(-((y - 0.80 - 0.2 * w) / 0.07) ** 2), (164, 214, 214))
        for edge, where in ((np.abs(w) / 0.020, 1), (cut / 0.006, 1), (low / 0.006, 1), ((np.abs(w) - 0.50) / 0.018, (cut > 0) * (low < 0))):
            v.mix(0.55 * np.exp(-edge ** 2) * where, (246, 214, 226), 0.1, 0.2)
        v.mix(ss(0.085, 0.05, 1 - np.abs(w)), (222, 150, 124), 0.5, 0.32)
        petals.append(v)
    blouse = blank(384, 384, (206, 146, 162), 0.45)
    blouse.c = over(*uv(384, 384))
    sparkle(blouse, 60, 9, (246, 222, 232))
    knees = banded(384, 470, (134, 64, 82), ROSEGOLD, seed=3)
    kite(knees, 0, 192, 104, (232, 164, 140), 5)
    knees = squeezed(knees, 320)
    wrists = banded(192, 384, (134, 64, 82), ROSEGOLD, seed=5)
    for x in (0, 192, 384):
        kite(wrists, x, 96, 52, (232, 164, 140), 3.4)
    shaft = facets(384, 320, 110, pinks[:4], 21, ROSEGOLD, 2.2, lambda j, i: 0.45)
    laced = boot((202, 132, 152), (0, 0, 0), ROSEGOLD, (236, 176, 150), 0.25)
    u, _ = uv(384, 320)
    k = ss(0.36, 0.38, u)
    laced.c = laced.c * (1 - k[..., None]) + shaft.c * k[..., None]
    laced.m, laced.r = laced.m * (1 - k) + shaft.m * k, laced.r * (1 - k) + shaft.r * k
    small = facets(192, 128, 60, pinks[2:], 31, (246, 214, 226), 1.6, lambda j, i: 0.6)
    petals = [rich(v, 1.15, 0.95) for v in petals]
    return body, sheet(petals, blank(384, 256, (206, 146, 162)), blouse, knees, laced, wrists, small,
                       [(ROSEGOLD, 0.5, 0.32), ((192, 114, 138), 0.05, 0.25), ((146, 70, 92), 0.05, 0.3), ((104, 44, 62), 0, 0.6), ((206, 146, 162), 0, 0.5)])


# ================================================================ WINTER AURORA
def aurora():
    sky = [(0, (128, 172, 208)), (0.35, (142, 156, 212)), (0.62, (168, 150, 208)), (0.85, (140, 184, 202)), (1, (136, 194, 190))]

    def cloth(back, x, d):
        v = blank(*x.shape, (120, 140, 210), 0.38)
        v.c = ramp(np.clip(d, 0, 1) * 0.92 + 0.10 * np.sin(x * 5 + d * 3) + 0.06 * noise(*x.shape, 200, 8), sky)
        v.shade(1 + 0.05 * np.sin(x * 34 + 2 * np.sin(d * 5)))
        for seam in ((0.44 - 0.18 * ss(0.30, 1.0, d)), (0.78 - 0.20 * ss(0.30, 1.0, d))):
            v.shade(1 - 0.30 * np.exp(-((x - seam) / 0.005) ** 2) * (d < 1))
            v.mix(0.7 * np.exp(-((x - seam - 0.010) / 0.004) ** 2) * (d < 1), SILVER, 0.25, 0.35)
        return v

    def over(x, d):
        return ramp(0.55 + 0.20 * noise(*x.shape, 60, 3) + 0.05 * np.sin(x * 160), [(0, (146, 160, 204)), (1, (186, 196, 226))])

    def thread(v, back):
        snowflake(v, 0, (0.66 if not back else 0.52) * S, 0.17 * S)
        for x, y, R in ((0.30, 0.86, 0.060), (0.56, 0.64, 0.085), (0.74, 0.86, 0.065), (0.80, 0.46, 0.060), (0.17, 0.93, 0.040)) + (((0.40, 0.30, 0.075),) if back else ()):
            snowflake(v, x * S, y * S, R * S)
        sparkle(v, 150, 12, size=(1.0, 2.6), top=0.8)
    body = bodice(cloth, over, thread, (88, 92, 156), (SILVER, 0.3, 0.34), ((172, 184, 218), 0, 0.5), 0.75)
    petals = []
    for k in range(3):
        v = blank(384, 256, (120, 140, 210), 0.42)
        u, y = uv(384, 256)
        flow = [[(0, (112, 132, 196)), (0.45, (138, 168, 212)), (0.8, (150, 198, 206)), (1, (168, 210, 210))],
                [(0, (118, 122, 190)), (0.5, (158, 152, 212)), (1, (188, 178, 222))],
                [(0, (124, 118, 184)), (0.5, (160, 150, 210)), (0.8, (170, 182, 218)), (1, (194, 196, 226))]][k]
        v.c = ramp(y + 0.16 * np.sin(u * 6 + k * 2), flow)
        v.shade(1 + 0.12 * np.sin(u * 2 * np.pi * 12) * (0.35 + 0.65 * y) + 0.04 * noise(384, 256, 3, 60 + k))
        v.mix(0.7 * ss(0.965, 0.985, y), (214, 222, 240), 0.1, 0.35)
        sparkle(v, 46, 70 + k, size=(0.8, 1.8))
        petals.append(v)
    sleeve = blank(384, 256, (150, 150, 208), 0.45)
    u, y = uv(384, 256)
    sleeve.c = ramp(y + 0.10 * np.sin(u * 5), [(0, (140, 164, 214)), (0.5, (156, 150, 214)), (1, (126, 124, 200))])
    for x, q, R in ((40, 60, 26), (128, 110, 36), (216, 56, 24), (50, 190, 34), (196, 200, 32), (120, 258, 26), (30, 320, 24), (210, 316, 30), (128, 356, 18)):
        snowflake(sleeve, x, q, R)
    sparkle(sleeve, 60, 81, size=(0.8, 1.8))
    blouse = blank(384, 384, (172, 184, 218), 0.45)
    blouse.c = over(*uv(384, 384))
    sparkle(blouse, 70, 9)
    knees = banded(384, 410, (82, 86, 160), SILVER, metal=0.25, seed=3)
    snowflake(knees, 0, 192, 104, (212, 220, 240), 5)
    knees = squeezed(knees, 320)
    wrists = banded(192, 384, (82, 86, 160), SILVER, metal=0.25, seed=5)
    for x in (0, 192, 384):
        snowflake(wrists, x, 96, 56, (212, 220, 240), 3.2)
    b = boot((196, 200, 216), (190, 196, 216), SILVER, (112, 126, 190), 0.4)
    snowflake(b, 0.68 * 320, 0.55 * 384, 72, (104, 120, 192), 4.5)
    fur = blank(192, 128, (206, 208, 218), 0.95)
    fur.shade(1 + 0.12 * noise(192, 128, 3, 90) + 0.10 * noise(192, 128, 9, 91) + 0.06 * noise(192, 128, 30, 92))
    petals = [rich(v, 1.30, 0.90) for v in petals]
    rich(sleeve, 1.25, 0.92)
    body = (rich(type("Whole", (), {"c": body[0]}), 1.25, 0.93).c, *body[1:])
    return body, sheet(petals, sleeve, blouse, knees, b, wrists, fur,
                       [(SILVER, 0.3, 0.34), ((196, 200, 216), 0, 0.4), ((206, 208, 218), 0, 0.95), ((88, 96, 150), 0, 0.6), ((172, 184, 218), 0, 0.5)])


# ================================================================ SWAN MAIDEN
def swan():
    WHITE = [(0, (164, 152, 144)), (0.4, (200, 190, 180)), (1, (228, 220, 210))]

    def cloth(back, x, d):
        v = blank(*x.shape, (210, 200, 190), 0.36)
        v.c = ramp(0.70 + 0.10 * np.sin(x * 22 + 1.6 * np.sin(d * 5)) + 0.12 * noise(*x.shape, 120, 4), WHITE)
        for seam in ((0.47 - 0.20 * ss(0.30, 1.0, d)),):
            v.shade(1 - 0.28 * np.exp(-((x - seam) / 0.005) ** 2) * (d < 1))
            v.mix(np.exp(-((x - seam - 0.010) / 0.004) ** 2) * (d < 1), GOLD, 0.45, 0.35)
        return v

    def over(x, d):
        return ramp(0.60 + 0.20 * noise(*x.shape, 60, 3) + 0.06 * np.sin(x * 160), WHITE)

    def thread(v, back):
        low = 0.95 if not back else 0.92
        # (a pair of wings opening from the middle, and one feather standing in it)
        for i, (long, turn) in enumerate(((0.42, 0.0), (0.40, 0.34), (0.37, 0.66), (0.32, 0.96), (0.25, 1.24))):
            gold_feather(v, 0.012 * S * i, (low - 0.05 * i) * S, long * S, turn, 0.10 if i else 0, wide=0.15 if i else 0.17)
        for y, turn, long in ((0.92, 0.10, 0.26), (0.72, 0.16, 0.24)) + (((0.50, 0.10, 0.22),) if back else ()):
            gold_feather(v, 0.66 * S, y * S, long * S, turn, 0.14, wide=0.20)
    body = bodice(cloth, over, thread, (186, 172, 156), (GOLD, 0.45, 0.35), ((214, 204, 194), 0, 0.5), 0.45)
    petals = []
    for k in range(3):
        stops = [[(0, (192, 182, 174)), (0.55, (220, 212, 204)), (0.88, (228, 214, 204)), (1, (230, 188, 170))],
                 [(0, (206, 196, 188)), (0.55, (224, 208, 198)), (0.76, (228, 168, 148)), (0.92, (226, 132, 112)), (1, (230, 156, 122))],
                 [(0, (210, 196, 186)), (0.50, (226, 188, 172)), (0.70, (228, 150, 122)), (0.86, (222, 164, 92)), (1, (228, 184, 104))]][k]
        v = blank(384, 256, (210, 200, 190), 0.6)
        u, y = uv(384, 256)
        w = u * 2 - 1
        v.c = ramp(y + 0.05 * noise(384, 256, 20, 40 + k), stops)
        barb = (y * 1.0 + np.abs(w) * 0.42) * 40
        v.shade(1 + 0.055 * np.sin(barb * 2 * np.pi * 0.8) - 0.10 * np.abs(w) ** 2 + 0.05 * w)
        # (a few gaps where the barbs part)
        for q, s in ((0.52, 1), (0.70, -1), (0.83, 1)):
            v.shade(1 - 0.16 * np.exp(-((y + np.abs(w) * -0.30 - q + 0.20) / 0.008) ** 2) * (w * s > 0.25))
        v.mix(np.exp(-(w / 0.05) ** 2), [(232, 224, 214), (236, 214, 200), (238, 212, 168)][k], 0.1, 0.4)
        v.shade(1 - 0.10 * np.exp(-((np.abs(w) - 0.10) / 0.05) ** 2))
        petals.append(v)
    blouse = blank(384, 384, (214, 204, 194), 0.45)
    blouse.c = over(*uv(384, 384))
    knees = banded(384, 410, (206, 196, 186), GOLD, seed=3)
    gold_feather(knees, 0, 306, 232, 0.0, 0.0, wide=0.17)
    knees = squeezed(knees, 320)
    wrists = banded(192, 384, (206, 196, 186), GOLD, seed=5)
    for x in (0, 192, 384):
        gold_feather(wrists, x, 160, 128, 0.0, 0.0, wide=0.17)
    b = boot((210, 200, 190), (202, 192, 180), GOLD, (206, 146, 52), 0.4)
    gold_feather(b, 0.64 * 320, 0.88 * 384, 250, 0.10, 0.10, wide=0.22)
    small = blank(192, 128, (218, 210, 202), 0.6)
    petals = [rich(v, 1.45, 0.94) for v in petals]
    return body, sheet(petals, blank(384, 256, (214, 204, 194)), blouse, knees, b, wrists, small,
                       [(GOLD, 0.45, 0.36), ((210, 200, 190), 0, 0.4), ((202, 192, 180), 0, 0.45), ((150, 108, 60), 0, 0.6), ((214, 204, 194), 0, 0.5)])


if __name__ == "__main__":
    for name in sys.argv[1:] or ("crystal", "aurora", "swan"):
        for part, made in zip(("body", "parts"), {"crystal": crystal, "aurora": aurora, "swan": swan}[name]()):
            for kind, a in zip(("colour", "metal", "rough"), (made[0], made[1] * 255, made[2] * 255)):
                Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, f"{name}_{part}_{kind}.png"))
        print("done", name)
