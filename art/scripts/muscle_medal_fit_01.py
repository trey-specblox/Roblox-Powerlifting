"""muscle_medal_fit_01.py : the medal a MUSCLE BODY wears, fitted to one body (2026-12-11).

The muscle body has no fixed builds, so a ribbon cannot be a model per build as WornMedal_01's was: the game draws it
afresh on the body it is given (src/server/Economy/MuscleMedalFit.luau, a step-for-step copy of fit() below: change one,
change the other). The disc and its CENTRAL text stay the uploaded WornMedal_01 meshes; this gives the place they lie at
and the ribbon's points.

HOW. Half the loop (the body is mirror-even) is drawn through four guide places read from the body: the back of the neck's
root, the top of the trapezius beside the neck, the collar bone, the disc's ring. Each guide has the way OUT of the body
there; rays come in along it onto the torso piece. Both EDGES of the ribbon are then pulled tight as strings over what the
rays hit (CLEAR above the skin: the singlet lies under it): a string touches the high places and spans the hollows between
the muscles, as a ribbon does. Two strings, so the ribbon leans with the slope it lies on.

Axes: Roblox, the body's rest frame (y up from the floor, the lifter faces -z).
  python art/scripts/muscle_medal_fit_01.py <out folder> "<bodies>"      writes <body>.npz (points, faces, disc frame)"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "muscle_moves"))

CLEAR = 0.055          # the ribbon's inner face off the skin: the singlet (0.022, its piping 0.032) lies between
WIDE, THICK = 0.20, 0.025
TIP = 0.05             # its width at the ring
TAPER = 0.35
N = 44                 # sections from the back of the neck to the ring
DISC_R, DISC_T, RING = 0.30, 0.06, 0.30 + 0.025 + 0.055
HANG = 0.60            # from here on (share of the half loop) it hangs to the ring
DISC_DOWN = 0.98       # the disc's middle under the neck joint (59 kg; x the class height), as on the approved figures


def ray(tri, o, d):
    """the nearest hit of o + t d (t > 0) on the triangles (v0, e1, e2), or None"""
    v0, e1, e2 = tri
    h = np.cross(d, e2)
    a = (e1 * h).sum(1)
    ok = np.abs(a) > 1e-9
    f = np.where(ok, 1 / np.where(ok, a, 1), 0)
    s = o - v0
    u = f * (s * h).sum(1)
    q = np.cross(s, e1)
    v = f * (q * d).sum(1)
    t = f * (e2 * q).sum(1)
    hit = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6) & (t > 1e-6)
    return float(t[hit].min()) if hit.any() else None


def unit(v):
    return v / np.linalg.norm(v)


def spline(keys, u):
    """Catmull-Rom through keys [(u, vector)]"""
    k = max(0, min(len(keys) - 2, sum(1 for a, _ in keys if a <= u) - 1))
    (u1, p1), (u2, p2) = keys[k], keys[k + 1]
    u0, p0 = keys[k - 1] if k > 0 else (2 * u1 - u2, p1 * np.array([-1, 1, 1]) * 1.0 if abs(p1[0]) < 1e-6 and len(p1) == 3 else p1)
    u3, p3 = keys[k + 2] if k + 2 < len(keys) else (2 * u2 - u1, p2)
    if k == 0:             # (through the middle of the back: level, the other side is its mirror)
        u0, p0 = 2 * u1 - u2, p2 * np.array([-1, 1, 1])
    t = (u - u1) / (u2 - u1)
    m1, m2 = (p2 - p0) / (u2 - u0) * (u2 - u1), (p3 - p1) / (u3 - u1) * (u2 - u1)
    return (2 * t ** 3 - 3 * t ** 2 + 1) * p1 + (t ** 3 - 2 * t ** 2 + t) * m1 + (-2 * t ** 3 + 3 * t ** 2) * p2 + (t ** 3 - t ** 2) * m2


def fit(P, T, neck, waist_y, h, w):
    """P, T: the UpperTorso's points and triangles (rest frame); neck: its joint; h, w: the class height and width"""
    tri = (P[T[:, 0]], P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])

    def out(p, d, reach=3.0):
        """how far along d from p the skin is (the ray comes in from outside), or None"""
        t = ray(tri, p + d * reach, -d)
        return None if t is None else reach - t
    # ---- the disc: a plane on the chest under it, touching
    dy = neck[1] - DISC_DOWN * h
    hits = []
    for i in range(-3, 4):
        for k in range(-3, 4):
            x, y = i / 3 * (DISC_R + 0.02), k / 3 * (DISC_R + 0.02)
            if x * x + y * y <= (DISC_R + 0.021) ** 2:
                g = out(np.array([x, dy + y, 0.0]), np.array([0, 0, -1.0]))
                if g is not None:
                    hits.append((y, g))
    ys, gs = np.array(hits).T
    slope = float(((ys - ys.mean()) * (gs - gs.mean())).sum() / ((ys - ys.mean()) ** 2).sum())
    slope = max(-0.45, min(0.45, slope))
    n = unit(np.array([0, -slope, -1.0]))                 # (out of the chest; a chest that comes forward higher up tilts it down)
    up = unit(np.array([0, 1.0, 0]) - n * n[1])
    lift = max(float(np.array([0, y, -g]) @ n) for y, g in hits) + CLEAR + DISC_T / 2
    disc = np.array([0, dy, lift / n[2]])                 # (its middle keeps its height; the plane slides forward)
    ring = disc + up * RING
    # ---- the guides
    side = [p for p in P if abs(p[1] - (neck[1] - 0.03 * h)) < 0.05 * h]
    nw = max([abs(p[0]) for p in side] + [0.2 * w])       # (the neck's half width just under the head)
    nw = min(nw, 0.46 * w)
    back_y, trap_x = neck[1] - 0.13 * h, 0.95 * nw
    z0 = float(np.mean([p[2] for p in side])) if len(side) else 0.0
    places = [(0.0, np.array([0.0, back_y, z0])),
              (0.36, np.array([trap_x, neck[1] - 0.30 * h, z0 + 0.02])),
              (0.60, np.array([trap_x * 0.92, neck[1] - 0.40 * h, z0])),
              (1.0, np.array([0.0, ring[1], 0.0]))]
    ways = [(0.0, np.array([0, 0.35, 1.0])), (0.36, np.array([0.18, 1.0, 0.0])), (0.60, np.array([0.05, 0.45, -1.0])),
            (1.0, np.array([0, 0.0, -1.0]))]
    us = np.linspace(0, 1, N + 1)
    G = np.array([spline(places, u) for u in us])
    D = np.array([unit(spline(ways, u)) for u in us])
    # ---- rays at each edge and the middle; strings pulled tight over them
    lo = np.full((N + 1, 3), -9.0)
    width = np.array([TIP + (WIDE - TIP) * min(1.0, np.hypot(*(G[i] - G[-1])[:2]) / TAPER) for i in range(N + 1)])
    tang = np.array([unit(G[min(i + 1, N)] - G[max(i - 1, 0)]) for i in range(N + 1)])
    tang[0] = np.array([1.0, 0, 0])
    across = np.array([unit(np.cross(D[i], tang[i])) for i in range(N + 1)])
    for i in range(N + 1):
        for k, e in enumerate((-0.5, 0.0, 0.5)):
            g = out(G[i] + across[i] * width[i] * e, D[i])
            if g is not None:
                lo[i, k] = g + CLEAR
    lo[:, 0], lo[:, 2] = np.maximum(lo[:, 0], lo[:, 1] - 0.05), np.maximum(lo[:, 2], lo[:, 1] - 0.05)
    end = float(np.dot(ring - G[-1], D[-1]))
    # round the neck and over the trapezius it LIES on the body: an envelope of what the rays found (the highest of the
    # sections beside it, then evened out, never under the skin)
    for k in range(3):                                    # (a ray past the edge of the body: its neighbours' place)
        good = lo[:, k] > -5
        lo[:, k] = np.interp(us, us[good], lo[good, k])
    E = np.array([lo[max(0, i - 1):i + 2].max(0) for i in range(N + 1)])
    for _ in range(8):
        F = np.vstack([E[1:2], E, E[-2:-1]])
        E = np.maximum((F[:-2] + 2 * F[1:-1] + F[2:]) / 4, lo)
    # down the chest to the ring it HANGS: pulled straight between the collar bone and the ring, over the pecs
    first = int(round(N * HANG))
    X = E.copy()
    P3 = lambda i, k: G[i] + across[i] * width[i] * (k - 1) / 2 + D[i] * X[i, k]
    X[-1] = end
    for _ in range(300):
        for i in range(first, N):
            for k in (0, 2):                              # (the middle of its neighbours, along its own way out)
                m = (P3(i - 1, k) + P3(i + 1, k)) / 2 - (G[i] + across[i] * width[i] * (k - 1) / 2)
                X[i, k] = max(lo[i, k], float(m @ D[i]))
    mid = (X[:, 0] + X[:, 2]) / 2
    X[:, 0] += np.maximum(0, lo[:, 1] - mid)
    X[:, 2] += np.maximum(0, lo[:, 1] - mid)
    # ---- the ribbon: four corners a section, both halves
    pts, rows = [], []
    for s in (1, -1):
        for i in (range(N + 1) if s == 1 else range(N - 1, 0, -1)):
            a = G[i] - across[i] * width[i] / 2 + D[i] * X[i, 0]
            b = G[i] + across[i] * width[i] / 2 + D[i] * X[i, 2]
            nn = np.cross(tang[i], b - a)
            nn = unit(nn if np.dot(nn, D[i]) > 0 else -nn)
            f = np.array([s, 1, 1])
            q = [a, b, b + nn * THICK, a + nn * THICK]
            rows.append(len(pts)); pts += [v * f for v in (q if s == 1 else q)]
    pts = np.array(pts)
    faces, m = [], len(rows)
    for j in range(m):
        A, B = rows[j], rows[(j + 1) % m]
        mirrored = j >= N                                 # (sections of the mirrored half run inner-outer the other way)
        for k in range(4):
            faces.append((A + k, B + k, B + (k + 1) % 4)); faces.append((A + k, B + (k + 1) % 4, A + (k + 1) % 4))
    return pts, np.array(faces), (disc, n, up), dict(nw=nw, trap=trap_x, slope=slope, lo=lo, X=X, D=D, G=G)


if __name__ == "__main__":
    import gamebody as gb
    out_dir, bodies = sys.argv[1], sys.argv[2].split()
    S = gb.load()
    for b in bodies:
        kg, st = map(int, b.split("_"))
        R, J = gb.body(S, st, kg)
        P, _n, T = R["UpperTorso"]
        s = gb.size(kg)
        pts, faces, (disc, n, up), info = fit(P, T, np.array(J["Neck"]), J["Waist"][1], s[1], s[0])
        float_ = (info["X"] - info["lo"])[:-3]
        print(b, "neck half %.2f trap %.2f slope %.2f disc y %.2f z %.2f; spans up to %.2f" % (info["nw"], info["trap"], info["slope"], disc[1], disc[2], float_[np.abs(float_) < 5].max()), len(pts), len(faces))
        np.savez("%s/%s.npz" % (out_dir, b), pts=pts, faces=faces, disc=disc, n=n, up=up)
