"""
PICTURES OF THE NEW CRATE LOOKS (make_crate_looks_01.py) on a real lifter: the game's own 83 kg body and its own worn gear, read out of
a Studio play test (2027-01-01) into one file: piece -> points (studs x 2000), triangles with picture places (x 4000), colour.
The head is a stand-in of the same size (Roblox does not let a play test read it).
Run: blender -b --gpu-backend opengl --python art/scripts/render_crate_looks_01.py -- <lifter.json> <out folder> <front|back|close|pieces (each alone)|icons (the item pictures)> <theme ...>
"""
import json, math, os, sys
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
LIFTER, OUT, VIEW, *KEYS = sys.argv[sys.argv.index("--") + 1:]
LOOKS = os.path.join(ROOT, "art", "ui", "cratelooks")
THEMES = json.load(open(os.path.join(LOOKS, "themes.json")))
GEAR = json.load(open(LIFTER))
SKIN = (234, 184, 146)
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
    try:
        scene.render.engine = engine
        break
    except TypeError:
        pass
scene.render.film_transparent = True
scene.view_settings.view_transform = "Standard"
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
world = bpy.data.worlds.new("W")
scene.world = world
world.use_nodes = True
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.42, 0.43, 0.47, 1)


def sun(turn, power, colour=(1, 1, 1)):
    lamp = bpy.data.lights.new("Sun", "SUN")
    lamp.energy, lamp.color, lamp.angle = power, colour, 0.15
    one = bpy.data.objects.new("Sun", lamp)
    one.rotation_euler = [math.radians(a) for a in turn]
    scene.collection.objects.link(one)


flip = 180 if VIEW == "back" else 0
sun((50, 0, -36 + flip), 2.9)
sun((64, 0, 52 + flip), 1.1, (1.0, 0.94, 0.86))
sun((-62, 0, 20 + flip), 2.2, (0.85, 0.94, 1.0))


def linear(rgb):
    return [((q / 255 + 0.055) / 1.055) ** 2.4 if q > 10 else q / 255 / 12.92 for q in rgb] + [1]


def plain(rgb, rough=0.7):
    mat = bpy.data.materials.new("Plain")
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = linear(rgb)
    node.inputs["Roughness"].default_value = rough
    return mat


def pictured(start, glow):
    mat = bpy.data.materials.new("Look")
    mat.use_nodes = True
    tree = mat.node_tree
    node = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    for kind, into in (("colour", "Base Color"), ("metal", "Metallic"), ("rough", "Roughness")):
        if not os.path.isfile(os.path.join(LOOKS, "%s_%s.png" % (start, kind))):
            continue
        image = tree.nodes.new("ShaderNodeTexImage")
        image.image = bpy.data.images.load(os.path.join(LOOKS, "%s_%s.png" % (start, kind)))
        if kind != "colour":
            image.image.colorspace_settings.name = "Non-Color"
        else:
            base = image
        tree.links.new(image.outputs[0], node.inputs[into])
    if glow:
        image, power = tree.nodes.new("ShaderNodeTexImage"), tree.nodes.new("ShaderNodeMath")
        image.image = bpy.data.images.load(os.path.join(LOOKS, start + "_glow.png"))
        image.image.colorspace_settings.name = "Non-Color"
        power.operation, power.inputs[1].default_value = "MULTIPLY", 0.9
        tree.links.new(image.outputs[0], power.inputs[0])
        tree.links.new(base.outputs[0], node.inputs["Emission Color"])
        tree.links.new(power.outputs[0], node.inputs["Emission Strength"])
    return mat


def layers(faces):
    """The triangles in lists where none lies back to back on another (both sides of one sheet)."""
    seen, lists = {}, []
    for face in faces:
        spot = frozenset(face[:3])
        turn = seen.get(spot, 0)
        seen[spot] = turn + 1
        while len(lists) <= turn:
            lists.append([])
        lists[turn].append(face)
    return lists


def build(name, mat, move=None):
    data = GEAR[name]
    at = np.array(data["v"], float) / 2000
    at = np.stack([-at[:, 0], at[:, 2], at[:, 1]], 1)  # (Roblox axes to Blender's, its front to the camera)
    if move:
        at = move(at)
    places = np.array(data["t"], float) / 4000
    made = []
    for only in layers(data["f"])[:1 if len(data["f"]) > 6000 or "Arm" in name or "Leg" in name or "Hand" in name else None]:
        faces = np.array(only, int)
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(at.tolist(), [], faces[:, :3].tolist())
        uv = mesh.uv_layers.new(name="UV")
        flat = places[faces[:, 3:6].reshape(-1)]
        uv.data.foreach_set("uv", np.stack([flat[:, 0], 1 - flat[:, 1]], 1).reshape(-1).astype("f"))
        work = bmesh.new()
        work.from_mesh(mesh)
        bmesh.ops.remove_doubles(work, verts=work.verts, dist=1e-4)
        work.to_mesh(mesh)
        work.free()
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
        mesh.set_sharp_from_angle(angle=math.radians(55))
        mesh.materials.append(mat)
        one = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(one)
        made.append(one)
    return made


