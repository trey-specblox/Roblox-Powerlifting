# The coaches' clothes, shoes and equipment, VERSION 02: modelled for each coach on HIS OWN body from his turnaround
# sheet (full pass, 2026-11-30; user: "it looks like reused player clothing ... Every character needs clothing modeled
# specifically to match their turnaround sheet"). Replaces the pinned lifter clothes (build_coach_clothes_01.py) and the
# 01 extras for the 02 coaches.
#
# HOW: each piece is a layer over the coach's own skin (or over another piece), between two heights above it, inside
# a region with rounded edges, meshed from a distance field (clean outlines, believable thickness); tight athletic
# fabric hugs the muscles so they show through, looser pieces (shorts) stand off a little. Weights come from the skin
# under each piece (data transfer), so it bends with the body. Every piece at least 0.03 proud of what it covers.
#   Gym Owner:    fitted black crew-neck tee (mid-bicep sleeves), black shorts above the knee with a waistband and
#                 drawstring, black ankle socks, black trainers with a sole and red laces, the smartwatch
#   Squatavious:  tight yellow scoop-neck racerback tank, short black shorts with white piping and side notches, a
#                 white waistband and drawstring, a thick lever belt (red edges, white stitching, steel lever), knee
#                 sleeves, wrist wraps with red stripes, white high socks, black squat shoes with a strap
#   Benchamin:    red racerback tank with a deep scoop, black shorts to mid-thigh with a white waistband and drawstring,
#                 black elbow sleeves, wrist wraps with red stripes, a draped white towel, black trainers, white soles
#   Sumo:         blue cropped half-zip track jacket (stand-up collar, white cuffs, a white stripe down each sleeve, the
#                 zip), slim black track pants with white side stripes and a drawstring, white ribbed knee socks over
#                 them with two black stripes, black flat slippers, the stopwatch on its lanyard
#   blender -b art/blender/CoachBodies_03_Rigged.blend --python art/scripts/build_coach_garments_02.py
# Writes art/blender/CoachDressed_03.blend ("<Coach>_<Item>__<Part>").
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT = os.path.join(ROOT, "art", "blender", "CoachDressed_03.blend")
HL = {"__name__": "hands_lib", "CARTOON_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_hands_04.py")).read(), HL)
mesh_field, smin = HL["mesh_field"], HL["smin"]
BD2 = {"__name__": "bodies02_lib", "BODIES02_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_coach_bodies_02.py"), encoding="utf-8").read(), BD2)
ORDER = BD2["ORDER"]
ONLY = [c for c in os.environ.get("GARMENTS_ONLY", "").split(",") if c]

BLACK, WHITE, RED, DARK, STEEL = (24, 24, 27), (240, 240, 240), (205, 30, 36), (50, 50, 55), (175, 178, 184)
COL = {"Owner": (26, 26, 30), "Squatavious": (250, 206, 36), "Benchamin": (226, 46, 56), "Sumo": (40, 110, 230)}


def log(*a):
    print("[Garments02]", *a, flush=True)


def smax(a, b, k):
    return -smin(-a, -b, k)


def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = tuple(((c / 255.0) ** 2.2) for c in rgb) + (1.0,)
    return m


class Surface:
    """Signed distance to some pieces' rest surface (rig space, + outside), and which piece is nearest."""

    def __init__(self, names):
        verts, faces, owner = [], [], []
        self.objs = [bpy.data.objects[n] for n in names if n in bpy.data.objects]
        for k, o in enumerate(self.objs):
            base = len(verts)
            verts += [v.co.copy() for v in o.data.vertices]
            for p in o.data.polygons:
                faces.append(tuple(base + i for i in p.vertices))
                owner.append(k)
        self.owner = np.array(owner)
        self.tree = BVHTree.FromPolygons(verts, faces)
        self.label = None

    def __call__(self, P):
        out = np.empty(len(P), dtype=np.float32)
        lab = np.zeros(len(P), dtype=np.int32)
        f = self.tree.find_nearest
        for i in range(len(P)):
            p = Vector(P[i])
            loc, nrm, fi, d = f(p, 1.0)
            if loc is None:
                out[i] = 1.0
                continue
            out[i] = d if (p - loc).dot(nrm) >= 0 else -d
            lab[i] = self.owner[fi]
        self.label = lab
        return out


def bounds(surf, pad, zlo=None, zhi=None):
    """The box round a surface's pieces (rest), padded; optionally clipped in height."""
    pts = [v.co for o in surf.objs for v in o.data.vertices]
    lo = [min(p[i] for p in pts) - pad for i in range(3)]
    hi = [max(p[i] for p in pts) + pad for i in range(3)]
    if zlo is not None:
        lo[2] = max(lo[2], zlo)
    if zhi is not None:
        hi[2] = min(hi[2], zhi)
    return tuple(lo), tuple(hi)


