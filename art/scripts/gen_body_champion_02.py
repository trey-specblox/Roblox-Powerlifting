"""Champion build (World / Sheffield champion, user 2026-12-04: "ridiculously muscular ... Extremely muscular").
EXPERIMENTAL until the user approves the look. exec'd by build_generated_bodies_02.py (uses its joints_of, PART40, PI,
Wsoft, BNAMES, smooth, E40, N40, F40, L).

The generator alone cannot make this body (pushing its muscle setting past BigBuff only swells the chest and back
into blobs while the limbs barely grow, test 2026-12-04). So, as the user asked ("alter the shape and size of direct
pieces of an avatar, and then just add muscles"), BigBuff's point is fitted to our skeleton and then:
  1. PIECES: every limb piece grown round its own bone (upper arm, forearm, thigh, shin), more on chosen sides and
     along a profile (forearm widest near the elbow, thigh widest high, calf bulge at the back, inner thigh limited
     so the legs never cross);
  2. MUSCLES: soft areas pushed out along the surface (traps up to the ears, round shoulder caps, chest plates, lat
     flare, upper back, spinal erectors);
  3. the displacement smoothed over the mesh so no step shows where a piece or muscle ends.
CHAMP_K scales everything (0 = BigBuff, 1 = the Champion). The look is reference: the user's Power Lifters photos
(2026-12-04: huge blocky arms as wide as the head, traps sinking the head, wide lats, teardrop thighs).
"""
import os as _os
import numpy as _np

CHAMPION_POINT = (2.8, 0.2)
CHAMP_K = float(_os.environ.get("CHAMP_K", "1.0"))

# piece growth (fraction of the radius) -- (peak, where along the bone 0 top..1 bottom, spread)
CH_ARM = dict(base=0.50, front=0.18, back=0.20, inner=-0.22, out=0.10, peak_t=0.45, spread=0.45)
CH_FORE = dict(top=0.70, bottom=0.18, out=0.15, front=0.08, inner=-0.10)   # (bottom 0.32 -> 0.18, 2026-12-05: smooth taper into the bigger fist)
CH_THIGH = dict(base=0.30, out=0.04, front=0.20, inner=-0.26, peak_t=0.55, spread=0.90, tear=0.20)
CH_CALF = dict(base=0.26, back=0.14, inner=0.05, peak_t=0.38, spread=0.50)
LEG_GAP = 0.045          # the inner thighs stay at least this far from the middle line (x = 0)


def _bump(t, c, w):
    return _np.exp(-((t - c) / w) ** 2)


def _vnormals(X):
    a, b, c = X[F40[:, 0]], X[F40[:, 1]], X[F40[:, 2]]
    fn = _np.cross(b - a, c - a)
    vn = _np.zeros_like(X)
    for k in range(3):
        _np.add.at(vn, F40[:, k], fn)
    return vn / (_np.linalg.norm(vn, axis=1, keepdims=True) + 1e-12)


def _limb(X, a, b, sx, prof):
    """Radial growth round the bone a->b. prof(t, front, back, out, inn) -> growth fraction per point."""
    u = (b - a) / _np.linalg.norm(b - a)
    rel = X - a
    along = rel @ u
    t = along / _np.linalg.norm(b - a)
    rad = rel - _np.outer(along, u)
    r = _np.linalg.norm(rad, axis=1) + 1e-9
    d = rad / r[:, None]
    fwd = _np.array([0.0, -1.0, 0.0]); fwd -= (fwd @ u) * u; fwd /= _np.linalg.norm(fwd)
    side = _np.array([sx, 0.0, 0.0]); side -= (side @ u) * u; side /= _np.linalg.norm(side)
    cf, cs = d @ fwd, d @ side
    front, back = _np.clip(cf, 0, 1), _np.clip(-cf, 0, 1)
    out, inn = _np.clip(cs, 0, 1), _np.clip(-cs, 0, 1)
    g = prof(t, front, back, out, inn)
    return rad * g[:, None]


