"""
THE SANTA SET from the WINTER CRATE (the user, 2026-12-27: "add Christmas's themed gear as well"; picture first:
art/ui/winter/santa_concept_01.png): the cloth. Same layout as Brunhild's dresses (make_rose_queen_textures_01.py), worn as a singlet.
    santa_body_*   half a figure round the body: brick-red velvet, gold snowflakes and holly in thread, the fur strip's place in
                   front. Its bottom rows: the edge's fur white (0-48), and a strip of fur (200-1000) for the solid rolls.
    santa_parts_*  white shirt, candy cane knee sleeve and wrist wrap, black boot, fur, flat colours, the green holly belt
The solid fur (neck, hems, front, knees, boots) and the gold buttons are server Economy/MuscleGown (fur).
Deeper than the picture: the gym's light washes pale cloth out. Red kept on the brick side of pure red (Anime Character Method).
Run: python art/scripts/make_santa_textures_01.py -> art/ui/winter/santa_<body|parts>_<colour|metal|rough>.png
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_queen_dresses_textures_01 import blank, boot, sheet, snowflake, squeezed, stroke, uv  # noqa: E402
from make_rose_queen_textures_01 import N, Cloth, noise, ss, wrap  # noqa: E402
from make_set_belts_01 import W as BW, H as BH, at, badge, leather  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "winter")
GOLD, RED, DEEP, WHITE, GREEN = (218, 158, 60), (146, 12, 22), (108, 8, 18), (214, 210, 206), (12, 74, 40)
S = 1024


def fur(h, w, seed):
    v = blank(h, w, (218, 216, 214), 0.95)
    v.shade(1 + 0.10 * noise(h, w, 3, seed) + 0.09 * noise(h, w, 9, seed + 1) + 0.05 * noise(h, w, 30, seed + 2))
    return v


def velvet(h, w, seed, colour=RED):
    v = Cloth(h, w, colour, 0.84)
    v.shade(1 + 0.05 * noise(h, w, 3, seed) + 0.10 * noise(h, w, 24, seed + 1) + 0.07 * noise(h, w, 70, seed + 2))
    return v


def leaf(v, x, y, long, turn, colour=GOLD, wide=0.40):
    """A holly leaf sewn in thread: pointed lobes, a vein down it. x, y = its foot, `turn` from straight up."""
    up, side = np.array([np.sin(turn), -np.cos(turn)]), np.array([np.cos(turn), np.sin(turn)])
    pts = ([], [])
    for i in range(121):
        t = i / 120
        # (a holly leaf's edge: hollows between sharp points that look forward)
        saw = (t * 3.6 + 0.35) % 1
        h = long * wide * np.sin(np.pi * min(1, 0.03 + 0.97 * t)) ** 0.75 * (0.50 + 0.62 * saw ** 1.6)
        for s, line in zip((-1, 1), pts):
            line.append(tuple((np.array([x, y]) + up * long * t + side * s * h) * 2))
    H, W = v.m.shape
    im = Image.new("L", (W * 2, H * 2))
    ImageDraw.Draw(im).polygon(pts[0] + pts[1][::-1], fill=255)
    k = np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255
    v.shade(1 - 0.32 * np.asarray(im.filter(ImageFilter.GaussianBlur(7)).resize((W, H)), float) / 255 * (1 - k))
    v.mix(k, tuple(q * 0.94 for q in colour), 0.45, 0.40)
    dark = tuple(q * 0.62 for q in colour)
    foot = np.array([x, y])
    stroke(v, foot, foot + up * long * 0.92, long * 0.022, dark, 0.4, 0.45, long * 0.008, 0)
    for t in (0.24, 0.46, 0.68):
        for s in (-1, 1):
            stroke(v, foot + up * long * t, foot + up * long * (t + 0.14) + side * s * long * wide * 0.62, long * 0.014, dark, 0.4, 0.45, long * 0.006, 0)


def berry(v, x, y, R, colour=GOLD):
    H, W = v.m.shape
    X, Y = np.meshgrid(np.arange(W) + 0.5, np.arange(H) + 0.5)
    d = np.hypot(X - x, Y - y)
    v.shade(1 - 0.4 * np.exp(-((d - R) / (R * 0.4)) ** 2) * (d > R))
    v.mix(ss(R + 0.8, R - 0.8, d), colour, 0.5, 0.3)
    v.mix(0.7 * np.exp(-(np.hypot(X - x + R * 0.3, Y - y + R * 0.35) / (R * 0.4)) ** 2), (255, 236, 180), 0.4, 0.2)


def sprig(v, x, y, size, flip=1):
    # (a twig curving up with a leaf each side and one at its end, three berries at its foot)
    pts = [np.array([x + flip * size * 0.30 * np.sin(t * 2.2), y - size * 1.25 * t]) for t in np.linspace(0, 1, 9)]
    for a, b in zip(pts, pts[1:]):
        stroke(v, a, b, size * 0.022, GOLD, 0.45, 0.4, size * 0.010, 0)
    leaf(v, *pts[2], size * 0.72, 1.25 * flip)
    leaf(v, *pts[4], size * 0.72, -0.95 * flip)
    leaf(v, *pts[8], size * 0.72, 0.15 * flip)
    for dx, dy in ((-0.11, 0.02), (0.11, 0.03), (0.0, 0.16)):
        berry(v, x + dx * size * flip, y + dy * size, size * 0.095)


def body():
    x, d = np.meshgrid(np.linspace(0, 1, S), np.linspace(0, 1.25, int(S * 1.25)), indexing="xy")
    sides = []
    for back in (False, True):
        v = velvet(*x.shape, 11 + 7 * back)
        v.shade(1.10 - 0.26 * ss(0.55, 1.0, x) - 0.12 * ss(0.80, 1.0, d) * (d < 1.0))
        if not back:
            v.shade(1 + 0.14 * np.exp(-(((x - 0.38) / 0.20) ** 2 + ((d - 0.44) / 0.13) ** 2)) - 0.10 * np.exp(-(((x - 0.36) / 0.26) ** 2 + ((d - 0.66) / 0.05) ** 2)))
        seam = 0.62 - 0.16 * ss(0.30, 1.0, d)
        v.shade(1 - 0.35 * np.exp(-((x - seam) / 0.006) ** 2) * (d < 1))
        v.shade(1 + 0.22 * np.exp(-((x - seam - 0.013) / 0.007) ** 2) * (d < 1))
        if back:
            snowflake(v, 0, 0.50 * S, 0.27 * S, GOLD, 8.5, 0.5)
            sprig(v, 0.52 * S, 0.94 * S, 0.17 * S, -1)
            snowflake(v, 0.50 * S, 0.24 * S, 0.055 * S, GOLD, 3.0, 0.5)
        else:
            snowflake(v, 0.40 * S, 0.40 * S, 0.085 * S, GOLD, 4.2, 0.5)
            sprig(v, 0.36 * S, 0.93 * S, 0.18 * S)
            snowflake(v, 0.76 * S, 0.62 * S, 0.055 * S, GOLD, 3.0, 0.5)
        # below the belt (the drawing is lower there than the cloth is tall, so it is drawn squat)
        low = velvet(720, S, 31 + back)
        low.shade(1.06 - 0.20 * ss(0.55, 1.0, np.tile(np.linspace(0, 1, S), (720, 1))))
        sprig(low, 0.44 * S, 0.74 * 720, 0.17 * S, -1 if back else 1)
        snowflake(low, 0.76 * S, 0.42 * 720, 0.085 * S, GOLD, 4.0, 0.5)
        n = v.m.shape[0] - S
        for name in ("m", "r"):
            getattr(v, name)[S:] = np.asarray(Image.fromarray(getattr(low, name).astype(np.float32)).resize((S, n), Image.LANCZOS))
        v.c[S:] = np.stack([np.asarray(Image.fromarray(low.c[..., q].astype(np.float32)).resize((S, n), Image.LANCZOS)) for q in range(3)], -1)
        # the fur strip's shadow on the cloth beside it (the strip itself is solid)
        if not back:
            v.shade(1 - 0.45 * np.exp(-((x - 0.085) / 0.045) ** 2) * (x > 0.06) * ss(0.90, 0.84, d))
        sides.append(v)
    c, m, r = wrap(sides, ((216, 214, 212), 0, 0.95), ((216, 214, 212), 0, 0.95))
    c[980:, 60:190], m[980:, 60:190], r[980:, 60:190] = GOLD, 0.5, 0.32  # (the buttons)
    f = fur(40, 824, 77)
    c[982:1022, 196:1020], m[982:1022, 196:1020], r[982:1022, 196:1020] = f.c, 0, 0.95
    return c, m, r


def candy(h, w, slope, count, seed):
    """Slanted stripes over ribbed cloth: broad red ones, a thin green line in the white between."""
    v = blank(h, w, WHITE, 0.72)
    x, y = uv(h, w)
    t = (y * count + x * slope) % 1
    soft = 0.012
    v.mix(ss(soft, -soft, np.abs(t - 0.28) - 0.24), (158, 14, 26), 0, 0.70)
    v.mix(ss(soft, -soft, np.abs(t - 0.76) - 0.028), (18, 96, 50), 0, 0.70)
    v.shade(1 + 0.045 * np.sin(y * h * 2 * np.pi / 6) + 0.03 * noise(h, w, 4, seed) + 0.03 * noise(h, w, 40, seed + 1))
    v.shade(1.05 - 0.16 * ss(0.5, 1, x))
    return v


def edged(v, wide):
    x, y = uv(*v.m.shape)
    k = ss(0.004, -0.004, np.minimum(y, 1 - y) - wide)
    v.shade(1 - 0.35 * np.exp(-((np.minimum(y, 1 - y) - wide - 0.012) / 0.012) ** 2))
    v.mix(k, GREEN, 0, 0.7)
    v.mix(np.exp(-((np.minimum(y, 1 - y) - wide * 0.72) / 0.006) ** 2), GOLD, 0.4, 0.4)
    return v


def belt():
    v = leather(GREEN, GOLD, 0.45, 61, 0.40)
    for q in (0.50, 0.74):
        leaf(v, at(q) - 6, BH / 2 + 8, 74, 1.25, wide=0.36)
        leaf(v, at(q) + 6, BH / 2 + 8, 74, -1.25, wide=0.36)
        for dx, dy in ((-11, 2), (11, 2), (0, 17)):
            berry(v, at(q) + dx, BH / 2 + dy, 9)
    for q in (0.62, 0.86):
        snowflake(v, at(q), BH / 2, 26, GOLD, 2.6, 0.5)
    snowflake(v, at(1.0), BH / 2, 46, GOLD, 4.0, 0.5)
    return v


def parts():
    shirt = blank(384, 384, (206, 206, 208), 0.8)
    shirt.shade(1 + 0.02 * noise(384, 384, 4, 31) + 0.05 * noise(384, 384, 70, 32))
    knees = edged(candy(384, 320, 2.0, 3, 41), 0.035)
    wrists = edged(candy(192, 384, 3.0, 1.5, 51), 0.075)
    b = boot((26, 25, 28), (30, 29, 32), (70, 68, 72), (92, 90, 94), 0.36)
    none = blank(384, 256, (206, 206, 208), 0.8)
    c, m, r = sheet([none] * 3, none, shirt, knees, b, wrists, fur(192, 128, 90),
                    [(GOLD, 0.5, 0.32), ((26, 25, 28), 0, 0.36), ((216, 214, 212), 0, 0.95), ((16, 15, 17), 0, 0.7), ((206, 206, 208), 0, 0.8)])
    # the belt: its strip, CENTRAL's badge, its metal, holes and lining (make_set_belts_01.py's places)
    v = belt()
    small = [np.asarray(Image.fromarray(a.astype(np.float32)).resize((512, 192), Image.LANCZOS)) for a in (*np.moveaxis(v.c, -1, 0), v.m, v.r)]
    c[832:1024, 512:1024], m[832:1024, 512:1024], r[832:1024, 512:1024] = np.stack(small[:3], -1), small[3], small[4]
    g = badge(GREEN, GOLD)
    h, w = g.m.shape
    c[768:768 + h, 832:832 + w], m[768:768 + h, 832:832 + w], r[768:768 + h, 832:832 + w] = g.c, g.m, g.r
    for x, y, h, rgb, metal, rough in ((960, 768, 32, (250, 214, 132), 0.5, 0.22), (960, 800, 32, (14, 30, 20), 0, 0.8), (992, 768, 64, (96, 10, 18), 0, 0.8)):
        c[y:y + h, x:x + 32], m[y:y + h, x:x + 32], r[y:y + h, x:x + 32] = rgb, metal, rough
    return c, m, r


if __name__ == "__main__":
    for name, made in (("body", body()), ("parts", parts())):
        for kind, a in zip(("colour", "metal", "rough"), (made[0], made[1] * 255, made[2] * 255)):
            Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, f"santa_{name}_{kind}.png"))
    print("done")
