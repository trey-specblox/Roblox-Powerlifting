# Coach faces, VERSION 03 (2026-12-01): face decals for the coaches' STANDARD Roblox heads (the user moved the coaches
# to standard heads so catalog hair fits), drawn in the style of the user's reference faces: heavy tapered upper
# lids with a flick, coloured irises with a highlight, thick tapered brows, a small nose line, an expressive mouth.
#   python art/scripts/make_coach_faces_03.py            -> art/images/CoachFace03_<Coach>.png (1024 x 1024, transparent)
# The decal covers the head's whole front face (Decal.Face = Front); features sit in the middle like a Roblox face.
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw, ImageFilter

ROOT = r"D:\Powerlifting Roblox"
OUT = os.path.join(ROOT, "art", "images")
S = 4                      # supersampling
N = 1024 * S
INK = (28, 20, 18, 255)


def P(x, y):
    return (x * S, y * S)


def bez(p0, p1, p2, p3, n=48):
    pts = []
    for i in range(n + 1):
        t = i / n
        a = (1 - t) ** 3
        b = 3 * (1 - t) ** 2 * t
        c = 3 * (1 - t) * t ** 2
        d = t ** 3
        pts.append((a * p0[0] + b * p1[0] + c * p2[0] + d * p3[0], a * p0[1] + b * p1[1] + c * p2[1] + d * p3[1]))
    return pts


def taper(draw, pts, w0, w1, wmid=None, fill=INK):
    """A stroke along pts whose width goes w0 -> (wmid) -> w1 (px at 1024 scale)."""
    n = len(pts)
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        t = i / (n - 1)
        if wmid is None:
            w = w0 + (w1 - w0) * t
        else:
            w = (w0 + (wmid - w0) * (t / 0.5)) if t < 0.5 else (wmid + (w1 - wmid) * ((t - 0.5) / 0.5))
        x0, y0 = pts[max(i - 1, 0)]
        x1, y1 = pts[min(i + 1, n - 1)]
        dx, dy = x1 - x0, y1 - y0
        L = math.hypot(dx, dy) or 1.0
        nx, ny = -dy / L, dx / L
        left.append(P(x + nx * w / 2, y + ny * w / 2))
        right.append(P(x - nx * w / 2, y - ny * w / 2))
    draw.polygon(left + right[::-1], fill=fill)


def poly(draw, pts, fill):
    draw.polygon([P(*p) for p in pts], fill=fill)


