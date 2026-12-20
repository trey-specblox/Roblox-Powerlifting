"""
draw_reward_icons_01.py: flat 2D pictures for the Daily Rewards screen, drawn with PIL (like draw_ui_icons_01.py).

User 2026-12-19: the Blender renders were "too ai ... extremely shiny and smooth", then, of the cartoon-shaded renders,
"your making everything into a 3D model when it needs to be like more drawn", and the gift's bow was "just two ovals
and the middle part looks weird". So these are drawn, not rendered: flat colours, a hard darker shade on one side, a
small white shine, and a thick dark outline round every piece, like the game icons in their reference pictures.

  icon_gift.png        a wrapped present seen from the front: red box, wider lid, gold ribbon, and a real bow (two
                       ribbon loops with their inside folds, a knot, two tails with notched ends)
  icon_luck_wheel.png  a prize wheel seen from the front: eight coloured wedges, a gold rim with light bulbs, a hub, a
                       red pointer at the top and a stand
  icon_coins.png       (user 2026-12-19 "Yes do 1": the coin, crate and booster pictures redrawn to match) a stack of
                       gold coins and one standing in front
  icon_gear_crate.png  the CENTRAL gear crate: navy, yellow corner caps, grey bands and latch, CENTRAL on the front
  icon_booster_small/big/huge.png  EXPERIMENT 861 (green test tube in a wooden stand), 862 (blue flask), 863 (gold
                       flask with a crown): flat glass, liquid, cork and the CENTRAL / EXP / +% label

Drawn at 3x and scaled down (smooth edges). Output cropped, at most 512 px.
Run: python -I art/scripts/draw_reward_icons_01.py <out folder> [icon names...]   (no names = all)
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
S = 3  # supersampling
W = H = 1000
INK = (20, 16, 28, 255)
# the gift and wheel (uploaded) were drawn with the slow exact outline; the later icons use the fast one
FAST_OUTLINE = False
WHITE = (255, 255, 255, 255)


def canvas():
    return Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def P(points):
    return [(x * S, y * S) for x, y in points]


def outlined(layer, width):
    """The layer with a dark outline round its shape (a blurred, thresholded copy of its shape: round and fast)."""
    alpha = layer.getchannel("A")
    if FAST_OUTLINE:
        sigma = width * S * 0.5
        soft = alpha.filter(ImageFilter.GaussianBlur(sigma))
        grown = soft.point(lambda a: 0 if a < 3 else min(255, (a - 3) * 40))
        out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
        out.paste(Image.new("RGBA", layer.size, INK), (0, 0), grown)
        out.alpha_composite(layer)
        return out
    k = 2 * width * S + 1
    grown = alpha
    # grow in steps (one big MaxFilter is slow)
    step = 9
    remaining = width * S
    while remaining > 0:
        r = min(remaining, (step - 1) // 2)
        grown = grown.filter(ImageFilter.MaxFilter(2 * r + 1))
        remaining -= r
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", layer.size, INK), (0, 0), grown)
    out.alpha_composite(layer)
    return out


def bezier(p0, p1, p2, p3, n=40):
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        x = u ** 3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t ** 3 * p3[0]
        y = u ** 3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t ** 3 * p3[1]
        pts.append((x, y))
    return pts


def path(*curves):
    """Joins cubic curves (each 4 points) into one closed outline."""
    pts = []
    for c in curves:
        pts.extend(bezier(*c))
    return pts


def mirror(points, cx):
    return [(2 * cx - x, y) for x, y in points]


def rrect(d, box, radius, fill):
    (x0, y0), (x1, y1) = box
    d.rounded_rectangle([x0 * S, y0 * S, x1 * S, y1 * S], radius=radius * S, fill=fill)


def clip_to(layer, shape_layer):
    """`layer` kept only where `shape_layer` is drawn."""
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    alpha = Image.composite(layer.getchannel("A"), Image.new("L", layer.size, 0), shape_layer.getchannel("A"))
    out.paste(layer, (0, 0), alpha)
    return out


def piece(draw_fn, line=14):
    """One outlined piece: draw_fn(draw, layer) paints it; returns the outlined layer."""
    layer = canvas()
    draw_fn(ImageDraw.Draw(layer), layer)
    return outlined(layer, line)


def finish(img, name):
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    box = img.getchannel("A").getbbox()
    img = img.crop(box)
    side = max(img.width, img.height)
    square = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    square.alpha_composite(img, ((side - img.width) // 2, (side - img.height) // 2))
    square.thumbnail((512, 512), Image.LANCZOS)
    path_out = os.path.join(OUT, name)
    square.save(path_out, optimize=True)
    print(name, square.size)


# ---------------------------------------------------------------------------------------------------------- GIFT
# (user 2026-12-19, of the first drawing: "What I mean by everything is every detail, like the triangle thingy on top
# the wheel": no piece may be shaded like a 3D object (no half-dark sides, no facets). Every piece is ONE flat colour;
# only small white highlight strokes, as in a drawn icon.)
RED, RED_LID = (226, 40, 54, 255), (240, 62, 74, 255)
GOLD, GOLD_FOLD = (255, 200, 40, 255), (222, 150, 18, 255)
SHINE = (255, 255, 255, 235)


def stroke(d, points, width):
    """A white highlight stroke with round ends."""
    pts = P(points)
    d.line(pts, fill=SHINE, width=width * S, joint="curve")
    for x, y in (pts[0], pts[-1]):
        r = width * S / 2
        d.ellipse([x - r, y - r, x + r, y + r], fill=SHINE)


def gift():
    base = canvas()
    cx = 500
    body = ((175, 470), (825, 900))
    lid = ((135, 360), (865, 490))

    def draw_body(d, layer):
        rrect(d, body, 26, RED)
        d.rectangle(P([(cx - 62, 470), (cx + 62, 900)]), fill=GOLD)
        stroke(d, [(225, 540), (225, 760)], 16)
    base.alpha_composite(piece(draw_body))

    def draw_lid(d, layer):
        rrect(d, lid, 30, RED_LID)
        d.rectangle(P([(cx - 68, 360), (cx + 68, 490)]), fill=GOLD)
        stroke(d, [(190, 396), (320, 396)], 16)
    base.alpha_composite(piece(draw_lid))

    kx, ky = cx, 342
    tail_r = [(kx + 10, ky + 10), (kx + 70, ky + 4), (kx + 190, ky + 150), (kx + 140, ky + 140), (kx + 120, ky + 182),
              (kx + 28, ky + 40)]
    for pts in (mirror(tail_r, kx), tail_r):
        def draw_tail(d, layer, pts=pts):
            d.polygon(P(pts), fill=GOLD)
        base.alpha_composite(piece(draw_tail, 12))

    loop_r = path(
        ((kx, ky), (kx + 40, ky - 150), (kx + 250, ky - 210), (kx + 270, ky - 90)),
        ((kx + 270, ky - 90), (kx + 285, ky - 10), (kx + 160, ky + 20), (kx, ky)),
    )
    # the loop's opening: a flat darker shape inside it (a drawing of the ribbon's inside, not shading)
    fold_r = path(
        ((kx + 20, ky - 8), (kx + 60, ky - 95), (kx + 165, ky - 120), (kx + 175, ky - 60)),
        ((kx + 175, ky - 60), (kx + 180, ky - 18), (kx + 100, ky - 2), (kx + 20, ky - 8)),
    )
    for flip in (True, False):
        loop = mirror(loop_r, kx) if flip else loop_r
        fold = mirror(fold_r, kx) if flip else fold_r
        sx = -1 if flip else 1

        def draw_loop(d, layer, loop=loop, fold=fold, sx=sx):
            d.polygon(P(loop), fill=GOLD)
            d.polygon(P(fold), fill=GOLD_FOLD)
            stroke(d, [(kx + sx * 170, ky - 150), (kx + sx * 215, ky - 155), (kx + sx * 240, ky - 128)], 12)
        base.alpha_composite(piece(draw_loop, 12))
        line = canvas()
        ImageDraw.Draw(line).line(P(fold + fold[:1]), fill=INK, width=7 * S, joint="curve")
        base.alpha_composite(line)

    def draw_knot(d, layer):
        rrect(d, ((kx - 52, ky - 58), (kx + 52, ky + 42)), 26, GOLD)
        stroke(d, [(kx - 28, ky - 36), (kx - 8, ky - 36)], 11)
    base.alpha_composite(piece(draw_knot, 12))

    finish(base, "icon_gift.png")


# ---------------------------------------------------------------------------------------------------- LUCK WHEEL
WEDGES = [(236, 56, 66, 255), (255, 206, 46, 255), (66, 148, 255, 255), (60, 206, 110, 255)]


def wheel():
    base = canvas()
    cx, cy, R = 500, 440, 330

    def draw_stand(d, layer):
        d.rectangle(P([(cx - 38, cy + 200), (cx + 38, 900)]), fill=GOLD)
        rrect(d, ((cx - 190, 880), (cx + 190, 950)), 34, (58, 60, 74, 255))
    base.alpha_composite(piece(draw_stand))

    def draw_wheel(d, layer):
        d.ellipse(P([(cx - R, cy - R), (cx + R, cy + R)]), fill=GOLD)
        r = R - 46
        d.ellipse(P([(cx - r - 8, cy - r - 8), (cx + r + 8, cy + r + 8)]), fill=INK)
        start = -90 - 22.5
        for i in range(8):
            a0, a1 = start + 45 * i, start + 45 * (i + 1)
            d.pieslice(P([(cx - r, cy - r), (cx + r, cy + r)]), a0, a1, fill=WEDGES[i % 4])
        for i in range(8):
            a = math.radians(start + 45 * i)
            d.line(P([(cx, cy), (cx + r * math.cos(a), cy + r * math.sin(a))]), fill=WHITE, width=9 * S)
        for k in range(16):
            a = math.radians(360 * k / 16 + 11.25)
            bx, by = cx + (R - 20) * math.cos(a), cy + (R - 20) * math.sin(a)
            d.ellipse(P([(bx - 17, by - 17), (bx + 17, by + 17)]), fill=INK)
            d.ellipse(P([(bx - 12, by - 12), (bx + 12, by + 12)]), fill=(255, 250, 220, 255))
        # a white highlight stroke along the upper left of the face
        arc = [(cx + (r - 40) * math.cos(math.radians(a)), cy + (r - 40) * math.sin(math.radians(a))) for a in range(200, 246, 3)]
        stroke(d, arc, 16)
    base.alpha_composite(piece(draw_wheel, 16))

    def draw_hub(d, layer):
        d.ellipse(P([(cx - 62, cy - 62), (cx + 62, cy + 62)]), fill=GOLD)
        d.ellipse(P([(cx - 34, cy - 38), (cx - 12, cy - 16)]), fill=SHINE)
    base.alpha_composite(piece(draw_hub, 12))

    def draw_pointer(d, layer):
        top = cy - R - 70
        d.polygon(P([(cx - 70, top), (cx + 70, top), (cx, cy - R + 70)]), fill=(236, 40, 52, 255))
        stroke(d, [(cx - 44, top + 20), (cx - 18, top + 20)], 11)
    base.alpha_composite(piece(draw_pointer, 13))

    finish(base, "icon_luck_wheel.png")



# ----------------------------------------------------------------------------------------------- COINS, CRATE, BOOSTERS
def font(size):
    """The game's title font (FredokaOne, from the Roblox install), else Arial Black."""
    from PIL import ImageFont
    import glob
    found = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\Versions\*\content\fonts\FredokaOne-Regular.ttf")))
    path_ttf = found[-1] if found else r"C:\Windows\Fonts\ariblk.ttf"
    return ImageFont.truetype(path_ttf, size * S)


