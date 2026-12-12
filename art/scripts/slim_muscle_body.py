"""Thin the muscle body for the game (user 2026-12-09: "optimize everything you make").

    python art/scripts/slim_muscle_body.py <full fat folder>        (needs numpy only; about a minute)

The full-detail body was 61,024 triangles. This picks the points to KEEP and new triangles, THE SAME for every key
shape (27 main + 27 lean keys, 5 arms, 3 calves) and the fat offsets, so every body still blends point for point:
    1. points buried inside another muscle of the same piece in every shape are found; their triangles go;
    2. half-edge collapses with quadrics over position AND shading, the worst over several shapes (small / half / max,
       lean / big, fully fat) at once: no kept point is moved and its own shading is kept, so the muscles keep their
       definition. TAU = the allowed error in studs. Arms near a joint line are held tighter (the fat elbow opened).
    3. a second, lighter pick INSIDE the first (TAU_LIGHT) for figures seen from far away (computer lifters, staff).
Hands and hand shapes are never touched (the approved original hands).

Reads  art/exports/muscle_body_full/{main,lean}.bin.xz (the full-detail MBD2 files; made from the folders once with
       --keep-full) and the full-detail MBF1 fat folder given.
Writes src/server/Economy/MuscleBodyData, MuscleBodyDataLean, MuscleBodyDataFat and MuscleBodyDataLight (MBL1:
       "MBL1", u16 parts, per part u8 name length, name, u32 points, u32 triangles, points u16 (index in the part),
       triangles x3 u16 (indices in that list)). After export_body_morph.py: run --keep-full, then this.
"""
import base64
import glob
import heapq
import lzma
import os
import struct
import sys
from multiprocessing import Pool

os.environ.setdefault("OPENBLAS_NUM_THREADS", "1")
import numpy as np  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ECO = os.path.join(ROOT, "src", "server", "Economy")
FULL = os.path.join(ROOT, "art", "exports", "muscle_body_full")
KEYS = {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}
Q = 2000.0
WN = 0.02                # studs per unit of shading difference
TAU, TAU_LIGHT = 0.014, 0.026
TAU_LIGHT_TORSO = 0.017   # (the fat belly's edge over the hips went ragged at 0.026)
SEAM_NEAR, SEAM_FAR, SEAM_GAIN = 0.02, 0.05, 9.0
BURIED = 0.006           # studs under another muscle's skin to count as buried


# ---------------------------------------------------------------- files
def folder_bytes(folder):
    return base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(folder, "c*.txt")))))


