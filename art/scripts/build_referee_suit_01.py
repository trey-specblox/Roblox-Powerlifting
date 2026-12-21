# THE REFEREES IN SUITS (user 2026-12-19, GAME_DESIGN 35.6: "all NPCs ... muscle bodies instead of the old ones, and real
# clothes for their job (referees need suits, etc.)"). FIRST VERSION, for the user's eye: nothing uploaded, nothing in the
# game.
#
# The body is the GAME's own live muscle body (83 kg, levels 0.2: an ordinary man with a small belly), taken out of Studio
# as it is built there (MuscleBody.templatesFor), not reshaped in any way. The clothes are garments, never skin copies:
# the "garment tube" method of build_coach_garments_04.py (CHARACTER_ART_DIRECTION.md 13.2), whose tools are used from
# there: a navy blazer with notched lapels, buttons, pocket flaps and a red CENTRAL patch, a white shirt with a collar and
# cuffs, a red tie, grey trousers, black shoes: what a real powerlifting referee wears.
#
#   blender -b --gpu-backend opengl --python art/scripts/build_referee_suit_01.py
# Reads art/blender/Referee_body_83kg.obj.txt (the body); writes REF_OUT (default art/blender/Referee_01.blend).
import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SRC = os.path.join(ROOT, "art", "blender", "Referee_body_83kg.obj.txt")
OUT = os.environ.get("REF_OUT", os.path.join(ROOT, "art", "blender", "Referee_01.blend"))
ONLY = [c for c in os.environ.get("REF_ONLY", "").split(",") if c]
NAME = "Referee"

# the garment tools (everything of build_coach_garments_04.py up to its per-coach part)
code = open(os.path.join(ROOT, "art", "scripts", "build_coach_garments_04.py"), encoding="utf-8").read()
code = code.split("# ------------------------------------------------------------------------------------------------- per coach")[0]
# (a wider gap between a sleeve and the blazer's side below the armpit: at the coaches' 0.03 they still touched, and a web of
# cloth stretched between them when the arm moved. Only on the inner side of the arm's own line, shoulder 0.974 to wrist
# 1.557: all round, it left a seam on the outside of the upper arm)
gap = "slab = smax(smax(np.abs(Sd - B) - 0.03, Sd - 0.16, 0.01), smax(B - 0.16, P[:, 2] - (z_sep), 0.02), 0.01)"
assert code.count(gap) == 1
code = code.replace(gap, """slab = smax(smax(np.abs(Sd - B) - 0.09, Sd - 0.24, 0.01), smax(B - 0.24, P[:, 2] - (z_sep), 0.02), 0.01)
                slab = smax(slab, np.abs(P[:, 0]) - (0.974 + (4.794 - P[:, 2]) * 0.313), 0.02)""")
G = {"__name__": "garments"}
exec(compile(code, "garments04", "exec"), G)
# (REF_COARSE=1.8: a quick build to judge the shape by, about a quarter of the time; REF_SKIP=Blazer,Trousers leaves out
# pieces whose shape is settled)
COARSE = float(os.environ.get("REF_COARSE", "1"))
SKIP = [c for c in os.environ.get("REF_SKIP", "").split(",") if c]
fine_piece = G["piece"]


def quick_piece(coach, item, part, fn, lo, hi, rgb, sources, budget=1500, voxel=0.012, **kw):
    if item in SKIP:
        return None
    return fine_piece(coach, item, part, fn, lo, hi, rgb, sources, budget, voxel * COARSE, **kw)


G["piece"] = quick_piece
piece, top, shorts, shoe, torso_tube = G["piece"], G["top"], G["shorts"], G["shoe"], G["torso_tube"]
shell, smax, zband, log, bone, share = G["shell"], G["smax"], G["zband"], G["log"], G["bone"], G["share"]
smin, ellipsoid, THICK = G["smin"], G["ellipsoid"], G["THICK"]

NAVY, NAVY2, WHITE, RED = (36, 48, 88), (46, 60, 106), (240, 240, 238), (178, 26, 34)
GREY, BLACK, GOLD, SKIN = (104, 108, 118), (20, 20, 23), (198, 160, 74), (214, 160, 122)

