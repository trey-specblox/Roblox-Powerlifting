"""The Gold Gale aura's flame licks (client World/GearGlow): four white tongues, 2 x 2, soft at the root, a curling tip, tinted in
the game. Nothing touches a frame's edge, so no hard line ever shows.    python art/scripts/make_senpu_flame_01.py"""
import os
import numpy as np
from PIL import Image

M = 256
out = np.zeros((2 * M, 2 * M))
Y, X = np.mgrid[0:M, 0:M] / (M - 1.0)
for i in range(4):
    rng = np.random.default_rng(20 + i)
    t = np.clip((0.94 - Y) / 0.86, 0, 1)                            # 0 at the root, 1 at the tip
    a = np.zeros((M, M))
    for k in range(3):                                              # a tall lick and two small ones beside it
        tall = (1.0, rng.uniform(0.55, 0.72), rng.uniform(0.40, 0.58))[k]
        u = np.clip(t / tall, 0, 1)
        side = (0, -1, 1)[k] * rng.uniform(0.10, 0.15)
        bend = (1 if i % 2 else -1) * (0.13 * u ** 1.8 + 0.035 * np.sin(u * 7 + rng.uniform(0, 6)))
        wide = (0.115 if k == 0 else 0.07) * np.sin(np.pi * np.clip(0.12 + 0.88 * u, 0, 1)) ** 0.75 * (1 - 0.35 * u) + 1e-4
        d = np.abs(X - 0.5 - side - bend) / wide
        a = np.maximum(a, np.clip(1.25 - d ** 2, 0, 1) * (u < 1) * (t > 0) * np.clip(u / 0.35, 0, 1) ** 1.2 * np.clip((1 - u) / 0.12, 0, 1))
    r, c = divmod(i, 2)
    out[r * M:(r + 1) * M, c * M:(c + 1) * M] = a
rgba = np.full((2 * M, 2 * M, 4), 255, np.uint8)
rgba[..., 3] = (np.clip(out, 0, 1) * 255).astype(np.uint8)
folder = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "senpu")
Image.fromarray(rgba).save(os.path.join(folder, "senpu_flame.png"))
bg = Image.new("RGBA", (2 * M, 2 * M), (40, 40, 60, 255))
bg.alpha_composite(Image.fromarray(rgba))
bg.save(os.path.join(folder, "senpu_flame_preview.png"))
