"""
The MOUNTAIN STONE set's picture and glow mask (References/Sun Wukong Study.md): living rock grown over the body, built in 3D
by src/server/Economy/MuscleCrust.luau, so this is only its MATERIALS. Same rows as the Lava picture (of 1024), other stuff:
    0-512     ROCK   pale mountain stone: broken faces, dark breaks, faint moss, no glowing veins
    528-944   MELT   what lies under the slabs: darker stone split small, jade burning in the splits (repeats across)
    960-992   HEAT   left cold stone, right bright jade: the slabs' feet
    1004-1024 SPOTS  eight flat colours, 128 wide: steel, its lit edge, soot, black
Run: python art/scripts/make_wukong_texture_01.py  ->  art/ui/wukong/wukong_colour.png, wukong_glow.png, wukong_texture_preview.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "wukong")


def noise(w, h, cx, cy, seed, x, y):
    """Smooth value noise read at x, y (pixels); repeats across w and down h."""
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = x / w * cx, y / h * cy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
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
    stops = [(0.0, (92, 96, 92)), (0.18, (30, 48, 42)), (0.38, (8, 74, 56)), (0.60, (14, 138, 98)), (0.82, (62, 206, 146)),
             (1.0, (176, 246, 206))]
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        m = (t >= a) & (t <= b)
        f = ((t - a) / (b - a))[..., None]
        out = np.where(m[..., None], np.array(ca) * (1 - f) + np.array(cb) * f, out)
    return out


def glow_of(t):
    return np.clip((t - 0.34) / 0.6, 0, 1) ** 1.3


colour, glow = np.zeros((N, N, 3)), np.zeros((N, N))

# ---- rock: broken faces (cells of different height and tilt), grainy, a few dark breaks between them. No long grain: the first
#      version had lying layers and read as weathered wood.
def faces(w, h, cx, cy, seed, x, y):
    """Broken-stone cells, repeating both ways: each spot's cell tone, its tilt across the cell, how near the next cell is."""
    r = np.random.default_rng(seed)
    ox, oy, tone, tx, ty = (r.random((cy, cx)) for _ in range(5))
    gx, gy = x / w * cx, y / h * cy
    ix, iy = np.floor(gx).astype(int), np.floor(gy).astype(int)
    best, second = np.full(x.shape, 9.0), np.full(x.shape, 9.0)
    t, tilt = np.zeros(x.shape), np.zeros(x.shape)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            jx, jy = (ix + dx) % cx, (iy + dy) % cy
            ex, ey = gx - (ix + dx + ox[jy, jx]), gy - (iy + dy + oy[jy, jx])
            d = np.hypot(ex, ey)
            closer = d < best
            second = np.where(closer, best, np.minimum(second, d))
            t = np.where(closer, tone[jy, jx], t)
            tilt = np.where(closer, ex * (tx[jy, jx] - 0.5) + ey * (ty[jy, jx] - 0.2), tilt)
            best = np.where(closer, d, best)
    return t, tilt, second - best


w, h = N, 512
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
bx = X + (fbm(w, h, 10, 5, 1, 4, X, Y) - 0.5) * 70
by = Y + (fbm(w, h, 10, 5, 9, 4, X, Y) - 0.5) * 70
t1, tilt1, gap1 = faces(w, h, 10, 5, 21, bx, by)
t2, tilt2, _ = faces(w, h, 26, 13, 22, bx, by)
big = fbm(w, h, 6, 3, 30, 4, X, Y)
fine = fbm(w, h, 96, 48, 40, 3, X, Y)
lit = np.clip((np.roll(fine, 1, 0) - np.roll(fine, -1, 0)) * -7, -1, 1)
tone = 140 + 44 * (t1 - 0.5) - 44 * tilt1 + 20 * (t2 - 0.5) - 26 * tilt2 + 34 * (big - 0.5) + 34 * (fine - 0.5) + 9 * lit
tone *= 1 - 0.45 * np.clip(1 - gap1 / 0.07, 0, 1)
rock = np.stack([tone * 1.00, tone * 0.99, tone * 0.95], -1)
moss = np.clip((fbm(w, h, 5, 3, 70, 5, X, Y) - 0.57) * 7, 0, 1)[..., None] * 0.45
colour[:h] = np.clip(rock * (1 - moss) + np.stack([tone * 0.60, tone * 0.78, tone * 0.65], -1) * moss, 30, 205)

