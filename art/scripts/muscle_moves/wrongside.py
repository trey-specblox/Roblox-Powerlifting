"""wrongside.py <folder of body folders> ["<bodies>"] [far=0.9] : moves where a hand or elbow is somewhere quite else than in the
approved move (the solver dodged the head or body the wrong way round, e.g. hands slapping the traps from behind)."""
import os, sys
import numpy as np
import hands_place as h, fk
row = sys.argv[1]; A = "D:/ClaudeScratch/animconv/"
bodies = sys.argv[2].split() if len(sys.argv) > 2 else sorted(os.listdir(A + row))
far = float(sys.argv[3]) if len(sys.argv) > 3 else 0.9
def local(at, rot):
    m, u = h.chest(at, rot)
    return {s + j: np.einsum("nji,nj->ni", u, at[s + j] - m) for s in ("Left", "Right") for j in ("Palm", "Elbow")}
found = {}
clips = sorted(f[:-6] for f in os.listdir(A + row + "/" + bodies[0]) if f.endswith(".rbxmx"))
for c in clips:
    if c.startswith("Entrance_Walk"): continue
    r = fk.read(os.path.join(h.HERE, "../../animations/%s.rbxmx" % c)); ra = local(*h.play_ref(r))
    for b in bodies:
        p = A + "%s/%s/%s.rbxmx" % (row, b, c)
        if not os.path.exists(p): continue
        kg, st = map(int, b.split("_")); o = fk.read(p); a = local(*fk.play(o, kg, st))
        t = np.arange(0, o[0][-1], 0.05)
        for k in a:
            g = lambda x, t0: np.stack([np.interp(t, t0, x[:, i]) for i in range(3)], 1)
            d = g(a[k], o[0]) - g(ra[k], r[0])
            n = np.abs(d[:, 2])                                   # front or behind
            if n.max() > far:
                i = n.argmax(); found.setdefault(c, []).append("%s %s z%+.2f@%.2f (%.1fs)" % (b, k, d[i, 2], t[i], 0.05 * (n > far).sum()))
for c, v in found.items(): print(c, *v, sep="\n    ")
