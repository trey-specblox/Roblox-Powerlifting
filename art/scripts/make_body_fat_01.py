"""FAT for the muscle body (user 2026-12-08: "There should be no reason a untrained 120kg, looks so much smaller than a
trained 120kg"; prototype approved 2026-12-09, "Looks right"). Builds, per point, how far it moves at FULL fat (an
untrained 120 kg lifter), on the plain 59 kg key (keys_v3_lean/g0_0_0.npz), Blender axes: x across, -y front, z up.
The game adds fat x this to any blended body BEFORE the class size (MuscleBody.luau), fat = thickness x (1 - lifts).
Run with any Python + numpy:  python art/scripts/make_body_fat_01.py   (writes fat01.npz in the current folder)
Then pack it for the game:      python art/scripts/export_body_fat.py fat01.npz src/server/Economy/MuscleBodyDataFat
Pictures: D:/ClaudeScratch/fatbody/render_fat.py (Blender).  Seams between pieces get one shared offset."""
import numpy as np, sys
K = "D:/ClaudeScratch/"
A = np.load(K + "keys_v3_lean/g0_0_0.npz")
parts = sorted({k[:-2] for k in A.files if k.endswith("_P")})
P = {p: A[p + "_P"].astype(float) for p in parts}
S = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
class cKDTree:
    def __init__(self, pts): self.p = np.asarray(pts)
    def query(self, X, distance_upper_bound=None):
        X = np.asarray(X); dist = np.empty(len(X)); idx = np.empty(len(X), int)
        for s in range(0, len(X), 1000):
            d = np.linalg.norm(X[s:s+1000, None, :] - self.p[None, :, :], axis=2)
            k = d.argmin(1); dist[s:s+1000] = d[np.arange(len(k)), k]; idx[s:s+1000] = k
        return dist, idx
g = lambda v, c, s: np.exp(-((v - c) / s) ** 2)
def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

ELL = [  # (centre, radii): the fat torso is the soft union of these round shapes (59 kg plain body's space)
    ((0.0, -0.22, 2.92), (0.90, 0.72, 0.66)),   # belly: round, forward, sits low
    ((0.0, 0.06, 3.72), (0.96, 0.74, 0.88)),    # ribcage, soft chest and back
    ((0.0, 0.08, 2.52), (1.00, 0.66, 0.42)),    # hips, sides and seat
]
def _skin_mask(T, n):
    par = np.arange(n)
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for a_, b_, c_ in T:
        for u_, v_ in ((a_, b_), (b_, c_)):
            ru, rv = f(u_), f(v_)
            if ru != rv: par[ru] = rv
    r = np.array([f(i) for i in range(n)]); uu, cc = np.unique(r, return_counts=True)
    return r == uu[cc.argmax()]
TS = np.concatenate([P[p][_skin_mask(A[p + "_T"].astype(int), len(P[p]))] for p in ("UpperTorso", "LowerTorso")])
TSKIN_U, TSKIN_D, TSKIN_P = {}, {}, {}
NDIR = 6000
_i = np.arange(NDIR) + 0.5; _phi = np.arccos(1 - 2 * _i / NDIR); _th = np.pi * (1 + 5 ** 0.5) * _i
DIRS = np.stack([np.cos(_th) * np.sin(_phi), np.sin(_th) * np.sin(_phi), np.cos(_phi)], 1)
for c, r in ELL:
    # per direction from the shape's centre: the OUTERMOST torso skin (the visible one), and how far the shape
    # pushes it out; every point in that direction then moves by that same amount
    cc = np.array(c); rr = np.array(r); v = TS - cc; d_ = np.linalg.norm(v, axis=1) + 1e-6; u_ = v / d_[:, None]
    b = np.empty(len(TS), int)
    for s0 in range(0, len(TS), 2000): b[s0:s0 + 2000] = (u_[s0:s0 + 2000] @ DIRS.T).argmax(1)
    rmax = np.full(NDIR, -1.0); np.maximum.at(rmax, b, d_)
    have = rmax > 0
    fill = (DIRS @ DIRS[have].T).argmax(1); rmax = np.where(have, rmax, rmax[have][fill])
    t_ = 1.0 / np.linalg.norm(DIRS / rr, axis=1); pu = np.clip(t_ - rmax, 0, None)
    kk = 0.06; pu = np.where(pu > 0, pu + kk * np.exp(-pu / kk) - kk, 0)
    TSKIN_U[tuple(c)] = DIRS; TSKIN_D[tuple(c)] = rmax; TSKIN_P[tuple(c)] = pu
