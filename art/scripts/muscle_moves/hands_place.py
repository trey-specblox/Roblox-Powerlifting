"""hands_place.py <solved muscle .rbxmx> <approved cartoon .rbxmx> <body kg_st> [out] : puts the hands of a solved move ACROSS the body
where the approved move really had them.

WHY (2026-12-10, side by side with the approved moves): the moves' hand targets were written for an animation skeleton
with its shoulders at 1.0 and its arms hanging at 1.5; on the real cartoon body (0.8 and 1.02) the hands came out about
half a stud nearer the middle, and that is the look the user approved: palms meeting in a clap, fists together in the
crab, hands on the belly. The muscle body is solved on its OWN shoulders, so its hands stopped at the written spot, half
a stud short on each side. This plays the approved file on the real cartoon body, and wherever a hand is in front of,
above or on the body near its middle, brings the muscle hand to the same place across (x), keeping its height and how
far in front of the body it is, then out of the body's own surface where the middle of the chest or belly is deeper.
The arm is bent to it keeping its elbow's side; the hand keeps the direction it had. A foot that steps is lifted through
its step (lift_steps); the body is not touched.
Run after muscle_hand_direction.py."""
import os, re, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, ".."))
import fk
import muscle_hand_direction as mh

# the real cartoon body (art/exports/CartoonExport05.json, Skinny)
REF = {"Root": (0, 2.0, 0), "Waist": (0, 2.54, 0), "Neck": (0, 4.70, 0)}
for _s, _x in (("Left", -1), ("Right", 1)):
    REF.update({_s + "Shoulder": (0.80 * _x, 4.38, 0), _s + "Elbow": (1.02 * _x, 3.287, 0), _s + "Wrist": (1.02 * _x, 2.148, 0),
                _s + "Hip": (0.5 * _x, 2.0, 0), _s + "Knee": (0.5 * _x, 1.0, 0), _s + "Ankle": (0.5 * _x, 0.252, 0)})
REF = {k: np.array(v, float) for k, v in REF.items()}
# a hand this far across (approved, studs) is fully / not at all placed
FULL, NONE = 0.70, 1.15
CLEAR = 0.13            # palm's middle off the skin, at least
PALMS = 0.17            # two palms pressed together: their middles this far apart (59 kg; the open hand's thickness)
# ways round the head, the least first: (forward, down, elbow out)
WAYS = sorted(((f, dn, e) for f in np.arange(0, 1.25, 0.12) for dn in np.arange(0, 1.95, 0.12) for e in (0.0, 0.5, 1.0)),
              key=lambda w: w[0] + 1.3 * w[1] + 0.25 * w[2])
DEEP = 0.08             # an arm deeper in the body than this is eased out of it
# ways out of the body, the least first: (forward, out, up, elbow out)
OUT = sorted(((f, o, u, e) for f in (0, 0.12, 0.25, 0.4, 0.55) for o in (0, 0.12, 0.25, 0.4, 0.55) for u in (0, 0.2, 0.4) for e in (0.0, 0.5, 1.0)),
             key=lambda w: w[0] + w[1] + 1.2 * w[2] + 0.15 * w[3])[1:]
# how far a hand that must meet the other reaches on round the chest, the least first: (forward, up)
REACH = sorted(((f, u) for f in np.arange(0, 1.0, 0.1) for u in (0.0, 0.15, 0.3)), key=lambda w: w[0] + 1.4 * w[1])
# moves whose hands come near each other without touching (the crab: fists a hand apart in front of the hips) count as meeting
NEARLY = {"Emote_MostMuscular": (1.6, 1.0)}
EASE = 0.12             # seconds the corrections are smoothed over


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def turn(a, b):
    """the smallest turn taking direction a to direction b"""
    v, c = np.cross(a, b), float(a @ b)
    k = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c) if c > -0.9999 else np.eye(3)


