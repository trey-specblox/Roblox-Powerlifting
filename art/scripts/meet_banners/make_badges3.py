# CENTRAL meet badges, round 3 (user 2026-12-09: "im more focused on the symbol ... you see how The text sits and
# matches with the icon? and you see how there is a unique symbol that represents the city nationals is hosted in? ...
# the background can be a plate but make it a realistic plate"). Host cities chosen by me on "Real US cities (I pick)":
# Local = Philadelphia (Liberty Bell), Regionals = Denver (the Rockies), State = Austin (Texas and its star),
# Nationals = Las Vegas (the welcome-sign shape, starburst and bulbs). Every badge carries the same small CENTRAL
# federation crest on top (as the references carry their federation's). Flat vector art; the banner background is the
# game's own Barbell_02 plates rendered in Blender (plates_render.py -> plates_L.png / plates_R.png).
import math, os

OUT = os.path.dirname(os.path.abspath(__file__))
FONT = "Bahnschrift"


def T(x, y, s, size, fill, stroke=None, sw=0, wdth=75, wght=700, anchor="middle", ls=0, extra=""):
    st = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" paint-order="stroke"' if stroke else ""
    return (f'<text x="{x}" y="{y}" text-anchor="{anchor}" dominant-baseline="central" font-family="{FONT}" '
            f'font-size="{size}" letter-spacing="{ls}" style="font-variation-settings:\'wdth\' {wdth},\'wght\' {wght}" '
            f'fill="{fill}"{st} {extra}>{s}</text>')


def arc_text(pid, cx, cy, r, s, size, fill, top=True, wdth=75, wght=700, ls=4, stroke=None, sw=0):
    d = f"M {cx - r},{cy} A {r},{r} 0 0 1 {cx + r},{cy}" if top else f"M {cx - r},{cy} A {r},{r} 0 0 0 {cx + r},{cy}"
    st = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" paint-order="stroke"' if stroke else ""
    return (f'<path id="{pid}" d="{d}" fill="none"/>'
            f'<text font-family="{FONT}" font-size="{size}" letter-spacing="{ls}" fill="{fill}"{st} '
            f'style="font-variation-settings:\'wdth\' {wdth},\'wght\' {wght}" dominant-baseline="central">'
            f'<textPath href="#{pid}" startOffset="50%" text-anchor="middle">{s}</textPath></text>')


def star(cx, cy, r, fill, stroke=None, sw=0, n=5, inner=0.45, rot=-90):
    pts = []
    for i in range(n * 2):
        rr = r if i % 2 == 0 else r * inner
        a = math.radians(rot + i * 180 / n)
        pts.append(f"{cx + rr * math.cos(a):.1f},{cy + rr * math.sin(a):.1f}")
    st = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" paint-order="stroke"' if stroke else ""
    return f'<polygon points="{" ".join(pts)}" fill="{fill}"{st}/>'


def P(d, fill, ink=None, sw=0, extra=""):
    st = f' stroke="{ink}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"' if ink else ""
    return f'<path d="{d}" fill="{fill}"{st} {extra}/>'


def layered(d, layers):
    out = []
    for col, w in layers[:-1]:
        out.append(f'<path d="{d}" fill="{col}" stroke="{col}" stroke-width="{w}" stroke-linejoin="round"/>')
    out.append(f'<path d="{d}" fill="{layers[-1]}"/>')
    return "".join(out)


def title(x, y, s, size, fill, ink, shadow, sw=18, wdth=68, ls=2, skew=0):
    body = T(x + 7, y + 9, s, size, shadow, ink, sw, wdth=wdth, ls=ls) + T(x, y, s, size, fill, ink, sw, wdth=wdth, ls=ls)
    return f'<g transform="skewX({skew})">{body}</g>' if skew else body


