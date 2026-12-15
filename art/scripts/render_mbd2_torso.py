"""Render a muscle body data set's torso and arms (one key) in Blender, for chest and back checks against references.

    blender -b --gpu-backend opengl --python art/scripts/render_mbd2_torso.py -- <data folder> <key> <out prefix> [label]

Builds UpperTorso, LowerTorso and both arms from the MBD2 set at that key (26 = squat, deadlift and bench all trained;
parts with fewer keys take their last), in a plain clay material with studio light (Workbench), and renders
<out prefix>_front.png (a little below the chest, as the user looks), _threequarter.png, _side.png and _back.png.
Axes: the game's (x, y, z) with -z forward -> Blender (-x, z, y), facing -Y.
"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mbd2  # noqa: E402

argv = sys.argv[sys.argv.index("--") + 1:]
folder, key, prefix = argv[0], int(argv[1]), argv[2]
label = argv[3] if len(argv) > 3 else ""

for obj in list(bpy.data.objects):
    bpy.data.objects.remove(obj, do_unlink=True)

data = mbd2.read(folder)
PARTS = ["UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"]
mat = bpy.data.materials.new("Clay")
mat.diffuse_color = (0.86, 0.66, 0.55, 1)
lo, hi = np.array([1e9] * 3), np.array([-1e9] * 3)
for name in PARTS:
    entry = mbd2.part(data, name)
    P = entry["keys"][min(key, len(entry["keys"]) - 1)][0]
    V = np.stack([-P[:, 0], P[:, 2], P[:, 1]], axis=1)
    lo, hi = np.minimum(lo, V.min(0)), np.maximum(hi, V.max(0))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(V.tolist(), [], entry["T"].tolist())
    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    bpy.context.scene.collection.objects.link(obj)

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_cavity = True
scene.display.shading.cavity_type = "WORLD"
scene.render.resolution_x, scene.render.resolution_y = 900, 900
scene.render.film_transparent = False
scene.world = bpy.data.worlds.new("W") if scene.world is None else scene.world
scene.world.color = (0.18, 0.19, 0.22)

centre = (lo + hi) / 2
chest = np.array([centre[0], centre[1], lo[2] + (hi[2] - lo[2]) * 0.72])
size = float(max(hi - lo))
cam_data = bpy.data.cameras.new("Cam")
cam_data.lens = 50
cam = bpy.data.objects.new("Cam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam


def shoot(name, yaw_deg, drop, dist_k=1.55):
    yaw = math.radians(yaw_deg)
    d = size * dist_k
    eye = chest + np.array([math.sin(yaw) * d, -math.cos(yaw) * d, -drop * size])
    cam.location = eye.tolist()
    direction = chest - eye
    rot = direction / np.linalg.norm(direction)
    cam.rotation_mode = "XYZ"
    pitch = math.atan2(rot[2], math.hypot(rot[0], rot[1]))
    heading = math.atan2(rot[0], rot[1])
    cam.rotation_euler = (math.pi / 2 + pitch, 0, -heading)
    scene.render.filepath = "%s_%s.png" % (prefix, name)
    bpy.ops.render.render(write_still=True)


shoot("front", 0, 0.18)
shoot("threequarter", 35, 0.10)
shoot("side", 90, 0.0)
shoot("back", 180, 0.05)
print("[RenderTorso] done", prefix, label)
