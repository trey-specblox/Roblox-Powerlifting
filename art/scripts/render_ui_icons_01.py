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
    # The bottom menu bar's buttons (HudBar, user 2026-11-29: "You need to add photos for the bottom buttons"):
    "icon_hud_meets": dict(keep=("RefLights_",), drop=(), az=-18, el=10, fill=0.92, cut_below=4.5,
                           glow={"LM_Lamp": (1.0, 1.0, 0.96)}),  # LocalMeet_01: the light box only, three white lights
    "icon_hud_stats": dict(keep=("Bar_", "Collar_", "Plate_"), drop=(), az=72, el=14, fill=0.8, lens=50),  # Barbell_01, from the end
    "icon_hud_inventory": dict(keep=("IconPack_",), drop=(), az=-28, el=14, fill=0.9),  # HudBackpack_01 (a CENTRAL backpack)
    "icon_hud_emotes": dict(keep=("BigBuff_ThumbsUpRight",), drop=(), az=-45, el=8, fill=0.88, flip=True,
                            recolour={"CartoonSkin": (0.62, 0.4, 0.27)}),  # CartoonGear_07
    "icon_hud_ranks": dict(keep=("Trophy_",), drop=(), az=0, el=6, fill=0.97),  # (front on: CENTRAL faces out)  # Trophy_01 (the medal's ribbon and disc are
                                                                                 # separate models and didn't join)
    "icon_hud_teleport": dict(keep=("IconPin",), drop=(), az=-20, el=14, fill=0.88, build="pin"),
    "icon_hud_admin": dict(keep=("IconWrench",), drop=(), az=-10, el=30, fill=0.9, build="wrench"),
}
scene = bpy.context.scene
import os

# "item:<ShopConfig id>": the INVENTORY's item pictures (user 2026-11-29: "Work on inventory item renders"), each in its
# own colours from art/ui/items/item_icon_specs.json (art/scripts/item_icon_specs_01.py reads ShopConfig). Belts are the
# approved lever belt (PremiumLeverBelt_01.blend; memory powerlifting-lever-belt) in the item's leather, suede and stitch
# colours, the lever kept gunmetal; the rest are the shop's gear models (ShopGear_01.blend) coloured part by part as
# GearPreview colours them ("<Model>_<Part>").
def _fit_body(*parts):
    return tuple("Fit_" + part for part in parts)


