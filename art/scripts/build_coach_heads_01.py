# The coaches' head pieces, PROTOTYPE 01 (coach personality redesign, user 2026-11-30: "Coach personalities", looks
# approved in chat; the Gym Owner after the user's own coach, with permission). [EXPERIMENTAL, waiting for the user]
#
#   Gym Owner:          a red headband with a dark top band and a front logo patch, the tails knotted at the back;
#                       light stubble as a see-through texture on the face (make_owner_stubble.py; a stubble shell read
#                       as a jaw sticking out, user 2026-11-30); bald head, big grin: the game's own head and face
#   Coach Squatavious:  short bleached-blond hair with spikes standing straight up, and a yellow headband
#   Coach Benchamin:    a red trucker cap worn backwards (white mesh panels), short brown hair under it round the
#                       back and sides, and a thick full beard with hair lines
#   Coach Sumo:         neat short salt-and-pepper hair and a trimmed grey beard (two-tone hair read as a bandana)
#
# Every piece is built in HEAD SPACE: the head part's centre at the origin, front toward -Y, up +Z (Blender; Roblox
# axes after export: x = -x, y = z, z = y, as export_cartoon_05.rbx). The game's coaches all wear the same default head
# (a MeshPart 1.196 x 1.203 x 1.198, Studio 2026-11-30, its face in the texture), so one set of pieces fits any coach
# and the game welds each piece to the Head at its offset. The head itself can't be read (Roblox's asset) or ray-cast
# (box collision), so the pieces are fitted to a matching stand-in: a rounded cylinder 0.598 round, 0.6 half-height,
# rounded 0.28 at the top and bottom edges; eyes about +0.01..+0.16 up and the mouth about -0.06..-0.26 at the front
# (the chef's hat fitting, Studio 2026-11-20). Every piece sits at least 0.04 proud of the head (no flicker), hair and
# beards leave the eyes and mouth clear. Smooth shapes meshed from distance fields (as the hands).
#
#   blender -b --python art/scripts/build_coach_heads_01.py
# Writes art/blender/CoachHeads_01.blend ("CoachHeads01": <Coach>_<Piece>, head space; "Preview": stand-in heads) and
# art/previews/CoachHeads01_{Front,Threequarter,Side,Back}.png (the four heads in a row, backface culling on).
import math
import os

import bpy
import numpy as np
from mathutils import Vector

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT_BLEND = os.path.join(ROOT, "art", "blender", "CoachHeads_01.blend")
PREVIEWS = os.path.join(ROOT, "art", "previews")

HL = {"__name__": "hands_lib", "CARTOON_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_hands_04.py")).read(), HL)
mesh_field, round_cone, smin, unfold, triangles = (HL[k] for k in ("mesh_field", "round_cone", "smin", "unfold", "triangles"))
HL["VOXEL"] = 0.006                # (mesh_field reads it from its own globals)

HEAD_R, HEAD_H, HEAD_F = 0.598, 0.6015, 0.28
COLOURS = {   # preview colours (the game colours each part itself)
    "Skin": (0.95, 0.76, 0.60, 1), "Red": (0.86, 0.12, 0.14, 1), "Dark": (0.10, 0.11, 0.16, 1),
    "Blond": (0.99, 0.82, 0.30, 1), "Yellow": (0.98, 0.80, 0.14, 1), "White": (0.93, 0.93, 0.93, 1),
    "Brown": (0.26, 0.16, 0.09, 1), "Grey": (0.62, 0.62, 0.64, 1), "Stubble": (0.80, 0.62, 0.49, 1),
    "GreyBrown": (0.66, 0.63, 0.60, 1), "SaltPepper": (0.40, 0.36, 0.33, 1),
}


def head_sdf(P):
    """The stand-in head: a rounded cylinder (its axis up)."""
    q = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2) - (HEAD_R - HEAD_F)
    w = np.abs(P[:, 2]) - (HEAD_H - HEAD_F)
    outside = np.sqrt(np.maximum(q, 0) ** 2 + np.maximum(w, 0) ** 2)
    return np.minimum(np.maximum(q, w), 0) + outside - HEAD_F


