# The redesigned coaches (full pass, 2026-11-30/12-01), the same fixed cameras as render_coach_portraits_02.py's
# BEFORE set: the v02 bodies (CoachBodies_03_Rigged, finer detail), the v02 clothes and equipment
# (CoachDressed_03.blend), the v02 head pieces at each coach's head scale, the faces (art/images/CoachFace_*.png) and
# the Gym Owner's stubble on a stand-in of the game's head. Read-only.
#   blender -b art/blender/CoachDressed_03.blend --python art/scripts/render_coaches_v03.py
# Writes D:\ClaudeScratch\portraits\After_<Coach>_{Front,Left,Back,Threequarter}.png
import math
import os

import bpy
from mathutils import Matrix, Vector

ROOT = r"D:\Powerlifting Roblox"
OUT = os.environ.get("V03_OUT", r"D:\ClaudeScratch\portraits")
TAG = os.environ.get("PORTRAIT_TAG", "After")
os.makedirs(OUT, exist_ok=True)
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")
H1 = {"__name__": "heads01_lib", "HEADS01_AS_LIBRARY": True}
exec(open(os.path.join(ROOT, "art", "scripts", "build_coach_heads_01.py"), encoding="utf-8").read(), H1)
BD = {"__name__": "b02", "BODIES02_AS_LIBRARY": True}
exec(open(os.path.join(ROOT, "art", "scripts", "build_coach_bodies_02.py"), encoding="utf-8").read(), BD)
sc = bpy.context.scene

with bpy.data.libraries.load(os.path.join(ROOT, "art", "blender", "CoachHeads_02.blend"), link=False) as (src, dst):
    dst.objects = list(src.objects)
for o in dst.objects:
    sc.collection.objects.link(o)

SKIN = tuple(((c / 255) ** 2.2) for c in (198, 140, 104)) + (1,)
COLS = {"CH_Red": (205, 30, 36), "CH_Dark": (26, 30, 52), "CH_Blond": (246, 214, 110), "CH_Yellow": (255, 200, 0),
        "CH_White": (238, 238, 238), "CH_Brown": (70, 42, 24), "CH_SaltPepper": (112, 100, 92), "CH_GreyBrown": (176, 170, 162)}


def principled(m, colour, rough=0.6):
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = colour
    b.inputs["Roughness"].default_value = rough


for m in bpy.data.materials:
    if m.name in COLS:
        principled(m, tuple(((v / 255) ** 2.2) for v in COLS[m.name]) + (1,))
    elif "Skin" in m.name:
        principled(m, SKIN, 0.55)
    else:
        principled(m, m.diffuse_color, 0.7)


def face_material(coach):
    m = bpy.data.materials.new("Face_" + coach)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = 0.55
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    comb = nt.nodes.new("ShaderNodeCombineXYZ")
    mu = nt.nodes.new("ShaderNodeMath"); mu.operation = "MULTIPLY_ADD"; mu.inputs[1].default_value = 1 / 1.2; mu.inputs[2].default_value = 0.5
    mv = nt.nodes.new("ShaderNodeMath"); mv.operation = "MULTIPLY_ADD"; mv.inputs[1].default_value = 1 / 1.2; mv.inputs[2].default_value = 0.5
    nt.links.new(sep.outputs[0], mu.inputs[0]); nt.links.new(sep.outputs[2], mv.inputs[0])
    nt.links.new(mu.outputs[0], comb.inputs[0]); nt.links.new(mv.outputs[0], comb.inputs[1])
    geo = nt.nodes.new("ShaderNodeNewGeometry")
    sepn = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Normal"], sepn.inputs[0])
    lt = nt.nodes.new("ShaderNodeMath"); lt.operation = "LESS_THAN"; lt.inputs[1].default_value = -0.35
    nt.links.new(sepn.outputs[1], lt.inputs[0])
    colour = SKIN
    last = None
    layers = ["CoachFace_%s.png" % coach] + (["OwnerStubble.png"] if coach == "Owner" else [])
    base_col = nt.nodes.new("ShaderNodeRGB"); base_col.outputs[0].default_value = SKIN
    last = base_col.outputs[0]
    for fname in reversed(layers):               # stubble under the face lines
        img = nt.nodes.new("ShaderNodeTexImage")
        img.image = bpy.data.images.load(os.path.join(ROOT, "art", "images", fname))
        img.extension = "CLIP"
        nt.links.new(comb.outputs[0], img.inputs[0])
        mask = nt.nodes.new("ShaderNodeMath"); mask.operation = "MULTIPLY"
        nt.links.new(img.outputs["Alpha"], mask.inputs[0]); nt.links.new(lt.outputs[0], mask.inputs[1])
        mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
        nt.links.new(mask.outputs[0], mix.inputs[0]); nt.links.new(last, mix.inputs[6]); nt.links.new(img.outputs["Color"], mix.inputs[7])
        last = mix.outputs[2]
    nt.links.new(last, bsdf.inputs["Base Color"])
    return m


