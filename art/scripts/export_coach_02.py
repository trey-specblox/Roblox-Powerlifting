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
from mathutils.bvhtree import BVHTree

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


_TREES = {}

# Which body parts a garment may be held on (Studio 2026-12-02: at rest Sumo's sleeves hang against his thighs, so the
# inside of each sleeve was held on the THIGH, and stayed at his hips like a flap when his arms rose). Upper-body
# garments never go on a leg or foot; lower-body garments never on an arm or hand.
UPPER_ITEMS = {"Jacket", "JacketStripe", "JacketCuff", "Tee", "Tank", "LongSleeve", "Shirt", "Sleeve", "TeeHem"}
LOWER_ITEMS = {"Shorts", "ShortsPiping", "Pants", "PantsStripe", "Joggers", "Sock", "SockStripe", "KneeSleeve"}


def allowed_part(item, part):
    if item in UPPER_ITEMS:
        return "Leg" not in part and "Foot" not in part
    if item in LOWER_ITEMS:
        return "Arm" not in part and "Hand" not in part
    return True


def part_tree(obj):
    """A nearest-point search tree of one body part, in that part's own space (the rig at rest)."""
    if obj.name not in _TREES:
        _TREES[obj.name] = BVHTree.FromObject(obj, bpy.context.evaluated_depsgraph_get())
    return _TREES[obj.name]


def split_by_part(o, item, rig, parts=None):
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
    # Every part a corner is (even a little) tied to: the face may go to any of them.
    tied = []
    for v in me.vertices:
        tied.append({index[g.group] for g in v.groups if index.get(g.group) in PARTS and g.weight > 0.05})
    face_part = []
    for poly in me.polygons:
        votes = {}
        for vi in poly.vertices:
            votes[dominant[vi]] = votes.get(dominant[vi], 0) + 1
        choice = max(votes.items(), key=lambda kv: kv[1])[0]
        options = set()
        if parts and not allowed_part(item, choice):
            # (Studio 2026-12-02, arms straight out: the inside of Sumo's sleeves, which hang against his thighs at
            # rest, had gone on the THIGHS and stayed at his hips like flaps.) A face voted onto a part its garment
            # may not be held on goes to the allowed part whose body surface it lies against (one it is tied to, if
            # any; otherwise any allowed part). Every other face keeps the vote, as before.
            options = {part for part in set().union(*(tied[vi] for vi in poly.vertices)) if allowed_part(item, part)}
            if not options:
                options = {part for part in PARTS if allowed_part(item, part)}
        if len(options) == 1:
            choice = next(iter(options))
        elif len(options) > 1:
            centre = o.matrix_world @ poly.center
            best, best_d = choice, None
            for part in options:
                body = parts.get(part)
                if body is None:
                    continue
                hit = part_tree(body).find_nearest(body.matrix_world.inverted() @ centre)
                if hit[0] is not None and (best_d is None or hit[3] < best_d):
                    best, best_d = part, hit[3]
            choice = best
        face_part.append(choice)
    if parts:
        # Each corner may only bend with the parts of the pieces it belongs to (and their neighbours): see clean_weights.
        vert_parts = [set() for _ in me.vertices]
        for poly, fp in zip(me.polygons, face_part):
            for vi in poly.vertices:
                vert_parts[vi].add(fp)
        followed = follow_skin(o, item, vert_parts, parts)
        if followed:
            log("weights", o.name, "->", followed, "corners close to the skin now bend as the skin does")
        moved = clean_weights(o, item, vert_parts)
        if moved:
            log("weights", o.name, "->", moved, "corners no longer follow a far part")
    member = [{fp} for fp in face_part]
    joint_of = {}
    if parts and item in JOINT_SPLIT:
        joint_of = joint_halves(o, rig, face_part, member)
    out = {}
    for part in sorted(set().union(*member) if member else set()):
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f, m in zip(bm.faces, member) if part not in m], context="FACES")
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
        if part in joint_of:
            rigid_half(new, part, joint_of[part])
        out[new] = "%s__%s" % (item, part)
    return out


# ------------------------------------------------------------------ sleeves over a joint, in two overlapping halves
# (user 2026-12-02: "make sure they are not phasing through their close"; art/scripts/check_coach_clipping_02.py and
# renders of the game's clips: a big skin patch came out of the back of Benchamin's elbow sleeves whenever his elbows
# bent, also Squatavious's knee sleeves walking.) The coach bodies are separate parts that overlap at a joint: the upper
# arm's rounded end hides inside the forearm and swings out behind the elbow as it bends. One sleeve over the joint can
# only follow one of them, so the other came through. Built like the body instead: two halves, each moving rigidly with
# its own part and reaching JOINT_OVERLAP past the joint over the other's end, so whichever end swings out is covered.
# Where both halves cover the same place at rest, the upper half lies JOINT_LIFT further out (no flicker).
JOINT_SPLIT = {"ElbowSleeve", "KneeSleeve", "Sock", "SockStripe"}
JOINT_OVERLAP = 0.32
JOINT_LIFT = 0.012
_PARENT_END = {"LowerArm": "UpperArm", "Hand": "LowerArm", "LowerLeg": "UpperLeg", "Foot": "LowerLeg"}


