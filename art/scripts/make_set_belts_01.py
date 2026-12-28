"""
THEMED LEVER BELTS for Brunhild's four dresses and Sun Wukong (the user, 2026-12-25: "Yes, theme them"). The belt's shape, size,
lever and place do not change (MuscleGearFit.belt); only its leather and metal do. Laid on by src/server/Economy/MuscleGown.luau (belt).
A strip is half a belt, seen from outside: left = the middle of the front, right = the middle of the back, 6 % spare at both ends.
The front stays plain leather, where the lever and the holes are.
    Brunhild: stamped into the free corner of each dress's parts picture (512,832 to 1024,1024) and beside its flat colours
              (832,768: the CENTRAL badge; 960: lit metal, holes; 992: lining). RUN AFTER the two dress scripts.
    Wukong:   art/ui/wukong/king_belt_<colour|metal|rough|glow>.png, 1024 x 256: the strip 0-192, below it badge and flat colours
Run: python art/scripts/make_set_belts_01.py
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_queen_dresses_textures_01 import GOLD, OUT, ROSEGOLD, SILVER, gold_feather, kite, noise, snowflake, ss, stroke, uv  # noqa: E402
from make_rose_queen_textures_01 import Cloth  # noqa: E402

W, H = 1300, 192  # a strip as it really looks (it is squeezed into its place)
KING = os.path.join(OUT, "..", "wukong")


def at(share):
    """Pixels along the strip: 0 = middle of the front, 1 = middle of the back."""
    return (share + 0.06) / 1.12 * W


def leather(colour, line, metal, seed, rough=0.42):
    v = Cloth(H, W, colour, rough)
    x, y = uv(H, W)
    v.shade(1 + 0.022 * noise(H, W, 3, seed) + 0.018 * noise(H, W, 12, seed + 1) + 0.05 * noise(H, W, 90, seed + 2))
    v.shade(1.06 - 0.30 * ss(0.10, 0.0, y) - 0.34 * ss(0.90, 1.0, y))
    for q in (0.215, 0.785):  # (a fine tooled line inside the stitching)
        v.shade(1 - 0.30 * np.exp(-((y - q - 0.014) / 0.012) ** 2))
        v.mix(np.exp(-((y - q) / 0.011) ** 2), line, metal, 0.36)
    return v


def cloud(v, x, y, R, colour, way=1):
    """A curl of cloud: one line rolling in on itself, its tail running out behind, a small curl under it."""
    def curl(cx, cy, r, turns, s):
        t = np.linspace(0, 1, 40)
        a = np.pi * 0.5 + s * 2 * np.pi * turns * t
        q = r * (1 - 0.80 * t)
        return np.stack([cx + q * np.cos(a) * way, cy + q * np.sin(a)], -1)
    for line, w in ((curl(x, y, R, 1.45, -1), 5.2), (curl(x - way * R * 1.45, y + R * 0.38, R * 0.60, 1.2, 1), 4.2)):
        for i in range(len(line) - 1):
            stroke(v, line[i], line[i + 1], w * (1 - 0.45 * i / 40), colour, 0.5, 0.30, dent=0.10)
    base = np.array([x, y + R])
    for i in range(16):
        a, b = i / 16, (i + 1) / 16
        p = [base + np.array([-way * R * 2.6 * t, -R * 0.16 * np.sin(t * np.pi)]) for t in (a, b)]
        stroke(v, p[0], p[1], 5.0 * (1 - 0.75 * a), colour, 0.5, 0.30, dent=0.10)


def rose():
    v = leather((112, 14, 34), GOLD, 0.45, 1)
    for q, w in ((1.0, 190), (0.56, 160)):
        v.sew("rose", at(q), H / 2, w, 92)
    v.sew("garland", at(0.78), H / 2, 190, 70)
    return v


def crystal():
    v = leather((176, 84, 112), ROSEGOLD, 0.5, 11, 0.32)
    for q, r in ((1.0, 46), (0.86, 28), (0.745, 38), (0.63, 28), (0.52, 38)):
        x, y = np.meshgrid(np.arange(W) - at(q), np.arange(H) - H / 2)
        cut = np.abs(x) / (r * 0.62) + np.abs(y) / r
        v.mix(0.75 * ss(1.0, 0.94, cut) * np.where(x * y > 0, 1.0, 0.72), (244, 196, 212), 0.1, 0.18)  # (a pale stone in each)
        kite(v, at(q), H / 2, r, (244, 186, 164), 3.0)
    return v


def aurora():
    v = leather((112, 150, 206), SILVER, 0.25, 21, 0.36)
    for q, r in ((1.0, 48), (0.87, 26), (0.75, 42), (0.63, 26), (0.52, 38)):
        snowflake(v, at(q), H / 2, r, (238, 242, 252), 3.4 if r > 30 else 2.4)
    return v


def swan():
    v = leather((222, 212, 202), GOLD, 0.45, 31)
    # (little wings of three feathers along the belt, opening forward from the middle of the back)
    for q in (0.60, 0.78, 0.96):
        for turn, long in ((0.36, 118), (-0.36, 118), (0.0, 158)):
            gold_feather(v, at(q), H / 2, long, -np.pi / 2 + turn, 0.0, wide=0.135)
    X, Y = np.meshgrid(np.arange(W) - at(1.0), np.arange(H) - H / 2)
    v.shade(1 - 0.3 * np.exp(-((np.hypot(X, Y) - 15) / 4) ** 2))
    v.mix(ss(15, 13, np.hypot(X, Y)), GOLD, 0.45, 0.35)  # (a gold bead between the two halves)
    return v


def king():
    v = leather((150, 10, 20), (232, 166, 54), 0.5, 41, 0.30)
    gold = (240, 176, 62)
    for q in (0.49, 0.68, 0.87):
        cloud(v, at(q), H / 2 - 9, 37, gold, 1)
    jade(v, at(1.0), 27, gold)
    return v


def jade(v, x, R, gold):
    """A round green stone in a gold ring."""
    X, Y = np.meshgrid(np.arange(W) - x, np.arange(H) - H / 2)
    d = np.hypot(X, Y)
    v.shade(1 - 0.4 * np.exp(-((d - R - 6) / 5) ** 2))
    v.mix(ss(R + 7, R + 5, d), gold, 0.5, 0.30)
    v.mix(ss(R, R - 2, d), (8, 128, 74), 0, 0.12)
    v.mix(0.8 * np.exp(-(np.hypot(X + R * 0.25, Y + R * 0.35) / (R * 0.45)) ** 2), (150, 240, 196), 0, 0.12)


def badge(back, colour, w=128, h=64):
    """CENTRAL on the lever's plate."""
    k = 4
    im = Image.new("L", (w * k, h * k))
    font = ImageFont.truetype("C:/Windows/Fonts/ariblk.ttf", 17 * k)
    ImageDraw.Draw(im).text((w * k / 2, h * k / 2), "CENTRAL", font=font, fill=255, anchor="mm")
    v = Cloth(h, w, back, 0.45)
    v.mix(np.asarray(im.resize((w, h), Image.LANCZOS), float) / 255, colour, 0.4, 0.35)
    return v


