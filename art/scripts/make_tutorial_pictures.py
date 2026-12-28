"""The tutorial's own pictures (GAME_DESIGN 52): the big gold arrow (points down) and the floor's chevron, drawn at 4x and
scaled down. The hand and the tick are the UI kit's icons, copied beside them. Run: python art/scripts/make_tutorial_pictures.py"""
from pathlib import Path
import shutil
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "art/ui/tutorial"
KIT = Path("D:/Powerlifting Roblox Extras/RobloxKits/fwjelaa/fwjelaa vault/80 Reference Library/ui-icons/06 Controls & Actions")
INK, TOP, LOW = (12, 12, 16), (255, 232, 120), (246, 166, 24)


def rounded(points, size, grow):
    """A polygon with soft corners: filled, blurred, cut again."""
    m = Image.new("L", size, 0)
    ImageDraw.Draw(m).polygon(points, fill=255)
    m = m.filter(ImageFilter.GaussianBlur(26)).point(lambda v: 255 if v > 127 else 0)
    if grow:
        m = m.filter(ImageFilter.GaussianBlur(grow)).point(lambda v: 255 if v > 10 else 0)
    return m.filter(ImageFilter.GaussianBlur(2))


def arrow():
    s = 1024
    pts = [(360, 120), (664, 120), (664, 500), (870, 500), (512, 900), (154, 500), (360, 500)]
    out = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    out.paste(INK + (255,), (0, 0), rounded(pts, (s, s), 26))
    body = rounded(pts, (s, s), 0)
    grad = Image.new("RGB", (1, s))
    for y in range(s):
        u = min(max((y - 120) / 780, 0), 1)
        grad.putpixel((0, y), tuple(round(a + (b - a) * u) for a, b in zip(TOP, LOW)))
    out.paste(grad.resize((s, s)), (0, 0), body)
    shine = Image.new("L", (s, s), 0)
    ImageDraw.Draw(shine).rounded_rectangle((398, 158, 460, 520), 31, fill=150)
    out.paste((255, 255, 255), (0, 0), shine.filter(ImageFilter.GaussianBlur(4)))
    out.resize((256, 256), Image.LANCZOS).save(OUT / "tutorial_arrow_01.png")


def chevron():
    """Points along +x of the picture's height (the beam's length runs up the picture)."""
    s = 1024
    out = Image.new("RGBA", (s, s), (255, 206, 60, 0))
    m = rounded([(120, 640), (512, 250), (904, 640), (904, 860), (512, 480), (120, 860)], (s, s), 0)
    out.putalpha(m)
    out.resize((256, 256), Image.LANCZOS).save(OUT / "tutorial_chevron_01.png")


OUT.mkdir(parents=True, exist_ok=True)
arrow()
chevron()
for name, to in (("Cursor_Hand_Bold.png", "tutorial_hand_01.png"), ("Check_Bold.png", "tutorial_check_01.png")):
    im = Image.open(KIT / name).convert("RGBA")
    im.thumbnail((256, 256), Image.LANCZOS)
    im.save(OUT / to)
