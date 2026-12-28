"""The curtain of northern lights of Brunhild's bench power (client World/QueenPowers, drawn on beams): tall soft rays standing on a bright
wavy hem, green at the foot, teal, then violet where they fade out. Left and right edges meet, so it can run along a beam.
    python art/scripts/make_queen_veil_01.py      -> art/ui/brunhild/queen_veil.png"""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "brunhild", "queen_veil.png")
rng = np.random.default_rng(11)
W, H = 1024, 512
x = (np.arange(W) + .5) / W
y = 1 - (np.arange(H) + .5) / H                                    # 0 at the foot, 1 at the top
wave = lambda count, low, high: sum(rng.uniform(.4, 1) * np.sin(2 * np.pi * (rng.integers(low, high) * x + rng.random())) for _ in range(count)) / count
hem = .13 + .05 * wave(4, 1, 5)
tall = .62 + .30 * wave(5, 2, 9)
rays = np.clip(0.60 + .75 * wave(9, 9, 60) + .35 * wave(7, 60, 150), .10, 1.25)
X_hem, X_tall, X_rays = hem[None, :], tall[None, :], rays[None, :]
up = (y[:, None] - X_hem) / X_tall
body = np.where(up < 0, np.exp(-(up * X_tall / .035) ** 2), np.exp(-np.clip(up, 0, None) * 1.25)) * X_rays
glow = np.exp(-((y[:, None] - X_hem) / .05) ** 2) * .34 * (.5 + .5 * X_rays)
alpha = np.clip(body * .95 + glow, 0, 1) * np.clip(y[:, None] / .05, 0, 1) * np.clip((1 - y[:, None]) / .12, 0, 1)
stops = [(0, (214, 255, 236)), (.10, (96, 255, 190)), (.36, (60, 214, 226)), (.68, (120, 110, 255)), (1, (206, 96, 240))]
t = np.clip(y, 0, 1)
rgb = np.stack([np.interp(t, [s[0] for s in stops], [s[1][k] for s in stops]) for k in range(3)], -1)
im = np.concatenate([np.repeat(rgb[:, None, :], W, 1), alpha[..., None] * 255], -1).astype("uint8")
# (a beam lays its picture with the top of it along its length: turned a quarter)
Image.fromarray(im, "RGBA").transpose(Image.ROTATE_90).save(OUT)
bg = Image.new("RGBA", (W * 2, H), (40, 46, 70, 255)); one = Image.open(OUT).transpose(Image.ROTATE_270)
bg.alpha_composite(one, (0, 0)); bg.alpha_composite(one, (W, 0)); bg.convert("RGB").resize((1024, 256)).save("D:/ClaudeScratch/claude-tmp/claude/s/873369987770/scratchpad/sb/pics/veil.jpg")
