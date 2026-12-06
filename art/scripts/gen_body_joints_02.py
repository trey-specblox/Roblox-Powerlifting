# RIGID-PIECE ARMS for the generated bodies (step 3 of art/scripts/build_generated_bodies_02_joints.ps1).
# Approved by the user 2026-12-04 ("Yes, build it in") after the reference study of the Power Lifters game: the joint
# sits INSIDE the arm like a skeleton, the arm is one solid piece that just turns, nothing stretches.
#   SHOULDER: the upper arm is ONE rigid piece INCLUDING its shoulder muscle; its opening toward the chest is closed by a
#     shallow rounded inner side (seen only from below when the arm lifts); a small knob (0.55 x the arm's radius) sits
#     at the joint inside the arm's root. The chest is CLOSED by a smooth patch that carries on its own curve (faired,
#     dipped slightly under the arm, no hollow / socket). Arm and chest simply overlap.
#   ELBOW: the forearm ends in a round knob on the elbow joint, the upper arm's end tucked inside it.
#   Sharp corners and folded triangles near the joint are rounded off (round_sharp).
# Rejected on the way (do not bring back): a big ball at the shoulder, a shoulder-muscle-sized ball, a separate
# shoulder pad turning half as far (3 pieces), a socket hollow in the chest ("black hole"), cutting the skin flat across.
# The other modes and BJ_ switches below stay for comparison tests only; the approved settings are the defaults set here.
#   blender -b <thick rigged .blend> --python art/scripts/gen_body_joints_02.py -- <out.blend>
import bpy, bmesh, math, os, sys
from mathutils import Vector, kdtree
from mathutils.bvhtree import BVHTree

# the approved settings (2026-12-04, scratch run "v44c"); an environment variable still overrides one for a test
for _k, _v in {
        "BJ_SHOULDER": "overlap", "BJ_FLAPS": "1", "BJ_CDT_CAP": "1", "BJ_UNFOLD": "2", "BJ_FOLD_MODE": "weld",
        "BJ_RINGS_S": "4", "BJ_RINGS_T": "2", "BJ_RELAX": "25", "BJ_RS_MODE": "arm", "BJ_RS_ARM": "0.85",
        "BJ_BAND_S": "0.6", "BJ_BAND_E": "0.15", "BJ_NO_INSIDE_BAND": "0", "BJ_CAP_RELAX": "120", "BJ_TUCK_TORSO": "1",
        "BJ_EDGE_SMOOTH": "25", "BJ_ROUND_EDGE": "1", "BJ_INSIDE_S": "0", "BJ_RECALC": "1", "BJ_TRI_CAP": "1",
        "BJ_SPHERE_N": "1",
        # the arm's rounded inner side
        "BJ_DOME_HERMITE": "1", "BJ_DOME_SMOOTH": "3", "BJ_DOME_TAN": "1.0", "BJ_DOME_H": "0.5", "BJ_DOME_PAST": "-5",
        "BJ_DOME_ROWS": "7", "BJ_DOME_EDGE": "15", "BJ_DOME_BLEND": "40", "BJ_DOME_FAIR": "1500",
        "BJ_DOME_FAIR_RINGS": "4", "BJ_DOME_FAIR_DROWS": "2", "BJ_DOME_SHARP": "35", "BJ_DOME_SHARP2": "40",
        # the chest's closing patch
        "BJ_PATCH_BULGE": "0", "BJ_PATCH_BLEND": "0", "BJ_PATCH_FAIR": "1500", "BJ_PATCH_SINK": "0.12",
        "BJ_PATCH_RIM_RINGS": "3", "BJ_PATCH_SHARP": "40",
        # the knob inside the joint
        "BJ_KNOB": "0.55"}.items():
    os.environ.setdefault(_k, _v)

OUT = sys.argv[sys.argv.index("--") + 1]
RINGS_S = int(os.environ.get("BJ_RINGS_S", "5"))      # skin rings next to the shoulder cut pulled onto the ball
RINGS_E = int(os.environ.get("BJ_RINGS_E", "3"))      # ... next to the elbow cut
SOCKET = float(os.environ.get("BJ_SOCKET", "0.9"))    # socket radius / ball radius
RS_K = float(os.environ.get("BJ_RS", "1.0"))          # shoulder ball radius x the skin depth over the joint
RE_K = float(os.environ.get("BJ_RE", "1.06"))         # elbow knob radius x the arm's radius at the elbow
CAP_RINGS = 6
NO_INSIDE_BAND = os.environ.get("BJ_NO_INSIDE_BAND") == "1"
CAP_RELAX = int(os.environ.get("BJ_CAP_RELAX", "0"))
TUCK_TORSO = os.environ.get("BJ_TUCK_TORSO") == "1"
SPHERE_NORMALS = os.environ.get("BJ_SPHERE_N") == "1"
ROUND_EDGE = os.environ.get("BJ_ROUND_EDGE") == "1"     # (plain averaging: rounds out notches in the cut edge)
DEBUG = os.environ.get("BJ_DEBUG") == "1"           # (check) arm ball patch red, torso socket patch blue
RS_MODE = os.environ.get("BJ_RS_MODE", "depth")     # "arm": shoulder ball from the upper arm's thickness
RS_ARM_K = float(os.environ.get("BJ_RS_ARM", "1.0"))
RINGS_T = int(os.environ.get("BJ_RINGS_T", "2"))      # torso rings next to the armhole tucked toward the socket
RELAX = int(os.environ.get("BJ_RELAX", "6"))          # smoothing passes on the strip next to each ball
BUILDS = [o.name[:-3] for o in sorted(bpy.data.objects, key=lambda o: o.location.x) if o.type == "ARMATURE" and o.name.endswith("Rig")]   # (any builds: the seven or the ladder, 2026-12-05)


BAND_S = float(os.environ.get("BJ_BAND_S", "0"))    # studs over which the arm's skin eases onto the shoulder ball
BAND_E = float(os.environ.get("BJ_BAND_E", "0"))    # ... onto the elbow knob
SPLIT_OFF = float(os.environ.get("BJ_SPLIT_OFF", "0"))          # rebuilt shoulder: the flat cut this far past the joint
SPLIT_TOWARD_MID = float(os.environ.get("BJ_SPLIT_MID", "0.5"))  # ... facing between the old cut and the body's middle


