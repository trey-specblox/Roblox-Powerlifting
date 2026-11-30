# Gear v8: the SQUAT SUIT, DEADLIFT SUIT and BENCH SHIRT re-designed (user 2026-11-29, seeing the v5 suits: "Huge hole in
# the chest, boxy straps, you literally just have a normal shirt as the bench shirt ... USE CONTEXT OF WHAT A SINGLET IS
# TO MAKE THE SQUAT SUIT, SAME THING WITH THE BENCH SHIRT"), from the user's photos in References/Equipped Gear/ (read
# Equipped Gear.md) and the earlier decisions (memory worn-gear-style, suits-are-singlets-bench-shirt-not-tee).
#
# SUITS ("just way tighter singlets"): the APPROVED v7 singlet (build_cartoon_gear_07.py build_singlet7: the high round
# neck just under the tee's collar, wide straps with piping, high armholes, the crotch covered, every edge one smooth
# line), with what the photos add:
#   - two-tone like the reference suit (03): a centre panel (Body) from between the straps down, narrowing in a curve to
#     the crotch gusset; the straps, sides and legs in the side colour (Panel);
#   - contrasting double stitching (Stitch) beside the neck and armhole piping, both sides of the centre seam and above
#     the leg hems;
#   - legs to mid-thigh (the deadlift suit's a little shorter), ending in a thick hem band (Trim);
#   - heavier fabric; the canvas roughness is the game's (ShopConfig rough = true -> WornGearConfig.RoughVariant).
# BENCH SHIRT (worn UNDER the singlet, arms held forward by WornGearConfig.BenchShirtArmsAnimation): tight, heavy, a
# thick collar and cuffs (Trim), sleeves in their own key (Shoulder), the front (Body) and a dark back-and-sides panel
# (Panel) like the reference (20), double stitching along the collar, cuffs, hem and the panel seams, and a big CENTRAL
# logo across the chest on a dark label (the stiff chest panel in the photos carries the brand).
#
#   blender -b art/blender/CartoonBodies_05_Rigged.blend --python art/scripts/build_cartoon_gear_08.py
# Env: GEAR08_BUILDS (default Fit), GEAR08_OUT (default art/blender/CartoonGear_08_Proto.blend).
# The v7 file is loaded as a library (its own build loop does not run); the tee, singlet, sleeves are built as v7.
import math
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
OUT08 = os.environ.get("GEAR08_OUT") or os.path.join(ROOT, "art", "blender", "CartoonGear_08_Proto.blend")
BUILDS08 = tuple(b for b in os.environ.get("GEAR08_BUILDS", "Fit").split(",") if b)

os.environ["GEAR07_BUILDS"] = ""
_src7 = open(os.path.join(ROOT, "art", "scripts", "build_cartoon_gear_07.py")).read()
_src7 = _src7.replace("bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)", "pass")
exec(compile(_src7, "build_cartoon_gear_07.py", "exec"), globals())

ST_GAP = 0.018        # a stitch row starts this far from its seam or edge band ...
ST_W = 0.010          # ... is this wide ...
ST_PAIR = 0.016       # ... and its second row this far past the first (double stitching)


def stitch_rows(f, start):
    """Two stitch rows running along f's zero line, starting `start` in (f > 0 side): [(outer, inner), ...] fields."""
    rows = []
    for k in range(2):
        a = start + ST_GAP + k * (ST_W + ST_PAIR)
        rows.append((lambda v, dl, a=a: f(v, dl) - a, lambda v, dl, a=a: f(v, dl) - a - ST_W))
    return rows


# ---------------------------------------------------------------- the suits
HEM_W = 0.05          # the leg hem band
SUIT_LOGO_W, SUIT_LOGO_H = 0.62, 0.16   # the chest emblem (WornGearConfig.LogoBands: the suits' front band)
SUIT_LOGO_DROP = 0.30                   # its middle this far under the neck's front
SUIT_LEG = {"WornSquatSuit": 0.58, "WornDeadliftSuit": 0.40}   # share of the way from the crotch to the knee
SUIT_LEG_GAP = {"WornSquatSuit": 0.03, "WornDeadliftSuit": 0.08}   # the hem at least this far above the knee
# sleeves' top (the deadlift suit's bigger: on the short-thighed builds both hems hit this limit and came out the same)
GUSSET_HALF = 0.13    # the centre panel's half width at the crotch
CENTRE_POW = 0.65     # how the centre panel narrows from the chest to the crotch (< 1: quickly at the waist)

