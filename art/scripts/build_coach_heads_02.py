# The coaches' head pieces, VERSION 02: rebuilt against the turnaround sheets (full pass, 2026-11-30; user: the Gym
# Owner's headband "looks like a hard plastic hat. And now a smooth breathable headband"; Squatavious's hair "just
# stopped forming after the headband ... not just a hard concrete plastic hat on top of their head like a Lego";
# Benchamin: "the model even has how the hat is supposed to look"). [EXPERIMENTAL; heads_01 kept]
#
#   Gym Owner:    a SOFT fabric headband: thin, following the forehead, slightly puffed, soft creases at the back, a
#                 navy top stripe, a flat front patch (the game prints CENTRAL on it), a soft knot and two fabric tails
#   Squatavious:  hair over the whole top and down the sides and back below the band (the sheet), thick slightly
#                 curved flame spikes growing out of it (hair clumps, not cones on a cap), a soft yellow band over it
#   Benchamin:    a STRUCTURED trucker cap worn backwards: a taller domed crown with six panel seams, white mesh panels
#                 with a hole pattern at the face, the snapback arch and strap over the forehead, the red back panel, a
#                 curved red brim behind, a top button; brown hair puffing out under it; the full beard
#   Sumo:         full layered hair swept back, over the ears and down to the nape (the sheet); the 01 beard
# Head space as heads_01 (the head's centre at the origin, front -Y, up +Z, head scale 1: the game scales them with the
# coach's HeadScale, build_coach_bodies_02.HEAD_SCALE).
#   blender -b --python art/scripts/build_coach_heads_02.py
# Writes art/blender/CoachHeads_02.blend ("CoachHeads02": <Coach>_<Piece>, head space).
import math
import os

import bpy
import numpy as np

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "CoachHeads_02.blend")
H1 = {"__name__": "heads01_lib", "HEADS01_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_heads_01.py"), encoding="utf-8").read(), H1)
head_sdf, shell, smax, smin, round_cone, v3 = (H1[k] for k in ("head_sdf", "shell", "smax", "smin", "round_cone", "v3"))
strand_grooves, top_z, HEAD_H = H1["strand_grooves"], H1["top_z"], H1["HEAD_H"]
H1["HL"]["VOXEL"] = 0.006


def ellipsoid(P, c, r):
    q = (P - np.asarray(c, np.float32)) / np.asarray(r, np.float32)
    return (np.linalg.norm(q, axis=1) - 1.0) * float(min(r))


def soft_band(P, z0, z1, a, t, back_folds=True):
    """A soft fabric band round the head between heights z0 and z1: `t` thick from `a` above the head, puffed a
    little across its height, soft rounded edges, a few gentle creases toward the back where it is tied."""
    mid, half = (z0 + z1) / 2, (z1 - z0) / 2
    u = np.clip(1 - ((P[:, 2] - mid) / half) ** 2, 0, 1)
    puff = 0.006 * u
    th = np.arctan2(P[:, 0], -P[:, 1])
    folds = 0.0
    if back_folds:
        back = np.clip((np.abs(th) - 1.8) / 1.0, 0, 1)
        folds = 0.006 * back * np.sin(P[:, 2] * 90.0 + th * 3.0)
    hd = head_sdf(P)
    layer = np.maximum(hd - (a + t + puff + folds), a - hd)
    return smax(layer, smax(z0 - P[:, 2], P[:, 2] - z1, 0.012), 0.012)


def ribbon(P, pts, w, th):
    """A soft flat fabric strip through `pts` (flattened ellipsoid beads, merged)."""
    d = None
    for i in range(len(pts) - 1):
        a, b = np.asarray(pts[i], np.float32), np.asarray(pts[i + 1], np.float32)
        for k in range(4):
            c = a + (b - a) * (k / 4)
            e = ellipsoid(P, c, (w, th, w * 0.9))
            d = e if d is None else smin(d, e, 0.02)
    return d


# ------------------------------------------------------------------------------------------------- the coach head
# v03 (2026-12-01): every sheet head is as tall as it is wide but ROUNDS OFF into a dome on top (the bald Gym Owner
# shows it most); the default Roblox head is a flat-topped block. The coaches get their own head mesh: the same
# width, height and jaw as the default head (so faces and pieces sit as before) with a much bigger top rounding.
HEAD_FT = 0.40                                   # top rounding (the default head: 0.28 top and bottom)


