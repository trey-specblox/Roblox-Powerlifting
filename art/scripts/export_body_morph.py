"""Pack the muscle body's key shapes for LIVE GROWTH in Roblox (user 2026-12-05: "Live growth").

Every build of art/scripts/build_muscle_pieces_01.py has the SAME points in the same order (only their places
change with the stats), so the game can blend them: the server mixes the 27 key shapes on a 3 x 3 x 3 grid of
(squat, deadlift, bench) = (0, 0.5, 1) with trilinear weights, builds each body part as an EditableMesh and turns
it into a MeshPart. One method for every part, so coincident seam points blend identically and seams stay closed.

Run inside Blender, once per key build, to dump its parts:
    blender -b <key>.blend --python art/scripts/export_body_morph.py -- dump <out.npz>
Then pack the dumps (any Python with numpy, e.g. Blender's) and cut the result into Rojo text files:
    blender -b --python art/scripts/export_body_morph.py -- pack <dir with g<sq>_<dl>_<bn>.npz> <out.bin>
    blender -b --python art/scripts/export_body_morph.py -- chunks <out.bin> src/server/Economy/MuscleBodyData
The key builds: PIECES_CUTS=1 PIECES_FORE_CUTS=2 build_muscle_pieces_01.py at (squat, deadlift, bench) in {0, 0.5, 1}.

Format: see pack() (MBD2).
"""
import struct
import sys

import numpy as np

PARTS = ["UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
         "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
         "LeftHand", "RightHand"]
SRC = {"LeftHand": "FistLeft", "RightHand": "FistRight"}      # (the game's hand parts are the build's fists)
# what each part's shape depends on (measured 2026-12-05, art: dep.py): 0 = squat, deadlift and bench (27 keys,
# trilinear); 1 = the arms stat (deadlift + bench) / 2 only (5 keys); 2 = squat only (3 keys). Parts that share a
# seam give identical results there (their seam points are equal in every key)
KIND = {"UpperTorso": 0, "LowerTorso": 0, "LeftUpperLeg": 0, "RightUpperLeg": 0,
        "LeftUpperArm": 1, "RightUpperArm": 1, "LeftLowerArm": 1, "RightLowerArm": 1, "LeftHand": 1, "RightHand": 1,
        "LeftLowerLeg": 2, "RightLowerLeg": 2, "LeftFoot": 2, "RightFoot": 2}
LV = ["0", "0.5", "1"]
KEYS = {0: [(a, b, c) for a in LV for b in LV for c in LV],
        1: [("0", "0", "0"), ("0", "0", "0.5"), ("0", "0", "1"), ("0", "0.5", "1"), ("0", "1", "1")],
        2: [("0", "0", "0"), ("0.5", "0", "0"), ("1", "0", "0")]}
# the R15 joints (bone heads; the neck is the upper torso's top) and the root node (the HumanoidRootPart's centre)
JOINTS = {"Root": ("LowerTorso", "head"), "Waist": ("UpperTorso", "head"), "Neck": ("UpperTorso", "tail")}
for _s in ("Left", "Right"):
    for _j, _b in (("Shoulder", "UpperArm"), ("Elbow", "LowerArm"), ("Wrist", "Hand"), ("Hip", "UpperLeg"),
                   ("Knee", "LowerLeg"), ("Ankle", "Foot")):
        JOINTS[_s + _j] = (_s + _b, "head")
Q = 2000.0          # 1/2000 stud steps: +-16 studs from each part's centre


# ELBOW CAP (2026-12-06, user: "Fix the elbow fold"): each forearm piece ran 0.17 above its elbow joint as a wide flat lid
# (up to 0.46 across on the every-stat-max body) while the upper arm stops flat at the joint, so a bent elbow swung that
# lid out behind the elbow, where it showed as a flat disc. The forearm's own short SLEEVE just above the joint (ELBOW_SLEEVE,
# which on a straight arm wraps the upper arm's bottom edge and hides it) is kept exactly; every point above the sleeve
# goes onto a dome CENTRED ON THE JOINT that starts at the sleeve's top edge (radius = that edge's distance from the
# joint, in that direction round the arm, rounding to one radius by the top). A dome round the pivot turns into itself as
# the elbow bends, so nothing pokes out behind the elbow; on a straight arm it tapers inside the upper arm. Points below
# the joint (the forearm itself) are untouched. Applied to every key (pack) and to the preview bodies.
ELBOW_SLEEVE = 0.06