def fed_crest(x, y, s, main, ink, white="#ffffff"):
    """the small CENTRAL federation crest every badge carries on top (like the references' federation mark)"""
    sh = "M -120,-86 L 120,-86 L 120,24 Q 120,104 0,150 Q -120,104 -120,24 Z"
    o = [f'<g transform="translate({x},{y}) scale({s})">', layered(sh, [(ink, 26), (white, 12), white])]
    o.append(f'<clipPath id="fc{int(x)}{int(y)}"><path d="{sh}"/></clipPath><g clip-path="url(#fc{int(x)}{int(y)})">'
             + "".join(f'<rect x="-130" y="{40 + i * 26}" width="260" height="13" fill="{main}"/>' for i in range(5)) + '</g>')
    o.append(P("M -120,-34 L 120,-34 L 120,24 L -120,24 Z", ink))
    o.append(T(0, -5, "CENTRAL", 50, white, wdth=88, wght=700, ls=5))
    for i, xx in enumerate((-48, 0, 48)):
        o.append(star(xx, -60, 15, ink))
    # a tiny loaded bar under the band
    o.append(f'<rect x="-70" y="62" width="140" height="10" rx="5" fill="{ink}"/>')
    for sg in (-1, 1):
        o.append(f'<rect x="{sg * 52 - 9}" y="40" width="18" height="54" rx="4" fill="{ink}"/>')
        o.append(f'<rect x="{sg * 72 - 7}" y="48" width="14" height="38" rx="4" fill="{ink}"/>')
    o.append('</g>')
    return "".join(o)


def ribbon(y, half, h, fill, ink, text, tsize, tfill, ls=4, tail=64, fold=22, wdth=85):
    half = max(half, len(text) * (tsize * 0.5 + ls) * 0.52 + 50)
    t = h / 2
    L, R = -half, half
    o = []
    for sg, E in ((-1, L), (1, R)):
        o.append(P(f"M {E - sg * 10},{y - t + fold} L {E + sg * tail},{y - t + fold} L {E + sg * (tail - 30)},{y + fold * 0.5} "
                   f"L {E + sg * tail},{y + t + fold} L {E - sg * 10},{y + t + fold} Z", fill, ink, 10))
        o.append(P(f"M {E - sg * 10},{y + t} L {E - sg * 40},{y + t + fold} L {E - sg * 40},{y + t} Z", ink))
    o.append(f'<rect x="{L}" y="{y - t}" width="{2 * half}" height="{h}" fill="{fill}" stroke="{ink}" stroke-width="10" stroke-linejoin="round"/>')
    o.append(T(0, y + 2, text, tsize, tfill, wdth=wdth, wght=700, ls=ls))
    return "".join(o)


# ------------------------------------------------------------------------------------------------ NATIONALS: LAS VEGAS

def badge_nationals(c):
    INK, PU, DP, GD, WH, RD = c["ink"], c["main"], c["deep"], c["gold"], c["white"], c["red"]
    o = []
    # the starburst behind the sign's top point
    o.append(star(0, -330, 250, INK, n=8, inner=0.2, rot=-90))
    o.append(star(0, -330, 230, GD, INK, 12, n=8, inner=0.2, rot=-90))
    o.append(star(0, -330, 140, WH, INK, 9, n=8, inner=0.22, rot=-67.5))
    sign = "M -490,0 Q -340,-210 0,-300 Q 340,-210 490,0 Q 340,220 0,370 Q -340,220 -490,0 Z"
    o.append(layered(sign, [(INK, 48), (GD, 30), (INK, 8), DP]))
    # the bulbs round the rim
    for i in range(46):
        tt = i / 46
        # sample the sign outline (4 quadratic sides), slightly inside
        side = int(tt * 4); u = tt * 4 - side
        pts = [(-490, 0), (0, -300), (490, 0), (0, 370)]
        ctr = [(-340, -210), (340, -210), (340, 220), (-340, 220)]
        a, b, cc = pts[side], pts[(side + 1) % 4], ctr[side]
        x = (1 - u) ** 2 * a[0] + 2 * (1 - u) * u * cc[0] + u * u * b[0]
        y = (1 - u) ** 2 * a[1] + 2 * (1 - u) * u * cc[1] + u * u * b[1]
        x *= 0.955; y *= 0.935
        o.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="9" fill="{WH if i % 2 else GD}" stroke="{INK}" stroke-width="4"/>')
    o.append(T(0, -176, "WELCOME TO THE", 38, GD, wdth=95, wght=700, ls=10))
    # NATIONALS: each letter on its own round coin, like the famous sign's lettering
    word = "NATIONALS"
    for i, ch in enumerate(word):
        x = (i - (len(word) - 1) / 2) * 92
        o.append(f'<circle cx="{x}" cy="-92" r="46" fill="{WH}" stroke="{INK}" stroke-width="9"/>')
        o.append(f'<circle cx="{x}" cy="-92" r="37" fill="none" stroke="{RD}" stroke-width="4"/>')
        o.append(T(x, -90, ch, 62, RD, wdth=80, wght=700))
    o.append(P("M -380,-18 L 380,-18 L 360,52 L -360,52 Z", RD, INK, 10))
    o.append(T(0, 18, "POWERLIFTING CHAMPIONSHIPS", 38, WH, wdth=80, wght=700, ls=3))
    o.append(T(0, 108, "LAS VEGAS", 104, WH, INK, 14, wdth=70, wght=700, ls=8))
    o.append(T(0, 180, "★  NEVADA  ★", 40, GD, wdth=95, wght=700, ls=12))
    o.append(T(0, 244, "20 · 27", 44, WH, wdth=90, wght=700, ls=8))
    o.append(fed_crest(0, -420, 0.56, PU, INK))
    return "".join(o)