def shell(P, a, b):
    """The layer from a to b outside the head's surface."""
    hd = head_sdf(P)
    return np.maximum(hd - b, a - hd)


def above(P, z):          # region z > z0 (a signed distance)
    return z - P[:, 2]


def below(P, z):
    return P[:, 2] - z


def front_of(P, y):       # region y < y0 (toward the face)
    return P[:, 1] - y


def behind(P, y):
    return y - P[:, 1]


def box(P, lo, hi):
    """An axis box region (signed distance, exact enough for masks)."""
    lo, hi = np.asarray(lo, np.float32), np.asarray(hi, np.float32)
    c, h = (lo + hi) / 2, (hi - lo) / 2
    d = np.abs(P - c) - h
    return np.linalg.norm(np.maximum(d, 0), axis=1) + np.minimum(d.max(axis=1), 0)


def sweep(P, z_front, z_back):
    """Region above a line that runs from z_front at the face to z_back at the back of the head (a hairline)."""
    t = np.clip((P[:, 1] + 0.6) / 1.2, 0, 1)
    return (z_front + (z_back - z_front) * t) - P[:, 2]


def smax(a, b, k):
    """Smooth intersection: rounded edges where a piece is cut (sharp cuts read as torn edges once meshed)."""
    return -smin(-a, -b, k)


EAR_Y = 0.02            # beards and stubble stop at the ears (front of the head only)


def beard_shell(P, b):
    """A beard's layer, b proud across the face, thinning to 0.04 toward the ears (no flat wall where it ends)."""
    hd = head_sdf(P)
    t = np.clip((EAR_Y - P[:, 1]) / 0.30, 0, 1)
    t = t * t * (3 - 2 * t)
    return np.maximum(hd - (0.04 + (b - 0.04) * t), -hd)


def before_ear(P):
    """Region in front of the ear, its back edge curving forward along the jaw toward the chin (a jawline, not a
    square patch, seen from the side)."""
    t = np.clip(-P[:, 2] / 0.60, 0, 1)
    return P[:, 1] - (EAR_Y - 0.30 * t * t)


def mouth_clear(P):
    """The mouth and a little round it, kept clear: an oval at the front (z about -0.06..-0.26)."""
    q = (P - np.array((0.0, -0.60, -0.16), np.float32)) / np.array((0.21, 0.32, 0.115), np.float32)
    return (np.linalg.norm(q, axis=1) - 1.0) * 0.11


def v3(x, y, z):
    return np.array((x, y, z), dtype=np.float32)


def band(P, z0, z1, a, b):
    """A ring round the head between heights z0 and z1, from a to b proud, its edges rounded."""
    return smax(shell(P, a, b), smax(above(P, z0), below(P, z1), 0.02), 0.018)


def jaw_line(P, z_mid, z_side, x_in=0.25, x_out=0.50):
    """Region below a line that is z_mid across the front of the face and climbs to z_side at the sides."""
    t = np.clip((np.abs(P[:, 0]) - x_in) / (x_out - x_in), 0, 1)
    t = t * t * (3 - 2 * t)
    return P[:, 2] - (z_mid + (z_side - z_mid) * t)


def moustache(P, r, droop):
    m = None
    for sx in (-1, 1):
        c = round_cone(P, v3(0.02 * sx, -0.66, -0.065), v3(0.25 * sx, -0.60, -0.065 - droop), r, r * 0.6)
        m = c if m is None else smin(m, c, 0.03)
    return smax(m, shell(P, 0.0, 0.2), 0.01)


# ---------------------------------------------------------------------------------------------------- the pieces
def owner_headband_red(P):
    ring = band(P, 0.22, 0.37, 0.0, 0.055)
    t1 = round_cone(P, v3(0.04, 0.62, 0.30), v3(0.14, 0.70, 0.02), 0.045, 0.03)    # the knot's tails at the back
    t2 = round_cone(P, v3(-0.04, 0.62, 0.30), v3(-0.16, 0.68, 0.06), 0.045, 0.03)
    knot = round_cone(P, v3(-0.05, 0.63, 0.30), v3(0.05, 0.63, 0.30), 0.06, 0.06)
    return smin(ring, np.minimum(np.minimum(t1, t2), knot), 0.03)


