"""Muscle groups that grow with the lifts (2026-12-05, EXPERIMENTAL look prototype, not approved, not in the game).

User 2026-12-05: "implement all of these muscle groups as a separate muscle that grows with the character stats ...
if a player has a lot of deadlift stats their back is going to be insanely formed"; squat -> all the legs, bench ->
chest area and core, the arms grow with the torso; fat is its own scale (huge belly, skinny arms when the lifts
are weak). Reference: the user's Power Lifters screenshots (2026-12-04/05: every muscle a separate rounded block with
a deep groove round it, traps up to the ears, chunky forearms, teardrop thighs) and anatomy charts.

exec'd into build_generated_bodies_02.py's namespace (joints_of, PART40, PI, Wsoft, BNAMES, smooth, E40, N40, F40, L)
after fit_body. muscle_shape(X, stats) -> new points; stats = dict(squat, deadlift, bench, fat) each 0..1
(1 = the strongest / fattest the game shows). The arms follow (bench + deadlift) / 2.

HOW: every muscle is a patch on the body (on a limb: a stretch of the bone and a sector round it; on the torso: an
oval on the front or back), grown out along the surface as a dome that is steepest at its edge. Neighbouring domes
leave a valley between them, so each muscle reads as its own block, like the photos. Overall size comes from
gen_body_champion_02's piece growth, scaled by the average of the lifts.
"""
import math as _mm
import numpy as _np

# ------------------------------------------------------------------ the muscle table
# limb muscles: (name, stat, part, t0, t1, angle_deg, half_width_deg, amplitude)
#   part: UA upper arm, LA forearm, UL thigh, LL shin; t along the bone 0 (top) .. 1 (bottom)
#   angle round the bone: 0 front, 90 outside, 180 back, -90 inside
LIMB = [
    # legs: squat
    ("vastus_lateralis", "squat", "UL", 0.10, 0.85, 75, 45, 0.17),
    ("rectus_femoris", "squat", "UL", 0.02, 0.78, 5, 28, 0.14),
    ("vastus_medialis", "squat", "UL", 0.55, 0.97, -40, 38, 0.18),     # the teardrop above the knee
    ("adductors", "squat", "UL", 0.02, 0.55, -100, 40, 0.09),
    ("biceps_femoris", "squat", "UL", 0.12, 0.88, 145, 30, 0.13),
    ("semitendinosus", "squat", "UL", 0.12, 0.88, -150, 30, 0.12),
    ("gastrocnemius_medial", "squat", "LL", 0.04, 0.52, -145, 38, 0.17),
    ("gastrocnemius_lateral", "squat", "LL", 0.04, 0.46, 145, 32, 0.14),
    ("soleus", "squat", "LL", 0.35, 0.80, 180, 60, 0.06),
    ("tibialis", "squat", "LL", 0.08, 0.70, 25, 24, 0.05),
    # shoulders / upper arm
    ("front_delt", "bench", "UA", -0.05, 0.36, -10, 40, 0.15),
    ("side_delt", "arms", "UA", -0.05, 0.38, 85, 42, 0.17),
    ("rear_delt", "deadlift", "UA", -0.05, 0.34, 170, 38, 0.13),
    ("biceps", "arms", "UA", 0.22, 0.86, 0, 42, 0.19),
    ("brachialis", "arms", "UA", 0.50, 0.92, 70, 26, 0.08),
    ("triceps_long", "bench", "UA", 0.18, 0.82, -165, 38, 0.17),
    ("triceps_lateral", "bench", "UA", 0.12, 0.62, 125, 30, 0.13),
    # forearm
    ("brachioradialis", "arms", "LA", -0.05, 0.55, 40, 30, 0.17),
    ("extensors", "arms", "LA", 0.00, 0.70, 115, 38, 0.14),
    ("flexors", "arms", "LA", 0.00, 0.65, -75, 48, 0.15),
]
# torso muscles: (name, stat, face, x0, x1, z0, z1, amplitude)
#   face: F front (y < 0) / B back (y > 0) / S side (both, near the side); x = distance from the middle (each side
#   mirrored), z = height relative to the skeleton: "SH" shoulder joint, "W" waist, "HJ" hips
TORSO = [
    # chest + core: bench
    ("pec_upper", "bench", "F", 0.10, 0.82, ("SH", -0.48), ("SH", 0.02), 0.13),
    ("pec_lower", "bench", "F", 0.08, 0.80, ("SH", -0.86), ("SH", -0.40), 0.19),
    ("abs_1", "bench", "F", 0.04, 0.30, ("SH", -1.20), ("SH", -0.92), 0.07),
    ("abs_2", "bench", "F", 0.04, 0.30, ("SH", -1.50), ("SH", -1.22), 0.07),
    ("abs_3", "bench", "F", 0.04, 0.29, ("W", -0.10), ("SH", -1.52), 0.06),
    ("serratus", "bench", "S", 0.50, 0.80, ("SH", -1.15), ("SH", -0.75), 0.06),
    ("obliques", "bench", "S", 0.40, 0.78, ("W", -0.35), ("SH", -1.15), 0.07),
    # back: deadlift
    ("traps_mid", "deadlift", "B", 0.04, 0.55, ("SH", -0.85), ("SH", 0.05), 0.10),
    ("infraspinatus", "deadlift", "B", 0.40, 0.82, ("SH", -0.62), ("SH", -0.12), 0.11),
    ("teres", "deadlift", "B", 0.55, 0.92, ("SH", -0.82), ("SH", -0.50), 0.10),
    ("lats", "deadlift", "B", 0.38, 1.02, ("W", 0.10), ("SH", -0.55), 0.17),
    ("erectors", "deadlift", "B", 0.06, 0.32, ("HJ", 0.20), ("SH", -0.75), 0.15),
    # glutes: squat
    ("glutes", "squat", "B", 0.06, 0.70, ("HJ", -0.45), ("HJ", 0.40), 0.16),
]
TRAP_UP = 0.62          # how far the upper traps rise at full deadlift (studs)
OVERALL_K = 0.65        # share of gen_body_champion_02's piece growth used at full lifts (the muscles add the rest)
SPREAD = 1.30           # patches drawn this much bigger than listed, so a zone's muscles meet and tile it
FILL_EDGE = 0.30        # how quickly a muscle reaches full height inside its own edge (membership units)
GROOVE = 0.14           # groove width where two muscles meet (membership units): small = sharp, narrow grooves


