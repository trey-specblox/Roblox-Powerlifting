# The Gym Owner's own body, PROTOTYPE 01 (user 2026-11-30: "Could you make the gym owner based off of this guy? hes my
# personal coach, and i do have permission" + "pay attention to his build as well"; reference photos in the session).
# [EXPERIMENTAL, waiting for the user's look]
#
# His build from the photos: a heavy, powerful powerlifter. Big round shoulders and very thick arms, a thick deep chest,
# a round belly that sits low and forward under a fitted tee (a strong man's gut, not soft fat), wide hips, thick
# thighs and defined calves; average height; the neck shows (traps big but not climbing the head like the Big and buff
# build's). Built like the three coaches (build_coach_bodies_01.py): the approved body-05 method, the shared base mesh
# reshaped onto his field, on HIS OWN skeleton (SKELETON below; the coach moves follow it at his own hip height).
#
#   blender -b --python art/scripts/build_coach_owner_01.py
# Writes art/blender/CoachOwner_01.blend ("CoachOwner01": CoachBody01_Owner + hands) and
# art/previews/CoachOwner01_{Front,Side,Back,Threequarter}.png: a line-up of the Big and buff lifter, the Owner and
# the three coaches
# (backface culling on, as Roblox draws).
import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "CoachOwner_01.blend")
PREVIEWS = os.path.join(ROOT, "art", "previews")
SPACING = 4.8

CB = {"__name__": "coach01_lib", "COACH01_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_bodies_01.py")).read(), CB)
B, L = CB["B"], CB["L"]
E, C, lerp, log = B["E"], B["C"], B["lerp"], B["log"]

# what-if knobs (env OWNER_*), for tuning against the photos
BELLY = float(os.environ.get("OWNER_BELLY", "0.85"))       # belly size
TRAPS = float(os.environ.get("OWNER_TRAPS", "1.10"))        # trap height/size
LEGS = float(os.environ.get("OWNER_LEGS", "1.22"))         # leg thickness (user 2026-11-30: "Over exaggerate his build
#                                                             make him extremely buff")
MUSCLE = float(os.environ.get("OWNER_MUSCLE", "1.30"))     # arm / delt / chest / back size

# HIS OWN FRAME (user 2026-11-30: "you can give the gym owner and these coaches their own unique Builds it does not have
# to be modeled through only player models"): stocky, like the photos: a long, thick torso on shorter legs (thigh 0.90,
# shin 0.68 vs the lifters' 1.00 / 0.75), arms a little shorter (1.02 + 1.04); ~5.8 studs with the head.
SKELETON = CB["skeleton"](0.90, 0.68, 2.80, 1.02, 1.04)


