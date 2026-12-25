"""icon_sheet.py <set>: art/ui/items/item_<set>_*.png side by side on the game's navy, for a look before uploading."""
import glob, os, sys
from PIL import Image
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
files = sorted(glob.glob(os.path.join(ROOT, "art", "ui", "items", f"item_{sys.argv[1]}_*.png")))
sheet = Image.new("RGB", (300 * len(files), 320), (58, 72, 110))
for i, f in enumerate(files):
    im = Image.open(f).convert("RGBA")
    im.thumbnail((280, 300))
    sheet.paste(im, (300 * i + (300 - im.width) // 2, (320 - im.height) // 2), im)
sheet.save(os.path.join(ROOT, "art", "ui", sys.argv[1], "Icons preview.png"))
