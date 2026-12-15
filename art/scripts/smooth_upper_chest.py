"""Melt the lean set's upper-chest lumps (2026-12-12, after the pec rebuild, apply_pec_rebuild.py).

On the lean set two long upper-chest pieces stayed above the rebuilt pecs as separate lumps (user, the same day: "a bunch
of stuff poking out"). This is sculpt_chest_02.py's top-edge pass alone: Taubin smoothing (no shrinking) along the
chest's top band, on the front only, on every UpperTorso key; seam points never move (weight 0 outside the band).

    python art/scripts/smooth_upper_chest.py <MBD2 set in> <set out> [rounds]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mbd2  # noqa: E402
from sculpt_chest_02 import neighbours, ss, weld_groups  # noqa: E402

TOP = (0.70, 0.76, 0.90, 0.97)   # (of waist -> neck)
ROUNDS = 30


def smooth(P, N, T, waist, neck, rounds):
    h = (P[:, 1] - waist) / (neck - waist)
    hb = np.floor(P[:, 1] / 0.05).astype(int)
    zf, zb = {}, {}
    for b_, z in zip(hb, P[:, 2]):
        zf[b_] = min(zf.get(b_, 1e9), z)
        zb[b_] = max(zb.get(b_, -1e9), z)
    depth = np.array([(z - zf[b_]) / max(zb[b_] - zf[b_], 1e-6) for b_, z in zip(hb, P[:, 2])])
    front = 1 - ss(0.22, 0.50, depth)
    band = ss(TOP[0], TOP[1], h) * (1 - ss(TOP[2], TOP[3], h))
    n0 = mbd2.vertex_normals(P, T)
    group, ng = weld_groups(P)
    nb = neighbours(T, len(P))
    gnb = [set() for _ in range(ng)]
    for i, s_ in enumerate(nb):
        for j in s_:
            if group[j] != group[i]:
                gnb[group[i]].add(group[j])
    strength = np.zeros(ng)
    np.maximum.at(strength, group, band * front)
    G = np.zeros((ng, 3))
    G[group] = P
    for r in range(2 * rounds):
        step = 0.6 if r % 2 == 0 else -0.62
        avg = np.array([G[list(q)].mean(0) if q else G[g] for g, q in enumerate(gnb)])
        G = G + (avg - G) * (step * strength)[:, None]
    new = G[group]
    n1 = mbd2.vertex_normals(new, T)
    M = N + (n1 - n0)
    M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
    return new, M


def main(src, dst, rounds):
    data = mbd2.read(src)
    waist, neck = data["joints"]["Waist"][1], data["joints"]["Neck"][1]
    ut = mbd2.part(data, "UpperTorso")
    worst = 0.0
    for k, key in enumerate(ut["keys"]):
        new, M = smooth(key[0], key[1], ut["T"], waist, neck, rounds)
        worst = max(worst, float(np.linalg.norm(new - key[0], axis=1).max()))
        key[0], key[1] = new, M
    mbd2.write(data, dst)
    print("[SmoothUpperChest] written %s, moved most %.3f" % (dst, worst))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else ROUNDS)
