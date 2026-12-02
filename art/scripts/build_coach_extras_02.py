# The coaches' extra pieces from the turnaround sheets (CHARACTER_ART_DIRECTION.md §13, 2026-11-30), added to the
# dressed coaches of art/blender/CoachClothes_02.blend (build_coach_clothes_01.py, COACHCLOTHES_OWNER=1):
#   Gym Owner:    short black socks, a black smartwatch on the left wrist, red laces on his trainers
#   Squatavious:  white high socks (under the knee sleeves)
#   Benchamin:    black elbow sleeves, a white towel over the left shoulder
#   Sumo:         the track jacket's stand-up collar, zip and white sleeve stripes, white stripes down the track pants,
#                 white knee socks over the pants with two black stripes, a stopwatch on a black lanyard
# HOW: each piece is a smooth layer measured off the surface it lies on (the coach's skin or clothes, at rest): the
# space between two heights above that surface, inside a region with rounded edges (a distance field meshed like the
# hair and hands: clean outlines, never the torn edge of cut-out faces). Its skin weights come from the surface under
# it (Blender's data transfer), so it bends with the body in every move. The lanyard and stopwatch are rigid on the
# UpperTorso bone. Every piece sits at least 0.03 proud of what it covers.
#   blender -b art/blender/CoachClothes_02.blend --python art/scripts/build_coach_extras_02.py
# Writes art/blender/CoachDressed_02.blend ("<Coach>_<Item>__<Part>" pieces like the clothes).
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT = os.path.join(ROOT, "art", "blender", "CoachDressed_02.blend")
COACHES = ("Owner", "Squatavious", "Benchamin", "Sumo")
HL = {"__name__": "hands_lib", "CARTOON_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_hands_04.py")).read(), HL)
mesh_field, smin = HL["mesh_field"], HL["smin"]
HL["VOXEL"] = 0.008
BLACK, WHITE, RED, DARK, BLUE = (24, 24, 27), (240, 240, 240), (210, 30, 36), (55, 55, 60), (70, 146, 255)


def log(*a):
    print("[Extras02]", *a, flush=True)


def smax(a, b, k):
    return -smin(-a, -b, k)


def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = tuple(((c / 255.0) ** 2.2) for c in rgb) + (1.0,)
    return m


def skel(coach):
    return {k: float(v) for k, v in bpy.data.objects[coach + "Rig"]["skeleton"].items()}


class Surface:
    """Signed distance to some pieces' rest surface (rig space): + outside. From the nearest point and its normal."""

    def __init__(self, names):
        verts, faces = [], []
        self.objs = [bpy.data.objects[n] for n in names if n in bpy.data.objects]
        for o in self.objs:
            base = len(verts)
            verts += [v.co.copy() for v in o.data.vertices]
            faces += [tuple(base + i for i in p.vertices) for p in o.data.polygons]
        self.tree = BVHTree.FromPolygons(verts, faces)

    def __call__(self, P):
        out = np.empty(len(P), dtype=np.float32)
        f = self.tree.find_nearest
        for i, p in enumerate(P):
            loc, nrm, _i, d = f(Vector(p), 2.0)
            if loc is None:
                out[i] = 2.0
                continue
            out[i] = d if (Vector(p) - loc).dot(nrm) >= 0 else -d
        return out


def layer(surf, P, a, b):
    """Between a and b above the surface."""
    d = surf(P)
    return np.maximum(d - b, a - d)


BUDGET = {"SocksAnkle": 450, "SocksHigh": 500, "SocksKnee": 500, "SocksStripe": 300, "JacketStripe": 400,
          "PantsStripe": 400, "ElbowSleeve": 450, "WatchStrap": 250, "WatchFace": 150, "Laces": 200, "Towel": 700,
          "JacketZip": 200, "JacketCollar": 450}