def smooth01(e0, e1, x):
    t = min(1.0, max(0.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def log(*a):
    print("[Ball]", *a, flush=True)


def boundary_loops(bm):
    adj = {}
    for e in bm.edges:
        if e.is_boundary:
            a, b = e.verts
            adj.setdefault(a, []).append(b)
            adj.setdefault(b, []).append(a)
    seen, loops = set(), []
    for v in adj:
        if v in seen:
            continue
        loop, prev, cur = [v], None, v
        seen.add(v)
        while True:
            nxt = [n for n in adj[cur] if n is not prev and n not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            loop.append(cur)
            seen.add(cur)
        loops.append(loop)
    return loops


def centroid(vs):
    return sum((v.co for v in vs), Vector()) / len(vs)


def rings_from(loop, limit):
    ring = {v: 0 for v in loop}
    front = list(loop)
    for r in range(1, limit + 1):
        nxt = []
        for v in front:
            for e in v.link_edges:
                o = e.other_vert(v)
                if o not in ring:
                    ring[o] = r
                    nxt.append(o)
        front = nxt
    return ring


def to_sphere(bm, loop, p, R, nrings, inside_too, band_w=0.0, unfold=0.0):
    """The cut edge onto the sphere (radius R round p), the skin next to it blended toward it (band_w > 0: over that
    distance in studs, a smooth ease; else over nrings rings); with inside_too every point of the piece inside the
    sphere is pushed out onto it (the ball's own surface)."""
    # FIRST the edge: evened out along the sphere (no zigzag) and set on it, so the skin next to it eases onto the
    # edge where it really ends (done last, it slid under the already smoothed skin and left a folded line)
    if os.environ.get("BJ_FLAPS") == "1":
        remove_flaps(bm, loop)
    n = len(loop)
    orig_loop = [v.co.copy() for v in loop]                  # (the ease is measured from where the edge started)
    P = [p + (v.co - p).normalized() * R for v in loop]
    for _ in range(int(os.environ.get("BJ_EDGE_SMOOTH", "10"))):
        for lam in ((0.5,) if ROUND_EDGE else (0.5, -0.53)):
            P = [P[i] + lam * ((P[i - 1] + P[(i + 1) % n]) * 0.5 - P[i]) for i in range(n)]
            P = [p + (q - p).normalized() * R for q in P]
    old_co = {v: v.co.copy() for v in loop}
    for v, q in zip(loop, P):
        v.co = p + (q - p).normalized() * R
    loopset = set(loop)
    first_row = {e.other_vert(v) for v in loop for e in v.link_edges} - loopset
    # BJ_CARRY: the skin next to the edge moved along with the edge's smoothing (evened out alone, the edge slid up
    # the ball away from its neighbours and left a thin groove round it: the line on top of the ball)
    carry = int(os.environ.get("BJ_CARRY", "0"))
    if carry > 0:
        delta = {v: v.co - old_co[v] for v in loop}
        done, front, f = set(loopset), list(loopset), 1.0
        for k in range(carry):
            f = 1.0 - (k + 1) / (carry + 1)
            nxt = {}
            for v in front:
                for e in v.link_edges:
                    o = e.other_vert(v)
                    if o not in done:
                        nxt.setdefault(o, []).append(delta[v])
            for o, ds in nxt.items():
                delta[o] = sum(ds, Vector()) / len(ds)
                o.co = o.co + delta[o] * f
                done.add(o)
            front = list(nxt)
    if band_w > 0:
        kd = kdtree.KDTree(len(loop))
        for i, q in enumerate(orig_loop):
            kd.insert(q, i)
        kd.balance()
        dist = {v: kd.find(v.co)[2] for v in bm.verts}
        band = [v for v in bm.verts if v not in loopset and dist[v] < band_w]
        weight = {v: (1.0 - smooth01(0.0, band_w, dist[v])) for v in band}
        for v in loop:
            weight[v] = 1.0
    else:
        ring = rings_from(loop, nrings)
        band = [v for v, k in ring.items() if 0 < k <= nrings]
        weight = {v: (1.0 - k / (nrings + 1)) ** 2 for v, k in ring.items()}
    for v in bm.verts:
        d = (v.co - p).length
        if d < 1e-6:
            continue
        f = weight.get(v, 0.0)
        # points inside the ball pushed onto it, except the strip next to the edge (pushed straight out they could land
        # past the edge on the ball's patch and fold over it: the thin lines on top of the ball); those just ease in
        if inside_too and d < R and not (NO_INSIDE_BAND and v in weight):
            f = 1.0
        if f > 0:
            v.co = p + (v.co - p) * ((d + (R - d) * f) / d)
    # smooth the strip between the ball and the untouched skin (Taubin: takes out the crumpled muscle detail where it
    # meets the ball without shrinking it), the ball itself kept on its sphere
    smooth_set = band if os.environ.get("BJ_TIE_FIRST") != "1" else [v for v in band if v not in first_row]
    for _ in range(RELAX):
        for lam in (0.5, -0.53):
            new = {}
            for v in smooth_set:
                nb = [e.other_vert(v).co for e in v.link_edges]
                avg = sum(nb, Vector()) / len(nb)
                new[v] = v.co + (avg - v.co) * lam * weight.get(v, 1.0) ** 0.5
            for v, q in new.items():
                v.co = q
        if inside_too and not NO_INSIDE_BAND:
            for v in smooth_set:
                d = (v.co - p).length
                if d < R:
                    v.co = p + (v.co - p) * (R / d)
    # BJ_LOCK_W: the skin right next to the edge (ease weight at least this) set back exactly on the sphere, so the ball's
    # surface carries on a little past the edge and meets the eased skin without a crease (the cap's ball-shaped
    # normals then match the skin beside it: no shaded line round the edge)
    lock_w = float(os.environ.get("BJ_LOCK_W", "2"))
    if lock_w <= 1.0:
        for v in band:
            if weight.get(v, 0.0) >= lock_w:
                d = (v.co - p).length
                if d > 1e-6:
                    v.co = p + (v.co - p) * (R / d)
    if unfold > 0:
        if os.environ.get("BJ_FOLD_MODE") == "weld":
            weld_folds(bm, loop, p, int(unfold))
        else:
            untangle_band(bm, loop, p, int(unfold))


def remove_flaps(bm, loop):
    """Little tabs on the cut edge: a face made only of edge points, whose middle points belong to nothing else.
    Smoothing the edge folds such a tab back over the ball (the thin line on top of it), so its middle points are
    removed and the edge runs straight along the tab's base."""
    removed = 0
    for _ in range(4):
        loopset = set(loop)
        flaps = {f for v in loop for f in v.link_faces if all(w in loopset for w in f.verts)}
        drop = []
        for f in flaps:
            inner = [w for w in f.verts if len(w.link_faces) == 1]
            if inner and len(inner) <= len(f.verts) - 2:
                drop += inner
        drop = list(dict.fromkeys(drop))
        if not drop:
            break
        for w in drop:
            loop.remove(w)
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
        removed += len(drop)
    if removed:
        print("[Ball]   removed %d edge points sitting on little tabs" % removed, flush=True)


def weld_folds(bm, loop, p, K):
    """Skin triangles next to the edge that face into the ball (folded back over it: the thin line round the ball)
    removed by merging their loose point into the nearest edge point (or the nearest point closer to the edge)."""
    loopset = set(loop)
    total = 0
    for _ in range(6):
        ring = rings_from(loop, K)
        cand = [f for f in {f for v in ring for f in v.link_faces} if all(w in ring for w in f.verts)]
        bad = []
        for f in cand:
            f.normal_update()
            if f.normal.dot((f.calc_center_median() - p).normalized()) < 0.0:
                bad.append(f)
        if not bad:
            break
        # a triangle made only of edge points (a corner of the edge): its middle point is pulled back between the
        # other two (or removed when that triangle is all it belongs to), so the edge no longer doubles back on itself
        pos = {v: i for i, v in enumerate(loop)}
        n = len(loop)
        dropped = False
        for f in bad:
            if not f.is_valid or not all(w in loopset for w in f.verts) or len(f.verts) != 3:
                continue
            ids = [pos[w] for w in f.verts]
            mid = None
            for w in f.verts:
                i = pos[w]
                if (i - 1) % n in ids and (i + 1) % n in ids:
                    mid = w
            if mid is None:
                continue
            a, c2 = loop[(pos[mid] - 1) % n], loop[(pos[mid] + 1) % n]
            R = (a.co - p).length
            if len(mid.link_faces) == 1:
                loop.remove(mid)
                loopset.discard(mid)
                bmesh.ops.delete(bm, geom=[mid], context="VERTS")
                dropped = True
                pos = {v: i for i, v in enumerate(loop)}
                n = len(loop)
            else:
                mid.co = p + (((a.co + c2.co) * 0.5) - p).normalized() * R
            total += 1
        if dropped:
            continue
        target = {}
        for f in bad:
            if not f.is_valid:
                continue
            # the point of the triangle furthest from the edge rings (largest ring number) goes onto its neighbour
            # one ring nearer the edge
            vs = sorted(f.verts, key=lambda w: -ring.get(w, 99))
            v = vs[0]
            if v in loopset or v in target or v in target.values():
                continue
            nb = [e.other_vert(v) for e in v.link_edges if ring.get(e.other_vert(v), 99) < ring.get(v, 99)]
            if not nb:
                continue
            t = min(nb, key=lambda w: (w.co - v.co).length)
            if t in target:
                continue
            target[v] = t
        if not target:
            break
        bmesh.ops.weld_verts(bm, targetmap=target)
        total += len(target)
    left = 0
    ring = rings_from(loop, K)
    for f in {f for v in ring for f in v.link_faces if f.is_valid}:
        if all(w in ring for w in f.verts):
            f.normal_update()
            if f.normal.dot((f.calc_center_median() - p).normalized()) < 0.0:
                left += 1
                if os.environ.get("BJ_FOLD_DEBUG") == "1":
                    pos = {v: i for i, v in enumerate(loop)}
                    print("[Ball]     left: rings %s, loop idx %s, faces/pt %s, dist %s, dot %.2f, n=%d" % (
                        [ring.get(w) for w in f.verts], [pos.get(w) for w in f.verts], [len(w.link_faces) for w in f.verts],
                        ["%.3f" % (w.co - p).length for w in f.verts],
                        f.normal.dot((f.calc_center_median() - p).normalized()), len(loop)), flush=True)
    print("[Ball]   folded skin next to the edge: merged %d points, %d folded triangles left" % (total, left), flush=True)


def untangle_band(bm, loop, p, K):
    """The skin rings next to the edge seen flat (stereographic, like the cap): skin triangles that turned over (they
    fold back over the ball and draw a thin line round it) smoothed out in the flat view until none is turned over,
    each point keeping its distance from the joint."""
    c = (centroid(loop) - p).normalized()
    e1 = c.orthogonal().normalized()
    e2 = c.cross(e1)

    def fwd(co):
        u = (co - p).normalized()
        k = 1.0 + u.dot(c)
        return Vector((u.dot(e1) / k, u.dot(e2) / k))

    def back(q, d):
        r2 = q.length_squared
        return p + ((e1 * (2 * q.x) + e2 * (2 * q.y) + c * (1 - r2)) / (1 + r2)).normalized() * d

    ring = rings_from(loop, K + 1)
    movable = {v for v, k in ring.items() if 1 <= k <= K}
    Q = {v: fwd(v.co) for v in ring}
    D = {v: (v.co - p).length for v in movable}
    faces = {f for v in movable for f in v.link_faces if all(w in Q for w in f.verts)}

    def area(f):
        vs = [Q[w] for w in f.verts]
        a = 0.0
        for i in range(len(vs)):
            a += vs[i - 1].x * vs[i].y - vs[i].x * vs[i - 1].y
        return a
    sgn = 1.0 if sum(1 if area(f) > 0 else -1 for f in faces) > 0 else -1.0
    first = sum(1 for f in faces if area(f) * sgn <= 0)
    it = 0
    for it in range(200):
        bad = [f for f in faces if area(f) * sgn <= 0]
        if not bad:
            break
        region = {w for f in bad for w in f.verts if w in movable}
        for _ in range(1 + it // 20):                     # widen the smoothed patch if it keeps failing
            region |= {e.other_vert(w) for w in region for e in w.link_edges if e.other_vert(w) in movable}
        new = {}
        for w in region:
            nb = [Q[e.other_vert(w)] for e in w.link_edges if e.other_vert(w) in Q]
            new[w] = Q[w] + (sum(nb, Vector((0, 0))) / len(nb) - Q[w]) * 0.5
        Q.update(new)
    left = sum(1 for f in faces if area(f) * sgn <= 0)
    for v in movable:
        v.co = back(Q[v], D[v])
    print("[Ball]   skin next to the edge: %d turned-over triangles, %d left after %d passes" % (first, left, it), flush=True)


def unfold_edge(bm, loop, p, band, margin_deg):
    """Skin next to the edge that slid in over the ball (seen from the joint it sits inside the edge ring, so its faces
    fold back over the ball: the thin line round the ball) moved back out past the edge, its distance kept."""
    c = (centroid(loop) - p).normalized()
    ang = lambda co: (co - p).normalized().angle(c, 0.0)
    th_loop = [ang(v.co) for v in loop]
    bset = [v for v in band if v not in set(loop)]
    if not bset:
        return
    s = 1.0 if sorted(ang(v.co) for v in bset)[len(bset) // 2] > sorted(th_loop)[len(th_loop) // 2] else -1.0
    kd = kdtree.KDTree(len(loop))
    for i, v in enumerate(loop):
        kd.insert((v.co - p).normalized(), i)
    kd.balance()
    m = math.radians(margin_deg)
    fixed = 0
    for _ in range(3):                                   # the next row out may now sit inside the moved one: repeat
        for v in bset:
            dvec = v.co - p
            d = dvec.length
            if d < 1e-6:
                continue
            u = dvec / d
            near3 = [th_loop[i] for _co, i, _dd in kd.find_n(u, 3)]
            lim = max(near3) if s > 0 else min(near3)
            th = u.angle(c, 0.0)
            want = lim + s * m
            if (th - want) * s < 0:                      # inside the edge (or too close to it)
                axis = c.cross(u)
                if axis.length < 1e-8:
                    continue
                from mathutils import Quaternion
                u2 = Quaternion(axis.normalized(), want - th) @ u
                v.co = p + u2 * d
                fixed += 1
    print("[Ball]   unfolded %d skin points next to the edge" % fixed, flush=True)


def sphere_cap_cdt(bm, loop, p, R, deform, gi, dbg=0, ball=True):
    """The ball's patch made flat first (stereographic: the edge ring seen from the far side of the ball), filled with
    evenly spaced points and triangulated there, then wrapped back onto the ball: a flat triangulation inside a ring
    can't fold, so no triangle on the ball turns inside out (those folded slivers drew the thin line round its edge)."""
    from mathutils import geometry
    n = len(loop)
    c = (centroid(loop) - p).normalized()
    # which side of the ball the patch covers: away from the piece for a ball, into it for a socket. The cut edge's
    # own centre said so on the six approved builds; on skeleton v2's shorter forearms (2026-12-04) the edge sat just
    # past the joint, the knob's patch was built INTO the forearm (flat top, piece inside out). Only when the edge's
    # side disagrees with the piece's side is the piece's side used, so the approved builds are unchanged.
    loopset_ = set(loop)
    rest_ = [v.co for v in bm.verts if v not in loopset_]
    if rest_:
        body_ = sum(rest_, Vector((0, 0, 0))) / len(rest_)
        want_ = (p - body_) if ball else (body_ - p)
        if want_.length > 1e-6 and c.dot(want_.normalized()) < 0:
            c = want_.normalized()
    e1 = c.orthogonal().normalized()
    e2 = c.cross(e1)

    def fwd(co):
        u = (co - p).normalized()
        k = 1.0 + u.dot(c)
        return Vector((u.dot(e1) / k, u.dot(e2) / k))

    def back(q):
        r2 = q.length_squared
        return p + ((e1 * (2 * q.x) + e2 * (2 * q.y) + c * (1 - r2)) / (1 + r2)).normalized() * R

    P = [fwd(v.co) for v in loop]
    h = sorted((P[i] - P[i - 1]).length for i in range(n))[n // 2] * float(os.environ.get("BJ_CDT_H", "1.0"))
    lo = Vector((min(q.x for q in P), min(q.y for q in P)))
    hi = Vector((max(q.x for q in P), max(q.y for q in P)))
    inner = []
    y, row = lo.y + h * 0.5, 0
    while y < hi.y:
        x = lo.x + h * (0.5 + 0.5 * (row % 2))
        while x < hi.x:
            q = Vector((x, y))
            if _inside(q, P):
                dmin = min(_seg_dist(q, P[i - 1], P[i]) for i in range(n))
                if dmin > 0.6 * h:
                    inner.append(q)
            x += h
        y += h * 0.866
        row += 1
    pts = P + inner
    out = geometry.delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-9)
    overts, ofaces, orig = out[0], out[2], out[3]
    if len(overts) != len(pts):
        print("[Ball]   flat cap: the edge ring crosses itself, kept the old patch", flush=True)
        return None
    # each output point back to its input point
    idx = []
    for i in range(len(overts)):
        idx.append(orig[i][0] if orig[i] else i)
    # a few smoothing passes in the flat plane (inside points only) for even triangles
    nb = {}
    for f in ofaces:
        for a in range(len(f)):
            i, j = idx[f[a]], idx[f[(a + 1) % len(f)]]
            nb.setdefault(i, set()).add(j)
            nb.setdefault(j, set()).add(i)
    Q = list(pts)
    for _ in range(int(os.environ.get("BJ_CDT_RELAX", "8"))):
        Q2 = list(Q)
        for i in range(n, len(Q)):
            if nb.get(i):
                Q2[i] = sum((Q[j] for j in nb[i]), Vector((0, 0))) / len(nb[i])
        Q = Q2
    verts = list(loop) + [bm.verts.new(back(q)) for q in Q[n:]]
    faces = []
    for f in ofaces:
        vs = [verts[idx[i]] for i in f]
        if len(set(vs)) < 3:
            continue
        try:
            faces.append(bm.faces.new(vs))
        except ValueError:
            pass
    # one winding for the whole patch, facing out of the ball
    out_votes = 0
    for f in faces:
        f.normal_update()
        out_votes += 1 if f.normal.dot(f.calc_center_median() - p) > 0 else -1
    for f in faces:
        if out_votes < 0:
            f.normal_flip()
        f.smooth = True
        if DEBUG and dbg:
            f.material_index = dbg
    for v in verts[n:]:
        v[deform][gi] = 1.0
    if SPHERE_NORMALS and ball:
        lay = bm.verts.layers.float_vector.get("sph_n")
        for v in verts:
            v[lay] = (v.co - p).normalized()
    flipped = sum(1 for f in faces if f.normal.dot(f.calc_center_median() - p) < 0)
    print("[Ball]   flat cap: %d points, %d triangles, %d facing in" % (len(verts) - n, len(faces), flipped), flush=True)
    return len(faces)


def _inside(q, P):
    c, n = False, len(P)
    for i in range(n):
        a, b = P[i - 1], P[i]
        if (a.y > q.y) != (b.y > q.y) and q.x < (b.x - a.x) * (q.y - a.y) / (b.y - a.y) + a.x:
            c = not c
    return c


def _seg_dist(q, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (q - a).dot(ab) / max(ab.length_squared, 1e-12)))
    return (a + ab * t - q).length


def sphere_cap(bm, loop, p, R, deform, gi, dbg=0, ball=True):
    if os.environ.get("BJ_CDT_CAP") == "1":
        r = sphere_cap_cdt(bm, loop, p, R, deform, gi, dbg, ball)
        if r is not None:
            return r
    n = len(loop)
    c = (centroid(loop) - p).normalized()
    d0 = [(v.co - p).normalized() for v in loop]
    rows = [loop]
    for k in range(1, CAP_RINGS):
        t = k / CAP_RINGS
        rows.append([bm.verts.new(p + d0[i].slerp(c, t, c) * R) for i in range(n)])
    pole = bm.verts.new(p + c * R)
    # spread the patch evenly over the ball (rows slid straight from a curvy edge cross each other and fold, which
    # shows as thin lines): each inside point to its grid neighbours' middle, back onto the sphere
    for _ in range(CAP_RELAX):
        grid = [[v.co.copy() for v in r] for r in rows] + [[pole.co.copy()] * n]
        for k in range(1, CAP_RINGS):
            for i in range(n):
                q = (grid[k][i - 1] + grid[k][(i + 1) % n] + grid[k - 1][i] + grid[k + 1][i]) * 0.25
                rows[k][i].co = p + (q - p).normalized() * R
    faces = []
    for k in range(CAP_RINGS - 1):
        A, Bq = rows[k], rows[k + 1]
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((A[i], A[j], Bq[j], Bq[i])))
    for i in range(n):
        faces.append(bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], pole)))
    for f in faces:
        f.normal_update()
        if f.normal.dot(f.calc_center_median() - p) < 0:
            f.normal_flip()
        f.smooth = True
        if DEBUG and dbg:
            f.material_index = dbg
    if os.environ.get("BJ_TRI_CAP") == "1":       # (warped four-sided faces on the ball fold and shade dark)
        res = bmesh.ops.triangulate(bm, faces=faces, quad_method="BEAUTY", ngon_method="BEAUTY")
        faces = res["faces"]
    for v in [v for r in rows[1:] for v in r] + [pole]:
        v[deform][gi] = 1.0
    if SPHERE_NORMALS and ball:
        # the ball and its edge shade as the ball (straight out from the joint); an edge point's own averaged normal
        # leaned toward the arm's skin and darkened the ball faces next to it
        lay = bm.verts.layers.float_vector.get("sph_n")
        for v in [v for r in rows for v in r] + [pole]:
            v[lay] = (v.co - p).normalized()
    return len(faces)


