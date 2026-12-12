"""pack_other.py : packs the player's other clips and the medal ceremony (solve_other.sh, place_other.sh, share.py batch/other) for upload, thinned, in
<animconv>/batch/upload_other, and adds their lines to art/animations/MuscleMoves/shared.txt (run it AFTER pack.py, which writes that file new).
The handshake and the medal are never shared: the hands meet the referee's, the bow fits the chest. "Ceremony_Ref_PlaceMedal" is the
REFEREE's clip for a lifter of that weight class: one a class."""
import json, os, shutil, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import thin
A = "D:/ClaudeScratch/animconv"; OUT = A + "/batch/upload_other"; SHARED = os.path.join(HERE, "..", "..", "animations", "MuscleMoves", "shared.txt")
BODIES = ["%d_%d" % (k, s) for k in (53, 59, 66, 74, 83, 93, 105, 120) for s in (0, 1)]
name = lambda x: x.split("_")[0] + ("_max" if x.endswith("_1") else "_plain")
plan = {c: p["use"] for c, p in json.load(open(A + "/share_other.json")).items()}
for c in ("Ceremony_Lifter_Handshake", "Ceremony_Lifter_ReceiveMedal"):
    plan[c] = {b: b for b in BODIES}
plan["Ceremony_Ref_PlaceMedal"] = {b: b.split("_")[0] + "_0" for b in BODIES}
os.makedirs(OUT, exist_ok=True); os.makedirs(A + "/batch/oship", exist_ok=True)
lines, n = [], 0
for clip in sorted(plan):
    for source in sorted(set(plan[clip].values())):
        row = "oraw" if clip.startswith("Ceremony_Ref") else "other"
        new, _a, _b = thin.thin(open("%s/batch/%s/%s/%s.rbxmx" % (A, row, source, clip), encoding="utf-8").read())
        open("%s/Muscle_%s_%s.rbxmx" % (OUT, name(source), clip), "w", encoding="utf-8", newline="\n").write(new); n += 1
    for b in BODIES:
        lines.append("%s %s %s" % (clip, name(b), name(plan[clip][b])))
        if not clip.startswith("Ceremony_Ref"):                    # (what each body really plays, for qa_all.py batch/oship)
            os.makedirs("%s/batch/oship/%s" % (A, b), exist_ok=True)
            shutil.copy("%s/Muscle_%s_%s.rbxmx" % (OUT, name(plan[clip][b]), clip), "%s/batch/oship/%s/%s.rbxmx" % (A, b, clip))
old = [l for l in open(SHARED, encoding="utf-8").read().splitlines() if l.strip() and l.split()[0] not in plan]
open(SHARED, "w", encoding="utf-8", newline="\n").write("\n".join(old + lines) + "\n")
print("PACKED", n, "files,", len(lines), "body lines")
