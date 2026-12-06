# Step 1 of art/scripts/build_generated_bodies_02_joints.ps1 (user approved 2026-12-04: "the shoulder looks good").
# The slim generated bodies' shoulders centred on and deepened round their arm joint BEFORE rigging (so the skin
# solve works on the new shape). Two steps: recentre (moved forward/out until CENTRE of skin is in front of / outside
# the joint) and depth (pushed out from the joint to ~DEPTH, soft maximum). Builds Skinny, SkinnyFat, Fat, Fit only.
# The joints file is art/blender/GeneratedBodies_02_joints.json (the rig's shoulder joints, fixed by the build specs).
#   blender -b art/blender/GeneratedBodies_02.blend --python art/scripts/gen_body_thicken_02.py -- <joints.json> <out.blend>
import bpy, bmesh, json, os, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree

argv = sys.argv[sys.argv.index("--") + 1:]
J = json.load(open(argv[0]))
OUT = argv[1]
CENTRE, DEPTH, P = (float(os.environ.get(k, d)) for k, d in (("TB_CENTRE", "0.27"), ("TB_DEPTH", "0.40"),
                                                             ("TB_P", "6")))
SLIM = [b for b in os.environ.get("TB_BUILDS", "Skinny,SkinnyFat,Fat,Fit").split(",") if b]


def smooth01(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


for b in SLIM:
    o = bpy.data.objects["Body05_" + b]
    me = o.data
    joints = [Vector(J[b][s]) for s in ("Left", "Right")]
    bm = bmesh.new()
    bm.from_mesh(me)
    tree = BVHTree.FromBMesh(bm)
    bm.free()
    offs = []
    for p in joints:
        sx = 1.0 if p.x > 0 else -1.0
        front = (tree.ray_cast(p, Vector((0, -1, 0)))[0] - p).length
        outd = (tree.ray_cast(p, Vector((sx, 0, 0)))[0] - p).length
        offs.append((p, Vector((sx * max(0.0, CENTRE - outd) * 0.6, -max(0.0, CENTRE - front), 0))))
        print("[Thick] %s joint %s: front %.2f out %.2f" % (b, "L" if sx > 0 else "R", front, outd), flush=True)
    for v in me.vertices:
        w = v.co.copy()
        for p, D in offs:
            if w.x * p.x <= 0:
                continue
            f = 1.0 - smooth01(0.35, 0.85, (w - p).length)
            if f > 0:
                w = w + D * f
        for p, _D in offs:
            if w.x * p.x <= 0:
                continue
            r = (w - p).length
            if 1e-6 < r < DEPTH * 2.5:
                w = p + (w - p) * (((r ** P + DEPTH ** P) ** (1.0 / P)) / r)
        v.co = w
    me.update()
    print("[Thick] %s done" % b, flush=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("[Thick] saved", OUT, flush=True)