def eye(img, cx, cy, side, w, h, iris_rgb, look=(0.0, 0.0), lid=0.0, tilt=0.0, lash=True):
    """side = -1 (viewer's left) / +1; lid = 0..1 how far the upper lid comes down (heavy-lidded look);
    tilt raises the outer corner (+) or lowers it (-)."""
    d = ImageDraw.Draw(img)
    inner = (cx - side * w / 2, cy + h * 0.10)
    outer = (cx + side * w / 2, cy - h * 0.10 - tilt * h)
    top_y = cy - h * (0.55 - 0.5 * lid)
    upper = bez(inner, (cx - side * w * 0.25, top_y), (cx + side * w * 0.30, top_y - h * 0.05), outer)
    lower = bez(inner, (cx - side * w * 0.20, cy + h * 0.55), (cx + side * w * 0.25, cy + h * 0.50), outer)
    # sclera (between the lids)
    mask = Image.new("L", img.size, 0)
    ImageDraw.Draw(mask).polygon([P(*p) for p in upper + lower[::-1]], fill=255)
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ld = ImageDraw.Draw(layer)
    ld.rectangle([0, 0, N, N], fill=(250, 246, 236, 255))
    r = h * 0.68
    ix, iy = cx + look[0] * w * 0.18, cy + h * 0.06 + look[1] * h * 0.2
    ld.ellipse([P(ix - r, iy - r)[0], P(ix - r, iy - r)[1], P(ix + r, iy + r)[0], P(ix + r, iy + r)[1]], fill=iris_rgb + (255,))
    dark = tuple(int(c * 0.55) for c in iris_rgb)
    ld.ellipse([*P(ix - r, iy - r), *P(ix + r, iy + r)], outline=dark + (255,), width=int(2.2 * S))
    top_shade = Image.new("L", img.size, 0)
    ImageDraw.Draw(top_shade).ellipse([*P(ix - r, iy - r * 1.4), *P(ix + r, iy - r * 0.05)], fill=120)
    top_shade = top_shade.filter(ImageFilter.GaussianBlur(4 * S))
    layer = Image.composite(Image.new("RGBA", img.size, dark + (255,)), layer, ImageChops.multiply(
        top_shade, Image.new("L", img.size, 255)))
    ld = ImageDraw.Draw(layer)
    rp = r * 0.46
    ld.ellipse([*P(ix - rp, iy - rp), *P(ix + rp, iy + rp)], fill=(18, 14, 14, 255))
    hr = r * 0.26
    hx, hy = ix - side * r * 0.25 - r * 0.15, iy - r * 0.38
    ld.ellipse([*P(hx - hr, hy - hr), *P(hx + hr, hy + hr)], fill=(255, 255, 255, 255))
    # a soft shadow under the upper lid
    shadow = Image.new("L", img.size, 0)
    taper(ImageDraw.Draw(shadow), [(x, y + h * 0.10) for x, y in upper], h * 0.25, h * 0.25, fill=110)
    shadow = shadow.filter(ImageFilter.GaussianBlur(3 * S))
    layer = Image.composite(Image.new("RGBA", img.size, (60, 40, 40, 255)), layer, shadow)
    img.paste(layer, (0, 0), ImageChops.multiply(mask, Image.new("L", img.size, 255)))
    # lids
    taper(d, upper, 4.0, 9.0, 17.0)
    if lash:                                       # the flick at the outer corner
        ox, oy = outer
        taper(d, bez((ox - side * w * 0.04, oy + h * 0.02), (ox + side * w * 0.08, oy - h * 0.02),
                     (ox + side * w * 0.15, oy - h * 0.10), (ox + side * w * 0.22, oy - h * 0.24)), 10.0, 1.0)
    taper(d, lower[len(lower) // 3:], 1.0, 5.0, 3.0)
    # crease above the lid
    crease = bez((cx - side * w * 0.30, top_y - h * 0.05), (cx - side * w * 0.05, top_y - h * 0.30),
                 (cx + side * w * 0.30, top_y - h * 0.28), (cx + side * w * 0.48, cy - h * 0.40 - tilt * h))
    taper(d, crease, 1.0, 1.0, 2.6, fill=(70, 45, 35, 200))


def brow(img, x0, y0, x1, y1, arch, w0, w1, col=INK):
    d = ImageDraw.Draw(img)
    mx = (x0 + x1) / 2
    pts = bez((x0, y0), (x0 + (x1 - x0) * 0.3, y0 - arch), (x0 + (x1 - x0) * 0.7, y1 - arch * 0.8), (x1, y1))
    taper(d, pts, w0 * 1.25, 2.5, w0 * 1.05, fill=col)


def nose(img, cx, cy, size=1.0):
    d = ImageDraw.Draw(img)
    taper(d, bez((cx - 6 * size, cy - 50 * size), (cx - 10 * size, cy - 25 * size), (cx - 16 * size, cy - 8 * size),
                 (cx - 10 * size, cy + 6 * size)), 1.5, 3.5, fill=(80, 50, 38, 230))
    taper(d, bez((cx - 18 * size, cy + 6 * size), (cx - 12 * size, cy + 12 * size), (cx - 4 * size, cy + 10 * size),
                 (cx + 2 * size, cy + 6 * size)), 4.0, 1.5, fill=(60, 38, 30, 255))
    taper(d, bez((cx + 10 * size, cy + 4 * size), (cx + 16 * size, cy + 10 * size), (cx + 22 * size, cy + 8 * size),
                 (cx + 24 * size, cy + 2 * size)), 1.5, 3.5, fill=(60, 38, 30, 255))


def grin(img, cx, cy, w, h, teeth=True, skew=0.0, tongue=True):
    """An open grin: dark outline, upper teeth, a mouth interior; skew raises the right side (smirk)."""
    d = ImageDraw.Draw(img)
    l, r = (cx - w / 2, cy - h * 0.15 - skew * h), (cx + w / 2, cy - h * 0.15 + skew * h)
    top = bez(l, (cx - w * 0.25, cy + h * 0.05), (cx + w * 0.25, cy + h * 0.05 + skew * h * 0.3), r)
    bot = bez(l, (cx - w * 0.28, cy + h * 1.05), (cx + w * 0.28, cy + h * 1.05 + skew * h * 0.3), r)
    shape = top + bot[::-1]
    poly(d, shape, (70, 22, 26, 255))
    if tongue:
        tg = bez((cx - w * 0.22, cy + h * 0.85), (cx - w * 0.10, cy + h * 0.55), (cx + w * 0.12, cy + h * 0.55),
                 (cx + w * 0.24, cy + h * 0.85))
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).polygon([P(*p) for p in shape], fill=255)
        t = Image.new("RGBA", img.size, (0, 0, 0, 0))
        ImageDraw.Draw(t).polygon([P(*p) for p in tg + [(cx + w * 0.3, cy + h * 1.3), (cx - w * 0.3, cy + h * 1.3)]],
                                  fill=(200, 80, 80, 255))
        img.paste(t, (0, 0), ImageChops.multiply(mask, t.split()[3]))
    if teeth:
        mask = Image.new("L", img.size, 0)
        ImageDraw.Draw(mask).polygon([P(*p) for p in shape], fill=255)
        t = Image.new("RGBA", img.size, (0, 0, 0, 0))
        band = [(x, y + h * 0.38) for x, y in top]
        ImageDraw.Draw(t).polygon([P(*p) for p in top + band[::-1]], fill=(250, 248, 240, 255))
        img.paste(t, (0, 0), ImageChops.multiply(mask, t.split()[3]))
    taper(d, top, 3.0, 3.0, 5.5)
    taper(d, bot[6:-6], 1.5, 1.5, 3.0, fill=(60, 30, 28, 220))
    for (x, y), s in ((l, -1), (r, 1)):                      # dimples at the corners
        taper(d, bez((x, y), (x + s * 8, y - 4), (x + s * 12, y + 4), (x + s * 10, y + 14)), 3.5, 1.0)


def smile(img, cx, cy, w, curve, skew=0.0, lip=True):
    d = ImageDraw.Draw(img)
    l, r = (cx - w / 2, cy - curve - skew * curve), (cx + w / 2, cy - curve + skew * curve)
    line = bez(l, (cx - w * 0.2, cy + curve * 0.5), (cx + w * 0.2, cy + curve * 0.5 + skew * curve * 0.3), r)
    taper(d, line, 2.0, 2.5, 6.0)
    if lip:
        taper(d, bez((cx - w * 0.18, cy + curve + 14), (cx - w * 0.06, cy + curve + 22), (cx + w * 0.06, cy + curve + 22),
                     (cx + w * 0.18, cy + curve + 14)), 1.0, 1.0, 3.0, fill=(110, 65, 50, 200))
    for (x, y), s in ((l, -1), (r, 1)):
        taper(d, bez((x, y), (x + s * 6, y - 6), (x + s * 9, y - 2), (x + s * 9, y + 6)), 3.0, 1.0)


def soft(img, pts, w, rgba, blur):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    taper(ImageDraw.Draw(layer), pts, w, w, fill=rgba)
    layer = layer.filter(ImageFilter.GaussianBlur(blur * S))
    img.alpha_composite(layer)


def face(coach):
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    if coach == "Squatavious":        # hyped, always fired up: big open grin, wide eyes, raised brows
        for s in (-1, 1):
            eye(img, 512 + s * 125, 470, s, 158, 88, (60, 145, 235), look=(0, -0.1), lid=0.0, tilt=0.20)
            brow(img, 512 + s * 50, 372, 512 + s * 215, 345, 30, 22, 7)
        nose(img, 512, 580)
        grin(img, 512, 640, 240, 96)
    elif coach == "Benchamin":       # cocky bench guy: half-lidded eyes, one brow up, a smirk
        eye(img, 512 - 125, 480, -1, 156, 80, (115, 72, 40), look=(0.25, 0), lid=0.45, tilt=0.12)
        eye(img, 512 + 125, 476, 1, 156, 80, (115, 72, 40), look=(0.25, 0), lid=0.30, tilt=0.16)
        brow(img, 512 - 48, 410, 512 - 215, 385, 6, 24, 8)
        brow(img, 512 + 48, 395, 512 + 215, 350, 26, 24, 8)
        nose(img, 512, 585)
        smile(img, 520, 655, 150, 12, skew=1.6, lip=False)          # the smirk: one corner pulled up
        taper(ImageDraw.Draw(img), bez((600, 632), (610, 626), (616, 630), (618, 642)), 4.0, 1.0)
    elif coach == "Sumo":            # the calm old master: soft smile, kind eyes, laugh lines, grey brows
        grey = (150, 146, 140, 255)
        for s in (-1, 1):
            eye(img, 512 + s * 118, 488, s, 146, 70, (90, 120, 145), look=(0, 0.1), lid=0.35, tilt=-0.02)
            brow(img, 512 + s * 45, 400, 512 + s * 205, 404, 20, 26, 10, col=grey)
            for k in range(2):                        # crow's feet (laugh lines)
                taper(ImageDraw.Draw(img), bez((512 + s * 212, 470 + k * 22), (512 + s * 224, 468 + k * 26),
                      (512 + s * 232, 472 + k * 30), (512 + s * 236, 480 + k * 32)), 3.0, 0.8, fill=(110, 70, 52, 210))
        nose(img, 512, 590, 1.1)
        smile(img, 512, 665, 150, 16)
    else:                            # the Gym Owner (the user's coach): big friendly grin, warm eyes
        for s in (-1, 1):
            eye(img, 512 + s * 122, 476, s, 152, 78, (100, 66, 40), look=(0, 0), lid=0.22, tilt=0.08)
            brow(img, 512 + s * 48, 388, 512 + s * 212, 372, 22, 24, 8)
        nose(img, 512, 580)
        grin(img, 512, 642, 220, 70, tongue=False)
    # the features fill the face like the reference faces: the middle 680 px are scaled up to the whole decal
    c, h = 520 * S, 340 * S
    out = img.crop((512 * S - h, c - h, 512 * S + h, c + h)).resize((1024, 1024), Image.LANCZOS)
    path = os.path.join(OUT, "CoachFace03_%s.png" % coach)
    out.save(path)
    return path


if __name__ == "__main__":
    for c in (sys.argv[1:] or ["Owner", "Squatavious", "Benchamin", "Sumo"]):
        print(face(c))