# ------------------------------------------------------------------------------------------------ STATE: AUSTIN, TEXAS

TEXAS = [(-103.04, 36.50), (-100.00, 36.50), (-100.00, 34.56), (-99.2, 34.4), (-98.6, 34.15), (-98.0, 34.0), (-97.2, 33.85),
         (-96.5, 33.8), (-95.8, 33.85), (-95.2, 33.9), (-94.5, 33.6), (-94.04, 33.55), (-94.04, 33.02), (-94.05, 32.0),
         (-93.9, 31.3), (-93.7, 30.7), (-93.75, 30.1), (-93.84, 29.72), (-94.3, 29.55), (-94.75, 29.35), (-95.15, 29.05),
         (-95.6, 28.75), (-96.4, 28.35), (-96.85, 28.05), (-97.2, 27.7), (-97.4, 27.25), (-97.4, 26.9), (-97.3, 26.45),
         (-97.15, 25.95), (-97.45, 25.88), (-97.8, 26.05), (-98.3, 26.15), (-98.8, 26.3), (-99.15, 26.55), (-99.3, 27.0),
         (-99.5, 27.5), (-99.9, 27.9), (-100.3, 28.3), (-100.55, 28.75), (-100.75, 29.15), (-101.1, 29.45), (-101.45, 29.77),
         (-101.9, 29.8), (-102.4, 29.82), (-102.7, 29.6), (-102.9, 29.25), (-103.15, 28.98), (-103.5, 29.1), (-104.0, 29.38),
         (-104.4, 29.65), (-104.6, 30.0), (-104.75, 30.45), (-105.0, 30.75), (-105.5, 31.1), (-106.0, 31.4), (-106.4, 31.75),
         (-106.62, 32.0), (-103.06, 32.0)]
AUSTIN = (-97.74, 30.27)


def texas_path(cx, cy, scale):
    k = math.cos(math.radians(31))
    xs = [p[0] * k for p in TEXAS]; ys = [-p[1] for p in TEXAS]
    mx, my = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    f = lambda lon, lat: (cx + (lon * k - mx) * scale, cy + (-lat - my) * scale)
    d = "M " + " L ".join(f"{f(*p)[0]:.1f},{f(*p)[1]:.1f}" for p in TEXAS) + " Z"
    return d, f(*AUSTIN)