def torso(X):
    z = X[:, 2]
    fade = ss(4.80, 4.40, z)
    D = np.zeros_like(X)
    # thin even layer all round the torso axis
    yc = 0.02; R = X[:, :2] - np.array([0, yc]); rn = np.linalg.norm(R, axis=1) + 1e-6
    base = 0.07 * fade
    D[:, 0] += R[:, 0] / rn * base; D[:, 1] += R[:, 1] / rn * base
    # Each round shape pushes the torso SKIN out to it; every point (also the pieces hidden under the skin) moves
    # as much as the skin in its own direction, so layers keep their depth and nothing hidden comes to the surface.
    for c, r in ELL:
        c = np.array(c); r = np.array(r)
        v = X - c; dist = np.linalg.norm(v, axis=1) + 1e-6; u = v / dist[:, None]
        su = TSKIN_U[tuple(c)]; sd = TSKIN_D[tuple(c)]; spush = TSKIN_P[tuple(c)]
        k = np.empty(len(X), int)
        for s0 in range(0, len(X), 2000):
            k[s0:s0 + 2000] = (u[s0:s0 + 2000] @ su.T).argmax(1)
        D += u * (spush[k] * fade)[:, None]
    return D

def limb(X, part, top, bottom):
    Q = P[part]; c = Q.mean(0)
    u, s_, vt = np.linalg.svd(Q - c); ax = vt[0]
    if ax[2] < 0: ax = -ax                          # axis points up
    t = (X - c) @ ax
    lo, hi = ((Q - c) @ ax).min(), ((Q - c) @ ax).max()
    f = np.clip((t - lo) / (hi - lo), 0, 1)         # 0 at the bottom, 1 at the top
    R = (X - c) - np.outer(t, ax); rn = np.linalg.norm(R, axis=1) + 1e-6
    amt = bottom + (top - bottom) * f
    return R / rn[:, None] * amt[:, None], R / rn[:, None]

def side_parts(x): return np.where(x >= 0, "Left", "Right")
def fam_field(X, fam):
    out = np.zeros_like(X)
    for sd in ("Left", "Right"):
        m = (X[:, 0] >= 0) if sd == "Left" else (X[:, 0] < 0)
        if not m.any(): continue
        Y = X[m]; z = Y[:, 2]
        if fam == "leg":
            th, u = limb(Y, sd + "UpperLeg", 0.34, 0.13)
            inner = np.clip(-np.sign(Y[:, 0]) * u[:, 0], 0, 1); th += u * (0.06 * inner)[:, None]
            sh = limb(Y, sd + "LowerLeg", 0.11, 0.04)[0]
            f = mix(sh, th, ss(1.10, 1.45, z)) * ss(0.25, 0.45, z)[:, None]
        else:
            ua, u = limb(Y, sd + "UpperArm", 0.0, 0.0)
            Q = P[sd + "UpperArm"]; c0 = Q.mean(0); ax = np.linalg.svd(Q - c0)[2][0]; ax = ax if ax[2] > 0 else -ax
            tt = (Y - c0) @ ax; lo, hi = ((Q - c0) @ ax).min(), ((Q - c0) @ ax).max(); f = np.clip((tt - lo) / (hi - lo), 0, 1)
            under = np.clip(u[:, 1], 0, 1)
            amt = 0.07 + 0.13 * g(f, 0.40, 0.33) + 0.06 * under * g(f, 0.40, 0.33)
            ua = u * amt[:, None]
            fa = limb(Y, sd + "LowerArm", 0.09, 0.04)[0]
            f = mix(fa, ua, ss(3.30, 3.60, z)) * ss(2.55, 2.80, z)[:, None]
        out[m] = f
    return out
