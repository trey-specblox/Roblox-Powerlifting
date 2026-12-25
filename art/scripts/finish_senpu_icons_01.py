"""
finish_senpu_icons_01.py: the two steps round render_set_icons_01.py for the Gold Gale set (Haruki Senpu (Naruto)).

  python art/scripts/finish_senpu_icons_01.py colour          the cloak's picture as the game's light shows it (it is painted
                                                              deeper than it looks: art/scripts/make_senpu_texture_01.py)
  python art/scripts/finish_senpu_icons_01.py aura <folder>   the orange aura behind every rendered piece
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageFilter

UI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "senpu")

if sys.argv[1] == "colour":
    a = np.asarray(Image.open(os.path.join(UI, "senpu_colour.png")).convert("RGB")).astype(float) / 255
    lit = (a[..., 0] > 0.75) & (a[..., 2] < 0.35)
    b = a.copy()
    b[..., 1] = np.where(lit, a[..., 1] ** 0.60, a[..., 1])
    b[..., 2] = np.where(lit, a[..., 2] * 0.5 + 0.03, a[..., 2])
    Image.fromarray((np.clip(b, 0, 1) * 255).astype("uint8")).save(os.path.join(UI, "senpu_colour_icon.png"))
    print("saved senpu_colour_icon.png")
    sys.exit()

folder = sys.argv[2]
sheet = Image.open(os.path.join(UI, "senpu_flame.png")).convert("RGBA")
half = sheet.width // 2
flames = [sheet.crop((x * half, y * half, (x + 1) * half, (y + 1) * half)).split()[3] for x in (0, 1) for y in (0, 1)]
for item in ("belt", "singlet", "sleeves", "wrist_wraps", "form"):
    path = os.path.join(folder, "item_senpu_%s.png" % item)
    icon = Image.open(path).convert("RGBA")
    W, H = icon.size
    alpha = np.asarray(icon.split()[3])
    ys, xs = np.nonzero(alpha > 128)
    x0, x1, y0, y1 = xs.min(), xs.max(), ys.min(), ys.max()
    # (room for the flames above and at the sides)
    grow = 0.80
    small = icon.resize((int(W * grow), int(H * grow)), Image.LANCZOS)
    base = Image.new("RGBA", (W, H))
    base.paste(small, ((W - small.width) // 2, H - small.height - int(H * 0.03)), small)
    alpha = np.asarray(base.split()[3])
    ys, xs = np.nonzero(alpha > 128)
    rnd = random.Random(item)
    aura = Image.new("RGBA", (W, H))
    x0, x1 = xs.min(), xs.max()
    n = 13
    for layer, (tint, big, fade) in enumerate((((222, 44, 0), 1.25, 0.75), ((255, 104, 4), 1.0, 0.95), ((255, 176, 48), 0.66, 0.9))):
        for i in range(n):
            x = int(x0 + (x1 - x0) * (i + rnd.uniform(0.2, 0.8)) / n)
            column = np.nonzero(alpha[:, min(max(x, 0), W - 1)] > 128)[0]
            if len(column) == 0:
                continue
            for y in (column.min() + H * 0.05, column.min() + (column.max() - column.min()) * rnd.uniform(0.4, 0.95)):
                size = int(H * rnd.uniform(0.20, 0.32) * big)
                mask = rnd.choice(flames).resize((size, int(size * 1.25)), Image.LANCZOS)
                lean = (x - (x0 + x1) / 2) / max(1, x1 - x0) * -34
                mask = mask.rotate(lean + rnd.uniform(-7, 7), Image.BICUBIC, expand=True).point(lambda v: int(v * fade))
                flame = Image.new("RGBA", mask.size, tint + (0,))
                flame.putalpha(mask)
                aura.alpha_composite(flame, (max(0, min(W - mask.width, int(x - mask.width / 2 + math.copysign(size * 0.22, -lean)))),
                                             max(0, min(H - mask.height, int(y - mask.height * 0.72)))))
    glow = aura.filter(ImageFilter.GaussianBlur(W * 0.02))
    out = Image.new("RGBA", (W, H))
    out.alpha_composite(glow)
    out.alpha_composite(aura)
    out.alpha_composite(base)
    out.save(path)
    print("aura on", item)