# the joints (studs from the floor, the lifter's left at +X), from the live body's own rest places
SK = {"N": 5.096, "SH": 4.794, "W": 3.058, "HJ": 2.548, "K": 1.298, "A": 0.279, "E": 3.866, "WR": 2.930}
X = {"SH": 0.974, "E": 1.288, "WR": 1.557, "HJ": 0.605, "K": 0.605}


def body():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    coll = bpy.data.collections.new(NAME)
    bpy.context.scene.collection.children.link(coll)
    arm = bpy.data.armatures.new(NAME + "Rig")
    rig = bpy.data.objects.new(NAME + "Rig", arm)
    coll.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")

    def add(name, a, b, parent=None):
        e = arm.edit_bones.new(name)
        e.head, e.tail = a, b
        if parent:
            e.parent = arm.edit_bones[parent]
    add("LowerTorso", (0, 0, SK["HJ"]), (0, 0, SK["W"]))
    add("UpperTorso", (0, 0, SK["W"]), (0, 0, SK["N"]), "LowerTorso")
    for side, s in (("Left", 1), ("Right", -1)):
        add(side + "UpperArm", (s * X["SH"], 0, SK["SH"]), (s * X["E"], 0, SK["E"]), "UpperTorso")
        add(side + "LowerArm", (s * X["E"], 0, SK["E"]), (s * X["WR"], 0, SK["WR"]), side + "UpperArm")
        add(side + "Hand", (s * X["WR"], 0, SK["WR"]), (s * 1.64, 0, 2.45), side + "LowerArm")
        add(side + "UpperLeg", (s * X["HJ"], 0, SK["HJ"]), (s * X["K"], 0, SK["K"]), "LowerTorso")
        add(side + "LowerLeg", (s * X["K"], 0, SK["K"]), (s * X["K"], 0, SK["A"]), side + "UpperLeg")
        add(side + "Foot", (s * X["K"], 0, SK["A"]), (s * X["K"], -0.5, 0.1), side + "LowerLeg")
    bpy.ops.object.mode_set(mode="OBJECT")
    skin = G["mat"]("G_Skin", SKIN)
    parts, cur = {}, None
    for line in open(SRC, encoding="utf-8"):
        a = line.split()
        if not a:
            continue
        if a[0] == "o":
            cur = parts.setdefault(a[1], ([], []))
        elif a[0] == "v":
            x, y, z = map(float, a[1:4])
            cur[0].append((-x, z, y))                        # (Roblox -> Blender: (x, y, z) -> (-x, z, y))
        elif a[0] == "f":
            cur[1].append(tuple(int(i) - 1 for i in a[1:4]))
    for n in list(parts):
        if n.startswith("Left"):
            v, f = parts[n]
            parts["Right" + n[4:]] = ([(-x, y, z) for x, y, z in v], [(c, b, a_) for a_, b, c in f])
    for n, (v, f) in parts.items():
        me = bpy.data.meshes.new(n)
        me.from_pydata(v, [], f)
        me.update()
        o = bpy.data.objects.new("%s_%s" % (NAME, n), me)
        coll.objects.link(o)
        o.parent = rig
        o.vertex_groups.new(name=n).add(range(len(v)), 1.0, "REPLACE")
        o.modifiers.new("Armature", "ARMATURE").object = rig
        me.materials.append(skin)
        for p in me.polygons:
            p.use_smooth = True
    # the head: a stand-in the size and place of the game's (a round 1.2 block, grown 1.108 with the class)
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.60 * 1.108, depth=1.2 * 1.108, location=(0, 0, SK["N"] + 0.60 * 1.108 - 0.03))
    h = bpy.context.object
    h.name = NAME + "_StandInHead"
    b = h.modifiers.new("Bevel", "BEVEL")
    b.width, b.segments = 0.16, 5
    h.data.materials.append(skin)
    for p in h.data.polygons:
        p.use_smooth = True
    for c in list(h.users_collection):
        c.objects.unlink(h)
    coll.objects.link(h)
    h.vertex_groups.new(name="UpperTorso").add(range(len(h.data.vertices)), 1.0, "REPLACE")
    h.modifiers.new("Armature", "ARMATURE").object = rig
    h.parent = rig
    rig["skeleton"] = SK
    log("body:", {n: len(f) for n, (v, f) in parts.items()})