def elbow_cap(P, N, pivot, wrist, T=None, bins=48):
    """(P, N) of a forearm (Blender axes, rest pose): the sleeve kept, every point above it on the dome round `pivot`.
    T (triangles): each point's height on the dome follows its distance along the surface from the sleeve's edge
    (Dijkstra), so the old lid's flared rim doesn't bunch up; then evened out (Laplacian steps, kept on the dome)."""
    import heapq
    P = np.array(P, dtype=float); N = np.array(N, dtype=float)
    pivot = np.asarray(pivot, dtype=float); a = np.asarray(wrist, dtype=float) - pivot; a /= np.linalg.norm(a)
    ref = np.cross(a, (1.0, 0.0, 0.0) if abs(a[0]) < 0.9 else (0.0, 1.0, 0.0)); ref /= np.linalg.norm(ref)
    ref2 = np.cross(a, ref)
    q = P - pivot; t = q @ a; radial = q - np.outer(t, a); r = np.linalg.norm(radial, axis=1)
    ang = np.arctan2(radial @ ref2, radial @ ref)
    b = ((ang + np.pi) / (2 * np.pi) * bins).astype(int) % bins
    edge = (t >= -ELBOW_SLEEVE) & (t < -ELBOW_SLEEVE + 0.03)        # (the sleeve's top edge)
    dq = np.linalg.norm(q, axis=1)
    R = np.array([dq[edge & (b == i)].mean() if (edge & (b == i)).any() else np.nan for i in range(bins)])
    good = ~np.isnan(R)
    R = np.interp(np.arange(bins), np.arange(bins)[good], R[good], period=bins)
    f = (ang + np.pi) / (2 * np.pi) * bins - 0.5
    i0 = np.floor(f).astype(int) % bins; w = f - np.floor(f)
    Rv = R[i0] * (1 - w) + R[(i0 + 1) % bins] * w
    cap = t < -ELBOW_SLEEVE
    if not cap.any():
        return P, N
    ids = np.where(cap)[0]
    if T is not None:
        nb = {}
        for tri in np.asarray(T):
            for x, y in ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0])):
                if cap[x] or cap[y]:
                    L = float(np.linalg.norm(P[x] - P[y]))
                    nb.setdefault(x, []).append((y, L)); nb.setdefault(y, []).append((x, L))
        dist = {}
        heap = [(0.0, int(v)) for v in nb if not cap[v]]
        while heap:
            dd, v = heapq.heappop(heap)
            if v in dist:
                continue
            dist[v] = dd
            if not cap[v] and dd > 0:
                continue
            for u, L in nb.get(v, ()):
                if cap[u] and u not in dist:
                    heapq.heappush(heap, (dd + L, u))
        D = np.array([dist.get(int(v), 0.0) for v in ids])
        frac = np.clip(D / max(D.max(), 1e-9), 0, 1)
    else:
        nb = {}
        frac = np.clip((-ELBOW_SLEEVE - t[ids]) / max(-ELBOW_SLEEVE - t.min(), 1e-9), 0, 1)
    rad_end = float(Rv[edge].mean()) if edge.any() else float(Rv.mean())
    s_ = np.clip(frac * 2.0, 0, 1); s_ = s_ * s_ * (3 - 2 * s_)
    rad = Rv[ids] * (1 - s_) + rad_end * s_
    el0 = np.arcsin(np.clip(ELBOW_SLEEVE / rad, 0, 1))               # (the dome starts level with the sleeve's edge)
    el = el0 + frac * (np.pi / 2 - el0)
    rd = radial[ids] / np.maximum(r[ids][:, None], 1e-9)
    dirs = np.cos(el)[:, None] * rd - np.sin(el)[:, None] * a[None]
    P[ids] = pivot + dirs * rad[:, None]
    nbr = [[u for u, _L in nb.get(int(v), ())] for v in ids]
    for _ in range(25 if nb else 0):
        Q_ = P.copy()
        for kk, v in enumerate(ids):
            if nbr[kk]:
                Q_[v] = 0.5 * P[v] + 0.5 * P[nbr[kk]].mean(0)
        dv = Q_[ids] - pivot
        dv /= np.maximum(np.linalg.norm(dv, axis=1, keepdims=True), 1e-9)
        lim = -np.sin(el0)                                          # (stay above the sleeve's edge)
        h = dv @ a
        over = h > lim
        if over.any():
            perp = dv[over] - np.outer(h[over], a)
            perp /= np.maximum(np.linalg.norm(perp, axis=1, keepdims=True), 1e-9)
            dv[over] = perp * np.cos(el0[over])[:, None] + np.outer(lim[over], a)
        P[ids] = pivot + dv * rad[:, None]
    N[ids] = (P[ids] - pivot) / np.maximum(np.linalg.norm(P[ids] - pivot, axis=1, keepdims=True), 1e-9)
    return P, N

