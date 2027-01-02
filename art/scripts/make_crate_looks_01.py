"""
NEW LOOKS FOR THE SHOP'S CRATES (the user, 2027-01-01: "for the crates maybe we should take a murder mystery 2 approach"; "Start the
crates"). Ten themes, each a matching singlet, belt, pair of knee sleeves and pair of wrist wraps: one piece for each crate.
PICTURES FIRST: nothing here is uploaded or in the game until the user says yes.

Every theme is drawn in STUDS on a flat half of each piece (the game mirrors it to the other half), then put in the same places as the
Christmas gear's pictures (make_santa_textures_01.py), so the game can wear it with no new building code:
    <theme>_body_*    the singlet, half round the body (make_rose_queen_textures_01.wrap)
    <theme>_parts_*   knee sleeve, wrist wrap, lever belt, CENTRAL's badge, flat colours
Run: python art/scripts/make_crate_looks_01.py [theme ...] -> art/ui/cratelooks/<theme>_<body|parts>_<colour|metal|rough|glow>.png
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_rose_queen_textures_01 import N, ss, wrap  # noqa: E402
from make_set_belts_01 import badge  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ui", "cratelooks")
P = 420  # pixels a stud while drawing
# (studs: half of each piece laid flat, width x height; measured on the 83 kg lifter)
SIZES = {"body": (1.05, 3.45), "knees": (1.35, 0.92), "wrists": (1.15, 0.50), "belt": (2.85, 0.44)}
BELT_AT = 2.0  # (how far down the singlet the belt sits)


class Flat:
    """A flat piece: colour, metal, rough and glow, drawn in studs. x = 0 the middle of the front (or back), y = 0 its top."""
    def __init__(self, name, colour, rough=0.7, back=False):
        self.name, self.back = name, back
        self.w, self.h = SIZES[name]
        W, H = int(self.w * P), int(self.h * P)
        self.x, self.y = np.meshgrid((np.arange(W) + 0.5) / P, (np.arange(H) + 0.5) / P)
        self.c = np.zeros((H, W, 3)) + np.array(colour, float)
        self.m, self.r, self.g = np.zeros((H, W)), np.zeros((H, W)) + rough, np.zeros((H, W))
        self.at = (0, 0)

    def near(self, x, y, reach):
        """Only the part round a place (the same pixels, so what is drawn on it is drawn here): small things draw fast. None = outside."""
        H, W = self.m.shape
        x0, x1 = max(0, int((x - reach) * P) - self.at[0]), min(W, int((x + reach) * P) + 1 - self.at[0])
        y0, y1 = max(0, int((y - reach) * P) - self.at[1]), min(H, int((y + reach) * P) + 1 - self.at[1])
        if x1 - x0 < 2 or y1 - y0 < 2:
            return None
        one = object.__new__(Flat)
        one.name, one.back, one.w, one.h, one.at = self.name, self.back, self.w, self.h, (self.at[0] + x0, self.at[1] + y0)
        for q in ("x", "y", "c", "m", "r", "g"):
            setattr(one, q, getattr(self, q)[y0:y1, x0:x1])
        return one

    def noise(self, size, seed, tall=None):
        """Soft noise, -1 to 1, lumps of `size` studs (`tall` of them high)."""
        H, W = self.m.shape
        rng = np.random.default_rng(seed + 1000 * self.back)
        a = rng.random((max(3, int(self.h / (tall or size)) + 3), max(3, int(self.w / size) + 3)))
        return np.asarray(Image.fromarray(a.astype(np.float32)).resize((W, H), Image.BICUBIC), float) * 2 - 1

    def clouds(self, size, seed, parts=5):
        out, power = 0, 0
        for i in range(parts):
            out, power = out + self.noise(size / 2 ** i, seed + i * 17) * 0.55 ** i, power + 0.55 ** i
        return out / power

    def seat(self):
        """THE SEAT, 0 to 1: the back from under the belt down. At the bottom of a squat or a deadlift the cloth stretches there and
        the top of the thigh comes through it, so nothing may be drawn on it that shows where one ends and the other starts
        (streaks and a torn-looking patch on the patterned ones, in the game 2027-01-01)."""
        return ss(2.28, 2.50, self.y) if self.back and self.name == "body" else np.zeros(self.m.shape)

    def soft(self, k, size=0.35):
        """Blurred to lumps of `size` studs, `k` of it."""
        H, W = self.m.shape
        small = (max(2, int(self.w / size)), max(2, int(self.h / size)))
        for q in ("c", "g"):
            a = getattr(self, q)
            layers = [a[..., i] for i in range(3)] if a.ndim == 3 else [a]
            b = [np.asarray(Image.fromarray(one.astype(np.float32)).resize(small, Image.BOX).resize((W, H), Image.BICUBIC), float) for one in layers]
            b = np.clip(np.stack(b, -1) if a.ndim == 3 else b[0], 0, None)
            kk = k[..., None] if a.ndim == 3 else k
            a[:] = a * (1 - kk) + b * kk

    def hold(self, y0):
        """Below y0 every colour runs straight down."""
        row = int(y0 * P)
        k = ss(y0 - 0.10, y0, self.y)[..., None]
        self.c[:] = self.c * (1 - k) + self.c[row - 6:row].mean(0)[None] * k

    def shade(self, f):
        self.c *= np.asarray(f)[..., None] if np.ndim(f) else f

    def mix(self, k, colour, rough=None, metal=None, glow=None):
        k = np.clip(np.asarray(k, float), 0, 1)
        colour = np.array(colour, float)
        self.c[:] = self.c * (1 - k[..., None]) + colour * k[..., None]
        for name, v in (("r", rough), ("m", metal), ("g", glow)):
            if v is not None:
                a = getattr(self, name)
                a[:] = a * (1 - k) + v * k

    def shape(self, points, soft=0.0):
        """How much of each pixel lies in this polygon (studs)."""
        H, W = self.m.shape
        im = Image.new("L", (W * 2, H * 2))
        ImageDraw.Draw(im).polygon([((x * P - self.at[0]) * 2, (y * P - self.at[1]) * 2) for x, y in points], fill=255)
        if soft:
            im = im.filter(ImageFilter.GaussianBlur(soft * P * 2))
        return np.asarray(im.resize((W, H), Image.LANCZOS), float) / 255

    def line(self, points, wide):
        """How much lies within `wide` studs of this line."""
        far = np.full(self.m.shape, 9.0)
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / max(1e-9, dx * dx + dy * dy), 0, 1)
            far = np.minimum(far, np.hypot(self.x - ax - dx * t, self.y - ay - dy * t))
        return np.clip((wide - far) * P + 0.5, 0, 1), far

    def far(self, x, y):
        return np.hypot(self.x - x, self.y - y)

    def disc(self, x, y, radius):
        return np.clip((radius - self.far(x, y)) * P + 0.5, 0, 1)

    def stitch(self, points, colour, gap=0.055, wide=0.007):
        """A row of sewn thread along a line."""
        along = 0
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            long = np.hypot(bx - ax, by - ay)
            for i in range(int(long / gap) + 1):
                a, b = (i * gap) / long, min(1, (i * gap + gap * 0.62) / long)
                if a >= 1:
                    break
                one = [(ax + (bx - ax) * a, ay + (by - ay) * a), (ax + (bx - ax) * b, ay + (by - ay) * b)]
                k, far = self.line(one, wide)
                self.shade(1 - 0.30 * np.exp(-(far / (wide * 2.2)) ** 2) * (1 - k))
                self.mix(k, colour, 0.5)
            along += long

    def hems(self, colour, wide=0.05, rough=0.7):
        """The bound edges of a sleeve or wrap."""
        q = np.minimum(self.y, self.h - self.y)
        self.shade(1 - 0.30 * np.exp(-((q - wide - 0.012) / 0.014) ** 2))
        self.mix(np.clip((wide - q) * P + 0.5, 0, 1), colour, rough, 0, 0)

    def ribs(self, how=0.035, size=0.022):
        self.shade(1 + how * np.sin(self.y / size * 2 * np.pi))

    def leather(self, line, metal=0.0):
        """A belt: dark rounded edges, grain, and a row of stitches near each edge."""
        q = np.minimum(self.y, self.h - self.y)
        self.shade(1 + 0.025 * self.noise(0.02, 5) + 0.05 * self.noise(0.3, 7))
        self.shade(1.04 - 0.34 * ss(0.05, 0.0, q))
        for at in (0.055, self.h - 0.055):
            self.stitch([(0, at), (self.w, at)], line, 0.045, 0.0065)
        self.r = np.minimum(self.r, 0.46)


def put(f, w, h):
    """A flat piece at the size of its place in the picture."""
    one = lambda a: np.asarray(Image.fromarray(a.astype(np.float32)).resize((w, h), Image.LANCZOS), float)
    return np.stack([one(f.c[..., i]) for i in range(3)], -1), one(f.m), one(f.r), one(f.g)


class Side:
    pass


def side(f):
    """The singlet's half for wrap(): 1024 rows down to the belt, 256 below it."""
    cut = int(BELT_AT * P)
    out = Side()
    for name in ("c", "m", "r", "g"):
        a = getattr(f, name)
        layers = [a[..., i] for i in range(3)] if a.ndim == 3 else [a]
        made = [np.concatenate([np.asarray(Image.fromarray(part.astype(np.float32)).resize((1024, rows), Image.LANCZOS), float)
                                for part, rows in ((one[:cut], 1024), (one[cut:], 256))]) for one in layers]
        setattr(out, name, np.stack(made, -1) if a.ndim == 3 else made[0])
    return out


