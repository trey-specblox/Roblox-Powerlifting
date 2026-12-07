# The muscle body's Grip hand (deadlift, and the muscle bench since 2026-12-07): the thumb flattened FROM THE SIDE only.
#
# User 2026-12-07, deadlift close-up from the three-quarter angle: "the thumb should not be this wide or thick"; after an
# even thinning: "You made it thinner the wrong way, from the FRONT the finger is good, so revert what you did, but from
# the SIDE, that wide area of skin just looks weird" -> approved ("Looks right") with the version below.
#
# Only the thumb's own points move (the thumb and its root muscle, found with the hand builder's own fields,
# build_cartoon_hands_04 grip_thumb / grip_field), across the thumb along the hand's front-back axis (hand Y, which the
# deadlift's front camera looks along), toward the thumb's centre line. Its width seen from the front, its path round
# the bar, its length and the rest of the hand stay exactly as they were. The last stretch to the tip flattens half as
# much, so it never turns into a blade or a spike. Same on both hands (each side's own hand space). All four keys of a
# grips file hold the same mesh (the game scales it), so all four get the same new points; the normals follow the
# changed faces only.
#
# Called by muscle_grip_points_01.py before it writes the grips file; also on its own:
#   blender -b art/blender/GeneratedBodies_02_V2_Jointed.blend --python art/scripts/thin_grip_thumb_01.py -- \
#       <grips in> <grips out>
import json
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

SCRIPTS = os.path.join(r"D:\Powerlifting Roblox", "art", "scripts")
FIT = r"D:/ClaudeScratch/anims_v2/grip/swap_fit.json"     # (hand space -> rest placement of each swap, as muscle_grip_points_01)
SIDE_FACTOR = 0.35            # how much of the thumb's thickness seen from the side is kept (1 = unchanged)
MARGIN, OFFSET = 0.08, 0.02   # how the thumb's points blend into the palm and fingers (hand units)

_HL = {"__name__": "hands_lib", "CARTOON_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_hands_04.py")).read(), _HL)
v3, rc, smin, rbox, ell = _HL["v3"], _HL["round_cone"], _HL["smin"], _HL["round_box"], _HL["ellipsoid"]
_ROOT = v3(0.15, -0.06, -0.19)
# the thumb's centre line (its root muscle, then grip_thumb's segments) and radii
CL = [_ROOT + v3(-0.05, 0.02, 0.04), _ROOT, _HL["around_bar"](120, 0.20, 0.135), _HL["around_bar"](165, 0.232, 0.075),
      _HL["around_bar"](195, 0.228, 0.035)]
RAD = [0.085, 0.076, 0.071, 0.067, 0.062]


def _thumb_field(P):
    d = rc(P, CL[0], CL[1], 0.085, 0.078)
    for i in range(1, len(CL) - 1):
        d = np.minimum(d, rc(P, CL[i], CL[i + 1], RAD[i], RAD[i + 1]))
    return d


def _rest_field(P):
    """The hand without the thumb (palm, wrist, knuckles, the wrapped fingers), as grip_field builds them."""
    FINGERS, KZ = _HL["FINGERS"], _HL["KNUCKLE_Z"]
    d = smin(rbox(P, v3(0, 0.0, -0.23), v3(0.205, 0.135, 0.175), 0.11), ell(P, v3(*_HL["WRIST"]), v3(0.115, 0.088, 0.10)), 0.06)
    fingers = None
    for name in FINGERS:
        x, r, lift, _l = FINGERS[name]
        d = smin(d, ell(P, v3(x, 0.045, KZ + lift + 0.02), v3(r * 0.92, r * 1.0, r * 0.92)), 0.035)
        f = _HL["grip_finger"](P, name)
        fingers = f if fingers is None else np.minimum(fingers, f)
    return smin(d, fingers, 0.03)


def _closest(p):
    best = None
    for i in range(len(CL) - 1):
        A, B = CL[i].astype(float), CL[i + 1].astype(float)
        AB = B - A
        t = np.clip(np.dot(p - A, AB) / np.dot(AB, AB), 0, 1)
        c = A + AB * t
        dd = np.linalg.norm(p - c)
        if best is None or dd < best[0]:
            best = (dd, c, AB / np.linalg.norm(AB))
    return best


