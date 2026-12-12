"""game_bodies.py <body kg_st> <out.blend> (blender -b <the old preview body> --python ... -- ...) : a check body whose
pieces are EXACTLY the game's (the thinned body with its fat, as MuscleBody.luau builds it), in place of the older
full-detail preview: the pictures then show what players see (the fat armpit fix of 2026-12-10 included). Every other
build is taken out of the file, so it opens in a moment. The hands stay the preview's own (they are the game's shapes)."""
import sys
import bpy, numpy as np
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gamebody as gb
body, out = sys.argv[sys.argv.index("--") + 1:][:2]
kg, st = (int(v) for v in body.split("_"))
for o in list(bpy.data.objects):
    n = o.name
    if o.type in ("MESH", "ARMATURE") and "_" in n + "_" and not n.startswith("Skinny") and any(
            n.startswith(b) for b in ("BigBuff", "Champion", "Fat", "Fit", "Muscular", "SkinnyFat")):
        bpy.data.objects.remove(o)
    elif n.startswith("SkinnyFat"):
        bpy.data.objects.remove(o)
R, J = gb.body(gb.load(), st, kg)
done, worst = 0, 0.0
for part, (P, N, T) in R.items():
    o = bpy.data.objects.get("Skinny_" + part)
    if o is None or part.endswith("Hand"):
        continue
    old = np.array([v.co[:] for v in o.data.vertices])
    p, n = gb.rb(P), gb.rb(N)
    worst = max(worst, float(np.abs(old.min(0) - p.min(0)).max()), float(np.abs(old.max(0) - p.max(0)).max()))
    me = bpy.data.meshes.new(o.data.name + "_game")
    me.from_pydata(p.tolist(), [], T.tolist())
    me.polygons.foreach_set("use_smooth", [True] * len(T))
    me.normals_split_custom_set_from_vertices(n.tolist())
    for m in o.data.materials:
        me.materials.append(m)
    o.data = me
    o.vertex_groups.clear()
    o.vertex_groups.new(name=part).add(list(range(len(p))), 1.0, "REPLACE")
    done += 1
for d in (bpy.data.meshes, bpy.data.armatures, bpy.data.materials, bpy.data.images):
    for x in list(d):
        if x.users == 0:
            d.remove(x)
bpy.ops.wm.save_as_mainfile(filepath=out, compress=True)
print("GAMEBODY %s: %d pieces, box corners moved by up to %.3f" % (body, done, worst))