_start = _src7.index("def build_singlet7(")
_stop = _src7.index("\n# ----", _start)
_suit_src = _src7[_start:_stop].replace("def build_singlet7(", "def build_suit8(")
_suit_src = _suit_src.replace('build + "_WornSinglet07"', 'build + "_" + SUIT_NOW[0] + "08"')
_old_cut = '''    f_trim = lambda v, dl: min(f_neck(v, dl), f_arm(v, dl)) - PIPING
    refine_near(o, [f_trim], band=REFINE_BAND, rounds=1)
    cut_lines(o, [f_trim, f_panel, f_shorts], store=["trim_at", "panel_at", "shorts_at"])
    me = o.data
    at = {n: [me.attributes[n].data[i].value for i in range(len(me.vertices))] for n in ("trim_at", "panel_at", "shorts_at")}
    for n in at:
        me.attributes.remove(me.attributes[n])

    def key(c, w, verts):
        if mean("trim_at", verts) < 0:
            return "Trim"
        if mean("shorts_at", verts) > 0:
            return "Shorts"
        if mean("panel_at", verts) > 0:
            return "Red"
        return "Black"
'''
_new_cut = '''    edge = lambda v, dl: min(f_neck(v, dl), f_arm(v, dl))
    f_trim = lambda v, dl: edge(v, dl) - PIPING
    f_hem = lambda v, dl: f_leg(v, dl) - HEM_W
    f_mid = along_surface(suit_centre(s, body, H))
    f_hip = along_surface(suit_hip_seam(s, body, H))
    crotch_z = H["m"]["crotch"]
    # each seam one clean line (SEAM_LINE wide, Stitch: a shade off the dark panels) with its welt: the centre panel's
    # seam and each hip seam
    half = SEAM_LINE / 2
    names8 = ["trim_at", "hem_at", "mid_at", "mid_a", "mid_b", "hip_a", "hip_b"]
    fields8 = [f_trim, f_hem, f_mid, lambda v, dl: f_mid(v, dl) - half, lambda v, dl: f_mid(v, dl) + half,
               lambda v, dl: f_hip(v, dl) - half, lambda v, dl: f_hip(v, dl) + half]
    refine_near(o, [f_trim, f_hem], band=REFINE_BAND, rounds=1)
    refine_near(o, [f_mid, f_hip], band=REFINE_BAND, rounds=2)
    cut_lines(o, fields8, store=names8)
    me = o.data
    at = {n: [me.attributes[n].data[i].value for i in range(len(me.vertices))] for n in names8}
    for n in at:
        me.attributes.remove(me.attributes[n])

    def key(c, w, verts):
        m = {n: mean(n, verts) for n in names8}
        if m["trim_at"] < 0 or m["hem_at"] < 0:
            return "Trim"
        if m["mid_a"] < 0 < m["mid_b"] and crotch_z - 0.05 < c.z < s["pit"] + 0.05:
            return "Stitch"
        if m["hip_a"] < 0 < m["hip_b"]:
            return "Stitch"
        return "Body" if m["mid_at"] > 0 else "Panel"
'''
assert _old_cut in _suit_src, "build_singlet7 changed: update build_cartoon_gear_08.py"
_suit_src = _suit_src.replace(_old_cut, _new_cut)
_suit_src = _suit_src.replace('log(build, "Singlet",', 'log(build, SUIT_NOW[0],')
SUIT_NOW = ["WornSquatSuit"]
exec(compile(_suit_src, "build_cartoon_gear_08.py:build_suit8", "exec"), globals())


def suit_centre(s, body, H):
    """> 0 inside the centre panel: between the straps' inner edges down to the armpits, then narrowing in a curve to
    the gusset's width at the crotch, and that width on under the crotch (front and back alike)."""
    xi = STRAP_IN if STRAP_IN > 0 else V["HEAD_HALF"] + 0.06
    pit, crotch = s["pit"], H["m"]["crotch"]

    def w(z):
        if z >= pit:
            return xi
        t = min(1.0, max(0.0, (z - crotch) / max(1e-6, pit - crotch)))
        return GUSSET_HALF + (xi - GUSSET_HALF) * t ** CENTRE_POW
    return lambda c: w(c.z) - abs(c.x)


def suit_hip_seam(s, body, H):
    """0 on each leg's hip seam (the reference suits' curved seam): from the crotch's side up and out over the front of the
    hip to the side, and the same behind round the glute; signed height off that line where it applies, 1 elsewhere."""
    crotch, hj = H["m"]["crotch"], L["HJ"]
    x0, z0 = GUSSET_HALF + 0.02, crotch + 0.02          # starts beside the gusset ...
    x1, z1 = 0.95, hj + 0.30                            # ... and rises to the side of the hip

    def f(c):
        ax = abs(c.x)
        if ax < x0 - 0.02 or c.z > z1 + 0.15 or c.z < z0 - 0.25:
            return 1.0
        t = min(1.0, max(0.0, (ax - x0) / (x1 - x0)))
        z_line = z0 + (z1 - z0) * (1 - (1 - t) ** 1.6)   # steep off the crotch, flattening toward the side
        return c.z - z_line
    return f


SEAM_LINE = 0.016     # a seam's line (Stitch colour) this wide
SEAM_H = 0.013        # a seam's welt: this proud ...
SEAM_W = 0.016        # ... and about this wide
SEAM_GROOVE = 0.45    # with a groove beside it this share as deep


def welt(d):
    """A raised seam's profile across it (d = distance from the seam's line): a rounded welt with a shallow groove each side."""
    return SEAM_H * (math.exp(-(d / SEAM_W) ** 2) - SEAM_GROOVE * math.exp(-((abs(d) - 2.2 * SEAM_W) / SEAM_W) ** 2))


def suit_seams(s, body, H):
    """The suit's construction in the cloth's own colour (the photos: seams and creases where it holds the lifter, not
    contrasting thread): a welt along the centre panel's seam front and back, and along each hip seam; a few soft
    creases fanning from the crotch over the front of the hips (where a squat suit pulls hardest)."""
    centre, hip = suit_centre(s, body, H), suit_hip_seam(s, body, H)
    crotch, pit = H["m"]["crotch"], s["pit"]

    def f(c):
        out = 0.0
        if crotch - 0.05 < c.z < pit + 0.05:
            out += welt(centre(c))
        h = hip(c)
        if abs(h) < 0.08:
            out += welt(h)
        # creases from the crotch over the front of each hip
        if c.y < 0 and crotch - 0.02 < c.z < crotch + 0.42 and abs(c.x) > GUSSET_HALF + 0.03:
            r = math.hypot(abs(c.x) - GUSSET_HALF, c.z - crotch)
            fade = smooth01(0.08, 0.16, r) * (1 - smooth01(0.34, 0.44, r))
            ang = math.atan2(c.z - crotch, abs(c.x) - GUSSET_HALF)
            out += -fade * CREASE_A * 1.1 * max(0.0, math.cos(ang * 7.0)) ** 4
        return out
    return f


