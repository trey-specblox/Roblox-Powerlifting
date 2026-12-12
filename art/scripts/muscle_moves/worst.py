"""worst.py <ship folder> <results.txt> <tag> [jobs] [arm=0.26] [head=0.17] : a picture of the worst moment of every move that
failed by more than the accepted bulk limits; sheets in <animconv>/qa_<tag>/worst_N.png"""
import concurrent.futures, glob, os, re, sys
from PIL import Image, ImageDraw, ImageFont
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qa_all as q
row, res, tag = sys.argv[1:4]
jobs = int(sys.argv[4]) if len(sys.argv) > 4 else 8
BIG = {"arm_in_body": float(sys.argv[5]) if len(sys.argv) > 5 else 0.26, "upper_in_head": float(sys.argv[6]) if len(sys.argv) > 6 else 0.17}
todo = []
for l in open(res, encoding="utf-8"):
    m = re.match(r"(\S+) (\S+): (.*)", l)
    if not m or "PASS" in m.group(3):
        continue
    got = [(k, float(v), float(t)) for k, v, t, lim in re.findall(r"(\w+) ([\d.]+) at t ([\d.]+) \(limit ([\d.]+)\)", m.group(3)) if float(v) > BIG.get(k, float(lim))]
    if got:
        todo.append((m.group(2), m.group(1), got))
todo.sort()
lines = q.timelines()
def one(w):
    c, x, got = w
    return q.one(x, c, row, tag, lines, {"QA_TIMES": ",".join("%.3f:" % t for t in sorted({g[2] for g in got})), "QA_MESH_EVERY": "6"})
with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
    list(pool.map(one, todo))
F = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 15)
cells = []
for c, x, got in todo:
    for k, v, t in got:
        f = {}
        for p in glob.glob("%s/qa_%s/%s_%s/**/*.png" % (q.A, tag, x, c), recursive=True):
            m = re.search(r"_([\d.]+)_(front|side|threequarter)\.png$", p)
            if m and abs(float(m.group(1)) - t) < 0.06:
                f[m.group(2)] = p
        cells.append(("%s %s %s %.2f@%.2f" % (x, c.replace("Celebrate_", ""), k, v, t), f))
w, h, per = 200, 267, 12
for n in range(0, len(cells), per):
    im = Image.new("RGB", (9 * w + 20, 4 * (h + 22)), (20, 22, 26)); d = ImageDraw.Draw(im)
    for i, (name, f) in enumerate(cells[n:n + per]):
        X, Y = (i % 3) * (3 * w + 10), (i // 3) * (h + 22)
        d.text((X + 3, Y + 3), name, font=F, fill="white")
        for j, v in enumerate(("front", "side", "threequarter")):
            if v in f:
                g = Image.open(f[v]).convert("RGB"); im.paste(g.resize((w, h)), (X + j * w, Y + 22))
    p = "%s/qa_%s/worst_%d.png" % (q.A, tag, n // per + 1); im.save(p); print(p)