ITEM_VIEWS = {
    "LeverBelt": dict(keep=("LeverBeltPremium_",), drop=(), az=-20, el=4, fill=0.95, res=1024, lens=70, sun=2.5),
    # (ItemGear_01.blend, build_item_gear_01.py: the shop's own sleeve and wrap were too plain close up)
    "KneeSleeve": dict(keep=("ItemKneeSleeve_",), drop=(), az=int(os.environ.get("ITEM_AZ", "-15")),
                       el=int(os.environ.get("ITEM_EL", "24")), fill=0.9, res=768, lens=70, sun=2.0),
    "WristWrap": dict(keep=("ItemWristWrap_",), drop=(), az=int(os.environ.get("ITEM_AZ", "-30")),
                      el=int(os.environ.get("ITEM_EL", "28")), fill=0.9, res=768, lens=70, sun=2.0),
    "MannequinSinglet": dict(keep=("MannequinSinglet_",), drop=("MannequinSinglet_Stand",), az=-20, el=8, fill=0.92,
                             res=768, lens=70, sun=2.0),
    # Suits, the bench shirt and the knee wraps (2026-11-29): the v8 redesign (art/scripts/build_cartoon_gear_08.py,
    # art/blender/CartoonGear_08_Fit.blend: the suits from the approved singlet, the bench shirt and wound knee wraps
    # from the user's photos, References/Equipped Gear) on the game's own "Fit" lifter body ("Fit_<BodyPart>",
    # "Fit_<WornModel>_<Part>__<BodyPart>"; the user turned down the block body: "give them the legs and body of a normal
    # lifter like ingame"). "worn" names the gear model: its parts take the item's colours, the body keeps its skin (a
    # warm tone). "frame_z" (world heights) is the part of the body the picture shows, cut at the picture's edge. The
    # CENTRAL logo: the patches' own UVs on the logo image, in the item's Patch colour ("uv"). The suits are worn over
    # the black tee, as in the game; the stand-in head is left out.
    "PreviewSquatSuit": dict(keep=_fit_body("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
                             "RightLowerArm", "LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
                             "RightLowerLeg", "Tee") + ("Fit_WornSquatSuit_",), drop=(), worn="WornSquatSuit", logo="uv",
                             recolour={"Gear03_Tee_Tee": (0.018, 0.018, 0.02), "Gear03_Tee_TeeWhite": (0.018, 0.018, 0.02)},
                             frame_z=(1.25, 5.4), az=-22, el=8, fill=0.94, res=768, lens=70, sun=2.0),
    "PreviewDeadliftSuit": dict(keep=_fit_body("UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
                                "RightLowerArm", "LeftHand", "RightHand", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
                                "RightLowerLeg", "Tee") + ("Fit_WornDeadliftSuit_",), drop=(), worn="WornDeadliftSuit",
                                logo="uv", recolour={"Gear03_Tee_Tee": (0.018, 0.018, 0.02),
                                                     "Gear03_Tee_TeeWhite": (0.018, 0.018, 0.02)},
                                frame_z=(1.25, 5.4), az=-22, el=8, fill=0.94, res=768, lens=70, sun=2.0),
    # (the shirt from its hem up, from the front where the chest logo is, the arms held out in front as the game holds
    # them while it is worn: user 2026-11-29 "players need to know its a bench shirt and not a regular shirt")
    "PreviewBenchShirt": dict(keep=_fit_body("UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm",
                              "RightLowerArm", "LeftHand", "RightHand") + ("Fit_WornBenchShirt_",),
                              drop=(), worn="WornBenchShirt", logo="uv", frame_z=(2.45, 5.4),
                              anim=("BenchShirt_ArmsForward", 0.0),
                              az=int(os.environ.get("ITEM_AZ", "-15")), el=int(os.environ.get("ITEM_EL", "10")),
                              fill=0.94, res=768, lens=70, sun=2.0),
    # (just the knees)
    "PreviewKneeWrap": dict(keep=_fit_body("LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot",
                            "RightFoot") + ("Fit_WornKneeWrap_",), drop=(), worn="WornKneeWrap",
                            frame_z=(0.5, 1.4), az=-22, el=10, fill=0.94, res=768, lens=70, sun=2.0),
}
item = None
if ICON.startswith("item:"):
    import json
    import os
    root = os.path.dirname(os.path.dirname(os.path.dirname(bpy.data.filepath)))  # (<root>/art/blender/<file>.blend)
    item = json.load(open(os.path.join(root, "art", "ui", "items", "item_icon_specs.json"), encoding="utf-8"))["items"][ICON[5:]]
    spec = dict(ITEM_VIEWS[item["model"]])
else:
    spec = SPECS[ICON]


CANVAS_DIR = r"D:\Powerlifting Roblox Extras\Textures\SuitCanvas"   # art/scripts/make_suit_canvas.py (the game's
CANVAS_STUDS = 1.2                                                     # Suit_RoughCanvas, StarterGymConfig: 1.2 studs a tile)