def make_suit(worn, skin, P, N, fill, H, coll, b, body):
    SUIT_NOW[0] = worn
    old = (LEG_LENGTH, LEG_GAP)
    globals()["LEG_LENGTH"], globals()["LEG_GAP"] = SUIT_LEG[worn], SUIT_LEG_GAP[worn]
    try:
        suit, s = build_suit8(skin, P, N, fill, H, coll, b, body)
    finally:
        globals()["LEG_LENGTH"], globals()["LEG_GAP"] = old
    log(b, worn, "points pushed for the seams, creases and hems:", relief8(suit, suit_seams(s, body, H)))
    thicken_stacked(suit, FABRIC * 1.5, edge_key=lambda c, k: "Trim")
    log(b, worn, "folds in the thick shell smoothed out (before, left): %d, %d" % unfold7(suit, thresh=-0.2))
    log(b, worn, tris(suit), "triangles")
    sp = split_thin(suit, coll, b + "_" + worn, worn)
    target = sp.get("Body") or next(iter(sp.values()))
    z_logo = L["SH"] - NECK_FRONT - SUIT_LOGO_DROP
    front = V["front_patch"](body, coll, target, b + "_" + worn + "08Patch", z_logo, SUIT_LOGO_W, SUIT_LOGO_H, "White")
    back = V["front_patch"](body, coll, target, b + "_" + worn + "08BackText", L["SH"] - 0.95, 0.62, 0.15, "White",
                            side="back")
    join_into(front, [back])
    copy_weights_nearest(front, target)
    sp["Patch"] = front
    materials(sp, worn)
    return to_parts(sp, lambda k: worn + "_" + k, body, coll)


FINE_N = "_fineNormal"


def split_thin(o, coll, prefix, label):
    """split_keys with the garment thinned first: nearly flat runs of small faces dissolved (the game then triangulates
    the larger faces). The WHOLE garment is thinned before it is cut into its colour pieces, each colour a material for
    the dissolve's delimit, so faces merge only within their own colour and a point on a colour seam is kept or dropped
    for both pieces at once: the pieces still meet exactly. (2026-11-30: thinned piece by piece, a seam's nearly
    straight points were dropped from one piece and kept in the other, hairline cracks along every colour seam that
    showed the skin through: the user's "tears and gaps" in the bench shirt; the suits and knee wraps had them too.)
    The shading keeps the fine garment's smooth normals."""
    import bmesh as _b
    me = o.data
    names = sorted(set(o["keys"]))
    kid = {k: i for i, k in enumerate(names)}
    keys = list(o["keys"])
    fine = me.attributes.get(FINE_N) or me.attributes.new(FINE_N, "FLOAT_VECTOR", "POINT")
    for i, v in enumerate(me.vertices):
        fine.data[i].vector = v.normal
    bm = _b.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    for f in bm.faces:
        f.material_index = kid[keys[f.index]]
    before = sum(len(f.verts) - 2 for f in bm.faces)
    _b.ops.dissolve_limit(bm, angle_limit=math.radians(THIN_ANGLE), use_dissolve_boundaries=False,
                          verts=bm.verts[:], edges=bm.edges[:], delimit={"MATERIAL"})
    _b.ops.triangulate(bm, faces=bm.faces[:], quad_method="BEAUTY", ngon_method="BEAUTY")
    after = len(bm.faces)
    bm.to_mesh(me)
    bm.free()
    # (a stray repeated face or two in the knee wraps made the glTF exporter warn "not valid": dropped here, before
    # the keys are read back, so they stay in step with the faces)
    me.validate()
    o["keys"] = [names[p.material_index] for p in me.polygons]
    for p in me.polygons:
        p.material_index = 0
    log("", label, "triangles thinned: %d -> %d" % (before, after))
    sp = V["split_keys"](o, coll, prefix)
    for piece in sp.values():
        pm = piece.data
        src, dst = pm.attributes.get(FINE_N), pm.attributes.get("gearNormal")
        if src is not None and dst is not None:
            for i in range(len(pm.vertices)):
                dst.data[i].vector = src.data[i].vector
        if src is not None:
            pm.attributes.remove(src)
    return sp


THIN_ANGLE = 6.0


# The rough, hard canvas (user 2026-11-29: "the texture still looks too smooth like a normal shirt ... same for the squat
# suit"): besides the game's canvas (WornGearConfig.RoughVariant), the shape itself: raised stitch rows and hem rolls,
# compression creases where the stiff fabric bunches, and a little lumpiness all over. Pushed out along the layer's own
# lines before it is thickened, so the inside stays where it was.
RAISE = {"Stitch": 0.0045, "Trim": 0.006}
COVER_IN = 0.006       # under a layer worn over it, the bench shirt sits this much further in (eased in over a few
                       # rings of points): with the arms held forward it bent through the singlet at the front of the shoulder
CREASE_A = 0.009       # crease depth
LUMP_A = 0.0022        # all-over lumpiness ...
LUMP_F = 7.0           # ... at about 1/7 stud


def relief8(o, crease, keys=True, covered=None):
    """Pushes o's points out along its lines: crease(c) -> distance (creases), RAISE by face key (stitches, hems) and a
    little noise. covered[i] (a layer worn over this one lies over point i): only pushed IN there (pushed out, the bench
    shirt came through the singlet at the front of the shoulders with the arms held forward). Returns how many moved."""
    from mathutils import noise
    me = o.data
    line = me.attributes.get("line")
    lift = [0.0] * len(me.vertices)
    if keys and "keys" in o:
        ks = list(o["keys"])
        for p in me.polygons:
            r = RAISE.get(ks[p.index], 0.0)
            for i in p.vertices:
                lift[i] = max(lift[i], r)
    sink = None
    if covered is not None:
        nb = [[] for _ in me.vertices]
        for e in me.edges:
            a_, b_ = e.vertices
            nb[a_].append(b_)
            nb[b_].append(a_)
        sink = [1.0 if covered[i] else 0.0 for i in range(len(me.vertices))]
        for _ in range(4):
            sink = [0.5 * sink[i] + 0.5 * (sum(sink[j] for j in nb[i]) / len(nb[i]) if nb[i] else sink[i])
                    for i in range(len(sink))]
    moved = 0
    for v in me.vertices:
        c = v.co.copy()
        d = Vector(line.data[v.index].vector) if line is not None else Vector(v.normal)
        if d.length < 1e-6:
            continue
        amount = lift[v.index] + crease(c) + LUMP_A * noise.noise(c * LUMP_F)
        if sink is not None and sink[v.index] > 0:
            k = sink[v.index]
            amount = (1 - k) * amount + k * min(0.0, amount) - COVER_IN * k
        if abs(amount) > 1e-6:
            v.co = c + d.normalized() * amount
            moved += 1
    me.update()
    return moved


