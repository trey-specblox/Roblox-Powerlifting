# The four coaches' bodies, VERSION 02: rebuilt against the user's turnaround sheets (References/Coach Concepts,
# CHARACTER_ART_DIRECTION.md §13; user 2026-11-30: "it's like you didn't even use the models for guidance at all, look
# at the gym owner, look how the shoulders are lined up with his torso ... squatavious he's very muscular in the
# reference ... he has no muscles"). [EXPERIMENTAL, waiting for the user's approval; the 01 bodies are kept]
#
# Measured off the sheets (front views; head = the head's width, shoulders = deltoid to deltoid):
#   Gym Owner     head/shoulders 0.385, head 24% of the height: shoulders ~3.8 wide (were ~4.5: "stretched sideways"),
#                 big ROUND delts that sit on the torso's corners, traps sloping into a thick neck, barrel torso, belly
#   Squatavious   head/shoulders ~0.47 (a big head on a tiny powerhouse): every muscle clearly shaped (pecs, a deep
#                 six-pack, round delts, huge biceps, quads and calves)
#   Benchamin     head/shoulders ~0.39: a huge top (shoulders ~4.0, a deep chest, abs) on thin lean legs
#   Sumo          head/shoulders ~0.55: narrow lean shoulders (~2.4), slim limbs, a short torso on long legs
# The heads are scaled in the game (HEAD_SCALE below, the Humanoid's HeadScale); the bodies keep the approved body-05
# method (the shared base mesh reshaped onto each coach's field, on his own skeleton), so the rig, weights and every
# animation still fit.
#   blender -b --python art/scripts/build_coach_bodies_02.py
# Writes art/blender/CoachBodies_02.blend ("CoachBody01_<Coach>" + hands, the names the rig script reads).
import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "CoachBodies_02.blend")

CB = {"__name__": "coach01_lib", "COACH01_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_bodies_01.py")).read(), CB)
OW = {"__name__": "owner01_lib", "OWNER01_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_owner_01.py")).read(), OW)
B, L = CB["B"], CB["L"]
E, C, lerp, log = B["E"], B["C"], B["lerp"], B["log"]

# the game's head scale per coach (from the sheets' head-to-body ratios)
HEAD_SCALE = {"Owner": 1.21, "Squatavious": 1.30, "Benchamin": 1.30, "Sumo": 1.15}
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")


def owner():
    """Extremely stocky and heavily muscled: shoulders big and ROUND but sitting on the torso's corners (not a wide
    flat shelf), traps sloping into a thick neck, a deep chest and upper back, very thick arms, a barrel torso with a
    firm belly low and forward, thick hips and short thick legs."""
    sk = OW["SKELETON"]
    A, K, HJ, W, N, SH, E_, WR = (sk[k] for k in ("A", "K", "HJ", "W", "N", "SH", "E", "WR"))
    CZ = lerp(W, N, 0.60)
    arm_x = 1.46
    m = 1.22
    torso = [
        E((0, 0.02, CZ + 0.04), (0.98, 0.76, 0.90), mirror=False),                                # deep barrel chest
        E((0, -0.08, W + 0.30), (0.96, 0.70, 0.70), blend=0.34, mirror=False),                    # thick waist
        E((0, -0.36, W + 0.12), (0.62, 0.40, 0.46), blend=0.34, mirror=False),                    # firm belly, low
        E((0.66, 0.06, W + 0.20), (0.34, 0.42, 0.44), blend=0.30),                                 # thick sides
        E((0, 0.08, HJ + 0.12), (0.90, 0.52, 0.42), blend=0.34, mirror=False),                    # wide hips
        C((0.84, 0.20, CZ + 0.06), (0.66, 0.18, W + 0.32), 0.30, 0.20, blend=0.26),                # lats
        E((0, 0.46, N - 0.44), (0.72, 0.34, 0.70), blend=0.24, mirror=False),                     # thick upper back
        E((0, 0.06, N + 0.04), (0.60, 0.52, 0.34), blend=0.26, mirror=False),                     # thick neck
        C((0.26, 0.10, N + 0.16), (0.96, 0.06, SH + 0.02), 0.24, 0.26, blend=0.26),               # traps, sloping
        E((arm_x - 0.30, 0.0, SH - 0.20), (0.52, 0.54, 0.56), blend=0.26),                         # ROUND delt, low
        E((0.44, -0.46, CZ + 0.02), (0.60, 0.30, 0.38), blend=0.28, rot=(8, -12, 0)),             # big pec slab
        C((0.14, -0.54, CZ + 0.28), (arm_x - 0.62, -0.30, SH - 0.20), 0.16, 0.21, blend=0.28),     # upper pec
        E((0.40, 0.32, HJ - 0.02), (0.46, 0.35, 0.40), blend=0.20),                                # glutes
        E((0.17, 0.46, W + 0.36), (0.14, 0.12, 0.52), blend=0.14),                                 # erectors
        C((0.10, -0.80, CZ - 0.34), (0.72, -0.64, CZ - 0.24), 0.07, 0.05, blend=0.10, op="carve"), # pec edge
    ]
    arm = [C((arm_x, 0, SH - 0.14), (arm_x, 0, E_ + 0.08), 0.37 * m, 0.30 * m, blend=0.10),
           E((arm_x - 0.03, -0.19 * m, E_ + 0.36), (0.31 * m, 0.29 * m, 0.35), blend=0.12),        # biceps
           E((arm_x + 0.03, 0.19 * m, E_ + 0.44), (0.32 * m, 0.29 * m, 0.42), blend=0.12),         # triceps
           C((arm_x, 0, E_ - 0.10), (arm_x, 0, WR + 0.08), 0.33 * m, 0.21 * m, blend=0.08),        # forearm
           E((arm_x + 0.04, -0.06, E_ - 0.22), (0.29 * m, 0.28 * m, 0.31), blend=0.10)]
    g = 1.18
    leg = [C((0.58, -0.02, HJ + 0.03), (0.5, 0.0, K + 0.12), 0.52 * g, 0.33 * g),
           E((0.84, -0.06, lerp(K, HJ, 0.55)), (0.22 * g, 0.33 * g, 0.48), blend=0.18),
           E((0.58, 0.24, lerp(K, HJ, 0.55)), (0.30 * g, 0.27 * g, 0.46), blend=0.18),
           C((0.5, 0.02, K - 0.04), (0.5, 0.0, A + 0.10), 0.29 * g, 0.18 * g, blend=0.08),
           E((0.5, 0.15, K - 0.32), (0.31 * g, 0.27 * g, 0.33), blend=0.12)] + B["common_feet"](1.16)
    return dict(name="Owner", torso=torso, arm=arm, leg=leg, arm_x=arm_x, pivot_x=1.0, hand=1.55,
                k_shoulder=0.26, k_hip=0.22, skel=sk, tone=0.0)


