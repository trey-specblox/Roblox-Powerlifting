"""qa_ref.py "<clips>" or all [jobs] : pictures of the APPROVED (cartoon) version of each move at the moments qa_all pictures, for the
side by side sheets (qa_ref/approved_<clip>)."""
import concurrent.futures, os, subprocess, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import qa_all as q


def one(clip, lines):
    o = "%s/qa_ref/approved_%s" % (q.A, clip)
    os.makedirs(o, exist_ok=True)
    src = "%s/batch/v3/59_0/%s.rbxmx" % (q.A, clip)
    if not os.path.exists(src):                        # (chalk, crate, curtain...: solve_other.sh)
        src = "%s/batch/other/59_0/%s.rbxmx" % (q.A, clip)
    env = dict(os.environ, TEMP="D:/ClaudeScratch/tmp", TMP="D:/ClaudeScratch/tmp", QA_ANIM=clip, QA_BUILDS="Skinny", QA_OUTFIT="none",
               QA_FOLDERS="approved=%s/art/animations" % q.ROOT.replace("\\", "/"), QA_VIEWS="front,side,threequarter", QA_TILE="300,400",
               QA_VIEW_SCALE="7.2", QA_SHAPES=q.shapes(clip, lines).replace("Open", "Open"), QA_TIMES=",".join("%.3f:" % t for t in q.moments(src)))
    with open(o + "/log.txt", "w", encoding="utf-8") as f:
        subprocess.run([q.BLENDER, "-b", "--gpu-backend", "opengl", q.ROOT + "/art/blender/CartoonBodies_05_Rigged.blend", "--python",
                        q.ROOT + "/art/scripts/anim_qa.py", "--", o], stdout=f, stderr=subprocess.STDOUT, env=env, cwd=q.ROOT)
    return clip, len([p for p in os.listdir(o) if p.endswith(".png")])


clips = sys.argv[1].split()
if clips == ["all"]:
    clips = sorted(f[:-6] for f in os.listdir(q.A + "/batch/v3/59_0") if f.endswith(".rbxmx"))
with concurrent.futures.ThreadPoolExecutor(int(sys.argv[2]) if len(sys.argv) > 2 else 5) as pool:
    for r in pool.map(lambda c: one(c, q.timelines()), clips):
        print(*r, flush=True)
print("REF DONE")
