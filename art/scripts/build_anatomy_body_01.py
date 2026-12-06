# ANATOMY-BASED TOP-STAGE BODY, look test 01 (user 2026-12-03: "Yes, try that"). Hand-placed distance fields
# (build_classic_body_02.py) did not reach the look of the user's screenshots (References/Power Lifters Study.md).
# This starts from a real anatomical body instead: MPFB (MakeHuman for Blender, CC0; the extension is installed),
# a max-muscle male, head cut off (the player's own head goes on), then RESTYLED onto the game's skeleton:
#   - every R15 part is moved and stretched onto our joints (hips 2.0, knee 1.00, waist 2.54, shoulder 4.38, neck
#     4.70, elbow 3.287, wrist 2.148): the short-legged, long-torso Roblox proportions, keeping the real anatomy;
#   - each part is thickened by its own width/depth factor (the top stage: huge upper body, legs grow least);
#   - the muscle separations are sharpened (detail = surface minus its smoothed copy, added back x DETAIL), so the
#     masses read as the reference's crisp-creased lumps.
# LOOK ONLY: pictures for the user's check. Production would be a game-budget mesh with this detail baked.
#
#   blender -b --python art/scripts/build_anatomy_body_01.py -- <picture folder>
# Writes art/blender/AnatomyBody_01_Look.blend and <folder>/Anatomy01_{Front,Back,Threequarter,Side}.png.
import math
import os
import sys

import addon_utils
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "AnatomyBody_01_Look.blend")
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PICS = argv[0] if argv else os.path.join(ROOT, "art", "previews", "AnatomyBody01")
DETAIL = float(os.environ.get("ANAT_DETAIL", "2.0"))          # crease sharpening strength
SMOOTH_ITERS = int(os.environ.get("ANAT_SMOOTH", "16"))
SUBDIV = int(os.environ.get("ANAT_SUBDIV", "1"))

LB = {"__name__": "lifterbody_lib", "LIFTER_BODY_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_lifter_body_01.py")).read(), LB)

# The game's skeleton (studs). Arms hang straight down at ARM_X (the shoulder joint itself sits further in).
J = dict(A=0.252, K=1.00, HJ=2.0, W=2.54, N=4.70, SH=4.38, E=3.287, WR=2.148)

# Each look: MPFB macro sliders, where the arms hang, and per-part (width, depth) thickening.
LOOKS = {
    "Top": dict(
        macro={"gender": 1.0, "age": 0.5, "muscle": 1.0, "weight": 0.6, "proportions": 1.0, "height": 0.5,
               "cupsize": 0.5, "firmness": 0.5, "race": {"african": 0.333, "asian": 0.333, "caucasian": 0.334}},
        # MPFB shape targets (clean anatomy, no seams), pushed past 1.0 to exaggerate. "l-"/"r-" added for limbs.
        targets={"torso/torso-muscle-pectoral-incr": 1, "torso/torso-muscle-dorsi-incr": 1,
                 "torso/torso-vshape-incr": 1, "torso/measure-shoulder-dist-incr": 1,
                 "torso/torso-scale-horiz-incr": 0.8, "torso/torso-scale-depth-incr": 0.8,
                 "stomach/stomach-tone-incr": 1, "neck/neck-scale-horiz-incr": 1,
                 "neck/neck-scale-depth-incr": 1, "neck/measure-neck-height-decr": 1,
                 "arms/*-upperarm-muscle-incr": 1, "arms/*-upperarm-shoulder-muscle-incr": 1,
                 "arms/*-upperarm-scale-horiz-incr": 1, "arms/*-upperarm-scale-depth-incr": 1,
                 "arms/*-lowerarm-muscle-incr": 1, "arms/*-lowerarm-scale-horiz-incr": 1,
                 "arms/*-lowerarm-scale-depth-incr": 1,
                 "legs/*-upperleg-muscle-incr": 1, "legs/*-lowerleg-muscle-incr": 1,
                 "legs/measure-calf-circ-incr": 1, "legs/measure-thigh-circ-incr": 1},
        arm_extra=0.06, hip_x=0.56,
        # (width, depth), or a profile [(t along the bone 0..1, width, depth), ...]
        thick={"LowerTorso": (1.12, 1.08), "UpperTorso": [(0.0, 1.12, 1.08), (0.6, 1.25, 1.12), (1.0, 1.15, 1.08)],
               "UpperArm": (1.35, 1.35), "LowerArm": (1.35, 1.30), "Hand": (1.45, 1.45),
               "UpperLeg": [(0.0, 1.05, 1.0), (1.0, 0.95, 0.92)], "LowerLeg": [(0.0, 0.95, 0.95), (0.35, 1.05, 1.02), (1.0, 1.0, 1.0)],
               "Foot": (1.25, 1.15)}),
}


