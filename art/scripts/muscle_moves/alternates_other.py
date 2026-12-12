"""alternates_other.py "<body> <clip>;..." [jobs] : alternates.py for the player's other clips (batch/oraw -> batch/other): each
lighter body's raw solve of the clip gets the approved hand directions and (chalk, curtain) the hands placed on THIS body; the
cleanest replaces batch/other/<body>/<clip>.rbxmx (the old one kept as <clip>.own.rbxmx). Made 2026-12-11 for the chalk flips."""
import concurrent.futures, os, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import qa_all as q
from alternates_score import bad
work = [tuple(w.split()) for w in sys.argv[1].split(";") if w.strip()]
jobs = int(sys.argv[2]) if len(sys.argv) > 2 else 4
os.environ["QA_NUMBERS"] = "1"
lines = q.timelines()
def run(w):
    b, c = w; kg, st = b.split("_")
    own = best = bad(q.one(b, c, "batch/other", "oalt0", lines, {})); name = "own"
    for a in ["%d_%s" % (k, st) for k in (59, 66, 74, 83, 93) if k < int(kg)] + ["83_%d" % (1 - int(st))]:
        if best <= 0.02: break
        src = "%s/batch/oraw/%s/%s.rbxmx" % (q.A, a, c)
        if not os.path.exists(src): continue
        o = "%s/batch/oalt/%s/%s" % (q.A, a, b); os.makedirs(o, exist_ok=True); f = "%s/%s.rbxmx" % (o, c)
        shutil.copy(src, f)
        subprocess.run([sys.executable, q.ROOT + "/art/scripts/muscle_hand_direction.py", f, "%s/art/animations/%s.rbxmx" % (q.ROOT, c)], capture_output=True, cwd=q.ROOT)
        if c in ("Chalk_Lifter", "Nationals_CurtainPart"):
            subprocess.run([sys.executable, HERE + "/hands_place.py", f, "%s/art/animations/%s.rbxmx" % (q.ROOT, c), b, f], capture_output=True, cwd=q.ROOT)
        s = bad(q.one(b, c, "batch/oalt/" + a, "oalt_" + a, lines, {}))
        if s < best - 0.1: best, name = s, a
    if name != "own":
        d = "%s/batch/other/%s/%s" % (q.A, b, c)
        if not os.path.exists(d + ".own.rbxmx"): shutil.copy(d + ".rbxmx", d + ".own.rbxmx")
        shutil.copy("%s/batch/oalt/%s/%s/%s.rbxmx" % (q.A, name, b, c), d + ".rbxmx")
    return "%s %s: %.2f -> %.2f from %s" % (b, c, own, best, name)
with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    for r in concurrent.futures.as_completed([pool.submit(run, w) for w in work]): print(r.result(), flush=True)
print("OTHER ALTERNATES DONE")
