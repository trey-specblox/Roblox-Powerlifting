"""
make_fingerpost_signs_01.py  (performance pass 2026-12-20, user chose "Plan A")

The campus finger posts' arrow boards used two live SurfaceGuis each (front and back, 32 in all) for one line of
fixed text. This draws that same text as a picture per destination, so CampusDressing can paste it on with Decals
(no world screen). It copies the SurfaceGui exactly:
  - board face 6.1 x 1.2 studs (the picture has the same shape, 1016 x 200),
  - text box = the middle 80 % x 70 % (label Position 0.1, 0.15; Size 0.8, 0.7), TextScaled: the biggest size whose
    line fits both ways, centred,
  - Montserrat Heavy (Roblox draws it with content/fonts/Montserrat-Black.ttf), colour 245, 245, 240,
  - clear background.

Run:  python art/scripts/make_fingerpost_signs_01.py
Out:  art/ui/fingerposts/fingerpost_<name>.png  (upload each as a Decal/Image, ids into CampusConfig.FingerpostSigns)
"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "art", "ui", "fingerposts")
W, H = 1016, 200  # 6.1 : 1.2
BOX_W, BOX_H = 0.8 * W, 0.7 * H
INK = (245, 245, 240, 255)
# Roblox's line box is a little tighter than Pillow's ascent + descent: measured from the live labels' TextBounds in
# Studio (ELITE PREP GYM 241 x 32 px, COMMUNITY CENTER 242 x 25 on a 305 x 60 face) = 0.962 of Pillow's.
LINE = 0.962
NAMES = ["ELITE PREP GYM", "COMMUNITY CENTER", "LOCAL MEET", "STATE ARENA", "NATIONALS", "W CHEWS",
         "STRONGMAN BEACH"]  # (CampusConfig.Destinations; no post points at the beach today)


def font_path() -> str:
    found = sorted(glob.glob(os.path.join(os.environ["LOCALAPPDATA"], "Roblox", "Versions", "*", "content", "fonts",
                                          "Montserrat-Black.ttf")), key=os.path.getmtime)
    if not found:
        sys.exit("Montserrat-Black.ttf not found in the Roblox install")
    return found[-1]


def draw(text: str, path: str, ttf: str):
    # biggest size whose line (ascent + descent, like Roblox's TextScaled) fits the box both ways
    size = 4
    while True:
        f = ImageFont.truetype(ttf, size + 1)
        ascent, descent = f.getmetrics()
        if f.getlength(text) > BOX_W or (ascent + descent) * LINE > BOX_H:
            break
        size += 1
    f = ImageFont.truetype(ttf, size)
    ascent, descent = f.getmetrics()
    line_w = f.getlength(text)
    img = Image.new("RGBA", (W, H), (245, 245, 240, 0))  # clear, in the ink's colour so edges don't darken
    d = ImageDraw.Draw(img)
    x = (W - line_w) / 2
    y = (H - (ascent + descent)) / 2
    d.text((x, y), text, font=f, fill=INK)
    img.save(path)
    print(f"{os.path.relpath(path, ROOT)}  size {size}px  width {line_w / W:.3f} of the face (Roblox: see LINE)")


def main():
    os.makedirs(OUT, exist_ok=True)
    ttf = font_path()
    print("font", ttf)
    for name in NAMES:
        draw(name, os.path.join(OUT, "fingerpost_" + name.lower().replace(" ", "_") + ".png"), ttf)


if __name__ == "__main__":
    main()
