# Barbell_02's lock collar (user 2026-12-08: "can you update the collar model. I want it like real collars", with two
# photos of a calibrated 2.5 kg competition collar). Called by build_barbell_02.py; not run on its own.
#
# Reference: the user's photos, used ONLY for the kind of detail (the brand is never copied; the label says CENTRAL).
# Original CENTRAL design, the parts a real competition collar has:
#   WHEEL  : a wide knurled tightening wheel against the plates (diamond knurl in the texture).
#   BODY   : a six-sided clamp body in front of it, corners cut, front edge chamfered, sand-cast dark steel.
#   LABEL  : a black ring round the bar hole on the front, white lettering running round it:
#            CENTRAL (top), CERTIFIED (right), 2.5 KG (bottom), CALIBRATED (left).
#   LEVER  : a post standing on the body's top flat, a round elbow, and a knurled handle lying across (along +Y), a
#            black cap with the CENTRAL barbell mark on its end.
# Size: 0.30 long (the old ring was 0.222; the game places the collar by its own length), the wheel 0.27 in radius (was a plain 0.244 ring:
# the game's sleeve is fat, 0.17, and the label ring needs room; BarLoad COLLAR_RADIUS follows). Part name unchanged
# (Collar_Lock), the bar along X, the collar's round part on the bar's line.
#
# PERFORMANCE: one collar is ~700 triangles (the old ring with two boxes: ~600) and is cloned twice per loaded bar, so
# the knurl, the label and the cap mark are TEXTURE detail: one small 512 x 512 set (Barbell_02_Collar_Color / _Normal /
# _Roughness / _Metalness.png). The wheel's rim repeats one 45-degree strip of knurl (mirrored back and forth).
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Vector

import plates_02 as P

TEX = 512
SEG = 24                      # round the bar: the six flats need a multiple of 12 (a corner every 60 degrees)
WHEEL_R = 0.27
WHEEL_W = 0.085
LENGTH = 0.30                 # along the bar: the wheel, then the clamp body (user 2026-12-08: "expand it a little more", the
                              # body drawn out along the bar as on the photo; it was 0.222 with the old ring's length)
CH = 0.012                    # the wheel's chamfers
FLAT = 0.230                  # the body's flats (distance from the bar's line)
CORNER = 0.256                # its cut corners (under the wheel's shoulder, 0.258)
BODY_CH = 0.010               # the body's front chamfer
RING_OUT, RING_IN = 0.216, 0.181
POST_R, ELBOW_R, HANDLE_R, HANDLE_LEN = 0.030, 0.037, 0.034, 0.23
LEVER_Z = 0.345               # the handle's height above the bar's line

# atlas layout (pixels; v up)
FACE_PX, FACE_S = 448, 800.0                  # the front face, planar: 448 px = 0.56 studs
KN_X0, KN_W, KN_H, KN_S = 456, 40, 128, 604.0     # one 45-degree strip of the wheel's rim (around = v, across = u)
KN_PITCH = (WHEEL_R * math.pi / 4) / 10       # ten diamonds per 45 degrees
STEEL_UV = ((456 + 12) / TEX, (136 + 12) / TEX)
CAST_UV = ((484 + 12) / TEX, (136 + 12) / TEX)
CAP_C, CAP_S = (480, 192), 600.0              # the handle's end cap, planar

Z_STEEL, Z_CAST, Z_KNURL, Z_FACE, Z_HANDLE, Z_CAP = 0, 1, 2, 3, 4, 5

BLACK = (20, 20, 22)
WHITE = (236, 236, 236)
STEEL = (205, 207, 211)
CAST = (122, 124, 128)
KNURL = (170, 172, 176)


def hex_radius(theta, flat, corner):
    """The six-sided body's outline at angle theta (0 = +Y, 90 degrees = +Z, a flat on top)."""
    phi = ((theta - math.pi / 2 + math.pi / 6) % (math.pi / 3)) - math.pi / 6
    return min(corner, flat / math.cos(phi))


def tri_wave(t, period):
    m = t % (2 * period)
    return m if m <= period else 2 * period - m


