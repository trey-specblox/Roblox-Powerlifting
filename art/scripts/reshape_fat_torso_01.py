"""ONE ROUND BELLY, LESS ARCH, AT THE SOURCE (user 2026-12-16 on the untrained 120 kg body: "the body is still not round.
you have a slant ... where it should be a whole belly. The back should not have this weird arch thing"; then "Rebuild in
Blender" over more reshaping in the game). Reshapes the FULL-FAT torso offsets (MuscleBodyDataFat, UpperTorso and
LowerTorso only), designed at the size the user sees (the 120 kg class size), checked in Blender renders
(D:/ClaudeScratch/fatsrc/render_game.py) and in Studio:
  FRONT: the skin is pushed straight forward (never back) out to one ball (an ellipsoid, game size, LT space), so the old
         ledge where the low belly met the flat chest is filled on every strip and the belly rounds out from under the
         chest; the chest itself is not pushed (the bench bar's touch).
  BACK:  pushed straight back (never in) to a round back shape, filling the low back's arch.
  All points at one place move alike (skin, curled edges, pieces under the skin), the amounts are blurred and read from
  both sides averaged (mirror-even), and front points never go behind their plain place. No triangle turns over.
    python art/scripts/reshape_fat_torso_01.py <fat folder as smooth_fat_armpit.py left it> <fat folder out>
Run it again whenever make_body_fat_01 / slim_muscle_body / smooth_fat_armpit rebuild the fat folder, from a folder it has
not touched yet. The 2026-12-16 input is kept in D:/ClaudeScratch/fatsrc/MuscleBodyDataFat_before."""
import os, sys, struct, base64, glob
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import smooth_fat_armpit as sfa
ECON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "server", "Economy")
Q = 2000.0
def read_fat(folder):
    b = sfa.folder_bytes(folder)
    assert b[:4] == b"MBF1"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p = 7
    for _ in range(n_joints):
        p += 1 + b[p] + 12
    at = {}
    for _ in range(n_parts):
        L = b[p]; name = b[p + 1:p + 1 + L].decode(); nv = struct.unpack_from("<I", b, p + 1 + L)[0]
        p += 5 + L; at[name] = (p, nv); p += nv * 9
    D = {n: np.frombuffer(b, "<i2", nv * 3, o).reshape(-1, 3) / Q for n, (o, nv) in at.items()}
    dN = {n: np.frombuffer(b, "i1", nv * 3, o + nv * 6).reshape(-1, 3) / 127.0 for n, (o, nv) in at.items()}
    return b, at, D, dN
def bodies():
    lean = sfa.read_keys(os.path.join(ECON, "MuscleBodyDataLean"))
    big = sfa.read_keys(os.path.join(ECON, "MuscleBodyData"))
    return lean, big