def owner_headband_dark(P):
    return band(P, 0.365, 0.45, 0.0, 0.06)


def owner_logo(P):
    """The logo patch on the band's front (the game prints CENTRAL on it)."""
    patch = box(P, (-0.15, -0.80, 0.27), (0.15, -0.50, 0.38)) - 0.03
    return smax(patch, shell(P, 0.03, 0.085), 0.01)


def owner_stubble(P):
    """Light stubble along the jaw and the chin, below the mouth (the mouth and cheeks clear)."""
    region = smax(jaw_line(P, -0.28, -0.02), before_ear(P), 0.06)
    region = smax(region, -mouth_clear(P), 0.02)
    return smax(beard_shell(P, 0.045), region, 0.02)


def strand_grooves(P, freq, amp, wave=1.8):
    """Hair lines: shallow grooves running down the hair (round the head's axis), a little wavy. Added to a piece's
    field they press the surface in between the strands."""
    th = np.arctan2(P[:, 0], -P[:, 1])
    z = P[:, 2]
    # two strand sizes mixed, their depth varying round the head (not even ridges, which read as plastic)
    a = 0.62 * np.sin(th * freq + wave * np.sin(z * 7.0)) + 0.38 * np.sin(th * freq * 1.73 + 3.1 * z + 1.3)
    depth = 0.65 + 0.35 * np.sin(th * 5.0 + z * 4.0)
    return amp * depth * (0.5 + 0.5 * a)


def top_z(x, y):
    """The head's top surface height at (x, y) (the rounded cylinder)."""
    r = math.hypot(x, y)
    if r <= HEAD_R - HEAD_F:
        return HEAD_H
    return (HEAD_H - HEAD_F) + math.sqrt(max(HEAD_F ** 2 - (r - (HEAD_R - HEAD_F)) ** 2, 0.0))


def squat_spikes():
    """(turnaround sheet, 2026-11-30) a big golden crown of thick, flame-like spikes standing up and fanning out a
    little: one tall one in the middle, a ring of 5 and a ring of 8 round it, and 3 over the front."""
    out = [(0.0, -0.02, 0.72, 0.17, 0.0)]
    for k in range(5):
        a = 2 * math.pi * (k + 0.5) / 5
        out.append((0.22 * math.sin(a), -0.22 * math.cos(a), 0.62 + 0.05 * math.sin(k * 1.7), 0.16, 0.18))
    for k in range(8):
        a = 2 * math.pi * (k + 0.25) / 8
        out.append((0.40 * math.sin(a), -0.40 * math.cos(a), 0.50 + 0.06 * math.sin(k * 2.3), 0.14, 0.32))
    for x in (-0.22, 0.0, 0.22):
        out.append((x, -0.48, 0.40 + 0.04 * math.cos(x * 9), 0.13, 0.26))
    return out


def squat_hair(P):
    """(2026-11-30, the turnaround sheet; the user: "make his hair more natural and just have the spikes coming straight
    up") short golden hair hugging the head, the sides and back cut short below the headband, and a full crown of tall
    spikes standing up and fanning out a little."""
    t = np.clip((P[:, 1] + 0.6) / 1.2, 0, 1)
    line = 0.30 + (-0.02 - 0.30) * t                       # under the band at the front; short sides/back below it
    th = np.arctan2(P[:, 0], -P[:, 1])
    base = smax(shell(P, 0.0, 0.05), line - P[:, 2], 0.02)            # short and clean below the band
    spikes = None
    for i, (x, y, h, r, fan) in enumerate(squat_spikes()):
        z0 = top_z(x, y)
        rr = math.hypot(x, y) + 1e-6
        tip = v3(x + fan * h * x / rr * 0.6, y + fan * h * y / rr * 0.6, z0 + h)
        s_ = round_cone(P, v3(x, y, z0 - 0.06), tip, r, 0.02)
        spikes = s_ if spikes is None else smin(spikes, s_, 0.06)
    return smin(base, spikes, 0.06) + strand_grooves(P, 36, 0.010, wave=0.4)


