"""
The LAVA SET's picture and glow mask, version 2 (GAME_DESIGN 40.3; user 2026-12-23: "wear lava in the shape as a singlet"):
the gear is built in 3D (src/server/Economy/MuscleCrust.luau), so this is only its MATERIALS. Rows (of 1024):
    0-512     ROCK   rough black lava rock for the chunks (repeats both ways), a few hot veins in it
    528-944   MELT   flowing molten rock (repeats across): ropes and folds of red, orange and yellow, a thin dark skin in places
    960-992   HEAT   left cold rock, right white hot: the chunks' glowing feet and the drips
    1004-1024 SPOTS  eight flat colours, 128 wide: forged iron, its lit edge, soot, black
Run: python art/scripts/make_lava_texture_02.py  ->  art/ui/lava/lava_colour.png, lava_glow.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "lava")


def noise(w, h, cx, cy, seed, x, y):
    """Smooth value noise read at x, y (pixels); repeats across w and down h."""
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = x / w * cx, y / h * cy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    a, b = g[y0 % cy, x0 % cx], g[y0 % cy, (x0 + 1) % cx]
    c, d = g[(y0 + 1) % cy, x0 % cx], g[(y0 + 1) % cy, (x0 + 1) % cx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(w, h, cx, cy, seed, octaves, x, y, ridged=False):
    out, amp, total = 0, 1.0, 0.0
    for o in range(octaves):
        n = noise(w, h, cx * 2 ** o, cy * 2 ** o, seed + o, x, y)
        out = out + amp * (1 - np.abs(n * 2 - 1) if ridged else n)
        total += amp
        amp *= 0.5
    return out / total


def ramp(t):
    stops = [(0.0, (22, 17, 16)), (0.16, (46, 14, 10)), (0.32, (128, 18, 6)), (0.52, (226, 62, 8)), (0.72, (255, 126, 14)),
             (0.88, (255, 186, 48)), (1.0, (255, 234, 150))]
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        m = (t >= a) & (t <= b)
        f = ((t - a) / (b - a))[..., None]
        out = np.where(m[..., None], np.array(ca) * (1 - f) + np.array(cb) * f, out)
    return out


def glow_of(t):
    return np.clip((t - 0.20) / 0.62, 0, 1) ** 1.25


colour, glow = np.zeros((N, N, 3)), np.zeros((N, N))

# ---- rock
w, h = N, 512
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
bx = X + (fbm(w, h, 8, 4, 1, 4, X, Y) - 0.5) * 60
by = Y + (fbm(w, h, 8, 4, 9, 4, X, Y) - 0.5) * 60
big = fbm(w, h, 10, 5, 20, 5, bx, by)
fine = fbm(w, h, 64, 32, 30, 4, bx, by)
pits = np.clip((fbm(w, h, 48, 24, 40, 3, X, Y) - 0.62) * 9, 0, 1)
high = big * 0.6 + fine * 0.4
lit = np.clip((np.roll(high, 2, 0) - np.roll(high, -2, 0)) * -16, -1, 1)     # light from above on the bumps
tone = 38 + 30 * (big - 0.5) + 30 * (fine - 0.5) + 15 * lit
tone *= 1 - 0.6 * pits
rock = np.stack([tone * 1.10, tone * 0.98, tone * 0.95], -1)
vein = fbm(w, h, 6, 3, 60, 5, bx, by, ridged=True)
where = np.clip((fbm(w, h, 4, 2, 70, 3, X, Y) - 0.53) * 9, 0, 1)
hot = np.clip((vein - 0.835) * 15, 0, 1) * where * 0.72
k = np.clip(hot * 2.4, 0, 1)[..., None]
colour[:h] = np.clip(rock, 6, 110) * (1 - k) + ramp(hot + 0.12) * k
glow[:h] = glow_of(hot) * np.clip(hot * 3, 0, 1)

# ---- melt: noise bent by noise bent by noise, stretched the way it runs (down)
y0, y1 = 528, 944
w, h = N, y1 - y0
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
qx = fbm(w, h, 7, 2, 101, 4, X, Y) - 0.5
qy = fbm(w, h, 7, 2, 111, 4, X, Y) - 0.5
rx = fbm(w, h, 10, 3, 121, 4, X + 190 * qx, Y + 190 * qy) - 0.5
ry = fbm(w, h, 10, 3, 131, 4, X + 190 * qy + 77, Y + 190 * qx) - 0.5
flow = fbm(w, h, 12, 3, 141, 5, X + 150 * rx, Y + 260 * ry)
rope = fbm(w, h, 20, 5, 151, 4, X + 170 * rx, Y + 250 * ry, ridged=True)
heat = 0.42 + 0.95 * (flow - 0.5) + 0.75 * (rope - 0.62)
skin = np.clip((fbm(w, h, 9, 3, 161, 4, X + 120 * qx, Y + 200 * qy) - 0.56) * 6, 0, 1)   # where it has begun to cool
heat = np.clip(heat - 0.26 * skin, 0.13, 0.9)
colour[y0:y1], glow[y0:y1] = ramp(heat), glow_of(heat)
colour[y0 - 8:y0], glow[y0 - 8:y0] = colour[y0], glow[y0]
colour[y1:y1 + 8], glow[y1:y1 + 8] = colour[y1 - 1], glow[y1 - 1]

# ---- heat strip and spots
t = np.broadcast_to(np.linspace(0, 1, N), (N, N))
colour[954:1000], glow[954:1000] = ramp(t)[954:1000], glow_of(t)[954:1000]
SPOTS = [((58, 54, 55), 0), ((104, 98, 97), 0), ((200, 60, 14), 0.5), ((8, 8, 9), 0), ((26, 22, 20), 0), ((255, 118, 22), 0.8),
         ((120, 22, 8), 0.2), ((38, 33, 31), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "lava_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "lava_glow.png"))
print("saved", OUT)
