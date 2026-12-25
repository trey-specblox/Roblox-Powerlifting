"""
Ryo Tachi (Ichigo)'s set, his final form: its picture, glow mask and roughness (References/Ryo Tachi (Ichigo) Study.md, second study).
MATERIALS only, the shapes are built in 3D. Rows (of 1024), every band repeats across:
    0-248     WRAP     slate bandage strips crossing each other, thin dark lines between them
    256-504   AURA     black smoke, ink-like streaks
    512-760   TONGUE   one lick of aura, across: a cold violet light along both edges, black in the middle
    768-944   STRIP    one bandage strip, across: lit in the middle, dark at its edges
    950-1000  EMBER    left black, right violet
    1004-1024 SPOTS    eight flat colours, 128 wide
Run: python art/scripts/make_ryo_texture_01.py  ->  art/ui/ryo/ryo_colour.png, ryo_glow.png, ryo_rough.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "ryo")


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


def fbm(w, h, cx, cy, seed, octaves, x, y):
    out, amp, total = 0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(w, h, cx * 2 ** o, cy * 2 ** o, seed + o, x, y)
        total += amp
        amp *= 0.5
    return out / total


def grid(h):
    return np.meshgrid(np.arange(N, dtype=float), np.arange(h, dtype=float))


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.array(a, float) * (1 - t) + np.array(b, float) * t


colour, glow = np.zeros((N, N, 3)), np.zeros((N, N))


def lay(y0, band):
    """Puts a band in, with its edge rows repeated a little so no neighbour bleeds in."""
    h = band.shape[0]
    colour[y0:y0 + h] = band
    end = min(N, y0 + h + 6)
    colour[y0 + h:end] = band[-1]


# ---- wrap: strips laid over each other at odd angles; each has a dark line on its lower edge and light just above it
X, Y = grid(248)
weave = 0.5 + 0.5 * np.sin((X / N * 210 + Y / 248 * 30) * 2 * np.pi)
base = fbm(N, 248, 12, 5, 1, 4, X, Y)
lift = 0.42 + 0.50 * (base - 0.5) + 0.08 * weave
LINES = [(0.10, 1, 0.05, 3, 0.4), (0.46, -1, 0.06, 2, 2.1), (0.78, 1, 0.04, 4, 4.0), (0.30, -2, 0.05, 1, 1.0), (0.92, 2, 0.05, 2, 5.2)]
dark = np.zeros((248, N))
for y0, slope, sway, waves, phase in LINES:
    path = y0 + slope * X / N + sway * np.sin(X / N * waves * 2 * np.pi + phase)
    d = ((Y / 248 - path + 0.5) % 1.0 - 0.5) * 248             # pixels below the line
    dark = np.maximum(dark, np.clip(1 - np.abs(d) / 3.0, 0, 1) ** 0.8)
    lift += 0.20 * np.exp(-((d + 7) / 6.0) ** 2) - 0.26 * np.where(d > 0, np.exp(-d / 13.0), 0)
wrap = mix((58, 70, 82), (150, 166, 178), lift)
lay(0, wrap * (1 - 0.86 * dark[..., None]))

# ---- aura: black, with slow streaks a breath lighter and colder
X, Y = grid(248)
ink = fbm(N, 248, 26, 3, 21, 4, X + 60 * (fbm(N, 248, 6, 4, 22, 3, X, Y) - 0.5), Y)
lay(256, mix((5, 5, 8), (24, 23, 34), (ink - 0.35) * 2.2))

# ---- tongue: across its width
X, Y = grid(248)
v = Y / 248
rim = np.clip(1 - np.minimum(v, 1 - v) / 0.13, 0, 1) ** 1.6 * (0.65 + 0.35 * noise(N, 248, 24, 1, 31, X, Y * 0))
streak = fbm(N, 248, 5, 22, 33, 3, X, Y)
tongue = mix((4, 4, 7), (20, 19, 30), (streak - 0.35) * 2)
tongue = tongue * (1 - rim[..., None]) + np.array((62, 48, 150)) * rim[..., None]
lay(512, tongue)
glow[512:760] = rim * 0.85

# ---- strip
X, Y = grid(176)
v = Y / 176
lit = np.clip(np.minimum(v, 1 - v) / 0.10, 0, 1)
strip_ = mix((64, 76, 88), (158, 173, 184), 0.45 + 0.5 * (fbm(N, 176, 26, 5, 51, 3, X, Y) - 0.5) + 0.10 * np.sin(X / N * 200 * 2 * np.pi) * 0.5)
lay(768, strip_ * (0.16 + 0.84 * lit[..., None] ** 0.7))

# ---- ember strip and spots
t = np.linspace(0, 1, N)
strip = np.where(t[:, None] < 0.5, mix((6, 6, 10), (50, 40, 130), t * 2), mix((50, 40, 130), (170, 150, 255), t * 2 - 1))
colour[950:1000] = strip[None]
glow[950:1000] = (np.clip((t - 0.15) / 0.75, 0, 1) ** 1.2)[None]
# (lever, its lit edge, badge, holes, black, violet, slate, dark slate)
SPOTS = [((52, 54, 62), 0), ((132, 138, 150), 0), ((20, 20, 28), 0), ((6, 6, 9), 0), ((10, 10, 14), 0),
         ((110, 90, 255), 0.85), ((120, 136, 148), 0), ((44, 54, 64), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "ryo_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "ryo_glow.png"))
rough = np.full((N, N), 0.95)
rough[1004:, 0:384] = 0.35
Image.fromarray((rough * 255).astype(np.uint8)).save(os.path.join(OUT, "ryo_rough.png"))
# ---- four black wisps for the live smoke (a 2 x 2 sheet, white: the game tints them)
M = 256
sheet = np.zeros((2 * M, 2 * M))
for k in range(4):
    X, Y = np.meshgrid(np.arange(M, dtype=float), np.arange(M, dtype=float))
    t = 1 - Y / M                                            # 0 at the root, 1 at the tip
    bend = 0.5 + 0.10 * np.sin(t * (4.2 + k) + k * 1.7) * t + 0.05 * (fbm(M, M, 3, 6, 90 + k, 3, X, Y) - 0.5)
    wide = 0.20 * np.clip(np.sin(np.pi * np.clip(t * 0.92 + 0.05, 0, 1) ** 0.75), 0, 1) ** 1.2
    edge = 0.10 * (fbm(M, M, 9, 7, 60 + k, 4, X, Y) - 0.5)
    body = np.clip((wide + edge - np.abs(X / M - bend)) / 0.045, 0, 1)
    holes = np.clip((fbm(M, M, 7, 5, 70 + k, 4, X, Y) - 0.30) * 6, 0, 1)
    sheet[(k // 2) * M:(k // 2 + 1) * M, (k % 2) * M:(k % 2 + 1) * M] = body * holes * np.clip(np.minimum(t, 1 - t) / 0.06, 0, 1)
rgba = np.full((2 * M, 2 * M, 4), 255, np.uint8)
rgba[..., 3] = (sheet * 255).astype(np.uint8)
Image.fromarray(rgba, "RGBA").save(os.path.join(OUT, "ryo_wisps.png"))
print("saved", os.path.abspath(OUT))