def clean(o, min_faces=40):
    """Drops tiny loose bits (the meshing leaves specks at thin edges) and turns every remaining island the right way
    out by its own volume (check_models: no face inside out)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    seen, islands = set(), []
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
        islands.append(isl)
    drop = [f for isl in islands if len(isl) < min_faces for f in isl]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()
    seen = set()
    for f in list(bm.faces):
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
        vol = sum(g.verts[0].co.dot(g.verts[1].co.cross(g.verts[2].co)) for g in isl if len(g.verts) == 3)
        vol += sum(g.verts[0].co.dot(g.verts[i].co.cross(g.verts[i + 1].co)) for g in isl if len(g.verts) > 3
                   for i in range(1, len(g.verts) - 1))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isl)
    bm.to_mesh(o.data)
    bm.free()


def make(coach, item, part, fn, lo, hi, rgb, weight_from):
    """Meshes fn (in rig space, inside the box lo..hi), takes its weights from `weight_from` pieces, rigs it."""
    name = "%s_%s__%s" % (coach, item, part)
    me = mesh_field(name, fn, lo, hi)
    if not me.polygons:
        log("empty", name)
        return None
    o = bpy.data.objects.new(name, me)
    rig = bpy.data.objects[coach + "Rig"]
    src0 = bpy.data.objects[weight_from[0]]
    src0.users_collection[0].objects.link(o)
    o.parent, o.matrix_parent_inverse, o.matrix_basis = rig, Matrix.Identity(4), Matrix.Identity(4)
    HL["_apply"](o, "SMOOTH", factor=0.5, iterations=2)
    t = HL["triangles"](o)
    budget = BUDGET.get(item, 600)
    if t > budget:
        HL["_apply"](o, "DECIMATE", ratio=budget / t, use_symmetry=False)
    clean(o)
    # weights: from the nearest surface of the source pieces (a temporary joined copy carries all their groups)
    tmp_me = bpy.data.meshes.new("tmp_w")
    bm = bmesh.new()
    groups = []
    for n in weight_from:
        s = bpy.data.objects[n]
        for g in s.vertex_groups:
            if g.name not in groups:
                groups.append(g.name)
    deform = bm.verts.layers.deform.verify()
    for n in weight_from:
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
        o.vertex_groups.new(name=g)
    m = o.modifiers.new("W", "DATA_TRANSFER")
    m.object, m.use_vert_data, m.data_types_verts = tmp, True, {"VGROUP_WEIGHTS"}
    m.vert_mapping = "POLYINTERP_NEAREST"
    m.layers_vgroup_select_src, m.layers_vgroup_select_dst = "ALL", "NAME"
    bpy.context.view_layer.objects.active = o
    with bpy.context.temp_override(object=o, active_object=o):
        bpy.ops.object.modifier_apply(modifier="W")
    bpy.data.objects.remove(tmp, do_unlink=True)
    o.modifiers.new("Armature", "ARMATURE").object = rig
    o.data.materials.append(mat("X_%s_%s" % (coach, item), rgb))
    for p in o.data.polygons:
        p.use_smooth = True
    log(name, HL["triangles"](o), "triangles")
    return o


def zband(P, z0, z1, k=0.03):
    return smax(z0 - P[:, 2], P[:, 2] - z1, k)


def around(P, cx, cy):
    """Angle round a vertical axis at (cx, cy): 0 = straight out to the side (+x on the left, -x on the right)."""
    return np.arctan2(P[:, 1] - cy, np.abs(P[:, 0]) - abs(cx))


def rigid(coach, name, builder, rgb, bone="UpperTorso"):
    rig = bpy.data.objects[coach + "Rig"]
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    builder(bm)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.data.objects[coach + "_UpperTorso"].users_collection[0].objects.link(o)
    o.parent, o.matrix_parent_inverse, o.matrix_basis = rig, Matrix.Identity(4), Matrix.Identity(4)
    bpy.context.view_layer.update()
    mw = o.matrix_world.copy()
    o.parent, o.parent_type, o.parent_bone = rig, "BONE", bone
    bpy.context.view_layer.update()
    o.matrix_world = mw
    me.materials.append(mat("X_%s_%s" % (coach, name.split("_", 1)[1].split("__")[0]), rgb))
    for p in me.polygons:
        p.use_smooth = True
    return o


made = []
for coach in COACHES:
    sk = skel(coach)
    A, K, E, WR, N, SH, HJ = sk["A"], sk["K"], sk["E"], sk["WR"], sk["N"], sk["SH"], sk["HJ"]
    for side, sx in (("Left", 1), ("Right", -1)):
        shin = "%s_%sLowerLeg" % (coach, side)
        leg_box = ((0.5 * sx - 0.55, -0.6, A - 0.1), (0.5 * sx + 0.55, 0.6, K + 0.2))
        lo, hi = (min(leg_box[0][0], leg_box[1][0]), -0.6, A - 0.1), (max(leg_box[0][0], leg_box[1][0]), 0.6, K + 0.2)
        if coach in ("Owner", "Squatavious"):
            skin = Surface([shin])
            top = A + 0.34 if coach == "Owner" else K - 0.10      # (Squatavious: up under the knee sleeve)
            item, rgb = ("SocksAnkle", BLACK) if coach == "Owner" else ("SocksHigh", WHITE)
            made.append(make(coach, item, side + "LowerLeg",
                             lambda P, s=skin, t=top: smax(layer(s, P, 0.0, 0.035), zband(P, A - 0.06, t), 0.02),
                             lo, hi, rgb, [shin]))
        if coach == "Sumo":                    # knee socks over the track pants, two black stripes near the top
            pants = Surface(["Sumo_Joggers__%sLowerLeg" % side])
            made.append(make(coach, "SocksKnee", side + "LowerLeg",
                             lambda P, s=pants: smax(layer(s, P, 0.0, 0.04), zband(P, A - 0.04, K - 0.10), 0.02),
                             lo, hi, WHITE, [shin]))
            made.append(make(coach, "SocksStripe", side + "LowerLeg",
                             lambda P, s=pants: smax(layer(s, P, 0.03, 0.06), np.minimum(zband(P, K - 0.25, K - 0.20, 0.01),
                                                                                       zband(P, K - 0.34, K - 0.29, 0.01)), 0.01),
                             lo, hi, BLACK, [shin]))
            # white stripes: down the outside of each jacket sleeve and each pants leg
            sleeve = Surface(["Sumo_LongSleeve__%sUpperArm" % side, "Sumo_LongSleeve__%sLowerArm" % side])
            ax = 0.0
            for o in sleeve.objs:
                ax = max(ax, max(abs(v.co.x) for v in o.data.vertices))
            arm_x = ax - 0.25
            made.append(make(coach, "JacketStripe", side + "UpperArm",
                             lambda P, s=sleeve, c=arm_x: smax(layer(s, P, 0.0, 0.03), np.abs(around(P, c, 0.0)) - 0.32, 0.02),
                             (min(sx * 0.2, sx * (ax + 0.2)), -0.6, WR - 0.1), (max(sx * 0.2, sx * (ax + 0.2)), 0.6, SH + 0.3),
                             WHITE, ["Sumo_%sUpperArm" % side, "Sumo_%sLowerArm" % side]))
            legs = Surface(["Sumo_Joggers__%sUpperLeg" % side, "Sumo_Joggers__%sLowerLeg" % side])
            made.append(make(coach, "PantsStripe", side + "UpperLeg",
                             lambda P, s=legs: smax(smax(layer(s, P, 0.0, 0.03), np.abs(around(P, 0.5, 0.0)) - 0.22, 0.02),
                                                    zband(P, K - 0.05, HJ + 0.25), 0.02),
                             (min(sx * 0.0, sx * 1.2), -0.7, K - 0.2), (max(sx * 0.0, sx * 1.2), 0.7, HJ + 0.4), WHITE,
                             ["Sumo_%sUpperLeg" % side]))
        if coach == "Benchamin":                # black elbow sleeves
            arm = Surface(["Benchamin_%sUpperArm" % side, "Benchamin_%sLowerArm" % side])
            ax = max(abs(v.co.x) for o in arm.objs for v in o.data.vertices)
            made.append(make(coach, "ElbowSleeve", side + "LowerArm",
                             lambda P, s=arm: smax(layer(s, P, 0.0, 0.045), zband(P, E - 0.24, E + 0.24), 0.02),
                             (min(sx * (ax - 1.0), sx * (ax + 0.2)), -0.7, E - 0.4), (max(sx * (ax - 1.0), sx * (ax + 0.2)), 0.7, E + 0.4),
                             BLACK, ["Benchamin_%sUpperArm" % side, "Benchamin_%sLowerArm" % side]))
    if coach == "Owner":
        fore = Surface(["Owner_LeftLowerArm"])
        ax = max(v.co.x for v in fore.objs[0].data.vertices)
        box = ((ax - 0.9, -0.6, WR - 0.1), (ax + 0.2, 0.6, WR + 0.4))
        made.append(make(coach, "WatchStrap", "LeftLowerArm",
                         lambda P, s=fore: smax(layer(s, P, 0.0, 0.04), zband(P, WR + 0.07, WR + 0.17, 0.015), 0.01),
                         box[0], box[1], BLACK, ["Owner_LeftLowerArm"]))
        made.append(make(coach, "WatchFace", "LeftLowerArm",
                         lambda P, s=fore, ax=ax: smax(smax(layer(s, P, 0.02, 0.075), zband(P, WR + 0.06, WR + 0.18, 0.015), 0.01),
                                                       (ax - 0.12) - P[:, 0], 0.02),
                         box[0], box[1], DARK, ["Owner_LeftLowerArm"]))
        for side, sx in (("Left", 1), ("Right", -1)):  # red laces: four bars across the trainer's top
            shoe = Surface(["Owner_Sneakers__%sFoot" % side])
            ys = [v.co.y for v in shoe.objs[0].data.vertices]
            ytoe, yheel = min(ys), max(ys)
            top_z = max(v.co.z for v in shoe.objs[0].data.vertices)

            def laces(P, s=shoe, ytoe=ytoe, top_z=top_z, sx=sx):
                bars = None
                for k in range(4):
                    yk = ytoe + 0.20 + 0.075 * k
                    b = np.abs(P[:, 1] - yk) - 0.022
                    bars = b if bars is None else np.minimum(bars, b)
                region = smax(bars, np.abs(P[:, 0] - 0.5 * sx) - 0.12, 0.01)
                return smax(smax(layer(s, P, 0.0, 0.03), region, 0.01), (top_z - 0.25) - P[:, 2], 0.02)
            made.append(make(coach, "Laces", side + "Foot", laces, (sx * 0.5 - 0.4, ytoe - 0.1, 0.0),
                             (sx * 0.5 + 0.4, yheel + 0.1, top_z + 0.2), RED, ["Owner_Sneakers__%sFoot" % side]))
    if coach == "Benchamin":                    # a white towel over the left shoulder, down the front and the back
        # (over the tank as well as the skin: its strap came through a towel laid on the skin alone)
        torso = Surface(["Benchamin_UpperTorso", "Benchamin_LeftUpperArm", "Benchamin_Tank__UpperTorso"])

        def towel(P, s=torso):
            region = smax(np.abs(P[:, 0] - 0.86) - 0.26, (SH - 0.95) - P[:, 2], 0.05)
            return smax(layer(s, P, 0.03, 0.12), region, 0.04)        # (fold ripples crossed over themselves)
        made.append(make(coach, "Towel", "UpperTorso", towel, (0.3, -1.0, SH - 1.2), (1.5, 1.0, SH + 0.8), WHITE,
                         ["Benchamin_UpperTorso", "Benchamin_LeftUpperArm"]))
    if coach == "Sumo":
        jacket = Surface(["Sumo_LongSleeve__UpperTorso", "Sumo_LongSleeve__LowerTorso"])
        made.append(make(coach, "JacketZip", "UpperTorso",
                         lambda P, s=jacket: smax(smax(layer(s, P, 0.0, 0.03), np.abs(P[:, 0]) - 0.025, 0.005),
                                                  P[:, 1], 0.01),
                         (-0.2, -1.2, HJ - 0.2), (0.2, 0.2, N + 0.2), DARK, ["Sumo_UpperTorso", "Sumo_LowerTorso"]))
        neck = Surface(["Sumo_UpperTorso"])
        made.append(make(coach, "JacketCollar", "UpperTorso",
                         lambda P, s=neck: smax(layer(s, P, 0.05, 0.12), zband(P, N - 0.12, N + 0.10, 0.03), 0.02),
                         (-1.0, -1.0, N - 0.4), (1.0, 1.0, N + 0.4), BLUE, ["Sumo_UpperTorso"]))
        # the lanyard: a cord from each side of the neck down to the chest, the stopwatch at the bottom
        zc = N - 0.80
        hit = jacket.tree.ray_cast(Vector((0.0, -5.0, zc)), Vector((0, 1, 0)), 10.0)[0]
        fy = (hit.y if hit else -0.6) - 0.05

        def lanyard(bm):
            for sxl in (-1, 1):
                a, b = Vector((0.30 * sxl, -0.10, N - 0.02)), Vector((0.0, fy, zc))
                prev = None
                for i in range(11):
                    p = a.lerp(b, i / 10)
                    if 0 < i:
                        h = jacket.tree.ray_cast(Vector((p.x, -5.0, p.z)), Vector((0, 1, 0)), 10.0)[0]
                        if h is not None:
                            p.y = min(p.y, h.y - 0.035)
                    ring = bmesh.ops.create_circle(bm, cap_ends=False, radius=0.018, segments=6)["verts"]
                    for v in ring:
                        v.co = p + Matrix.Rotation(math.radians(90), 4, "X") @ v.co
                    if prev:
                        for k in range(6):
                            bm.faces.new((prev[k], prev[(k + 1) % 6], ring[(k + 1) % 6], ring[k]))
                    prev = ring

        def stopwatch(bm):
            r = bmesh.ops.create_cone(bm, cap_ends=True, segments=20, radius1=0.12, radius2=0.12, depth=0.05)
            for v in r["verts"]:
                v.co = Matrix.Rotation(math.radians(90), 4, "X") @ v.co + Vector((0.0, fy - 0.03, zc - 0.10))
            b = bmesh.ops.create_cone(bm, cap_ends=True, segments=10, radius1=0.03, radius2=0.03, depth=0.05)
            for v in b["verts"]:
                v.co += Vector((0.0, fy - 0.03, zc + 0.04))

        made.append(rigid(coach, "Sumo_Lanyard__UpperTorso", lanyard, BLACK))
        made.append(rigid(coach, "Sumo_Stopwatch__UpperTorso", stopwatch, (40, 40, 44)))

made = [o for o in made if o is not None]


def mirror_piece(src_name, dst_name):
    """A left piece as the mirror of the right one (Sumo's left sleeve stripe meshed flat; the right one is clean):
    x flipped, faces turned back, Left/Right weight groups swapped."""
    src = bpy.data.objects[src_name]
    me = src.data.copy()
    me.transform(Matrix.Scale(-1, 4, (1, 0, 0)))
    me.flip_normals()
    old = bpy.data.objects.get(dst_name)
    if old is not None:
        made.remove(old) if old in made else None
        bpy.data.objects.remove(old, do_unlink=True)
    o = bpy.data.objects.new(dst_name, me)
    src.users_collection[0].objects.link(o)
    o.parent, o.matrix_parent_inverse, o.matrix_basis = src.parent, src.matrix_parent_inverse.copy(), src.matrix_basis.copy()
    swap = lambda n: n.replace("Left", "#").replace("Right", "Left").replace("#", "Right")
    names = {g.index: g.name for g in src.vertex_groups}
    for g in src.vertex_groups:
        if swap(g.name) not in o.vertex_groups:
            o.vertex_groups.new(name=swap(g.name))
    for v in me.vertices:
        for g in src.data.vertices[v.index].groups:
            o.vertex_groups[swap(names[g.group])].add([v.index], g.weight, "REPLACE")
    o.modifiers.new("Armature", "ARMATURE").object = src.parent
    made.append(o)
    log(dst_name, "mirrored from", src_name)


if "Sumo_JacketStripe__RightUpperArm" in bpy.data.objects:
    mirror_piece("Sumo_JacketStripe__RightUpperArm", "Sumo_JacketStripe__LeftUpperArm")
log("pieces:", len(made), sorted({o.name.split("_", 1)[1].split("__")[0] for o in made}))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
