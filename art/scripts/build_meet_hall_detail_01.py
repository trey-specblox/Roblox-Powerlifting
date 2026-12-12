# Builds MeetHallDetail_01: the sports-centre detail for the Local meet HALLS (GAME_DESIGN §46; user 2026-12-12: "remake
# the actual meet room thing according to our room, with the stands warmup area meet racks etc."), matching the Local
# meet ROOM (LocalRoom_01) and the user's sports-centre photo (References/Local Meet Room). One mesh set shared by all
# the halls (LocalMeetVenue places a copy in each); the halls keep their stands, platforms, racks, boards and warm-up room.
#
#   - a band of frosted CLERESTORY windows high on both long walls (the meet hall and the warm-up room)
#   - two big round spiral air DUCTS the length of the building
#   - rows of long LED STRIP LIGHTS over the spectators' floor and the warm-up room
#   - black LOGO PADS with CENTRAL in blue on both long walls by the lobby, and big blue CENTRAL letters on the back
#     wall's gable over the platforms' screens
#
# Coordinates: the hall's own frame (LocalMeetVenue: X across, the doors at -Y, Y = the game's Z), floor z = 0:
# the long walls' inner faces at x = -104 and x = 116, the front wall at y = -96, the lobby wall at y = -70, the back
# wall (platforms' screens) at y = 40, the end wall at y = 80; eaves 30, ridge 46 over x = 6. Objects
# "MeetHallDetail_<Piece>", ONE material each; the game paints them.
#
#   blender -b --gpu-backend opengl --python art/scripts/build_meet_hall_detail_01.py -- <out.blend> <out.glb> <preview.png>

import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402

importlib.reload(H)

for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

B = H.Builder("MeetHallDetail_01")
P = H.Builder("MeetHallDetail_01_PreviewOnly")


def linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def mat(name, rgb, metallic=0.0, roughness=0.6, emission=None, alpha=1.0):
    return H.material(name, tuple(linear(c) for c in rgb), metallic=metallic, roughness=roughness, alpha=alpha,
                      emission=None if emission is None else tuple(linear(c) for c in emission))


WHITE = mat("MH_White", (236, 238, 240), metallic=0.2, roughness=0.5)
GLOWWIN = mat("MH_WindowGlow", (206, 228, 246), emission=(200, 226, 250))
LAMP = mat("MH_Lamp", (255, 250, 236), emission=(255, 248, 230))
DUCT = mat("MH_Duct", (244, 244, 242), metallic=0.3, roughness=0.4)
BLACK = mat("MH_Black", (20, 22, 26), roughness=0.7)
BLUE = mat("MH_Blue", (28, 84, 196))
WALLS = mat("MH_PreviewWalls", (214, 210, 196), roughness=0.9)
FLOOR = mat("MH_PreviewFloor", (232, 196, 150), roughness=0.5)

XL, XR = -104.0, 116.0  # the long walls' inner faces
CX = 6.0  # under the ridge
Y_FRONT, Y_LOBBY, Y_BACK, Y_END = -96.0, -70.0, 40.0, 80.0
EAVE, RIDGE = 30.0, 46.0
HALF = (XR - XL) / 2 + 1.0  # from the ridge to a long wall's outer face


def roof_z(x):
    return RIDGE - abs(x - CX) / HALF * (RIDGE - EAVE)


# ------------------------------------------------------------------------------------------------- preview-only shell
def build_preview(bm):
    H.span(bm, (XL - 1, Y_FRONT - 1, -1), (XR + 1, Y_END + 1, 0))
    for x0, x1 in ((XL - 1, XL), (XR, XR + 1)):
        H.span(bm, (x0, Y_FRONT, 0), (x1, Y_END, EAVE))
    for y0, y1 in ((Y_BACK, Y_BACK + 1), (Y_END, Y_END + 1)):
        H.span(bm, (XL, y0, 0), (XR, y1, EAVE + 10))


P.piece("Preview_Shell", WALLS, build_preview, smooth=False)


# ------------------------------------------------------------------------------------------------- windows
WIN_Z0, WIN_Z1 = 21.0, 27.0


def window_spans():
    spans = []
    y = Y_LOBBY + 4
    while y + 12 <= Y_BACK - 3:
        spans.append((y, y + 12))
        y += 16
    y = Y_BACK + 5
    while y + 12 <= Y_END - 3:
        spans.append((y, y + 12))
        y += 16
    return spans


def build_window_glow(bm):
    for x, s in ((XL, 1), (XR, -1)):
        for a, b in window_spans():
            H.span(bm, (x + s * 0.1, a, WIN_Z0), (x + s * 0.2, b, WIN_Z1))


def build_window_frames(bm):
    for x, s in ((XL, 1), (XR, -1)):
        for a, b in window_spans():
            x0, x1 = x + s * 0.15, x + s * 0.55
            lo, hi = min(x0, x1), max(x0, x1)
            H.span(bm, (lo, a - 0.3, WIN_Z0 - 0.4), (hi, b + 0.3, WIN_Z0))
            H.span(bm, (lo, a - 0.3, WIN_Z1), (hi, b + 0.3, WIN_Z1 + 0.4))
            H.span(bm, (lo, a - 0.3, WIN_Z0), (hi, a, WIN_Z1))
            H.span(bm, (lo, b, WIN_Z0), (hi, b + 0.3, WIN_Z1))
            for k in (1, 2):
                m = a + (b - a) * k / 3
                H.span(bm, (lo, m - 0.15, WIN_Z0), (hi, m + 0.15, WIN_Z1))


B.piece("MeetHallDetail_WindowGlow", GLOWWIN, build_window_glow, smooth=False)
B.piece("MeetHallDetail_WindowFrames", WHITE, build_window_frames, smooth=False)

