"""
draw_teleport_places_01.py: flat 2D pictures for the TELEPORT menu's places, drawn with PIL (the same look as the bottom
bar's teleport pin, art/scripts/draw_ui_icons_01.py: flat colours, the right half a shade darker, a thick dark outline).

User 2026-11-29: "For the teleport I don't like the text font, can you just have icons, and text".

  icon_place_lobby.png      the gym's front: a pitched red roof, a dumbbell sign in the gable, a blue door, windows
  icon_place_shop.png       a yellow shopping bag with a red CENTRAL label
  icon_place_mockmeet.png   a loaded bar (red, blue, yellow plates) on a wooden platform
  icon_place_localmeet.png  the three referee lights (white) on their black stand
  (user 2026-11-29: "The mock meet should have the barbell icon, the local meet should have the 3 white light icon")
  icon_place_kitchen.png    a frying pan with a steak in it and steam rising (W Chews)

Drawn at 2x and scaled down (smooth edges). Output cropped, at most 512 px.
Run: python -I art/scripts/draw_teleport_places_01.py <out folder>
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
S = 2
W = H = 1000
INK = (14, 14, 20, 255)
WHITE = (250, 250, 250, 255)
FONT = r"C:\Windows\Fonts\impact.ttf"


def canvas():
    return Image.new("RGBA", (W * S, H * S), (0, 0, 0, 0))


def P(points):
    return [(x * S, y * S) for x, y in points]


def box(a, b):
    return P([a, b])


def outlined(layer, width):
    alpha = layer.getchannel("A")
    grown = alpha.filter(ImageFilter.MaxFilter(2 * width * S + 1))
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", layer.size, INK), (0, 0), grown)
    out.alpha_composite(layer)
    return out


def shade_right(layer, x, _colour_of=None):
    """Darkens the part of `layer` right of x a shade (two flat tones, the pin's look)."""
    r, g, b, a = layer.split()
    dark = Image.merge("RGBA", tuple(ch.point(lambda v: int(v * 0.78)) for ch in (r, g, b)) + (a,))
    mask = Image.new("L", layer.size, 0)
    ImageDraw.Draw(mask).rectangle([int(x * S), 0, layer.width, layer.height], fill=255)
    layer.paste(dark, (0, 0), mask)


darker = None


def finish(img, name):
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    img = img.crop(img.getchannel("A").getbbox())
    img.thumbnail((512, 512), Image.LANCZOS)
    path = os.path.join(OUT, name)
    img.save(path, optimize=True)
    print(name, img.size)


def glow(base, layer, radius, strength=1):
    g = layer.filter(ImageFilter.GaussianBlur(radius * S))
    for _ in range(strength):
        base.alpha_composite(g)


# ---------------------------------------------------------------- LOBBY: the gym's front
def lobby():
    base = canvas()
    ground = canvas()
    ImageDraw.Draw(ground).rounded_rectangle(box((110, 880), (890, 945)), radius=24 * S, fill=(90, 190, 90, 255))
    base.alpha_composite(outlined(ground, 10))
    house = canvas()
    d = ImageDraw.Draw(house)
    d.rectangle(box((210, 470), (790, 900)), fill=(240, 232, 214, 255))  # walls
    d.rectangle(box((250, 580), (370, 700)), fill=(140, 210, 255, 255))  # windows
    d.rectangle(box((630, 580), (750, 700)), fill=(140, 210, 255, 255))
    d.rounded_rectangle(box((415, 640), (585, 900)), radius=14 * S, fill=(40, 120, 220, 255))  # door
    shade_right(house, 500, darker)
    d = ImageDraw.Draw(house)
    d.ellipse(box((548, 760), (572, 784)), fill=(255, 205, 50, 255))  # handle
    for x0 in (250, 630):  # window bars
        d.line(P([(x0 + 60, 580), (x0 + 60, 700)]), fill=INK, width=8 * S)
        d.line(P([(x0, 640), (x0 + 120, 640)]), fill=INK, width=8 * S)
    d.line(P([(500, 640), (500, 900)]), fill=INK, width=8 * S)  # double door
    house = outlined(house, 12)
    base.alpha_composite(house)

    roof = canvas()
    d = ImageDraw.Draw(roof)
    d.polygon(P([(130, 500), (500, 170), (870, 500), (800, 540), (500, 270), (200, 540)]), fill=(222, 52, 62, 255))
    shade_right(roof, 500, darker)
    roof = outlined(roof, 12)
    base.alpha_composite(roof)

    sign = canvas()
    d = ImageDraw.Draw(sign)
    d.ellipse(box((418, 318), (582, 482)), fill=(255, 205, 50, 255))
    sign = outlined(sign, 10)
    d = ImageDraw.Draw(sign)
    d.rectangle(box((440, 392), (560, 408)), fill=INK)  # the dumbbell
    for x0, x1, h in [(442, 462, 34), (468, 482, 24), (518, 532, 24), (538, 558, 34)]:
        d.rounded_rectangle(box((x0, 400 - h), (x1, 400 + h)), radius=4 * S, fill=INK)
    base.alpha_composite(sign)

    finish(base, "icon_place_lobby.png")


# ---------------------------------------------------------------- SHOP: a CENTRAL shopping bag
def shop():
    base = canvas()
    handles = canvas()
    d = ImageDraw.Draw(handles)
    for cx in (390, 610):
        d.arc(box((cx - 95, 190), (cx + 95, 470)), 180, 360, fill=(160, 100, 20, 255), width=34 * S)
    base.alpha_composite(outlined(handles, 9))

    bag = canvas()
    d = ImageDraw.Draw(bag)
    d.polygon(P([(230, 340), (770, 340), (820, 930), (180, 930)]), fill=(255, 198, 40, 255))
    d.rectangle(box((205, 560), (795, 720)), fill=(214, 36, 46, 255))  # the label band
    shade_right(bag, 560, darker)
    bag = outlined(bag, 14)
    d = ImageDraw.Draw(bag)
    d.line(P([(205, 560), (795, 560)]), fill=INK, width=8 * S)
    d.line(P([(196, 720), (804, 720)]), fill=INK, width=8 * S)
    for cx in (390, 610):  # the holes the handles go into
        d.ellipse(box((cx - 22, 380), (cx + 22, 424)), fill=INK)
    font = ImageFont.truetype(FONT, 118 * S)
    text = "CENTRAL"
    w = d.textlength(text, font=font)
    d.text(((500 * S - w / 2), 578 * S), text, font=font, fill=WHITE, stroke_width=4 * S, stroke_fill=INK)
    base.alpha_composite(bag)
    finish(base, "icon_place_shop.png")


# ---------------------------------------------------------------- LOCAL MEET: the three referee lights
def referee_lights():
    base = canvas()
    stand = canvas()
    d = ImageDraw.Draw(stand)
    d.rectangle(box((470, 640), (530, 880)), fill=(70, 74, 86, 255))  # pole
    d.rounded_rectangle(box((300, 860), (700, 930)), radius=20 * S, fill=(70, 74, 86, 255))  # foot
    d.rounded_rectangle(box((70, 300), (930, 680)), radius=60 * S, fill=(30, 32, 40, 255))  # the panel
    shade_right(stand, 500, darker)
    base.alpha_composite(outlined(stand, 14))

    lights = canvas()
    d = ImageDraw.Draw(lights)
    for cx in (220, 500, 780):
        d.ellipse(box((cx - 115, 375), (cx + 115, 605)), fill=WHITE)
    glow(base, lights, 40, 2)
    lights = outlined(lights, 10)
    d = ImageDraw.Draw(lights)
    for cx in (220, 500, 780):  # shine on each
        d.ellipse(box((cx - 75, 405), (cx - 25, 455)), fill=(255, 255, 255, 255))
        d.arc(box((cx - 95, 395), (cx + 95, 585)), 20, 110, fill=(196, 200, 210, 255), width=18 * S)
    base.alpha_composite(lights)
    finish(base, "icon_place_localmeet.png")


# ---------------------------------------------------------------- MOCK MEET: a loaded bar on a platform
def loaded_bar():
    base = canvas()
    platform = canvas()
    d = ImageDraw.Draw(platform)
    d.polygon(P([(150, 760), (850, 760), (960, 910), (40, 910)]), fill=(196, 140, 80, 255))  # wood top
    d.polygon(P([(330, 760), (670, 760), (700, 910), (300, 910)]), fill=(70, 74, 86, 255))  # the rubber middle
    d.rectangle(box((40, 910), (960, 950)), fill=(130, 86, 44, 255))  # front edge
    base.alpha_composite(outlined(platform, 12))

    bar = canvas()
    d = ImageDraw.Draw(bar)
    y = 600
    d.rectangle(box((20, y - 14), (980, y + 14)), fill=(200, 204, 214, 255))  # the bar
    for x0, x1, h, col in [(110, 175, 250, (214, 36, 46)), (180, 235, 210, (40, 110, 220)), (240, 280, 160, (255, 198, 40)),
                           (825, 890, 250, (214, 36, 46)), (765, 820, 210, (40, 110, 220)), (720, 760, 160, (255, 198, 40))]:
        d.rounded_rectangle(box((x0, y - h), (x1, y + h)), radius=14 * S, fill=col + (255,))
    for x0, x1 in [(285, 305), (695, 715)]:  # collars
        d.rounded_rectangle(box((x0, y - 40), (x1, y + 40)), radius=6 * S, fill=(200, 204, 214, 255))
    shade_right(bar, 500, darker)
    bar = outlined(bar, 11)
    d = ImageDraw.Draw(bar)
    for x in (177, 237, 762, 822):  # gaps between the plates
        d.line(P([(x, y - 200), (x, y + 200)]), fill=INK, width=7 * S)
    for x0, x1, h in [(110, 175, 250), (825, 890, 250)]:  # a light stripe on the big plates
        d.line(P([(x0 + 18, y - h + 40), (x0 + 18, y + h - 40)]), fill=(255, 140, 140, 255), width=8 * S)
    base.alpha_composite(bar)
    finish(base, "icon_place_mockmeet.png")


# ---------------------------------------------------------------- KITCHEN: a pan with a steak, steaming
def kitchen():
    base = canvas()
    steam = canvas()
    d = ImageDraw.Draw(steam)
    for x in (380, 500, 620):
        pts = [(x + 34 * math.sin(t / 60 * math.pi), 380 - t * 1.0) for t in range(0, 230, 6)]
        d.line(P(pts), fill=(255, 255, 255, 230), width=26 * S, joint="curve")
    glow(base, steam, 10)
    base.alpha_composite(outlined(steam, 8))

    pan = canvas()
    d = ImageDraw.Draw(pan)
    d.rounded_rectangle(box((780, 560), (985, 640)), radius=36 * S, fill=(150, 70, 40, 255))  # wooden handle
    d.ellipse(box((60, 420), (820, 900)), fill=(70, 74, 86, 255))  # rim
    d.ellipse(box((110, 450), (770, 860)), fill=(38, 40, 48, 255))  # inside
    pan = outlined(pan, 13)
    base.alpha_composite(pan)

    steak = canvas()
    d = ImageDraw.Draw(steak)
    d.ellipse(box((200, 520), (690, 800)), fill=(250, 236, 214, 255))  # the fat edge
    d.ellipse(box((225, 540), (665, 780)), fill=(176, 66, 50, 255))  # the meat
    shade_right(steak, 445, darker)
    steak = outlined(steak, 9)
    d = ImageDraw.Draw(steak)
    for k in range(4):  # grill lines
        x = 300 + k * 95
        d.line(P([(x, 570), (x + 70, 750)]), fill=(70, 26, 20, 255), width=16 * S)
    base.alpha_composite(steak)
    finish(base, "icon_place_kitchen.png")


lobby()
shop()
referee_lights()
loaded_bar()
kitchen()
