# The Gym Owner's light stubble as a see-through texture (user 2026-11-30: the stubble shell "looks very weird, like a
# jaw sticking out"): a Decal on the Head's front face, laid over the game's own face like a classic Roblox face. Dark
# speckles fading in along the jaw and the chin below the mouth, the mouth and cheeks clear. The decal covers the
# head's whole front (1.2 x 1.2 studs), so the picture is laid out in head space: u = x across the face (-0.6..0.6,
# left to right as seen from the front), v = height (+0.6 top .. -0.6 bottom); the mouth about -0.06..-0.26 up.
#   python art/scripts/make_owner_stubble.py  ->  art/images/OwnerStubble.png (512 x 512, transparent)
import math
import os
import random

from PIL import Image, ImageFilter

ROOT = r"D:\Powerlifting Roblox"
OUT = os.path.join(ROOT, "art", "images", "OwnerStubble.png")
N = 512
COLOUR = (52, 36, 28)


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def density(x, z):
    """How much stubble at head-space (x, z): along the jaw and the chin, fading in from a line that climbs from -0.26
    under the mouth to -0.02 at the sides; none on the mouth."""
    t = smooth(0.22, 0.48, abs(x))
    line = -0.26 + 0.18 * t
    d = smooth(line + 0.05, line - 0.06, z)                  # fades in below the line
    mouth = ((x / 0.22) ** 2 + ((z + 0.16) / 0.13) ** 2)
    d *= smooth(1.0, 1.6, mouth)
    d *= smooth(0.62, 0.50, abs(x))                           # (the decal's edges: the head's sides)
    d *= smooth(-0.62, -0.50, z)
    return d


def main():
    random.seed(7)
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for j in range(N):
        z = 0.6 - 1.2 * (j + 0.5) / N
        for i in range(N):
            x = -0.6 + 1.2 * (i + 0.5) / N
            d = density(x, z)
            if d <= 0.0:
                continue
            base = 0.30 * d                                   # a soft shadow
            dot = 0.55 * d if random.random() < 0.42 else 0.0  # the hairs
            a = min(1.0, base + dot)
            px[i, j] = COLOUR + (int(a * 105),)  # light stubble
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    img.save(OUT)
    print("[Stubble] wrote", OUT)


main()