def write_folder(folder, data, size=180000):
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "c*.txt")):
        os.remove(old)
    b = base64.b64encode(bytes(data)).decode()
    for i in range(0, len(b), size):
        with open(os.path.join(folder, "c%02d.txt" % (i // size)), "w") as f:
            f.write(b[i:i + size])
    return len(b)


def parse_body(b):
    assert b[:4] == b"MBD2"
    n, nj = struct.unpack_from("<HB", b, 4)
    p = 7
    for _ in range(nj):
        p += 1 + b[p] + 12
    p += 12
    head, parts = b[:p], {}
    for _ in range(n):
        s = p
        L = b[p]
        name = b[p + 1:p + 1 + L].decode()
        p += 1 + L
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        extra = 12 if kind == 3 else 48 if kind == 4 else 0
        mid = b[p + 9:p + 21 + extra]
        p += 21 + extra
        T = np.frombuffer(b, "<u2", nt * 3, p).reshape(-1, 3).astype(int)
        p += nt * 6
        raw = []
        for _ in range(KEYS[kind]):
            raw.append((np.frombuffer(b, "<i2", nv * 3, p).reshape(-1, 3),
                        np.frombuffer(b, "i1", nv * 3, p + nv * 6).reshape(-1, 3)))
            p += nv * 9
        parts[name] = dict(kind=kind, nv=nv, T=T, org=org, mid=mid, raw=raw, whole=b[s:p])
    assert p == len(b)
    return head, parts


def parse_fat(b):
    assert b[:4] == b"MBF1"
    n, nj = struct.unpack_from("<HB", b, 4)
    p = 7
    for _ in range(nj):
        p += 1 + b[p] + 12
    head, parts = b[:p], {}
    for _ in range(n):
        L = b[p]
        name = b[p + 1:p + 1 + L].decode()
        nv = struct.unpack_from("<I", b, p + 1 + L)[0]
        p += 1 + L + 4
        parts[name] = (np.frombuffer(b, "<i2", nv * 3, p).reshape(-1, 3),
                       np.frombuffer(b, "i1", nv * 3, p + nv * 6).reshape(-1, 3))
        p += nv * 9
    assert p == len(b)
    return head, parts


def load_all(fat_folder):
    M = parse_body(lzma.open(os.path.join(FULL, "main.bin.xz")).read())
    L = parse_body(lzma.open(os.path.join(FULL, "lean.bin.xz")).read())
    return M, L, parse_fat(folder_bytes(fat_folder))


def key(part, i):
    q, n = part["raw"][i]
    return q / Q + part["org"], n / 127.0


def some_shapes(name, M, L, F):
    """the shapes the thinning is judged on: (shapes, points, 3) positions and unit shading"""
    ks = {0: [0, 13, 26], 1: [0, 2, 4], 2: [0, 2]}[M[name]["kind"]]
    S = [key(M[name], i) for i in ks] + [key(L[name], i) for i in ks]
    p, n = key(L[name], 0)
    S.append((p + F[name][0] / Q, n + F[name][1] / 127.0))
    P, N = np.stack([s[0] for s in S]), np.stack([s[1] for s in S])
    return P, N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)


def every_shape(name, M, L, F):
    S = [key(A[name], i)[0] for A in (M, L) for i in range(len(M[name]["raw"]))]
    for A in (M, L):
        for f in (0.5, 1.0):
            S.append(key(A[name], 0)[0] + f * F[name][0] / Q)
    return S


# ---------------------------------------------------------------- 1. buried points
def islands(T, n):
    par = list(range(n))

    def f(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for a, b, c in T:
        par[f(a)] = f(b)
        par[f(b)] = f(c)
    return np.unique([f(i) for i in range(n)], return_inverse=True)[1]


def winding(X, P, T):
    out = np.zeros(len(X))
    A, B, C = (P[T[:, i]].astype(np.float32) for i in range(3))
    for s in range(0, len(X), 256):
        q = X[s:s + 256, None].astype(np.float32)
        a, b, c = A - q, B - q, C - q
        la, lb, lc = (np.sqrt((x * x).sum(2)) for x in (a, b, c))
        den = la * lb * lc + (a * b).sum(2) * lc + (b * c).sum(2) * la + (c * a).sum(2) * lb
        out[s:s + 256] = np.arctan2((a * np.cross(b, c)).sum(2), den).sum(1) / (2 * np.pi)
    return out


def buried_in_shape(job):
    name, P, T = job
    isl, hid = islands(T, len(P)), np.zeros(len(P), bool)
    for i in range(isl.max() + 1):
        t = T[isl[T[:, 0]] == i]
        q = np.where((isl != i) & ~hid)[0]
        lo, hi = P[isl == i].min(0), P[isl == i].max(0)
        q = q[((P[q] > lo) & (P[q] < hi)).all(1)]
        if len(q):
            q = q[np.abs(winding(P[q], P, t)) > 0.9]
        if not len(q):
            continue
        c = P[t].mean(1)
        nn = np.cross(P[t[:, 1]] - P[t[:, 0]], P[t[:, 2]] - P[t[:, 0]])
        nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12)
        for s in range(0, len(q), 256):
            z = P[q[s:s + 256]]
            j = np.argsort(((z[:, None] - c) ** 2).sum(2), 1)[:, :8]
            dep = np.abs(((z[:, None] - c[j]) * nn[j]).sum(2)).min(1)
            hid[q[s:s + 256][dep > BURIED]] = True
    return name, hid


# ---------------------------------------------------------------- 2. thinning
def seam_gain(P, others):
    """points within SEAM_FAR of a neighbouring piece's points, in any shape, are held up to SEAM_GAIN x tighter"""
    d = np.full(P.shape[1], 9.0)
    for X in others:
        for i, j in ([(i, i) for i in range(len(P))] if len(X) == len(P) else [(0, 0), (-1, -1)]):
            a, b = P[i], X[j]
            q = np.where(((a > b.min(0) - SEAM_FAR) & (a < b.max(0) + SEAM_FAR)).all(1))[0]
            for s in range(0, len(q), 512):
                u = q[s:s + 512]
                d[u] = np.minimum(d[u], np.sqrt(((a[u, None] - b) ** 2).sum(2)).min(1))
    return 1 + (SEAM_GAIN - 1) * np.clip((SEAM_FAR - d) / (SEAM_FAR - SEAM_NEAR), 0, 1)


def thin(P, N, T, tau, gain=None):
    S, n, _ = P.shape
    X = np.concatenate([P, WN * N], 2)
    A, B, C, W = np.zeros((n, S, 6, 6)), np.zeros((n, S, 6)), np.zeros((n, S)), np.zeros(n)
    p, q, r = (X[:, T[:, i]] for i in range(3))
    e1 = q - p
    e1 /= np.maximum(np.linalg.norm(e1, axis=2, keepdims=True), 1e-12)
    e2 = r - p
    e2 -= (e2 * e1).sum(2, keepdims=True) * e1
    e2 /= np.maximum(np.linalg.norm(e2, axis=2, keepdims=True), 1e-12)
    At = np.eye(6) - e1[..., None] * e1[..., None, :] - e2[..., None] * e2[..., None, :]
    p1, p2 = (p * e1).sum(2), (p * e2).sum(2)
    Bt, Ct = p1[..., None] * e1 + p2[..., None] * e2 - p, (p * p).sum(2) - p1 ** 2 - p2 ** 2
    cr = np.cross(P[:, T[:, 1]] - P[:, T[:, 0]], P[:, T[:, 2]] - P[:, T[:, 0]])
    w = np.linalg.norm(cr, axis=2).mean(0) / 6
    for c in range(3):
        np.add.at(A, T[:, c], (At * w[None, :, None, None]).transpose(1, 0, 2, 3))
        np.add.at(B, T[:, c], (Bt * w[None, :, None]).transpose(1, 0, 2))
        np.add.at(C, T[:, c], (Ct * w[None]).T)
        np.add.at(W, T[:, c], w)
    count = {}
    for t in T:
        for a, b in ((0, 1), (1, 2), (2, 0)):
            k = (min(t[a], t[b]), max(t[a], t[b]))
            count[k] = count.get(k, 0) + 1
    rim = np.zeros(n, bool)
    for (a, b), c in count.items():          # an open edge holds its own line
        if c == 1:
            rim[a] = rim[b] = True
            o, d = P[:, a], P[:, b] - P[:, a]
            ln = np.linalg.norm(d, axis=1, keepdims=True)
            d = d / np.maximum(ln, 1e-12)
            pd = (o * d).sum(1, keepdims=True)
            Qe, be = np.zeros((S, 6, 6)), np.zeros((S, 6))
            Qe[:, :3, :3] = np.eye(3) - d[:, :, None] * d[:, None, :]
            be[:, :3] = pd * d - o
            ww = 3.0 * float((ln ** 2).mean())
            for v in (a, b):
                A[v] += ww * Qe
                B[v] += ww * be
                C[v] += ww * ((o * o).sum(1) - pd[:, 0] ** 2)
    vt, tri, alive = [set() for _ in range(n)], [list(map(int, t)) for t in T], [True] * len(T)
    for i, t in enumerate(tri):
        for v in t:
            vt[v].add(i)
    live, stamp = np.ones(n, bool), np.zeros(n, int)

    def near(u):
        s = set()
        for i in vt[u]:
            s.update(tri[i])
        s.discard(u)
        return s

    def measure(t):
        a, b, c = P[:, t[:, 0]], P[:, t[:, 1]], P[:, t[:, 2]]
        nn = np.cross(b - a, c - a)
        ln = np.linalg.norm(nn, axis=2)
        side = np.maximum(np.maximum(((b - a) ** 2).sum(2), ((c - b) ** 2).sum(2)), ((a - c) ** 2).sum(2))
        m = N[:, t].mean(2)
        facing = (nn * m).sum(2) / np.maximum(ln * np.linalg.norm(m, axis=2), 1e-14)
        return nn, ln, (ln / np.maximum(side, 1e-14)).min(), facing

    def fine(u, v):
        shared = vt[u] & vt[v]
        if len(near(u) & near(v)) != len(shared) or (rim[u] and not (rim[v] and len(shared) == 1)):
            return False
        rest = [tri[i] for i in vt[u] if i not in shared]
        if not rest:
            return False
        t0 = np.array(rest)
        n0, l0, q0, f0 = measure(t0)
        n1, l1, q1, f1 = measure(np.where(t0 == u, v, t0))
        big = l0 > 1e-6
        return not (((n0 * n1).sum(2)[big] < 0.35 * (l0 * l1)[big] - 1e-14).any() or q1 < min(0.10, 0.7 * q0)
                    or (f1 < np.minimum(0.5, f0 - 0.1)).any())

    heap = []

    def push(u):
        vs = sorted(near(u))
        if not vs:
            return
        x = X[:, vs].transpose(1, 0, 2)
        g = np.einsum("vsi,sij,vsj->vs", x, A[u], x) + 2 * np.einsum("vsi,si->vs", x, B[u]) + C[u]
        c = np.maximum(g, 0).max(1) / max(W[u], 1e-12) * (1 if gain is None else gain[u])
        c = c + 1e-9 * ((X[0, vs, :3] - X[0, u, :3]) ** 2).sum(1)
        o = np.argsort(c)[:6]
        stamp[u] += 1
        heapq.heappush(heap, (float(c[o[0]]), u, int(stamp[u]), 0, [(float(c[i]), vs[i]) for i in o]))
    used = np.unique(T)
    for u in used:
        push(int(u))
    while heap:
        c, u, st, k, cand = heapq.heappop(heap)
        if not live[u] or stamp[u] != st:
            continue
        if c > tau * tau:
            break
        v = cand[k][1]
        if live[v] and vt[u] & vt[v] and fine(u, v):
            touched = near(u) | {v}
            for i in list(vt[u]):
                if v in tri[i]:
                    alive[i] = False
                    for x in tri[i]:
                        vt[x].discard(i)
                else:
                    tri[i][tri[i].index(u)] = v
                    vt[v].add(i)
            vt[u] = set()
            live[u] = False
            A[v] += A[u]
            B[v] += B[u]
            C[v] += C[u]
            W[v] += W[u]
            for x in touched:
                if live[x]:
                    push(x)
        elif k + 1 < len(cand):
            heapq.heappush(heap, (cand[k + 1][0], u, st, k + 1, cand))
    left = [t for i, t in enumerate(tri) if alive[i]]
    keep = np.unique(left)
    index = np.full(n, -1)
    index[keep] = np.arange(len(keep))
    return keep, index[np.array(left)]


def thin_piece(job):
    name, P, N, T, others = job
    keep, T1 = thin(P, N, T, TAU, seam_gain(P, others) if others else None)
    k2, T2 = thin(P[:, keep], N[:, keep], T1, TAU_LIGHT_TORSO if "Torso" in name else TAU_LIGHT)
    return name, keep, T1, k2, T2


# ---------------------------------------------------------------- 3. the game's files
def main(fat_folder):
    (mh, M), (lh, L), (fh, F) = load_all(fat_folder)
    names = [n for n in M if M[n]["kind"] < 3 and "Hand" not in n]
    with Pool(max(2, os.cpu_count() - 2)) as pool:
        hid = {}
        jobs = [(n, P, M[n]["T"]) for n in names for P in every_shape(n, M, L, F)]
        for n, h in pool.imap_unordered(buried_in_shape, jobs):
            hid[n] = hid.get(n, True) & h
        shapes = {n: some_shapes(n, M, L, F) for n in names}
        jobs = []
        for n in names:
            T = M[n]["T"]
            T = T[~hid[n][T].all(1)]
            others = [shapes[o][0] for o in names if o != n] if "Arm" in n else None
            jobs.append((n, *shapes[n], T, others))
        picks = {r[0]: r[1:] for r in pool.imap_unordered(thin_piece, jobs)}
    full = near = light = 0
    for n in M:
        if M[n]["kind"] < 3:
            full += len(M[n]["T"])
            if n not in picks:
                near += len(M[n]["T"])
                light += len(M[n]["T"])
            else:
                near += len(picks[n][1])
                light += len(picks[n][3])
                print("%-15s %5d -> %4d -> %4d triangles" % (n, len(M[n]["T"]), len(picks[n][1]), len(picks[n][3])))
    print("[Slim] body: %d -> %d triangles, light figures %d" % (full, near, light))

    def packed(head, A):
        buf = bytearray(head)
        for n, d in A.items():
            if n not in picks:
                buf += d["whole"]
                continue
            keep, T = picks[n][:2]
            nb = n.encode()
            buf += struct.pack("<B", len(nb)) + nb + struct.pack("<BII", d["kind"], len(keep), len(T)) + d["mid"]
            buf += T.astype("<u2").tobytes()
            for q, s in d["raw"]:
                buf += q[keep].tobytes() + s[keep].tobytes()
        return buf
    fat = bytearray(fh)
    for n, (q, s) in F.items():
        keep = picks[n][0] if n in picks else np.arange(len(q))
        nb = n.encode()
        fat += struct.pack("<B", len(nb)) + nb + struct.pack("<I", len(keep)) + q[keep].tobytes() + s[keep].tobytes()
    lit = bytearray(b"MBL1" + struct.pack("<H", len(picks)))
    for n, (_, _, k2, T2) in picks.items():
        nb = n.encode()
        lit += struct.pack("<B", len(nb)) + nb + struct.pack("<II", len(k2), len(T2))
        lit += k2.astype("<u2").tobytes() + T2.astype("<u2").tobytes()
    for folder, data in (("MuscleBodyData", packed(mh, M)), ("MuscleBodyDataLean", packed(lh, L)),
                         ("MuscleBodyDataFat", fat), ("MuscleBodyDataLight", lit)):
        print("[Slim] %-20s %.2f MB" % (folder, write_folder(os.path.join(ECO, folder), data) / 1e6))


if __name__ == "__main__":
    if sys.argv[1] == "--keep-full":
        os.makedirs(FULL, exist_ok=True)
        for folder, out in (("MuscleBodyData", "main"), ("MuscleBodyDataLean", "lean")):
            b = folder_bytes(os.path.join(ECO, folder))
            _, parts = parse_body(b)
            assert parts["UpperTorso"]["nv"] > 8000, folder + " is already the thinned body"
            with lzma.open(os.path.join(FULL, out + ".bin.xz"), "w", preset=9) as f:
                f.write(b)
            print("[Slim] kept the full", folder, len(b))
    else:
        main(sys.argv[1])