def canvas_material(name, rgb, rough=0.85):
    """The rare gear's rough canvas as the game draws it (WornGearConfig.RoughVariant): the canvas colour map tinted by
    the part's colour, its normal and roughness maps, box-projected at the game's 1.2 studs a tile."""
    import os as _os
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    if not _os.path.isdir(CANVAS_DIR):
        bsdf.inputs["Base Color"].default_value = (*rgb, 1)
        bsdf.inputs["Roughness"].default_value = rough
        return m
    ref = bpy.data.objects.get("CanvasWorldRef") or bpy.data.objects.new("CanvasWorldRef", None)
    coord = nt.nodes.new("ShaderNodeTexCoord")
    coord.object = ref
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1 / CANVAS_STUDS,) * 3
    nt.links.new(coord.outputs["Object"], mapping.inputs["Vector"])

    def tex(file, colour=True):
        t = nt.nodes.new("ShaderNodeTexImage")
        img = bpy.data.images.load(_os.path.join(CANVAS_DIR, file), check_existing=True)
        if not colour:
            img.colorspace_settings.name = "Non-Color"
        t.image = img
        t.projection = "BOX"
        t.projection_blend = 0.25
        nt.links.new(mapping.outputs["Vector"], t.inputs["Vector"])
        return t
    col, nor, rou = tex("color.png"), tex("normal.png", False), tex("roughness.png", False)
    tint = nt.nodes.new("ShaderNodeMix")
    tint.data_type = "RGBA"
    tint.blend_type = "MULTIPLY"
    tint.inputs["Factor"].default_value = 1.0
    tint.inputs["A"].default_value = (*rgb, 1)
    nt.links.new(col.outputs["Color"], tint.inputs["B"])
    nt.links.new(tint.outputs["Result"], bsdf.inputs["Base Color"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = 1.0
    nt.links.new(nor.outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(rou.outputs["Color"], bsdf.inputs["Roughness"])
    return m


ROUGH_KEYS = ("Body", "Panel", "Shoulder", "Trim")   # WornGearConfig.RoughKeys


def principled(name, colour, metal=0.0, rough=0.5):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*colour, 1)
    bsdf.inputs["Metallic"].default_value = metal
    bsdf.inputs["Roughness"].default_value = rough
    return mat


if spec.get("build") == "pin":
    # A map pin (TELEPORT): a red teardrop with a white centre, on a small dark base disc.
    red = principled("IconPin_Red", (0.8, 0.05, 0.06), rough=0.3)
    white = principled("IconPin_White", (0.95, 0.95, 0.95), rough=0.4)
    dark = principled("IconPin_Base", (0.05, 0.05, 0.06), rough=0.6)
    import bmesh
    bm = bmesh.new()
    rings, segs = 24, 40
    verts = []
    for i in range(rings + 1):
        t = i / rings  # 0 = tip (bottom), 1 = top
        z = t * 2.2
        if t < 0.55:
            r = 0.95 * (t / 0.55) ** 0.8
        else:
            u = (t - 0.55) / 0.45
            r = 0.95 * math.sqrt(max(0.0, 1 - (u * 0.999) ** 2)) * (1 + 0.12 * (1 - u))
        row = [bm.verts.new((r * math.cos(2 * math.pi * k / segs), r * math.sin(2 * math.pi * k / segs), z)) for k in range(segs)]
        verts.append(row)
    for i in range(rings):
        for k in range(segs):
            bm.faces.new((verts[i][k], verts[i][(k + 1) % segs], verts[i + 1][(k + 1) % segs], verts[i + 1][k]))
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("IconPin_Body")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    body = bpy.data.objects.new("IconPin_Body", mesh)
    scene.collection.objects.link(body)
    mesh.materials.append(red)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.38, location=(0, -0.92, 1.6), segments=32, ring_count=16)
    dot = bpy.context.object
    dot.name = "IconPin_Dot"
    dot.scale = (1, 0.45, 1)
    dot.data.materials.append(white)
    bpy.ops.object.shade_smooth()
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.75, depth=0.1, location=(0, 0, -0.03))
    disc = bpy.context.object
    disc.name = "IconPin_Base"
    disc.data.materials.append(dark)

