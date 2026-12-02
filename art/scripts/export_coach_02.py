# VERSION 02 (2026-12-01): the four coaches' approved look (user "They look good", then "Yes, put them in"): the
# approved bodies + the CoachDressed_04 garments (art/scripts/build_coach_garments_04.py), read-only on
# art/blender/CoachDressed_04.blend; every garment piece is exported (the coaches wear their own pieces in fixed
# colours, ClothesConfig.CoachOutfits), the head is a standard Roblox head in the game (no head here).
#   art/exports/CoachBody02_<Coach>.glb, CoachClothes02_<Coach>.glb, CoachExport02.json
#   blender -b art/blender/CoachDressed_04.blend --python art/scripts/export_coach_02.py
# (VERSION 01 below:) Exports the three coaches for the game (approved: the bodies 2026-11-24 "They look right", the clothes "Cloths look
# right"), read-only on art/blender/CoachClothes_01.blend (NOT saved), exactly as export_cartoon_05.py exports the
# lifters (its helpers are used unchanged):
#   art/exports/CoachBody01_<Coach>.glb     the rig + the 14 skinned R15 parts (the open hand is the body's own hand)
#   art/exports/CoachClothes01_<Coach>.glb  the rig + the clothes pieces, "<Item>__<Part>" (tee, long sleeve, shorts,
#                                           joggers, sneakers and their white pieces)
#   art/exports/CoachExport01.json          per coach: the joints, the neck mark, the hip height (the game's HipHeight),
#                                           the hand size, each swap hand's offset from the body's hand part, the
#                                           squat bar rest and bench clearance (for the config's Body fields; coaches
#                                           don't lift yet), the triangles
# The swap hands themselves are the lifters' uploaded CartoonHands05 (hand size 1, scaled per body by the game).
#   blender -b art/blender/CoachClothes_01.blend --python art/scripts/export_coach_01.py
import json
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
EXPORTS = os.environ.get("COACH02_EXPORTS") or os.path.join(ROOT, "art", "exports")
COACHES = ("Owner", "Squatavious", "Benchamin", "Sumo")
HAND_SIZE = {"Owner": 1.55, "Squatavious": 1.40, "Benchamin": 1.50, "Sumo": 1.10}      # build_coach_bodies_02 (spec "hand")

src = open(os.path.join(SCRIPTS, "export_cartoon_05.py"), encoding="utf-8").read()
src = src.split("\nbpy.context.view_layer.update()\nfor o in bpy.data.objects:")[0]
E = {"__name__": "export05_lib"}
exec(src, E)
PARTS, SHAPES, CLOTHES = E["PARTS"], E["SHAPES"], E["CLOTHES"]
rbx, rig_points, bbox, tris = E["rbx"], E["rig_points"], E["bbox"], E["tris"]


def log(*a):
    print("[ExportCoach02]", *a, flush=True)


# Pieces that never bend: kept whole on the part in their name (a cut lever belt came apart over the thighs).
RIGID = {"Belt", "BeltEdge", "BeltStitch", "BeltHoles", "BeltLever", "Waistband", "Drawstring", "Lanyard", "Stopwatch",
         "StopwatchScreen", "JacketZip", "JacketCollar", "WatchFace", "WatchStrap", "Laces", "Towel"}


# THE CENTRAL PRINTS (as on the approved renders, render_coaches_v03.PRINTS): the printed piece gets a flat front
# projection as its UVs and a texture (the garment's colour with the print, TEX_SPAN studs across, centred on the
# print), written to art/images/CoachPrint_<Coach>.png; the game puts it on that piece (CoachLookConfig.prints).
# Faces not facing the front map to the texture's plain corner. Per coach: item, print image, centre x, centre height
# (share of waist -> neck), print width, print colour, garment colour.
PRINTS = {"Owner": ("Tee", "Print_CENTRAL_Sans.png", 0.0, 0.66, 0.95, (64, 64, 68), (26, 26, 30)),
          "Benchamin": ("Tank", "Print_CENTRAL_Varsity.png", 0.0, 0.52, 1.30, (245, 245, 245), (226, 46, 56)),
          "Sumo": ("Jacket", "Print_CENTRAL_Sans.png", 0.36, 0.62, 0.50, (245, 245, 245), (40, 110, 230))}
TEX_SPAN, TEX_SIZE = 2.0, 1024