def log(*a):
    print("[Anatomy01]", *a, flush=True)


def segments(pts, k, look):
    """Per part: (source head, source tail, target head, target tail). Source = MPFB joints scaled by k."""
    s = {n: p * k for n, p in pts.items()}
    # the arms hang where the widened torso puts the shoulders
    t_sh = (s["LeftShoulder"].z - s["Waist"].z) / (s["Neck"].z - s["Waist"].z)
    ax = abs(s["LeftShoulder"].x) * thick_at(look["thick"]["UpperTorso"], t_sh)[0] + look["arm_extra"]
    look["arm_x"] = ax
    hx = look["hip_x"]
    y0 = s["Root"].y
    out = {"LowerTorso": (s["Root"], s["Waist"], Vector((0, y0, J["HJ"])), Vector((0, y0, J["W"]))),
           "UpperTorso": (s["Waist"], s["Neck"], Vector((0, y0, J["W"])), Vector((0, y0, J["N"])))}
    for side, sx in (("Left", 1), ("Right", -1)):
        sh, el, wr = s[side + "Shoulder"], s[side + "Elbow"], s[side + "Wrist"]
        hand_tip = wr + (wr - el).normalized() * 0.55
        out[side + "UpperArm"] = (sh, el, Vector((sx * ax, y0, J["SH"])), Vector((sx * ax, y0, J["E"])))
        out[side + "LowerArm"] = (el, wr, Vector((sx * ax, y0, J["E"])), Vector((sx * ax, y0, J["WR"])))
        out[side + "Hand"] = (wr, hand_tip, Vector((sx * ax, y0, J["WR"])), Vector((sx * ax, y0, J["WR"] - 0.62)))
        hp, kn, an = s[side + "Hip"], s[side + "Knee"], s[side + "Ankle"]
        out[side + "UpperLeg"] = (hp, kn, Vector((sx * hx, y0, J["HJ"])), Vector((sx * hx, y0, J["K"])))
        out[side + "LowerLeg"] = (kn, an, Vector((sx * hx, y0, J["K"])), Vector((sx * hx, y0, J["A"])))
        toe = an + Vector((0, -0.6, -an.z))
        out[side + "Foot"] = (an, toe, Vector((sx * hx, y0, J["A"])), Vector((sx * hx, y0 - 0.55, 0.0)))
    return out


def thick_at(spec, t):
    """(width, depth) factor at t along the bone, from a constant pair or a profile."""
    if isinstance(spec, tuple):
        return spec
    t = min(max(t, spec[0][0]), spec[-1][0])
    for (t0, w0, d0), (t1, w1, d1) in zip(spec, spec[1:]):
        if t <= t1:
            f = 0.0 if t1 == t0 else (t - t0) / (t1 - t0)
            f = f * f * (3 - 2 * f)
            return w0 + (w1 - w0) * f, d0 + (d1 - d0) * f
    return spec[-1][1], spec[-1][2]