def layer(surf, P, a, b):
    d = surf(P)
    return np.maximum(d - b, a - d)


def zband(P, z0, z1, k=0.02):
    return smax(z0 - P[:, 2], P[:, 2] - z1, k)


def around(P, cx):
    """Angle round the vertical through (+-cx, 0) on each side: 0 = straight out to the side."""
    return np.arctan2(P[:, 1], np.abs(P[:, 0]) - abs(cx))


def ellipsoid(P, c, r):
    q = (P - np.asarray(c, np.float32)) / np.asarray(r, np.float32)
    return (np.linalg.norm(q, axis=1) - 1.0) * float(min(r))


def clean(o, min_faces=40):
    bm = bmesh.new()
    bm.from_mesh(o.data)

    def islands():
        seen, out = set(), []
        for f in bm.faces:
            if f.index in seen:
                continue
            stack, isl = [f], []
            seen.add(f.index)
            while stack:
                g = stack.pop()
                isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index)
                            stack.append(h)
            out.append(isl)
        return out
    bm.faces.ensure_lookup_table()
    drop = [f for isl in islands() if len(isl) < min_faces for f in isl]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()
    for isl in islands():
        vol = 0.0
        for g in isl:
            vs = g.verts
            for i in range(1, len(vs) - 1):
                vol += vs[0].co.dot(vs[i].co.cross(vs[i + 1].co))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isl)
    bm.to_mesh(o.data)
    bm.free()


def transfer_weights(o, sources):
    tmp_me = bpy.data.meshes.new("tmp_w")
    bm = bmesh.new()
    groups = []
    for n in sources:
        for g in bpy.data.objects[n].vertex_groups:
            if g.name not in groups:
                groups.append(g.name)
    deform = bm.verts.layers.deform.verify()
    for n in sources:
        s = bpy.data.objects[n]
        names = {g.index: g.name for g in s.vertex_groups}
        vmap = {}
        for v in s.data.vertices:
            nv = bm.verts.new(v.co)
            for g in v.groups:
                nv[deform][groups.index(names[g.group])] = g.weight
            vmap[v.index] = nv
        for p in s.data.polygons:
            try:
                bm.faces.new([vmap[i] for i in p.vertices])
            except ValueError:
                pass
    bm.to_mesh(tmp_me)
    bm.free()
    tmp = bpy.data.objects.new("tmp_w", tmp_me)
    bpy.context.scene.collection.objects.link(tmp)
    for g in groups:
        tmp.vertex_groups.new(name=g)
        if g not in o.vertex_groups:
            o.vertex_groups.new(name=g)
    m = o.modifiers.new("W", "DATA_TRANSFER")
    m.object, m.use_vert_data, m.data_types_verts = tmp, True, {"VGROUP_WEIGHTS"}
    m.vert_mapping = "POLYINTERP_NEAREST"
    m.layers_vgroup_select_src, m.layers_vgroup_select_dst = "ALL", "NAME"
    bpy.context.view_layer.objects.active = o
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier="W")
    bpy.data.objects.remove(tmp, do_unlink=True)


made = []


def piece(coach, item, part, fn, lo, hi, rgb, weights_from, budget=1500, voxel=0.010):
    name = "%s_%s__%s" % (coach, item, part)
    HL["VOXEL"] = voxel
    me = mesh_field(name, fn, lo, hi)
    if not me.polygons:
        log("EMPTY", name)
        return None
    o = bpy.data.objects.new(name, me)
    rig = bpy.data.objects[coach + "Rig"]
    bpy.data.objects[weights_from[0]].users_collection[0].objects.link(o)
    o.parent, o.matrix_parent_inverse, o.matrix_basis = rig, Matrix.Identity(4), Matrix.Identity(4)
    HL["_apply"](o, "SMOOTH", factor=0.5, iterations=2)
    t = HL["triangles"](o)
    if t > budget:
        HL["_apply"](o, "DECIMATE", ratio=budget / t, use_symmetry=False)
    HL["_apply"](o, "SMOOTH", factor=0.3, iterations=1)
    clean(o)
    transfer_weights(o, weights_from)
    o.modifiers.new("Armature", "ARMATURE").object = rig
    o.data.materials.append(mat("G_%s_%s" % (coach, item), rgb))
    for p in o.data.polygons:
        p.use_smooth = True
    made.append(o)
    log(name, HL["triangles"](o), "triangles")
    return o


def skin(coach, *parts):
    return ["%s_%s" % (coach, p) for p in parts]