def ray_profile(parts, x=0.0, ys=None, front=True):
    """front-most (or back-most) z of the triangles at (x, y) for each y: exact ray / triangle"""
    out = []
    tris = []
    for X, T in parts:
        tris.append(X[T])
    A = np.concatenate(tris)
    for y in ys:
        a, b, c = A[:, 0], A[:, 1], A[:, 2]
        # barycentric in the xy plane
        v0 = b[:, :2] - a[:, :2]; v1 = c[:, :2] - a[:, :2]; v2 = np.array([x, y]) - a[:, :2]
        den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
        ok = np.abs(den) > 1e-12
        u = np.where(ok, (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / np.where(ok, den, 1), -1)
        v = np.where(ok, (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / np.where(ok, den, 1), -1)
        inside = ok & (u >= 0) & (v >= 0) & (u + v <= 1)
        z = a[:, 2] + u * (b[:, 2] - a[:, 2]) + v * (c[:, 2] - a[:, 2])
        z = z[inside]
        out.append((z.min() if front else z.max()) if len(z) else np.nan)
    return np.array(out)
def ray_down(parts, x, zs):
    """highest y of the triangles at (x, z) for each z"""
    A = np.concatenate([X[T] for X, T in parts])
    out = []
    for z in zs:
        a, b, c = A[:, 0], A[:, 1], A[:, 2]
        P2 = lambda q: q[:, [0, 2]]
        v0 = P2(b) - P2(a); v1 = P2(c) - P2(a); v2 = np.array([x, z]) - P2(a)
        den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
        ok = np.abs(den) > 1e-12
        u = np.where(ok, (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / np.where(ok, den, 1), -1)
        v = np.where(ok, (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / np.where(ok, den, 1), -1)
        inside = ok & (u >= 0) & (v >= 0) & (u + v <= 1)
        y = (a[:, 1] + u * (b[:, 1] - a[:, 1]) + v * (c[:, 1] - a[:, 1]))[inside]
        out.append(y.max() if len(y) else np.nan)
    return np.array(out)

# ---- reshape

import json
lean, big = bodies()
_, _, D, _ = read_fat(sys.argv[1])
names = ("UpperTorso", "LowerTorso")
P = {n: big[n][0] for n in names}; T = {n: big[n][2] for n in names}
W, H = (120 / 59) ** 0.56, (120 / 59) ** 0.30
S = np.array([W, H, W])
X0 = {n: (P[n] + D[n]) * S for n in names}            # the untrained 120 kg torso, game size
LTc = (X0["LowerTorso"].min(0) + X0["LowerTorso"].max(0)) / 2
cfg = json.loads(os.environ.get("CFG", "{}"))
E = cfg.get("belly", {"c": [0, 0.85, -0.45], "r": [1.45, 1.0, 0.88]})   # (game size, LT space) the belly: one ball
parts = [(X0[n] - LTc, T[n]) for n in names]
gxs = np.arange(0, 1.85, 0.05); gys = np.arange(-0.30, 2.30, 0.04)
Gf = np.full((len(gxs), len(gys)), np.nan)
for i, x in enumerate(gxs):
    a1 = ray_profile(parts, x, gys, True); a2 = ray_profile(parts, -x, gys, True)
    Gf[i] = np.where(np.isnan(a1), a2, np.where(np.isnan(a2), a1, (a1 + a2) / 2))     # (even: both sides averaged)
GX_, GY_ = np.meshgrid(gxs, gys, indexing="ij")
cE = np.array(E["c"]); rE = np.array(E["r"])
qE = 1 - (GX_ / rE[0]) ** 2 - ((GY_ - cE[1]) / rE[1]) ** 2
tf = np.where(qE > 0, cE[2] - rE[2] * np.sqrt(np.clip(qE, 0, None)), np.nan)
amtF = np.nan_to_num(np.clip(Gf - tf, 0, None))                       # forward, game size, outward only
sft = cfg.get("soft", 0.10); amtF = np.where(amtF > 0, amtF + sft * np.exp(-amtF / sft) - sft, 0)
for _ in range(cfg.get("blur", 3)):
    B2 = amtF.copy(); B2[1:-1, 1:-1] = (amtF[1:-1, 1:-1] * 4 + amtF[:-2, 1:-1] + amtF[2:, 1:-1] + amtF[1:-1, :-2] + amtF[1:-1, 2:]) / 8; amtF = B2
def sampleF(Xg):
    fx = np.abs(Xg[:, 0]) / 0.05; fy = (Xg[:, 1] - gys[0]) / 0.04
    i0 = np.clip(np.floor(fx).astype(int), 0, len(gxs) - 2); j0 = np.clip(np.floor(fy).astype(int), 0, len(gys) - 2)
    tx = np.clip(fx - i0, 0, 1); ty = np.clip(fy - j0, 0, 1)
    v = amtF[i0, j0] * (1 - tx) * (1 - ty) + amtF[i0 + 1, j0] * tx * (1 - ty) + amtF[i0, j0 + 1] * (1 - tx) * ty + amtF[i0 + 1, j0 + 1] * tx * ty
    return np.where((fx <= len(gxs) - 1) & (fy >= 0) & (fy <= len(gys) - 1), v, 0)
# BACK (as reshape2, in the plain size, outward only)
Gys = np.arange(2.10, 4.30, 0.03)
def backgrid():
    xs = np.arange(0, 1.24, 0.04); G = np.full((len(xs), len(Gys)), np.nan)
    partsP = [(P[n] + D[n], T[n]) for n in names]
    for i, x in enumerate(xs):
        a = ray_profile(partsP, x, Gys, False); b2 = ray_profile(partsP, -x, Gys, False)
        G[i] = np.where(np.isnan(a), b2, np.where(np.isnan(b2), a, (a + b2) / 2))
    return xs, G
BACK = cfg.get("back", {"c": [0, 3.10, 0.20], "r": [1.0, 0.95, 0.52], "fadeLow": [2.55, 2.78]})
bxs, Gb = backgrid()
XX, YY = np.meshgrid(bxs, Gys, indexing="ij")
c = np.array(BACK["c"]); r = np.array(BACK["r"])
qq = 1 - (XX / r[0]) ** 2 - ((YY - c[1]) / r[1]) ** 2
tb = np.where(qq > 0, c[2] + r[2] * np.sqrt(np.clip(qq, 0, None)), np.nan)
amtB = np.nan_to_num(np.clip(tb - Gb, 0, None)); fl = BACK["fadeLow"]; t_ = np.clip((Gys - fl[0]) / (fl[1] - fl[0]), 0, 1)
amtB *= (t_ * t_ * (3 - 2 * t_))[None, :]
sft = 0.10; amtB = np.where(amtB > 0, amtB + sft * np.exp(-amtB / sft) - sft, 0)
for _ in range(3):
    B2 = amtB.copy(); B2[1:-1, 1:-1] = (amtB[1:-1, 1:-1] * 4 + amtB[:-2, 1:-1] + amtB[2:, 1:-1] + amtB[1:-1, :-2] + amtB[1:-1, 2:]) / 8; amtB = B2
def sampleB(X):
    fx = np.abs(X[:, 0]) / 0.04; fy = (X[:, 1] - Gys[0]) / 0.03
    i0 = np.clip(np.floor(fx).astype(int), 0, len(bxs) - 2); j0 = np.clip(np.floor(fy).astype(int), 0, len(Gys) - 2)
    tx = np.clip(fx - i0, 0, 1); ty = np.clip(fy - j0, 0, 1)
    v = amtB[i0, j0] * (1 - tx) * (1 - ty) + amtB[i0 + 1, j0] * tx * (1 - ty) + amtB[i0, j0 + 1] * (1 - tx) * ty + amtB[i0 + 1, j0 + 1] * tx * ty
    return np.where((fx <= len(bxs) - 1) & (fy >= 0) & (fy <= len(Gys) - 1), v, 0)
# middle depth per place (plain size) to tell front from back
partsP = [(P[n] + D[n], T[n]) for n in names]
mxs = np.arange(0, 1.6, 0.05); mys = np.arange(2.0, 4.6, 0.05)
MID = np.zeros((len(mxs), len(mys)))
for i, x in enumerate(mxs):
    f = ray_profile(partsP, x, mys, True); b2 = ray_profile(partsP, x, mys, False)
    MID[i] = np.nan_to_num((f + b2) / 2)
def mid_at(X):
    i = np.clip(np.round(np.abs(X[:, 0]) / 0.05).astype(int), 0, len(mxs) - 1); j = np.clip(np.round((X[:, 1] - mys[0]) / 0.05).astype(int), 0, len(mys) - 1)
    return MID[i, j]
newD = {}
for n in names:
    Xp = P[n] + D[n]                              # plain size, full fat
    Xg = Xp * S - LTc                             # game size, LT space
    m = mid_at(Xp)
    fw = np.clip((m - Xp[:, 2]) / 0.15, 0, 1); bw = np.clip((Xp[:, 2] - m) / 0.15, 0, 1)
    a = -sampleF(Xg)
    d = D[n].copy()
    d[:, 2] += a / W * fw                          # (game -> plain size)
    d[:, 2] += sampleB(Xp) * bw
    # never less fat than none at the front: a front point may not go behind its plain place
    back_lim = fw > 0
    d[:, 2] = np.where(back_lim, np.minimum(d[:, 2], np.maximum(D[n][:, 2], 0)), d[:, 2])
    newD[n] = d
R = newD
for n in names:
    X = P[n]; Tn = T[n]
    A0 = X + D[n]; X1 = X + newD[n]
    n0 = np.cross(A0[Tn[:, 1]] - A0[Tn[:, 0]], A0[Tn[:, 2]] - A0[Tn[:, 0]]); n1 = np.cross(X1[Tn[:, 1]] - X1[Tn[:, 0]], X1[Tn[:, 2]] - X1[Tn[:, 0]])
    print("folds", n, int(((n0 * n1).sum(1) <= 0).sum()), "max move %.3f" % np.abs(newD[n] - D[n]).max())
parts1 = [((P[n] + newD[n]) * S - LTc, T[n]) for n in names]
yy = np.arange(1.9, -0.15, -0.05)
for x in (0.0, 0.5, -0.5, 0.9):
    f = ray_profile(parts1, x, yy, True)
    print("game front x %+.1f:" % x, " ".join("%.2f:%.2f" % (y, z) for y, z in zip(yy, f)))
bk = ray_profile(parts1, 0.0, yy, False)
print("game back  x +0.0:", " ".join("%.2f:%.2f" % (y, z) for y, z in zip(yy, bk)))

# ---- write

dst = sys.argv[2]
b, at, D, dN = read_fat(sys.argv[1])
buf = bytearray(b)
for n in ("UpperTorso", "LowerTorso"):
    X, N, T = lean[n]
    Dn = R[n]
    changed = np.linalg.norm(Dn - D[n], axis=1) > 1e-4
    ring = changed.copy(); ring[T[changed[T].any(1)].ravel()] = True
    newN = dN[n].copy()
    newN[ring] = (sfa.vnormals(X + Dn, T) - N)[ring]
    o, nv = at[n]
    q = np.round(Dn * Q); assert np.abs(q).max() < 32767
    buf[o:o + nv * 6] = q.astype("<i2").tobytes()
    buf[o + nv * 6:o + nv * 9] = np.clip(np.round(newN * 127), -127, 127).astype("i1").tobytes()
    print(n, "changed", int(changed.sum()), "of", nv, "max %.3f" % np.linalg.norm(Dn - D[n], axis=1).max())
text = base64.b64encode(bytes(buf)).decode()
os.makedirs(dst, exist_ok=True)
for old in glob.glob(os.path.join(dst, "c*.txt")): os.remove(old)
for i in range(0, len(text), 180000):
    open(os.path.join(dst, "c%02d.txt" % (i // 180000)), "w", newline="").write(text[i:i + 180000])
print("written", dst)
