# Sun Wukong (Goku)'s face: a cocky grin for a standard Roblox head, with the coaches' own drawing helpers. Sharp amber
# eyes, thick dark swept brows, one corner of the grin higher (References/Sun Wukong Study.md).
#   python art/scripts/make_wukong_face_01.py      -> art/images/WukongFace01.png
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_coach_faces_03 import N, OUT, S, bez, eye, grin, nose, taper

BROW, UNDER = (58, 44, 40, 255), (26, 18, 18, 255)
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
for s in (-1, 1):
    eye(img, 512 + s * 126, 488, s, 160, 108, (232, 150, 28), look=(0, 0.0), lid=0.05, tilt=0.03, lash=False)
    up = 16 if s > 0 else 0                                          # (one brow a little higher: he knows he is good)
    a, b, c, e = (512 + s * 44, 410 - up), (512 + s * 104, 380 - up), (512 + s * 172, 356 - up), (512 + s * 236, 378 - up)
    taper(d, bez(a, b, c, e), 34, 8, 38, fill=UNDER)
    taper(d, bez((a[0], a[1] - 4), (b[0], b[1] - 4), (c[0], c[1] - 4), (e[0] - s * 4, e[1] - 4)), 26, 5, 30, fill=BROW)
nose(img, 512, 582, 0.85)
smile = Image.new("RGBA", (N, N), (0, 0, 0, 0))
grin(smile, 512, 634, 262, 104)
img.alpha_composite(smile.rotate(4, center=(512 * S, 650 * S), resample=Image.BICUBIC))
c, h = 520 * S, 340 * S
out = img.crop((512 * S - h, c - h, 512 * S + h, c + h)).resize((1024, 1024), Image.LANCZOS)
out.save(os.path.join(OUT, "WukongFace01.png"))
bg = Image.new("RGBA", out.size, (228, 178, 136, 255))
bg.alpha_composite(out)
bg.convert("RGB").resize((480, 480)).save(os.path.join(os.path.dirname(OUT), "previews", "WukongFace01.png"))