def owner():
    """His own shapes on his own frame: a deep barrel chest and rib cage, a thick waist with a strong belly low and
    forward, wide hips, big round delts and very thick upper arms and forearms, a thick neck with moderate traps (the
    neck shows), thick thighs and big calves. Soft (no ab lines); only the pec's lower edge and the spine groove."""
    sk = SKELETON
    A, K, HJ, W, N, SH, E_, WR = (sk[k] for k in ("A", "K", "HJ", "W", "N", "SH", "E", "WR"))
    CZ = lerp(W, N, 0.60)
    b, t = BELLY, TRAPS
    m = MUSCLE
    arm_x = float(os.environ.get("OWNER_ARM_X", "1.86"))      # huge shoulders (exaggerated, user 2026-11-30)
    torso = [
        E((0, 0.02, CZ + 0.04), (1.02, 0.78, 0.90), mirror=False),                                # deep barrel rib cage
        E((0, -0.08, W + 0.30), (0.96, 0.68, 0.68), blend=0.34, mirror=False),                    # thick waist
        E((0, -0.34 - 0.08 * (b - 1), W + 0.12), (0.70 * b, 0.42 * b, 0.48 * b), blend=0.34,
          mirror=False),                                                                            # strong belly, low
        E((0.64, 0.06, W + 0.20), (0.34, 0.42, 0.44), blend=0.30),                                 # thick sides
        E((0, 0.08, HJ + 0.12), (0.90, 0.52, 0.42), blend=0.34, mirror=False),                    # wide pelvis
        C((1.00, 0.20, CZ + 0.06), (0.70, 0.18, W + 0.32), 0.34 * m, 0.22, blend=0.26),            # wide lats
        E((0, 0.46, N - 0.42), (0.76, 0.34, 0.70), blend=0.24, mirror=False),                     # big upper back
        E((0, 0.06, N + 0.06), (0.62, 0.52, 0.34), blend=0.30, mirror=False),                     # thick neck
        C((0.30, 0.12, N + 0.20 * t), (1.10, 0.08, SH + 0.06), 0.26 * t, 0.32, blend=0.32),       # big traps, soft join
        E((arm_x - 0.24, 0.0, SH - 0.08), (0.50 * m, 0.52 * m, 0.52 * m), blend=0.26),             # huge round delt
        E((0.48, -0.50, CZ + 0.02), (0.64, 0.30 * m, 0.40), blend=0.30, rot=(8, -12, 0)),         # giant pec slab
        C((0.14, -0.58, CZ + 0.30), (arm_x - 0.66, -0.32, SH - 0.12), 0.18, 0.24, blend=0.30),     # upper pec into delt
        E((0.40, 0.32, HJ - 0.02), (0.46, 0.35, 0.40), blend=0.20),                                # glutes
        E((0.17, 0.46, W + 0.36), (0.14, 0.12, 0.52), blend=0.14),                                 # erectors
        C((0.10, -0.84, CZ - 0.36), (0.78, -0.68, CZ - 0.26), 0.07, 0.05, blend=0.10, op="carve"), # pec edge
    ]
    arm = [C((arm_x, 0, SH - 0.10), (arm_x, 0, E_ + 0.08), 0.38 * m, 0.30 * m, blend=0.10),
           E((arm_x - 0.03, -0.20 * m, E_ + 0.38), (0.32 * m, 0.30 * m, 0.36), blend=0.12),        # huge biceps
           E((arm_x + 0.03, 0.20 * m, E_ + 0.46), (0.33 * m, 0.30 * m, 0.42), blend=0.12),         # huge triceps
           C((arm_x, 0, E_ - 0.10), (arm_x, 0, WR + 0.08), 0.33 * m, 0.21 * m, blend=0.08),        # massive forearm
           E((arm_x + 0.04, -0.06, E_ - 0.22), (0.29 * m, 0.28 * m, 0.31), blend=0.10)]
    g = LEGS
    leg = [C((0.58, -0.02, HJ + 0.03), (0.5, 0.0, K + 0.12), 0.52 * g, 0.33 * g),
           E((0.84, -0.06, lerp(K, HJ, 0.55)), (0.22 * g, 0.33 * g, 0.48), blend=0.18),           # outer quad sweep
           E((0.58, 0.24, lerp(K, HJ, 0.55)), (0.30 * g, 0.27 * g, 0.46), blend=0.18),            # hamstrings
           C((0.5, 0.02, K - 0.04), (0.5, 0.0, A + 0.10), 0.29 * g, 0.18 * g, blend=0.08),
           E((0.5, 0.15, K - 0.32), (0.31 * g, 0.27 * g, 0.33), blend=0.12)] + B["common_feet"](1.16)  # big calf
    return dict(name="Owner", torso=torso, arm=arm, leg=leg, arm_x=arm_x, pivot_x=1.10, hand=1.60,
                k_shoulder=0.24, k_hip=0.22, skel=sk, tone=0.0)


