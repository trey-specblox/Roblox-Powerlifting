# Where the bar sits in the live muscle body's grip hands: RESTING ON THE PALM, between the fingers and the inner hand,
# in the SAME approved hands (2026-12-06, user: "ALL I WANTED YOU TO DO Is lower the fucking bar position ... In between
# the fingers and innderhand, resting on the palm ... Have the same hand"; and the hard rule: never reshape a body
# part, References/Character Animation Quality.md 5.0 rule 0).
#
# The hand meshes are NOT touched: every key below holds the shape exactly as export_body_morph shapes dumped it
# (shapes.npz). Only the bar point changes. Each grip was drawn round a bar hole (build_cartoon_hands_04: GRIP_C,
# HEEL_C, BENCH_C; hole radius 0.062 hand units, its palm-side wall on the palm's front face y = -0.135). The bar's
# centre goes one bar radius off the palm at that height, so the bar touches the palm; the hand grows with the arms
# (k = 1 + 0.62 x arms) and the class, so that point differs per body: four bar points (arms 0/1 x class 59/120, MBD2
# kind 4, blended like the game blends them), one unchanged mesh.
#
#   blender -b art/blender/GeneratedBodies_02_V2_Jointed.blend --python art/scripts/muscle_grip_points_01.py -- \
#       <shapes.npz> <out grips.npz>
# The hand-space -> rest placement of each swap was fitted exactly (chamfer 0) by scratch grip/icp_swap.py.
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
_src = open(os.path.join(SCRIPTS, "export_body_morph.py"), encoding="utf-8").read()
EBM = {"__name__": "ebm"}
exec(_src[:_src.index("argv = sys.argv")], EBM)

BAR_R = float(os.environ.get("GRIP_BAR_R", "0.10"))     # the game bar's shaft radius (Barbell_02)
PALM_FRONT = -0.135                                     # the palm's front face (hand space y, build_cartoon_hands_04)
HOLE_Z = {"Grip": -0.40, "SquatGrip": -0.19, "BenchGrip": -0.265}
# (2026-12-06, user, squat: "the palm of the hand is sitting underneath the bar, where the bar is resting on the palm and
#  the bar is sitting inside the hand partially on the palm, and the fingers just resting on top the bar sticking out
#  PASS the barbell"): the squat bar rests on the palm at its heel, z -0.16 (scanned along the palm: toward the finger
#  base the hooked fingers start and the bar went 0.05-0.10 into them; at -0.16 it touches the palm and stays out of the
#  fingers on every body, <= 0.01), SQUAT_SINK of its radius into the palm (0); the hand itself is unchanged
BAR_Z = dict(HOLE_Z, SquatGrip=float(os.environ.get("SQUAT_BAR_Z", "-0.16")))
SINK = {"Grip": 0.0, "SquatGrip": float(os.environ.get("SQUAT_SINK", "0.0")), "BenchGrip": 0.0}
SQUAT_SEARCH = os.environ.get("SQUAT_SEARCH", "1") == "1"
# (2026-12-06, the user drew a dot the bar's size inside the squat hand's finger curl: "the bar can be perfectly placed on
#  where I put the dot ... move the forearm and hand so the bar" sits there): from the palm-contact spot the bar goes
#  SQUAT_DOT_FRAC of the way toward the deepest point of the finger curl (the hook's inner corner, measured on the
#  untouched SquatGrip cross-section, scratch grip/high/corner.py: Left (x 1.2332, z 2.3469) in the final frame; the
#  right hand mirrors x). The hand is unchanged; the solver then moves hand and forearm onto the bar.
SQUAT_DOT_FRAC = float(os.environ.get("SQUAT_DOT_FRAC", "0.8"))
SQUAT_CURL_APEX = {"Left": (1.2332, 2.3469), "Right": (-1.2332, 2.3469)}
SQUAT_INTO = 0.012                                      # (how far the bar may touch into the hand's outline)
OLD_HOLE = 0.062
KEYS = [(0.0, 59), (1.0, 59), (0.0, 120), (1.0, 120)]   # (arms level, class kg)
# (checks only: GRIP_KEYS="0,53;1,53;0.5,83" solves those bodies exactly instead, to compare with the game's blend)
if os.environ.get("GRIP_KEYS"):
    KEYS = [(float(a), float(b)) for a, b in (kv.split(",") for kv in os.environ["GRIP_KEYS"].split(";"))]