def squat_headband(P):
    return band(P, 0.16, 0.36, 0.0, 0.09)                  # (the sheet: a wide band)


def bench_cap(P, part):
    """A trucker cap worn BACKWARDS: the crown over the head (its red front panel now at the back, the white mesh
    panels at the face), the brim sticking out behind, tipped down a little, a button on top."""
    crown = smax(shell(P, 0.0, 0.08), sweep(P, 0.30, 0.10), 0.03)
    brim = box(P, (-0.36, 0.50, 0.03), (0.36, 0.98, 0.065)) - 0.015
    brim = smax(brim, np.sqrt(P[:, 0] ** 2 + (P[:, 1] - 0.46) ** 2) - 0.52, 0.03)
    button = np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2 + (P[:, 2] - (HEAD_H + 0.08)) ** 2) - 0.06
    if part == "Red":
        red = smax(crown, behind(P, 0.0), 0.02)
        return np.minimum(smin(red, brim, 0.03), button)
    return smax(crown, front_of(P, 0.0), 0.02)


def bench_beard(P):
    """A thick full beard with hair lines: sideburns down the sides, the jaw and a full chin below it, a heavy
    moustache; the cheeks, eyes and mouth clear."""
    region = smax(jaw_line(P, -0.06, 0.24, 0.30, 0.52), before_ear(P), 0.06)
    region = smax(region, -mouth_clear(P), 0.03)
    beard = smax(beard_shell(P, 0.12), region, 0.03)
    chin = round_cone(P, v3(0, -0.38, -0.50), v3(0, -0.44, -0.70), 0.30, 0.15)     # the full beard under the chin
    chin = smax(chin, -mouth_clear(P), 0.03)
    full = smin(smin(beard, chin, 0.08), moustache(P, 0.07, 0.07), 0.03)
    return full + strand_grooves(P, 30, 0.020)


def bench_hair(P):
    """(2026-11-30, the turnaround sheet; the user: "give his whole head hair back to front of beard") brown hair under
    the cap falling to the neck at the back and down the sides to the beard, in loose locks."""
    t = np.clip((P[:, 1] + 0.6) / 1.2, 0, 1)
    cap_line = 0.30 + (0.10 - 0.30) * t
    under_cap = P[:, 2] - (cap_line + 0.04)
    th = np.arctan2(P[:, 0], -P[:, 1])
    u = np.clip((0.30 - P[:, 1]) / 0.52, 0, 1)
    nape = (-0.46 + 0.36 * u * u + 0.025 * np.sin(th * 9.0)) - P[:, 2]           # to the neck, softly wavy
    region = smax(smax(under_cap, nape, 0.04), behind(P, -0.22), 0.05)
    hair = smax(shell(P, 0.0, 0.08), region, 0.02)
    locks = None                                                                   # loose locks over the back
    for k in range(9):
        a = math.radians(-110 + 220 * k / 8)
        x, y = 0.66 * math.sin(a), -0.66 * math.cos(a)
        if y < -0.15:
            continue
        c = round_cone(P, v3(x * 0.95, y * 0.95, 0.12), v3(x * 1.02, y * 1.04, -0.36 + 0.04 * math.sin(k * 2.1)),
                       0.09, 0.07)
        locks = c if locks is None else smin(locks, c, 0.05)
    hair = smin(hair, smax(locks, region, 0.03), 0.04)
    return hair + strand_grooves(P, 44, 0.007)


