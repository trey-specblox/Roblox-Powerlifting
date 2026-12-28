"""
render_set_icons_01.py: the item pictures of a gear set, from the meshes the game itself builds (worn gear is made in code,
so there is no .blend of it: they are read out of a Studio play test into art/ui/items/<set>_gear_meshes.json, points in the
lifter's space x 2000, picture places x 2000, triangles) and from the set's props in its .blend.
(The Lava set's older ones: render_lava_icons_01.py.)

Run: blender -b --gpu-backend opengl --python art/scripts/render_set_icons_01.py -- <set> <out folder> [item id ...]
Output: item_<id>.png, transparent, cropped to the piece. Not uploaded by this script.
"""
import json, math, os, sys
import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
args = sys.argv[sys.argv.index("--") + 1:]
SET, OUT, ONLY = args[0], args[1], args[2:]
# parts: from the play test; props: objects of the set's .blend whose names start so, with (move, turn about the view, size)
SETS = {
    "ferry": dict(colour="art/ui/ferry/ferry_colour.png", glow="art/ui/ferry/ferry_glow.png", blend="art/blender/FerryProps_01.blend", items={
        "ferry_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "ferry_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "ferry_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "ferry_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768),
        "ferry_coat": dict(parts=["MuscleCoat"], props={"BoundOar_": ((-2.15, -0.5, 0.0), -7, 0.66)}, az=-14, el=6, res=768),
        "ferry_mask": dict(props={"OtterMask_": ((0, 0, 0), 0, 1)}, az=-24, el=10, res=768),
        "ferry_token": dict(props={"FerryToken_": ((0, 0, 0), 8, 1)}, az=-22, el=8, res=768),
    }),
    "drum": dict(colour="art/ui/drum/drum_colour.png", glow="art/ui/drum/drum_glow.png", metal="art/ui/drum/drum_metal.png",
        rough="art/ui/drum/drum_rough.png", blend="art/blender/DrumProps_01.blend", fill=(1.0, 0.92, 0.96), items={
        "drum_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "drum_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "drum_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "drum_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768),
        "drum_coat": dict(parts=["MuscleCoat"], props={"BigBeater_": ((-2.35, -0.5, 0.35), -7, 0.72)}, az=-14, el=6, res=768),
        "drum_ears": dict(ears="EarCup_", az=-30, el=10, res=768),
        "drum_key": dict(props={"DrumKey_": ((0, 0, 0), 10, 1)}, az=-24, el=10, res=768),
    }),
    # (placed: pieces of the .blend where the game wears them, (place in the lifter's space, how wide), measured in a play test)
    "ryo": dict(colour="art/ui/ryo/ryo_colour.png", glow="art/ui/ryo/ryo_glow.png", rough="art/ui/ryo/ryo_rough.png",
        blend="art/blender/RyoProps_02.blend", fill=(0.80, 0.86, 1.0), rim=(0.62, 0.55, 1.0), rimPower=5.0,
        glowPower=3.2, shine=0.12, sky=(0.42, 0.44, 0.58, 1), items={
        "ryo_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "ryo_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "ryo_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "ryo_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768, upright=True),
        "ryo_robe": dict(parts=["MuscleCoat"], placed={"DarkHair_Hair": ((-0.11, 2.27, 0.28), 2.51), "DarkMane_Hair": ((-1.08, 0.99, 1.64), 4.29)},
            az=150, el=8, res=900, lights=172),
        "ryo_mask": dict(placed={"FaceWrap_Lines": ((0.03, 1.64, -0.02), 1.66), "FaceWrap_Wrap": ((0.03, 1.75, -0.02), 1.68)}, az=-28, el=-1, res=768,
            head=((0.03, 1.72, 0.0), 1.30)),
        "ryo_badge": dict(blend="art/blender/RyoProps_01.blend", props={"OathBadge_": ((0, 0, 0), 8, 1)}, az=-22, el=8, res=768),
    }),
    # (its colours as the game's light shows them, and its aura: art/scripts/finish_senpu_icons_01.py, before and after)
    "senpu": dict(colour="art/ui/senpu/senpu_colour_icon.png", glow="art/ui/senpu/senpu_glow.png", rough="art/ui/senpu/senpu_rough.png",
        blend="art/blender/SenpuProps_01.blend", fill=(1.0, 0.93, 0.80), glowPower=0.25, shine=0.3, items={
        "senpu_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "senpu_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "senpu_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "senpu_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768, upright=True),
        "senpu_form": dict(props={"GaleHair_": ((0, 0, 0), 0, 1)}, az=-26, el=4, res=768, tint=(0.94, 0.45, 0.09), head=((0.0, -0.36, -0.02), 1.36)),
        "senpu_headband": dict(props={"WhirlBand_": ((0, 0, 0), 0, 1)}, az=-30, el=22, res=768),
    }),
    # (Sun Wukong (Goku): solid golden scale, so the metal needs a brighter room to mirror than cloth does)
    "wukong": dict(colour="art/ui/wukong/king_colour.png", glow="art/ui/wukong/king_glow.png", metal="art/ui/wukong/king_metal.png",
        rough="art/ui/wukong/king_rough.png", blend="art/blender/WukongProps_01.blend", fill=(1.0, 0.93, 0.80), sky=(0.95, 0.90, 0.82, 1), items={
        "wukong_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024, sky=(0.16, 0.16, 0.18, 1)),
        "wukong_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "wukong_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "wukong_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768, upright=True),
        "wukong_form": dict(props={"MonkeyFire_": ((0, 0, 0), 0, 1)}, az=-26, el=4, res=768, sky=(0.20, 0.20, 0.24, 1), tint=(0.52, 0.51, 0.52), headOf=((5, 0, 0), 1.40)),
        "wukong_circlet": dict(props={"GoldCirclet_": ((0, 0, 0), 0, 1)}, az=-30, el=22, res=768),
    }),
    # (her default mode, the Rose Queen: read out of a play test while she stands, not at a bar)
    "brunhild": dict(colour="art/ui/brunhild/rose_parts_colour.png", metal="art/ui/brunhild/rose_parts_metal.png", rough="art/ui/brunhild/rose_parts_rough.png",
        sheets={"MuscleSinglet": "art/ui/brunhild/rose_body"}, blend="art/blender/QueenHair_01.blend", fill=(1.0, 0.93, 0.88), sky=(0.46, 0.43, 0.44, 1), items={
        "brunhild_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "brunhild_singlet": dict(parts=["MuscleSinglet", "MuscleSkirt", "MuscleTop", "LeftSleeve", "RightSleeve", "MuscleCollar"], az=-20, el=6, res=768),
        "brunhild_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "brunhild_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768, upright=True),
        "brunhild_crown": dict(props={"QueenCrown_": ((0, 0, 0), 0, 1)}, az=-26, el=16, res=768, sky=(0.10, 0.09, 0.08, 1), tint=(0.72, 0.60, 0.42)),
    }),
    # (the Winter Crate's Christmas gear)
    "santa": dict(colour="art/ui/winter/santa_parts_colour.png", metal="art/ui/winter/santa_parts_metal.png", rough="art/ui/winter/santa_parts_rough.png",
        sheets={"MuscleSinglet": "art/ui/winter/santa_body"}, blend="art/blender/SantaHat_01.blend", fill=(1.0, 0.95, 0.90), sky=(0.46, 0.45, 0.47, 1), items={
        "santa_belt": dict(parts=["MuscleBelt"], az=-20, el=10, res=1024),
        "santa_singlet": dict(parts=["MuscleSinglet"], az=-20, el=6, res=768),
        "santa_sleeves": dict(parts=["LeftKneeSleeve"], az=-15, el=14, res=768, upright=True),
        "santa_wrist_wraps": dict(parts=["LeftWristWrap"], az=-25, el=14, res=768, upright=True),
        "santa_hat": dict(props={"SantaHat_": ((0, 0, 0), 0, 1)}, az=-26, el=8, res=768),
    }),
}
S = SETS[SET]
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
next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = S.get("sky", (0.50, 0.50, 0.52, 1))


