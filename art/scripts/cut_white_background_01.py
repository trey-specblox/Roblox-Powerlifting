"""Cuts the plain white background out of generated icons: white connected to the border becomes clear; the soft
edge where white meets the dark outline gets partial see-through by how white it is. Then crops to a square, 512 px."""
import sys, os
from PIL import Image, ImageDraw, ImageFilter, ImageChops

src, dst = sys.argv[1], sys.argv[2]
os.makedirs(dst, exist_ok=True)
for name in sorted(os.listdir(src)):
    if not name.endswith(".png"):
        continue
    im = Image.open(os.path.join(src, name)).convert("RGB")
    w, h = im.size
    marker = im.copy()
    # flood the white from every border pixel that is near white
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1), (w // 2, 0), (w // 2, h - 1), (0, h // 2), (w - 1, h // 2)]:
        if min(marker.getpixel((x, y))) > 225:
            ImageDraw.floodfill(marker, (x, y), (255, 0, 255), thresh=40)
    r, g, b = marker.split()
    bg = Image.eval(ImageChops.multiply(Image.eval(r, lambda v: 255 if v == 255 else 0),
                                        Image.eval(g, lambda v: 255 if v == 0 else 0)), lambda v: v)
    bg = ImageChops.multiply(bg, Image.eval(b, lambda v: 255 if v == 255 else 0))
    alpha = Image.eval(bg, lambda v: 255 - v)
    # soft edge: in a 3 px band next to the background, see-through by whiteness
    band = ImageChops.subtract(alpha, alpha.filter(ImageFilter.MinFilter(7)))
    grey = im.convert("L")
    soft = Image.eval(grey, lambda v: max(0, min(255, int((255 - v) * 255 / 120))))
    alpha = Image.composite(ImageChops.darker(alpha, soft), alpha, band)
    out = im.convert("RGBA")
    out.putalpha(alpha)
    box = alpha.point(lambda v: 255 if v > 20 else 0).getbbox()
    out = out.crop(box)
    side = max(out.width, out.height) + 16
    sq = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    sq.alpha_composite(out, ((side - out.width) // 2, (side - out.height) // 2))
    sq = sq.resize((512, 512), Image.LANCZOS)
    sq.save(os.path.join(dst, name), optimize=True)
    print(name, box)
