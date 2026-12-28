"""
THE ROSE QUEEN, Brunhild's default dress (References/Brunhild Study.md, picture art/ui/women/brunhild_outfits_03.png): the cloth.
The shapes are made by src/server/Economy/MuscleGown.luau; the pattern is IN the cloth, nothing is stuck on it.
    rose_body_*    the fitted bodice and the shorts, half a figure: left edge = middle of the front, right edge = middle of the back
                   (u = angle round the body), 0-0.8 = shoulder to belt, 0.8-1 = below the belt. Bottom strip: the binding's two colours.
    rose_parts_*   0-384: three petals (deep to blush) and ivory satin; 384-768: blouse, knee sleeve, boot; 768-960: wrist wrap, gold satin, flat colours
The gold thread is art/ui/women/gold_embroidery_01.png (ElevenLabs image, 2026-12-25).
Run: python art/scripts/make_rose_queen_textures_01.py -> art/ui/brunhild/rose_<body|parts>_<colour|metal|rough>.png
"""
import os
import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "ui", "brunhild")
THREAD = Image.open(os.path.join(HERE, "..", "ui", "women", "gold_embroidery_01.png")).convert("RGB")
# the four motifs in it: vine, medallion, tall ornament, garland
MOTIF = {"vine": (36, 36, 164, 534), "rose": (196, 212, 490, 368), "tall": (524, 72, 640, 492), "garland": (666, 240, 1010, 350)}
N = 1024
rng = np.random.default_rng(5)
GOLD = (222, 168, 78)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ramp(t, stops):
    t = np.clip(t, 0, 1)
    return np.stack([np.interp(t, [s[0] for s in stops], [s[1][c] for s in stops]) for c in range(3)], -1)