def smooth01(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a))) if b != a else 0.0
    return t * t * (3 - 2 * t)


def suit_creases(H):
    """Compression creases on the suit: rolled bands round the waist and hips (front and back), wavering a little, and
    diagonal folds at the top of each leg running out from the crotch."""
    hj, crotch = L["HJ"], H["m"]["crotch"]
    z0, z1 = hj - 0.08, hj + 0.50

    def f(c):
        out = 0.0
        band = smooth01(z0, z0 + 0.1, c.z) * (1 - smooth01(z1 - 0.12, z1, c.z))
        if band > 0:
            ph = (c.z + 0.025 * math.sin(6.0 * c.x)) / 0.105
            out += band * CREASE_A * (abs(math.sin(math.pi * ph)) ** 2.5 - 0.45)
        leg = smooth01(crotch - 0.30, crotch - 0.18, c.z) * (1 - smooth01(crotch - 0.02, crotch + 0.06, c.z))
        if leg > 0 and abs(c.x) > 0.12:
            ph = (c.z - crotch + 0.55 * (abs(c.x) - 0.12)) / 0.09
            out += leg * CREASE_A * 0.8 * (abs(math.sin(math.pi * ph)) ** 2.5 - 0.45)
        return out
    return f


def bench_creases(H, body):
    """Tension creases on the bench shirt: diagonals across the chest from each armpit up toward the collar (the stiff
    high-pressure chest), and rings round each sleeve near the armpit where it grips."""
    pit = H["m"]["armpit"]
    lx = body.joints["LeftUpperArm"].x
    arms = {}
    for side in ("Left", "Right"):
        sh_, el_ = body.joints[side + "UpperArm"], body.joints[side + "LowerArm"]
        arms[side] = (Vector(sh_), (el_ - sh_).normalized(), (el_ - sh_).length)

    def f(c):
        out = 0.0
        side = "Left" if (c.x > 0) == (lx > 0) else "Right"
        sh_, ax_, ln_ = arms[side]
        along = (c - sh_).dot(ax_)
        radial = ((c - sh_) - ax_ * along).length
        if 0.05 < along < ln_ * 0.55 and radial < 0.45:
            ring = smooth01(0.05, 0.12, along) * (1 - smooth01(ln_ * 0.35, ln_ * 0.55, along))
            out += ring * CREASE_A * 0.9 * (abs(math.sin(math.pi * along / 0.075)) ** 2.5 - 0.45)
        chest = smooth01(pit - 0.40, pit - 0.25, c.z) * (1 - smooth01(pit + 0.25, pit + 0.40, c.z))
        if chest > 0 and c.y < 0 and abs(c.x) > 0.10:
            ph = (c.z - 0.75 * abs(c.x)) / 0.12
            out += chest * smooth01(0.10, 0.25, abs(c.x)) * CREASE_A * (abs(math.sin(math.pi * ph)) ** 2.5 - 0.45)
        return out
    return f


def weights_from_under(dst, src, mask):
    """dst's points where mask[i] take src's weights (the nearest point of src's surface, its face's weights averaged):
    under the singlet the bench shirt bends exactly as the tee under it does (with the skin's own weights it followed the
    arm further at the front of the shoulder and came through the singlet on the bigger builds, arms held forward)."""
    from mathutils.bvhtree import BVHTree
    tree = BVHTree.FromPolygons([v.co for v in src.data.vertices], [tuple(p.vertices) for p in src.data.polygons])
    names = {g.index: g.name for g in src.vertex_groups}
    sw = [{names[g.group]: g.weight for g in v.groups} for v in src.data.vertices]
    groups = {g.name: g for g in dst.vertex_groups}
    done = 0
    for v in dst.data.vertices:
        if not mask[v.index] or v.co.z < 0:
            continue
        loc, _n, fi, _d = tree.find_nearest(v.co)
        if fi is None:
            continue
        face = src.data.polygons[fi].vertices
        acc = {}
        for j in face:
            for b_, x in sw[j].items():
                acc[b_] = acc.get(b_, 0.0) + x / len(face)
        tot = sum(acc.values()) or 1.0
        for g in dst.vertex_groups:
            if not g.name.startswith("_"):
                g.remove([v.index])
        for b_, x in acc.items():
            if b_.startswith("_"):
                continue
            g = groups.get(b_) or dst.vertex_groups.new(name=b_)
            groups[b_] = g
            g.add([v.index], x / tot, "REPLACE")
        done += 1
    return done


def join_into(first, others):
    bpy.ops.object.select_all(action="DESELECT")
    first.select_set(True)
    for o in others:
        o.select_set(True)
    bpy.context.view_layer.objects.active = first
    bpy.ops.object.join()
    return first


# ---------------------------------------------------------------- the bench shirt
BENCH_OVER = 0.0      # its outside where the tee's would be, pressed to the skin (-0.005 let the Fat chest through) (user 2026-11-29: "extremely
                      # tight, and has 0 gaps because it presses against the skin"). The game leaves the tee off under a
                      # bench shirt (LifterBodyService.dressOutfit): over the tee, the tee's stiffened cuffs came through.
BENCH_ELBOW_GAP = 0.07  # the sleeves end this far short of the elbow joint, along the upper arm (user 2026-11-29: the
                      # shirt "goes all the way to the top of where the elbows would start")
BENCH_THICK = FABRIC * 1.8
BENCH_ROOM = 0.02     # the most room the bench poses may add at rest (build loop: pose_relief)
CUFF_H = 0.09         # the cuffs' height up the arm
COLLAR_W = 0.07       # the thick collar band's width
YOKE_DROP = 0.34      # the chest panel's stitched lower seam: this far under the armpits in the middle ...
YOKE_RISE = 0.14      # ... curving up this much toward the sides
SHIRT_HEM_W = 0.05


