# THE BARE ARM BELOW A SHORT SLEEVE, AS PART OF AN OUTFIT (2026-12-23). A sleeve follows the torso and the arm by shares,
# the body's arm turns rigidly: when an arm reached forward, a patch of shoulder skin came through the polo. So the outfit
# carries the arm's own skin from just inside the cuff down ("ArmSkin", coloured per person: GymPeople), and the game hides
# the body's whole upper arms (GymPeopleConfig.StaffHides): there is no shoulder left to come through.
#
#   blender -b --gpu-backend opengl art/blender/GymStaff_01.blend --python art/scripts/add_arm_skin.py
#       --python art/scripts/export_outfit_data.py -- Staff Staff      (the same prefix for both)
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector

PREFIX = sys.argv[sys.argv.index("--") + 1:][1]
INSIDE = 0.16                                                    # (how far up into the sleeve the skin goes on)
mat = bpy.data.materials.new("ArmSkin")
mat.diffuse_color = (0.6, 0.35, 0.22, 1)
for side in ("Left", "Right"):
    arm = bpy.data.objects["%s_%sUpperArm" % (PREFIX, side)]
    cuff = bpy.data.objects.get("%s_CuffStripe__%sUpperArm" % (PREFIX, side))
    if cuff is None:                                             # (a long sleeve: no bare upper arm to carry)
        continue
    ring = np.array([tuple(cuff.matrix_world @ v.co) for v in cuff.data.vertices])
    me = arm.data.copy()
    o = bpy.data.objects.new("%s_ArmSkin__%sUpperArm" % (PREFIX, side), me)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = arm.matrix_world
    b = bmesh.new()
    b.from_mesh(me)
    up = set()
    middle = Vector([*(ring[:, :2].min(axis=0) + ring[:, :2].max(axis=0)) / 2, 0])
    for v in b.verts:
        q = np.array(tuple(o.matrix_world @ v.co))
        near = np.argsort(np.hypot(ring[:, 0] - q[0], ring[:, 1] - q[1]))[:8]
        if q[2] > ring[near, 2].mean() + INSIDE:
            up.add(v)
        over = q[2] - ring[near, 2].mean() + 0.03
        if over > 0:                                             # (narrower inside the sleeve: never through its cloth)
            c = o.matrix_world @ v.co
            c.xy = c.xy.lerp(middle.xy, min(0.30, over * 3))
            v.co = o.matrix_world.inverted() @ c
    bmesh.ops.delete(b, geom=[f for f in b.faces if all(v in up for v in f.verts)], context="FACES")
    b.to_mesh(me)
    b.free()
    o.vertex_groups.clear()
    o.vertex_groups.new(name="%sUpperArm" % side).add(range(len(me.vertices)), 1.0, "REPLACE")
    me.materials.clear()
    me.materials.append(mat)
    print("ARM SKIN %s: %d points, %d faces of %d" % (side, len(me.vertices), len(me.polygons), len(arm.data.polygons)))

# One piece holds 20,000 triangles at most: the big smooth pieces give up what is too much, evenly (the letters, buttons
# and stripes keep theirs).
MOST, BIG = 19700, 700
bpy.context.view_layer.update()
pieces = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(PREFIX + "_") and "__" in o.name]


def triangles(o):
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles)


count = {o: triangles(o) for o in pieces}
total = sum(count.values())
if total > MOST:
    big = [o for o in pieces if count[o] > BIG and "Print" not in o.name]
    keep = 1 - (total - MOST) / sum(count[o] for o in big)
    for o in big:
        m = o.modifiers.new("Fewer", "DECIMATE")
        m.ratio = keep
        with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):
            bpy.ops.object.modifier_move_to_index(modifier="Fewer", index=0)
            bpy.ops.object.modifier_apply(modifier="Fewer")
    print("ARM SKIN: %d triangles down to %d (the big pieces keep %.0f%%)" % (total, sum(map(triangles, pieces)), 100 * keep))