def dump(out):
    import bpy
    d = {}
    # REST position (2026-12-06 fix): the build poses the arms out for its pictures, and the fists are parented to the hand
    # bones, so reading them posed put the game's fists up to 0.6 studs outside their wrists (the arm pieces, skinned, were
    # read unposed). Everything is read in the rest pose the joints come from.
    _rig = bpy.data.objects["SkinnyRig"]
    _rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    for n in PARTS:
        o = bpy.data.objects["Skinny_" + SRC.get(n, n)]
        me = o.data
        mw = np.array(o.matrix_world)
        co = np.array([v.co[:] for v in me.vertices]) @ mw[:3, :3].T + mw[:3, 3]
        nrm = np.zeros((len(me.vertices), 3))
        cn = me.corner_normals
        for li, lp in enumerate(me.loops):
            nrm[lp.vertex_index] = cn[li].vector[:]
        nrm = nrm @ mw[:3, :3].T
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
        me.calc_loop_triangles()
        d[n + "_P"] = co
        d[n + "_N"] = nrm
        d[n + "_T"] = np.array([t.vertices[:] for t in me.loop_triangles], dtype=np.int32)
    rig = bpy.data.objects["SkinnyRig"]
    for jn, (bn, end) in JOINTS.items():
        b = rig.data.bones[bn]
        d["J_" + jn] = np.array((rig.matrix_world @ (b.head_local if end == "head" else b.tail_local))[:])
    d["J__RootNode"] = np.array((rig.matrix_world @ rig.data.bones["HumanoidRootNode"].head_local)[:])
    np.savez(out, **d)
    print("[MorphExport] dumped", out)


