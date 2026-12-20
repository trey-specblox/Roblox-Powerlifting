"""make_ttt_print_01.py: the TTT singlet's chest print (GAME_DESIGN §47, user 2026-12-19).

The USER'S OWN picture (References/TTT Singlet/ttt_source_user.png) cropped round the character (the background sign
and its words left out: no text on the singlet), its edges faded into the singlet's main colour so the print has no
hard border on the cloth. Output art/ui/ttt/ttt_print.png (600 x 948), uploaded as a group image.
Run: python -I art/scripts/make_ttt_print_01.py <source> <out.png>
"""
import sys
from PIL import Image, ImageDraw, ImageFilter

src, out = sys.argv[1], sys.argv[2]
MAIN = (28, 20, 16)  # ShopConfig ttt_singlet colours.Black (the singlet's main colour)
im = Image.open(src).convert("RGB")
im = im.crop((180, 40, 880, 1180))  # round the character; the sign (x > 900) and its words stay out
im = im.resize((600, int(600 * im.height / im.width)), Image.LANCZOS)
w, h = im.size
# an oval fade: the picture inside, the singlet colour round the edges
mask = Image.new("L", (w, h), 0)
ImageDraw.Draw(mask).ellipse([w * 0.06, h * 0.03, w * 0.94, h * 0.97], fill=255)
mask = mask.filter(ImageFilter.GaussianBlur(w * 0.07))
base = Image.new("RGB", (w, h), MAIN)
base.paste(im, (0, 0), mask)
base.save(out, optimize=True)
print(out, base.size)