def _plane_normal(loop):
    """Newell's method: the cut edge's average facing direction."""
    nrm = Vector()
    n = len(loop)
    for i in range(n):
        a, b = loop[i].co, loop[(i + 1) % n].co
        nrm += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
    return nrm.normalized()


def e_any(A):
    return A.orthogonal().normalized()


def dome_cap(bm, loop, p, away_from, deform, gi, dbg=0):
    """The upper arm's top closed like the reference game's arm pieces: a rounded end that carries on from the arm's
    own outline and reaches past the joint into the chest, so it slides inside the torso as the arm moves (no ball
    showing). away_from: a point inside the arm (the elbow) so the dome points the other way."""
    n = len(loop)
    # the cut edge zigzags along the triangles it followed (a staircase that shows as a crease along the arm's top):
    # evened into a smooth curve first, the skin right next to it moved along
    es = int(os.environ.get("BJ_DOME_EDGE", "0"))
    if es > 0:
        old = {v: v.co.copy() for v in loop}
        P = [v.co.copy() for v in loop]
        for _ in range(es):
            for lam in (0.5, -0.53):
                P = [P[i] + lam * ((P[i - 1] + P[(i + 1) % n]) * 0.5 - P[i]) for i in range(n)]
        for v, q in zip(loop, P):
            v.co = q
        lset = set(loop)
        for v in loop:
            d = v.co - old[v]
            for e in v.link_edges:
                o = e.other_vert(v)
                if o not in lset:
                    o.co += d * 0.5
    C = centroid(loop)
    A = _plane_normal(loop)
    if A.dot(C - away_from) < 0:
        A = -A
    rm = sum((v.co - C).length for v in loop) / n
    h = max(float(os.environ.get("BJ_DOME_H", "0.8")) * rm, (p - C).dot(A) + float(os.environ.get("BJ_DOME_PAST", "0.5")) * rm)
    K = int(os.environ.get("BJ_DOME_ROWS", "7"))
    rows = [loop]
    Pp = C + A * h
    loopset = set(loop)
    if os.environ.get("BJ_DOME_HERMITE", "1") == "1":
        # each line from the edge to the tip leaves the edge in the same direction the arm's skin arrives at it (no
        # crease where the skin ends) and reaches the tip flat (round top)
        kT = float(os.environ.get("BJ_DOME_TAN", "0.9"))
        curves = []
        for v in loop:
            sk = [e.other_vert(v).co for e in v.link_edges if e.other_vert(v) not in loopset]
            S = sum(sk, Vector()) / len(sk) if sk else C
            T = (v.co - S).normalized()
            rad = (v.co - C) - A * (v.co - C).dot(A)
            rad = rad.normalized() if rad.length > 1e-8 else e_any(A)
            L0 = (Pp - v.co).length * kT
            curves.append((v.co.copy(), T * L0, -rad * L0))
        grid = []
        for k in range(1, K):
            t = k / K
            h00, h10, h01, h11 = 2 * t ** 3 - 3 * t ** 2 + 1, t ** 3 - 2 * t ** 2 + t, -2 * t ** 3 + 3 * t ** 2, t ** 3 - t ** 2
            grid.append([P0 * h00 + m0 * h10 + Pp * h01 + m1 * h11 for P0, m0, m1 in curves])
        # rows evened out along themselves, more toward the tip (the edge's dents fade out instead of making star creases)
        for k in range(len(grid)):
            for _ in range(int(os.environ.get("BJ_DOME_SMOOTH", "3")) * (k + 1)):
                g = grid[k]
                grid[k] = [g[i] + 0.5 * ((g[i - 1] + g[(i + 1) % n]) * 0.5 - g[i]) for i in range(n)]
        for g in grid:
            rows.append([bm.verts.new(q) for q in g])
    else:
        # each row a smoother copy of the edge's outline (the edge's dents scaled straight in made star-shaped creases),
        # the bumps along the arm's direction faded out toward the tip
        off = [v.co - C for v in loop]
        sm = int(os.environ.get("BJ_DOME_SMOOTH", "6"))
        rnd = float(os.environ.get("BJ_DOME_ROUND", "0"))
        for k in range(1, K):
            for _ in range(sm):
                off = [off[i] + 0.5 * ((off[i - 1] + off[(i + 1) % n]) * 0.5 - off[i]) for i in range(n)]
            if rnd > 0:
                # the outline turned rounder row by row (the arm's muscle bumps scaled in made the end lumpy)
                w = rnd * (k / K) ** 0.6
                o2 = []
                for o in off:
                    op = o - A * o.dot(A)
                    tgt = op.normalized() * rm if op.length > 1e-8 else op
                    o2.append(op * (1 - w) + tgt * w + A * o.dot(A) * (1 - w))
                off = o2
            phi = (k / K) * math.pi * 0.5
            rows.append([bm.verts.new(C + (o - A * o.dot(A)) * math.cos(phi) + A * (o.dot(A) * math.cos(phi) + h * math.sin(phi))) for o in off])
    pole = bm.verts.new(Pp)
    faces = []
    for k in range(K - 1):
        P0, P1 = rows[k], rows[k + 1]
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((P0[i], P0[j], P1[j], P1[i])))
    for i in range(n):
        faces.append(bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], pole)))
    res = bmesh.ops.triangulate(bm, faces=faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    faces = res["faces"]
    # the arm's skin and the rounded end blended where they meet (no crease along the old cut)
    blend = int(os.environ.get("BJ_DOME_BLEND", "0"))
    if blend > 0:
        dome = {v for r in rows[1:] for v in r} | {pole}
        wts = {}
        for v, k in rings_from(loop, 4).items():
            wts[v] = 0.0 if v in dome else {0: 1.0, 1: 0.8, 2: 0.5, 3: 0.25, 4: 0.1}.get(k, 0.0)
        for k, r in enumerate(rows[1:4]):
            for v in r:
                wts[v] = (0.8, 0.5, 0.25)[k]
        for _ in range(blend):
            for lam in (0.5, -0.53):
                new = {}
                for v, w in wts.items():
                    if w <= 0:
                        continue
                    nbv = [e.other_vert(v).co for e in v.link_edges]
                    new[v] = v.co + (sum(nbv, Vector()) / len(nbv) - v.co) * lam * w
                for v, q in new.items():
                    v.co = q
    dfair = int(os.environ.get("BJ_DOME_FAIR", "0"))
    if dfair > 0:
        # the rounded end and the arm's skin next to it shaped as one smooth surface (the skin's hollow near the top
        # of the old cut made a crease against the rounded end)
        nd = int(os.environ.get("BJ_DOME_FAIR_DROWS", "99"))
        dome = [v for r in rows[1:1 + nd] for v in r] + ([pole] if nd >= len(rows) else [])
        ring_a = rings_from(loop, int(os.environ.get("BJ_DOME_FAIR_RINGS", "4")))
        free = list(set(dome) | set(ring_a))
        region = set(free)
        for v in list(region):
            for e in v.link_edges:
                region.add(e.other_vert(v))
        nbr = {v: [e.other_vert(v) for e in v.link_edges] for v in region}
        for _ in range(dfair):
            Lp = {v: sum((w.co for w in nbr[v]), Vector()) / len(nbr[v]) - v.co for v in region}
            for v in free:
                bi = sum((Lp.get(w, Vector()) for w in nbr[v]), Vector()) / len(nbr[v]) - Lp[v]
                v.co = v.co - bi * 0.2
    sharp_deg = float(os.environ.get("BJ_DOME_SHARP", "0"))
    fixed_sharp = 0
    if sharp_deg > 0:
        # any sharp corner left near the joint (a V where the skin meets the rounded end) rounded off locally
        zone = set(v for r in rows for v in r) | {pole} | set(rings_from(loop, 6))
        for _ in range(6):
            bad_v = set()
            for v in zone:
                for e in v.link_edges:
                    if len(e.link_faces) == 2:
                        f1, f2 = e.link_faces
                        f1.normal_update(); f2.normal_update()
                        if math.degrees(f1.normal.angle(f2.normal, 0.0)) > sharp_deg:
                            bad_v.update(e.verts)
            bad_v &= zone
            if not bad_v:
                break
            grow = set(bad_v)
            for v in bad_v:
                grow.update(e.other_vert(v) for e in v.link_edges if e.other_vert(v) in zone)
            fixed_sharp = max(fixed_sharp, len(bad_v))
            for _i in range(15):
                for lam in (0.5, -0.53):
                    new = {v: v.co + (sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) - v.co) * lam for v in grow}
                    for v, q in new.items():
                        v.co = q
    for f in faces:
        f.smooth = True
        if DEBUG and dbg:
            f.material_index = dbg
    for v in [v for r in rows[1:] for v in r] + [pole]:
        v[deform][gi] = 1.0
    if sharp_deg > 0:
        print("[Ball]   arm end: rounded off sharp corners (up to %d points)" % fixed_sharp, flush=True)
    asharp = float(os.environ.get("BJ_DOME_SHARP2", "0"))
    if asharp > 0:
        zone_a = set(v for r in rows for v in r) | {pole} | set(rings_from(loop, 10))
        print("[Ball]   arm end: wider rounding, %d sharp points" % round_sharp(zone_a, asharp, flatten=False), flush=True)
    print("[Ball]   arm end: rounded dome %.2f deep (outline %.2f across), %d faces" % (h, rm, len(faces)), flush=True)
    return len(faces)



