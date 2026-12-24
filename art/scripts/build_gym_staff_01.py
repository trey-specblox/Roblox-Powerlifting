# THE GYM STAFF'S CLOTHES (user 2026-12-23: "you can start building the other npcs"; GAME_DESIGN 35.6: every NPC on a
# muscle body in real clothes for their job). Two outfits on the body the referees' suit was fitted on (the game's own
# 83 kg, level 0.2 body, not reshaped):
#   Staff    a fitted polo with a folded collar, a buttoned placket and striped cuffs, CENTRAL on the chest and STAFF on
#            the back; plain trousers; trainers.
#   Barista  the same with a cafe apron over it: a bib, straps over the shoulders, a tie round the waist, CENTRAL on it.
# The garment tools are build_coach_garments_04.py's, through build_referee_suit_01.py (its body, trousers and shoes).
# Nothing is uploaded: export_outfit_data.py writes them as data the server builds (MuscleOutfit.luau).
#
#   STAFF_KIND=Staff|Barista blender -b --gpu-backend opengl --python art/scripts/build_gym_staff_01.py
# writes STAFF_OUT (default art/blender/Gym<Kind>_01.blend). REF_COARSE=1.8 for a quick look.
import os

KIND = os.environ.get("STAFF_KIND", "Staff")
os.environ["REF_OUT"] = os.environ.get("STAFF_OUT", r"D:\Powerlifting Roblox\art\blender\Gym%s_01.blend" % KIND)
src = open(r"D:\Powerlifting Roblox\art\scripts\build_referee_suit_01.py", encoding="utf-8").read()
src = src.split("\nbody()\nreferee()")[0].replace('NAME = "Referee"', 'NAME = "%s"' % KIND)
# (the polo is tucked in: the trousers come up over the hips to the narrow of the waist, under a belt)
for old, new in (("waist, crotch, foot = W + 0.06,", "waist, crotch, foot = W + 0.12,"),
                 ("seat.shape(0.05, hang_from=", "globals()['SEAT'] = seat; seat.shape(0.06, hang_from="),
                 # (the hip's corner, where the thigh's piece begins, smoothed out of the cloth)
                 ("    def fn(P):\n        inside = None", "    outer = G['blurred_field'](outer, np.array([-1.7, -1.4, foot - 0.2]), np.array([1.7, 1.4, waist + 0.2]), 0.085)\n\n    def fn(P):\n        inside = None")):
    assert src.count(old) == 1
    src = src.replace(old, new)
exec(compile(src, "referee_tools", "exec"), globals())
import bmesh
from mathutils.bvhtree import BVHTree

APRON = KIND == "Barista"
POLO = (238, 232, 218) if APRON else (30, 42, 84)
POLO2 = (222, 214, 196) if APRON else (42, 56, 106)             # (the collar, a shade off)
TRIM = (52, 92, 70) if APRON else (242, 190, 30)
INK = (242, 238, 226) if APRON else (242, 190, 30)            # the printed letters
APRON_RGB = (40, 74, 58)
TROUSERS = (44, 46, 52)


def lettering(item, words, over, centre_z, width, back=False, lift=0.010):
    """Printed letters: flat type cut into small faces and laid on `over`'s cloth, following it like the cloth does."""
    curve = bpy.data.curves.new(item, "FONT")
    curve.body, curve.align_x, curve.align_y, curve.resolution_u = words, "CENTER", "CENTER", 3
    curve.font = bpy.data.fonts.load(r"C:\Windows\Fonts\ariblk.ttf", check_existing=True)
    tmp = bpy.data.objects.new("tmp_type", curve)
    bpy.context.scene.collection.objects.link(tmp)
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(tmp, do_unlink=True)
    xs, ys = [v.co.x for v in me.vertices], [v.co.y for v in me.vertices]
    k = width / (max(xs) - min(xs))
    mx, my = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    # (looking at the chest the lifter's left, +X, is on the right; at the back on the left)
    for v in bm.verts:
        v.co = Vector(((v.co.x - mx) * k * (-1 if back else 1), 0, centre_z + (v.co.y - my) * k))
    for axis, n in ((Vector((1, 0, 0)), int(width / 0.07)), (Vector((0, 0, 1)), 4)):
        for i in range(-n, n + 1):
            at = axis * (i * 0.07) + (Vector((0, 0, centre_z)) if axis.z else Vector())
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=at, plane_no=axis)
    tree = BVHTree.FromObject(over, bpy.context.evaluated_depsgraph_get())
    s = 1 if back else -1
    for v in bm.verts:
        hit, normal, _, _ = tree.ray_cast(Vector((v.co.x, s * 4.0, v.co.z)), Vector((0, -s, 0)))
        if hit is None:
            log("!! the letters of %s run off the cloth" % words)
            hit, normal = v.co.copy(), Vector((0, s, 0))
        v.co = hit + normal * lift
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    for f in bm.faces:
        f.normal_update()
        if f.normal.y * s < 0:
            f.normal_flip()
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("%s_%s__UpperTorso" % (NAME, item), me)
    bpy.data.objects["%s_UpperTorso" % NAME].users_collection[0].objects.link(o)
    rig = bpy.data.objects[NAME + "Rig"]
    o.parent = rig
    # each letter's points follow what the cloth under them follows
    kd = __import__("mathutils").kdtree.KDTree(len(over.data.vertices))
    for v in over.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    for v in me.vertices:
        near = over.data.vertices[kd.find(v.co)[1]]
        for g in near.groups:
            name = over.vertex_groups[g.group].name
            (o.vertex_groups.get(name) or o.vertex_groups.new(name=name)).add([v.index], g.weight, "REPLACE")
    o.modifiers.new("Armature", "ARMATURE").object = rig
    me.materials.clear()
    me.materials.append(G["mat"]("G_%s_%s" % (NAME, item), INK))
    G["made"].append(o)
    log(item, len(me.polygons), "triangles")


