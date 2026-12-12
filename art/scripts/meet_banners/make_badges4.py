# Copied from D:/ClaudeScratch/banners2 when the user approved round 6 (2026-12-09, "Looks right"). Run in this folder:
#   python make_badges4.py   then render each <event>_wide.html / <event>_badge.html with Edge headless (render.ps1 shows the command;
#   edit its folder path). Outputs went to art/exports/meet_banners/. face_*.png = plate_face.py renders of Barbell_02.blend.
# CENTRAL meet badges, round 4 (user 2026-12-09: "Looking at the cities, i dont like them, lets just have it like roblox
# themed, The city name can be Roville. Also what you did here with the bar is just bad why would you connect the two
# bars together"). Every meet is in ROVILLE. The symbol is Roblox-style and blocky: a block skyline of Roville with studs
# on the roofs, a blocky lifter doing that meet's lift (squat, bench, deadlift; the champion with the trophy at
# Nationals), and the meet's name sitting on a studded brick. Each side of the banner is its own loaded sleeve seen from
# its end (plates_sleeve.py -> end_L.png / end_R.png): no bar joins the two.
import math, os
from make_badges3 import T, arc_text, star, P, layered, title, fed_crest, ribbon

OUT = os.path.dirname(os.path.abspath(__file__))

SKIN, SHIRT, PANTS = "#f5cd30", "#0d69ac", "#a4bd47"            # the classic blocky starter colours


def seg(a, b, w, fill, ink, sw=8):
    """a limb block between two joints (square ends)"""
    (x0, y0), (x1, y1) = a, b
    dx, dy = x1 - x0, y1 - y0
    L = math.hypot(dx, dy) or 1
    nx, ny = -dy / L * w / 2, dx / L * w / 2
    ex, ey = dx / L * w * 0.18, dy / L * w * 0.18
    pts = [(x0 - ex + nx, y0 - ey + ny), (x1 + ex + nx, y1 + ey + ny), (x1 + ex - nx, y1 + ey - ny), (x0 - ex - nx, y0 - ey - ny)]
    return f'<polygon points="{" ".join(f"{x:.1f},{y:.1f}" for x, y in pts)}" fill="{fill}" stroke="{ink}" stroke-width="{sw}" stroke-linejoin="round"/>'


def head(cx, cy, s, ink, face=True, side=False, band=None):
    o = [f'<rect x="{cx - s / 2}" y="{cy - s / 2}" width="{s}" height="{s}" rx="{s * 0.22}" fill="{SKIN}" stroke="{ink}" stroke-width="8"/>']
    if band:
        o.append(f'<rect x="{cx - s / 2}" y="{cy - s * 0.36}" width="{s}" height="{s * 0.16}" fill="{band}" stroke="{ink}" stroke-width="5"/>')
    if face and not side:
        o.append(f'<rect x="{cx - s * 0.22 - 5}" y="{cy - s * 0.08}" width="10" height="14" rx="4" fill="{ink}"/>'
                 f'<rect x="{cx + s * 0.22 - 5}" y="{cy - s * 0.08}" width="10" height="14" rx="4" fill="{ink}"/>'
                 f'<path d="M {cx - s * 0.24},{cy + s * 0.14} Q {cx},{cy + s * 0.36} {cx + s * 0.24},{cy + s * 0.14}" fill="none" stroke="{ink}" stroke-width="6" stroke-linecap="round"/>')
    elif face and side:
        o.append(f'<rect x="{cx + s * 0.18}" y="{cy - s * 0.08}" width="9" height="13" rx="4" fill="{ink}"/>'
                 f'<path d="M {cx + s * 0.08},{cy + s * 0.2} Q {cx + s * 0.28},{cy + s * 0.3} {cx + s * 0.42},{cy + s * 0.16}" fill="none" stroke="{ink}" stroke-width="5" stroke-linecap="round"/>')
    return "".join(o)


def plate_side(cx, cy, r, col, ink):
    """a plate seen face-on (the bar points at the viewer), with its hub"""
    return (f'<circle cx="{cx}" cy="{cy}" r="{r}" fill="{col}" stroke="{ink}" stroke-width="9"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.78}" fill="none" stroke="{ink}" stroke-width="4" opacity="0.5"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.24}" fill="#d9dde3" stroke="{ink}" stroke-width="7"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r * 0.09}" fill="{ink}"/>')