def text(d, centre, words, size, fill, outline=0):
    f = font(size)
    x, y = centre
    kw = dict(anchor="mm", font=f, fill=fill)
    if outline:
        kw.update(stroke_width=outline * S, stroke_fill=INK)
    d.text((x * S, y * S), words, **kw)


COIN, COIN_RIM = (255, 204, 44, 255), (232, 160, 20, 255)


def coins():
    base = canvas()

    def coin_side(cx, cy, rx, ry, thick):
        """A coin lying flat: a gold band (its edge) and the top ellipse with an inner ring."""
        def draw(d, layer):
            d.rectangle(P([(cx - rx, cy), (cx + rx, cy + thick)]), fill=COIN_RIM)
            d.ellipse(P([(cx - rx, cy + thick - ry), (cx + rx, cy + thick + ry)]), fill=COIN_RIM)
            d.ellipse(P([(cx - rx, cy - ry), (cx + rx, cy + ry)]), fill=COIN)
            d.ellipse(P([(cx - rx * 0.7, cy - ry * 0.7), (cx + rx * 0.7, cy + ry * 0.7)]), outline=COIN_RIM, width=10 * S)
            stroke(d, [(cx - rx * 0.45, cy - ry * 0.35), (cx - rx * 0.2, cy - ry * 0.5)], 12)
        return piece(draw, 13)

    # the stack (bottom first), then a loose coin on the left, then one standing in front on the right
    for i, (cx, cy) in enumerate([(430, 700), (440, 620), (425, 540), (435, 460)]):
        base.alpha_composite(coin_side(cx, cy, 210, 80, 60))
    base.alpha_composite(coin_side(170, 760, 150, 58, 50))

    def standing(d, layer):
        cx, cy, r = 700, 640, 190
        d.ellipse(P([(cx - r + 30, cy - r), (cx + r + 30, cy + r)]), fill=COIN_RIM)  # its edge, behind
        d.ellipse(P([(cx - r, cy - r), (cx + r, cy + r)]), fill=COIN)
        d.ellipse(P([(cx - r * 0.72, cy - r * 0.72), (cx + r * 0.72, cy + r * 0.72)]), outline=COIN_RIM, width=12 * S)
        text(d, (cx, cy + 6), "C", 210, COIN_RIM)
        stroke(d, [(cx - 120, cy - 60), (cx - 80, cy - 125)], 16)
    base.alpha_composite(piece(standing, 14))
    finish(base, "icon_coins.png")


