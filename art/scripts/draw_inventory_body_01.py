"""
draw_inventory_body_01.py: the Inventory's EQUIPMENT figure, a smooth lifter silhouette (one shape, one outline).

The old figure was six separate rounded boxes, each with its own outline (UI study: "a crude grey body outline"). This
is the same body in the same place (InventoryMenu's 200x350 outline: head 74,0 52x52; torso 44,58 112x124; arms 8 and
160, 62, 32x124; legs 50 and 104, 188, 46x156), so the slot boxes the user placed on it (singlet on the chest, belt on
the waist, wrist wraps on the wrist, knee sleeves on the knees, bench shirt on the upper arm) still sit where they were,
but drawn as one broad powerlifter: traps, shoulders, a thick waist, thighs.

Output: icon_inventory_body.png, 400x700 (2x the figure), white, soft fill and a clean outline, transparent.
Run: python -I art/scripts/draw_inventory_body_01.py <out folder>
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
K = 8  # draw at 8x the figure's pixels, then scale to 2x
W, H = 200, 350


def P(x, y):
    return (x * K, y * K)


mask = Image.new("L", (W * K, H * K), 0)
d = ImageDraw.Draw(mask)
# head and neck
d.ellipse([P(72, 0), P(128, 54)], fill=255)
d.rounded_rectangle([P(86, 40), P(114, 66)], radius=8 * K, fill=255)
# traps and torso (broad shoulders, thick waist)
d.polygon([P(70, 62), P(130, 62), P(162, 78), P(150, 186), P(50, 186), P(38, 78)], fill=255)
d.ellipse([P(30, 60), P(78, 104)], fill=255)  # shoulders
d.ellipse([P(122, 60), P(170, 104)], fill=255)
# arms (upper arm a little thicker, forearm, fist)
for x0 in (2, 162):  # (out from the torso, so each arm reads apart from the body)
    d.rounded_rectangle([P(x0, 74), P(x0 + 36, 134)], radius=17 * K, fill=255)
    d.rounded_rectangle([P(x0 + 2, 126), P(x0 + 34, 184)], radius=15 * K, fill=255)
    d.ellipse([P(x0 + 1, 170), P(x0 + 35, 202)], fill=255)
# hips and legs (thighs, knees, calves, feet)
d.rounded_rectangle([P(48, 168), P(152, 214)], radius=18 * K, fill=255)
for x0 in (48, 104):
    d.rounded_rectangle([P(x0, 192), P(x0 + 48, 280)], radius=22 * K, fill=255)
    d.rounded_rectangle([P(x0 + 3, 266), P(x0 + 45, 336)], radius=19 * K, fill=255)
    d.rounded_rectangle([P(x0 - 2, 326), P(x0 + 50, 348)], radius=10 * K, fill=255)
# a gap between the legs
d.polygon([P(96, 214), P(104, 214), P(103, 350), P(97, 350)], fill=0)

outline = mask.filter(ImageFilter.MaxFilter(2 * 3 * K // 2 + 1))
inner = mask
img = Image.new("RGBA", mask.size, (0, 0, 0, 0))
img.paste(Image.new("RGBA", mask.size, (255, 255, 255, 150)), (0, 0), outline)  # the outline
img.paste(Image.new("RGBA", mask.size, (0, 0, 0, 0)), (0, 0), inner)  # cut the middle out
fill = Image.new("RGBA", mask.size, (255, 255, 255, 34))
img.alpha_composite(Image.composite(fill, Image.new("RGBA", mask.size, (0, 0, 0, 0)), inner))
img = img.resize((W * 2, H * 2), Image.LANCZOS)
path = os.path.join(OUT, "icon_inventory_body.png")
img.save(path, optimize=True)
print("saved", path, img.size)
