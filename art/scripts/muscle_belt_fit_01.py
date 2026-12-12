"""The lever belt fitted to a muscle body (prototype, 2026-12-09; GAME_DESIGN 38.2: muscle bodies only).

    blender -b <rigid muscle preview body.blend> --python art/scripts/muscle_belt_fit_01.py -- <out.blend>

THE METHOD (the first garment of the muscle body's gear): the muscle body has no fixed builds, its shape runs smoothly
with weight class, the three lift levels and fat, so gear cannot be modelled per build as the cartoon gear was. Each
garment is instead ONE design written in the body's own "fit" coordinates and placed on whatever body it is given:

  1. THE FIT OUTLINE: round the torso, at each height, the body's CONVEX outline (grooves between muscles bridged, a
     garment never follows them: memory clothes-are-garments-bodies-untouched) read as a radius at 72 angles.
  2. THE BELT, exactly the approved one (art/scripts/build_cartoon_gear_03.py: memory powerlifting-lever-belt,
     worn-gear-style: a chunky rigid 10 mm lever belt at the navel, uniform height, rounded edges, two stitch rows, red
     suede inside, a steel lever on the front): a stiff straight band. At each angle its inner face is a straight line
     up the belt, as close as it can sit outside the outline over the belt's height; it may lean like a cone, it never
     bends in round a groove (user 2026-11-16: "its okay if something phases through the belt a little bit as long as
     the belt is not curving"). Its HEIGHT and THICKNESS are the same on every body; only its length round the waist
     changes.
  3. It rides on ONE rigid body piece, the UpperTorso (it sits above the waist joint), so it keeps its clearance in
     every pose.

In the game the same numbers come from data blended like the body itself (the outline radii are stored per key shape
and blended with the body's own weights, then the belt's points are generated); this script works from the finished
preview body instead, to judge the look. Run check_models.py on the result before any export.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUT = argv[0] if argv else None
PREFIX = os.environ.get("BELT_BODY", "Skinny")          # (the muscle body's pieces are "Skinny_<Part>" in the previews)

BELT_HEIGHT = 0.55
BELT_CLEAR = float(os.environ.get("BELT_CLEAR", "0.02"))
BELT_SEGMENTS = 40
# (out from the inner face, up from the middle): flat inner face, rounded bulging edges, a stitch channel, flat outer face
BELT_PROFILE = [(0.000, -0.236), (0.012, -0.268), (0.066, -0.279), (0.116, -0.257), (0.126, -0.215), (0.113, -0.172),
                (0.113, 0.172), (0.126, 0.215), (0.116, 0.257), (0.066, 0.279), (0.012, 0.268), (0.000, 0.236)]
BELT_LINING_FACES = {0, 10, 11}
BELT_STITCH_H = 0.172
# How far above the waist joint the belt's middle sits, in class heights (the navel; the joint is 2.76, the narrowest
# waist 3.0-3.1 on the 59 kg body).
# (first try 0.06: on the hips, the band flared like a skirt over the glutes of the trained bodies, lean up to -0.48;
#  0.29 puts it on the navel, where the trunk runs nearly straight)
BELT_ABOVE_WAIST = float(os.environ.get("BELT_ABOVE_WAIST", "0.29"))
BELT_MAX_LEAN = float(os.environ.get("BELT_MAX_LEAN", "0.15"))     # (a stiff band: the cone it may lean into, per stud)
BELT_BONE = os.environ.get("BELT_BONE", "UpperTorso")              # (the rigid piece it rides on: above the waist joint)
K = 72
FRONT = -math.pi / 2                                    # (the body faces -Y in the previews)
BACK = math.pi / 2
COLOURS = {"Outer": (0.035, 0.035, 0.04, 1), "Lining": (0.50, 0.04, 0.05, 1), "Stitch": (0.78, 0.76, 0.70, 1),
           "Lever": (0.24, 0.25, 0.27, 1), "Skin": (0.62, 0.42, 0.30, 1)}


def hull(points):
    """2D convex hull (monotone chain), counter-clockwise."""
    pts = sorted(set((round(x, 5), round(y, 5)) for x, y in points))
    if len(pts) < 3:
        return pts

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lower, upper = [], []
    for p in pts:
        while len(lower) >= 2 and cross(lower[-2], lower[-1], p) <= 0:
            lower.pop()
        lower.append(p)
    for p in reversed(pts):
        while len(upper) >= 2 and cross(upper[-2], upper[-1], p) <= 0:
            upper.pop()
        upper.append(p)
    return lower[:-1] + upper[:-1]


def radial(poly, centre, angles):
    """The polygon's radius from `centre` along each angle (the ray's farthest crossing)."""
    out = []
    n = len(poly)
    for a in angles:
        dx, dy = math.cos(a), math.sin(a)
        best = 0.0
        for i in range(n):
            x1, y1 = poly[i][0] - centre[0], poly[i][1] - centre[1]
            x2, y2 = poly[(i + 1) % n][0] - centre[0], poly[(i + 1) % n][1] - centre[1]
            ex, ey = x2 - x1, y2 - y1
            den = dx * ey - dy * ex
            if abs(den) < 1e-9:
                continue
            t = (x1 * ey - y1 * ex) / den
            u = (x1 * dy - y1 * dx) / den
            if t > 0 and -1e-6 <= u <= 1 + 1e-6:
                best = max(best, t)
        out.append(best)
    return out


def body_points(rig):
    pts = []
    for part in ("LowerTorso", "UpperTorso"):
        o = bpy.data.objects[PREFIX + "_" + part]
        mw = o.matrix_world
        pts += [mw @ v.co - rig.matrix_world.translation for v in o.data.vertices]
    return pts


def belt_shape(rig):
    """(mid height, axis y, angles, a, b): the inner radius at height h from the middle = a[k] + b[k] * h."""
    pts = body_points(rig)
    waist = (rig.matrix_world @ rig.data.bones["UpperTorso"].head_local).z - rig.matrix_world.translation.z
    neck = (rig.matrix_world @ rig.data.bones["Head"].head_local).z - rig.matrix_world.translation.z if "Head" in rig.data.bones else waist / 2.76 * 4.6
    height = waist / 2.76                                 # (the class's height factor)
    mid = waist + BELT_ABOVE_WAIST * height
    angles = [2 * math.pi * k / K for k in range(K)]
    rows = []
    z = mid - 0.24
    while z <= mid + 0.24 + 1e-6:
        sl = [(p.x, p.y) for p in pts if abs(p.z - z) <= 0.03]
        if len(sl) >= 8:
            rows.append((z - mid, hull(sl)))
        z += 0.03
    cy = sum(sum(p[1] for p in h) / len(h) for _, h in rows) / len(rows)
    per_row = [(h, radial(poly, (0.0, cy), angles)) for h, poly in rows]
    slopes = [s * 0.01 for s in range(-int(BELT_MAX_LEAN * 100), int(BELT_MAX_LEAN * 100) + 1)]
    a_of, b_of = [], []
    for k in range(K):
        best = None
        for b in slopes:
            a = max(r[k] - b * h for h, r in per_row)
            cost = sum(a + b * h - r[k] for h, r in per_row)
            if best is None or cost < best[0]:
                best = (cost, a, b)
        a_of.append(best[1])
        b_of.append(best[2])
    b_s = [sum(b_of[(k + d) % K] for d in range(-4, 5)) / 9 for k in range(K)]
    a_s = [sum(a_of[(k + d) % K] for d in range(-3, 4)) / 7 for k in range(K)]
    a_s = [max(a_s[k], max(r[k] - b_s[k] * h for h, r in per_row)) for k in range(K)]
    # mirror-even (memory bodies-always-even): the left half's numbers on both sides
    for k in range(K):
        m = (K // 2 - k) % K                              # the angle mirrored in x
        a_s[k] = a_s[m] = max(a_s[k], a_s[m])
        b_s[k] = b_s[m] = (b_s[k] + b_s[m]) / 2
    girth = sum(a_s) / K * 2 * math.pi
    print("BELT SHAPE %s: mid %.3f, axis y %.3f, radius front %.3f side %.3f back %.3f, lean front %.2f back %.2f, girth %.2f"
          % (bpy.path.basename(bpy.data.filepath), mid, cy, a_s[K * 3 // 4], a_s[0], a_s[K // 4], b_s[K * 3 // 4],
             b_s[K // 4], girth))
    return mid, cy, angles, a_s, b_s


def interp(values, angle):
    n = len(values)
    f = (angle / (2 * math.pi)) % 1.0 * n
    i = int(f) % n
    t = f - int(f)
    return values[i] * (1 - t) + values[(i + 1) % n] * t


def belt_point(shape, angle, h, n):
    mid, cy, _angles, a_s, b_s = shape
    a, b = interp(a_s, angle), interp(b_s, angle)
    k = 1.0 / math.sqrt(1 + b * b)
    r = a + b * h + BELT_CLEAR + n * k
    return Vector((math.cos(angle) * r, cy + math.sin(angle) * r, mid + h - n * b * k))


def mesh_from(name, verts, faces, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    for p in me.polygons:
        p.use_smooth = smooth
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def outward(o, centre):
    """Every face turned away from the belt's axis (one-sided faces: CLAUDE.md, 3D Models)."""
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for f in bm.faces:
        c = f.calc_center_median()
        d = Vector((c.x - centre.x, c.y - centre.y, 0))
        if f.normal.dot(d) < 0:
            f.normal_flip()
    bm.to_mesh(o.data)
    bm.free()