LAMPS = []


def sun(name, turn, power, colour=(1, 1, 1)):
    lamp = bpy.data.lights.new(name, "SUN")
    lamp.energy, lamp.color, lamp.angle = power, colour, 0.12
    one = bpy.data.objects.new(name, lamp)
    one.rotation_euler = [math.radians(a) for a in turn]
    scene.collection.objects.link(one)
    LAMPS.append((one, one.rotation_euler.to_matrix()))


sun("Key", (48, 0, -38), 3.6)
sun("Fill", (62, 0, 50), 1.4, S.get("fill", (1.0, 0.93, 0.84)))
sun("Rim", (-60, 0, 20), S.get("rimPower", 2.4), S.get("rim", (0.85, 0.95, 1.0)))


def look(rough, metal=0.0, S=S):
    mat = bpy.data.materials.new("Set")
    mat.use_nodes = True
    tree = mat.node_tree
    skin = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    colour = tree.nodes.new("ShaderNodeTexImage")
    colour.image = bpy.data.images.load(os.path.join(ROOT, S["colour"]), check_existing=True)
    tree.links.new(colour.outputs[0], skin.inputs["Base Color"])
    if S.get("glow"):
        glow, power = tree.nodes.new("ShaderNodeTexImage"), tree.nodes.new("ShaderNodeMath")
        glow.image = bpy.data.images.load(os.path.join(ROOT, S["glow"]), check_existing=True)
        glow.image.colorspace_settings.name = "Non-Color"
        power.operation = "MULTIPLY"
        power.inputs[1].default_value = S.get("glowPower", 1.0)
        tree.links.new(glow.outputs[0], power.inputs[0])
        tree.links.new(colour.outputs[0], skin.inputs["Emission Color"])
        tree.links.new(power.outputs[0], skin.inputs["Emission Strength"])
    skin.inputs["Roughness"].default_value = rough
    skin.inputs["Metallic"].default_value = metal
    if S.get("shine"):
        skin.inputs["Specular IOR Level"].default_value = S["shine"]
    for key, into in (("metal", "Metallic"), ("rough", "Roughness")):
        if S.get(key):
            sheet = tree.nodes.new("ShaderNodeTexImage")
            sheet.image = bpy.data.images.load(os.path.join(ROOT, S[key]), check_existing=True)
            sheet.image.colorspace_settings.name = "Non-Color"
            tree.links.new(sheet.outputs[0], skin.inputs[into])
    return mat