def abs_and_pecs(sk, depth_y, hw, rows=3, pec=(0.50, 0.26, 0.30), pec_x=0.36, scale=1.0):
    """Raised muscle shapes that show through tight clothes (the sheets' six-packs and pecs): two full pec slabs and
    rows of ab pads, as additions (shallow carved lines alone vanished under a tank)."""
    W, N = sk["W"], sk["N"]
    CZ = lerp(W, N, 0.58)
    out = []
    for sx in (1,):
        out.append(E((pec_x, depth_y - 0.04, CZ + 0.02), tuple(r * scale for r in pec), blend=0.10, rot=(6, -10, 0)))
    top, low = CZ - 0.30 * (N - W) / 1.6, W + 0.06
    for r in range(rows):
        z = lerp(top, low, r / max(rows - 1, 1))
        out.append(E((0.13 * hw, depth_y + 0.02 + 0.02 * r, z), (0.12 * hw, 0.08, 0.10 * (N - W) / 1.6), blend=0.05))
    return out


def squatavious():
    """Tiny and extremely muscular, every muscle shaped (the sheet): the Muscular build's masses on his short skeleton
    WITHOUT the 01 widening and trap ridge (they read as a flat shelf), big round delts, full pecs, a deep six-pack of
    raised pads, big arms, huge quads and calves."""
    spec = B["body_spec"]("Muscular")
    sk = CB["SKELETONS"]["Squatavious"]
    s = CB["moved"](spec, sk)
    s["torso"] = CB["scale_x"](CB["adds_only"](s["torso"]), 0.92, 1.0)        # (a narrower frame: the sheet's V)
    s["arm"] = CB["scale_x"](s["arm"], 0.92)
    W, N, SH, HJ, K, A = sk["W"], sk["N"], sk["SH"], sk["HJ"], sk["K"], sk["A"]
    s["torso"] = s["torso"] + [
        C((0.26, 0.10, N + 0.12), (0.92, 0.06, SH + 0.02), 0.20, 0.25, blend=0.24),               # traps, sloping
        E((spec["arm_x"] * 0.92 - 0.24, 0.0, SH - 0.12), (0.44, 0.46, 0.46), blend=0.22),          # round delts
    ] + abs_and_pecs(sk, -0.42, 1.0)
    s["arm"] = CB["thinner"](s["arm"], 1.14)
    s["leg"] = CB["thinner"](s["leg"][:-2], 1.14) + B["common_feet"](1.10) + [
        E((0.72, -0.12, lerp(K, HJ, 0.55)), (0.24, 0.30, 0.30), blend=0.16),                       # quad sweep
        E((0.36, -0.20, lerp(K, HJ, 0.40)), (0.18, 0.18, 0.22), blend=0.14),                       # teardrop
        E((0.50, 0.18, K - 0.17), (0.27, 0.24, 0.19), blend=0.12)]                                 # calf
    s.update(name="Squatavious", hand=1.40, tone=0.030, arm_x=spec["arm_x"] * 0.92, pivot_x=spec["pivot_x"] * 0.92)
    return s


