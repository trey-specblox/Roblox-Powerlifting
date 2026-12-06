# Step 4 of art/scripts/build_generated_bodies_02_joints.ps1 (2026-12-04, user: "some of the builds have a noticeable
# elbow flare ... the shoulder area is going one direction and the elbow is directing a whole nother direction").
# The resting arm straightened (sideways, front view): the upper arm turns IN by SPLIT x the elbow angle (round the
# shoulder, carrying the forearm with it) and the forearm then turns OUT by (1 - SPLIT) x the angle round the elbow.
# Net effect with SPLIT 0.4: 60% of the elbow bend removed, the forearm's own direction moves out by only 20% of the
# angle, so the hands stay by the thighs. The elbow angle was 11 deg (Skinny) to 29 deg (BigBuff) and is now 5-12 deg;
# a smooth skin hid it, rigid pieces showed it as a break. Bones and every mesh on them (upper arm, forearm, hand, hand
# swaps) move together, so the pieces stay on their bones.
# SPLIT 0.4 chosen by look + anim_qa: 0.5 (half the bend left) sank Fat's hand into the outfit in
# Entrance_Hype_ChestSlap; 0.3 (30% left) swung the big builds' hands out from the body.
#   blender -b <jointed.blend> --python art/scripts/gen_body_straighten_02.py -- <out.blend>
import bpy, math, os, sys
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]
KEEP = float(os.environ.get("SA_KEEP", "0.0"))     # scales the whole correction down (0 = full correction)
# STRAIGHT ARMS (2026-12-04, gen_body_skeleton_02.py): with skeleton v2 the forearm and hand turn FULLY into line
# round the elbow (split 0: the upper arm stays as built, already capped at GEN02_ARM_TILT); the old table (v1) or
# GEN02_STRAIGHT=0 keeps the 2026-12-04 approved 0.4 (60% of the bend removed).
_V1 = os.environ.get("GEN02_SKELETON", "v2") == "v1" or os.environ.get("GEN02_STRAIGHT", "1") == "0"
SPLIT = float(os.environ.get("SA_SPLIT", "0.4" if _V1 else "0.0"))   # share taken by turning the upper arm in
BUILDS = [o.name[:-3] for o in sorted(bpy.data.objects, key=lambda o: o.location.x) if o.type == "ARMATURE" and o.name.endswith("Rig")]   # (any builds: the seven or the ladder, 2026-12-05)
HAND_PARTS = ("Hand", "FistLeft", "FistRight", "GripLeft", "GripRight", "SquatGripLeft", "SquatGripRight",
              "BenchGripLeft", "BenchGripRight", "PointLeft", "PointRight", "ThumbsUpLeft", "ThumbsUpRight")


def rot_about(p, ang, axis=Vector((0, 1, 0))):
    return Matrix.Translation(p) @ Matrix.Rotation(ang, 4, axis) @ Matrix.Translation(-p)


def side_of(name, side):
    other = "Right" if side == "Left" else "Left"
    return (side in name) and not (other in name and side not in name.replace(other, ""))


for b in BUILDS:
    rig = bpy.data.objects[b + "Rig"]
    moves = {}
    for side in ("Left", "Right"):
        bn = rig.data.bones
        s = bn[side + "UpperArm"].head_local.copy(); e = bn[side + "LowerArm"].head_local.copy(); w = bn[side + "Hand"].head_local.copy()
        ua, la = (e - s), (w - e)
        a_ua = math.atan2(ua.x, -ua.z); a_la = math.atan2(la.x, -la.z)
        d = a_la - a_ua                      # sideways elbow angle (front view)
        fix = d * (1 - KEEP)
        t_up = fix * SPLIT                   # upper arm turned toward the forearm's side
        t_fa = -fix * (1 - SPLIT)            # forearm turned toward the upper arm's side
        # front view angle about +Y: rotating by +ang about Y moves x toward -z... use sign so the angle closes
        M_up = rot_about(s, -t_up)
        e2 = M_up @ e
        M_fa = rot_about(e2, -t_fa) @ M_up
        moves[side] = (M_up, M_fa, math.degrees(d))
    # meshes
    for o in bpy.data.objects:
        if o.type != "MESH" or not o.name.startswith(b + "_"):
            continue
        part = o.name[len(b) + 1:]
        for side in ("Left", "Right"):
            M_up, M_fa, d = moves[side]
            if part in (side + "UpperArm", side + "ShoulderCap"):
                M = M_up
            elif part == side + "LowerArm" or part == side + "Hand" or (part.endswith(side) and any(part.startswith(h) for h in HAND_PARTS)):
                M = M_fa
            else:
                continue
            mw = o.matrix_world.copy()
            Mo = rig.matrix_world.inverted() @ mw          # mesh space -> rig space
            for v in o.data.vertices:
                v.co = Mo.inverted() @ (M @ (Mo @ v.co))
            o.data.update()
    # bones
    bpy.context.view_layer.objects.active = rig
    for o_ in bpy.context.view_layer.objects:
        o_.select_set(o_ is rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for side in ("Left", "Right"):
        M_up, M_fa, d = moves[side]
        eb = rig.data.edit_bones
        for name, M in ((side + "UpperArm", M_up), (side + "LowerArm", M_fa), (side + "Hand", M_fa)):
            if name in eb:
                bb = eb[name]
                h, t = M @ bb.head, M @ bb.tail
                bb.head, bb.tail = h, t
        for bb in eb:
            if bb.name.startswith(side) and bb.parent is not None and bb.parent.name == side + "Hand":
                bb.head, bb.tail = M_fa @ bb.head, M_fa @ bb.tail
    bpy.ops.object.mode_set(mode="OBJECT")
    print("[Straighten] %s elbow angle L %.1f R %.1f -> kept %.0f%%" % (b, moves["Left"][2], moves["Right"][2], KEEP * 100), flush=True)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
print("[Straighten] saved", OUT, flush=True)