# ------------------------------------------------------------------------------------------------- shared pieces
def shoe(coach, side, sx, sk, upper_rgb, sole_rgb, top=0.16, low=False, thick=0.075, sole=0.10):
    foot = skin(coach, side + "Foot")
    s = Surface(foot)
    A = sk["A"]
    xs = [v.co.x for v in s.objs[0].data.vertices]
    ys = [v.co.y for v in s.objs[0].data.vertices]
    lo = (min(xs) - 0.2, min(ys) - 0.2, -0.05)
    lo = (min(xs) - 0.2 - thick, min(ys) - 0.2 - thick, -0.05)
    hi = (max(xs) + 0.2 + thick, max(ys) + 0.2 + thick, A + top + 0.2)
    up_top = A + (0.02 if low else top)
    piece(coach, "ShoeUpper", side + "Foot",
          lambda P: smax(layer(s, P, 0.0, thick), P[:, 2] - up_top, 0.03), lo, hi, upper_rgb, foot, 900, 0.008)
    piece(coach, "ShoeSole", side + "Foot",
          lambda P: smax(layer(s, P, -0.02, thick + sole - 0.06), zband(P, -0.02, sole - 0.025 if not low else 0.05, 0.015), 0.02),
          lo, hi, sole_rgb, foot, 500, 0.008)
    return s, (min(ys), max(ys)), lo, hi


def waistband(coach, sk, surf_parts, z, rgb, a=0.065, b=0.10, cords=True, cord_rgb=WHITE):
    s = Surface(skin(coach, *(list(surf_parts) + ["LeftUpperLeg", "RightUpperLeg"])))     # (the hips' flanks are leg parts)
    piece(coach, "Waistband", "LowerTorso", lambda P: smax(layer(s, P, a, b), zband(P, z - 0.09, z, 0.012), 0.012),
          (-1.4, -1.2, z - 0.4), (1.4, 1.2, z + 0.3), rgb, skin(coach, "LowerTorso"), 900)
    if cords:
        hit = s.tree.ray_cast(Vector((0, -5, z - 0.05)), Vector((0, 1, 0)), 10)[0]
        fy = (hit.y if hit else -0.6) - (b + 0.01)

        def cord(P):
            d = None
            for x0, x1 in ((-0.04, -0.06), (0.04, 0.07)):
                c = HL["round_cone"](P, HL["v3"](x0, fy, z - 0.05), HL["v3"](x1, fy - 0.02, z - 0.24), 0.016, 0.014)
                k = ellipsoid(P, (x1, fy - 0.02, z - 0.25), (0.026, 0.026, 0.03))
                c = smin(c, k, 0.01)
                d = c if d is None else np.minimum(d, c)
            return d
        piece(coach, "Drawstring", "LowerTorso", cord, (-0.3, fy - 0.2, z - 0.4), (0.3, fy + 0.2, z + 0.05), cord_rgb,
              skin(coach, "LowerTorso"), 300, 0.006)


def wraps(coach, sk, stripes=RED):
    WR = sk["WR"]
    for side, sx in (("Left", 1), ("Right", -1)):
        s = Surface(skin(coach, side + "LowerArm"))
        xs = [v.co.x for v in s.objs[0].data.vertices]
        lo, hi = (min(xs) - 0.2, -0.6, WR - 0.1), (max(xs) + 0.2, 0.6, WR + 0.5)

        def wrap(P, s=s):
            z = P[:, 2]
            spiral = 0.006 * np.sin(np.arctan2(P[:, 1], P[:, 0]) + z * 55.0)          # the wrapped turns
            return smax(layer(s, P, 0.02, 0.065) + spiral, zband(P, WR + 0.05, WR + 0.25, 0.012), 0.012)

        def stripe(P, s=s):
            bands = np.minimum(zband(P, WR + 0.11, WR + 0.135, 0.006), zband(P, WR + 0.17, WR + 0.195, 0.006))
            return smax(layer(s, P, 0.055, 0.078), bands, 0.006)
        piece(coach, "WristWrap", side + "LowerArm", wrap, lo, hi, BLACK, skin(coach, side + "LowerArm"), 700, 0.008)
        piece(coach, "WristWrapStripe", side + "LowerArm", stripe, lo, hi, stripes, skin(coach, side + "LowerArm"), 500, 0.007)


def shorts(coach, sk, a, b, waist_z, open_frac, rgb):
    HJ, K = sk["HJ"], sk["K"]
    s = Surface(skin(coach, "LowerTorso", "LeftUpperLeg", "RightUpperLeg"))
    open_z = K + open_frac * (HJ - K)
    lo, hi = bounds(s, 0.18, open_z - 0.2, waist_z + 0.2)
    crotch_z = HJ - 0.30
    inseam = lambda P: -smax(np.abs(P[:, 0]) - 0.035, P[:, 2] - crotch_z, 0.04)
    piece(coach, "Shorts", "LowerTorso",
          lambda P: smax(smax(layer(s, P, a, b), zband(P, open_z, waist_z, 0.02), 0.015), inseam(P), 0.015),
          lo, hi, rgb,
          skin(coach, "LowerTorso", "LeftUpperLeg", "RightUpperLeg"), 2200, 0.012)
    return s, open_z


