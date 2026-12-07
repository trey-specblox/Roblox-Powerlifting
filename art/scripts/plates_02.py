# Barbell_02's competition plates (user 2026-12-06: "remake the Plates to match the quality of the barbell ... every
# plate matches the same detail"). Called by build_barbell_02.py; not run on its own.
#
# Reference: the user's photos of real calibrated competition plates, used ONLY for the kind of detail (the brand is
# never copied). Original CENTRAL design:
#   FRONT (faces +X, outward on the right sleeve): a raised rim lip, the face recessed inside it, a slightly raised hub
#   disc round a steel bore insert, big raised CENTRAL above the hub and again below it turned 180 degrees, the weight
#   ("25" with "KG" under it) on the right and turned 180 degrees on the left, a small round CENTRAL barbell badge.
#   Small plates (5, 2.5, 1.25 kg) have too little face for straight words: CENTRAL and the weight run round the hub.
#   BACK: four recessed arc channels near the rim with gaps between them, "CENTRAL POWERLIFTING" moulded round the rim,
#   two small silver badge discs either side of the hub. Small plates keep only the rim text (no channels, no badges).
#   EDGE: rounded, glossy.
# Sizes: every diameter and thickness exactly as Barbell_01/02 (IPF calibrated, 0.225 m per stud), bore 0.18 for the
# Barbell_02 sleeve (0.17). Part names unchanged (Plate_25 ... Plate_1_25).
#
# PERFORMANCE: plates are cloned many times (up to ~10 a side, ~28 racks), so the shape is a cheap lathe (15 profile
# edges; 40 segments on the big plates, 32 on the small ones: 1120 / 896 triangles, the old plates were 896 / 384) and
# ALL the lettering, badges and channels are texture detail: ONE shared 1024x1024 atlas set for all seven plates
# (Barbell_02_Plates_Color / _Normal / _Roughness / _Metalness.png). Every face design is the same after a half turn,
# so each face only stores its top half (the bottom half's UVs are the top half's turned 180 degrees): twice the
# pixels per stud.
import math
import os

import bmesh
import bpy
import numpy as np

M_PER_STUD = 0.225
BORE = 0.18
INSERT_R = 0.215            # steel bore insert, front and back
TEX = 1024
PAD = 6                     # atlas pixels round each half-face
SS = 3                      # supersampling while baking (anti-aliasing)

LIGHT = (222, 224, 228)     # raised lettering: light silver-grey
DARK = (36, 36, 40)
STEEL = (198, 201, 206)
BADGE = (210, 212, 216)

# name, diameter mm, thickness mm, weight label, paint (the in-game colours of tools/studio/Barbell01_PrepareImport),
# lettering colour, metallic paint
PLATES = [
    ("Plate_25", 450, 27, "25", (196, 28, 28), LIGHT, False),       # red
    ("Plate_20", 450, 22, "20", (24, 62, 190), LIGHT, False),       # blue
    ("Plate_15", 400, 21, "15", (240, 196, 20), LIGHT, False),      # yellow
    ("Plate_10", 325, 21, "10", (22, 140, 52), LIGHT, False),       # green
    ("Plate_5", 228, 26, "5", (235, 235, 235), DARK, False),        # white
    ("Plate_2_5", 190, 19, "2.5", (25, 25, 25), LIGHT, False),      # black
    ("Plate_1_25", 160, 15, "1.25", (200, 202, 206), DARK, True),   # chrome
]


def studs(mm):
    return mm / 1000 / M_PER_STUD


def dims(dia_mm, thick_mm):
    R, t = studs(dia_mm) / 2, studs(thick_mm)
    big = R >= 0.6
    d = dict(R=R, t=t, h=t / 2, big=big, rc=min(0.022, 0.3 * t), dep=0.1 * t,
             seg=40 if big else 32)
    d["r_lt"] = R - max(0.03, 0.06 * R)                                        # the lip's inner edge
    d["r_h"] = max(INSERT_R + 0.08, 0.34 * R) if big else INSERT_R + 0.025     # the hub disc
    return d


