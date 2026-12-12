"""alternates.py <results.txt> [jobs] [arm=0.2] [head=0.15] : for every body and move that failed by more than that, tries the solves of
lighter bodies (batch/v3 of the other classes, same training and the other) placed on THIS body, and keeps the best one in batch/v4.
The solver sometimes dodges a big body the wrong way round; a lighter body's solve of the same move has the right idea."""
import concurrent.futures, os, re, shutil, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import qa_all as q
res = sys.argv[1]; jobs = int(sys.argv[2]) if len(sys.argv) > 2 else 10
LIM = {"arm_in_body": float(sys.argv[3]) if len(sys.argv) > 3 else 0.20, "upper_in_head": float(sys.argv[4]) if len(sys.argv) > 4 else 0.15}
BASE = {"arm_in_body": 0.15, "upper_in_head": 0.12}
KGS = [53, 59, 66, 74, 83, 93, 105, 120]
lines = q.timelines()
def bad(text):
    """how far over the limits in all (1 = one whole limit over)"""
    if "PASS" in text: return 0.0
    got = re.findall(r"Skinny \w+ ([\d.]+) at t [\d.]+ \(limit ([\d.]+)\)", text)
    return sum(float(v) / float(l) - 1 for v, l in got) if got else 99.0
todo = []
for l in open(res, encoding="utf-8"):
    m = re.match(r"(\S+) (\S+): (.*)", l)
    if not m or "PASS" in m.group(3) or m.group(2).startswith("Entrance_Walk"): continue
    if any(float(v) > LIM.get(k, float(lim)) for k, v, lim in re.findall(r"Skinny (\w+) ([\d.]+) at t [\d.]+ \(limit ([\d.]+)\)", m.group(3))):
        todo.append((m.group(1), m.group(2)))
print(len(todo), "to try", flush=True)
os.environ["QA_NUMBERS"] = "1"
def score(row, b, c, tag):
    return bad(q.one(b, c, row, tag, lines, {}))
def run(w):
    b, c = w; kg, st = b.split("_"); kg = int(kg)
    best, name = score("batch/v4", b, c, "alt0"), "own"
    own = best
    cands = ["%d_%s" % (k, st) for k in KGS if k in (59, 74, 83, 93) and k != kg] + ["83_%d" % (1 - int(st))]
    for a in cands:
        if best <= 0.02: break
        row = "batch/alt/" + a
        o = "%s/%s/%s" % (q.A, row, b); os.makedirs(o, exist_ok=True)
        src = "%s/batch/v3/%s/%s.rbxmx" % (q.A, a, c)
        if not os.path.exists(src): continue
        subprocess.run([sys.executable, HERE + "/hands_place.py", src, "%s/art/animations/%s.rbxmx" % (q.ROOT, c), b, "%s/%s.rbxmx" % (o, c)], capture_output=True, cwd=q.ROOT)
        s = score(row, b, c, "alt_" + a)
        if s < best - 0.1: best, name = s, a
    if name != "own":
        shutil.copy("%s/batch/alt/%s/%s/%s.rbxmx" % (q.A, name, b, c), "%s/batch/v4/%s/%s.rbxmx" % (q.A, b, c))
    return "%s %s: %.2f -> %.2f from %s" % (b, c, own, best, name)
with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    for r in concurrent.futures.as_completed([pool.submit(run, w) for w in todo]): print(r.result(), flush=True)
print("ALTERNATES DONE")