def smooth_traps(obj, spec, passes=int(os.environ.get("OWNER_TRAP_SMOOTH", "4"))):
    """The base mesh is thin over the traps and collar; stretched this far it shows spiky creases there (close-up
    check 2026-11-30). A few gentle smoothing passes on just that patch (the top of the torso between the shoulders),
    the size kept."""
    import bmesh
    sk = spec["skel"]
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    patch = [v for v in bm.verts if v.co.z > sk["SH"] - 0.55 and abs(v.co.x) < spec["arm_x"] - 0.25]
    for _ in range(passes):
        bmesh.ops.smooth_vert(bm, verts=patch, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    return len(patch)


def load_coaches(names):
    path = os.path.join(ROOT, "art", "blender", "CoachBodies_01.blend")
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in names if n in src.objects]
    return {o.name: o for o in dst.objects if o is not None}


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    HANDS = B["load_hands"]()
    main = B["new_collection"]("CoachOwner01")
    preview = B["new_collection"]("Preview")
    got = CB["load_from_bodies05"](["Base05_Fit"] + ["Body05_%s%s" % (b, p) for b in ("BigBuff", "Fat")
                                                       for p in ("", "_LeftHand", "_RightHand")])
    base = got["Base05_Fit"]
    preview.objects.link(base)
    base.hide_render = base.hide_viewport = True
    fit_spec = B["body_spec"]("Fit")
    fit_spec["skel"] = L
    fit_field = CB["CoachField"](fit_spec)
    base_co = np.array([v.co for v in base.data.vertices], dtype=np.float32)
    mirror, _w = B["mirror_map"](base_co)
    nb = B["neighbour_table"](base.data)
    open_hand = HANDS["make_hand"]("Open", preview)

    spec = owner()
    field = CB["CoachField"](spec)
    X = B["reshape"](base_co, None, nb, fit_field, field, fit_spec, spec, mirror)
    me = base.data.copy()
    me.name = "CoachBody01_Owner"
    me.vertices.foreach_set("co", X.astype(np.float32).ravel())
    me.update()
    obj = bpy.data.objects.new("CoachBody01_Owner", me)
    main.objects.link(obj)
    unfolded = B["unfold"](obj)
    smoothed = smooth_traps(obj, spec)
    for p in me.polygons:
        p.use_smooth = True
    me.materials.clear()
    me.materials.append(B["skin_material"]())
    q = B["quality"](obj, base, field)
    hands = [CB["place_hand"](open_hand.data, sd, spec, "CoachBody01_Owner_%sHand" % sd, main) for sd in ("Left", "Right")]
    q.update(tris=B["triangles"](obj), unfolded=unfolded, trap_points_smoothed=smoothed, width=round(float(X[:, 0].max() - X[:, 0].min()), 2))
    log("Owner", q)
    bpy.data.objects.remove(open_hand, do_unlink=True)

    row = {}
    coach_names = [n % c for c in CB["ORDER"] for n in ("CoachBody01_%s", "CoachBody01_%s_LeftHand", "CoachBody01_%s_RightHand")]
    co = load_coaches(coach_names)
    lineup = [("Big and buff lifter", [got["Body05_BigBuff" + p] for p in ("", "_LeftHand", "_RightHand")], L),
              ("Gym Owner", [obj] + hands, SKELETON)]
    for c in CB["ORDER"]:
        lineup.append((CB["LABEL"][c], [co[n % c] for n in ("CoachBody01_%s", "CoachBody01_%s_LeftHand", "CoachBody01_%s_RightHand")
                                         if (n % c) in co], CB["SKELETONS"][c]))
    for i, (key, objs, skel) in enumerate(lineup):
        x = i * SPACING
        for o in objs:
            if o.name not in main.objects and o.name not in preview.objects:
                preview.objects.link(o)
            o.location = (x, 0, 0)
        objs.append(CB["stand_in_head"]("Head_%d" % i, skel, x, preview))
        row[key] = (objs, x)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
    log("saved", OUT_BLEND)
    pictures(row)
    print("[Owner01]", q, flush=True)


def pictures(row):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_backface_culling, sh.show_cavity = "STUDIO", "MATERIAL", True, True
    sh.cavity_type = "WORLD"
    sh.cavity_ridge_factor, sh.cavity_valley_factor = 0.6, 1.0
    if sc.world is None:
        sc.world = bpy.data.worlds.new("W")
    sc.world.color = (0.16, 0.17, 0.2)
    cd = bpy.data.cameras.new("OwnerCam")
    cd.type = "ORTHO"
    cam = bpy.data.objects.new("OwnerCam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    labels = []
    for key, (objs, x) in row.items():
        cu = bpy.data.curves.new("Label_" + key, "FONT")
        cu.body, cu.align_x, cu.size = key, "CENTER", 0.34
        o = bpy.data.objects.new("Label_" + key, cu)
        sc.collection.objects.link(o)
        o.location, o.rotation_euler = (x, -1.6, -0.35), (math.radians(90), 0, 0)
        labels.append(o)
    mid = Vector(((len(row) - 1) * SPACING / 2, 0, 2.9))

    def shoot(name, d):
        cd.ortho_scale = 25.0
        sc.render.resolution_x, sc.render.resolution_y = 2400, 1100
        cam.location = mid + Vector(d).normalized() * 40
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(PREVIEWS, "CoachOwner01_%s.png" % name)
        bpy.ops.render.render(write_still=True)

    for view, d in {"Front": (0, -1, 0.04), "Back": (0, 1, 0.04), "Threequarter": (-0.8, -1, 0.18)}.items():
        for lab in labels:
            lab.hide_render = view == "Back"
        shoot(view, d)
    for lab in labels:
        lab.hide_render = True
    for key, (objs, x) in row.items():
        for o in objs:
            o.rotation_euler = (0, 0, math.radians(90))
            o.location.x = x
    shoot("Side", (0, -1, 0.04))


if globals().get("OWNER01_AS_LIBRARY") is not True:
    build()