# HAND SHAPES (2026-12-06): the muscle body's hand is the fist; these shapes swap in for grips and gestures (the game's
# HandShapeAnimator). Each is the Skinny cartoon swap put on the muscle arm exactly like the fist (moved onto the
# forearm line, then grown k = 1 + 0.62 * arms about a point above the wrist), so relative to the fist's centre every
# point just scales by k: stored ONCE (kind 3) at k = 1, relative to the arms-0 fist, and scaled by k in the game.
# (2026-12-09: the Open hand is the cartoon body's OWN hand, which sat on the cartoon wrist, not on the fist's place like
#  the swaps: moved by `off` alone it ends up ~0.2 beside the muscle forearm's end. The game corrects it when it places
#  the shape, MuscleBody.luau SHAPE_SHIFT; if this is ever fixed here instead, zero that.)
SHAPES = ["Open", "Grip", "SquatGrip", "BenchGrip", "Point", "ThumbsUp"]
# the bar's place in each grip shape (HandShapeConfig.Holes at hand size 1, the shape part's frame; SquatGrip: the palm
# heel, build_cartoon_hands_04.HEEL_C)
HOLES = {"Grip": (0.0249, -0.1159, 0.0141), "BenchGrip": (0.0362, -0.0519, 0.0158), "SquatGrip": (0.0, -0.197, -0.19)}
SKINNY_HAND = 1.05
# GRIP TUNNELS (2026-12-06, user: "none of the weightclasses are holding onto the bar", "gripping it a little crooked"):
# HOLES above put the muscle body's bar point ~0.3 off, inside the solid fingers, and every Skinny swap grip sits turned
# ~15 degrees round the vertical on the muscle arm, so a straight bar crossed the fist crooked. Measured on the shapes
# themselves (each moved by `off`, k = 1, Blender axes; anims scratch grip/tunnel.py: per cross-section across the
# fingers the gap ringed by the hand and farthest from it, then a line through them): the tunnel's centre and its
# direction. dump_shapes turns each grip about the wrist joint so its tunnel runs exactly along Blender Y (Roblox Z, the
# hand part's thumb axis, which the lift scripts lay along the bar) and puts the bar point in the tunnel's centre.
TUNNELS = {
    "SquatGrip_Left": ((1.142, 0.077, 2.433), (0.260, 0.960, 0.106)),
    "SquatGrip_Right": ((-1.142, 0.077, 2.434), (-0.242, 0.968, 0.068)),
    "Grip_Left": ((1.225, 0.058, 2.287), (0.238, 0.969, 0.069)),
    "Grip_Right": ((-1.223, 0.046, 2.287), (-0.255, 0.966, 0.049)),
    "BenchGrip_Left": ((1.149, 0.051, 2.397), (0.266, 0.961, 0.072)),
    "BenchGrip_Right": ((-1.149, 0.051, 2.397), (-0.274, 0.959, 0.076)),
}
# SQUAT HANDS LOWERED ONTO THE BAR (2026-12-06, user: "the bar is too low in the hand ... it looks like the fingers are
# holding up the bar not the hand" ... "KEEP the fingers like that DONT MANIPULATE ANYTHING. JUST MOVE THE HANDS"). The
# SquatGrip hand is untouched; only its bar point moves 0.175 (k = 1, 59 kg) along the direction that points straight up
# in the squat hold (Blender (+-0.966, 0, -0.259) in the hand's rest frame, measured from the solved hold), so the whole
# hand sits that much lower on the bar: the bar ~40% down the fist from the front (it sat 0.07 from the fist's bottom).
# (then, user: "Make sure the bar is not sinking into the hands": at 0.175 the bar's edge poked 0.05 out of the skin in
# places; 0.20 down and 0.045 along keeps the whole bar 0.075+ inside the fist, so it only enters and leaves at the two
# sides of the hand: anims scratch grip/high/free.py, every cross-section between the hand's sides)
# DEADLIFT HANDS LOWERED THE SAME WAY (2026-12-06, the same rule, user: "Continue with whats not done"): the Grip's bar
# sat in the ring of the fingertips and thumb, ~65% down the fist (side close-ups). Up in the hand during the pull is
# Blender +Z (the hand part's frame, measured from the solved set and lockout: within 5-20 degrees), so the bar point
# moves ~0.22 up and 0.05 toward the back of the hand: ~40% down the fist with the whole bar at least 0.075 inside the
# hand in EVERY cross-section between its sides (anims scratch grip/high/free2.py Grip 0 1 0.20; straight up alone the
# thumb half of the fist is too thin and the bar showed through it). The Grip hand itself is untouched.
BAR_SHIFT = {"SquatGrip_Left": (0.2039, 0.0, -0.0081), "SquatGrip_Right": (-0.2081, 0.0, -0.0040),
             "Grip_Left": (0.045, 0.0, 0.23), "Grip_Right": (-0.050, 0.0, 0.22),
             # (BenchGrip, the same day: the bar sat in the fingertips' ring below the forearm's line; 0.16 toward the
             #  wrist and 0.09 over puts it ON the forearm's line low in the palm, by its heel, as a real bench grip,
             #  hidden in every cross-section: free2.py BenchGrip 0 1 0.15)
             "BenchGrip_Left": (0.09, 0.0, 0.16), "BenchGrip_Right": (-0.09, 0.0, 0.16)}


