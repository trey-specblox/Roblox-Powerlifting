"""pops.py <folder> "<bodies>" [limit] : every joint turning faster than the limit (degrees a second), by move: quick, no Blender"""
import math, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import fk
A = "D:/ClaudeScratch/animconv/"
row, bodies = sys.argv[1:3]
limit = float(sys.argv[3]) if len(sys.argv) > 3 else 1300
for x in bodies.split():
    for f in sorted(os.listdir(A + row + "/" + x)):
        if f.endswith(".rbxmx"):
            T, R, _m, _h = fk.read(A + row + "/" + x + "/" + f)
            for p, r in R.items():
                tr = np.einsum("nij,nij->n", r[:-1], r[1:])
                v = np.degrees(np.arccos(np.clip((tr - 1) / 2, -1, 1))) / np.maximum(np.diff(T), 1e-3)
                if v.max() > limit:
                    print(x, f[:-6], p, "%.0f at %.2f" % (v.max(), T[v.argmax()]))
