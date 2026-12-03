# Builds Campus_01: the Trading Center and Central Plaza pieces of the campus layout (2026-12-02, campus step 2,
# References/Campus Layout; user: a trading center "to trade, ask questions, and have just cool areas where people can
# hangout", the plaza "pretty big").
#
#   TradingPavilion  48 x 28 open-sided pavilion on a timber deck: steel posts and beams, a pitched charcoal roof
#                    (no flat roofs) with a light timber soffit under it, a navy fascia band, a long help desk in
#                    the middle ("ask questions") and two benches along the back. Its name floats above it in the
#                    game (floating name UI, never a board on the building).
#   MarketStall      10 x 7 market stall: timber counter and top, a back panel, four posts, a forward-sloping
#                    striped awning with a scalloped valance (stripes A/B: each stall gets its own colour pair in the
#                    game), a hanging TRADE board and a stack of crates. One mesh reused on every stall.
#   PlazaStage       30 x 14 stage: a black deck with a yellow edge strip, centre steps, two box-truss towers with a
#                    top truss, a big screen (for the plaza's boards and events later) and two speaker stacks.
#
# Scale as the gym's props (1 unit = 1 stud = 0.225 m; the blocky lifters are about 5.5 studs tall). Axes and names
# as in prop_helpers.py: each item stands on z = 0 with its front toward -Y; objects are "<Item>_<Piece>" with ONE
# material each.
#
#   blender -b --python art/scripts/build_campus_01.py -- <out.blend> <out.glb> <preview.png>
# Then, before uploading: blender -b <out.blend> --python art/scripts/check_models.py (must say CHECK PASSED).

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("Campus_01")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness)


# Preview colours only: the game paints every piece from StarterGymConfig.PropColourways.
CHARCOAL = mat("Campus_Charcoal", (52, 54, 60), roughness=0.5)
STEEL = mat("Campus_Steel", (70, 74, 82), metallic=0.6, roughness=0.4)
SILVER = mat("Campus_Silver", (190, 194, 200), metallic=0.8, roughness=0.3)
TIMBER = mat("Campus_Timber", (176, 128, 82))
TIMBER_LIGHT = mat("Campus_TimberLight", (214, 176, 128))
NAVY = mat("Campus_Navy", (30, 48, 98))
WHITE = mat("Campus_White", (236, 236, 232))
RED = mat("Campus_Red", (200, 30, 38))
BLACK = mat("Campus_Black", (24, 24, 26))
YELLOW = mat("Campus_Yellow", (242, 190, 30))
CRATE = mat("Campus_Crate", (150, 108, 66))

objects = []
ROT_X = lambda a: Matrix.Rotation(a, 4, "X")  # noqa: E731


# ---------------------------------------------------------------------------------------------- TradingPavilion
PW, PD = 48.0, 28.0  # deck size (X across the front, Y front to back)
DECK_H = 0.6
POST_H = 12.0  # deck top to the beams' bottom
POST_XS = (-23.0, -11.5, 0.0, 11.5, 23.0)
POST_YS = (-13.0, 13.0)
EAVE_Z = DECK_H + POST_H + 1.2  # the beams' top
RIDGE_RISE = 4.8
OVER = 1.5  # roof overhang past the posts' line, each side (front/back) and 1 at the ends


def pavilion_deck(bm):
    H.span(bm, (-PW / 2, -PD / 2, 0), (PW / 2, PD / 2, DECK_H))
    # A step along the front, half the deck's height.
    H.span(bm, (-PW / 2 + 2, -PD / 2 - 1.6, 0), (PW / 2 - 2, -PD / 2, DECK_H / 2))


def pavilion_posts(bm):
    for x in POST_XS:
        for y in POST_YS:
            H.span(bm, (x - 0.4, y - 0.4, DECK_H), (x + 0.4, y + 0.4, DECK_H + POST_H))


def pavilion_beams(bm):
    top = EAVE_Z
    for y in POST_YS:  # along the front and back
        H.span(bm, (-PW / 2 - 0.5, y - 0.45, top - 1.2), (PW / 2 + 0.5, y + 0.45, top))
    for x in POST_XS:  # ties across, and a king post up to the ridge
        H.span(bm, (x - 0.35, POST_YS[0], top - 0.9), (x + 0.35, POST_YS[1], top - 0.3))
        H.span(bm, (x - 0.3, -0.3, top - 0.3), (x + 0.3, 0.3, top + RIDGE_RISE - 0.9))
    H.span(bm, (-PW / 2 - 0.5, -0.4, top + RIDGE_RISE - 1.3), (PW / 2 + 0.5, 0.4, top + RIDGE_RISE - 0.5))  # ridge beam