def tee_like(coach, sk, item, rgb, sleeve_frac, hem_z, neck, armholes=None, racer=False, a=0.012, b=0.052,
             arm_parts=True, cuff_z=None):
    """A top over the torso (and the arms when sleeved): neck = (width, depth below the neck, front scoop).
    v03: the layer is measured from the torso, arms AND upper legs together (the rig's parts have open edges at the
    shoulders and the hips' flanks belong to the leg parts: measured alone they gave torn shoulders and a notched hem);
    which skin is nearer (torso/legs or arms) then decides body panel or sleeve, smoothly (no torn label edges)."""
    N, SH, E, W = sk["N"], sk["SH"], sk["E"], sk["W"]
    arms = ["LeftUpperArm", "RightUpperArm"] + (["LeftLowerArm", "RightLowerArm"] if cuff_z is not None else [])
    body = ["UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"]
    parts = ["UpperTorso", "LowerTorso"] + (arms if arm_parts or cuff_z is not None else [])
    s = Surface(skin(coach, *parts))
    s_all, s_body, s_arm = Surface(skin(coach, *(body + arms))), Surface(skin(coach, *body)), Surface(skin(coach, *arms))
    nw, nd, scoop = neck
    sleeve_z = E + sleeve_frac * (SH - E) if sleeve_frac is not None else None

    def fn(P):
        d = layer(s_all, P, a, b)
        nearer_arm = s_arm(P) - s_body(P)                 # < 0 where an arm's skin is the nearer one
        region = zband(P, hem_z, N + 0.3, 0.02)
        front = P[:, 1] < 0
        deep = np.where(front, nd + scoop, nd)
        neck_hole = ((P[:, 0] / nw) ** 2 + ((P[:, 2] - (N + 0.25)) / (deep + 0.25)) ** 2) - 1.0
        region = smax(region, -neck_hole * 0.2, 0.02)
        if armholes is not None:                          # a tank's armholes and straps
            ax, az, rx, rz = armholes
            hole = ((np.abs(P[:, 0]) - ax) / rx) ** 2 + ((P[:, 2] - az) / rz) ** 2 - 1.0
            region = smax(region, -hole * 0.2, 0.02)
            region = smax(region, np.abs(P[:, 0]) - (ax - rx * 0.1), 0.03)     # (straps never past the armhole)
            if racer:                                     # the back narrows to straps between the shoulder blades
                back = (P[:, 1] > 0.05) & (P[:, 2] > az - rz * 0.4)
                region = np.where(back & (np.abs(P[:, 0]) > 0.22 + 0.25 * np.clip((N - P[:, 2]) / (N - (az - rz * 0.4)), 0, 1)),
                                  np.maximum(region, 0.02), region)
        if armholes is None:
            panel = smax(smax(d, region, 0.012), -nearer_arm, 0.05)
        else:
            # a tank: big delts overlap the pecs, so an arm's skin is often the nearer one over the chest; take the
            # tank off only where an arm is clearly nearer AND out past the shoulder line
            ax, az, rx, rz = armholes
            arm_zone = np.maximum(nearer_arm + 0.08, (ax - rx * 0.6) - np.abs(P[:, 0]))
            shoulder_top = np.maximum(0.70 - np.abs(P[:, 0]), (SH - 0.05) - P[:, 2])   # (no flaps over the delts)
            panel = smax(smax(smax(d, region, 0.012), -arm_zone, 0.02), -shoulder_top, 0.03)
        if sleeve_z is None:
            return panel
        end = cuff_z if cuff_z is not None else sleeve_z
        sleeve = smax(smax(d, end - P[:, 2], 0.015), nearer_arm, 0.05)
        sleeve = smax(sleeve, -neck_hole * 0.2, 0.02)
        return smin(panel, sleeve, 0.04)
    low_z = min([hem_z] + [z for z in (cuff_z, sleeve_z) if z is not None])
    lo, hi = bounds(s_all, 0.14, low_z - 0.2, N + 0.45)
    return piece(coach, item, "UpperTorso", fn, lo, hi, rgb, skin(coach, *(parts + ["LeftUpperLeg", "RightUpperLeg"])), 3000, 0.014), s


