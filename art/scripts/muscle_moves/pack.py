"""pack.py <share.json> <solved folder, batch/v4> <out folder> : the files to upload (each once, thinned: thin.py), named
Muscle_<kg>_<plain|max>_<move>.rbxmx, and beside the project's ids:
  art/animations/MuscleMoves/shared.txt       "<move> <body> <body whose file it plays>" for every body
  art/animations/MuscleMoves/walk_speeds.txt  each body's speed for every walk-out (from its own solve)
make_muscle_move_config.py reads both."""
import json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import thin
A = "D:/ClaudeScratch/animconv"
MOVES = os.path.join(HERE, "..", "..", "animations", "MuscleMoves")
name = lambda x: x.split("_")[0] + ("_max" if x.endswith("_1") else "_plain")
plan = json.load(open(sys.argv[1]))
row, out = A + "/" + sys.argv[2], sys.argv[3]
os.makedirs(out, exist_ok=True)
lines, total, kb, keys = [], 0, 0, [0, 0]
for clip in sorted(plan):
    for source in plan[clip]["files"]:
        text = open("%s/%s/%s.rbxmx" % (row, source, clip), encoding="utf-8").read()
        new, n, k = thin.thin(text)
        with open("%s/Muscle_%s_%s.rbxmx" % (out, name(source), clip), "w", encoding="utf-8", newline="\n") as f:
            f.write(new)
        total, kb, keys = total + 1, kb + len(new) / 1e3, [keys[0] + n, keys[1] + k]
    for body in sorted(plan[clip]["use"], key=lambda x: (int(x.split("_")[0]), x)):
        lines.append("%s %s %s" % (clip, name(body), name(plan[clip]["use"][body])))
with open(os.path.join(MOVES, "shared.txt"), "w", encoding="utf-8", newline="\n") as f:
    f.write("\n".join(lines) + "\n")
speeds = []
for x in sorted(os.listdir(A + "/batch/raw"), key=lambda x: (int(x.split("_")[0]), x)):
    log = open("%s/batch/raw/%s/entrance.txt" % (A, x), encoding="utf-8", errors="replace").read()
    for style, v in re.findall(r"CHECK Walk_(\w+): speed ([\d.]+)", log):
        speeds.append("%s %s %s" % (name(x), style, v))
print("speeds", len(speeds), speeds[:3])
if len(speeds) >= 16 * 9:
    with open(os.path.join(MOVES, "walk_speeds.txt"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(speeds) + "\n")
print("PACKED %d files, %.0f MB, keyframes %d -> %d, %d body lines" % (total, kb / 1e3, *keys, len(lines)))