def poly(P, pts, axis=(0, 2)):
    """Signed distance to a closed outline in the front view (x, z): - inside."""
    a, b = P[:, axis[0]].astype(np.float64), P[:, axis[1]].astype(np.float64)
    n, best, inside = len(pts), np.full(len(P), 1e9), np.zeros(len(P), bool)
    for i in range(n):
        (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % n]
        ex, ey = x1 - x0, y1 - y0
        t = np.clip(((a - x0) * ex + (b - y0) * ey) / max(ex * ex + ey * ey, 1e-9), 0, 1)
        best = np.minimum(best, np.hypot(a - x0 - t * ex, b - y0 - t * ey))
        cross = (y0 > b) != (y1 > b)
        with np.errstate(divide="ignore", invalid="ignore"):
            xi = (x1 - x0) * (b - y0) / (y1 - y0) + x0
        inside ^= cross & (a < xi)
    return np.where(inside, -best, best).astype(np.float32)


def mirror_poly(P, pts):
    """The same outline on both sides (x >= 0 given)."""
    Q = P.copy()
    Q[:, 0] = np.abs(Q[:, 0])
    return poly(Q, pts)


def referee():
    sk = SK
    N, SH, W, HJ, K, A, E, WR = (sk[k] for k in ("N", "SH", "W", "HJ", "K", "A", "E", "WR"))
    want = lambda n: not ONLY or n in ONLY
    front = lambda P: P[:, 1]                                  # (kept in front: y < 0)
    hem = HJ + 0.10                                            # the blazer covers the seat's top half
    zV = W + 0.62                                              # where the blazer closes (its top button)
    vw = 0.40                                                  # half the opening's width at the neck

    # THE OPENING IS A V, not the coaches' round neck: the round hole for the neck, and in front a V down to zV
    round_hole = G["neck_hole"]

    def v_hole(P, N_, nw, fr, bk, size=None, ease=0.07, climb=True):
        d = round_hole(P, N_, nw, 0.05, bk, size=size, ease=ease, climb=climb)
        half = vw * np.clip((P[:, 2] - zV) / (N_ - 0.05 - zV), 0.0, 1.25)
        slope = math.cos(math.atan(vw / (N_ - zV)))
        v = smax((np.abs(P[:, 0]) - half) * slope, zV - P[:, 2], 0.02)
        v = np.where(P[:, 1] < 0.05, v, 1.0)
        return np.minimum(d, v)
    G["neck_hole"] = v_hole
    te = (WR + 0.06 - E) / (WR - E)
    jacket, T, S = top(NAME, sk, "Blazer", NAVY, hem, 0.12, (0.05, 0.05, 0.03),
                       sleeves=dict(segs=[("UpperArm", 0.12, 1.04, None, 0.10), ("LowerArm", -0.04, 1.0, None, 0.09)],
                                    t_end={"UpperArm": 1.04, "LowerArm": te}, slope=0.02, separate=True),
                       hang_z=SH - 0.45, slope=0.0, drape=0.95, sides=0.55, close=0.85, budget=5600, smooth=4.5, blur=0.07)
    G["neck_hole"] = round_hole
    if jacket is not None:
        even_out(jacket, SH - 0.42 * (SH - E) - 0.12)
    J = lambda P: T.outer(P, cut=False)                        # the blazer's outside, as if it had no opening

    # THE SHIRT, only where it shows: in the V, a little under the blazer's edges
    shirt = torso_tube(NAME, W - 0.2, N + 0.5, parts=("UpperTorso", "LowerTorso"))
    shirt.shape(0.05, close=0.30, hang_from=(SH - 0.45 - (W - 0.2)) / shirt.L, slope=0.0, drape=0.9, sides=0.2, smooth=3.0)
    top_z = N - 0.02
    v_out = [(0.0, zV - 0.30), (0.10, zV - 0.30), (vw + 0.16, N - 0.05), (vw + 0.16, N + 0.12), (0.0, N + 0.12)]
    Sh = lambda P: smax(shirt.sdf(P), J(P) + THICK + 0.012, 0.01)     # (never through the blazer)
    piece(NAME, "Shirt", "UpperTorso",
          lambda P: shell(smax(smax(smax(Sh(P), mirror_poly(P, v_out), 0.01), front(P) + 0.02, 0.01), P[:, 2] - top_z, 0.01), Sh(P) + 0.05),
          (-0.8, -1.4, zV - 0.4), (0.8, 0.2, N + 0.2), WHITE, [["UpperTorso"]], 1500, 0.010)

    # THE COLLAR: a band round the neck, and its two folded points in front
    C = torso_tube(NAME, N - 0.45, N + 0.35, parts=("UpperTorso",), avoid=())
    C.shape(0.0, close=0.12, smooth=2.5)
    nx, nf, nb = G["neck_size"](NAME, N)
    log("neck half width %.2f front %.2f back %.2f" % (nx, nf, nb))

    def ring(P, grow):
        rx, ry = nx + 0.05 + grow, np.where(P[:, 1] < 0, nf, nb) + 0.05 + grow
        return (np.sqrt((P[:, 0] / rx) ** 2 + (P[:, 1] / ry) ** 2) - 1.0) * np.minimum(rx, ry)
    lean = lambda P: N + 0.02 + 0.05 * np.clip(P[:, 1] / 0.6, -1, 1)          # (higher at the back)
    piece(NAME, "CollarBand", "UpperTorso",
          lambda P: shell(smax(ring(P, 0.06), np.maximum(lean(P) - 0.16 - P[:, 2], P[:, 2] - lean(P) - 0.10), 0.012), ring(P, 0.0)),
          (-1.0, -1.0, N - 0.3), (1.0, 1.0, N + 0.3), WHITE, [["UpperTorso"]], 900, 0.008)
    point = [(0.015, N - 0.015), (0.16, N + 0.075), (0.36, N + 0.03), (0.30, N - 0.27)]
    over = lambda P: np.minimum(shirt.sdf(P), ring(P, 0.05))
    piece(NAME, "CollarPoints", "UpperTorso",
          lambda P: smax(smax(over(P) - 0.075, -(over(P) - 0.010), 0.01), smax(mirror_poly(P, point), front(P) + 0.05, 0.01), 0.012),
          (-0.6, -1.4, N - 0.5), (0.6, 0.1, N + 0.25), WHITE, [["UpperTorso"]], 700, 0.007)

    # THE TIE: a knot under the collar's points, the blade down into the blazer
    knot = [(-0.085, N - 0.02), (0.085, N - 0.02), (0.055, N - 0.20), (-0.055, N - 0.20)]
    blade = [(-0.052, N - 0.18), (0.052, N - 0.18), (0.135, zV + 0.10), (0.11, zV - 0.22), (-0.11, zV - 0.22), (-0.135, zV + 0.10)]
    on_shirt = lambda P, a, b: smax(shirt.sdf(P) - b, a - shirt.sdf(P), 0.008)

    def tie(P):
        k = smax(on_shirt(P, 0.0, 0.10), poly(P, knot), 0.03)
        b = smax(on_shirt(P, 0.0, 0.045 + 0.02 * np.clip(1.0 - np.abs(P[:, 0]) / 0.12, 0, 1)), poly(P, blade), 0.012)
        d = smin(k, b, 0.015)
        d = smax(d, J(P) + THICK + 0.004, 0.006)                              # (under the blazer where it closes)
        return smax(d, front(P) + 0.05, 0.01)
    piece(NAME, "Tie", "UpperTorso", tie, (-0.4, -1.5, zV - 0.35), (0.4, 0.0, N + 0.1), RED, [["UpperTorso"]], 900, 0.007)

    # THE LAPELS: folded back along the V, with the notch under the collar piece
    k = vw / (N - 0.05 - zV)
    edge = lambda z: k * (z - zV)
    zn = SH - 0.10                                                            # the notch
    lap = [(0.0, zV - 0.03), (edge(zn - 0.06), zn - 0.06), (edge(zn - 0.06) + 0.36, zn - 0.06 + 0.10), (0.30, zV + 0.46), (0.07, zV + 0.02)]
    col = [(edge(zn), zn - 0.02), (edge(N + 0.02), N + 0.03), (edge(N + 0.02) + 0.20, N + 0.10), (edge(zn) + 0.25, zn + 0.07)]
    on_jacket = lambda P, a, b: smax(J(P) - b, a - J(P), 0.006)
    for item, shape, rgb in (("Lapel", lap, NAVY2), ("LapelCollar", col, NAVY2)):
        piece(NAME, item, "UpperTorso",
              lambda P, shape=shape: smax(smax(on_jacket(P, -0.035, 0.042), mirror_poly(P, shape), 0.016), front(P) + 0.04, 0.01),
              (-0.9, -1.6, zV - 0.15), (0.9, 0.1, N + 0.3), rgb, [["UpperTorso"]], 1100, 0.007)

    # the front edge under the V, two buttons, two pocket flaps, the breast patch
    piece(NAME, "FrontEdge", "UpperTorso",
          lambda P: smax(smax(on_jacket(P, -0.02, 0.012), np.abs(P[:, 0] - 0.035) - 0.010, 0.004), smax(zband(P, hem + 0.01, zV - 0.02, 0.01), front(P), 0.01), 0.004),
          (-0.2, -1.6, hem - 0.1), (0.3, 0.0, zV + 0.1), BLACK, [["UpperTorso", "LowerTorso"]], 260, 0.006)

    def button(P, z):
        q = np.sqrt((P[:, 0] + 0.03) ** 2 + (P[:, 2] - z) ** 2) - 0.055
        return smax(on_jacket(P, -0.01, 0.035), smax(q, front(P), 0.01), 0.012)
    for i, z in enumerate((zV - 0.09, zV - 0.42)):
        piece(NAME, "Button%d" % (i + 1), "UpperTorso", lambda P, z=z: button(P, z), (-0.2, -1.6, z - 0.15), (0.15, 0.0, z + 0.15),
              GOLD, [["UpperTorso", "LowerTorso"]], 220, 0.005)
    flap = [(0.34, W + 0.02), (0.72, W + 0.05), (0.72, W - 0.09), (0.34, W - 0.12)]
    piece(NAME, "PocketFlaps", "LowerTorso",
          lambda P: smax(smax(on_jacket(P, -0.02, 0.030), mirror_poly(P, flap), 0.012), front(P) + 0.1, 0.01),
          (-0.95, -1.6, W - 0.25), (0.95, 0.0, W + 0.15), NAVY2, [["UpperTorso", "LowerTorso"]], 500, 0.007)
    patch = [(0.42, SH - 0.52), (0.72, SH - 0.52), (0.72, SH - 0.74), (0.57, SH - 0.83), (0.42, SH - 0.74)]
    piece(NAME, "Patch", "UpperTorso",
          lambda P: smax(smax(on_jacket(P, -0.02, 0.026), poly(P, patch), 0.010), front(P) + 0.1, 0.01),
          (0.3, -1.6, SH - 0.95), (0.85, 0.0, SH - 0.40), RED, [["UpperTorso"]], 260, 0.006)

    # THE SHIRT'S CUFFS, a finger's width out of the sleeves
    for side, tubes in S:
        low = tubes[1][0]

        def cuff(P, low=low):
            o = smax(low.sdf(P, -0.03), smax((te - 0.10 / low.blen - low.bt(P)) * low.blen, (low.bt(P) - te - 0.07 / low.blen) * low.blen, 0.008), 0.01)
            return shell(o, low.sdf(P, -0.075))
        h0, t1 = bone(NAME, side + "LowerArm")
        piece(NAME, "Cuff", side + "LowerArm", cuff, np.minimum(h0, t1) - 0.6, np.maximum(h0, t1) + 0.5, WHITE, [[side + "LowerArm"]], 500, 0.007)

    trousers(sk)
    for side in ("Left", "Right"):
        dress_shoe(side)