# ---------------------------------------------------------------- the texture set
def bake(font, tex_dir, prefix="Barbell_02_Collar"):
    col = np.zeros((TEX, TEX, 3))
    col[:] = np.array(STEEL) / 255
    rough = np.full((TEX, TEX), 0.22)
    metal = np.ones((TEX, TEX))
    normal = np.zeros((TEX, TEX, 3))
    normal[:] = (0.5, 0.5, 1.0)

    def normals(height, s):
        dh_dv, dh_du = np.gradient(height)
        n = np.stack([-dh_du * s, -dh_dv * s, np.ones_like(height)], axis=-1)
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        return n * 0.5 + 0.5

    # --- the front face (supersampled)
    SS = 3
    step = 1 / (FACE_S * SS)
    half = FACE_PX / 2 / FACE_S
    U, V = np.meshgrid(-half + (np.arange(FACE_PX * SS) + 0.5) * step, -half + (np.arange(FACE_PX * SS) + 0.5) * step)
    rho = np.hypot(U, V)
    c = np.empty(U.shape + (3,))
    c[:] = np.array(CAST) / 255
    r = np.full(U.shape, 0.62)
    m = np.full(U.shape, 0.85)
    ring = np.clip((RING_OUT - rho) / 0.0025, 0, 1) * np.clip((rho - RING_IN) / 0.0025, 0, 1)
    c[:] = c * (1 - ring[..., None]) + np.array(BLACK)[None, None, :] / 255 * ring[..., None]
    r[:] = r * (1 - ring) + 0.36 * ring
    m[:] = m * (1 - ring)
    lip = np.clip((RING_IN - rho) / 0.002, 0, 1)                 # the steel lip round the bar hole
    c[:] = c * (1 - lip[..., None]) + np.array(STEEL)[None, None, :] / 255 * lip[..., None]
    r[:] = r * (1 - lip) + 0.22 * lip
    m[:] = m * (1 - lip) + lip
    ht = 0.020
    r0 = RING_IN + (RING_OUT - RING_IN - ht) / 2
    letters = np.zeros(U.shape, dtype=bool)
    words = [(P.BRAND if hasattr(P, "BRAND") else "CENTRAL", math.pi / 2), ("CERTIFIED", 0.0), ("2.5 KG", -math.pi / 2),
             ("CALIBRATED", math.pi)]
    total = sum(P.arc_span(font, w, r0, ht) for w, _a in words)
    assert total < 2 * math.pi - 4 * math.radians(12), total
    P.raster(letters, np.concatenate([P.arc(font, w, a, r0, ht) for w, a in words]), -half, -half, step)
    lf = letters.astype(np.float64)
    c[:] = c * (1 - lf[..., None]) + np.array(WHITE)[None, None, :] / 255 * lf[..., None]
    r[:] = r * (1 - lf) + 0.5 * lf
    height = -0.003 * ring + P.blur(lf, 2) * 0.0008

    def down(a):
        return a.reshape(FACE_PX, SS, FACE_PX, SS, *a.shape[2:]).mean(axis=(1, 3))
    sl = (slice(0, FACE_PX), slice(0, FACE_PX))
    col[sl], rough[sl], metal[sl] = down(c), down(r), down(m)
    normal[sl] = normals(down(height), FACE_S)

    # --- the knurl strip: diamond pyramids, the same after a mirror at both ends of the strip
    a = (np.arange(KN_H) + 0.5) / KN_S                           # around (v)
    b = (np.arange(KN_W) + 0.5) / KN_S                           # across (u)
    Bm, Am = np.meshgrid(b, a)

    def tw(t):
        return np.abs((t % 1.0) - 0.5) * 2
    h = (tw((Am + Bm) / KN_PITCH) + tw((Am - Bm) / KN_PITCH)) / 2
    sl = (slice(0, KN_H), slice(KN_X0, KN_X0 + KN_W))
    col[sl] = np.array(KNURL)[None, None, :] / 255 * (0.72 + 0.28 * h)[..., None]
    rough[sl], metal[sl] = 0.42, 1.0
    normal[sl] = normals(h * 0.0045, KN_S)

    # --- flat patches
    rough[136:160, 456:480], metal[136:160, 456:480] = 0.22, 1.0
    col[136:160, 456:480] = np.array(STEEL) / 255
    col[136:160, 484:508] = np.array(CAST) / 255
    rough[136:160, 484:508], metal[136:160, 484:508] = 0.62, 0.85

    # --- the handle's end cap: black, the CENTRAL barbell mark in white
    n = 48
    Uc, Vc = np.meshgrid((np.arange(n) + 0.5 - n / 2) / CAP_S, (np.arange(n) + 0.5 - n / 2) / CAP_S)
    mark = P.emblem(Uc, Vc, 0.0, 0.0, 0.024)
    cc = np.empty((n, n, 3))
    cc[:] = np.array(BLACK) / 255
    cc[mark] = np.array(WHITE) / 255
    x0, y0 = CAP_C[0] - n // 2, CAP_C[1] - n // 2
    col[y0:y0 + n, x0:x0 + n] = cc
    rough[y0:y0 + n, x0:x0 + n], metal[y0:y0 + n, x0:x0 + n] = 0.4, 0.0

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
    return images


