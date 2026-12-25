"""
The SKYFIRE set's pictures (Sun Wukong; the user, 2026-12-25: "Yes, build this" to art/ui/wukong/wukong_concept_02.png): his
power-up worn as gear. MATERIALS only, the shapes are built by src/server/Economy/MuscleLaps.luau. Rows (of 1024):
    0-248     ENERGY  from the garment's edge inward: crimson, gold, white-hot, in tongues that stand on the edge
    950-1000  HEAT    left crimson, right white
    1004-1024 SPOTS   eight flat colours, 128 wide: steel, its lit edge, soot, black, leather, crimson thread, gold, lining
skyfire_flame.png  four tall sharp tongues, 2 x 2, white, tinted in the game (client World/GearGlow)
skyfire_bolt.png   four jagged sparks, 2 x 2, a white-hot line in a jade halo (its own colours)
Run: python art/scripts/make_skyfire_texture_01.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "wukong")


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


def ramp(t):
    # (gold kept deep: the game's light lifts it toward lemon yellow; hardly any orange, that is Haruki's)
    stops = [(0.0, (150, 0, 18)), (0.16, (214, 16, 18)), (0.30, (244, 96, 4)), (0.46, (255, 156, 8)), (0.66, (255, 196, 62)),
             (0.84, (255, 232, 160)), (1.0, (255, 250, 236))]
    t = np.clip(t, 0, 1)
    out = np.zeros(t.shape + (3,))
    for (a, ca), (b, cb) in zip(stops, stops[1:]):
        m = (t >= a) & (t <= b)
        f = ((t - a) / (b - a))[..., None]
        out = np.where(m[..., None], np.array(ca) * (1 - f) + np.array(cb) * f, out)
    return out


colour, glow = np.zeros((N, N, 3)), np.zeros((N, N))
H = 248
X, Y = np.meshgrid(np.arange(N, dtype=float), np.arange(H, dtype=float))
v = Y / H
sway = (fbm(N, H, 9, 3, 11, 3, X, Y) - 0.5) * 70 * v
tongue = fbm(N, H, 26, 1, 21, 3, X + sway, Y * 0.35)                # tall streaks standing on the edge
thin = fbm(N, H, 70, 2, 31, 2, X + sway * 1.4, Y * 0.5)
t = 0.06 + 0.98 * v ** 0.72 + 1.15 * (tongue - 0.5) * np.clip(v * 3, 0, 1) + 0.42 * (thin - 0.5) * np.clip(v * 2, 0, 1)
t = np.clip(t, 0, 1)
colour[:H], glow[:H] = ramp(t), 0.20 + 0.75 * t ** 1.5
colour[H:H + 6], glow[H:H + 6] = colour[H - 1], glow[H - 1]
s = np.broadcast_to(np.linspace(0, 1, N), (N, N))
colour[950:1000], glow[950:1000] = ramp(s)[950:1000], s[950:1000]
SPOTS = [((92, 94, 97), 0), ((150, 153, 156), 0), ((60, 62, 64), 0), ((8, 8, 9), 0), ((22, 22, 23), 0), ((176, 18, 24), 0.1),
         ((255, 176, 40), 0.3), ((36, 37, 38), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g
edge = np.abs(colour[:H, 0] - colour[:H, -1]).mean()
step = np.abs(colour[:H, 1:] - colour[:H, :-1]).mean()
print(f"energy: edge step {edge:.2f}, ordinary step {step:.2f}")
c, g = np.clip(colour, 0, 255).astype(np.uint8), (np.clip(glow, 0, 1) * 255).astype(np.uint8)
Image.fromarray(c).save(os.path.join(OUT, "skyfire_colour.png"))
Image.fromarray(g).save(os.path.join(OUT, "skyfire_glow.png"))

# ---- the flame: tall, straight, sharp; a bundle of blades that lean together, never a curl (Haruki's curl)
M = 256
YY, XX = np.mgrid[0:M, 0:M] / (M - 1.0)
flame = np.zeros((2 * M, 2 * M))
for i in range(4):
    rng = np.random.default_rng(60 + i)
    up = np.clip((0.95 - YY) / 0.90, 0, 1)
    a = np.zeros((M, M))
    for k, side in enumerate((0, -0.10, 0.11, -0.20, 0.20)):
        tall = (1.0, rng.uniform(0.66, 0.86), rng.uniform(0.60, 0.84), rng.uniform(0.34, 0.52), rng.uniform(0.34, 0.52))[k]
        u = np.clip(up / tall, 0, 1)
        lean = side * (1 - 0.30 * u) + rng.uniform(-0.03, 0.03) * u + 0.05 * (1 if i % 2 else -1) * u ** 2
        wide = (0.105 if k == 0 else 0.070) * (1 - u) ** 0.85 * (0.55 + 0.45 * np.clip(u / 0.2, 0, 1)) + 1e-4
        d = np.abs(XX - 0.5 - lean) / wide
        a = np.maximum(a, np.clip(1.6 - 1.5 * d, 0, 1) * (u < 1) * (up > 0) * np.clip((up - 0.04 * k) / 0.42, 0, 1) ** 1.5)
    r, q = divmod(i, 2)
    flame[r * M:(r + 1) * M, q * M:(q + 1) * M] = a

# ---- the sparks: one jagged line with two short branches, a soft halo
bolt = np.zeros((2 * M, 2 * M))
core = np.zeros((2 * M, 2 * M))
for i in range(4):
    rng = np.random.default_rng(90 + i)
    S = 3
    im = Image.new("L", (M * S, M * S), 0)
    d = ImageDraw.Draw(im)
    pts = [(0.5 + (rng.uniform(-0.17, 0.17) if 0 < k < 7 else rng.uniform(-0.05, 0.05)), 0.10 + 0.80 * k / 7) for k in range(8)]
    d.line([(x * M * S, y * M * S) for x, y in pts], fill=255, width=9 * S // 2, joint="curve")
    for k in (int(rng.integers(1, 4)), int(rng.integers(4, 7))):
        x, y = pts[k]
        way = rng.choice((-1, 1))
        b = [(x, y), (x + way * 0.10, y + 0.05), (x + way * 0.14, y + 0.14), (x + way * 0.24, y + 0.17)]
        d.line([(p * M * S, q2 * M * S) for p, q2 in b], fill=230, width=6 * S // 2, joint="curve")
    line = np.asarray(im.resize((M, M), Image.LANCZOS), float) / 255
    halo = np.asarray(im.filter(ImageFilter.GaussianBlur(5 * S)).resize((M, M), Image.LANCZOS), float) / 255
    r, q = divmod(i, 2)
    bolt[r * M:(r + 1) * M, q * M:(q + 1) * M] = np.clip(line + 2.6 * halo, 0, 1)
    core[r * M:(r + 1) * M, q * M:(q + 1) * M] = line

views = [Image.fromarray(c).resize((512, 512), Image.LANCZOS)]
for name, a, tint in (("flame", flame, (255, 190, 60)), ("bolt", bolt, (70, 255, 170))):
    rgba = np.full((2 * M, 2 * M, 4), 255, np.uint8)
    if name == "bolt":
        rgba[..., :3] = np.array((0, 196, 116)) * (1 - core[..., None]) + np.array((222, 255, 238)) * core[..., None]
    rgba[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
    Image.fromarray(rgba).save(os.path.join(OUT, f"skyfire_{name}.png"))
    if name != "bolt":
        rgba[..., :3] = tint
    bg = Image.new("RGBA", (2 * M, 2 * M), (40, 40, 60, 255))
    bg.alpha_composite(Image.fromarray(rgba))
    views.append(bg.convert("RGB"))
sheet = Image.new("RGB", (512 * 3, 512))
for i, im in enumerate(views):
    sheet.paste(im, (i * 512, 0))
sheet.save(os.path.join(OUT, "skyfire_preview.png"))