def badge_state(c):
    INK, RD, NV, GD, WH = c["ink"], c["main"], c["deep"], c["gold"], c["white"]
    o = []
    crest = "M -360,-330 L 360,-330 L 400,-290 L 400,110 Q 380,300 0,440 Q -380,300 -400,110 L -400,-290 Z"
    o.append(layered(crest, [(INK, 46), (WH, 26), (INK, 8), NV]))
    # the lower field: red and white stripes, Texas on top of them with its capital's star
    o.append(f'<clipPath id="sc"><path d="{crest}"/></clipPath><g clip-path="url(#sc)">'
             + "".join(f'<rect x="-420" y="{120 + i * 46}" width="840" height="23" fill="{RD}"/>' for i in range(8))
             + f'<rect x="-420" y="{120 - 12}" width="840" height="12" fill="{INK}"/></g>')
    d, (ax, ay) = texas_path(0, 236, 21)
    o.append(P(d, INK, INK, 26))
    o.append(P(d, GD, INK, 8))
    o.append(star(ax, ay, 30, RD, INK, 7))
    o.append(T(0, -222, "20 ★ 27", 40, GD, wdth=95, wght=700, ls=12))
    o.append(title(0, -100, "STATE", 186, WH, INK, RD, sw=18, wdth=74, ls=10))
    o.append(P("M -450,-10 L 450,-10 L 430,76 L -430,76 Z", RD, INK, 12))
    o.append(T(0, 34, "CHAMPIONSHIP", 74, WH, INK, 10, wdth=74, wght=700, ls=10))
    o.append(ribbon(370, 200, 62, GD, INK, "AUSTIN · TEXAS", 40, INK, ls=8, tail=56))
    o.append(fed_crest(0, -360, 0.62, RD, INK))
    return "".join(o)


# ------------------------------------------------------------------------------------------------ REGIONALS: DENVER

def badge_regional(c):
    INK, BL, NV, SK, WH, GD = c["ink"], c["main"], c["deep"], c["light"], c["white"], c["gold"]
    o = []
    # the shield's top edge IS the Rockies
    peaks = [(-400, -170), (-300, -270), (-230, -215), (-120, -360), (-40, -270), (40, -330), (150, -235), (250, -300), (400, -170)]
    top = " L ".join(f"{x},{y}" for x, y in peaks)
    shield = f"M -400,-170 L {top} L 400,110 Q 380,300 0,440 Q -380,300 -400,110 Z"
    o.append(f'<circle cx="0" cy="-250" r="150" fill="{INK}"/><circle cx="0" cy="-250" r="136" fill="{GD}"/>')
    for i in range(12):
        a = math.radians(i * 30 + 15)
        x0, y0, x1, y1 = 160 * math.cos(a), -250 + 160 * math.sin(a), 205 * math.cos(a), -250 + 205 * math.sin(a)
        if y1 < -230:
            o.append(f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="{INK}" stroke-width="22" stroke-linecap="round"/>'
                     f'<line x1="{x0:.1f}" y1="{y0:.1f}" x2="{x1:.1f}" y2="{y1:.1f}" stroke="{GD}" stroke-width="10" stroke-linecap="round"/>')
    o.append(layered(shield, [(INK, 46), (WH, 26), (INK, 8), NV]))
    # snow caps on the peaks, a second blue range in front
    for (x, y), (xl, yl), (xr, yr) in zip(peaks[1:-1], peaks[:-2], peaks[2:]):
        if y < -260:
            h = 52
            lx = x + (xl - x) * h / (yl - y) * -1 if yl != y else x - 30
            o.append(P(f"M {x},{y} L {x + (xl - x) * 0.32},{y + (yl - y) * 0.32} L {x - 6},{y + 40} L {x + 12},{y + 30} "
                       f"L {x + (xr - x) * 0.32},{y + (yr - y) * 0.32} Z", WH))
    o.append(f'<clipPath id="rc"><path d="{shield}"/></clipPath><g clip-path="url(#rc)">'
             + P("M -420,-120 L -260,-205 L -150,-150 L -40,-215 L 90,-140 L 210,-200 L 420,-110 L 420,-60 L -420,-60 Z", BL, INK, 10)
             + '</g>')
    o.append(T(0, -24, "DENVER · COLORADO", 46, SK, wdth=95, wght=700, ls=12))
    o.append(title(0, 82, "REGIONALS", 176, WH, INK, BL, sw=18, wdth=66, ls=4))
    o.append(P("M -452,168 L 452,168 L 432,248 L -432,248 Z", BL, INK, 12))
    o.append(T(0, 208, "POWERLIFTING CHAMPIONSHIP", 54, WH, INK, 8, wdth=74, wght=700, ls=6))
    o.append(T(0, 318, "20 ★ 27", 50, SK, wdth=90, wght=700, ls=10))
    o.append(fed_crest(0, -430, 0.58, BL, INK))
    return "".join(o)