# ---------------------------------------------------------------- the shape
def _shell(bm, zone_layer, build):
    """One closed shell: `build` adds faces and returns [(face, zone)]; its faces are turned outward together."""
    made = build()
    faces = [f for f, _z in made]
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    for f, z in made:
        f[zone_layer] = z


def _body(bm, x0, length, bore):
    """The wheel and the six-sided body: one closed ring-shaped solid."""
    W, L = WHEEL_W, length
    k = (FLAT - BODY_CH) / FLAT
    # (x, radius or None for the six-sided outline, its scale, zone of the face TO the next ring)
    rings = [
        (0.0, bore, 1.0, Z_STEEL),            # back face (against the plates)
        (0.0, WHEEL_R - CH, 1.0, Z_STEEL),
        (CH, WHEEL_R, 1.0, Z_KNURL),          # the knurled rim
        (W - CH, WHEEL_R, 1.0, Z_STEEL),
        (W, WHEEL_R - CH, 1.0, Z_STEEL),      # the wheel's front shoulder, down to the body
        (W, None, 1.0, Z_CAST),               # the body's six sides
        (L - BODY_CH, None, 1.0, Z_CAST),     # its front chamfer
        (L, None, k, Z_FACE),                 # the front face, in to the label ring
        (L, RING_OUT, 1.0, Z_FACE),           # the label ring
        (L, RING_IN, 1.0, Z_FACE),            # the steel lip
        (L, bore, 1.0, Z_STEEL),              # the bore, back to the start
    ]
    made = []
    verts = []
    for x, rad, scale, _zone in rings:
        row = []
        for j in range(SEG):
            th = 2 * math.pi * j / SEG
            rr = rad if rad is not None else hex_radius(th, FLAT, CORNER) * scale
            row.append(bm.verts.new((x0 + x, rr * math.cos(th), rr * math.sin(th))))
        verts.append(row)
    n = len(rings)
    for i in range(n):
        a, b = verts[i], verts[(i + 1) % n]
        for j in range(SEG):
            q = (j + 1) % SEG
            made.append((bm.faces.new((a[j], a[q], b[q], b[j])), rings[i][3]))
    return made


def _cylinder(bm, p0, p1, radius, seg, side_zone, cap0_zone, cap1_zone):
    p0, p1 = Vector(p0), Vector(p1)
    axis = (p1 - p0).normalized()
    ref = Vector((1, 0, 0)) if abs(axis.x) < 0.9 else Vector((0, 0, 1))
    u = axis.cross(ref).normalized()
    v = axis.cross(u)
    made = []
    r0 = [bm.verts.new(p0 + radius * (math.cos(2 * math.pi * j / seg) * u + math.sin(2 * math.pi * j / seg) * v)) for j in range(seg)]
    r1 = [bm.verts.new(p1 + radius * (math.cos(2 * math.pi * j / seg) * u + math.sin(2 * math.pi * j / seg) * v)) for j in range(seg)]
    for j in range(seg):
        q = (j + 1) % seg
        made.append((bm.faces.new((r0[j], r0[q], r1[q], r1[j])), side_zone))
    made.append((bm.faces.new(r0), cap0_zone))
    made.append((bm.faces.new(list(reversed(r1))), cap1_zone))
    return made