def coach_head_sdf(P):
    F = np.where(P[:, 2] > 0, HEAD_FT, H1["HEAD_F"]).astype(np.float32)
    q = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2) - (H1["HEAD_R"] - F)
    w = np.abs(P[:, 2]) - (H1["HEAD_H"] - F)
    outside = np.sqrt(np.maximum(q, 0) ** 2 + np.maximum(w, 0) ** 2)
    return np.minimum(np.maximum(q, w), 0) + outside - F


def coach_top_z(x, y):
    r = math.hypot(x, y)
    R, H = H1["HEAD_R"], H1["HEAD_H"]
    if r <= R - HEAD_FT:
        return H
    return (H - HEAD_FT) + math.sqrt(max(HEAD_FT ** 2 - (r - (R - HEAD_FT)) ** 2, 0.0))


H1["head_sdf"], H1["top_z"] = coach_head_sdf, coach_top_z       # (heads_01's helpers, beards, moustaches use it too)
head_sdf, top_z = coach_head_sdf, coach_top_z


def coach_head(P):
    return coach_head_sdf(P)


# ------------------------------------------------------------------------------------------------- the Gym Owner
# (the sheet: the band from just above the eyes over the upper forehead, the bald dome above it; a chunky knot at the
#  back and two wide fabric tails hanging down to the jaw)
def owner_headband(P):
    band = soft_band(P, 0.18, 0.43, 0.0, 0.05)
    knot = ellipsoid(P, (0.0, 0.62, 0.33), (0.15, 0.10, 0.13))
    t1 = ribbon(P, [(0.05, 0.64, 0.28), (0.11, 0.70, 0.06), (0.15, 0.72, -0.16), (0.19, 0.72, -0.36)], 0.075, 0.022)
    t2 = ribbon(P, [(-0.05, 0.64, 0.28), (-0.10, 0.71, 0.08), (-0.17, 0.73, -0.12), (-0.22, 0.73, -0.30)], 0.075, 0.022)
    return smin(smin(band, knot, 0.04), np.minimum(t1, t2), 0.03)


def owner_stripe(P):
    return soft_band(P, 0.415, 0.49, 0.0, 0.05)


def owner_patch(P):
    hd = head_sdf(P)
    layer = np.maximum(hd - 0.068, 0.045 - hd)
    rect = np.maximum(np.abs(P[:, 0]) - 0.19, np.abs(P[:, 2] - 0.305) - 0.07) - 0.035
    return smax(smax(layer, rect, 0.01), P[:, 1] + 0.3, 0.01)


# ------------------------------------------------------------------------------------------------- Squatavious
def squat_spikes():
    """(x, y, height, base radius, outward lean): a dense crown of FAT flames (the sheet): 1 + 6 + 8 + 10, wide bases
    overlapping, the middle ones about a head tall, the outer ring fanning out over the band."""
    out = [(0.0, -0.02, 1.10, 0.21, 0.02)]
    for k in range(6):
        a = 2 * math.pi * (k + 0.3) / 6
        out.append((0.21 * math.sin(a), -0.21 * math.cos(a), 1.00 + 0.07 * math.sin(k * 1.9), 0.20, 0.12))
    for k in range(8):
        a = 2 * math.pi * (k + 0.55) / 8
        out.append((0.39 * math.sin(a), -0.39 * math.cos(a), 0.84 + 0.08 * math.sin(k * 2.3), 0.19, 0.26))
    for k in range(10):
        a = 2 * math.pi * (k + 0.1) / 10
        out.append((0.52 * math.sin(a), -0.52 * math.cos(a), 0.60 + 0.07 * math.sin(k * 1.4), 0.17, 0.42))
    return out


SQ_BAND = (0.19, 0.58)