def sumo_hair(P, part):
    """(2026-11-30, the turnaround sheet) full, neat brown-grey hair swept up and back in chunky locks: volume on top, a
    lifted front, shorter and tidy at the sides and back."""
    hd = head_sdf(P)
    thick = 0.05 + 0.02 * np.clip((P[:, 2] - 0.30) / 0.25, 0, 1)
    cap = smax(np.maximum(hd - thick, -hd), sweep(P, 0.36, -0.12), 0.04)
    locks = None
    for k in range(5):                                   # chunky locks from the front hairline up and back over the top
        x = -0.30 + 0.60 * k / 4
        y0 = -0.48 + 0.05 * abs(x)
        lift = 0.20 + 0.04 * math.sin(k * 1.9)
        mid = v3(x * 1.05, y0 + 0.40, HEAD_H + lift)
        c = smin(round_cone(P, v3(x, y0, 0.44), mid, 0.15, 0.12),
                 round_cone(P, mid, v3(x * 1.1, 0.42, 0.46), 0.12, 0.08), 0.06)
        locks = c if locks is None else smin(locks, c, 0.015)        # (a crease between locks: they read apart)
    front = round_cone(P, v3(-0.14, -0.54, 0.46), v3(0.16, -0.56, 0.64), 0.12, 0.10)   # the lifted front
    hair = smin(smin(cap, locks, 0.05), front, 0.04)
    # hair lines running front to back over the top (swept back), round the head lower down
    along = 0.010 * (0.5 + 0.5 * np.sin(P[:, 0] * 46.0 + 2.0 * np.sin(P[:, 1] * 5.0)))
    w = np.clip((P[:, 2] - 0.30) / 0.20, 0, 1)
    return hair + along * w + strand_grooves(P, 40, 0.006, wave=0.8) * (1 - w)


def sumo_beard(P):
    """(2026-11-30, user: "add more details to his grey beard, make it look more like a real beard as in more hair
    lines") a fuller trimmed beard with hair lines, a ragged lower edge and a small chin tuft, and a moustache."""
    th = np.arctan2(P[:, 0], -P[:, 1])
    region = smax(jaw_line(P, -0.10, 0.10, 0.30, 0.52), before_ear(P), 0.06)
    region = smax(region, -mouth_clear(P), 0.03)
    beard = smax(beard_shell(P, 0.075), region, 0.02)
    tuft = smax(round_cone(P, v3(0, -0.50, -0.48), v3(0, -0.52, -0.66), 0.20, 0.10), -mouth_clear(P), 0.03)
    beard = smin(beard, tuft, 0.06)
    beard = smax(beard, (-0.70 + 0.035 * np.sin(th * 13.0)) - P[:, 2], 0.02)     # a ragged lower edge
    full = smin(beard, moustache(P, 0.05, 0.045), 0.02)
    return full + strand_grooves(P, 42, 0.013)


PIECES = {   # name: (field, colour, triangle budget)
    "Owner_HeadbandRed": (owner_headband_red, "Red", 1200),
    "Owner_HeadbandDark": (owner_headband_dark, "Dark", 800),
    "Owner_HeadbandLogo": (owner_logo, "Dark", 200),
    "Squatavious_Hair": (squat_hair, "Blond", 3200),
    "Squatavious_Headband": (squat_headband, "Yellow", 800),
    "Benchamin_CapRed": (lambda P: bench_cap(P, "Red"), "Red", 1100),
    "Benchamin_CapMesh": (lambda P: bench_cap(P, "Mesh"), "White", 800),
    "Benchamin_Beard": (bench_beard, "Brown", 2600),
    "Benchamin_Hair": (bench_hair, "Brown", 2200),
    "Sumo_Hair": (lambda P: sumo_hair(P, "All"), "SaltPepper", 2200),        # one salt-and-pepper colour
    "Sumo_Beard": (sumo_beard, "GreyBrown", 2400),
}
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")
LABEL = {"Owner": "Gym Owner", "Squatavious": "Coach Squatavious", "Benchamin": "Coach Benchamin", "Sumo": "Coach Sumo"}
LO, HI = (-1.05, -1.1, -0.95), (1.05, 1.15, 1.45)


def material(name):
    m = bpy.data.materials.get("CH_" + name) or bpy.data.materials.new("CH_" + name)
    m.diffuse_color = COLOURS[name]
    return m


def make_piece(name, fn, colour, budget, coll):
    me = mesh_field(name, fn, LO, HI)
    o = bpy.data.objects.new(name, me)
    coll.objects.link(o)
    HL["_apply"](o, "SMOOTH", factor=0.5, iterations=2)
    t = triangles(o)
    if t > budget:
        HL["_apply"](o, "DECIMATE", ratio=budget / t, use_symmetry=False)
    HL["_apply"](o, "SMOOTH", factor=0.3, iterations=1)
    o["folds_smoothed"] = unfold(o)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.materials.clear()
    me.materials.append(material(colour))
    return o