def even_out(o, z_pit):
    """The blazer's left half, mirrored onto the right: exactly even, and only the side whose sleeve came away cleanly from
    the blazer's side is used (on the other a few faces joined the two and stretched into splinters when the arm moved).
    Reports the faces that still join a sleeve to the side."""
    m = o.modifiers.new("Even", "MIRROR")
    m.use_axis = (True, False, False)
    m.use_bisect_axis = (True, False, False)
    m.use_bisect_flip_axis = (False, False, False)
    m.use_mirror_merge, m.merge_threshold = True, 0.004
    m.use_mirror_vertex_groups = True
    bpy.context.view_layer.objects.active = o
    while o.modifiers[0].name != "Even":
        bpy.ops.object.modifier_move_up(modifier="Even")
    bpy.ops.object.modifier_apply(modifier="Even")
    arm = {g.index for g in o.vertex_groups if "Arm" in g.name or "Hand" in g.name}
    side = {}
    for v in o.data.vertices:
        a = sum(g.weight for g in v.groups if g.group in arm)
        t = sum(g.weight for g in v.groups if g.group not in arm)
        side[v.index] = a > t
        if v.co.z < z_pit and a > 1e-4 and t > 1e-4:
            for g in [g.group for g in v.groups if (g.group in arm) != (a > t)]:
                o.vertex_groups[g].remove([v.index])
            total = sum(g.weight for g in v.groups) or 1.0
            for g in [(g.group, g.weight) for g in v.groups]:
                o.vertex_groups[g[0]].add([v.index], g[1] / total, "REPLACE")
    web = [f for f in o.data.polygons if len({side[i] for i in f.vertices}) > 1
           and all(o.data.vertices[i].co.z < z_pit for i in f.vertices)]
    log("the blazer evened out: %d triangles, %d faces joining a sleeve to the side" % (len(o.data.polygons), len(web)))


