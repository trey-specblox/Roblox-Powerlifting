# THE COACHES' APPROVED OUTFITS ON THEIR MUSCLE BODIES (2026-12-22). The user approved each coach's clothes on 2026-12-01
# ("They look good", "Yes, put them in"; CoachLookConfig, build_coach_garments_04.py) on the old cartoon bodies; since
# 2026-12-11 the coaches stand on their own muscle bodies (CoachBodyConfig) and wore stand-in singlets. Here the SAME
# garment code (build_coach_garments_04.py's per-coach functions, unchanged) is run on each coach's body as the GAME
# builds it (MuscleBody.coachTemplates, taken out of Studio, not reshaped in any way), the way build_referee_suit_01.py
# dressed the referee. The CENTRAL print (a texture on the old uploaded tee, tank and jacket) becomes thin raised letters
# on the cloth: the runtime garments have no texture coordinates, and this needs no upload.
#
#   blender -b --gpu-backend opengl --python art/scripts/build_coach_outfits_muscle_01.py
# Reads art/blender/CoachMuscle_<Coach>.obj.txt (the bodies, left side; the right is its mirror) and the joints below;
# writes COACH_OUT (default art/blender/CoachOutfits_Muscle_01.blend), objects "<Coach>_<Item>__<Part>".
# COACH_ONLY=Owner,Sumo builds only those; COACH_COARSE=1.8 a quick build to judge shapes by.
import json
import math
import os

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
OUT = os.environ.get("COACH_OUT", os.path.join(ROOT, "art", "blender", "CoachOutfits_Muscle_01.blend"))
ONLY = [c for c in os.environ.get("COACH_ONLY", "").split(",") if c]
COARSE = float(os.environ.get("COACH_COARSE", "1"))
# (each piece's triangle budget times this: a coach's whole outfit is one game mesh, at most 20,000 triangles)
BUDGET = float(os.environ.get("COACH_BUDGET", "1"))

# Each coach's joints in the game (studs from the floor; X from the middle), read from MuscleBody.coachTemplates in
# Studio 2026-12-22 (the joints' rest places: the parent part's rest + the joint's offset in it).
SKELETONS = json.load(open(os.path.join(ROOT, "art", "blender", "CoachMuscle_skeletons.json"), encoding="utf-8"))
HEAD_SCALE = {"Owner": 1.36, "Squatavious": 1.30, "Benchamin": 1.30, "Sumo": 1.15}   # CoachLookConfig headScale

# the garment tools AND the coaches' own garments: everything of build_coach_garments_04.py but its last part (which
# opens the old bodies' file and builds on them)
code = open(os.path.join(ROOT, "art", "scripts", "build_coach_garments_04.py"), encoding="utf-8").read()
code = code.split("BUILD = {")[0]
G = {"__name__": "garments"}
exec(compile(code, "garments04", "exec"), G)
fine_piece = G["piece"]


def quick_piece(coach, item, part, fn, lo, hi, rgb, sources, budget=1500, voxel=0.012, **kw):
    return fine_piece(coach, item, part, fn, lo, hi, rgb, sources, int(budget * BUDGET), voxel * COARSE, **kw)


G["piece"] = quick_piece
log = G["log"]


