# The same four pictures for every plate design (build_plate_skins_01.py): the loaded bar on a platform, the end of the bar
# up close, the lifter's side, and the seven plates in a row. Backface culling on, as Roblox draws.
import math
import os

import bmesh
import bpy
from mathutils import Vector

import prop_helpers as H

START = 3.31
LOAD = ["Plate_25", "Plate_25", "Plate_20", "Plate_10", "Plate_5"]
ORDER = ["Plate_25", "Plate_20", "Plate_15", "Plate_10", "Plate_5", "Plate_2_5", "Plate_1_25"]


def shoot(plates, collar, offset, out, name, barbell, only=None):
    scene = bpy.context.scene
    coll = bpy.data.collections.new("Pictures")
    scene.collection.children.link(coll)
    with bpy.data.libraries.load(os.path.abspath(barbell), link=False) as (src, dst):
        dst.objects = [n for n in src.objects if n in ("Bar_Shaft", "Bar_Sleeves", "Bar_EndCaps", "Bar_EndCapLogos")]
    bar = []
    for ob in dst.objects:
        coll.objects.link(ob)
        ob.location.z += 1
        bar.append(ob)
    for ob in list(plates.values()) + [collar]:
        ob.hide_render = True

    def copy(src_ob, loc, rot=0.0):
        ob = bpy.data.objects.new("Pic", src_ob.data)
        ob.location, ob.rotation_euler = loc, (0, 0, rot)
        coll.objects.link(ob)
        return ob
    for side in (1, -1):
        x = START
        for n in LOAD:
            t = plates[n].dimensions.x
            bar.append(copy(plates[n], (side * (x + t / 2), 0, 1), 0 if side == 1 else math.pi))
            x += t
        bar.append(copy(collar, (side * (x + offset.x), side * offset.y, 1 + offset.z), 0 if side == 1 else math.pi))
    row, y = [], -40.0
    for n in ORDER:
        d = plates[n].dimensions.y
        row.append(copy(plates[n], (0, y + d / 2, d / 2)))
        y += d + 0.28
    mid = (-40 + y - 0.28) / 2

    def ground(nm, sx, sy, z, colour, rough):
        me = bpy.data.meshes.new(nm)
        b = bmesh.new()
        bmesh.ops.create_grid(b, x_segments=1, y_segments=1, size=1)
        for v in b.verts:
            v.co.x *= sx
            v.co.y *= sy
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(nm, me)
        ob.location.z = z
        me.materials.append(H.material(nm, colour, 0.0, rough))
        coll.objects.link(ob)
        return ob
    ground("PicFloor", 200, 200, -0.012, (0.10, 0.105, 0.12), 0.8)
    wood = ground("PicWood", 6.4, 3.0, -0.004, (0.46, 0.29, 0.15), 0.45)

    for m in bpy.data.materials:
        m.use_backface_culling = True
    for eng in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
        try:
            scene.render.engine = eng
            break
        except TypeError:
            continue
    scene.view_settings.view_transform = "Standard"
    scene.eevee.taa_render_samples = 48
    world = bpy.data.worlds.new("PicWorld")
    scene.world = world
    world.use_nodes = True
    bg = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    bg.inputs[0].default_value = (0.50, 0.55, 0.64, 1)
    bg.inputs[1].default_value = 0.62

    def lamp(kind, energy, loc, at, size=3.0, colour=(1, 1, 1)):
        d = bpy.data.lights.new("PicLamp", kind)
        d.energy, d.color = energy, colour
        if kind == "AREA":
            d.size = size
        ob = bpy.data.objects.new("PicLamp", d)
        ob.location = loc
        ob.rotation_euler = (Vector(at) - Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        scene.collection.objects.link(ob)
    lamp("SUN", 2.6, (5, -6, 8), (0, 0, 0))
    for cx, cy in ((4, 0), (0, mid)):
        lamp("AREA", 260, (cx + 4, cy - 4, 5), (cx, cy, 1), 3.0, (1, 0.96, 0.9))
        lamp("AREA", 160, (cx + 3, cy + 5, 3), (cx, cy, 1), 3.0, (0.8, 0.9, 1))
    cam = bpy.data.objects.new("PicCam", bpy.data.cameras.new("PicCam"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.clip_start = 0.02

    def snap(what, eye, at, lens, res):
        if only and what not in only:
            return
        cam.location = Vector(eye)
        cam.rotation_euler = (Vector(at) - cam.location).to_track_quat("-Z", "Y").to_euler()
        cam.data.lens = lens
        scene.render.resolution_x, scene.render.resolution_y = res
        scene.render.filepath = os.path.join(out, f"{name}_{what}.png")
        bpy.ops.render.render(write_still=True)
    snap("bar", (7.6, -6.4, 3.3), (0.9, 0, 0.75), 34, (1600, 800))
    snap("end", (6.9, -2.9, 1.9), (3.75, 0, 0.98), 42, (1000, 1000))
    snap("lifter", (0, -8.4, 3.1), (0, 0, 1.0), 29, (1600, 480))
    snap("row", (11.8, mid - 0.7, 2.0), (0, mid, 0.9), 34, (1600, 480))