NAVY, NAVY_LID = (30, 46, 112, 255), (40, 60, 140, 255)
STEEL, CAP = (150, 156, 170, 255), (255, 204, 40, 255)


def crate():
    base = canvas()

    def draw_body(d, layer):
        rrect(d, ((120, 420), (880, 860)), 22, NAVY)
        d.rectangle(P([(120, 560), (880, 600)]), fill=STEEL)  # the band round the middle
        d.rectangle(P([(120, 790), (880, 815)]), fill=CAP)      # a yellow stripe near the bottom
        text(d, (500, 690), "CENTRAL", 110, WHITE)
        for x0, x1 in ((120, 230), (770, 880)):                 # corner caps
            rrect(d, ((x0, 420), (x1, 520)), 18, CAP)
            rrect(d, ((x0, 760), (x1, 860)), 18, CAP)
        rrect(d, ((440, 540), (560, 640)), 14, STEEL)            # the latch
        rrect(d, ((470, 570), (530, 615)), 8, (90, 96, 110, 255))
    base.alpha_composite(piece(draw_body))

    def draw_lid(d, layer):
        # a flat lid, a little wider than the box (not a roof)
        rrect(d, ((95, 280), (905, 430)), 24, NAVY_LID)
        d.rectangle(P([(230, 280), (275, 430)]), fill=STEEL)
        d.rectangle(P([(725, 280), (770, 430)]), fill=STEEL)
        for x0, x1 in ((95, 200), (800, 905)):
            rrect(d, ((x0, 280), (x1, 370)), 18, CAP)
        text(d, (500, 355), "GEAR CRATE", 66, WHITE)
        stroke(d, [(300, 305), (420, 305)], 12)
    base.alpha_composite(piece(draw_lid))
    finish(base, "icon_gear_crate.png")


