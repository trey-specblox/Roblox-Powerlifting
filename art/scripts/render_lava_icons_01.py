"""
render_lava_icons_01.py: the Lava set's item pictures (ShopConfig lava_*), from the meshes the game itself builds.

The game makes its worn gear in code (src/server/Economy/MuscleCrust.luau and friends), so there is no .blend of it. The
meshes were read out of a Studio play test (the 93 kg lifter, 2026-12-24) and kept in art/ui/items/lava_gear_meshes.json:
points in the lifter's space (Roblox axes, studs), picture places, triangles. This draws them with the uploaded lava
pictures (art/ui/lava/lava_colour.png, lava_glow.png), at the angles of the other items (render_ui_icons_01.py).

Run: blender -b --gpu-backend opengl --python art/scripts/render_lava_icons_01.py -- <out folder> [item id ...]
Output: item_<id>.png, transparent, cropped to the piece. Not uploaded by this script.
"""
import json, math, os, sys
import bmesh
import bpy
import numpy as np
from mathutils import Vector, Matrix

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
args = sys.argv[sys.argv.index("--") + 1:]
OUT, ONLY = args[0], args[1:]
GEAR = json.load(open(os.path.join(ROOT, "art", "ui", "items", "lava_gear_meshes.json")))
ITEMS = {
    "lava_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
    "lava_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
    "lava_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
    "lava_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=16, res=768, upright=True),
    "lava_knee_wraps": dict(parts=["LeftKneeWrap", "RightKneeWrap"], az=-18, el=14, res=768),
}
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
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.42, 0.40, 0.44, 1)


def sun(name, turn, power, colour=(1, 1, 1)):
    lamp = bpy.data.lights.new(name, "SUN")
    lamp.energy, lamp.color, lamp.angle = power, colour, 0.12
    one = bpy.data.objects.new(name, lamp)
    one.rotation_euler = [math.radians(a) for a in turn]
    scene.collection.objects.link(one)


sun("Key", (48, 0, -38), 4.2)
sun("Fill", (62, 0, 50), 1.6, (1.0, 0.86, 0.74))
sun("Rim", (-60, 0, 20), 2.6, (1.0, 0.70, 0.45))


def look():
    mat = bpy.data.materials.new("Lava")
    mat.use_nodes = True
    tree = mat.node_tree
    skin = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    colour, glow = tree.nodes.new("ShaderNodeTexImage"), tree.nodes.new("ShaderNodeTexImage")
    colour.image = bpy.data.images.load(os.path.join(ROOT, "art", "ui", "lava", "lava_colour.png"))
    glow.image = bpy.data.images.load(os.path.join(ROOT, "art", "ui", "lava", "lava_glow.png"))
    glow.image.colorspace_settings.name = "Non-Color"
    tree.links.new(colour.outputs[0], skin.inputs["Base Color"])
    tree.links.new(colour.outputs[0], skin.inputs["Emission Color"])
    power = tree.nodes.new("ShaderNodeMath")
    power.operation = "MULTIPLY"
    power.inputs[1].default_value = 1.1
    tree.links.new(glow.outputs[0], power.inputs[0])
    tree.links.new(power.outputs[0], skin.inputs["Emission Strength"])
    skin.inputs["Roughness"].default_value = 0.8
    # (the inside of a piece: dark)
    dark = tree.nodes.new("ShaderNodeEmission")
    dark.inputs[0].default_value = (0.016, 0.008, 0.007, 1)
    side, mix = tree.nodes.new("ShaderNodeNewGeometry"), tree.nodes.new("ShaderNodeMixShader")
    tree.links.new(side.outputs["Backfacing"], mix.inputs[0])
    tree.links.new(skin.outputs[0], mix.inputs[1])
    tree.links.new(dark.outputs[0], mix.inputs[2])
    tree.links.new(mix.outputs[0], out.inputs[0])
    return mat


LAVA = look()