def grip_turn(shape, side, pivot):
    """(R 3x3, bar point) straightening `shape`'s tunnel along +Blender Y about `pivot` (the wrist joint, Blender);
    None for shapes without a tunnel. Apply as p -> R (p - pivot) + pivot, normals n -> R n."""
    t = TUNNELS.get("%s_%s" % (shape, side))
    if t is None:
        return None
    c, d = np.array(t[0]), np.array(t[1]) / np.linalg.norm(t[1])
    y = np.array((0.0, 1.0, 0.0))
    ax = np.cross(d, y)
    s, cs = np.linalg.norm(ax), float(d @ y)
    ax = ax / s
    K = np.array(((0, -ax[2], ax[1]), (ax[2], 0, -ax[0]), (-ax[1], ax[0], 0)))
    R = np.eye(3) + s * K + (1 - cs) * (K @ K)                  # (Rodrigues: the smallest turn taking d onto +Y)
    p = np.array(pivot)
    return R, R @ (c - p) + p + np.array(BAR_SHIFT.get("%s_%s" % (shape, side), (0.0, 0.0, 0.0)))


def dump_shapes(out):
    """Inside art/blender/GeneratedBodies_02_V2_Jointed.blend (the fists there are untouched)."""
    import bpy
    from mathutils import Matrix, Vector
    rig = bpy.data.objects["SkinnyRig"]
    rig.data.pose_position = "REST"
    bpy.context.view_layer.update()
    d = {}
    for sd in ("Left", "Right"):
        hb, lb = rig.data.bones[sd + "Hand"], rig.data.bones[sd + "LowerArm"]
        fa, fb = rig.matrix_world @ lb.head_local, rig.matrix_world @ lb.tail_local
        fax = (fb - fa).normalized()
        fist = bpy.data.objects["Skinny_Fist" + sd]
        fw = [fist.matrix_world @ v.co for v in fist.data.vertices]
        ft = [(q - fa).dot(fax) for q in fw]
        t0, span = min(ft), max(ft) - min(ft)
        band = [q - fa - fax * (q - fa).dot(fax) for q, t in zip(fw, ft) if t < t0 + 0.25 * span]
        off = Vector([(min(q[i] for q in band) + max(q[i] for q in band)) / 2 for i in range(3)])
        off -= fax * off.dot(fax)                       # (build_muscle_pieces_01: the fist moved onto the forearm line)
        for shape in SHAPES:
            o = bpy.data.objects["Skinny_" + (sd + "Hand" if shape == "Open" else shape + sd)]
            me = o.data
            mw = o.matrix_world
            co = np.array([(mw @ v.co - off)[:] for v in me.vertices])
            nrm = np.zeros((len(me.vertices), 3))
            for li, lp in enumerate(me.loops):
                nrm[lp.vertex_index] = me.corner_normals[li].vector[:]
            nrm = nrm @ np.array(mw.to_3x3()).T
            nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
            me.calc_loop_triangles()
            key = "Shape_%s_%s" % (shape, sd)
            d[key + "_P"], d[key + "_N"] = co, nrm
            d[key + "_T"] = np.array([t.vertices[:] for t in me.loop_triangles], dtype=np.int32)
            turn = grip_turn(shape, sd, (rig.matrix_world @ hb.head_local)[:])
            if turn is not None:                            # (the measured tunnel, straightened: TUNNELS)
                R, hole = turn
                piv = np.array((rig.matrix_world @ hb.head_local)[:])
                co = (co - piv) @ R.T + piv
                nrm = nrm @ R.T
                d[key + "_P"], d[key + "_N"] = co, nrm
                d[key + "_H"] = hole
            elif shape in HOLES:
                lo = Vector([min(v.co[i] for v in me.vertices) for i in range(3)])
                hi = Vector([max(v.co[i] for v in me.vertices) for i in range(3)])
                hx, hy, hz = HOLES[shape]
                sgn = 1 if sd == "Left" else -1             # (StationPoseAnimator mirrors x for the right hand)
                local = (lo + hi) / 2 + Vector((-sgn * hx, hz, hy)) * SKINNY_HAND
                d[key + "_H"] = np.array((mw @ local - off)[:])
    np.savez(out, **d)
    print("[MorphExport] shapes dumped", out)


