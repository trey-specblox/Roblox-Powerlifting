"""
draw_ui_icons_01.py: flat 2D pictures for the bottom menu bar (HudBar), drawn with PIL.

User 2026-11-29: "replace teleport with just a 2d teleport, that 3d model kinda looks weird like a diamond, replace the
emote one with just sillohete of a powerlifting celebration like the photo i sent" (a heavyweight roaring over his
deadlift: fists clenched at the chest, elbows out, wide stance, the loaded bar on the floor in front, chalk in the air).

  icon_hud_teleport.png   a flat map pin over a glowing portal ring, thick dark outline
  icon_hud_emotes.png     a white silhouette of that roar (mouth open), the bar and plates in front, chalk puffs

Drawn at 2x and scaled down (smooth edges). Output cropped, at most 512 px.
Run: python -I art/scripts/draw_ui_icons_01.py <out folder>
"""
import math
import os
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
S = 2  # supersampling
INK = (14, 14, 20, 255)
WHITE = (250, 250, 250, 255)


def canvas(w, h):
    return Image.new("RGBA", (w * S, h * S), (0, 0, 0, 0))


def outlined(layer, width):
    """The layer with a dark outline round its shape."""
    alpha = layer.getchannel("A")
    grown = alpha.filter(ImageFilter.MaxFilter(2 * width * S + 1))
    out = Image.new("RGBA", layer.size, (0, 0, 0, 0))
    out.paste(Image.new("RGBA", layer.size, INK), (0, 0), grown)
    out.alpha_composite(layer)
    return out


