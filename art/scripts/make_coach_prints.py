# The coaches' CENTRAL prints (the turnaround sheets), white lettering on a see-through background; the game or the
# renderer colours them. [EXPERIMENTAL, part of the coach full pass 2026-12-01]
#   Print_CENTRAL_Sans.png     bold sans: the Gym Owner's tee and headband patch, Coach Sumo's jacket
#   Print_CENTRAL_Varsity.png  arched bold serif: Coach Benchamin's tank
#   python art/scripts/make_coach_prints.py
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = r"D:\Powerlifting Roblox\art\images"
W, H = 1024, 256


def font(names, size):
    for n in names:
        p = os.path.join(r"C:\Windows\Fonts", n)
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    raise FileNotFoundError(names)


def lettering(f, text="CENTRAL", spacing=8):
    im = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(im)
    widths = [d.textlength(ch, font=f) for ch in text]
    total = sum(widths) + spacing * (len(text) - 1)
    x = (W - total) / 2
    for ch, w in zip(text, widths):
        d.text((x, H / 2), ch, font=f, fill=255, anchor="lm")
        x += w + spacing
    return im


def save(mask, name):
    a = np.asarray(mask)
    ys, xs = np.nonzero(a > 8)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    rgba = np.zeros(a.shape + (4,), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = a
    Image.fromarray(rgba).save(os.path.join(OUT, name))
    print("saved", name, a.shape[::-1])


save(lettering(font(["ariblk.ttf", "arialbd.ttf"], 170), spacing=6), "Print_CENTRAL_Sans.png")
varsity = lettering(font(["georgiab.ttf", "timesbd.ttf", "arialbd.ttf"], 180), spacing=10)
a = np.asarray(varsity)
out = np.zeros((H + 60, W), np.uint8)
for x in range(W):                                   # arch it: the middle letters up, the ends down
    t = (x - W / 2) / (W / 2)
    dy = int(40 * t * t)
    out[dy:dy + H, x] = a[:, x]
save(Image.fromarray(out), "Print_CENTRAL_Varsity.png")
