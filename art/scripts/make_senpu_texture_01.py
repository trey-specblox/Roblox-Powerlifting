"""
Haruki Senpu (Naruto)'s set, GOLD GALE: its picture, glow mask and roughness, and the smoke puff's flipbook
(References/Haruki Senpu (Naruto) Study.md). MATERIALS only, the shapes are built in 3D. Rows (of 1024), all repeat across:
    0-248     CLOAK    light, from the garment's edge (burning orange) inward to gold
    256-504   NIGHT    tight black cloth, thin ribs
    512-760   TONGUE   one lick of gold flame, across: orange at both edges, pale gold in the middle
    768-944   RIBBON   one loose gold ribbon, across: orange edges, gold in the middle
    950-1000  EMBER    left orange, right pale gold
    1004-1024 SPOTS    eight flat colours, 128 wide
The puff (senpu_puff.png, 4 x 4 frames): a spiky star at once, holds, goes round and lobed, tears into strips.
Run: python art/scripts/make_senpu_texture_01.py
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "senpu")
os.makedirs(OUT, exist_ok=True)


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


def grid(h):
    return np.meshgrid(np.arange(N, dtype=float), np.arange(h, dtype=float))


def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


colour, glow = np.zeros((N, N, 3)), np.zeros((N, N))
ORANGE, DEEP, GOLD, PALE = (228, 78, 6), (196, 70, 6), (255, 146, 16), (255, 196, 72)


def lay(y0, band, light=None):
    h = band.shape[0]
    end = min(N, y0 + h + 6)
    colour[y0:y0 + h], colour[y0 + h:end] = band, band[-1]
    if light is not None:
        glow[y0:y0 + h], glow[y0 + h:end] = light, light[-1]


def cloth(h, seed):
    X, Y = grid(h)
    rib = 0.5 + 0.5 * np.sin(Y / h * 2 * np.pi * (h // 8))
    return mix((13, 13, 16), (34, 33, 39), 0.25 + 0.5 * fbm(N, h, 14, 4, seed, 3, X, Y) + 0.22 * (rib - 0.5))


def whirls(w, h, count, size, seed, thick):
    """Orange whirl lines on a band `h` tall: a spiral, and a long tail that runs on to the next. 1 = line."""
    S = 4
    img = Image.new("L", (w * S // 2, h * S), 0)
    d = ImageDraw.Draw(img)
    sx, sy = S / 2, S
    rng = np.random.default_rng(seed)
    for i in range(count):
        cx = (i + 0.5) / count * w + rng.uniform(-6, 6)
        flip = 1 if i % 2 == 0 else -1
        cy = h * (0.5 + 0.06 * flip)
        pts = []
        for k in range(150):                                        # the spiral, from the middle out ...
            t = k / 149
            a = t * 2 * np.pi * 1.85
            r = size * (0.10 + 0.90 * t)
            pts.append((cx + r * np.cos(a), cy + flip * r * 0.92 * np.sin(a)))
        ex, ey = pts[-1]
        for k in range(1, 70):                                      # ... and its tail along the band
            t = k / 69
            pts.append((ex + t * w / count * 0.60, ey + flip * (h * 0.30 * np.sin(t * np.pi * 0.9))))
        for off in (-w, 0, w):
            for j, (x, y) in enumerate(pts):
                t = j / (len(pts) - 1)
                r = thick * (0.55 + 0.75 * np.sin(np.pi * min(1, t * 1.15 + 0.08)) if t < 0.92 else 0.7 * (1 - t) / 0.08)
                x2 = (x + off) * sx
                if -20 < x2 < img.width + 20:
                    d.ellipse((x2 - r * sx, y * sy - r * sy, x2 + r * sx, y * sy + r * sy), fill=255)
    return np.asarray(img.resize((w, h), Image.LANCZOS), float) / 255


# ---- cloak: LIGHT, not cloth (user 2026-12-24: "the Naruto 9tail chakra cloak ... it's like an orange aura"). Down the row is
# from the garment's edge inward: burning orange at every edge, orange, then gold. No pattern: it only flows.
H = 248
X, Y = grid(H)
v = Y / H
flow = fbm(N, H, 4, 9, 11, 4, X + 60 * (fbm(N, H, 5, 4, 12, 3, X, Y) - 0.5), Y)
lick = fbm(N, H, 14, 5, 13, 3, X, Y + 30 * (flow - 0.5))
t = np.clip(v + 0.26 * (flow - 0.5) + 0.22 * (lick - 0.5) * (1 - v), 0, 1)
# (deep on purpose: the game's light lifted a gold middle to lemon yellow, Studio 2026-12-24)
EMBER, FLAME, AMBER, SUN = (228, 38, 0), (255, 60, 0), (255, 78, 0), (255, 92, 3)
light = mix(EMBER, FLAME, np.clip(t / 0.16, 0, 1))
light = mix(light, AMBER, np.clip((t - 0.16) / 0.34, 0, 1))
light = mix(light, SUN, np.clip((t - 0.50) / 0.45, 0, 1))
lay(0, light, 0.55 + 0.45 * np.clip(t * 1.2, 0, 1))

# ---- night
lay(256, cloth(H, 31), np.zeros((H, N)))

# ---- tongue
v = np.abs(Y / H - 0.5) * 2
streak = fbm(N, H, 6, 16, 41, 3, X, Y)
t = np.clip(v + 0.35 * (streak - 0.5), 0, 1)
tongue = mix(mix((255, 112, 10), (255, 80, 0), t * 1.7), (228, 48, 0), (t - 0.55) / 0.35)
lay(512, tongue, np.clip(1.0 - 0.45 * t, 0, 1))

# ---- ribbon
X, Y = grid(176)
v = np.abs(Y / 176 - 0.5) * 2
rib = mix((255, 84, 0), (255, 112, 10), 0.4 + 0.9 * (fbm(N, 176, 5, 14, 51, 3, X, Y) - 0.5))
rib = mix(rib, (228, 48, 0), (v - 0.60) / 0.35)
lay(768, rib, np.clip(0.85 - 0.45 * np.clip((v - 0.7) / 0.2, 0, 1), 0, 1))

# ---- ember strip and spots
t = np.linspace(0, 1, N)
colour[950:1000] = mix(DEEP, PALE, t)[None]
glow[950:1000] = (0.3 + 0.7 * t)[None]
# (lever, its lit edge, badge, holes, black, orange, gold, dark)
SPOTS = [((176, 178, 186), 0), ((226, 228, 234), 0), (GOLD, 0.6), ((8, 8, 10), 0), ((14, 14, 17), 0), (ORANGE, 0.5), (GOLD, 0.8), ((30, 29, 34), 0)]
for i, (rgb, g) in enumerate(SPOTS):
    colour[1004:, i * 128:(i + 1) * 128], glow[1004:, i * 128:(i + 1) * 128] = rgb, g
Image.fromarray(np.clip(colour, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "senpu_colour.png"))
Image.fromarray((np.clip(glow, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, "senpu_glow.png"))
rough = np.full((N, N), 0.92)
rough[1004:, 0:384] = 0.3
Image.fromarray((rough * 255).astype(np.uint8)).save(os.path.join(OUT, "senpu_rough.png"))

# ================================================================ the puff: 16 drawn frames
M, S = 256, 3
W = M * S


def star(points, inner, outer, seed, turn=0.0):
    """A burst with blunt, uneven points and curved sides between them."""
    rng = np.random.default_rng(seed)
    out = []
    far = [outer * rng.uniform(0.80, 1.0) for _ in range(points)]
    for i in range(points):
        a0 = turn + 2 * np.pi * (i + rng.uniform(-0.12, 0.12) * 0.6) / points
        a1 = turn + 2 * np.pi * (i + 1) / points
        for k in range(24):
            u = k / 24
            a = a0 + (a1 - a0) * u
            r = inner + (far[i] * (1 - u) + far[(i + 1) % points] * u - inner) * np.abs(1 - 2 * u) ** 2.1
            out.append((W / 2 + r * W * np.cos(a), W / 2 + r * W * np.sin(a)))
    return out


def lobes(count, spread, size, seed, squash=1.0):
    rng = np.random.default_rng(seed)
    out = [(0.0, 0.0, size * 1.35)]
    for i in range(count):
        a = 2 * np.pi * (i + rng.uniform(-0.25, 0.25)) / count
        r = spread * rng.uniform(0.82, 1.08)
        out.append((r * np.cos(a), r * np.sin(a) * squash, size * rng.uniform(0.75, 1.15)))
    return out


def disc(d, x, y, r, fill):
    d.ellipse((W / 2 + (x - r) * W, W / 2 + (y - r) * W, W / 2 + (x + r) * W, W / 2 + (y + r) * W), fill=fill)


def frame(f):
    """(shape mask, shade mask) of frame f, both W x W."""
    shape, light = Image.new("L", (W, W), 0), Image.new("L", (W, W), 0)
    a, b = ImageDraw.Draw(shape), ImageDraw.Draw(light)
    if f <= 3:                                                      # the star: full size at once, then it only breathes
        out = (0.17, 0.44, 0.475, 0.485)[f]
        inn = (0.05, 0.20, 0.25, 0.28)[f]
        a.polygon(star(9, inn, out, 4), fill=255)
        b.polygon([((x - W / 2) * 0.90 + W / 2 - 0.012 * W, (y - W / 2) * 0.90 + W / 2 - 0.018 * W) for x, y in star(9, inn, out, 4)], fill=255)
    else:                                                           # round lobes, rising and going apart
        t = (f - 4) / 11
        up = -0.05 * t
        balls = lobes(9, 0.25 + 0.10 * t, 0.150 - 0.035 * t, 9, 0.86) + lobes(6, 0.13 + 0.05 * t, 0.140 - 0.03 * t, 12, 0.9)
        for x, y, r in balls:
            disc(a, x, y + up, r, 255)
        if f == 4:
            a.polygon(star(9, 0.28, 0.46, 4), fill=255)
        for x, y, r in balls:
            disc(b, x - 0.018, y + up - 0.026, r * 0.86, 255)
        for x, y, r in balls[1:10]:                                  # (a short curved line inside a few lobes)
            q = r * 0.62
            b.arc((W / 2 + (x - q) * W, W / 2 + (y + up - q) * W, W / 2 + (x + q) * W, W / 2 + (y + up + q) * W), 20, 120, fill=0, width=int(5 + 4 * (1 - t)))
    m, s = np.asarray(shape, float) / 255, np.asarray(light, float) / 255
    if f >= 8:                                                      # it tears: holes first, then only curved strips
        t = (f - 7) / 8
        X, Y = np.meshgrid(np.arange(W, dtype=float), np.arange(W, dtype=float))
        dx, dy = X / W - 0.5, Y / W - 0.5
        ang, rad = np.arctan2(dy, dx), np.hypot(dx, dy)
        swirl = fbm(W, W, 7, 7, 80, 3, (X + 260 * np.sin(ang + rad * 7)) % W, (Y + 160 * np.cos(ang * 2)) % W)
        lo, hi = np.quantile(swirl, 0.02), np.quantile(swirl, 0.98)
        m = m * np.clip(((swirl - lo) / (hi - lo) - (1.02 * t ** 0.9 - 0.10)) * 16, 0, 1)
    return m, s


sheet = np.zeros((4 * M, 4 * M, 4), np.uint8)
for f in range(16):
    m, s = frame(f)
    rgb = mix((150, 160, 182), (255, 255, 255), s)                  # cel shaded: two tones, a thin cool line at the rim
    inner = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MinFilter(9)), float) / 255
    rgb = mix((92, 102, 130), rgb, inner)
    big = np.dstack([rgb, m * 255]).astype(np.uint8)
    im = Image.fromarray(big, "RGBA").resize((M - 4, M - 4), Image.LANCZOS)
    y, x = (f // 4) * M + 2, (f % 4) * M + 2
    sheet[y:y + M - 4, x:x + M - 4] = np.asarray(im)
sheet[..., :3][sheet[..., 3] == 0] = 235
Image.fromarray(sheet, "RGBA").save(os.path.join(OUT, "senpu_puff.png"))
back = Image.new("RGBA", (4 * M, 4 * M), (44, 62, 104, 255))
back.alpha_composite(Image.fromarray(sheet, "RGBA"))
back.convert("RGB").save(os.path.join(OUT, "senpu_puff_preview.png"))
print("saved", os.path.abspath(OUT))