def _face_out(bm_):
    """recalc_face_normals, then a signed-volume check: on a few pieces (the straight-arm forearms of skeleton v2,
    2026-12-04: Skinny/Muscular/BigBuff lower arms) recalc picked the wrong side for the WHOLE piece; a closed piece
    with negative volume is turned the right way out."""
    bmesh.ops.recalc_face_normals(bm_, faces=bm_.faces)
    vol = 0.0
    for f in bm_.faces:
        vs = [v.co for v in f.verts]
        for i in range(1, len(vs) - 1):
            vol += vs[0].dot(vs[i].cross(vs[i + 1]))
    if vol < 0:
        bmesh.ops.reverse_faces(bm_, faces=bm_.faces)


def membrane_cap(bm, loop, inside_pt, deform, gi, dbg=0, extra_free=()):
    """The torso's shoulder opening closed by a smooth, slightly domed patch (seen only under a raised arm)."""
    from mathutils import geometry
    n = len(loop)
    C = centroid(loop)
    N = _plane_normal(loop)
    if N.dot(C - inside_pt) < 0:
        N = -N
    e1 = N.orthogonal().normalized()
    e2 = N.cross(e1)
    rm0 = sum((v.co - C).length for v in loop) / n
    # the opening seen from a point inside the chest (stereographic), so an opening that isn't flat doesn't fold
    # over itself in the flat view
    Qc = C - N * rm0 * float(os.environ.get("BJ_PATCH_EYE", "1.0"))
    Dm = sum((v.co - Qc).length for v in loop) / n

    def fwd2(co):
        u = (co - Qc).normalized()
        k = 1.0 + u.dot(N)
        return Vector((u.dot(e1) / k, u.dot(e2) / k))

    def back2(q):
        r2 = q.length_squared
        return Qc + ((e1 * (2 * q.x) + e2 * (2 * q.y) + N * (1 - r2)) / (1 + r2)).normalized() * Dm
    P = [fwd2(v.co) for v in loop]
    h = sorted((P[i] - P[i - 1]).length for i in range(n))[n // 2]
    lo = Vector((min(q.x for q in P), min(q.y for q in P)))
    hi = Vector((max(q.x for q in P), max(q.y for q in P)))
    inner, y, row = [], lo.y + h * 0.5, 0
    while y < hi.y:
        x = lo.x + h * (0.5 + 0.5 * (row % 2))
        while x < hi.x:
            q = Vector((x, y))
            if _inside(q, P) and min(_seg_dist(q, P[i - 1], P[i]) for i in range(n)) > 0.6 * h:
                inner.append(q)
            x += h
        y += h * 0.866
        row += 1
    pts = P + inner
    out = geometry.delaunay_2d_cdt(pts, [], [list(range(n))], 1, 1e-9)
    if len(out[0]) != len(pts):
        dmin = min((P[i] - P[j]).length for i in range(n) for j in range(i + 1, n))
        d3 = min((loop[i].co - loop[j].co).length for i in range(n) for j in range(i + 1, n))
        print("[Ball]   torso patch: the opening crosses itself in the flat view (%d -> %d pts, closest flat %.5f, 3D %.5f)" % (
            len(pts), len(out[0]), dmin, d3), flush=True)
    orig = out[3]
    idx = [orig[i][0] if orig[i] else i for i in range(len(out[0]))]
    verts = list(loop) + [bm.verts.new(back2(q)) for q in inner]
    faces = []
    for f in out[2]:
        vs = [verts[idx[i]] for i in f if idx[i] < len(verts)]
        if len(set(vs)) == 3:
            try:
                faces.append(bm.faces.new(vs))
            except ValueError:
                pass
    nb = {v: {e.other_vert(v) for e in v.link_edges} for v in verts[n:]}
    for _ in range(300):                                   # a smooth skin stretched over the opening
        new = {v: sum((w.co for w in nb[v]), Vector()) / len(nb[v]) for v in nb if nb[v]}
        for v, q in new.items():
            v.co = q
    # a gentle outward dome, highest in the middle
    ring = rings_from(loop, 999)
    kmax = max([ring.get(v, 0) for v in verts[n:]] + [1])
    rm = sum((v.co - C).length for v in loop) / n
    bulge = float(os.environ.get("BJ_PATCH_BULGE", "0.15")) * rm
    for v in verts[n:]:
        v.co += N * bulge * math.sin(0.5 * math.pi * min(1.0, ring.get(v, kmax) / kmax))
    fair = int(os.environ.get("BJ_PATCH_FAIR", "0"))
    if fair > 0:
        # hole filling: the patch shaped so it carries on the chest's own curve from the skin around it (bending kept
        # smooth across the old edge: no shelf, no dent, no crease)
        free = list(dict.fromkeys(list(verts[n:]) + [v for v in extra_free if v.is_valid and (
            v not in set(loop) or os.environ.get("BJ_PATCH_RIM_RINGS", "0") != "0")]))
        fset = set(free)
        region = set(free) | set(loop)
        for v in list(region):
            for e in v.link_edges:
                region.add(e.other_vert(v))
        nbr = {v: [e.other_vert(v) for e in v.link_edges] for v in region}
        for _ in range(fair):
            Lp = {}
            for v in region:
                nb = nbr[v]
                Lp[v] = sum((w.co for w in nb), Vector()) / len(nb) - v.co
            for v in free:
                nb = nbr[v]
                bi = sum((Lp.get(w, Vector()) for w in nb), Vector()) / len(nb) - Lp[v]
                v.co = v.co - bi * 0.2
    sink = float(os.environ.get("BJ_PATCH_SINK", "0"))
    if sink > 0:
        # the patch dipped inward under the arm (it bulged up through the shoulder as a ridge): nothing at its edge,
        # most in its middle
        ring2 = rings_from(loop, 999)
        km = max([ring2.get(v, 0) for v in verts[n:]] + [1])
        for v in verts[n:]:
            v.co -= N * sink * rm0 * math.sin(0.5 * math.pi * min(1.0, ring2.get(v, km) / km))
    psharp = float(os.environ.get("BJ_PATCH_SHARP", "0"))
    if psharp > 0:
        zone_p = set(verts) | set(rings_from(loop, 3))
        nfix = round_sharp(zone_p, psharp)
        print("[Ball]   torso patch: rounded off %d sharp/folded points" % nfix, flush=True)
    # the patch blended into the torso around it (no crease along the old opening): the opening's edge and two rings of
    # skin on each side smoothed together, less and less away from the edge
    blend = int(os.environ.get("BJ_PATCH_BLEND", "0"))
    if blend > 0:
        patch = set(verts[n:])
        wts = {}
        for v, k in rings_from(loop, 3).items():
            wts[v] = 1.0 if v in patch else {0: 0.8, 1: 0.5, 2: 0.25, 3: 0.1}.get(k, 0.0)
        for v in patch:
            wts[v] = 1.0
        for _ in range(blend):
            for lam in (0.5, -0.53):
                new = {}
                for v, w in wts.items():
                    if w <= 0:
                        continue
                    nbv = [e.other_vert(v).co for e in v.link_edges]
                    new[v] = v.co + (sum(nbv, Vector()) / len(nbv) - v.co) * lam * w
                for v, q in new.items():
                    v.co = q
    for f in faces:
        f.normal_update()
    if sum(1 if f.normal.dot(N) > 0 else -1 for f in faces) < 0:
        for f in faces:
            f.normal_flip()
    for f in faces:
        f.smooth = True
        if DEBUG and dbg:
            f.material_index = dbg
    for v in verts[n:]:
        v[deform].clear()
        v[deform][gi] = 1.0
    print("[Ball]   torso patch: %d points, %d triangles" % (len(verts) - n, len(faces)), flush=True)
    return len(faces)


def capsule_end(bm, loop, p, ax_down, R, deform, gi, k_tube=6, k_dome=6):
    """The arm carried on as a full tube from its cut ring up to the joint, ending in a half-ball centred on the joint
    (radius R): a capsule end the arm's own width, in line with it, that looks the same whichever way the arm turns."""
    n = len(loop)
    up = -ax_down
    rows = [loop]
    base = [v.co.copy() for v in loop]
    dirs = []
    for q in base:
        r_ = (q - p) - ax_down * (q - p).dot(ax_down)
        dirs.append(r_.normalized() if r_.length > 1e-8 else ax_down.orthogonal().normalized())
    # the tube: each ring point slides up to the joint's level while easing onto a circle of radius R
    for k in range(1, k_tube + 1):
        t = k / k_tube
        s = t * t * (3 - 2 * t)
        ring = []
        for q, d in zip(base, dirs):
            tgt = p + d * R
            lvl = q + up * ((p - q).dot(up)) * t       # height goes up linearly
            rad_now = (lvl - p) - up * (lvl - p).dot(up)
            ring.append(p + up * (lvl - p).dot(up) + (rad_now * (1 - s) + d * R * s))
        rows.append([bm.verts.new(c) for c in ring])
    # the half-ball on top
    for k in range(1, k_dome):
        phi = (k / k_dome) * math.pi * 0.5
        rows.append([bm.verts.new(p + d * R * math.cos(phi) + up * R * math.sin(phi)) for d in dirs])
    pole = bm.verts.new(p + up * R)
    faces = []
    for k in range(len(rows) - 1):
        A_, B_ = rows[k], rows[k + 1]
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((A_[i], A_[j], B_[j], B_[i])))
    for i in range(n):
        faces.append(bm.faces.new((rows[-1][i], rows[-1][(i + 1) % n], pole)))
    res = bmesh.ops.triangulate(bm, faces=faces, quad_method="BEAUTY", ngon_method="BEAUTY")
    for f in res["faces"]:
        f.smooth = True
    for v in [v for r in rows[1:] for v in r] + [pole]:
        v[deform].clear()
        v[deform][gi] = 1.0
    # the join between the old skin and the new tube smoothed
    zone = set(rings_from(loop, 3)) | {v for r in rows[1:4] for v in r}
    for _ in range(int(os.environ.get("BJ_CAPSULE_BLEND", "20"))):
        for lam in (0.5, -0.53):
            new = {v: v.co + (sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) - v.co) * lam
                   for v in zone}
            for v, q in new.items():
                v.co = q
    return len(res["faces"])


