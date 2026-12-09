# Builds ComboRack_02: the new competition combo rack and bench (user 2026-12-08, with photos of a competition combo
# rack: "can you change the rack, and the bench ... i just like how well the bar was made, so i wanted a updated Bench
# and rack as well", and of its upright: "this part of the bench can extend taller ... if a player is taller they need a
# taller rack"). What the photos show is written down in References/Combo Rack Study.md. The photos are used ONLY for
# the kind of detail: this is an original CENTRAL design, the real brand is never copied.
#
#   blender -b --python art/scripts/build_combo_rack_02.py          (saves art/blender/ComboRack_02.blend)
#
# Units: 1 Blender unit = 1 stud, Z up. THE RACK'S FRAME IS ComboRack_01's (StationLayout): origin on the floor, X along
# the bar, the open front toward -Y, and the bar rests on the line y = BAR_Y (-0.28), 3.695 high at the squat height the
# hooks are modelled at. So every lift animation, the bench's place and the bar's rest heights keep fitting.
# The uprights now stand ON the bar's line (their forks hold the bar from below, in line with the post, as on the
# photos), 0.28 in front of the origin; the origin is marked by the two thin lever rods behind them (Rod_Left / Rod_Right,
# the game's "centre posts").
#
# Parts (the game finds them by name):
#   Base_Frame               black welded U of box rails (cross rail at the head end with its bolted plate, side rails
#                            running to the feet end), two heavy feet splayed outward toward the feet end
#   Upright_Left / _Right    black lower box + silver outer post with height holes (the only solid parts)
#   HookPost_Left / _Right   THE SLIDING PART: silver inner post, fork with a tall rear plate and black roller, modelled
#                            at the squat height; the game moves it up and down so the bar sits at the lifter's upper
#                            chest and the plate's tip at about the lifter's own height (see RACK HEIGHT RULE below)
#   Rod_Left / _Right        the silver lift rods ROD_Y behind the uprights (the game finds the rack's centre from them)
#   Levers                   rod feet, diagonal links, hook arms and the boxes' handles
#   Hardware                 pop pins, the base plate's bolts
#   BENCH PARTS, hidden for squat and deadlift:
#   SafetyPost_Left / _Right, SafetyArm_Left / _Right    short black posts and the long silver safety arms
#   Bench_Pad                long black pad, rounded at the foot end, CENTRAL moulded in the vinyl, a stitched edge
#   Bench_Frame              centre post on a curved cross beam with round feet, two ribbed spotter blocks, one front leg
#
# PERFORMANCE: about 3,000 triangles for the whole station (ComboRack_01: 8,776), and it is copied on every rack in the
# gym, so the holes, the label, the pad's stitching and lettering and the blocks' ribs are TEXTURE detail: one 512 x 1024
# set shared by every part (ComboRack_02_Color / _Normal / _Roughness / _Metalness.png).
import math
import os
import sys

import bpy

if bpy.app.background:
    bpy.ops.wm.read_factory_settings(use_empty=True)

import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib  # noqa: E402
import prop_helpers as H  # noqa: E402
import plates_02 as P  # noqa: E402  (text as triangles, raster, blur: the baking helpers)

importlib.reload(H)

ROOT = os.path.dirname(os.path.dirname(HERE))
BLEND = os.path.join(ROOT, "art", "blender", "ComboRack_02.blend")
TEX_DIR = os.path.join(ROOT, "art", "blender", "textures")
COLL = "ComboRack_02"

# ---------------------------------------------------------------- sizes (the game's numbers first)
UX = 2.85                       # upright centre lines
BAR_Y = -0.28                   # the racked bar's line (StationLayout.barRest z)
BAR_REST_Z = 3.695              # the bar's centre at the modelled (squat) height, bar radius 0.10
BAR_R = 0.10
PAD_W, PAD_Y0, PAD_Y1, PAD_TOP, PAD_THICK = 1.24, -3.40, 0.60, 1.20, 0.30    # exactly ComboRack_01's pad
BASE_H, RAIL_W = 0.30, 0.44     # the base's box rails: height, width
# RACK HEIGHT RULE (user 2026-12-08, with photos of six lifters of every size in a combo rack: "it looks too short and
# wide ... the rack is always around their height", then: "the tip of the rack can just be the lifters height, and the
# barbell alined with their upper chest but lower than neck"). The lift animations already rack the bar at each
# lifter's upper chest (station_animations BAR_REST_SQUAT_Y / BAR_REST_BENCH_Y), so the fork's tall rear plate rises
# PLATE_RISE above the bar: the tip then stands at about the top of the lifter's head (muscle body: head top minus
# racked bar = 1.50 at 53 kg, 1.66 at 59 kg, 1.85 at 120 kg).
# The bar's rest heights the sliding post must reach: bench 2.68 (53 kg) .. squat 4.65 (120 kg).
PLATE_RISE = 1.65
LOW_REST, HIGH_REST = 2.68, 4.65
# THE STAND IS LONG AND PLAIN, THE HOLES ARE ONLY ON THE SLIDING TOP, THE BLACK TOP IS SHORT (user 2026-12-08, marking
# the photos against the model: "the black part is way longer than the reference photo ... the base of the stand which
# is the part that does not have holes but the part with holes is inside that part, that part should be longer"):
#   - the black lower box is short (it ends under the pad, as on the photos), so more of the plain post shows;
#   - the fixed outer post has NO holes and goes as high as the lowest bench height allows;
#   - the sliding part is in two: a plain sleeve in the stand's own darker metal, a little slimmer than the outer
#     post (MID_T), and only its top HOLE_ROWS rows under the fork are the lighter post with the holes. Raised for a
#     squat the sleeve comes out of the outer post and reads as more of the stand;
#   - the fork's tall plate is lined in black only along its top LINER_LEN.
BOX_T, BOX_TOP = 0.40, 0.85     # the uprights' black lower box
OUT_T, OUT_TOP = 0.28, 2.32     # the fixed outer post (its top must stay under the fork at the lowest bench height)
MID_T, IN_T = 0.24, 0.20        # the sliding part: its plain sleeve, and the lighter post with the holes
HOLE_ROWS, LINER_LEN = 4, 0.85
TILE = 0.175                    # one height hole every 0.175 (as ComboRack_01's holes)
ROLLER_R = 0.09
FORK_BASE = BAR_REST_Z - BAR_R - 2 * ROLLER_R - 0.01        # 3.405: under the roller
IN_LEN = 2.35                   # inner post: still 0.3 inside the outer post at the highest rest, above the floor at the lowest
SAFETY_Y = -1.60                # the safety arm's own post, half way along the arm
ROD_Y = 0.57                    # the lift rods stand this far behind the rack's centre line (RackConfigurator.centreOffset)
PAD_RH, PAD_RF = 0.12, 0.50     # the pad's corner radii: head end, foot end