# the CENTRAL prints (art/images/Print_CENTRAL_*.png, make_coach_prints.py), projected straight on from the front:
# (piece name prefix, image, centre x, centre z (rig or head space), width, colour)
PRINTS = [("Owner_Tee", "Print_CENTRAL_Sans.png", 0.0, None, 0.95, (64, 64, 68)),
          ("Owner_HeadbandPatch", "Print_CENTRAL_Sans.png", 0.0, 0.33, 0.33, (245, 245, 245)),
          ("Benchamin_Tank", "Print_CENTRAL_Varsity.png", 0.0, None, 1.30, (245, 245, 245)),
          ("Sumo_Jacket__", "Print_CENTRAL_Sans.png", 0.36, None, 0.50, (245, 245, 245))]


def add_print(o, fname, cx, cz, width, rgb):
    m = o.active_material.copy() if o.active_material else bpy.data.materials.new("P")
    o.data.materials.clear(); o.data.materials.append(m)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    base = tuple(bsdf.inputs["Base Color"].default_value)
    img = bpy.data.images.load(os.path.join(ROOT, "art", "images", fname), check_existing=True)
    aspect = img.size[1] / img.size[0]
    tc = nt.nodes.new("ShaderNodeTexCoord"); sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(tc.outputs["Object"], sep.inputs[0])
    mu = nt.nodes.new("ShaderNodeMath"); mu.operation = "MULTIPLY_ADD"; mu.inputs[1].default_value = 1 / width; mu.inputs[2].default_value = 0.5 - cx / width
    mv = nt.nodes.new("ShaderNodeMath"); mv.operation = "MULTIPLY_ADD"; mv.inputs[1].default_value = 1 / (width * aspect); mv.inputs[2].default_value = 0.5 - cz / (width * aspect)
    nt.links.new(sep.outputs[0], mu.inputs[0]); nt.links.new(sep.outputs[2], mv.inputs[0])
    comb = nt.nodes.new("ShaderNodeCombineXYZ"); nt.links.new(mu.outputs[0], comb.inputs[0]); nt.links.new(mv.outputs[0], comb.inputs[1])
    tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img; tex.extension = "CLIP"
    nt.links.new(comb.outputs[0], tex.inputs[0])
    geo = nt.nodes.new("ShaderNodeNewGeometry"); sepn = nt.nodes.new("ShaderNodeSeparateXYZ"); nt.links.new(geo.outputs["Normal"], sepn.inputs[0])
    lt = nt.nodes.new("ShaderNodeMath"); lt.operation = "LESS_THAN"; lt.inputs[1].default_value = -0.3
    nt.links.new(sepn.outputs[1], lt.inputs[0])
    mask = nt.nodes.new("ShaderNodeMath"); mask.operation = "MULTIPLY"
    nt.links.new(tex.outputs["Alpha"], mask.inputs[0]); nt.links.new(lt.outputs[0], mask.inputs[1])
    mix = nt.nodes.new("ShaderNodeMix"); mix.data_type = "RGBA"
    mix.inputs[6].default_value = base
    mix.inputs[7].default_value = tuple(((v / 255) ** 2.2) for v in rgb) + (1,)
    nt.links.new(mask.outputs[0], mix.inputs[0])
    nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])


for prefix, fname, cx, cz, width, rgb in PRINTS:
    for o in [o for o in bpy.data.objects if o.name.startswith(prefix) and o.type == "MESH"]:
        coach = prefix.split("_")[0]
        sk = bpy.data.objects[coach + "Rig"]["skeleton"]
        z = cz
        if z is None:                    # (Benchamin: mid chest; Sumo: high on the chest)
            N, W = float(sk["N"]), float(sk["W"])
            z = W + (N - W) * {"Benchamin": 0.52, "Sumo": 0.62, "Owner": 0.66}[coach]
        add_print(o, fname, cx, z, width, rgb)


