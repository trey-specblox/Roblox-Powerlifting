"""THE CHEST RE-SCULPTED FROM THE REFERENCES (user 2026-12-12, "Yes, re-sculpt it").

History: the round pec discs were approved on 2026-12-07 from the user's reference game screenshots (D:/ClaudeScratch/
body/refs 58, 125: two big clean rounded pec masses, a soft groove down the middle). On 2026-12-11 flatten_chest.py
pressed them 85% back toward the stomach line ("looks like boobs" in a singlet); that left flat plates with hard edges,
"like you put a clay and flat it out on the chest", lumps and a ledge at the top. Runtime patches could not fix it.

This starts again from the round discs (the set before the flattening, commit b1dd7b0) and, on every one of the
UpperTorso's keys:
  1. draws what stands out past the stomach line back by AMOUNT (about half: rounded, not a bust; a scaled round
     shape stays round, the 85% left a plate),
  2. draws the front of the chest in toward the middle by NARROW at its outer edge (user: "less wide ... level with
     the arms"; the back and sides stay),
  3. smooths the front of the chest (Taubin: no shrinking), most along its top edge, so it blends into the collarbones
     with no ledge and no lumps.
Shading normals follow the change (as flatten_chest.py does).

    python art/scripts/sculpt_chest_02.py <MBD2 set before flattening> <set out> [amount narrow]
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mbd2  # noqa: E402

AMOUNT = 0.62   # (user 2026-12-12 on 0.45: "chest is overall too big ... poking out too far")
NARROW = 0.24
BAND = (0.36, 0.48, 0.86, 0.98)   # (of waist -> neck: the chest band fades in from 0.36 to 0.48, out from 0.86 to 0.98)
STOMACH = (0.20, 0.32)
TOP = (0.66, 0.76, 0.94, 1.02)    # (the chest's top edge, where the smoothing is strongest)
ROUNDS = 10
PEC_X = 0.50      # (each pec's middle, x the chest's half-width, out from the middle line)
PEC_H = 0.66      # (and its height, of waist -> neck)
PEC_RX = 0.55     # (the pec's half-width, x the chest's half-width)
PEC_RH = 0.20     # (its half-height, of waist -> neck)
PEC_DOME = 0.10   # (how far back its edge goes, x the chest's half-width)
PEC_SWEEP = 0.10  # (the lower outer corner further back, x the chest's half-width)
PEC_LIFT = 0.12   # (the lower outer corner lifted, of waist -> neck)
TOP_ROUNDS = 30   # (the extra smoothing along the chest's top edge)
TIP_IN = 0.06     # (the corner drawn in, x the chest's half-width; reaching above the shoulder line so its top moves too)
TIP_BACK = 0.10   # (and back)


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def neighbours(T, n):
    nb = [set() for _ in range(n)]
    for a, b, c in T:
        nb[a].update((b, c))
        nb[b].update((a, c))
        nb[c].update((a, b))
    # (points at one place are one point: the mesh's seams stay closed)
    return nb


def weld_groups(P):
    keys = {}
    group = np.zeros(len(P), int)
    for i, p in enumerate(np.round(P, 4)):
        k = tuple(p)
        if k not in keys:
            keys[k] = len(keys)
        group[i] = keys[k]
    return group, len(keys)


def sculpt(P, N, T, waist, neck, amount, narrow):
    H = neck - waist
    h = (P[:, 1] - waist) / H
    xmax = np.abs(P[:, 0]).max()
    belly = (h > STOMACH[0]) & (h < STOMACH[1]) & (np.abs(P[:, 0]) < 0.3 * xmax)
    line = P[belly, 2].min()
    band = ss(BAND[0], BAND[1], h) * (1 - ss(BAND[2], BAND[3], h))
    n0 = mbd2.vertex_normals(P, T)
    # (the front part of the torso BY PLACE, at each height: the first try weighted by which way a point faced, so the
    #  pec's rim, facing sideways, stayed while its front moved in, and the top outer corner folded over)
    hb = np.floor(P[:, 1] / 0.05).astype(int)
    zf, zb = {}, {}
    for b_, z in zip(hb, P[:, 2]):
        zf[b_] = min(zf.get(b_, 1e9), z)
        zb[b_] = max(zb.get(b_, -1e9), z)
    depth = np.array([(z - zf[b_]) / max(zb[b_] - zf[b_], 1e-6) for b_, z in zip(hb, P[:, 2])])
    front = 1 - ss(0.22, 0.50, depth)
    new = P.copy()
    # 1. what stands out past the stomach line, drawn back by `amount`
    past = np.minimum(P[:, 2] - line, 0.0)
    new[:, 2] = P[:, 2] - past * amount * band
    # 2. the front of the chest drawn in toward the middle, most at its outer edge
    chestX = np.abs(P[(band > 0.5) & (depth < 0.2) & (h > 0.55) & (h < 0.85), 0]).max()
    u = np.clip(np.abs(P[:, 0]) / chestX, 0, 1)
    # (the squeeze reaches above the chest band, so the pec's top outer tip, toward the armpit, moves with the pec:
    #  left behind, it stood up as a pointed horn)
    high = ss(BAND[0], BAND[1], h) * (1 - ss(1.0, 1.12, h))
    new[:, 0] = P[:, 0] * (1 - narrow * u ** 1.5 * high * front)
    # 2b. the pec's top outer corner (high on the chest, out toward the shoulder) drawn in and back a little more, so
    #     it rounds into the shoulder instead of ending in a point (user's pictures 2026-12-12: "stuff poking out")
    corner = ss(0.55, 0.85, u) * ss(0.70, 0.78, h) * (1 - ss(1.02, 1.12, h)) * front
    new[:, 0] -= np.sign(P[:, 0]) * TIP_IN * chestX * corner
    new[:, 2] += TIP_BACK * chestX * corner
    # 2c. EACH PEC A ROUNDED MASS (user 2026-12-12 in a singlet: "its too boxy needs to be smaller, use the
    #     references"; refs 58/125: each pec is most forward in its own middle and rounds away to its edges, its lower
    #     edge sweeping up toward the armpit, no square corners): every front point goes back with the square of its
    #     distance from its own pec's middle, and the lower outer corner goes further back still.
    px, py = PEC_X * chestX, PEC_H
    r2 = ((np.abs(P[:, 0]) - px) / (PEC_RX * chestX)) ** 2 + ((h - py) / PEC_RH) ** 2
    dome = np.minimum(r2, 1.6) * PEC_DOME * chestX
    sweep = ss(0.35, 0.95, u) * (1 - ss(py - 0.02, py + 0.12, h)) * PEC_SWEEP * chestX
    new[:, 2] += (dome + sweep) * band * front
    # (and the lower outer corner lifted, so the pec's lower edge slopes up toward the armpit as in the references,
    #  instead of running level to a square corner)
    below = (1 - ss(py - 0.06, py + 0.04, h)) * ss(0.36, 0.44, h)
    new[:, 1] += ss(0.3, 0.95, u) * below * PEC_LIFT * (neck - waist) * front
    # 3. Taubin smoothing over the front of the chest, strongest along its top edge
    group, ng = weld_groups(P)
    nb = neighbours(T, len(P))
    gnb = [set() for _ in range(ng)]
    for i, s in enumerate(nb):
        for j in s:
            if group[j] != group[i]:
                gnb[group[i]].add(group[j])
    strength = np.zeros(ng)
    top = ss(TOP[0], TOP[1], h) * (1 - ss(TOP[2], TOP[3], h))
    tip = ss(0.55, 0.85, u) * ss(0.68, 0.8, h) * (1 - ss(1.0, 1.1, h))  # (the pec's top outer corner: rounded off hardest)
    w = high * front * (0.45 + 0.55 * np.maximum(top, tip))
    np.maximum.at(strength, group, w)
    G = np.zeros((ng, 3))
    G[group] = new
    for r in range(2 * ROUNDS):
        step = 0.5 if r % 2 == 0 else -0.53
        avg = np.array([G[list(s)].mean(0) if s else G[g] for g, s in enumerate(gnb)])
        G = G + (avg - G) * (step * strength)[:, None]
    # (a second, much longer pass along the top of the chest only: on the lean set the upper-chest pieces lay over the
    #  pecs as two long separate lumps, "the top part ... poking out like a crease"; melted into the upper chest)
    strength2 = np.zeros(ng)
    np.maximum.at(strength2, group, top * front * high)
    for r in range(2 * TOP_ROUNDS):
        step = 0.6 if r % 2 == 0 else -0.62
        avg = np.array([G[list(s_)].mean(0) if s_ else G[g] for g, s_ in enumerate(gnb)])
        G = G + (avg - G) * (step * strength2)[:, None]
    new = G[group]
    n1 = mbd2.vertex_normals(new, T)
    M = N + (n1 - n0)
    M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
    return new, M, line


def main(src, dst, amount, narrow):
    data = mbd2.read(src)
    waist, neck = data["joints"]["Waist"][1], data["joints"]["Neck"][1]
    ut = mbd2.part(data, "UpperTorso")
    for k, key in enumerate(ut["keys"]):
        P, N = key[0], key[1]
        new, M, line = sculpt(P, N, ut["T"], waist, neck, amount, narrow)
        key[0], key[1] = new, M
        if k in (0, 13, 26):
            print("[SculptChest] key %2d: front %.3f -> %.3f, width %.3f -> %.3f, moved most %.3f" % (
                k, P[:, 2].min(), new[:, 2].min(), 2 * np.abs(P[:, 0]).max(), 2 * np.abs(new[:, 0]).max(),
                np.linalg.norm(new - P, axis=1).max()))
    mbd2.write(data, dst)
    print("[SculptChest] written", dst, "amount", amount, "narrow", narrow)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else AMOUNT,
         float(sys.argv[4]) if len(sys.argv) > 4 else NARROW)
