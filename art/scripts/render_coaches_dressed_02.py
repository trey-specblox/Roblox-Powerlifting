# Pictures of the four redesigned coaches dressed (coach personality redesign, 2026-11-30): the coach rigs, bodies and
# the outfit pieces shown in art/blender/CoachClothes_02.blend (build_coach_clothes_01.py, COACHCLOTHES_OWNER=1), with
# each coach's head pieces from art/blender/CoachHeads_01.blend (head space) placed on his stand-in head. Read-only
# (nothing saved).
#   blender -b art/blender/CoachClothes_02.blend --python art/scripts/render_coaches_dressed_02.py
# Writes art/previews/CoachDressed02_{Front,Threequarter,Back,Side}.png (backface culling on, as Roblox draws).
import math
import os

import bpy
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
PREVIEWS = os.path.join(ROOT, "art", "previews")
HEADS = os.path.join(ROOT, "art", "blender", "CoachHeads_01.blend")
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")
LABEL = {"Owner": "Gym Owner", "Squatavious": "Coach Squatavious", "Benchamin": "Coach Benchamin", "Sumo": "Coach Sumo"}
SPACING = 4.8

with bpy.data.libraries.load(HEADS, link=False) as (src, dst):
    dst.objects = [n for n in src.objects if n.split("_")[0] in ORDER]
for o in dst.objects:
    bpy.context.scene.collection.objects.link(o)

x_of = {}
for i, c in enumerate(ORDER):
    rig = bpy.data.objects[c + "Rig"]
    rig.location = (i * SPACING, 0, 0)
    x_of[c] = i * SPACING
bpy.context.view_layer.update()
# the game's head (build_coach_heads_01's stand-in for it: 1.2 rounded, eyes and mouth marked), centred where the game
# puts it: 0.586 above the neck joint (the Head's NeckRigAttachment, Studio 2026-11-30)
HD = {"__name__": "heads01_lib", "HEADS01_AS_LIBRARY": True}
exec(open(os.path.join(ROOT, "art", "scripts", "build_coach_heads_01.py"), encoding="utf-8").read(), HD)
for c in ORDER:
    old = bpy.data.objects.get(c + "_StandInHead")
    if old:
        old.hide_render = True
    rig = bpy.data.objects[c + "Rig"]
    centre = Vector((x_of[c], 0.0, float(rig["skeleton"]["N"]) + 0.586))
    head = HD["stand_in_head"]("GameHead_" + c, bpy.context.scene.collection)
    head.location = centre
    head.name = c + "_GameHead"
    for ch in head.children:
        ch.name = c + "_GameHead_" + ch.name.split("_")[-1]
    for o in dst.objects:
        if o.name.split("_")[0] == c:
            o.location = centre
    dst.objects.append(head)
for o in bpy.data.objects:            # only the dressed coaches and their heads
    if o.type == "MESH" and o.name.split("_")[0] not in ORDER:
        o.hide_render = True
    if "Swap" in o.name or any(s in o.name for s in ("Fist", "Point", "ThumbsUp", "Grip")):
        o.hide_render = True

sc = bpy.context.scene
sc.render.engine = "BLENDER_WORKBENCH"
sh = sc.display.shading
sh.light, sh.color_type, sh.show_backface_culling, sh.show_cavity = "STUDIO", "MATERIAL", True, True
if sc.world is None:
    sc.world = bpy.data.worlds.new("W")
sc.world.color = (0.16, 0.17, 0.2)
cd = bpy.data.cameras.new("DressCam")
cd.type = "ORTHO"
cam = bpy.data.objects.new("DressCam", cd)
sc.collection.objects.link(cam)
sc.camera = cam
labels = []
for c in ORDER:
    cu = bpy.data.curves.new("Label_" + c, "FONT")
    cu.body, cu.align_x, cu.size = LABEL[c], "CENTER", 0.34
    o = bpy.data.objects.new("Label_" + c, cu)
    sc.collection.objects.link(o)
    o.location, o.rotation_euler = (x_of[c], -1.8, -0.4), (math.radians(90), 0, 0)
    labels.append(o)
mid = Vector((1.5 * SPACING, 0, 2.9))


def shoot(name, d, scale=21.0, res=(2400, 1150)):
    cd.ortho_scale = scale
    sc.render.resolution_x, sc.render.resolution_y = res
    cam.location = mid + Vector(d).normalized() * 40
    cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(PREVIEWS, "CoachDressed02_%s.png" % name)
    bpy.ops.render.render(write_still=True)


for view, d in {"Front": (0, -1, 0.04), "Threequarter": (-0.8, -1, 0.18), "Back": (0, 1, 0.04)}.items():
    for lab in labels:
        lab.hide_render = view == "Back"
    shoot(view, d)
for lab in labels:
    lab.hide_render = True
for c in ORDER:                       # side: each coach turned to show his left side
    bpy.data.objects[c + "Rig"].rotation_euler = (0, 0, math.radians(90))
    for o in dst.objects:
        if o.name.split("_")[0] == c:
            p = o.location - Vector((x_of[c], 0, 0))
            o.location = Vector((x_of[c] - p.y, p.x, p.z))
            o.rotation_euler = (0, 0, math.radians(90))
shoot("Side", (0, -1, 0.04))
print("[Dressed02] done", flush=True)
