"""The campus foliage textures, drawn from scratch (no downloads, nothing to license): 2026-12-02, campus redo step 2
(References/Realistic Map Study.md step 18: trees as crowns of leaf cards, not blobs).

    python art/scripts/make_foliage_textures.py art/materials/campus_foliage

Writes (all 1024 x 1024, Roblox's largest image):
  LeafCards.png    RGBA atlas of four 512 squares, alpha = the leaves:
                     top-left  broad-leaf twig A        top-right  broad-leaf twig B
                     bottom-left  dense small leaves (hedges, shrubs)   bottom-right  flowering tuft (flower beds)
  NeedleCards.png  RGBA, two conifer sprays side by side (each 512 wide).
  Bark.png         RGB, tileable bark with deep vertical fissures (the trunks' MaterialVariant).
Each leaf is drawn as a pointed oval with a darker midrib and a light-to-dark fall-off across it, in varied greens,
at twice the size and shrunk (smooth edges).  The game puts the leaf maps on the "*_Leaves" pieces as see-through
SurfaceAppearances (ServerStorage.CampusLooks, made by Rojo: game scripts cannot set AlphaMode).
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(sys.argv[1] if len(sys.argv) > 1 else "art/materials/campus_foliage")
rng = random.Random(1202)
SS = 2  # supersampling


def leaf_sprite(length, width, colour, rib=True):
    """One leaf pointing up (stem at the bottom), RGBA, drawn at SS times and shrunk."""
    L, W = int(length * SS), int(width * SS)
    img = Image.new("RGBA", (W + 4, L + 4), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = []
    for k in range(25):
        t = k / 24  # 0 at the stem, 1 at the tip
        half = (W / 2) * math.sin(math.pi * t) ** 0.8 * (1 - 0.25 * t)
        pts.append((W / 2 + 2 + half, L + 2 - t * L))
    pts += [(W + 4 - x, y) for x, y in reversed(pts)]
    d.polygon(pts, fill=colour + (255,))
    # light-to-dark across the leaf, a lighter midrib and two faint veins each side
    a = np.asarray(img).astype(np.float32)
    xs = np.abs(np.arange(a.shape[1]) - a.shape[1] / 2) / (a.shape[1] / 2)
    shade = 1.08 - 0.3 * xs[None, :] ** 1.5
    ys = np.linspace(0.85, 1.05, a.shape[0])[:, None]
    a[..., :3] *= (shade * ys)[..., None]
    img = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if rib:
        d = ImageDraw.Draw(img)
        light = tuple(min(255, int(c * 1.25)) for c in colour) + (255,)
        d.line([(W / 2 + 2, L + 2), (W / 2 + 2, L * 0.08)], fill=light, width=max(1, SS))
        for t in (0.3, 0.5, 0.7):
            y = L + 2 - t * L
            for s in (-1, 1):
                d.line([(W / 2 + 2, y), (W / 2 + 2 + s * W * 0.32, y - L * 0.12)], fill=light[:3] + (110,), width=1)
    return img.resize((max(2, (W + 4) // SS), max(2, (L + 4) // SS)), Image.LANCZOS)


GREENS = [(70, 112, 44), (84, 128, 50), (62, 100, 40), (96, 136, 56), (78, 118, 38), (108, 142, 60)]


def green(scale=1.0):
    c = rng.choice(GREENS)
    v = rng.uniform(0.85, 1.12) * scale
    return tuple(max(0, min(255, int(x * v))) for x in c)


def twig_cluster(size, count, seed, leaf_len):
    """A twig from the bottom centre with side shoots, leaves along all of them (as foliage.compose_cluster)."""
    r = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    base, tip = (size * 0.5, size * 0.98), (size * r.uniform(0.42, 0.58), size * 0.08)
    stems = [(base, tip)]
    for _ in range(5):
        t = r.uniform(0.2, 0.85)
        s = (base[0] + (tip[0] - base[0]) * t, base[1] + (tip[1] - base[1]) * t)
        side = r.choice((-1, 1))
        stems.append((s, (s[0] + side * size * r.uniform(0.2, 0.38), s[1] - size * r.uniform(0.08, 0.28))))
    for (x0, y0), (x1, y1) in stems:
        d.line([(x0, y0), (x1, y1)], fill=(80, 62, 46, 255), width=max(2, size // 120))
    for _ in range(count):
        (x0, y0), (x1, y1) = r.choice(stems)
        t = r.uniform(0.08, 1.0)
        px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        out_ang = math.degrees(math.atan2(-(y1 - y0), x1 - x0)) + r.choice((-1, 1)) * r.uniform(25, 80)
        ln = leaf_len * r.uniform(0.75, 1.2)
        leaf = leaf_sprite(ln, ln * r.uniform(0.45, 0.6), green())
        leaf = leaf.rotate(out_ang - 90 + r.uniform(-15, 15), resample=Image.BICUBIC, expand=True)
        reach = max(leaf.size) * 0.42
        cx = int(px + math.cos(math.radians(out_ang)) * reach - leaf.size[0] / 2)
        cy = int(py - math.sin(math.radians(out_ang)) * reach - leaf.size[1] / 2)
        img.alpha_composite(leaf, (max(0, min(size - leaf.size[0], cx)), max(0, min(size - leaf.size[1], cy))))
    return img


def dense_patch(size, seed):
    """Small leaves packed over the square with a ragged edge (a clipped hedge's or a bush's surface)."""
    r = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    for _ in range(900):
        # mostly inside a rounded blob: denser in the middle, ragged at the edge
        ang, dist = r.uniform(0, 2 * math.pi), size * 0.46 * math.sqrt(r.random())
        px, py = size / 2 + math.cos(ang) * dist, size / 2 + math.sin(ang) * dist
        ln = size * r.uniform(0.045, 0.07)
        leaf = leaf_sprite(ln, ln * 0.55, green(0.92), rib=False).rotate(r.uniform(0, 360), resample=Image.BICUBIC,
                                                                          expand=True)
        img.alpha_composite(leaf, (int(px - leaf.size[0] / 2), int(py - leaf.size[1] / 2)))
    return img


FLOWERS = [(236, 96, 150), (248, 206, 64), (170, 126, 226), (246, 246, 240), (240, 120, 70)]


def flower_tuft(size, seed):
    """A tuft of strap leaves rooted along the bottom with flower heads on stalks above (flower beds)."""
    r = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    heads = []
    for _ in range(46):
        root = size * (0.5 + r.gauss(0, 0.16))
        length = size * r.uniform(0.35, 0.7)
        lean = r.uniform(-30, 30) + (root - size / 2) / size * 50
        leaf = leaf_sprite(length, size * r.uniform(0.05, 0.08), green())
        leaf = leaf.rotate(-lean, resample=Image.BICUBIC, expand=True)
        img.alpha_composite(leaf, (int(max(0, min(size - leaf.size[0], root - leaf.size[0] / 2))),
                                   max(0, size - leaf.size[1])))
    colours = r.sample(FLOWERS, 3)
    for _ in range(22):
        x = size * (0.5 + r.gauss(0, 0.2))
        top = size * r.uniform(0.08, 0.4)
        d.line([(x, size * 0.95), (x + r.uniform(-20, 20), top)], fill=(72, 108, 44, 255), width=max(2, size // 200))
        heads.append((x, top, r.choice(colours)))
    for x, y, c in heads:
        rad = size * r.uniform(0.025, 0.04)
        for k in range(6):  # petals round a centre
            a = k * math.pi / 3 + r.uniform(-0.2, 0.2)
            px, py = x + math.cos(a) * rad * 0.8, y + math.sin(a) * rad * 0.8
            shade = r.uniform(0.85, 1.05)
            d.ellipse([px - rad * 0.6, py - rad * 0.6, px + rad * 0.6, py + rad * 0.6],
                      fill=tuple(min(255, int(v * shade)) for v in c) + (255,))
        d.ellipse([x - rad * 0.35, y - rad * 0.35, x + rad * 0.35, y + rad * 0.35], fill=(236, 186, 40, 255))
    return img


def needle_spray(size, seed, shoots=7, base_green=(46, 76, 40)):
    """A conifer spray: a twig with side shoots, each bristling with short needles (as foliage.compose_needles)."""
    r = random.Random(seed)
    img = Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))
    S = size * SS
    d = ImageDraw.Draw(img)
    stems = [((S * 0.5, S * 0.98), (S * r.uniform(0.45, 0.55), S * 0.05))]
    for i in range(shoots):
        t = (i + 1) / (shoots + 1)
        (x0, y0), (x1, y1) = stems[0]
        s = (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)
        side = 1 if i % 2 else -1
        reach = S * 0.42 * (1 - t * 0.6)
        stems.append((s, (s[0] + side * reach, s[1] - reach * r.uniform(0.15, 0.45))))
    needle = S * 0.12
    for (x0, y0), (x1, y1) in stems:
        d.line([(x0, y0), (x1, y1)], fill=(84, 64, 46, 255), width=max(3, S // 150))
        length = math.hypot(x1 - x0, y1 - y0)
        ang = math.atan2(y1 - y0, x1 - x0)
        steps = int(length / (S * 0.0035))
        for k in range(steps):
            t = k / max(1, steps)
            px, py = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            for side in (-1, 1):
                a = ang + side * math.radians(r.uniform(35, 70))
                n = needle * r.uniform(0.6, 1.0) * (1 - 0.4 * t)
                sh = r.uniform(0.75, 1.3)
                col = tuple(min(255, int(c * sh)) for c in base_green) + (255,)
                d.line([(px, py), (px + math.cos(a) * n, py + math.sin(a) * n)], fill=col, width=max(3, S // 170))
    return img.resize((size, size), Image.LANCZOS)


def tileable_noise(n, sx, sy, seed):
    """Smooth random field that wraps at the edges (filtered white noise in frequency space); sx, sy set the blob
    size across and along (sx damps changes across, sy along: big sy = long vertical streaks)."""
    g = np.random.default_rng(seed)
    f = np.fft.fft2(g.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.fftfreq(n)[None, :]
    f *= np.exp(-((fx * sx) ** 2 + (fy * sy) ** 2))
    out = np.real(np.fft.ifft2(f))
    return (out - out.mean()) / (out.std() + 1e-9)


def bark(n=1024):
    ridges = tileable_noise(n, 40, 320, 1)  # long vertical ridges (sizes in pixels)
    cracks = np.abs(tileable_noise(n, 60, 520, 2))  # fissures where it crosses zero
    fine = tileable_noise(n, 6, 40, 3)
    h = 0.5 * ridges - 1.6 * np.exp(-(cracks / 0.3) ** 2) + 0.15 * fine  # narrow deep fissures
    h = (h - h.min()) / (h.max() - h.min())
    base = np.array([118, 98, 82], np.float32)
    dark = np.array([46, 36, 30], np.float32)
    rgb = dark + (base - dark) * h[..., None] ** 0.8
    rgb *= (1 + 0.06 * tileable_noise(n, 200, 200, 4))[..., None]  # patches of slightly different tone
    return Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8))


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    atlas.alpha_composite(twig_cluster(512, 80, 11, 86), (0, 0))
    atlas.alpha_composite(twig_cluster(512, 80, 23, 78), (512, 0))
    atlas.alpha_composite(dense_patch(512, 31), (0, 512))
    atlas.alpha_composite(flower_tuft(512, 41), (512, 512))
    # Fill the see-through pixels with the nearby leaf colour (alpha unchanged), so the edges never fringe dark when
    # Roblox shrinks the map.
    rgb = atlas.convert("RGB")
    filled = rgb.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(6))
    alpha = atlas.split()[3]
    out = Image.composite(rgb, filled, alpha.point(lambda a: 255 if a > 8 else 0))
    out.putalpha(alpha)
    out.save(OUT / "LeafCards.png")
    needles = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    needles.alpha_composite(needle_spray(512, 5, shoots=9).resize((512, 1024), Image.LANCZOS), (0, 0))
    needles.alpha_composite(needle_spray(512, 9, shoots=10, base_green=(40, 70, 44)).resize((512, 1024), Image.LANCZOS),
                            (512, 0))
    rgb = needles.convert("RGB")
    filled = rgb.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(6))
    alpha = needles.split()[3]
    out = Image.composite(rgb, filled, alpha.point(lambda a: 255 if a > 8 else 0))
    out.putalpha(alpha)
    out.save(OUT / "NeedleCards.png")
    bark().save(OUT / "Bark.png")
    print("written", sorted(p.name for p in OUT.iterdir()))


main()