# ---------------------------------------------------------------- the texture set (pixels, v up)
TW, TH = 512, 1024
PAD_S = 180.0                   # pad top: 223 x 720 at (0, 0)
LABEL_X, LABEL_S = 240, 280.0   # the lower box's front face: 123 x 364 at (240, 0)
HOLE_S = 400.0
OUT_TILE = (380, 0)             # 120 x 70
IN_TILE = (380, 80)             # 88 x 70
RIB_X, RIB_Y, RIB_S = 380, 160, 160.0      # spotter block top: 96 x 128
PATCH = {"paint": (392, 312), "silver": (420, 312), "rubber": (448, 312), "vinyl": (476, 312),
         "hardware": (392, 342), "roller": (420, 342), "blue": (448, 342), "steel": (476, 342)}
# (paint 58 / 60 / 66, a satin charcoal: at 27 / 28 / 31 the base could not be made out on the gym's black rubber
#  platform; seen in the Studio play test 2026-12-08, the user: go ahead with "a lighter charcoal frame")
COLOURS = {"paint": ((58, 60, 66), 0.46, 0.0), "silver": ((186, 188, 192), 0.36, 0.75),
           "rubber": ((14, 14, 14), 0.9, 0.0), "vinyl": ((15, 15, 16), 0.58, 0.0),
           "hardware": ((64, 66, 70), 0.42, 0.8), "roller": ((12, 12, 13), 0.7, 0.0), "blue": ((28, 92, 196), 0.3, 0.1),
           # TWO METALS (user 2026-12-08: "the rack ... it's just a darker metal than the part that goes up n down"): the
           # fixed posts, their hook arms and the safety arms are the darker brushed "steel"; the sliding post with its
           # fork, the rods and the floor plate are the lighter "silver"
           "steel": ((112, 115, 121), 0.44, 0.85)}
WHITE = (232, 232, 232)


def uv(px, py):
    return (px / TW, py / TH)


def flat(name):
    return uv(*PATCH[name])