# ---- under the slabs: the same stone, darker and deeper, split small, jade burning in every split. (It was smooth dark jade:
#      at the bottom of a squat the knees and the seat stretch the slabs apart and turned into plain green balls.)
y0, y1 = 528, 944
w, h = N, y1 - y0
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
bx = X + (fbm(w, h, 12, 5, 101, 4, X, Y) - 0.5) * 46
by = Y + (fbm(w, h, 12, 5, 109, 4, X, Y) - 0.5) * 46
t1, tilt1, gap1 = faces(w, h, 22, 9, 121, bx, by)
fine = fbm(w, h, 96, 40, 140, 3, X, Y)
cloud = fbm(w, h, 7, 3, 141, 4, X, Y)
tone = 74 + 30 * (t1 - 0.5) - 40 * tilt1 + 30 * (fine - 0.5) + 14 * (cloud - 0.5)
deep = np.stack([tone * 0.80, tone * 1.02, tone * 0.93], -1)
wide = 0.11 + 0.16 * np.clip((cloud - 0.40) * 3, 0, 1) # (how wide a split burns, here more, there less)
near = np.clip(1 - gap1 / wide, 0, 1)
# (not every split burns, or it reads as scales: in places they are only dark breaks)
burn = np.clip((fbm(w, h, 11, 5, 171, 3, X, Y) - 0.44) * 7, 0, 1)
deep *= (1 - 0.55 * near * (1 - burn))[..., None]
near = near * burn
heat = 0.36 + 0.58 * near ** 1.2
mix = np.clip(near * 2.6, 0, 1)[..., None]
colour[y0:y1] = np.clip(deep, 18, 130) * (1 - mix) + ramp(heat) * mix
glow[y0:y1] = glow_of(heat) * mix[..., 0]
colour[y0 - 8:y0], glow[y0 - 8:y0] = colour[y0], glow[y0]
colour[y1:y1 + 8], glow[y1:y1 + 8] = colour[y1 - 1], glow[y1 - 1]

# ---- foot strip and spots
t = np.broadcast_to(np.linspace(0, 1, N), (N, N))
colour[954:1000], glow[954:1000] = ramp(t)[954:1000], glow_of(t)[954:1000]
SPOTS = [((92, 94, 97), 0), ((150, 153, 156), 0), ((60, 62, 64), 0), ((8, 8, 9), 0), ((22, 22, 23), 0), ((62, 206, 146), 0.6),
         ((8, 74, 56), 0.1), ((36, 37, 38), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

# (both materials have to repeat across without a seam: compare the edge step with an ordinary step)
for name, a, b in (("rock", 0, 512), ("seams", y0, y1)):
    edge = np.abs(colour[a:b, 0] - colour[a:b, -1]).mean()
    step = np.abs(colour[a:b, 1:] - colour[a:b, :-1]).mean()
    print(f"{name}: edge step {edge:.2f}, ordinary step {step:.2f}")

os.makedirs(OUT, exist_ok=True)
c = np.clip(colour, 0, 255).astype(np.uint8)
g = (np.clip(glow, 0, 1) * 255).astype(np.uint8)
Image.fromarray(c).save(os.path.join(OUT, "wukong_colour.png"))
Image.fromarray(g).save(os.path.join(OUT, "wukong_glow.png"))
side = np.concatenate([c, np.repeat(g[..., None], 3, 2)], 1)
Image.fromarray(side).resize((1200, 600), Image.LANCZOS).save(os.path.join(OUT, "wukong_texture_preview.png"))
print("saved", os.path.abspath(OUT))
