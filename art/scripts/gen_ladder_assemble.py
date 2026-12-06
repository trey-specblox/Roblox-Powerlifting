"""Assemble each generated body from its 15 exported parts (plain Python + numpy, no Blender needed).

Parts come out of Studio centred on their own origin. Neighbouring parts share an identical cut loop
(same vertex count and perimeter), so each child part is moved so its cut loop's centre lands on the parent's.
Where a cut loop is broken (Novice's left shoulder), the mirror of the other side is used.
For the two fat bodies the real part positions were recorded in Studio; they are used to CHECK the matching.

Output: D:\\ClaudeScratch\\genmesh\\assembled\\<Body>.npz  (v: Nx3 Roblox coords, f: Mx3, part: N part index,
joints: dict of cut-loop centres), and a printed report.
Run: python art/scripts/gen_ladder_assemble.py
"""
import os, sys, json
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gen_ladder_common import *

OUT = r"D:\ClaudeScratch\genmesh\assembled"
os.makedirs(OUT, exist_ok=True)

# (parent, child, side) ; side used for the mirror fallback and for picking a loop on the correct side
CHAIN = [("UpperTorso", "Head", 0), ("UpperTorso", "LowerTorso", 0),
         ("UpperTorso", "LeftUpperArm", -1), ("LeftUpperArm", "LeftLowerArm", -1), ("LeftLowerArm", "LeftHand", -1),
         ("UpperTorso", "RightUpperArm", 1), ("RightUpperArm", "RightLowerArm", 1), ("RightLowerArm", "RightHand", 1),
         ("LowerTorso", "LeftUpperLeg", -1), ("LeftUpperLeg", "LeftLowerLeg", -1), ("LeftLowerLeg", "LeftFoot", -1),
         ("LowerTorso", "RightUpperLeg", 1), ("RightUpperLeg", "RightLowerLeg", 1), ("RightLowerLeg", "RightFoot", 1)]
MIRROR = {"Left": "Right", "Right": "Left"}


def components(nv, nf):
    """Face components; returns list of face-index arrays, largest first."""
    parent = list(range(len(nv)))
    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for f in nf:
        r = find(f[0])
        for i in f[1:]:
            ri = find(i)
            if ri != r:
                parent[ri] = r
    groups = {}
    for fi, f in enumerate(nf):
        groups.setdefault(find(f[0]), []).append(fi)
    return sorted(groups.values(), key=len, reverse=True)


def clean_part(nv, nf):
    """Drop stray scraps: keep components with at least 5% of the largest one's faces."""
    comps = components(nv, nf)
    keep = [c for c in comps if len(c) >= 0.05 * len(comps[0])]
    fs = [nf[i] for c in keep for i in c]
    used = sorted({i for f in fs for i in f})
    remap = {o: n for n, o in enumerate(used)}
    return nv[used], [[remap[i] for i in f] for f in fs], len(comps) - len(keep)


def tri(fs):
    out = []
    for f in fs:
        for k in range(1, len(f) - 1):
            out.append([f[0], f[k], f[k + 1]])
    return out


def load_body(body, J):
    parts = {}
    for p in PARTS:
        vs, fs = read_obj(os.path.join(OBJ_DIR, f"{body}__{p}.obj"))
        nv, nf = weld(vs, fs)
        nv, nf, dropped = clean_part(nv, nf)
        loops = [loop_info(nv, l) for l in boundary_loops(nv, nf)]
        loops = [L for L in loops if L["n"] >= 12]
        parts[p] = {"v": nv, "f": nf, "loops": loops, "dropped": dropped}
    return parts