def bake(font):
    col = np.zeros((TH, TW, 3))
    col[:] = np.array(COLOURS["paint"][0]) / 255
    rough = np.full((TH, TW), COLOURS["paint"][1])
    metal = np.zeros((TH, TW))
    normal = np.zeros((TH, TW, 3))
    normal[:] = (0.5, 0.5, 1.0)

    def slopes(hgt, s):
        """A region's own normal map (its edges never read the neighbouring region: no seams between hole tiles)."""
        dh_dv, dh_du = np.gradient(hgt)
        n = np.stack([-dh_du * s, -dh_dv * s, np.ones_like(hgt)], axis=-1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        n[0, :], n[-1, :], n[:, 0], n[:, -1] = (0, 0, 1), (0, 0, 1), (0, 0, 1), (0, 0, 1)
        return n * 0.5 + 0.5

    def fill(x0, y0, w, h, name):
        rgb, r, m = COLOURS[name]
        col[y0:y0 + h, x0:x0 + w] = np.array(rgb) / 255
        rough[y0:y0 + h, x0:x0 + w] = r
        metal[y0:y0 + h, x0:x0 + w] = m
    for name, (px, py) in PATCH.items():
        fill(px - 12, py - 12, 24, 24, name)

    def grid(x0, y0, w, h, s, ss=3):
        """Supersampled stud coordinates of a region (u right, v up), and a function writing it back."""
        step = 1 / (s * ss)
        U, V = np.meshgrid((np.arange(w * ss) + 0.5) * step, (np.arange(h * ss) + 0.5) * step)

        def down(a):
            return a.reshape(h, ss, w, ss, *a.shape[2:]).mean(axis=(1, 3))

        def put(c, r, m, hgt):
            sl = (slice(y0, y0 + h), slice(x0, x0 + w))
            col[sl], rough[sl], metal[sl], normal[sl] = down(c), down(r), down(m), slopes(down(hgt), s)
        return U, V, step, put

    def layer(shape, name):
        rgb, r, m = COLOURS[name]
        c = np.empty(shape + (3,))
        c[:] = np.array(rgb) / 255
        return c, np.full(shape, r), np.full(shape, m)

    def paint(c, mask, rgb):
        mf = mask.astype(np.float64)
        c[:] = c * (1 - mf[..., None]) + np.array(rgb)[None, None, :] / 255 * mf[..., None]

    # --- the pad's top: vinyl grain, a stitched edge, CENTRAL moulded near the foot end
    w, h = math.ceil(PAD_W * PAD_S), math.ceil((PAD_Y1 - PAD_Y0) * PAD_S)
    U, V, step, put = grid(0, 0, w, h, PAD_S)
    c, r, m = layer(U.shape, "vinyl")
    rng = np.random.default_rng(7)
    grain = P.blur(rng.random(U.shape), 2) - 0.5
    x, y = U - PAD_W / 2, V + PAD_Y0                         # pad coordinates: x across, y along (foot end = PAD_Y0)
    # distance in from the pad's outline (a rounded rectangle: small corners at the head end, big ones at the foot end)
    cym, half = (PAD_Y0 + PAD_Y1) / 2, (PAD_Y1 - PAD_Y0) / 2
    rad = np.where(y > cym, PAD_RH, PAD_RF)
    qx, qy = np.abs(x) - PAD_W / 2 + rad, np.abs(y - cym) - half + rad
    inside = -(np.minimum(np.maximum(qx, qy), 0.0) + np.hypot(np.maximum(qx, 0.0), np.maximum(qy, 0.0)) - rad)
    dx, dy = PAD_W / 2 - np.abs(x), np.minimum(y - PAD_Y0, PAD_Y1 - y)
    along = np.where(dx < dy, y, x)
    stitch = (np.abs(inside - 0.07) < 0.008) & ((along / 0.045) % 1.0 < 0.62)
    paint(c, stitch, (58, 58, 60))
    letters = np.zeros(U.shape, dtype=bool)
    word = P.straight(font, H.BRAND, 0.0, PAD_Y0 + 0.80, 0.17)
    span = float(word[..., 0].max() - word[..., 0].min())
    if span > PAD_W - 0.44:                                  # kept well inside the stitched edge
        word = P.straight(font, H.BRAND, 0.0, PAD_Y0 + 0.80, 0.17 * (PAD_W - 0.44) / span)
    P.raster(letters, word - [-PAD_W / 2, PAD_Y0], 0.0, 0.0, step)
    lf = P.blur(letters.astype(np.float64), 2)
    c[:] = c + 0.085 * lf[..., None]                         # the moulded word, a shade lighter than the vinyl
    hgt = grain * 0.0012 - stitch * 0.002 + lf * 0.0035 - np.clip((0.07 - inside) / 0.07, 0, 1) ** 2 * 0.004
    put(c, r - 0.1 * lf, m, hgt)

    # --- the lower box's faces: a grey nameplate with CENTRAL standing on it in dark letters
    w, h = math.ceil(BOX_T * LABEL_S), math.ceil((BOX_TOP - BASE_H) * LABEL_S)
    U, V, step, put = grid(LABEL_X, 0, w, h, LABEL_S)
    c, r, m = layer(U.shape, "paint")
    x, z = U - BOX_T / 2, V - (BOX_TOP - BASE_H) / 2
    plate_d = np.maximum(np.abs(x) - 0.085, np.abs(z) - 0.215)
    on_plate = plate_d < 0
    paint(c, on_plate, (150, 152, 157))
    r[on_plate], m[on_plate] = 0.42, 0.7
    letters = np.zeros(U.shape, dtype=bool)
    t = P.straight(font, H.BRAND, 0.0, 0.0, 0.085)
    span = float(t[..., 0].max() - t[..., 0].min())
    if span > 0.36:
        t = P.straight(font, H.BRAND, 0.0, 0.0, 0.085 * 0.36 / span)
    stand = np.stack([-t[..., 1], t[..., 0]], axis=-1)      # turned a quarter: reading from the bottom up
    P.raster(letters, stand - [-BOX_T / 2, -(BOX_TOP - BASE_H) / 2], 0.0, 0.0, step)
    paint(c, letters, (16, 16, 18))
    r[letters], m[letters] = 0.6, 0.0
    put(c, r, m, -np.clip(-plate_d / 0.006, 0, 1) * -0.002)

    # --- one height hole of the outer post (a black scale strip with a white mark beside it) and of the inner post
    for (x0, y0), width, hole_x, hole_r, strip in ((OUT_TILE, OUT_T, 0.105, 0.040, True), (IN_TILE, IN_T, IN_T / 2, 0.034, False)):
        metal_name = "steel" if strip else "silver"           # (the outer post is the darker metal)
        w, h = math.ceil(width * HOLE_S), math.ceil(TILE * HOLE_S)
        U, V, step, put = grid(x0, y0, w, h, HOLE_S)
        c, r, m = layer(U.shape, metal_name)
        d = np.hypot(U - hole_x, V - TILE / 2)
        hole = np.clip((hole_r - d) / 0.004, 0, 1)
        c[:] = c * (1 - hole[..., None]) + 0.02 * hole[..., None]
        r[:] = r * (1 - hole) + 0.8 * hole
        m[:] = m * (1 - hole)
        hgt = -hole * 0.012
        if strip:
            s_in = (U > 0.185) & (U < 0.238)                 # (the face itself ends 0.025 in from each side)
            paint(c, s_in, (16, 16, 18))
            r[s_in], m[s_in] = 0.5, 0.0
            paint(c, s_in & (np.abs(V - TILE / 2) < 0.006) & (U > 0.195), WHITE)
        put(c, r, m, hgt)

    # --- the spotter blocks' ribbed rubber top
    U, V, step, put = grid(RIB_X, RIB_Y, 96, 128, RIB_S)
    c, r, m = layer(U.shape, "rubber")
    rib = 0.5 - 0.5 * np.cos(2 * math.pi * V / 0.05)
    edge = np.minimum.reduce([U, 0.6 - U, V, 0.8 - V])
    rib *= np.clip((edge - 0.035) / 0.01, 0, 1)
    c[:] = c * (0.8 + 0.5 * rib[..., None])
    put(c, r, m, rib * 0.006)

    os.makedirs(TEX_DIR, exist_ok=True)
    images = {}
    for key, rgb, non_color in (("Color", col, False), ("Normal", normal, True),
                                ("Roughness", np.repeat(rough[..., None], 3, -1), True),
                                ("Metalness", np.repeat(metal[..., None], 3, -1), True)):
        path = os.path.join(TEX_DIR, f"ComboRack_02_{key}.png")
        nm = os.path.basename(path)
        img = bpy.data.images.get(nm) or bpy.data.images.new(nm, TW, TH)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((TH, TW, 1))], axis=-1).astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        images[key] = img
    return images


def textured_material(name, images, fallback):
    mat = H.material(name, fallback, 0.0, 0.5)
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(img, y):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        node.location = (-600, y)
        return node
    nt.links.new(tex(images["Color"], 300).outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex(images["Metalness"], 0).outputs["Color"], bsdf.inputs["Metallic"])
    nt.links.new(tex(images["Roughness"], -300).outputs["Color"], bsdf.inputs["Roughness"])
    nmap = nt.nodes.new("ShaderNodeNormalMap")
    nmap.location = (-250, -600)
    nt.links.new(tex(images["Normal"], -600).outputs["Color"], nmap.inputs["Color"])
    nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------- shapes (every face gets its texture place as it is made)
