# Exports the swap hands again WITH the BenchGrip shape (2026-11-30: the bench's closed full grip, bar low in the palm;
# build_cartoon_hands_04.py BENCH_C, add_bench_grip_05.py), read-only on the .blend (it is NOT saved).
# export_cartoon_05.py run with BenchGrip added to its SHAPES and EVERY file written to a scratch folder:
#   <scratch>/CartoonHands05.glb      the swap hands (Fist, Point, ThumbsUp, Grip, SquatGrip, BenchGrip) x Left/Right
#   <scratch>/CartoonExport05.json    the full data file, for its new BenchGrip handOffsets / shape sizes
#   (the bodies, gear and clothes GLBs also land there and are thrown away: they are not part of this change)
# Afterwards: compare the ten old shapes with the uploaded art/exports/CartoonHands05.glb, copy the hands file into
# art/exports and merge only the BenchGrip entries into art/exports/CartoonExport05.json.
#   blender -b art/blender/CartoonGear_05_Knee100.blend --python art/scripts/export_hands_05.py -- <scratch folder>
import os
import sys

SCRIPTS = r"D:\Powerlifting Roblox\art\scripts"
SCRATCH = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else r"D:\ClaudeScratch\benchgrip\export"
os.makedirs(SCRATCH, exist_ok=True)

os.environ["ADD_GRIP_NO_SAVE"] = "1"
exec(compile(open(os.path.join(SCRIPTS, "add_bench_grip_05.py"), encoding="utf-8").read(),
             os.path.join(SCRIPTS, "add_bench_grip_05.py"), "exec"), {"__name__": "__main__"})

src = open(os.path.join(SCRIPTS, "export_cartoon_05.py"), encoding="utf-8").read()
for a, b in (('SHAPES = ("Fist", "Point", "ThumbsUp", "Grip", "SquatGrip")',
              'SHAPES = ("Fist", "Point", "ThumbsUp", "Grip", "SquatGrip", "BenchGrip")'),
             ('os.path.join(EXPORTS, "CartoonBody05_%s.glb" % b)', 'os.path.join(SCRATCH, "CartoonBody05_%s.glb" % b)'),
             ('os.path.join(EXPORTS, "CartoonGear05_%s.glb" % b)', 'os.path.join(SCRATCH, "CartoonGear05_%s.glb" % b)'),
             ('os.path.join(EXPORTS, "CartoonClothes05_%s.glb" % b)', 'os.path.join(SCRATCH, "CartoonClothes05_%s.glb" % b)'),
             ('os.path.join(EXPORTS, "CartoonHands05.glb")', 'os.path.join(SCRATCH, "CartoonHands05.glb")'),
             ('os.path.join(EXPORTS, "CartoonExport05.json")', 'os.path.join(SCRATCH, "CartoonExport05.json")')):
    assert src.count(a) == 1, a
    src = src.replace(a, b)
exec(compile(src, os.path.join(SCRIPTS, "export_cartoon_05.py"), "exec"), {"__name__": "__main__", "SCRATCH": SCRATCH})
