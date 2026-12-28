"""The loading screen's bar: our own Barbell_02, from empty (20 kg) to eight red plates a side and collars (425 kg).
Frame 0 = the empty bar; then two frames for every pair of plates (sliding on, in place), then two for the
collars. 19 frames of 1024 x 200, five to a sheet: Roblox shrinks every picture to 1024 across (measured in Studio 2026-12-26), so
one big sheet came out half the size and its frames in the wrong places.

    blender.exe -b --gpu-backend opengl art/blender/Barbell_02.blend --python art/scripts/render_loading_barbell_01.py -- <work folder> [frame ...]
    python art/scripts/render_loading_barbell_01.py <work folder>          puts the frames together: art/ui/loading/loading_barbell_1..4.png
"""
import sys, os, math
W, H, PAIRS = 1024, 200, 8
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "loading", "loading_barbell_%d.png")
try:
    import bpy
except ImportError:
    from PIL import Image
    for s in range(4):
        sheet = Image.new("RGBA", (W, H * 5), (0, 0, 0, 0))
        for n in range(s * 5, min(s * 5 + 5, 2 * PAIRS + 3)):
            sheet.paste(Image.open(f"{sys.argv[1]}/bar_{n:02d}.png").convert("RGBA"), (0, n % 5 * H))
        sheet.save(OUT % (s + 1), optimize=True)
    sys.exit()
from mathutils import Vector
args = sys.argv[sys.argv.index("--") + 1:]
sc = bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in ("CAMERA", "LIGHT"): bpy.data.objects.remove(o, do_unlink=True)
plate, collar = bpy.data.objects["Plate_25"], bpy.data.objects["Collar_Lock"]
for o in bpy.data.objects:
    if o.name.startswith(("Plate", "Collar")): o.hide_render = True
X0, STEP = plate.matrix_world.translation.x, .1235
def pair(src, dx, name):
    made = []
    for side in (0, 1):
        o = src.copy(); o.name = name; sc.collection.objects.link(o); o.hide_render = False
        m = src.matrix_world.copy(); m.translation.x += dx
        if side:
            from mathutils import Matrix
            m = Matrix.Rotation(math.pi, 4, "Z") @ m
        o.parent = None; o.matrix_world = m; made.append(o)
    return made
w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True
next(n for n in w.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (.55, .62, .8, 1)
for at, e, s, c in (((3, -9, 9), 900, 6, (1, 1, 1)), ((-7, -6, 3), 500, 4, (.75, .85, 1)), ((7, 6, 5), 900, 5, (1, .85, .6)), ((-7, 6, 5), 900, 5, (1, .85, .6))):
    l = bpy.data.lights.new("l", "AREA"); l.energy, l.size, l.color = e, s, c
    o = bpy.data.objects.new("l", l); o.location = at; o.rotation_euler = (-Vector(at)).to_track_quat("-Z", "Y").to_euler(); sc.collection.objects.link(o)
cam = bpy.data.cameras.new("c"); co = bpy.data.objects.new("c", cam); sc.collection.objects.link(co); sc.camera = co
cam.type = "ORTHO"; cam.ortho_scale = 10.3
a, p = math.radians(13), math.radians(1.5)
co.location = Vector((math.sin(a) * math.cos(p), -math.cos(a) * math.cos(p), math.sin(p))) * 20
co.rotation_euler = (-co.location).to_track_quat("-Z", "Y").to_euler()
sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = True
sc.render.film_transparent = True; sc.render.resolution_x, sc.render.resolution_y = W, H
sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
want = [int(v) for v in args[1:]] or range(2 * PAIRS + 3)
for n in want:
    made = []
    done = min(n // 2, PAIRS)
    for i in range(done): made += pair(plate, i * STEP, "p")
    if n % 2 == 1 and n < 2 * PAIRS: made += pair(plate, (done * STEP + (4.86 - X0)) / 2 + .12, "p")
    if n > 2 * PAIRS:
        home = X0 + (PAIRS - .5) * STEP + .15 - collar.matrix_world.translation.x
        made += pair(collar, home + (.16 if n == 2 * PAIRS + 1 else 0), "c")
    sc.render.filepath = f"{args[0]}/bar_{n:02d}.png"; bpy.ops.render.render(write_still=True)
    for o in made: bpy.data.objects.remove(o, do_unlink=True)