# ------------------------------------------------------------------------------------------------ shapes the themes use
def rot(points, turn, size=1.0, x=0.0, y=0.0):
    c, s = np.cos(turn), np.sin(turn)
    return [(x + (a * c - b * s) * size, y + (a * s + b * c) * size) for a, b in points]


def blob(rng, n=10, rough=0.25):
    r = 1 + rough * (rng.random(n) * 2 - 1)
    a = np.linspace(0, 2 * np.pi, 72, endpoint=False)
    q = np.interp(a, np.linspace(0, 2 * np.pi, n + 1), np.append(r, r[0]))
    return [(q[i] * np.cos(t), q[i] * np.sin(t)) for i, t in enumerate(a)]


def scatter(rng, w, h, gap, tries=4000, x0=0.0, y0=0.0):
    spots = []
    for _ in range(tries):
        x, y = x0 + rng.random() * (w - x0), y0 + rng.random() * (h - y0)
        if all((x - a) ** 2 + (y - b) ** 2 > gap * gap for a, b in spots):
            spots.append((x, y))
    return spots


# ------------------------------------------------------------------------------------------------ COMMON
CHARCOAL, CHALK = (50, 52, 60), (226, 228, 232)


def chalk_hand(f, x, y, size, turn, seed, strength=0.9):
    """A chalky palm wiped down the cloth."""
    fingers = [(-0.36, -0.52, 0.105, 0.62, -0.20), (-0.13, -0.62, 0.112, 0.74, -0.05), (0.11, -0.60, 0.110, 0.70, 0.07), (0.33, -0.47, 0.095, 0.55, 0.22)]
    k = f.shape(rot([(0.46 * np.cos(t) * (1 + 0.06 * np.cos(3 * t)), 0.42 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 60)], turn, size, x, y), 0.008)
    for fx, fy, r, long, lean in fingers:
        a, b = rot([(fx, fy + 0.25)], turn, size, x, y)[0], rot([(fx + np.sin(lean) * long * 0.62, fy - long * 0.55)], turn, size, x, y)[0]
        k = np.maximum(k, ss(r * size * 1.05, r * size * 0.70, f.line([a, b], 0.01)[1]))
    a, b = rot([(0.36, 0.10)], turn, size, x, y)[0], rot([(0.80, -0.24)], turn, size, x, y)[0]
    k = np.maximum(k, ss(0.125 * size, 0.08 * size, f.line([a, b], 0.01)[1]))
    grain = 0.62 + 0.55 * f.noise(0.012, seed) + 0.40 * f.noise(0.05, seed + 1)
    f.mix(k * np.clip(grain, 0.05, 1) * strength, CHALK, 0.95)


def chalk(name, back=False):
    f = Flat(name, CHARCOAL, 0.85, back)
    f.shade(1 + 0.05 * f.noise(0.012, 3) + 0.05 * f.noise(0.25, 4))
    dust = np.clip(f.clouds(0.5, 20) * 1.5 + 0.15, 0, 1) * np.clip(0.6 + 0.5 * f.noise(0.014, 9), 0, 1)
    if name == "body":
        f.mix(dust * (0.16 + 0.42 * ss(2.2, 3.4, f.y) + 0.20 * ss(0.9, 0.2, f.y)) * (1 - 0.9 * f.seat()), CHALK, 0.95)
        seam = f.line([(0.70, 0), (0.62, 1.0), (0.56, 2.0), (0.66, 3.45)], 0.010)
        f.shade(1 - 0.35 * np.exp(-(seam[1] / 0.018) ** 2))
        f.mix(seam[0], CHALK, 0.8)
        # (where lifters really wipe and slap: the outside of the thigh, and a friend's slap on the upper back)
        if not back:
            chalk_hand(f, 0.80, 3.02, 0.34, -0.30, 31)
        else:
            chalk_hand(f, 0.44, 0.95, 0.42, 0.25, 41, 0.75)
    elif name == "belt":
        f.mix(dust * 0.30, CHALK, 0.9)
        for x in (1.15, 1.95):
            chalk_hand(f, x, 0.30, 0.27, 1.2, int(x * 50), 0.8)
        f.leather(CHALK)
    else:
        f.ribs()
        f.mix(dust * 0.60, CHALK, 0.95)
        if name == "knees":
            chalk_hand(f, 0.42, 0.56, 0.36, 0.25, 61)
        f.hems(CHALK)
    return f


MARL, MINT, CORAL, CREAM = (150, 153, 160), (44, 160, 132), (232, 96, 74), (236, 228, 210)


def gymclass(name, back=False):
    f = Flat(name, MARL, 0.85, back)
    # (marl: flecks of light and dark yarn lying along the cloth)
    f.shade(1 + 0.13 * f.noise(0.05, 3, 0.010) + 0.10 * f.noise(0.022, 5, 0.007))

    def stripes(k):
        # (k: studs inside the coloured panel)
        for a, b, colour in ((0.0, 9.0, MINT), (0.0, 0.055, CREAM), (0.055, 0.115, CORAL), (0.115, 0.170, CREAM)):
            f.mix(np.clip((k - a) * P + 0.5, 0, 1) * np.clip((b - k) * P + 0.5, 0, 1), colour, 0.8)
    if name == "body":
        # (school colours: a sash over the chest down into the sides)
        edge = np.where(f.y < 1.55, 0.56 - 0.16 * ss(0.5, 1.5, f.y), 0.40 + 0.16 * ss(1.6, 3.0, f.y))
        stripes(f.x - edge)
        f.shade(1 + 0.04 * f.noise(0.012, 8))
    elif name == "belt":
        f.c[:] = MINT
        for q, colour, w in ((0.22, CREAM, 0.062), (0.22, CORAL, 0.030)):
            f.mix(np.clip((w - np.abs(f.y - q)) * P + 0.5, 0, 1), colour)
        f.leather(CREAM)
    else:
        mid = f.h * 0.5
        for w, colour in ((0.16, CREAM), (0.115, MINT), (0.035, CORAL)):
            f.mix(np.clip((w * (1 if name == "knees" else 0.62) - np.abs(f.y - mid)) * P + 0.5, 0, 1), colour)
        f.ribs()
        f.hems(MINT)
    return f


