"""
What flies out of the ring of fire when Brunhild's gear changes (client World/GearModeFx): four little pictures in one, 2 by 2, see-through.
    petals (Rose Queen), shards (Crystal Princess), flakes (Winter Aurora), feathers (Swan Maiden)
Run: python art/scripts/make_queen_flourish_01.py -> art/ui/brunhild/flourish_<name>.png
"""
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "brunhild")
C, BIG = 256, 1024  # a cell, and the size it is drawn at
Y, X = np.meshgrid(np.linspace(-1, 1, BIG), np.linspace(-1, 1, BIG), indexing="ij")


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, stops):
    return np.stack([np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops]) for c in range(3)], -1)


def cell(colour, alpha, turn):
    im = Image.fromarray(np.dstack([np.clip(colour, 0, 255), np.clip(alpha, 0, 1) * 255]).astype(np.uint8), "RGBA")
    return im.rotate(turn, resample=Image.BICUBIC).resize((C, C), Image.LANCZOS)


def turned(a):
    return X * math.cos(a) + Y * math.sin(a), -X * math.sin(a) + Y * math.cos(a)


def petal(k):
    x = X * (1 + 0.25 * k % 2) + 0.12 * (k - 1.5) * Y * Y
    y = (Y + 0.78) / 1.56
    w = 0.60 * np.sin(np.pi * np.clip(y, 0, 1) ** 0.62) ** 0.75
    inside = ss(0.02, -0.02, np.abs(x) - w) * (y > 0) * (y < 1)
    c = ramp(np.clip(1 - y + 0.25 * np.abs(x), 0, 1), [(0, (120, 8, 36)), (0.45, (206, 40, 84)), (0.8, (244, 128, 156)), (1, (255, 200, 210))][::1])
    c = c * (1 - 0.12 * np.abs(np.sin(x / np.maximum(w, 0.05) * 9)) ** 6 + 0.18 * x / 0.6)[..., None]
    return cell(c, inside, 20 + 90 * k)


def shard(k):
    p = [(0, -0.9), (0.34 - 0.05 * k, -0.35), (0.24, 0.5), (-0.03, 0.9), (-0.32, 0.36), (-0.26 + 0.05 * k, -0.42)]
    mid = (0.04 - 0.05 * (k % 2), -0.1 + 0.08 * k)
    im = Image.new("RGBA", (BIG, BIG))
    d = ImageDraw.Draw(im)
    at = lambda q: ((q[0] + 1) * BIG / 2, (q[1] + 1) * BIG / 2)
    shades = [(255, 224, 236), (246, 164, 196), (214, 104, 150), (238, 150, 186), (255, 206, 226), (206, 190, 246)]
    for i in range(6):
        d.polygon([at(p[i]), at(p[(i + 1) % 6]), at(mid)], fill=shades[(i + k) % 6] + (235,))
    for i in range(6):
        d.line([at(p[i]), at(mid)], fill=(255, 244, 250, 255), width=9)
        d.line([at(p[i]), at(p[(i + 1) % 6])], fill=(255, 238, 246, 255), width=12)
    return im.rotate(15 + 80 * k, resample=Image.BICUBIC).resize((C, C), Image.LANCZOS)


def flake(k):
    im = Image.new("L", (BIG, BIG))
    d = ImageDraw.Draw(im)
    R = BIG * 0.42
    for i in range(6):
        a = math.pi / 3 * i
        way, side = (math.cos(a), math.sin(a)), (-math.sin(a), math.cos(a))
        at = lambda q, s: (BIG / 2 + way[0] * R * q + side[0] * R * s, BIG / 2 + way[1] * R * q + side[1] * R * s)
        d.line([at(0, 0), at(1, 0)], fill=255, width=34)
        for q, long in (((0.4, 0.24), (0.68, 0.24)), ((0.3, 0.16), (0.55, 0.34)), ((0.62, 0.36),), ((0.35, 0.3), (0.62, 0.2), (0.82, 0.12)))[k]:
            for s in (-1, 1):
                d.line([at(q, 0), at(q + long * 0.7, s * long)], fill=255, width=26)
    a = np.asarray(im, float) / 255
    glow = np.asarray(im.filter(ImageFilter.GaussianBlur(34)), float) / 255
    c = np.zeros((BIG, BIG, 3)) + (150, 200, 255)
    c = c * (1 - a[..., None]) + np.array((246, 252, 255.0)) * a[..., None]
    return cell(c, np.maximum(a, glow * 0.5), 10 * k)


def feather(k):
    y = (Y + 0.92) / 1.84
    x = X - 0.16 * (y - 0.5) ** 2 * (1 if k % 2 else -1) * 2
    w = 0.25 * np.sin(np.pi * np.clip(y * 0.94 + 0.02, 0, 1)) ** 0.55 * (y < 0.86) + 0.012
    for q, s in ((0.30, 1), (0.52, -1), (0.70, 1)):                    # where the barbs part
        w = w * (1 - 0.45 * np.exp(-((y + np.abs(x) * 0.8 - q - 0.02 * k) / 0.018) ** 2) * (x * s > 0))
    inside = ss(0.012, -0.012, np.abs(x) - w) * (y > 0) * (y < 1)
    tip = [(236, 116, 92), (244, 180, 84), (240, 150, 120), (248, 200, 110)][k]
    c = ramp(np.clip(1 - y, 0, 1), [(0, (240, 232, 224)), (0.55, (255, 250, 244)), (0.78, (250, 214, 196)), (1, tip)])
    c = c * (1 + 0.07 * np.sin((y + np.abs(x) * 0.8) * 150) - 0.10 * np.abs(x) / 0.25)[..., None]
    k2 = np.exp(-(x / 0.014) ** 2)[..., None]
    c = c * (1 - k2) + np.array((226, 176, 96.0)) * k2
    return cell(c, inside, 25 + 95 * k)


for name, draw in (("petals", petal), ("shards", shard), ("flakes", flake), ("feathers", feather)):
    sheet = Image.new("RGBA", (C * 2, C * 2))
    for i in range(4):
        sheet.paste(draw(i), (i % 2 * C, i // 2 * C))
    # (the colour goes on under the see-through part, or its edge shows dark)
    a = np.asarray(sheet, float)
    solid = np.asarray(Image.fromarray((a[..., :3] * (a[..., 3:] / 255)).astype(np.uint8)).filter(ImageFilter.GaussianBlur(12)), float)
    share = np.asarray(Image.fromarray(a[..., 3].astype(np.uint8)).filter(ImageFilter.GaussianBlur(12)), float)[..., None] / 255
    fill = solid / np.maximum(share, 0.02)
    k = (a[..., 3:] > 200)
    a[..., :3] = np.where(k, a[..., :3], np.clip(fill, 0, 255))
    Image.fromarray(a.astype(np.uint8), "RGBA").save(os.path.join(OUT, f"flourish_{name}.png"))
