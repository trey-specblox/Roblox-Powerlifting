"""The Last Eclipse set's shop pictures are black on dark tiles: a soft violet glow is laid behind each piece, tight and pale at its
edge, wide and faint further out. Reads the renders of render_set_icons_01.py from <in folder>, writes art/ui/items/item_ryo_*.png.

    uv run --no-project --with pillow python art/scripts/glow_ryo_icons_01.py <in folder>
"""
import pathlib
import sys

from PIL import Image, ImageChops, ImageFilter

OUT = pathlib.Path(__file__).parents[1] / "ui" / "items"
for name in "belt singlet sleeves wrist_wraps robe mask".split():
    piece = Image.open(pathlib.Path(sys.argv[1]) / f"item_ryo_{name}.png").convert("RGBA")
    room = 70
    big = Image.new("RGBA", (piece.width + 2 * room, piece.height + 2 * room))
    big.alpha_composite(piece, (room, room))
    shape = big.getchannel("A")
    picture = Image.new("RGBA", big.size)
    k = max(big.size) / 1000
    for grow, soft, strength, colour in ((21, 24, 0.75, (104, 84, 255)), (9, 5, 0.95, (176, 164, 255))):
        halo = shape.filter(ImageFilter.MaxFilter(int(grow * k) // 2 * 2 + 1)).filter(ImageFilter.GaussianBlur(soft * k))
        layer = Image.new("RGBA", big.size, colour + (0,))
        layer.putalpha(halo.point(lambda a: int(a * strength)))
        picture.alpha_composite(layer)
    picture.alpha_composite(big)
    # (the piece itself a little lighter in its darkest parts, so its folds are seen)
    lift = big.convert("RGB").point(lambda c: int(255 * (c / 255) ** 0.82))
    lifted = lift.convert("RGBA")
    lifted.putalpha(shape)
    picture.alpha_composite(lifted)
    picture.crop(picture.getbbox()).save(OUT / f"item_ryo_{name}.png")
