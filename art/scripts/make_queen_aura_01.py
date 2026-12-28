"""The pictures of Brunhild's aura (client World/QueenAura), all white, tinted by the game in the colours of her dress:
queen_slashes (four in one: thin curved strokes whipping round), queen_ink (the dark under them), queen_pulse_rose / crystal / snow /
swan (what bursts outward, one for each dress), queen_streak and queen_glint, and queen_wisps
(four in one: silk-like strands streaming up round her body, user: "it should be around the character").    python art/scripts/make_queen_aura_01.py"""
import os
import numpy as np
from PIL import Image
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "brunhild")
rng = np.random.default_rng(7)
def grid(n):
    v = (np.arange(n) + .5) / n * 2 - 1
    x, y = np.meshgrid(v, v); return x, y, np.hypot(x, y), np.arctan2(y, x)
def step(lo, hi, v):
    u = np.clip((v - lo) / (hi - lo), 0, 1); return u * u * (3 - 2 * u)
def png(alpha, name, size):
    im = Image.fromarray((np.clip(alpha, 0, 1) * 255).astype("uint8")).resize((size, size), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (255, 255, 255, 0)); out.putalpha(im); out.save(os.path.join(OUT, name + ".png")); return im
def screen(*many):
    left = 1
    for m in many: left = left * (1 - np.clip(m, 0, 1))
    return 1 - left

# strokes: each starts thin, swells, and ends in a long thin tail; all go the same way round
def strokes(n, count, lo, hi):
    x, y, r, a = grid(n); all_ = np.zeros_like(r); glow = np.zeros_like(r)
    for i in range(count):
        r0 = lo + (hi - lo) * (i + rng.random()) / count
        a0, span = rng.random() * 2 * np.pi, rng.uniform(.8, 2.6) * (1.25 - .5 * r0)
        t = ((a - a0) % (2 * np.pi)) / span
        on = t < 1; t = np.clip(t, 0, 1)
        w = rng.uniform(.010, .030) * (np.minimum(t / .22, 1) ** .7) * (1 - t) ** .8 + 1e-4
        d = r - (r0 + rng.uniform(-.07, .10) * t)
        all_ = np.maximum(all_, on * step(1.25, .55, np.abs(d) / w) * (1 - .35 * t))
        glow = np.maximum(glow, on * np.exp(-(d / (w * 3.2)) ** 2) * .42 * (1 - t))
    return screen(all_, glow) * step(.995, .95, r)
cells = [strokes(1024, c, lo, hi) for c, lo, hi in ((15, .30, .94), (11, .42, .95), (18, .22, .92), (9, .55, .95))]
slashes = png(np.block([[cells[0], cells[1]], [cells[2], cells[3]]]), "queen_slashes", 1024)

x, y, r, a = grid(1024)
wob = .05 * np.sin(5 * a + 7 * r) + .035 * np.sin(9 * a - 11 * r) + .02 * np.sin(17 * a + 5 * r)
ink = png(step(.98, .50, r + wob) * (.72 + .28 * np.sin(6 * a + 9 * r) ** 2) * .9, "queen_ink", 512)

def lip(shape, w): return np.exp(-((r - shape) / w) ** 2)
# the dash marks thrown out round every pulse, so it reads as a burst and not as a drawing
def rays(count, lo, hi, w):
    s = np.zeros_like(r)
    for i in range(count):
        d = (a - (i + rng.uniform(-.3, .3)) * 2 * np.pi / count + np.pi) % (2 * np.pi) - np.pi
        lo_i, hi_i = lo + rng.uniform(0, .10), hi - rng.uniform(0, .16)
        u = np.clip((r - lo_i) / (hi_i - lo_i), 0, 1)
        s = np.maximum(s, (r > lo_i) * (r < hi_i) * step(1, .3, np.abs(d) * r / (w * np.sin(np.pi * u ** .6) + 1e-4)))
    return s
rose = 0
for n, (size, petals) in enumerate(((.20, 3), (.34, 5), (.50, 5), (.68, 7))):
    shape = size * (1 + .17 * np.abs(np.cos((a + n * .62 + .35 * r) * petals / 2)))
    rose = screen(rose, lip(shape, .010 + .006 * n), .40 * np.exp(-np.clip(shape - r, 0, 9) / .05) * (r < shape))
p1 = png(screen(rose, rays(26, .80, 1.0, .012)), "queen_pulse_rose", 512)
def star(points, outer, inner, turn=0):
    t = ((a + turn) % (2 * np.pi / points)) / (2 * np.pi / points); t = np.abs(t * 2 - 1)      # 1 at a point, 0 between
    b = np.pi / points; p, q = outer * np.cos(b * (1 - t)), outer * np.sin(b * (1 - t))
    ix, iy = inner * np.cos(b), inner * np.sin(b)
    return outer * iy / (iy * np.cos(b * (1 - t)) + (outer - ix) * np.sin(b * (1 - t)))
