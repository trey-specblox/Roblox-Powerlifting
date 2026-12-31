"""RUSS SWOLE's singlet (Config/RussSwoleConfig): the pattern of the blue and red singlet in the user's photo (2026-12-31: "make the
singlet a one on one copy"), drawn from measurements of it, with CENTRAL in the box where the maker's name is.

    python art/scripts/make_russ_singlet.py
-> art/ui/russ/russ_singlet.png       the picture the game wraps round the cloth (MuscleGear.wrapUV; `front`, `back`, `plain` below)
   <scratch>/russ_flat.png            the same laid flat, to hold beside the photo

FLAT: the photo's own units (the photo enlarged 3 times, cut at 130, 60): x 0..1290, the middle at 630; y 30 = the straps' tops.
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "ui", "russ", "russ_singlet.png")
FONT = glob.glob(r"C:/Users/*/AppData/Local/Roblox/Versions/*/content/fonts/Montserrat-Bold.ttf")[0]
RED, NAVY = np.array([214, 16, 40.]), np.array([10, 20, 60.])
MID, HALF, TOP = 630, 690, 30            # the middle, half its width as worn (his chest between the armholes is the photo's blue), the straps' tops
TALL = 1.5                               # a worn singlet is this much shorter for its width than one on a hanger: what must keep its shape is drawn taller
WAIST_ON_BODY = float(os.environ.get("WAIST", 0.60))   # how far down the worn singlet the waist seam is
FLATNESS = 1.45                          # the chest: how much wider than deep
W, H = 1024, 1024
FRONT, BACK, PLAIN = (0, 688), (696, 1008), 1016


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * np.asarray(t)[..., None]


def cloth(X, Y, front=True):
    """The colour at flat place X, Y (arrays)."""
    # the blue: royal at the top, going to a deep navy blue low in the middle
    c = mix(np.array([5, 60, 134.]), np.array([2, 34, 94.]), step(500, 1350, Y - 0.25 * (X - MID)))
    light = mix(np.array([26, 160, 226.]), np.array([60, 180, 240.]), step(800, 1500, Y))
    # upper stripes: straight, rising to the right, brightest on the left strap, gone by the middle; faint ones on the other strap
    s = Y + TALL * (0.46 * (X - 200) + 0.00012 * (X - 200) ** 2)
    gap = 33.0 * TALL
    near = np.abs((s / gap) % 1 - .5) * gap / TALL
    wide = 5.2 - 2.2 * step(250, 1000, s) - 1.4 * step(250, 620, X)
    glow = (1 - 0.72 * step(230, 560, X)) * (1 - step(560, 900, X)) * (1 - step(850, 1330, s))
    glow = np.maximum(glow, 0.5 * (1 - step(520, 800, Y)) * step(660, 900, X))
    a = np.clip(wide + .9 - near, 0, 1.8) / 1.8 * glow
    # lower stripes: an S, steep on the left and flatter on the right, brightest low on the right
    rise = np.polyval(np.polyfit(np.array([60, 200, 330, 450, 560, 680, 800, 930, 1060, 1230]) / 1000,
                                 [-90, 0, 92, 190, 280, 350, 402, 445, 480, 515], 5), X / 1000)
    s2 = Y + rise * 1.3
    gap = 34.0 * TALL
    near = np.abs(((s2 - 1545) / gap) % 1 - .5) * gap / TALL
    wide = 2.3 + 2.6 * step(300, 1060, X) * step(1500, 1900, s2)
    glow = step(1520, 1570, s2) * (0.68 + 0.32 * step(300, 950, X))
    faint = 0.30 * step(1330, 1520, s2) * step(640, 1000, X)      # (the first ones over it, by the letters)
    b = np.clip(wide + .9 - near, 0, 1.8) / 1.8 * np.maximum(glow, faint)
    c = mix(c, light, np.maximum(a, b) * .95)
    # the straps' red tops, the red sides, the navy under the waist seam (it arches up in the middle)
    off = np.abs(X - MID)
    c = np.where((Y < 262 + 0.24 * np.maximum(off - 295, 0))[..., None], RED, c)
    side = 430 + 40 * step(1150, 880, Y)
    c = np.where(((off > side) & (Y > 60))[..., None], RED, c)
    seam = np.where(off < 430, 1545 + 112 * (off / 430.) ** 2, 1657 - 20 * (off - 430) / 100)
    c = np.where((Y > seam)[..., None], NAVY, c)
    c = np.where((np.abs(Y - seam) < 3)[..., None], NAVY * .6, c)
    return c


def marks():
    """The letters, the flag and the maker's box, laid flat; an RGBA picture 2x the flat units."""
    k = 2
    im = Image.new("RGBA", (1290 * k, 1700 * k), (245, 246, 250, 0))
    d = ImageDraw.Draw(im)
    white = (245, 246, 250, 255)
    # USA: x 295..930, y 925..1157
    big = ImageFont.truetype(FONT, 400)
    word = Image.new("L", (1600, 600), 0)
    ImageDraw.Draw(word).text((100, 60), "USA", font=big, fill=255, stroke_width=5, stroke_fill=255)
    word = word.crop(word.getbbox()).resize((635 * k, 232 * k), Image.LANCZOS)
    im.paste(Image.new("RGBA", word.size, white), (295 * k, 925 * k), word)
    # the flag: x 828..998, y 731..824
    x0, y0, w, h = 828 * k, 731 * k, 170 * k, 93 * k
    for i in range(13):
        d.rectangle([x0, y0 + h * i / 13, x0 + w, y0 + h * (i + 1) / 13], fill=(214, 40, 62, 255) if i % 2 == 0 else white)
    cw, ch = w * .4, h * 7 / 13
    d.rectangle([x0, y0, x0 + cw, y0 + ch], fill=(34, 62, 130, 255))
    for r in range(9):
        for q in range(6 if r % 2 == 0 else 5):
            x, y = x0 + cw * ((q + .5) / 6 if r % 2 == 0 else (q + 1) / 6), y0 + ch * (r + .6) / 9.2
            d.ellipse([x - 3, y - 3, x + 3, y + 3], fill=white)
    # the box: x 228..432, y 735..835, square on the left, round on the right
    x0, y0, x1, y1 = 228 * k, 738 * k, 434 * k, 832 * k
    d.rounded_rectangle([x0, y0, x1, y1], 46 * k, fill=(245, 246, 250, 0), outline=white, width=6 * k, corners=(True, True, True, False))
    name = Image.new("L", (1600, 400), 0)
    ImageDraw.Draw(name).text((50, 40), "CENTRAL", font=ImageFont.truetype(FONT, 200), fill=255, stroke_width=6, stroke_fill=255)
    name = name.crop(name.getbbox()).resize((174 * k, 46 * k), Image.LANCZOS)
    im.paste(Image.new("RGBA", name.size, white), (243 * k, 762 * k), name)
    return np.asarray(im).astype(float), k