FIT = r"D:/ClaudeScratch/anims_v2/grip/swap_fit.json"


def outline_slices(V, T, n=9):
    """The hand's outline in cross-sections across the bar (planes y = const, the bar along +Blender Y)."""
    lo, hi = V.min(0), V.max(0)
    out = []
    for y in np.linspace(lo[1] + 0.15 * (hi[1] - lo[1]), hi[1] - 0.15 * (hi[1] - lo[1]), n):
        segs = []
        for tri in T:
            p = V[tri]
            sd = p[:, 1] - y
            q = []
            for i in range(3):
                a, b = i, (i + 1) % 3
                if (sd[a] > 0) != (sd[b] > 0):
                    t = sd[a] / (sd[a] - sd[b])
                    r = p[a] + t * (p[b] - p[a])
                    q.append((r[0], r[2]))
            if len(q) == 2:
                segs.append(q)
        S = np.array(segs)
        out.append((S[:, 0], S[:, 1]))
    return out


def clearance(c, S):
    """Least signed distance (+ outside the hand's solid, - inside) of the point c = (x, z) over the sections."""
    worst = 1e9
    P = np.array([c])
    for A, B in S:
        AB = B - A
        L2 = np.maximum((AB * AB).sum(1), 1e-12)
        t = np.clip(((P[:, None] - A[None]) * AB[None]).sum(2) / L2, 0, 1)
        dist = np.linalg.norm(A[None] + AB[None] * t[..., None] - P[:, None], axis=2).min(1)
        dv = np.array((0.0123, 1.0))
        den = dv[0] * AB[:, 1] - dv[1] * AB[:, 0]
        den = np.where(np.abs(den) > 1e-12, den, 1)
        w = A[None] - P[:, None]
        s_ = (w[..., 0] * AB[:, 1] - w[..., 1] * AB[:, 0]) / den
        u = (w[..., 0] * dv[1] - w[..., 1] * dv[0]) / den
        inside = ((s_ > 0) & (u >= 0) & (u <= 1)).sum(1) % 2 == 1
        worst = min(worst, float(np.where(inside, -dist, dist)[0]))
    return worst


def class_size(kg):
    if kg < 59:                                          # (the 53 kg starter: one factor in every direction)
        return max(kg, 53) / 59.0, max(kg, 53) / 59.0
    m = kg / 59.0
    return m ** 0.56, m ** 0.30          # (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))


def fist_grow(kg):
    return float(os.environ.get("GRIP_FIST_GROW") or 0.20 + 0.42 * max(0.0, min(1.0, (kg - 59) / 61.0)))