def layers(data):
    """The piece's triangles in lists where none lies back to back on another (a knee sleeve's melt has two sides:
    welded together, one of them was lost and left holes)."""
    seen, lists = {}, []
    for face in data["f"]:
        spot = frozenset(tuple(data["v"][i]) for i in face[:3])
        turn = seen.get(spot, 0)
        seen[spot] = turn + 1
        while len(lists) <= turn:
            lists.append([])
        lists[turn].append(face)
    return lists


def build(name, upright, only):
    data = GEAR[name]
    at = np.array(data["v"], float) / 2000
    at = np.stack([-at[:, 0], at[:, 2], at[:, 1]], 1)  # (Roblox axes to Blender's, its front to the camera)
    if upright:  # (a tube on a limb that leans: stood up)
        middle = at.mean(0)
        # (its long way: the direction its sides face least)
        corner = at[np.array(data["f"], int)[:, :3]]
        side = np.cross(corner[:, 1] - corner[:, 0], corner[:, 2] - corner[:, 0])
        side /= np.sqrt(np.linalg.norm(side, axis=1, keepdims=True)) + 1e-9
        ends = np.linalg.eigh(side.T @ side)[1][:, 0]
        ends = ends if ends[2] > 0 else -ends
        turn = Vector(ends).rotation_difference(Vector((0, 0, 1))).to_matrix()
        at = (np.array(turn) @ (at - middle).T).T
    mesh = bpy.data.meshes.new(name)
    faces = np.array(only, int)
    mesh.from_pydata(at.tolist(), [], faces[:, :3].tolist())
    uv = mesh.uv_layers.new(name="UV")
    places = np.array(data["t"], float) / 2000
    flat = places[faces[:, 3:6].reshape(-1)]
    uv.data.foreach_set("uv", np.stack([flat[:, 0], 1 - flat[:, 1]], 1).reshape(-1).astype("f"))
    # (its points welded, so the melt is smooth and only the rocks' edges are sharp)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=1e-4)
    work.to_mesh(mesh)
    work.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(38))
    mesh.materials.append(LAVA)
    one = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(one)
    return one


camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.lens = 90
for item, spec in ITEMS.items():
    if ONLY and item not in ONLY:
        continue
    made = [build(name, spec.get("upright"), only) for name in spec["parts"] for only in layers(GEAR[name])]
    if len(spec["parts"]) == 2:  # (a pair: side by side, not a stance apart)
        for one in made:
            way = 1 if one.name.startswith("Left") else -1
            xs = [-v[0] / 2000 for v in GEAR[one.name.split(".")[0]]["v"]]
            one.data.transform(Matrix.Translation((way * 0.52 * (max(xs) - min(xs)) - (max(xs) + min(xs)) / 2, 0, 0)))
    points = np.concatenate([np.array([v.co for v in one.data.vertices]) for one in made])
    middle = Vector((points.min(0) + points.max(0)) / 2)
    az, el = math.radians(spec["az"]), math.radians(spec["el"])
    away = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
    facing = (-away).to_track_quat("-Z", "Y")
    turned = np.array(facing.to_matrix().transposed()) @ (points - np.array(middle)).T
    wide, tall = np.ptp(turned[0]), np.ptp(turned[1])
    shift = facing.to_matrix() @ Vector(((turned[0].max() + turned[0].min()) / 2, (turned[1].max() + turned[1].min()) / 2, 0))
    biggest = max(wide, tall)
    camera.location = middle + shift + away * (biggest * 90 / 36 * 1.12 + np.ptp(turned[2]) / 2)
    camera.rotation_euler = facing.to_euler()
    scene.render.resolution_x = int(spec["res"] * wide / biggest * 1.06)
    scene.render.resolution_y = int(spec["res"] * tall / biggest * 1.06)
    scene.render.filepath = os.path.join(OUT, "item_%s.png" % item)
    bpy.ops.render.render(write_still=True)
    print("DREW", item, scene.render.resolution_x, scene.render.resolution_y, sum(len(o.data.polygons) for o in made), "triangles")
    for one in made:
        bpy.data.objects.remove(one, do_unlink=True)
