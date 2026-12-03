# Turns a Poly Haven sky panorama (equirectangular .hdr, CC0) into Roblox's six sky faces, or a preview.
# Video study (References/Realistic Map Study.md, step 9): "turn the panorama into Roblox's six sky faces with its sun
# where the real sun is". The panorama is turned round so its sun's compass direction matches the game's sun light
# (Lighting:GetSunDirection), and the sun's height is reported so the game's ClockTime can match it.
#
#   blender -b --python art/scripts/make_skybox.py -- preview <in.hdr> <out.png>
#   blender -b --python art/scripts/make_skybox.py -- faces <in.hdr> <out_folder> <sun_x> <sun_z> [exposure]
#
# Roblox axes: Y up, the camera's default look is -Z. Faces: Ft looks -Z, Bk +Z, Lf -X, Rt +X, Up +Y, Dn -Y (each
# 1024 px, sRGB PNG). Tone mapping: exposure so the sky's median sits mid-grey, a soft filmic curve, gamma 2.2.

import math
import os
import sys

import bpy
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
mode, src = argv[0], argv[1]

img = bpy.data.images.load(src)
W, H = img.size
pix = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)[::-1, :, :3]  # top row first
lum = pix @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)

# The sun: the brightest spot (a small blur first, so one hot pixel does not win).
k = 9
small = lum[: H // 2]  # sky half only
row = np.convolve(small.mean(axis=1), np.ones(1), "same")
yy, xx = np.unravel_index(np.argmax(small), small.shape)
sun_u, sun_v = (xx + 0.5) / W, (yy + 0.5) / H
sun_lon = (sun_u - 0.5) * 2 * math.pi  # 0 = the panorama's middle
sun_lat = (0.5 - sun_v) * math.pi
print(f"SUN pixel ({xx}, {yy}) of {W}x{H}: {math.degrees(sun_lat):.1f} deg up, {math.degrees(sun_lon):.1f} deg from the middle")

median = float(np.median(lum[: H // 2]))


def tonemap(rgb, exposure):
    x = rgb * (0.35 / max(median, 1e-6)) * exposure
    x = (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)  # ACES-like
    return np.clip(x, 0, 1) ** (1 / 2.2)


def save_png(arr, path):
    h, w = arr.shape[:2]
    out = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[..., :3] = arr[::-1]
    out.pixels = rgba.ravel()
    out.filepath_raw = path
    out.file_format = "PNG"
    out.save()


def sample(dirs, turn):
    """Bilinear lookup of directions (N x 3, Roblox axes) in the panorama, turned by `turn` radians about Y."""
    x, y, z = dirs[:, 0], dirs[:, 1], dirs[:, 2]
    lon = np.arctan2(x, -z) - turn  # 0 = looking -Z
    lat = np.arcsin(np.clip(y / np.linalg.norm(dirs, axis=1), -1, 1))
    u = (lon / (2 * math.pi) + 0.5) % 1.0 * W - 0.5
    v = (0.5 - lat / math.pi) * H - 0.5
    u0 = np.floor(u).astype(int)
    v0 = np.clip(np.floor(v).astype(int), 0, H - 2)
    fu, fv = (u - u0)[:, None], np.clip(v - v0, 0, 1)[:, None]
    u0 %= W
    u1 = (u0 + 1) % W
    return (pix[v0, u0] * (1 - fu) * (1 - fv) + pix[v0, u1] * fu * (1 - fv) + pix[v0 + 1, u0] * (1 - fu) * fv
            + pix[v0 + 1, u1] * fu * fv)


if mode == "preview":
    out = argv[2]
    small_img = pix[:: max(1, H // 256), :: max(1, W // 512)]
    save_png(tonemap(small_img, 1.0), out)
    print("PREVIEW", out)
elif mode == "faces":
    folder, sun_x, sun_z = argv[2], float(argv[3]), float(argv[4])
    exposure = float(argv[5]) if len(argv) > 5 else 1.0
    os.makedirs(folder, exist_ok=True)
    # Turn so the panorama's sun lies along the game's sun direction (compass only).
    want_lon = math.atan2(sun_x, -sun_z)
    turn = want_lon - sun_lon
    N = 1024
    a = (np.arange(N) + 0.5) / N * 2 - 1
    A, Bv = np.meshgrid(a, -a)  # A: right, Bv: up (image top = +1)
    A, Bv = A.ravel(), Bv.ravel()
    one = np.ones_like(A)
    faces = {
        "Ft": np.stack([A, Bv, -one], 1),
        "Bk": np.stack([-A, Bv, one], 1),
        "Lf": np.stack([-one, Bv, -A], 1),
        "Rt": np.stack([one, Bv, A], 1),
        "Up": np.stack([A, one, -Bv], 1),
        "Dn": np.stack([A, -one, Bv], 1),
    }
    for name, dirs in faces.items():
        rgb = sample(dirs, turn).reshape(N, N, 3)
        save_png(tonemap(rgb, exposure), os.path.join(folder, f"Sky{name}.png"))
    print(f"FACES {folder} turned {math.degrees(turn):.1f} deg; sun {math.degrees(sun_lat):.1f} deg up")
print("DONE")