GLASS = (196, 232, 250, 255)
CORK = (196, 132, 72, 255)


def label(d, cx, cy, w, h, band, exp, pct, crown=False):
    rrect(d, ((cx - w / 2, cy - h / 2), (cx + w / 2, cy + h / 2)), 14, WHITE)
    rrect(d, ((cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2 + h * 0.26)), 14, band)
    d.rectangle(P([(cx - w / 2, cy - h / 2 + h * 0.13), (cx + w / 2, cy - h / 2 + h * 0.26)]), fill=band)
    text(d, (cx, cy - h / 2 + h * 0.13), "CENTRAL", int(h * 0.17), WHITE)
    if crown:
        d.polygon(P([(cx - 40, cy - h * 0.02), (cx - 40, cy - h * 0.12), (cx - 20, cy - h * 0.06), (cx, cy - h * 0.14),
                     (cx + 20, cy - h * 0.06), (cx + 40, cy - h * 0.12), (cx + 40, cy - h * 0.02)]), fill=CAP)
    text(d, (cx, cy + h * 0.08), exp, int(h * 0.21), (40, 40, 52, 255))
    text(d, (cx, cy + h * 0.31), pct, int(h * 0.27), band)


def booster(name, liquid, band, exp, pct, shape, crown=False):
    base = canvas()
    if shape == "tube":
        def draw_stand(d, layer):
            rrect(d, ((200, 660), (800, 940)), 20, (150, 92, 50, 255))
            label(d, 500, 800, 520, 240, band, exp, pct)
        def draw_tube(d, layer):
            rrect(d, ((400, 150), (600, 760)), 100, GLASS)
            rrect(d, ((420, 330), (580, 740)), 80, liquid)
            rrect(d, ((380, 100), (620, 210)), 30, CORK)
            for bx, by, br in ((470, 420, 14), (520, 520, 10), (480, 610, 12)):
                d.ellipse(P([(bx - br, by - br), (bx + br, by + br)]), fill=WHITE)
            stroke(d, [(440, 360), (440, 560)], 14)
        base.alpha_composite(piece(draw_tube, 14))
        base.alpha_composite(piece(draw_stand, 14))
    else:
        def draw_flask(d, layer):
            neck = [(430, 150), (570, 150), (570, 380), (840, 840), (160, 840), (430, 380)]
            d.polygon(P(neck), fill=GLASS)
            liquid_top = 500
            # the liquid fills the flask from liquid_top down (the flask's sides at that height)
            def side_x(y):
                t = (y - 380) / (840 - 380)
                return 430 - (430 - 160) * t, 570 + (840 - 570) * t
            lx0, lx1 = side_x(liquid_top)
            d.polygon(P([(lx0 + 14, liquid_top), (lx1 - 14, liquid_top), (826, 826), (174, 826)]), fill=liquid)
            rrect(d, ((400, 90), (600, 190)), 28, CORK)
            for bx, by, br in ((470, 450, 14), (530, 420, 10), (500, 470, 8)):
                d.ellipse(P([(bx - br, by - br), (bx + br, by + br)]), fill=WHITE)
            label(d, 500, 680, 380, 230, band, exp, pct, crown)
            stroke(d, [(400, 450), (290, 690)], 14)
        base.alpha_composite(piece(draw_flask, 15))
    finish(base, name)


def boosters():
    booster("icon_booster_small.png", (70, 220, 100, 255), (40, 170, 80, 255), "EXP 861", "+15%", "tube")
    booster("icon_booster_big.png", (80, 160, 255, 255), (50, 110, 230, 255), "EXP 862", "+30%", "flask")
    booster("icon_booster_huge.png", (255, 196, 60, 255), (236, 120, 30, 255), "EXP 863", "+50%", "flask", crown=True)


ICONS = {"gift": gift, "wheel": wheel, "coins": coins, "crate": crate, "boosters": boosters}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[2:] or list(ICONS)
    for icon_name in names:
        FAST_OUTLINE = icon_name not in ("gift", "wheel")
        ICONS[icon_name]()