class Mesh:
    """One part being built: closed shells, each turned outward on its own, with UVs set per face."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uvl = self.bm.loops.layers.uv.new("UVMap")

    def shell(self, faces):
        """faces: [(verts, uv or function(vertex position) -> uv)] of ONE closed shell."""
        made = []
        for verts, place in faces:
            f = self.bm.faces.new(verts)
            for loop in f.loops:
                loop[self.uvl].uv = place(loop.vert.co) if callable(place) else place
            made.append(f)
        bmesh.ops.recalc_face_normals(self.bm, faces=made)
        return made

    def v(self, p):
        return self.bm.verts.new(p)

    def box(self, lo, hi, place, chamfer=0.02, matrix=None, faces=None):
        """Box with every edge chamfered. `faces`: {"x-", "x+", "y-", "y+", "z-", "z+": uv or function} overrides."""
        lo, hi = Vector([min(a, b) for a, b in zip(lo, hi)]), Vector([max(a, b) for a, b in zip(lo, hi)])
        c = min(chamfer, 0.45 * min(hi - lo))
        faces = faces or {}
        m = matrix or Matrix.Identity(4)
        vs = {}
        for sx in (0, 1):
            for sy in (0, 1):
                for sz in (0, 1):
                    corner = Vector((hi.x if sx else lo.x, hi.y if sy else lo.y, hi.z if sz else lo.z))
                    inset = Vector((-c if sx else c, -c if sy else c, -c if sz else c))
                    for axis in range(3):
                        p = corner.copy()
                        for other in range(3):
                            if other != axis:
                                p[other] += inset[other]
                        vs[(sx, sy, sz, axis)] = self.v(m @ p)
        out = []
        names = ("x", "y", "z")
        for axis in range(3):
            a, b = [o for o in range(3) if o != axis]
            for s in (0, 1):
                quad = []
                for sa, sb in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    key = [0, 0, 0]
                    key[axis], key[a], key[b] = s, sa, sb
                    quad.append(vs[(*key, axis)])
                out.append((quad, faces.get(names[axis] + ("+" if s else "-"), place)))
        for axis in range(3):                      # the twelve chamfer strips: edges running along `axis`
            a, b = [o for o in range(3) if o != axis]
            for sa in (0, 1):
                for sb in (0, 1):
                    k0, k1 = [0, 0, 0], [0, 0, 0]
                    k0[a], k0[b], k0[axis] = sa, sb, 0
                    k1[a], k1[b], k1[axis] = sa, sb, 1
                    out.append(([vs[(*k0, a)], vs[(*k1, a)], vs[(*k1, b)], vs[(*k0, b)]], place))
        for sx in (0, 1):                          # the eight corner triangles
            for sy in (0, 1):
                for sz in (0, 1):
                    out.append(([vs[(sx, sy, sz, 0)], vs[(sx, sy, sz, 1)], vs[(sx, sy, sz, 2)]], place))
        return self.shell(out)

    def post(self, cx, cy, size, z0, z1, place, tile=None, tile_place=None, chamfer=0.025):
        """Square tube with chamfered corners. With `tile`, its front (-Y) face is cut into hole tiles counted DOWN from
        z1 (tile_place(u across 0..size, v up 0..tile) -> uv); what is left at the bottom is plain."""
        h, c = size / 2, chamfer
        outline = [(-h + c, -h), (h - c, -h), (h, -h + c), (h, h - c), (h - c, h), (-h + c, h), (-h, h - c), (-h, -h + c)]
        zs = [z1]
        if tile:
            while zs[-1] - tile > z0 + 1e-6:
                zs.append(zs[-1] - tile)
        zs.append(z0)
        zs = sorted(set(round(z, 6) for z in zs))
        rings = [[self.v((cx + x, cy + y, z)) for x, y in outline] for z in zs]
        out = [(list(reversed(rings[0])), place), (rings[-1], place)]
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            whole = tile and abs((zs[i + 1] - zs[i]) - tile) < 1e-6
            for j in range(8):
                k = (j + 1) % 8
                quad = [a[j], a[k], b[k], b[j]]
                if j == 0 and whole:
                    zb = zs[i]
                    out.append((quad, lambda co, zb=zb: tile_place(co.x - (cx - h), co.z - zb)))
                else:
                    out.append((quad, place))
        return self.shell(out)

    def tube(self, path, radius, seg, place, caps=True):
        """Round tube along a polyline (rings square to the path's direction at each point)."""
        pts = [Vector(p) for p in path]
        rings = []
        ref = None
        for i, p in enumerate(pts):
            t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            if ref is None:
                ref = Vector((1, 0, 0)) if abs(t.x) < 0.9 else Vector((0, 1, 0))
            u = (ref - t * ref.dot(t)).normalized()
            w = t.cross(u)
            ref = u
            rings.append([self.v(p + radius * (math.cos(2 * math.pi * j / seg) * u + math.sin(2 * math.pi * j / seg) * w))
                          for j in range(seg)])
        out = []
        for a, b in zip(rings, rings[1:]):
            for j in range(seg):
                k = (j + 1) % seg
                out.append(([a[j], a[k], b[k], b[j]], place))
        if caps:
            out.append((list(reversed(rings[0])), place))
            out.append((rings[-1], place))
        return self.shell(out)

    def ball(self, centre, radius, place, seg=8, rings=4):
        centre = Vector(centre)
        top, bot = self.v(centre + Vector((0, 0, radius))), self.v(centre - Vector((0, 0, radius)))
        rows = [[self.v(centre + radius * Vector((math.sin(math.pi * i / rings) * math.cos(2 * math.pi * j / seg),
                                                  math.sin(math.pi * i / rings) * math.sin(2 * math.pi * j / seg),
                                                  math.cos(math.pi * i / rings)))) for j in range(seg)]
                for i in range(1, rings)]
        out = []
        for j in range(seg):
            k = (j + 1) % seg
            out.append(([top, rows[0][j], rows[0][k]], place))
            out.append(([bot, rows[-1][k], rows[-1][j]], place))
            for a, b in zip(rows, rows[1:]):
                out.append(([a[j], b[j], b[k], a[k]], place))
        return self.shell(out)

    def prism(self, outline, along, a0, a1, place, matrix=None):
        """A closed 2-D outline pushed along an axis. outline in (p, q); along "X": (a, p, q), "Y": (p, a, q),
        "Z": (p, q, a). The two end faces are cut into triangles."""
        m = matrix or Matrix.Identity(4)

        def vert(a, p, q):
            co = {"X": (a, p, q), "Y": (p, a, q), "Z": (p, q, a)}[along]
            return self.v(m @ Vector(co))
        start = [vert(a0, p, q) for p, q in outline]
        end = [vert(a1, p, q) for p, q in outline]
        n = len(outline)
        out = [([start[i], start[(i + 1) % n], end[(i + 1) % n], end[i]], place) for i in range(n)]
        made = []
        for verts, pl in out + [(start, place), (list(reversed(end)), place)]:
            f = self.bm.faces.new(verts)
            for loop in f.loops:
                loop[self.uvl].uv = pl(loop.vert.co) if callable(pl) else pl
            made.append(f)
        tri = bmesh.ops.triangulate(self.bm, faces=made[-2:], quad_method="BEAUTY", ngon_method="EAR_CLIP")
        made = made[:-2] + tri["faces"]
        bmesh.ops.recalc_face_normals(self.bm, faces=made)
        return made


B = H.Builder(COLL)
IMAGES = bake(B.font)
MAT = textured_material("ComboRack_02_Atlas", IMAGES, (0.2, 0.2, 0.21))
parts = []


def done(name, mesh):
    obj = B.finish(name, mesh.bm, MAT)
    wn = obj.modifiers.new("WeightedNormal", "WEIGHTED_NORMAL")
    wn.mode = "FACE_AREA"
    wn.keep_sharp = True
    parts.append(obj)
    return obj


SIDES = (("Left", -1), ("Right", 1))
PAINT, SILVER, RUBBER, VINYL, HARD, ROLL, BLUE, STEEL = (flat(n) for n in ("paint", "silver", "rubber", "vinyl", "hardware", "roller", "blue", "steel"))

# ---------------------------------------------------------------- base
# After the user's eight photos (References/Visual Style/Images/Rack_Combo_Ref_1..8.png; user 2026-12-08 on the first
# rack in the game: "the bottom looks pretty poorly made ... make basically a exact replica of the reference photos").
# A U of box rails lying on the floor: the cross rail at the head end (behind the uprights) with a grey bolted cover
# plate on its outer face and a silver plate on the floor beyond it; a side rail under each upright running on toward
# the feet end, past the safety arm's post; and from each upright's foot a heavier box foot splayed outward and toward
# the feet end, joined to the upright by a curved gusset.
REAR_Y1, SIDE_Y0 = 1.62, -3.00
FOOT_ANGLE, FOOT_LEN, FOOT_W = math.radians(50), 2.50, 0.50
m = Mesh()
for sx in (-1, 1):
    m.box((sx * UX - RAIL_W / 2, SIDE_Y0, 0.0), (sx * UX + RAIL_W / 2, REAR_Y1, BASE_H), PAINT, 0.03)
    rot = Matrix.Translation((sx * UX, BAR_Y, 0.0)) @ Matrix.Rotation(sx * FOOT_ANGLE, 4, "Z")
    m.box((-FOOT_W / 2, -FOOT_LEN, 0.0), (FOOT_W / 2, 0.10, BASE_H - 0.02), PAINT, 0.035, matrix=rot)
    # the gusset: a curved fillet plate from the upright's box down onto the foot
    curve = [(-0.72, BASE_H - 0.03), (-0.48, BASE_H + 0.04), (-0.33, BASE_H + 0.15), (-0.24, BASE_H + 0.29),
             (-0.20, BASE_H + 0.45), (-0.12, BASE_H + 0.45), (-0.12, BASE_H - 0.03)]
    m.prism(curve, "X", -0.06, 0.06, PAINT, matrix=rot)
m.box((-UX + RAIL_W / 2 - 0.02, REAR_Y1 - RAIL_W, 0.0), (UX - RAIL_W / 2 + 0.02, REAR_Y1 - 0.02, BASE_H - 0.015), PAINT, 0.03)
m.box((-1.95, REAR_Y1 - 0.05, 0.035), (1.95, REAR_Y1 + 0.012, BASE_H - 0.05), HARD, 0.008)       # the bolted cover plate
m.box((-1.95, REAR_Y1 - 0.10, 0.0), (1.95, REAR_Y1 + 0.42, 0.035), SILVER, 0.008)                # the floor plate
done("Base_Frame", m)

# ---------------------------------------------------------------- uprights (solid), hook posts (sliding), rods, levers
def out_tile(u, v):
    return uv(OUT_TILE[0] + u * HOLE_S, OUT_TILE[1] + v * HOLE_S)


def in_tile(u, v):
    return uv(IN_TILE[0] + u * HOLE_S, IN_TILE[1] + v * HOLE_S)


def label_on(u_of):
    """The nameplate on one face of the lower box: u_of(vertex) = how far across the face, 0 .. BOX_T."""
    return lambda co: uv(LABEL_X + u_of(co) * LABEL_S, (co.z - BASE_H) * LABEL_S)


levers, hardware = Mesh(), Mesh()
for x in (-1.25, -0.16, 0.16, 1.25):                    # the cover plate's bolts
    hardware.tube([(x, REAR_Y1 + 0.008, BASE_H / 2), (x, REAR_Y1 + 0.035, BASE_H / 2)], 0.038, 6, SILVER)
for side, sx in SIDES:
    cx = sx * UX
    m = Mesh()
    m.box((cx - BOX_T / 2, BAR_Y - BOX_T / 2, BASE_H - 0.01), (cx + BOX_T / 2, BAR_Y + BOX_T / 2, BOX_TOP), PAINT, 0.03,
          faces={"y-": label_on(lambda co, cx=cx: co.x - (cx - BOX_T / 2)),
                 "y+": label_on(lambda co, cx=cx: (cx + BOX_T / 2) - co.x)})
    m.box((cx - BOX_T / 2 - 0.03, BAR_Y - BOX_T / 2 - 0.03, BASE_H - 0.012), (cx + BOX_T / 2 + 0.03, BAR_Y + BOX_T / 2 + 0.03, BASE_H + 0.10),
          PAINT, 0.02)                                                   # its welded foot collar
    m.post(cx, BAR_Y, OUT_T, BOX_TOP - 0.02, OUT_TOP, STEEL)             # plain: the holes are on the sliding top
    m.box((cx - OUT_T / 2 - 0.02, BAR_Y - OUT_T / 2 - 0.02, OUT_TOP - 0.09), (cx + OUT_T / 2 + 0.02, BAR_Y + OUT_T / 2 + 0.02, OUT_TOP),
          STEEL, 0.012)                                                  # the outer post's top band
    done("Upright_" + side, m)

    m = Mesh()
    split = FORK_BASE - HOLE_ROWS * TILE
    m.post(cx, BAR_Y, MID_T, FORK_BASE - IN_LEN, split, STEEL, chamfer=0.022)                 # the plain sleeve
    m.post(cx, BAR_Y, IN_T, split - 0.02, FORK_BASE - HOLE_ROWS * TILE + 0.001, SILVER, chamfer=0.02)
    m.post(cx, BAR_Y, IN_T, split, FORK_BASE, SILVER, TILE, in_tile, chamfer=0.02)             # the rows of holes
    # the fork: a block on the post, a short front lip and a TALL rear plate (its tip is the rack's tip: about the
    # lifter's own height, see PLATE_RISE), both rounded on top and lined in black on the bar's side, the roller between
    m.box((cx - 0.15, BAR_Y - 0.19, FORK_BASE - 0.04), (cx + 0.15, BAR_Y + 0.19, FORK_BASE + 0.012), SILVER, 0.012)

    def plate(y0, y1, top, r=0.10, cx=cx):
        outline = [(cx - 0.14, FORK_BASE), (cx + 0.14, FORK_BASE), (cx + 0.14, top - r)]
        outline += [(cx + 0.14 - r + r * math.cos(a), top - r + r * math.sin(a)) for a in (math.radians(30), math.radians(60))]
        outline += [(cx + 0.14 - r, top), (cx - 0.14 + r, top)]
        outline += [(cx - 0.14 + r - r * math.cos(a), top - r + r * math.sin(a)) for a in (math.radians(60), math.radians(30))]
        outline += [(cx - 0.14, top - r)]
        return outline, y0, y1
    TIP = BAR_REST_Z + PLATE_RISE
    for outline, y0, y1 in (plate(BAR_Y + 0.135, BAR_Y + 0.185, TIP), plate(BAR_Y - 0.185, BAR_Y - 0.135, FORK_BASE + 0.36)):
        m.prism([(p, q) for p, q in outline], "Y", y0, y1, SILVER)
    m.box((cx - 0.10, BAR_Y + 0.113, TIP - 0.08 - LINER_LEN), (cx + 0.10, BAR_Y + 0.137, TIP - 0.08), ROLL, 0.008)   # liners
    m.box((cx - 0.10, BAR_Y - 0.137, FORK_BASE + 0.21), (cx + 0.10, BAR_Y - 0.113, FORK_BASE + 0.33), ROLL, 0.008)
    m.tube([(cx, BAR_Y - 0.138, FORK_BASE + 0.01 + ROLLER_R), (cx, BAR_Y + 0.138, FORK_BASE + 0.01 + ROLLER_R)], ROLLER_R, 12, ROLL)
    done("HookPost_" + side, m)

    # the lift rod: behind the upright (toward the head end), from the side rail up to the hook arm
    m = Mesh()
    m.tube([(cx, ROD_Y, BASE_H - 0.01), (cx, ROD_Y, OUT_TOP - 0.16)], 0.05, 8, SILVER)
    done("Rod_" + side, m)

    # its foot block, the diagonal link from the box's top down to it, the hook arm the rod lifts, the box's handle
    levers.box((cx - 0.08, ROD_Y - 0.11, BASE_H - 0.01), (cx + 0.08, ROD_Y + 0.11, BASE_H + 0.17), PAINT, 0.02)
    levers.tube([(cx + sx * 0.10, BAR_Y + BOX_T / 2 - 0.02, BOX_TOP - 0.10), (cx + sx * 0.10, ROD_Y - 0.06, BASE_H + 0.12)], 0.032, 6, SILVER)
    arm = [(BAR_Y + OUT_T / 2 - 0.02, OUT_TOP - 0.02), (BAR_Y + OUT_T / 2 - 0.02, OUT_TOP - 0.36),
           (ROD_Y + 0.12, OUT_TOP - 0.22), (ROD_Y + 0.12, OUT_TOP - 0.08)]
    levers.prism(arm, "X", cx - 0.035, cx + 0.035, STEEL)
    levers.box((cx - 0.065, ROD_Y + 0.05, OUT_TOP - 0.30), (cx + 0.065, ROD_Y + 0.22, OUT_TOP + 0.02), ROLL, 0.02)   # its hook block
    a, b = Vector((cx + sx * (BOX_T / 2 - 0.02), BAR_Y + 0.08, BOX_TOP - 0.08)), Vector((cx + sx * 0.66, BAR_Y + 0.08, BOX_TOP - 0.40))
    levers.tube([a, b], 0.042, 8, PAINT)
    levers.ball(b, 0.06, SILVER, seg=6, rings=3)
    # knobs with the blue badge: the outer post's pin, and the big one low on the box
    z, x0 = OUT_TOP - 0.045, cx + sx * (OUT_T / 2 + 0.01)
    hardware.tube([(x0, BAR_Y, z), (x0 + sx * 0.07, BAR_Y, z)], 0.026, 6, HARD)
    hardware.tube([(x0 + sx * 0.07, BAR_Y, z), (x0 + sx * 0.115, BAR_Y, z)], 0.05, 8, HARD)
    hardware.tube([(x0 + sx * 0.113, BAR_Y, z), (x0 + sx * 0.121, BAR_Y, z)], 0.034, 6, BLUE)
    x1 = cx + sx * (BOX_T / 2 - 0.01)                                    # (on the box's outer face, under the handle)
    hardware.tube([(x1, BAR_Y - 0.07, 0.52), (x1 + sx * 0.07, BAR_Y - 0.07, 0.52)], 0.09, 10, HARD)
    hardware.tube([(x1 + sx * 0.068, BAR_Y - 0.07, 0.52), (x1 + sx * 0.078, BAR_Y - 0.07, 0.52)], 0.068, 8, BLUE)
done("Levers", levers)

# ---------------------------------------------------------------- safety arms and their posts (bench parts)
# A deep silver channel from the upright toward the feet end, level, at the pad's height, lined in black, with an
# upturned black end plate and a brace up the upright; its own black post with a silver stem stands on the side rail.
ARM_Y0, ARM_Y1, ARM_Z0, ARM_WALL = BAR_Y - OUT_T / 2 + 0.02, -2.90, 1.22, 0.34
for side, sx in SIDES:
    cx = sx * UX
    m = Mesh()
    m.post(cx, SAFETY_Y, 0.26, BASE_H - 0.01, 0.98, PAINT)
    m.post(cx, SAFETY_Y, 0.19, 0.96, ARM_Z0 + 0.01, STEEL, chamfer=0.02)
    # its pop pin is part of the post (NOT of Hardware): it must hide with the post for squat and deadlift
    x0 = cx + sx * 0.12
    m.tube([(x0, SAFETY_Y, 0.88), (x0 + sx * 0.06, SAFETY_Y, 0.88)], 0.024, 6, HARD)
    m.tube([(x0 + sx * 0.06, SAFETY_Y, 0.88), (x0 + sx * 0.10, SAFETY_Y, 0.88)], 0.045, 8, HARD)
    m.tube([(x0 + sx * 0.098, SAFETY_Y, 0.88), (x0 + sx * 0.106, SAFETY_Y, 0.88)], 0.03, 6, BLUE)
    done("SafetyPost_" + side, m)

    m = Mesh()
    w, t = 0.15, 0.04                                   # half width, sheet thickness
    channel = [(cx - w, ARM_Z0), (cx + w, ARM_Z0), (cx + w, ARM_Z0 + ARM_WALL), (cx + w - t, ARM_Z0 + ARM_WALL),
               (cx + w - t, ARM_Z0 + t), (cx - w + t, ARM_Z0 + t), (cx - w + t, ARM_Z0 + ARM_WALL), (cx - w, ARM_Z0 + ARM_WALL)]
    m.prism(channel, "Y", ARM_Y1, ARM_Y0, STEEL)
    m.box((cx - w + t - 0.005, ARM_Y1 + 0.02, ARM_Z0 + t - 0.01), (cx + w - t + 0.005, ARM_Y0 - 0.02, ARM_Z0 + t + 0.012), RUBBER, 0.004)
    lip = [(ARM_Y1 + 0.03, ARM_Z0), (ARM_Y1 - 0.15, ARM_Z0 + 0.50), (ARM_Y1 - 0.20, ARM_Z0 + 0.50), (ARM_Y1 - 0.02, ARM_Z0)]
    m.prism(lip, "X", cx - w, cx + w, RUBBER)
    brace = [(ARM_Y0 + 0.01, ARM_Z0 + ARM_WALL - 0.01), (ARM_Y0 + 0.01, ARM_Z0 + ARM_WALL + 0.42), (ARM_Y0 - 0.42, ARM_Z0 + ARM_WALL - 0.01)]
    m.prism(brace, "X", cx - 0.03, cx + 0.03, STEEL)
    done("SafetyArm_" + side, m)

# ---------------------------------------------------------------- bench (bench parts)
PAD_BOT = PAD_TOP - PAD_THICK
m = Mesh()
EDGE = 0.05
outline = []
for (ccx, ccy, r, a0) in ((PAD_W / 2 - PAD_RH, PAD_Y1 - PAD_RH, PAD_RH, 0), (-PAD_W / 2 + PAD_RH, PAD_Y1 - PAD_RH, PAD_RH, 90),
                          (-PAD_W / 2 + PAD_RF, PAD_Y0 + PAD_RF, PAD_RF, 180), (PAD_W / 2 - PAD_RF, PAD_Y0 + PAD_RF, PAD_RF, 270)):
    n = 3 if r < 0.2 else 7
    for i in range(n + 1):
        a = math.radians(a0 + 90 * i / n)
        outline.append((ccx + r * math.cos(a), ccy + r * math.sin(a)))
pad_top = lambda co: uv((co.x + PAD_W / 2) * PAD_S, (co.y - PAD_Y0) * PAD_S)   # noqa: E731
levels = [(PAD_BOT, EDGE), (PAD_BOT + EDGE, 0.0), (PAD_TOP - EDGE, 0.0), (PAD_TOP, EDGE)]
rings = []
for z, d in levels:
    cym, half = (PAD_Y0 + PAD_Y1) / 2, (PAD_Y1 - PAD_Y0) / 2
    pts = [(x * (1 - 2 * d / PAD_W), cym + (y - cym) * (1 - d / half)) for x, y in outline]      # the edge rolled in by d
    rings.append([m.v((x, y, z)) for x, y in pts])
faces = [(list(reversed(rings[0])), VINYL), (rings[-1], pad_top)]
for a, b in zip(rings, rings[1:]):
    for j in range(len(a)):
        k = (j + 1) % len(a)
        faces.append(([a[j], a[k], b[k], b[j]], VINYL))
m.shell(faces)
done("Bench_Pad", m)

# Under the pad: a round spine tube along it (a silver cap with the blue badge on each end), a stout centre post near the
# head end standing on an ARCHED cross beam whose ends come down onto round feet, a ribbed foot block on the beam each
# side of the pad, and one leg at the foot end raked forward onto a round foot disc.
m = Mesh()
POST_Y = -0.55
SPINE_Z, SPINE_R = PAD_BOT - 0.115, 0.13
SPINE_Y0, SPINE_Y1 = PAD_Y0 - 0.10, PAD_Y1 - 0.14
m.tube([(0, SPINE_Y0, SPINE_Z), (0, SPINE_Y1, SPINE_Z)], SPINE_R, 10, PAINT)
for y, d in ((SPINE_Y0, -1), (SPINE_Y1, 1)):
    m.tube([(0, y - d * 0.004, SPINE_Z), (0, y + d * 0.022, SPINE_Z)], SPINE_R + 0.008, 10, SILVER)
    m.tube([(0, y + d * 0.020, SPINE_Z), (0, y + d * 0.028, SPINE_Z)], 0.085, 8, BLUE)
BEAM_X, BEAM_Z0, BEAM_RISE, BEAM_R = 2.20, 0.17, 0.27, 0.13


def beam_z(x):
    return BEAM_Z0 + BEAM_RISE * (1 - (x / BEAM_X) ** 2)


m.tube([(x, POST_Y, beam_z(x)) for x in np.linspace(-BEAM_X, BEAM_X, 13)], BEAM_R, 8, PAINT)                # the arched beam
m.tube([(0, POST_Y, beam_z(0) - 0.06), (0, POST_Y, beam_z(0) + 0.16)], 0.21, 10, PAINT)                    # the post's hub
m.tube([(0, POST_Y, beam_z(0) + 0.10), (0, POST_Y, SPINE_Z + 0.02)], 0.16, 10, PAINT)                      # centre post
for sx in (-1, 1):
    m.tube([(sx * BEAM_X, POST_Y, 0.0), (sx * BEAM_X, POST_Y, 0.10)], 0.24, 10, PAINT)                     # the beam's round feet
    m.tube([(sx * BEAM_X, POST_Y, 0.06), (sx * BEAM_X, POST_Y, BEAM_Z0 + 0.02)], BEAM_R, 8, PAINT)
    bx, bw, bl = sx * 1.27, 0.85, 1.40
    top = beam_z(1.27) + BEAM_R + 0.13
    rib = lambda co, bx=bx: uv(RIB_X + (co.x - (bx - bw / 2)) / bw * 96, RIB_Y + (co.y - (POST_Y - bl / 2)) / bl * 128)   # noqa: E731
    m.box((bx - bw / 2, POST_Y - bl / 2, top - 0.15), (bx + bw / 2, POST_Y + bl / 2, top), RUBBER, 0.025, faces={"z+": rib})
m.tube([(0, PAD_Y0 + 0.50, SPINE_Z), (0, PAD_Y0 + 0.02, 0.06)], 0.11, 8, PAINT)                            # the front leg
m.tube([(0, PAD_Y0 - 0.01, 0.0), (0, PAD_Y0 - 0.01, 0.07)], 0.24, 12, PAINT)                               # its foot disc
done("Bench_Frame", m)
done("Hardware", hardware)

# ---------------------------------------------------------------- report
BENCH_DROP, TALL_RAISE = LOW_REST - BAR_REST_Z, HIGH_REST - BAR_REST_Z      # the lowest bench and the highest squat rest
bpy.context.view_layer.update()
tris = {p.name: sum(len(f.vertices) - 2 for f in p.data.polygons) for p in parts}
print("built", len(parts), "parts:", [p.name for p in parts])
print("triangles: total", sum(tris.values()), "|", tris)
lo = Vector([min((p.matrix_world @ Vector(c))[i] for p in parts for c in p.bound_box) for i in range(3)])
hi = Vector([max((p.matrix_world @ Vector(c))[i] for p in parts for c in p.bound_box) for i in range(3)])
print("footprint x %.2f .. %.2f, y %.2f .. %.2f, height %.2f" % (lo.x, hi.x, lo.y, hi.y, hi.z))
print("bar rest: y %.2f, z %.3f at the modelled height; roller top %.3f; outer post top %.2f; fork base %.3f; inner post down to %.3f"
      % (BAR_Y, BAR_REST_Z, FORK_BASE + 0.01 + 2 * ROLLER_R, OUT_TOP, FORK_BASE, FORK_BASE - IN_LEN))
print("tip: %.2f above the bar. Lowest rest %.2f: fork block bottom %.3f over the outer post's top %.2f, inner post down to %.3f. "
      "Highest rest %.2f: inner post still %.2f inside the outer post"
      % (PLATE_RISE, LOW_REST, FORK_BASE - 0.04 + BENCH_DROP, OUT_TOP, FORK_BASE - IN_LEN + BENCH_DROP, HIGH_REST,
         OUT_TOP - (FORK_BASE - IN_LEN + TALL_RAISE)))
assert FORK_BASE - 0.04 + BENCH_DROP > OUT_TOP + 0.02, "the fork meets the outer post at the lowest bench height"
assert FORK_BASE - IN_LEN + BENCH_DROP > 0.0, "the inner post goes through the floor at the lowest bench height"
assert OUT_TOP - (FORK_BASE - IN_LEN + TALL_RAISE) >= 0.25, "the inner post leaves the outer post at the highest squat height"
rods = [p for p in parts if p.name.startswith("Rod_")]
print("the rods' middle: x %.3f y %.3f (the rack's centre is ROD_Y = %.2f in front of it)" % (sum(r.location.x for r in rods) / 2, sum(r.location.y for r in rods) / 2, ROD_Y))

# ---------------------------------------------------------------- clearance checks (read-only)
# The bar (shaft between the sleeves, x within 3.2) and the plates (1.0 in radius, x 3.2 .. 4.95) must meet nothing but
# the hook posts they rest in. Checked against every vertex AND against points along every edge of every part.
BENCH_PARTS = {"SafetyPost_Left", "SafetyPost_Right", "SafetyArm_Left", "SafetyArm_Right", "Bench_Pad", "Bench_Frame"}
CHEST_Z = PAD_TOP + 1.0 + BAR_R                              # the bar on a lying lifter's chest
HOOK_FRONT = BAR_Y - 0.19 - BAR_R                            # the bar is clear of the fork in front of this line


def samples(obj, dz=0.0):
    pts = [obj.matrix_world @ v.co + Vector((0, 0, dz)) for v in obj.data.vertices]
    out = list(pts)
    for e in obj.data.edges:
        a, b = pts[e.vertices[0]], pts[e.vertices[1]]
        n = int((b - a).length / 0.04)
        out += [a.lerp(b, (i + 1) / (n + 1)) for i in range(n)]
    return out


def capsule(p, y0, z0, y1, z1, r):
    """Is the point within r of the line (y0, z0) -> (y1, z1) in the side view?"""
    d = Vector((y1 - y0, z1 - z0))
    q = Vector((p.y - y0, p.z - z0))
    t = max(0.0, min(1.0, q.dot(d) / max(d.length_squared, 1e-9)))
    return (q - d * t).length < r


problems = []
for lift, dz, paths in (
        ("bench", BENCH_DROP, [((BAR_Y, BAR_REST_Z + BENCH_DROP + 0.25), (-1.3, BAR_REST_Z + BENCH_DROP + 0.25)),   # out over the chest
                               ((-1.3, BAR_REST_Z + BENCH_DROP + 0.25), (-1.3, CHEST_Z))]),                       # down to it
        ("squat", 0.0, [((BAR_Y, BAR_REST_Z + 0.2), (-1.0, BAR_REST_Z + 0.2)), ((-1.0, BAR_REST_Z + 0.2), (-1.0, 1.9))]),
        ("tall squat", TALL_RAISE, [((BAR_Y, BAR_REST_Z + TALL_RAISE + 0.2), (-1.0, BAR_REST_Z + TALL_RAISE + 0.2)),
                                    ((-1.0, BAR_REST_Z + TALL_RAISE + 0.2), (-1.0, 2.1))]),
        ("deadlift", 0.0, [((-4.2, 1.0), (-4.2, 2.6))])):
    for p in parts:
        if lift != "bench" and p.name in BENCH_PARTS:
            continue
        hook = p.name.startswith("HookPost")
        for pt in samples(p, dz if hook else 0.0):
            for (y0, z0), (y1, z1) in paths:
                shaft = abs(pt.x) < 3.2 and capsule(pt, y0, z0, y1, z1, BAR_R + 0.01) and not (hook and pt.y > HOOK_FRONT)
                plate = 3.2 <= abs(pt.x) <= 4.95 and capsule(pt, y0, z0, y1, z1, 1.0 + 0.02)
                if shaft or plate:
                    problems.append("%s %s: %s" % (lift, "bar" if shaft else "plates", p.name))
                    break
            else:
                continue
            break
lifter = [p.name for p in parts if p.name not in ("Bench_Pad",) and any(
    abs(pt.x) < 1.0 and -2.6 < pt.y < 0.5 and PAD_TOP + 0.01 < pt.z < PAD_TOP + 1.0 for pt in samples(p))]
if lifter:
    problems.append("bench lifter: " + ", ".join(lifter))
print("bar heights: bench %.3f, squat %.3f, tall squat %.3f, on the chest %.2f" % (BAR_REST_Z + BENCH_DROP, BAR_REST_Z, BAR_REST_Z + TALL_RAISE, CHEST_Z))
print("CLEARANCE OK" if not problems else "CLEARANCE PROBLEMS: " + "; ".join(sorted(set(problems))))

if bpy.app.background:
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, relative_remap=True)
    print("saved", BLEND)
