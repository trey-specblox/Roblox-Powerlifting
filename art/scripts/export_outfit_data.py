# A FITTED OUTFIT AS GAME DATA (2026-12-21): the garments of a .blend, fitted on a body taken out of the game (as
# build_referee_suit_01.py does), written as text the server builds one bendable piece from (src/server/Economy/
# MuscleOutfit.luau), the same way the muscle body itself comes into the game. Nothing is uploaded.
#
#   blender -b --gpu-backend opengl <file>.blend --python art/scripts/export_outfit_data.py -- <Outfit> [<object prefix>]
# writes src/server/Economy/MuscleOutfitData/<Outfit>/c00.txt ... (base64, 150,000 characters each).
#
# Every mesh object named "<prefix>_<Item>__<Part>" goes in. Blender (x, y, z) -> Roblox (-x, z, y), studs, feet on 0.
# Format OUT1: "OUT1"; u8 parts, each a name (u8 length + text); u8 colours, each a name + 3 u8 RGB; u32 points, u32
# triangles; per point 3 x i16 (1/2000 stud), u8 how many body parts it follows (at most 3), each u8 part + u8 share;
# per triangle 3 x u16 points + u8 colour. A piece may hold 20,000 triangles and 65,535 points at most.
import base64
import os
import struct
import sys

import bpy

ROOT = r"D:\Powerlifting Roblox"
args = sys.argv[sys.argv.index("--") + 1:]
OUTFIT = args[0]
PREFIX = (args[1] if len(args) > 1 else OUTFIT) + "_"
FOLDER = os.path.join(ROOT, "src", "server", "Economy", "MuscleOutfitData", OUTFIT)
CHUNK = 150000
SCALE = 2000
MOST = 3


def srgb(x):
    x = max(0.0, min(1.0, x))
    return round(255 * (12.92 * x if x <= 0.0031308 else 1.055 * x ** (1 / 2.4) - 0.055))


# (the women's clothes are fitted on the slim body blown up to the tools' size: build_gym_looks_01.py)
rig = bpy.data.objects.get(PREFIX[:-1] + "Rig")
FIT = float(rig.get("fit_scale", 1.0)) if rig else 1.0
names, colours, colour_of = [], [], {}
points, tris = [], []
lost = 0
for o in sorted((o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(PREFIX) and "__" in o.name),
                key=lambda o: o.name):
    item = o.name[len(PREFIX):].split("__")[0]
    c = o.data.materials[0]
    rgb = tuple(srgb(x) for x in c.diffuse_color[:3])         # (the garment tools set the colour there)
    if item not in colour_of:
        colour_of[item] = len(colours)
        colours.append((item, rgb))
    group = {}
    for g in o.vertex_groups:
        if g.name not in names:
            names.append(g.name)
        group[g.index] = names.index(g.name)
    base = len(points)
    mw = o.matrix_world
    for v in o.data.vertices:
        q = (mw @ v.co) * FIT
        w = sorted(((g.weight, group[g.group]) for g in v.groups if g.weight > 1e-3), reverse=True)[:MOST]
        if not w:                                                # (left without a share by a merge: its neighbour's)
            near = min((u for u in o.data.vertices if any(g.weight > 1e-3 for g in u.groups)), key=lambda u: (u.co - v.co).length)
            assert (near.co - v.co).length < 0.6, "a point of %s follows nothing" % o.name
            w = sorted(((g.weight, group[g.group]) for g in near.groups if g.weight > 1e-3), reverse=True)[:MOST]
            lost += 1
        total = sum(x for x, _ in w)
        share = [round(255 * x / total) for x, _ in w]
        share[0] += 255 - sum(share)
        points.append(((-q.x, q.z, q.y), [(i, s) for (_, i), s in zip(w, share) if s > 0]))
    o.data.calc_loop_triangles()
    for t in o.data.loop_triangles:
        tris.append((base + t.vertices[0], base + t.vertices[1], base + t.vertices[2], colour_of[item]))
assert len(tris) <= 20000 and len(points) <= 65535, "too much for one piece: %d triangles" % len(tris)

b = bytearray(b"OUT1")


def text(s):
    e = s.encode()
    b.append(len(e))
    b.extend(e)


b.append(len(names))
for n in names:
    text(n)
b.append(len(colours))
for n, rgb in colours:
    text(n)
    b.extend(rgb)
b += struct.pack("<II", len(points), len(tris))
for p, w in points:
    b += struct.pack("<hhh", *(round(x * SCALE) for x in p))
    b.append(len(w))
    for i, s in w:
        b += bytes((i, s))
for t in tris:
    b += struct.pack("<HHHB", *t)
s = base64.b64encode(bytes(b)).decode()
os.makedirs(FOLDER, exist_ok=True)
n = 0
for i in range(0, len(s), CHUNK):
    with open(os.path.join(FOLDER, "c%02d.txt" % n), "w", newline="\n") as f:
        f.write(s[i:i + CHUNK])
    n += 1
for f in os.listdir(FOLDER):
    if f.endswith(".txt") and int(f[1:3]) >= n:
        os.remove(os.path.join(FOLDER, f))
print("OUTFIT (%d lost points found a neighbour)" % lost)
print("OUTFIT %s: %d points, %d triangles, %d characters in %d files; follows %s; colours %s" % (
    OUTFIT, len(points), len(tris), len(s), n, names, colours))
