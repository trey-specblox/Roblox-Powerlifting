# One portrait per coach (front and three-quarter, large, soft studio light with shadows), for comparing with his
# turnaround sheet (References/Coach Concepts). Read-only on art/blender/CoachDressed_02.blend.
#   blender -b art/blender/CoachDressed_02.blend --python art/scripts/render_coach_portraits_02.py
# Writes D:\ClaudeScratch\portraits\<Coach>_{Front,Threequarter}.png
import math
import os

import bpy
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
OUT = r"D:\ClaudeScratch\portraits"
os.makedirs(OUT, exist_ok=True)
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")
HEADS = os.path.join(ROOT, "art", "blender", "CoachHeads_01.blend")
HD = {"__name__": "heads01_lib", "HEADS01_AS_LIBRARY": True}
exec(open(os.path.join(ROOT, "art", "scripts", "build_coach_heads_01.py"), encoding="utf-8").read(), HD)

with bpy.data.libraries.load(HEADS, link=False) as (src, dst):
    dst.objects = [n for n in src.objects if n.split("_")[0] in ORDER]
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)
heads = {}
for c in ORDER:
    rig = bpy.data.objects[c + "Rig"]
    rig.location = (0, 0, 0)
    old = bpy.data.objects.get(c + "_StandInHead")
    if old:
        old.hide_render = True
    centre = Vector((0.0, 0.0, float(rig["skeleton"]["N"]) + 0.586))
    h = HD["stand_in_head"]("GameHead_" + c, bpy.context.scene.collection)
    h.location = centre
    for o in dst.objects:
        if o.name.split("_")[0] == c:
            o.location = centre
    heads[c] = [h] + list(h.children) + [o for o in dst.objects if o.name.split("_")[0] == c]
for o in bpy.data.objects:
    if "Swap" in o.name or any(s in o.name for s in ("Fist", "Point", "ThumbsUp", "Grip")) or o.name.endswith("StandInHead"):
        o.hide_render = True

sc = bpy.context.scene
try:
    sc.render.engine = "BLENDER_EEVEE_NEXT"
except TypeError:
    try:
        sc.render.engine = "BLENDER_EEVEE"
    except TypeError:
        sc.render.engine = "BLENDER_WORKBENCH"
sc.render.film_transparent = False
if sc.world is None:
    sc.world = bpy.data.worlds.new("W")
sc.world.color = (0.55, 0.57, 0.62)
try:
    sc.world.use_nodes = True
    bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.55, 0.57, 0.62, 1)
    bg.inputs[1].default_value = 0.45
except Exception:
    pass
for name, loc, energy in (("Key", (-4, -6, 8), 380), ("Fill", (6, -4, 4), 150), ("Rim", (0, 6, 7), 220)):
    ld = bpy.data.lights.new(name, "AREA")
    ld.energy, ld.size = energy, 6
    lo = bpy.data.objects.new(name, ld)
    sc.collection.objects.link(lo)
    lo.location = loc
    lo.rotation_euler = (Vector((0, 0, 2.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
# the game's coach skin colour (the Head's own colour, Studio 2026-11-30: 198, 140, 104)
SKIN = (((198 / 255) ** 2.2), ((140 / 255) ** 2.2), ((104 / 255) ** 2.2), 1.0)
for m in bpy.data.materials:
    if "Skin" in m.name or m.name.startswith("CH_Skin"):
        m.diffuse_color = SKIN
# materials: make the preview colours real surface colours with a little sheen
for m in bpy.data.materials:
    try:
        m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = m.diffuse_color
        bsdf.inputs["Roughness"].default_value = 0.55
    except Exception:
        pass
bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
floor = bpy.context.active_object
fm = bpy.data.materials.new("Floor")
fm.diffuse_color = (0.42, 0.44, 0.48, 1)
floor.data.materials.append(fm)

cd = bpy.data.cameras.new("PCam")
cd.type = "ORTHO"
cam = bpy.data.objects.new("PCam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = 1000, 1400
# FIXED cameras per coach (the same for every version, so before and after line up): the frame's height in studs
FRAME = {"Owner": 7.0, "Squatavious": 5.6, "Benchamin": 7.2, "Sumo": 7.2}
VIEWS = {"Front": (0, -1, 0.0), "Left": (1, 0, 0.0), "Back": (0, 1, 0.0), "Threequarter": (-0.8, -1, 0.15)}
coach_objs = {c: [o for o in bpy.data.objects if o.name.startswith(c + "_") or o.name == c + "Rig"] + heads[c]
              for c in ORDER}
original = {o.name: o.hide_render for objs in coach_objs.values() for o in objs}
TAG = os.environ.get("PORTRAIT_TAG", "Before")
for c in ORDER:
    for k, objs in coach_objs.items():
        for o in objs:
            o.hide_render = True if k != c else original[o.name]
    f = FRAME[c]
    mid = Vector((0, 0, f * 0.47))
    cd.ortho_scale = f * 1000 / 1400 * 1.4 if False else f
    for view, d in VIEWS.items():
        cam.location = mid + Vector(d).normalized() * 40
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%s_%s.png" % (TAG, c, view))
        bpy.ops.render.render(write_still=True)
print("[Portraits02] done", sc.render.engine, flush=True)
