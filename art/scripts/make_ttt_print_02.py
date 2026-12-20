"""make_ttt_print_02.py: the TTT singlet's ALL-OVER print (GAME_DESIGN §47, user 2026-12-19: "I want the ttt singlet to
have like the design all around like the whole thing recolored ... not like the chest singlet where it's just a black
singlet with a photo"). Made from the USER'S OWN picture (References/TTT Singlet/ttt_source_user.png); nothing drawn.

One 1024 x 1024 texture, read by MuscleGear.wrapUV:
  x    0 ..  496   the FRONT: the character in his night scene (the sign and its words left out: no text)
  x  512 .. 1008   the BACK: the rest of the scene (street lamp, house, road), mirrored so it runs on from the front
  x 1008 .. 1024   plain white: the trims sample it and keep their own colour
Each panel's left and right edges fade into the dark body colour, so the side seams (where front meets back) blend.
Run: python -I art/scripts/make_ttt_print_02.py <source> <out.png>
"""
import sys
from PIL import Image, ImageOps

src, out = sys.argv[1], sys.argv[2]
DARK = (28, 20, 16)
SIZE = 1024
PANEL_W = 496
src_im = Image.open(src).convert("RGB")


def panel(box, mirror=False):
    im = src_im.crop(box).resize((PANEL_W, SIZE), Image.LANCZOS)
    if mirror:
        im = ImageOps.mirror(im)
    # fade the left and right edges into the dark body colour (the side seams)
    fade = Image.new("L", im.size, 255)
    px = fade.load()
    edge = 60
    for x in range(PANEL_W):
        t = min(x, PANEL_W - 1 - x)
        a = 255 if t >= edge else int(255 * (t / edge) ** 1.5)
        for y in range(SIZE):
            px[x, y] = a
    base = Image.new("RGB", im.size, DARK)
    base.paste(im, (0, 0), fade)
    return base


atlas = Image.new("RGB", (SIZE, SIZE), DARK)
atlas.paste(panel((380, 0, 900, 1180)), (0, 0))                 # front: him, centred on his middle (x 640; the sign at x > 905 left out)
atlas.paste(panel((0, 0, 292, 1180), mirror=True), (512, 0))    # back: lamp, house, road (left of him: x < 300)
atlas.paste(Image.new("RGB", (16, SIZE), (255, 255, 255)), (1008, 0))
atlas.save(out, optimize=True)
print(out, atlas.size)
