"""The chakra cloak's moving light (client World/ChakraCloak): one sheet of flowing flame, white with holes, that repeats both
ways, so a strip of it can stream for ever; the colour is put on in the game. senpu_stream.png (soft ragged sides, for the
strips of the cloak) and senpu_flow.png (no sides, for the light running over the garment).
Run: python art/scripts/make_senpu_cloak_01.py
"""
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "senpu")


def noise(cx, cy, seed, x, y):
    g = np.random.default_rng(seed).random((cy, cx))
    x, y = x * cx, y * cy
    x0, y0 = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - x0, y - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a, b = g[y0 % cy, x0 % cx], g[y0 % cy, (x0 + 1) % cx]
    c, d = g[(y0 + 1) % cy, x0 % cx], g[(y0 + 1) % cy, (x0 + 1) % cx]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(cx, cy, seed, octaves, x, y):
    out, amp, total = 0, 1.0, 0.0
    for o in range(octaves):
        out = out + amp * noise(cx * 2 ** o, cy * 2 ** o, seed + o, x, y)
        total += amp
        amp *= 0.5
    return out / total


def step(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


X, Y = np.meshgrid(np.arange(N) / N, np.arange(N) / N)
bend = fbm(2, 2, 5, 3, X, Y) - 0.5
u = X + 0.22 * bend                                   # the streams sway as they run down the sheet
stream = fbm(6, 2, 21, 4, u, Y + 0.10 * bend)         # long licks, along y
thin = fbm(12, 3, 41, 3, u + 0.05 * (stream - 0.5), Y)
body = 0.62 * stream + 0.38 * thin
body = (body - body.min()) / (body.max() - body.min())
bright = 0.60 + 0.40 * step(0.45, 0.78, body)


def save(name, alpha, light):
    v = np.clip(light * 255, 0, 255).astype(np.uint8)
    a = np.clip(alpha * 255, 0, 255).astype(np.uint8)
    Image.fromarray(np.dstack([v, v, v, a]), "RGBA").save(os.path.join(OUT, name))


side = 0.5 - np.abs(X - 0.5)                          # 0 at the sides, 0.5 in the middle
rag = 0.05 + 0.20 * fbm(1, 5, 61, 4, X * 0 + 0.3, Y) + 0.16 * (fbm(5, 7, 71, 3, X, Y) - 0.5)
save("senpu_stream.png", step(rag - 0.05, rag + 0.05, side) * 1.0, bright)
save("senpu_flow.png", step(0.50, 0.74, body) * 0.95, np.ones_like(body))
sheet = Image.new("RGB", (N * 4, N), (70, 110, 160))
for i, n in enumerate(("senpu_stream.png", "senpu_flow.png")):
    im = Image.open(os.path.join(OUT, n))
    sheet.paste(Image.new("RGB", (N, N), (255, 150, 30)), (i * N * 2, 0), im.split()[3])
    sheet.paste(im.convert("RGB"), (i * N * 2 + N, 0))
sheet.save(os.path.join(OUT, "senpu_cloak_flow_preview.png"))
