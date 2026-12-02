# Finer body detail for the four coaches (the full pass against the turnaround sheets, 2026-11-30): the shared base
# mesh (~2,200 points) is too coarse to carry a six-pack, pec lines or calf shapes, which the reshape smooths away. Each
# rigged body part is split once (every face into four; the skin weights carry over, the part split is unchanged) and
# the new points are pulled onto the coach's own distance field (build_coach_bodies_02.py SPECS + its definition
# lines), so the raised muscle shapes show. ~17,300 triangles per body (was ~4,300): four coaches on screen at most.
#   blender -b art/blender/CoachBodies_03_Rigged.blend --python art/scripts/refine_coach_detail_02.py
# Saves the file in place (made by build_coach_rig_01.py COACHRIG01_V2=1; run again after every re-rig).
import os

import bpy
import numpy as np

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
BD2 = {"__name__": "bodies02_lib", "BODIES02_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_bodies_02.py"), encoding="utf-8").read(), BD2)
CB, B = BD2["CB"], BD2["B"]
PARTS = ["LowerTorso", "UpperTorso"] + [s + p for s in ("Left", "Right") for p in
                                         ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot")]


def log(*a):
    print("[Detail02]", *a, flush=True)


for coach in BD2["ORDER"]:
    spec = BD2["SPECS"][coach]()
    if spec.get("tone", 0) > 0:
        spec = CB["tone"](spec)
    field = CB["CoachField"](spec)
    total = 0
    for part in PARTS:
        o = bpy.data.objects.get("%s_%s" % (coach, part))
        if o is None:
            continue
        if o.get("detail02"):
            continue
        arm_mod = [m for m in o.modifiers if m.type == "ARMATURE"]
        for m in arm_mod:
            m.show_viewport = False
        sub = o.modifiers.new("Detail", "SUBSURF")
        sub.subdivision_type, sub.levels, sub.render_levels = "SIMPLE", 1, 1
        bpy.context.view_layer.objects.active = o
        with bpy.context.temp_override(object=o, active_object=o):
            bpy.ops.object.modifier_move_to_index(modifier="Detail", index=0)
            bpy.ops.object.modifier_apply(modifier="Detail")
        for m in arm_mod:
            m.show_viewport = True
        P = np.array([v.co for v in o.data.vertices], dtype=np.float32)
        for _ in range(4):                      # pull each point onto the surface (Newton steps along the gradient)
            f = field(P)
            g = field.grad(P)
            gg = np.maximum((g * g).sum(axis=1), 1e-6)
            step = np.clip(f / gg, -0.08, 0.08)[:, None] * g
            P = P - step
        o.data.vertices.foreach_set("co", P.ravel())
        o.data.update()
        tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
        if tris > 4900:                         # (check_models' 5,000 per object: the big upper torso is trimmed)
            dec = o.modifiers.new("Trim", "DECIMATE")
            dec.ratio = 4900 / tris
            with bpy.context.temp_override(object=o, active_object=o):
                bpy.ops.object.modifier_move_to_index(modifier="Trim", index=0)
                bpy.ops.object.modifier_apply(modifier="Trim")
        for p in o.data.polygons:
            p.use_smooth = True
        o["detail02"] = True
        total += sum(len(p.vertices) - 2 for p in o.data.polygons)
    log(coach, "triangles", total)
bpy.ops.wm.save_mainfile()
log("saved", bpy.data.filepath)