def staff():
    sk = SK
    N, SH, W, HJ, K, A, E, WR = (sk[k] for k in ("N", "SH", "W", "HJ", "K", "A", "E", "WR"))
    front = lambda P: P[:, 1]
    waist = W + 0.12
    hem, cuff = waist - 0.16, 0.56
    # the shirt goes INTO the trousers: from a hand's width above the belt it comes in under their cloth
    crotch = HJ - 0.30
    tuck = torso_tube(NAME, crotch - 0.3, waist + 0.3, parts=("LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=())
    tuck.shape(0.06, hang_from=(waist - (crotch - 0.3)) / tuck.L, slope=0.05, drape=0.8, sides=0.8, close=0.3, smooth=3.0)
    make_tube = G["torso_tube"]

    def tucked_tube(*a, **k):
        tb = make_tube(*a, **k)
        plain = tb.sdf

        def sdf(P, offset=0.0):
            d = plain(P, offset)
            t = np.clip((waist + 0.24 - P[:, 2]) / 0.22, 0, 1)
            t = t * t * (3 - 2 * t)
            return d + t * np.maximum(0.0, tuck.sdf(P) + 0.035 - d)
        tb.sdf = sdf
        return tb
    G["torso_tube"] = tucked_tube
    polo, T, S = top(NAME, sk, "Polo", POLO, hem, 0.06, (0.03, 0.07, 0.03),
                     sleeves=dict(segs=[("UpperArm", 0.15, 0.94, 0.34, 0.065)], t_end={"UpperArm": cuff}, slope=0.05,
                                  join=0.22, under=0.22, drape=0.5),
                     hang_z=SH - 0.45, slope=0.0, drape=0.35, sides=0.10, close=0.45, budget=4800, smooth=3.5)
    G["torso_tube"] = make_tube
    J = lambda P: T.outer(P, cut=False)
    on = lambda P, a, b: smax(J(P) - b, a - J(P), 0.006)

    # THE COLLAR: a stand round the neck, folded over: its leaf lies on the shoulders and comes to two points in front
    nx, nf, nb = G["neck_size"](NAME, N)

    def ring(P, grow):
        rx, ry = nx + 0.06 + grow, np.where(P[:, 1] < 0, nf, nb) + 0.06 + grow
        q = np.sqrt((P[:, 0] / rx) ** 2 + (P[:, 1] / ry) ** 2)
        return np.hypot(P[:, 0], P[:, 1]) * (1.0 - 1.0 / np.maximum(q, 0.2))        # (the true way out from the neck)

    def leaf(P):
        # one folded cloth lying on the shirt and up the neck: its top edge higher behind, its lower edge out on the
        # shoulders, cut to two points in front
        rise = N + 0.07 + 0.07 * np.clip(P[:, 1] / 0.6, -1, 1)
        neck = smax(ring(P, 0.02), P[:, 2] - rise, 0.02)
        over = smin(J(P), neck, 0.06)
        r = ring(P, 0.0)
        d = smax(smax(over - 0.060, -(over + 0.16), 0.012), r - 0.21, 0.014)
        d = smax(d, -(r + 0.03), 0.010)
        gap = 0.014 + 0.55 * np.clip(N + 0.05 - P[:, 2], 0.0, 0.5)
        return np.where(P[:, 1] < 0, smax(d, gap - np.abs(P[:, 0]), 0.012), d)
    piece(NAME, "Collar", "UpperTorso", leaf, (-1.2, -1.5, N - 0.5), (1.2, 1.2, N + 0.4), POLO2, [["UpperTorso"]], 3000, 0.009)
    point = [(0.03, N + 0.02), (0.30, N + 0.04), (0.42, N - 0.27), (0.15, N - 0.13)]
    piece(NAME, "CollarPoints", "UpperTorso",
          lambda P: smax(smax(on(P, 0.010, 0.060), mirror_poly(P, point), 0.010), front(P) + 0.05, 0.01),
          (-0.7, -1.5, N - 0.4), (0.7, 0.1, N + 0.2), POLO2, [["UpperTorso"]], 700, 0.007)
    # THE PLACKET with its two buttons
    strip = [(-0.075, N + 0.0), (0.075, N + 0.0), (0.075, N - 0.62), (-0.075, N - 0.62)]
    piece(NAME, "Placket", "UpperTorso",
          lambda P: smax(smax(on(P, -0.02, 0.018), poly(P, strip), 0.008), front(P) + 0.05, 0.01),
          (-0.2, -1.6, N - 0.75), (0.2, 0.0, N + 0.1), TRIM, [["UpperTorso"]], 420, 0.006)
    for i, z in enumerate((N - 0.24, N - 0.44)):
        piece(NAME, "Button%d" % (i + 1), "UpperTorso",
              lambda P, z=z: smax(on(P, 0.0, 0.034), smax(np.sqrt(P[:, 0] ** 2 + (P[:, 2] - z) ** 2) - 0.036, front(P), 0.01), 0.010),
              (-0.12, -1.6, z - 0.1), (0.12, 0.0, z + 0.1), WHITE, [["UpperTorso"]], 200, 0.005)
    # A STRIPE round each cuff
    for side, tubes in S:
        tb = tubes[0][0]
        bx = abs(float(tb.bone_point(cuff)[0]))

        def stripe(P, tb=tb, bx=bx):
            te = cuff + 0.22 * np.clip((bx - np.abs(P[:, 0])) / 0.35, 0.0, 1.0)
            so = (te - tb.bt(P)) * tb.blen
            return smax(smax(on(P, -0.02, 0.014), tb.sdf(P, 0.10), 0.006), np.abs(so - 0.055) - 0.034, 0.006)
        h0, t1 = bone(NAME, side + "UpperArm")
        piece(NAME, "CuffStripe", side + "UpperArm", stripe, np.minimum(h0, t1) - 0.7, np.maximum(h0, t1) + 0.7, TRIM,
              [[side + "UpperArm"]], 600, 0.008)

    trousers(sk)
    # THE BELT, with its steel buckle
    seat_ = globals()["SEAT"]
    piece(NAME, "Belt", "LowerTorso",
          lambda P: smax(np.abs(seat_.sdf(P) - 0.012) - 0.026, np.abs(P[:, 2] - (waist - 0.035)) - 0.062, 0.012),
          (-1.5, -1.5, waist - 0.2), (1.5, 1.4, waist + 0.15), (24, 24, 27), [["LowerTorso"]], 1500, 0.010)
    piece(NAME, "Buckle", "LowerTorso",
          lambda P: smax(smax(np.abs(seat_.sdf(P) - 0.03) - 0.034, smax(np.abs(P[:, 0]) - 0.095, np.abs(P[:, 2] - (waist - 0.035)) - 0.07, 0.015), 0.01),
                         front(P) + 0.05, 0.01),
          (-0.2, -1.5, waist - 0.2), (0.2, 0.0, waist + 0.15), (176, 180, 188), [["LowerTorso"]], 260, 0.006)
    for side in ("Left", "Right"):
        dress_shoe(side)
    # (the referee's trousers and shoes in the gym's colours: a dark pair with white soles)
    for item, rgb in (("Trousers", TROUSERS), ("ShoeUpper", (34, 36, 42)), ("ShoeSole", (232, 232, 228))):
        G["mat"]("G_%s_%s" % (NAME, item), rgb)
        m = bpy.data.materials["G_%s_%s" % (NAME, item)]
        c = [((x / 255) / 12.92 if x / 255 <= 0.04045 else ((x / 255 + 0.055) / 1.055) ** 2.4) for x in rgb]
        m.diffuse_color = (*c, 1.0)
        if m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "BSDF_PRINCIPLED":
                    n.inputs["Base Color"].default_value = (*c, 1.0)
    if polo is None:
        return
    bpy.context.view_layer.update()
    if not APRON:                                                  # (the apron's straps run down the back there)
        lettering("StaffPrint", "STAFF", polo, SH - 0.62, 1.05, back=True)
    if not APRON:
        bpy.context.view_layer.update()
        chest(polo, 0.44, SH - 0.52, 0.50)
        return

    # THE APRON: one cloth over the shirt and the trousers' front, hanging straight from the belly
    seat = torso_tube(NAME, K - 0.1, SH - 0.1, parts=("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=())
    seat.shape(0.10, hang_from=(W + 0.1 - (K - 0.1)) / seat.L, slope=0.05, drape=1.0, sides=0.8, close=0.5, smooth=4.0)

    # (the hip's corner smoothed out of the cloth, as the trousers' is)
    fall = G["blurred_field"](seat.sdf, np.array([-1.5, -1.7, K + 0.1]), np.array([1.5, 0.4, W + 0.5]), 0.12)

    def body_out(P):
        # (over the shirt above the waist, the straight fall below it)
        t = np.clip((P[:, 2] - (W - 0.05)) / 0.35, 0, 1)
        return fall(P) * (1 - t) + np.minimum(J(P) - 0.012, seat.sdf(P) + 0.03 * t) * t
    knee = K + 0.28
    bib = [(-1.0, SH - 0.46), (0.40, SH - 0.46), (0.47, SH - 0.85), (0.60, W + 0.46), (0.80, W + 0.24), (0.96, W + 0.02), (1.0, W - 0.3), (1.0, knee),
           (-1.0, knee)]                    # (past the middle: no seam; it ends before the hands)

    def cloth(P):
        d = smax(np.abs(body_out(P) - 0.014) - 0.014, mirror_poly(P, bib), 0.012)
        return smax(smax(d, front(P) + 0.10, 0.012), np.abs(P[:, 0]) - 1.1, 0.02)                       # (round the sides, open behind)
    piece(NAME, "Apron", "LowerTorso", cloth, (-1.5, -1.7, knee - 0.1), (1.5, 0.3, SH - 0.3), APRON_RGB,
          [["UpperTorso", "LowerTorso"], ["LeftUpperLeg"], ["RightUpperLeg"]], 3600, 0.010,
          mix=lambda P: np.stack([np.clip((P[:, 2] - (HJ - 0.35)) / 0.5, 0.35, 1), *[
              (1 - np.clip((P[:, 2] - (HJ - 0.35)) / 0.5, 0.35, 1)) * np.clip(0.5 + s * P[:, 0] / 0.5, 0, 1) for s in (1, -1)]], axis=1))
    strap = lambda P: np.abs(np.abs(P[:, 0]) - (0.36 + 0.10 * np.clip((SH + 0.1 - P[:, 2]) / 0.6, 0, 1) * (P[:, 1] < 0) * 0
                                                - 0.05 * np.clip((P[:, 2] - SH + 0.4) / 0.6, 0, 1))) - 0.045
    piece(NAME, "ApronStraps", "UpperTorso",
          lambda P: smax(smax(on(P, 0.004, 0.034), strap(P), 0.010),
                         np.where(P[:, 1] < 0, (SH - 0.50) - P[:, 2], (W + 0.06) - P[:, 2]), 0.01),
          (-0.8, -1.5, W - 0.1), (0.8, 1.4, N + 0.3), TRIM, [["UpperTorso", "LowerTorso"]], 2400, 0.007)
    piece(NAME, "ApronTie", "LowerTorso",
          lambda P: smax(smax(on(P, 0.004, 0.036), np.abs(P[:, 2] - (W + 0.29)) - 0.045, 0.010), -0.55 - P[:, 1], 0.01),
          (-1.6, -0.8, W + 0.1), (1.6, 1.4, W + 0.45), TRIM, [["UpperTorso", "LowerTorso"]], 1200, 0.008)
    apron = bpy.data.objects.get("%s_Apron__LowerTorso" % NAME)
    bpy.context.view_layer.update()
    if apron:
        chest(apron, 0.0, SH - 0.74, 0.64)


def chest(over, x, z, width):
    """CENTRAL on the front, its middle `x` toward the wearer's left."""
    n = len(G["made"])
    real = over.matrix_world.copy()
    shift = over.data.copy()
    ghost = bpy.data.objects.new("tmp_shift", shift)             # (the cloth moved so that spot is in the middle)
    bpy.context.scene.collection.objects.link(ghost)
    for v in shift.vertices:
        v.co.x -= x
    for g in over.vertex_groups:
        ghost.vertex_groups.new(name=g.name)
    bpy.context.view_layer.update()
    lettering("ChestPrint", "CENTRAL", ghost, z, width)
    made = G["made"][n]
    for v in made.data.vertices:
        v.co.x += x
    bpy.data.objects.remove(ghost, do_unlink=True)


body()
staff()
for n in ("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"):
    bpy.data.objects["%s_%s" % (NAME, n)].hide_render = True
for o in [o for o in bpy.data.objects if o.name.startswith("tmp_")]:
    bpy.data.objects.remove(o, do_unlink=True)
preview = bpy.data.collections.new("Preview")
bpy.context.scene.collection.children.link(preview)
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name.startswith(NAME + "_") and "__" not in o.name:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        preview.objects.link(o)
log("clothes: %d pieces, %d triangles" % (len(G["made"]), sum(len(o.data.polygons) for o in G["made"])))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