def roof_slope(bm, sign, thickness, drop):
    """One slope (sign -1 front, +1 back) from its eave (OVER past the posts) up to the ridge, `drop` below the top."""
    run = abs(POST_YS[0]) + OVER
    angle = math.atan2(RIDGE_RISE, run)
    length = math.hypot(run, RIDGE_RISE) + 0.4
    centre = Vector((0, sign * run / 2, EAVE_Z + RIDGE_RISE / 2 - drop))
    # Tilted so each slope rises toward the ridge (y = 0): the front one (-Y side) up toward +Y, the back one down.
    H.box(bm, centre, (PW + 2 + 2 * OVER, length, thickness), ROT_X(-sign * angle))


def pavilion_roof(bm):
    roof_slope(bm, -1, 0.5, 0.0)
    roof_slope(bm, 1, 0.5, 0.0)
    H.span(bm, (-PW / 2 - 1 - OVER, -0.5, EAVE_Z + RIDGE_RISE - 0.05), (PW / 2 + 1 + OVER, 0.5, EAVE_Z + RIDGE_RISE + 0.45))


def pavilion_soffit(bm):
    # A thin timber lining under each slope, 0.45 below the roof's middle (0.2 clear of its underside).
    roof_slope(bm, -1, 0.1, 0.45)
    roof_slope(bm, 1, 0.1, 0.45)


def pavilion_fascia(bm):
    # A navy band along the front and back eaves, under the roof's edge.
    run = abs(POST_YS[0]) + OVER
    for sign in (-1, 1):
        y = sign * (run - 0.15)
        H.span(bm, (-PW / 2 - 1 - OVER, y - 0.15, EAVE_Z - 0.9), (PW / 2 + 1 + OVER, y + 0.15, EAVE_Z + 0.2))


def pavilion_desk(bm):
    # The help desk, across the middle, a little toward the front: a long counter with a front panel.
    H.span(bm, (-6, -5.2, DECK_H), (6, -3.6, DECK_H + 3.6))
    H.span(bm, (-6, -3.6, DECK_H), (-4.8, -1.2, DECK_H + 3.6))
    H.span(bm, (4.8, -3.6, DECK_H), (6, -1.2, DECK_H + 3.6))


def pavilion_desk_top(bm):
    H.span(bm, (-6.3, -5.6, DECK_H + 3.6), (6.3, -0.9, DECK_H + 3.85))


def pavilion_benches(bm):
    for x in (-14.0, 14.0):
        H.span(bm, (x - 6, 9.2, DECK_H + 2.1), (x + 6, 11.4, DECK_H + 2.4))  # seat
        H.span(bm, (x - 6, 11.4, DECK_H + 2.4), (x + 6, 11.8, DECK_H + 4.6))  # back rest


def pavilion_bench_legs(bm):
    for x in (-14.0, 14.0):
        for dx in (-5.4, 0.0, 5.4):
            H.span(bm, (x + dx - 0.2, 9.4, DECK_H), (x + dx + 0.2, 11.6, DECK_H + 2.1))


objects += [
    B.piece("TradingPavilion_Deck", TIMBER, pavilion_deck, smooth=False),
    B.piece("TradingPavilion_Posts", STEEL, pavilion_posts, smooth=False),
    B.piece("TradingPavilion_Beams", STEEL, pavilion_beams, smooth=False),
    B.piece("TradingPavilion_Roof", CHARCOAL, pavilion_roof, smooth=False),
    B.piece("TradingPavilion_Soffit", TIMBER_LIGHT, pavilion_soffit, smooth=False),
    B.piece("TradingPavilion_Fascia", NAVY, pavilion_fascia, smooth=False),
    B.piece("TradingPavilion_Desk", WHITE, pavilion_desk, smooth=False),
    B.piece("TradingPavilion_DeskTop", TIMBER_LIGHT, pavilion_desk_top, smooth=False),
    B.piece("TradingPavilion_Benches", TIMBER, pavilion_benches, smooth=False),
    B.piece("TradingPavilion_BenchLegs", BLACK, pavilion_bench_legs, smooth=False),
]

# ---------------------------------------------------------------------------------------------- MarketStall
SW, SD = 10.0, 7.0
FRONT_Y, BACK_Y = -SD / 2, SD / 2
AWNING_BACK_Z, AWNING_FRONT_Z = 9.0, 7.6
AWNING_FRONT_Y = FRONT_Y - 1.2
STRIPES = 8


def stall_counter(bm):
    H.span(bm, (-4.6, FRONT_Y + 0.3, 0), (4.6, FRONT_Y + 1.9, 3.4))


def stall_top(bm):
    H.span(bm, (-4.9, FRONT_Y, 3.4), (4.9, FRONT_Y + 2.3, 3.65))