PLAIN = look(0.72)
# (a piece with a sheet of its own: the start of its files' names)
OWN = {name: look(0.72, S={**S, **{key: "%s_%s.png" % (start, key) for key in ("colour", "metal", "rough")}}) for name, start in S.get("sheets", {}).items()}
MESHES = os.path.join(ROOT, "art", "ui", "items", SET + "_gear_meshes.json")
GEAR = json.load(open(MESHES)) if os.path.isfile(MESHES) else {}


def layers(data):
    """Its triangles in lists where none lies back to back on another (both sides of one sheet)."""
    seen, lists = {}, []
    for face in data["f"]:
        spot = frozenset(tuple(data["v"][i]) for i in face[:3])
        turn = seen.get(spot, 0)
        seen[spot] = turn + 1
        while len(lists) <= turn:
            lists.append([])
        lists[turn].append(face)
    return lists


def worn(name, upright, only):
    data = GEAR[name]
    at = np.array(data["v"], float) / 2000
    at = np.stack([-at[:, 0], at[:, 2], at[:, 1]], 1)  # (Roblox axes to Blender's, its front to the camera)
    if upright:  # (a tube on a limb that leans: stood up, along the direction its sides face least)
        middle = at.mean(0)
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
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.remove_doubles(work, verts=work.verts, dist=1e-4)
    work.to_mesh(mesh)
    work.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(50))
    mesh.materials.append(OWN.get(name, PLAIN))
    one = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(one)
    return one


MIDDLE = [0, 0, 0]  # (of the last prop, in its .blend)


def prop(start, move, lean, size, blend=None):
    path = os.path.join(ROOT, blend or S["blend"])
    with bpy.data.libraries.load(path) as (src, dst):
        dst.objects = [n for n in src.objects if n.startswith(start)]
    made = [o for o in dst.objects if o]
    points = []
    for one in made:
        scene.collection.objects.link(one)
    bpy.context.view_layer.update()
    for one in made:
        one.data = one.data.copy()
        one.data.transform(one.matrix_world)
        one.matrix_world = Matrix.Identity(4)
        points += [v.co for v in one.data.vertices]
    middle = sum(points, Vector()) / len(points)
    MIDDLE[:] = middle
    place = Matrix.Translation(Vector(move)) @ Matrix.Rotation(math.radians(lean), 4, "Y") @ Matrix.Scale(size, 4) @ Matrix.Translation(-middle)
    for one in made:
        one.data.transform(place)
    return made


def placed(name, at, wide):
    with bpy.data.libraries.load(os.path.join(ROOT, S["blend"])) as (src, dst):
        dst.objects = [name]
    one = dst.objects[0]
    scene.collection.objects.link(one)
    bpy.context.view_layer.update()
    one.data = one.data.copy()
    one.data.transform(one.matrix_world)
    one.matrix_world = Matrix.Identity(4)
    for mat in one.data.materials:
        skin = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        skin.inputs["Specular IOR Level"].default_value = S.get("shine", 0.5)
        if "Hair" in mat.name:  # (as black as it is in the game: these lamps are far brighter than the gym's)
            skin.inputs["Base Color"].default_value = (0.0035, 0.0035, 0.006, 1)
    points = np.array([v.co for v in one.data.vertices])
    low, high = points.min(0), points.max(0)
    one.data.transform(Matrix.Translation((-at[0], at[2], at[1])) @ Matrix.Scale(wide / (high[0] - low[0]), 4)
        @ Matrix.Translation(-Vector((low + high) / 2)))
    return one