def _smooth01(x):
    x = _np.clip(x, 0.0, 1.0)
    return x * x * (3 - 2 * x)


def _dome(m):
    """membership 0..1 -> height 0..1: steep at the edge, rounded on top (the block-muscle look)."""
    m = _np.clip(m, 0.0, 1.0)
    return _np.sqrt(1.0 - (1.0 - m) ** 2)


def _limb_frame(X, a, b, sx):
    u = (b - a) / _np.linalg.norm(b - a)
    rel = X - a
    along = rel @ u
    t = along / _np.linalg.norm(b - a)
    rad = rel - _np.outer(along, u)
    fwd = _np.array([0.0, -1.0, 0.0]); fwd -= (fwd @ u) * u; fwd /= _np.linalg.norm(fwd)
    side = _np.array([sx, 0.0, 0.0]); side -= (side @ u) * u; side /= _np.linalg.norm(side)
    ang = _np.degrees(_np.arctan2(rad @ side, rad @ fwd))       # 0 front, +90 outside, 180 back
    r = _np.linalg.norm(rad, axis=1) + 1e-9
    return t, ang, rad / r[:, None]


def muscle_shape(X, stats, overall=None):
    S = dict(squat=stats.get("squat", 0.0), deadlift=stats.get("deadlift", 0.0), bench=stats.get("bench", 0.0))
    S["arms"] = 0.5 * (S["bench"] + S["deadlift"])
    fat = stats.get("fat", 0.0)
    if overall is None:
        overall = (S["squat"] + S["deadlift"] + S["bench"]) / 3.0
    # overall size first: the pieces grown round their bones (gen_body_champion_02), scaled by the average lift
    if overall > 0:
        g = globals()
        k0 = g.get("CHAMP_K", 1.0)
        g["CHAMP_K"] = overall * OVERALL_K
        X = champion_shape(X)
        g["CHAMP_K"] = k0
    J = joints_of(X)
    bi = {b: i for i, b in enumerate(BNAMES)}
    N = smooth(_vnormals(X), E40, N40, 6, 0.5)          # (lightly smoothed: fewer folded cracks in deep corners)
    N /= _np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    D = _np.zeros(len(X))                    # muscle height along the normal
    # TILED (test 2, 2026-12-05): each zone's muscles share its surface like the photos' blocks: every point belongs to
    # the muscle it is most inside; the height is that muscle's, flat-topped, and falls to nothing only in a narrow
    # groove where two muscles meet (test 1 grew each muscle on its own: separate balloons on bare skin).
    def tile(ms, heights_amp, on):
        M = _np.stack(ms)                      # (muscles, points) membership, unclipped
        order = _np.argsort(-M, axis=0)
        i1 = order[0]
        idx = _np.arange(M.shape[1])
        m1 = M[i1, idx]
        m2 = M[order[1], idx] if M.shape[0] > 1 else _np.full_like(m1, -9)
        fill = _smooth01(m1 / FILL_EDGE)       # rises from the muscle's own edge
        groove = _smooth01((m1 - _np.maximum(m2, 0)) / GROOVE)   # 0 where two muscles meet
        return _np.asarray(heights_amp)[i1] * fill * groove * on
    for s, sx in (("L", 1.0), ("R", -1.0)):
        frames = {"UA": (J[s + "sh"], J[s + "el"]), "LA": (J[s + "el"], J[s + "wr"]),
                  "UL": (J[s + "hip"], J[s + "kn"]), "LL": (J[s + "kn"], J[s + "an"])}
        for part in frames:
            rows = [r for r in LIMB if r[2] == part]
            t, ang, _ = _limb_frame(X, frames[part][0], frames[part][1], sx)
            ms, hs = [], []
            for name, stat, _p, t0, t1, ang0, angw, amp in rows:
                tc, tw = (t0 + t1) / 2, (t1 - t0) / 2 * SPREAD
                da = (ang - ang0 + 180) % 360 - 180
                ms.append(1.0 - ((t - tc) / tw) ** 2 - (da / (angw * SPREAD)) ** 2)
                hs.append(S[stat] * amp)
            D += tile(ms, hs, Wsoft[:, bi[s + part]])
    x, y, z = X[:, 0], X[:, 1], X[:, 2]
    ax = _np.abs(x)
    tw_ = Wsoft[:, bi["torso"]]
    ref = {"SH": L["SH"], "W": L["W"], "HJ": L["HJ"]}
    ms, hs = [], []
    for name, stat, face, x0, x1, za, zb, amp in TORSO:
        z0, z1 = ref[za[0]] + za[1], ref[zb[0]] + zb[1]
        xc, xw, zc, zw = (x0 + x1) / 2, (x1 - x0) / 2 * SPREAD, (z0 + z1) / 2, (z1 - z0) / 2 * SPREAD
        m = 1.0 - ((ax - xc) / xw) ** 2 - ((z - zc) / zw) ** 2
        if face == "F":
            m = _np.where(y < 0.02, m, -9.0) - _np.clip(y * 8, 0, 1)
        elif face == "B":
            m = _np.where(y > -0.02, m, -9.0) - _np.clip(-y * 8, 0, 1)
        ms.append(m)
        hs.append(S[stat] * amp)
    D += tile(ms, hs, tw_)
    D = smooth(D, E40, N40, 6, 0.5)
    Y = X + D[:, None] * N
    # upper traps: up toward the ears and a little back (deadlift)
    trap = _np.exp(-((ax - 0.62) / 0.32) ** 2) * _np.exp(-((z - (L["SH"] + 0.08)) / 0.30) ** 2) * _smooth01((y + 0.45) * 2.5)
    Y[:, 2] += S["deadlift"] * TRAP_UP * trap * tw_
    Y[:, 1] += S["deadlift"] * 0.08 * trap * tw_
    # lat flare: the back's sides pushed out (deadlift)
    lat = _np.exp(-((z - (L["SH"] - 0.75)) / 0.45) ** 2) * _smooth01((ax - 0.35) * 2.5)
    Y[:, 0] += S["deadlift"] * 0.14 * lat * _np.sign(x) * tw_
    if fat > 0:
        Y = fat_shape(Y, fat)
    return Y