def stall_back(bm):
    H.span(bm, (-4.6, BACK_Y - 0.6, 0.2), (4.6, BACK_Y - 0.3, 6.0))


def stall_frame(bm):
    for x in (-4.85, 4.85):
        H.span(bm, (x - 0.2, FRONT_Y - 0.1, 0), (x + 0.2, FRONT_Y + 0.3, AWNING_FRONT_Z + 0.15))
        H.span(bm, (x - 0.2, BACK_Y - 0.3, 0), (x + 0.2, BACK_Y + 0.1, AWNING_BACK_Z + 0.15))
        H.span(bm, (x - 0.15, FRONT_Y, AWNING_FRONT_Z - 0.2), (x + 0.15, BACK_Y, AWNING_FRONT_Z + 0.1))  # side rail


def awning_stripes(bm, odd):
    """Every other stripe of the sloped awning and its valance (odd: 1, 3, 5...; else 0, 2, 4...)."""
    run = BACK_Y + 0.3 - AWNING_FRONT_Y
    drop = AWNING_BACK_Z - AWNING_FRONT_Z
    angle = math.atan2(drop, run)
    length = math.hypot(run, drop)
    width = (SW + 0.6) / STRIPES
    mid_y = (BACK_Y + 0.3 + AWNING_FRONT_Y) / 2
    mid_z = (AWNING_BACK_Z + AWNING_FRONT_Z) / 2 + 0.2
    for k in range(STRIPES):
        if (k % 2 == 1) != odd:
            continue
        x = -(SW + 0.6) / 2 + (k + 0.5) * width
        H.box(bm, Vector((x, mid_y, mid_z)), (width, length, 0.12), ROT_X(-angle))
        # The valance: a hanging flap with a rounded (scalloped) bottom.
        H.span(bm, (x - width / 2, AWNING_FRONT_Y - 0.06, AWNING_FRONT_Z - 0.6), (x + width / 2, AWNING_FRONT_Y + 0.06,
                                                                                  AWNING_FRONT_Z + 0.25))
        H.cylinder(bm, (x, AWNING_FRONT_Y, AWNING_FRONT_Z - 0.6), width / 2, 0.12, axis="Y", segments=10)


def stall_sign(bm):
    H.span(bm, (-2.4, AWNING_FRONT_Y - 0.25, AWNING_FRONT_Z - 2.4), (2.4, AWNING_FRONT_Y - 0.1, AWNING_FRONT_Z - 1.1))


def stall_sign_text(bm):
    B.add_text(bm, "TRADE", 0.95, 0.03, H.on_front((0, 0, 0), AWNING_FRONT_Y - 0.25, AWNING_FRONT_Z - 1.75))


def stall_crates(bm):
    H.span(bm, (3.0, BACK_Y - 2.6, 0), (4.4, BACK_Y - 1.2, 1.4))
    H.span(bm, (1.4, BACK_Y - 2.6, 0), (2.9, BACK_Y - 1.1, 1.5))
    H.span(bm, (2.2, BACK_Y - 2.5, 1.5), (3.6, BACK_Y - 1.2, 2.8))


objects += [
    B.piece("MarketStall_Counter", TIMBER, stall_counter, smooth=False),
    B.piece("MarketStall_Top", TIMBER_LIGHT, stall_top, smooth=False),
    B.piece("MarketStall_Back", WHITE, stall_back, smooth=False),
    B.piece("MarketStall_Frame", STEEL, stall_frame, smooth=False),
    B.piece("MarketStall_AwningA", RED, lambda bm: awning_stripes(bm, False)),
    B.piece("MarketStall_AwningB", WHITE, lambda bm: awning_stripes(bm, True)),
    B.piece("MarketStall_Sign", NAVY, stall_sign, smooth=False),
    B.piece("MarketStall_SignText", WHITE, stall_sign_text, smooth=False),
    B.piece("MarketStall_Crates", CRATE, stall_crates, smooth=False),
]

# ---------------------------------------------------------------------------------------------- PlazaStage
GW, GD, GH = 30.0, 14.0, 2.0


def stage_deck(bm):
    H.span(bm, (-GW / 2, -GD / 2, 0), (GW / 2, GD / 2, GH))


def stage_edge(bm):
    # A yellow strip along the deck's front edge, 0.05 proud of the front and the top.
    H.span(bm, (-GW / 2, -GD / 2 - 0.05, GH - 0.25), (GW / 2, -GD / 2 + 0.3, GH + 0.05))


def stage_steps(bm):
    for k in range(3):
        rise = GH * (k + 1) / 4
        H.span(bm, (-4, -GD / 2 - 3 + k, 0), (4, -GD / 2 - 2 + k, rise))


