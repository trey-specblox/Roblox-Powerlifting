"""make_ttt_item_icon_01.py: the TTT singlet's item picture (Gear / Inventory / rewards tile, ItemIconConfig).
A singlet's outline (straps, round neck, armholes, short legs) filled with the front of the TTT print
(art/ui/ttt/ttt_wrap.png, made from the user's own picture), with a dark outline and the brown trims.
Run: python -I art/scripts/make_ttt_item_icon_01.py <ttt_wrap.png> <out.png>"""
import sys
from PIL import Image, ImageDraw, ImageFilter
src, out = sys.argv[1], sys.argv[2]
S = 4
W, H = 512, 512
front = Image.open(src).convert("RGB").crop((0, 0, 496, 1024)).resize((300 * S, 470 * S), Image.LANCZOS)
# the singlet's shape (design units, 512 x 512): straps up to the shoulders, a round neck, deep armholes, short legs
shape = [(196, 20), (226, 20), (232, 60), (256, 84), (280, 60), (286, 20), (316, 20), (322, 110), (350, 150),
         (360, 300), (366, 410), (378, 470), (290, 482), (262, 418), (250, 418), (222, 482), (134, 470), (146, 410),
         (152, 300), (162, 150), (190, 110)]
pts = [(x * S, y * S) for x, y in shape]
mask = Image.new("L", (W * S, H * S), 0)
ImageDraw.Draw(mask).polygon(pts, fill=255)
art = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
art.paste(front, (106 * S, 16 * S))
cloth = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
cloth.paste(art, (0, 0), mask)
# outline: the shape grown, in dark ink, under the cloth; the trims: a thin brown line on the edge
grown = mask.filter(ImageFilter.GaussianBlur(5 * S)).point(lambda a: 255 if a > 8 else 0)
base = Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))
base.paste(Image.new("RGBA", base.size, (16, 12, 10, 255)), (0, 0), grown)
base.alpha_composite(cloth)
ImageDraw.Draw(base).line(pts + pts[:1], fill=(232, 170, 90, 255), width=3 * S)
base = base.resize((W, H), Image.LANCZOS)
base.save(out, optimize=True)
print(out)