def main(shapes_in, out):
    sh = np.load(shapes_in)
    fit = json.load(open(FIT))
    rig = bpy.data.objects["SkinnyRig"]
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    d = {"KEYS": np.array(KEYS, dtype=np.float32)}
    for shape in HOLE_Z:
        for sd in ("Left", "Right"):
            key = "Shape_%s_%s" % (shape, sd)
            ft = fit["%s_%s" % (shape, sd)]
            sR, tt = ft["s"] * np.array(ft["R"]), np.array(ft["t"])
            obj = bpy.data.objects["Skinny_%s%s" % (shape, sd)]
            mw = np.array(obj.matrix_world)
            hb, lb = rig.data.bones[sd + "Hand"], rig.data.bones[sd + "LowerArm"]
            fa, fb = rig.matrix_world @ lb.head_local, rig.matrix_world @ lb.tail_local
            fax = (fb - fa).normalized()
            fist = bpy.data.objects["Skinny_Fist" + sd]
            fw = [fist.matrix_world @ v.co for v in fist.data.vertices]
            ftt = [(q - fa).dot(fax) for q in fw]
            t0, span = min(ftt), max(ftt) - min(ftt)
            band = [q - fa - fax * (q - fa).dot(fax) for q, t in zip(fw, ftt) if t < t0 + 0.25 * span]
            off = Vector([(min(q[i] for q in band) + max(q[i] for q in band)) / 2 for i in range(3)])
            off = np.array((off - fax * off.dot(fax))[:])
            piv = np.array((rig.matrix_world @ hb.head_local)[:])
            turn = EBM["grip_turn"](shape, sd, piv)          # (the same turn the dumped shape got)
            Rt = turn[0] if turn is not None else np.eye(3)

            def place(h):
                p = mw[:3, :3] @ (sR @ np.asarray(h) + tt) + mw[:3, 3] - off
                return Rt @ (p - piv) + piv
            C = Rt @ mw[:3, :3] @ sR                          # hand-space directions -> the final frame
            designed = place((0.0, PALM_FRONT - OLD_HOLE, HOLE_Z[shape]))
            print("[GripPoints] %s: designed hole %s, tunnel point used before %s" % (
                key, np.round(designed, 3), np.round(turn[1] - np.array(EBM["BAR_SHIFT"].get("%s_%s" % (shape, sd), (0, 0, 0))), 3)
                if turn is not None else "-"))
            for i, (arms, kg) in enumerate(KEYS):
                # (2026-12-07, THICKNESS BY CLASS, MuscleBody: the fist grows x1.20 with the arms on the lean 59 kg body
                #  and x1.62 on the big 120 kg one, so the every-stat-max 59 kg key is a x1.20 hand now, not x1.62)
                k = 1.0 + fist_grow(kg) * arms
                w, h = class_size(kg)
                u = (w * w * h) ** (1.0 / 3.0)                # (the hands grow evenly with the class, 2026-12-06)
                sy = np.linalg.norm(np.array((u, u, u)) * (C @ np.array((0.0, 1.0, 0.0)))) * k
                r_hand = BAR_R / sy                            # the bar's radius in this body's hand units
                d[key + "_P%d" % i] = sh[key + "_P"]           # (the mesh, untouched, in every key)
                d[key + "_N%d" % i] = sh[key + "_N"]
                z = BAR_Z[shape]
                if shape == "SquatGrip" and SQUAT_SEARCH:
                    # (each body: the bar on the palm as far toward the fingers' curl as it goes without entering the
                    #  fingers, SQUAT_INTO at most; a big hand on the thin bar took it to the wrist's edge otherwise)
                    S = outline_slices(sh[key + "_P"], sh[key + "_T"])
                    for zc in np.arange(-0.14, -0.32, -0.01):
                        hc = place((0.0, PALM_FRONT - r_hand, zc))
                        if r_hand - clearance((hc[0], hc[2]), S) <= SQUAT_INTO:
                            z = zc
                        else:
                            break
                hp = place((0.0, PALM_FRONT - r_hand * (1.0 - SINK[shape]), z))
                if shape == "SquatGrip" and SQUAT_DOT_FRAC > 0:
                    ax_, az_ = SQUAT_CURL_APEX[sd]
                    hp = hp.copy()
                    hp[0] += SQUAT_DOT_FRAC * (ax_ - hp[0])
                    hp[2] += SQUAT_DOT_FRAC * (az_ - hp[2])
                d[key + "_H%d" % i] = hp
                if shape == "SquatGrip" and sd == "Left":
                    print("[GripPoints]   squat bar on the palm at z %.2f" % z)
                if sd == "Left":
                    print("[GripPoints]   arms %.1f class %d: bar radius %.3f hand units (hole %.3f): %s" % (
                        arms, kg, r_hand, OLD_HOLE, "fits, a gap toward the fingertips" if r_hand <= OLD_HOLE
                        else "wider than the hole by %.3f: the fingers' inner side meets the bar" % (r_hand - OLD_HOLE)))
            d[key + "_T"] = sh[key + "_T"]
            # the palm's outward normal (hand space -y) in the final frame, Blender axes: for "palm under the bar"
            pn = C @ np.array((0.0, -1.0, 0.0))
            d[key + "_PN"] = pn / np.linalg.norm(pn)
    # (2026-12-07, user approved: the Grip's thumb flattened from the side only, thin_grip_thumb_01.py)
    if os.environ.get("GRIP_THUMB_FLAT", "1") == "1":
        _TG = {"__name__": "thin_grip_thumb_lib"}
        exec(open(os.path.join(SCRIPTS, "thin_grip_thumb_01.py"), encoding="utf-8").read(), _TG)
        _TG["thin_grip_thumb"](d, EBM)
    np.savez(out, **d)
    print("[GripPoints] wrote", out)


a = sys.argv[sys.argv.index("--") + 1:]
main(a[0], a[1])
