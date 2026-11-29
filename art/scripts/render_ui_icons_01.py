"""
render_ui_icons_01.py: renders the battle pass's reward and badge pictures from the game's own Blender models.

User 2026-11-28: the pass's pictures were "low with the photos making it seem unclear" (small ViewportFrames); the
reference (a Fortnite-style pass) uses big, crisp item pictures. So each picture is a clean studio render with a
transparent background, made from the SAME models the game uses (nothing new is modelled here, except the coin stack):

  icon_lever_belt    PremiumLeverBelt_01.blend  LeverBeltPremium_*  the PREMIUM badge (a real 10 mm lever belt: black,
                     red suede, double stitching, holes, steel lever with CENTRAL; build_premium_lever_belt_01.py; see
                     memory powerlifting-lever-belt). (The shop's ShopGear_01 LeverBelt_* was too plain close up.)
  icon_plate         GearCrate_01.blend  GearCrate_PlateRed   the FREE badge (a red 25 kg plate)
  icon_gear_crate    GearCrate_01.blend  GearCrate_* (no platform)
  icon_xmas_crate    the gear crate repainted red/green/gold (placeholder until a Christmas crate is modelled)
  icon_steak         KitchenPan_01.blend BigSteak_*     the COOK SKIP picture
  icon_coins         built here: a small stack of gold coins

Run (one icon per call):
  blender -b <file>.blend --python render_ui_icons_01.py -- <out.png> <icon name>
Output: 768x768 PNG (the belt 1536, so its buckle close-up stays sharp: crop_belt_closeup.py), transparent, Eevee, Standard view (true colours). Not uploaded by this script.
"""
import sys, math, bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
OUT, ICON = args[0], args[1]

SPECS = {
    # (low and nearly head-on, like the user's photos of a worn belt: from above the inside read as "a bowl", 2026-11-29)
    "icon_lever_belt": dict(keep=("LeverBeltPremium_",), drop=(), az=-20, el=4, fill=0.95, res=1536, lens=70, sun=2.5),
    # the same belt all gold (PREMIUM) and all red (PREMIUM + 10 LEVELS)
    "icon_lever_belt_gold": dict(keep=("LeverBeltPremium_",), drop=(), az=-20, el=4, fill=0.95, res=1536, lens=70,
                                 sun=2.5, tint="gold"),
    "icon_lever_belt_red": dict(keep=("LeverBeltPremium_",), drop=(), az=-20, el=4, fill=0.95, res=1536, lens=70,
                                sun=2.5, tint="red"),
    "icon_plate": dict(keep=("GearCrate_PlateRed",), drop=(), az=-20, el=62, fill=0.92),
    "icon_gear_crate": dict(keep=("GearCrate_",), drop=("GearCrate_Platform", "GearCrate_PlateBlue", "GearCrate_PlateRed",
                                                       "GearCrate_Glow"), az=-32, el=22, fill=0.9),
    "icon_xmas_crate": dict(keep=("GearCrate_",), drop=("GearCrate_Platform", "GearCrate_PlateBlue", "GearCrate_PlateRed",
                                                       "GearCrate_Glow"), az=-32, el=22, fill=0.9, xmas=True),
    "icon_steak": dict(keep=("BigSteak_",), drop=(), az=-20, el=38, fill=0.9),
    "icon_coins": dict(keep=("IconCoin",), drop=(), az=-25, el=28, fill=0.86, coins=True),
}
spec = SPECS[ICON]
scene = bpy.context.scene


def principled(name, colour, metal=0.0, rough=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return mat


if spec.get("coins"):
    gold = principled("IconCoin_Gold", (1.0, 0.70, 0.12), metal=1.0, rough=0.28)
    rim = principled("IconCoin_Rim", (0.85, 0.52, 0.06), metal=1.0, rough=0.35)
    placements = [(0, 0, 0, 0), (0.06, -0.03, 0.22, 8), (-0.04, 0.05, 0.44, -6), (0.03, 0.0, 0.66, 14),
                  (1.25, 0.35, 0, 0), (1.22, 0.38, 0.22, -10), (-1.05, 0.5, 0, 20)]
    for index, (x, y, z, turn) in enumerate(placements):
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.62, depth=0.2, location=(x, y, z + 0.1))
        coin = bpy.context.object
        coin.name = "IconCoin_%02d" % index
        coin.rotation_euler[2] = math.radians(turn)
        bev = coin.modifiers.new("Bevel", "BEVEL")
        bev.width = 0.04
        bev.segments = 3
        coin.data.materials.append(gold)
        # a raised inner ring on the top face
        bpy.ops.mesh.primitive_torus_add(major_radius=0.46, minor_radius=0.035, location=(x, y, z + 0.2))
        ring = bpy.context.object
        ring.name = "IconCoin_Ring%02d" % index
        ring.data.materials.append(rim)
    # one coin standing on its edge in front
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.62, depth=0.2, location=(0.55, -1.0, 0.62),
                                        rotation=(math.radians(80), 0, math.radians(-25)))
    stand = bpy.context.object
    stand.name = "IconCoin_Stand"
    stand.modifiers.new("Bevel", "BEVEL").width = 0.04
    stand.data.materials.append(gold)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.46, minor_radius=0.035, location=(0.55, -1.1, 0.64),
                                     rotation=(math.radians(80), 0, math.radians(-25)))
    bpy.context.object.name = "IconCoin_StandRing"
    bpy.context.object.data.materials.append(rim)

