"""The growing body (build_generated_body_01.py) made into the game's six build slots, fitted to OUR skeleton
(2026-12-03, user: "Yes, make it game-ready"). EXPERIMENTAL until the user approves the look and the animation QA.

Writes a file in the exact layout build_cartoon_body_05.py writes (so build_cartoon_rig_05.py, check_bodies_05.py and
the export tools run on it unchanged, through the BODY05_BUILDS hook gen_body_builds_02.py):
  art/blender/GeneratedBodies_02.blend   "Bodies05": Body05_<Build> + Body05_<Build>_<Side>Hand (our open hands),
                                         "Preview": Base05_Fit (hidden) + stand-in heads
  art/blender/GeneratedBodies_02_specs.json   arm_x / pivot_x / hand per build (read by the hook)

Builds = points on the growing body (muscle m: 0 Novice, 1 High, 2 Top, 3 TopPlus; fat f: 0..1):
  Skinny (0, 0) | SkinnyFat (0.2, 0.5) | Fat (0.6, 1.0) | Fit (0.7, 0) | Muscular (2.0, 0) | BigBuff (2.8, 0.35)
Fitting to the skeleton (studs, x = character's left, -y = front, z = up; TORSO_TALL: hips 2.0, knee 1.00, ankle
0.252, waist 2.54, shoulder 4.38, neck 4.70, elbow 3.287, wrist 2.148): each body part is moved by its own bone
(arms hang straight down at the build's arm_x, legs straight at x 0.5, the torso stretched in height between hips,
waist and shoulders, widths kept), blended with soft joint weights. arm_x grows only as far as needed for the arms
to clear the torso. The generator's hands and head are removed (our open hands and the player's own head are used),
the holes capped. Then ONE mirror-symmetric quad base (QuadriFlow on Fit) is carried onto every build through the
shared mesh, so all six have the same points in the same order, as the rig requires.
Run: blender -b --python art/scripts/build_generated_bodies_02.py
"""
import os, sys, json, math, time
import numpy as np
import bpy, bmesh
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree

ROOT = r"D:\Powerlifting Roblox"
SCRIPTS = os.path.join(ROOT, "art", "scripts")
FITS = r"D:\ClaudeScratch\genmesh\assembled\GeneratedBody_01_fits.npz"
OUT_BLEND = os.environ.get("GEN02_OUT") or os.path.join(ROOT, "art", "blender", "GeneratedBodies_02.blend")
OUT_SPECS = os.path.splitext(OUT_BLEND)[0] + "_specs.json"
BASE_QUADS = int(os.environ.get("GEN02_QUADS", "4400"))   # 4400: what the approved file was built with (7764 tris a body)
t0 = time.time()


def log(*a):
    print(f"[Gen02 {time.time() - t0:6.1f}s]", *a, flush=True)


# body_05's helpers (skeleton L, hands, mirror, unfold, materials) without running its build
B = {"__name__": "body05_lib", "BODY05_AS_LIBRARY": True}
exec(open(os.path.join(SCRIPTS, "build_cartoon_body_05.py")).read(), B)
L = B["L"]
# skeleton v2 and straight arms (gen_body_skeleton_02.py; 2026-12-04): L is changed in place, so body_05's helpers
# (place_hand, stand_in_head) use it too
exec(open(os.path.join(SCRIPTS, "gen_body_skeleton_02.py"), encoding="utf-8").read(), globals())
apply_skeleton(L)
OLD = {b: B["body_spec"](b) for b in B["ORDER"]}          # the live builds' arm_x / pivot_x / hand (for reference)