def profile(D):
    """Closed (x, r) outline: back face at -h, front (lip, recessed face, hub, insert) at +h. Bounds exactly
    thickness x diameter, which the game relies on when it sizes a plate."""
    R, h, rc, dep = D["R"], D["h"], D["rc"], D["dep"]
    c = rc * math.sqrt(0.5)
    return [(-h, BORE), (-h, R - rc), (-h + rc - c, R - rc + c), (-h + rc, R),
            (h - rc, R), (h - rc + c, R - rc + c), (h, R - rc),
            (h, D["r_lt"]), (h - dep, D["r_lt"] - dep),                 # lip, sloping down to the face
            (h - dep, D["r_h"] + dep / 2), (h - dep / 2, D["r_h"]),     # face, sloping up to the hub
            (h - dep / 2, INSERT_R), (h, INSERT_R), (h, BORE)]          # hub, the insert standing out of it


# ---------------------------------------------------------------- text as 2-D triangles (for baking, not geometry)
_glyphs = {}


def glyphs(font, text):
    """Triangles of `text` (Montserrat Black), baseline at y 0, cap height 1, centred on x 0; and its width."""
    if text in _glyphs:
        return _glyphs[text]
    curve = bpy.data.curves.new("_plate_text", "FONT")
    curve.body, curve.font, curve.size, curve.resolution_u = text, font, 1.0, 5
    obj = bpy.data.objects.new("_plate_text", curve)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(curve)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    tris = np.array([[(v.co.x, v.co.y) for v in f.verts] for f in bm.faces], dtype=np.float64)
    bm.free()
    bpy.data.meshes.remove(mesh)
    lo, hi = tris.reshape(-1, 2).min(0), tris.reshape(-1, 2).max(0)
    tris = (tris - [(lo[0] + hi[0]) / 2, lo[1]]) / (hi[1] - lo[1])
    _glyphs[text] = (tris, (hi[0] - lo[0]) / (hi[1] - lo[1]))
    return _glyphs[text]


def straight(font, text, cx, cy, height):
    tris, width = glyphs(font, text)
    t = tris * height
    t[..., 0] += cx
    t[..., 1] += cy - height / 2
    return t


def arc(font, text, theta_c, r0, height):
    """Text bent round the centre, reading clockwise, tops outward, centred on angle theta_c, baseline radius r0."""
    tris, width = glyphs(font, text)
    t = tris * height
    rmid = r0 + height / 2
    phi = theta_c - t[..., 0] / rmid
    rho = r0 + t[..., 1]
    return np.stack([rho * np.cos(phi), rho * np.sin(phi)], axis=-1)


def arc_span(font, text, r0, height):
    return glyphs(font, text)[1] * height / (r0 + height / 2)


# ---------------------------------------------------------------- baking helpers
def raster(mask, tris, u0, v0, step):
    """Sets mask[j, i] where pixel centre (u0 + (i + .5) step, v0 + (j + .5) step) is inside any triangle."""
    Hh, Ww = mask.shape
    P = (tris - [u0, v0]) / step - 0.5
    for tri in P:
        x0, x1 = max(int(math.floor(tri[:, 0].min())), 0), min(int(math.ceil(tri[:, 0].max())) + 1, Ww)
        y0, y1 = max(int(math.floor(tri[:, 1].min())), 0), min(int(math.ceil(tri[:, 1].max())) + 1, Hh)
        if x0 >= x1 or y0 >= y1:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        (ax, ay), (bx, by), (cx, cy) = tri
        den = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(den) < 1e-12:
            continue
        w0 = ((bx - X) * (cy - Y) - (by - Y) * (cx - X)) / den
        w1 = ((cx - X) * (ay - Y) - (cy - Y) * (ax - X)) / den
        mask[y0:y1, x0:x1] |= (w0 >= 0) & (w1 >= 0) & (w0 + w1 <= 1)