def build_bench8(skin, P, N, fill, H, coll, build, body):
    t = tee_lines7(H, body)
    o = make_layer(skin, build + "_WornBenchShirt08", TEE_OUT + BENCH_OVER, coll, P, N, fill)
    log(build, "BenchShirt", "skin fold pushed out up to %.3f" % clear_of_skin(o, skin, (TEE_OUT + BENCH_OVER) * 0.8))
    arm_g = smoothed_arm_group(o)
    pit = H["m"]["armpit"]
    arm_ids = group_ids(skin, ("UpperArm", "LowerArm", "Hand"))
    ys = [v.co.y for v in skin.data.vertices if abs(v.co.z - pit) < 0.06 and abs(v.co.x) < 0.3
          and sum(g.weight for g in v.groups if g.group in arm_ids) < 0.5]
    y_mid = (max(ys) + min(ys)) / 2 + 0.04          # the front/back panel seam down the side (a little behind the middle)
    hem_f = lambda v, dl: max(v.co.z - t["hem"], _deform_weight(v, dl, arm_g) - 0.5)
    # the sleeve's end: square across the upper arm, BENCH_ELBOW_GAP short of the elbow (distance along the arm's bone
    # from the end, > 0 = kept); off the arm, far from any end
    lx = body.joints["LeftUpperArm"].x
    arms = {}
    for side in ("Left", "Right"):
        sh_, el_ = body.joints[side + "UpperArm"], body.joints[side + "LowerArm"]
        axis_ = (el_ - sh_)
        arms[side] = (Vector(sh_), axis_.normalized(), axis_.length - BENCH_ELBOW_GAP)

    def to_end(c):
        side = "Left" if (c.x > 0) == (lx > 0) else "Right"
        sh_, ax_, stop_ = arms[side]
        return stop_ - (c - sh_).dot(ax_)
    sleeve_f = lambda up: (lambda v, dl: max(to_end(v.co) - up, 0.5 - _deform_weight(v, dl, arm_g)))
    refine_near(o, [lambda v, dl: t["neck"](v.co) * 0.5, sleeve_f(0.0)])
    cut_lines(o, [hem_f, sleeve_f(0.0), lambda v, dl: t["neck"](v.co)], store=["hem_at", "sleeve_end_at", "neck_at"])
    me = o.data
    at = {n: [me.attributes[n].data[i].value for i in range(len(me.vertices))] for n in ("hem_at", "sleeve_end_at", "neck_at")}
    for n in at:
        me.attributes.remove(me.attributes[n])
    mean = lambda n, verts: sum(at[n][i] for i in verts) / len(verts)
    keep_faces(o, lambda c, w, verts: mean("hem_at", verts) > 0 and share(w, ("UpperLeg", "LowerLeg", "Foot")) < 0.5
               and mean("sleeve_end_at", verts) > 0 and mean("neck_at", verts) > 0, with_verts=True)
    log(build, "BenchShirt", "loose pieces dropped:", keep_largest(o))
    log(build, "BenchShirt", "pinholes filled:", fill_pinholes(o))
    # colours: the cuff, collar and hem bands, the back panel, and double stitching beside each
    f_neck_d = along_surface(t["neck"])
    f_cuff = lambda v, dl: to_end(v.co) if _deform_weight(v, dl, arm_g) > 0.5 else 1.0
    f_hemz = lambda v, dl: v.co.z - t["hem"]
    f_front = lambda v, dl: y_mid - v.co.y           # > 0 = the front panel
    f_back = lambda v, dl: v.co.y - y_mid
    f_yoke = lambda v, dl: v.co.z - (pit - YOKE_DROP + YOKE_RISE * min(1.0, (v.co.x / 0.6) ** 2))
    f_under = lambda v, dl: -f_yoke(v, dl)
    lines = {"cuff_at": lambda v, dl: f_cuff(v, dl) - CUFF_H, "collar_at": lambda v, dl: f_neck_d(v, dl) - COLLAR_W,
             "hemb_at": lambda v, dl: f_hemz(v, dl) - SHIRT_HEM_W, "front_at": f_front,
             "arm_at": lambda v, dl: _deform_weight(v, dl, arm_g) - 0.5}
    main = [lines[n] for n in lines]
    rows = stitch_rows(f_cuff, CUFF_H) + stitch_rows(f_neck_d, COLLAR_W) + stitch_rows(f_hemz, SHIRT_HEM_W) \
        + stitch_rows(f_front, 0.0) + stitch_rows(f_back, 0.0) + stitch_rows(f_under, 0.0)
    for i, (fo, fi) in enumerate(rows):
        lines["so%d" % i], lines["si%d" % i] = fo, fi
    names = list(lines)
    refine_near(o, main, band=REFINE_BAND, rounds=1)
    cut_lines(o, [lines[n] for n in names], store=names)
    me = o.data
    at = {n: [me.attributes[n].data[i].value for i in range(len(me.vertices))] for n in names}
    for n in names:
        me.attributes.remove(me.attributes[n])
    n_rows = len(rows)

    def key(c, w, verts):
        m = {n: mean(n, verts) for n in names}
        on_arm = m["arm_at"] > 0          # (by the cut line, not each face's own weights: those left teeth)
        if m["cuff_at"] < 0 or m["collar_at"] < 0 or m["hemb_at"] < 0:
            return "Trim"
        for i in range(n_rows):
            if 6 <= i and on_arm:                     # (the panel seams run down the torso, not the sleeves)
                continue
            if 10 <= i and m["front_at"] < 0:         # (the chest panel's seam is on the front only)
                continue
            if m["so%d" % i] > 0 and m["si%d" % i] < 0:
                return "Stitch"
        if on_arm:
            return "Shoulder"
        return "Body" if m["front_at"] > 0 else "Panel"
    face_keys(o, key, with_verts=True)
    log(build, "BenchShirt", "lone colour faces matched to their neighbours:", colour_islands7(o))
    log(build, "BenchShirt", "points smoothed along the edges and colour lines:", relax_seams(o, SEAM_ROUNDS))
    log(build, "BenchShirt", "repeated faces dropped:", dedupe_faces(o))
    log(build, "BenchShirt", "folded faces smoothed out (before, left): %d, %d" % unfold7(o))
    # (no stiff sleeve ends here: the tee's smoothed cuff weights made the bench shirt's sleeve stand off the arm in the
    # arms-forward hold, a gap at the armpit; the user: "extremely tight, and has 0 gaps because it presses against the skin")
    drop_group(o, IS_ARM)
    return o