def best_pair(pa, ch, side):
    """Pick the (parent loop, child loop) pair that is the same cut: equal vertex count, equal perimeter."""
    best, bscore = None, 1e9
    for La in pa["loops"]:
        if side and np.sign(La["c"][0]) != side and abs(La["c"][0]) > 0.15 and La["c"][1] > -0.5:
            continue  # shoulder/hip loop on the wrong side of the parent
        for Lb in ch["loops"]:
            score = abs(La["n"] - Lb["n"]) * 0.05 + abs(La["per"] - Lb["per"]) / max(La["per"], 1e-6)
            if score < bscore:
                best, bscore = (La, Lb), score
    return best, bscore


def assemble(body, J):
    parts = load_body(body, J)
    pos = {"UpperTorso": np.zeros(3)}
    joints, report = {}, []
    pending = list(CHAIN)
    offsets = {}
    for parent, child, side in CHAIN:
        (La, Lb), score = best_pair(parts[parent], parts[child], side)
        offsets[child] = (La, Lb, score)
    for parent, child, side in CHAIN:
        La, Lb, score = offsets[child]
        ok = score < 0.03
        if not ok:
            twin = child.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
            Ta, Tb, ts = offsets[twin]
            if ts < 0.03:
                tpar = parent.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
                d = (pos.get(tpar, np.zeros(3)) + Ta["c"]) - Tb["c"]
                d_par = pos[parent]
                # mirror the twin's offset relative to its parent
                rel = (Ta["c"] - Tb["c"]) * np.array([-1, 1, 1])
                # child part is the twin mirrored, so its own centre is mirrored too: offset rel already handles it
                pos[child] = pos[parent] + rel
                joints[f"{parent}>{child}"] = pos[parent] + Ta["c"] * np.array([-1, 1, 1])
                report.append(f"  {child}: loop score {score:.3f} -> mirrored from {twin}")
                continue
        pos[child] = pos[parent] + La["c"] - Lb["c"]
        joints[f"{parent}>{child}"] = pos[parent] + La["c"]
        report.append(f"  {child}: loop n{La['n']}/{Lb['n']} per {La['per']:.2f}/{Lb['per']:.2f} score {score:.3f}")
    # merge
    V, F, P = [], [], []
    base = 0
    for i, p in enumerate(PARTS):
        v = parts[p]["v"] + pos[p]
        V.append(v); P.append(np.full(len(v), i))
        F += [[a + base for a in f] for f in tri(parts[p]["f"])]
        base += len(v)
    V = np.vstack(V); P = np.concatenate(P)
    # weld the seams (loops coincide after the moves)
    key = np.round(V / 2e-4).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    V2, P2 = V[first], P[first]
    F2 = np.array([[inv[a] for a in f] for f in F if len({inv[a] for a in f}) == 3])
    # check against the real positions where known
    truth = J[JSON_NAME[body]]["parts"]["UpperTorso"].get("cf")
    if truth:
        ut = np.array(truth[:3])
        errs = [float(np.linalg.norm((pos[p] - pos["UpperTorso"]) - (np.array(J[JSON_NAME[body]]["parts"][p]["cf"][:3]) - ut))) for p in PARTS]
        report.append(f"  CHECK vs Studio positions: max error {max(errs):.4f} studs, mean {np.mean(errs):.4f}")
    # open boundary edges left after welding = gaps at seams
    from collections import Counter
    ec = Counter()
    for f in F2:
        for k in range(3):
            a, b = f[k], f[(k + 1) % 3]
            ec[(min(a, b), max(a, b))] += 1
    open_edges = sum(1 for c in ec.values() if c == 1)
    dropped = sum(parts[p]["dropped"] for p in PARTS)
    report.insert(0, f"{body}: {len(V2)} verts, {len(F2)} tris, open edges after weld {open_edges}, stray scraps dropped {dropped}")
    feet = V2[:, 1].min()
    np.savez(os.path.join(OUT, body + ".npz"), v=V2, f=F2, part=P2, feet=feet,
             joints=json.dumps({k: list(map(float, v)) for k, v in joints.items()}))
    return report


if __name__ == "__main__":
    J = load_json()
    for b in (sys.argv[1:] or BODIES):
        print("\n".join(assemble(b, J)))