def squat_hair(P):
    th = np.arctan2(P[:, 0], -P[:, 1])
    front = np.clip((np.abs(th) - 1.05) / 0.45, 0, 1)                # (the face's sides stay clear: from the ears back)
    line = 0.21 + (-0.28 - 0.21) * front                             # short neat hair below the band (sides, back)
    hd = head_sdf(P)
    base = smax(np.maximum(hd - 0.05, -hd), line - P[:, 2], 0.04)
    spikes = None
    for x, y, h, r, lean in squat_spikes():
        z0 = max(top_z(x, y), SQ_BAND[1] - 0.02)                     # every flame starts at the band's top edge or above
        rr = math.hypot(x, y) + 1e-6
        ox, oy = x / rr, y / rr
        p0 = v3(x * 0.92, y * 0.92, z0 - 0.06)
        p1 = v3(x + ox * lean * h * 0.25, y + oy * lean * h * 0.25, z0 + h * 0.36)
        p2 = v3(x + ox * lean * h * 0.75, y + oy * lean * h * 0.75, z0 + h)
        s_ = smin(round_cone(P, p0, p1, r, r * 0.66), round_cone(P, p1, p2, r * 0.66, 0.02), 0.05)
        spikes = s_ if spikes is None else smin(spikes, s_, 0.03)
    spikes = smax(spikes, (SQ_BAND[1] - 0.06) - P[:, 2], 0.03)       # (nothing of them below the band's top)
    hair = smin(base, spikes, 0.06)
    up = np.clip((P[:, 2] - 0.65) / 0.2, 0, 1)
    low = np.clip((0.18 - P[:, 2]) / 0.15, 0, 1) * np.clip((P[:, 2] - line) / 0.08, 0, 1)
    hair = hair + strand_grooves(P, 40, 0.010, wave=0.3) * up + strand_grooves(P, 60, 0.004, wave=0.2) * low
    return hair


def squat_band(P):
    return soft_band(P, SQ_BAND[0], SQ_BAND[1], 0.055, 0.05, back_folds=False)   # (the sheet: a deep band over the hair)


# ------------------------------------------------------------------------------------------------- Benchamin
CAP_IN, CAP_T = 0.06, 0.045


def cap_line(P):
    t = np.clip((P[:, 1] + 0.6) / 1.2, 0, 1)
    return 0.21 + (0.02 - 0.21) * t              # its rim: just above the eyes at the face, lower at the back (sheet)


def crown(P):
    hd = head_sdf(P)
    dome = ellipsoid(P, (0.0, 0.02, 0.36), (0.71, 0.73, 0.46))     # a tall structured crown (top ~0.82)
    outer = smin(hd - (CAP_IN + CAP_T), dome, 0.10)
    inner = smin(hd - CAP_IN, dome + CAP_T, 0.10)
    sh = np.maximum(outer, -inner)
    sh = smax(sh, cap_line(P) - P[:, 2], 0.015)
    arch = ellipsoid(P, (0.0, -0.75, 0.62), (0.18, 0.6, 0.20))        # the snapback opening above the strap
    sh = smax(sh, -arch, 0.015)
    seams = 0.006 * np.clip(1 - np.abs(np.sin(3.0 * np.arctan2(P[:, 0], -P[:, 1]))) / 0.08, 0, 1) * (P[:, 2] > 0.35)
    return sh + seams


def bench_cap_mesh(P):
    c = smax(crown(P), P[:, 1] - 0.05, 0.015)
    th = np.arctan2(P[:, 0], -P[:, 1])
    holes = 0.009 * np.clip((np.sin(th * 46.0) * np.sin(P[:, 2] * 70.0) - 0.55) / 0.45, 0, 1)
    return c + holes


def bench_cap_red(P):
    back = smax(crown(P), 0.05 - P[:, 1], 0.015)
    # the brim behind the head: big, curved down at its sides and pointing back and a little down (the sheet)
    by = P[:, 1] - 0.55
    bz = 0.14 - 0.18 * (P[:, 0] / 0.48) ** 2 - 0.40 * np.clip(by / 0.6, 0, 1)
    brim = np.maximum(np.abs(P[:, 2] - bz) - 0.026, np.maximum(np.abs(P[:, 0]) - 0.48, np.maximum(-by, by - 0.62)))
    brim = smax(brim, np.sqrt(P[:, 0] ** 2 + (P[:, 1] - 0.55) ** 2) - 0.64, 0.03) - 0.008
    button = ellipsoid(P, (0.0, 0.02, 0.83), (0.06, 0.06, 0.035))
    return smin(np.minimum(back, button), brim, 0.03)


def bench_cap_strap(P):
    hd = head_sdf(P)
    layer = np.maximum(hd - (CAP_IN + 0.03), CAP_IN - hd)
    rect = np.maximum(np.abs(P[:, 0]) - 0.20, np.abs(P[:, 2] - 0.40) - 0.035) - 0.008
    holes = 0.02 * np.clip((np.sin(P[:, 0] * 110.0) - 0.7) / 0.3, 0, 1) * (np.abs(P[:, 2] - 0.40) < 0.012)
    return smax(smax(layer, rect, 0.006), P[:, 1] + 0.3, 0.01) + holes