def shoulder_pad(skin_tris, p, R_out, r_in, segs=48, smooth_it=12):
    """A closed shoulder pad: a ball round the joint whose every point is pushed out (along its line from the joint)
    onto the original shoulder-muscle skin where that skin is, and pulled in to r_in (inside the arm's rounded top)
    everywhere else; the step between the two rounded off. Returns a new bmesh."""
    from mathutils import Matrix
    tree = BVHTree.FromPolygons([v for v in skin_tris[0]], skin_tris[1])
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=segs * 2 // 3, radius=R_out,
                              matrix=Matrix.Translation(p), calc_uvs=False)
    rad = {}
    on_skin = {}
    for v in bm.verts:
        d = (v.co - p).normalized()
        hit = tree.ray_cast(p, d, R_out * 2.5)
        last = None
        tries = 0
        while hit[0] is not None and tries < 8:            # keep going: use the OUTERMOST skin along this line
            last = hit[0]
            tries += 1
            hit = tree.ray_cast(last + d * 1e-4, d, R_out * 2.5)
        if last is not None:
            rad[v] = (last - p).length + 0.002
            on_skin[v] = True
        else:
            rad[v] = r_in
            on_skin[v] = False
    # round off the rim: smooth the distance from the joint over the ball, only near the step
    near = set()
    for v in bm.verts:
        if any(on_skin[e.other_vert(v)] != on_skin[v] for e in v.link_edges):
            near.add(v)
    for _ in range(int(os.environ.get("BJ_PAD_RINGS", "3"))):
        near |= {e.other_vert(v) for v in near for e in v.link_edges}
    for _ in range(smooth_it):
        new = {}
        for v in near:
            nb = [rad[e.other_vert(v)] for e in v.link_edges]
            new[v] = 0.5 * rad[v] + 0.5 * sum(nb) / len(nb)
        rad.update(new)
    for v in bm.verts:
        v.co = p + (v.co - p).normalized() * rad[v]
    for f in bm.faces:
        f.smooth = True
    return bm, sum(1 for v in bm.verts if on_skin[v])


def round_sharp(zone, deg, rounds=10, iters=15, flatten=True):
    """Any sharp corner or folded triangle among these points rounded off locally (Taubin smoothing of the bad spot and
    its neighbours, repeated until none is left). Returns how many points were sharp at the start."""
    zone = {v for v in zone if v.is_valid}
    first = None
    for _ in range(rounds):
        bad = set()
        for v in zone:
            for e in v.link_edges:
                if len(e.link_faces) == 2:
                    f1, f2 = e.link_faces
                    f1.normal_update(); f2.normal_update()
                    if math.degrees(f1.normal.angle(f2.normal, 0.0)) > deg:
                        bad.update(w for w in e.verts if w in zone)
        if first is None:
            first = len(bad)
        if not bad:
            break
        grow = set(bad)
        for _g in range(2):
            grow |= {e.other_vert(v) for v in grow for e in v.link_edges if e.other_vert(v) in zone}
        for _i in range(iters):
            for lam in (0.5, -0.53):
                new = {v: v.co + (sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges) - v.co) * lam
                       for v in grow}
                for v, q in new.items():
                    v.co = q
        # badly folded spots (a triangle turned right over) flattened outright: plain averaging unfolds them
        folded = set()
        for v in (bad if flatten else ()):
            for e in v.link_edges:
                if len(e.link_faces) == 2:
                    f1, f2 = e.link_faces
                    f1.normal_update(); f2.normal_update()
                    if math.degrees(f1.normal.angle(f2.normal, 0.0)) > 110:
                        folded.update(w for w in e.verts if w in zone)
        if folded:
            fz = set(folded)
            fz |= {e.other_vert(v) for v in fz for e in v.link_edges if e.other_vert(v) in zone}
            for _i in range(30):
                new = {v: v.co * 0.5 + 0.5 * sum((e.other_vert(v).co for e in v.link_edges), Vector()) / len(v.link_edges)
                       for v in fz}
                for v, q in new.items():
                    v.co = q
    return first or 0