def mix(a, b, w): return a + (b - a) * w[:, None]
def wHip(X): return np.maximum(ss(2.60, 2.20, X[:, 2]) * ss(0.02, 0.24, np.abs(X[:, 0])), ss(2.15, 1.95, X[:, 2]))
def wSh(X): return 0 * X[:, 0]
ARM_OUT = 0.14
D = {}
for p in parts:
    X = P[p]
    if p in ("UpperTorso", "LowerTorso"):
        d = mix(torso(X), fam_field(X, "leg"), wHip(X)); d = mix(d, fam_field(X, "arm"), wSh(X))
    elif "Leg" in p: d = mix(torso(X), fam_field(X, "leg"), wHip(X))
    elif "Arm" in p:
        w = ss(4.45, 4.15, X[:, 2])
        d = mix(torso(X), fam_field(X, "arm"), w)
    else: d = np.zeros_like(X)
    if "Arm" in p or "Hand" in p:
        d[:, 0] += np.sign(X[:, 0]) * ARM_OUT * ss(4.45, 3.85, X[:, 2])   # the shoulder stays put, the arm hangs a little wider
    D[p] = d
# HIP BEND FIX (user 2026-12-09, on the fat 120 kg lift sheet: "Fix what is happening in my circles"): the game moves
# rigid pieces, so fat that sits on the LowerTorso BELOW and BEHIND the hip joints (z 2.30) swings out as two flaps
# over the backs of the thighs when the thighs fold up (squat bottom, deadlift floor), and fat at the crotch / inner
# hip opens hard gaps and a shelf when the knees go out (bench). Less fat in that band, on both the hip piece and the
# thigh tops alike (so they still move together), strongest at the back and the inside, least on the outer hips;
# the seat above the joints, the belly and the thighs below keep theirs.
import os as _os
HIP_K = float(_os.environ.get("FAT_HIP_K", "0"))
def hip_band(X):
    z, x, y = X[:, 2], np.abs(X[:, 0]), X[:, 1]
    band = ss(1.85, 2.10, z) * ss(2.55, 2.25, z)
    inner = ss(0.95, 0.55, x)
    back = 0.55 + 0.45 * ss(-0.05, 0.25, y)
    return 1 - HIP_K * band * np.maximum(inner * back, 0.35 * ss(1.10, 0.80, x))
for p in parts:
    if p == "LowerTorso" or "UpperLeg" in p:
        D[p] = D[p] * hip_band(P[p])[:, None]
# One smooth field over the whole body: average the offsets in a grid and read them back smoothly, so pieces that
# overlap (upper and lower torso) or meet (hips, shoulders) move together and never fold or cross.
CELL = 0.07
allX = np.concatenate([P[p] for p in parts]); allD = np.concatenate([D[p] for p in parts])
lo = allX.min(0) - 2 * CELL
def grid_smooth(X, Dv, Q):
    idx = np.floor((X - lo) / CELL).astype(int); shape = idx.max(0) + 3
    acc = np.zeros(tuple(shape) + (3,)); cnt = np.zeros(tuple(shape))
    np.add.at(acc, tuple(idx.T), Dv); np.add.at(cnt, tuple(idx.T), 1)
    f = (Q - lo) / CELL - 0.5; i0 = np.floor(f).astype(int); fr = f - i0
    num = np.zeros((len(Q), 3)); den = np.zeros(len(Q))
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                ii = np.clip(i0 + np.array([dx, dy, dz]), 0, shape - 1)
                w = (fr[:, 0] if dx else 1 - fr[:, 0]) * (fr[:, 1] if dy else 1 - fr[:, 1]) * (fr[:, 2] if dz else 1 - fr[:, 2])
                c = cnt[tuple(ii.T)]; num += acc[tuple(ii.T)] * w[:, None]; den += c * w
    return num / np.maximum(den, 1e-9)[:, None]
