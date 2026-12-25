# Ryo Tachi (Ichigo)'s face: a drawn scowl for a standard Roblox head, with the coaches' own drawing helpers.
# Low brows in the hair's orange, narrow amber eyes, a small flat mouth (References/Ryo Tachi (Ichigo) Study.md).
#   python art/scripts/make_ryo_face_01.py      -> art/images/RyoFace01.png (1024 x 1024, transparent)
import os
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_coach_faces_03 import N, OUT, S, bez, eye, nose, taper

BROW, LINE = (176, 66, 14, 255), (70, 36, 24, 230)
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
d = ImageDraw.Draw(img)
for s in (-1, 1):
    eye(img, 512 + s * 124, 486, s, 164, 66, (168, 88, 26), look=(0, 0.05), lid=0.42, tilt=0.30)
    # the brow: thick at the nose, low, straight up and out to a point; a dark edge under it
    taper(d, bez((512 + s * 34, 462), (512 + s * 90, 436), (512 + s * 160, 404), (512 + s * 236, 388)), 30, 3, 30, fill=(96, 32, 8, 255))
    taper(d, bez((512 + s * 36, 457), (512 + s * 92, 431), (512 + s * 160, 400), (512 + s * 232, 386)), 22, 2, 22, fill=BROW)
    # the crease between the brows
    taper(d, bez((512 + s * 14, 432), (512 + s * 17, 446), (512 + s * 15, 460), (512 + s * 9, 474)), 1.5, 1.0, 4.0, fill=LINE)
nose(img, 512, 584, 0.9)
# a small flat mouth, one corner a little lower; a short line under the lip
taper(d, bez((458, 660), (490, 655), (530, 655), (566, 664)), 3.0, 3.5, 7.0)
taper(d, bez((492, 684), (504, 689), (522, 689), (534, 684)), 1.0, 1.0, 3.5, fill=LINE)
c, h = 520 * S, 340 * S
out = img.crop((512 * S - h, c - h, 512 * S + h, c + h)).resize((1024, 1024), Image.LANCZOS)
out.save(os.path.join(OUT, "RyoFace01.png"))
bg = Image.new("RGBA", out.size, (240, 200, 165, 255)); bg.alpha_composite(out)
bg.convert("RGB").resize((480, 480)).save(os.path.join(os.path.dirname(OUT), "previews", "RyoFace01.png"))
