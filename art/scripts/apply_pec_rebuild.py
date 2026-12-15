"""THE PECS REBUILT IN THE BODY BUILD, CARRIED INTO THE GAME'S DATA (user 2026-12-12: "Yes, rebuild them").

build_muscle_pieces_01.py was run for all 27 keys of both sets (big BULK 1, lean BULK 0) twice: A with the pec as it
was, B with the reference-shaped pec (PIECES_PEC_GEO "3.84,30,0.36,33", PIECES_PEC_SLANT -16, PIECES_PEC_SQ 2.2,
PIECES_PEC_H 0.75, PIECES_PECUP_GEO "0.6,-25"; refs D:/ClaudeScratch/body/refs 125/58). The game keeps a fixed subset
of each build's points (slim_muscle_body.py, never moving them): `keep` maps the game's UpperTorso points to the
build's (matched on the big set to 0.0004 studs). Each key of the approved data (the sets before the 2026-12-11
flattening, commit b1dd7b0) gets B - A at those points, and its shading the same change. Only what the pec change moves
moves: the seams with the waist and arms stay where they were (checked here).

    python art/scripts/apply_pec_rebuild.py <keys dir> <keep.npy> <set in big> <set in lean> <out big> <out lean>
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mbd2  # noqa: E402

LV = ["0", "0.5", "1"]


def rbx(a):
    return np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)


def seam_points(data, key):
    """UpperTorso points that sit on another part's point (the seams), at this key."""
    ut = mbd2.part(data, "UpperTorso")["keys"][key][0]
    others = []
    for name in ("LowerTorso", "LeftUpperArm", "RightUpperArm"):
        entry = mbd2.part(data, name)
        others.append(entry["keys"][min(key, len(entry["keys"]) - 1)][0])
    O = np.concatenate(others)
    near = np.zeros(len(ut), bool)
    for i, p in enumerate(ut):
        near[i] = np.min(np.linalg.norm(O - p, axis=1)) < 0.002
    return near


def apply(keys_dir, keep, src, dst, st):
    data = mbd2.read(src)
    ut = mbd2.part(data, "UpperTorso")
    worst_seam, worst = 0.0, 0.0
    order = [(a, b, c) for a in LV for b in LV for c in LV]
    for k, (a, b, c) in enumerate(order):
        A = np.load("%s/%s_A_%s_%s_%s.npz" % (keys_dir, st, a, b, c))
        B = np.load("%s/%s_B_%s_%s_%s.npz" % (keys_dir, st, a, b, c))
        dP = rbx(B["UpperTorso_P"])[keep] - rbx(A["UpperTorso_P"])[keep]
        dN = rbx(B["UpperTorso_N"])[keep] - rbx(A["UpperTorso_N"])[keep]
        P, N = ut["keys"][k][0], ut["keys"][k][1]
        if k in (0, 13, 26):
            seam = seam_points(data, k)
            worst_seam = max(worst_seam, float(np.abs(dP[seam]).max()) if seam.any() else 0.0)
        worst = max(worst, float(np.linalg.norm(dP, axis=1).max()))
        M = N + dN
        M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
        ut["keys"][k][0], ut["keys"][k][1] = P + dP, M
        if k in (0, 13, 26):
            print("[PecRebuild] %s key %2d: front %.3f -> %.3f, moved most %.3f" % (
                st, k, P[:, 2].min(), (P + dP)[:, 2].min(), np.linalg.norm(dP, axis=1).max()))
    mbd2.write(data, dst)
    print("[PecRebuild] %s written %s; moved most %.3f; seam points moved at most %.4f" % (st, dst, worst, worst_seam))


if __name__ == "__main__":
    keys_dir, keep_file = sys.argv[1], sys.argv[2]
    keep = np.load(keep_file)
    apply(keys_dir, keep, sys.argv[3], sys.argv[5], "big")
    apply(keys_dir, keep, sys.argv[4], sys.argv[6], "lean")
