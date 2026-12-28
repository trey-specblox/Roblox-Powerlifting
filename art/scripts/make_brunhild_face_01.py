# Brunhild's face for a standard Roblox head, with the coaches' own drawing helpers: long-lashed blue eyes a little heavy with
# boredom, fine golden brows (one raised), rose lips in a small, sure smile (References/Brunhild Study.md).
#   python art/scripts/make_brunhild_face_01.py      -> art/images/BrunhildFace01.png
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_coach_faces_03 import N, OUT, S, bez, eye, nose, poly, taper

LASH, BROW, BROW_UNDER = (44, 26, 24, 255), (196, 140, 58, 255), (132, 84, 34, 255)
img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
for s in (-1, 1):                                                    # (a breath of rose on the cheeks)
    glow = Image.new("L", (N, N), 0)
    ImageDraw.Draw(glow).ellipse([(512 + s * 192 - 50) * S, 566 * S, (512 + s * 192 + 50) * S, 612 * S], fill=96)
    blush = Image.new("RGBA", (N, N), (236, 112, 118, 255))
    blush.putalpha(glow.filter(ImageFilter.GaussianBlur(16 * S)))
    img.alpha_composite(blush)
d = ImageDraw.Draw(img)
for s in (-1, 1):
    cx = 512 + s * 128
    eye(img, cx, 492, s, 168, 100, (74, 146, 214), look=(0, -0.1), lid=0.06, tilt=0.12, lash=True)
    out, top = cx + s * 84, 492 - 100 * 0.26
    for i, (dx, dy, back) in enumerate(((44, -34, 0), (48, -16, 8), (42, 0, 14))):   # (three long lashes at the outer corner)
        taper(d, bez((out - s * (10 + back), top + 8 + 5 * i), (out + s * 6, top + 2 + 5 * i), (out + s * dx * 0.7, top + dy * 0.5 + 5 * i), (out + s * dx, top + dy + 5 * i)),
              9, 1.5, 7, fill=LASH)
    up = 14 if s > 0 else 0                                          # (one brow asks if that was all)
    a, b, c, e = (512 + s * 56, 412 - up), (512 + s * 108, 386 - up), (512 + s * 172, 370 - up), (512 + s * 226, 400 - up)
    taper(d, bez(a, b, c, e), 18, 5, 22, fill=BROW_UNDER)
    taper(d, bez((a[0], a[1] - 3), (b[0], b[1] - 3), (c[0], c[1] - 3), (e[0] - s * 4, e[1] - 3)), 13, 3, 16, fill=BROW)
nose(img, 512, 588, 0.62)
# the lips: an upper and a lower, closed, one corner higher
y, w = 660, 74
left, right = (512 - w, y - 2), (512 + w, y - 16)
seam = bez(left, (512 - 26, y + 12), (512 + 26, y + 10), right)
above = bez(left, (512 - 34, y - 26), (512 - 12, y - 24), (512, y - 12)) + bez((512, y - 12), (512 + 12, y - 26), (512 + 34, y - 32), right)
below = bez(left, (512 - 34, y + 40), (512 + 34, y + 36), right)
poly(d, above + seam[::-1], (186, 52, 74, 255))
poly(d, seam + below[::-1], (216, 84, 102, 255))
taper(d, bez((512 - 20, y + 19), (512 - 6, y + 23), (512 + 10, y + 22), (512 + 22, y + 17)), 2, 2, 7, fill=(246, 164, 170, 220))
taper(d, seam, 3, 3, 6, fill=(92, 22, 36, 255))
taper(d, bez(right, (right[0] + 6, right[1] - 4), (right[0] + 10, right[1] - 9), (right[0] + 11, right[1] - 14)), 5, 1.5, fill=(92, 22, 36, 255))
c, h = 520 * S, 340 * S
out = img.crop((512 * S - h, c - h, 512 * S + h, c + h)).resize((1024, 1024), Image.LANCZOS)
out.save(os.path.join(OUT, "BrunhildFace01.png"))
bg = Image.new("RGBA", out.size, (244, 204, 172, 255))
bg.alpha_composite(out)
bg.convert("RGB").resize((480, 480)).save(os.path.join(os.path.dirname(OUT), "previews", "BrunhildFace01.png"))
