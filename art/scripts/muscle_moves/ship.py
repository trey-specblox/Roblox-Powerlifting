"""ship.py <share.json> <solved folder, batch/v4> <ship folder, batch/ship> : lays out, body by body, the file each body will really
play (its own or the one it shares, share.py), so qa_all checks what players will see."""
import json, os, shutil, sys
A = "D:/ClaudeScratch/animconv"
plan = json.load(open(sys.argv[1]))
row, out = A + "/" + sys.argv[2], A + "/" + sys.argv[3]
shutil.rmtree(out, ignore_errors=True)
n = 0
for clip, p in plan.items():
    for body, source in p["use"].items():
        os.makedirs("%s/%s" % (out, body), exist_ok=True)
        shutil.copy("%s/%s/%s.rbxmx" % (row, source, clip), "%s/%s/%s.rbxmx" % (out, body, clip))
        n += 1
print("SHIP", n, "body and move pairs from", sum(len(p["files"]) for p in plan.values()), "files")