def lifter(pose, ink, band):
    """a blocky lifter, feet on y = 0, side view facing right (front view for the champion)"""
    o = []
    if pose == "squat":                                   # front view, the bottom of a squat, bar across the back
        def endplates(y):
            r = []
            for sg in (-1, 1):
                r.append(f'<rect x="{sg * 196 - 15}" y="{y - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
                r.append(f'<rect x="{sg * 226 - 12}" y="{y - 66}" width="24" height="132" rx="7" fill="#0d69ac" stroke="{ink}" stroke-width="8"/>')
                r.append(f'<rect x="{sg * 250 - 8}" y="{y - 18}" width="16" height="36" rx="4" fill="#d9dde3" stroke="{ink}" stroke-width="6"/>')
            return "".join(r)
        o.append(seg((-40, -104), (-112, -78), 46, PANTS, ink)); o.append(seg((40, -104), (112, -78), 46, PANTS, ink))
        o.append(seg((-112, -78), (-84, -12), 42, PANTS, ink)); o.append(seg((112, -78), (84, -12), 42, PANTS, ink))
        o.append(f'<rect x="-124" y="-22" width="62" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>'
                 f'<rect x="62" y="-22" width="62" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((0, -104), (0, -212), 104, SHIRT, ink))
        o.append(f'<rect x="-58" y="-128" width="116" height="28" fill="{band}" stroke="{ink}" stroke-width="7"/>')
        o.append(f'<rect x="-250" y="-232" width="500" height="16" rx="8" fill="#cfd5de" stroke="{ink}" stroke-width="7"/>')
        o.append(endplates(-224))
        o.append(seg((-50, -204), (-96, -176), 30, SKIN, ink)); o.append(seg((-96, -176), (-118, -224), 28, SKIN, ink))
        o.append(seg((50, -204), (96, -176), 30, SKIN, ink)); o.append(seg((96, -176), (118, -224), 28, SKIN, ink))
        o.append(head(0, -268, 66, ink, side=False, band=band))
        return "".join(o)
    if pose == "squat_old":
        A, K, H, S = (0, -14), (58, -84), (-40, -112), (6, -212)
        o.append(seg(H, K, 46, PANTS, ink)); o.append(seg(K, A, 42, PANTS, ink))
        o.append(f'<rect x="-14" y="-20" width="64" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>')
        o.append(seg(H, S, 66, SHIRT, ink))
        o.append(plate_side(-18, -214, 74, "#e2332b", ink))
        o.append(head(22, -262, 62, ink, side=True, band=band))
        o.append(seg((10, -200), (54, -170), 30, SKIN, ink)); o.append(seg((54, -170), (8, -214), 28, SKIN, ink))
    elif pose == "bench":                                 # lying on the bench, bar locked out over the chest
        o.append(f'<rect x="-170" y="-82" width="250" height="26" rx="8" fill="#2b2b2b" stroke="{ink}" stroke-width="8"/>')
        o.append(f'<rect x="-150" y="-58" width="20" height="58" fill="#5b5f66" stroke="{ink}" stroke-width="6"/>'
                 f'<rect x="40" y="-58" width="20" height="58" fill="#5b5f66" stroke="{ink}" stroke-width="6"/>')
        H, Kn, Ft, S = (-110, -104), (-175, -92), (-186, -14), (40, -104)
        o.append(seg(H, Kn, 44, PANTS, ink)); o.append(seg(Kn, Ft, 40, PANTS, ink))
        o.append(f'<rect x="-216" y="-22" width="54" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>')
        o.append(seg(H, S, 64, SHIRT, ink))
        o.append(head(92, -108, 60, ink, side=True, band=band))
        o.append(seg((36, -120), (36, -232), 30, SKIN, ink))
        o.append(plate_side(36, -262, 80, "#0d69ac", ink))
    elif pose == "deadlift":                              # front view, the lockout, bar at the hips
        o.append(seg((-26, -150), (-34, -14), 46, PANTS, ink)); o.append(seg((26, -150), (34, -14), 46, PANTS, ink))
        o.append(f'<rect x="-70" y="-22" width="60" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>'
                 f'<rect x="10" y="-22" width="60" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((0, -150), (0, -262), 104, SHIRT, ink))
        o.append(f'<rect x="-58" y="-176" width="116" height="30" fill="{band}" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((-58, -250), (-66, -146), 30, SKIN, ink)); o.append(seg((58, -250), (66, -146), 30, SKIN, ink))
        o.append(f'<rect x="-250" y="-146" width="500" height="16" rx="8" fill="#cfd5de" stroke="{ink}" stroke-width="7"/>')
        for sg in (-1, 1):
            o.append(f'<rect x="{sg * 196 - 15}" y="{-138 - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 226 - 15}" y="{-138 - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 252 - 8}" y="{-138 - 18}" width="16" height="36" rx="4" fill="#d9dde3" stroke="{ink}" stroke-width="6"/>')
        o.append(head(0, -308, 66, ink, side=False, band=band))
    elif pose == "deadlift_old":
        o.append(seg((0, -150), (2, -84), 46, PANTS, ink)); o.append(seg((2, -84), (0, -14), 42, PANTS, ink))
        o.append(f'<rect x="-16" y="-20" width="62" height="22" rx="6" fill="#2b2b2b" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((0, -150), (2, -262), 64, SHIRT, ink))
        o.append(f'<rect x="-34" y="-168" width="72" height="30" fill="{band}" stroke="{ink}" stroke-width="7"/>')   # the belt
        o.append(head(10, -308, 62, ink, side=True, band=band))
        o.append(seg((6, -246), (14, -150), 30, SKIN, ink))
        o.append(plate_side(18, -132, 84, "#e2332b", ink))
    elif pose == "champion":                              # front view, the trophy held high
        o.append(seg((-26, -150), (-34, -14), 46, PANTS, ink)); o.append(seg((26, -150), (34, -14), 46, PANTS, ink))
        o.append(seg((0, -150), (0, -262), 104, SHIRT, ink))
        o.append(f'<rect x="-58" y="-170" width="116" height="30" fill="{band}" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((-50, -250), (-86, -360), 34, SKIN, ink)); o.append(seg((50, -250), (86, -360), 34, SKIN, ink))
        o.append(head(0, -310, 70, ink, side=False, band=band))
        # the trophy over the head
        o.append(P("M -60,-430 L 60,-430 Q 58,-370 0,-356 Q -58,-370 -60,-430 Z", "#f2c230", ink, 9))
        o.append(P("M -60,-420 Q -100,-416 -84,-384 Q -74,-372 -50,-374", "none", ink, 9))
        o.append(P("M 60,-420 Q 100,-416 84,-384 Q 74,-372 50,-374", "none", ink, 9))
        o.append(f'<rect x="-12" y="-358" width="24" height="18" fill="#f2c230" stroke="{ink}" stroke-width="7"/>')
        o.append(star(0, -400, 18, "#ffffff", ink, 4))
    return "".join(o)



# ---- lifters v2 (user 2026-12-09: the squat looked like a jerk, "The bar should be behind the neck and they should
# be in a squat position"; the bench head was cut off and looked to the side; "give the characters singlets")
def singlet_torso(top, bottom, width, singlet, ink, strap_x=30):
    """a powerlifting singlet on a blocky torso: skin shoulders, two straps, the singlet body below"""
    o = [f'<rect x="{-width / 2}" y="{top}" width="{width}" height="{bottom - top}" rx="10" fill="{SKIN}" stroke="{ink}" stroke-width="8"/>']
    neck_y = top + (bottom - top) * 0.22
    o.append(f'<path d="M {-width / 2},{neck_y + 14} Q 0,{neck_y + 34} {width / 2},{neck_y + 14} L {width / 2},{bottom} L {-width / 2},{bottom} Z" '
             f'fill="{singlet}" stroke="{ink}" stroke-width="8" stroke-linejoin="round"/>')
    for sx in (-1, 1):
        o.append(f'<rect x="{sx * strap_x - 8}" y="{top}" width="16" height="{neck_y - top + 22}" fill="{singlet}" stroke="{ink}" stroke-width="6"/>')
    return "".join(o)


def lifter2(pose, ink, band, singlet):
    o = []
    shoe = "#2b2b2b"
    def leg(hip, knee, ankle, w1=44, w2=40):
        r = [seg(hip, knee, w1, SKIN, ink), seg(knee, ankle, w2, SKIN, ink)]
        k = 0.38                                                     # (the singlet's short leg over the top of the thigh)
        mid = (hip[0] + (knee[0] - hip[0]) * k, hip[1] + (knee[1] - hip[1]) * k)
        r.append(seg(hip, mid, w1 + 6, singlet, ink))
        return "".join(r)
    if pose == "squat":
        # front view, at the bottom of a squat: the bar on the upper back BEHIND the neck, hands on it just outside the
        # shoulders, elbows down, thighs wide and low
        o.append(f'<rect x="-250" y="-218" width="500" height="16" rx="8" fill="#cfd5de" stroke="{ink}" stroke-width="7"/>')
        for sg in (-1, 1):
            o.append(f'<rect x="{sg * 196 - 15}" y="{-210 - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 226 - 12}" y="{-210 - 66}" width="24" height="132" rx="7" fill="#0d69ac" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 250 - 8}" y="{-210 - 18}" width="16" height="36" rx="4" fill="#d9dde3" stroke="{ink}" stroke-width="6"/>')
        o.append(leg((-36, -96), (-122, -80), (-92, -12)) + leg((36, -96), (122, -80), (92, -12)))
        o.append(f'<rect x="-128" y="-22" width="62" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>'
                 f'<rect x="66" y="-22" width="62" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>')
        o.append(singlet_torso(-204, -92, 104, singlet, ink))
        o.append(f'<rect x="-56" y="-128" width="112" height="26" fill="{band}" stroke="{ink}" stroke-width="7"/>')
        for sx in (-1, 1):
            o.append(seg((sx * 54, -192), (sx * 96, -150), 30, SKIN, ink))      # (upper arm down and out: elbow under the bar)
            o.append(seg((sx * 96, -150), (sx * 112, -208), 28, SKIN, ink))     # (forearm up to the hand on the bar)
        o.append(head(0, -246, 64, ink, side=False, band=band))               # (the head IN FRONT of the bar)
    elif pose == "bench":
        # side view, lying on the bench, the bar locked out over the chest; the whole head shows, face up to the ceiling
        o.append(f'<rect x="-175" y="-80" width="270" height="26" rx="8" fill="#2b2b2b" stroke="{ink}" stroke-width="8"/>')
        o.append(f'<rect x="-150" y="-56" width="20" height="56" fill="#5b5f66" stroke="{ink}" stroke-width="6"/>'
                 f'<rect x="50" y="-56" width="20" height="56" fill="#5b5f66" stroke="{ink}" stroke-width="6"/>')
        Hp, Kn, Ft, Sh = (-112, -104), (-178, -92), (-190, -14), (34, -104)
        o.append(leg(Hp, Kn, Ft))
        o.append(f'<rect x="-220" y="-22" width="56" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>')
        o.append(seg(Hp, Sh, 62, singlet, ink))
        o.append(f'<rect x="-40" y="-136" width="18" height="64" fill="{SKIN}" stroke="{ink}" stroke-width="6"/>')   # (a strap's end on the shoulder side)
        o.append(seg((24, -118), (24, -228), 30, SKIN, ink))                  # (the arm straight up)
        # the head, lying back: a full square, the face on its upper side looking straight up
        hx, hy, hs = 86, -110, 62
        o.append(f'<rect x="{hx - hs / 2}" y="{hy - hs / 2}" width="{hs}" height="{hs}" rx="{hs * 0.22}" fill="{SKIN}" stroke="{ink}" stroke-width="8"/>')
        o.append(f'<rect x="{hx - hs / 2}" y="{hy - hs * 0.10}" width="{hs * 0.16}" height="{hs * 0.55}" fill="{band}" stroke="{ink}" stroke-width="5"/>')
        # (a side view of the face, looking straight up at the bar: the nose pokes up from the head's top edge, the eye
        #  and mouth sit just under it; nothing faces the camera)
        top = hy - hs / 2
        o.append(f'<path d="M {hx + 4},{top + 2} Q {hx + 10},{top - 14} {hx + 18},{top + 2} Z" fill="{SKIN}" stroke="{ink}" stroke-width="6" stroke-linejoin="round"/>')
        o.append(f'<rect x="{hx - 10}" y="{top + 7}" width="12" height="8" rx="3" fill="{ink}"/>')
        o.append(f'<path d="M {hx + 22},{top + 10} L {hx + 30},{top + 10}" stroke="{ink}" stroke-width="5" stroke-linecap="round"/>')
        o.append(plate_side(24, -258, 78, "#0d69ac", ink))
        o.append(f'<rect x="10" y="-236" width="28" height="22" rx="6" fill="{SKIN}" stroke="{ink}" stroke-width="7"/>')   # (the hand round the bar)
    elif pose == "deadlift":
        o.append(leg((-26, -150), (-30, -84), (-34, -14)) + leg((26, -150), (30, -84), (34, -14)))
        o.append(f'<rect x="-70" y="-22" width="60" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>'
                 f'<rect x="10" y="-22" width="60" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>')
        o.append(singlet_torso(-264, -144, 104, singlet, ink))
        o.append(f'<rect x="-58" y="-178" width="116" height="30" fill="{band}" stroke="{ink}" stroke-width="7"/>')
        o.append(seg((-58, -250), (-66, -146), 30, SKIN, ink)); o.append(seg((58, -250), (66, -146), 30, SKIN, ink))
        o.append(f'<rect x="-250" y="-146" width="500" height="16" rx="8" fill="#cfd5de" stroke="{ink}" stroke-width="7"/>')
        for sg in (-1, 1):
            o.append(f'<rect x="{sg * 196 - 15}" y="{-138 - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 226 - 15}" y="{-138 - 82}" width="30" height="164" rx="8" fill="#e2332b" stroke="{ink}" stroke-width="8"/>')
            o.append(f'<rect x="{sg * 252 - 8}" y="{-138 - 18}" width="16" height="36" rx="4" fill="#d9dde3" stroke="{ink}" stroke-width="6"/>')
        o.append(head(0, -308, 66, ink, side=False, band=band))
    elif pose == "champion":
        o.append(leg((-26, -150), (-30, -84), (-34, -14)) + leg((26, -150), (30, -84), (34, -14)))
        o.append(f'<rect x="-70" y="-22" width="60" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>'
                 f'<rect x="10" y="-22" width="60" height="22" rx="6" fill="{shoe}" stroke="{ink}" stroke-width="7"/>')
        o.append(singlet_torso(-264, -144, 104, singlet, ink))
        o.append(seg((-50, -250), (-86, -360), 34, SKIN, ink)); o.append(seg((50, -250), (86, -360), 34, SKIN, ink))
        o.append(head(0, -310, 70, ink, side=False, band=band))
        o.append(P("M -60,-430 L 60,-430 Q 58,-370 0,-356 Q -58,-370 -60,-430 Z", "#f2c230", ink, 9))
        o.append(P("M -60,-420 Q -100,-416 -84,-384 Q -74,-372 -50,-374", "none", ink, 9))
        o.append(P("M 60,-420 Q 100,-416 84,-384 Q 74,-372 50,-374", "none", ink, 9))
        o.append(f'<rect x="-12" y="-358" width="24" height="18" fill="#f2c230" stroke="{ink}" stroke-width="7"/>')
        o.append(star(0, -400, 18, "#ffffff", ink, 4))
    return "".join(o)

def skyline(y0, fill, ink, stud, w=360):
    """Roville in blocks: towers with studs on their roofs and square windows"""
    blocks = [(-w, 110), (-w + 70, 180), (-w + 150, 140), (-w + 220, 230), (-w + 300, 160), (-w + 380, 250), (-w + 460, 150),
              (-w + 530, 200), (-w + 610, 120), (-w + 670, 170)]
    o = []
    for i, (x, h) in enumerate(blocks):
        bw = 74 if i % 2 else 84
        o.append(f'<rect x="{x}" y="{y0 - h}" width="{bw}" height="{h + 20}" fill="{fill}" stroke="{ink}" stroke-width="7"/>')
        for k in range(2):
            o.append(f'<rect x="{x + 12 + k * (bw - 40)}" y="{y0 - h - 12}" width="16" height="12" rx="3" fill="{stud}" stroke="{ink}" stroke-width="5"/>')
        for r in range(int(h // 46)):
            for k in range(2):
                o.append(f'<rect x="{x + 16 + k * (bw - 44)}" y="{y0 - h + 22 + r * 46}" width="12" height="16" fill="{stud}" opacity="0.55"/>')
    return "".join(o)


def brick(y, half, h, fill, top, ink, text, tsize, tfill, shadow, n_studs=None, wdth=68):
    """the meet's name on a studded brick"""
    n = n_studs or max(4, int(half * 2 / 92))
    o = []
    for i in range(n):
        x = -half + (i + 0.5) * (2 * half / n)
        o.append(f'<rect x="{x - 26}" y="{y - h / 2 - 22}" width="52" height="30" rx="7" fill="{top}" stroke="{ink}" stroke-width="8"/>')
    o.append(f'<rect x="{-half}" y="{y - h / 2}" width="{2 * half}" height="{h}" rx="10" fill="{fill}" stroke="{ink}" stroke-width="12"/>')
    o.append(f'<rect x="{-half + 10}" y="{y - h / 2 + 8}" width="{2 * half - 20}" height="12" rx="6" fill="{top}" opacity="0.65"/>')
    o.append(title(0, y + 6, text, tsize, tfill, ink, shadow, sw=14, wdth=wdth, ls=4))
    return "".join(o)


def badge(c, shape, pose, name, sub, tsize=136, brick_half=430):
    INK, MAIN, DEEP, LIGHT, WH, GD = c["ink"], c["main"], c["deep"], c["light"], c["white"], c["gold"]
    o = []
    if c.get("burst"):
        o.append(star(0, -330, 260, INK, n=12, inner=0.55, rot=-90))
        o.append(star(0, -330, 240, GD, INK, 10, n=12, inner=0.55, rot=-90))
    o.append(layered(shape, [(INK, 46), (WH, 26), (INK, 8), DEEP]))
    o.append(f'<clipPath id="cl{pose}"><path d="{shape}"/></clipPath><g clip-path="url(#cl{pose})">')
    o.append(f'<circle cx="0" cy="-60" r="300" fill="{MAIN}" opacity="0.22"/>')
    o.append(skyline(40, c['sky'], INK, LIGHT))
    o.append(f'<rect x="-500" y="36" width="1000" height="400" fill="{DEEP}"/>')
    o.append('</g>')
    sc = 0.74 if pose == 'champion' else 0.84
    o.append(f'<g transform="translate(0,40) scale({sc})">{lifter2(pose, INK, GD, c.get('singlet', '#c8102e'))}</g>')
    o.append(brick(118, brick_half, 132, MAIN, LIGHT, INK, name, tsize, WH, DEEP))
    o.append(T(0, 238, "ROVILLE", 74, WH, INK, 10, wdth=78, wght=700, ls=22))
    o.append(T(0, 296, sub, 28, LIGHT, wdth=86, wght=700, ls=3))
    o.append(T(0, 352, "20 ★ 27", 40, GD, wdth=92, wght=700, ls=10))
    o.append(fed_crest(0, -400, 0.56, MAIN, INK))
    return "".join(o)


ARCH = "M -380,300 L -380,-100 Q -380,-380 0,-400 Q 380,-380 380,-100 L 380,300 Q 200,330 0,440 Q -200,330 -380,300 Z"
SHIELD = "M -380,-300 L 0,-380 L 380,-300 L 380,110 Q 360,300 0,440 Q -360,300 -380,110 Z"
CREST = ("M -300,-330 L -230,-330 L -230,-380 L -120,-380 L -120,-330 L 120,-330 L 120,-380 L 230,-380 L 230,-330 "
         "L 300,-330 L 390,-250 L 390,130 L 0,440 L -390,130 L -390,-250 Z")
NAT = "M -400,-260 L -250,-340 L 0,-300 L 250,-340 L 400,-260 L 400,120 Q 380,310 0,450 Q -380,310 -400,120 Z"

EVENTS = {
    "local": dict(bg="#2b2f37", bg2="#111317", band="#f28c28",
                  c=dict(ink="#141518", main="#f28c28", deep="#23262d", light="#ffb35c", white="#fff3dc", gold="#ffc233", sky="#5c4127", singlet="#d62828"),
                  f=lambda c: badge(c, ARCH, "squat", "LOCAL MEET", "POWERLIFTING QUALIFIER", tsize=124)),
    "regional": dict(bg="#173a8a", bg2="#081633", band="#7fd0ff",
                     c=dict(ink="#081127", main="#2f6bff", deep="#0f2350", light="#7fd0ff", white="#ffffff", gold="#ffc233", sky="#1f4aa8", singlet="#d62828"),
                     f=lambda c: badge(c, SHIELD, "bench", "REGIONALS", "POWERLIFTING CHAMPIONSHIP", tsize=130)),
    "state": dict(bg="#a3161f", bg2="#3d060a", band="#ffc233",
                  c=dict(ink="#16101a", main="#d62828", deep="#14213d", light="#ff8a80", white="#ffffff", gold="#ffc233", sky="#5a2236", singlet="#1f3a93"),
                  f=lambda c: badge(c, CREST, "deadlift", "STATE", "ROAD TO NATIONALS", tsize=146, brick_half=330)),
    "nationals": dict(bg="#4a2190", bg2="#12062a", band="#f2c230",
                      c=dict(ink="#140826", main="#7a3ee0", deep="#2a1052", light="#c9a8ff", white="#ffffff", gold="#f2c230", burst=True, sky="#4b2a8a", singlet="#d62828"),
                      f=lambda c: badge(c, NAT, "champion", "NATIONALS", "POWERLIFTING CHAMPIONSHIP", tsize=130)),
}


def wide(name, e, W=2400, H=800):
    o = [f'<defs><radialGradient id="bgg" cx="0.5" cy="0.5" r="0.75"><stop offset="0" stop-color="{e["bg"]}"/>'
         f'<stop offset="1" stop-color="{e["bg2"]}"/></radialGradient>'
         f'<filter id="ds" x="-20%" y="-20%" width="140%" height="140%"><feDropShadow dx="0" dy="14" stdDeviation="18" flood-color="#000" flood-opacity="0.6"/></filter></defs>',
         f'<rect width="{W}" height="{H}" fill="url(#bgg)"/>']
    for i in range(7):
        for x0 in (520 + i * 34, W - 860 + i * 34):
            o.append(f'<path d="M {x0},{H} L {x0 + 10},{H} L {x0 + 330},0 L {x0 + 320},0 Z" fill="{e["band"]}" opacity="0.10"/>')
    # each side its own loaded sleeve, seen from its end (nothing joins them)
    # (user 2026-12-09: the plates only a faint picture, low opacity, as in the references; several plates side by
    #  side in a row, each one sized to its real diameter and lined up on one centre line, overlapping one after another)
    PL = [("25", 2.0), ("20", 2.0), ("15", 1.778), ("10", 1.444), ("5", 1.013)]
    px = 500 / 2.0                                     # (pixels per unit of plate diameter; the 25 is 500 px across)
    size = 1000 * px * 2.06 / 1000                     # (every face render covers 2.06 units in 1000 px: real sizes kept)
    for side in (-1, 1):
        xs, x = [], W / 2 + side * 600                # the biggest plate nearest the badge, smaller ones outwards
        for k, (n, dia) in enumerate(PL):
            xs.append(x)
            if k + 1 < len(PL):
                x += side * (dia + PL[k + 1][1]) * px * 0.5 * 0.36
        # drawn outermost first so each bigger plate sits in front of the next smaller one; the whole row faded as one
        o.append('<g opacity="0.22">' + "".join(
            f'<image href="face_{n}.png" x="{xs[k] - size / 2:.0f}" y="{H / 2 - size / 2:.0f}" width="{size:.0f}" height="{size:.0f}"/>'
            for k, (n, dia) in reversed(list(enumerate(PL)))) + '</g>')
    o.append(f'<rect x="20" y="20" width="{W - 40}" height="{H - 40}" fill="none" stroke="{e["band"]}" stroke-width="8"/>')
    o.append(f'<g filter="url(#ds)"><g transform="translate({W / 2},{H / 2 + 14}) scale(0.74)">{e["f"](e["c"])}</g></g>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">{"".join(o)}</svg>'


def badge_only(name, e, S=1000):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}">'
            f'<g transform="translate({S / 2},{S / 2 + 20}) scale(0.88)">{e["f"](e["c"])}</g></svg>')


if __name__ == "__main__":
    for name, e in EVENTS.items():
        for kind, svg in (("wide", wide(name, e)), ("badge", badge_only(name, e))):
            html = f'<html><body style="margin:0;background:transparent;overflow:hidden">{svg}</body></html>'
            open(os.path.join(OUT, f"{name}_{kind}.html"), "w", encoding="utf-8").write(html)
    print("written")