def components(T, n):
    par = np.arange(n)
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for a_, b_, c_ in T:
        for u_, v_ in ((a_, b_), (b_, c_)):
            ru, rv = f(u_), f(v_)
            if ru != rv: par[ru] = rv
    r = np.array([f(i) for i in range(n)]); u, c = np.unique(r, return_counts=True)
    return r == u[c.argmax()]                              # True on the skin (biggest piece)
SKIN = {p: components(A[p + "_T"].astype(int), len(P[p])) for p in parts}
skinX = np.concatenate([P[p][SKIN[p]] for p in parts]); skinD = np.concatenate([D[p][SKIN[p]] for p in parts])
SM = {}
for p in parts:
    sm = grid_smooth(skinX, skinD, P[p])
    sk = SKIN[p]
    if (~sk).any():                                        # muscle pieces under the skin: move with the skin above them
        dist, k = cKDTree(P[p][sk]).query(P[p][~sk])
        sm[~sk] = sm[sk][k]
    SM[p] = sm
for p in parts:
    if "Hand" in p or "Foot" in p: SM[p] = D[p]           # hands and feet keep their own (rigid) offset
def vnormals(X, T):
    n = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]]); N = np.zeros_like(X)
    for k in range(3): np.add.at(N, T[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
def boundary_verts(T, n):
    e = np.sort(np.concatenate([T[:, [0, 1]], T[:, [1, 2]], T[:, [2, 0]]]), axis=1)
    u, c = np.unique(e, axis=0, return_counts=True); b = np.zeros(n, bool); b[u[c == 1].ravel()] = True
    return b
def keep_layer(a, b, maxd=0.08, inside=None, margin=0.012):
    """Points of part a close to part b end up a clear margin inside (or outside) b's surface after the fat moves
    both, so the two pieces never cross (no flaky patches, no flicker)."""
    Xa0, Xb0 = P[a], P[b]; Tb = A[b + "_T"].astype(int)
    Xa1, Xb1 = Xa0 + SM[a], Xb0 + SM[b]
    Nb0, Nb1 = vnormals(Xb0, Tb), vnormals(Xb1, Tb)
    bedge = boundary_verts(Tb, len(Xb0)) & SKIN[b]
    sidx = np.where(SKIN[b])[0]
    dist, k = cKDTree(Xb0[sidx]).query(Xa0); k = sidx[k]
    cover = np.ones(len(Xa0))
    if bedge.any():                                    # only where b really covers a: not past or at b's open edge
        dbe, _ = cKDTree(Xb0[bedge]).query(Xb0[k]); cover = ss(0.03, 0.10, dbe)
    near = (dist < maxd) & SKIN[a] & (cover > 0)
    s0 = ((Xa0 - Xb0[k]) * Nb0[k]).sum(1)
    if inside is None: inside = np.median(s0[near]) < 0
    tgt = s0                                              # exactly the plain body's layering
    s1 = ((Xa1 - Xb1[k]) * Nb1[k]).sum(1)
    w = ss(maxd, maxd * 0.5, dist) * (dist < maxd) * SKIN[a]
    if b == "LowerTorso":
        w = w * (1 - WB_LT[k])      # (the hip piece's lower back is tucked INSIDE the thighs: below)
    corr = tgt - s1
    if b == "LowerTorso" and "UpperLeg" in a:
        corr = np.minimum(corr, 0)     # (a thigh top may sit deeper inside the hip piece, never further out)
    SM[a] = SM[a] + Nb1[k] * (corr * w)[:, None]
    print("keep_layer %s %s %s: %d points" % (a, "inside" if inside else "outside", b, near.sum()))
def keep_under_skin(p, margin=0.006):
    sk = SKIN[p]
    if sk.all(): return
    T = A[p + "_T"].astype(int); X0 = P[p]; X1 = X0 + SM[p]
    N0, N1 = vnormals(X0, T), vnormals(X1, T)
    sidx = np.where(sk)[0]; pidx = np.where(~sk)[0]
    dist, k = cKDTree(X0[sidx]).query(X0[pidx]); k = sidx[k]
    s0 = ((X0[pidx] - X0[k]) * N0[k]).sum(1); s1 = ((X1[pidx] - X1[k]) * N1[k]).sum(1)
    tgt = np.minimum(s0, -margin)
    SM[p][pidx] += N1[k] * (tgt - s1)[:, None]
    print("under skin %-13s %d piece points, plain depth %.4f..%.4f" % (p, len(pidx), s0.min(), s0.max()))
# HIP BEND FIX, part 2: the hip piece's lower BACK (below the seat, behind the hip joints) keeps the plain body's
# shape and sits tucked inside the fat thighs, which carry the fat there; a rigid hip piece then has no fat rim to
# swing out behind the thighs when they fold up.
_LT = P["LowerTorso"]
_TZ = [float(v) for v in _os.environ.get("FAT_TUCK_Z", "2.62,2.30").split(",")]
WB_LT = (ss(_TZ[0], _TZ[1], _LT[:, 2]) * np.maximum(ss(-0.10, 0.12, _LT[:, 1]), float(_os.environ.get("FAT_TUCK_FRONT", "1"))) * float(_os.environ.get("FAT_TUCK", "0"))) * SKIN["LowerTorso"]
SM["LowerTorso"] = SM["LowerTorso"] * (1 - WB_LT)[:, None]
# HIP BEND FIX, part 3 (the real flaps): each thigh piece runs up INSIDE the hip piece above its hip joint (z 2.30);
# when the thigh folds up, that top swings BACKWARDS out of the hip piece. It is hidden standing, so it gets no fat.
for _sd in ("Left", "Right"):
    _X = P[_sd + "UpperLeg"]
    SM[_sd + "UpperLeg"] = SM[_sd + "UpperLeg"] * (1 - float(_os.environ.get("FAT_THIGH_TOP", "0")) * ss(2.16, 2.40, _X[:, 2]))[:, None]
    # and the thigh's upper BACK (the slab that sticks out behind when the thigh folds up): the fat moves down the
    # thigh; standing, the seat (on the hip piece) now overhangs the thigh in a natural fold
    _back = ss(-0.15, 0.22, _X[:, 1]); _inner = ss(0.30, 0.0, np.abs(_X[:, 0]) - 0.30)
    _w = ss(1.70, 2.02, _X[:, 2]) * np.maximum(_back, 0.6 * _inner) * float(_os.environ.get("FAT_THIGH_BACK", "0"))
    SM[_sd + "UpperLeg"] = SM[_sd + "UpperLeg"] * (1 - _w)[:, None]
# HIP BALL JOINTS (part 4): the rigid thigh turns about its hip joint, so round the joint the thigh's top is a BALL
# centred on the joint and the hip piece's bottom a CUP just outside it; turning a ball in its cup shows no rim, flap
# or gap at any angle. The cup's skin sits a little outside the ball, so the hip piece always covers the thigh's top.
BALL = _os.environ.get("FAT_BALL", "1") == "1"
if BALL:
    RB, RC = [float(v) for v in _os.environ.get("FAT_BALL_R", "0.48,0.52").split(",")]
    _BZ = [float(v) for v in _os.environ.get("FAT_BALL_Z", "1.66,2.10,2.70,2.38").split(",")]
    def _to_sphere(p, w, R, piv_of):
        X = P[p] + SM[p]
        c = piv_of(P[p])
        d = X - c; r = np.linalg.norm(d, axis=1, keepdims=True) + 1e-9
        SM[p] = SM[p] + (c + d / r * R - X) * w[:, None]
    for _sd, _sx in (("Left", 1.0), ("Right", -1.0)):
        _X = P[_sd + "UpperLeg"]
        # (MIDDLE KEPT SMOOTH, user 2026-12-09: two round balls made two cheeks with a deep cleft between them when
        #  bending, "a questionable middle that might get the game banned": the thighs' INNER sides keep their own
        #  smooth shape, only the outer and back parts become the ball)
        _MID = float(_os.environ.get("FAT_BALL_MID", "0.55"))
        _wi = ss(0.0, _MID, np.abs(_X[:, 0]) - 0.12) if _MID > 0 else 1.0
        _to_sphere(_sd + "UpperLeg", ss(_BZ[0], _BZ[1], _X[:, 2]) * _wi, RB, lambda Q, sx=_sx: np.array([sx * 0.5, 0.0, 2.30]))
    _X = P["LowerTorso"]
    WB_LT = ss(_BZ[2], _BZ[3], _X[:, 2]) * SKIN["LowerTorso"]
    if _MID > 0:                                  # (no crease where the two cups would meet in the middle)
        WB_LT = WB_LT * ss(0.0, _MID, np.abs(_X[:, 0]))
    _to_sphere("LowerTorso", WB_LT, RC,
               lambda Q: np.stack([np.where(Q[:, 0] >= 0, 0.5, -0.5), np.zeros(len(Q)), np.full(len(Q), 2.30)], 1))
if _os.environ.get("FAT_BALL", "1") in ("1", "2"):
    if _os.environ.get("FAT_BALL", "1") == "2":
        # HIP ROLLERS (user 2026-12-09 on the ball version: "the butt of the avatar is getting increasingly bigger the lower
        # they go"): a ball shows its whole round side as the thigh folds, so the seat grew. Instead the thigh tops and the
        # hip piece's cup are shaped round the HIP AXIS (the line through both hip joints, the axis the thighs fold about):
        # every point keeps its distance from that axis while the thigh folds, so the seat stays the size it is standing.
        _RA = float(_os.environ.get("FAT_AXIS_R", "0.60"))
        def _axis_R(x):
            return _RA * (0.80 + 0.20 * ss(0.05, 0.40, np.abs(x)))
        def _to_axis(p, w, add):
            X = P[p] + SM[p]
            yz = X[:, 1:] - np.array([0.0, 2.30]); rho = np.linalg.norm(yz, axis=1) + 1e-9
            tgt = _axis_R(X[:, 0]) + add
            w = w * ss(0.12, 0.32, rho)
            SM[p][:, 1:] += yz / rho[:, None] * ((tgt - rho) * w)[:, None]
        for _sd in ("Left", "Right"):
            _X = P[_sd + "UpperLeg"]
            _to_axis(_sd + "UpperLeg", ss(1.86, 2.12, _X[:, 2]) * ss(1.05, 0.85, np.abs(_X[:, 0])), 0.0)
        _X = P["LowerTorso"]
        WB_LT = ss(2.66, 2.40, _X[:, 2]) * SKIN["LowerTorso"] * ss(1.05, 0.85, np.abs(_X[:, 0]))
        _to_axis("LowerTorso", WB_LT, 0.045)
    # (the ball's edge left rings round the standing thigh: the thigh's fat offsets are evened out along its skin)
    for _sd in ("Left", "Right"):
        _p = _sd + "UpperLeg"; _T = A[_p + "_T"].astype(int); _n = len(P[_p])
        _nb = [[] for _ in range(_n)]
        for _a, _b, _c in _T:
            _nb[_a] += [_b, _c]; _nb[_b] += [_a, _c]; _nb[_c] += [_a, _b]
        _nb = [np.unique(v) if v else np.array([i]) for i, v in enumerate(_nb)]
        _zw = ss(1.25, 1.50, P[_p][:, 2]) * ss(2.02, 1.86, P[_p][:, 2]) * SKIN[_p]
        for _ in range(int(_os.environ.get("FAT_THIGH_SMOOTH", "30"))):
            _avg = np.array([SM[_p][v].mean(0) for v in _nb])
            SM[_p] = SM[_p] + (_avg - SM[_p]) * (0.6 * _zw)[:, None]
# SEAT PANEL (user 2026-12-09, same note): between the two rigid thighs a cleft opens behind when the lifter bends. The
# hip piece's lower back, in the middle, reaches a little further down between the thighs (hidden between them when
# standing); it turns with the torso, so when bending it covers the gap between the thighs from behind.
_FILL = float(_os.environ.get("FAT_SEAT_PANEL", "0"))
if _FILL > 0:
    _X = P["LowerTorso"]
    _w = ss(0.40, 0.12, np.abs(_X[:, 0])) * ss(-0.05, 0.18, _X[:, 1]) * ss(2.60, 2.28, _X[:, 2]) * SKIN["LowerTorso"]
    SM["LowerTorso"][:, 2] -= _FILL * _w
    SM["LowerTorso"][:, 1] += 0.25 * _FILL * _w
for p in parts: keep_under_skin(p)
keep_layer("LowerTorso", "UpperTorso")
for sd in ("Left", "Right"):
    keep_layer(sd + "UpperLeg", "LowerTorso")
    keep_layer(sd + "UpperArm", "UpperTorso", 0.06)
    keep_layer(sd + "LowerLeg", sd + "UpperLeg", 0.06)
    keep_layer(sd + "LowerArm", sd + "UpperArm", 0.06)
def tuck_inside(a, legs, wa, margin=0.015):
    """points of a (weight wa) end up at least `margin` inside the nearest leg's skin (after the fat)"""
    Xa = P[a] + SM[a]
    best = np.full(len(Xa), np.inf); push = np.zeros_like(Xa)
    for lg in legs:
        Tl = A[lg + "_T"].astype(int); Xl = P[lg] + SM[lg]; Nl = vnormals(Xl, Tl)
        sidx = np.where(SKIN[lg])[0]
        dist, k = cKDTree(Xl[sidx]).query(Xa); k = sidx[k]
        sgn = ((Xa - Xl[k]) * Nl[k]).sum(1)
        need = np.clip(sgn + margin, 0, None)
        better = dist < best
        best = np.where(better, dist, best)
        push = np.where(better[:, None], -Nl[k] * need[:, None], push)
    w = wa * (best < 0.25)
    SM[a] = SM[a] + push * w[:, None]
    print("tuck %s: %d points pushed, max %.3f" % (a, int(((np.linalg.norm(push, axis=1) * w) > 1e-4).sum()), float((np.linalg.norm(push, axis=1) * w).max())))
tuck_inside("LowerTorso", ["LeftUpperLeg", "RightUpperLeg"], WB_LT)
np.savez(_os.environ.get("FAT_OUT", "fat01.npz"), **{p + "_D": SM[p] * S for p in parts})
# fold check: triangles that turn over
for p in parts:
    T = A[p + "_T"].astype(int); X0 = P[p]; X1 = X0 + SM[p]
    n0 = np.cross(X0[T[:, 1]] - X0[T[:, 0]], X0[T[:, 2]] - X0[T[:, 0]]); n1 = np.cross(X1[T[:, 1]] - X1[T[:, 0]], X1[T[:, 2]] - X1[T[:, 0]])
    flips = int(((n0 * n1).sum(1) <= 0).sum())
    if flips: print("FOLDS", p, flips)
print("saved")
