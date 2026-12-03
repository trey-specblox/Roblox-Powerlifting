# Preview of the Community Center: the building (CommCentre_02.blend) with its furniture (CommProps_01.blend and the
# stage 3 pieces in CommProps_02.blend, the campus Planter from Campus_02.blend) placed from community_centre_layout.json, rendered in EEVEE with one-sided faces
# (as Roblox draws them). Trees and shrubs (leaf cards) are left out of the preview.
#
#   blender -b --python art/scripts/preview_community_centre.py -- <out_dir>

import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
out_dir = sys.argv[sys.argv.index("--") + 1]
os.makedirs(out_dir, exist_ok=True)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)


def append_all(path):
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if "_" in n and not n.startswith("Preview")]
    obs = [o for o in dst.objects if o is not None]
    return obs


building = append_all(os.path.join(ROOT, "art", "blender", "CommCentre_02.blend"))
props = append_all(os.path.join(ROOT, "art", "blender", "CommProps_01.blend"))
props += append_all(os.path.join(ROOT, "art", "blender", "CommProps_02.blend"))
campus = append_all(os.path.join(ROOT, "art", "blender", "Campus_02.blend"))
scene = bpy.context.scene
coll = bpy.data.collections.new("Preview")
scene.collection.children.link(coll)
for ob in building:
    coll.objects.link(ob)

templates = {}
for ob in props + campus:
    templates.setdefault(ob.name.split("_")[0], []).append(ob)


# Appended objects are in no scene yet, so their matrix_world is not up to date: use matrix_basis (location,
# rotation, scale; the prop pieces have no parents).
def bounds(obs):
    lo = Vector([min((o.matrix_basis @ Vector(c))[i] for o in obs for c in o.bound_box) for i in range(3)])
    hi = Vector([max((o.matrix_basis @ Vector(c))[i] for o in obs for c in o.bound_box) for i in range(3)])
    return lo, hi


layout = json.load(open(os.path.join(HERE, "community_centre_layout.json")))["items"]
placed = 0
for entry in layout:
    obs = templates.get(entry["item"])
    if not obs:
        print("MISSING", entry["item"])
        continue
    lo, hi = bounds(obs)
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    place = Matrix.Translation((entry["x"], entry["y"], entry["z"])) @ Matrix.Rotation(math.radians(entry["yaw"]), 4, "Z")
    for ob in obs:
        copy = ob.copy()
        copy.matrix_world = place @ Matrix.Translation(-pivot) @ ob.matrix_basis
        coll.objects.link(copy)
    placed += 1
print("placed", placed, "items")

# Make the glass see-through in EEVEE.
for m in bpy.data.materials:
    if "Glass" in m.name:
        m.blend_method = "BLEND" if hasattr(m, "blend_method") else m.blend_method
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            bsdf.inputs["Alpha"].default_value = 0.22
    m.use_backface_culling = True

try:
    scene.render.engine = "BLENDER_EEVEE"
except TypeError:
    scene.render.engine = "BLENDER_EEVEE_NEXT"
scene.eevee.taa_render_samples = 32
scene.render.resolution_x, scene.render.resolution_y = 1400, 800
scene.view_settings.view_transform = "AgX"
world = bpy.data.worlds.new("PreviewWorld")
scene.world = world
world.use_nodes = True
bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
bg.inputs["Color"].default_value = (0.55, 0.65, 0.8, 1)
bg.inputs["Strength"].default_value = 0.9
sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
sun.data.energy = 3.5
sun.data.color = (1.0, 0.9, 0.78)
sun.rotation_euler = (math.radians(62), 0, math.radians(-35))
coll.objects.link(sun)
ground = bpy.data.meshes.new("PreviewGround")
ground.from_pydata([(-400, -400, -0.01), (400, -400, -0.01), (400, 400, -0.01), (-400, 400, -0.01)], [], [(0, 1, 2, 3)])
gmat = bpy.data.materials.new("PreviewGroundMat")
gmat.use_nodes = True
next(n for n in gmat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.45, 0.45, 0.42, 1)
ground.materials.append(gmat)
coll.objects.link(bpy.data.objects.new("PreviewGround", ground))
# Warm lights inside, as the game's PointLights (CommunityCentreConfig.Lights).
for x, y, z in ((0, 12, 34), (0, 34, 34), (-40, 15, 13), (-40, 45, 13), (-40, 75, 13), (40, 20, 13), (40, 50, 13),
                (40, 82, 13), (0, 70, 13), (-36, 70, 28), (0, 70, 30), (36, 70, 28), (-40, 23, 26), (40, 23, 26)):
    lamp = bpy.data.objects.new("PreviewLamp", bpy.data.lights.new("PreviewLamp", "POINT"))
    lamp.data.energy = 9000
    lamp.data.color = (1.0, 0.86, 0.7)
    lamp.data.shadow_soft_size = 2
    lamp.location = (x, y, z)
    coll.objects.link(lamp)

camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
coll.objects.link(camera)
scene.camera = camera
camera.data.clip_end = 3000


def shot(name, eye, target, lens=24, hide=()):
    camera.location = Vector(eye)
    camera.data.lens = lens
    camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
    hidden = [o for o in coll.objects if any(o.name.startswith(h) for h in hide)]
    for o in hidden:
        o.hide_render = True
    scene.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)
    for o in hidden:
        o.hide_render = False


shot("CC_Plaza", (-44, -110, 10), (0, 40, 22))
shot("CC_Entrance", (6, -16, 7), (0, 40, 16), lens=20)
shot("CC_Atrium", (0, 3, 7), (0, 46, 22), lens=18)
shot("CC_Stairs", (-4, 14, 6), (17, 40, 10), lens=20)
shot("CC_Hall", (-56, 50, 21.5), (40, 84, 19), lens=18)
shot("CC_HallBack", (0, 52, 21.5), (0, 94, 19), lens=20)
shot("CC_Gallery", (54, 3, 21.5), (0, 30, 18), lens=18)
shot("CC_Balcony", (6, 49, 21.5), (0, 0, 14), lens=20)
shot("CC_Trading", (-24, 3, 9), (-50, 60, 4), lens=18)
shot("CC_Lounge", (24, 3, 9), (50, 70, 4), lens=18)
shot("CC_UnderHall", (-20, 48, 7), (10, 80, 5), lens=20)
shot("CC_Plan", (0, 6, 200), (0, 48, 0), lens=35, hide=("CommCentre_Roof", "CommCentre_Ceiling", "CommCentre_Beams",
                                                           "HangCube", "Banner", "MediaWall", "CommCentre_UpperFloor"))
print("DONE")