def _sphere(bm, centre, radius, seg, rings, zone):
    centre = Vector(centre)
    made = []
    top = bm.verts.new(centre + Vector((0, 0, radius)))
    bot = bm.verts.new(centre - Vector((0, 0, radius)))
    rows = []
    for i in range(1, rings):
        lat = math.pi * i / rings
        rows.append([bm.verts.new(centre + radius * Vector((math.sin(lat) * math.cos(2 * math.pi * j / seg),
                                                           math.sin(lat) * math.sin(2 * math.pi * j / seg), math.cos(lat))))
                     for j in range(seg)])
    for j in range(seg):
        q = (j + 1) % seg
        made.append((bm.faces.new((top, rows[0][j], rows[0][q])), zone))
        made.append((bm.faces.new((bot, rows[-1][q], rows[-1][j])), zone))
        for a, b in zip(rows, rows[1:]):
            made.append((bm.faces.new((a[j], b[j], b[q], a[q])), zone))
    return made


def build_collar(B, material, x0, length, sleeve_r, tex_dir):
    """The collar at x0 .. x0 + length on the right sleeve (the wheel against the plates). Returns the object."""
    images = bake(B.font, tex_dir)
    mat = material("Steel_Collar_Atlas", images)
    bore = sleeve_r + 0.005
    xm = x0 + WHEEL_W + (length - WHEEL_W) / 2                    # the lever stands on the middle of the body
    bm = bmesh.new()
    zone = bm.faces.layers.int.new("zone")
    _shell(bm, zone, lambda: _body(bm, x0, length, bore))
    _shell(bm, zone, lambda: _cylinder(bm, (xm, 0, FLAT - 0.03), (xm, 0, LEVER_Z), POST_R, 10, Z_STEEL, Z_STEEL, Z_STEEL))
    _shell(bm, zone, lambda: _sphere(bm, (xm, 0, LEVER_Z), ELBOW_R, 10, 6, Z_STEEL))
    _shell(bm, zone, lambda: _cylinder(bm, (xm, 0.0, LEVER_Z), (xm, HANDLE_LEN, LEVER_Z), HANDLE_R, 12, Z_HANDLE, Z_STEEL, Z_CAP))
    obj = B.finish("Collar_Lock", bm, mat)

    mesh = obj.data
    zones = mesh.attributes["zone"].data
    uv = mesh.uv_layers.new(name="UVMap")
    off = obj.location
    rim_len = WHEEL_R * math.pi / 4                               # one 45-degree strip
    for poly in mesh.polygons:
        z = zones[poly.index].value
        centre = poly.center + off
        for li, vi in zip(poly.loop_indices, poly.vertices):
            co = mesh.vertices[vi].co + off
            if z == Z_FACE:
                uv.data[li].uv = ((FACE_PX / 2 + co.y * FACE_S) / TEX, (FACE_PX / 2 + co.z * FACE_S) / TEX)
            elif z == Z_KNURL:
                # the angle is taken next to the face's own middle, so the seam at 360 degrees does not tear
                th_c = math.atan2(centre.z, centre.y) % (2 * math.pi)
                th = th_c + ((math.atan2(co.z, co.y) - th_c + math.pi) % (2 * math.pi) - math.pi)
                around = tri_wave(th * WHEEL_R + 1e-9, rim_len)
                across = co.x - (x0 + CH)
                uv.data[li].uv = ((KN_X0 + 0.5 + across * KN_S) / TEX, (0.5 + around * (KN_H - 1) / rim_len) / TEX)
            elif z == Z_HANDLE:
                ang_c = math.atan2(centre.z - LEVER_Z, centre.x - xm) % (2 * math.pi)
                ang = ang_c + ((math.atan2(co.z - LEVER_Z, co.x - xm) - ang_c + math.pi) % (2 * math.pi) - math.pi)
                quarter = HANDLE_R * math.pi / 2
                across = tri_wave(ang * HANDLE_R + 1e-9, quarter)
                uv.data[li].uv = ((KN_X0 + 0.5 + across * KN_S) / TEX, (0.5 + co.y / HANDLE_LEN * (KN_H - 1)) / TEX)
            elif z == Z_CAP:
                uv.data[li].uv = ((CAP_C[0] + (co.x - xm) * CAP_S) / TEX, (CAP_C[1] + (co.z - LEVER_Z) * CAP_S) / TEX)
            else:
                uv.data[li].uv = CAST_UV if z == Z_CAST else STEEL_UV
    return obj