# ------------------------------------------------------------------------------------------------- per coach
def owner(sk):
    N, W, HJ, K, A, WR = sk["N"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["WR"]
    tee_like("Owner", sk, "Tee", COL["Owner"], 0.40, HJ + 0.30, (0.40, 0.08, 0.06), b=0.060)
    waist_z = HJ + 0.42
    shorts("Owner", sk, 0.03, 0.075, waist_z, 0.42, COL["Owner"])
    waistband("Owner", sk, ["LowerTorso"], waist_z, (40, 40, 44), cord_rgb=(70, 70, 76))
    for side, sx in (("Left", 1), ("Right", -1)):
        s = Surface(skin("Owner", side + "LowerLeg"))
        piece("Owner", "Sock", side + "LowerLeg", lambda P, s=s: smax(layer(s, P, 0.0, 0.040), zband(P, A - 0.05, A + 0.70), 0.012),
              (sx * 0.5 - 0.6, -0.7, A - 0.2), (sx * 0.5 + 0.6, 0.7, A + 0.6), BLACK, skin("Owner", side + "LowerLeg"), 600, 0.008)
        sf, (ytoe, yheel), lo, hi = shoe("Owner", side, sx, sk, BLACK, (30, 30, 34), top=0.20, thick=0.15, sole=0.13)

        def laces(P, sf=sf, ytoe=ytoe, sx=sx):
            bars = None
            for k in range(4):
                b = np.abs(P[:, 1] - (ytoe + 0.20 + 0.07 * k)) - 0.02
                bars = b if bars is None else np.minimum(bars, b)
            region = smax(bars, np.abs(P[:, 0] - 0.5 * sx) - 0.12, 0.008)
            return smax(smax(layer(sf, P, 0.14, 0.175), region, 0.008), (A + 0.02) - P[:, 2], 0.01)
        piece("Owner", "Laces", side + "Foot", laces, lo, hi, RED, skin("Owner", side + "Foot"), 400, 0.006)
    s = Surface(skin("Owner", "LeftLowerArm"))
    ax = max(v.co.x for v in s.objs[0].data.vertices)
    lo, hi = (ax - 0.9, -0.6, WR - 0.1), (ax + 0.2, 0.6, WR + 0.4)
    piece("Owner", "WatchStrap", "LeftLowerArm", lambda P: smax(layer(s, P, 0.0, 0.04), zband(P, WR + 0.07, WR + 0.16, 0.012), 0.01),
          lo, hi, BLACK, skin("Owner", "LeftLowerArm"), 400, 0.007)
    piece("Owner", "WatchFace", "LeftLowerArm",
          lambda P: smax(smax(layer(s, P, 0.02, 0.08), zband(P, WR + 0.055, WR + 0.175, 0.012), 0.01), (ax - 0.12) - P[:, 0], 0.02),
          lo, hi, DARK, skin("Owner", "LeftLowerArm"), 250, 0.007)


def squatavious(sk):
    N, SH, W, HJ, K, A, E = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"]
    arm_x = BD2["SPECS"]["Squatavious"]()["arm_x"]
    tee_like("Squatavious", sk, "Tank", COL["Squatavious"], None, HJ + 0.10, (0.36, 0.10, 0.52),
             armholes=(arm_x, SH - 0.22, 0.64, 0.62), racer=True, a=0.010, b=0.040, arm_parts=False)
    waist_z = W - 0.12
    s, open_z = shorts("Squatavious", sk, 0.025, 0.070, waist_z, 0.60, BLACK)
    waistband("Squatavious", sk, ["LowerTorso"], waist_z, WHITE)
    piece("Squatavious", "ShortsPiping", "LowerTorso",
          lambda P: smax(layer(s, P, 0.07, 0.10), np.minimum(zband(P, open_z, open_z + 0.035, 0.008),
                                                           smax(np.abs(around(P, 0.5)) - 0.05, zband(P, open_z, open_z + 0.22, 0.01), 0.006)), 0.006),
          (-1.6, -1.4, open_z - 0.2), (1.6, 1.4, waist_z), WHITE, skin("Squatavious", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"), 900, 0.008)
    # the lever belt: thick black leather, red edges, white stitching, a steel lever at the front
    bs = Surface(skin("Squatavious", "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"))
    z0, z1 = W - 0.20, W + 0.30
    lo, hi = (-1.4, -1.3, z0 - 0.2), (1.4, 1.3, z1 + 0.2)
    piece("Squatavious", "Belt", "LowerTorso", lambda P: smax(layer(bs, P, 0.03, 0.13), zband(P, z0, z1, 0.015), 0.012),
          lo, hi, BLACK, skin("Squatavious", "LowerTorso", "UpperTorso"), 1600, 0.010)
    piece("Squatavious", "BeltEdge", "LowerTorso",
          lambda P: smax(layer(bs, P, 0.12, 0.145), np.minimum(zband(P, z0, z0 + 0.025, 0.006), zband(P, z1 - 0.025, z1, 0.006)), 0.006),
          lo, hi, RED, skin("Squatavious", "LowerTorso", "UpperTorso"), 1000, 0.007)
    th_dash = lambda P: np.sin(np.arctan2(P[:, 1], P[:, 0]) * 60.0)
    piece("Squatavious", "BeltStitch", "LowerTorso",
          lambda P: smax(smax(layer(bs, P, 0.125, 0.142), np.minimum(zband(P, z0 + 0.045, z0 + 0.058, 0.004),
                                                                   zband(P, z1 - 0.058, z1 - 0.045, 0.004)), 0.004), -2.0 - 0 * th_dash(P), 0.01),
          lo, hi, WHITE, skin("Squatavious", "LowerTorso", "UpperTorso"), 900, 0.006)
    piece("Squatavious", "BeltLever", "LowerTorso",
          lambda P: smax(smax(layer(bs, P, 0.12, 0.19), zband(P, z0 + 0.05, z1 - 0.05, 0.01), 0.01),
                         np.maximum(np.abs(P[:, 0]) - 0.15, P[:, 1]), 0.012),
          lo, hi, STEEL, skin("Squatavious", "LowerTorso", "UpperTorso"), 400, 0.007)
    wraps("Squatavious", sk)
    for side, sx in (("Left", 1), ("Right", -1)):
        ls = Surface(skin("Squatavious", side + "UpperLeg", side + "LowerLeg"))
        lo, hi = (sx * 0.5 - 0.8, -0.8, A - 0.2), (sx * 0.5 + 0.8, 0.8, K + 0.5)
        piece("Squatavious", "KneeSleeve", side + "LowerLeg",
              lambda P, ls=ls: smax(layer(ls, P, 0.05, 0.12), zband(P, K - 0.32, K + 0.27, 0.02), 0.015),
              lo, hi, BLACK, skin("Squatavious", side + "UpperLeg", side + "LowerLeg"), 900, 0.009)
        piece("Squatavious", "Sock", side + "LowerLeg",
              lambda P, ls=ls: smax(layer(ls, P, 0.0, 0.040) + 0.003 * np.sin(np.arctan2(P[:, 1], P[:, 0] - sx * 0.5) * 30),
                                    zband(P, A - 0.05, K - 0.30), 0.012),
              lo, hi, WHITE, skin("Squatavious", side + "LowerLeg"), 700, 0.008)
        sf, (ytoe, yheel), slo, shi = shoe("Squatavious", side, sx, sk, BLACK, (30, 30, 34), top=0.34, thick=0.15, sole=0.12)
        piece("Squatavious", "ShoeStrap", side + "Foot",
              lambda P, sf=sf, ytoe=ytoe: smax(smax(layer(sf, P, 0.14, 0.185), np.abs(P[:, 1] - (ytoe + 0.36)) - 0.10, 0.01),
                                                (A - 0.02) - P[:, 2], 0.01),
              slo, shi, (36, 36, 40), skin("Squatavious", side + "Foot"), 400, 0.007)


def benchamin(sk):
    N, SH, W, HJ, K, A, E = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"]
    arm_x = BD2["SPECS"]["Benchamin"]()["arm_x"]
    tank, ts = tee_like("Benchamin", sk, "Tank", COL["Benchamin"], None, HJ + 0.18, (0.42, 0.12, 0.70),
                        armholes=(arm_x - 0.10, SH - 0.34, 0.60, 0.62), racer=True, a=0.010, b=0.042, arm_parts=False)
    waist_z = HJ + 0.42
    shorts("Benchamin", sk, 0.025, 0.075, waist_z, 0.62, BLACK)
    waistband("Benchamin", sk, ["LowerTorso"], waist_z, WHITE)
    wraps("Benchamin", sk)
    for side, sx in (("Left", 1), ("Right", -1)):
        s = Surface(skin("Benchamin", side + "UpperArm", side + "LowerArm"))
        X = max(abs(v.co.x) for o in s.objs for v in o.data.vertices)
        piece("Benchamin", "ElbowSleeve", side + "LowerArm",
              lambda P, s=s: smax(layer(s, P, 0.04, 0.10), zband(P, E - 0.28, E + 0.36, 0.02), 0.015),
              (min(sx * (X - 1.0), sx * (X + 0.2)), -0.8, E - 0.4), (max(sx * (X - 1.0), sx * (X + 0.2)), 0.8, E + 0.4),
              BLACK, skin("Benchamin", side + "UpperArm", side + "LowerArm"), 900, 0.009)
        shoe("Benchamin", side, sx, sk, BLACK, WHITE, top=0.26, thick=0.13, sole=0.15)
    # the towel over the left shoulder: thick terry cloth draped down the front and the back, soft folds, hemmed ends
    s = Surface(skin("Benchamin", "UpperTorso", "LeftUpperArm") + ([tank.name] if tank else []))

    def towel(P):
        region = smax(np.abs(P[:, 0] - 0.80) - 0.24 - 0.04 * np.sin(P[:, 2] * 6.0), (SH - 0.75) - P[:, 2], 0.05)
        folds = 0.010 * np.sin(P[:, 0] * 26.0 + P[:, 2] * 3.0)
        return smax(layer(s, P, 0.05, 0.13) + folds, region, 0.04)
    piece("Benchamin", "Towel", "UpperTorso", towel, (0.2, -1.2, SH - 1.4), (1.5, 1.2, SH + 0.8), WHITE,
          skin("Benchamin", "UpperTorso", "LeftUpperArm"), 1400, 0.010)


def sumo(sk):
    N, SH, W, HJ, K, A, E, WR = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"], sk["WR"]
    arm_x = BD2["SPECS"]["Sumo"]()["arm_x"]
    jacket, js = tee_like("Sumo", sk, "Jacket", COL["Sumo"], 0.0, W + 0.02, (0.25, 0.05, 0.16), a=0.015, b=0.06,
                          cuff_z=WR + 0.10)
    jparts = skin("Sumo", "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm")
    neck = Surface(skin("Sumo", "UpperTorso"))
    piece("Sumo", "JacketCollar", "UpperTorso",
          lambda P: smax(smax(layer(neck, P, 0.05, 0.11), zband(P, N - 0.10, N + 0.14, 0.02), 0.015),
                         -(0.03 - np.abs(P[:, 0])) * (P[:, 1] < 0), 0.006),
          (-1.0, -1.0, N - 0.4), (1.0, 1.0, N + 0.4), COL["Sumo"], skin("Sumo", "UpperTorso"), 700, 0.008)
    if jacket is not None:
        jsurf = Surface([jacket.name])
        piece("Sumo", "JacketZip", "UpperTorso",
              lambda P: smax(smax(layer(jsurf, P, 0.0, 0.025), np.abs(P[:, 0]) - 0.02, 0.004), P[:, 1] + 0.2, 0.01),
              (-0.3, -1.2, W - 0.2), (0.3, 0.2, N + 0.1), (205, 205, 210), skin("Sumo", "UpperTorso", "LowerTorso"), 300, 0.006)
        for side, sx in (("Left", 1), ("Right", -1)):
            arm = Surface(skin("Sumo", side + "UpperArm", side + "LowerArm"))
            X = max(abs(v.co.x) for o in arm.objs for v in o.data.vertices)
            lo = (min(sx * (X - 1.2), sx * (X + 0.2)), -0.8, WR - 0.1)
            hi = (max(sx * (X - 1.2), sx * (X + 0.2)), 0.8, SH + 0.4)
            piece("Sumo", "JacketCuff", side + "LowerArm",
                  lambda P, arm=arm: smax(layer(arm, P, 0.055, 0.08), zband(P, WR + 0.10, WR + 0.22, 0.01), 0.01),
                  lo, hi, WHITE, skin("Sumo", side + "LowerArm"), 500, 0.007)
            piece("Sumo", "JacketStripe", side + "UpperArm",
                  lambda P, arm=arm, X=X: smax(smax(layer(arm, P, 0.055, 0.075), np.abs(around(P, X - 0.22)) - 0.22, 0.01),
                                              zband(P, WR + 0.22, SH + 0.1, 0.01), 0.01),
                  lo, hi, WHITE, skin("Sumo", side + "UpperArm", side + "LowerArm"), 700, 0.007)
    # slim track pants to mid-calf (tucked into the socks), white side stripes, waistband and drawstring
    waist_z = W + 0.10
    ps = Surface(skin("Sumo", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"))
    pants_lo = K - 0.80
    piece("Sumo", "Pants", "LowerTorso", lambda P: smax(layer(ps, P, 0.012, 0.055), zband(P, pants_lo, waist_z, 0.02), 0.015),
          (-1.4, -1.2, pants_lo - 0.3), (1.4, 1.2, waist_z + 0.3), BLACK,
          skin("Sumo", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"), 2400, 0.012)
    piece("Sumo", "PantsStripe", "LowerTorso",
          lambda P: smax(smax(layer(ps, P, 0.05, 0.068), np.abs(around(P, 0.5)) - 0.12, 0.008), zband(P, pants_lo, waist_z - 0.08, 0.01), 0.008),
          (-1.4, -1.2, pants_lo - 0.2), (1.4, 1.2, waist_z + 0.1), WHITE,
          skin("Sumo", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"), 1200, 0.008)
    waistband("Sumo", sk, ["LowerTorso"], waist_z, BLACK, a=0.05, b=0.085)
    for side, sx in (("Left", 1), ("Right", -1)):
        ls = Surface(skin("Sumo", side + "LowerLeg"))
        lo, hi = (sx * 0.5 - 0.6, -0.6, A - 0.2), (sx * 0.5 + 0.6, 0.6, K + 0.2)
        rib = lambda P: 0.004 * np.sin(np.arctan2(P[:, 1], P[:, 0] - sx * 0.5) * 34)
        piece("Sumo", "Sock", side + "LowerLeg",
              lambda P, ls=ls: smax(layer(ls, P, 0.0, 0.11) + rib(P), zband(P, A - 0.05, K - 0.58), 0.012),
              lo, hi, WHITE, skin("Sumo", side + "LowerLeg"), 800, 0.008)
        piece("Sumo", "SockStripe", side + "LowerLeg",
              lambda P, ls=ls: smax(layer(ls, P, 0.10, 0.125), np.minimum(zband(P, K - 0.70, K - 0.66, 0.006), zband(P, K - 0.78, K - 0.74, 0.006)), 0.006),
              lo, hi, BLACK, skin("Sumo", side + "LowerLeg"), 500, 0.007)
        shoe("Sumo", side, sx, sk, BLACK, (30, 30, 34), low=True)
    # the stopwatch on its lanyard
    if jacket is not None:
        jsurf = Surface([jacket.name])
        zc = N - 0.85
        hit = jsurf.tree.ray_cast(Vector((0.0, -5.0, zc)), Vector((0, 1, 0)), 10.0)[0]
        fy = (hit.y if hit else -0.6) - 0.04

        def lanyard(P):
            d = None
            for sxl in (-1, 1):
                pts = []
                for i in range(9):
                    t = i / 8
                    p = Vector((0.26 * sxl * (1 - t), -0.12 + (fy + 0.12) * t, N - 0.02 + (zc + 0.06 - (N - 0.02)) * t))
                    h = jsurf.tree.ray_cast(Vector((p.x, -5.0, p.z)), Vector((0, 1, 0)), 10.0)[0]
                    if h is not None and i > 0:
                        p.y = min(p.y, h.y - 0.03)
                    pts.append(p)
                for a, b in zip(pts, pts[1:]):
                    c = HL["round_cone"](P, HL["v3"](*a), HL["v3"](*b), 0.016, 0.016)
                    d = c if d is None else np.minimum(d, c)
            return d

        def watch(P):
            c = np.array((0.0, fy - 0.03, zc - 0.06), np.float32)
            q = P - c
            disc = np.maximum(np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - 0.12, np.abs(q[:, 1]) - 0.035) - 0.01
            btn = np.minimum(ellipsoid(P, (0.0, fy - 0.03, zc + 0.08), (0.025, 0.025, 0.03)),
                             ellipsoid(P, (0.08, fy - 0.03, zc + 0.04), (0.02, 0.02, 0.025)))
            return smin(disc, btn, 0.01)

        def screen(P):
            c = np.array((0.0, fy - 0.075, zc - 0.06), np.float32)
            q = P - c
            return np.maximum(np.maximum(np.abs(q[:, 0]) - 0.065, np.abs(q[:, 2]) - 0.045), np.abs(q[:, 1]) - 0.008) - 0.004
        piece("Sumo", "Lanyard", "UpperTorso", lanyard, (-0.5, fy - 0.3, zc - 0.3), (0.5, 0.2, N + 0.2), BLACK,
              skin("Sumo", "UpperTorso"), 600, 0.006)
        piece("Sumo", "Stopwatch", "UpperTorso", watch, (-0.3, fy - 0.3, zc - 0.3), (0.3, fy + 0.2, zc + 0.2), (40, 40, 44),
              skin("Sumo", "UpperTorso"), 500, 0.005)
        piece("Sumo", "StopwatchScreen", "UpperTorso", screen, (-0.2, fy - 0.2, zc - 0.2), (0.2, fy + 0.1, zc + 0.1),
              (150, 175, 150), skin("Sumo", "UpperTorso"), 100, 0.004)


BUILD = {"Owner": owner, "Squatavious": squatavious, "Benchamin": benchamin, "Sumo": sumo}
for coach in ORDER:
    if ONLY and coach not in ONLY:
        continue
    sk = {k: float(v) for k, v in bpy.data.objects[coach + "Rig"]["skeleton"].items()}
    BUILD[coach](sk)
log("pieces:", len(made))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