# ------------------------------------------------------------------------------------------------ LOCAL: PHILADELPHIA

def liberty_bell(cx, cy, s, bronze, dark, wood, ink):
    o = [f'<g transform="translate({cx},{cy}) scale({s})">']
    o.append(P("M -150,-232 L 150,-232 L 140,-196 L -140,-196 Z", wood, ink, 10))             # the yoke
    o.append(P("M -26,-196 L 26,-196 L 22,-160 L -22,-160 Z", dark, ink, 8))
    body = "M -64,-160 Q -82,-40 -100,40 Q -112,96 -156,122 L 156,122 Q 112,96 100,40 Q 82,-40 64,-160 Q 0,-178 -64,-160 Z"
    o.append(P(body, bronze, ink, 12))
    o.append(P("M -70,-110 Q 0,-124 70,-110", "none", dark, 7))                                    # the lettering band
    o.append(P("M -78,-80 Q 0,-94 78,-80", "none", dark, 7))
    o.append(P("M -140,104 Q 0,88 140,104", "none", dark, 9))                                     # the lip
    o.append(P("M -120,80 Q -96,40 -86,-40", "none", "#f6c98a", 10, 'opacity="0.55"'))           # a highlight
    o.append(P("M 8,120 L -6,88 L 12,64 L -4,30 L 14,0 L 2,-30 L 10,-58", "none", ink, 9))       # the crack
    o.append('</g>')
    return "".join(o)


def badge_local(c):
    INK, OR, CH, CR, BZ = c["ink"], c["main"], c["deep"], c["cream"], c["bronze"]
    o = []
    arch = "M -380,440 L -380,-100 Q -380,-380 0,-400 Q 380,-380 380,-100 L 380,440 Z"
    arch = "M -380,300 L -380,-100 Q -380,-380 0,-400 Q 380,-380 380,-100 L 380,300 Q 200,330 0,440 Q -200,330 -380,300 Z"
    o.append(layered(arch, [(INK, 46), (CR, 26), (INK, 8), CH]))
    o.append(f'<clipPath id="lc"><path d="{arch}"/></clipPath><g clip-path="url(#lc)">'
             + "".join(f'<path d="M 0,-80 L {600 * math.cos(math.radians(a)):.1f},{-80 + 600 * math.sin(math.radians(a)):.1f} '
                       f'L {600 * math.cos(math.radians(a + 9)):.1f},{-80 + 600 * math.sin(math.radians(a + 9)):.1f} Z" fill="{OR}" opacity="0.16"/>'
                       for a in range(0, 360, 18)) + '</g>')
    o.append(arc_text("la", 0, 0, 262, "PHILADELPHIA · PENNSYLVANIA", 38, CR, True, wdth=90, wght=700, ls=7))
    o.append(liberty_bell(0, 0, 0.66, BZ, "#7a4a1a", "#5a3a1e", INK))
    
    o.append(P("M -460,96 L 460,96 L 440,236 L -440,236 Z", OR, INK, 12))
    o.append(title(0, 164, "LOCAL MEET", 150, CR, INK, CH, sw=16, wdth=68, ls=6))
    o.append(T(0, 284, "POWERLIFTING QUALIFIER", 46, CR, wdth=88, wght=700, ls=8))
    o.append(T(0, 352, "20 ★ 27", 46, OR, wdth=90, wght=700, ls=10))
    o.append(fed_crest(0, -420, 0.58, OR, INK))
    return "".join(o)


