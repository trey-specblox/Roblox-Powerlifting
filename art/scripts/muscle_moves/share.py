"""share.py <solved folder, e.g. batch/v3> <out.json> ["<clips>" or all] : which bodies can play ANOTHER body's file of a move.
Every move is solved for all sixteen bodies; uploading every file would be about 1,100. Here each body's own file is the
truth: another body's file will do if, played on this body, the hands and feet stay where its own file puts them. How
near depends on what the hand is doing: within TIGHT studs where it is on or close to the body or the other hand, up to
LOOSE out in the air. The fewest files that cover all sixteen are kept (greedy). Numbers only: the shared files still
go through qa_all on every body that gets them."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, HERE)
import fk
import gamebody as gb          # (the body's points, as MuscleBody.luau builds them)

A = "D:/ClaudeScratch/animconv"
BODIES = ["%d_%d" % (k, s) for k in (53, 59, 66, 74, 83, 93, 105, 120) for s in (0, 1)]
TIGHT, LOOSE = 0.08, 0.40
NEAR, FAR = 0.30, 1.30
TOUCH = ("UpperTorso", "LowerTorso", "Head", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg")
_SET = None
_PTS = {}


def points(x):
    """a few hundred points of each body part the hands can touch, from that part's own joint"""
    global _SET
    if x not in _PTS:
        _SET = _SET or gb.load()
        kg, st = (int(v) for v in x.split("_"))
        R, J = gb.body(_SET, st, kg)
        joint = {p: j for p, _q, j in fk.CHAIN}
        out = {}
        for p in TOUCH:
            if p == "Head":
                g = np.linspace(-0.6, 0.6, 5)
                c = np.array([(a, b, d) for a in g for b in g for d in g if max(abs(a), abs(b), abs(d)) > 0.59])
                out[p] = c + np.array([0, 0.6, 0])
                continue
            P = R[p][0]
            out[p] = P[:: max(1, len(P) // 250)] - J[joint[p]]
        _PTS[x] = out
    return _PTS[x]


def room(x, at, rot, step):
    """per frame and hand: how near the palm is to the body or to the other palm"""
    joint = {p: j for p, _q, j in fk.CHAIN}
    out = {}
    for side, other in (("Left", "Right"), ("Right", "Left")):
        palm = at[side + "Palm"][::step]
        best = np.linalg.norm(palm - at[other + "Palm"][::step], axis=1) - 0.2
        for p, P in points(x).items():
            W = at[joint[p]][::step][:, None, :] + np.einsum("nij,kj->nki", rot[p][::step], P)
            best = np.minimum(best, np.linalg.norm(W - palm[:, None, :], axis=2).min(1))
        out[side] = best
    return out


def off(x, own, other):
    """how far body x is from its own file when it plays `other`, 1 = the most allowed"""
    kg, st = (int(v) for v in x.split("_"))
    a, ra = own["play"]
    b, _rb = fk.play(other["clip"], kg, st)
    step = own["step"]
    worst = 0.0
    n = min(len(a["LeftPalm"]), len(b["LeftPalm"]))
    for side in ("Left", "Right"):
        near = own["room"][side]
        tol = TIGHT + (LOOSE - TIGHT) * np.clip((near - NEAR) / (FAR - NEAR), 0, 1)
        d = np.linalg.norm(a[side + "Palm"][:n] - b[side + "Palm"][:n], axis=1)[::step]
        worst = max(worst, float((d / tol[: len(d)]).max()))
        f = np.abs(a[side + "Sole"][:n] - b[side + "Sole"][:n])
        low = a[side + "Sole"][:n, 1] < 0.15                         # (a planted foot: its height most of all)
        if low.any():
            worst = max(worst, float((f[low][:, 1] / 0.06).max()), float((np.linalg.norm(f[low][:, [0, 2]], axis=1) / 0.25).max()))
    return worst


def main(row, out_path, clips="all"):
    folder = "%s/%s" % (A, row)
    if clips == "all":
        clips = sorted(f[:-6] for f in os.listdir(folder + "/59_0") if f.endswith(".rbxmx"))
    else:
        clips = clips.split()
    plan, total = {}, 0
    for c in clips:
        data = {}
        for x in BODIES:
            p = "%s/%s/%s.rbxmx" % (folder, x, c)
            if os.path.exists(p):
                kg, st = (int(v) for v in x.split("_"))
                clip = fk.read(p)
                play = fk.play(clip, kg, st)
                step = max(1, len(clip[0]) // 60)
                data[x] = {"clip": clip, "play": play, "step": step}
                data[x]["room"] = room(x, play[0], play[1], step)
        score = {s: {x: (0.0 if s == x else off(x, data[x], data[s])) for x in data} for s in data}
        left, use = set(data), {}
        while left:
            s = max(data, key=lambda s: (sum(score[s][x] <= 1 for x in left), -sum(min(score[s][x], 9) for x in left)))
            got = {x for x in left if score[s][x] <= 1} or {next(iter(left))}
            if not any(score[s][x] <= 1 for x in left):
                s = next(iter(got))
            for x in got:
                use[x] = s
            left -= got
        # (each body takes the kept file that suits it best)
        kept = sorted(set(use.values()))
        use = {x: min(kept, key=lambda s: score[s][x]) for x in data}
        plan[c] = {"files": sorted(set(use.values())), "use": use, "worst": round(max(score[use[x]][x] for x in data), 2)}
        total += len(plan[c]["files"])
        print("%-34s %2d files  %s" % (c, len(plan[c]["files"]), " ".join(plan[c]["files"])), flush=True)
    json.dump(plan, open(out_path, "w"), indent=1)
    print("SHARE", len(clips), "moves,", total, "files instead of", sum(len(p["use"]) for p in plan.values()))


if __name__ == "__main__":
    main(*sys.argv[1:])