def recalc(o):
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(o.data)
    bm.free()


def material(key):
    name = "MuscleBelt_" + key
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.diffuse_color = COLOURS[key]
        m.use_backface_culling = True
        m.use_nodes = True
        bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        bsdf.inputs["Base Color"].default_value = COLOURS[key]
        bsdf.inputs["Roughness"].default_value = 0.35 if key == "Lever" else 0.8
        if key == "Lever":
            bsdf.inputs["Metallic"].default_value = 0.9
    return m


def box(bm, centre, ax, ay, az, size):
    hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
    vs = [bm.verts.new(centre + ax * sx * hx + ay * sy * hy + az * sz * hz)
          for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    for idx in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        bm.faces.new([vs[i] for i in idx])


# ---------------------------------------------------------------- the one-to-one lever belt
# (user 2026-12-09, on the first fit: "It sits right, just look back at my belt references, or search up SBD apparel
#  belts, and make a one to one belt for our game, opitmize it, always optimize everything")
# The real belt (the maker's page, read 2026-12-09: "13mm thickness and 10cm in width. Black oiled leather finish with
# a red suede interior"; the lever and the strap measured from the user's photos 2026-11-29 in belt heights H,
# art/scripts/build_premium_lever_belt_01.py and memory powerlifting-lever-belt):
#   ONE strap going once round and overlapping itself at the front: the end with the holes (B) runs under, the
#   buckle's end (A) lies over it and stops square under the middle of the buckle. Double stitching along both edges.
#   Two rows of holes on B (0.22 H above and 0.165 H below the middle, 0.08 H across, 0.2 H apart) up to the lever.
#   The lever, gunmetal, three rigid steel pieces: base plate 0..0.76 H with a raised border and an oval badge
#   (CENTRAL: memory gear-brand-central); lever body 0.73..1.52 H; arm 1.04..1.92 H lying on it, rounded end, with a
#   raised finger tab 1.04..1.42 H.
# Sizes: 10 cm against a trunk of about 0.55 m from hip to neck, on a body whose hip-to-neck is 2.3 studs: H = 0.44;
# 13 mm thick = 0.057. (The cartoon belt was 0.55 x 0.12, twice as thick as the real one.)
H = float(os.environ.get("BELT_H", "0.44"))
T = float(os.environ.get("BELT_T", "0.057"))
SEG = int(os.environ.get("BELT_SEG", "36"))               # rings round the waist (a stiff band: 10 degrees each)
CHAMFER = 0.012
SUEDE = 0.30                                              # the suede's share of the thickness, seen on the edges
U_LEFT = -0.96                                            # the buckle's left end, in H from the front's middle
U_TIP = U_LEFT + 0.835                                    # end A's square tip
RAMP = 0.55                                               # radians over which end A climbs onto end B (a soft bulge)
U_UNDER = U_LEFT - 0.32                                   # end B's end, hidden under A
COLOURS.update({"Outer": (0.022, 0.022, 0.025, 1), "Lining": (0.45, 0.02, 0.03, 1), "Stitch": (0.045, 0.043, 0.041, 1),
                "Lever": (0.15, 0.155, 0.16, 1), "Bright": (0.80, 0.81, 0.82, 1), "Hole": (0.012, 0.010, 0.010, 1),
                "Badge": (0.03, 0.03, 0.032, 1)})


def build_belt(rig):
    shape = belt_shape(rig)
    mid, cy = shape[0], shape[1]
    centre = Vector((0, cy, mid))
    r_front = interp(shape[3], FRONT) + BELT_CLEAR + T

    # Distances along the strap are true lengths on its outer face, measured from the front's middle: a waist is not a
    # circle, and on a fixed radius the buckle's pieces drifted apart toward the sides (59 kg: a 0.04 gap between the
    # base plate and the lever body).
    STEPS = 720
    table = [(0.0, FRONT)]
    for sign in (1, -1):
        length, prev = 0.0, belt_point(shape, FRONT, 0.0, T)
        for i in range(1, STEPS // 2 + 1):
            a = FRONT + sign * 2 * math.pi * i / STEPS
            q = belt_point(shape, a, 0.0, T)
            length += (q - prev).length
            prev = q
            table.append((sign * length, a))
    table.sort()

    def ang(u):
        """The angle of a spot `u` belt heights along the strap from the front's middle (toward the wearer's left)."""
        d = u * H
        lo, hi = 0, len(table) - 1
        while hi - lo > 1:
            m = (lo + hi) // 2
            if table[m][0] <= d:
                lo = m
            else:
                hi = m
        (d0, a0_), (d1, a1_) = table[lo], table[hi]
        return a0_ + (a1_ - a0_) * (d - d0) / max(d1 - d0, 1e-9)

    def frame(a_c):
        """The strap's own directions at angle a_c: along it, and straight out of its face (not out from the body's
        middle: off the front and the sides of an oval waist those differ, and a plate set on the wrong one digs in
        at one end)."""
        t = belt_point(shape, a_c + 0.02, 0.0, T) - belt_point(shape, a_c - 0.02, 0.0, T)
        t.z = 0.0
        t.normalize()
        return t, t.cross(Vector((0, 0, 1)))

    def rise(a):
        """How far the strap stands off its first pass: 0 until it comes round to lie over its own end."""
        top = ang(U_UNDER) + 2 * math.pi
        if a <= top - RAMP:
            return 0.0
        if a >= top:
            return T + 0.003
        k = (a - (top - RAMP)) / RAMP
        return (T + 0.003) * k * k * (3 - 2 * k)

    def at(a, h, n):
        """A point `n` out from the strap's inner face at angle a, h up from the belt's middle."""
        return belt_point(shape, a, h, n + rise(a))

    h0 = H / 2
    s_n = T * SUEDE
    profile = [(0.0, -h0), (s_n, -h0), (T - CHAMFER, -h0), (T, -h0 + CHAMFER), (T, h0 - CHAMFER), (T - CHAMFER, h0),
               (s_n, h0), (0.0, h0)]
    lining_faces = {0, 6, 7}                              # (the suede: the inner face and its edge top and bottom)
    a0, a1 = ang(U_UNDER), ang(U_TIP) + 2 * math.pi
    count = max(8, int(round(SEG * (a1 - a0) / (2 * math.pi)))) + 1
    P = len(profile)
    verts, outer_f, lining_f = [], [], []
    for i in range(count):
        a = a0 + (a1 - a0) * i / (count - 1)
        verts += [at(a, h, n) for (n, h) in profile]
    for i in range(count - 1):
        for k in range(P):
            f = (i * P + k, i * P + (k + 1) % P, (i + 1) * P + (k + 1) % P, (i + 1) * P + k)
            (lining_f if k in lining_faces else outer_f).append(f)
    last = (count - 1) * P
    outer_f.append(tuple(last + k for k in range(P)))     # end A's square tip (end B's is hidden under A: left open)
    pieces = {}
    band = mesh_from("tmp_band", verts, outer_f + lining_f)
    recalc(band)
    n_outer = len(outer_f)
    for key, keep in (("Outer", lambda i: i < n_outer), ("Lining", lambda i: i >= n_outer)):
        o = band.copy()
        o.data = band.data.copy()
        o.name = PREFIX + "_MuscleBelt" + key
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.index)], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bm.to_mesh(o.data)
        bm.free()
        for poly in o.data.polygons:
            poly.use_smooth = True
        o.data.set_sharp_from_angle(angle=math.radians(35))      # (round the waist smooth, the strap's edges crisp)
        pieces[key] = o
    bpy.data.objects.remove(band, do_unlink=True)

    # double stitching along both edges: four fine raised lines on the outer face (one quad per ring: on every other
    # ring the straight line between its points sank into the strap and showed as dashes)
    sv, sf = [], []
    rows = (h0 - 0.045, h0 - 0.075, -h0 + 0.045, -h0 + 0.075)
    step = 1
    idx = list(range(0, count, step))
    if idx[-1] != count - 1:
        idx.append(count - 1)
    for row in rows:
        base = len(sv)
        for i in idx:
            a = a0 + (a1 - a0) * i / (count - 1)
            sv.append(at(a, row - 0.006, T + 0.004))
            sv.append(at(a, row + 0.006, T + 0.004))
        for q in range(len(idx) - 1):
            sf.append((base + 2 * q, base + 2 * q + 2, base + 2 * q + 3, base + 2 * q + 1))
    o = mesh_from(PREFIX + "_MuscleBeltStitch", sv, sf, smooth=False)
    outward(o, centre)
    pieces["Stitch"] = o

    # the holes: two rows on end B past the lever (dark six-sided dots just proud of the leather)
    hv, hf = [], []
    for row_h, first in ((0.22 * H, 1.62), (-0.165 * H, 2.02)):
        u = first
        while u <= 3.45:
            a_c = ang(U_LEFT + u)
            c = at(a_c, row_h, T + 0.006)
            tangent = frame(a_c)[0]
            base = len(hv)
            hv.append(c)
            for k in range(6):
                t = 2 * math.pi * k / 6
                hv.append(c + tangent * (0.04 * H * math.cos(t)) + Vector((0, 0, 0.04 * H * math.sin(t))))
            for k in range(6):
                hf.append((base, base + 1 + k, base + 1 + (k + 1) % 6))
            u += 0.2
    o = mesh_from(PREFIX + "_MuscleBeltHoles", hv, hf, smooth=False)
    outward(o, centre)
    pieces["Hole"] = o

    # the lever: three rigid flat steel pieces, each lying on the strap at its own middle (steel does not bend)
    bm = bmesh.new()
    bright = bmesh.new()

    def plate(target, u0, u1, hh0, hh1, n0, thick, round_end=False):
        um = (u0 + u1) / 2
        a_c = ang(U_LEFT + um)
        tangent, out = frame(a_c)
        up = Vector((0, 0, 1))
        # on end A's surface (the strap's second pass). A flat plate on a round strap: its face stands the full
        # thickness off the strap at its middle, and its back reaches down as far as the strap curves away under
        # its ends, so no end hangs in the air and the strap never shows through the face (59 kg trained, whose
        # waist is the tightest curve, when the plate was let in instead)
        sag = ((u1 - u0) * H / 2) ** 2 / (2 * r_front) if n0 == 0.0 else 0.0
        base = belt_point(shape, a_c, 0.0, T + (T + 0.003) + n0)
        c = base + out * ((thick - sag) / 2) + up * ((hh0 + hh1) / 2 * H)
        box(target, c, tangent, out, up, ((u1 - u0) * H, thick + sag, (hh0 - hh1) * H))
        if round_end:
            # a rounded end: a half-hexagon cap on the right
            e = c + tangent * ((u1 - u0) * H / 2)
            half = (hh0 - hh1) * H / 2
            vs = []
            for sn in (-1, 1):
                for k in range(7):
                    t = -math.pi / 2 + math.pi * k / 6
                    vs.append(target.verts.new(e + tangent * (half * 0.55 * math.cos(t)) + up * (half * math.sin(t)) + out * (sn * thick / 2)))
            for k in range(6):
                target.faces.new((vs[k], vs[k + 1], vs[7 + k + 1], vs[7 + k]))
            target.faces.new(vs[6::-1])
            target.faces.new(vs[7:])
        return a_c, c, tangent, out, up

    plate(bm, 0.00, 0.76, 0.30, -0.33, 0.0, 0.022)                       # base plate
    for (u0, u1, hh0, hh1) in ((0.00, 0.76, 0.30, 0.245), (0.00, 0.76, -0.275, -0.33), (0.00, 0.055, 0.245, -0.275)):
        plate(bm, u0, u1, hh0, hh1, 0.022, 0.012)                        # its raised border (open on the right)
    plate(bm, 0.73, 1.52, 0.27, -0.33, 0.0, 0.055)                       # lever body
    plate(bm, 1.04, 1.86, 0.15, -0.235, 0.055, 0.026, round_end=True)    # arm, lying on the body, rounded end
    plate(bm, 1.10, 1.42, 0.05, -0.13, 0.081, 0.014)                     # finger tab
    # the oval badge on the base plate: a bright rim round a dark face (the CENTRAL logo goes on that face as the
    # game's logo decal)
    um = 0.40
    a_c = ang(U_LEFT + um)
    tangent, out = frame(a_c)
    up = Vector((0, 0, 1))
    c = belt_point(shape, a_c, 0.0, T + (T + 0.003) + 0.022) + up * (-0.015 * H)
    badge = bmesh.new()
    for target, scale, lift in ((bright, 1.0, 0.006), (badge, 0.74, 0.010)):
        ring = [target.verts.new(c + out * lift + tangent * (0.27 * H * scale * math.cos(2 * math.pi * k / 12))
                                 + up * (0.135 * H * scale * math.sin(2 * math.pi * k / 12))) for k in range(12)]
        target.faces.new(ring)
    c = c + out * 0.010
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # (the badge's two flat ovals are wound to face out as built: a lone flat face has no inside for a recalculation
    #  to go by, and it turned some of them to face the body, where they do not draw)
    for key, b in (("Lever", bm), ("Bright", bright), ("Badge", badge)):
        me = bpy.data.meshes.new("tmp")
        b.to_mesh(me)
        b.free()
        o = bpy.data.objects.new(PREFIX + "_MuscleBelt" + key, me)
        bpy.context.scene.collection.objects.link(o)
        for poly in o.data.polygons:
            poly.use_smooth = False
        pieces[key] = o
    # preview only (never exported): the badge's word, so the picture shows what the decal will say
    if os.environ.get("BELT_PREVIEW_TEXT", "1") == "1":
        cu = bpy.data.curves.new("BeltBadgeText", "FONT")
        cu.body = "CENTRAL"
        cu.align_x, cu.align_y = "CENTER", "CENTER"
        cu.size = 0.033 * H / 0.44
        t = bpy.data.objects.new(PREFIX + "_MuscleBeltPreviewText", cu)
        bpy.context.scene.collection.objects.link(t)
        from mathutils import Matrix
        m = Matrix((tangent, up, out)).transposed().to_4x4()
        m.translation = c + out * 0.004
        t.matrix_world = m
        tm = bpy.data.materials.new("MuscleBelt_Text")
        tm.diffuse_color = (0.92, 0.92, 0.92, 1)
        cu.materials.append(tm)
        pieces["PreviewText"] = t

    tris = 0
    for key, o in pieces.items():
        if key != "PreviewText":
            o.data.materials.clear()
            o.data.materials.append(material(key))
            o.matrix_world = rig.matrix_world.copy()
        else:
            o.matrix_world = rig.matrix_world @ o.matrix_world
        world = o.matrix_world.copy()
        o.parent = rig
        o.parent_type = "BONE"
        o.parent_bone = BELT_BONE
        o.matrix_world = world
        o.hide_render = False
        if key != "PreviewText":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("BELT BUILT: %d triangles in %d pieces (the preview word not counted: it is a decal in the game)" % (tris, len(pieces) - (1 if "PreviewText" in pieces else 0)))
    worst = 0.0
    for p in body_points(rig):
        h = p.z - mid
        if abs(h) <= H / 2:
            a_p = math.atan2(p.y - cy, p.x)
            a, b = interp(shape[3], a_p), interp(shape[4], a_p)
            worst = max(worst, math.hypot(p.x, p.y - cy) - (a + b * h + BELT_CLEAR))
    print("BELT CLEARANCE: body through the inner face at most %.3f (negative = clear everywhere)" % worst)
    return pieces


rig = bpy.data.objects[PREFIX + "Rig"]
rig.data.pose_position = "REST"
bpy.context.view_layer.update()
build_belt(rig)
rig.data.pose_position = "POSE"
if OUT:
    bpy.ops.wm.save_as_mainfile(filepath=OUT, check_existing=False)
    print("SAVED", OUT)