if spec.get("build") == "wrench":
    # A spanner (ADMIN): a steel handle with an open jaw at one end and a ring at the other.
    steel = principled("IconWrench_Steel", (0.75, 0.76, 0.78), metal=1.0, rough=0.28)
    grip = principled("IconWrench_Grip", (0.8, 0.08, 0.08), rough=0.45)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
    handle = bpy.context.object
    handle.name = "IconWrench_Handle"
    handle.scale = (3.0, 0.5, 0.16)
    handle.modifiers.new("Bevel", "BEVEL").width = 0.05
    handle.data.materials.append(steel)
    bpy.ops.mesh.primitive_cube_add(size=1, location=(-0.35, 0, 0))
    sleeve = bpy.context.object
    sleeve.name = "IconWrench_Grip"
    sleeve.scale = (1.5, 0.5, 0.18)
    sleeve.modifiers.new("Bevel", "BEVEL").width = 0.08
    sleeve.data.materials.append(grip)
    bpy.ops.mesh.primitive_torus_add(major_radius=0.48, minor_radius=0.16, location=(-1.85, 0, 0), major_segments=40)
    ring = bpy.context.object
    ring.name = "IconWrench_Ring"
    ring.scale = (1, 1, 0.75)
    ring.data.materials.append(steel)
    # open jaw: a thick C (a torus segment) at the other end
    import bmesh
    bm = bmesh.new()
    segs, sides = 28, 12
    arc0, arc1 = math.radians(40), math.radians(320)
    R, rr = 0.55, 0.2
    rows = []
    for i in range(segs + 1):
        a = arc0 + (arc1 - arc0) * i / segs
        c = (R * math.cos(a), R * math.sin(a), 0)
        row = []
        for k in range(sides):
            b = 2 * math.pi * k / sides
            row.append(bm.verts.new((c[0] + rr * math.cos(b) * math.cos(a), c[1] + rr * math.cos(b) * math.sin(a), 0.75 * rr * math.sin(b))))
        rows.append(row)
    for i in range(segs):
        for k in range(sides):
            bm.faces.new((rows[i][k], rows[i][(k + 1) % sides], rows[i + 1][(k + 1) % sides], rows[i + 1][k]))
    bm.faces.new(rows[0])
    bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new("IconWrench_Jaw")
    bm.to_mesh(mesh)
    bm.free()
    for poly in mesh.polygons:
        poly.use_smooth = True
    jaw = bpy.data.objects.new("IconWrench_Jaw", mesh)
    jaw.location = (1.95, 0, 0)  # (its open side faces out, away from the handle)
    scene.collection.objects.link(jaw)
    mesh.materials.append(steel)
    # (turn the whole spanner about the middle so it lies on a diagonal)
    for obj in (handle, sleeve, ring, jaw):
        obj.rotation_euler[2] += math.radians(35)
    from mathutils import Matrix
    turn = Matrix.Rotation(math.radians(35), 4, "Z")
    for obj in (handle, sleeve, ring, jaw):
        obj.location = turn @ obj.location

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

if spec.get("anim"):
    # the game's own pose (art/animations/<name>.rbxmx, as gear_fit_03.py poses the rigs for the gear checks)
    _G3 = {"__name__": "gear_fit_03"}
    _root = os.path.dirname(os.path.dirname(os.path.dirname(bpy.data.filepath)))
    exec(open(os.path.join(_root, "art", "scripts", "gear_fit_03.py")).read(), _G3)
    _G3["ANIMS"] = os.path.join(_root, "art", "animations")
    _rig = next((o.modifiers["Armature"].object for o in kept if "Armature" in o.modifiers), None)
    if _rig is None:
        raise SystemExit("NO RIG to pose for " + ICON)
    _G3["pose_rig"](_rig, _G3["anim_at"](spec["anim"][0], spec["anim"][1]))
    bpy.context.view_layer.update()

if spec.get("flip"):
    # turn it upside down (the thumbs-up hand is modelled hanging from the arm, thumb down)
    from mathutils import Matrix as _M
    turn = _M.Rotation(math.pi, 4, "Y")
    for obj in kept:
        obj.matrix_world = turn @ obj.matrix_world
    bpy.context.view_layer.update()

if spec.get("cut_below") is not None:
    # drop everything below this height (e.g. the referee lights' pole), so the picture is just the light box
    import bmesh
    for obj in kept:
        if obj.type != "MESH":
            continue
        bm = bmesh.new()
        bm.from_mesh(obj.data)
        mw = obj.matrix_world
        doomed = [v for v in bm.verts if (mw @ v.co).z < spec["cut_below"]]
        if doomed and len(doomed) < len(bm.verts):
            bmesh.ops.delete(bm, geom=doomed, context="VERTS")
            bm.to_mesh(obj.data)
        bm.free()
for mat_name, colour in (spec.get("glow") or {}).items():
    mat = bpy.data.materials.get(mat_name)
    if mat and mat.use_nodes:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*colour, 1)
            bsdf.inputs["Emission Color"].default_value = (*colour, 1)
            bsdf.inputs["Emission Strength"].default_value = 4.0
for mat_name, colour in (spec.get("recolour") or {}).items():
    mat = bpy.data.materials.get(mat_name)
    if mat and mat.use_nodes:
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if bsdf:
            bsdf.inputs["Base Color"].default_value = (*colour, 1)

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

