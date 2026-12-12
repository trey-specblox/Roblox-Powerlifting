"""ceremony_fit.py ["<bodies>"] : how far in front of each muscle body the referee stands to put the medal on: his two fists (the ribbon's hold
points, 1.5 apart, 2.45 in front of him, ceremony_animations.py MEDAL_MID_REF) 0.03 + a fist's half off the chest and the
singlet as the ribbon lands. Writes <animconv>/ceremony_fit.json {body: d}."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gamebody as gb, fk
A = "D:/ClaudeScratch/animconv"
ALL = ["%d_%d" % (k, s) for k in (53, 59, 66, 74, 83, 93, 105, 120) for s in (0, 1)]
S = gb.load()
FIST, CLOTH = 0.26, 0.05             # (the Fat referee's fist from the hold point forward; the singlet and the gap)
out = {}
for b in (sys.argv[1].split() if len(sys.argv) > 1 else ALL):
    kg, st = map(int, b.split("_"))
    R, J = gb.body(S, st, kg)
    land = 4.75 + J["Neck"][1] - 4.70
    front = 0.0
    for p in ("UpperTorso", "LeftUpperArm", "RightUpperArm"):
        P = R[p][0]
        k = (np.abs(P[:, 0]) > 0.45) & (np.abs(P[:, 0]) < 1.1) & (P[:, 1] > land - 0.45) & (P[:, 1] < land + 0.3)
        if k.any():
            front = max(front, float(-P[k, 2].min()))
    out[b] = round(2.45 + front + FIST + CLOTH, 3)
    print(b, "neck %.2f land %.2f chest %.2f d %.3f" % (J["Neck"][1], land, front, out[b]))
json.dump(out, open(A + "/ceremony_fit.json", "w"), indent=1)
