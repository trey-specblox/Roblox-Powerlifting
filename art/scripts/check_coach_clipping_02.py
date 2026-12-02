# SKIN THROUGH THE CLOTHES, on what the GAME really uses (user 2026-12-02: "Run test with the other coaches make sure
# they are not phasing through their close like the gym owners"). READ-ONLY.
#
# For each coach: imports the uploaded body GLB and clothes GLB (art/exports, the files materials.json lists for the ids
# in ClothesConfig), keeps the clothes SKINNED to the body's skeleton (the game bends them by their weights), and poses
# both with the game's coach animations (art/animations, posed as Roblox does: gear_fit_03.pose_rig), several moments of
# each clip. A skin point counts as COVERED when, at rest, a ray out along its normal meets a clothes piece of its own
# body part or a part next to it within REACH. In a pose, a covered point whose ray no longer meets them is THROUGH.
#
#   blender -b --factory-startup --python art/scripts/check_coach_clipping_02.py -- <out dir> [Coach,Coach,...]
# Prints per coach and pose the points through, by body part, and writes <out>/clipping_<coach>.json.
import json
import os
import sys

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
EXPORTS = os.path.join(ROOT, "art", "exports")
args = sys.argv[sys.argv.index("--") + 1:]
OUT = args[0]
os.makedirs(OUT, exist_ok=True)
G = {"__name__": "gear_fit_03"}
exec(open(os.path.join(SCRIPTS, "gear_fit_03.py"), encoding="utf-8").read(), G)
pose_rig, read_anim, rest_rig = G["pose_rig"], G["read_anim"], G["rest_rig"]

# The files the game uses (ClothesConfig.Bodies, 2026-12-02); override with CLIP_CLOTHES_<Coach>=<file>.
FILES = {
    "Owner": ("CoachBody02_Owner.glb", "CoachClothes08_Owner.glb", ""),
    "Squatavious": ("CoachBody02_Squatavious.glb", "CoachClothes04_Squatavious.glb", "_Squatavious"),
    "Benchamin": ("CoachBody02_Benchamin.glb", "CoachClothes06_Benchamin.glb", "_Benchamin"),
    "Sumo": ("CoachBody02_Sumo.glb", "CoachClothes08_Sumo.glb", "_Sumo"),
}
COACHES = args[1].split(",") if len(args) > 1 else list(FILES)
REACH = 0.3
COVER = {"UpperTorso": {"UpperTorso", "LowerTorso"}, "LowerTorso": {"LowerTorso", "UpperTorso"}}
SAMPLES = 6  # moments per clip (evenly through it, plus the most bent one)
SKIN_PARTS = ["LowerTorso", "UpperTorso"] + [s + p for s in ("Left", "Right") for p in
                                              ("UpperArm", "LowerArm", "UpperLeg", "LowerLeg", "Foot")]
NEIGHBOURS = {"LowerTorso": {"UpperTorso", "LeftUpperLeg", "RightUpperLeg"},
              "UpperTorso": {"LowerTorso", "LeftUpperArm", "RightUpperArm"}}
for _s in ("Left", "Right"):
    NEIGHBOURS[_s + "UpperArm"] = {"UpperTorso", _s + "LowerArm"}
    NEIGHBOURS[_s + "LowerArm"] = {_s + "UpperArm", _s + "Hand"}
    NEIGHBOURS[_s + "UpperLeg"] = {"LowerTorso", _s + "LowerLeg"}
    NEIGHBOURS[_s + "LowerLeg"] = {_s + "UpperLeg", _s + "Foot"}
    NEIGHBOURS[_s + "Foot"] = {_s + "LowerLeg"}


def clips(suffix):
    names = ["Chalk_Coach_Talk", "Chalk_Coach_Back", "MeetEnd_Coach_TalkPat" + suffix, "MeetEnd_Coach_WalkTalk" + suffix,
             "Entrance_Walk_Swagger", "Emote_ChalkClap"]
    return [n for n in names if os.path.exists(os.path.join(G["ANIMS"], n + ".rbxmx"))]


def moments(name):
    frames = read_anim(name)
    if not frames:
        return []
    picks = {round(frames[int(i * (len(frames) - 1) / max(SAMPLES - 1, 1))][0], 3) for i in range(SAMPLES)}
    best, bt = -1.0, 0.0
    for t, poses in frames:
        s = sum(m.to_quaternion().angle for p, m in poses.items() if p in G["PARTS"])
        if s > best:
            best, bt = s, t
    picks.add(round(bt, 3))
    return sorted(picks)


