"""
The FULL VOLUME SET's picture and glow mask (References/Full Volume Set Design.md): MATERIALS only, the shapes are built in 3D.
Rows (of 1024), every band repeats across:
    0-248     SHELL    magenta drum lacquer, a soft long shine; hot light at both edges, where the hoops stand
    256-376   SKIN     cream drumhead, scuffed by sticks
    384-504   WOOL     plum coat cloth
    512-760   BRASS    hammered brass
    768-944   CORD     white drum cord, two strands laid on a slant
    950-1000  SOUND    left dark, right full magenta (the light under a hoop)
    1004-1024 SPOTS    eight flat colours, 128 wide
Run: python art/scripts/make_drum_texture_01.py  ->  art/ui/drum/drum_colour.png, drum_glow.png
"""
import os
import numpy as np
from PIL import Image

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "drum")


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


# ---- shell: lacquer. Long level shines, fine flake, darker toward the hoops, then the light under them
X, Y = grid(248)
v = Y / 248
sway = (fbm(N, 248, 5, 2, 1, 3, X, Y) - 0.5) * 0.10
shine = np.exp(-(((v + sway) - 0.34) / 0.085) ** 2) + 0.45 * np.exp(-(((v + sway) - 0.66) / 0.05) ** 2)
flake = np.random.default_rng(5).random((248, N)) ** 14
cloud = fbm(N, 248, 9, 3, 11, 4, X, Y)
shell = mix((126, 14, 78), (186, 28, 116), 0.75 * cloud + 0.2)
edge = np.clip(1 - np.minimum(v, 1 - v) / 0.20, 0, 1)
shell = shell * (1 - 0.55 * edge[..., None] ** 1.5) + shine[..., None] * np.array((52, 40, 48)) + flake[..., None] * np.array((60, 40, 52))
under = np.clip(1 - np.abs(np.minimum(v, 1 - v) - 0.055) / 0.055, 0, 1) ** 1.3
shell = shell * (1 - under[..., None]) + under[..., None] * np.array((255, 96, 190))
lay(0, shell)
glow[0:248] = under * 0.9

# ---- drumskin: warm cream, faint mottling, grey stick scuffs
X, Y = grid(120)
mottle = fbm(N, 120, 10, 2, 21, 4, X, Y)
scuff = np.clip((fbm(N, 120, 110, 16, 31, 3, X, Y) - 0.66) * 4, 0, 1)
lay(256, mix((206, 188, 152), (236, 222, 190), mottle) * (1 - 0.13 * scuff[..., None]))

# ---- wool: plum, a fine twill
X, Y = grid(120)
twill = 0.5 + 0.5 * np.sin((X / N * 128 + Y / 120 * 16) * 2 * np.pi)
nap = fbm(N, 120, 60, 8, 41, 3, X, Y)
lay(384, mix((50, 20, 58), (84, 38, 92), 0.35 * twill + 0.65 * nap))

# ---- brass: beaten all over with a round hammer
X, Y = grid(248)
rng = np.random.default_rng(7)
near = np.full((248, N), 9e9)
tone = np.zeros((248, N))
for i in range(420):
    cx, cy, k = rng.random() * N, rng.random() * 248, rng.random()
    dx = np.abs(X - cx)
    dx = np.minimum(dx, N - dx)
    dy = np.abs(Y - cy)
    dy = np.minimum(dy, 248 - dy)
    d = dx ** 2 + dy ** 2
    closer = d < near
    near = np.where(closer, d, near)
    tone = np.where(closer, k, tone)
dish = np.clip(np.sqrt(near) / 17, 0, 1)
wear = fbm(N, 248, 12, 4, 51, 4, X, Y)
# (across the band = round a hoop's section: dark where it sits in the shell, one hard bright line on its shoulder)
v = Y / 248
round_ = np.sin(np.pi * np.clip(v, 0, 1)) ** 0.6
line = np.exp(-((v - 0.40 + (tone - 0.5) * 0.03) / 0.045) ** 2) + 0.35 * np.exp(-((v - 0.66) / 0.06) ** 2)
brass = mix((92, 54, 14), (214, 158, 58), 0.72 * round_ + 0.10 * (1 - dish) + 0.10 * tone + 0.25 * (wear - 0.45))
lay(512, brass + np.clip(line, 0, 1)[..., None] * np.array((44, 70, 96)))

# ---- cord: two white strands on a slant
X, Y = grid(176)
twist = (X / N * 40 + Y / 176 * 2) % 1.0
strand = np.sin(twist * np.pi) ** 0.7
fibre = fbm(N, 176, 128, 10, 61, 3, X, Y)
lay(768, mix((150, 140, 132), (246, 242, 234), 0.8 * strand + 0.3 * (fibre - 0.35)))

# ---- sound strip and spots
t = np.linspace(0, 1, N)
strip = np.where(t[:, None] < 0.5, mix((34, 10, 28), (206, 30, 130), t * 2), mix((206, 30, 130), (255, 170, 222), t * 2 - 1))
colour[950:1000] = strip[None]
glow[950:1000] = (np.clip((t - 0.15) / 0.75, 0, 1) ** 1.2)[None]
# (lever, its lit edge, brass badge, holes, plum leather, hot magenta, cream, black grip)
SPOTS = [((132, 134, 140), 0), ((196, 198, 202), 0), ((190, 144, 66), 0), ((14, 12, 15), 0), ((62, 26, 60), 0),
         ((255, 110, 200), 0.85), ((232, 218, 186), 0), ((26, 24, 28), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g

os.makedirs(OUT, exist_ok=True)
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "drum_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "drum_glow.png"))
# ---- what is metal and what is glossy (a hoop shines, a cord does not)
metal, rough = np.zeros((N, N)), np.full((N, N), 0.85)
for y0, y1, m, r in ((0, 254, 0.0, 0.28), (256, 382, 0.0, 0.7), (384, 510, 0.0, 0.95), (512, 766, 0.7, 0.32), (768, 948, 0.0, 0.9), (950, 1000, 0.0, 0.5)):
    metal[y0:y1], rough[y0:y1] = m, r
metal[1004:, 0:384], rough[1004:, 0:384] = 0.7, 0.35
Image.fromarray((metal * 255).astype(np.uint8)).save(os.path.join(OUT, "drum_metal.png"))
Image.fromarray((rough * 255).astype(np.uint8)).save(os.path.join(OUT, "drum_rough.png"))
print("saved", os.path.abspath(OUT))