INDIGO, THREAD, TAN = (40, 66, 118), (232, 142, 48), (158, 96, 46)


def denim(name, back=False):
    f = Flat(name, INDIGO, 0.88, back)

    def cloth(fade):
        twill = np.sin((f.x + f.y) / 0.020 * 2 * np.pi)
        f.shade(1 + 0.11 * twill + 0.10 * f.noise(0.010, 3, 0.10) + 0.06 * f.noise(0.2, 4))
        f.mix(np.clip(fade * (0.75 + 0.35 * twill + 0.25 * f.noise(0.10, 6, 0.3)), 0, 0.85), (134, 164, 204))

    def double(points, off=0.032):
        k, far = f.line(points, 0.004)
        f.shade(1 - 0.38 * np.exp(-(far / 0.012) ** 2))
        for s in (-1, 1):
            f.stitch([(x + s * off * abs(points[-1][1] - points[0][1]) / (1e-9 + np.hypot(points[-1][0] - points[0][0], points[-1][1] - points[0][1])),
                       y + s * off * abs(points[-1][0] - points[0][0]) / (1e-9 + np.hypot(points[-1][0] - points[0][0], points[-1][1] - points[0][1]))) for x, y in points], THREAD)

    def rivet(x, y, r=0.026):
        d = f.far(x, y)
        f.shade(1 - 0.45 * np.exp(-((d - r) / 0.012) ** 2))
        f.mix(f.disc(x, y, r), (206, 128, 66), 0.30, 0.7)
        f.mix(f.disc(x - 0.006, y - 0.007, r * 0.35), (255, 220, 170), 0.2, 0.5)
    if name == "body":
        fade = 0.62 * np.exp(-((f.x - 0.42) / 0.20) ** 2 - ((f.y - 2.85) / 0.45) ** 2) + 0.38 * np.exp(-((f.x - 0.40) / 0.30) ** 2 - ((f.y - 0.95) / 0.42) ** 2)
        cloth(fade)
        double([(0.66, 1.20), (0.60, 2.0), (0.70, 3.45)])
        if back:
            double([(0.0, 0.86), (0.95, 0.66)])
            pocket = [(0.16, 2.46), (0.54, 2.46), (0.54, 2.86), (0.35, 2.98), (0.16, 2.86), (0.16, 2.46)]
            k = f.shape(pocket)
            f.shade(1 + 0.10 * k - 0.30 * np.exp(-(f.line(pocket, 0.01)[1] / 0.016) ** 2))
            f.stitch([(0.35 + (x - 0.35) * 0.86, 2.70 + (y - 2.70) * 0.88) for x, y in pocket], THREAD)
            rivet(0.17, 2.47), rivet(0.53, 2.47)
        else:
            double([(0.0, 0.66), (0.66, 1.20)])
            pocket = [(0.34, 2.30), (0.36, 2.50), (0.46, 2.64), (0.62, 2.70)]
            k, far = f.line(pocket, 0.006)
            f.shade(1 - 0.55 * np.exp(-(far / 0.014) ** 2))
            f.stitch([(x - 0.030, y + 0.030) for x, y in pocket], THREAD)
            rivet(0.33, 2.34), rivet(0.60, 2.72)
            k, far = f.line([(0, 2.0), (0, 2.95)], 0.006)
            f.shade(1 - 0.35 * np.exp(-(far / 0.016) ** 2))
            f.stitch([(0.055, 2.25), (0.055, 2.80), (0.0, 2.92)], THREAD)
    elif name == "belt":
        f.c[:] = TAN
        f.shade(1 + 0.10 * f.clouds(0.5, 11) + 0.05 * f.noise(0.03, 12))
        f.leather(CREAM)
    elif name == "knees":
        cloth(0.10)
        patch = [(0.0, 0.24), (0.40, 0.24), (0.40, 0.70), (0.0, 0.70)]
        k = f.shape(patch)
        far = f.line(patch[:4], 0.01)[1]
        f.shade(1 - 0.35 * np.exp(-(far / 0.018) ** 2) * (1 - k))
        # (a checked patch over the knee)
        red = np.where((f.x // 0.10 + 0) % 2 > 0, 0.5, 0) + np.where((f.y // 0.10) % 2 > 0, 0.5, 0)
        f.mix(k, CREAM)
        f.mix(k * red, (186, 44, 44))
        f.shade(1 + 0.05 * np.sin(f.x / 0.012 * 2 * np.pi) * np.sin(f.y / 0.012 * 2 * np.pi))
        f.stitch([(0, 0.265), (0.375, 0.265), (0.375, 0.675), (0, 0.675)], THREAD)
        f.hems(TAN)
    else:
        cloth(0.25)
        f.stitch([(0, 0.25), (f.w, 0.25)], THREAD)
        f.hems(TAN)
    return f


# ------------------------------------------------------------------------------------------------ UNCOMMON
FLESH, RIND, LIME, PITH = (232, 62, 84), (24, 92, 48), (112, 176, 74), (226, 236, 190)


def rind(f, k=None, up=False):
    """A melon's skin: dark jagged stripes on lighter green."""
    a, b = (f.y, f.x) if up else (f.x, f.y)
    wob = 0.05 * np.sin(b * 9.0 + 2.0 * f.noise(0.3, 50)) + 0.030 * f.noise(0.07, 51)
    t = ((a + wob) / 0.27) % 1
    dark = ss(0.10, 0.0, np.abs(t - 0.5) - 0.17 - 0.09 * f.noise(0.06, 52))
    k = np.ones(f.m.shape) if k is None else k
    f.mix(k, LIME, 0.34)
    f.mix(k * 0.35 * ss(0.3, 1, f.noise(0.05, 53)), (160, 206, 110))
    f.mix(k * dark, RIND, 0.34)


def seeds(f, k, seed, gap=0.17):
    rng = np.random.default_rng(seed)
    drop = [(0.52 * np.sin(t) * (1 - 0.42 * np.cos(t)), -np.cos(t)) for t in np.linspace(0, 2 * np.pi, 40)]
    for x, y in scatter(rng, f.w, f.h, gap, x0=0.07):
        H, W = f.m.shape
        if k[min(H - 1, int(y * P)), min(W - 1, int(x * P))] < 0.98:
            continue
        turn = (rng.random() - 0.5) * 0.9
        f.mix(f.shape(rot(drop, turn, 0.050, x, y), 0.006) * 0.35, (150, 20, 44))
        f.mix(f.shape(rot(drop, turn, 0.036, x, y)), (34, 20, 22), 0.6)
        f.mix(f.shape(rot(drop, turn, 0.010, x - 0.008, y - 0.006)), (210, 196, 190), 0.6)


def melon(name, back=False):
    f = Flat(name, FLESH, 0.55, back)
    f.shade(1 + 0.07 * f.noise(0.016, 3) + 0.07 * f.clouds(0.3, 4))
    if name == "body":
        # (a slice seen from the front: the flesh over the chest, its round rind below and at the sides)
        out = np.hypot(f.x / 0.80, (f.y + 0.35) / 2.05)
        f.mix(ss(0.72, 0.95, out) * 0.55, (246, 128, 130))
        seeds(f, (out < 0.84).astype(float), 5 + back)
        f.mix(ss(0.945, 0.955, out), PITH, 0.5)
        rind(f, ss(1.005, 1.012, out))
        if back:
            f.hold(2.36)
    elif name == "belt":
        rind(f)
        f.leather(PITH)
    elif name == "knees":
        out = np.hypot(f.x / 0.62, (f.y - 0.02) / 0.68)
        seeds(f, (out < 0.84).astype(float) * (f.y > 0.10), 15, 0.15)
        f.mix(ss(0.91, 0.93, out), PITH, 0.5)
        rind(f, ss(1.0, 1.02, out))
        f.ribs(0.025)
        f.hems(RIND)
    else:
        seeds(f, (np.abs(f.y - 0.25) < 0.13).astype(float), 25, 0.15)
        f.ribs(0.025)
        f.hems(PITH, 0.085)
        f.hems(RIND, 0.055)
    return f


def camo(name, back=False):
    """Tiger stripes: they run sideways, so the mirrored halves meet as stripes do (round patches turned into faces)."""
    SAND, OLIVE, BROWN, DEEP = (164, 156, 98), (88, 116, 56), (112, 78, 46), (30, 40, 30)
    f = Flat(name, OLIVE, 0.88, back)
    small = 0.62 if name in ("belt", "wrists") else 0.8 if name == "knees" else 1.0
    lean = f.y + 0.16 * f.x * small + 0.045 * f.noise(0.30, 90) + 0.016 * f.noise(0.08, 91)

    def stripes(gap, shift, thick, seed, colour):
        t = lean / (gap * small) + shift
        j = np.floor(t).astype(int)
        # (each stripe swells and runs out at its own places along the cloth)
        a = np.random.default_rng(seed).random((400, 2))[j % 400]
        swell = np.sin(f.x / small * (5.0 + 3.0 * a[..., 0]) + a[..., 1] * 6.28) * 0.5 + 0.5
        k = thick * (0.18 + 0.95 * swell) - np.abs(t - j - 0.5)
        f.mix(k * gap * small * P + 0.5, colour)
    stripes(0.34, 0.30, 0.27, 61, SAND)
    stripes(0.31, 0.75, 0.24, 62, BROWN)
    stripes(0.205, 0.10, 0.27, 63, DEEP)
    f.mix(0.96 * f.seat(), (72, 96, 46))  # (a plain seat, as on real army shorts)
    # (ripstop: a fine raised grid)
    grid = np.maximum(np.abs(((f.x / 0.062) % 1) - 0.5), np.abs(((f.y / 0.062) % 1) - 0.5))
    f.shade(1 + 0.10 * ss(0.44, 0.5, grid) + 0.04 * f.noise(0.012, 5))
    if name == "body":
        seam = f.line([(0.66, 0), (0.58, 1.2), (0.54, 2.0), (0.68, 3.45)], 0.006)[1]
        f.shade(1 - 0.35 * np.exp(-(seam / 0.014) ** 2))
        for s in (-0.03, 0.03):
            f.stitch([(0.66 + s, 0), (0.58 + s, 1.2), (0.54 + s, 2.0), (0.68 + s, 3.45)], (206, 186, 130))
    elif name == "belt":
        f.leather((206, 186, 130))
    else:
        f.hems(DEEP)
    return f


def pitlane(name, back=False):
    HOT, INK, PAPER = (238, 104, 18), (20, 21, 26), (238, 238, 234)
    f = Flat(name, HOT, 0.42, back)
    SQ = 0.15

    def check(k0):
        """Checks that shrink away into the orange: k0 = how full each square is where it stands."""
        i, j = np.floor(f.x / SQ), np.floor(f.y / SQ)
        u, v = np.abs(f.x / SQ - i - 0.5), np.abs(f.y / SQ - j - 0.5)
        fill = k0(np.maximum((i + 0.5) * SQ, 0), (j + 0.5) * SQ)
        size = np.clip(fill, 0, 1) * 0.5
        # (at 1 the squares touch: a full black and white flag)
        inside = np.clip((size - np.maximum(u, v)) * SQ * P + 0.5, 0, 1) * (size > 0.02)
        black = (i + j) % 2 == 0
        f.mix(inside, INK)
        f.mix(inside * (~black), PAPER)
    if name == "body":
        check(lambda x, y: 1.25 - 0.72 * np.abs(y - 0.45) - 0.35 * x)
        for a, b, colour in ((0.60, 0.66, PAPER), (0.66, 9, INK)):
            edge = f.x - 0.10 * np.sin(f.y * 1.1)
            f.mix(np.clip((edge - a) * P + 0.5, 0, 1) * np.clip((b - edge) * P + 0.5, 0, 1), colour)
        # (two slashes on the thigh)
        for q in (0.0, 0.16):
            f.mix(f.shape([(0.0, 2.72 + q), (0.66, 2.42 + q), (0.66, 2.50 + q), (0.0, 2.80 + q)]), INK if q == 0 else PAPER)
        f.shade(1 + 0.03 * f.noise(0.012, 3))
    elif name == "belt":
        f.c[:] = INK
        k = (f.x > 0.72)
        i, j = np.floor(f.x / 0.11), np.floor((f.y - 0.11) / 0.11)
        f.mix(k * (np.abs(f.y - 0.22) < 0.11) * ((i + j) % 2 == 0), PAPER)
        f.mix(k * (np.abs(f.y - 0.22) < 0.11) * ((i + j) % 2 == 1), HOT)
        f.leather(HOT)
    elif name == "knees":
        check(lambda x, y: 1.35 - 1.5 * np.abs(y - 0.46) - 0.25 * x)
        f.ribs(0.02)
        f.hems(INK)
    else:
        i, j = np.floor(f.x / 0.125), np.floor(f.y / 0.125)
        f.mix((np.abs(f.y - 0.25) < 0.125) * ((i + j) % 2 == 0), INK)
        f.mix((np.abs(f.y - 0.25) < 0.125) * ((i + j) % 2 == 1), PAPER)
        f.ribs(0.02)
        f.hems(INK)
    return f


# ------------------------------------------------------------------------------------------------ RARE
def flower(f, x, y, size, turn, rng, shade=1.0):
    """A cherry blossom: five notched petals, pale at the rim, a deep heart and gold stamens."""
    f = f.near(x, y, size * 1.9)
    if f is None:
        return
    half = [(0, 0), (0.20, -0.18), (0.40, -0.46), (0.42, -0.74), (0.24, -0.96), (0.10, -1.0), (0, -0.86)]
    t = np.linspace(0, 1, 7)
    fine = np.linspace(0, 1, 30)
    px, py = np.interp(fine, t, [p[0] for p in half]), np.interp(fine, t, [p[1] for p in half])
    petal = list(zip(px, py)) + [(-a, b) for a, b in list(zip(px, py))[::-1]]
    d = f.far(x, y) / size
    f.shade(1 - 0.30 * np.exp(-(np.maximum(d - 0.8, 0) / 0.20) ** 2) * (d < 1.6))
    for i in range(5):
        a = turn + i * 2 * np.pi / 5
        k = f.shape(rot(petal, a, size, x, y))
        tone = np.clip(d, 0, 1)[..., None]
        colour = np.array((226, 84, 132)) * (1 - tone) ** 1.2 + np.array((252, 206, 220)) * (1 - (1 - tone) ** 1.2)
        side_ = ((f.x - x) * np.cos(a) + (f.y - y) * np.sin(a)) / size
        vein = 1 - 0.10 * np.exp(-(side_ / 0.05) ** 2) - 0.14 * np.clip(side_, 0, 1)
        f.c[:] = f.c * (1 - k[..., None]) + colour * (shade * vein)[..., None] * k[..., None]
        f.r[:] = f.r * (1 - k) + 0.6 * k
    for i in range(9):
        a = turn + i * 2 * np.pi / 9 + 0.2
        end = (x + np.sin(a) * size * 0.42, y - np.cos(a) * size * 0.42)
        f.mix(f.line([(x, y), end], size * 0.020)[0], (196, 40, 92))
        f.mix(f.disc(end[0], end[1], size * 0.055), (252, 204, 72), 0.4)
    f.mix(f.disc(x, y, size * 0.10), (188, 30, 80))


def petals(f, rng, count, y0=0.0, y1=None):
    for _ in range(count):
        x, y, s = 0.05 + rng.random() * (f.w - 0.05), y0 + rng.random() * ((y1 or f.h) - y0), 0.020 + 0.022 * rng.random()
        one = [(0.55 * np.sin(t) * (1 + 0.2 * np.cos(t)), -np.cos(t) * (1 - 0.18 * np.exp(-(t / 0.35) ** 2))) for t in np.linspace(-np.pi, np.pi, 30)]
        here = f.near(x, y, s * 1.4)
        if here:
            here.mix(here.shape(rot(one, rng.random() * 6.28, s, x, y)) * 0.92, (248, 186, 206), 0.6)


def branch(f, points, wide, rng, size, every=2):
    """A dark branch, thinning out, with flowers along it."""
    pts = np.array(points)
    t = np.linspace(0, 1, 26)
    q = np.linspace(0, 1, len(pts))
    fine = np.stack([np.interp(t, q, pts[:, 0]) + 0.012 * np.sin(t * 23), np.interp(t, q, pts[:, 1]) + 0.012 * np.cos(t * 17)], -1)
    for i in range(len(fine) - 1):
        w = wide * (1 - 0.75 * i / 25)
        here = f.near(*fine[i], 0.16)
        if here is None:
            continue
        k, far = here.line([tuple(fine[i]), tuple(fine[i + 1])], w)
        here.mix(k, (66, 36, 40), 0.8)
        here.mix(k * ss(w * 0.9, 0, np.hypot(here.x - fine[i][0], here.y - fine[i][1] + w * 0.5)) * 0.5, (134, 84, 78), 0.8)
    for i in range(3, 26, every):
        x, y = fine[i] + (rng.random(2) - 0.5) * size * 1.6
        flower(f, x, y, size * (0.72 + 0.45 * rng.random()), rng.random() * 6.28, rng)


def blossom(name, back=False):
    f = Flat(name, (52, 30, 78), 0.5, back)
    rng = np.random.default_rng(17 + back * 9 + len(name))

    def sky(t):
        # (dusk: plum above, rose below)
        stops = [(0, (44, 34, 92)), (0.45, (110, 52, 122)), (0.8, (204, 92, 134)), (1, (236, 140, 156))]
        f.c = np.stack([np.interp(t, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
        f.shade(1 + 0.05 * f.clouds(0.5, 5) + 0.02 * f.noise(0.012, 6))
    if name == "body":
        sky(np.clip(f.y / 3.3 + 0.05 * f.noise(0.6, 8), 0, 1))
        if back:
            # (a silver-blue moon with seas on it: a plain peach one looked like a hole with skin in it, in the game 2027-01-01)
            f.mix(np.clip(1 - np.hypot(f.x, f.y - 0.82) / 0.80, 0, 1) ** 2 * 0.55, (150, 140, 232), 0.5)
            f.mix(f.disc(0, 0.82, 0.42), (206, 218, 250), 0.5)
            for x, y, r in ((0.02, 0.62, 0.10), (0.16, 0.78, 0.13), (0.27, 0.62, 0.05), (0.05, 0.98, 0.09), (0.29, 0.94, 0.06), (0.13, 0.53, 0.035)):
                f.mix(np.clip((r - f.far(x, y)) / 0.03, 0, 1) * 0.5, (142, 156, 212), 0.5)
            f.shade(1 + 0.05 * f.noise(0.2, 9))
        f.mix(f.seat(), (216, 108, 142))
        petals(f, rng, 46, 0.0, 2.3 if back else None)
        branch(f, [(1.05, 1.62), (0.78, 1.30), (0.52, 1.02), (0.22, 0.72)] if not back else [(1.05, 0.40), (0.74, 0.78), (0.44, 1.02), (0.10, 1.18)], 0.042, rng, 0.115)
        if not back:
            branch(f, [(0.96, 2.44), (0.76, 2.60), (0.58, 2.90), (0.54, 3.26)], 0.036, rng, 0.115, 3)
    elif name == "belt":
        sky(0.10 + 0.30 * f.x / f.w)
        petals(f, rng, 26)
        for x in np.arange(0.95, 2.8, 0.235):
            flower(f, x + 0.03 * rng.random(), 0.22 + 0.05 * (rng.random() - 0.5), 0.098, rng.random() * 6, rng)
        f.leather((250, 196, 210))
    else:
        sky(0.25 + 0.65 * f.y / f.h)
        petals(f, rng, 20 if name == "knees" else 10)
        for x, y, s in ((0.20, 0.44, 0.19), (0.56, 0.62, 0.13), (0.62, 0.26, 0.11), (0.98, 0.50, 0.15)) if name == "knees" else ((0.14, 0.25, 0.115), (0.46, 0.27, 0.085), (0.80, 0.24, 0.11)):
            flower(f, x, y, s, rng.random() * 6, rng)
        f.ribs(0.015)
        f.hems((70, 36, 84))
    return f


def koi_fish(f, x, y, long, turn, bend, rng):
    """A koi seen from above: white with orange and a little black, its tail and fins see-through."""
    f = f.near(x - np.sin(turn) * long * 0.5, y + np.cos(turn) * long * 0.5, long * 1.15)
    if f is None:
        return
    t = np.linspace(0, 1, 40)
    # (the spine: head at 0; then the body bends round)
    a = turn + bend * (1.9 * t ** 2 - 0.25)  # (the front swims straight, the tail swings)
    step = long / 39
    sx, sy = x + np.cumsum(-np.sin(a)) * step, y + np.cumsum(np.cos(a)) * step
    nx, ny = np.cos(a), np.sin(a)
    wide = long * 0.145 * np.sin(np.pi * np.clip(t * 0.93 + 0.055, 0, 1)) ** 0.62 * (1 - 0.62 * ss(0.35, 1.0, t))
    wide *= np.sqrt(np.clip(1 - (1 - np.clip(t / 0.13, 0, 1)) ** 2, 0.02, 1))  # (a round nose)
    wide = np.maximum(wide, long * 0.022 * (t > 0.5))
    left = [(sx[i] - nx[i] * wide[i], sy[i] - ny[i] * wide[i]) for i in range(40)]
    right = [(sx[i] + nx[i] * wide[i], sy[i] + ny[i] * wide[i]) for i in range(40)]
    body = left + right[::-1]
    f.shade(1 - 0.42 * f.shape([(p[0] + 0.03, p[1] + 0.05) for p in body], 0.022))
    PALE = (250, 232, 214)

    def fin(i, s, size, lean):
        root = np.array([sx[i] + s * nx[i] * wide[i] * 0.8, sy[i] + s * ny[i] * wide[i] * 0.8])
        out = np.array([s * nx[i], s * ny[i]])
        down = np.array([-np.sin(a[i]), np.cos(a[i])])
        pts = [root - down * size * 0.18] + [root + (out * np.cos(q) + down * np.sin(q)) * size * (1 - 0.10 * np.cos(q * 7)) for q in np.linspace(lean, lean + 1.0, 14)] + [root + down * size * 0.25]
        k = f.shape([tuple(p) for p in pts], 0.003)
        f.mix(k * 0.72, PALE, 0.3)
        for q in np.linspace(lean + 0.1, lean + 0.9, 6):
            e = root + (out * np.cos(q) + down * np.sin(q)) * size * 0.92
            f.mix(f.line([tuple(root), tuple(e)], 0.0035)[0] * 0.5, (226, 150, 110))
    fin(11, -1, long * 0.25, 0.25), fin(11, 1, long * 0.25, 0.25), fin(24, -1, long * 0.13, 0.5), fin(24, 1, long * 0.13, 0.5)
    end, down = np.array([sx[-1], sy[-1]]), np.array([-np.sin(a[-1]), np.cos(a[-1])])
    out = np.array([nx[-1], ny[-1]])
    for s in (-1, 1):
        pts = [end - down * 0.02 + out * s * 0.006] + [end + (down * np.cos(q) + out * s * np.sin(q)) * long * 0.34 * (1 - 0.35 * abs(q - 0.35)) for q in np.linspace(0.02, 0.85, 14)]
        f.mix(f.shape([tuple(p) for p in pts], 0.003) * 0.80, PALE, 0.3)
        for q in np.linspace(0.1, 0.8, 6):
            e = end + (down * np.cos(q) + out * s * np.sin(q)) * long * 0.30
            f.mix(f.line([tuple(end), tuple(e)], 0.0035)[0] * 0.5, (226, 140, 100))
    k = f.shape(body)
    f.mix(k, (250, 242, 232), 0.22)
    # (its patches)
    for q, r, colour in ((0.06, 0.13, (238, 92, 22)), (0.36, 0.17, (238, 92, 22)), (0.66, 0.13, (236, 84, 20)), (0.24, 0.05, (32, 28, 34)), (0.52, 0.045, (32, 28, 34))):
        i = int(q * 39)
        s = (rng.random() - 0.5) * 1.0
        f.mix(k * f.shape(rot(blob(rng, 9, 0.35), 0, long * r, sx[i] + nx[i] * wide[i] * s, sy[i] + ny[i] * wide[i] * s), 0.002), colour, 0.22)
    # (round: darker at its sides, a light line along the back; scales)
    spine = np.min([np.hypot(f.x - sx[i], f.y - sy[i]) / max(wide[i], 1e-3) for i in range(0, 40, 2)], 0)
    f.shade(1 + k * (0.08 - 0.30 * ss(0.45, 1.0, spine)))
    f.mix(f.line(list(zip(sx[8:34], sy[8:34])), 0.004)[0] * 0.4, (255, 250, 240), 0.2)
    for s in (-1, 1):
        f.mix(f.disc(sx[4] + s * nx[4] * wide[4] * 0.74, sy[4] + s * ny[4] * wide[4] * 0.74, long * 0.015), (16, 14, 18), 0.1)


def pad(f, x, y, size, turn):
    f = f.near(x, y, size * 1.5)
    if f is None:
        return
    pts = [(0, 0)] + [(np.cos(a) * (1 + 0.03 * np.cos(5 * a)), np.sin(a)) for a in np.linspace(0.22, 2 * np.pi - 0.22, 50)]
    f.shade(1 - 0.40 * f.shape(rot(pts, turn, size, x + 0.03, y + 0.045), 0.018))
    k = f.shape(rot(pts, turn, size, x, y))
    d = f.far(x, y) / size
    f.mix(k, (52, 132, 62), 0.4)
    f.mix(k * ss(0.84, 0.98, d), (134, 186, 84), 0.4)
    for a in np.linspace(0.5, 2 * np.pi - 0.5, 9):
        e = rot([(np.cos(a) * 0.9, np.sin(a) * 0.9)], turn, size, x, y)[0]
        f.mix(f.line([(x, y), e], 0.0045)[0] * 0.7, (118, 176, 84))


def lily(f, x, y, size):
    f = f.near(x, y, size * 1.4)
    if f is None:
        return
    for ring, n, colour in ((1.0, 8, (240, 120, 160)), (0.72, 7, (250, 172, 196)), (0.44, 6, (254, 220, 226))):
        for i in range(n):
            a = i * 2 * np.pi / n + ring
            one = [(0.24 * np.sin(np.pi * t) * s, -t) for s, seq in ((1, np.linspace(0, 1, 12)), (-1, np.linspace(1, 0, 12))) for t in seq]
            k = f.shape(rot(one, a, size * ring, x, y))
            f.shade(1 - 0.12 * f.shape(rot(one, a, size * ring * 1.08, x, y), 0.006) * (1 - k))
            f.mix(k, colour, 0.5)
    f.mix(f.disc(x, y, size * 0.14), (252, 206, 70), 0.5)


def koi(name, back=False):
    f = Flat(name, (12, 104, 118), 0.25, back)
    rng = np.random.default_rng(5 + back * 7 + len(name))

    def water(deep):
        stops = [(0, (30, 150, 152)), (0.55, (12, 104, 126)), (1, (10, 56, 92))]
        f.c = np.stack([np.interp(deep, [s[0] for s in stops], [s[1][i] for s in stops]) for i in range(3)], -1)
        # (light on the water: a soft net of bright lines)
        spots = np.array(scatter(rng, f.w + 0.3, f.h + 0.3, 0.17, 2500)) - 0.15
        d1, d2 = np.full(f.m.shape, 9.0), np.full(f.m.shape, 9.0)
        wx, wy = f.x + 0.05 * f.noise(0.16, 21), f.y + 0.05 * f.noise(0.16, 22)
        for a, b in spots:
            d = np.hypot(wx - a, wy - b)
            d2 = np.minimum(d2, np.maximum(d, d1))
            d1 = np.minimum(d1, d)
        f.mix(0.34 * np.exp(-((d2 - d1) / 0.016) ** 2) * np.clip(0.7 + 0.6 * f.noise(0.4, 23), 0, 1) * (1 - f.seat()), (168, 236, 226))
    if name == "body":
        water(np.clip(f.y / 3.45 + 0.12 * f.noise(0.5, 3), 0, 1))
        pad(f, 0.62, 1.62, 0.17, 2.4)
        if not back:
            pad(f, 0.26, 2.36, 0.15, 3.0), pad(f, 0.86, 3.10, 0.15, 1.2), lily(f, 0.84, 3.08, 0.10)
        lily(f, 0.60, 1.60, 0.12)
        koi_fish(f, 0.33 if not back else 0.34, 0.52 if not back else 0.36, 1.08, 0.16, -0.52, rng)
        if not back:
            koi_fish(f, 0.60, 2.36, 0.66, 0.20, -0.60, rng)
    elif name == "belt":
        water(np.full(f.m.shape, 0.75))
        for x, d in ((1.0, 1), (1.72, 1), (2.42, 1)):
            koi_fish(f, x, 0.22 + 0.04 * d, 0.40, -np.pi / 2 + 0.1, 0.35, rng)
        pad(f, 0.80, 0.16, 0.085, 1.0), pad(f, 1.56, 0.30, 0.085, 2.0), pad(f, 2.27, 0.14, 0.085, 4.0)
        f.leather((168, 236, 226))
    elif name == "knees":
        water(0.3 + 0.5 * f.y / f.h)
        pad(f, 0.92, 0.28, 0.16, 2.6), pad(f, 0.16, 0.78, 0.13, 5.0)
        koi_fish(f, 0.26, 0.13, 0.50, -0.30, 0.55, rng)
        f.hems((10, 56, 92))
    else:
        water(np.full(f.m.shape, 0.6))
        pad(f, 0.18, 0.24, 0.11, 2.6), lily(f, 0.17, 0.235, 0.075), pad(f, 0.96, 0.27, 0.10, 0.8)
        koi_fish(f, 0.42, 0.25, 0.34, -np.pi / 2, 0.3, rng)
        f.hems((10, 56, 92))
    return f


# ------------------------------------------------------------------------------------------------ EPIC
def space(name, back=False):
    f = Flat(name, (8, 8, 22), 0.28 if name == "belt" else 0.62, back)  # (glossier, its edges shone grey in the gym)
    rng = np.random.default_rng(3 + back * 11 + len(name))
    a, b, c = f.clouds(0.75, 30, 6), f.clouds(0.6, 60, 6), f.clouds(0.9, 90, 6)
    # (gas lies in long folds: ridges of the noise)
    fold = np.clip(1 - np.abs(a) * 3.2, 0, 1) ** 1.5
    wide = ss(-0.25, 0.55, b)
    f.mix(0.85 * wide, (54, 20, 110), glow=0.10)
    f.mix(0.85 * ss(0.0, 0.6, c) * wide, (20, 74, 168), glow=0.14)
    f.mix(0.95 * fold * ss(-0.35, 0.45, b), (206, 44, 152), glow=0.45)
    f.mix(0.90 * fold ** 2.6 * ss(-0.1, 0.5, b), (255, 168, 150), glow=0.85)
    f.mix(0.75 * np.clip(1 - np.abs(c) * 4.2, 0, 1) ** 2 * ss(0.5, -0.3, b), (40, 196, 214), glow=0.5)
    f.shade(1 + 0.20 * f.noise(0.05, 7) * wide)
    f.soft(f.seat())
    f.mix(0.9 * f.seat() * ss(1.05, 0.93, f.x), (50, 20, 78), 0.62, glow=0.04)
    low = 2.2 if back and name == "body" else f.h  # (no stars on the seat)

    whole = f

    def star(x, y, size, colour=(255, 255, 255)):
        f = whole.near(x, y, size * 9)
        if f is None:
            return
        d = f.far(x, y)
        f.mix(0.75 * np.exp(-(d / (size * 3.2)) ** 2), colour, glow=0.9)
        f.mix(np.clip((size - d) * P + 0.5, 0, 1), (255, 255, 255), glow=1.0)
        if size > 0.012:
            for ax, ay in ((f.x - x, f.y - y), (f.y - y, f.x - x)):
                f.mix(np.exp(-(ay / (size * 0.34)) ** 2) * ss(size * 8, 0, np.abs(ax)), (255, 255, 255), glow=1.0)
    for _ in range(int(150 * f.w * f.h)):
        x, y = rng.random() * f.w, rng.random() * f.h
        here = f.near(x, y, 0.02)
        if here and y < low:
            here.mix(here.disc(x, y, 0.0035 + 0.0035 * rng.random()), (236, 240, 255), glow=1.0)
    for x, y in scatter(rng, f.w, f.h, 0.36, 400):
        if y < low - 0.05:
            star(x, y, 0.008 + 0.010 * rng.random() ** 2, ((170, 206, 255), (255, 206, 230), (255, 236, 190))[rng.integers(3)])

    def planet(x, y, r, tilt, colours, ring):
        f = whole.near(x, y, r * 2.3)
        if f is None:
            return
        d = f.far(x, y)
        ux, uy = (f.x - x) * np.cos(tilt) + (f.y - y) * np.sin(tilt), -(f.x - x) * np.sin(tilt) + (f.y - y) * np.cos(tilt)
        rr = np.hypot(ux / 2.05, uy / 0.52) / r
        bands = ss(0.60, 0.64, rr) * ss(1.0, 0.96, rr) * (1 - 0.75 * np.exp(-((rr - 0.80) / 0.018) ** 2))
        back_ = uy < 0
        f.mix(bands * back_ * 0.9, ring, glow=0.45)
        f.mix(0.5 * np.exp(-(np.maximum(d - r, 0) / (r * 0.16)) ** 2), colours[1], glow=0.5)
        k = np.clip((r - d) * P + 0.5, 0, 1)
        stripe = 0.5 + 0.5 * np.sin(uy / r * 9 + (1.2 * np.sin(ux / r * 3) if x else 1.1 * (ux / r) ** 2))
        col = np.array(colours[0]) * stripe[..., None] + np.array(colours[1]) * (1 - stripe[..., None])
        # (one in the middle is mirrored: lit from straight above, so both halves agree)
        light = np.clip(1.30 - 0.95 * np.hypot(f.x - x + (r * 0.42 if x else 0), f.y - y + r * 0.45) / (r * 1.7), 0.22, 1.12)
        f.c[:] = f.c * (1 - k[..., None]) + col * light[..., None] * k[..., None]
        f.g[:] = f.g * (1 - k) + 0.50 * light * k
        f.mix(bands * ~back_ * 0.95, ring, glow=0.45)
    if name == "body":
        if not back:
            planet(0, 1.02, 0.30, 0, ((255, 190, 104), (232, 104, 76)), (255, 222, 176))
        else:
            planet(0, 0.88, 0.29, 0, ((128, 232, 236), (52, 128, 232)), (222, 200, 255))
        if not back:
            planet(0.62, 2.74, 0.15, 0.3, ((232, 156, 255), (140, 72, 226)), (196, 232, 255))
    elif name == "belt":
        for x, cols, ring in ((1.10, ((250, 176, 96), (214, 92, 70)), (255, 216, 170)), (1.82, ((120, 220, 226), (48, 116, 214)), (214, 190, 255)), (2.50, ((220, 140, 255), (122, 60, 206)), (186, 226, 255))):
            planet(x, 0.22, 0.082, -0.3, cols, ring)
        f.leather((150, 120, 255))
    elif name == "knees":
        planet(0, 0.49, 0.18, 0, ((120, 220, 226), (48, 116, 214)), (214, 190, 255))
        f.hems((44, 26, 96))
    else:
        planet(0, 0.25, 0.092, 0, ((250, 176, 96), (214, 92, 70)), (255, 216, 170))
        f.hems((44, 26, 96))
    return f


def window(f, x0, y0, rings, colour_of, lead=0.016, seed=1, spokes=12, turn=0.0):
    """Leaded glass: rings round a point, each cut by spokes that step half a pane from one ring to the next."""
    rng = np.random.default_rng(seed)
    d = np.hypot(f.x - x0, f.y - y0)
    a = (np.arctan2(f.x - x0, -(f.y - y0)) + turn) % (2 * np.pi)
    far = np.full(f.m.shape, 9.0)
    pane = np.zeros(f.m.shape, int)
    col = np.zeros(f.c.shape)
    for i, (r0, r1) in enumerate(zip(rings, rings[1:])):
        on = (d >= r0) & (d < r1)
        n = spokes if i else 1
        n = n * (2 if r0 > (1.15 if f.name == 'body' else 0.5) else 1)
        t = a / (2 * np.pi) * n + (0.5 if i % 2 else 0)
        j = np.floor(t).astype(int) % n
        q = np.minimum(d - r0 if r0 else 9, r1 - d)
        if i:
            q = np.minimum(q, np.abs(t - np.round(t)) * 2 * np.pi / n * d)
        far = np.where(on, q, far)
        for p in range(n):
            here = on & (j == p)
            if here.any():
                col[here] = np.array(colour_of(i, p, n), float) * (0.84 + 0.32 * rng.random())
        pane[on] = i * 100 + j[on]
    f.c[:] = col
    # (old glass: streaks and little bubbles, brighter in the middle of each pane, as if the sun stood behind it)
    bright = 0.78 + 0.42 * ss(0.0, 0.10, far) + 0.12 * f.noise(0.05, 31, 0.16) + 0.08 * f.noise(0.018, 32)
    f.shade(bright)
    f.g[:] = np.clip(0.34 * bright, 0, 1)
    f.r[:] = 0.12
    k = np.clip((lead - far) * P + 0.5, 0, 1)
    f.shade(1 - 0.5 * np.exp(-((far - lead) / 0.010) ** 2) * (1 - k))
    f.mix(k, (34, 34, 40), 0.42, 0.5, 0)
    f.mix(k * np.exp(-(far / (lead * 0.45)) ** 2) * 0.55, (150, 152, 164), 0.3, 0.6, 0)


def glass(name, back=False):
    f = Flat(name, (20, 20, 26), 0.2, back)
    GOLD_, AMBER, ORANGE, ROSE, PLUM_, BLUE, TEAL = (255, 214, 84), (252, 166, 36), (240, 98, 30), (218, 38, 84), (122, 34, 150), (34, 70, 196), (18, 150, 166)
    sunrise = [GOLD_, AMBER, ORANGE, ROSE, PLUM_, BLUE, TEAL]

    def warm(shift=0):
        def pick(i, p, n):
            base = sunrise[min(len(sunrise) - 1, max(0, i + shift))]
            other = sunrise[min(len(sunrise) - 1, max(0, i + shift + (1 if p % 2 else 0)))]
            return tuple(0.55 * b + 0.45 * o for b, o in zip(base, other))
        return pick
    if name == "body":
        # (one tall row of teal under the belt at the back: no lead across the seat)
        pick = warm()
        window(f, 0, 0.92, [0, 0.24, 0.50, 0.80, 1.14, 1.38, 3.2] if back else [0, 0.24, 0.50, 0.80, 1.14, 1.52, 1.95, 2.9],
               (lambda i, p, n: (22, 132, 172) if i == 5 else pick(i, p, n)) if back else pick, seed=3 + back, spokes=14, turn=np.pi / 14)
    elif name == "belt":
        # (a row of pointed panes)
        t = f.x / 0.235
        j = np.floor(t).astype(int)
        u = np.abs(t - j - 0.5) * 0.235
        q = np.abs(f.y - 0.22)
        kite_ = (0.1175 - u) - q * 0.56
        inside = kite_ > 0
        far = np.minimum(np.abs(kite_) * 0.87, np.where(inside, 9, np.abs(0.1175 - u) + 9 * (q < 0.05)))
        cols = np.array(sunrise, float)
        f.c = np.where(inside[..., None], cols[j % 7], cols[(j + 3) % 7] * 0.8)
        bright = 0.80 + 0.35 * ss(0, 0.06, far) + 0.10 * f.noise(0.05, 31)
        f.shade(bright)
        f.g[:] = 0.30 * bright
        k = np.clip((0.011 - far) * P + 0.5, 0, 1)
        f.mix(k, (34, 34, 40), 0.42, 0.5, 0)
        f.leather((150, 152, 164))
        f.mix(ss(0.032, 0.026, np.minimum(f.y, f.h - f.y)), (34, 34, 40), 0.42, 0.5, 0)
        f.mix(ss(0.70, 0.68, f.x), (34, 34, 40), 0.42, 0.3, 0)
    elif name == "knees":
        window(f, 0, 0.46, [0, 0.13, 0.28, 0.45, 0.63, 0.82, 1.02, 1.22, 1.5], warm(), 0.013, 8, 12, np.pi / 12)
        f.hems((34, 34, 40), 0.045, 0.4)
    else:
        window(f, 0, 0.25, [0, 0.085, 0.19, 0.31, 0.45, 0.60, 0.76, 0.93, 1.3], warm(), 0.011, 9, 10, np.pi / 10)
        f.hems((34, 34, 40), 0.045, 0.4)
    return f


STEEL, BRASS, INK_ = (150, 152, 158), (206, 150, 70), (24, 24, 28)
# name, rarity, drawing, the singlet's edge, lever, lining, badge (plate, words), tee under it, shoe
THEMES = {
    "chalk": ("CHALK DUST", "Common", chalk, CHALK, STEEL, (70, 72, 80), (CHARCOAL, CHALK), (70, 72, 80)),
    "gymclass": ("GYM CLASS", "Common", gymclass, MINT, STEEL, CREAM, (MINT, CREAM), (236, 234, 228)),
    "denim": ("DENIM", "Common", denim, TAN, BRASS, (96, 56, 26), (TAN, CREAM), (236, 234, 228)),
    "melon": ("WATERMELON", "Uncommon", melon, RIND, STEEL, FLESH, (RIND, PITH), (236, 234, 228)),
    "camo": ("JUNGLE CAMO", "Uncommon", camo, (34, 42, 32), (70, 72, 70), (34, 42, 32), ((34, 42, 32), (206, 186, 130)), (66, 78, 48)),
    "pitlane": ("PIT LANE", "Uncommon", pitlane, INK_, STEEL, (238, 104, 18), (INK_, (238, 238, 234)), (26, 27, 32)),
    "blossom": ("CHERRY BLOSSOM", "Rare", blossom, (248, 186, 206), (226, 160, 140), (236, 140, 156), ((66, 36, 96), (252, 206, 220)), (236, 226, 232)),
    "koi": ("KOI POND", "Rare", koi, (236, 92, 24), STEEL, (236, 92, 24), ((10, 56, 92), (168, 236, 226)), (236, 234, 228)),
    "space": ("DEEP SPACE", "Epic", space, (126, 92, 255), (120, 112, 160), (54, 20, 110), ((16, 12, 40), (200, 180, 255)), (22, 20, 44)),
    "glass": ("STAINED GLASS", "Epic", glass, (34, 34, 40), (70, 72, 80), (122, 34, 150), ((34, 34, 40), (255, 214, 84)), (34, 34, 42)),
}


GLOWS = ("space", "glass")


def make(key):
    _, _, draw, edge, lever, lining, (plate, words), _tee = THEMES[key]
    sides = [side(draw("body", back)) for back in (False, True)]
    c, m, r = wrap(sides, (edge, 0, 0.6), (edge, 0, 0.6))
    for s in sides:
        s.c, s.m = s.g, s.g
    g = wrap(sides, (0, 0, 0), (0, 0, 0))[1]
    body = (c, m, r, g)
    C, M, R, G = np.zeros((N, N, 3)) + 128, np.zeros((N, N)), np.full((N, N), 0.6), np.zeros((N, N))
    for name, x, y, w, h in (("knees", 384, 384, 320, 384), ("wrists", 0, 768, 384, 192), ("belt", 512, 832, 512, 192)):
        a, b, q, e = put(draw(name), w, h)
        C[y:y + h, x:x + w], M[y:y + h, x:x + w], R[y:y + h, x:x + w], G[y:y + h, x:x + w] = a, b, q, e
    # (flat colours: 0 the lever's metal, then shoe, sole and the rest)
    for i, (rgb, metal, rough) in enumerate(((lever, 0.55, 0.32), (INK_, 0, 0.5), ((236, 234, 228), 0, 0.8), ((236, 234, 228), 0, 0.7), ((236, 234, 228), 0, 0.8))):
        C[768:832, 512 + i * 64:576 + i * 64], M[768:832, 512 + i * 64:576 + i * 64], R[768:832, 512 + i * 64:576 + i * 64] = rgb, metal, rough
    b = badge(plate, words)
    h, w = b.m.shape
    C[768:768 + h, 832:832 + w], M[768:768 + h, 832:832 + w], R[768:768 + h, 832:832 + w] = b.c, b.m, b.r
    lit = tuple(min(255, q * 1.25 + 20) for q in lever)
    for x, y, h, rgb, metal, rough in ((960, 768, 32, lit, 0.55, 0.22), (960, 800, 32, tuple(q * 0.35 for q in lining), 0, 0.8), (992, 768, 64, lining, 0, 0.8)):
        C[y:y + h, x:x + 32], M[y:y + h, x:x + 32], R[y:y + h, x:x + 32] = rgb, metal, rough
    for name, made in (("body", body), ("parts", (C, M, R, G))):
        for kind, a in zip(("colour", "metal", "rough", "glow"), (made[0], made[1] * 255, made[2] * 255, made[3] * 255)):
            # (half size for what is not colour, and nothing that is empty: every worn look is pictures a phone has to hold)
            if (kind == "glow" and key not in GLOWS) or (kind == "metal" and name == "body"):
                continue
            picture = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
            (picture if kind == "colour" else picture.resize((N // 2, N // 2), Image.LANCZOS)).save(os.path.join(OUT, f"{key}_{name}_{kind}.png"))
    print("DREW", key)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for key in sys.argv[1:] or THEMES:
        make(key)
    json.dump({k: dict(name=t[0], rarity=t[1], tee=t[7], glow=k in GLOWS) for k, t in THEMES.items()}, open(os.path.join(OUT, "themes.json"), "w"), indent=1)
