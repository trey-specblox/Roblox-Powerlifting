"""The FULL VOLUME set's hoop of sound (our own character Rorik Drumm, References/Full Volume Set Design.md): a brass
drum hoop with a magenta shell inside it. His scenes use it at every size: what a stamp sends out along the floor, what
stacks up in his walk-out, what wobbles flat in his miss.

1 unit = 1 stud, Z up. The hoop lies flat, its middle radius 1.

    blender -b --gpu-backend opengl --python art/scripts/build_drum_props_02.py
    blender -b art/blender/DrumProps_02.blend --python art/scripts/check_models.py       (must say CHECK PASSED)
"""
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import prop_helpers as ph  # noqa: E402

OUT = os.path.join(HERE, "..", "blender", "DrumProps_02.blend")
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o, do_unlink=True)
build = ph.Builder("DrumProps")
BRASS = ph.material("DrumBrass", (0.55, 0.34, 0.09), metallic=0.9, roughness=0.3)
SHELL = ph.material("DrumShell", (0.40, 0.02, 0.17), roughness=0.25)
build.piece("SoundHoop_Brass", BRASS, lambda bm: ph.torus(bm, Vector((0, 0, 0)), 1.0, 0.036, "XY", 80, 6))
build.piece("SoundHoop_Shell", SHELL, lambda bm: ph.torus(bm, Vector((0, 0, 0)), 0.955, 0.024, "XY", 80, 6))


def mix(a, b, t):
    return tuple(p + (q - p) * max(0.0, min(1.0, t)) for p, q in zip(a, b))


for name, low, high in (("SoundHoop_Brass", (0.36, 0.18, 0.03), (0.95, 0.66, 0.22)), ("SoundHoop_Shell", (0.36, 0.02, 0.17), (0.80, 0.06, 0.36))):
    o = bpy.data.objects[name]
    layer = o.data.color_attributes.new("Paint", "FLOAT_COLOR", "POINT")
    for v in o.data.vertices:
        layer.data[v.index].color = (*mix(low, high, 0.5 + 0.55 * v.normal.z), 1.0)
for m in (BRASS, SHELL):
    nodes = m.node_tree.nodes
    reader = nodes.new("ShaderNodeAttribute")
    reader.attribute_name = "Paint"
    m.node_tree.links.new(reader.outputs["Color"], next(n for n in nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"])
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(OUT))
print("TRIS", sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons))