def stage_truss(bm):
    towers = (-GW / 2 + 1.0, GW / 2 - 1.0)
    top = GH + 15
    y0, y1 = GD / 2 - 2.0, GD / 2 - 0.6
    for x in towers:
        for dx in (-0.6, 0.6):
            for y in (y0, y1):
                H.cylinder(bm, (x + dx, y, (GH + top) / 2), 0.12, top - GH, segments=8)
        for k in range(5):  # rungs
            z = GH + 1.5 + k * 3
            H.cylinder(bm, (x, y0, z), 0.08, 1.2, axis="X", segments=6)
            H.cylinder(bm, (x, y1, z), 0.08, 1.2, axis="X", segments=6)
    for dz in (-0.6, 0.6):  # the top truss across
        for y in (y0, y1):
            H.cylinder(bm, (0, y, top + dz), 0.12, towers[1] - towers[0] + 1.2, axis="X", segments=8)
    # Two straps the screen hangs from (from the top truss's lower bars down into the screen frame's top).
    frame_top = GH + 13.6
    for x in (-6.0, 6.0):
        H.cylinder(bm, (x, (y0 + y1) / 2, (top - 0.6 + frame_top - 0.2) / 2), 0.1, top - 0.6 - frame_top + 0.2, segments=6)
        H.cylinder(bm, (x, (y0 + y1) / 2, top - 0.6), 0.1, y1 - y0, axis="Y", segments=6)


def stage_screen_frame(bm):
    H.span(bm, (-10.6, GD / 2 - 1.7, GH + 3.4), (10.6, GD / 2 - 1.0, GH + 13.6))


def stage_screen(bm):
    # The screen's face, 0.05 in front of the frame: the game draws on it.
    H.span(bm, (-10.0, GD / 2 - 1.75, GH + 4.0), (10.0, GD / 2 - 1.65, GH + 13.0))


def stage_speakers(bm):
    for x in (-GW / 2 + 1.6, GW / 2 - 1.6):
        H.span(bm, (x - 1.4, -GD / 2 + 0.6, GH), (x + 1.4, -GD / 2 + 2.6, GH + 4.4))
        H.span(bm, (x - 1.2, -GD / 2 + 0.8, GH + 4.4), (x + 1.2, -GD / 2 + 2.4, GH + 6.4))


def stage_speaker_cones(bm):
    for x in (-GW / 2 + 1.6, GW / 2 - 1.6):
        for z, r in ((GH + 1.4, 0.9), (GH + 3.4, 0.6), (GH + 5.4, 0.7)):
            H.cylinder(bm, (x, -GD / 2 + 0.55, z), r, 0.12, axis="Y", segments=16)


objects += [
    B.piece("PlazaStage_Deck", BLACK, stage_deck, smooth=False),
    B.piece("PlazaStage_Edge", YELLOW, stage_edge, smooth=False),
    B.piece("PlazaStage_Steps", CHARCOAL, stage_steps, smooth=False),
    B.piece("PlazaStage_Truss", SILVER, stage_truss),
    B.piece("PlazaStage_ScreenFrame", BLACK, stage_screen_frame, smooth=False),
    B.piece("PlazaStage_Screen", NAVY, stage_screen, smooth=False),
    B.piece("PlazaStage_Speakers", BLACK, stage_speakers, smooth=False),
    B.piece("PlazaStage_SpeakerCones", CHARCOAL, stage_speaker_cones),
]

# Lay the three side by side for the previews (each item's own position does not matter: the game splits the file
# into items by name and places each by its own bounds).
for ob in objects:
    if ob.name.startswith("MarketStall"):
        ob.location.x += 40
    elif ob.name.startswith("PlazaStage"):
        ob.location.x += 72

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    # Previews as Roblox draws it: one-sided faces.
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 35
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_shadows = True
    scene.view_settings.view_transform = "Standard"
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.55, 0.57, 0.6)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1000, 700
    root, ext = os.path.splitext(argv[2])
    shots = (
        ("_Pavilion", (30, -52, 22), (0, 0, 7)),
        ("_PavilionInside", (0, -9, 5.5), (0, 8, 5)),
        ("_Stall", (48, -16, 8), (40, 0, 4)),
        ("_Stage", (82, -32, 12), (72, 0, 6)),
        ("_All", (36, -110, 55), (36, 0, 4)),
    )
    for suffix, eye, target in shots:
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {}
for ob in objects:
    item = ob.name.split("_")[0]
    tris[item] = tris.get(item, 0) + sum(len(p.vertices) - 2 for p in ob.data.polygons)
print("Campus_01 triangles per item:", tris)
print("Campus_01 built:", sorted(o.name for o in B.coll.objects))
print("DONE")
