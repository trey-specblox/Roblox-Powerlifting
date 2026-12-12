"""A fitted muscle-body garment set as data the game can build (2026-12-09; first use: the Studio proof of the singlet).

    blender -b <fitted body .blend, from muscle_singlet_fit_01.py then muscle_belt_fit_01.py> --python
        art/scripts/export_muscle_gear.py -- <out.json>

Everything is written in the GAME's rest frame, the one src/server/Economy/MuscleBody.luau builds its pieces in and
art/scripts/muscle_surface.py reads back: Roblox axes, studs, y up from the floor. The preview bodies stand in Blender's
axes (z up, facing -Y, the lifter's left at +X), so a point (x, y, z) there is (-x, z, y) here (checked 2026-12-09:
the 59 kg LeftUpperLeg sits at x = -0.48 in the game's data, +0.5 in the preview).

    { "singlet": { "points": [x, y, z, ...],            one entry per point of the cloth
                   "follow": [[joint, share, ...], ...],  what each point rides on: names from "joints", shares sum to 1
                   "faces":  [a, b, c, colour, ...],      triangles (0-based points) and an index into "colours"
                   "colours": ["Main", "Panel", "Piping"] },
      "belt":    { "points": [...], "faces": [...], "colours": [...], "on": "UpperTorso" },   rigid on one piece
      "joints":  ["LowerTorso", "UpperTorso", "LeftUpperLeg", "RightUpperLeg", "LeftHipHalf", "RightHipHalf"],
      "helpers": { "LeftHipHalf": { "in": "LowerTorso", "half_of": "LeftUpperLeg", "at": [x, y, z] }, ... } }

A helper is a joint that is not a body piece: it sits in the piece "in", at "at" (rest frame), and turns half as far as
the piece "half_of" has turned against "in" (the half-turn hip: muscle_singlet_fit_01.py).
"""
import json
import sys

import bpy

OUT = sys.argv[sys.argv.index("--") + 1]
PREFIX = "Skinny"
rig = bpy.data.objects[PREFIX + "Rig"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
ORIGIN = rig.matrix_world.translation.copy()


def game(p):
    q = p - ORIGIN
    return [round(-q.x, 4), round(q.z, 4), round(q.y, 4)]


def mesh_of(ob, colour_of_slot):
    me = ob.data
    me.calc_loop_triangles()
    points = []
    for v in me.vertices:
        points += game(ob.matrix_world @ v.co)
    faces = []
    for t in me.loop_triangles:
        faces += [t.vertices[0], t.vertices[1], t.vertices[2], colour_of_slot(t.material_index)]
    return points, faces


data = {}
ob = bpy.data.objects.get(PREFIX + "_MuscleSinglet")
if ob is not None:
    colours = [m.name.replace("MuscleSinglet_", "") for m in ob.data.materials]
    points, faces = mesh_of(ob, lambda slot: slot)
    joints = [g.name for g in ob.vertex_groups]
    follow = []
    for v in ob.data.vertices:
        ws = sorted(((g.weight, g.group) for g in v.groups if g.weight > 1e-3), reverse=True)[:4]
        total = sum(w for w, _ in ws)
        row = []
        for w, g in ws:
            row += [g, round(w / total, 4)]
        follow.append(row)
    data["singlet"] = {"points": points, "follow": follow, "faces": faces, "colours": colours}
    data["joints"] = joints
    helpers = {}
    for side in ("Left", "Right"):
        b = rig.data.bones.get(side + "HipHalf")
        if b is not None:
            helpers[side + "HipHalf"] = {"in": "LowerTorso", "half_of": side + "UpperLeg",
                                         "at": game(rig.matrix_world @ b.head_local)}
    data["helpers"] = helpers
belt = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(PREFIX + "_MuscleBelt")]
if belt:
    colours, points, faces = [], [], []
    for o in sorted(belt, key=lambda o: o.name):
        key = o.name.replace(PREFIX + "_MuscleBelt", "")
        colours.append(key)
        base = len(points) // 3
        p, f = mesh_of(o, lambda slot, k=len(colours) - 1: k)
        points += p
        for i in range(0, len(f), 4):
            faces += [f[i] + base, f[i + 1] + base, f[i + 2] + base, f[i + 3]]
    data["belt"] = {"points": points, "faces": faces, "colours": colours, "on": "UpperTorso"}
with open(OUT, "w", encoding="utf-8") as fh:
    json.dump(data, fh, separators=(",", ":"))
print("EXPORTED %s: singlet %d points %d triangles, belt %d points %d triangles"
      % (OUT, len(data.get("singlet", {}).get("points", [])) // 3, len(data.get("singlet", {}).get("faces", [])) // 4,
         len(data.get("belt", {}).get("points", [])) // 3, len(data.get("belt", {}).get("faces", [])) // 4))