def joint_halves(o, rig, face_part, member):
    """For each pair of parts the garment spans across a joint (upper A, lower B): faces up to JOINT_OVERLAP past the
    joint on either side go to both halves. Returns {part: (joint point, direction down the limb, is upper half)}."""
    present = set(face_part)
    out = {}
    mw = o.matrix_world
    centres = [mw @ p.center for p in o.data.polygons]
    for b in present:
        side = "Left" if b.startswith("Left") else "Right" if b.startswith("Right") else ""
        a = side + _PARENT_END.get(b[len(side):], "")
        if a not in present or rig.data.bones.get(b) is None or rig.data.bones.get(a) is None:
            continue
        joint = rig.matrix_world @ rig.data.bones[b].head_local
        down = (joint - rig.matrix_world @ rig.data.bones[a].head_local).normalized()
        for k, fp in enumerate(face_part):
            if fp not in (a, b):
                continue
            # (a little wider than the overlap: rigid_half then cuts each half straight across at it)
            s = (centres[k] - joint).dot(down)
            reach = JOINT_OVERLAP + 0.12
            if s < reach:
                member[k].add(a)
            if s > -reach:
                member[k].add(b)
            if s >= reach:
                member[k].discard(a)
            if s <= -reach:
                member[k].discard(b)
        out[a] = (joint, down, True)
        out[b] = (joint, down, False)
    return out


def rigid_half(new, part, spec):
    """One half: every corner follows its own part only; the upper half lifted JOINT_LIFT off the lower one where they
    both are (from the joint's upper edge of the overlap down)."""
    joint, down, upper = spec
    me = new.data
    mw = new.matrix_world
    inv = mw.inverted().to_3x3()
    # A clean straight edge, square across the limb, JOINT_OVERLAP past the joint (picking whole faces left it ragged).
    bm = bmesh.new()
    bm.from_mesh(me)
    edge_at = joint + down * (JOINT_OVERLAP if upper else -JOINT_OVERLAP)
    away = down if upper else -down
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5,
                           plane_co=mw.inverted() @ edge_at, plane_no=(inv @ away).normalized(), clear_outer=True)
    bm.to_mesh(me)
    bm.free()
    me.update()
    names = {g.index: g.name for g in new.vertex_groups}
    if new.vertex_groups.get(part) is None:
        new.vertex_groups.new(name=part)
    for v in me.vertices:
        for g in list(v.groups):
            if names.get(g.group) in PARTS:
                new.vertex_groups[names[g.group]].remove([v.index])
        new.vertex_groups[part].add([v.index], 1.0, "REPLACE")
        if upper:
            s = ((mw @ v.co) - joint).dot(down)
            lift = JOINT_LIFT * max(0.0, min(1.0, (s + JOINT_OVERLAP) / 0.08))
            if lift > 0:
                v.co = v.co + (inv @ (mw.to_3x3() @ v.normal)).normalized() * lift


# The body parts each part touches in the R15 skeleton (its parent and its children).
NEIGHBOURS = {
    "LowerTorso": {"UpperTorso", "LeftUpperLeg", "RightUpperLeg"},
    "UpperTorso": {"LowerTorso", "Head", "LeftUpperArm", "RightUpperArm"},
    "Head": {"UpperTorso"},
}
for _s in ("Left", "Right"):
    NEIGHBOURS[_s + "UpperArm"] = {"UpperTorso", _s + "LowerArm"}
    NEIGHBOURS[_s + "LowerArm"] = {_s + "UpperArm", _s + "Hand"}
    NEIGHBOURS[_s + "Hand"] = {_s + "LowerArm"}
    NEIGHBOURS[_s + "UpperLeg"] = {"LowerTorso", _s + "LowerLeg"}
    NEIGHBOURS[_s + "LowerLeg"] = {_s + "UpperLeg", _s + "Foot"}
    NEIGHBOURS[_s + "Foot"] = {_s + "LowerLeg"}


# (follow_skin) cloth this close to the skin bends exactly as the skin under it; from here to FOLLOW_FAR it blends back
# to the garment's own weights (loose cloth hangs as it was made to).
FOLLOW_NEAR, FOLLOW_FAR = 0.08, 0.20


def skin_weights_at(body, face_index, at):
    """The body part's own skin weights at `at` (its local space) on face `face_index`: its corners', the nearest
    counting most."""
    me = body.data
    if face_index is None or face_index >= len(me.polygons):
        return {}
    names = {g.index: g.name for g in body.vertex_groups}
    found, total = {}, 0.0
    for vi in me.polygons[face_index].vertices:
        k = 1.0 / ((me.vertices[vi].co - at).length + 1e-4)
        total += k
        for g in me.vertices[vi].groups:
            name = names.get(g.group)
            if name in PARTS and g.weight > 0:
                found[name] = found.get(name, 0.0) + k * g.weight
    return {n: w / total for n, w in found.items()} if total > 0 else {}


