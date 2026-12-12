"""THE FAT BODY'S ARMPIT (user 2026-12-10: "Fix the armpit"). With the arm lifted, the inside of a fat upper arm and the
side of the chest under it were torn and dented: make_body_fat_01.py averages the fat offsets in a grid over ALL pieces,
and where the arm rests on the chest the arm took some of the chest's push and the chest some of the arm's. Here each
surface gets its own smooth fat again, ONLY in that patch, which is hidden between arm and chest while the arm hangs:
  - the inside of the upper arm: the arm's own fat (make_body_fat_01.fam_field's arm amounts) round its own axis;
  - the side of the chest: the torso's own round fat (make_body_fat_01.torso), evened out along the skin.
Pieces under the skin (muscles that show on trained bodies) move with the skin above them. Points, triangles, joints and
every other offset stay the same, so only MuscleBodyDataFat changes.
    python art/scripts/smooth_fat_armpit.py <fat folder in> <fat folder out>      (numpy only, seconds)
Run it again after make_body_fat_01 / slim_muscle_body rebuild the fat folder (from a folder it has not touched yet)."""
import base64, glob, os, struct, sys
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "src", "server", "Economy")
Q = 2000.0
TORSO_NEAR = float(os.environ.get("TORSO_NEAR", "0.24"))   # chest points this near the resting arm are filled again
ARM_NEAR = float(os.environ.get("ARM_NEAR", "0.26"))       # arm points this near the chest get the arm's own fat
RELAX = int(os.environ.get("RELAX", "6"))                  # times the chest's new fat is evened out along the skin
TOP = (4.36, 4.16)                                         # (left alone above this: the shoulder's own join)
ELBOW = (3.58, 3.74)                                       # (left alone below this: the elbow's join)


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def folder_bytes(folder):
    return base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(folder, "c*.txt")))))


def read_keys(folder):
    """MBD2 -> {part: (first key's points, its shading, triangles)} (Roblox axes, the plain 59 kg body)"""
    b = folder_bytes(folder)
    assert b[:4] == b"MBD2"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p = 7
    for _ in range(n_joints):
        p += 1 + b[p] + 12
    p += 12
    out = {}
    for _ in range(n_parts):
        length = b[p]
        name = b[p + 1:p + 1 + length].decode()
        p += 1 + length
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        p += 21 + (12 if kind == 3 else 48 if kind == 4 else 0)
        tri = np.frombuffer(b, "<u2", nt * 3, p).reshape(-1, 3).astype(int)
        p += nt * 6
        pts = np.frombuffer(b, "<i2", nv * 3, p).reshape(-1, 3) / Q + org
        nrm = np.frombuffer(b, "i1", nv * 3, p + nv * 6).reshape(-1, 3) / 127.0
        p += {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}[kind] * nv * 9
        if kind < 3:
            out[name] = (pts, nrm, tri)
    assert p == len(b)
    return out


