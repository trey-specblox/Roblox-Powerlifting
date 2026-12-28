"""The loading screen's looping bar (user 2026-12-26: "the bar keeps adding reds, n then resets back to no reds ... make it
smooth, not choppy"): the empty Barbell_02, and one red plate for each side, as separate pictures the screen slides about
itself, every frame. The camera has no perspective, so a plate sliding along the bar is the same picture moved.
One sheet of 1024 x 400: the bar in the top half, the left and right plate in the bottom half (each where it stands in place).

    blender.exe -b --gpu-backend opengl art/blender/Barbell_02.blend --python art/scripts/render_loading_loop_01.py -- <work folder>
    python art/scripts/render_loading_loop_01.py <work folder>          puts the sheet together and prints its numbers
"""
import sys, os, math, json
W, H = 1024, 200
OUT = os.path.join(os.path.dirname(__file__), "..", "ui", "loading", "loading_loop_02.png")
try:
    import bpy
except ImportError:
    from PIL import Image
    d = sys.argv[1]
    info = json.load(open(d + "/loop.json"))
    sheet = Image.new("RGBA", (W, H * 2), (0, 0, 0, 0))
    sheet.paste(Image.open(d + "/loop_bar.png").convert("RGBA"), (0, 0))
    x = 8
    for side in ("left", "right"):
        im = Image.open(f"{d}/loop_{side}.png").convert("RGBA")
        l, t, r, b = im.getbbox()
        l, t, r, b = max(l - 2, 0), max(t - 2, 0), min(r + 2, W), min(b + 2, H)
        sheet.paste(im.crop((l, t, r, b)), (x, H + t))
        info[side] = {"sheet": [x, H + t], "size": [r - l, b - t], "at": [l, t], "hub": info[side]}
        x += r - l + 12
    # (the lamps wash the red out to pink: a deep plate red again, the white words left alone)
    px = sheet.load()
    for y in range(H, 2 * H):
        for i in range(x):
            r, g, b, a = px[i, y]
            if a and r - max(g, b) > 40:
                px[i, y] = (round(r * .94), round(g * .5), round(b * .5), a)
    sheet.save(OUT, optimize=True)
    print(json.dumps(info, indent=1))
    sys.exit()
from mathutils import Vector, Matrix
from bpy_extras.object_utils import world_to_camera_view
args = sys.argv[sys.argv.index("--") + 1:]
sc = bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in ("CAMERA", "LIGHT"): bpy.data.objects.remove(o, do_unlink=True)
plate = bpy.data.objects["Plate_25"]
bar = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith(("Plate", "Collar")) and not o.hide_render]
for o in bpy.data.objects:
    if o.name.startswith(("Plate", "Collar")): o.hide_render = True
m = plate.matrix_world.copy(); xs = [(m @ Vector(c)).x for c in plate.bound_box]
right = plate.copy(); left = plate.copy()
for o, mat in ((right, m), (left, Matrix.Rotation(math.pi, 4, "Z") @ m)):
    sc.collection.objects.link(o); o.parent = None; o.matrix_world = mat; o.hide_render = True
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
sc.render.engine = "CYCLES"; sc.cycles.samples = 48; sc.cycles.use_denoising = True
sc.render.film_transparent = True; sc.render.resolution_x, sc.render.resolution_y = W, H
sc.view_settings.view_transform = "Standard"; sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"
bpy.context.view_layer.update()
def px(x):
    v = world_to_camera_view(sc, co, Vector((x, m.translation.y, m.translation.z)))
    return [round(v.x * W, 2), round((1 - v.y) * H, 2)]
end = max((o.matrix_world @ Vector(c)).x for o in bar for c in o.bound_box)
# hub: where the plate's face towards the camera meets the bar (the right one's outer face, the left one's inner face)
info = {"right": px(max(xs)), "left": px(-min(xs)), "step": [round(q - r, 3) for q, r in zip(px(.1235), px(0))],
        "end": {"right": px(end), "left": px(-end)}}
json.dump(info, open(args[0] + "/loop.json", "w"))
def shot(name, show):
    for o in bar + [left, right]: o.hide_render = o not in show
    sc.render.filepath = f"{args[0]}/loop_{name}.png"; bpy.ops.render.render(write_still=True)
shot("bar", bar); shot("left", [left]); shot("right", [right])