# ------------------------------------------------------------------------------------------------- ducts
DUCT_XS = (-56.0, 68.0)
DUCT_R = 2.6


def duct_z(x):
    return roof_z(x + (DUCT_R if x > CX else -DUCT_R)) - DUCT_R - 4.5


def build_ducts(bm):
    for x in DUCT_XS:
        z = duct_z(x)
        H.cylinder(bm, (x, (Y_FRONT + Y_END) / 2, z), DUCT_R, Y_END - Y_FRONT - 2, axis="Y", segments=20)
        y = Y_FRONT + 4
        while y < Y_END - 3:
            H.cylinder(bm, (x, y, z), DUCT_R + 0.12, 0.35, axis="Y", segments=20)
            y += 9


def build_duct_hangers(bm):
    for x in DUCT_XS:
        z = duct_z(x)
        y = Y_FRONT + 8
        while y < Y_END - 2:
            H.span(bm, (x - 0.08, y - 0.08, z + DUCT_R), (x + 0.08, y + 0.08, roof_z(x) - 0.3))
            y += 16


B.piece("MeetHallDetail_Ducts", DUCT, build_ducts)
B.piece("MeetHallDetail_DuctHangers", WHITE, build_duct_hangers, smooth=False)

# ------------------------------------------------------------------------------------------------- strip lights
LIGHT_ROWS = (-58.0, -38.0, -18.0, 52.0, 70.0)  # over the spectators' floor and the warm-up room
LIGHT_XS = (-84.0, -56.0, -28.0, 0.0, 28.0, 56.0, 84.0)


def build_lamp_housings(bm):
    for y in LIGHT_ROWS:
        for x in LIGHT_XS:
            z = roof_z(x) - 3.0
            H.span(bm, (x - 4.5, y - 0.8, z - 0.35), (x + 4.5, y + 0.8, z))
            for dx in (-3.5, 3.5):
                H.span(bm, (x + dx - 0.06, y - 0.06, z), (x + dx + 0.06, y + 0.06, roof_z(x + dx) - 0.3))


def build_lamp_glow(bm):
    for y in LIGHT_ROWS:
        for x in LIGHT_XS:
            z = roof_z(x) - 3.0
            H.span(bm, (x - 4.3, y - 0.6, z - 0.4), (x + 4.3, y + 0.6, z - 0.35))


B.piece("MeetHallDetail_LampHousings", WHITE, build_lamp_housings, smooth=False)
B.piece("MeetHallDetail_LampGlow", LAMP, build_lamp_glow, smooth=False)

# ------------------------------------------------------------------------------------------------- logo pads, letters
PAD_Y0, PAD_Y1 = -64.0, -48.0


def build_logo_pads(bm):
    for x, s in ((XL, 1), (XR, -1)):
        lo, hi = sorted((x + s * 0.35, x + s * 0.75))
        H.span(bm, (lo, PAD_Y0, 0.0), (hi, PAD_Y1, 6.5))


def build_letters(bm):
    for x, s in ((XL, 1), (XR, -1)):
        def place(px, up, depth, x=x, s=s):
            return Vector((x + s * (0.75 + depth), (PAD_Y0 + PAD_Y1) / 2 + (px if s > 0 else -px), 3.25 + up))
        B.add_text(bm, "CENTRAL", 2.6, 0.08, place)
    # big CENTRAL on the back wall's gable, over the platforms' screens, facing the hall (-Y)
    B.add_text(bm, "CENTRAL", 8.0, 0.25, H.on_front((CX, 0, 0), Y_BACK - 0.08, 37.0))


B.piece("MeetHallDetail_LogoPads", BLACK, build_logo_pads, smooth=False)
B.piece("MeetHallDetail_Letters", BLUE, build_letters, smooth=False)

# ------------------------------------------------------------------------------------------------- export, previews
objects = [ob for ob in B.coll.objects]
argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
if len(argv) >= 1:
    bpy.ops.wm.save_as_mainfile(filepath=argv[0])
if len(argv) >= 2:
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=argv[1], export_format="GLB", use_selection=True, export_apply=True)
if len(argv) >= 3:
    scene = bpy.context.scene
    camera = bpy.data.objects.new("PreviewCamera", bpy.data.cameras.new("PreviewCamera"))
    scene.collection.objects.link(camera)
    scene.camera = camera
    camera.data.lens = 18
    camera.data.clip_end = 3000
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "MATERIAL"
    scene.display.shading.show_backface_culling = True
    scene.display.shading.show_cavity = True
    scene.world = bpy.data.worlds.new("PreviewWorld")
    scene.world.color = (0.3, 0.32, 0.36)
    scene.display.shading.background_type = "WORLD"
    scene.render.resolution_x, scene.render.resolution_y = 1400, 800
    root, ext = os.path.splitext(argv[2])
    for suffix, eye, target in (("_Hall", (6, -66, 14), (6, 40, 22)), ("_Side", (-90, -64, 18), (80, 20, 20))):
        camera.location = Vector(eye)
        camera.rotation_euler = (Vector(target) - camera.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = root + suffix + ext
        bpy.ops.render.render(write_still=True)
tris = {ob.name: sum(len(p.vertices) - 2 for p in ob.data.polygons) for ob in objects}
lo = [min((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
hi = [max((ob.matrix_world @ Vector(c))[i] for ob in objects for c in ob.bound_box) for i in range(3)]
print("MeetHallDetail_01 triangles:", tris, "total", sum(tris.values()))
print("MeetHallDetail_01 bounds:", [round(v, 3) for v in lo], [round(v, 3) for v in hi])
print("DONE")
