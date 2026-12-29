# Builds Barbell_RackLight: the SAME bar, plates and lock as Barbell_02 with far fewer triangles, for the 30 bars that
# lie on the gym's racks (play test 2026-12-29: those bars were 340,000 of the 757,000 triangles seen in the gym hall,
# a third of what a slow phone can draw at all, and most of them stand 30 to 100 studs away).
#
#   blender -b --factory-startup --python art/scripts/build_barbell_rack_light_01.py
#   (writes art/blender/Barbell_RackLight.blend)
#
# It runs build_barbell_02.py's own code with fewer sides and without the grooves nobody sees from a step away, so every
# size, place, part name and texture layout is Barbell_02's: the textures already uploaded for Barbell_02 fit it.
# The meet bars and the bars in close-up scenes keep Barbell_02.
import os

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
source = open(os.path.join(HERE, "build_barbell_02.py"), encoding="utf-8").read()


def swap(old, new):
    global source
    assert source.count(old) == 1, (source.count(old), old)
    source = source.replace(old, new)


swap('BLEND = os.path.join(ROOT, "art", "blender", "Barbell_02.blend")', 'BLEND = os.path.join(ROOT, "art", "blender", "Barbell_RackLight.blend")')
swap('TEX_DIR = os.path.join(ROOT, "art", "blender", "textures")', 'TEX_DIR = os.path.join(bpy.app.tempdir, "rack_light_textures")')
swap('COLL = "Barbell_02"', 'COLL = "Barbell_RackLight"')
swap("SHAFT_SEG = 32 ", "SHAFT_SEG = 12 ")
swap("SLEEVE_SEG = 32", "SLEEVE_SEG = 16")
swap("CAP_SEG = 48", "CAP_SEG = 24")
# the shaft: one plain tube (rings only where the texture changes row); the knurl is all in the texture
start = source.index("    keys = {0.0: KNURL_R, SHAFT_X: SHAFT_R}")
end = source.index("    k = 1\n    while k * CHUNK")
source = source[:start] + "    keys = {0.0: SHAFT_R, SHAFT_X: SHAFT_R}\n" + source[end:]
swap("keys[x] = KNURL_R if inside else SHAFT_R", "keys[x] = SHAFT_R")
# the sleeves: housing, flange, sleeve, lip, recess; no grooves
start = source.index("SLEEVE_PROFILE = [")
end = source.index("]", source.index("(RECESS_X, RECESS_R)")) + 1
source = (source[:start] + "SLEEVE_PROFILE = [(HOUSING_X0, 0.128), (HOUSING_X0 + 0.010, HOUSING_R), (3.226, HOUSING_R), (3.250, 0.160), "
          "(3.250, COLLAR_R), (COLLAR_X1, COLLAR_R), (COLLAR_X1, SLEEVE_R), (SLEEVE_X1 - 0.016, SLEEVE_R), "
          "(SLEEVE_X1, SLEEVE_R - 0.014), (SLEEVE_X1, RECESS_R), (RECESS_X, RECESS_R)]" + source[end:])
# the logos: only their front faces
swap("parts.append(B.piece(\"Bar_EndCapLogos\", MAT_LOGO, build_logos))",
     "def front_only(bm):\n    build_logos(bm)\n    bm.normal_update()\n    drop = [f for f in bm.faces if f.normal.x * f.calc_center_median().x <= 0 or abs(f.normal.x) < 0.9]\n"
     "    bmesh.ops.delete(bm, geom=drop, context='FACES')\n\n\nparts.append(B.piece(\"Bar_EndCapLogos\", MAT_LOGO, front_only))")
swap("importlib.reload(P)", "importlib.reload(P)\nP_dims = P.dims\nP.dims = lambda *a: {**P_dims(*a), 'seg': 36 if P_dims(*a)['big'] else 24}\n"
     "P_profile = P.profile\n"
     "P.profile = lambda D: [q for i, q in enumerate(P_profile(D)) if i not in (2, 5)]  # (the rounded rim: one step less)")
exec(compile(source, os.path.join(HERE, "build_barbell_02.py"), "exec"))