def stand_in_head(name, coll):
    me = mesh_field(name, head_sdf, (-0.7, -0.7, -0.7), (0.7, 0.7, 0.7))
    o = bpy.data.objects.new(name, me)
    coll.objects.link(o)
    for p in me.polygons:
        p.use_smooth = True
    me.materials.append(material("Skin"))
    # face marks (preview only): eyes and the mouth, so their clearance shows
    for x in (-0.18, 0.18):
        bpy.ops.mesh.primitive_uv_sphere_add(radius=0.06, location=(x, -0.585, 0.09), segments=12, ring_count=8)
        e = bpy.context.active_object
        e.name = name + "_Eye"
        e.data.materials.append(material("Dark"))
        e.parent = o
    bpy.ops.mesh.primitive_cylinder_add(radius=0.03, depth=0.26, location=(0, -0.59, -0.16), rotation=(0, math.pi / 2, 0))
    m_ = bpy.context.active_object
    m_.name = name + "_Mouth"
    m_.data.materials.append(material("Dark"))
    m_.parent = o
    return o


def pictures(row):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sh = sc.display.shading
    sh.light, sh.color_type, sh.show_backface_culling, sh.show_cavity = "STUDIO", "MATERIAL", True, True
    if sc.world is None:
        sc.world = bpy.data.worlds.new("W")
    sc.world.color = (0.16, 0.17, 0.2)
    cd = bpy.data.cameras.new("HeadCam")
    cd.type = "ORTHO"
    cam = bpy.data.objects.new("HeadCam", cd)
    sc.collection.objects.link(cam)
    sc.camera = cam
    mid = Vector((1.5 * 2.2, 0, 0.15))
    for view, d in {"Front": (0, -1, 0.05), "Threequarter": (-0.8, -1, 0.25), "Side": (-1, 0, 0.05),
                    "Back": (0.4, 1, 0.2)}.items():
        cd.ortho_scale = 9.6 if view != "Side" else 2.6
        sc.render.resolution_x, sc.render.resolution_y = (2400, 760) if view != "Side" else (1000, 1000)
        target = mid if view != "Side" else Vector((0, 0, 0.15))
        if view == "Side":
            for i, (key, objs) in enumerate(row.items()):          # side: one picture per coach, stacked later
                for k2, o2 in row.items():
                    for o in o2:
                        o.hide_render = k2 != key
                cam.location = Vector((i * 2.2, 0, 0.15)) + Vector(d).normalized() * 30
                cam.rotation_euler = (Vector((i * 2.2, 0, 0.15)) - cam.location).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(PREVIEWS, "CoachHeads01_Side_%s.png" % key)
                bpy.ops.render.render(write_still=True)
            for objs in row.values():
                for o in objs:
                    o.hide_render = False
            continue
        cam.location = target + Vector(d).normalized() * 30
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(PREVIEWS, "CoachHeads01_%s.png" % view)
        bpy.ops.render.render(write_still=True)


if globals().get("HEADS01_AS_LIBRARY") is not True:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    main = bpy.data.collections.new("CoachHeads01")
    bpy.context.scene.collection.children.link(main)
    preview = bpy.data.collections.new("Preview")
    bpy.context.scene.collection.children.link(preview)
    row = {c: [] for c in ORDER}
    report = {}
    for name, (fn, colour, budget) in PIECES.items():
        o = make_piece(name, fn, colour, budget, main)
        report[name] = (triangles(o), o["folds_smoothed"])
        row[name.split("_")[0]].append(o)
        print("[Heads01]", name, report[name], flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)          # the pieces in head space, before the preview row
    for i, c in enumerate(ORDER):
        h = stand_in_head("Head_" + c, preview)
        row[c].append(h)
        for o in row[c]:
            if o.parent is None:
                o.location.x = i * 2.2
    pictures(row)
    print("[Heads01] done", sum(t for t, _f in report.values()), "triangles in all", flush=True)
