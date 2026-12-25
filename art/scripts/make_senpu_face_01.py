# Haruki Senpu (Naruto)'s face: a big open grin for a standard Roblox head, with the coaches' own drawing helpers.
# Wide teal eyes, thick straight brows with a small notch in the left one, smooth cheeks: no marks (References/Haruki
# Senpu (Naruto) Study.md).    python art/scripts/make_senpu_face_01.py      -> art/images/SenpuFace01.png
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_coach_faces_03 import N, OUT, S, bez, eye, grin, nose, taper

BROW, UNDER = (232, 164, 34, 255), (140, 84, 14, 255)
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
for s in (-1, 1):
    eye(img, 512 + s * 126, 484, s, 158, 104, (20, 156, 170), look=(0, 0.0), lid=0.06, tilt=0.02, lash=False)
    a, b, c, e = (512 + s * 44, 414), (512 + s * 104, 392), (512 + s * 170, 374), (512 + s * 232, 378)
    taper(d, bez(a, b, c, e), 30, 9, 34, fill=UNDER)
    taper(d, bez((a[0], a[1] - 4), (b[0], b[1] - 4), (c[0], c[1] - 4), (e[0] - s * 4, e[1] - 4)), 22, 6, 26, fill=BROW)
# the notch in his left brow (the viewer's right): cut clean through
x = 512 + 178
cut = Image.new("L", (N, N), 0)
ImageDraw.Draw(cut).polygon([((x - 8) * S, 350 * S), ((x + 5) * S, 350 * S), ((x - 6) * S, 412 * S), ((x - 19) * S, 412 * S)], fill=255)
img.paste((0, 0, 0, 0), (0, 0), cut)
nose(img, 512, 580, 0.85)
grin(img, 512, 634, 250, 100)
c, h = 520 * S, 340 * S
out = img.crop((512 * S - h, c - h, 512 * S + h, c + h)).resize((1024, 1024), Image.LANCZOS)
out.save(os.path.join(OUT, "SenpuFace01.png"))
bg = Image.new("RGBA", out.size, (236, 188, 146, 255))
bg.alpha_composite(out)
bg.convert("RGB").resize((480, 480)).save(os.path.join(os.path.dirname(OUT), "previews", "SenpuFace01.png"))