def head():
    bpy.ops.mesh.primitive_cube_add(size=1)
    one = bpy.context.object
    one.data.transform(Matrix.Translation((-0.018, -0.043, 2.925)) @ Matrix.Diagonal((1.28, 1.28, 1.33, 1)))
    bevel = one.modifiers.new("Round", "BEVEL")
    bevel.width, bevel.segments = 0.34, 12
    one.data.polygons.foreach_set("use_smooth", [True] * 6)
    one.data.materials.append(plain(SKIN, 0.6))
    made, ink = [one], plain((24, 22, 24), 0.4)
    for s in (-1, 1):
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16)
        eye = bpy.context.object
        eye.data.transform(Matrix.Translation((-0.018 + s * 0.19, -0.675, 3.02)) @ Matrix.Diagonal((0.052, 0.022, 0.105, 1)))
        eye.data.materials.append(ink)
        made.append(eye)
    curve = bpy.data.curves.new("Smile", "CURVE")
    curve.dimensions, curve.bevel_depth, curve.use_fill_caps = "3D", 0.018, True
    line = curve.splines.new("POLY")
    line.points.add(16)
    for i in range(17):
        a = math.radians(205 + 130 * i / 16)
        line.points[i].co = (-0.018 + 0.22 * math.cos(a), -0.682, 2.86 + 0.15 * math.sin(a), 1)
    smile = bpy.data.objects.new("Smile", curve)
    smile.data.materials.append(ink)
    scene.collection.objects.link(smile)
    return made + [smile]


BODY = [n for n in GEAR if n.startswith(("LeftHand", "RightHand", "LeftLower", "RightLower", "LeftUpper", "RightUpper", "UpperTorso"))]
camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.lens = 85


def shoot(path, middle, tall, wide, az, el, pixels):
    a, e = math.radians(az), math.radians(el)
    away = Vector((math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)))
    big = max(tall, wide)
    camera.location = Vector(middle) + away * (big * 85 / 36)
    camera.rotation_euler = (-away).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = int(pixels * wide / big), int(pixels * tall / big)
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("DREW", path)


skin = plain(SKIN, 0.6)
steady = [o for n in BODY for o in build(n, skin)] + head()
white = plain((232, 230, 226), 0.6)
steady += [o for n in ("LeftSneaker", "RightSneaker") for o in build(n, white)]
if VIEW in ("pieces", "icons"):
    for one in steady:
        one.hide_render = True
for key in KEYS:
    theme = THEMES[key]
    body, parts, tee = pictured(key + "_body", theme["glow"]), pictured(key + "_parts", theme["glow"]), plain(theme["tee"], 0.85)
    gear = {n: build(n, body if n == "MuscleSinglet" else parts) for n in ("MuscleSinglet", "MuscleBelt", "LeftKneeSleeve", "RightKneeSleeve", "LeftWristWrap", "RightWristWrap")}
    shirt = [o for n in ("MuscleTop", "LeftSleeve", "RightSleeve") for o in build(n, tee)]
    hip = build("LowerTorso", tee)
    if VIEW == "front":
        shoot(os.path.join(OUT, key + "_front.png"), (0, 0, 0.32), 6.95, 4.3, -18, 5, 1100)
    elif VIEW == "back":
        shoot(os.path.join(OUT, key + "_back.png"), (0, 0, 0.32), 6.95, 4.3, 162, 5, 1100)
    elif VIEW == "close":
        shoot(os.path.join(OUT, key + "_close.png"), (0, 0, 0.62), 3.9, 4.0, -14, 4, 1100)
    elif VIEW == "icons":
        # (the item pictures: the same angles as the sets' ones, render_set_icons_01.py)
        for one in shirt + hip:
            one.hide_render = True
        for name, item, view in (("MuscleBelt", "belt", ((0, 0.14, 0.55), 2.2, 2.2, -20, 10)), ("RightKneeSleeve", "sleeves", ((-0.61, 0.01, -1.52), 1.3, 1.3, -15, 14)),
                                 ("RightWristWrap", "wraps", ((-1.44, 0.02, 0.27), 1.15, 1.15, -25, 14)), ("MuscleSinglet", "singlet", ((0, 0.08, 0.82), 3.9, 3.9, -20, 6))):
            for other, made in gear.items():
                for one in made:
                    one.hide_render = other != name
            shoot(os.path.join(OUT, "item_%s_%s.png" % (item, key)), *view, 640)
    elif VIEW == "pieces":
        for one in shirt + hip:
            one.hide_render = True
        for name, view in (("MuscleBelt", ((0, 0.14, 0.50), 1.10, 2.10, -24, 14)), ("RightKneeSleeve", ((-0.61, 0.01, -1.52), 1.22, 1.22, -20, 12)),
                           ("RightWristWrap", ((-1.44, 0.02, 0.27), 0.95, 1.1, -14, 12)), ("MuscleSinglet", ((0, 0.08, 0.80), 4.0, 2.9, -18, 5))):
            for other, made in gear.items():
                for one in made:
                    one.hide_render = other != name
            shoot(os.path.join(OUT, "%s_%s.png" % (key, name)), *view, 520)
    for one in shirt + hip + [o for made in gear.values() for o in made]:
        bpy.data.objects.remove(one, do_unlink=True)