EVENTS = {
    "local": dict(f=badge_local, bg="#2b2f37", bg2="#15171b", band="#f28c28",
                  c=dict(ink="#141518", main="#f28c28", deep="#23262d", cream="#fff3dc", bronze="#c98a3d")),
    "regional": dict(f=badge_regional, bg="#173a8a", bg2="#081633", band="#7fd0ff",
                     c=dict(ink="#081127", main="#2f6bff", deep="#0f2350", light="#7fd0ff", white="#ffffff", gold="#ffc233")),
    "state": dict(f=badge_state, bg="#a3161f", bg2="#3d060a", band="#ffc233",
                  c=dict(ink="#16101a", main="#d62828", deep="#14213d", gold="#ffc233", white="#ffffff")),
    "nationals": dict(f=badge_nationals, bg="#4a2190", bg2="#12062a", band="#f2c230",
                      c=dict(ink="#140826", main="#6a32c2", deep="#2a1052", gold="#f2c230", white="#ffffff", red="#e2332b")),
}


def wide(name, e, W=2400, H=800):
    o = [f'<defs><radialGradient id="bgg" cx="0.5" cy="0.5" r="0.75"><stop offset="0" stop-color="{e["bg"]}"/>'
         f'<stop offset="1" stop-color="{e["bg2"]}"/></radialGradient></defs>',
         f'<rect width="{W}" height="{H}" fill="url(#bgg)"/>']
    # thin speed lines, then the real loaded bar ends on both sides
    for i in range(7):
        x0 = 480 + i * 34
        o.append(f'<path d="M {x0},{H} L {x0 + 10},{H} L {x0 + 330},0 L {x0 + 320},0 Z" fill="{e["band"]}" opacity="0.10"/>')
        x1 = W - 820 + i * 34
        o.append(f'<path d="M {x1},{H} L {x1 + 10},{H} L {x1 + 330},0 L {x1 + 320},0 Z" fill="{e["band"]}" opacity="0.10"/>')
    o.append(f'<defs><linearGradient id="shaft" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#5b5f66"/>'
             f'<stop offset="0.35" stop-color="#2a2d32"/><stop offset="1" stop-color="#121316"/></linearGradient></defs>')
    o.append(f'<path d="M 760,301 L 1640,299 L 1640,343 L 760,345 Z" fill="url(#shaft)"/>')
    o.append(f'<image href="plates_L.png" x="-250" y="-117" width="1050" height="1050"/>')
    o.append(f'<image href="plates_R.png" x="{W - 790}" y="-117" width="1050" height="1050"/>')
    o.append(f'<defs><linearGradient id="edge" x1="0" x2="1"><stop offset="0" stop-color="#000" stop-opacity="0.55"/>'
             f'<stop offset="0.18" stop-color="#000" stop-opacity="0"/><stop offset="0.82" stop-color="#000" stop-opacity="0"/>'
             f'<stop offset="1" stop-color="#000" stop-opacity="0.55"/></linearGradient>'
             f'<filter id="ds" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="14" stdDeviation="18" flood-color="#000" flood-opacity="0.6"/></filter></defs>')
    o.append(f'<rect width="{W}" height="{H}" fill="url(#edge)"/>')
    o.append(f'<rect x="20" y="20" width="{W - 40}" height="{H - 40}" fill="none" stroke="{e["band"]}" stroke-width="8"/>')
    o.append(f'<g filter="url(#ds)"><g transform="translate({W / 2},{H / 2 + 22}) scale(0.74)">{e["f"](e["c"])}</g></g>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{"".join(o)}</svg>'


def badge_only(name, e, S=1000):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            f'<g transform="translate({S / 2},{S / 2 + 30}) scale(0.88)">{e["f"](e["c"])}</g></svg>')


if __name__ == "__main__":
    for name, e in EVENTS.items():
        for kind, svg in (("wide", wide(name, e)), ("badge", badge_only(name, e))):
            html = f'<html><body style="margin:0;background:transparent;overflow:hidden">{svg}</body></html>'
            open(os.path.join(OUT, f"{name}_{kind}.html"), "w", encoding="utf-8").write(html)
            open(os.path.join(OUT, f"{name}_{kind}.svg"), "w", encoding="utf-8").write(svg)
    print("written")