def rigid(o, bm, keep):
    """Every point of this piece on bone `keep` only."""
    deform = bm.verts.layers.deform.verify()
    gi = o.vertex_groups[keep].index
    for v in bm.verts:
        v[deform].clear()
        v[deform][gi] = 1.0
    return deform, gi


def measure_depth(b, rig, p, sx):
    parts = [bpy.data.objects[b + "_" + n] for n in ("UpperTorso", "LeftUpperArm", "RightUpperArm")]
    bb = bmesh.new()
    for o in parts:
        me = o.data.copy()
        me.transform(rig.matrix_world.inverted() @ o.matrix_world)
        bb.from_mesh(me)
        bpy.data.meshes.remove(me)
    tree = BVHTree.FromBMesh(bb)
    ds = []
    for d in ((0, 0, 1), (sx, 0, 0), (sx * 0.7, 0, 0.7), (0, -1, 0), (0, 1, 0)):
        hit = tree.ray_cast(p, Vector(d))[0]
        if hit is not None:
            ds.append((hit - p).length)
    bb.free()
    return min(ds)


def normals_now(o):
    me = o.data
    per = [Vector() for _ in me.vertices]
    for li, l in enumerate(me.loops):
        per[l.vertex_index] += Vector(me.corner_normals[li].vector)
    return [n.normalized() if n.length > 0 else Vector((0, 0, 1)) for n in per]


SAVED = {}
for o in bpy.data.objects:
    if o.type == "MESH" and o.vertex_groups.get("UpperTorso"):
        SAVED[o.name] = (normals_now(o), [v.co.copy() for v in o.data.vertices])

SHELL_CAP = (os.environ.get("BJ_SHOULDER") == "shell" and os.environ.get("BJ_SHELL_CAP") == "1") or os.environ.get("BJ_SHOULDER") == "pieces"
CAP_PIECES = {}
if SHELL_CAP:
    # THREE-PIECE SHOULDER: a shoulder-cap bone per side, on the chest at the shoulder joint, that turns with only
    # BJ_CAP_SHARE of the arm's swing (gear_fit_03.pose_rig reads swing_of / swing / twist)
    for b_ in BUILDS:
        rig_ = bpy.data.objects[b_ + "Rig"]
        bpy.context.view_layer.objects.active = rig_
        for o_ in bpy.context.view_layer.objects:
            o_.select_set(o_ is rig_)
        bpy.ops.object.mode_set(mode="EDIT")
        eb = rig_.data.edit_bones
        for side_ in ("Left", "Right"):
            nm = side_ + "ShoulderCap"
            if nm in eb:
                continue
            arm_b = eb[side_ + "UpperArm"]
            nb_ = eb.new(nm)
            nb_.head = arm_b.head.copy()
            nb_.tail = arm_b.head + (arm_b.tail - arm_b.head).normalized() * 0.3
            nb_.roll = arm_b.roll
            nb_.parent = arm_b.parent
            nb_.use_deform = True
        bpy.ops.object.mode_set(mode="OBJECT")
        for side_ in ("Left", "Right"):
            bb_ = rig_.data.bones[side_ + "ShoulderCap"]
            bb_["swing_of"] = side_ + "UpperArm"
            bb_["swing"] = float(os.environ.get("BJ_CAP_SHARE", "0.5"))
            bb_["twist"] = float(os.environ.get("BJ_CAP_TWIST", "0.5"))

