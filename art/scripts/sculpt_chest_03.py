"""THE PECS DRAWN TO THE REFERENCE'S OUTLINE (user 2026-12-12: "its too boxy needs to be smaller ... use the references").

The reference game's pecs (D:/ClaudeScratch/body/refs/125.png, 58.webp) are two masses WIDER than tall: the top edge runs
nearly level under the collarbone into the shoulder, the lower edge is a strong rounded curve rising toward the armpit,
a soft groove between them. The sculpt we had (the discs of 2026-12-07, and sculpt_chest_02.py's versions of it) are
tall ovals with pointed tops, which read as two boxes under a singlet.

So on every UpperTorso key: the chest underneath is a smooth ribcage (the stomach line, curving back toward the sides),
and on it lie two pec masses, each a rounded oval tilted so its outer side rides higher, as thick as THICK x how far that
key's own chest stood past the stomach line (so the chest still grows with training). Every front point in front of
that shape is pressed back onto it and every point just behind it comes up to it (the method that left no lumps); then
Taubin smoothing (no shrink). The chest's front is also drawn in at its outer edge (NARROW), as approved.

    python art/scripts/sculpt_chest_03.py <MBD2 set before flattening> <set out>
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mbd2  # noqa: E402
from sculpt_chest_02 import ss, neighbours, weld_groups  # noqa: E402

BAND = (0.40, 0.50, 0.93, 1.03)   # (of waist -> neck: where the chest is reshaped)
STOMACH = (0.20, 0.32)
NARROW = 0.24
PEC_X = 0.47       # (each pec's middle, x the chest's half-width)
PEC_H = 0.75       # (and its height, of waist -> neck)
PEC_RX = 0.47      # (its half-width, x the chest's half-width)
PEC_RH = 0.15      # (its half-height, of waist -> neck)
PEC_TILT = 0.22    # (radians: its outer side rides higher)
THICK = 0.50       # (how thick, x how far that key's chest stood past the stomach line)
EDGE = 0.30        # (how soft its edge, of its radius)
RIB_ARC = 0.16     # (the ribcage curving back toward the sides, x the chest's half-width)
GROOVE = 0.12      # (the groove between the pecs, of its thickness)
FILL = 0.04        # (points this far behind the shape come up to it, studs)
ROUNDS = 6


def sculpt(P, N, T, waist, neck):
    H = neck - waist
    h = (P[:, 1] - waist) / H
    xmax = np.abs(P[:, 0]).max()
    belly = (h > STOMACH[0]) & (h < STOMACH[1]) & (np.abs(P[:, 0]) < 0.3 * xmax)
    line = P[belly, 2].min()
    band = ss(BAND[0], BAND[1], h) * (1 - ss(BAND[2], BAND[3], h))
    n0 = mbd2.vertex_normals(P, T)
    hb = np.floor(P[:, 1] / 0.05).astype(int)
    zf, zb = {}, {}
    for b_, z in zip(hb, P[:, 2]):
        zf[b_] = min(zf.get(b_, 1e9), z)
        zb[b_] = max(zb.get(b_, -1e9), z)
    depth = np.array([(z - zf[b_]) / max(zb[b_] - zf[b_], 1e-6) for b_, z in zip(hb, P[:, 2])])
    front = 1 - ss(0.22, 0.50, depth)
    chestX = np.abs(P[(band > 0.5) & (depth < 0.2) & (h > 0.55) & (h < 0.85), 0]).max()
    stood = max(0.0, line - P[(band > 0.5) & (front > 0.5), 2].min())   # (how far this key's chest stood out)
    new = P.copy()
    # the chest's front drawn in at its outer edge
    u = np.clip(np.abs(P[:, 0]) / chestX, 0, 1)
    high = ss(BAND[0], BAND[1], h) * (1 - ss(1.0, 1.12, h))
    new[:, 0] = P[:, 0] * (1 - NARROW * u ** 1.5 * high * front)
    # the shape: the ribcage, and on it the two pecs
    x = np.abs(new[:, 0]) / chestX
    dx, dh = x - PEC_X, (h - PEC_H) * chestX / H / chestX * H  # (h in its own units)
    c, s = np.cos(PEC_TILT), np.sin(PEC_TILT)
    ex = (dx * c + (h - PEC_H) * s) / PEC_RX
    eh = (-dx * s + (h - PEC_H) * c) / PEC_RH
    r = np.sqrt(ex ** 2 + eh ** 2)
    dome = np.sqrt(np.clip(1 - np.minimum(r, 1) ** 2, 0, 1))             # (a rounded mass, highest in its middle)
    edge = 1 - ss(1 - EDGE, 1.0, r)                                     # (its edge rolled off softly)
    groove = 1 - GROOVE * np.exp(-(x / 0.08) ** 2)
    thick = THICK * stood * dome * edge * groove
    rib = line + RIB_ARC * chestX * u ** 2
    target = rib - thick
    # points in front of the shape pressed back onto it, points just behind it brought up to it
    dz = np.where(new[:, 2] < target, target - new[:, 2], np.where(new[:, 2] < target + FILL, target - new[:, 2], 0.0))
    new[:, 2] += dz * band * front
    # Taubin smoothing over the front of the chest
    group, ng = weld_groups(P)
    nb = neighbours(T, len(P))
    gnb = [set() for _ in range(ng)]
    for i, s_ in enumerate(nb):
        for j in s_:
            if group[j] != group[i]:
                gnb[group[i]].add(group[j])
    strength = np.zeros(ng)
    np.maximum.at(strength, group, band * front * 0.8)
    G = np.zeros((ng, 3))
    G[group] = new
    for r_ in range(2 * ROUNDS):
        step = 0.5 if r_ % 2 == 0 else -0.53
        avg = np.array([G[list(q)].mean(0) if q else G[g] for g, q in enumerate(gnb)])
        G = G + (avg - G) * (step * strength)[:, None]
    new = G[group]
    n1 = mbd2.vertex_normals(new, T)
    M = N + (n1 - n0)
    M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
    return new, M, stood


def main(src, dst):
    data = mbd2.read(src)
    waist, neck = data["joints"]["Waist"][1], data["joints"]["Neck"][1]
    ut = mbd2.part(data, "UpperTorso")
    for k, key in enumerate(ut["keys"]):
        P, N = key[0], key[1]
        new, M, stood = sculpt(P, N, ut["T"], waist, neck)
        key[0], key[1] = new, M
        if k in (0, 13, 26):
            print("[SculptChest3] key %2d: stood %.3f, front %.3f -> %.3f, moved most %.3f" % (
                k, stood, P[:, 2].min(), new[:, 2].min(), np.linalg.norm(new - P, axis=1).max()))
    mbd2.write(data, dst)
    print("[SculptChest3] written", dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