def part_map(P, seg, spec):
    """Maps points P (n,3) of one part from its source segment to its target segment: stretched along the bone,
    thickened tw (width, x) / td (depth, y) across it."""
    hs, ts, ht, tt = (np.array(v, dtype=np.float64) for v in seg)
    a_s = ts - hs
    ls = np.linalg.norm(a_s)
    a_s /= ls
    a_t = tt - ht
    lt = np.linalg.norm(a_t)
    a_t /= lt
    d = P - hs
    along = d @ a_s
    perp = d - np.outer(along, a_s)
    # turn the perpendicular part from the source axis to the target axis (small turns)
    v = np.cross(a_s, a_t)
    c = float(a_s @ a_t)
    if np.linalg.norm(v) > 1e-6:
        vx = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
        R = np.eye(3) + vx + vx @ vx * (1.0 / (1.0 + c))
        perp = perp @ R.T
    tt_ = np.clip(along / ls, 0.0, 1.0)
    f = np.array([thick_at(spec, t) for t in tt_])
    perp[:, 0] *= f[:, 0]
    perp[:, 1] *= f[:, 1]
    return ht + np.outer(along * (lt / ls), a_t) + perp


def restyle(body, segs, look):
    me = body.data
    n = len(me.vertices)
    P = np.array([v.co for v in me.vertices], dtype=np.float64)
    out = np.zeros_like(P)
    wsum = np.zeros(n)
    names = {g.index: g.name for g in body.vertex_groups}
    W = {name: np.zeros(n) for name in segs}
    for v in me.vertices:
        for g in v.groups:
            nm = names.get(g.group)
            if nm in W:
                W[nm][v.index] = g.weight
    for name, seg in segs.items():
        w = W[name]
        idx = w > 0
        if not idx.any():
            continue
        key = name.replace("Left", "").replace("Right", "")
        out[idx] += part_map(P[idx], seg, look["thick"][key]) * w[idx, None]
        wsum[idx] += w[idx]
    miss = wsum <= 0
    out[~miss] /= wsum[~miss, None]
    out[miss] = P[miss]
    me.vertices.foreach_set("co", out.astype(np.float32).ravel())
    me.update()
    log("restyled", n, "points; unweighted", int(miss.sum()))


def sharpen(obj, amount, iters):
    """Unsharp mask on the surface: the detail (surface minus a smoothed copy) added back x amount."""
    me = obj.data
    n = len(me.vertices)
    X = np.array([v.co for v in me.vertices], dtype=np.float64)
    ei = np.array([e.vertices[:] for e in me.edges], dtype=np.int64)
    deg = np.bincount(ei.ravel(), minlength=n).astype(np.float64)
    S = X.copy()
    for _ in range(iters):
        acc = np.zeros_like(S)
        np.add.at(acc, ei[:, 0], S[ei[:, 1]])
        np.add.at(acc, ei[:, 1], S[ei[:, 0]])
        S = 0.5 * S + 0.5 * acc / np.maximum(deg, 1)[:, None]
    keep = (X[:, 2] < J["N"] - 0.12).astype(np.float64)[:, None]     # the neck cap stays smooth
    X = X + amount * (X - S) * keep
    me.vertices.foreach_set("co", X.astype(np.float32).ravel())
    me.update()


def stand_in_head(x=0.0):
    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=0.6, depth=1.2, location=(x, 0.0, J["N"] + 0.6))
    h = bpy.context.object
    h.name = "StandInHead"
    h.scale = (1.0, 0.85, 1.0)
    bev = h.modifiers.new("Round", "BEVEL")
    bev.width, bev.segments = 0.25, 6
    m = bpy.data.materials.new("StandInHead")
    m.diffuse_color = (0.98, 0.80, 0.35, 1)
    h.data.materials.append(m)
    bpy.ops.object.shade_smooth()
    return h


TARGETS_DIR = os.path.join(os.environ["APPDATA"], "Blender Foundation", "Blender", "5.4", "extensions",
                           "user_default", "mpfb", "data", "targets")