def follow_skin(obj, item, vert_parts, parts):
    """(User 2026-12-02: "make sure they are not phasing through their close"; art/scripts/check_coach_clipping_02.py
    found skin coming through in the coaches' own clips: Benchamin's arms up to 87 points in the back slaps, the
    owner's shoulders 48 in a clap.) Where cloth lies close to the skin it was given weights of its own, a little
    different from the skin's, so at a bent joint the skin passed it. A corner within FOLLOW_NEAR of the skin of its own
    pieces' parts (or a part next to them, never one its garment may not be held on) now takes that skin's weights;
    out to FOLLOW_FAR they blend back to its own. Returns how many corners changed."""
    names = {g.index: g.name for g in obj.vertex_groups}
    mw = obj.matrix_world
    changed = 0
    for v in obj.data.vertices:
        own = vert_parts[v.index]
        if not own:
            continue
        near = set(own)
        for p in own:
            near |= NEIGHBOURS.get(p, set())
        near = {p for p in near if allowed_part(item, p) and p in parts}
        world = mw @ v.co
        best = None
        for p in near:
            body = parts[p]
            local = body.matrix_world.inverted() @ world
            hit = part_tree(body).find_nearest(local)
            if hit[0] is not None and (best is None or hit[3] < best[0]):
                best = (hit[3], body, hit[2], hit[0])
        if best is None or best[0] >= FOLLOW_FAR:
            continue
        share = 1.0 if best[0] <= FOLLOW_NEAR else (FOLLOW_FAR - best[0]) / (FOLLOW_FAR - FOLLOW_NEAR)
        skin = skin_weights_at(best[1], best[2], best[3])
        if not skin:
            continue
        mine = {names[g.group]: g.weight for g in v.groups if names.get(g.group) in PARTS and g.weight > 0}
        total = sum(mine.values())
        mine = {n: w / total for n, w in mine.items()} if total > 0 else {}
        mixed = {n: (1 - share) * mine.get(n, 0.0) + share * skin.get(n, 0.0) for n in set(mine) | set(skin)}
        top = sorted(mixed.items(), key=lambda kv: -kv[1])[:4]
        total = sum(w for _, w in top)
        if total <= 1e-6:
            continue
        for g in list(v.groups):
            if names.get(g.group) in PARTS:
                obj.vertex_groups[names[g.group]].remove([v.index])
        for name, w in top:
            if w <= 1e-4:
                continue
            if obj.vertex_groups.get(name) is None:
                obj.vertex_groups.new(name=name)
                names = {g.index: g.name for g in obj.vertex_groups}
            obj.vertex_groups[name].add([v.index], w / total, "REPLACE")
        changed += 1
    return changed


def clean_weights(obj, item, vert_parts):
    """(Studio 2026-12-02, Sumo with his arms straight out: bits of jacket sleeve still hung at his hips although every
    piece sat on the right arm part.) The game keeps the clothes SKINNED: the figure's joints bend each piece by its
    corners' weights, so a sleeve corner that rests against the thigh, weighted partly to the thigh, stays at the hip.
    A corner on an ARM piece (sleeves, cuffs, and the seam where a sleeve meets the body) may only follow the parts of
    its pieces and the parts the arm part touches in the skeleton (smooth elbows and armpits stay), never a part its
    garment may not be held on; the weights left are scaled back to 1 (seam corners under Sumo's armpits followed
    the lower torso up to 54% and left a sliver hanging there). Torso corners keep their weights: a tee hem that
    stops following the thighs opened a gap over the shorts with the hips bent (sitting, squatting). Done on the whole garment before it is cut, so a corner on a seam keeps ONE set
    of weights in both pieces and the seam never opens. Returns how many corners changed."""
    names = {g.index: g.name for g in obj.vertex_groups}
    changed = 0
    for v in obj.data.vertices:
        own = vert_parts[v.index]
        if not own or not any("Arm" in p or "Hand" in p for p in own):
            continue
        keep = set(own)
        for p in own:
            if "Arm" in p or "Hand" in p:
                keep |= {q for q in NEIGHBOURS.get(p, set()) if allowed_part(item, q)}
        drop = [g.group for g in v.groups if names.get(g.group) in PARTS and names[g.group] not in keep]
        if not drop:
            continue
        changed += 1
        for gi in drop:
            obj.vertex_groups[names[gi]].remove([v.index])
        left = [(names[g.group], g.weight) for g in v.groups if names.get(g.group) in PARTS and g.weight > 0]
        total = sum(w for _, w in left)
        if total <= 1e-6:
            left, total = [(p, 1.0) for p in sorted(own)], float(len(own))
        for name, w in left:
            if obj.vertex_groups.get(name) is None:
                obj.vertex_groups.new(name=name)
            obj.vertex_groups[name].add([v.index], w / total, "REPLACE")
    return changed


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
            pieces.update(split_by_part(o, item, rig, parts))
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