heads = {}
for c in ORDER:
    rig = bpy.data.objects[c + "Rig"]
    rig.location = (0, 0, 0)
    old = bpy.data.objects.get(c + "_StandInHead")
    if old:
        old.hide_render = True
    s = BD["HEAD_SCALE"][c]
    centre = Vector((0.0, 0.0, float(rig["skeleton"]["N"]) + 0.586 * s))
    src_h = bpy.data.objects["Shared_Head"]                      # the coaches' own domed head (heads_02 v03)
    h = src_h.copy(); h.data = src_h.data.copy(); h.name = "GameHead_" + c; sc.collection.objects.link(h)
    h.data.materials.clear()
    h.data.materials.append(face_material(c))
    h.location, h.scale = centre, (s, s, s)
    pieces = [o for o in dst.objects if o.name.split("_")[0] == c]
    for o in pieces:
        o.location, o.scale = centre, (s, s, s)
    heads[c] = [h] + pieces
bpy.data.objects["Shared_Head"].hide_render = True
for o in bpy.data.objects:
    if "Swap" in o.name or any(k in o.name for k in ("Fist", "Point", "ThumbsUp", "Grip")) or o.name.endswith("StandInHead"):
        o.hide_render = True

sc.render.engine = "BLENDER_EEVEE"
sc.view_settings.view_transform = "Standard"     # (AgX washed the sheets' saturated colours out)
sc.world = sc.world or bpy.data.worlds.new("W")
sc.world.use_nodes = True
bg = next(n for n in sc.world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs[0].default_value = (0.55, 0.57, 0.62, 1); bg.inputs[1].default_value = 0.75
for name, loc, e in (("Key", (-4, -6, 8), 620), ("Fill", (6, -4, 4), 260), ("Rim", (0, 6, 7), 300)):
    ld = bpy.data.lights.new(name, "AREA"); ld.energy, ld.size = e, 6
    lo = bpy.data.objects.new(name, ld); sc.collection.objects.link(lo); lo.location = loc
    lo.rotation_euler = (Vector((0, 0, 2.5)) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
sc.render.film_transparent = True              # (no floor: exact silhouettes for the proportion checks)
cd = bpy.data.cameras.new("PCam"); cd.type = "ORTHO"
cam = bpy.data.objects.new("PCam", cd); sc.collection.objects.link(cam); sc.camera = cam
sc.render.resolution_x, sc.render.resolution_y = 1000, 1400
FRAME = {"Owner": 7.0, "Squatavious": 5.6, "Benchamin": 7.2, "Sumo": 7.2}     # (the approved bodies: the BEFORE cameras)
if os.environ.get("V03_BARE"):                 # bodies only (fit checks)
    for o in bpy.data.objects:
        if "__" in o.name:
            o.hide_render = True
VIEWS = {"Front": (0, -1, 0.0), "Left": (1, 0, 0.0), "Back": (0, 1, 0.0), "Threequarter": (-0.8, -1, 0.15)}
if os.environ.get("V03_VIEWS"):
    VIEWS = {k: v for k, v in VIEWS.items() if k in os.environ["V03_VIEWS"].split(",")}
coach_objs = {c: [o for o in bpy.data.objects if o.name.startswith(c + "_") or o.name == c + "Rig"] + heads[c] for c in ORDER}
original = {o.name: o.hide_render for objs in coach_objs.values() for o in objs}
for c in [c for c in ORDER if c in os.environ.get("V03_COACHES", ",".join(ORDER)).split(",")]:
    for k, objs in coach_objs.items():
        for o in objs:
            o.hide_render = True if k != c else original[o.name]
    f = FRAME[c]
    mid = Vector((0, 0, f * 0.47))
    cd.ortho_scale = f
    for view, d in VIEWS.items():
        cam.location = mid + Vector(d).normalized() * 40
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(OUT, "%s_%s_%s.png" % (TAG, c, view))
        bpy.ops.render.render(write_still=True)
print("[V03] done", flush=True)