def load(coach):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    body_file, clothes_file, _ = FILES[coach]
    clothes_file = os.environ.get("CLIP_CLOTHES_" + coach, clothes_file)
    bpy.ops.import_scene.gltf(filepath=os.path.join(EXPORTS, body_file))
    body_objs = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=clothes_file if os.path.isabs(clothes_file) else os.path.join(EXPORTS, clothes_file))
    rigs = [o for o in bpy.data.objects if o.type == "ARMATURE"]
    rig = next(o for o in rigs if o in body_objs)
    for o in bpy.data.objects:
        if o.type == "MESH":
            for m in o.modifiers:
                if m.type == "ARMATURE":
                    m.object = rig
            if o.parent in rigs and o.parent is not rig:
                mw = o.matrix_world.copy()
                o.parent = rig
                o.matrix_world = mw
    for extra in rigs:
        if extra is not rig:
            bpy.data.objects.remove(extra, do_unlink=True)
    skin = [o for o in bpy.data.objects if o.type == "MESH" and o in body_objs and o.name.split(".")[0] in SKIN_PARTS]
    cloth = [o for o in bpy.data.objects if o.type == "MESH" and o not in body_objs and "__" in o.name]
    return rig, skin, cloth


def evaluated(o):
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    me = ev.to_mesh()
    V = [o.matrix_world @ v.co for v in me.vertices]
    N = [(o.matrix_world.to_3x3() @ v.normal).normalized() for v in me.vertices]
    F = [tuple(p.vertices) for p in me.polygons]
    ev.to_mesh_clear()
    return V, N, F


def trees(cloth):
    by_part = {}
    for o in cloth:
        V, _n, F = evaluated(o)
        by_part.setdefault(o.name.split("__")[-1].split(".")[0], []).append((V, F))
    out = {}
    for part in SKIN_PARTS:
        V, F = [], []
        # (only the clothes made to cover this part, the torso's two parts together: a bare arm hanging beside a tank
        # top is not "covered" by it, and lifting the arm is no poke)
        for p in COVER.get(part, {part}):
            for v, f in by_part.get(p, []):
                k = len(V)
                V += v
                F += [tuple(i + k for i in t) for t in f]
        out[part] = BVHTree.FromPolygons(V, F) if F else None
    return out


def inside(tree, p, n):
    if tree is None:
        return False
    hit = tree.ray_cast(p + n * 0.002, n, REACH)
    return hit[0] is not None


def check(coach):
    rig, skin, cloth = load(coach)
    rest_rig(rig)
    t0 = trees(cloth)
    covered = {}
    for o in skin:
        part = o.name.split(".")[0]
        V, N, _f = evaluated(o)
        covered[o.name] = [i for i in range(len(V)) if inside(t0[part], V[i], N[i])]
    total = sum(len(v) for v in covered.values())
    print("[Clip] %s: %d skin points covered at rest" % (coach, total), flush=True)
    report = {"coach": coach, "covered": total, "poses": []}
    for clip in clips(FILES[coach][2]):
        for t in moments(clip):
            pose_rig(rig, G["anim_at"](clip, t))
            tp = trees(cloth)
            through, worst = {}, 0
            for o in skin:
                part = o.name.split(".")[0]
                V, N, _f = evaluated(o)
                bad = [i for i in covered[o.name] if not inside(tp[part], V[i], N[i])]
                if bad:
                    through[part] = len(bad)
            n = sum(through.values())
            report["poses"].append({"clip": clip, "t": t, "through": n, "parts": through})
            print("[Clip] %s %s t=%.2f: %d through %s" % (coach, clip, t, n, through), flush=True)
    rest_rig(rig)
    with open(os.path.join(OUT, "clipping_%s.json" % coach), "w") as f:
        json.dump(report, f, indent=1)
    worst = sorted(report["poses"], key=lambda p: -p["through"])[:3]
    print("[Clip] %s WORST %s" % (coach, [(w["clip"], w["t"], w["through"]) for w in worst]), flush=True)


for c in COACHES:
    check(c)
print("[Clip] done", flush=True)