def smooth(v, times):
    """even out a correction over EASE seconds (ends kept)"""
    if len(times) < 5:
        return v
    d = np.abs(times[:, None] - times[None, :])
    w = np.exp(-(d / (EASE * 0.6)) ** 2)
    return (w @ v) / w.sum(1).reshape(-1, *([1] * (v.ndim - 1)))


def bend(S, E, T, upper, lower, ut, sx, flare=0.0):
    """the elbow and wrist of an arm from S reaching for T, the elbow kept on the side it was (E). Out of reach: the hand
    keeps its place across the body (so two hands still meet) and gives up height and distance. `flare` 0..1 turns the
    elbow straight out to the side"""
    most = (upper + lower) * 0.995
    local = ut.T @ (T - S)
    if np.linalg.norm(local) > most:
        room = most * most - local[0] ** 2
        yz = np.linalg.norm(local[1:])
        local = np.array([local[0], *(local[1:] * np.sqrt(room) / yz)]) if room > 0.04 and yz > 1e-6 else unit(local) * most
        T = S + ut @ local
    v = T - S
    L = max(np.linalg.norm(v), abs(upper - lower) + 0.05)
    v = unit(v)
    T = S + v * L
    ca = np.clip((upper * upper + L * L - lower * lower) / (2 * upper * L), -1, 1)
    side = ut @ np.array([sx, -0.5, 0.3])
    pole = E - S
    pole = pole - v * (pole @ v)
    if np.linalg.norm(pole) < 1e-3:
        pole = side - v * (side @ v)
    if flare > 0:
        out = ut @ np.array([sx, 0.0, 0.0])
        out = out - v * (out @ v)
        pole = unit(pole) * (1 - flare) + unit(out) * flare
    return S + (v * ca + unit(pole) * np.sqrt(max(0, 1 - ca * ca))) * upper, T


KH = 1.0      # this body's head size against the 59 kg's 1.2 (fk.head; set by main)


def in_head(S, E, T, palm, neck, head, r):
    """how far the arm is into the head (the game's, 1.2 x KH across), at its worst place along it; 0 = clear. A hand lower
    than the top of the head is in front of the face, never in it or under the chin"""
    q = (palm - neck) @ head
    worst = max(0.0, q[2] + 0.74 * KH) if q[1] < 1.2 * KH and abs(q[0]) < 0.6 * KH else 0.0
    for a, b, rad, first in ((S, E, r[0], 0.35), (E, T, r[1], 0.0)):
        for u in np.linspace(first, 1, 7):
            q = (a + (b - a) * u - neck) @ head
            out = np.abs(q - np.array([0, 0.6 * KH, 0])) - 0.6 * KH
            worst = max(worst, rad * 0.75 - (np.linalg.norm(np.maximum(out, 0)) + min(out.max(), 0)))
    return worst


def arm_radii(body):
    """(upper arm, forearm) thickness about its own line, 80th percentile"""
    import gamebody as gb, share
    kg, st = (int(v) for v in body.split("_"))
    share._SET = share._SET or gb.load()
    R, J = gb.body(share._SET, st, kg)
    out = {}
    for s in ("Left", "Right"):
        got = []
        for part, a, b in ((s + "UpperArm", s + "Shoulder", s + "Elbow"), (s + "LowerArm", s + "Elbow", s + "Wrist")):
            P, v = R[part][0] - J[a], unit(J[b] - J[a])
            got.append(float(np.percentile(np.linalg.norm(P - np.outer(P @ v, v), axis=1), 80)))
        out[s] = got
    return out


def chest(at, rot):
    """(middle of the shoulders, turn) per frame"""
    return (at["LeftShoulder"] + at["RightShoulder"]) / 2, rot["UpperTorso"]