def blur(a, k):
    """Box blur, radius k pixels, both axes."""
    if k < 1:
        return a
    for axis in (0, 1):
        c = np.cumsum(np.pad(a, [(k + 1, k) if i == axis else (0, 0) for i in range(2)], mode="edge"), axis=axis)
        a = (np.take(c, range(2 * k + 1, c.shape[axis]), axis=axis) - np.take(c, range(0, c.shape[axis] - 2 * k - 1),
                                                                              axis=axis)) / (2 * k + 1)
    return a


def emblem(U, V, cu, cv, r):
    """The CENTRAL barbell badge: a ring round a little barbell (the same after a half turn)."""
    x, y = U - cu, V - cv
    ring = np.abs(np.hypot(x, y) - 0.82 * r) < 0.11 * r
    bar = (np.abs(x) < 0.66 * r) & (np.abs(y) < 0.07 * r)
    big = (np.abs(x) > 0.20 * r) & (np.abs(x) < 0.34 * r) & (np.abs(y) < 0.44 * r)
    small = (np.abs(x) > 0.38 * r) & (np.abs(x) < 0.50 * r) & (np.abs(y) < 0.28 * r)
    return ring | bar | big | small


def both(fn, U, V):
    """A feature and its half-turned copy (every face design is symmetric under a half turn)."""
    return fn(U, V) | fn(-U, -V)


