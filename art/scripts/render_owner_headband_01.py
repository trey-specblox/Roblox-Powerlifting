# Preview renders of the Owner's headband (build_owner_headband_01.py) on a copy of the head the game shows: the
# classic head shape at the Owner's size (measured in Studio 2026-12-02) with his face drawing on the front.
# Backface culling on (Roblox draws each face from one side). Front, side, back, three-quarter, plus a close-up.
#
#   blender -b art/blender/CoachHeadband_01.blend --python art/scripts/render_owner_headband_01.py -- <out folder>
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prop_helpers as H  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else r"D:\ClaudeScratch\headband"
FACE = os.path.join(ROOT, "images", "CoachFaceUser_Owner.png")
SKIN = (0.93, 0.74, 0.58)
W, HH = 1.447, 1.456
R, STRAIGHT, CORNER = 0.724, 0.475, 0.255

COLOURS = {"Band": (0.80, 0.08, 0.10), "Stripe": (0.06, 0.08, 0.22), "Patch": (0.02, 0.02, 0.025),
           "PatchRim": (0.95, 0.95, 0.95), "Text": (0.95, 0.95, 0.95), "Knot": (0.80, 0.08, 0.10),
           "Tails": (0.80, 0.08, 0.10)}


def head_outline():
    pts = [(0.0, -0.728)]
    for i in range(9):
        a = -math.pi / 2 + (math.pi / 2) * i / 8
        pts.append((R - CORNER + CORNER * math.cos(a), -STRAIGHT + CORNER * math.sin(a) - 0.0))
    for i in range(9):
        a = (math.pi / 2) * i / 8
        pts.append((R - CORNER + CORNER * math.cos(a), STRAIGHT + CORNER * math.sin(a) - 0.0))
    pts.append((0.0, 0.728))
    # (r, z): bottom pole, round the bottom edge, up the side, round the top edge, top pole
    return [(max(r, 0.0), max(min(z, 0.728), -0.728)) for r, z in pts]


def build_head():
    coll = bpy.data.collections.new("Preview")
    bpy.context.scene.collection.children.link(coll)
    bm = bmesh.new()
    H.lathe_z(bm, head_outline(), 64)
    mesh = bpy.data.meshes.new("PreviewHead")
    bm.to_mesh(mesh)
    uv = mesh.uv_layers.new(name="UV")
    for poly in mesh.polygons:
        for li in poly.loop_indices:
            co = mesh.vertices[mesh.loops[li].vertex_index].co
            uv.data[li].uv = (0.5 + co.x / W, 0.5 + co.z / HH) if poly.normal.y < -0.2 else (0.02, 0.98)
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mat = bpy.data.materials.new("PreviewSkin")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(FACE)
    tex.extension = "CLIP"
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.inputs["A"].default_value = (*SKIN, 1)
    nt.links.new(tex.outputs["Color"], mix.inputs["B"])
    nt.links.new(tex.outputs["Alpha"], mix.inputs["Factor"])
    nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.7
    mesh.materials.append(mat)
    obj = bpy.data.objects.new("PreviewHead", mesh)
    coll.objects.link(obj)
    return coll


def setup():
    for o in bpy.data.objects:
        if o.name.startswith("Headband_"):
            item = o.name.split("_", 1)[1]
            if item == "HeadRef":
                o.hide_render = True
                continue
            m = o.data.materials[0]
            bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            bsdf.inputs["Base Color"].default_value = (*COLOURS[item], 1)
            bsdf.inputs["Roughness"].default_value = 0.85
    for m in bpy.data.materials:
        m.use_backface_culling = True
    sc = bpy.context.scene
    try:
        sc.render.engine = "BLENDER_EEVEE_NEXT"
    except TypeError:
        sc.render.engine = "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = 700, 700
    world = bpy.data.worlds.new("W")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.55, 0.57, 0.6, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    sc.world = world
    for rot, e in (((math.radians(50), 0, math.radians(-30)), 3.5), ((math.radians(60), 0, math.radians(150)), 1.5)):
        sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
        sun.data.energy = e
        sun.rotation_euler = rot
        sc.collection.objects.link(sun)
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    cam.data.lens = 85
    sc.collection.objects.link(cam)
    sc.camera = cam
    return cam


def shoot(cam, name, yaw_deg, dist=4.6, height=0.35, target=(0, 0, 0.15)):
    t = Vector(target)
    a = math.radians(yaw_deg)
    cam.location = t + Vector((math.sin(a) * dist, -math.cos(a) * dist, height))
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.render.filepath = os.path.join(OUT, name + ".png")
    bpy.ops.render.render(write_still=True)


os.makedirs(OUT, exist_ok=True)
build_head()
cam = setup()
shoot(cam, "hb_front", 0)
shoot(cam, "hb_side", 90)
shoot(cam, "hb_back", 180)
shoot(cam, "hb_threequarter", -40)
shoot(cam, "hb_close_patch", 0, dist=2.2, height=0.45, target=(0, 0, 0.5))
shoot(cam, "hb_close_knot", 160, dist=2.4, height=0.4, target=(0, 0.3, 0.35))
print("[HeadbandPreview] done", OUT)
