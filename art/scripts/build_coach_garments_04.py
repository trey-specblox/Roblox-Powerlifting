# The coaches' clothes, VERSION 04 (2026-12-01), on the APPROVED coach bodies (CoachBodies_02_Rigged.blend: the user
# rejected the v03 rebuilt bodies - "Look at the old models how the body and legs actually blend together smoothly" -
# and the v02/v03 clothes: "it looks like you just placed the clothes on the models and not made the clothes fit the
# model ... skin tight and pulled, stretched and torn").
#
# WHY A NEW METHOD: v02/v03 made every garment as a thin copy of the skin (an offset of the body surface), so the cloth
# followed every muscle groove, sank into dips and tore where the body's parts meet. Real clothes do not: fabric spans
# the hollows and hangs from the widest point above it. So here every garment is a GARMENT SHAPE of its own:
#   - a "tube" along a line (the torso's vertical, a bone): the body is measured round that line by rays from outside
#     (the OUTERMOST skin at every height and angle, so grooves are bridged), smoothed over the muscles (a rolling max,
#     then a blur), HUNG (below the widest point the cloth falls straight instead of following the body back in), eased
#     (stands off the skin by the garment's looseness) and kept clear of the arms;
#   - the cloth is a constant-thickness shell of that shape, cut by clean planes and curves (hems, cuffs, neck, armholes),
#     so the openings show a real hem with the hollow inside, never a torn label edge;
#   - a garment is never closer than MIN_GAP to the skin it covers (it is built from the outermost skin + ease), so the
#     body cannot show through it at rest.
# Skin weights come from the body parts under each region (torso panel from the torso, sleeves from the arms, blended
# across the shoulder), so sleeves follow the arms instead of dragging the shirt.
#   blender -b art/blender/CoachBodies_02_Rigged.blend --python art/scripts/build_coach_garments_04.py
# Writes art/blender/CoachDressed_04.blend ("<Coach>_<Item>__<Part>"). GARMENTS_ONLY=Owner,Sumo builds only those
# coaches (the others are left undressed in that file).
import math
import os

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from mathutils.interpolate import poly_3d_calc

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
OUT = os.environ.get("GARMENTS_OUT", os.path.join(ROOT, "art", "blender", "CoachDressed_04.blend"))
HL = {"__name__": "hands_lib", "CARTOON_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_hands_04.py")).read(), HL)
mesh_field, smin = HL["mesh_field"], HL["smin"]
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")
ONLY = [c for c in os.environ.get("GARMENTS_ONLY", "").split(",") if c]

BLACK, WHITE, RED, DARK, STEEL = (24, 24, 27), (240, 240, 240), (205, 30, 36), (50, 50, 55), (175, 178, 184)
COL = {"Owner": (26, 26, 30), "Squatavious": (250, 206, 36), "Benchamin": (226, 46, 56), "Sumo": (40, 110, 230)}
MIN_GAP = 0.03          # cloth never nearer the skin it covers than this (studs)
THICK = 0.06            # fabric thickness (thin rims fray when the triangle count is cut)
DEPTH = 0.22            # how far the hollow inside a garment reaches in from an opening (beyond: solid, hidden)
ARMS = ["LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm", "LeftHand", "RightHand"]


def log(*a):
    print("[Garments04]", *a, flush=True)


def smax(a, b, k):
    return -smin(-a, -b, k)


def mat(name, rgb):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.diffuse_color = tuple(((c / 255.0) ** 2.2) for c in rgb) + (1.0,)
    return m


def names(coach, parts):
    return ["%s_%s" % (coach, p) for p in parts]