def skin_of(tri, n):
    """True on the biggest connected piece (the skin)"""
    par = np.arange(n)

    def find(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for a, b, c in tri:
        for u, v in ((a, b), (b, c)):
            ru, rv = find(u), find(v)
            if ru != rv:
                par[ru] = rv
    r = np.array([find(i) for i in range(n)])
    u, c = np.unique(r, return_counts=True)
    return r == u[c.argmax()]


def vnormals(X, T):
    n = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    N = np.zeros_like(X)
    for k in range(3):
        np.add.at(N, T[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]


def nearest(A, B):
    d = np.linalg.norm(A[:, None, :] - B[None, :, :], axis=2)
    k = d.argmin(1)
    return d[np.arange(len(A)), k], k


def carry(X, skin, D0, D1, share):
    """the pieces under the skin take the change of the skin above them"""
    s, o = np.where(skin)[0], np.where(~skin)[0]
    d = np.linalg.norm(X[o][:, None, :] - X[s][None, :, :], axis=2)
    k = np.argsort(d, axis=1)[:, :4]
    w = 1.0 / np.maximum(np.take_along_axis(d, k, 1), 1e-3)
    w /= w.sum(1, keepdims=True)
    D = D1.copy()
    D[o] = D0[o] + ((D1 - D0)[s][k] * w[..., None]).sum(1)
    return D


def along(X, Q):
    """how far up the limb (points Q) each X is (0 bottom .. 1 top), and the direction straight away from its axis"""
    c = Q.mean(0)
    ax = np.linalg.svd(Q - c)[2][0]
    ax = ax if ax[1] > 0 else -ax
    t, tq = (X - c) @ ax, (Q - c) @ ax
    R = (X - c) - np.outer(t, ax)
    return np.clip((t - tq.min()) / (tq.max() - tq.min()), 0, 1), R / (np.linalg.norm(R, axis=1) + 1e-6)[:, None]


def arm_fat(X, upper, lower, sign):
    """make_body_fat_01.fam_field's arm fat (Roblox axes: x across, y up, -z front), and the arm hanging wider. The
    upper arm and forearm read the same field, so they still meet at the elbow"""
    f, u = along(X, upper)
    g = np.exp(-((f - 0.40) / 0.33) ** 2)
    up = u * (0.07 + 0.13 * g + 0.06 * np.clip(u[:, 2], 0, 1) * g)[:, None]
    f, u = along(X, lower)
    low = u * (0.04 + 0.05 * f)[:, None]
    w = ss(3.30, 3.60, X[:, 1])[:, None]
    d = (low + (up - low) * w) * ss(2.55, 2.80, X[:, 1])[:, None]
    d[:, 0] += sign * 0.14 * ss(4.45, 3.85, X[:, 1])
    return d


ELL = [((0.0, 2.92, -0.22), (0.90, 0.66, 0.72)),    # make_body_fat_01's round shapes: belly, ribcage, hips
       ((0.0, 3.72, 0.06), (0.96, 0.88, 0.74)),
       ((0.0, 2.52, 0.08), (1.00, 0.42, 0.66))]


def chest_fat(X, S):
    """make_body_fat_01.torso: a thin even layer, and the torso skin (points S, close together) pushed out to the
    three round shapes; a point moves as much as the skin in its own direction from the shape's middle"""
    fade = ss(4.80, 4.40, X[:, 1])
    R = X[:, [0, 2]] - np.array([0, 0.02])
    D = np.zeros_like(X)
    D[:, [0, 2]] = R / (np.linalg.norm(R, axis=1) + 1e-6)[:, None] * (0.07 * fade)[:, None]
    i = np.arange(3000) + 0.5
    phi, th = np.arccos(1 - 2 * i / 3000), np.pi * (1 + 5 ** 0.5) * i
    dirs = np.stack([np.cos(th) * np.sin(phi), np.cos(phi), np.sin(th) * np.sin(phi)], 1)
    for c, r in ELL:
        v = S - np.array(c)
        d = np.linalg.norm(v, axis=1) + 1e-6
        k = np.concatenate([(v[s:s + 2000] / d[s:s + 2000, None] @ dirs.T).argmax(1) for s in range(0, len(v), 2000)])
        far = np.full(len(dirs), -1.0)
        np.maximum.at(far, k, d)
        have = far > 0
        far = np.where(have, far, far[have][(dirs @ dirs[have].T).argmax(1)])
        push = np.clip(1.0 / np.linalg.norm(dirs / np.array(r), axis=1) - far, 0, None)
        push = np.where(push > 0, push + 0.06 * np.exp(-push / 0.06) - 0.06, 0)
        v = X - np.array(c)
        u = v / (np.linalg.norm(v, axis=1) + 1e-6)[:, None]
        near = u @ dirs.T
        w = np.exp((near - 1) / 0.004)                  # (the push of the directions around it, averaged)
        D += u * ((w @ push) / w.sum(1) * fade)[:, None]
    return D


def dense(X, T, n=7):
    """points all over the triangles T"""
    out = []
    for i in range(n + 1):
        for j in range(n + 1 - i):
            a, b = i / n, j / n
            out.append(X[T[:, 0]] * (1 - a - b) + X[T[:, 1]] * a + X[T[:, 2]] * b)
    return np.concatenate(out)


def relax(X, T, D, w, times):
    """the offsets evened out along the surface, by w"""
    n = len(X)
    W = np.zeros((n, n))
    for a, b in ((0, 1), (1, 2), (2, 0)):
        W[T[:, a], T[:, b]] = W[T[:, b], T[:, a]] = 1
    W /= np.maximum(W.sum(1), 1)[:, None]
    for _ in range(times):
        D = D + (W @ D - D) * (0.5 * w * (W.sum(1) > 0))[:, None]
    return D


def keep_under(X, T, skin, D, w, margin=0.012):
    """the pieces under the skin end up at least `margin` (or their own plain depth) below it"""
    sT = T[skin[T].all(1)]
    Y = X + D
    n = np.cross(Y[sT[:, 1]] - Y[sT[:, 0]], Y[sT[:, 2]] - Y[sT[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    n0 = np.cross(X[sT[:, 1]] - X[sT[:, 0]], X[sT[:, 2]] - X[sT[:, 0]])
    n0 /= np.maximum(np.linalg.norm(n0, axis=1), 1e-12)[:, None]
    mid, mid0 = Y[sT].mean(1), X[sT].mean(1)
    out, pushed = D.copy(), 0
    for i in np.where(~skin & (w > 0.02))[0]:
        for _ in range(3):
            k = np.argsort(np.linalg.norm(mid - (X[i] + out[i]), axis=1))[:6]
            high = ((X[i] + out[i] - mid[k]) * n[k]).sum(1)
            high0 = ((X[i] - mid0[k]) * n0[k]).sum(1)
            need = high + np.where(high0 < 0, np.minimum(margin, -high0), 0)
            need[high0 > 0] = 0
            j = need.argmax()
            if need[j] <= 1e-4:
                break
            out[i] -= n[k[j]] * need[j]
            pushed += 1
    return out, pushed


def report(name, X, T, D, near):
    e = np.unique(np.sort(np.concatenate([T[:, :2], T[:, 1:], T[:, [0, 2]]]), 1), axis=0)
    e = e[near[e].all(1)]
    tear = np.linalg.norm(D[e[:, 0]] - D[e[:, 1]], axis=1) / np.maximum(np.linalg.norm(X[e[:, 0]] - X[e[:, 1]], axis=1), 0.01)
    t = T[near[T].all(1)]
    Y = X + D
    n0 = np.cross(X[t[:, 1]] - X[t[:, 0]], X[t[:, 2]] - X[t[:, 0]])
    n1 = np.cross(Y[t[:, 1]] - Y[t[:, 0]], Y[t[:, 2]] - Y[t[:, 0]])
    return "%-14s torn edges %4d of %4d, turned-over triangles %3d" % (name, (tear > 0.8).sum(), len(e), ((n0 * n1).sum(1) <= 0).sum())


def main(src, dst):
    body = read_keys(os.path.join(ROOT, "MuscleBodyDataLean"))
    b = folder_bytes(src)
    assert b[:4] == b"MBF1"
    buf = bytearray(b)
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p = 7
    for _ in range(n_joints):
        p += 1 + b[p] + 12
    at = {}
    for _ in range(n_parts):
        length = b[p]
        name = b[p + 1:p + 1 + length].decode()
        nv = struct.unpack_from("<I", b, p + 1 + length)[0]
        p += 5 + length
        at[name] = (p, nv)
        p += nv * 9
    assert p == len(b)
    D0 = {n: np.frombuffer(b, "<i2", nv * 3, o).reshape(-1, 3) / Q for n, (o, nv) in at.items()}
    dN0 = {n: np.frombuffer(b, "i1", nv * 3, o + nv * 6).reshape(-1, 3) / 127.0 for n, (o, nv) in at.items()}
    skin = {n: skin_of(body[n][2], len(body[n][0])) for n in ("UpperTorso", "LeftUpperArm", "RightUpperArm",
                                                                  "LeftLowerArm", "RightLowerArm")}
    new = {}
    share = {}
    chest = body["UpperTorso"][0]
    # the arms; the elbow's own join stays as it was (ELBOW)
    chest_skin = dense(chest, body["UpperTorso"][2][skin["UpperTorso"][body["UpperTorso"][2]].all(1)], 4)
    for sd, sign in (("Left", -1), ("Right", 1)):
        for n in (sd + "UpperArm",):
            X, _, T = body[n]
            dist = np.concatenate([nearest(X[i:i + 500], chest_skin)[0] for i in range(0, len(X), 500)])
            w = ss(ARM_NEAR, ARM_NEAR * 0.6, dist) * ss(TOP[0], TOP[1], X[:, 1]) * ss(ELBOW[0], ELBOW[1], X[:, 1])
            D = D0[n] + (arm_fat(X, body[sd + "UpperArm"][0], body[sd + "LowerArm"][0], sign) - D0[n]) * w[:, None]
            D = carry(X, skin[n], D0[n], D, w)
            new[n], pushed = keep_under(X, T, skin[n], D, w)
            share[n] = w
    # the chest's two sides
    X, _, T = body["UpperTorso"]
    sk = skin["UpperTorso"]
    arms = np.concatenate([body[s + a][0][skin[s + a]] for s in ("Left", "Right") for a in ("UpperArm", "LowerArm")])
    dist, _ = nearest(X, arms)
    w = ss(TORSO_NEAR, TORSO_NEAR * 0.7, dist) * ss(TOP[0], TOP[1], X[:, 1])
    torso = np.concatenate([dense(body[p][0], body[p][2][skin_of(body[p][2], len(body[p][0]))[body[p][2]].all(1)], 5)
                            for p in ("UpperTorso", "LowerTorso")])
    D = D0["UpperTorso"] + (chest_fat(X, torso) - D0["UpperTorso"]) * w[:, None]
    D = relax(X, T, D, w, RELAX)
    D[~sk] = D0["UpperTorso"][~sk]
    D = carry(X, sk, D0["UpperTorso"], D, w)
    new["UpperTorso"], pushed = keep_under(X, T, sk, D, w)
    share["UpperTorso"] = w
    for n, D in new.items():
        X, N, T = body[n]
        near = np.linalg.norm(D - D0[n], axis=1) > 1e-3
        print("before", report(n, X, T, D0[n], near | (share[n] > 0)))
        print("after ", report(n, X, T, D, near | (share[n] > 0)))
        ring = near.copy()
        ring[T[near[T].any(1)].ravel()] = True
        dN = dN0[n].copy()
        dN[ring] = (vnormals(X + D, T) - N)[ring]
        o, nv = at[n]
        q = np.round(D * Q)
        q[~near] = np.round(D0[n] * Q)[~near]
        assert np.abs(q).max() < 32767
        buf[o:o + nv * 6] = q.astype("<i2").tobytes()
        buf[o + nv * 6:o + nv * 9] = np.clip(np.round(dN * 127), -127, 127).astype("i1").tobytes()
        print("       %d of %d points changed, biggest change %.3f" % (near.sum(), nv, np.linalg.norm(D - D0[n], axis=1).max()))
    text = base64.b64encode(bytes(buf)).decode()
    os.makedirs(dst, exist_ok=True)
    for old in glob.glob(os.path.join(dst, "c*.txt")):
        os.remove(old)
    for i in range(0, len(text), 180000):
        with open(os.path.join(dst, "c%02d.txt" % (i // 180000)), "w", newline="") as f:
            f.write(text[i:i + 180000])
    print("[FatArmpit] written", dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
