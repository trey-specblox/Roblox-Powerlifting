"""Elbow and knee close-ups (front, back, outer side) of every build in a GeneratedBodies_02-layout file.
blender -b <file>.blend --python art/scripts/render_generated_elbows_02.py -- <out folder> [tag]"""
import os, sys, math
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
out = args[0] if args else r"D:\ClaudeScratch\genmesh\elbows"
tag = args[1] if len(args) > 1 else ""
os.makedirs(out, exist_ok=True)
scene = bpy.context.scene
ORDER = ["Skinny", "SkinnyFat", "Fat", "Fit", "Muscular", "BigBuff"]
SP = 4.6
for c in bpy.data.collections:
    if c.name == "Preview":
        for o in c.objects:
            o.hide_render = True
mat = bpy.data.materials.new("SkinE"); mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.80, 0.58, 0.44, 1); bsdf.inputs["Roughness"].default_value = 0.5
for o in bpy.data.objects:
    if o.type == "MESH":
        o.data.materials.clear(); o.data.materials.append(mat)
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
w = bpy.data.worlds.new("W"); scene.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.30, 0.33, 0.38, 1); bg.inputs[1].default_value = 0.4
for nm, rot, en in [("Key", (45, 0, -30), 3.5), ("Back", (60, 0, 160), 2.5), ("Fill", (80, 0, 70), 0.8)]:
    ld = bpy.data.lights.new(nm, "SUN"); ld.energy = en
    lo = bpy.data.objects.new(nm, ld); lo.rotation_euler = [math.radians(a) for a in rot]
    scene.collection.objects.link(lo)
cd = bpy.data.cameras.new("Cam"); cd.type = "ORTHO"; cd.ortho_scale = 2 * SP * 1.0
cam = bpy.data.objects.new("Cam", cd); scene.collection.objects.link(cam); scene.camera = cam
scene.render.resolution_x, scene.render.resolution_y = 2400, 800
mid = (len(ORDER) - 1) * SP / 2
cd.ortho_scale = len(ORDER) * SP


def shoot(name, loc, look):
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, tag + name)
    bpy.ops.render.render(write_still=True)
    print("render", name, flush=True)


# arms band (elbows at z 3.29) and legs band (knees at z 1.0), front and back
scene.render.resolution_y = 700
cd.ortho_scale = len(ORDER) * SP
shoot("Elbows_Front.png", (mid, -40, 3.3), (mid, 0, 3.3))
shoot("Elbows_Back.png", (mid, 40, 3.3), (mid, 0, 3.3))
shoot("Knees_Front.png", (mid, -40, 1.1), (mid, 0, 1.1))
