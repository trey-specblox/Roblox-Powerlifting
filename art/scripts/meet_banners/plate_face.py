# One plate face-on (the game's own Barbell_02 plate), transparent background, for the faded banner rows.
import bpy, sys, math
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
name, out = a[0], a[1]
sc = bpy.context.scene
for o in bpy.data.objects:
    if o.type == "MESH": o.hide_render = True
src = bpy.data.objects["Plate_" + name]
o = src.copy(); o.data = src.data; sc.collection.objects.link(o); o.hide_render = False
o.location = (0, 0, 0); o.rotation_euler = (math.radians(18), 0, 0)
for ob in list(bpy.data.objects):
    if ob.type in ("LIGHT", "CAMERA"): bpy.data.objects.remove(ob)
def light(n, loc, e, size):
    ld = bpy.data.lights.new(n, "AREA"); ld.energy = e; ld.size = size
    lo = bpy.data.objects.new(n, ld); sc.collection.objects.link(lo); lo.location = loc
    lo.rotation_euler = (Vector((0, 0, 0)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
light("Key", (5, -2.5, 2.5), 500, 3); light("Fill", (5, 2.5, -1.5), 150, 4)
cd = bpy.data.cameras.new("C"); cd.type = "ORTHO"; cd.ortho_scale = 2.06
cam = bpy.data.objects.new("C", cd); sc.collection.objects.link(cam); sc.camera = cam
cam.location = (6, 0, 0); cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
w = sc.world or bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True
bg = next(n for n in w.node_tree.nodes if n.type == "BACKGROUND"); bg.inputs[1].default_value = 0.5
sc.render.engine = "CYCLES"; sc.cycles.device = "CPU"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.film_transparent = True; sc.render.resolution_x = 1000; sc.render.resolution_y = 1000
sc.view_settings.view_transform = "Standard"; sc.render.filepath = out
bpy.ops.render.render(write_still=True)
