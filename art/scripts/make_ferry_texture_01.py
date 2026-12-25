"""
The LAST FERRY SET's picture and glow mask (References/Last Ferry Set Design.md): MATERIALS only, the shapes are built in 3D.
Rows (of 1024), every band repeats across:
    0-248     TIMBER   wet dark ferry planks, grain running across
    256-504   SAIL     cream sailcloth, a plain weave, damp toward the bottom
    512-760   OILCLOTH river green, waxed, soft creases running down
    768-944   ROPE     tarred rope, three strands laid on a slant
    960-992   LAMP     left dark, right full lantern amber (the light in the gaps)
    1004-1024 SPOTS    eight flat colours, 128 wide
Run: python art/scripts/make_ferry_texture_01.py  ->  art/ui/ferry/ferry_colour.png, ferry_glow.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "ferry")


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


# ---- timber: grain across, darker rings, a few pale worn streaks
X, Y = grid(248)
bend = (fbm(N, 248, 6, 3, 1, 3, X, Y) - 0.5) * 46
grain = fbm(N, 248, 5, 40, 11, 4, X, Y + bend)
rings = 0.5 + 0.5 * np.sin((Y + bend * 1.6) / 248 * 2 * np.pi * 11)
wear = np.clip((fbm(N, 248, 9, 14, 21, 4, X, Y + bend) - 0.60) * 5, 0, 1)
lay(0, mix((38, 29, 24), (92, 68, 50), 0.62 * grain + 0.28 * rings) * (1 - 0.35 * wear[..., None]) + 0.35 * wear[..., None] * np.array((134, 112, 88)))

# ---- sailcloth: over-and-under weave, uneven threads, damp low down
X, Y = grid(248)
warp, weft = np.sin(X / N * 2 * np.pi * 128), np.sin(Y / 248 * 2 * np.pi * 31)
weave = 0.5 + 0.25 * warp * np.sign(weft) + 0.25 * np.abs(weft)
slub = fbm(N, 248, 14, 90, 31, 2, X, Y)
stain = fbm(N, 248, 5, 3, 41, 4, X, Y)
sail = mix((122, 100, 66), (206, 184, 138), 0.45 * weave + 0.35 * slub + 0.25 * stain)
lay(256, sail * (1 - 0.16 * (Y / 248)[..., None] ** 2))

# ---- oilcloth: waxed green, quiet; dark where the fold above lies over it, a worn light line along its lower edge
X, Y = grid(248)
down = Y / 248
cloud = fbm(N, 248, 7, 2, 51, 3, X, Y)
crease = fbm(N, 248, 11, 1, 61, 2, X + (cloud - 0.5) * 30, Y)
thread = fbm(N, 248, 128, 62, 65, 2, X, Y)
shade = np.clip(1 - down / 0.30, 0, 1) ** 1.5
worn = np.clip(1 - np.abs(down - 0.90) / 0.09, 0, 1) * (0.6 + 0.4 * cloud)
oil = mix((26, 68, 62), (46, 102, 92), 0.45 * cloud + 0.35 * crease + 0.20 * thread)
oil = oil * (1 - 0.55 * shade[..., None]) + worn[..., None] * np.array((34, 44, 38))
lay(512, oil)

# ---- rope: three strands laid on a slant, fibres along each strand
X, Y = grid(176)
lay_at = (X / N * 48 + Y / 176 * 6) % 1.0
strand = np.sin(lay_at * np.pi)
fibre = fbm(N, 176, 96, 12, 71, 3, X + Y * 1.4, Y)
lay(768, mix((36, 27, 20), (138, 108, 72), 0.72 * strand ** 0.8 + 0.34 * (fibre - 0.4)))

# ---- lamp strip and spots
t = np.linspace(0, 1, N)
strip = np.where(t[:, None] < 0.5, mix((30, 22, 18), (206, 110, 24), t * 2), mix((206, 110, 24), (255, 216, 132), t * 2 - 1))
colour[950:1000] = strip[None]
glow[950:1000] = (np.clip((t - 0.15) / 0.75, 0, 1) ** 1.2)[None]
# (lever, its lit edge, brass badge, holes, brass nail, amber glass, cream, river glass)
SPOTS = [((126, 130, 134), 0), ((188, 192, 194), 0), ((176, 132, 62), 0), ((14, 14, 15), 0), ((158, 116, 52), 0),
         ((255, 186, 84), 0.85), ((226, 216, 192), 0), ((142, 196, 176), 0.25)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "ferry_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "ferry_glow.png"))
print("saved", os.path.abspath(OUT))
