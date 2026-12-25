"""THE MARK of Haruki Senpu (Naruto): three gusts of wind, the top one curling up and over, the bottom one curling under. Our own drawing
(user 2026-12-24: "Change that symbol on headband"; the three blades before it are gone). Used on the headband's plate
(build_senpu_props_01.py) and on the back of his vest (build_gym_looks_01.py), so both always show the same mark.

strokes() -> [(points, widths)]: x to the viewer's right and y up, about 2.7 wide and 1.8 high round (0, 0).
"""
import math


def gust(x0, y0, cx, r0, turns, up, wide):
    """A line from (x0, y0) to under/over (cx, ...) that curls in on itself: up = 1 curls up, -1 down."""
    pts = [(x0 + (cx - x0) * k / 16, y0 + 0.05 * up * math.sin(math.pi * k / 16)) for k in range(16)]
    cy = y0 + up * r0
    for k in range(47):
        t = k / 46
        a = -math.pi / 2 + t * 2 * math.pi * turns
        r = r0 * (1 - 0.80 * t ** 1.15)
        pts.append((cx + r * math.cos(a), cy + up * r * math.sin(a)))
    n = len(pts) - 1
    return pts, [wide * (0.10 + 0.90 * min(1, 3.2 * i / n)) * (1 - 0.45 * max(0, i / n - 0.5) * 2) for i in range(n + 1)]


def strokes():
    long = [(-0.95 + 2.25 * i / 20, 0.0 + 0.035 * math.sin(i / 20 * 2 * math.pi)) for i in range(21)]
    return [gust(-1.40, 0.27, 0.16, 0.33, 1.05, 1, 0.098),                # the big one, curling up and over
            (long, [0.088 * math.sin(math.pi * (0.06 + 0.88 * i / 20)) ** 0.75 for i in range(21)]),
            gust(-1.20, -0.27, 0.66, 0.26, 1.0, -1, 0.090)]              # the small one, curling under


if __name__ == "__main__":                                              # a look at it:  python art/scripts/senpu_mark.py out.png
    import sys

    from PIL import Image, ImageDraw
    S, img = 300, Image.new("L", (760, 520), 205)
    d = ImageDraw.Draw(img)
    for pts, wide in strokes():
        for (x, y), (x2, y2), w, w2 in zip(pts, pts[1:], wide, wide[1:]):
            for i in range(12):
                u = i / 12
                px, py, q = 380 + S * (x + (x2 - x) * u), 260 - S * (y + (y2 - y) * u), S * (w + (w2 - w) * u)
                d.ellipse([px - q, py - q, px + q, py + q], fill=18)
    img.save(sys.argv[1])