def champion_shape(X):
    J = joints_of(X)
    k = CHAMP_K
    D = _np.zeros_like(X)
    bi = {b: i for i, b in enumerate(BNAMES)}
    for s, sx in (("L", 1.0), ("R", -1.0)):
        # 1. pieces
        A = CH_ARM
        ua = _limb(X, J[s + "sh"], J[s + "el"], sx, lambda t, f, bk, o, i: (
            A["base"] * _bump(t, A["peak_t"], A["spread"]) + A["front"] * f * _bump(t, 0.55, 0.3)
            + A["back"] * bk * _bump(t, 0.35, 0.35) + A["out"] * o * _bump(t, 0.3, 0.3)
            + A["inner"] * i * _bump(t, 0.5, 0.5)) * _np.clip(t * 4, 0, 1))
        Fo = CH_FORE
        la = _limb(X, J[s + "el"], J[s + "wr"], sx, lambda t, f, bk, o, i: (
            (Fo["top"] + (Fo["bottom"] - Fo["top"]) * _np.clip(t, 0, 1) ** 0.8)
            * (1 + Fo["out"] / Fo["top"] * o + Fo["front"] / Fo["top"] * f + Fo["inner"] / Fo["top"] * i)
            * _np.clip((t + 0.15) * 5, 0, 1) * _np.clip((1.05 - t) * 6, 0, 1)))
        T = CH_THIGH
        ul = _limb(X, J[s + "hip"], J[s + "kn"], sx, lambda t, f, bk, o, i: (
            T["base"] * _bump(t, T["peak_t"], T["spread"]) + T["out"] * o * _bump(t, 0.35, 0.35)
            + T["front"] * f * _bump(t, 0.45, 0.4) + T["inner"] * i * _bump(t, 0.3, 0.5)
            + T["tear"] * i * f * 2 * _bump(t, 0.82, 0.13) + 0.24 * _bump(t, 1.0, 0.30))
            * _np.clip(t * 3.5, 0, 1))
        C = CH_CALF
        ll = _limb(X, J[s + "kn"], J[s + "an"], sx, lambda t, f, bk, o, i: (
            C["base"] * _bump(t, 0.30, 0.45) + C["back"] * bk * _bump(t, C["peak_t"], C["spread"])
            + C["inner"] * i * bk * _bump(t, 0.35, 0.3)) * _np.clip((1.0 - t) * 4, 0, 1))
        D += Wsoft[:, bi[s + "UA"], None] * ua + Wsoft[:, bi[s + "LA"], None] * la
        D += Wsoft[:, bi[s + "UL"], None] * ul + Wsoft[:, bi[s + "LL"], None] * ll
    # 2. muscles on the torso: push out along the surface
    N = _vnormals(X)
    x, y, z = X[:, 0], X[:, 1], X[:, 2]
    ax = _np.abs(x)
    tw = Wsoft[:, bi["torso"]]
    SH, W, NK = L["SH"], L["W"], L["N"]
    sh_x = abs(J["Lsh"][0])
    m = _np.zeros(len(X))
    # traps: high between neck and shoulder, peaked at the side of the neck, pushed up and a little back
    trap = _bump(ax, 0.66, 0.34) * _bump(z, SH + 0.10, 0.34) * _np.clip((y + 0.40) * 2.5, 0, 1)
    D[:, 2] += 0.70 * trap * tw
    D[:, 1] += 0.08 * trap * tw
    # shoulder caps: round, out from the shoulder joint
    for s, sx in (("L", 1.0), ("R", -1.0)):
        c = J[s + "sh"] + _np.array([sx * 0.10, -0.02, 0.10])
        dd = _np.linalg.norm(X - c, axis=1)
        cap = _np.clip(1 - (dd / 0.95) ** 2, 0, 1) ** 1.5 * (x * sx > 0)
        m += 0.20 * cap
    # chest plates
    m += 0.20 * _bump(ax, 0.48, 0.40) * _bump(z, SH - 0.62, 0.35) * _np.clip(-y * 3, 0, 1)
    # lats: the back's sides flare out, widest just below the armpit, nothing at the waist
    # (pushed sideways, never back: along the surface they hung off the back as two balloons, v01)
    lat = _bump(z, SH - 0.70, 0.45) * _np.clip((ax - 0.30) * 2.5, 0, 1)
    D[:, 0] += 0.12 * lat * _np.sign(x) * tw
    # hips and glutes grow with the thighs, so the thigh sweep does not stick out of a narrow hip
    hip = _bump(z, L["HJ"] + 0.05, 0.35) * _np.clip((ax - 0.25) * 2.5, 0, 1)
    m += 0.10 * hip + 0.08 * _bump(z, L["HJ"] + 0.15, 0.30) * _np.clip(y * 3, 0, 1)
    # upper back thickness and spinal erectors
    m += 0.07 * _bump(ax, 0.40, 0.40) * _bump(z, SH - 0.45, 0.40) * _np.clip(y * 3, 0, 1)
    m += 0.10 * _bump(ax, 0.24, 0.13) * _bump(z, W - 0.05, 0.40) * _np.clip(y * 4, 0, 1)
    D += (m * tw)[:, None] * N
    # 3. smooth the displacement so no piece or muscle edge shows
    D = smooth(D, E40, N40, 12, 0.5)
    Y = X + k * D
    # the legs never cross the middle line
    leg = _np.isin(PART40, [PI[p] for p in ("LeftUpperLeg", "LeftLowerLeg", "RightUpperLeg", "RightLowerLeg")])
    sgn = _np.sign(X[:, 0])
    tooclose = leg & (Y[:, 0] * sgn < LEG_GAP)
    Y[tooclose, 0] = sgn[tooclose] * LEG_GAP
    return Y