def dummy(at, size):
    """A plain dark head for what is worn on one."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=0.5)
    one = bpy.context.object
    one.data.transform(Matrix.Translation((-at[0], at[2], at[1])) @ Matrix.Scale(size, 4))
    one.data.polygons.foreach_set("use_smooth", [True] * len(one.data.polygons))
    mat = bpy.data.materials.new("Dummy")
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (0.003, 0.003, 0.005, 1)
    node.inputs["Roughness"].default_value = 0.6
    one.data.materials.append(mat)
    return one


def ears(start):
    """A pair of ear defenders: the cup twice, facing away from each other, and the band over the top."""
    made = []
    for side in (-1, 1):
        pair = prop(start, (0, 0, 0), 0, 0.9)
        place = Matrix.Translation((side * 0.74, 0, 0)) @ Matrix.Scale(side * -1, 4, (1, 0, 0)) @ Matrix.Rotation(math.radians(-90), 4, "Z")
        for one in pair:
            one.data.transform(place)
            if side > 0:
                one.data.flip_normals()
        made += pair
    curve = bpy.data.curves.new("Band", "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution, curve.use_fill_caps = "3D", 0.085, 6, True
    line = curve.splines.new("POLY")
    line.points.add(40)
    for i in range(41):
        a = math.pi * i / 40
        line.points[i].co = (-0.68 * math.cos(a), 0, 0.42 + 0.80 * math.sin(a) ** 0.85, 1)
    band = bpy.data.objects.new("Band", curve)
    scene.collection.objects.link(band)
    solid = bpy.data.meshes.new_from_object(band.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(band, do_unlink=True)
    mat = bpy.data.materials.new("BandColour")
    mat.use_nodes = True
    node = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    node.inputs["Base Color"].default_value = (0.069, 0.014, 0.084, 1)  # (74, 32, 82 on screen)
    node.inputs["Roughness"].default_value = 0.5
    solid.materials.append(mat)
    one = bpy.data.objects.new("BandMesh", solid)
    scene.collection.objects.link(one)
    return made + [one]


camera = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.lens = 90
for item, spec in S["items"].items():
    if ONLY and item not in ONLY:
        continue
    made = [worn(name, spec.get("upright"), only) for name in spec.get("parts", []) for only in layers(GEAR[name])]
    for start, (move, lean, size) in spec.get("props", {}).items():
        at = Vector(move)
        if made:  # (beside the worn piece: measured from its middle)
            cloud = [v.co for o in made for v in o.data.vertices]
            at += sum(cloud, Vector()) / len(cloud)
        made += prop(start, at, lean, size, spec.get("blend"))
    if spec.get("tint"):  # (coloured over in the game: WornPropConfig's tint)
        for mat in {slot.material for one in made for slot in one.material_slots if slot.material}:
            tree = mat.node_tree
            skin = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
            for name in ("Base Color", "Emission Color"):
                if skin.inputs[name].links:
                    mix = tree.nodes.new("ShaderNodeVectorMath")
                    mix.operation = "MULTIPLY"
                    mix.inputs[1].default_value = spec["tint"]
                    tree.links.new(skin.inputs[name].links[0].from_socket, mix.inputs[0])
                    tree.links.new(mix.outputs[0], skin.inputs[name])
    made += [placed(name, at, wide) for name, (at, wide) in spec.get("placed", {}).items()]
    if spec.get("headOf"):  # (the middle of the head it is made round, in its .blend)
        x, y, z = (a - b for a, b in zip(spec["headOf"][0], MIDDLE))
        made.append(dummy((-x, z, y), spec["headOf"][1]))
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = spec.get("sky") or S.get("sky", (0.50, 0.50, 0.52, 1))
    if spec.get("head"):
        made.append(dummy(*spec["head"]))
    for lamp, turn in LAMPS:
        lamp.rotation_euler = (Matrix.Rotation(math.radians(spec.get("lights", 0)), 3, "Z") @ turn).to_euler()
    if spec.get("ears"):
        made += ears(spec["ears"])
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
    print("DREW", item, scene.render.resolution_x, scene.render.resolution_y)
    for one in made:
        bpy.data.objects.remove(one, do_unlink=True)