# Keep only this icon's objects.
kept = []
for obj in list(bpy.data.objects):
    if obj.type in ("CAMERA", "LIGHT"):
        bpy.data.objects.remove(obj, do_unlink=True)
        continue
    name = obj.name
    keep = obj.type == "MESH" and any(name.startswith(p) for p in spec["keep"]) and not any(name.startswith(p) for p in spec["drop"])
    if keep:
        obj.hide_render = False
        obj.hide_viewport = False
        kept.append(obj)
    else:
        obj.hide_render = True
if not kept:
    raise SystemExit("NO OBJECTS for " + ICON)

if spec.get("tint"):
    # One colour all over, like the reference pass's badges (user 2026-11-29: "make the belt full gold while making it
    # noticeable that it is a belt ... a full red belt"): the leather stays darker and the steel brighter, so the parts
    # still read. material name -> (colour, metallic, roughness)
    PALETTES = {
        "gold": {"LBP_Leather": ((0.26, 0.14, 0.015), 0.3, 0.36), "LBP_Suede": ((0.3, 0.16, 0.015), 0.0, 0.9),
                 "LBP_Stitch": ((0.16, 0.09, 0.01), 0.2, 0.6), "LBP_HoleWall": ((0.22, 0.12, 0.015), 0.0, 0.8),
                 "LBP_Backing": ((0.03, 0.018, 0.003), 0.0, 0.9), "LBP_Metal": ((0.9, 0.58, 0.12), 0.7, 0.28),
                 "LBP_MetalDark": ((0.32, 0.18, 0.02), 0.6, 0.35), "LBP_Bright": ((1.0, 0.86, 0.45), 0.5, 0.2)},
        "red": {"LBP_Leather": ((0.24, 0.01, 0.013), 0.2, 0.36), "LBP_Suede": ((0.22, 0.008, 0.01), 0.0, 0.9),
                "LBP_Stitch": ((0.13, 0.005, 0.008), 0.1, 0.6), "LBP_HoleWall": ((0.18, 0.01, 0.012), 0.0, 0.8),
                "LBP_Backing": ((0.025, 0.002, 0.002), 0.0, 0.9), "LBP_Metal": ((0.8, 0.07, 0.06), 0.6, 0.28),
                "LBP_MetalDark": ((0.2, 0.01, 0.012), 0.5, 0.35), "LBP_Bright": ((1.0, 0.55, 0.5), 0.5, 0.2)},
    }
    palette = PALETTES[spec["tint"]]
    made = {}
    for obj in kept:
        for slot in obj.material_slots:
            if slot.material is None:
                continue
            base_name = slot.material.name.split(".")[0]
            if base_name in palette:
                if base_name not in made:
                    colour, metal, rough = palette[base_name]
                    made[base_name] = principled(base_name + "_" + spec["tint"], colour, metal=metal, rough=rough)
                slot.material = made[base_name]

if spec.get("xmas"):
    red = principled("Xmas_Red", (0.72, 0.03, 0.05), rough=0.45)
    green = principled("Xmas_Green", (0.03, 0.40, 0.10), rough=0.45)
    goldm = principled("Xmas_Gold", (1.0, 0.72, 0.15), metal=1.0, rough=0.3)
    for obj in kept:
        for slot in obj.material_slots:
            if slot.material is None:
                continue
            n = slot.material.name
            if "Navy" in n:
                slot.material = red
            elif "Yellow" in n:
                slot.material = green
            elif "Steel" in n:
                slot.material = goldm