def benchamin():
    """A huge top (a deep chest, big round shoulders a little narrower than 01, thick arms, abs) on thin lean legs."""
    s = CB["benchamin"]()
    s["arm_x"] = 1.55
    s["pivot_x"] = 1.0
    s["tone"] = 0.030
    s["torso"] = [sh for sh in s["torso"] if not (sh[0] == "ellipsoid" and abs(sh[1][0][0] - 1.44) < 1e-6)] + [
        E((1.30, 0.0, L["SH"] - 0.12), (0.48, 0.50, 0.52), blend=0.22)] + abs_and_pecs(L, -0.50, 1.1, pec=(0.56, 0.28, 0.34), pec_x=0.42)
    big = B["body_spec"]("BigBuff")
    s["arm"] = [(k, ((a[0][0] - big["arm_x"] + 1.55, a[0][1], a[0][2]),) + tuple(a[1:]) if k == "ellipsoid" else
                 ((a[0][0] - big["arm_x"] + 1.55, a[0][1], a[0][2]), (a[1][0] - big["arm_x"] + 1.55, a[1][1], a[1][2]))
                 + tuple(a[2:]), bl, op, mi) for k, a, bl, op, mi in s["arm"]]
    return s


def sumo():
    """Lean and lanky: narrow shoulders, a slim short torso, slim long limbs (the 01 skeleton: long legs and arms)."""
    spec = B["body_spec"]("Fit")
    s = CB["moved"](spec, CB["SKELETONS"]["Sumo"])
    s["torso"] = CB["scale_x"](CB["adds_only"](s["torso"]), 0.86, 0.86)
    s["arm"] = CB["thinner"](CB["scale_x"](s["arm"], 0.86), 0.80)
    A = CB["SKELETONS"]["Sumo"]["A"]
    s["leg"] = CB["thinner"](s["leg"][:-2], 0.74) + B["common_feet"](0.98) + [
        E((0.5, -0.06, A + 0.02), (0.17, 0.26, 0.13), blend=0.12)]
    s.update(name="Sumo", arm_x=spec["arm_x"] * 0.86, pivot_x=spec["pivot_x"] * 0.86, hand=1.10, tone=0.026)
    return s


SPECS = {"Owner": owner, "Squatavious": squatavious, "Benchamin": benchamin, "Sumo": sumo}


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    HANDS = B["load_hands"]()
    main = B["new_collection"]("CoachBodies02")
    preview = B["new_collection"]("Preview")
    got = CB["load_from_bodies05"](["Base05_Fit"])
    base = got["Base05_Fit"]
    preview.objects.link(base)
    base.hide_render = base.hide_viewport = True
    fit_spec = B["body_spec"]("Fit")
    fit_spec["skel"] = L
    fit_field = CB["CoachField"](fit_spec)
    base_co = np.array([v.co for v in base.data.vertices], dtype=np.float32)
    mirror, _w = B["mirror_map"](base_co)
    nb = B["neighbour_table"](base.data)
    open_hand = HANDS["make_hand"]("Open", preview)
    for i, c in enumerate(ORDER):
        spec = SPECS[c]()
        if spec.get("tone", 0) > 0:
            spec = CB["tone"](spec)
        field = CB["CoachField"](spec)
        X = B["reshape"](base_co, None, nb, fit_field, field, fit_spec, spec, mirror)
        me = base.data.copy()
        me.name = "CoachBody01_" + c
        me.vertices.foreach_set("co", X.astype(np.float32).ravel())
        me.update()
        obj = bpy.data.objects.new("CoachBody01_" + c, me)
        main.objects.link(obj)
        unfolded = B["unfold"](obj)
        if c == "Owner":
            OW["smooth_traps"](obj, spec)
        for p in me.polygons:
            p.use_smooth = True
        me.materials.clear()
        me.materials.append(B["skin_material"]())
        q = B["quality"](obj, base, field)
        for sd in ("Left", "Right"):
            CB["place_hand"](open_hand.data, sd, spec, "CoachBody01_%s_%sHand" % (c, sd), main)
        obj["head_scale"] = HEAD_SCALE[c]
        print("[Bodies02]", c, q, "unfolded", unfolded, flush=True)
    bpy.data.objects.remove(open_hand, do_unlink=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    print("[Bodies02] saved", OUT_BLEND, flush=True)


if globals().get("BODIES02_AS_LIBRARY") is not True:
    build()
