"""Close-ups: each new build (GeneratedBodies_02.blend) beside the live body of the same build, three-quarter view,
contrasty light. blender -b art/blender/GeneratedBodies_02.blend --python <this> -- <out folder>
Writes <out>/Gen02_Close_<Build>.png and Gen02_Close_All.png (new row over live row, three-quarter)."""
import os, sys, math
import bpy
from mathutils import Vector

out = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else r"D:\Powerlifting Roblox\art\previews\GeneratedBodies02"
os.makedirs(out, exist_ok=True)
scene = bpy.context.scene
ORDER = ["Skinny", "SkinnyFat", "Fat", "Fit", "Muscular", "BigBuff"]
SP = 4.6
for o in bpy.data.collections["Preview"].objects:
    o.hide_render = not o.name.endswith("_Head")
live = r"D:\Powerlifting Roblox\art\blender\CartoonBodies_05.blend"
with bpy.data.libraries.load(live) as (src, dst):
    dst.objects = [n for n in src.objects if n.startswith("Body05_") and not n.endswith("_Field")]
lc = bpy.data.collections.new("Live"); scene.collection.children.link(lc)
for o in dst.objects:
    if o is not None:
        lc.objects.link(o)
        o.location.y += 7.0          # live row behind the new row
mat = bpy.data.materials.new("Skin2"); mat.use_nodes = True
bsdf = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
bsdf.inputs["Base Color"].default_value = (0.80, 0.58, 0.44, 1); bsdf.inputs["Roughness"].default_value = 0.5
for o in bpy.data.objects:
    if o.type == "MESH" and o.name.startswith("Body05_") and not o.name.endswith("_Head"):
        o.data.materials.clear(); o.data.materials.append(mat)
eng = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in eng else "BLENDER_EEVEE"
w = bpy.data.worlds.new("W"); scene.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.30, 0.33, 0.38, 1); bg.inputs[1].default_value = 0.35
for nm, rot, en in [("Key", (45, 0, -50), 4.0), ("Fill", (70, 0, 50), 0.6), ("Rim", (110, 0, 160), 2.5)]:
    ld = bpy.data.lights.new(nm, "SUN"); ld.energy = en
    lo = bpy.data.objects.new(nm, ld); lo.rotation_euler = [math.radians(a) for a in rot]
    scene.collection.objects.link(lo)
cd = bpy.data.cameras.new("Cam"); cd.lens = 60
cam = bpy.data.objects.new("Cam", cd); scene.collection.objects.link(cam); scene.camera = cam


def shoot(name, loc, look, res):
    scene.render.resolution_x, scene.render.resolution_y = res
    cam.location = loc
    cam.rotation_euler = (Vector(look) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out, name)
    bpy.ops.render.render(write_still=True)
    print("render", name, flush=True)


for i, b in enumerate(["Fit", "Muscular", "BigBuff", "Fat"]):
    x = ORDER.index(b) * SP
    shoot("Gen02_Close_%s.png" % b, (x + 5.5, -8.5, 4.4), (x + 0.4, 0.5, 3.2), (1200, 1100))