def bvh(objs):
    verts, faces = [], []
    for o in objs:
        base = len(verts)
        verts += [v.co.copy() for v in o.data.vertices]
        faces += [tuple(base + i for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(verts, faces)


def zband(P, z0, z1, k=0.02):
    return smax(z0 - P[:, 2], P[:, 2] - z1, k)


def ellipsoid(P, c, r):
    q = (P - np.asarray(c, np.float32)) / np.asarray(r, np.float32)
    return (np.linalg.norm(q, axis=1) - 1.0) * float(min(r))


def shell(outer, inner):
    """Cloth between an outer solid and the hollow inside it (both signed distances, - inside)."""
    return np.maximum(outer, -inner)


# ------------------------------------------------------------------------------------------------- tables
def _roll_max(a, half, axis, circular):
    out = a.copy()
    for k in range(1, half + 1):
        for s in (k, -k):
            if circular:
                b = np.roll(a, s, axis=axis)
            else:
                b = np.roll(a, s, axis=axis)
                idx = [slice(None)] * a.ndim
                if s > 0:
                    idx[axis] = slice(0, s)
                    b[tuple(idx)] = a[tuple(idx)]
                else:
                    idx[axis] = slice(s, None)
                    b[tuple(idx)] = a[tuple(idx)]
            out = np.maximum(out, b)
    return out


def _blur(a, sigma, axis, circular):
    if sigma < 0.3:
        return a
    half = int(math.ceil(sigma * 2.5))
    w = np.exp(-0.5 * (np.arange(-half, half + 1) / sigma) ** 2)
    w /= w.sum()
    out = np.zeros_like(a)
    n = a.shape[axis]
    for k, wk in zip(range(-half, half + 1), w):
        if circular:
            out += wk * np.roll(a, k, axis=axis)
        else:
            idx = np.clip(np.arange(n) - k, 0, n - 1)
            out += wk * np.take(a, idx, axis=axis)
    return out


def _fill(R):
    R = R.copy()
    for _ in range(400):
        bad = np.isnan(R)
        if not bad.any():
            break
        acc = np.zeros_like(R)
        cnt = np.zeros_like(R)
        for ax, circ in ((0, False), (1, True)):
            for s in (1, -1):
                b = np.roll(R, s, axis=ax)
                if not circ:
                    if s > 0:
                        b[0] = np.nan
                    else:
                        b[-1] = np.nan
                ok = ~np.isnan(b)
                acc[ok] += b[ok]
                cnt[ok] += 1
        fix = bad & (cnt > 0)
        R[fix] = acc[fix] / cnt[fix]
    return R


class Tube:
    """A garment's shape round a line p0 -> p1 (t = 0..1 along it, angle 0 = towards `front`)."""

    def __init__(self, coach, parts, p0, p1, avoid=(), planes=(), nth=96, step=0.025, front=(0.0, -1.0, 0.0), far=4.0):
        self.p0, p1 = np.array(p0, float), np.array(p1, float)
        ax = p1 - self.p0
        self.L = float(np.linalg.norm(ax))
        self.u = ax / self.L
        f = np.array(front, float)
        e1 = f - self.u * f.dot(self.u)
        self.e1 = e1 / np.linalg.norm(e1)
        self.e2 = np.cross(self.u, self.e1)
        nt = max(8, int(round(self.L / step)) + 1)
        self.ts = np.linspace(0.0, 1.0, nt)
        self.ths = -np.pi + np.arange(nth) * 2 * np.pi / nth
        self.dth = 2 * np.pi / nth
        tree = bvh([bpy.data.objects[n] for n in names(coach, parts) if n in bpy.data.objects])
        atree = bvh([bpy.data.objects[n] for n in names(coach, avoid) if n in bpy.data.objects]) if avoid else None
        R = np.full((nt, nth), np.nan)
        A = np.full((nt, nth), np.inf)
        dirs = [math.cos(th) * self.e1 + math.sin(th) * self.e2 for th in self.ths]
        for i, t in enumerate(self.ts):
            c = self.p0 + ax * t
            for j, d in enumerate(dirs):
                hit = tree.ray_cast(Vector(c + d * far), Vector(-d), far)
                if hit[0] is not None and far - hit[3] > 0.03:
                    R[i, j] = far - hit[3]
                if atree is not None:
                    h2 = atree.ray_cast(Vector(c), Vector(d), far)
                    if h2[0] is not None:
                        A[i, j] = h2[3]
                for n, off, gap in planes:           # keep n.p >= off + gap
                    nd = float(np.dot(n, d))
                    if nd < -1e-6:
                        A[i, j] = min(A[i, j], (off + gap - float(np.dot(n, c))) / nd)
        pts = np.array([v.co[:] for o in [bpy.data.objects[n] for n in names(coach, parts) if n in bpy.data.objects]
                        for v in o.data.vertices], float)
        if len(pts):
            v = pts - self.p0
            tv = (v @ self.u) / self.L
            q = v - np.outer(v @ self.u, self.u)
            rv = np.sqrt((q @ self.e1) ** 2 + (q @ self.e2) ** 2)
            thv = np.arctan2(q @ self.e2, q @ self.e1)
            fi = tv * (nt - 1)
            fj = (thv + np.pi) / self.dth
            ok = (fi > 2) & (fi < nt - 3)                    # (inside the tube: not the caps over its ends)
            for di in (0, 1):
                for dj in (0, 1):
                    ii = np.clip(np.floor(fi).astype(int) + di, 0, nt - 1)
                    jj = (np.floor(fj).astype(int) + dj) % nth
                    for a_, b_, r_ in zip(ii[ok], jj[ok], rv[ok]):
                        if not np.isnan(R[a_, b_]) and R[a_, b_] < r_ < R[a_, b_] + 0.12:   # small misses only
                            R[a_, b_] = r_
        self.bt0, self.bt1, self.blen = 0.0, 1.0, self.L      # (arm tubes: t along the BONE, see arm_tube)
        self.valid = ~np.isnan(R)
        self.R = _fill(R)
        self.A = A
        self.G = None

    def shape(self, ease, close=0.12, hang_from=None, hang_dir=-1, slope=0.0, drape=1.0, sides=0.0, gap=0.035, smooth=1.5):
        """The garment's shape round the body: the body's outermost skin with grooves up to `close` (studs) bridged
        (a closing: grown then shrunk, so it never gets taller or wider than the body), then HUNG from t=hang_from
        towards smaller t (hang_dir -1) or larger t (+1), narrowing by `slope` per stud - fully at the front and back
        (drape), `sides` as much at the sides - and kept `gap` clear of the avoided parts. `ease` (how far the cloth
        stands off) is applied along the surface's normal when it is evaluated (sdf), so tops of shoulders are not
        lifted into shelves."""
        R = self.R
        rm = max(float(np.mean(R)), 0.15)
        nt = len(self.ts)
        dt_len = self.L / (nt - 1)
        hth = max(1, int(round(close / rm / self.dth / 2)))
        hz = max(1, int(round(close / dt_len / 2)))
        G = _roll_max(_roll_max(R, hth, 1, True), hz, 0, False)
        G = -_roll_max(_roll_max(-G, hth, 1, True), hz, 0, False)          # (closing: back to the body's size)
        G = _blur(_blur(G, 1.2, 1, True), 1.0, 0, False)
        G = np.maximum(G, R)
        if hang_from is not None:
            H = G.copy()
            i0 = int(round(np.clip(hang_from, 0, 1) * (nt - 1)))
            rng = range(i0 - 1, -1, -1) if hang_dir < 0 else range(i0 + 1, nt)
            prev = i0
            for i in rng:
                H[i] = np.maximum(H[i], H[prev] - slope * dt_len)
                prev = i
            c2 = np.cos(self.ths) ** 2
            w = (drape * c2 + sides * (1 - c2))[None, :]
            G = G + w * (H - G)
        G = np.minimum(G, self.A - gap - ease)
        G = np.maximum(G, R)
        G = _blur(_blur(G, smooth, 1, True), smooth * 0.7, 0, False)
        G = np.maximum(G, R)
        self.G, self.ease = G, ease
        self.Gs = np.gradient(G, axis=0) / dt_len
        self.Gth = (np.roll(G, -1, axis=1) - np.roll(G, 1, axis=1)) / (2 * self.dth)
        return self

    def radius(self, z_t, th, is_z=True):
        """The garment's outer radius (with its ease) at a height (vertical tubes) or t, and angles th."""
        th = np.asarray(th, float)
        t = (float(z_t) - self.p0[2]) / self.L if is_z else float(z_t)
        return self._interp(self.G, np.full(th.shape, t), th) + self.ease

    def coords(self, P):
        v = P.astype(np.float64) - self.p0
        s = v @ self.u
        q = v - np.outer(s, self.u)
        x1, x2 = q @ self.e1, q @ self.e2
        return s / self.L, np.sqrt(x1 * x1 + x2 * x2), np.arctan2(x2, x1)

    def _interp(self, tab, t, th):
        nt, nth = tab.shape
        fi = np.clip(t, 0.0, 1.0) * (nt - 1)
        i0 = np.minimum(np.floor(fi).astype(np.int64), nt - 2)
        ft = fi - i0
        fj = (th + np.pi) / self.dth
        j0f = np.floor(fj)
        fth = fj - j0f
        j0 = j0f.astype(np.int64) % nth
        j1 = (j0 + 1) % nth
        a = tab[i0, j0] * (1 - fth) + tab[i0, j1] * fth
        b = tab[i0 + 1, j0] * (1 - fth) + tab[i0 + 1, j1] * fth
        return a * (1 - ft) + b * ft

    def sdf(self, P, offset=0.0):
        t, rho, th = self.coords(P)
        g = self._interp(self.G, t, th)
        gs = self._interp(self.Gs, t, th)
        gth = self._interp(self.Gth, t, th) / np.maximum(rho, 0.08)
        return ((rho - g) / np.sqrt(1.0 + gs * gs + gth * gth) - (self.ease + offset)).astype(np.float32)

    def t(self, P):
        return ((P.astype(np.float64) - self.p0) @ self.u / self.L).astype(np.float32)

    def bt(self, P):
        """t along the bone this tube was made from (arm tubes), else the tube's own t."""
        return self.bt0 + self.t(P) * (self.bt1 - self.bt0)

    def angle(self, P):
        return self.coords(P)[2].astype(np.float32)

    def angle_of(self, vec):
        v = np.array(vec, float)
        return math.atan2(float(v @ self.e2), float(v @ self.e1))

    def clearance(self, coach, parts):
        """How far the skin of these parts is inside the garment shape (negative = inside, as it must be)."""
        pts = np.array([v.co[:] for n in names(coach, parts) if n in bpy.data.objects for v in bpy.data.objects[n].data.vertices])
        t = self.t(pts)
        keep = (t > 0.02) & (t < 0.98)
        if not keep.any():
            return np.array([-1.0]), np.zeros((1, 3))
        return self.sdf(pts[keep]), pts[keep]


def chunked(fn):
    def run(P):
        out = np.empty(len(P), np.float32)
        for i in range(0, len(P), 1500000):
            out[i:i + 1500000] = fn(P[i:i + 1500000])
        return out
    return run


def ang_band(T, P, centre, half):
    d = np.angle(np.exp(1j * (T.angle(P) - centre)))
    return (np.abs(d) - half) * np.maximum(T.coords(P)[1], 0.1)


# ------------------------------------------------------------------------------------------------- weights + pieces
class WeightSource:
    def __init__(self, coach, parts, keep=None):
        """keep: only these bones' weights (renormalised), e.g. a sleeve takes only its arm's bones, never the torso's
        share the arm's skin has near the armpit (that share made the sleeves hang like bat wings with the arms up)."""
        if isinstance(parts, tuple):
            parts, keep = parts
        self.keep = set(keep) if keep else None
        self.objs = [bpy.data.objects[n] for n in names(coach, parts) if n in bpy.data.objects]
        verts, faces, self.fverts, self.vw = [], [], [], []
        for o in self.objs:
            base = len(verts)
            gname = {g.index: g.name for g in o.vertex_groups}
            for v in o.data.vertices:
                verts.append(v.co.copy())
                self.vw.append({gname[g.group]: g.weight for g in v.groups if g.weight > 0})
            for p in o.data.polygons:
                faces.append(tuple(base + i for i in p.vertices))
        self.verts = verts
        self.faces = faces
        self.tree = BVHTree.FromPolygons(verts, faces)

    def at(self, co):
        loc, nrm, fi, d = self.tree.find_nearest(co)
        f = self.faces[fi]
        bw = poly_3d_calc([self.verts[i] for i in f], loc)
        out = {}
        for i, b in zip(f, bw):
            for g, w in self.vw[i].items():
                if self.keep is None or g in self.keep:
                    out[g] = out.get(g, 0.0) + w * b
        if self.keep is not None and not out:
            out = {sorted(self.keep)[0]: 1.0}
        return out


def assign_weights(o, sources, mix=None):
    P = np.array([v.co[:] for v in o.data.vertices], np.float32)
    M = np.ones((len(P), 1), np.float32) if mix is None else mix(P)
    groups = {}
    for vi, v in enumerate(o.data.vertices):
        acc = {}
        for k, src in enumerate(sources):
            if M[vi, k] <= 1e-3:
                continue
            for g, w in src.at(v.co).items():
                acc[g] = acc.get(g, 0.0) + w * float(M[vi, k])
        tot = sum(acc.values()) or 1.0
        for g, w in acc.items():
            if g not in groups:
                groups[g] = o.vertex_groups.get(g) or o.vertex_groups.new(name=g)
            groups[g].add([vi], w / tot, "REPLACE")


def clean(o, min_faces=40):
    bm = bmesh.new()
    bm.from_mesh(o.data)

    def islands():
        seen, out = set(), []
        for f in bm.faces:
            if f.index in seen:
                continue
            stack, isl = [f], []
            seen.add(f.index)
            while stack:
                g = stack.pop()
                isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h.index not in seen:
                            seen.add(h.index)
                            stack.append(h)
            out.append(isl)
        return out
    bm.faces.ensure_lookup_table()
    drop = [f for isl in islands() if len(isl) < min_faces for f in isl]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.faces.ensure_lookup_table()
    for isl in islands():
        vol = 0.0
        for g in isl:
            vs = g.verts
            for i in range(1, len(vs) - 1):
                vol += vs[0].co.dot(vs[i].co.cross(vs[i + 1].co))
        if vol < 0:
            bmesh.ops.reverse_faces(bm, faces=isl)
    bm.to_mesh(o.data)
    bm.free()


made = []


def blurred_field(fn, lo, hi, sigma, vox=0.02, clipv=0.4):
    """fn sampled on a grid round lo..hi and smoothed with a 3D Gaussian (sigma, studs): cloth goes smoothly over the
    body's muscles instead of copying them. Returns a function of points (trilinear)."""
    pad = 3.0 * sigma + 2.0 * vox
    lo = np.asarray(lo, float) - pad
    hi = np.asarray(hi, float) + pad
    n = np.ceil((hi - lo) / vox).astype(int) + 1
    xs, ys, zs = [lo[a] + np.arange(n[a]) * vox for a in range(3)]
    X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
    V = np.clip(chunked(fn)(np.stack([X.ravel(), Y.ravel(), Z.ravel()], 1).astype(np.float32)), -clipv, clipv)
    V = V.reshape(X.shape).astype(np.float32)
    del X, Y, Z
    r = int(np.ceil(3.0 * sigma / vox))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) * vox / sigma) ** 2)
    k = (k / k.sum()).astype(np.float32)
    for ax in range(3):
        Vp = np.pad(V, [(r, r) if a == ax else (0, 0) for a in range(3)], mode="edge")
        acc = np.zeros_like(V)
        for i, w in enumerate(k):
            sl = [slice(None)] * 3
            sl[ax] = slice(i, i + V.shape[ax])
            acc += w * Vp[tuple(sl)]
        V = acc
    lo32 = lo.astype(np.float32)

    def f(Q):
        g = np.clip((Q - lo32) / vox, 0.0, (n - 1.001).astype(np.float32))
        i = np.floor(g).astype(np.int64)
        t = (g - i).astype(np.float32)
        out = np.zeros(len(Q), np.float32)
        for dx in (0, 1):
            wx = t[:, 0] if dx else 1.0 - t[:, 0]
            for dy in (0, 1):
                wy = t[:, 1] if dy else 1.0 - t[:, 1]
                for dz in (0, 1):
                    wz = t[:, 2] if dz else 1.0 - t[:, 2]
                    out += wx * wy * wz * V[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
        return out
    return f


def piece(coach, item, part, fn, lo, hi, rgb, sources, budget=1500, voxel=0.012, mix=None, smooth=2):
    """sources: lists of body parts to take the skin weights from; mix(P) -> (N, len(sources)) shares."""
    name = "%s_%s__%s" % (coach, item, part)
    budget = int(budget * (0.85 if budget >= 2000 else 0.55))    # (performance cut 2026-12-01: ~20-25k triangles a coach)
    HL["VOXEL"] = voxel
    me = mesh_field(name, chunked(fn), lo, hi)
    if not me.polygons:
        log("EMPTY", name)
        return None
    o = bpy.data.objects.new(name, me)
    rig = bpy.data.objects[coach + "Rig"]
    bpy.data.objects["%s_UpperTorso" % coach].users_collection[0].objects.link(o)
    o.parent, o.matrix_parent_inverse, o.matrix_basis = rig, Matrix.Identity(4), Matrix.Identity(4)
    HL["_apply"](o, "SMOOTH", factor=0.5, iterations=smooth + 1)
    t = HL["triangles"](o)
    if t > budget:
        HL["_apply"](o, "DECIMATE", ratio=budget / t, use_symmetry=False)
    HL["_apply"](o, "SMOOTH", factor=0.3, iterations=1 + smooth // 3)
    clean(o)
    assign_weights(o, [WeightSource(coach, s) for s in sources], mix)
    o.modifiers.new("Armature", "ARMATURE").object = rig
    o.data.materials.append(mat("G_%s_%s" % (coach, item), rgb))
    for p in o.data.polygons:
        p.use_smooth = True
    made.append(o)
    log(name, HL["triangles"](o), "triangles")
    return o


def share(*ds, k=0.12):
    """Weight shares from signed distances to several shapes: the nearer shape's parts win, blended over k."""
    D = np.stack(ds, axis=1)
    W = np.exp(-(D - D.min(axis=1, keepdims=True)) / k)
    return W / W.sum(axis=1, keepdims=True)


def report(label, dp, region=None):
    """dp = (distances, points); region(points) -> mask of the points the garment really covers (not cut away)."""
    d, pts = dp
    if region is not None and len(pts) > 1:
        m = region(pts)
        d, pts = (d[m], pts[m]) if m.any() else (np.array([-1.0]), np.zeros((1, 3)))
    i = int(np.argmax(d))
    log("clearance %-34s skin at least %.3f inside (worst at %s)" % (label, -float(d[i]), tuple(round(float(v), 2) for v in pts[i])))


# ------------------------------------------------------------------------------------------------- garment builders
def bone(coach, name):
    b = bpy.data.objects[coach + "Rig"].data.bones[name]
    return np.array(b.head_local[:]), np.array(b.tail_local[:])


def torso_tube(coach, z0, z1, parts=("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=ARMS, **kw):
    return Tube(coach, list(parts), (0, 0, z0), (0, 0, z1), avoid=list(avoid), **kw)


def arm_tube(coach, side, seg, t0, t1, **kw):
    h, tl = bone(coach, side + seg)
    ax = tl - h
    tb = Tube(coach, [side + seg], h + ax * t0, h + ax * t1, **kw)
    tb.bt0, tb.bt1, tb.blen = t0, t1, float(np.linalg.norm(ax))
    tb.bone_point = lambda t, h=h, ax=ax: h + ax * t
    return tb


def leg_tube(coach, side, z_top, z_bot, parts=None, inner_gap=0.03, **kw):
    h, _ = bone(coach, side + "UpperLeg")
    sx = 1.0 if side == "Left" else -1.0
    planes = [(np.array((sx, 0.0, 0.0)), 0.0, inner_gap)] if inner_gap is not None else []
    return Tube(coach, parts or [side + "UpperLeg"], (h[0], 0, z_top), (h[0], 0, z_bot), planes=planes, **kw)


def neck_size(coach, N):
    """The neck's half width, front and back depth just above its base (from the torso part's points)."""
    o = bpy.data.objects["%s_UpperTorso" % coach]
    ztop = max(v.co.z for v in o.data.vertices)          # (the neck itself: the top ring of the torso part, above the
    pts = np.array([v.co[:] for v in o.data.vertices if ztop - 0.22 < v.co.z < ztop - 0.04])   # trapezius)
    if len(pts) < 4:
        return 0.35, 0.35, 0.35
    return float(np.abs(pts[:, 0]).max()), float(-pts[:, 1].min()), float(pts[:, 1].max())


def neck_hole(P, N, nw, front, back, size=None, ease=0.07, climb=True):
    """Distance outside the neck opening (- inside it): a vertical oval round the neck (the neck + its ease + a
    margin, so no collar climbs the neck), open above a neckline that dips `front` / `back` below the neck's base at
    the middle and rises to the base at the sides; nw = extra width of the opening beyond the neck."""
    rx0, ryf, ryb = size
    flare = 1.0 + 1.5 * np.clip(P[:, 2] - N, 0.0, 0.12)
    rx = (rx0 + ease + nw) * flare
    ry = (np.where(P[:, 1] < 0, ryf, ryb) + ease + 0.10) * flare
    cyl = (np.sqrt((P[:, 0] / rx) ** 2 + (P[:, 1] / ry) ** 2) - 1.0) * np.minimum(rx, ry) / flare
    deep = np.where(P[:, 1] < 0, front, back)
    line = N - deep * np.clip(1.0 - (P[:, 0] / rx) ** 2, 0.0, 1.0)
    hole = smax(cyl, line - P[:, 2], 0.03)
    if not climb:                                    # (tanks: the straps stay clear of the neck by themselves)
        return hole
    up = smax((N + 0.30) - P[:, 2], np.abs(P[:, 0]) - (rx0 + ease + nw) * 1.1, 0.04)      # (the neck itself, above the trapezius)
    return np.minimum(hole, up)


def top(coach, sk, item, rgb, hem, ease, neck, sleeves=None, armholes=None, racer=None, hang_z=None, drape=1.0,
        sides=0.0, slope=0.02, budget=3600, close=0.25, smooth=2.5, blur=0.06):
    """A tee / tank / jacket body (+ sleeves): neck = (half width, front depth, back depth) of the neck opening;
    sleeves = dict(segs=[(bone segment, t0, t1, t where it starts to hang, ease)], t_end={segment: bone t of the cuff});
    armholes = (centre x, centre z, rx, rz) for a tank; racer = (strap half width at the neck, z where the back is full).
    The cloth is solid except within DEPTH of an opening (hem, neck, cuffs, armholes), where it is a hollow shell with
    a real hem: half the triangles of a full shell, and nothing can show through."""
    N, SH = sk["N"], sk["SH"]
    nsize = neck_size(coach, N)
    T = torso_tube(coach, hem - 0.2, N + 0.7)
    delts = []
    if sleeves:
        # a sleeved top goes smoothly OVER the round of each shoulder: the deltoid's own (smooth, round) surface + the
        # ease, above the armpit only, joined into the shirt body and the sleeve
        z_pit = SH - 0.42 * (SH - sk["E"])
        z_sep = z_pit - 0.05                             # (where a "separate" sleeve parts from the side)
        for side in ("Left", "Right"):
            src = bpy.data.objects["%s_%sUpperArm" % (coach, side)]
            o = bpy.data.objects.new("tmp_delt", src.data.copy())      # (a smoothed copy: no facets in the cloth)
            bpy.context.scene.collection.objects.link(o)
            HL["_apply"](o, "SUBSURF", levels=2)
            pts = np.array([v.co[:] for v in o.data.vertices if v.co.z > z_pit - 0.1])
            delts.append((Surface([o]), (pts.min(axis=0) - 0.3).astype(np.float32), (pts.max(axis=0) + 0.3).astype(np.float32)))
        jx = abs(float(bone(coach, "LeftUpperArm")[0][0]))

    def delt_shape(P):
        d = np.full(len(P), 1.0, np.float32)
        for surf, blo, bhi in delts:
            m = np.all((P >= blo) & (P <= bhi), axis=1)
            if m.any():
                d[m] = np.minimum(d[m], surf(P[m]) - ease)
        d = smax(d, (jx - 0.05) - np.abs(P[:, 0]), 0.25)     # (outside the shoulder joint: the part is open inside)
        return smax(d, (z_pit - 0.05) - P[:, 2], 0.05)
    hz = (hang_z if hang_z is not None else SH - 0.5)
    T.shape(ease, close=close, hang_from=(hz - (hem - 0.2)) / T.L, hang_dir=-1, slope=slope, drape=drape, sides=sides,
            smooth=smooth)
    S = []
    if sleeves:
        for side in ("Left", "Right"):
            tubes = []
            for seg, t0, t1, t_hang, sease in sleeves["segs"]:
                tb = arm_tube(coach, side, seg, t0, t1)
                dr = sleeves.get("drape", 1.0)
                tb.shape(sease, hang_from=(t_hang - t0) / (t1 - t0) if t_hang is not None else None, hang_dir=+1,
                         slope=sleeves.get("slope", 0.12), drape=dr, sides=dr)
                report("%s %s %s sleeve %s" % (coach, item, side, seg), tb.clearance(coach, [side + seg]),
                       lambda Q, tb=tb, seg=seg: tb.bt(Q) < sleeves["t_end"][seg] - 0.03)
                tubes.append((tb, seg, t0, t1))
            S.append((side, tubes))

    def openings(P):
        """Distance-ish to the garment's openings (+ = in the cloth, away from any edge)."""
        d = P[:, 2] - hem
        d = np.minimum(d, neck_hole(P, N, *neck, size=nsize, ease=ease, climb=armholes is None))
        if armholes is not None:
            ax_, az, rx, rz = armholes
            hole = (np.sqrt(((np.abs(P[:, 0]) - ax_) / rx) ** 2 + ((P[:, 2] - az) / rz) ** 2) - 1.0) * min(rx, rz)
            d = np.minimum(d, hole)
            d = np.minimum(d, smax((ax_ - rx * 0.15) - np.abs(P[:, 0]), az - P[:, 2], 0.02))
            if racer is not None:
                # a Y: the shoulder straps run round the back of the neck (full width at the neck's base) and join into
                # one strap between the shoulder blades (w_top = its half width), which widens again to the full back
                w_top, z_bot = racer
                f = np.clip((N - P[:, 2]) / max(N - z_bot, 0.1), 0, 1)
                g = np.clip(f / 0.35, 0, 1)
                w = np.where(f < 0.35, w_top + (0.95 - w_top) * (1.0 - g) ** 2,
                             w_top + 1.8 * (np.clip((f - 0.35) / 0.65, 0, 1)) ** 2.2)
                d = np.where(P[:, 1] > 0.0, smin(d, w - np.abs(P[:, 0]), 0.16), d)     # (a rounded join with the armhole)
        return d

    def sleeve_shape(tubes, P, off=0.0):
        d = None
        for tb, seg, t0, t1 in tubes:            # (capped at both ends: a tube runs on forever past them)
            tt = tb.t(P)
            e = smax(smax(tb.sdf(P, off), -tt * tb.L, 0.08), (tt - 1.0) * tb.L, 0.03)
            d = e if d is None else smin(d, e, 0.06)
        return d

    def sleeve_open(tubes, P):
        tb, seg, _, _ = tubes[-1]
        te = sleeves["t_end"][seg]
        if sleeves.get("under"):         # longer on the underside (toward the body), like a real tee's sleeve
            bx = abs(float(tb.bone_point(te)[0]))      # (the bone's x at the cuff)
            te = te + sleeves["under"] * np.clip((bx - np.abs(P[:, 0])) / 0.35, 0.0, 1.0)
        return (te - tb.bt(P)) * tb.blen

    lo, hi = np.array([-2.9, -1.6, hem - 0.1]), np.array([2.9, 1.6, N + 0.55])
    if S:
        lo[2] = min(lo[2], min(float(tb.bone_point(sleeves["t_end"][seg])[2]) for _, tubes in S for tb, seg, _, _ in tubes) - 0.25)

    def body_raw(P):
        O = T.sdf(P)
        if delts:
            O = smin(O, delt_shape(P), 0.22)
        return O
    if blur:
        log("blurring the %s %s (sigma %.2f)" % (coach, item, blur))
        body_b = blurred_field(body_raw, lo, hi, blur)
    else:
        body_b = body_raw
    # (the sleeves are plain smooth tubes already: left as they are, joined to the blurred body)

    def outer(P, cut=True):
        op = openings(P)
        B = body_b(P)
        O = smax(B, -op, 0.015) if cut else B
        for side, tubes in S:
            so = sleeve_open(tubes, P)
            Sd = sleeve_shape(tubes, P)
            O = smin(O, smax(Sd, -so, 0.012) if cut else Sd, sleeves.get("join", 0.07))
            if cut and sleeves.get("separate"):
                # below the armpit the sleeve and the jacket's side are two pieces of cloth, not one: a thin cut where
                # they meet (a loose jacket on arms close to the body melted into one surface there, and the sleeves
                # pulled it up like bat wings when the arms rose; Studio 2026-12-01)
                slab = smax(smax(np.abs(Sd - B) - 0.03, Sd - 0.16, 0.01), smax(B - 0.16, P[:, 2] - (z_sep), 0.02), 0.01)
                O = smax(O, -slab, 0.01)
        return O

    def fn(P):
        op = openings(P)
        I = smax(body_b(P) + THICK, op - DEPTH, 0.02)
        for side, tubes in S:
            so = sleeve_open(tubes, P)
            I = smin(I, smax(sleeve_shape(tubes, P, -THICK), smax(so - DEPTH, -so - 0.1, 0.01), 0.02), 0.07)
        return shell(outer(P), I)
    T.outer = outer

    covered = lambda Q: (openings(Q) > 0.04)
    report("%s %s body" % (coach, item), T.clearance(coach, ["UpperTorso", "LowerTorso"]), covered)
    d_arm, p_arm = T.clearance(coach, ARMS)
    m = covered(p_arm) & (d_arm > -0.01)
    if S:
        m &= np.all([sleeve_shape(tubes, p_arm) > 0.0 for _, tubes in S], axis=0)
    log("   arm skin poking through the %s %s: %d points" % (coach, item, int(m.sum())))
    # the real test, on the final (blurred) surface: any skin point where there is cloth must be inside the hollow
    skin = np.array([v.co[:] for prt in ["UpperTorso", "LowerTorso"] + ARMS
                     for v in bpy.data.objects["%s_%s" % (coach, prt)].data.vertices], np.float32)
    n_torso = sum(len(bpy.data.objects["%s_%s" % (coach, prt)].data.vertices) for prt in ["UpperTorso", "LowerTorso"])
    o_un = outer(skin, cut=False)
    torso_pt = np.arange(len(skin)) < n_torso
    bad = (o_un > -0.01) & (openings(skin) > 0.04) & torso_pt
    for (side, tubes) in S:
        bad |= (o_un > -0.01) & (sleeve_open(tubes, skin) > 0.04) & (sleeve_shape(tubes, skin) < 0.2)
    log("   skin poking out of the cloth (%s %s): %d of %d points, worst %.3f" % (
        coach, item, int(bad.sum()), len(skin), float(o_un[bad].max()) if bad.any() else -1.0))
    sources = [["UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"]]
    for side, tubes in S:
        sources.append(([side + seg for _, seg, _, _ in tubes], [side + "UpperArm", side + "LowerArm", side + "Hand"]))

    def mix(P):
        # the sleeves go with the arms: a sharp share (k 0.05, the sleeve favoured by 0.03), so a sleeve's underside
        # near the armpit is not half the torso's (bat wings when the arms come up, Studio 2026-12-01)
        ds = [T.sdf(P)] + [sleeve_shape(tubes, P) - 0.03 for side, tubes in S]
        return share(*ds, k=0.05)
    o = piece(coach, item, "UpperTorso", fn, lo, hi, rgb, sources, budget, 0.011, mix=mix if S else None, smooth=5)
    return o, T, S


def shorts(coach, sk, item, rgb, waist, open_z, ease, leg_ease, budget=2400, long_parts=False):
    """Shorts or trousers: a hip piece hung from the seat, a leg piece per leg hung from the thigh, a crotch, a
    waistband line at `waist`; the legs end at open_z (a clean hem)."""
    HJ = sk["HJ"]
    lt = bpy.data.objects["%s_LowerTorso" % coach]
    crotch = min(v.co.z for v in lt.data.vertices) + 0.06
    Pv = torso_tube(coach, crotch - 0.3, waist + 0.3, parts=("LowerTorso", "LeftUpperLeg", "RightUpperLeg"), avoid=())
    Pv.shape(ease, hang_from=(waist - (crotch - 0.3)) / Pv.L, slope=0.05, drape=0.8, sides=0.8)
    report("%s %s hips" % (coach, item), Pv.clearance(coach, ["LowerTorso"]), lambda Q: (Q[:, 2] < waist - 0.05) & (Q[:, 2] > crotch))
    legs = []
    for side in ("Left", "Right"):
        parts = [side + "UpperLeg"] + ([side + "LowerLeg"] if long_parts else [])
        tb = leg_tube(coach, side, HJ + 0.15, open_z - 0.15, parts=parts)
        z_hang = HJ - 0.45 * (HJ - open_z)
        tb.shape(leg_ease, hang_from=(HJ + 0.15 - z_hang) / tb.L if not long_parts else None, hang_dir=+1,
                 slope=0.12, drape=0.6, sides=0.6, close=0.12 if not long_parts else 0.20)
        report("%s %s %s leg" % (coach, item, side), tb.clearance(coach, parts), lambda Q: Q[:, 2] > open_z + 0.04)
        legs.append(tb)

    def outer(P, off=0.0):
        hip = smax(smax(Pv.sdf(P, off), crotch - P[:, 2], 0.03), P[:, 2] - waist, 0.01)
        d = hip
        for tb in legs:
            leg = smax(smax(tb.sdf(P, off), open_z - P[:, 2], 0.01), P[:, 2] - waist, 0.01)
            d = smin(d, leg, 0.07)
        return d

    def inner(P):                         # (hollow only up from the leg openings)
        d = None
        for tb in legs:
            e = smax(smax(tb.sdf(P, -THICK), (open_z - 0.1) - P[:, 2], 0.01), P[:, 2] - (open_z + DEPTH), 0.02)
            d = e if d is None else np.minimum(d, e)
        return d

    def fn(P):
        return shell(outer(P), inner(P))

    srcs = [["LowerTorso"], ["LeftUpperLeg"] + (["LeftLowerLeg"] if long_parts else []),
            ["RightUpperLeg"] + (["RightLowerLeg"] if long_parts else [])]

    def mix(P):
        return share(Pv.sdf(P) + np.maximum(0.0, crotch + 0.15 - P[:, 2]), legs[0].sdf(P), legs[1].sdf(P), k=0.10)
    lo, hi = (-1.7, -1.4, open_z - 0.1), (1.7, 1.4, waist + 0.1)
    o = piece(coach, item, "LowerTorso", fn, lo, hi, rgb, srcs, budget, 0.013, mix=mix)
    return o, Pv, legs, outer


def waistband(coach, Pv, z, rgb, budget=900, cords=True, cord_rgb=WHITE, height=0.10):
    piece(coach, "Waistband", "LowerTorso",
          lambda P: shell(smax(Pv.sdf(P, 0.025), zband(P, z - height, z, 0.01), 0.01), Pv.sdf(P, -0.02)),
          (-1.7, -1.4, z - height - 0.1), (1.7, 1.4, z + 0.1), rgb, [["LowerTorso"]], budget, 0.009)
    if cords:
        ys = Pv.p0  # front of the band at the centre line
        th = Pv.angle_of((0, -1, 0))
        r = float(Pv.radius(z - 0.05, np.array([th]))[0])
        fy = -(r + 0.065)

        def cord(P):
            d = None
            for x0, x1, zz in ((-0.04, -0.07, 0.24), (0.04, 0.06, 0.20)):
                c = HL["round_cone"](P, HL["v3"](x0, fy, z - 0.05), HL["v3"](x1, fy - 0.02, z - zz), 0.017, 0.015)
                k = ellipsoid(P, (x1, fy - 0.02, z - zz - 0.01), (0.028, 0.028, 0.032))
                c = smin(c, k, 0.01)
                d = c if d is None else np.minimum(d, c)
            bow = ellipsoid(P, (0.0, fy + 0.005, z - 0.05), (0.06, 0.03, 0.03))
            return smin(d, bow, 0.015)
        piece(coach, "Drawstring", "LowerTorso", cord, (-0.3, fy - 0.2, z - 0.45), (0.3, fy + 0.2, z + 0.05), cord_rgb,
              [["LowerTorso"]], 400, 0.006)


def band(coach, item, part, tube, z_or_t0, z_or_t1, ease, thick, rgb, budget=800, along_t=False, extra=None,
         sources=None, voxel=0.008, lo=None, hi=None):
    """A snug band (sock, sleeve, wrap, strap) round a tube between two heights (or two t values)."""
    def fn(P):
        o = tube.sdf(P, ease + thick)
        cut = zband(P, z_or_t0, z_or_t1, 0.01) if not along_t else \
            smax((z_or_t0 - tube.t(P)) * tube.L, (tube.t(P) - z_or_t1) * tube.L, 0.01)
        o = smax(o, cut, 0.01)
        if extra is not None:
            o = extra(P, o)
        return shell(o, tube.sdf(P, ease))
    if lo is None:
        pts = [tube.p0 + tube.u * tube.L * t for t in (0.0, 1.0)]
        r = float(tube.G.max()) + ease + thick + 0.1
        lo = np.minimum(*pts) - r
        hi = np.maximum(*pts) + r
    return piece(coach, item, part, fn, lo, hi, rgb, sources or [[part]], budget, voxel)


# ------------------------------------------------------------------------------------------------- shoes (surface)
class Surface:
    def __init__(self, objs):
        self.objs = objs
        self.tree = bvh(objs)

    def __call__(self, P):
        out = np.empty(len(P), dtype=np.float32)
        f = self.tree.find_nearest
        for i in range(len(P)):
            p = Vector(P[i])
            loc, nrm, fi, d = f(p, 1.0)
            out[i] = 1.0 if loc is None else (d if (p - loc).dot(nrm) >= 0 else -d)
        return out


def layer(surf, P, a, b):
    d = surf(P)
    return np.maximum(d - b, a - d)


def shoe(coach, side, sk, upper_rgb, sole_rgb, top=0.16, low=False, thick=0.075, sole=0.10):
    foot = names(coach, [side + "Foot"])
    s = Surface([bpy.data.objects[n] for n in foot])
    A = sk["A"]
    xs = [v.co.x for v in s.objs[0].data.vertices]
    ys = [v.co.y for v in s.objs[0].data.vertices]
    lo = (min(xs) - 0.2 - thick, min(ys) - 0.2 - thick, -0.05)
    hi = (max(xs) + 0.2 + thick, max(ys) + 0.2 + thick, A + top + 0.2)
    up_top = A + (0.02 if low else top)
    piece(coach, "ShoeUpper", side + "Foot",
          lambda P: smax(layer(s, P, 0.0, thick), P[:, 2] - up_top, 0.03), lo, hi, upper_rgb, [[side + "Foot"]], 900, 0.009)
    piece(coach, "ShoeSole", side + "Foot",
          lambda P: smax(layer(s, P, -0.02, thick + sole - 0.06), zband(P, -0.02, sole - 0.025 if not low else 0.05, 0.015), 0.02),
          lo, hi, sole_rgb, [[side + "Foot"]], 500, 0.009)
    return s, (min(ys), max(ys)), lo, hi


def lower_leg_tube(coach, side, z0, z1, parts=None):
    h, tl = bone(coach, side + "LowerLeg")
    return Tube(coach, parts or [side + "LowerLeg"], (h[0], 0, z0), (h[0], 0, z1))


def wrist_tube(coach, side, sk):
    h, tl = bone(coach, side + "LowerArm")
    return Tube(coach, [side + "LowerArm"], (h[0], 0, sk["WR"] - 0.1), (h[0], 0, sk["WR"] + 0.5))


def wraps(coach, sk, stripes=RED):
    WR = sk["WR"]
    for side in ("Left", "Right"):
        tb = wrist_tube(coach, side, sk).shape(0.0, close=0.08)
        band(coach, "WristWrap", side + "LowerArm", tb, WR + 0.05, WR + 0.25, 0.02, 0.05, BLACK, 700,
             extra=lambda P, o, tb=tb: o + 0.004 * np.sin(tb.angle(P) + P[:, 2] * 55.0))
        band(coach, "WristWrapStripe", side + "LowerArm", tb, WR + 0.10, WR + 0.20, 0.066, 0.012, stripes, 500,
             extra=lambda P, o: smax(o, np.minimum(zband(P, WR + 0.11, WR + 0.13, 0.004), zband(P, WR + 0.17, WR + 0.19, 0.004)), 0.004),
             voxel=0.006)


# ------------------------------------------------------------------------------------------------- per coach
def owner(sk):
    N, SH, W, HJ, K, A, WR = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["WR"]
    # a normal crew-neck tee: hangs straight from the chest over the belly, short sleeves to mid upper arm
    top("Owner", sk, "Tee", COL["Owner"], HJ + 0.28, 0.07, (0.06, 0.16, 0.06),
        sleeves=dict(segs=[("UpperArm", 0.15, 0.92, 0.32, 0.07)], t_end={"UpperArm": 0.50}, slope=0.10, join=0.24, under=0.32,
                     drape=0.5),
        hang_z=SH - 0.45, drape=0.55, sides=0.15, budget=4600)
    waist = HJ + 0.40
    o, Pv, legs, outer = shorts("Owner", sk, "Shorts", COL["Owner"], waist, K + 0.30 * (HJ - K), 0.06, 0.07)
    waistband("Owner", Pv, waist, (40, 40, 44), cord_rgb=(70, 70, 76))
    for side, sx in (("Left", 1), ("Right", -1)):
        tb = lower_leg_tube("Owner", side, A - 0.2, A + 0.6).shape(0.0, close=0.10)
        band("Owner", "Sock", side + "LowerLeg", tb, A - 0.05, A + 0.36, 0.0, 0.04, BLACK, 600)
        sf, (ytoe, yheel), lo, hi = shoe("Owner", side, sk, BLACK, (30, 30, 34), top=0.20, thick=0.15, sole=0.13)

        def laces(P, sf=sf, ytoe=ytoe, sx=sx):
            bars = None
            for k in range(4):
                b = np.abs(P[:, 1] - (ytoe + 0.20 + 0.07 * k)) - 0.02
                bars = b if bars is None else np.minimum(bars, b)
            region = smax(bars, np.abs(P[:, 0] - 0.5 * sx) - 0.12, 0.008)
            return smax(smax(layer(sf, P, 0.14, 0.175), region, 0.008), (A + 0.02) - P[:, 2], 0.01)
        piece("Owner", "Laces", side + "Foot", laces, lo, hi, RED, [[side + "Foot"]], 400, 0.006)
    tb = wrist_tube("Owner", "Left", sk).shape(0.0, close=0.08)
    band("Owner", "WatchStrap", "LeftLowerArm", tb, WR + 0.07, WR + 0.16, 0.0, 0.04, BLACK, 400)
    out = tb.angle_of((1, 0, 0))
    band("Owner", "WatchFace", "LeftLowerArm", tb, WR + 0.055, WR + 0.175, 0.02, 0.05, DARK, 300,
         extra=lambda P, o: smax(o, ang_band(tb, P, out, 0.55), 0.01))


def squatavious(sk):
    N, SH, W, HJ, K, A, E = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"]
    arm_x = float(bone("Squatavious", "LeftUpperArm")[0][0])
    belt0, belt1 = W - 0.14, W + 0.18
    # a scoop-neck tank, wide straps, ending under the belt
    _, TK, _ = top("Squatavious", sk, "Tank", COL["Squatavious"], belt0 + 0.06, 0.05, (0.04, 0.36, 0.10),
        armholes=(arm_x + 0.24, SH + 0.05, 0.45, 0.75), hang_z=SH - 0.45, drape=0.45)
    waist = belt0 + 0.02
    open_z = K + 0.62 * (HJ - K)
    o, Pv, legs, outer = shorts("Squatavious", sk, "Shorts", BLACK, waist, open_z, 0.05, 0.06)
    waistband("Squatavious", Pv, waist, BLACK, height=0.08)
    # white piping round each leg's hem and up the side notch
    def piping(P):
        d = outer(P, 0.012)
        hemline = zband(P, open_z, open_z + 0.035, 0.006)
        notch = smax(np.abs(P[:, 1] - 0.02) - 0.035, zband(P, open_z, open_z + 0.20, 0.006), 0.006)
        side = np.abs(P[:, 0]) - 0.75
        notch = smax(notch, -side, 0.01)
        return shell(smax(d, np.minimum(hemline, notch), 0.006), outer(P, -0.005))
    piece("Squatavious", "ShortsPiping", "LowerTorso", piping, (-1.6, -1.4, open_z - 0.1), (1.6, 1.4, waist), WHITE,
          [["LowerTorso"], ["LeftUpperLeg"], ["RightUpperLeg"]], 900, 0.008,
          mix=lambda P: share(Pv.sdf(P) + 0.3 * (P[:, 2] < HJ - 0.2), legs[0].sdf(P), legs[1].sdf(P)))
    # the lever belt: rigid, one even height all round, clear of the tank and the shorts' waistband
    B = torso_tube("Squatavious", belt0 - 0.2, belt1 + 0.2, avoid=())
    B.shape(0.0, close=0.30, sides=1.0)
    i0, i1 = [int(round((z - B.p0[2]) / B.L * (len(B.ts) - 1))) for z in (belt0, belt1)]
    ring = B.G[i0:i1 + 1].max(axis=0) + 0.06
    for z in np.linspace(belt0, belt1, 9):            # outside the tank and the shorts' waistband
        ring = np.maximum(ring, TK.radius(z, B.ths) + 0.03)
        ring = np.maximum(ring, Pv.radius(min(z, waist), B.ths) + 0.07)
    ring = _blur(ring[None, :], 3.0, 1, True)
    B.G = np.repeat(ring, len(B.ts), axis=0)
    B.Gs, B.Gth = np.zeros_like(B.G), (np.roll(B.G, -1, 1) - np.roll(B.G, 1, 1)) / (2 * B.dth)
    blo, bhi = (-1.6, -1.5, belt0 - 0.1), (1.6, 1.5, belt1 + 0.1)
    BT = 0.07
    belt_src = [["LowerTorso", "UpperTorso"]]
    piece("Squatavious", "Belt", "LowerTorso",
          lambda P: shell(smax(B.sdf(P, BT), zband(P, belt0, belt1, 0.012), 0.01), B.sdf(P)),
          blo, bhi, BLACK, belt_src, 1400, 0.010)
    piece("Squatavious", "BeltEdge", "LowerTorso",
          lambda P: shell(smax(B.sdf(P, BT + 0.012), np.minimum(zband(P, belt0, belt0 + 0.03, 0.005), zband(P, belt1 - 0.03, belt1, 0.005)), 0.005), B.sdf(P, 0.01)),
          blo, bhi, RED, belt_src, 900, 0.007)
    piece("Squatavious", "BeltStitch", "LowerTorso",
          lambda P: shell(smax(B.sdf(P, BT + 0.008), np.minimum(zband(P, belt0 + 0.05, belt0 + 0.062, 0.003),
                                                                 zband(P, belt1 - 0.062, belt1 - 0.05, 0.003)), 0.003), B.sdf(P, BT - 0.01)),
          blo, bhi, WHITE, belt_src, 900, 0.006)
    front = B.angle_of((0, -1, 0))
    piece("Squatavious", "BeltLever", "LowerTorso",
          lambda P: shell(smax(smax(B.sdf(P, BT + 0.06), zband(P, belt0 + 0.05, belt1 - 0.05, 0.01), 0.01),
                               ang_band(B, P, front, 0.22), 0.012), B.sdf(P, BT - 0.01)),
          blo, bhi, STEEL, belt_src, 400, 0.007)
    holes_at = [front + 0.42 + 0.09 * k for k in range(4)]

    def holes(P):
        d = None
        zc = 0.5 * (belt0 + belt1)
        for a in holes_at:
            g = np.angle(np.exp(1j * (B.angle(P) - a))) * np.maximum(B.coords(P)[1], 0.1)
            h = np.sqrt(g * g + (P[:, 2] - zc) ** 2) - 0.028
            d = h if d is None else np.minimum(d, h)
        return smax(shell(B.sdf(P, BT + 0.006), B.sdf(P, BT - 0.02)), d, 0.004)
    piece("Squatavious", "BeltHoles", "LowerTorso", holes, blo, bhi, (12, 12, 14), belt_src, 300, 0.006)
    wraps("Squatavious", sk)
    for side, sx in (("Left", 1), ("Right", -1)):
        kt = lower_leg_tube("Squatavious", side, K - 0.35, K + 0.35, parts=[side + "UpperLeg", side + "LowerLeg"]).shape(0.0, close=0.12)
        band("Squatavious", "KneeSleeve", side + "LowerLeg", kt, K - 0.12, K + 0.10, 0.03, 0.07, BLACK, 900,
             sources=[[side + "UpperLeg", side + "LowerLeg"]])
        st = lower_leg_tube("Squatavious", side, A - 0.2, K).shape(0.0, close=0.10)
        band("Squatavious", "Sock", side + "LowerLeg", st, A - 0.05, K - 0.20, 0.0, 0.04, WHITE, 600,
             extra=lambda P, o, st=st: o + 0.003 * np.sin(st.angle(P) * 30))
        sf, (ytoe, yheel), slo, shi = shoe("Squatavious", side, sk, BLACK, (30, 30, 34), top=0.20, thick=0.14, sole=0.12)
        piece("Squatavious", "ShoeStrap", side + "Foot",
              lambda P, sf=sf, ytoe=ytoe: smax(smax(layer(sf, P, 0.13, 0.175), np.abs(P[:, 1] - (ytoe + 0.36)) - 0.09, 0.01),
                                                (A - 0.02) - P[:, 2], 0.01),
              slo, shi, (36, 36, 40), [[side + "Foot"]], 400, 0.007)


def benchamin(sk):
    N, SH, W, HJ, K, A, E = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"]
    arm_x = float(bone("Benchamin", "LeftUpperArm")[0][0])
    waist = HJ + 0.36
    # a racerback tank with deep armholes, hanging from the chest to the top of the shorts
    tank, T, _ = top("Benchamin", sk, "Tank", COL["Benchamin"], waist + 0.02, 0.05, (0.04, 0.50, 0.14),
                     armholes=(arm_x + 0.24, SH + 0.05, 0.45, 0.75), racer=(0.24, SH - 0.95),
                     hang_z=SH - 0.50, drape=0.5, budget=4600)
    o, Pv, legs, outer = shorts("Benchamin", sk, "Shorts", BLACK, waist, K + 0.50 * (HJ - K), 0.05, 0.06)
    waistband("Benchamin", Pv, waist, WHITE)
    wraps("Benchamin", sk)
    for side in ("Left", "Right"):
        h, tl = bone("Benchamin", side + "LowerArm")
        et = Tube("Benchamin", [side + "UpperArm", side + "LowerArm"], (h[0], 0, E - 0.45), (h[0], 0, E + 0.45))
        et.shape(0.0, close=0.25)
        rows = [i for i, t in enumerate(et.ts) if abs(et.p0[2] + t * et.L - E) <= 0.26]
        ring = _blur(et.G[rows].max(axis=0)[None, :], 2.0, 1, True)
        et.G = np.repeat(ring, len(et.ts), axis=0)
        et.Gs, et.Gth = np.zeros_like(et.G), (np.roll(et.G, -1, 1) - np.roll(et.G, 1, 1)) / (2 * et.dth)
        band("Benchamin", "ElbowSleeve", side + "LowerArm", et, E - 0.24, E + 0.24, 0.03, 0.07, BLACK, 900,
             sources=[[side + "UpperArm", side + "LowerArm"]])
        shoe("Benchamin", side, sk, BLACK, WHITE, top=0.26, thick=0.13, sole=0.15)
    # the towel over his left shoulder: thick terry cloth hanging straight down the front and the back
    zc = SH - 0.95
    TW = Tube("Benchamin", ["UpperTorso", "LeftUpperArm"], (0.45, 0, zc), (1.15, 0, zc), nth=128)
    TW.shape(0.16, close=0.35, smooth=3.0)

    def towel(P):
        region = smax(np.abs(P[:, 0] - 0.80) - 0.25 - 0.015 * np.sin(P[:, 2] * 5.0), (zc + 0.12) - P[:, 2], 0.03)
        folds = 0.0
        return shell(smax(TW.sdf(P, 0.07) + folds, region, 0.03), TW.sdf(P) + folds)
    piece("Benchamin", "Towel", "UpperTorso", towel, (0.3, -1.5, SH - 1.2), (1.4, 1.5, N + 0.5), WHITE,
          [["UpperTorso"]], 2400, 0.010, smooth=4)


def sumo(sk):
    N, SH, W, HJ, K, A, E, WR = sk["N"], sk["SH"], sk["W"], sk["HJ"], sk["K"], sk["A"], sk["E"], sk["WR"]
    hem = W - 0.02
    # a cropped half-zip track jacket: loose, hanging from the chest, full sleeves to the wrist (its sides hang only a
    # little: wide sides were left behind as flaps under the arms when the arms rose, Studio 2026-12-01)
    jacket, T, S = top("Sumo", sk, "Jacket", COL["Sumo"], hem, 0.12, (0.02, 0.06, 0.04),
                       sleeves=dict(segs=[("UpperArm", 0.15, 1.04, None, 0.07), ("LowerArm", -0.04, 0.98, None, 0.07)],
                                    t_end={"UpperArm": 1.04, "LowerArm": (WR + 0.10 - E) / (WR - E)}, slope=0.04,
                                    separate=True),
                       hang_z=SH - 0.40, slope=0.0, drape=0.9, sides=0.10, close=0.40, budget=4600, smooth=4.0, blur=0.08)
    # the stand-up collar, snug round the neck, open at the front for the zip
    C = torso_tube("Sumo", N - 0.4, N + 0.4, parts=("UpperTorso",), avoid=())
    C.shape(0.0, close=0.10)
    piece("Sumo", "JacketCollar", "UpperTorso",
          lambda P: shell(smax(smax(C.sdf(P, 0.09), zband(P, N - 0.12, N + 0.16, 0.015), 0.01),
                               np.minimum(0.025 - np.abs(P[:, 0]), -P[:, 1]), 0.006), C.sdf(P, 0.045)),
          (-1.0, -1.0, N - 0.3), (1.0, 1.0, N + 0.3), COL["Sumo"], [["UpperTorso"]], 700, 0.008)
    if jacket is not None:
        fr = T.angle_of((0, -1, 0))
        piece("Sumo", "JacketZip", "UpperTorso",
              lambda P: shell(smax(smax(T.outer(P, cut=False) - 0.012, np.abs(P[:, 0]) - 0.018, 0.004), zband(P, hem, N + 0.05, 0.005), 0.004),
                              T.outer(P, cut=False) + 0.01) + 10.0 * (P[:, 1] > 0),
              (-0.3, -1.5, hem - 0.1), (0.3, 0.2, N + 0.2), (205, 205, 210), [["UpperTorso", "LowerTorso"]], 300, 0.006)
        for side, tubes in S:
            out_vec = (1, 0, 0) if side == "Left" else (-1, 0, 0)
            (up, _, _, _), (low, _, _, _) = tubes
            te = (WR + 0.10 - E) / (WR - E)

            def cuff(P, low=low, te=te):
                J = T.outer(P, cut=False)
                o = smax(J - 0.014, smax((te - 0.12 / low.blen - low.bt(P)) * low.blen, (low.bt(P) - te) * low.blen, 0.005), 0.005)
                o = smax(o, low.sdf(P, 0.10), 0.01)                    # (round the sleeve only)
                return shell(o, J + THICK + 0.005)

            def stripe(P, up=up, low=low, te=te, ov=out_vec):
                J = T.outer(P, cut=False)
                a = smax(smax(ang_band(up, P, up.angle_of(ov), 0.20), (up.bt(P) - 1.04) * up.blen, 0.005), (0.02 - up.bt(P)) * up.blen, 0.03)
                b = smax(smax(ang_band(low, P, low.angle_of(ov), 0.22), (low.bt(P) - (te - 0.12 / low.blen)) * low.blen, 0.005),
                         -low.t(P) * low.L, 0.03)
                near = smin(up.sdf(P, 0.10), low.sdf(P, 0.10), 0.05)     # (on the sleeves only)
                return shell(smax(smax(J - 0.012, smin(a, b, 0.03), 0.006), near, 0.01), J + 0.012)
            h0, _ = bone("Sumo", side + "UpperArm")
            _, t1 = bone("Sumo", side + "LowerArm")
            lo = np.minimum(h0, t1) - 0.6
            hi = np.maximum(h0, t1) + 0.6
            piece("Sumo", "JacketCuff", side + "LowerArm", cuff, lo, hi, WHITE, [[side + "LowerArm"]], 500, 0.007)
            piece("Sumo", "JacketStripe", side + "UpperArm", stripe, lo, hi, WHITE, [[side + "UpperArm"], [side + "LowerArm"]],
                  900, 0.007, mix=lambda P, up=up, low=low: share(up.sdf(P), low.sdf(P), k=0.10))
    # slim track pants (not skin tight), tucked into the socks, white side stripes, waistband and drawstring
    waist = W + 0.02
    pants_lo = K - 0.78
    o, Pv, legs, outer = shorts("Sumo", sk, "Pants", BLACK, waist, pants_lo, 0.05, 0.05, budget=2600, long_parts=True)

    def pstripe(P):
        d = outer(P, 0.012)
        side_band = np.minimum(smax(np.abs(P[:, 1] - 0.02) - 0.05, 0.55 - P[:, 0], 0.01),
                               smax(np.abs(P[:, 1] - 0.02) - 0.05, 0.55 + P[:, 0], 0.01))
        return shell(smax(smax(d, side_band, 0.006), P[:, 2] - (waist - 0.10), 0.01), outer(P, -0.01))
    piece("Sumo", "PantsStripe", "LowerTorso", pstripe, (-1.6, -1.4, pants_lo - 0.1), (1.6, 1.4, waist), WHITE,
          [["LowerTorso"], ["LeftUpperLeg", "LeftLowerLeg"], ["RightUpperLeg", "RightLowerLeg"]], 1200, 0.008,
          mix=lambda P: share(Pv.sdf(P) + 0.3 * (P[:, 2] < HJ - 0.3), legs[0].sdf(P), legs[1].sdf(P)))
    waistband("Sumo", Pv, waist, BLACK, height=0.09)
    for side, sx in (("Left", 1), ("Right", -1)):
        st = lower_leg_tube("Sumo", side, A - 0.2, K - 0.3).shape(0.0, close=0.12)
        sock_top = K - 0.58
        band("Sumo", "Sock", side + "LowerLeg", st, A - 0.05, sock_top, 0.105, 0.04, WHITE, 800,
             extra=lambda P, o, st=st: o + 0.004 * np.sin(st.angle(P) * 34))
        band("Sumo", "SockStripe", side + "LowerLeg", st, sock_top - 0.20, sock_top - 0.04, 0.140, 0.012, BLACK, 500,
             extra=lambda P, o, sock_top=sock_top: smax(o, np.minimum(zband(P, sock_top - 0.10, sock_top - 0.065, 0.004),
                                                                     zband(P, sock_top - 0.175, sock_top - 0.14, 0.004)), 0.004),
             voxel=0.006)
        shoe("Sumo", side, sk, BLACK, (30, 30, 34), low=True)
    # the stopwatch on its lanyard, lying on the jacket
    if jacket is not None:
        zc = N - 0.85
        th = T.angle_of((0, -1, 0))
        rfront = lambda z: float(T.radius(z, np.array([th]))[0])
        fy = -(rfront(zc) + 0.05)

        def lanyard(P):
            d = None
            for sxl in (-1, 1):
                pts = []
                for i in range(9):
                    t = i / 8
                    z = N - 0.02 + (zc + 0.06 - (N - 0.02)) * t
                    x = 0.24 * sxl * (1 - t)
                    y = -(max(rfront(z), 0.2) + 0.04) if i > 0 else -0.12
                    pts.append((x, min(y, -0.12), z))
                for a, b in zip(pts, pts[1:]):
                    c = HL["round_cone"](P, HL["v3"](*a), HL["v3"](*b), 0.016, 0.016)
                    d = c if d is None else np.minimum(d, c)
            return d

        def watch(P):
            c = np.array((0.0, fy - 0.03, zc - 0.06), np.float32)
            q = P - c
            disc = np.maximum(np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2) - 0.12, np.abs(q[:, 1]) - 0.035) - 0.01
            btn = np.minimum(ellipsoid(P, (0.0, fy - 0.03, zc + 0.08), (0.025, 0.025, 0.03)),
                             ellipsoid(P, (0.08, fy - 0.03, zc + 0.04), (0.02, 0.02, 0.025)))
            return smin(disc, btn, 0.01)

        def screen(P):
            c = np.array((0.0, fy - 0.075, zc - 0.06), np.float32)
            q = P - c
            return np.maximum(np.maximum(np.abs(q[:, 0]) - 0.065, np.abs(q[:, 2]) - 0.045), np.abs(q[:, 1]) - 0.008) - 0.004
        piece("Sumo", "Lanyard", "UpperTorso", lanyard, (-0.5, fy - 0.3, zc - 0.3), (0.5, 0.2, N + 0.2), BLACK,
              [["UpperTorso"]], 600, 0.006)
        piece("Sumo", "Stopwatch", "UpperTorso", watch, (-0.3, fy - 0.3, zc - 0.3), (0.3, fy + 0.2, zc + 0.2), (40, 40, 44),
              [["UpperTorso"]], 500, 0.005)
        piece("Sumo", "StopwatchScreen", "UpperTorso", screen, (-0.2, fy - 0.2, zc - 0.2), (0.2, fy + 0.1, zc + 0.1),
              (150, 175, 150), [["UpperTorso"]], 100, 0.004)


BUILD = {"Owner": owner, "Squatavious": squatavious, "Benchamin": benchamin, "Sumo": sumo}
for coach in ORDER:
    if ONLY and coach not in ONLY:
        continue
    sk = {k: float(v) for k, v in bpy.data.objects[coach + "Rig"]["skeleton"].items()}
    BUILD[coach](sk)
for o in [o for o in bpy.data.objects if o.name.startswith("tmp_delt")]:       # (the measuring copies)
    bpy.data.objects.remove(o, do_unlink=True)
log("pieces:", len(made))
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)
