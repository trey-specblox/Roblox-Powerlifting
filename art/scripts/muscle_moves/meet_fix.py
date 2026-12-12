"""meet_fix.py "<body> <move>;<body> <move>;..." [jobs] : for moves whose hands stay apart on a body (meet.py), places every lighter body's solve
on it with the hands meeting (hands_place.py REACH) and keeps the cleanest one whose hands do meet -> batch/v5/<body>."""
import concurrent.futures, os, re, shutil, subprocess, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import qa_all as q, fk, hands_place as h
from alternates_score import bad
lines = q.timelines(); os.environ["QA_NUMBERS"] = "1"
def gap(path, c, b):
    r = fk.read("%s/art/animations/%s.rbxmx" % (q.ROOT, c)); at = REF[c]
    g = np.linalg.norm(at["LeftPalm"] - at["RightPalm"], axis=1); t = np.arange(0, r[0][-1], 0.05); near = np.interp(t, r[0], g) < 0.35
    kg, st = map(int, b.split("_")); o = fk.read(path); a, _ = fk.play(o, kg, st)
    return float(np.median(np.interp(t, o[0], np.linalg.norm(a["LeftPalm"] - a["RightPalm"], axis=1))[near]))
def run(w):
    b, c = w; st = b[-1]; got = []
    for a in [b] + [x for x in ("59_" + st, "74_" + st, "83_" + st, "93_" + st, "105_" + st, "83_0") if x != b]:
        row = "batch/meet/" + a; o = "%s/%s/%s" % (q.A, row, b); os.makedirs(o, exist_ok=True); p = "%s/%s.rbxmx" % (o, c)
        subprocess.run([sys.executable, HERE + "/hands_place.py", "%s/batch/v3/%s/%s.rbxmx" % (q.A, a, c), "%s/art/animations/%s.rbxmx" % (q.ROOT, c), b, p], capture_output=True)
        if os.path.exists(p):
            g = gap(p, c, b)
            if g < 0.5: got.append((bad(q.one(b, c, row, "meet_" + a, lines, {})), g, a, p))
    if not got: return "%s %s: no solve meets" % (b, c)
    s, g, a, p = min(got); os.makedirs("%s/batch/v5/%s" % (q.A, b), exist_ok=True); shutil.copy(p, "%s/batch/v5/%s/%s.rbxmx" % (q.A, b, c))
    return "%s %s: %.2f gap %.2f from %s" % (b, c, s, g, a)
if __name__ == "__main__":
    todo = [tuple(x.split()) for x in sys.argv[1].split(";") if x.strip()]
    REF = {c: h.play_ref(fk.read("%s/art/animations/%s.rbxmx" % (q.ROOT, c)))[0] for c in {c for _b, c in todo}}
    with concurrent.futures.ThreadPoolExecutor(int(sys.argv[2]) if len(sys.argv) > 2 else 8) as pool:
        for r in pool.map(run, todo): print(r, flush=True)