def finish(img, name):
    img = img.resize((img.width // S, img.height // S), Image.LANCZOS)
    box = img.getchannel("A").getbbox()
    img = img.crop(box)
    img.thumbnail((512, 512), Image.LANCZOS)
    path = os.path.join(OUT, name)
    img.save(path, optimize=True)
    print(name, img.size)


def limb(d, a, b, width, fill):
    """A thick limb from a to b with round ends."""
    a = (a[0] * S, a[1] * S)
    b = (b[0] * S, b[1] * S)
    w = width * S
    d.line([a, b], fill=fill, width=int(w))
    for p in (a, b):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=fill)


def P(points):
    return [(x * S, y * S) for x, y in points]


# ---------------------------------------------------------------- TELEPORT: a flat pin over a portal ring
def teleport():
    W, H = 1000, 1000
    base = canvas(W, H)
    # the portal ring (light blue, glowing)
    ring = canvas(W, H)
    rd = ImageDraw.Draw(ring)
    rd.ellipse(P([(170, 790), (830, 960)]), fill=(60, 200, 255, 255))
    rd.ellipse(P([(250, 815), (750, 935)]), fill=(0, 0, 0, 0))
    glow = ring.filter(ImageFilter.GaussianBlur(28 * S))
    base.alpha_composite(glow)
    base.alpha_composite(outlined(ring, 10))
    # the pin: a circle head and a point down to the ring's middle
    pin = canvas(W, H)
    pd = ImageDraw.Draw(pin)
    cx, cy, r = 500, 360, 270
    pd.ellipse(P([(cx - r, cy - r), (cx + r, cy + r)]), fill=(232, 44, 56, 255))
    # tangent points for the point
    tip = (500, 870)
    ang = math.asin(r / (tip[1] - cy))
    left = (cx - r * math.cos(ang), cy + r * math.sin(ang))
    right = (cx + r * math.cos(ang), cy + r * math.sin(ang))
    pd.polygon(P([left, tip, right]), fill=(232, 44, 56, 255))
    # shading on the right half (flat, two tones)
    shade = canvas(W, H)
    sd = ImageDraw.Draw(shade)
    sd.ellipse(P([(cx - r, cy - r), (cx + r, cy + r)]), fill=(178, 24, 36, 255))
    sd.polygon(P([left, tip, right]), fill=(178, 24, 36, 255))
    mask = canvas(W, H)
    ImageDraw.Draw(mask).rectangle(P([(cx + 10, 0), (W, H)]), fill=(255, 255, 255, 255))
    pin.paste(shade, (0, 0), Image.composite(shade.getchannel("A"), Image.new("L", shade.size, 0), mask.getchannel("A")))
    # the white middle, and a small shine
    pd = ImageDraw.Draw(pin)
    pd.ellipse(P([(cx - 118, cy - 118), (cx + 118, cy + 118)]), fill=WHITE)
    pd.ellipse(P([(cx - 190, cy - 210), (cx - 120, cy - 140)]), fill=(255, 140, 140, 255))
    base.alpha_composite(outlined(pin, 16))
    finish(base, "icon_hud_teleport.png")


# ---------------------------------------------------------------- EMOTES: the roar silhouette
def roar():
    W, H = 1000, 1000
    base = canvas(W, H)
    # chalk in the air round the shins (faint)
    chalk = canvas(W, H)
    cd = ImageDraw.Draw(chalk)
    for x, y, r in [(250, 820, 70), (300, 760, 50), (760, 820, 75), (700, 760, 45), (420, 880, 55), (590, 880, 60),
                    (210, 700, 35), (800, 700, 38)]:
        cd.ellipse(P([(x - r, y - r), (x + r, y + r)]), fill=(255, 255, 255, 70))
    base.alpha_composite(chalk.filter(ImageFilter.GaussianBlur(14 * S)))

    # legs (behind), torso and head, then the arms on top with their own outline so the fists show against the chest
    legs = canvas(W, H)
    d = ImageDraw.Draw(legs)
    for hip, knee, ankle in [((440, 610), (325, 765), (350, 925)), ((560, 610), (675, 765), (650, 925))]:
        limb(d, hip, knee, 118, WHITE)
        limb(d, knee, ankle, 92, WHITE)
    d.ellipse(P([(285, 905), (405, 955)]), fill=WHITE)
    d.ellipse(P([(595, 905), (715, 955)]), fill=WHITE)
    base.alpha_composite(outlined(legs, 9))

    body = canvas(W, H)
    d = ImageDraw.Draw(body)
    d.polygon(P([(385, 640), (615, 640), (680, 370), (320, 370)]), fill=WHITE)
    d.ellipse(P([(370, 540), (630, 670)]), fill=WHITE)  # belly / belt line
    d.polygon(P([(320, 375), (430, 300), (570, 300), (680, 375)]), fill=WHITE)  # traps
    d.rectangle(P([(455, 250), (545, 330)]), fill=WHITE)  # neck
    d.ellipse(P([(418, 128), (582, 300)]), fill=WHITE)  # head, tilted back
    body = outlined(body, 9)
    bd = ImageDraw.Draw(body)
    bd.ellipse(P([(478, 232), (522, 278)]), fill=INK)  # the roar
    bd.line(P([(380, 600), (620, 600)]), fill=INK, width=10 * S)  # the belt
    base.alpha_composite(body)

    arms = canvas(W, H)
    d = ImageDraw.Draw(arms)
    for shoulder, elbow, fist in [((335, 395), (210, 545), (405, 430)), ((665, 395), (790, 545), (595, 430))]:
        limb(d, shoulder, elbow, 92, WHITE)
        limb(d, elbow, fist, 78, WHITE)
        d.ellipse(P([(fist[0] - 56, fist[1] - 56), (fist[0] + 56, fist[1] + 56)]), fill=WHITE)
    base.alpha_composite(outlined(arms, 9))

    # the loaded bar in front, on the floor
    bar = canvas(W, H)
    b = ImageDraw.Draw(bar)
    y = 860
    b.rectangle(P([(40, y - 9), (960, y + 9)]), fill=WHITE)
    for x0, x1 in [(55, 100), (105, 150), (850, 895), (900, 945)]:
        b.rounded_rectangle(P([(x0, y - 140), (x1, y + 140)]), radius=18 * S, fill=WHITE)
    for x0, x1 in [(155, 175), (825, 845)]:  # collars
        b.rounded_rectangle(P([(x0, y - 34), (x1, y + 34)]), radius=6 * S, fill=WHITE)
    bar = outlined(bar, 8)
    # gaps between the plates
    bd = ImageDraw.Draw(bar)
    for x in (102, 897):
        bd.line(P([(x, y - 132), (x, y + 132)]), fill=INK, width=6 * S)
    base.alpha_composite(bar)
    finish(base, "icon_hud_emotes.png")


teleport()
roar()