def bench_hair(P):
    """Brown hair: through the snapback arch, puffing out under the cap at the sides (wavy, over the ears down to the
    beard) and down the back to the nape, flaring a little at its ends (the sheet)."""
    th = np.arctan2(P[:, 0], -P[:, 1])
    u = np.clip((0.30 - P[:, 1]) / 0.52, 0, 1)
    nape = (-0.44 + 0.30 * u * u + 0.03 * np.sin(th * 10.0)) - P[:, 2]
    sides = smax(nape, -0.26 - P[:, 1], 0.05)
    top = 0.50 - P[:, 2]
    region = np.minimum(sides, top)
    hd = head_sdf(P)
    low = np.clip((0.20 - P[:, 2]) / 0.5, 0, 1)
    wav = 0.02 * np.sin(P[:, 2] * 18.0 + th * 3.0) * low
    hair = smax(np.maximum(hd - (0.10 + 0.10 * low + wav), -hd), region, 0.03)
    return hair + strand_grooves(P, 46, 0.010, wave=2.4)


def bench_beard(P):
    """The sheet's beard: full and rounded, about as wide as the head, from the cheeks under the eyes to well below
    the chin, a heavy moustache over the smile, wavy hair lines; the mouth shows."""
    region = smax(H1["jaw_line"](P, -0.05, 0.10, 0.30, 0.52), H1["before_ear"](P), 0.06)
    region = smax(region, -H1["mouth_clear"](P), 0.03)
    beard = smax(H1["beard_shell"](P, 0.16), region, 0.03)
    chin = round_cone(P, v3(0, -0.34, -0.46), v3(0, -0.38, -0.64), 0.38, 0.28)
    chin = smax(chin, -H1["mouth_clear"](P), 0.03)
    full = smin(smin(beard, chin, 0.10), H1["moustache"](P, 0.085, 0.07), 0.03)
    th = np.arctan2(P[:, 0], -P[:, 1])
    lines = 0.012 * (0.5 + 0.5 * np.sin(th * 34.0 + 2.2 * np.sin(P[:, 2] * 9.0)))
    return full + lines


# ------------------------------------------------------------------------------------------------- Sumo
def eli(P, c, r, pitch=0.0, yaw=0.0):
    """An ellipsoid turned by pitch (about x, + tips its +y end down) and yaw (about z), degrees."""
    q = P - np.asarray(c, np.float32)
    cp, sp = math.cos(math.radians(pitch)), math.sin(math.radians(pitch))
    cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    x = q[:, 0] * cy + q[:, 1] * sy
    y = -q[:, 0] * sy + q[:, 1] * cy
    y, z = y * cp + q[:, 2] * sp, -y * sp + q[:, 2] * cp
    k = np.stack([x / r[0], y / r[1], z / r[2]], axis=1)
    return (np.linalg.norm(k, axis=1) - 1.0) * float(min(r))


def sumo_hair(P):
    """The sheet's hair, built from BIG swept locks (broad flattened shapes, not rods) over a thin base: a lifted,
    parted quiff at the front, a row of locks over the top sweeping back, locks down the back to the nape with their
    tips pointing down, and locks swept back over the ears at the sides; soft creases between them."""
    th = np.arctan2(P[:, 0], -P[:, 1])
    t = np.clip((P[:, 1] + 0.6) / 1.2, 0, 1)
    side = np.clip(np.abs(np.sin(th)), 0, 1)
    line = 0.30 * (1 - t) - 0.36 * t
    line = line * (1 - side * 0.6) + side * 0.6 * (-0.10)
    hd = head_sdf(P)
    d = np.maximum(hd - 0.06, -hd)
    locks = [eli(P, (0.04, -0.40, 0.70), (0.34, 0.26, 0.19), pitch=-20)]               # the quiff
    for x in (-0.36, -0.18, 0.0, 0.18, 0.36):                                            # over the top, sweeping back
        locks.append(eli(P, (x, -0.02, 0.76 - 0.12 * abs(x) / 0.36), (0.17, 0.52, 0.14), pitch=14, yaw=-10 * x / 0.36))
    for x in (-0.40, -0.14, 0.14, 0.40):                                                 # down the back, tips down
        locks.append(eli(P, (x * 1.05, 0.50, 0.26), (0.18, 0.20, 0.44), pitch=18, yaw=12 * x / 0.4))
    for sx in (-1, 1):                                                                   # the sides, back over the ears
        locks.append(eli(P, (sx * 0.58, -0.04, 0.26), (0.15, 0.44, 0.30), pitch=10, yaw=8 * sx))
        locks.append(eli(P, (sx * 0.50, 0.30, 0.52), (0.18, 0.36, 0.20), pitch=20, yaw=-14 * sx))
    for L_ in locks:
        d = smin(d, L_, 0.05)
    d = smax(d, line - P[:, 2], 0.03)
    part = eli(P, (-0.22, -0.30, 0.90), (0.03, 0.40, 0.12))
    d = smax(d, -part, 0.02)
    lines = 0.007 * (0.5 + 0.5 * np.sin(P[:, 0] * 70.0 + 3.0 * np.sin(P[:, 1] * 3.0)))
    return d + lines