def make_human(look, coll):
    """build_lifter_body_01.make_human with shape targets added BEFORE the rig is fitted (so the joints follow)."""
    from bl_ext.user_default.mpfb.services.humanservice import HumanService
    from bl_ext.user_default.mpfb.services.targetservice import TargetService
    body = HumanService.create_human(mask_helpers=True, detailed_helpers=True, extra_vertex_groups=True,
                                     feet_on_ground=True, scale=0.1, macro_detail_dict=look["macro"])
    for name, w in look.get("targets", {}).items():
        names = [name.replace("*", s) for s in ("l", "r")] if "*" in name else [name]
        for nm in names:
            path = os.path.join(TARGETS_DIR, nm + ".target.gz")
            if not os.path.exists(path):
                log("MISSING target", nm)
                continue
            TargetService.load_target(body, path, weight=0.0, name=os.path.basename(nm))
            key = body.data.shape_keys.key_blocks[os.path.basename(nm)]
            key.slider_max = 5.0
            key.value = w
    rig = HumanService.add_builtin_rig(body, "game_engine", import_weights=True)
    LB["move_to"](body, coll)
    LB["move_to"](rig, coll)
    bpy.context.view_layer.objects.active = body
    if body.data.shape_keys:
        bpy.ops.object.shape_key_remove(all=True, apply_mix=True)
    for m in list(body.modifiers):
        if m.type == "MASK":
            body.modifiers.remove(m)
    return body, rig


def build(name, look):
    coll = LB["collection"]()
    body, mrig = make_human(look, coll)
    LB["cut_to_body"](body)
    LB["pose_to_rest"](body, mrig)
    pts = LB["joint_points"](mrig)
    k = J["N"] / pts["Neck"].z
    world = body.matrix_world.copy()
    body.parent = None
    body.matrix_world = Matrix.Scale(k, 4) @ world
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    LB["merge_weights"](body)
    bpy.data.objects.remove(mrig, do_unlink=True)
    restyle(body, segments(pts, k, look), look)
    if SUBDIV:
        m = body.modifiers.new("Subdiv", "SUBSURF")
        m.levels = SUBDIV
        bpy.ops.object.modifier_apply(modifier=m.name)
    sharpen(body, DETAIL, SMOOTH_ITERS)
    for p in body.data.polygons:
        p.use_smooth = True
    skin = bpy.data.materials.new("AnatomySkin")
    skin.diffuse_color = (0.93, 0.74, 0.58, 1)
    body.data.materials.clear()
    body.data.materials.append(skin)
    body.name = "Anatomy01_" + name
    log(name, "triangles (look mesh)", sum(len(p.vertices) - 2 for p in body.data.polygons))
    return body


bpy.ops.wm.read_factory_settings(use_empty=True)
addon_utils.enable("bl_ext.user_default.mpfb", default_set=True)
bodies = [build(nm, lk) for nm, lk in LOOKS.items()]
stand_in_head()
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)

os.makedirs(PICS, exist_ok=True)
sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light, sh.color_type, sh.show_backface_culling = "STUDIO", "MATERIAL", True
sh.show_cavity, sh.cavity_type = True, "BOTH"
sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.5, 1.2
sh.show_shadows = True
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.color = (0.16, 0.17, 0.2)
cd = bpy.data.cameras.new("Cam")
cd.type = "ORTHO"
cam = bpy.data.objects.new("Cam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
target = Vector((0, 0, 3.0))
for view, d in (("Front", (0, -1, 0.04)), ("Back", (0, 1, 0.04)), ("Threequarter", (-0.8, -1, 0.15)),
                ("Side", (1, 0, 0.04))):
    cd.ortho_scale = 7.2
    sc.render.resolution_x, sc.render.resolution_y = 1000, 1100
    cam.location = target + Vector(d).normalized() * 40
    cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(PICS, "Anatomy01_%s.png" % view)
    bpy.ops.render.render(write_still=True)
log("done", OUT_BLEND)