# Bounds of what's kept.
lo = Vector((1e9, 1e9, 1e9))
hi = Vector((-1e9, -1e9, -1e9))
bpy.context.view_layer.update()
for obj in kept:
    for corner in obj.bound_box:
        world = obj.matrix_world @ Vector(corner)
        lo = Vector(map(min, lo, world))
        hi = Vector(map(max, hi, world))
centre = (lo + hi) / 2
radius = (hi - lo).length / 2

# Camera: orthographic, a three-quarter view (Blender: -Y is the front of most of the game's models).
az, el = math.radians(spec["az"]), math.radians(spec["el"])
direction = Vector((math.sin(az) * math.cos(el), -math.cos(az) * math.cos(el), math.sin(el)))
cam_data = bpy.data.cameras.new("IconCamera")
cam_data.type = "ORTHO"
cam_data.ortho_scale = radius * 2 / spec["fill"]
cam = bpy.data.objects.new("IconCamera", cam_data)
scene.collection.objects.link(cam)
cam.location = centre + direction * radius * 6
cam.rotation_euler = (centre - cam.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = cam
cam_data.clip_end = radius * 20
# Fill the frame: measure what's kept in the camera's own plane (first renders 2026-11-28 were small, framed from the
# bounding sphere) and centre the camera on it.
bpy.context.view_layer.update()
to_cam = cam.matrix_world.inverted()
xs, ys = [], []
for obj in kept:
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    for v in mesh.vertices:
        p = to_cam @ (obj.matrix_world @ v.co)
        xs.append(p.x)
        ys.append(p.y)
    obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
mid_x, mid_y = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
cam.location = cam.matrix_world @ Vector((mid_x, mid_y, 0))
cam_data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) / spec["fill"]
if spec.get("lens"):
    # A photo lens instead of the flat orthographic view (the belt, 2026-11-29: ortho read like a technical drawing).
    # Same framing: back the camera off until the ortho width fits the lens's view.
    span = cam_data.ortho_scale
    cam_data.type = "PERSP"
    cam_data.lens = spec["lens"]
    cam_data.sensor_fit = "HORIZONTAL"
    fov = 2 * math.atan(cam_data.sensor_width / (2 * cam_data.lens))
    target = cam.matrix_world @ Vector((0, 0, -radius * 6))
    distance = span / 2 / math.tan(fov / 2) + radius * 0.4
    forward = (target - cam.location).normalized()
    cam.location = target - forward * distance
    cam_data.clip_end = distance + radius * 10

# Lights: a warm key, a cool fill, a strong rim from behind (reads well on dark tiles).
def light(name, kind, energy, colour, offset):
    data = bpy.data.lights.new(name, kind)
    data.energy = energy
    data.color = colour
    if kind == "AREA":
        data.size = radius * 2
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = centre + offset
    obj.rotation_euler = (centre - obj.location).to_track_quat("-Z", "Y").to_euler()

r = radius
# (first renders 2026-11-28 were blown out: red plate faces and steak fat went white; energies cut to about a quarter)
light("Key", "AREA", 220 * r * r, (1.0, 0.96, 0.9), Vector((-r * 3, -r * 3, r * 3)))
light("Fill", "AREA", 70 * r * r, (0.85, 0.9, 1.0), Vector((r * 3.5, -r * 2, r * 1)))
light("Rim", "AREA", 320 * r * r, (1.0, 1.0, 1.0), Vector((r * 0.5, r * 4, r * 2.5)))
if spec.get("sun"):
    # A hard light from the upper left: steel edges catch it and the plates cast small shadows (the belt photos).
    sun = bpy.data.lights.new("Sun", "SUN")
    sun.energy = spec["sun"]
    sun.angle = math.radians(6)
    sun_obj = bpy.data.objects.new("Sun", sun)
    scene.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (Vector((-1.0, -1.6, 1.4))).to_track_quat("Z", "Y").to_euler()

world = scene.world or bpy.data.worlds.new("IconWorld")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
if bg:
    bg.inputs["Color"].default_value = (0.35, 0.35, 0.38, 1)
    bg.inputs["Strength"].default_value = 0.6

engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
scene.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in engines else ("BLENDER_EEVEE" if "BLENDER_EEVEE" in engines else engines[0])
scene.render.film_transparent = True
scene.render.resolution_x = scene.render.resolution_y = spec.get("res", 768)
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
try:
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
except Exception:
    pass
scene.render.filepath = OUT
bpy.ops.render.render(write_still=True)
print("ICON DONE", ICON, OUT, "objects", len(kept), "engine", scene.render.engine)
