# Preview of the Champions Walk (campus stage 4a): the plaza with the Community Center's front, the MOST ROBUX
# SPENT station and the 8 weight-class stations (podium + board), placed from the numbers in
# CampusConfig.ChampionsWalk (copied below), rendered in EEVEE with one-sided faces (as Roblox draws them).
# Game (X, Y, Z) is Blender (-X, Z, Y) (the importer's turn).
#
#   blender -b --python art/scripts/preview_champions_walk.py -- <out_dir>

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

# CampusConfig.ChampionsWalk
CENTRE_PODIUM, CENTRE_BOARD = (0, -109.5), (0, -114.5)
STATION_Z = (-127.2, -138.6, -150, -161.4)
PODIUM_X, BOARD_X, GROUND = 52.5, 59.3, 0.16
BARBELL_LIFT = 15.0  # CampusConfig.ChampionsWalk.barbell.lift (it floats; the game turns and bobs it)
CC_FRONT_Z = -167  # CommunityCentreConfig.Origin.Z


def append_all(path):
    with bpy.data.libraries.load(path, link=False) as (src, dst):
        dst.objects = [n for n in src.objects if "_" in n and not n.startswith("Preview")]
    return [o for o in dst.objects if o is not None]


scene = bpy.context.scene
coll = bpy.data.collections.new("Preview")
scene.collection.children.link(coll)
building = append_all(os.path.join(ROOT, "art", "blender", "CommCentre_02.blend"))
walk = append_all(os.path.join(ROOT, "art", "blender", "CampusWalk_01.blend"))
props2 = append_all(os.path.join(ROOT, "art", "blender", "CommProps_02.blend"))
# The building: building (x, y) is game (x, CC_FRONT_Z - y), i.e. Blender (-x, CC_FRONT_Z - y): a half turn.
for ob in building:
    copy = ob
    copy.matrix_world = Matrix.Translation((0, CC_FRONT_Z, 0.06)) @ Matrix.Rotation(math.pi, 4, "Z") @ ob.matrix_basis
    coll.objects.link(copy)
templates = {}
for ob in walk + props2:
    templates.setdefault(ob.name.split("_")[0], []).append(ob)


def bounds(obs):
    lo = Vector([min((o.matrix_basis @ Vector(c))[i] for o in obs for c in o.bound_box) for i in range(3)])
    hi = Vector([max((o.matrix_basis @ Vector(c))[i] for o in obs for c in o.bound_box) for i in range(3)])
    return lo, hi


def place(item, gx, gz, face_gx, face_gz, ground=GROUND, lift=0.0):
    """Put `item` (front toward its -Y) at game (gx, gz), its front facing the game direction (face_gx, face_gz)."""
    obs = templates[item]
    lo, hi = bounds(obs)
    pivot = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
    fx, fy = -face_gx, face_gz  # in Blender
    theta = math.atan2(fx, -fy)
    m = Matrix.Translation((-gx, gz, ground + lift)) @ Matrix.Rotation(theta, 4, "Z") @ Matrix.Translation(-pivot)
    for ob in obs:
        c = ob.copy()
        c.matrix_world = m @ ob.matrix_basis
        coll.objects.link(c)


place("SinglePodium", CENTRE_PODIUM[0], CENTRE_PODIUM[1], 0, 1)
place("ClassBoard", CENTRE_BOARD[0], CENTRE_BOARD[1], 0, 1)
place("FloatBarbell", CENTRE_BOARD[0], CENTRE_BOARD[1], 0, 1, lift=BARBELL_LIFT)
for z in STATION_Z:
    for side in (-1, 1):
        place("ChampPodium", side * PODIUM_X, z, -side, 0)
        place("ClassBoard", side * BOARD_X, z, -side, 0)
        place("FloatBarbell", side * BOARD_X, z, -side, 0, lift=BARBELL_LIFT)

for m in bpy.data.materials:
    if "Glass" in m.name:
        try:
            m.surface_render_method = "BLENDED"
        except Exception:
            pass
        bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            bsdf.inputs["Alpha"].default_value = 0.22
    m.use_backface_culling = True


def plane(name, x0, x1, y0, y1, z, rgb):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)], [], [(0, 1, 2, 3)])
    mat = bpy.data.materials.new(name + "Mat")
    mat.use_nodes = True
    next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = rgb + (1,)
    mesh.materials.append(mat)
    coll.objects.link(bpy.data.objects.new(name, mesh))


plane("PreviewLawn", -200, 200, -300, 0, -0.01, (0.18, 0.32, 0.12))
# The plaza: x +-60, from the ring's inner edge (a circle of 110 round (0, -215)) to the glass front (z -167),
# drawn as thin strips so its far edge follows the ring.
for k in range(60):
    x0, x1 = -60 + k * 2, -60 + (k + 1) * 2
    xm = abs((x0 + x1) / 2)
    zr = -215 + math.sqrt(max(0.0, 110.5 ** 2 - xm ** 2))
    plane("PreviewPlaza%d" % k, -x1, -x0, -167, zr, GROUND, (0.55, 0.32, 0.24))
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
sun = bpy.data.objects.new("PreviewSun", bpy.data.lights.new("PreviewSun", "SUN"))
sun.data.energy = 3.5
sun.data.color = (1.0, 0.9, 0.78)
sun.rotation_euler = (math.radians(55), 0, math.radians(-150))
coll.objects.link(sun)
camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
coll.objects.link(camera)
scene.camera = camera
camera.data.clip_end = 3000


def shot(name, eye_game, target_game, lens=24):
    ex, ey, ez = eye_game
    tx, ty, tz = target_game
    camera.location = Vector((-ex, ez, ey))
    camera.data.lens = lens
    camera.rotation_euler = (Vector((-tx, tz, ty)) - camera.location).to_track_quat("-Z", "Y").to_euler()
    scene.render.filepath = os.path.join(out_dir, name + ".png")
    bpy.ops.render.render(write_still=True)


shot("Walk_FromRing", (0, 9, -96), (0, 8, -160), 22)
shot("Walk_Station", (2, 7, -124), (-24, 4, -132), 22)
shot("Walk_High", (40, 45, -90), (0, 0, -135), 22)
shot("Walk_Centre", (6, 6, -98), (0, 4, -112), 24)
shot("Walk_Edge", (66, 10, -110), (52, 3, -150), 24)
print("DONE")