def fat_shape(X, fat):
    """Fat as its own scale (user 2026-12-05): a big round belly that hangs a little, love handles, a soft chest and
    back, a thick neck and heavy thighs; the arms only get a little thicker. fat 1 = the heaviest the game shows
    (120 kg+ of mostly fat)."""
    # pushed along heavily smoothed normals: along the raw ones the small ridges of the lean body (abs, ribs) sent the
    # fat in mixed directions and the belly folded into a hard shelf (test 7)
    N = smooth(_vnormals(X), E40, N40, 40, 0.5)
    N /= _np.linalg.norm(N, axis=1, keepdims=True) + 1e-12
    x, y, z = X[:, 0], X[:, 1], X[:, 2]
    ax = _np.abs(x)
    bi = {b: i for i, b in enumerate(BNAMES)}
    tw_ = smooth(Wsoft[:, bi["torso"]], E40, N40, 40, 0.5)     # (soft: no hard edge at the hip crease)
    legs = sum(Wsoft[:, bi[k]] for k in ("LUL", "RUL"))
    arms = sum(Wsoft[:, bi[k]] for k in ("LUA", "RUA", "LLA", "RLA"))
    d = _np.zeros(len(X))
    belly_z = L["W"] + 0.20
    # (fades out above the hip crease: lower, it hung over the groin in a hard fold, test 3)
    d += 0.90 * _np.exp(-((ax) / 0.80) ** 2) * _np.exp(-((z - belly_z) / 0.52) ** 2) * _smooth01(-y * 3 + 0.3)   # belly
    # lower belly down to the groin (without it the flat groin read as underwear under the belly, test 4)
    d += 0.12 * _np.exp(-((ax) / 0.55) ** 2) * _np.exp(-((z - (L["HJ"] + 0.12)) / 0.30) ** 2) * _smooth01(-y * 3 + 0.3)
    d += 0.30 * _np.exp(-((ax - 0.75) / 0.30) ** 2) * _np.exp(-((z - (L["W"] - 0.15)) / 0.40) ** 2)            # love handles
    d += 0.22 * _np.exp(-((ax - 0.45) / 0.35) ** 2) * _np.exp(-((z - (L["SH"] - 0.65)) / 0.35) ** 2) * _smooth01(-y * 4)  # chest
    d += 0.22 * _np.exp(-((z - (L["SH"] - 0.6)) / 0.6) ** 2) * _smooth01(y * 4)                                 # back
    d += 0.25 * _np.exp(-((ax) / 0.45) ** 2) * _np.exp(-((z - (L["N"] - 0.05)) / 0.25) ** 2)                     # neck
    # hips and seat all round (bridges the belly/back fat to the thigh fat: without it a crease ran round the hips, test 6)
    d += 0.34 * _np.exp(-((z - (L["HJ"] + 0.02)) / 0.38) ** 2) * _np.exp(-((ax) / 1.0) ** 2) * (1 - 0.8 * _smooth01(-y * 3))   # (not the groin)
    d *= tw_
    d += 0.26 * smooth(legs, E40, N40, 30, 0.5) * _np.exp(-((z - (L["HJ"] - 0.30)) / 0.55) ** 2)                                           # thighs
    d += 0.05 * arms                                                                                              # arms: barely
    D = smooth(d[:, None] * N, E40, N40, 20, 0.5)
    Y = X + fat * D
    # the belly hangs: lower belly points move down a little
    hang = _np.exp(-((ax) / 0.7) ** 2) * _np.exp(-((z - (L["W"] - 0.35)) / 0.35) ** 2) * _smooth01(-y * 3) * tw_
    Y[:, 2] -= fat * 0.06 * smooth(hang, E40, N40, 10, 0.5)
    return Y
