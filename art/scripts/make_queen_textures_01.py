"""
BRUNHILD's other three modes (References/Brunhild Study.md): the materials of the Queen's regalia (default), Northern Light
(bench) and Swan Fire (deadlift). Every shape is built in 3D by src/server/Economy/MuscleRegalia.luau. Rows (of 1024):
    0-248     GOLD     a trim, across: dark at both sides, bright in the middle (gold, silver, rose gold)
    256-376   IVORY    a plate, from its edge inward            384-504  CRIMSON  a second kind of plate
    512-760   SCALE    one feather or pearl, in 8 columns of 128: each takes one whole column
    768-944   UNDER    the cloth beneath
    950-1000  STONE    left dark, right pale
    1004-1024 SPOTS    the black belt's flat colours, as the king armour's
Run: python art/scripts/make_queen_textures_01.py -> art/ui/brunhild/<queen|pearl|swan>_colour, _metal, _rough, _glow
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "brunhild")
SPOTS = [(92, 94, 97), (150, 153, 156), (60, 62, 64), (8, 8, 9), (22, 22, 23), (22, 22, 23), (222, 150, 36), (36, 37, 38)]


def deepen(c, gain, more):
    """Darker and richer: the gym floor's light is twice the entrance's, and pale gear went plain white there (Studio 2026-12-25)."""
    c = np.clip(c, 0, 255)
    grey = c.mean(-1, keepdims=True)
    return np.clip(grey + (c - grey) * more, 0, 255) * gain


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops]) for c in range(3)], -1)


def make(name, trim, plate, plate2, scale, under, stone, glow_scale, gain=1.0, more=1.0, stone_glow=1.0):
    rng = np.random.default_rng(7)
    colour, metal, rough, glow = np.zeros((N, N, 3)), np.zeros((N, N)), np.full((N, N), 0.6), np.zeros((N, N))

    def row(y0, y1, stops, wave, m, r):
        h = y1 - y0
        v = np.broadcast_to(np.linspace(0, 1, h)[:, None], (h, N))
        X = np.arange(N) / N * 2 * np.pi
        w = sum(np.sin(X * rng.integers(1, 14) + rng.uniform(0, 6.28)) for _ in range(7)) / 7
        c = ramp(v, stops) * (1 + wave * w)[None, :, None]
        colour[y0:y1], metal[y0:y1], rough[y0:y1] = c, m, r
        colour[y1:y1 + 7], metal[y1:y1 + 7], rough[y1:y1 + 7] = c[-1], m, r

    row(0, 248, trim, 0.06, 0.5, 0.3)
    row(256, 376, plate, 0.02, 0.05, 0.3)
    row(384, 504, plate2, 0.05, 0.1, 0.28)
    row(768, 944, [(t, tuple(deepen(np.array(c, float), gain, more))) for t, c in under], 0.05, 0.1, 0.5)
    v, u = np.meshgrid(np.linspace(0, 1, 256), np.linspace(-1, 1, 128), indexing="ij")
    for k in range(8):
        c, m, r, g = scale(k, u, v)
        s = (slice(508, 764), slice(k * 128, (k + 1) * 128))
        colour[s], metal[s], rough[s], glow[s] = deepen(c, gain, more), m, r, g * glow_scale
    t = np.broadcast_to(np.linspace(0, 1, N), (50, N))
    colour[950:1000], rough[950:1000], glow[950:1000] = ramp(t, stone), 0.12, (0.35 + 0.5 * t) * stone_glow
    for i, rgb in enumerate(SPOTS):
        s = (slice(1004, None), slice(i * 128, (i + 1) * 128))
        colour[s], metal[s], rough[s] = rgb, 0.5 if i < 2 else 0, 0.35 if i < 3 else 0.6
    for kind, a in (("colour", np.clip(colour, 0, 255)), ("metal", metal * 255), ("rough", rough * 255), ("glow", np.clip(glow, 0, 1) * 255)):
        Image.fromarray(a.astype(np.uint8)).save(os.path.join(OUT, f"{name}_{kind}.png"))


GOLD = [(0, (116, 66, 12)), (0.20, (200, 132, 34)), (0.42, (248, 188, 72)), (0.55, (255, 220, 128)), (0.72, (230, 160, 48)), (1, (124, 72, 14))]
SILVER = [(0, (92, 106, 136)), (0.2, (150, 168, 200)), (0.42, (214, 226, 244)), (0.55, (250, 253, 255)), (0.72, (190, 206, 232)), (1, (98, 112, 144))]
IVORY = [(0, (196, 176, 140)), (0.14, (236, 222, 194)), (0.45, (250, 242, 224)), (1, (255, 250, 238))]
RED = [(0, (58, 4, 16)), (0.16, (100, 8, 28)), (0.5, (124, 11, 34)), (1, (140, 14, 40))]


def nothing(k, u, v):
    return np.zeros(u.shape + (3,)) + (112, 10, 30), 0.0, 0.7, np.zeros(u.shape)


# white, warm white, silver white, ice, green light, violet light, sky, rose
PEARL = [(236, 238, 250), (248, 240, 240), (222, 230, 246), (170, 208, 244), (158, 232, 208), (194, 174, 246), (140, 184, 238), (238, 208, 230)]


def pearl(k, u, v):
    # (one round pearl from in front, the whole column, lit from the upper left; a green and a violet sheen near its edge)
    x, y = u / 0.92, (v * 2 - 1) / 0.92
    r = np.hypot(x, y)
    body = np.array(PEARL[k], float)[None, None]
    light = np.clip(1 - np.hypot(x + 0.30, y + 0.36) / 1.45, 0, 1)
    c = body * (0.60 + 0.50 * light)[..., None]
    ring = np.clip(1 - np.abs(r - 0.80) / 0.24, 0, 1)
    side = np.clip((x + y) * 0.5 + 0.35, 0, 1)
    green, violet = (ring * side * 0.42)[..., None], (ring * (1 - side) * 0.30)[..., None]
    c = c * (1 - green) + np.array((120, 214, 190))[None, None] * green
    c = c * (1 - violet) + np.array((168, 150, 226))[None, None] * violet
    spot = np.clip(1 - np.hypot(x + 0.34, y + 0.40) / 0.20, 0, 1)[..., None]
    c = c * (1 - spot * 0.85) + 255 * spot * 0.85
    c = c * (1 - 0.30 * np.clip((r - 0.86) / 0.14, 0, 1))[..., None]
    glow = np.where(r < 1, 0.08 if k in (4, 5) else 0.0, 0) * light
    return c, 0.0, 0.18, glow


def feather_scale(k, u, v):
    # (0-4 white with a coral then gold tip; 5-7 coral, deeper toward the root, gold tip; a gold quill, soft barbs)
    white = [(0, (214, 178, 176)), (0.30, (246, 232, 228)), (0.74, (255, 246, 240)), (0.86, (252, 186, 170)), (0.95, (240, 120, 108)), (1.0, (255, 200, 110))]
    coral = [(0, (168, 62, 72)), (0.35, (220, 100, 102)), (0.75, (246, 142, 134)), (0.92, (255, 176, 136)), (1.0, (255, 212, 124))]
    warm = (0.0, 0.03, -0.05, 0.05, -0.02, 0.0, 0.05, -0.04)[k]
    t = np.clip(v + warm * np.sin(v * np.pi) - 0.08 * np.abs(u), 0, 1)
    c = ramp(t, coral if k > 4 else white)
    barb = np.sin((v + np.abs(u) * -0.30) * 2 * np.pi * 17) * 0.5 + 0.5
    c = c * (1 - 0.08 * barb * np.clip(np.abs(u) * 4, 0, 1))[..., None]
    c = c * (1 - 0.30 * np.clip((np.abs(u) - 0.66) / 0.3, 0, 1))[..., None]
    quill = np.clip(1 - np.abs(u) / 0.085, 0, 1)[..., None]
    c = c * (1 - 0.75 * quill) + np.array((236, 176, 84))[None, None] * 0.75 * quill
    return c, 0.0, 0.6, np.clip((v - 0.86) * 5, 0, 1)


make("queen", GOLD, IVORY, RED, nothing, [(0, (112, 10, 30)), (1, (112, 10, 30))],
     [(0, (70, 0, 12)), (0.45, (190, 8, 34)), (0.8, (246, 60, 78)), (1, (255, 208, 208))], 0)
make("pearl", SILVER, IVORY, RED, pearl, [(0, (138, 180, 226)), (0.5, (146, 188, 232)), (0.6, (134, 178, 226)), (1, (226, 242, 255))],
     [(0, (120, 128, 168)), (0.4, (206, 206, 228)), (0.75, (248, 244, 252)), (1, (255, 255, 255))], 0.8, 0.74, 1.55, 0.0)
make("swan", GOLD, IVORY, RED, feather_scale, [(0, (238, 176, 164)), (1, (238, 176, 164))],
     [(0, (120, 30, 10)), (0.45, (240, 110, 40)), (0.8, (255, 190, 80)), (1, (255, 246, 214))], 0.35, 0.78, 1.4)
print("saved")