def body(coach, game_name):
    sk = SKELETONS[game_name]
    X = sk["X"]
    SK = {k: float(sk[k]) for k in ("N", "SH", "W", "HJ", "K", "A", "E", "WR")}
    coll = bpy.data.collections.new(coach)
    bpy.context.scene.collection.children.link(coll)
    arm = bpy.data.armatures.new(coach + "Rig")
    rig = bpy.data.objects.new(coach + "Rig", arm)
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
    hand = 0.45 * (SK["SH"] - SK["WR"]) / 1.86            # (the hand's length, against the referee's 0.48 for 1.86)
    for side, s in (("Left", 1), ("Right", -1)):
        add(side + "UpperArm", (s * X["SH"], 0, SK["SH"]), (s * X["E"], 0, SK["E"]), "UpperTorso")
        add(side + "LowerArm", (s * X["E"], 0, SK["E"]), (s * X["WR"], 0, SK["WR"]), side + "UpperArm")
        add(side + "Hand", (s * X["WR"], 0, SK["WR"]), (s * (X["WR"] + 0.08), 0, SK["WR"] - hand), side + "LowerArm")
        add(side + "UpperLeg", (s * X["HJ"], 0, SK["HJ"]), (s * X["K"], 0, SK["K"]), "LowerTorso")
        add(side + "LowerLeg", (s * X["K"], 0, SK["K"]), (s * X["A"], 0, SK["A"]), side + "UpperLeg")
        add(side + "Foot", (s * X["A"], 0, SK["A"]), (s * X["A"], -0.5, 0.1), side + "LowerLeg")
    bpy.ops.object.mode_set(mode="OBJECT")
    skin = G["mat"]("G_Skin", (214, 160, 122))
    parts, cur = {}, None
    for line in open(os.path.join(ROOT, "art", "blender", "CoachMuscle_%s.obj.txt" % game_name), encoding="utf-8"):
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
        me = bpy.data.meshes.new(coach + n)
        me.from_pydata(v, [], f)
        me.update()
        o = bpy.data.objects.new("%s_%s" % (coach, n), me)
        coll.objects.link(o)
        o.parent = rig
        o.vertex_groups.new(name=n).add(range(len(v)), 1.0, "REPLACE")
        o.modifiers.new("Armature", "ARMATURE").object = rig
        me.materials.append(skin)
        for p in me.polygons:
            p.use_smooth = True
    # the head: a stand-in the size and place of the game's (a classic block head 1.2 at his head scale)
    hs = HEAD_SCALE[coach]
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.60 * hs, depth=1.2 * hs, location=(0, 0, SK["N"] + 0.60 * hs - 0.03))
    h = bpy.context.object
    h.name = coach + "_StandInHead"
    h.modifiers.new("Bevel", "BEVEL").width = 0.16
    h.data.materials.append(skin)
    for c in list(h.users_collection):
        c.objects.unlink(h)
    coll.objects.link(h)
    h.vertex_groups.new(name="UpperTorso").add(range(len(h.data.vertices)), 1.0, "REPLACE")
    h.parent = rig
    rig["skeleton"] = SK
    log(coach, "body:", {n: len(f) for n, (v, f) in parts.items()})
    return SK


# ------------------------------------------------------------------------------------------------- the CENTRAL print
FONTS = {"sans": r"C:\Windows\Fonts\arialbd.ttf", "serif": r"C:\Windows\Fonts\timesbd.ttf"}