def trousers(sk):
    """Straight-cut trousers: each leg hangs from the thigh's widest place down to the shoe (never following the calf), and
    the seat runs into the legs in one soft shape."""
    HJ, W, A, K = sk["HJ"], sk["W"], sk["A"], sk["K"]
    waist, crotch, foot = W + 0.06, HJ - 0.30, A - 0.10
    seat = torso_tube(NAME, crotch - 0.3, waist + 0.3, parts=("LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=())
    seat.shape(0.05, hang_from=(waist - (crotch - 0.3)) / seat.L, slope=0.05, drape=0.8, sides=0.8, close=0.3, smooth=3.0)
    legs = []
    for side in ("Left", "Right"):
        tb = G["leg_tube"](NAME, side, HJ + 0.15, foot - 0.15, parts=[side + "UpperLeg", side + "LowerLeg"], inner_gap=0.02)
        tb.shape(0.055, hang_from=0.42 / tb.L, hang_dir=+1, slope=0.105, drape=1.0, sides=1.0, close=0.30, smooth=4.0)
        legs.append(tb)

    def leg(tb, P, off=0.0):
        d = smax(smax(tb.sdf(P, off), foot - P[:, 2], 0.012), P[:, 2] - (HJ + 0.12), 0.10)
        # the crease pressed down the middle of the front
        c = np.abs(np.angle(np.exp(1j * (tb.angle(P) - tb.angle_of((0, -1, 0)))))) * np.maximum(tb.coords(P)[1], 0.1)
        return d - 0.016 * np.exp(-(c / 0.035) ** 2) * np.clip((HJ - 0.2 - P[:, 2]) / 0.3, 0, 1)

    def outer(P, off=0.0):
        d = smax(smax(seat.sdf(P, off), crotch - P[:, 2], 0.20), P[:, 2] - waist, 0.01)
        both = np.minimum(leg(legs[0], P, off), leg(legs[1], P, off))
        return smin(d, both, 0.16)

    def fn(P):
        inside = None
        for tb in legs:
            e = smax(smax(tb.sdf(P, -THICK), (foot - 0.1) - P[:, 2], 0.01), P[:, 2] - (foot + 0.2), 0.02)
            inside = e if inside is None else np.minimum(inside, e)
        return shell(outer(P), inside)
    srcs = [["LowerTorso"], ["LeftUpperLeg", "LeftLowerLeg"], ["RightUpperLeg", "RightLowerLeg"]]
    mix = lambda P: share(seat.sdf(P) + np.maximum(0.0, HJ - 0.02 - P[:, 2]) * 3.0, legs[0].sdf(P), legs[1].sdf(P), k=0.06)
    o = G["piece"](NAME, "Trousers", "LowerTorso", fn, (-1.6, -1.3, foot - 0.1), (1.6, 1.3, waist + 0.1), GREY, srcs, 4200, 0.013,
                   mix=mix, smooth=4)
    if o:
        soft_knees(o, K)


def soft_knees(o, K):
    """Over the knee the cloth goes from the thigh's turn to the shin's over a hand's width, so the bent knee is round
    (each body part is one stiff piece: a sharp change folded the cloth into itself)."""
    for v in o.data.vertices:
        side = "Left" if v.co.x > 0 else "Right"
        up, low = o.vertex_groups.get(side + "UpperLeg"), o.vertex_groups.get(side + "LowerLeg")
        if up is None or low is None:
            continue
        w = {g.group: g.weight for g in v.groups}
        total = w.get(up.index, 0.0) + w.get(low.index, 0.0)
        if total < 1e-4:
            continue
        t = min(1.0, max(0.0, (K + 0.22 - v.co.z) / 0.44))
        t = t * t * (3 - 2 * t)
        up.add([v.index], total * (1 - t), "REPLACE")
        low.add([v.index], total * t, "REPLACE")


def dress_shoe(side):
    """A plain black lace-up: its own shape round the foot's length and width, with a sole and a heel."""
    foot = bpy.data.objects["%s_%sFoot" % (NAME, side)]
    P0 = np.array([v.co[:] for v in foot.data.vertices])
    lo, hi = P0.min(axis=0), P0.max(axis=0)
    cx, half = (lo[0] + hi[0]) / 2, (hi[0] - lo[0]) / 2 + 0.05
    y0, y1 = lo[1] - 0.10, hi[1] + 0.07                       # toe, heel
    L = y1 - y0

    def print_(P, grow=0.0):
        """The sole's outline from above: round heel, a waist, a round toe."""
        u = np.clip((P[:, 1] - y0) / L, 0, 1)
        w = half * (0.86 + 0.14 * np.cos((u - 0.30) * 2 * math.pi)) + grow
        r = np.where(u < 0.34, (0.34 - u) / 0.34, np.where(u > 0.74, (u - 0.74) / 0.26, 0.0))
        w = w * np.sqrt(np.clip(1.0 - r ** 2, 0.0, 1.0))
        end = np.maximum(y0 - grow - P[:, 1], P[:, 1] - y1 - grow)
        return smax(np.abs(P[:, 0] - cx) - w, end, 0.02)

    def top_of(P):
        u = np.clip((P[:, 1] - y0) / L, 0, 1)
        return 0.19 + 0.20 * np.clip((u - 0.22) / 0.38, 0, 1) ** 1.2 + 0.02 * np.sin(np.clip(u / 0.25, 0, 1) * math.pi)

    def upper(P):
        side_ = (np.abs(P[:, 0] - cx) / (half + 1e-6)) ** 2
        return smax(smax(print_(P, -0.01), P[:, 2] - top_of(P) + 0.10 * side_, 0.09), 0.05 - P[:, 2], 0.01)

    def sole(P):
        s = smax(print_(P, 0.025), zband(P, 0.035, 0.085, 0.008), 0.012)
        heel = smax(smax(print_(P, 0.02), (y1 - 0.34 * L) - P[:, 1], 0.012), zband(P, 0.0, 0.06, 0.008), 0.012)
        return np.minimum(s, heel)
    a, b = (cx - half - 0.15, y0 - 0.15, -0.05), (cx + half + 0.15, y1 + 0.15, 0.6)
    G["piece"](NAME, "ShoeUpper", side + "Foot", upper, a, b, BLACK, [[side + "Foot"]], 800, 0.009)
    G["piece"](NAME, "ShoeSole", side + "Foot", sole, a, b, (10, 10, 11), [[side + "Foot"]], 500, 0.008)


body()
referee()
# In the game the body under the cloth is hidden (only the head and hands show), so nothing can come through it.
for n in ("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftUpperLeg",
          "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot"):
    bpy.data.objects["%s_%s" % (NAME, n)].hide_render = True
for o in [o for o in bpy.data.objects if o.name.startswith("tmp_delt")]:
    bpy.data.objects.remove(o, do_unlink=True)
# The body and the head are only what the clothes were fitted on: they go in "Preview", which check_models.py and an upload
# leave out.
preview = bpy.data.collections.new("Preview")
bpy.context.scene.collection.children.link(preview)
for o in list(bpy.data.objects):
    if o.type == "MESH" and o.name.startswith(NAME + "_") and "__" not in o.name:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        preview.objects.link(o)
tris = sum(len(o.data.loop_triangles) for o in G["made"] if (o.data.calc_loop_triangles() or True))
log("clothes: %d pieces, %d triangles" % (len(G["made"]), tris))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
