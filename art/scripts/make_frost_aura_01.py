"""The pictures of Deep Freeze's frozen air (client World/PlateAura), white, tinted by the game (user 2026-12-27: "like a frozen
air aura"): frost_mist (four in one: cold vapour, torn at the edges and streaky, not round puffs), frost_roll (a low bank of the same
vapour rolling out over the floor) and frost_fern (ice growing over the floor from the middle).
python art/scripts/make_frost_aura_01.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "frost")
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(12)
def grid(n):
    v = (np.arange(n) + .5) / n * 2 - 1
    x, y = np.meshgrid(v, v); return x, y
def step(lo, hi, v):
    u = np.clip((v - lo) / (hi - lo), 0, 1); return u * u * (3 - 2 * u)
# smooth noise that can be read anywhere, `f` lumps across
def noise(x, y, f):
    t = rng.random((64, 64)); u, v = (x * .5 + .5) * f, (y * .5 + .5) * f
    i, j = np.floor(u).astype(int), np.floor(v).astype(int); a, b = u - i, v - j
    a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
    g = lambda p, q: t[q % 64, p % 64]
    return (g(i, j) * (1 - a) + g(i + 1, j) * a) * (1 - b) + (g(i, j + 1) * (1 - a) + g(i + 1, j + 1) * a) * b
def fbm(x, y, f, octaves=5):
    s, w, total = 0, 1, 0
    for _ in range(octaves):
        s = s + noise(x, y, f) * w; total += w; w *= .55; f *= 2.03
    return s / total
def png(alpha, name, size):
    im = Image.fromarray((np.clip(alpha, 0, 1) * 255).astype("uint8")).resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (255, 255, 255, 0)); out.putalpha(im); out.save(os.path.join(OUT, name + ".png"))
def vapour(n, wide, tall):
    x, y = grid(n)
    # (the noise is bent by more noise: curls, not blobs)
    qx, qy = fbm(x, y, 2.4, 3) - .5, fbm(x, y, 2.4, 3) - .5
    f = fbm(x + qx * 1.5, y + qy * 1.5, 4.2)
    fine = fbm(x + qx * 1.8, y + qy * 1.8, 7, 3)
    body = step(1.0, .1, np.sqrt((x / wide) ** 2 + (y / tall) ** 2) + (f - .5) * .9)
    ridge = step(.35, .7, fine)          # (thicker and thinner)
    a = body * (.30 + .85 * step(.36, .70, f)) * (.80 + .25 * ridge)
    return np.clip(a, 0, 1) * step(1.0, .82, np.maximum(np.abs(x), np.abs(y)))
c = [vapour(512, .82, .82), vapour(512, .9, .7), vapour(512, .7, .88), vapour(512, .85, .8)]
png(np.block([[c[0], c[1]], [c[2], c[3]]]), "frost_mist", 1024)
c = [vapour(512, .95, .5), vapour(512, .92, .42), vapour(512, .95, .46), vapour(512, .9, .55)]
png(np.block([[c[0], c[1]], [c[2], c[3]]]), "frost_roll", 1024)

# ice ferns: every branch sends out shorter ones at 60 degrees
S = 1536
im = Image.new("L", (S, S), 0); d = ImageDraw.Draw(im)
def branch(x, y, a, length, width, deep):
    if length < 9: return
    n = max(3, int(length / 44)); px, py = x, y
    for i in range(n):
        a += rng.normal(0, .035); q = length / n
        nx, ny = px + np.cos(a) * q, py + np.sin(a) * q
        w = max(1, width * (1 - i / n) + 1)
        d.line((px, py, nx, ny), fill=int(255 * (1 - .10 * deep)), width=int(round(w)))
        if deep < 2 and i > 0:
            for s in (-1, 1):
                if rng.random() < .9: branch(nx, ny, a + s * np.radians(58 + rng.normal(0, 5)), length * (.42 * (1 - i / n) + .06), width * .55, deep + 1)
        px, py = nx, ny
for k in range(8):
    a = 2 * np.pi * (k + rng.uniform(-.3, .3)) / 8
    branch(S / 2 + np.cos(a) * 20, S / 2 + np.sin(a) * 20, a, S * rng.uniform(.30, .48), 9, 0)
sharp = np.asarray(im, float) / 255; soft = np.asarray(im.filter(ImageFilter.GaussianBlur(16)), float) / 255
x, y = grid(S); r = np.hypot(x, y)
film = step(.95, .2, r + (fbm(x, y, 6) - .5) * .7) * .34
png(np.clip(sharp * .95 + soft * .5 + film, 0, 1) * step(.98, .55, r), "frost_fern", 1024)
W = Image.new("RGB", (1560, 520), (20, 28, 60))
for i, f in enumerate(("frost_mist", "frost_roll", "frost_fern")):
    p = Image.open(os.path.join(OUT, f + ".png")).resize((510, 510)); W.paste(p, (i * 520, 5), p)
W.save("D:/ClaudeScratch/tmp/frost.jpg")