s1, s2, s3 = star(8, .80, .42), star(8, .56, .30, np.pi / 8), star(8, .30, .20)
half = np.abs(((a + 0) % (np.pi / 4)) / (np.pi / 4) * 2 - 1)
crystal = screen(lip(s1, .012), lip(s2, .010), lip(s3, .010), .38 * (r < s1) * (r > s2) * (np.floor((a % (2 * np.pi)) / (np.pi / 8)) % 2), .9 * step(.05, .02, (1 - half) * r) * (r > .30) * (r < .80))
p2 = png(screen(crystal, rays(24, .78, 1.0, .018)), "queen_pulse_crystal", 512)
b = np.abs((a + np.pi / 6) % (np.pi / 3) - np.pi / 6); u, v = r * np.cos(b), r * np.sin(b)
snow = step(.020, .010, v) * (u < .84)
for at, long in ((.24, .13), (.42, .22), (.60, .17), (.74, .09)):
    along = (u - at) * .5 + v * .866; off = np.abs((u - at) * .866 - v * .5)
    snow = np.maximum(snow, step(.018, .009, off) * (along > 0) * (along < long))
snow = screen(snow, lip(.16 / np.cos(b), .010), .5 * lip(.62 + 0 * r, .006))
p3 = png(screen(snow, rays(30, .84, 1.0, .010)), "queen_pulse_snow", 512)
swan = 0
for ring, (count, lo, hi, twist) in enumerate(((9, .16, .56, .55), (13, .40, .97, .75))):
    q = np.clip((r - lo) / (hi - lo), 0, 1); d = ((a + twist * q + ring * .3) % (2 * np.pi / count)) - np.pi / count
    w = .085 * (1 + ring * .35) * np.sin(np.pi * q ** .75) ** .8; dist = np.abs(d) * r; inside = (r > lo) * (r < hi) * step(w + .006, w - .006, dist)
    barbs = .55 + .45 * np.sin((q * 34) + dist * 60) ** 2
    swan = screen(swan, inside * barbs * .62, inside * step(.010, .004, dist), (r > lo) * (r < hi) * np.exp(-((dist - w) / .008) ** 2) * .9)
p4 = png(swan, "queen_pulse_swan", 512)
streak = png(np.exp(-(x / (.10 * np.clip(1 - np.abs(y + .1) / 1.0, 0.02, 1))) ** 2) * step(1, .6, np.abs(y)), "queen_streak", 128)
glint = png(screen(np.exp(-np.abs(x) * 34 * (1 + 0 * y)) * step(1, 0, np.abs(y)) ** 1.6, np.exp(-np.abs(y) * 34) * step(.62, 0, np.abs(x)) ** 1.6, np.exp(-(r / .10) ** 2)), "queen_glint", 256)
# strands of silk, streaming up from a faded foot, each its own bend, thin at the end; soft light between them
def wisps(seed, count):
    q = np.random.default_rng(seed); n = 512; x, y, _, _ = grid(n); up = (1 - y) / 2            # 0 at the foot, 1 at the top
    lines, soft = np.zeros((n, n)), np.zeros((n, n))
    for i in range(count):
        foot, top = (i + .5) / count * .9 - .45 + q.uniform(-.06, .06), q.uniform(.62, .97)
        lean, bend, turn, w = q.uniform(-.22, .22), q.uniform(.08, .20) * q.choice((-1, 1)), q.uniform(.7, 1.15), q.uniform(.050, .110)
        u = np.clip((up - .04) / (top - .04), 0, 1)
        path = foot * (1 - .35 * u) + lean * u + bend * np.sin(np.pi * 2 * turn * u ** .85) * u ** .6
        wide = w * np.minimum(u / .22, 1) ** .8 * (1 - u) ** .75 + 1e-4
        d = np.abs(x - path); on = (up > .04) * (up < top)
        lines = np.maximum(lines, on * step(1.15, .45, d / wide) * (1 - .25 * u))
        soft = np.maximum(soft, on * np.exp(-(d / (wide * 2.6 + .02)) ** 2) * .50 * (1 - u) ** .4)
    return screen(lines, soft) * step(.04, .50, up) * step(1, .84, np.abs(x)) * step(1, .95, up)
w = [wisps(11, 5), wisps(12, 4), wisps(23, 6), wisps(34, 3)]
wisp = png(np.block([[w[0], w[1]], [w[2], w[3]]]), "queen_wisps", 1024)
sheet = Image.new("RGB", (2500, 1000), (196, 160, 118))
for i, (im, col) in enumerate(((slashes, (225, 25, 60)), (ink, (70, 0, 18)), (p1, (225, 25, 60)), (p2, (235, 90, 160)), (p3, (40, 170, 190)), (p4, (240, 130, 60)), (streak, (225, 25, 60)), (glint, (255, 255, 255)), (wisp, (225, 25, 60)))):
    sheet.paste(Image.new("RGB", (490, 490), col), (i // 2 * 500, i % 2 * 500), im.resize((490, 490)))
sheet.save(os.path.join(OUT, "queen_aura_preview.jpg"))