def sumo_beard(P):
    """Short and trimmed (the sheet): a thin beard along the jaw, a pointed chin tuft and a curled moustache."""
    region = smax(H1["jaw_line"](P, -0.20, 0.02, 0.28, 0.52), H1["before_ear"](P), 0.05)
    region = smax(region, -H1["mouth_clear"](P), 0.03)
    beard = smax(H1["beard_shell"](P, 0.06), region, 0.02)
    tuft = round_cone(P, v3(0, -0.52, -0.42), v3(0, -0.50, -0.78), 0.15, 0.03)
    tuft = smax(tuft, -H1["mouth_clear"](P), 0.02)
    m = None
    for sx in (-1, 1):                                                   # the moustache, its ends curling up
        c = smin(round_cone(P, v3(0.02 * sx, -0.66, -0.07), v3(0.20 * sx, -0.62, -0.10), 0.055, 0.04),
                 round_cone(P, v3(0.20 * sx, -0.62, -0.10), v3(0.27 * sx, -0.56, -0.05), 0.04, 0.02), 0.02)
        m = c if m is None else smin(m, c, 0.02)
    full = smin(smin(beard, tuft, 0.06), m, 0.02)
    th = np.arctan2(P[:, 0], -P[:, 1])
    return full + 0.006 * (0.5 + 0.5 * np.sin(th * 40.0 + 1.5 * np.sin(P[:, 2] * 8.0)))


PIECES = {   # (triangle budgets cut 2026-12-01 for four coaches on screen: ~4,000 per coach's head pieces at most)
    "Shared_Head": (coach_head, "Skin", 1600),
    "Owner_Headband": (owner_headband, "Red", 1300),
    "Owner_HeadbandStripe": (owner_stripe, "Dark", 500),
    "Owner_HeadbandPatch": (owner_patch, "Dark", 200),
    "Squatavious_Hair": (squat_hair, "Blond", 3000),
    "Squatavious_Headband": (squat_band, "Yellow", 700),
    "Benchamin_CapMesh": (bench_cap_mesh, "White", 1000),
    "Benchamin_CapRed": (bench_cap_red, "Red", 1000),
    "Benchamin_CapStrap": (bench_cap_strap, "White", 200),
    "Benchamin_Hair": (bench_hair, "Brown", 1500),
    "Benchamin_Beard": (bench_beard, "Brown", 1900),
    "Sumo_Hair": (sumo_hair, "SaltPepper", 2200),
    "Sumo_Beard": (sumo_beard, "GreyBrown", 1500),
}

def tidy(o, min_faces=40):
    """Drop tiny loose islands and turn every island outward by its signed volume (check_models: no inside-out
    faces)."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(o.data)

    def islands():
        seen, out = set(), []
        for f in bm.faces:
            if f.index in seen:
                continue
            stack, isl = [f], []
            seen.add(f.index)
            while stack:
                g = stack.pop()
                isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index)
                            stack.append(h)
            out.append(isl)
        return out
    bm.faces.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[f for isl in islands() if len(isl) < min_faces for f in isl], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()
    for isl in islands():
        vol = 0.0
        for g in isl:
            vs = g.verts
            for i in range(1, len(vs) - 1):
                vol += vs[0].co.dot(vs[i].co.cross(vs[i + 1].co))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isl)
    bm.to_mesh(o.data)
    bm.free()


if globals().get("HEADS02_AS_LIBRARY") is not True:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    main = bpy.data.collections.new("CoachHeads02")
    bpy.context.scene.collection.children.link(main)
    H1["LO"], H1["HI"] = (-1.15, -1.1, -0.95), (1.15, 1.2, 1.90)
    for name, (fn, colour, budget) in PIECES.items():
        o = H1["make_piece"](name, fn, colour, budget, main)
        tidy(o)
        print("[Heads02]", name, H1["triangles"](o), o["folds_smoothed"], flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print("[Heads02] saved", OUT_BLEND, flush=True)
