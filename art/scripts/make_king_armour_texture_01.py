"""
The GOLDEN KING set's materials (Sun Wukong; the user picked "2, king armour", 2026-12-25). Only plain materials: every shape is
built in 3D by src/server/Economy/MuscleArmour.luau. Rows (of 1024):
    0-248     GOLD     a trim, across: dark at both sides, bright in the middle
    256-504   LACQUER  a plate, from its edge (dark) inward (bright crimson)
    512-760   SCALE    one scale, from its root (deep, in the shade of the one above) to its bright tip
    768-944   UNDER    the dark bronze cloth beneath
    950-1000  JADE     left dark, right pale
    1004-1024 SPOTS    eight flat colours, 128 wide: the belt's steel, its lit edge, soot, black, leather, thread, gold, lining
Run: python art/scripts/make_king_armour_texture_01.py
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "wukong")
rng = np.random.default_rng(5)
colour, metal, rough, glow = np.zeros((N, N, 3)), np.zeros((N, N)), np.full((N, N), 0.6), np.zeros((N, N))


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops]) for c in range(3)], -1)


def soft(h, across, down):
    """Slow random waves that repeat across the picture."""
    X, Y = np.meshgrid(np.arange(N) / N * 2 * np.pi, np.arange(h) / h * 2 * np.pi)
    out = np.zeros((h, N))
    for _ in range(9):
        out += np.sin(X * rng.integers(1, across + 1) + Y * rng.uniform(0, down) + rng.uniform(0, 6.28))
    return out / 9


def row(y0, y1, stops, wave, m, r):
    h = y1 - y0
    v = np.broadcast_to(np.linspace(0, 1, h)[:, None], (h, N))
    c = ramp(v, stops) * (1 + wave * soft(h, 14, 5))[..., None]
    colour[y0:y1], metal[y0:y1], rough[y0:y1] = c, m, r
    colour[y1:y1 + 7], metal[y1:y1 + 7], rough[y1:y1 + 7] = c[-1], m, r


# (deep, warm golds: the game's light lifts a pale one to lemon yellow)
row(0, 248, [(0, (116, 66, 12)), (0.20, (200, 132, 34)), (0.42, (248, 188, 72)), (0.55, (255, 220, 128)), (0.72, (230, 160, 48)), (1, (124, 72, 14))], 0.10, 0.55, 0.30)
row(256, 504, [(0, (58, 2, 8)), (0.16, (118, 6, 14)), (0.5, (168, 12, 20)), (1, (206, 26, 28))], 0.07, 0.15, 0.22)
row(512, 760, [(0, (128, 76, 16)), (0.10, (176, 114, 30)), (0.26, (214, 150, 48)), (0.62, (230, 170, 64)), (0.88, (246, 194, 88)), (1, (255, 222, 140))], 0.08, 0.55, 0.28)
row(768, 944, [(0, (164, 106, 28)), (1, (164, 106, 28))], 0.10, 0.4, 0.45)
s = np.broadcast_to(np.linspace(0, 1, N), (50, N))
colour[950:1000] = ramp(s, [(0, (0, 58, 34)), (0.45, (6, 138, 78)), (0.8, (60, 214, 134)), (1, (206, 255, 226))])
rough[950:1000], glow[950:1000] = 0.12, 0.35 + 0.5 * s
SPOTS = [(92, 94, 97), (150, 153, 156), (60, 62, 64), (8, 8, 9), (22, 22, 23), (22, 22, 23), (222, 150, 36), (36, 37, 38)]
for i, rgb in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128] = rgb
    metal[1004:, i * 128:(i + 1) * 128] = 0.5 if i < 2 else 0
for name, a in (("colour", np.clip(colour, 0, 255)), ("metal", metal * 255), ("rough", rough * 255), ("glow", glow * 255)):
    Image.fromarray(a.astype(np.uint8)).save(os.path.join(OUT, f"king_{name}.png"))
print("saved")