def mend(R, times, limit=1150.0):
    """a hand that flips over between two frames (its wrist folded all the way, where either way round is as near) is
    turned over a few frames instead"""
    for _ in range(6):
        tr = np.einsum("nij,nij->n", R[:-1], R[1:])
        v = np.degrees(np.arccos(np.clip((tr - 1) / 2, -1, 1))) / np.maximum(np.diff(times), 1e-3)
        i = int(v.argmax())
        if v[i] <= limit:
            return
        for k in range(2, 12):
            a, b = max(0, i - k), min(len(R) - 1, i + 1 + k)
            ang = np.degrees(np.arccos(np.clip((np.trace(R[a].T @ R[b]) - 1) / 2, -1, 1)))
            if ang / max(times[b] - times[a], 1e-3) * 1.6 <= limit or k == 11:
                A, B = R[a].copy(), R[b].copy()
                for j in range(a + 1, b):
                    u = (times[j] - times[a]) / (times[b] - times[a])
                    R[j] = mh.slerp(A, B, u * u * (3 - 2 * u))
                break


def body_points(body):
    """{part: (points, outward directions)} of what an arm can sink into, from each part's own joint"""
    import gamebody as gb, share
    kg, st = (int(v) for v in body.split("_"))
    share._SET = share._SET or gb.load()
    R, J = gb.body(share._SET, st, kg)
    joint = {p: j for p, _q, j in fk.CHAIN}
    out = {}
    for p in ("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg"):
        P, N, _t = R[p]
        k = slice(None, None, max(1, len(P) // 500))
        out[p] = (P[k] - J[joint[p]], N[k])
    # (2026-12-12: the in-game chest (pass 3 + real pec slabs, MuscleBody.shapeChest) is not in the stored data the body
    #  is built from. CHEST_DELTA = a delta_maps.txt exported from Studio: the chest's front-facing points go back by how
    #  far the front moved there in the game, so a hand lands on the chest the player sees.)
    df = os.environ.get("CHEST_DELTA")
    if df and os.path.exists(df):
        res, d, cur = 0.04, {}, None
        for line in open(df):
            t = line.split()
            if t and t[0] == "body":
                cur = t[1]; res = float(t[7])
            elif t and cur == body:
                d[(int(t[0]), int(t[1]))] = float(t[2])
        if d:
            P, N = out["UpperTorso"]
            P = P.copy()
            for n in range(len(P)):
                if N[n][2] < -0.2:
                    P[n, 2] += d.get((int(round(P[n, 0] / res)), int(round(P[n, 1] / res))), 0.0)
            out["UpperTorso"] = (P, N)
    return out


def depth(S, E, T, palm, at, rot, i, skin, joint, rad):
    """how deep the forearm and palm are in the body in frame i (0 = clear)"""
    q = np.stack([E + (T - E) * u for u in (0.35, 0.55, 0.75, 0.95)] + [palm])
    thick = np.array([rad * 0.8] * 4 + [0.06])
    worst = 0.0
    for p, (P, N) in skin.items():
        W, D = at[joint[p]][i] + P @ rot[p][i].T, N @ rot[p][i].T
        gap = np.linalg.norm(W[None] - q[:, None], axis=2)
        k = gap.argmin(1)
        signed = ((q - W[k]) * D[k]).sum(1)                       # (less than 0 = under the skin)
        near = gap[np.arange(len(q)), k] < 0.6
        worst = max(worst, float(np.where(near, np.clip(thick - signed, 0, 0.6), 0).max()))
    return worst


STEP = 0.14             # how high a stepping foot lifts (59 kg; by the body's height)


def lift_steps(at, rot, J, times, h):
    """{part: turns} of the legs with a foot LIFTED through its steps: longer legs made a few steps a foot dragged along
    the floor (0.5 in 0.2 s, never leaving it). The knee keeps its side, the foot keeps its own turn"""
    out = {}
    for side in ("Left", "Right"):
        a = at[side + "Ankle"]
        v = np.r_[np.linalg.norm(np.diff(a[:, [0, 2]], axis=0), axis=1), 0] / np.maximum(np.r_[np.diff(times), 1], 1e-3)
        low = a[:, 1] < J[side + "Ankle"][1] + 0.05
        going = (v > 0.6) & low
        up = np.zeros(len(times))
        i = 0
        while i < len(times):
            if not going[i]:
                i += 1
                continue
            j = i
            while j + 1 < len(times) and going[j + 1]:
                j += 1
            far = np.linalg.norm(a[min(j + 1, len(a) - 1), [0, 2]] - a[i, [0, 2]])
            if v[i:j + 1].max() > 1.8 and far > 0.12:              # (a real step, not a foot turning on the spot)
                n = np.arange(i, min(j + 2, len(times)))
                u = (times[n] - times[n[0]]) / max(times[n[-1]] - times[n[0]], 1e-3)
                up[n] = np.maximum(up[n], STEP * h * np.sin(np.pi * u))
            i = j + 1
        if not up.any():
            continue
        lt, hip, kn = rot["LowerTorso"], at[side + "Hip"], at[side + "Knee"]
        U, L = np.linalg.norm(J[side + "Knee"] - J[side + "Hip"]), np.linalg.norm(J[side + "Ankle"] - J[side + "Knee"])
        ru, rl, rf = rot[side + "UpperLeg"].copy(), rot[side + "LowerLeg"].copy(), rot[side + "Foot"]
        for i in np.where(up > 1e-4)[0]:
            T = a[i] + np.array([0, up[i], 0])
            d = T - hip[i]
            D = min(np.linalg.norm(d), (U + L) * 0.999)
            d = unit(d)
            pole = kn[i] - hip[i]
            pole = pole - d * (pole @ d)
            fwd = lt[i] @ np.array([0, 0, -1.0])
            pole = unit(pole) if np.linalg.norm(pole) > 1e-2 else unit(fwd - d * (fwd @ d))
            c = np.clip((U * U + D * D - L * L) / (2 * U * D), -1, 1)
            k2 = hip[i] + (d * c + pole * np.sqrt(1 - c * c)) * U
            t1 = turn(unit(kn[i] - hip[i]), unit(k2 - hip[i]))
            ru[i] = t1 @ ru[i]
            rl[i] = turn(unit(t1 @ (a[i] - kn[i])), unit(hip[i] + d * D - k2)) @ t1 @ rl[i]
        out[side + "UpperLeg"] = np.einsum("nji,njk->nik", lt, ru)
        out[side + "LowerLeg"] = np.einsum("nji,njk->nik", ru, rl)
        out[side + "Foot"] = np.einsum("nji,njk->nik", rl, rf)
    return out


def play_ref(clip):
    was = fk.joints
    fk.joints = lambda kg, lifts: REF
    try:
        return fk.play(clip, 59, 0)
    finally:
        fk.joints = was


def main(path, approved, body, out=None):
    kg, st = (int(v) for v in body.split("_"))
    global KH
    KH = fk.head(kg)
    text = open(path, encoding="utf-8").read()
    own = fk.read(path)
    name = os.path.basename(approved)[:-6]
    times = own[0]
    at, rot = fk.play(own, kg, st)
    ref_clip = fk.read(approved)
    rat, rrot = play_ref(ref_clip)
    J = fk.joints(kg, st)
    mid, ut = chest(at, rot)
    rmid, rut = chest(rat, rrot)
    W, H, _ = fk.size(kg)
    from share import points
    skin = {p: P for p, P in points(body).items() if p in ("UpperTorso", "LowerTorso")}
    joint = {p: j for p, _q, j in fk.CHAIN}
    radii = arm_radii(body)
    solid = body_points(body)
    new, most = {}, 0.0
    shift = {}
    for side, sx in (("Left", -1), ("Right", 1)):
        loc = np.einsum("nji,nj->ni", ut, at[side + "Palm"] - mid)
        rloc = np.einsum("nji,nj->ni", rut, rat[side + "Palm"] - rmid)
        a = np.stack([np.interp(times, ref_clip[0], rloc[:, i]) for i in range(3)], 1)
        ax = a[:, 0] * sx                                   # (how far out on its own side; less than 0 = across the middle)
        # its place across: the approved one, wider bodies wider only as the hand leaves the middle
        want = ax * (1 + (W - 1) * np.clip(np.abs(ax) / 0.9, 0, 1))
        # only a hand that is doing something: up, or in front of the body (not one hanging at the side)
        active = np.maximum(ss(0.45, 0.8, -a[:, 2]), ss(-1.35, -0.9, a[:, 1]))
        w = ss(NONE, FULL, np.abs(ax)) * active
        # (a hand going to or coming off the floor, the body bent over it, goes beside the knees, not between them)
        w = w * (1 - ss(1.35, 0.95, at[side + "Palm"][:, 1] / H) * ss(0.88, 0.74, ut[:, 1, 1]))
        for t0, t1, t2, t3, _p, _f, _o, *only in mh.CORRECTED.get(name, ()):   # (hands on the head have their own spots)
            if not only or only[0] == side + "Hand":
                w = w * (1 - ss(t0, t1, times) * ss(t3, t2, times))
        dx = np.clip(want - loc[:, 0] * sx, -0.9, 0.9) * w
        shift[side] = np.stack([dx * sx, np.zeros(len(dx)), np.zeros(len(dx))], 1)
        # an arm thrown up straight (a V, a fist to the sky) is as straight here: these targets fell short of this arm's
        # length and left the elbows bent. Further out along its own line, never shorter
        length = lambda K: np.linalg.norm(K[side + "Elbow"] - K[side + "Shoulder"]) + np.linalg.norm(K[side + "Wrist"] - K[side + "Elbow"])
        rv = np.einsum("nji,nj->ni", rut, rat[side + "Wrist"] - rat[side + "Shoulder"])
        straight = np.interp(times, ref_clip[0], np.linalg.norm(rv, axis=1) / length(REF))
        high = np.interp(times, ref_clip[0], rv[:, 1])
        v = np.einsum("nji,nj->ni", ut, at[side + "Wrist"] - at[side + "Shoulder"])
        now = np.linalg.norm(v, axis=1)
        more = np.clip(np.minimum(straight, 0.985) * length(J) - now, 0, 0.4) * ss(0.80, 0.90, straight) * ss(0.1, 0.4, high) * (1 - w)
        shift[side] += unit(v) * more[:, None]
    # two hands that meet touch, they do not sink into each other: as far apart as the hands are thick
    locs = {s: np.einsum("nji,nj->ni", ut, at[s + "Palm"] - mid) for s in ("Left", "Right")}
    d = {s: smooth(shift[s], times) for s in locs}
    L, R = locs["Left"] + d["Left"], locs["Right"] + d["Right"]
    beside = ss(0.45, 0.25, np.hypot(L[:, 1] - R[:, 1], L[:, 2] - R[:, 2]))
    short = np.clip(PALMS * float(np.prod(fk.size(kg))) ** (1 / 3) - (R[:, 0] - L[:, 0]), 0, 0.6) * beside
    d["Left"][:, 0] -= short / 2
    d["Right"][:, 0] += short / 2
    placed, ways = d, {}
    far, close = NEARLY.get(name, (0.60, 0.36))
    meets = ss(far, close, np.interp(times, ref_clip[0], np.linalg.norm(rat["LeftPalm"] - rat["RightPalm"], axis=1)))
    for t0, t1, t2, t3, *_rest in mh.CORRECTED.get(name, ()):      # (hands on the head have their own spots)
        meets = meets * (1 - ss(t0, t1, times) * ss(t3, t2, times))
    for side, sx in (("Left", -1), ("Right", 1)):
        d = placed[side]
        loc = np.einsum("nji,nj->ni", ut, at[side + "Palm"] - mid) + d
        upper, lower = np.linalg.norm(J[side + "Elbow"] - J[side + "Shoulder"]), np.linalg.norm(J[side + "Wrist"] - J[side + "Elbow"])
        # out of the body's own surface: forward (or up, over the head: never reached here) until CLEAR
        push = np.zeros(len(times))
        moved = np.abs(d[:, 0]) > 0.02
        for p, P in skin.items():
            for i in np.where(moved)[0]:
                world = at[joint[p]][i] + P @ rot[p][i].T
                q = (world - mid[i]) @ ut[i]                  # (chest frame, -z forward)
                near = np.hypot(q[:, 0] - loc[i, 0], q[:, 1] - loc[i, 1]) < 0.24
                if near.any():
                    front = q[near, 2].min()
                    if loc[i, 2] < 0.35:                      # (a hand in front of the body; behind it is left alone)
                        push[i] = max(push[i], loc[i, 2] - (front - CLEAR))
        push = np.minimum(np.clip(push, 0, 0.6), 0.6)
        # (keep at least the push needed, evened out)
        eased = np.maximum(smooth(push, times), push * 0.9)
        d[:, 2] -= eased
        # round the head: hands meeting over it drag these shorter arms through it. The hand then comes forward and lower
        # (a clap in front of the forehead) with the elbow out to the side, as little as clears the whole arm
        round_ = np.zeros((len(times), 3))                  # forward, down, elbow out
        for i in np.where(moved & (loc[:, 1] > 0.15))[0]:
            S, E, Wr = at[side + "Shoulder"][i], at[side + "Elbow"][i], at[side + "Wrist"][i]
            least = 9.0
            for ahead, down, flare in WAYS:
                E2, T = bend(S, E, Wr + ut[i] @ (d[i] + np.array([0, -down, -ahead])), upper, lower, ut[i], sx, flare)
                got = in_head(S, E2, T, T + (at[side + "Palm"][i] - Wr), at["Neck"][i], rot["Head"][i], radii[side])
                if got < least - 0.03:                      # (no way quite clear: the clearest one)
                    round_[i], least = (ahead, down, flare), got
                if got <= 0:
                    round_[i] = ahead, down, flare
                    break
        ways[side] = np.maximum(smooth(round_, times), round_ * 0.95)
        placed[side] = d
    # both arms go round the head the same way, so the hands still meet
    for side, sx in (("Left", -1), ("Right", 1)):
        d, go = placed[side], ways[side]
        both = np.maximum(ways["Left"], ways["Right"]) if np.abs(locs["Left"][:, 1] - locs["Right"][:, 1]).max() >= 0 else go
        together = ss(0.9, 0.5, (locs["Right"] + placed["Right"])[:, 0] - (locs["Left"] + placed["Left"])[:, 0])[:, None]
        go = go + (both - go) * together
        d = d + np.stack([np.zeros(len(times)), -go[:, 1], -go[:, 0]], 1)
        most = max(most, float(np.linalg.norm(d, axis=1).max()))
        upper, lower = np.linalg.norm(J[side + "Elbow"] - J[side + "Shoulder"]), np.linalg.norm(J[side + "Wrist"] - J[side + "Elbow"])
        # never deeper into the body than the solver left it: bent over or folded up, the middle is full of belly and
        # thighs, so there the hand is brought in only as far as there is room
        keep = np.ones(len(times))
        # hands that MEET (a clap, fists together) meet on every body: a chest in the way is reached round, the hands
        # further forward (and up), not left apart; a big forearm may press on its own chest there
        ahead_ = np.zeros((len(times), 2))
        for i in np.where(np.linalg.norm(d, axis=1) > 0.03)[0]:
            S, E, Wr, pm = at[side + "Shoulder"][i], at[side + "Elbow"][i], at[side + "Wrist"][i], at[side + "Palm"][i]
            was = depth(S, E, Wr, pm, at, rot, i, solid, joint, radii[side][1])
            if meets[i] > 0.5:
                best, least = None, 9.0
                for f, u in REACH:
                    E2, T = bend(S, E, Wr + ut[i] @ (d[i] + np.array([0, u, -f])), upper, lower, ut[i], sx, max(go[i, 2], 0.5))
                    got = depth(S, E2, T, T + (pm - Wr), at, rot, i, solid, joint, radii[side][1])
                    off = abs((ut[i].T @ (T - Wr))[0] - d[i, 0])
                    if got + off < least - 0.02:
                        best, least = (f, u), got + off
                    if got <= 0.16 and off < 0.05:
                        break
                ahead_[i] = best
                continue
            for k in (1.0, 0.8, 0.6, 0.4, 0.2, 0.0):
                E2, T = bend(S, E, Wr + ut[i] @ (d[i] * k), upper, lower, ut[i], sx, go[i, 2] * k)
                if depth(S, E2, T, T + (pm - Wr), at, rot, i, solid, joint, radii[side][1]) <= max(was, 0.04) + 0.04:
                    break
            keep[i] = k
        keep = np.minimum(smooth(keep, times), np.minimum(keep + 0.15, 1))
        d, go = d * keep[:, None], go * keep[:, None]
        reach_ = np.maximum(smooth(ahead_, times), ahead_ * 0.9)
        d = d + np.stack([np.zeros(len(times)), reach_[:, 1], -reach_[:, 0]], 1)
        go = go.copy()
        go[:, 2] = np.maximum(go[:, 2], 0.5 * meets * (reach_.sum(1) > 0.02))
        # and an arm that is still in the body (folded over, coming up past the thighs) is eased out of it: the least of
        # forward, out to its own side, up and elbow out that clears it. Hands that are together only go forward or up
        extra = np.zeros((len(times), 4))
        for i in range(len(times)):
            S, E, Wr, pm = at[side + "Shoulder"][i], at[side + "Elbow"][i], at[side + "Wrist"][i], at[side + "Palm"][i]
            E2, T = bend(S, E, Wr + ut[i] @ d[i], upper, lower, ut[i], sx, go[i, 2])
            if depth(S, E2, T, T + (pm - Wr), at, rot, i, solid, joint, radii[side][1]) <= DEEP:
                continue
            best, least = None, 9.0
            for f, o, u, e in OUT:
                if o and (together[i, 0] > 0.3 or meets[i] > 0.3):
                    continue
                move = d[i] + np.array([sx * o, u, -f])
                E2, T = bend(S, E, Wr + ut[i] @ move, upper, lower, ut[i], sx, max(go[i, 2], e))
                got = depth(S, E2, T, T + (pm - Wr), at, rot, i, solid, joint, radii[side][1])
                if got < least - 0.02:
                    best, least = (f, o, u, e), got
                if got <= DEEP * 0.8:
                    break
            if best:
                extra[i] = best
        eased = np.maximum(smooth(extra, times), extra * 0.9)
        d = d + np.stack([sx * eased[:, 1], eased[:, 2], -eased[:, 0]], 1)
        go = go.copy()
        go[:, 2] = np.maximum(go[:, 2], eased[:, 3])
        # hands on the head: the elbows straight out to the sides, so the arms frame the face and never cover it
        held = np.zeros(len(times))
        for t0, t1, t2, t3, _p, _f, _o, *only in mh.CORRECTED.get(name, ()):
            if not only or only[0] == side + "Hand":
                held = np.maximum(held, ss(t0, t1, times) * ss(t3, t2, times))
        go = go.copy()
        go[:, 2] = np.maximum(go[:, 2], held)
        placed[side], ways[side] = d, go
    # where the approved move is the same left and right, so is this one (each arm found its own way out of the body)
    flip = np.array([-1.0, 1, 1])
    rl_ = {s: np.stack([np.interp(times, ref_clip[0], np.einsum("nji,nj->ni", rut, rat[s + "Palm"] - rmid)[:, i]) for i in range(3)], 1) for s in locs}
    even = smooth(ss(0.22, 0.08, np.linalg.norm(rl_["Left"] * flip - rl_["Right"], axis=1)), times)[:, None]
    tL, tR = locs["Left"] + placed["Left"], locs["Right"] + placed["Right"]
    far = np.linalg.norm(tL * flip - tR, axis=1)[:, None] < 0.6            # (a solve that differs by more keeps its own)
    mean = (tL * flip + tR) / 2
    placed["Left"] = placed["Left"] + (mean * flip - tL) * even * far
    placed["Right"] = placed["Right"] + (mean - tR) * even * far
    both = np.maximum(ways["Left"], ways["Right"])
    ways = {s: ways[s] + (both - ways[s]) * even * far for s in ways}
    for side, sx in (("Left", -1), ("Right", 1)):
        d, go = placed[side], ways[side]
        upper, lower = np.linalg.norm(J[side + "Elbow"] - J[side + "Shoulder"]), np.linalg.norm(J[side + "Wrist"] - J[side + "Elbow"])
        ru, rl, rh = rot[side + "UpperArm"].copy(), rot[side + "LowerArm"].copy(), rot[side + "Hand"]
        for i in range(len(times)):
            if np.linalg.norm(d[i]) < 1e-4 and go[i, 2] < 1e-3:
                continue
            S, E, Wr = at[side + "Shoulder"][i], at[side + "Elbow"][i], at[side + "Wrist"][i]
            E2, T = bend(S, E, Wr + ut[i] @ d[i], upper, lower, ut[i], sx, go[i, 2])
            t1 = turn(unit(E - S), unit(E2 - S))
            ru[i] = t1 @ ru[i]
            rl[i] = turn(unit(t1 @ (Wr - E)), unit(T - E2)) @ t1 @ rl[i]
        new[side + "UpperArm"] = np.einsum("nji,njk->nik", ut, ru)
        new[side + "LowerArm"] = np.einsum("nji,njk->nik", ru, rl)
        # (the hand keeps the way it faced; a wrist still only folds so far)
        new[side + "Hand"] = np.einsum("nji,njk->nik", rl, rh)
        for i in range(len(times)):
            axis = new[side + "Hand"][i] @ np.array([0, -1.0, 0])
            fold = np.degrees(np.arccos(np.clip(axis @ np.array([0, -1.0, 0]), -1, 1)))
            if fold > mh.MAX_BEND:
                k = np.cross(axis, np.array([0, -1.0, 0]))
                new[side + "Hand"][i] = mh.about(k, fold - mh.MAX_BEND) @ new[side + "Hand"][i]
    frames = mh.keyframes(text)
    turns = [(t, {p: new[p][i] for p in new}) for i, (t, _p) in enumerate(frames)]
    mh.ease_jerks(turns)                                    # (no joint faster than the checker allows)
    for i, (_t, got) in enumerate(turns):
        for p in new:
            new[p][i] = got[p]
    new.update(lift_steps(at, rot, J, times, H))
    for p in ("LeftHand", "RightHand"):
        if p in new:
            mend(new[p], times)
    edits = [(poses[p][1], new[p][i]) for i, (_t, poses) in enumerate(frames) for p in new if p in poses]
    for (start, end), r in sorted(edits, key=lambda e: -e[0][0]):
        inner = text[start:end]
        for n, rx in enumerate(mh._R):
            a, b = divmod(n, 3)
            inner = rx.sub("<R%d%d>%.6f</R%d%d>" % (a, b, r[a, b], a, b), inner, count=1)
        text = text[:start] + inner + text[end:]
    open(out or path, "w", encoding="utf-8", newline="").write(text)
    b2, _ = fk.play(fk.read(out or path), kg, st)
    gap = lambda p: np.linalg.norm(p["LeftPalm"] - p["RightPalm"], axis=1).min()
    print("PLACED %s %s: moved up to %.2f; hands' closest %.2f -> %.2f (approved %.2f)" % (
        body, os.path.basename(path), most, gap(at), gap(b2), gap(rat)))


if __name__ == "__main__":
    main(*sys.argv[1:5])
