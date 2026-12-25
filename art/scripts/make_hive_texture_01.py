"""
The GOLDEN HIVE SET's pictures (References/Golden Hive Set Design.md): MATERIALS only, the shapes are built in 3D.
Rows (of 1024), every band repeats across:
    0-120     CELL     the bottom of an empty cell: dark honey-brown
    128-248   FLOOR    smooth pale wax: what the comb stands on, and the straps and edges
    256-376   LINEN    cream linen, the keeper's coat
    384-504   RIBBON   meadow green cloth, its lining and ribbon
    512-760   WAX      pale golden beeswax: soft, a little pitted, rubbed bright along its top
    768-944   HONEY    amber, lit from inside, small bubbles
    950-1000  LIGHT    left dark, right full honey
    1004-1024 SPOTS    eight flat colours, 128 wide
Run: python art/scripts/make_hive_texture_01.py  ->  art/ui/hive/hive_colour.png, hive_glow.png, hive_rough.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "hive")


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


# ---- cell floor
X, Y = grid(120)
cloud = fbm(N, 120, 24, 4, 1, 4, X, Y)
lay(0, mix((58, 26, 6), (122, 62, 14), cloud))

# ---- smooth wax (stretched down a whole piece: the clouds are drawn wide and low here to come out round)
cloud = fbm(N, 120, 10, 12, 5, 3, X, Y)
fine = fbm(N, 120, 40, 40, 9, 2, X, Y)
lay(128, mix((206, 142, 52), (244, 200, 108), 0.7 * cloud + 0.3 * fine))

# ---- linen: a plain weave with thicker threads here and there
X, Y = grid(120)
warp = 0.5 + 0.5 * np.sin(X / N * 200 * 2 * np.pi)
weft = 0.5 + 0.5 * np.sin(Y / 120 * 24 * 2 * np.pi)
slub = fbm(N, 120, 8, 40, 21, 2, X, Y) * 0.5 + fbm(N, 120, 128, 2, 23, 2, X, Y) * 0.5
soil = fbm(N, 120, 6, 2, 27, 3, X, Y)
lay(256, mix((196, 178, 140), (240, 228, 198), 0.22 * warp + 0.22 * weft + 0.55 * slub + 0.35 * (soil - 0.4)))

# ---- ribbon: green, a fine twill
twill = 0.5 + 0.5 * np.sin((X / N * 140 + Y / 120 * 16) * 2 * np.pi)
nap = fbm(N, 120, 60, 8, 41, 3, X, Y)
lay(384, mix((48, 92, 44), (98, 148, 70), 0.35 * twill + 0.65 * nap))

# ---- wax (across the band = over a wall: darker where it meets the floor, rubbed bright on top)
X, Y = grid(248)
v = Y / 248
top = np.sin(np.pi * np.clip(v, 0, 1)) ** 0.8
pits = np.clip((fbm(N, 248, 100, 24, 51, 3, X, Y) - 0.62) * 5, 0, 1)
warm = fbm(N, 248, 14, 4, 57, 4, X, Y)
wax = mix((190, 122, 34), (250, 214, 126), 0.62 * top + 0.55 * (warm - 0.2))
lay(512, wax * (1 - 0.18 * pits[..., None]))

# ---- honey: amber, brighter where it is thick, bubbles with a light rim
X, Y = grid(176)
deep = fbm(N, 176, 16, 3, 71, 4, X, Y)
honey = mix((184, 78, 2), (248, 150, 22), 0.15 + 0.85 * deep)
rng = np.random.default_rng(3)
for i in range(150):
    cx, cy, r = rng.random() * N, 8 + rng.random() * 160, 1.5 + 4 * rng.random() ** 2
    dx = np.abs(X - cx)
    dx = np.minimum(dx, N - dx)
    d = np.sqrt(dx ** 2 + (Y - cy) ** 2)
    rim = np.exp(-((d - r) / 1.0) ** 2) * 0.55
    honey = honey * (1 - rim[..., None]) + rim[..., None] * np.array((255, 232, 150))
lay(768, honey)
glow[768:944] = 0.34 + 0.40 * deep

# ---- light strip and spots
t = np.linspace(0, 1, N)
strip = np.where(t[:, None] < 0.5, mix((70, 34, 8), (224, 126, 14), t * 2), mix((224, 126, 14), (255, 226, 130), t * 2 - 1))
colour[950:1000] = strip[None]
glow[950:1000] = (np.clip((t - 0.15) / 0.75, 0, 1) ** 1.2)[None]
# (lever, its lit edge, brass badge, holes, green leather, hot honey, cream, walnut)
SPOTS = [((132, 134, 140), 0), ((196, 198, 202), 0), ((196, 148, 60), 0), ((20, 12, 6), 0), ((56, 92, 48), 0),
         ((255, 190, 60), 0.85), ((240, 228, 198), 0), ((66, 40, 22), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "hive_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "hive_glow.png"))
# ---- what is glossy: honey wet, wax soft, cloth dull
rough = np.full((N, N), 0.85)
for y0, y1, r in ((0, 126, 0.5), (128, 254, 0.5), (256, 510, 0.95), (512, 766, 0.5), (768, 948, 0.1), (950, 1000, 0.4)):
    rough[y0:y1] = r
rough[1004:, 0:384] = 0.35
Image.fromarray((rough * 255).astype(np.uint8)).save(os.path.join(OUT, "hive_rough.png"))
print("saved", os.path.abspath(OUT))