if item is not None:
    def linear(rgb255):
        return tuple(((c / 255 + 0.055) / 1.055) ** 2.4 if c / 255 > 0.04045 else c / 255 / 12.92 for c in rgb255)

    colours = item["colours"]
    made = {}

    def painted(key, rough, metal=0.0):
        if key not in made:
            made[key] = principled("Item_" + key, linear(colours[key]), metal=metal, rough=rough)
        return made[key]

    if item["model"] == "LeverBelt":
        # leather outside, suede inside, the stitching; lever, badge and holes as approved
        belt_map = {"LBP_Leather": ("Outer", 0.38), "LBP_Suede": ("Lining", 0.95), "LBP_Stitch": ("Stitch", 0.75)}
        for obj in kept:
            for slot in obj.material_slots:
                base = slot.material and slot.material.name.split(".")[0]
                if base in belt_map and belt_map[base][0] in colours:
                    key, rough = belt_map[base]
                    slot.material = painted(key, rough)
    elif spec.get("worn"):
        tag = spec["worn"] + "_"

        def logo_uv_material(colour):
            # the patch's own UVs on the logo image (its white row), tinted, clear around the letters
            mat = bpy.data.materials.new("Item_LogoUV")
            mat.use_nodes = True
            nt = mat.node_tree
            for n in list(nt.nodes):
                nt.nodes.remove(n)
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(os.path.join(root, "art", "logos", "CentralGearLogo_03.png"))
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = (*colour, 1)
            bsdf.inputs["Roughness"].default_value = 0.55
            clear = nt.nodes.new("ShaderNodeBsdfTransparent")
            mix = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
            nt.links.new(clear.outputs[0], mix.inputs[1])
            nt.links.new(bsdf.outputs[0], mix.inputs[2])
            nt.links.new(mix.outputs[0], out.inputs["Surface"])
            return mat

        def logo_material(obj, colour):
            # The CENTRAL logo (art/logos/CentralGearLogo_03_White.png, white letters on clear) laid flat on the patch in
            # the item's colour, the rest of the patch see-through, as WornGearFit does it: the suits' chest band
            # (0.46 x 0.12 studs at the top of the patch, facing front), the bench shirt's whole patch (facing back).
            bpy.context.view_layer.update()
            pts = [obj.matrix_world @ v.co for v in obj.data.vertices]
            x0, x1 = min(p.x for p in pts), max(p.x for p in pts)
            z0, z1 = min(p.z for p in pts), max(p.z for p in pts)
            cx = (x0 + x1) / 2
            if spec["logo"] == "chest":
                width, height, left, bottom, flip = 0.46, 0.12, cx - 0.23, z1 - 0.12, False
            else:
                width, height, left, bottom, flip = x1 - x0, z1 - z0, x0, z0, True
            ref = bpy.data.objects.get("IconWorldRef") or bpy.data.objects.new("IconWorldRef", None)
            mat = bpy.data.materials.new("Item_Logo")
            mat.use_nodes = True
            nt = mat.node_tree
            for n in list(nt.nodes):
                nt.nodes.remove(n)
            out = nt.nodes.new("ShaderNodeOutputMaterial")
            coord = nt.nodes.new("ShaderNodeTexCoord")
            coord.object = ref
            sep = nt.nodes.new("ShaderNodeSeparateXYZ")
            nt.links.new(coord.outputs["Object"], sep.inputs[0])
            u = nt.nodes.new("ShaderNodeMath")
            u.operation = "MULTIPLY_ADD"
            u.inputs[1].default_value = (-1 if flip else 1) / width
            u.inputs[2].default_value = ((left + width) / width) if flip else (-left / width)
            nt.links.new(sep.outputs["X"], u.inputs[0])
            v = nt.nodes.new("ShaderNodeMath")
            v.operation = "MULTIPLY_ADD"
            v.inputs[1].default_value = 1 / height
            v.inputs[2].default_value = -bottom / height
            nt.links.new(sep.outputs["Z"], v.inputs[0])
            uv = nt.nodes.new("ShaderNodeCombineXYZ")
            nt.links.new(u.outputs[0], uv.inputs["X"])
            nt.links.new(v.outputs[0], uv.inputs["Y"])
            tex = nt.nodes.new("ShaderNodeTexImage")
            tex.image = bpy.data.images.load(os.path.join(root, "art", "logos", "CentralGearLogo_03_White.png"))
            tex.extension = "CLIP"
            nt.links.new(uv.outputs[0], tex.inputs["Vector"])
            bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = (*colour, 1)
            bsdf.inputs["Roughness"].default_value = 0.55
            clear = nt.nodes.new("ShaderNodeBsdfTransparent")
            mix = nt.nodes.new("ShaderNodeMixShader")
            nt.links.new(tex.outputs["Alpha"], mix.inputs[0])
            nt.links.new(clear.outputs[0], mix.inputs[1])
            nt.links.new(bsdf.outputs[0], mix.inputs[2])
            nt.links.new(mix.outputs[0], out.inputs["Surface"])
            return mat

        for obj in kept:
            name = obj.name.split(".")[0]
            low = next((z for key, z in (spec.get("trim_below") or {}).items() if name.startswith(key)), None)
            if low is not None:
                # (the shorts' hem has a loop at knee height inside the thigh, which showed as a thin floating ring)
                import bmesh
                bm = bmesh.new()
                bm.from_mesh(obj.data)
                bmesh.ops.delete(bm, geom=[v for v in bm.verts if (obj.matrix_world @ v.co).z < low], context="VERTS")
                bm.to_mesh(obj.data)
                bm.free()
            part = name.split(tag, 1)[1].split("_")[0] if tag in name else None
            if part is None:
                # the body: a warm medium skin tone (the CartoonSkin material is white; the game tints it per player)
                for slot in obj.material_slots:
                    if slot.material and slot.material.name.split(".")[0] == "CartoonSkin":
                        slot.material = made.get("_skin") or made.setdefault("_skin", principled(
                            "Item_Skin", linear((198, 140, 104)), rough=0.6))
                continue
            if part not in colours:
                print("ITEM PART WITHOUT COLOUR", name)
                continue
            if part == "Patch" and spec.get("logo") == "uv":
                mat = made.get("_logo_uv") or made.setdefault("_logo_uv", logo_uv_material(linear(colours[part])))
            elif part == "Patch" and spec.get("logo"):
                mat = logo_material(obj, linear(colours[part]))
            elif part in ROUGH_KEYS:
                # (the game's rough canvas on these keys: WornGearConfig.RoughKeys, ShopConfig rough = true)
                mat = made.get("_canvas_" + part) or made.setdefault(
                    "_canvas_" + part, canvas_material("Item_Canvas_" + part, linear(colours[part])))
            else:
                mat = painted(part, 0.55)
            if not obj.material_slots:
                obj.data.materials.append(mat)
            for slot in obj.material_slots:
                slot.material = mat
    else:
        prefix = spec["keep"][0]
        alias = {"Loop": "Body"}
        for obj in kept:
            part = obj.name.split(".")[0][len(prefix):]
            part = part if part in colours else alias.get(part, part)
            if part in colours:
                mat = painted(part, 0.55)
                if not obj.material_slots:
                    obj.data.materials.append(mat)
                for slot in obj.material_slots:
                    slot.material = mat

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
frame_z = spec.get("frame_z")
for obj in kept:
    mesh = obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    for v in mesh.vertices:
        world_point = obj.matrix_world @ v.co
        if frame_z and not (frame_z[0] <= world_point.z <= frame_z[1]):
            continue
        p = to_cam @ world_point
        xs.append(p.x)
        ys.append(p.y)
    obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh_clear()
mid_x, mid_y = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
cam.location = cam.matrix_world @ Vector((mid_x, mid_y, 0))
cam_data.ortho_scale = max(max(xs) - min(xs), max(ys) - min(ys)) / spec["fill"]
if frame_z:
    # Only part of the body: the picture's shape follows that part, padded across and cut flush at the top and bottom.
    span_x, span_y = (max(xs) - min(xs)) / spec["fill"], max(ys) - min(ys)
    cam_data.sensor_fit = "HORIZONTAL"
    cam_data.ortho_scale = span_x
    long_side = spec.get("res", 768)
    if span_x >= span_y:
        spec["res_xy"] = (long_side, max(1, round(long_side * span_y / span_x)))
    else:
        spec["res_xy"] = (max(1, round(long_side * span_x / span_y)), long_side)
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
scene.render.resolution_x, scene.render.resolution_y = spec.get("res_xy") or (spec.get("res", 768), spec.get("res", 768))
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