def small(v, w):
    return [np.stack([np.asarray(Image.fromarray(a[..., i].astype(np.float32)).resize((w, H), Image.LANCZOS)) for i in range(a.shape[2])], -1)
            for a in (v.c, v.m[..., None], v.r[..., None])]


def flat(colour, metal, rough, h=32, w=32):
    v = Cloth(h, w, colour, rough)
    v.m += metal
    return v


def stamp(sheets, x, y, c, m, r):
    for a, q in zip(sheets, (c, m, r)):
        a[y:y + c.shape[0], x:x + c.shape[1]] = q


# (a lining near the leather's own colour: a pale one showed over the cloth as white dashes)
#         strip    badge's face and letters              lit metal                          lining
BELTS = {"rose": (rose, (70, 6, 20), (236, 190, 100), ((248, 206, 120), 0.45, 0.3), (96, 22, 36)),
         "crystal": (crystal, (92, 34, 54), (246, 190, 168), ((240, 180, 154), 0.5, 0.3), (190, 104, 130)),
         "aurora": (aurora, (52, 62, 128), (232, 238, 252), ((236, 240, 250), 0.3, 0.3), (124, 158, 208)),
         "swan": (swan, (120, 84, 40), (250, 226, 170), ((248, 206, 120), 0.45, 0.3), (208, 198, 186)),
         "king": (king, (70, 4, 10), (255, 214, 120), ((255, 220, 128), 0.55, 0.28), (104, 10, 16))}

if __name__ == "__main__":
    for name, (draw, face, ink, lit, lining) in BELTS.items():
        strip, b = draw(), badge(face, ink)
        if name == "king":
            sheets = [np.zeros((256, 1024, 3)), np.zeros((256, 1024)), np.full((256, 1024), 0.6)]
            c, m, r = small(strip, 1024)
            stamp(sheets, 0, 0, c, m[..., 0], r[..., 0])
            stamp(sheets, 0, 192, b.c, b.m, b.r)
            for i, f in enumerate((flat((226, 158, 46), 0.55, 0.30, 64, 64), flat(*lit, 64, 64), flat((40, 6, 8), 0, 0.7, 64, 64), flat(lining, 0, 0.8, 64, 64))):
                stamp(sheets, 128 + i * 64, 192, f.c, f.m, f.r)
            paths = [os.path.join(KING, f"king_belt_{k}.png") for k in ("colour", "metal", "rough")]
        else:
            paths = [os.path.join(OUT, f"{name}_parts_{k}.png") for k in ("colour", "metal", "rough")]
            sheets = [np.asarray(Image.open(p).convert("RGB" if i == 0 else "L"), float) / (1 if i == 0 else 255) for i, p in enumerate(paths)]
            sheets = [a.copy() for a in sheets]
            c, m, r = small(strip, 512)
            stamp(sheets, 512, 832, c, m[..., 0], r[..., 0])
            stamp(sheets, 832, 768, b.c, b.m, b.r)
            for x, y, f in ((960, 768, flat(*lit)), (960, 800, flat(tuple(q * 0.55 for q in face), 0, 0.7)), (992, 768, flat(lining, 0, 0.8, 64))):
                stamp(sheets, x, y, f.c, f.m, f.r)
        if name == "king":  # (only the jade glows, as on the armor)
            X, Y = np.meshgrid((np.arange(1024) + 0.5) / 1024 * W - at(1.0), np.arange(256) - H / 2)
            Image.fromarray((150 * ss(27, 22, np.hypot(X, Y))).astype(np.uint8)).save(os.path.join(KING, "king_belt_glow.png"))
        for i, (p, a) in enumerate(zip(paths, sheets)):
            Image.fromarray(np.clip(a if i == 0 else a * 255, 0, 255).astype(np.uint8)).save(p)
        Image.fromarray(np.clip(strip.c, 0, 255).astype(np.uint8)).save(os.path.join(sys.argv[1], f"belt_{name}.png")) if len(sys.argv) > 1 else None
        print("done", name)