def print_frame(c, sk):
    item, fname, cx, share, width, ink, cloth = PRINTS[c]
    cz = float(sk["W"]) + (float(sk["N"]) - float(sk["W"])) * share
    return item, fname, cx, cz, width, ink, cloth


def add_print_uvs(o, cx, cz):
    me = o.data
    uv = me.uv_layers.new(name="UVMap")
    mw = o.matrix_world
    nm = mw.to_3x3()
    for poly in me.polygons:
        front = (nm @ poly.normal).normalized().y < -0.3
        for li in poly.loop_indices:
            if front:
                co = mw @ me.vertices[me.loops[li].vertex_index].co
                uv.data[li].uv = (0.5 + (co.x - cx) / TEX_SPAN, 0.5 + (co.z - cz) / TEX_SPAN)
            else:
                uv.data[li].uv = (0.01, 0.01)


def write_print_texture(c, fname, width, ink, cloth):
    import numpy as np
    src = bpy.data.images.load(os.path.join(ROOT, "art", "images", fname), check_existing=False)
    w = int(round(width / TEX_SPAN * TEX_SIZE))
    h = int(round(w * src.size[1] / src.size[0]))
    src.scale(w, h)
    a = np.array(src.pixels[:], dtype=np.float32).reshape(h, w, 4)[..., 3]
    out = np.zeros((TEX_SIZE, TEX_SIZE, 4), np.float32)
    out[..., :3] = np.array(cloth, np.float32) / 255.0
    out[..., 3] = 1.0
    y0, x0 = (TEX_SIZE - h) // 2, (TEX_SIZE - w) // 2
    region = out[y0:y0 + h, x0:x0 + w, :3]
    out[y0:y0 + h, x0:x0 + w, :3] = region * (1 - a[..., None]) + (np.array(ink, np.float32) / 255.0) * a[..., None]
    img = bpy.data.images.new("CoachPrint_" + c, TEX_SIZE, TEX_SIZE, alpha=False)
    img.pixels = out.ravel()
    img.filepath_raw = os.path.join(ROOT, "art", "images", "CoachPrint_%s.png" % c)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(src)
    log("wrote", img.filepath_raw)


def split_by_part(o, item, rig):
    """The game holds every clothes piece RIGIDLY on one body part (LifterBodyService.dress welds it; the skin weights
    are not used there), so a garment is cut into one piece per body part, each face going to the part its corners
    follow most (Studio 2026-12-01: the whole jacket welded to the torso left its sleeves behind when the arms rose,
    like bat wings). Returns {new object: "<Item>__<Part>"}; the copies are removed after the export."""
    me = o.data
    index = {g.index: g.name for g in o.vertex_groups}
    fallback = o.name.split("__")[-1]
    dominant = []
    for v in me.vertices:
        best = max((g for g in v.groups if index.get(g.group) in PARTS), key=lambda g: g.weight, default=None)
        dominant.append(index[best.group] if best else fallback)
    face_part = []
    for poly in me.polygons:
        votes = {}
        for vi in poly.vertices:
            votes[dominant[vi]] = votes.get(dominant[vi], 0) + 1
        face_part.append(max(votes.items(), key=lambda kv: kv[1])[0])
    out = {}
    for part in sorted(set(face_part)):
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f, fp in zip(bm.faces, face_part) if fp != part], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        new_me = bpy.data.meshes.new(o.name + "_" + part)
        bm.to_mesh(new_me)
        bm.free()
        if len(new_me.polygons) < 4:
            bpy.data.meshes.remove(new_me)
            continue
        for m in me.materials:
            new_me.materials.append(m)
        new = bpy.data.objects.new(o.name + "_" + part, new_me)
        o.users_collection[0].objects.link(new)
        for g in o.vertex_groups:
            new.vertex_groups.new(name=g.name)
        new.parent = o.parent
        new.matrix_world = o.matrix_world.copy()
        new.modifiers.new("Armature", "ARMATURE").object = rig
        out[new] = "%s__%s" % (item, part)
    return out


bpy.context.view_layer.update()
for o in bpy.data.objects:
    o.hide_set(False)
    o.hide_viewport = False
SWAP_PTS = {}
for c in COACHES:
    rig = bpy.data.objects[c + "Rig"]
    for shape in SHAPES:
        for side in ("Left", "Right"):
            SWAP_PTS[(c, shape, side)] = rig_points(bpy.data.objects["%s_%s%s" % (c, shape, side)], rig)
for c in COACHES:
    E["point_bones_up"](bpy.data.objects[c + "Rig"])