PARTS = ["UpperTorso", "LowerTorso", "Head",
         "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
         "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]
PI = {p: i for i, p in enumerate(PARTS)}
ORDER = ["Skinny", "SkinnyFat", "Fat", "Fit", "Muscular", "BigBuff", "Champion"]
POINT = {"Skinny": (0.0, 0.0), "SkinnyFat": (0.2, 0.5), "Fat": (0.6, 1.0), "Fit": (0.7, 0.0),
         "Muscular": (2.0, 0.0), "BigBuff": (2.8, 0.35), "Champion": (2.8, 0.2)}
# Champion (2026-12-04, EXPERIMENTAL): BigBuff's point reshaped piece by piece with muscles added on top, after the
# fit to the skeleton (gen_body_champion_02.py says how). New builds with no live body use BigBuff's live values.
SHAPED = {"Champion": 1.0}           # build -> CHAMP_K (gen_body_champion_02's piece growth)
BASE = "Fit"
SKINNY_ARMS = {}                      # build -> True: arms (and hands) from the skinny body (the fat line)
HAND_MAX = 1.9
# THE LADDER (GEN02_LADDER=1, 2026-12-05, user: "players start skinny with no muscle, end with huge muscles ... it
# needs a slider, with multiple pipelines, not just 6"). Two lines of many small steps, every one through the whole
# pipeline (straight arms, joints, rig):
#   muscle line M00..M10: Skinny (no muscle) -> Champion, lean;
#   fat line F01..F05: the skinny body getting fatter (torso and legs round all over), arms staying skinny (user:
#   "fat people should just have skinny arms and huge belly"); F05 = past the old Fat build (fat 1.5, 120 kg+).
# The game blends between neighbouring steps (and between the two lines) with a slider.
if os.environ.get("GEN02_LADDER") == "1":
    _LM = [0.0, 0.3, 0.6, 0.9, 1.2, 1.5, 1.8, 2.1, 2.4, 2.8, 2.8]
    ORDER = ["M%02d" % i for i in range(len(_LM))] + ["F%02d" % i for i in range(1, 6)]
    POINT = {"M%02d" % i: (m, 0.2 if i >= 9 else 0.0) for i, m in enumerate(_LM)}
    POINT.update({"F%02d" % i: (0.0, 0.3 * i) for i in range(1, 6)})
    SHAPED = {"M10": 1.0}
    SKINNY_ARMS = {"F%02d" % i: True for i in range(1, 6)}
    HAND_MAX = 2.4                     # big builds keep big fists (a 1.9 cap pinched the wrist under huge forearms)

# ------------------------------------------------------------------ the growing body (Roblox axes -> Blender axes)
D = np.load(FITS)
F40 = D["f"].astype(np.int64)
PART40 = D["part"].astype(np.int64)
N40 = len(PART40)
LADDER = ["Novice", "High", "Top", "TopPlus"]
lean = np.stack([D[k] for k in LADDER])
fat_lo = D["FatUntrained"] - D["Novice"]
fat_hi = D["FatStrong"] - D["Top"]


def rb2bl(p):
    return np.stack([-p[..., 0], p[..., 2], p[..., 1]], axis=-1)


def body_at(m, f):
    i = min(int(math.floor(m)), len(LADDER) - 2); u = m - i
    v = lean[i] * (1 - u) + lean[i + 1] * u
    t = min(m / 2.0, 1.0)
    return rb2bl(v + f * (fat_lo * (1 - t) + fat_hi * t))


def edges_of(f):
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e.sort(axis=1)
    return np.unique(e, axis=0)


E40 = edges_of(F40)


def smooth(vals, E, n, iters, lam=0.5):
    vals = vals.copy()
    deg = np.bincount(E.ravel(), minlength=n).astype(np.float64)
    deg[deg == 0] = 1
    for _ in range(iters):
        acc = np.zeros_like(vals)
        np.add.at(acc, E[:, 0], vals[E[:, 1]])
        np.add.at(acc, E[:, 1], vals[E[:, 0]])
        avg = acc / (deg[:, None] if vals.ndim == 2 else deg)
        vals = vals + lam * (avg - vals)
    return vals


# joints = centres of the cut loops between neighbouring parts (same vertices on every build: shared mesh)
PAIRS = {"neck": ("UpperTorso", "Head"), "waist": ("UpperTorso", "LowerTorso")}
for s, S in (("L", "Left"), ("R", "Right")):
    PAIRS.update({s + "sh": ("UpperTorso", S + "UpperArm"), s + "el": (S + "UpperArm", S + "LowerArm"),
                  s + "wr": (S + "LowerArm", S + "Hand"), s + "hip": ("LowerTorso", S + "UpperLeg"),
                  s + "kn": (S + "UpperLeg", S + "LowerLeg"), s + "an": (S + "LowerLeg", S + "Foot")})
la, lb = PART40[E40[:, 0]], PART40[E40[:, 1]]
LOOPV = {}
for k, (p, q) in PAIRS.items():
    m = ((la == PI[p]) & (lb == PI[q])) | ((la == PI[q]) & (lb == PI[p]))
    LOOPV[k] = np.unique(E40[m].ravel())


def joints_of(V):
    return {k: V[idx].mean(0) for k, idx in LOOPV.items()}


# ------------------------------------------------------------------ fitting one body to the skeleton
BONES = {"torso": ["UpperTorso", "LowerTorso", "Head"],
         "LUA": ["LeftUpperArm"], "LLA": ["LeftLowerArm", "LeftHand"], "RUA": ["RightUpperArm"],
         "RLA": ["RightLowerArm", "RightHand"], "LUL": ["LeftUpperLeg"], "LLL": ["LeftLowerLeg"],
         "LF": ["LeftFoot"], "RUL": ["RightUpperLeg"], "RLL": ["RightLowerLeg"], "RF": ["RightFoot"]}
BNAMES = list(BONES)
Wsoft = np.zeros((N40, len(BNAMES)))
for bi, b in enumerate(BNAMES):
    for p in BONES[b]:
        Wsoft[PART40 == PI[p], bi] = 1.0
Wsoft = smooth(Wsoft, E40, N40, 40, 0.5)
Wsoft /= Wsoft.sum(1, keepdims=True)


def rot_between(u, v):
    u = u / np.linalg.norm(u); v = v / np.linalg.norm(v)
    c = float(np.dot(u, v)); ax = np.cross(u, v); s = np.linalg.norm(ax)
    if s < 1e-9:
        return np.eye(3)
    ax /= s
    K = np.array([[0, -ax[2], ax[1]], [ax[2], 0, -ax[0]], [-ax[1], ax[0], 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


def seg_map(V, a, b, a2, b2, R_parent=None):
    """Move a limb part: joint a -> a2, direction a->b turned onto a2->b2, length scaled along the bone only.
    R_parent: the parent segment's turn. The child is first carried by it and then only straightened in its own
    bend plane (forward kinematics). Turning each segment on its own (no R_parent) twists the forearm against the
    upper arm and swings the elbow tip outward (user 2026-12-03: "the right elbows look like they are pointing out")."""
    d = b - a; ln = np.linalg.norm(d); u = d / ln
    d2 = b2 - a2; ln2 = np.linalg.norm(d2)
    if R_parent is None:
        R = rot_between(d, d2)
    else:
        R = rot_between(R_parent @ d, d2) @ R_parent
    rel = V - a
    along = rel @ u
    rel = rel + np.outer(along * (ln2 / ln - 1), u)
    return a2 + rel @ R.T, R


LIVE_FOOT_W = {"Skinny": 0.43, "SkinnyFat": 0.443, "Fat": 0.48, "Fit": 0.444, "Muscular": 0.456, "BigBuff": 0.496,
               "Champion": 0.52}


def fit_body(V, arm_x, pivot_x=None, foot_w=0.45):
    """Returns (fitted vertices, info). Torso first (height only), limbs from the torso-moved joints."""
    J = joints_of(V)
    hip = (J["Lhip"] + J["Rhip"]) / 2
    sh = (J["Lsh"] + J["Rsh"]) / 2
    cx, cy = J["waist"][0], J["waist"][1]
    zk = np.array([hip[2], J["waist"][2], sh[2]])
    zt = np.array([L["HJ"], L["W"], L["SH"]])
    s_lo = (zt[1] - zt[0]) / (zk[1] - zk[0]); s_hi = (zt[2] - zt[1]) / (zk[2] - zk[1])

    def torso_z(z):
        if GEN02_SKELETON == "v2":
            # (skeleton v2, 2026-12-05) one smooth curve: the two straight stretches met at the waist with a kink that
            # drew a line across the belly (the fat test showed it as an underwear edge). Cubic between the knots,
            # straight outside them, the same knots and end slopes.
            m = (s_lo + s_hi) / 2
            def herm(z, z0, z1, y0, y1, m0, m1):
                h = z1 - z0; t = (z - z0) / h
                return (2 * t**3 - 3 * t**2 + 1) * y0 + (t**3 - 2 * t**2 + t) * h * m0 \
                    + (-2 * t**3 + 3 * t**2) * y1 + (t**3 - t**2) * h * m1
            return np.where(z < zk[0], zt[0] + (z - zk[0]) * s_lo,
                   np.where(z < zk[1], herm(z, zk[0], zk[1], zt[0], zt[1], s_lo, m),
                   np.where(z < zk[2], herm(z, zk[1], zk[2], zt[1], zt[2], m, s_hi), zt[2] + (z - zk[2]) * s_hi)))
        return np.where(z < zk[0], zt[0] + (z - zk[0]) * s_lo,
               np.where(z < zk[1], zt[0] + (z - zk[0]) * s_lo,
               np.where(z < zk[2], zt[1] + (z - zk[1]) * s_hi, zt[2] + (z - zk[2]) * s_hi)))

    def torso(P):
        P = np.atleast_2d(P)
        return np.stack([P[:, 0] - cx, P[:, 1] - cy, torso_z(P[:, 2])], axis=1)

    out = {"torso": torso(V)}
    info = {}
    for s, sx in (("L", 1), ("R", -1)):
        sh2 = torso(J[s + "sh"])[0]
        el2 = np.array([sx * arm_x, 0.0, L["E"]])
        wx = arm_x if pivot_x is None else arm_line(arm_x, pivot_x, L, L["WR"] + 0.04)   # (straight arm)
        wr2 = np.array([sx * wx, 0.0, L["WR"] + 0.04])
        out[s + "UA"], R_ua = seg_map(V, J[s + "sh"], J[s + "el"], sh2, el2)
        out[s + "LA"], _ = seg_map(V, J[s + "el"], J[s + "wr"], el2, wr2, R_ua)
        hip2 = np.array([sx * 0.5, 0.0, L["HJ"]])
        kn2 = np.array([sx * 0.5, 0.0, L["K"]])
        an2 = np.array([sx * 0.5, 0.0, L["A"]])
        out[s + "UL"], R_ul = seg_map(V, J[s + "hip"], J[s + "kn"], hip2, kn2)
        out[s + "LL"], _ = seg_map(V, J[s + "kn"], J[s + "an"], kn2, an2, R_ul)
        # foot: no turn; height scaled so the sole lands on the floor (0.014 like the live feet), width and length
        # scaled to the live build's foot width (an even scale made the feet half as wide: thin pointed feet)
        fm = PART40 == PI[("Left" if s == "L" else "Right") + "Foot"]
        sole = V[fm, 2].min()
        k = (L["A"] - 0.014) / max(J[s + "an"][2] - sole, 1e-6)
        kh = foot_w / max(np.ptp(V[fm, 0]), 1e-6)
        out[s + "F"] = an2 + (V - J[s + "an"]) * np.array([kh, kh, k])
        info[s + "shoulder_loop_x"] = round(float(abs(sh2[0])), 3)
    key = {"torso": "torso", "LUA": "LUA", "LLA": "LLA", "RUA": "RUA", "RLA": "RLA", "LUL": "LUL",
           "LLL": "LLL", "LF": "LF", "RUL": "RUL", "RLL": "RLL", "RF": "RF"}
    X = np.zeros_like(V)
    for bi, b in enumerate(BNAMES):
        X += Wsoft[:, bi:bi + 1] * out[key[b]]
    info["torso_stretch"] = round(float(s_hi), 3)
    return X, info


# arm clearance: arm points (upper and lower arm) inside the torso
TORSO_F = F40[np.isin(PART40[F40[:, 0]], [PI["UpperTorso"], PI["LowerTorso"]])]
ARM_V = {s: np.where(np.isin(PART40, [PI[S + "UpperArm"], PI[S + "LowerArm"]]))[0] for s, S in (("L", "Left"), ("R", "Right"))}


def arm_penetration(X):
    # torso faces below the delts only (the generator's delt cap belongs to the torso part and hangs over the arm)
    tf = TORSO_F[X[TORSO_F, 2].max(1) < L["SH"] - 0.35]
    tree = BVHTree.FromPolygons([tuple(p) for p in X], [tuple(f) for f in tf])
    worst = 0.0
    shc = X[LOOPV["Lsh"]].mean(0)
    for s in ("L",):
        idx = ARM_V[s][::2]
        idx = idx[(X[idx, 2] < L["SH"] - 0.5) & (np.linalg.norm(X[idx] - shc, axis=1) > 0.75)]
        where = None
        for i in idx:
            loc, nrm, fi, dist = tree.find_nearest(Vector(X[i]))
            if loc is None:
                continue
            depth = float(np.dot(np.array(loc) - X[i], np.array(nrm)))   # > 0: the arm point is inside the torso
            if dist > 0.25 or np.linalg.norm(np.array(loc) - shc) < 0.45:
                continue        # far from the surface, or the armpit opening's own rim: the sign means nothing there
            if depth > worst:
                worst, where = depth, (np.round(X[i], 3).tolist(), np.round(np.array(loc), 3).tolist(),
                                       np.round(np.array(nrm), 2).tolist(), PARTS[PART40[i]])
    if os.environ.get("GEN02_DEBUG") and where:
        log("  worst arm point", where)
    return worst


# ------------------------------------------------------------------ the six builds
exec(open(os.path.join(SCRIPTS, "gen_body_champion_02.py"), encoding="utf-8").read(), globals())
for _b in ORDER:
    if _b not in OLD:                 # ladder steps: start from the nearest live build, the loop below widens the arms
        _pm, _pf = POINT[_b]
        OLD[_b] = OLD["Skinny"] if _pm < 1.0 else (OLD["Muscular"] if _pm < 2.4 else OLD["BigBuff"])
    if _b not in LIVE_FOOT_W:
        _pm, _pf = POINT[_b]
        LIVE_FOOT_W[_b] = round(0.43 + 0.09 * min(_pm / 2.8, 1.0) + 0.05 * min(_pf / 1.5, 1.0), 3)
_ARMS = (Wsoft[:, BNAMES.index("LUA")] + Wsoft[:, BNAMES.index("LLA")]
         + Wsoft[:, BNAMES.index("RUA")] + Wsoft[:, BNAMES.index("RLA")])[:, None]
fitted, specs = {}, {}
for b in ORDER:
    V = body_at(*POINT[b])
    if SKINNY_ARMS.get(b):
        V = V * (1 - _ARMS) + body_at(0.0, 0.0) * _ARMS
    arm_x = OLD[b]["arm_x"]
    gap = arm_gap(OLD[b]["arm_x"] - OLD[b]["pivot_x"], L)      # (straight arms: at most GEN02_ARM_TILT degrees out)
    for _ in range(60 if (b in SHAPED or SKINNY_ARMS.get(b) or b.startswith("M")) else 20):
        X, info = fit_body(V, arm_x, pivot_x=max(arm_x - gap, 0.6), foot_w=LIVE_FOOT_W[b])
        if b in SHAPED:
            globals()["CHAMP_K"] = SHAPED[b]
            X = champion_shape(X)
        pen = arm_penetration(X)
        if pen <= 0.02:
            break
        arm_x = round(arm_x + 0.03, 3)
    # the shoulder ball joint: the live builds sit it 0.22-0.61 inside the elbow line; keep each build's own gap
    pivot_x = round(max(arm_x - gap, 0.6), 3)
    _fa = X[PART40 == PI["LeftLowerArm"]]          # (width across the arm: a slanting straight arm's x range is not its width)
    la_w = np.ptp(_fa[:, 0] - np.array([arm_line(arm_x, pivot_x, L, z) for z in _fa[:, 2]]))
    hand = round(float(np.clip(2.5 * la_w, 1.0, HAND_MAX)), 3)
    fitted[b] = X
    specs[b] = dict(name=b, arm_x=round(float(arm_x), 3), pivot_x=pivot_x, hand=hand,
                    wrist_x=wrist_x(float(arm_x), pivot_x, L), arm_tilt=arm_tilt(float(arm_x), pivot_x, L))
    log(f"{b}: arm_x {arm_x} (live {OLD[b]['arm_x']}), pivot {pivot_x} (live {OLD[b]['pivot_x']}), hand {hand} "
        f"(live {OLD[b]['hand']}), arm in torso {pen:.3f}, {info}")

# ------------------------------------------------------------------ cut hands and head, cap the holes
CUT_Z = L["N"] + 0.10
keep = ~np.isin(PART40, [PI["LeftHand"], PI["RightHand"]])
keep &= ~((PART40 == PI["Head"]) & (fitted[BASE][:, 2] > CUT_Z))
old2new = -np.ones(N40, dtype=np.int64)
old2new[keep] = np.arange(keep.sum())
Fk = F40[keep[F40].all(1)]
Fk = old2new[Fk]
nk = int(keep.sum())
# drop pieces cut loose (keep the largest connected part)
par = np.arange(nk)
def find(a):
    while par[a] != a:
        par[a] = par[par[a]]; a = par[a]
    return a
for f in Fk:
    r = find(f[0])
    for i in f[1:]:
        ri = find(i)
        if ri != r:
            par[ri] = r
roots = np.array([find(i) for i in range(nk)])
main_root = np.bincount(roots).argmax()
alive = roots == main_root
Fk = Fk[alive[Fk].all(1)]
# boundary loops from directed half-edges (face winding a->b; the cap uses b->a)
from collections import defaultdict
half = defaultdict(int)
for f in Fk:
    for k in range(3):
        half[(f[k], f[(k + 1) % 3])] += 1
nxt = {}
for (a, b), c in half.items():
    if (b, a) not in half:
        nxt[b] = a          # walk the boundary opposite to the face winding
loops, seen = [], set()
for s in list(nxt):
    if s in seen:
        continue
    loop, cur = [], s
    while cur not in seen and cur in nxt:
        seen.add(cur); loop.append(cur); cur = nxt[cur]
    if len(loop) >= 3:
        loops.append(loop)
log("open loops after the cut:", [len(l) for l in loops])
caps = []
for li, loop in enumerate(loops):
    c = nk + li
    for k in range(len(loop)):
        caps.append([loop[k], loop[(k + 1) % len(loop)], c])
FC = np.vstack([Fk, np.array(caps, dtype=np.int64)])
kept_idx = np.where(keep)[0]


def capped(X):
    P = X[kept_idx]
    cents = [P[l].mean(0) for l in loops]
    return np.vstack([P] + [np.array(cents)])


CAP = {b: capped(fitted[b]) for b in ORDER}
# the quad base is made on a copy of Fit with its arms spread 0.6 further out: with the arms hanging, the voxel remesh
# can fuse a wrist to the hip and QuadriFlow then builds a web of skin between them on every build
SPREAD = capped(fit_body(body_at(*POINT[BASE]), specs[BASE]["arm_x"] + 0.6, foot_w=LIVE_FOOT_W[BASE])[0])
# outward check on the Fit capped mesh (signed volume must be positive)
def volume(P, F):
    a, b_, c = P[F[:, 0]], P[F[:, 1]], P[F[:, 2]]
    return float(np.einsum("ij,ij->i", a, np.cross(b_, c)).sum() / 6)
vol = volume(SPREAD, FC)
if vol < 0:
    FC = FC[:, [0, 2, 1]]
log("capped mesh", len(SPREAD), "points", len(FC), "tris, volume", round(abs(vol), 3))

# ------------------------------------------------------------------ one mirror-symmetric quad base on Fit
bpy.ops.wm.read_factory_settings(use_empty=True)
main = B["new_collection"]("Bodies05")
preview = B["new_collection"]("Preview")


def mesh_obj(name, P, F, coll):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(p) for p in P], [], [tuple(int(i) for i in f) for f in F])
    me.update()
    o = bpy.data.objects.new(name, me)
    coll.objects.link(o)
    return o


src = mesh_obj("Base05_Dense", SPREAD, FC, preview)
bpy.context.view_layer.objects.active = src
src.select_set(True)
src.data.remesh_voxel_size = 0.02
bpy.ops.object.voxel_remesh()
dec = src.modifiers.new("Fewer", "DECIMATE")
dec.ratio = min(1.0, 60000 / max(1, len(src.data.polygons)))
bpy.ops.object.modifier_apply(modifier=dec.name)
bm = bmesh.new(); bm.from_mesh(src.data)
if any(f.calc_area() < 1e-9 for f in bm.faces):
    bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
bm.to_mesh(src.data); bm.free()
src.data.use_mirror_x = True
ok = False
for seed, quads in [(7, BASE_QUADS), (3, BASE_QUADS), (11, BASE_QUADS - 60), (5, BASE_QUADS + 60), (13, BASE_QUADS - 120)]:
    trial = src.copy(); trial.data = src.data.copy(); preview.objects.link(trial)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = trial; trial.select_set(True)
    r = bpy.ops.object.quadriflow_remesh(target_faces=quads, use_mesh_symmetry=True, use_preserve_sharp=False,
                                         use_preserve_boundary=False, smooth_normals=False, seed=seed)
    bm = bmesh.new(); bm.from_mesh(trial.data)
    seam = {v for e in bm.edges if len(e.link_faces) == 1 for v in e.verts if abs(v.co.x) < 0.03}
    for v in bm.verts:
        if abs(v.co.x) < 1e-3:
            seam.add(v)
    for v in seam:
        v.co.x = 0.0
    bmesh.ops.remove_doubles(bm, verts=list(seam), dist=0.02)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    open_e = sum(1 for e in bm.edges if len(e.link_faces) != 2)
    euler = len(bm.verts) - len(bm.edges) + len(bm.faces)
    bm.to_mesh(trial.data); bm.free()
    log(f"QuadriFlow seed {seed} target {quads}: {r} open edges {open_e} euler {euler} faces {len(trial.data.polygons)}")
    if r == {"FINISHED"} and open_e == 0 and euler == 2:
        base = trial; ok = True
        break
    bpy.data.objects.remove(trial, do_unlink=True)
assert ok, "no closed one-piece QuadriFlow base"
bpy.data.objects.remove(src, do_unlink=True)
base.name = base.data.name = "Base05"
base_co = np.array([v.co for v in base.data.vertices], dtype=np.float64)
mirror, worst = B["mirror_map"](base_co.astype(np.float32))
log("base", len(base_co), "points; mirror twins worst distance %.5f" % worst)

# ------------------------------------------------------------------ carry the base onto every build
tree = BVHTree.FromPolygons([tuple(p) for p in SPREAD], [tuple(f) for f in FC])
tri_i, bary, off = [], [], []
Pf = SPREAD
for p in base_co:
    loc, nrm, fi, dist = tree.find_nearest(Vector(p))
    a, b_, c = Pf[FC[fi]]
    v0, v1, v2 = b_ - a, c - a, np.array(loc) - a
    d00, d01, d11 = v0 @ v0, v0 @ v1, v1 @ v1
    d20, d21 = v2 @ v0, v2 @ v1
    den = d00 * d11 - d01 * d01
    w1 = (d11 * d20 - d01 * d21) / den; w2 = (d00 * d21 - d01 * d20) / den
    tri_i.append(fi); bary.append((1 - w1 - w2, w1, w2)); off.append(float(np.dot(p - np.array(loc), np.array(nrm))))
tri_i, bary, off = np.array(tri_i), np.array(bary), np.array(off)
# body part of each base point (from the triangle it sits on; cap centres count as the part around them)
_corner = FC[tri_i, np.argmax(bary, axis=1)]
_cap_part = {}
for li, loop in enumerate(loops):
    _cap_part[nk + li] = PART40[kept_idx[loop[0]]]
BASE_PART = np.array([_cap_part[c] if c >= nk else PART40[kept_idx[c]] for c in _corner])


def carry(P):
    T = P[FC[tri_i]]                                   # (n, 3, 3)
    pos = np.einsum("nk,nkd->nd", bary, T)
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    return pos + off[:, None] * n


HANDS = B["load_hands"]()
open_hand = HANDS["make_hand"]("Open", preview)
report = {}
for i, b in enumerate(ORDER):
    X = B["symmetrize"](carry(CAP[b]), mirror)
    me = base.data.copy(); me.name = "Body05_" + b
    me.vertices.foreach_set("co", X.astype(np.float32).ravel()); me.update()
    obj = bpy.data.objects.new("Body05_" + b, me); main.objects.link(obj)
    smoothed = B["unfold"](obj)
    for p in me.polygons:
        p.use_smooth = True
    me.materials.clear(); me.materials.append(B["skin_material"]())
    hands = [B["place_hand"](open_hand.data, s, specs[b], "Body05_%s_%sHand" % (b, s), main) for s in ("Left", "Right")]
    # taper the forearm's last stretch into our hand's wrist, so no step shows where the hand starts
    X = np.array([v.co for v in me.vertices], dtype=np.float64)       # (after unfold)
    hv =np.array([hands[0].matrix_world @ v.co for v in hands[0].data.vertices])
    top = hv[:, 2].max()
    ring = hv[hv[:, 2] > top - 0.06]
    ax_x = specs[b].get("wrist_x", specs[b]["arm_x"])        # (the wrist: on the straight arm line, 2026-12-04)
    line = lambda z: arm_line(specs[b]["arm_x"], specs[b]["pivot_x"], L, z)
    r_hand = np.sqrt(((ring[:, 0] - ax_x) / 1.0) ** 2 + ring[:, 1] ** 2).mean()
    for sx in (1, -1):
        fore = PI["LeftLowerArm"] if sx > 0 else PI["RightLowerArm"]
        sel = (BASE_PART == fore) & (X[:, 2] < L["WR"] + 0.55)     # forearm points only (never the hip next to it)
        lowz = X[sel, 2].min()
        end = sel & (X[:, 2] < lowz + 0.06)
        r_arm = np.sqrt((np.abs(X[end, 0]) - line(lowz)) ** 2 + X[end, 1] ** 2).mean()
        k_end = min(1.0, 1.08 * r_hand / max(r_arm, 1e-6))
        t = np.clip((X[sel, 2] - lowz) / 0.5, 0, 1)
        t = t * t * (3 - 2 * t)
        k = k_end + (1 - k_end) * t
        cx = sx * np.array([line(zz) for zz in X[sel, 2]])            # the arm's centre line at each height
        X[sel, 0] = cx + (X[sel, 0] - cx) * k
        X[sel, 1] = X[sel, 1] * k
    me.vertices.foreach_set("co", X.astype(np.float32).ravel()); me.update()
    x = i * B["SPACING"]
    for o in [obj] + hands:
        o.location.x = x
    B["stand_in_head"]("Body05_%s_Head" % b, x, preview)
    bm = bmesh.new(); bm.from_mesh(me); bm.normal_update()
    folds = sum(1 for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle() > 2.0)
    bm.free()
    report[b] = dict(tris=B["triangles"](obj), hand_tris=sum(B["triangles"](h) for h in hands), unfolded=smoothed,
                     folds_left=folds, zmax=round(float(X[:, 2].max()), 3), zmin=round(float(X[:, 2].min()), 3),
                     width=round(float(np.ptp(X[:, 0])), 3))
    log(b, report[b])
bpy.data.objects.remove(open_hand, do_unlink=True)
base.name = "Base05_Fit"
base.hide_render = True; base.hide_viewport = True
with open(OUT_SPECS, "w") as fh:
    json.dump({"specs": specs, "points": POINT, "report": report, "skeleton": {k: L[k] for k in ("A", "K", "HJ", "W", "SH", "N", "E", "WR")}}, fh, indent=1)
# the shoulder joints for step 1 (gen_body_thicken_02.py): (pivot_x, 0, SH) per build
with open(os.path.splitext(OUT_BLEND)[0] + "_joints.json", "w") as fh:
    json.dump({b: {"Left": [specs[b]["pivot_x"], 0.0, L["SH"]], "Right": [-specs[b]["pivot_x"], 0.0, L["SH"]]} for b in ORDER}, fh, indent=1)
bpy.ops.wm.save_as_mainfile(filepath=OUT_BLEND)
log("saved", OUT_BLEND, "and", OUT_SPECS)