for b in BUILDS:
    rig = bpy.data.objects[b + "Rig"]
    torso = bpy.data.objects[b + "_UpperTorso"]
    tbm = bmesh.new()
    tbm.from_mesh(torso.data)
    if SPHERE_NORMALS and tbm.verts.layers.float_vector.get("sph_n") is None:
        tbm.verts.layers.float_vector.new("sph_n")
    tdef = tbm.verts.layers.deform.verify()
    # the torso: no arm share left anywhere
    gt = torso.vertex_groups
    ut = gt["UpperTorso"].index
    arm_idx = {gt[n].index for n in gt.keys() if n.endswith(("UpperArm", "LowerArm", "Hand"))}
    for v in tbm.verts:
        w = dict(v[tdef])
        extra = sum(x for g, x in w.items() if g in arm_idx)
        if extra > 0:
            for g in arm_idx:
                if g in v[tdef]:
                    del v[tdef][g]
            v[tdef][ut] = v[tdef].get(ut, 0.0) + extra
    tloops = boundary_loops(tbm)
    for side in ("Left", "Right"):
        ps = rig.data.bones[side + "UpperArm"].head_local.copy()
        pe = rig.data.bones[side + "LowerArm"].head_local.copy()
        sx = 1.0 if ps.x > 0 else -1.0
        if RS_MODE == "arm":
            # sized from this body's own upper arm (its thickness a little below the shoulder), so the ball sits inside
            # the arm's outline and grows with the build like a shoulder muscle
            ax_u = (pe - ps).normalized()
            ua_o = bpy.data.objects[b + "_" + side + "UpperArm"]
            qs = [(v.co - ps) for v in ua_o.data.vertices]
            ring_ = [q - ax_u * q.dot(ax_u) for q in qs if 0.35 < q.dot(ax_u) < 0.55]
            Rs = RS_ARM_K * (sum(r.length for r in ring_) / max(len(ring_), 1))
        elif RS_MODE == "deltoid":
            # the shoulder muscle's own roundness: a sphere fitted to the arm piece's top (the joint already sits in its
            # middle), so the arm's rounded top IS the muscle and nothing knob-like shows when the arm lifts
            import numpy as _np
            ax_u = (pe - ps).normalized()
            ua_o = bpy.data.objects[b + "_" + side + "UpperArm"]
            top_ = _np.array([tuple(v.co) for v in ua_o.data.vertices if (v.co - ps).dot(ax_u) < 0.25])
            A_ = _np.c_[2 * top_, _np.ones(len(top_))]
            c_, *_r = _np.linalg.lstsq(A_, (top_ ** 2).sum(1), rcond=None)
            Rs = RS_ARM_K * float(_np.sqrt(c_[3] + c_[:3].dot(c_[:3])))
        else:
            Rs = RS_K * measure_depth(b, rig, ps, sx)
        ua = bpy.data.objects[b + "_" + side + "UpperArm"]
        la = bpy.data.objects[b + "_" + side + "LowerArm"]
        ubm, lbm = bmesh.new(), bmesh.new()
        ubm.from_mesh(ua.data)
        lbm.from_mesh(la.data)
        if SPHERE_NORMALS:          # (made before any vertex is held: adding a layer later drops held vertices)
            for bm_ in (ubm, lbm):
                if bm_.verts.layers.float_vector.get("sph_n") is None:
                    bm_.verts.layers.float_vector.new("sph_n")
        udef, ugi = rigid(ua, ubm, side + "UpperArm")
        ldef, lgi = rigid(la, lbm, side + "LowerArm")
        uloops = boundary_loops(ubm)
        sh_loop = min(uloops, key=lambda lp: (centroid(lp) - ps).length)
        el_loop_u = min(uloops, key=lambda lp: (centroid(lp) - pe).length)
        lloops = boundary_loops(lbm)
        el_loop_l = min(lloops, key=lambda lp: (centroid(lp) - pe).length)
        t_loop = min(boundary_loops(tbm), key=lambda lp: (centroid(lp) - ps).length)
        # elbow knob radius from the arm's own thickness at the elbow
        axis = (rig.data.bones[side + "LowerArm"].tail_local - pe).normalized()
        near = [(v.co - pe) for v in lbm.verts if abs((v.co - pe).dot(axis)) < 0.06]
        Re = RE_K * (sum((q - axis * q.dot(axis)).length for q in near) / max(len(near), 1))
        # SHOULDER: the upper arm's ball, the torso's socket
        # (BJ_BAND_MAX_R: the ease no wider than that many ball radii, so a slim arm's small ball doesn't pull a long
        # stretch of arm toward it, which stacked its rings into ridges under the ball)
        band_s = min(BAND_S, float(os.environ.get("BJ_BAND_MAX_R", "99")) * Rs)
        if os.environ.get("BJ_SHOULDER") == "split":
            # REBUILT SHOULDER: arm and chest split along a flat cut through the joint. The strip of the arm piece on
            # the chest side of it (top of the shoulder, curving to the neck) moves to the chest piece; the chest is
            # trimmed along the same cut near the shoulder; the arm ends in a clean rounded top from that flat cut,
            # tucked into the chest; the chest's flat opening gets a patch.
            Aout = _plane_normal(sh_loop)
            if Aout.dot(centroid(sh_loop) - pe) < 0:
                Aout = -Aout
            mid = Vector((-sx, 0, 0))
            Acut = (Aout * (1 - SPLIT_TOWARD_MID) + mid * SPLIT_TOWARD_MID).normalized()
            pco = ps + Acut * SPLIT_OFF
            if os.environ.get("BJ_SPLIT_AXIS") == "1":
                # cut straight across the arm (square to it), just below the old slanted cut, so the arm below is a
                # whole tube; the shoulder muscle above stays on the chest
                ax_d = (pe - ps).normalized()
                low = max((v.co - ps).dot(ax_d) for v in sh_loop)
                d0 = min(low + float(os.environ.get("BJ_SPLIT_AXIS_MARGIN", "0.03")), float(os.environ.get("BJ_SPLIT_AXIS_MAX", "0.6")))
                Acut = -ax_d
                pco = ps + ax_d * d0
                print("[Ball]   split across the arm %.2f below the joint (old cut reached %.2f)" % (d0, low), flush=True)
            rcut = float(os.environ.get("BJ_SPLIT_TRIM_R", "0.9"))
            t_old_valid = list(t_loop)
            # 1) the chest trimmed along the cut near the shoulder
            near_f = [f for f in tbm.faces if any((v.co - ps).length < rcut for v in f.verts)]
            near_e = list({e_ for f in near_f for e_ in f.edges})
            near_v = list({v for f in near_f for v in f.verts})
            bmesh.ops.bisect_plane(tbm, geom=near_v + near_e + near_f, plane_co=pco, plane_no=Acut, dist=1e-6)
            # (only skin joined to the old opening: on wide backs other skin behind the shoulder is past the cut too)
            side_ = lambda v: (v.co - pco).dot(Acut) < -1e-5 and (v.co - ps).length < rcut
            front_ = [v for v in t_loop if v.is_valid and side_(v)]
            killset = set(front_)
            while front_:
                nxt_ = []
                for v in front_:
                    for e_ in v.link_edges:
                        o_ = e_.other_vert(v)
                        if o_ not in killset and side_(o_):
                            killset.add(o_)
                            nxt_.append(o_)
                front_ = nxt_
            kill = list(killset)
            far = max([(v.co - ps).length for v in kill] + [0])
            bmesh.ops.delete(tbm, geom=kill, context="VERTS")
            # 2) the arm cut along the same plane; only its chest-side strip joined to the old cut (the plane also
            # crosses other arm skin further down, which must stay on the arm) copied into the chest
            old_cut = [v for v in sh_loop]
            bmesh.ops.bisect_plane(ubm, geom=ubm.verts[:] + ubm.edges[:] + ubm.faces[:], plane_co=pco, plane_no=Acut,
                                   dist=1e-6)
            pos_ = lambda v: (v.co - pco).dot(Acut) > 1e-5
            front_ = [v for v in old_cut if v.is_valid and pos_(v)]
            stripset = set(front_)
            while front_:
                nxt_ = []
                for v in front_:
                    for e_ in v.link_edges:
                        o_ = e_.other_vert(v)
                        if o_ not in stripset and pos_(o_):
                            stripset.add(o_)
                            nxt_.append(o_)
                front_ = nxt_
            others_pos = sum(1 for v in ubm.verts if pos_(v) and v not in stripset)
            ubm.faces.index_update()
            # the strip's faces: every face touching a strip point (their plane-side points come along)
            sfaces = {f.index for v in stripset for f in v.link_faces}
            cp = ubm.copy()
            cp.faces.index_update()
            bmesh.ops.delete(cp, geom=[f for f in cp.faces if f.index not in sfaces], context="FACES")
            bmesh.ops.delete(ubm, geom=list(stripset), context="VERTS")
            print("[Ball]   split: arm skin past the cut but not joined to the shoulder kept on the arm: %d pts" % others_pos, flush=True)
            me_tmp = bpy.data.meshes.new("bj_strip")
            cp.to_mesh(me_tmp)
            cp.free()
            n_before = len(tbm.verts)
            tbm.from_mesh(me_tmp)
            bpy.data.meshes.remove(me_tmp)
            tbm.verts.ensure_lookup_table()
            new_vs = tbm.verts[n_before:]
            for v in new_vs:
                v[tdef].clear()
                v[tdef][ut] = 1.0
            if os.environ.get("BJ_SPLIT_DEBUG") == "1":
                tb = [v for v in tbm.verts[:n_before] if v.is_boundary and (v.co - ps).length < rcut + 0.3]
                ds = sorted(min((v.co - w.co).length for w in tb) for v in new_vs if v.is_boundary and abs((v.co - pco).dot(Acut)) > 1e-4)
                if ds:
                    print("[Ball]     strip edge to chest edge gap: median %.4f, 90%% %.4f, max %.4f (%d pts)" % (ds[len(ds)//2], ds[int(len(ds)*0.9)], ds[-1], len(ds)), flush=True)
            # 3) everything that touches welded (strip to chest, both cut edges where they meet)
            bverts = [v for v in tbm.verts if v.is_boundary and (v.co - ps).length < rcut + 0.3]
            nb0 = len(tbm.verts)
            bmesh.ops.remove_doubles(tbm, verts=bverts, dist=float(os.environ.get("BJ_SPLIT_WELD", "2e-3")))
            welded = nb0 - len(tbm.verts)
            sh_loop = min(boundary_loops(ubm), key=lambda lp: (centroid(lp) - ps).length)
            tl_all = boundary_loops(tbm)
            t_loop = min(tl_all, key=lambda lp: (centroid(lp) - ps).length)
            onp = sum(1 for v in t_loop if abs((v.co - pco).dot(Acut)) < 1e-4)
            print("[Ball]   split: chest trimmed %d pts (to %.2f), strip %d pts, %d welded; arm edge %d pts, chest opening %d pts (%d on the cut), chest openings %d" % (
                len(kill), far, len(new_vs), welded, len(sh_loop), len(t_loop), onp, len(tl_all)), flush=True)
            n1 = dome_cap(ubm, sh_loop, ps, pe, udef, ugi, 1)
            strip_free = ()
            if os.environ.get("BJ_FAIR_STRIP") == "1":
                # the strip and the chest skin around the old seam (where the arm's skin curled in to meet the chest:
                # the crease behind the armpit, a pocket once the arm moves away) smoothed together
                seam = [v for v in t_old_valid if v.is_valid]
                ring_s = rings_from(seam, int(os.environ.get("BJ_FAIR_SEAM_RINGS", "3"))) if seam else {}
                strip_free = list({v for v in new_vs if v.is_valid} | set(ring_s))
            n2 = membrane_cap(tbm, t_loop, ps - Vector((sx * 0.6, 0, 0)), tdef, ut, 2, strip_free)
            Rs = 0.0
        elif os.environ.get("BJ_SHOULDER") == "overlap":
            # reference-game style: the arm piece's rounded top slides inside the chest piece; no ball
            remove_flaps(ubm, sh_loop)
            remove_flaps(tbm, t_loop)
            n1 = dome_cap(ubm, sh_loop, ps, pe, udef, ugi, 1)
            rim_free = ()
            nr = int(os.environ.get("BJ_PATCH_RIM_RINGS", "0"))
            if nr > 0:
                # the chest skin right round the opening smoothed with the patch (no rim standing up)
                rim_free = [v for v, k in rings_from(t_loop, nr).items() if k >= 0]
            n2 = membrane_cap(tbm, t_loop, ps - Vector((sx * 0.6, 0, 0)), tdef, ut, 2, rim_free)
            knob = float(os.environ.get("BJ_KNOB", "0"))
            if knob > 0:
                # a small knob at the joint inside the arm's root (the reference game's joint: only glimpsed from below
                # when the arm lifts away from the chest), sized from this build's arm
                from mathutils import Matrix
                ax_k = (pe - ps).normalized()
                ring_k = [(v.co - ps) - ax_k * (v.co - ps).dot(ax_k) for v in ubm.verts if 0.35 < (v.co - ps).dot(ax_k) < 0.55]
                rk = knob * sum(r.length for r in ring_k) / max(len(ring_k), 1)
                # never through the arm's own skin (2026-12-04: skeleton v2 moved the wide builds' joints out toward
                # the middle of the deltoid and the knob showed on the front of the shoulder)
                _loc, _nrm, _i, _d = BVHTree.FromBMesh(ubm).find_nearest(ps)
                if _loc is not None and (ps - _loc).dot(_nrm) < 0:
                    rk = min(rk, 0.8 * _d)
                res_k = bmesh.ops.create_uvsphere(ubm, u_segments=20, v_segments=12, radius=rk,
                                                  matrix=Matrix.Translation(ps), calc_uvs=False)
                for v in res_k["verts"]:
                    v[udef].clear()
                    v[udef][ugi] = 1.0
                for f in {f for v in res_k["verts"] for f in v.link_faces}:
                    f.smooth = True
                print("[Ball]   knob at the joint, radius %.2f" % rk, flush=True)
            Rs = 0.0
        else:
            n1 = n2 = None
        if n1 is None and os.environ.get("BJ_SHOULDER") == "pieces":
            # THREE CLEAN PIECES: arm = its full-tube skin + a tube up to the joint with a rounded top (capsule);
            # shoulder pad = a ball shrink-fitted onto the original shoulder-muscle skin (turns half as far as the arm);
            # chest = socket under it
            ax_c = (pe - ps).normalized()
            low = max((v.co - ps).dot(ax_c) for v in sh_loop)
            dcut = low + 0.02
            # the original shoulder-muscle skin (arm piece above the cut), kept for the pad's fitting
            sk_v = [v.co.copy() for v in ubm.verts]
            idx = {v: i for i, v in enumerate(ubm.verts)}
            pad_end = dcut - float(os.environ.get("BJ_PAD_GAP", "-0.05"))
            sk_f = [[idx[w] for w in f.verts] for f in ubm.faces if all((w.co - ps).dot(ax_c) < pad_end for w in f.verts)]
            bmesh.ops.bisect_plane(ubm, geom=ubm.verts[:] + ubm.edges[:] + ubm.faces[:], plane_co=ps + ax_c * dcut,
                                   plane_no=ax_c, dist=1e-6)
            above = [v for v in ubm.verts if (v.co - ps).dot(ax_c) < dcut - 1e-5 and (v.co - ps).length < 1.5]
            bmesh.ops.delete(ubm, geom=above, context="VERTS")
            sh_loop = min(boundary_loops(ubm), key=lambda lp: (centroid(lp) - ps).length)
            ring_r = sum(((v.co - ps) - ax_c * (v.co - ps).dot(ax_c)).length for v in sh_loop) / len(sh_loop)
            Rcap = ring_r * float(os.environ.get("BJ_PIECES_R", "1.0"))
            n1 = capsule_end(ubm, sh_loop, ps, ax_c, Rcap, udef, ugi)
            # the pad
            pbm, n_on = shoulder_pad((sk_v, sk_f), ps, float(os.environ.get("BJ_PAD_OUT", "1.0")),
                                     Rcap * float(os.environ.get("BJ_PAD_IN", "0.85")),
                                     int(os.environ.get("BJ_PAD_SEGS", "48")), int(os.environ.get("BJ_PAD_SMOOTH", "12")))
            CAP_PIECES[(b, side)] = pbm
            # the chest's socket under the arm's rounded top
            Rs = Rcap
            to_sphere(tbm, t_loop, ps, Rs * SOCKET, RINGS_T, False)
            if TUCK_TORSO:
                r_in, r_out = Rs * SOCKET, Rs * 1.15
                for v in tbm.verts:
                    q = v.co - ps
                    d = q.length
                    if d < 1e-6 or d >= r_out or q.x * sx <= 0:
                        continue
                    s_ = 1.0 - smooth01(Rs, r_out, d)
                    if d > r_in:
                        v.co = ps + q * ((d - (d - r_in) * s_) / d)
            n2 = sphere_cap(tbm, t_loop, ps, Rs * SOCKET, tdef, ut, 2, ball=False)
            print("[Ball]   pieces: arm tube from %.2f below the joint, rounded top R %.2f; pad %d of its points on the shoulder skin" % (
                dcut, Rcap, n_on), flush=True)
        if n1 is None and os.environ.get("BJ_SHOULDER") == "shell":
            # SHELL: a whole ball at the joint (sized from this build's arm, in line with the bicep), part of the arm
            # piece; the arm's shoulder muscle lies over it like a shell, its edge tucked just inside the ball, so the
            # ball reads as the base the muscle sits on
            tuck = float(os.environ.get("BJ_SHELL_TUCK", "0.93"))
            # (BJ_SHELL_SHIFT: the ball moved from the joint toward the chest, into the arm's root, so the arm wraps
            # round it instead of it hanging out under a raised arm)
            Aout_s = _plane_normal(sh_loop)
            if Aout_s.dot(centroid(sh_loop) - pe) < 0:
                Aout_s = -Aout_s
            ps_joint = ps
            ps = ps + Aout_s * float(os.environ.get("BJ_SHELL_SHIFT", "0")) * Rs
            if SHELL_CAP:
                # the shoulder muscle split off as its own piece: the arm's skin above a cut straight across the arm
                ax_c = (pe - ps).normalized()
                low = max((v.co - ps).dot(ax_c) for v in sh_loop)
                dcap = float(os.environ.get("BJ_CAP_D", "-1"))
                dcap = low + 0.02 if dcap < 0 else dcap * Rs
                bmesh.ops.bisect_plane(ubm, geom=ubm.verts[:] + ubm.edges[:] + ubm.faces[:], plane_co=ps + ax_c * dcap,
                                       plane_no=ax_c, dist=1e-6)
                above = {v for v in ubm.verts if (v.co - ps).dot(ax_c) < dcap - 1e-5 and (v.co - ps).length < 1.5}
                ubm.faces.index_update()
                cfaces = {f.index for v in above for f in v.link_faces}
                cbm = ubm.copy()
                cbm.faces.index_update()
                bmesh.ops.delete(cbm, geom=[f for f in cbm.faces if f.index not in cfaces], context="FACES")
                bmesh.ops.delete(ubm, geom=list(above), context="VERTS")
                sh_loop = min(boundary_loops(ubm), key=lambda lp: (centroid(lp) - ps).length)
                cdef = cbm.verts.layers.deform.verify()
                cloops = boundary_loops(cbm)
                if os.environ.get("BJ_CAPSULE") == "1":
                    # the cap closed into a solid shoulder pad (a patch over each opening, inside the shoulder)
                    ccen = sum((v.co for v in cbm.verts), Vector()) / len(cbm.verts)
                    outside = ps + (ccen - ps) * 3.0
                    for lp in cloops:
                        membrane_cap(cbm, lp, outside, cdef, 0, 0)
                else:
                    for lp in cloops:
                        to_sphere(cbm, lp, ps, Rs * float(os.environ.get("BJ_CAP_TUCK", "0.85")), RINGS_S, False,
                                  float(os.environ.get("BJ_CAP_BAND", "0.3")))
                CAP_PIECES[(b, side)] = cbm
                print("[Ball]   shoulder cap: cut %.2f below the joint (old cut reached %.2f), cap %d pts, %d edges tucked" % (
                    dcap, low, len(cbm.verts), len(cloops)), flush=True)
            nb0 = len(ubm.faces)
            if SHELL_CAP and os.environ.get("BJ_CAPSULE") == "1":
                capsule_end(ubm, sh_loop, ps, (pe - ps).normalized(), Rs, udef, ugi)
                res_ = {"verts": []}
            else:
                to_sphere(ubm, sh_loop, ps, Rs * tuck, RINGS_S, False, band_s, float(os.environ.get("BJ_UNFOLD", "0")))
                segs = int(os.environ.get("BJ_SHELL_SEGS", "24"))
                from mathutils import Matrix
                res_ = bmesh.ops.create_uvsphere(ubm, u_segments=segs, v_segments=segs * 2 // 3, radius=Rs,
                                                 matrix=Matrix.Translation(ps), calc_uvs=False)
            for v in res_["verts"]:
                v[udef].clear()
                v[udef][ugi] = 1.0
            ubm.faces.ensure_lookup_table()
            for f in ubm.faces[nb0:]:
                f.smooth = True
                if DEBUG:
                    f.material_index = 1
            if SPHERE_NORMALS:
                lay_ = ubm.verts.layers.float_vector.get("sph_n")
                for v in res_["verts"]:
                    v[lay_] = (v.co - ps).normalized()
            n1 = len(ubm.faces) - nb0
            # the chest's socket tucked just under the ball, as in ball mode
            to_sphere(tbm, t_loop, ps, Rs * SOCKET, RINGS_T, False)
            if TUCK_TORSO:
                r_in, r_out = Rs * SOCKET, Rs * 1.15
                for v in tbm.verts:
                    q = v.co - ps
                    d = q.length
                    if d < 1e-6 or d >= r_out or q.x * sx <= 0:
                        continue
                    s_ = 1.0 - smooth01(Rs, r_out, d)
                    if d > r_in:
                        v.co = ps + q * ((d - (d - r_in) * s_) / d)
            n2 = sphere_cap(tbm, t_loop, ps, Rs * SOCKET, tdef, ut, 2, ball=False)
            ps = ps_joint
        if n1 is None:
            to_sphere(ubm, sh_loop, ps, Rs, RINGS_S, os.environ.get("BJ_INSIDE_S", "1") == "1", band_s, float(os.environ.get("BJ_UNFOLD", "0")))
            n1 = sphere_cap(ubm, sh_loop, ps, Rs, udef, ugi, 1)
            to_sphere(tbm, t_loop, ps, Rs * SOCKET, RINGS_T, False)
            if TUCK_TORSO:
                # torso skin within the ball's reach tucked just under it (else it pokes through the ball as thin lines
                # when the arm lifts), fading out a little beyond the ball so nothing creases
                r_in, r_out = Rs * SOCKET, Rs * 1.15
                for v in tbm.verts:
                    q = v.co - ps
                    d = q.length
                    if d < 1e-6 or d >= r_out or q.x * sx <= 0:
                        continue
                    s = 1.0 - smooth01(Rs, r_out, d)
                    if d > r_in:
                        v.co = ps + q * ((d - (d - r_in) * s) / d)
            n2 = sphere_cap(tbm, t_loop, ps, Rs * SOCKET, tdef, ut, 2, ball=False)
        # ELBOW: the forearm's knob, the upper arm's end tucked inside it
        to_sphere(lbm, el_loop_l, pe, Re, RINGS_E, True, BAND_E)
        n3 = sphere_cap(lbm, el_loop_l, pe, Re, ldef, lgi)
        to_sphere(ubm, el_loop_u, pe, Re * SOCKET, RINGS_E, False)
        n4 = sphere_cap(ubm, el_loop_u, pe, Re * SOCKET, udef, ugi, ball=False)
        if os.environ.get("BJ_RECALC") == "1":     # every face of each closed piece facing out, consistently
            for bm_ in (ubm, lbm):
                _face_out(bm_)
        for o, bm in ((ua, ubm), (la, lbm)):
            bm.to_mesh(o.data)
            bm.free()
            o.data.update()
        if (b, side) in CAP_PIECES:
            cbm = CAP_PIECES.pop((b, side))
            if os.environ.get("BJ_RECALC") == "1":
                _face_out(cbm)
            for f in cbm.faces:
                f.smooth = True
            cme = bpy.data.meshes.new(b + "_" + side + "ShoulderCap")
            cbm.to_mesh(cme)
            for m_ in ua.data.materials:
                cme.materials.append(m_)
            cbm.free()
            cap = ua.copy()
            cap.data = cme
            cap.name = b + "_" + side + "ShoulderCap"
            for col in ua.users_collection:
                col.objects.link(cap)
            cap.vertex_groups.clear()
            vg = cap.vertex_groups.new(name=side + "ShoulderCap")
            vg.add(list(range(len(cme.vertices))), 1.0, "REPLACE")
            for p_ in cme.polygons:
                p_.use_smooth = True
        log("%s %s: shoulder ball %.2f, elbow knob %.2f (caps %d/%d/%d/%d faces)" % (b, side, Rs, Re, n1, n2, n3, n4))
    if os.environ.get("BJ_RECALC") == "1":
        _face_out(tbm)
    tbm.to_mesh(torso.data)
    tbm.free()
    torso.data.update()
    # shading: points that did not move keep the stored whole-body normals (smooth, as before); the reshaped balls,
    # sockets and caps shade from their new shape
    JOINTS_NEAR = [rig.data.bones[s_ + k_].head_local for s_ in ("Left", "Right") for k_ in ("UpperArm", "LowerArm")]
    for n in ("UpperTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm"):
        o = bpy.data.objects[b + "_" + n]
        old_n, old_co = SAVED[o.name]
        me = o.data
        for p_ in me.polygons:
            p_.use_smooth = True
        if me.has_custom_normals:
            with bpy.context.temp_override(object=o, active_object=o, selected_objects=[o]):
                bpy.ops.mesh.customdata_custom_splitnormals_clear()
        me.update()
        fresh = [Vector(v.normal) for v in me.vertices]
        vn = []
        for i, v in enumerate(me.vertices):
            near_joint = any((v.co - j_).length < 0.65 for j_ in JOINTS_NEAR)
            if i < len(old_co) and (v.co - old_co[i]).length < 1e-5 and not near_joint:
                vn.append(old_n[i])
            else:
                vn.append(fresh[i])
        att = me.attributes.get("sph_n")
        if att is not None:
            for i in range(len(vn)):
                q = Vector(att.data[i].vector)
                if q.length > 0.5:
                    vn[i] = q
        me.normals_split_custom_set_from_vertices(vn)
if DEBUG:
    for o in bpy.data.objects:
        if o.type == "MESH" and o.vertex_groups.get("UpperTorso"):
            while len(o.data.materials) < 3:
                m = bpy.data.materials.new("BjDbg%d" % len(o.data.materials))
                m.diffuse_color = (0.9, 0.2, 0.2, 1) if len(o.data.materials) == 1 else (0.2, 0.4, 0.9, 1)
                o.data.materials.append(m)
bpy.ops.wm.save_as_mainfile(filepath=OUT)
log("saved", OUT)