info = {"coaches": {}, "about": "art/scripts/export_coach_02.py: Roblox axes (x = -Blender x, y = up, z = Blender y = "
        "toward the back); offsets/marks in each part's own space at rest (the part's centre = its box centre)."}
os.makedirs(EXPORTS, exist_ok=True)
for c in [c for c in COACHES if c in os.environ.get("COACH02_ONLY", ",".join(COACHES)).split(",")]:
    rig = bpy.data.objects[c + "Rig"]
    sk = dict(rig["skeleton"])
    saved_loc = rig.location.copy()
    rig.location = (0, 0, 0)
    bpy.context.view_layer.update()
    parts = {p: bpy.data.objects["%s_%s" % (c, p)] for p in PARTS}
    centre = {}
    for p, o in parts.items():
        lo, hi = bbox(rig_points(o, rig))
        centre[p] = (lo + hi) / 2
    up = rig_points(parts["UpperTorso"], rig)
    cu = centre["UpperTorso"]
    chest = [p for p in up if abs(p.x) < 0.6 and sk["SH"] - 0.9 < p.z < sk["SH"] - 0.1]
    back = [p for p in up if abs(p.x) < 0.6 and sk["SH"] - 0.6 < p.z < sk["SH"] + 0.1]
    front, behind = min(p.y for p in chest), max(p.y for p in back)
    row = {
        "joints": {bone.name: rbx(bone.head_local) for bone in rig.data.bones},
        "neckMark": rbx(Vector((0, 0, sk["N"])) - cu),
        "hipHeight": round(sk["HJ"], 4),
        "handSize": HAND_SIZE[c],
        "squatBarRest": round((behind - cu.y) + E["BAR_RADIUS"] + E["FABRIC"], 3),
        "benchBarClear": round((cu.y - front) + E["BAR_RADIUS"] + E["FABRIC"], 3),
        "handOffsets": {},
        "triangles": tris(parts.values()),
    }
    for shape in SHAPES:
        for side in ("Left", "Right"):
            lo, hi = bbox(SWAP_PTS[(c, shape, side)])
            row["handOffsets"]["%s_%s" % (shape, side)] = rbx((lo + hi) / 2 - centre[side + "Hand"])
    E["export_glb"](os.path.join(EXPORTS, "CoachBody02_%s.glb" % c), rig, list(parts.values()),
                    {o: p for p, o in parts.items()})
    clothes = {}
    for o in bpy.data.objects:
        if o.type == "MESH" and o.name.startswith(c + "_") and "__" in o.name:
            name = o.name[len(c) + 1:]
            if any(k in o.name for k in ("Fist", "Point", "ThumbsUp", "Grip", "Swap", "StandIn")):
                continue
            clothes[o] = name                    # (every garment piece: the coaches wear all of their own)
    pieces = {}
    for o, name in clothes.items():
        item = name.split("__")[0]
        if item in RIGID:                        # (stiff things stay whole, on the part they are worn over)
            copy = o.copy()
            copy.data = o.data.copy()
            o.users_collection[0].objects.link(copy)
            pieces[copy] = name
        else:
            pieces.update(split_by_part(o, item, rig))
    if c in PRINTS:
        p_item, p_file, p_cx, p_cz, p_w, p_ink, p_cloth = print_frame(c, sk)
        for o, name in pieces.items():
            if name == p_item + "__UpperTorso":
                add_print_uvs(o, p_cx, p_cz)
        write_print_texture(c, p_file, p_w, p_ink, p_cloth)
    E["export_glb"](os.path.join(EXPORTS, "CoachClothes02_%s.glb" % c), rig, list(pieces), pieces)
    log(c, "clothes cut into", len(pieces), "pieces:", sorted(set(pieces.values())))
    n_pieces, n_tris = len(pieces), tris(pieces)
    for o in list(pieces):
        bpy.data.objects.remove(o, do_unlink=True)
    row["clothesPieces"] = n_pieces
    row["clothesTriangles"] = n_tris
    info["coaches"][c] = row
    rig.location = saved_loc
    bpy.context.view_layer.update()
    log(c, {k: v for k, v in row.items() if k not in ("joints", "handOffsets")})
with open(os.path.join(EXPORTS, "CoachExport02%s.json" % ("_" + os.environ["COACH02_ONLY"].replace(",", "_")
                       if os.environ.get("COACH02_ONLY") else "")), "w") as f:
    f.write(json.dumps(info, indent=1))
log("wrote CoachExport02.json")