BENCH_LABEL_LIFT = 0.020   # the chest label and logo off the shirt (the game leaves them off when a singlet or suit is
BENCH_LOGO_LIFT = 0.027    # worn over the shirt: WornGearFit.dressCartoon; laid closer, the singlet came through them)
                           # (2026-11-30: 0.014 / 0.022 let a few label edge points dip 0.008 under BigBuff's chest
                           # with the bar at the chest)


def chest_patch(coll, target, name, z, width, height, lift, uv=True, cols=18, rows=6):
    """front_patch (build_cartoon_gear_03.py) with ROWS: a grid laid on the front by rays straight in, so a tall label
    follows the chest's curve top to bottom as well as across (the two-row strip went flat between its top and bottom
    edges, and with the label laid close the chest came through its middle)."""
    from mathutils.bvhtree import BVHTree
    me = target.data
    tree = BVHTree.FromPolygons([v.co for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
    u0, u1 = V["LOGO_U"]
    v_top = 1 - V["LOGO_ROWS"]["White"] / 4.0
    verts, faces, uvs = [], [], []
    for c in range(cols + 1):
        t = c / cols
        x = -width / 2 + width * t
        for r in range(rows + 1):
            k = r / rows
            h = -height / 2 + height * k
            loc, nrm, _i, _d = tree.ray_cast(Vector((x, -5.0, z + h)), Vector((0, 1, 0)), 10.0)
            if loc is None:
                loc, nrm = Vector((x, -0.5, z + h)), Vector((0, -1, 0))
            if nrm.y > 0:
                nrm = -nrm
            verts.append(loc + nrm * lift)
            uvs.append((u0 + (u1 - u0) * t, v_top - 0.25 + 0.25 * k))
    for c in range(cols):
        for r in range(rows):
            a = c * (rows + 1) + r
            faces.append((a, a + rows + 1, a + rows + 2, a + 1))
    o = V["mesh_from"](name, coll, verts, faces, uvs if uv else None, smooth=True)
    V["outward"](o, lambda p: Vector((0, 0, p.z)))
    return o


BENCH_LOGO_DROP = 0.16     # the chest logo's middle this far under the armpits


def even_weights(o):
    """Every point of o gets the same weights: the average over its points (the patch moves as one piece, following the
    garment under it)."""
    me = o.data
    total = {}
    for v in me.vertices:
        for g in v.groups:
            total[g.group] = total.get(g.group, 0.0) + g.weight
    s_ = sum(total.values()) or 1.0
    idx = list(range(len(me.vertices)))
    for gi, w in total.items():
        o.vertex_groups[gi].add(idx, w / s_, "REPLACE")


BENCH_POSES = [("ArmsFwd", "BenchShirt_ArmsForward", 0.0)] + \
    [("Bench%.1f" % t, "Station_Bench", t) for t in (0.0, 0.6, 1.0, 1.4, 1.8, 2.0, 2.4, 2.8)] + \
    [("Setup%.2f" % t, "Setup_Bench", t) for t in (4.6, 5.0, 5.4, 6.9)] + \
    [("Rerack", "Rerack_Bench", None)]
# (the set-up's unrack, 5.6-6.8 s, is left out: there the upper arm twists 130-160 degrees about itself, an animation
# fault that crumples every garment at the shoulder; no room at rest can follow it)


def surface_weights(dst, src, limit=4):
    """Each point of dst gets the weights of src's surface exactly under it (interpolated across the nearest face, at
    most `limit` bones, as Roblox skins), so a label laid on a garment moves exactly as the garment under it and keeps
    its lift in every pose. (2026-11-30, user: "The shirt has these tears and gaps": with the label's points all moved
    alike (even_weights), the bench and setup poses bent the shirt's chest up through the label, hiding the logo.)"""
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    sme = src.data
    tree = BVHTree.FromPolygons([v.co for v in sme.vertices], [tuple(p.vertices) for p in sme.polygons])
    names = {g.index: g.name for g in src.vertex_groups if not g.name.startswith("_")}
    sw = [{names[g.group]: g.weight for g in v.groups if g.group in names} for v in sme.vertices]
    dst.vertex_groups.clear()
    groups = {}
    for v in dst.data.vertices:
        loc, _n, fi, _d = tree.find_nearest(v.co)
        face = list(sme.polygons[fi].vertices)
        k = poly_3d_calc([sme.vertices[j].co for j in face], loc)
        acc = {}
        for j, f in zip(face, k):
            for bn, x in sw[j].items():
                acc[bn] = acc.get(bn, 0.0) + x * f
        top = sorted(acc.items(), key=lambda kv: -kv[1])[:limit]
        s_ = sum(x for _, x in top) or 1.0
        for bn, x in top:
            if x / s_ > 1e-4:
                g = groups.get(bn) or dst.vertex_groups.new(name=bn)
                groups[bn] = g
                g.add([v.index], x / s_, "REPLACE")


def torso_only(o):
    """Every point of o follows the upper torso alone (a rigid patch on the chest)."""
    keep = o.vertex_groups.get("UpperTorso")
    for g in list(o.vertex_groups):
        if g is not keep:
            o.vertex_groups.remove(g)
    if keep is None:
        keep = o.vertex_groups.new(name="UpperTorso")
    keep.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")


def finish_bench(o, coll, b, body, H, covered=None):
    log(b, "BenchShirt", "points pushed for the rough canvas (creases, stitching, hems):",
        relief8(o, bench_creases(H, body), covered=covered))
    thicken_stacked(o, BENCH_THICK, edge_key=lambda c, k: "Trim")
    log(b, "BenchShirt", tris(o), "triangles")
    # the chest label and logo cast onto the WHOLE shirt (cast onto the Body piece alone, a ray that met a stitch row
    # missed it, and that end of the label sank into the chest: BigBuff)
    # Each label point moves exactly as the shirt under it (surface_weights). (Tried before: the nearest face's
    # average weights bent the label into a wave; the upper torso alone, or every point moved alike by the average,
    # let the shirt's chest come up through the label in the bench and setup poses: the logo half hidden, user
    # 2026-11-30.)
    z_logo = H["m"]["armpit"] - BENCH_LOGO_DROP
    label = chest_patch(coll, o, b + "_BenchLabel", z_logo, 0.90, 0.28, BENCH_LABEL_LIFT, uv=False)
    logo = chest_patch(coll, o, b + "_BenchLogo", z_logo, 0.80, 0.20, BENCH_LOGO_LIFT)
    for patch in (label, logo):
        surface_weights(patch, o)
    sp = split_thin(o, coll, b + "_WornBenchShirt", "BenchShirt")
    sp["Label"], sp["Patch"] = label, logo
    materials(sp, "WornBenchShirt")
    return to_parts(sp, lambda k: "WornBenchShirt_" + k, body, coll)


# ---------------------------------------------------------------- the knee wraps
# From the photos (References/Equipped Gear 07-10): a thick, wide strap wound round the knee in overlapping turns from
# the top of the shin to the bottom of the thigh, no skin between turns, bulky, each turn's lower edge standing proud
# over the turn below, bold stripes running along the strap. Built like the v7 knee sleeves (a layer of the skin, same
# weights, so it bends with the knee), then each point pushed out by where it is along its turn: a sawtooth along one
# continuous helix, so every turn's lower edge steps out over the one below. (Replaces the v5 rings, which showed skin
# between thin coils, and the v5 tab the user called "random squares".)
WRAP_OUT = 0.050      # the wrap's innermost layer off the skin
WRAP_STEP = 0.045     # how far each turn's lower edge stands out over the turn below
WRAP_THICK = 0.024
WRAP_SNAP = 0.05      # points this close below a turn's edge count as on it
WRAP_TURN_H = 0.15    # each turn's height (the strap's width)
WRAP_BELOW = 0.24     # the wrap reaches this far below the knee joint ...
WRAP_ABOVE = 0.30     # ... and this far above it (the photos: top of the shin to the bottom of the thigh)
WRAP_STRIPES = ((0.42, 0.66),)   # one bold stripe along each turn (share of the turn from its lower edge)
WRAP_EDGE = 0.13      # the accent band along each turn's lower edge


def build_knee_wraps8(skin, P, N, fill, H, coll, build, body):
    o = make_layer(skin, build + "_KneeWrap08", WRAP_OUT, coll, P, N, fill)
    leg_g = group_ids(o, ("UpperLeg", "LowerLeg", "Foot"))
    knee_z = body.joints["LeftLowerLeg"].z
    z_lo, z_hi = knee_z - WRAP_BELOW, knee_z + WRAP_ABOVE
    axes = {}
    for side in ("Left", "Right"):
        k = body.joints[side + "LowerLeg"]
        axes[side] = (k.x, k.y)
    lx = axes["Left"][0]

    def turn_u(c):
        side = "Left" if (c.x > 0) == (lx > 0) else "Right"
        ax, ay = axes[side]
        dx, dy = c.x - ax, c.y - ay
        # (the angle's seam, +-pi, on the leg's inner side, between the legs where it is not seen)
        th = math.atan2(dy, dx * (1.0 if ax > 0 else -1.0))
        return (c.z - z_lo) / WRAP_TURN_H + th / (2 * math.pi)
    n_turns = int((z_hi - z_lo) / WRAP_TURN_H) + 2
    f_lo = lambda v, dl: v.co.z - z_lo
    f_hi = lambda v, dl: z_hi - v.co.z
    f_leg = lambda v, dl: _deform_weight(v, dl, leg_g) - 0.5
    # (repeating fields, one per line ACROSS all turns: u jumps by exactly one turn at the angle's seam, so a field per
    # turn, u - k, was cut along the seam too and crumpled the inner side of the leg; sin(2 pi u) is the same on both
    # sides of the seam. Its extra zero half a turn along is just one more edge.)
    per = WRAP_TURN_H / (2 * math.pi)
    turn_lines = [lambda v, dl: math.sin(2 * math.pi * turn_u(v.co)) * per]
    refine_near(o, [f_lo, f_hi] + turn_lines, band=REFINE_BAND, rounds=1)
    cut_lines(o, [f_lo, f_hi, f_leg], store=["lo_at", "hi_at", "leg_at"])
    me = o.data
    at = {n: [me.attributes[n].data[i].value for i in range(len(me.vertices))] for n in ("lo_at", "hi_at", "leg_at")}
    mean = lambda n, verts: sum(at[n][i] for i in verts) / len(verts)
    keep_faces(o, lambda c, w, verts: mean("lo_at", verts) > 0 and mean("hi_at", verts) > 0
               and mean("leg_at", verts) > 0, with_verts=True)
    for n in at:
        o.data.attributes.remove(o.data.attributes[n])
    # the turn lines and the stripes, then the colours by where each face's middle is along its turn
    band_lines = [lambda v, dl, a=a: math.sin(2 * math.pi * (turn_u(v.co) - a)) * per
                  for a in (WRAP_EDGE,) + tuple(x for st in WRAP_STRIPES for x in st)]
    cut_lines(o, turn_lines + band_lines)

    def frac(c):
        u = turn_u(c)
        return u - math.floor(u)

    def key(c, w, verts):
        f = frac(c)
        if f < WRAP_EDGE:
            return "Accent"
        if any(a <= f < b for a, b in WRAP_STRIPES):
            return "Stripes"
        return "Body"
    face_keys(o, key, with_verts=True)
    # each turn's lower edge stands out over the one below (along the layer's own lines, as the other layers)
    line = o.data.attributes.get("line")
    for v in o.data.vertices:
        u = turn_u(v.co)
        f = u - math.floor(u)
        if f > 1.0 - WRAP_SNAP:
            # (a point just short of a turn's edge is ON it: the sin field puts the cut a hair off the true line, and
            # half those points were left unpushed, a lumpy turn)
            f = 0.0
        d = Vector(line.data[v.index].vector) if line is not None else Vector(v.normal)
        if d.length > 1e-6:
            # out most at the lower edge, easing in toward the top (a rounded turn, not a flat ramp)
            v.co += d.normalized() * WRAP_STEP * (1.0 - f) ** 1.5
    log(build, "KneeWraps", "points smoothed along the ends:", relax_seams(o, 8))
    dedupe_faces(o)
    thicken_stacked(o, WRAP_THICK, edge_key=lambda c, k: "Accent")
    log(build, "KneeWraps", tris(o), "triangles")
    pieces = split_thin(o, coll, build + "_WornKneeWrap", "KneeWraps")
    materials(pieces, "WornKneeWrap")
    return pieces


# ---------------------------------------------------------------- main: v7's loop up to the singlet, then v8's pieces
RESULT8 = {}
for b in BUILDS08:
    for _n, _v in _BASE.items():
        _o = os.environ.get("GEAR07_%s__%s" % (_n, b))
        globals()[_n] = float(_o) if _o else PER_BUILD.get(b, {}).get(_n, _v)
    body = F["Body"](b)
    H = W["heights"](body)
    skin = joined_skin7(b, coll)
    SKIN_JOINTS[0] = {k: tuple(v) for k, v in body.joints.items()}
    P, N, fill = layer_lines(skin)
    if BACK_SPAN > 0:
        fill, raised = back_span_fill7(skin, P, N, fill, H["m"]["armpit"])
    made = {}
    tee = build_tee(skin, P, N, fill, H, coll, b, body)
    drop_group(tee, IS_ARM)
    dedupe_faces(tee)
    relax_seams(tee, SEAM_ROUNDS)
    stiff_edges7(tee)
    if SLIVER > 0:
        unfold7(tee)
    sleeves = build_knee_sleeves7(skin, P, N, fill, H, coll, b, body)
    SLEEVES_NOW[0] = sleeve_tree_from(sleeves)
    made["WornKneeSleeve"] = leg_parts(sleeves, lambda k: "WornKneeSleeve_" + k, body, coll)
    if os.environ.get("GEAR08_WRAPS", "1") == "1":
        wraps = build_knee_wraps8(skin, P, N, fill, H, coll, b, body)
        made["WornKneeWrap"] = leg_parts(wraps, lambda k: "WornKneeWrap_" + k, body, coll)

    singlet, s = build_singlet7(skin, P, N, fill, H, coll, b, body)
    bench = build_bench8(skin, P, N, fill, H, coll, b, body)
    bench_cover = covered_by7(bench, singlet)
    log(b, "BenchShirt", "points under the singlet held by the torso:", hold_straps7(bench, s["pit"], only=bench_cover))
    # A little room at rest only where the bench hold, press and reach need it (the front of the armpit, where the
    # Fat chest came through in the hold; user 2026-11-30 "tears and gaps"), at most BENCH_ROOM. (Tried with the
    # set-up's unrack and 0.05: it loosened the shirt at rest and pushed it through a singlet worn over it. Weight
    # smoothing round the shoulders did nothing and was dropped.)
    _cap = float(os.environ.get("GEAR08_BENCH_RELIEF", str(BENCH_ROOM)))
    if _cap:
        drop_group(bench, ARM_CUT)
        log(b, "BenchShirt", "room for the bench poses, largest move: %.3f" % F["pose_relief"](
            bench, body, poses=[("Rest", None, None)] + BENCH_POSES, margin=0.003, cap=_cap, rounds=2))
    hold_straps7(tee, s["pit"], only=covered_by7(tee, singlet))
    thicken_stacked(tee, FABRIC)
    pieces = V["split_keys"](tee, coll, b + "_Tee")
    materials(pieces, "Tee")
    made["Tee"] = to_parts(pieces, lambda k: k, body, coll)

    thicken_stacked(singlet, FABRIC, edge_key=lambda c, k: "Shorts" if k == "Shorts" else "Trim")
    unfold7(singlet, thresh=-0.2)
    sp = V["split_keys"](singlet, coll, b + "_WornSinglet")
    target = sp.get("Black") or next(iter(sp.values()))
    z_logo = L["SH"] - NECK_FRONT - 0.22
    front = V["front_patch"](body, coll, target, b + "_Singlet07Patch", z_logo, 0.46, 0.12, "Red")
    back = V["front_patch"](body, coll, target, b + "_Singlet07BackText", L["SH"] - 0.95, 0.62, 0.15, "Red", side="back")
    join_into(front, [back])
    copy_weights_nearest(front, target)
    sp["Patch"] = front
    materials(sp, "WornSinglet")
    made["WornSinglet"] = to_parts(sp, lambda k: "WornSinglet_" + k, body, coll)

    # (no sinking under the singlet now the tee is left off: the singlet clears the shirt by ~0.03; sunk, the Fat
    # build's chest came through with the arms held forward)
    made["WornBenchShirt"] = finish_bench(bench, coll, b, body, H)
    for worn in ("WornSquatSuit", "WornDeadliftSuit"):
        made[worn] = make_suit(worn, skin, P, N, fill, H, coll, b, body)

    bpy.data.objects.remove(skin, do_unlink=True)
    RESULT8[b] = made
    log(b, "TRIANGLES", {k: sum(tris(p) for p in v) for k, v in made.items()})

keep = {p.name for made in RESULT8.values() for v in made.values() for p in v}
for o in list(coll.objects):
    if o.name not in keep:
        bpy.data.objects.remove(o, do_unlink=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT08)
log("saved", OUT08, len(keep), "pieces")
