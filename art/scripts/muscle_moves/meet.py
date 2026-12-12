"""meet.py <folder> ["<bodies>"] : moves whose hands meet in the approved version (closer than 0.35) but stay apart on a muscle body, measured at
the moments the approved hands are together."""
import os, sys, numpy as np, fk, hands_place as h
A = "D:/ClaudeScratch/animconv/"; row = sys.argv[1]; bodies = sys.argv[2].split() if len(sys.argv) > 2 else sorted(os.listdir(A + row))
clips = sorted(f[:-6] for f in os.listdir(A + row + "/" + bodies[0]) if f.endswith(".rbxmx"))
for c in clips:
    r = fk.read(os.path.join(h.HERE, "../../animations/%s.rbxmx" % c)); at, _ = h.play_ref(r)
    g = np.linalg.norm(at["LeftPalm"] - at["RightPalm"], axis=1)
    t = np.arange(0, r[0][-1], 0.05); near = np.interp(t, r[0], g) < 0.35
    if near.sum() < 2: continue
    out = []
    for b in bodies:
        p = A + "%s/%s/%s.rbxmx" % (row, b, c)
        if not os.path.exists(p): continue
        kg, st = map(int, b.split("_")); o = fk.read(p); a, _ = fk.play(o, kg, st)
        q = np.interp(t, o[0], np.linalg.norm(a["LeftPalm"] - a["RightPalm"], axis=1))[near]
        if np.median(q) > 0.6: out.append("%s %.2f (%.2f)" % (b, np.median(q), q.min()))
    if out: print(c, "together %.1f s:" % (near.sum() * 0.05), "; ".join(out))
