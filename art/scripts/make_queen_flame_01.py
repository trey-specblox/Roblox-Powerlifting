"""Brunhild's flame picture: the four flames of senpu_flame.png with their feet melted away, so a ring of them standing on the
floor shows no flat edge.    python art/scripts/make_queen_flame_01.py"""
import os
import numpy as np
from PIL import Image
UI = os.path.join(os.path.dirname(__file__), "..", "ui")
a = np.asarray(Image.open(os.path.join(UI, "senpu", "senpu_flame.png")).convert("RGBA")).astype(float)
n = a.shape[0] // 2
y = (np.arange(n) + 0.5) / n                                  # 0 the top of a frame, 1 its foot
u = np.clip((0.93 - y) / 0.42, 0, 1)
ramp = (u * u * (3 - 2 * u)) ** 1.3
a[..., 3] *= np.concatenate([ramp, ramp])[:, None]
Image.fromarray(a.round().astype("uint8")).save(os.path.join(UI, "brunhild", "queen_flame.png"))
