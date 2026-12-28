"""
The ROSE QUARTZ set's pictures (Brunhild, References/Brunhild Study.md): crystal grown over the body, built in 3D by
src/server/Economy/MuscleCrust.luau, so this is only its MATERIALS. Same rows as the Lava picture (of 1024):
    0-512     ROCK   the crystals' faces: clear rose, deep pink and milky white in wide zones, straight breaks, cloudy veils
    528-944   MELT   what lies under the crystals: deep rose, lighter in the splits (repeats across)
    960-992   HEAT   left deep rose, right pale pink light
    1004-1024 SPOTS  eight flat colours, 128 wide: steel, its lit edge, dark steel, black, black leather, rose, deep rose, grey
Run: python art/scripts/make_quartz_texture_01.py -> art/ui/brunhild/quartz_colour.png, _glow, _rough, _preview
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "brunhild")


def noise(w, h, cx, cy, seed, x, y):
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = x / w * cx, y / h * cy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[y0 % cy, x0 % cx], g[y0 % cy, (x0 + 1) % cx]
    c, d = g[(y0 + 1) % cy, x0 % cx], g[(y0 + 1) % cy, (x0 + 1) % cx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(w, h, cx, cy, seed, octaves, x, y):
    out, amp, total = 0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(w, h, cx * 2 ** o, cy * 2 ** o, seed + o, x, y)
        total += amp
        amp *= 0.5
    return out / total


def cells(w, h, cx, cy, seed, x, y):
    """Straight-edged cells, repeating both ways: tone, tilt across the cell, distance to the next cell."""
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
            tilt = np.where(closer, ex * (tx[jy, jx] - 0.5) + ey * (ty[jy, jx] - 0.5), tilt)
            best = np.where(closer, d, best)
    return t, tilt, second - best


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        m = (t >= a) & (t <= b)
        f = ((t - a) / (b - a))[..., None]
        out = np.where(m[..., None], np.array(ca) * (1 - f) + np.array(cb) * f, out)
    return out


ROSE = [(0.0, (196, 48, 112)), (0.22, (232, 96, 152)), (0.42, (246, 150, 190)), (0.60, (252, 206, 224)), (0.76, (255, 242, 247)), (1.0, (255, 250, 252))]
DEEP = [(0.0, (168, 40, 98)), (0.45, (214, 78, 138)), (0.75, (244, 140, 184)), (1.0, (255, 214, 232))]
colour, glow, rough = np.zeros((N, N, 3)), np.zeros((N, N)), np.full((N, N), 0.5)

# ---- the crystals' faces
w, h = N, 512
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
zone = fbm(w, h, 8, 3, 11, 2, X, Y)
zone = (zone - zone.min()) / (zone.max() - zone.min())
soft = fbm(w, h, 16, 8, 21, 2, X, Y)
soft = (soft - soft.min()) / (soft.max() - soft.min())
streak = np.clip(1 - np.abs(fbm(w, h, 6, 4, 61, 2, X, Y) - 0.5) / 0.012, 0, 1)
veil = np.clip((fbm(w, h, 9, 5, 31, 5, X, Y) - 0.50) * 4, 0, 1)
# (no drawn lines: every flat side of a crystal reads its own spot of this, the edges come from the shape)
# (the left half milky white and pale rose, the right half clear pink to deep rose: MuscleCrust `pale` picks a side for each crystal)
milky = np.clip((0.5 - np.abs(X / w - 0.25) * 2) / 0.06, 0, 1)
spread = 0.62 * zone + 0.50 * soft
tone = milky * (0.44 + 0.42 * spread) + (1 - milky) * (0.02 + 0.66 * spread) + 0.06 * veil + 0.06 * streak
colour[:h] = ramp(tone, ROSE)
glow[:h] = 0.04 + 0.05 * streak
rough[:h] = 0.16 + 0.22 * veil

# ---- under the crystals
y0, y1 = 528, 944
w, h = N, y1 - y0
X, Y = np.meshgrid(np.arange(w, dtype=float), np.arange(h, dtype=float))
t1, tilt1, gap1 = cells(w, h, 24, 10, 121, X, Y)
cloud = fbm(w, h, 7, 3, 141, 4, X, Y)
near = np.clip(1 - gap1 / 0.16, 0, 1) * np.clip((cloud - 0.38) * 5, 0, 1)
colour[y0:y1] = ramp(0.42 + 0.24 * (t1 - 0.5) + 0.40 * tilt1 + 0.66 * near ** 1.2, DEEP)
glow[y0:y1] = 0.75 * near ** 1.3
rough[y0:y1] = 0.34
for a in (colour, glow, rough):
    a[y0 - 8:y0], a[y1:y1 + 8] = a[y0], a[y1 - 1]

# (richer and darker: the gym floor's light is twice the entrance's, and the milky crystals went plain white there, Studio 2026-12-25)
grey = colour.mean(-1, keepdims=True)
colour = np.clip(grey + (np.clip(colour, 0, 255) - grey) * 1.5, 0, 255) * 0.78

# ---- foot strip and spots
t = np.broadcast_to(np.linspace(0, 1, N), (N, N))
colour[954:1000], glow[954:1000], rough[954:1000] = ramp(t, DEEP)[954:1000], (0.8 * t ** 1.5)[954:1000], 0.3
SPOTS = [((92, 94, 97), 0, 0.35), ((150, 153, 156), 0, 0.3), ((60, 62, 64), 0, 0.4), ((8, 8, 9), 0, 0.6), ((22, 22, 23), 0, 0.6),
         ((240, 118, 168), 0.3, 0.3), ((168, 52, 104), 0.12, 0.35), ((36, 37, 38), 0, 0.6)]
for i, (rgb, g, r) in enumerate(SPOTS):
    s = (slice(1004, None), slice(i * 128, (i + 1) * 128))
    colour[s], glow[s], rough[s] = rgb, g, r

for name, a, b in (("faces", 0, 512), ("under", y0, y1)):
    edge = np.abs(colour[a:b, 0] - colour[a:b, -1]).mean()
    step = np.abs(colour[a:b, 1:] - colour[a:b, :-1]).mean()
    print(f"{name}: edge step {edge:.2f}, ordinary step {step:.2f}")
os.makedirs(OUT, exist_ok=True)
c = np.clip(colour, 0, 255).astype(np.uint8)
g, r = ((np.clip(a, 0, 1) * 255).astype(np.uint8) for a in (glow, rough))
Image.fromarray(c).save(os.path.join(OUT, "quartz_colour.png"))
Image.fromarray(g).save(os.path.join(OUT, "quartz_glow.png"))
Image.fromarray(r).save(os.path.join(OUT, "quartz_rough.png"))
Image.fromarray(np.concatenate([c, np.repeat(g[..., None], 3, 2)], 1)).resize((1400, 700), Image.LANCZOS).save(os.path.join(OUT, "quartz_preview.png"))