def rbx(a):
    a = np.atleast_2d(a)
    return np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)


def pack(src, out):
    """MBD2 (little endian, Roblox axes (x, y, z) = (-bx, bz, by), studs):
    "MBD2", u16 parts, u8 joints, per joint: u8 name length, name, f32 x3 (world); f32 x3 root node
    per part: u8 name length, name, u8 kind, u32 points, u32 triangles, f32 x3 origin (centre of key 0's bounds),
              triangles x3 u16 (key 0's triangulation), per key (27 / 5 / 3 in KEYS order):
              points x3 i16 (position - origin, 1/2000 stud), points x3 i8 (normal x 127)
    then (if <src>/shapes.npz exists, 2026-12-06) the hand shapes, kind 3: name "Shape_<Shape>_<Side>", u32 points,
    u32 triangles, f32 x3 centre relative to the arms-0 fist's centre, f32 x3 bar point relative to the shape's centre
    (0 if none), triangles, ONE key of points + normals (k = 1; the game scales by k = 1 + 0.62 x arms)"""
    cache = {}

    def load(k):
        if k not in cache:
            cache[k] = np.load("%s/g%s_%s_%s.npz" % (src, *k))
        return cache[k]
    base = load(("0", "0", "0"))
    buf = bytearray(b"MBD2")
    buf += struct.pack("<H", len(PARTS))
    jn = [k for k in base.files if k.startswith("J_") and k != "J__RootNode"]
    buf += struct.pack("<B", len(jn))
    for k in jn:
        nm = k[2:].encode()
        buf += struct.pack("<B", len(nm)) + nm + struct.pack("<3f", *rbx(base[k])[0])
    buf += struct.pack("<3f", *rbx(base["J__RootNode"])[0])
    worst = 0.0
    for n in PARTS:
        kind = KIND[n]
        side_cap = n[:-8] if n.endswith("LowerArm") else None       # (ELBOW CAP: the forearms' tops)

        def part_PN(dd):
            if side_cap is None:
                return dd[n + "_P"], dd[n + "_N"]
            return elbow_cap(dd[n + "_P"], dd[n + "_N"], dd["J_%sElbow" % side_cap], dd["J_%sWrist" % side_cap],
                             base[n + "_T"])
        P0 = rbx(part_PN(base)[0])
        T = base[n + "_T"]
        org = (P0.min(0) + P0.max(0)) / 2
        nv, nt = len(P0), len(T)
        assert nv < 65536
        nb = n.encode()
        buf += struct.pack("<B", len(nb)) + nb + struct.pack("<BII", kind, nv, nt) + struct.pack("<3f", *org)
        buf += T.astype("<u2").tobytes()
        for k in KEYS[kind]:
            d = load(k)
            assert d[n + "_P"].shape == base[n + "_P"].shape, (n, k)
            Pk, Nk = part_PN(d)
            P = rbx(Pk) - org
            q = np.round(P * Q)
            assert np.abs(q).max() < 32767, n
            worst = max(worst, float(np.abs(q / Q - P).max()))
            buf += q.astype("<i2").tobytes()
            buf += np.clip(np.round(rbx(Nk) * 127), -127, 127).astype("i1").tobytes()
    import os
    shapes_file = os.path.join(src, "shapes.npz")
    n_shapes = 0
    # (2026-12-06) the grips fitted to the bar on every body (build_muscle_grips_01.py): kind 4, FOUR keys (arms 0/1 x
    # class 59/120, the game blends them by arms and class), each key with its own bar point
    grips_file = os.path.join(src, "grips.npz")
    gr = np.load(grips_file) if os.path.exists(grips_file) else None
    if os.path.exists(shapes_file):
        sh = np.load(shapes_file)
        for sd in ("Left", "Right"):
            hand_org = None
            P0h = rbx(base[sd + "Hand_P"])
            hand_org = (P0h.min(0) + P0h.max(0)) / 2
            for shape in SHAPES:
                key = "Shape_%s_%s" % (shape, sd)
                if gr is not None and (key + "_T") in gr.files:
                    T = gr[key + "_T"]
                    Ps = [rbx(gr[key + "_P%d" % i]) for i in range(4)]
                    org = (Ps[0].min(0) + Ps[0].max(0)) / 2
                    nb = key.encode()
                    buf += struct.pack("<B", len(nb)) + nb + struct.pack("<BII", 4, len(Ps[0]), len(T))
                    buf += struct.pack("<3f", *(org - hand_org))
                    for i in range(4):
                        buf += struct.pack("<3f", *(rbx(gr[key + "_H%d" % i])[0] - org))
                    buf += T.astype("<u2").tobytes()
                    for i in range(4):
                        q = np.round((Ps[i] - org) * Q)
                        assert np.abs(q).max() < 32767
                        buf += q.astype("<i2").tobytes()
                        buf += np.clip(np.round(rbx(gr[key + "_N%d" % i]) * 127), -127, 127).astype("i1").tobytes()
                    n_shapes += 1
                    continue
                P = rbx(sh[key + "_P"])
                T = sh[key + "_T"]
                org = (P.min(0) + P.max(0)) / 2
                nb = key.encode()
                # kind 3: one key at k = 1; the origin is stored RELATIVE TO THE ARMS-0 FIST'S CENTRE (the game puts it at
                # the fist part's centre + k x this); then the bar point (relative to the shape's centre, zero if none)
                buf += struct.pack("<B", len(nb)) + nb + struct.pack("<BII", 3, len(P), len(T))
                buf += struct.pack("<3f", *(org - hand_org))
                hole = (rbx(sh[key + "_H"])[0] - org) if (key + "_H") in sh.files else np.zeros(3)
                buf += struct.pack("<3f", *hole)
                buf += T.astype("<u2").tobytes()
                q = np.round((P - org) * Q)
                assert np.abs(q).max() < 32767
                buf += q.astype("<i2").tobytes()
                buf += np.clip(np.round(rbx(sh[key + "_N"]) * 127), -127, 127).astype("i1").tobytes()
                n_shapes += 1
        struct.pack_into("<H", buf, 4, len(PARTS) + n_shapes)
    open(out, "wb").write(bytes(buf))
    print("[MorphExport] packed %d parts -> %s (%.2f MB, rounding %.4f studs)" % (len(PARTS), out, len(buf) / 1e6, worst))


def chunks(binfile, folder, size=180000):
    """The packed file as base64 text files of at most `size` characters (StringValues hold 200,000), for Rojo."""
    import base64
    import glob
    import os
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "c*.txt")):
        os.remove(old)
    b = base64.b64encode(open(binfile, "rb").read()).decode()
    for i in range(0, len(b), size):
        open(os.path.join(folder, "c%02d.txt" % (i // size)), "w").write(b[i:i + size])
    print("[MorphExport] %d characters in %d chunks -> %s" % (len(b), (len(b) + size - 1) // size, folder))


argv = sys.argv[sys.argv.index("--") + 1:]
if argv[0] == "dump":
    dump(argv[1])
elif argv[0] == "shapes":
    dump_shapes(argv[1])
elif argv[0] == "pack":
    pack(argv[1], argv[2])
elif argv[0] == "chunks":
    chunks(argv[1], argv[2])
