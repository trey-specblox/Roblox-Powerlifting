# The coaches' faces from the turnaround sheets (full pass, 2026-11-30; user: the references have friendly
# expressions, the current faces are generic): classic Roblox-style faces, one per coach, drawn as see-through
# pictures for a Decal on the Head's front face (the game clears the default head's own face texture for coaches).
#   Gym Owner     a big, wide friendly smile (the sheet's)
#   Squatavious   a wide open-mouthed hype grin
#   Benchamin     a warm smile, partly under the moustache
#   Sumo          a calm half-smile (one side higher)
# Laid out in head space like make_owner_stubble.py: the decal covers the head's front (1.2 x 1.2 at head scale 1),
# u = x across the face (-0.6..0.6), v = height (+0.6 top .. -0.6 bottom); eyes ~+0.08 up, the mouth ~-0.16.
#   python art/scripts/make_coach_faces_02.py  ->  art/images/CoachFace_<Coach>.png (1024 x 1024, transparent)
import math
import os

from PIL import Image, ImageDraw

ROOT = r"D:\Powerlifting Roblox"
OUT = os.path.join(ROOT, "art", "images")
N = 1024
INK = (18, 16, 18, 255)
MOUTH_IN = (110, 30, 36, 255)
TEETH = (250, 250, 248, 255)


def px(x, z):
    return ((x + 0.6) / 1.2 * N, (0.6 - z) / 1.2 * N)


def eyes(d, z=0.09, dx=0.16, w=0.045, h=0.075):
    for sx in (-1, 1):
        x0, y0 = px(sx * dx - w, z + h)
        x1, y1 = px(sx * dx + w, z - h)
        d.ellipse((x0, y0, x1, y1), fill=INK)
        hx, hy = px(sx * dx - w * 0.35, z + h * 0.45)                    # a small highlight
        d.ellipse((hx - 6, hy - 6, hx + 6, hy + 6), fill=(255, 255, 255, 230))


def arc_smile(d, cx, cz, half_w, depth, thick, lift_right=0.0):
    pts = []
    for i in range(41):
        t = -1 + 2 * i / 40
        x = cx + half_w * t
        z = cz - depth * (1 - t * t) + lift_right * max(t, 0)
        pts.append(px(x, z))
    d.line(pts, fill=INK, width=int(thick * N / 1.2), joint="curve")
    for p in (pts[0], pts[-1]):
        r = thick * N / 1.2 / 2
        d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=INK)


def open_mouth(d, cx, cz, half_w, depth, teeth=True):
    top = [px(cx - half_w + 2 * half_w * i / 30, cz + 0.01 * math.sin(math.pi * i / 30)) for i in range(31)]
    bottom = [px(cx + half_w - 2 * half_w * i / 30, cz - depth * math.sin(math.pi * i / 30)) for i in range(31)]
    d.polygon(top + bottom, fill=MOUTH_IN, outline=INK)
    if teeth:
        t = [px(cx - half_w * 0.8 + 1.6 * half_w * i / 30, cz - 0.004) for i in range(31)]
        tb = [px(cx + half_w * 0.8 - 1.6 * half_w * i / 30, cz - depth * 0.32 * math.sin(math.pi * i / 30) - 0.004)
              for i in range(31)]
        d.polygon(t + tb, fill=TEETH)
    d.line(top + bottom + [top[0]], fill=INK, width=10, joint="curve")


def face(name, draw):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw(d)
    img.save(os.path.join(OUT, "CoachFace_%s.png" % name))
    print("[Faces02] wrote", name)


os.makedirs(OUT, exist_ok=True)
face("Owner", lambda d: (eyes(d), arc_smile(d, 0.0, -0.11, 0.16, 0.07, 0.032)))         # (the sheet: a wide closed smile)
face("Squatavious", lambda d: (eyes(d, h=0.08), open_mouth(d, 0.0, -0.11, 0.20, 0.17)))
face("Benchamin", lambda d: (eyes(d, z=0.10), arc_smile(d, 0.0, -0.13, 0.13, 0.05, 0.028)))
face("Sumo", lambda d: (eyes(d, z=0.10, h=0.065), arc_smile(d, 0.01, -0.14, 0.11, 0.035, 0.024, lift_right=0.03)))