def with_marks(c, X, Y, tall=1.0):
    m, k = marks()
    # (each kept in shape about its own middle: the letters 1040, the row over them 780; a little higher on him)
    Y = np.where(Y > 852, (Y - 1050) / tall + 1040, (Y - 725) / tall + 780) if tall > 1 else Y
    if tall > 1:   # (and a little nearer the middle: his sleeves come over the edges)
        X = np.where(Y > 852, MID + (X - MID - 8) / 0.86, np.where(X < MID, X - 140, X + 92))
    px, py = np.clip((X * k).astype(int), 0, m.shape[1] - 1), np.clip((Y * k).astype(int), 0, m.shape[0] - 1)
    v = m[py, px]
    return mix(c, v[..., :3], v[..., 3] / 255)


def panel(n, front):
    """`n` columns: the angle round the chest, seam to seam -> flat places by the way along the cloth (an oval chest)."""
    fine = np.linspace(0, np.pi / 2, 400)
    r = 1 / np.sqrt(np.sin(fine) ** 2 / FLATNESS ** 2 + np.cos(fine) ** 2)
    x, z = r * np.sin(fine), r * np.cos(fine)
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(z)))])
    along /= along[-1]
    S = 2
    u = ((np.arange(n * S) + .5) / (n * S) * 2 - 1) * np.pi / 2
    X = MID + np.sign(u) * np.interp(np.abs(u), fine, along) * HALF
    Y = TOP + (np.arange(H * S) + .5) / (H * S) / WAIST_ON_BODY * 1600
    X, Y = np.meshgrid(X, Y)
    c = cloth(X, Y, front)
    if front:
        c = with_marks(c, X, Y, TALL)
    return c.reshape(H, S, n, S, 3).mean(axis=(1, 3))


if __name__ == "__main__":
    img = np.full((H, W, 3), 255.)
    img[:, FRONT[0]:FRONT[1]] = panel(FRONT[1] - FRONT[0], True)
    img[:, BACK[0]:BACK[1]] = panel(BACK[1] - BACK[0], False)
    Image.fromarray(img.round().astype("uint8")).save(OUT)
    if len(sys.argv) > 1:
        X, Y = np.meshgrid(np.arange(0, 1290) + .5, np.arange(0, 1900) + .5)
        flat = with_marks(cloth(X, Y), X, Y)
        Image.fromarray(flat.round().astype("uint8")).save(os.path.join(sys.argv[1], "russ_flat.png"))