def noise(h, w, size, seed):
    r = np.random.default_rng(seed).random((max(2, h // size), max(2, w // size)))
    a = np.asarray(Image.fromarray((r * 255).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255
    return a * 2 - 1


class Cloth:
    """A picture with its colour, how metal and how rough it is."""
    def __init__(self, h, w, colour, rough):
        self.c = np.zeros((h, w, 3)) + np.array(colour, float)
        self.m, self.r = np.zeros((h, w)), np.zeros((h, w)) + rough

    def mix(self, k, colour, metal=0.0, rough=None):
        k = np.clip(k, 0, 1)
        self.c = self.c * (1 - k[..., None]) + np.array(colour, float) * k[..., None]
        self.m = self.m * (1 - k) + metal * k
        if rough is not None:
            self.r = self.r * (1 - k) + rough * k

    def shade(self, f):
        self.c = self.c * f[..., None]

    def sew(self, name, x, y, w, h, turn=0, flip=False):
        """A motif in gold thread, its middle at x, y, w by h pixels; the cloth is a little dented round it."""
        im = THREAD.crop(MOTIF[name])
        if flip:
            im = im.transpose(Image.FLIP_LEFT_RIGHT)
        im = im.resize((max(2, int(w)), max(2, int(h))), Image.LANCZOS)
        if turn:
            im = im.rotate(turn, expand=True, resample=Image.BICUBIC)
        H, W = self.m.shape
        full = Image.new("RGB", (W, H))
        full.paste(im, (int(x - im.width / 2), int(y - im.height / 2)))
        a = np.asarray(full, float)
        k = ss(26, 74, a.max(-1))
        halo = np.asarray(Image.fromarray((k * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), float) / 255
        self.shade(1 - 0.35 * halo)
        self.c = self.c * (1 - k[..., None]) + np.clip(a * 1.12 + 10, 0, 255) * k[..., None]
        self.m = self.m * (1 - k) + 0.45 * k
        self.r = self.r * (1 - k) + 0.36 * k


def velvet(h, w, seed=1):
    v = Cloth(h, w, (132, 13, 38), 0.86)
    v.shade(1 + 0.05 * noise(h, w, 3, seed) + 0.07 * noise(h, w, 40, seed + 1))
    return v


def body():
    S = 1024
    x, d = np.meshgrid(np.linspace(0, 1, S), np.linspace(0, 1.25, int(S * 1.25)), indexing="xy")  # x: middle to side; d: 0 shoulder, 1 belt
    H, W = x.shape
    px = S  # pixels a unit
    sides = []
    for back in (False, True):
        v = velvet(H, W, 11 + back)
        # the figure's own shading, softly: light over the bust, dark toward the sides and into the waist
        v.shade(1.10 - 0.30 * ss(0.55, 1.0, x) - 0.20 * ss(0.80, 1.0, d) * (d < 1.0))
        if not back:
            v.shade(1 + 0.20 * np.exp(-(((x - 0.36) / 0.20) ** 2 + ((d - 0.47) / 0.13) ** 2)) - 0.16 * np.exp(-(((x - 0.36) / 0.26) ** 2 + ((d - 0.66) / 0.05) ** 2)))
        # seams: a dark line, a thin light beside it
        seam = (0.47 - 0.20 * ss(0.30, 1.0, d)) if not back else (0.50 - 0.22 * ss(0.25, 1.0, d))
        on = (d > (0.40 if not back else 0.18)) & (d < 1.0)
        v.shade(1 - 0.42 * np.exp(-((x - seam) / 0.006) ** 2) * on)
        v.shade(1 + 0.28 * np.exp(-((x - seam - 0.014) / 0.007) ** 2) * on)
        if back:
            v.mix(np.exp(-(x / 0.007) ** 2) * (d < 1.0), GOLD, 0.4, 0.4)
        # gold thread
        if back:
            v.sew("vine", 0.62 * px, 0.70 * px, 0.20 * px, 0.56 * px, turn=8)
            v.sew("tall", 0.0, 0.62 * px, 0.17 * px, 0.60 * px)
        else:
            v.sew("vine", 0.62 * px, 0.68 * px, 0.21 * px, 0.58 * px, turn=8)
            v.sew("tall", 0.0, 0.80 * px, 0.12 * px, 0.34 * px)
            # the sweetheart: ivory over it, a gold edge along it
            line = np.where(x < 0.27, 0.485 - 0.115 * np.sin(np.clip(x / 0.27, 0, 1) * np.pi / 2) ** 0.8, 0.37 - 0.42 * (np.maximum(x - 0.27, 0) / 0.30) ** 1.8)
            over = ss(0.004, -0.004, d - line)
            ivory = ramp(0.5 + 0.18 * noise(H, W, 60, 3) + 0.10 * np.sin(x * 160), [(0, (182, 156, 118)), (1, (228, 210, 178))])
            v.c = v.c * (1 - over[..., None]) + ivory * over[..., None]
            v.r = v.r * (1 - over) + 0.5 * over
            v.mix(np.exp(-((d - line) / 0.008) ** 2), GOLD, 0.45, 0.35)
            v.shade(1 - 0.35 * np.exp(-((d - line - 0.022) / 0.012) ** 2))
            v.mix(np.exp(-(((d - line - 0.040) / 0.0035) ** 2)) * (np.sin(x * 260) > -0.2), GOLD, 0.45, 0.35)
        # the shorts under the skirt: plain
        k = ss(1.0, 1.02, d)
        v.mix(k, (104, 9, 30), 0, 0.85)
        sides.append(v)
    return wrap(sides, (GOLD, 0.45, 0.36), ((212, 190, 152), 0, 0.5))


def wrap(sides, edge, over):
    """The drawn front and back laid round the body: an oval 1 wide, 0.62 deep. `edge`, `over`: the binding's two flat colours."""
    H, W = sides[0].m.shape
    u, w = np.meshgrid((np.arange(N) + 0.5) / N, (np.arange(N) + 0.5) / N, indexing="xy")
    a = np.clip((u - 0.003) / 0.994, 0, 1) * np.pi
    y = np.clip((w - 0.003) / 0.952, 0, 1)
    far = 1 / np.sqrt(np.sin(a) ** 2 + (np.cos(a) / 0.62) ** 2)
    X = np.clip(np.sin(a) * far, 0, 1) * (W - 1)
    Y = np.clip(np.where(y < 0.8, y / 0.8, 1 + (y - 0.8) / 0.2 * 0.25) / 1.25, 0, 1) * (H - 1)

    def read(f):
        x0, y0 = np.clip(X.astype(int), 0, W - 2), np.clip(Y.astype(int), 0, H - 2)
        fx, fy = X - x0, Y - y0
        if f.ndim == 3:
            fx, fy = fx[..., None], fy[..., None]
        return (f[y0, x0] * (1 - fx) + f[y0, x0 + 1] * fx) * (1 - fy) + (f[y0 + 1, x0] * (1 - fx) + f[y0 + 1, x0 + 1] * fx) * fy
    front = a < np.pi / 2
    out = []
    for name in ("c", "m", "r"):
        f, b = read(getattr(sides[0], name)), read(getattr(sides[1], name))
        k = front[..., None] if f.ndim == 3 else front
        out.append(np.where(k, f, b))
    c, m, r = out
    c[980:, :48], m[980:, :48], r[980:, :48] = edge
    c[980:, 48:], m[980:, 48:], r[980:, 48:] = over
    return c, m, r


def petal(k, seed):
    v, u = np.meshgrid(np.linspace(0, 1, 384), np.linspace(-1, 1, 256), indexing="ij")
    stops = [[(0, (84, 5, 24)), (0.40, (140, 14, 44)), (0.72, (196, 44, 84)), (0.92, (232, 122, 146)), (1, (246, 178, 190))],
             [(0, (96, 7, 30)), (0.30, (160, 22, 56)), (0.60, (212, 66, 104)), (0.85, (238, 142, 164)), (1, (248, 190, 202))],
             [(0, (120, 12, 40)), (0.30, (184, 38, 76)), (0.55, (224, 92, 126)), (0.82, (242, 164, 182)), (1, (250, 204, 212))]][k]
    edge = np.clip(1 - np.abs(u), 0, 1)
    # (pale only at the very rim, the way a rose's petal is)
    t = v * 0.90 + 0.10 * v * noise(384, 256, 50, seed) + 0.34 * ss(0.16, 0.0, edge) * ss(0.15, 0.7, v) + 0.04
    c = ramp(t, stops)
    fan = u / (0.35 + 0.65 * ss(0, 0.6, v))
    vein = np.abs(np.sin(fan * 17 + 0.35 * np.sin(v * 9))) ** 10
    c = c * (1 - 0.10 * vein * (1 - 0.6 * v))[..., None]
    c = c * (1 - 0.22 * np.exp(-(u / 0.035) ** 2) * (1 - v))[..., None]
    c = c * (1.04 - 0.16 * np.abs(u) ** 2 + 0.05 * noise(384, 256, 4, seed + 3))[..., None]
    return c, np.zeros(u.shape), np.full(u.shape, 0.55)


def satin(h, w, base, seed, cloth=0.32):
    v, u = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing="ij")
    return v, u, np.zeros((h, w)), np.full((h, w), cloth)


# (deeper than it looks in the picture: the gym floor's light is twice the entrance's and a paler ivory went plain white there)
IVORY = [(0, (126, 98, 64)), (0.30, (182, 154, 114)), (0.62, (214, 192, 154)), (1, (234, 218, 188))]


def parts():
    c, m, r = np.zeros((N, N, 3)), np.zeros((N, N)), np.full((N, N), 0.6)

    def put(x, y, made):
        h, w = made[1].shape
        c[y:y + h, x:x + w], m[y:y + h, x:x + w], r[y:y + h, x:x + w] = made
    for k in range(3):
        put(k * 256, 0, petal(k, 20 + k))
    # ivory satin: the bow's loops (0-0.55: the knot is at the left), its tails below
    v, u, mm, rr = satin(384, 256, None, 0)
    fold = 0.62 + 0.20 * np.sin(v * 58 + u * 3) * (1 - 0.65 * u) + 0.10 * np.sin(v * 23 + 1) - 0.32 * ss(0.22, 0, u)
    tail = 0.64 + 0.16 * np.cos((u - 0.5) * 15) + 0.05 * np.sin(v * 14) - 0.10 * ss(0.72, 0.56, v)
    hem = np.where(v > 0.55, ss(0.055, 0.03, np.minimum(u, 1 - u)), 0)
    a = ramp(np.where(v < 0.55, fold, tail), IVORY)
    a = a * (1 - hem[..., None] * 0.18)
    put(768, 0, (a, mm, rr))
    # the blouse: soft gathers at both ends, smooth in the middle
    v, u, mm, rr = satin(384, 384, None, 0, 0.42)
    pull = np.clip(np.abs(v - 0.45) / 0.45, 0, 1) ** 1.6
    a = ramp(0.70 + 0.20 * pull * np.sin(u * 2 * np.pi * 7.5 * 1.0) + 0.05 * noise(384, 384, 60, 31) - 0.10 * pull, IVORY)
    put(0, 384, (a, mm, rr))
    # knee sleeve: 320 by 384, the front's middle at the left edge
    k = velvet(384, 320, 41)
    v, u = np.meshgrid(np.linspace(0, 1, 384), np.linspace(0, 1, 320), indexing="ij")
    k.shade(1.06 - 0.22 * ss(0.4, 1, u))
    for y in (0.055, 0.945):
        k.mix(np.exp(-((v - y) / 0.011) ** 2), GOLD, 0.45, 0.36)
    for y in (0.095, 0.905):
        k.mix(np.exp(-((v - y) / 0.005) ** 2), GOLD, 0.45, 0.36)
    k.sew("rose", 0, 0.50 * 384, 0.60 * 320, 0.36 * 384)
    put(384, 384, (k.c, k.m, k.r))
    # boot shaft: ivory in front with gold laces, rose velvet round the sides and back
    b = Cloth(384, 320, (212, 190, 152), 0.5)
    b.shade(1 + 0.03 * noise(384, 320, 6, 51))
    b.mix(ss(0.36, 0.38, u), (132, 13, 38), 0, 0.85)
    b.mix(np.exp(-((u - 0.37) / 0.010) ** 2), GOLD, 0.45, 0.36)
    lace = np.abs(((v * 3) % 1) - 0.5) * 2  # 0..1 zigzag
    b.shade(1 - 0.35 * np.exp(-((u - lace * 0.17 - 0.012) / 0.034) ** 2) * (u < 0.26))
    b.mix(np.exp(-((u - lace * 0.20) / 0.022) ** 2) * (u < 0.25), (206, 146, 52), 0.35, 0.36)
    b.sew("tall", 0.68 * 320, 0.5 * 384, 0.22 * 320, 0.74 * 384)
    put(704, 384, (b.c, b.m, b.r))
    # wrist wrap: 384 by 192, a rose on the outside and on the inside
    w = velvet(192, 384, 61)
    v, u = np.meshgrid(np.linspace(0, 1, 192), np.linspace(0, 1, 384), indexing="ij")
    for y in (0.08, 0.92):
        w.mix(np.exp(-((v - y) / 0.020) ** 2), GOLD, 0.45, 0.36)
    w.sew("rose", 0.5 * 384, 0.5 * 192, 0.52 * 384, 0.62 * 192)
    w.sew("garland", 0, 0.5 * 192, 0.40 * 384, 0.24 * 192)
    w.sew("garland", 384, 0.5 * 192, 0.40 * 384, 0.24 * 192)
    put(0, 768, (w.c, w.m, w.r))
    v, u, mm, rr = satin(192, 128, None, 0)
    a = ramp(0.60 + 0.24 * np.sin(v * 40 + u * 4), [(0, (122, 76, 22)), (0.5, (204, 150, 62)), (1, (250, 210, 128))])
    put(384, 768, (a, mm + 0.45, rr))
    for i, (rgb, metal, rough) in enumerate([(GOLD, 0.45, 0.36), ((212, 190, 152), 0, 0.5), ((132, 13, 38), 0, 0.85), ((58, 40, 34), 0, 0.7), ((212, 190, 152), 0, 0.5)]):
        put(512 + i * 64, 768, (np.zeros((64, 64, 3)) + rgb, np.zeros((64, 64)) + metal, np.zeros((64, 64)) + rough))
    return c, m, r


if __name__ == "__main__":
    for name, made in (("body", body()), ("parts", parts())):
        for kind, a in zip(("colour", "metal", "rough"), (made[0], made[1] * 255, made[2] * 255)):
            Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, f"rose_{name}_{kind}.png"))
    print("done")