def print_letters(coach, garment, rgb, width, centre_x, top_z, font="sans", arch=0.0, height_share=0.19):
    """CENTRAL as thin raised letters lying on the front of `garment` ("<coach>_<garment>__UpperTorso"): `width` studs
    wide, its middle `centre_x` from his middle (+ = his left), its top `top_z` from the floor; `arch` studs the middle
    rises over the ends (Benchamin's arched serif)."""
    cloth = bpy.data.objects.get("%s_%s__UpperTorso" % (coach, garment))
    if cloth is None:
        log(coach, "no", garment, "for the print")
        return None
    curve = bpy.data.curves.new(coach + "PrintText", "FONT")
    curve.body = "CENTRAL"
    curve.font = bpy.data.fonts.load(FONTS[font], check_existing=True)
    curve.align_x, curve.align_y = "CENTER", "TOP"
    curve.resolution_u = 3
    t = bpy.data.objects.new(coach + "PrintText", curve)
    bpy.context.scene.collection.objects.link(t)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(t.evaluated_get(dg))
    bpy.data.objects.remove(t, do_unlink=True)
    V = np.array([v.co[:] for v in me.vertices], np.float64)
    w0 = V[:, 0].max() - V[:, 0].min()
    k = width / max(w0, 1e-6)
    V *= k
    V[:, 0] -= 0.5 * (V[:, 0].max() + V[:, 0].min())
    # lay it on the front: he faces -y, so someone facing him has +x on their right (and his left is +x too): the text
    # runs along +x and reads left to right from the front
    xs = V[:, 0] + centre_x
    zs = top_z + V[:, 1]
    if arch:
        u = (V[:, 0] / (0.5 * width)) ** 2
        zs = zs + arch * (1.0 - u)
    cloth.data.calc_loop_triangles()
    mw = cloth.matrix_world
    tree = BVHTree.FromPolygons([mw @ v.co for v in cloth.data.vertices], [tuple(p.vertices) for p in cloth.data.polygons])
    face, back = [], []
    for x, z in zip(xs, zs):
        hit = tree.ray_cast(Vector((x, -4.0, z)), Vector((0, 1, 0)))
        if hit[0] is None:
            log(coach, "print off the cloth at", round(x, 2), round(z, 2))
            bpy.data.meshes.remove(me)
            return None
        p, n = hit[0], hit[1]
        n = n if n.y < 0 else -n
        face.append(p + n * 0.016)
        back.append(p - n * 0.004)
    nv = len(face)
    verts = [tuple(v) for v in face] + [tuple(v) for v in back]
    faces = [tuple(p.vertices) for p in me.polygons]
    faces = faces + [tuple(i + nv for i in reversed(f)) for f in faces]
    # the letters' sides: the boundary edges of the flat text
    count = {}
    for f in me.polygons:
        vs = list(f.vertices)
        for a, b in zip(vs, vs[1:] + vs[:1]):
            key = (min(a, b), max(a, b))
            count[key] = count.get(key, 0) + 1
    for f in me.polygons:
        vs = list(f.vertices)
        for a, b in zip(vs, vs[1:] + vs[:1]):
            if count[(min(a, b), max(a, b))] == 1:
                faces.append((b, a, a + nv, b + nv))
    bpy.data.meshes.remove(me)
    out = bpy.data.meshes.new("%s_Print__UpperTorso" % coach)
    out.from_pydata(verts, [], faces)
    out.update()
    o = bpy.data.objects.new("%s_Print__UpperTorso" % coach, out)
    bpy.data.collections[coach].objects.link(o)
    o.vertex_groups.new(name="UpperTorso").add(range(len(verts)), 1.0, "REPLACE")
    out.materials.append(G["mat"]("G_%s_Print" % coach, rgb))
    # (the letters' faces point the way the text was drawn: turn any facing into the cloth back out)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(out)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(out)
    bm.free()
    G["made"].append(o)
    log(coach, "print:", len(out.polygons), "faces")
    return o


bpy.ops.wm.read_factory_settings(use_empty=True)
GAME = {"Owner": "CoachOwner", "Squatavious": "CoachSquatavious", "Benchamin": "CoachBenchamin", "Sumo": "CoachSumo"}
for coach in G["ORDER"]:
    if ONLY and coach not in ONLY:
        continue
    sk = body(coach, GAME[coach])
    {"Owner": G["owner"], "Squatavious": G["squatavious"], "Benchamin": G["benchamin"], "Sumo": G["sumo"]}[coach](sk)
    chest = sk["SH"] - 0.42 * (sk["SH"] - sk["W"])
    if coach == "Owner":
        print_letters("Owner", "Tee", (70, 70, 78), 1.30, 0.0, chest + 0.18)
    elif coach == "Benchamin":
        print_letters("Benchamin", "Tank", (240, 240, 238), 1.05, 0.0, chest + 0.16, font="serif", arch=0.06)
    elif coach == "Sumo":
        print_letters("Sumo", "Jacket", (240, 240, 238), 0.46, 0.30, chest + 0.30)

for o in [o for o in bpy.data.objects if o.name.startswith("tmp_delt")]:
    bpy.data.objects.remove(o, do_unlink=True)
# The bodies, heads and rigs are only what the clothes were fitted on: "Preview", which check_models.py leaves out.
preview = bpy.data.collections.new("Preview")
bpy.context.scene.collection.children.link(preview)
for o in list(bpy.data.objects):
    if o.type == "MESH" and "__" not in o.name:
        for c in list(o.users_collection):
            c.objects.unlink(o)
        preview.objects.link(o)
for coach in GAME:
    pieces = [o for o in G["made"] if o.name.startswith(coach + "_") and o.name in bpy.data.objects]
    tris = 0
    for o in pieces:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    if pieces:
        log("%s: %d pieces, %d triangles" % (coach, len(pieces), tris))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
