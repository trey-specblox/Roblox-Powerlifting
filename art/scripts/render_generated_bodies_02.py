"""Quick look renders of GeneratedBodies_02.blend (the six builds on our skeleton) next to the LIVE bodies.
blender -b art/blender/GeneratedBodies_02.blend --python art/scripts/render_generated_bodies_02.py -- <out folder>
Writes <out>/Gen02_Front.png, Gen02_Side.png, Gen02_Threequarter.png, Gen02_vs_Live.png (live from
art/blender/CartoonBodies_05.blend, appended)."""
import os, sys, math
import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else r"D:\Powerlifting Roblox\art\previews\GeneratedBodies02"
os.makedirs(out, exist_ok=True)
scene = bpy.context.scene
ORDER = ["Skinny", "SkinnyFat", "Fat", "Fit", "Muscular", "BigBuff"]
SP = 4.6

pv = bpy.data.collections.get("Preview")
for o in pv.objects:
    o.hide_render = not o.name.endswith("_Head")
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
w = bpy.data.worlds.new("W"); scene.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.36, 0.40, 0.47, 1); bg.inputs[1].default_value = 0.8
for nm, rot, en in [("Key", (50, 0, -40), 4.5), ("Fill", (75, 0, 45), 0.9), ("Rim", (115, 0, 170), 2.2)]:
    ld = bpy.data.lights.new(nm, "SUN"); ld.energy = en
    lo = bpy.data.objects.new(nm, ld); lo.rotation_euler = [math.radians(a) for a in rot]
    scene.collection.objects.link(lo)
cd = bpy.data.cameras.new("Cam"); cd.type = "ORTHO"
cam = bpy.data.objects.new("Cam", cd); scene.collection.objects.link(cam); scene.camera = cam


def shoot(name, loc, look, scale, res=(2200, 900)):
    scene.render.resolution_x, scene.render.resolution_y = res
    cd.ortho_scale = scale
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, name)
    bpy.ops.render.render(write_still=True)
    print("render", name, flush=True)


mid = (len(ORDER) - 1) * SP / 2
shoot("Gen02_Front.png", (mid, -60, 3.0), (mid, 0, 3.0), 28.5)
shoot("Gen02_Threequarter.png", (mid + 38, -48, 9), (mid, 0, 2.9), 30)
# side: each body turned 90 degrees in place
for b in ORDER:
    for o in bpy.data.objects:
        if o.name.startswith("Body05_%s" % b) and o.type == "MESH":
            o["x0"] = o.location.x
side_objs = [o for o in bpy.data.objects if o.name.startswith("Body05_") and o.type == "MESH"]
for o in side_objs:
    piv = Vector((o.location.x, 0, 0))
    o.rotation_euler.z = math.radians(-90)
shoot("Gen02_Side.png", (mid, -60, 3.0), (mid, 0, 3.0), 28.5)
for o in side_objs:
    o.rotation_euler.z = 0
# live bodies for comparison, one row behind (appended)
live = r"D:\Powerlifting Roblox\art\blender\CartoonBodies_05.blend"
with bpy.data.libraries.load(live) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith("Body05_") and not n.endswith("_Field")]
coll = bpy.data.collections.new("Live"); scene.collection.children.link(coll)
for o in dst.objects:
    if o is None:
        continue
    coll.objects.link(o)
    o.location.z -= 6.6
shoot("Gen02_vs_Live.png", (mid, -60, -0.3), (mid, 0, -0.3), 29, (2200, 1800))