def bake_face(font, plate, D, face, s):
    """One half-face of one plate: colour (sRGB), roughness, metalness and normal, at the atlas's pixels per stud."""
    name, _, _, label, paint, letter, metal_paint = plate
    R = D["R"]
    Wp, Hp = math.ceil(2 * R * s) + 2 * PAD, math.ceil(R * s) + 2 * PAD
    step = 1 / (s * SS)
    u0, v0 = -PAD / s - R, -PAD / s
    U, V = np.meshgrid(u0 + (np.arange(Wp * SS) + 0.5) * step, v0 + (np.arange(Hp * SS) + 0.5) * step)
    rho = np.hypot(U, V)
    theta = np.arctan2(V, U)

    paint = np.array(paint) / 255
    col = np.empty(U.shape + (3,))
    col[:] = paint
    rough = np.full(U.shape, 0.22 if metal_paint else 0.33)
    metal = np.full(U.shape, 1.0 if metal_paint else 0.0)
    height = np.zeros(U.shape)
    letters = np.zeros(U.shape, dtype=bool)

    def paint_where(mask, rgb, r, m):
        mf = mask.astype(np.float64) if mask.dtype == bool else mask
        col[:] = col * (1 - mf[..., None]) + np.array(rgb)[None, None, :] / 255 * mf[..., None]
        rough[:] = rough * (1 - mf) + r * mf
        metal[:] = metal * (1 - mf) + m * mf

    if face == "F":
        lo, hi = D["r_h"] + 0.012, D["r_lt"] - D["dep"] - 0.010     # the free face between hub and lip
        if D["big"]:
            hw = min(0.165 * R, 0.86 * R / glyphs(font, "CENTRAL")[1])
            tris = [straight(font, "CENTRAL", 0, D["r_h"] + 0.05 * R + hw / 2, hw)]
            hn = 0.15 * R
            tris.append(straight(font, label, 0.70 * R, 0.035 * R, hn))
            tris.append(straight(font, "KG", 0.70 * R, 0.035 * R - hn / 2 - 0.075 * R, 0.055 * R))
            em = both(lambda a, b: emblem(a, b, 0.55 * R, 0.30 * R, 0.058 * R), U, V)
        else:
            ht = 0.55 * (hi - lo)
            while True:     # shrink until CENTRAL (top) and the weight (side) leave a clear gap between them
                r0 = lo + (hi - lo - ht) / 2
                spans = arc_span(font, "CENTRAL", r0, ht) + arc_span(font, label + " KG", r0, ht)
                if spans / 2 + math.radians(14) <= math.pi / 2:
                    break
                ht *= 0.96
            tris = [arc(font, "CENTRAL", math.pi / 2, r0, ht), arc(font, label + " KG", 0.0, r0, ht)]
            em = np.zeros(U.shape, dtype=bool)
        allt = np.concatenate(tris)
        raster(letters, np.concatenate([allt, -allt]), u0, v0, step)
        k = max(1, round(0.0035 * s * SS))
        height += blur(letters.astype(np.float64), k) * 0.0035 + blur(em.astype(np.float64), k) * 0.003
        paint_where(letters | em, letter, 0.48, 0.0)
    else:
        ht = min(max(0.05 * R, 0.026), 0.05)
        r0 = R - 0.085 * R - ht
        if not D["big"]:
            r0 = R - D["rc"] - 0.018 - ht
        allt = arc(font, "CENTRAL POWERLIFTING", 0.0, r0, ht)
        raster(letters, np.concatenate([allt, -allt]), u0, v0, step)
        k = max(1, round(0.003 * s * SS))
        lm = blur(letters.astype(np.float64), k)
        height += lm * 0.0028
        col[:] = col * (1 - 0.22 * lm[..., None])                  # moulded in the paint, a touch darker
        if D["big"]:
            # four channels, squared ends, gaps at the top and bottom and round the rim text
            half = arc_span(font, "CENTRAL POWERLIFTING", r0, ht) / 2 + math.radians(6)
            r1, r2 = r0, r0 + ht
            th = np.mod(theta, math.pi)                              # (the half-turned pair share the formula)
            depth_in = np.full(U.shape, -1.0)
            for a, b in ((half, math.pi / 2 - math.radians(4)), (math.pi / 2 + math.radians(4), math.pi - half)):
                inside = np.minimum.reduce([rho - r1, r2 - rho, rho * (th - a), rho * (b - th)])
                depth_in = np.maximum(depth_in, inside)
            ch = np.clip(depth_in / 0.004, 0, 1)
            height -= ch * 0.005
            col[:] = col * (1 - 0.22 * ch[..., None])
            rough[:] = rough + 0.12 * ch
            # two silver badges either side of the hub, the CENTRAL barbell mark on each
            br = 0.085 * R
            dist = np.minimum(np.hypot(U - 0.54 * R, V), np.hypot(U + 0.54 * R, V))
            badge = np.clip((br - dist) / 0.003, 0, 1)
            height += badge * 0.002
            paint_where(badge, BADGE, 0.28, 0.8)
            mark = both(lambda a, b: emblem(a, b, 0.54 * R, 0.0, 0.8 * br), U, V)
            paint_where(mark & (badge > 0.5), DARK, 0.45, 0.0)
            height += blur(mark.astype(np.float64), 1) * 0.0006

    # the steel bore insert (a hair past its edge, so the insert's step wall samples steel)
    paint_where(rho < INSERT_R + 0.004, STEEL, 0.2, 1.0)

    def down(a):
        return a.reshape(Hp, SS, Wp, SS, *a.shape[2:]).mean(axis=(1, 3))
    col, rough, metal, height = down(col), down(rough), down(metal), down(height)
    dh_dv, dh_du = np.gradient(height)
    n = np.stack([-dh_du * s, -dh_dv * s, np.ones_like(height)], axis=-1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return dict(col=col, rough=rough, metal=metal, normal=n * 0.5 + 0.5, w=Wp, h=Hp)


def pack(plates_dims, s):
    rects = []
    for name, D in plates_dims:
        for face in ("F", "B"):
            rects.append(((name, face), math.ceil(2 * D["R"] * s) + 2 * PAD, math.ceil(D["R"] * s) + 2 * PAD))
    rects.sort(key=lambda r: -r[2])
    x = y = row = 0
    out = {}
    for key, w, h in rects:
        if x + w > TEX:
            x, y, row = 0, y + row, 0
        out[key] = (x, y)
        x += w
        row = max(row, h)
    return out if y + row <= TEX else None


def bake_atlas(font, tex_dir, prefix="Barbell_02_Plates"):
    plates_dims = [(p[0], dims(p[1], p[2])) for p in PLATES]
    s = 500.0
    while pack(plates_dims, s) is None:
        s -= 1.0
    layout = pack(plates_dims, s)
    col = np.zeros((TEX, TEX, 3)) + 0.5
    rough = np.full((TEX, TEX), 0.4)
    metal = np.zeros((TEX, TEX))
    normal = np.zeros((TEX, TEX, 3))
    normal[:] = (0.5, 0.5, 1.0)
    for plate, (name, D) in zip(PLATES, plates_dims):
        for face in ("F", "B"):
            b = bake_face(font, plate, D, face, s)
            x0, y0 = layout[(name, face)]
            sl = (slice(y0, y0 + b["h"]), slice(x0, x0 + b["w"]))
            col[sl], rough[sl], metal[sl], normal[sl] = b["col"], b["rough"], b["metal"], b["normal"]

    os.makedirs(tex_dir, exist_ok=True)
    images = {}
    for key, rgb, non_color in (("Color", col, False), ("Normal", normal, True),
                                ("Roughness", np.repeat(rough[..., None], 3, -1), True),
                                ("Metalness", np.repeat(metal[..., None], 3, -1), True)):
        path = os.path.join(tex_dir, f"{prefix}_{key}.png")
        nm = os.path.basename(path)
        img = bpy.data.images.get(nm) or bpy.data.images.new(nm, TEX, TEX)
        if non_color:
            img.colorspace_settings.name = "Non-Color"
        rgba = np.concatenate([np.clip(rgb, 0, 1), np.ones((TEX, TEX, 1))], axis=-1).astype(np.float32)
        img.pixels.foreach_set(rgba.ravel())
        img.filepath_raw = path
        img.file_format = "PNG"
        img.save()
        images[key] = img
    return images, layout, s, dict(plates_dims)


def set_uvs(obj, D, origin, s):
    """Planar UVs into the plate's two half-faces: faces in the lower half use the top half turned 180 degrees.
    The rim and the bore wall land on the face's edge circles (plain paint / steel there)."""
    mesh = obj.data
    uv = mesh.uv_layers.new(name="UVMap")
    R = D["R"]
    for poly in mesh.polygons:
        c = poly.center
        front = c.x >= -1e-6
        cu, cv = (c.y if front else -c.y), c.z
        x0, y0 = origin["F" if front else "B"]
        for li, vi in zip(poly.loop_indices, poly.vertices):
            co = mesh.vertices[vi].co
            u, v = (co.y if front else -co.y), co.z
            if cv < 0:
                u, v = -u, -v
            uv.data[li].uv = ((x0 + PAD + (u + R) * s) / TEX, (y0 + PAD + v * s) / TEX)


def build_plates(B, lathe_closed, material, start_x, tex_dir):
    """Bakes the atlas and builds the seven plates stacked on the right sleeve from start_x, front faces outward.
    Returns (objects, x where the stack ends)."""
    images, layout, s, plates_dims = bake_atlas(B.font, tex_dir)
    mat = material("Paint_Plates_Atlas", images)
    parts, x = [], start_x
    for plate in PLATES:
        name = plate[0]
        D = plates_dims[name]
        bm = bmesh.new()
        lathe_closed(bm, profile(D), D["seg"])
        obj = B.finish(name, bm, mat)
        set_uvs(obj, D, {"F": layout[(name, "F")], "B": layout[(name, "B")]}, s)
        obj.location.x = x + D["t"] / 2
        parts.append(obj)
        x += D["t"]
    print(f"plate atlas: {s:.0f} pixels per stud, layout {layout}")
    return parts, x