def _vertex_normals(P, T):
    n = np.zeros_like(P)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for k in range(3):
        np.add.at(n, T[:, k], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def _hand_to_shape(sd, ebm):
    """(A, b): hand-space point h -> the Grip shape's point A h + b (muscle_grip_points_01's place())."""
    ft = json.load(open(FIT))["Grip_" + sd]
    sR, tt = ft["s"] * np.array(ft["R"]), np.array(ft["t"])
    rig = bpy.data.objects["SkinnyRig"]
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    mw = np.array(bpy.data.objects["Skinny_Grip" + sd].matrix_world)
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
    turn = ebm["grip_turn"]("Grip", sd, piv)
    Rt = turn[0] if turn is not None else np.eye(3)
    return Rt @ mw[:3, :3] @ sR, Rt @ (mw[:3, :3] @ tt + mw[:3, 3] - off - piv) + piv


def thin_grip_thumb(d, ebm, factor=SIDE_FACTOR):
    """Flattens the thumb of Shape_Grip_<side>_P0..3 / _N0..3 in the grips dict `d` (in place). Needs the jointed
    bodies .blend open (SkinnyRig and the Skinny swaps)."""
    for sd in ("Left", "Right"):
        key = "Shape_Grip_" + sd
        A, b = _hand_to_shape(sd, ebm)
        P = d[key + "_P0"].astype(float)
        T = d[key + "_T"].astype(int)
        H = (np.linalg.inv(A) @ (P - b).T).T
        Hf = H.astype(np.float32)
        fit = float(np.abs(smin(_thumb_field(Hf), _rest_field(Hf), 0.03)).mean())
        assert fit < 0.01, "the Grip shape no longer matches the hand builder (%.4f)" % fit
        w = np.clip((_rest_field(Hf) - _thumb_field(Hf) + OFFSET) / MARGIN, 0, 1)
        w = w * w * (3 - 2 * w)
        Hn = H.copy()
        for i in np.where(w > 0)[0]:
            _dd, c, tdir = _closest(H[i])
            v = H[i] - c
            vp = v - tdir * np.dot(v, tdir)                      # (across the thumb only)
            tip = np.linalg.norm(c - CL[-1]) / np.linalg.norm(CL[-1] - CL[-2])
            f_here = factor + (1 - factor) * 0.5 * max(0.0, 1.0 - tip)
            yh = np.array((0.0, 1.0, 0.0))
            ys = yh - tdir * np.dot(yh, tdir)
            ln = np.linalg.norm(ys)
            if ln < 1e-6:
                continue
            ys /= ln
            Hn[i] = H[i] - w[i] * min(1.0, ln / 0.5) * (1 - f_here) * np.dot(vp, ys) * ys
        Pn = (A @ Hn.T).T + b
        Nn = d[key + "_N0"].astype(float) + _vertex_normals(Pn, T) - _vertex_normals(P, T)
        Nn /= np.maximum(np.linalg.norm(Nn, axis=1, keepdims=True), 1e-12)
        for i in range(4):
            d[key + "_P%d" % i] = Pn.astype(d[key + "_P0"].dtype)
            d[key + "_N%d" % i] = Nn.astype(d[key + "_N0"].dtype)
        print("[GripThumb] %s: %d points moved, at most %.4f (hand units), fit %.4f" % (
            key, int((np.linalg.norm(Pn - P, axis=1) > 1e-7).sum()), float(np.linalg.norm(Pn - P, axis=1).max()), fit))
    return d


if __name__ == "__main__" and "--" in sys.argv:
    _a = sys.argv[sys.argv.index("--") + 1:]
    _src = open(os.path.join(SCRIPTS, "export_body_morph.py"), encoding="utf-8").read()
    _EBM = {"__name__": "ebm"}
    exec(_src[:_src.index("argv = sys.argv")], _EBM)
    _d = dict(np.load(_a[0]))
    np.savez(_a[1], **thin_grip_thumb(_d, _EBM))
    print("[GripThumb] wrote", _a[1])
