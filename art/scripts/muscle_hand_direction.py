# muscle_hand_direction.py: gives a muscle-body animation the HAND DIRECTION of the approved cartoon animation.
#
# WHY (user 2026-12-10, on the first muscle-body celebrations: "the hands are all in the wrong direction ... its supposed
# to be hands on head but you put the backhand on the head ... make sure every celebration walkout or anything the
# correct hand position is placed"). A clip gives its wrists as two angles measured FROM THE FOREARM, tuned on the
# cartoon arm. Re-solved for the muscle body the arm takes another shape (it is shorter: straighter up to the head,
# more bent at a clap), so the same two angles turn the palm somewhere else: the back of the hand lay on the head.
#
# WHAT IT DOES. Both skeletons rest with every part unturned, so a part's turn is simply its parents' turns times its
# own. For every keyframe of the muscle file it reads, from the approved cartoon file of the same clip at the same
# time, which way each HAND is turned relative to the chest (shoulder x elbow x wrist), and sets the muscle file's wrist
# so its hand is turned that same way on the muscle arm: wrist = (its own shoulder x elbow) inverse x that turn.
# Palms, fingers and thumbs then face where they did in the animation the user approved, whatever the arm does.
# A wrist cannot fold flat back on its forearm: its bend (the hand's long axis off the forearm's) is held to MAX_BEND
# and every frame that needed more is reported: that clip's ARM needs re-posing, not its wrist.
#
# WHERE THE APPROVED ANIMATION ITSELF WAS WRONG, the direction is given here instead (CORRECTED below): the cartoon
# "hands on head" had the BACKS of its hands on the head (palms up, fingers curling up: seen in close-up 2026-12-10),
# which was too small to notice on the cartoon body. A corrected span says which way the left palm faces and its
# fingers point (chest frame: +X is the body's right, +Y up, -Z forward; the right hand is the mirror), blended in
# and out over the given times.
#
# No Blender needed.   python art/scripts/muscle_hand_direction.py <muscle .rbxmx> <approved cartoon .rbxmx> [out]
# (out defaults to the muscle file itself). Run it on EVERY muscle-body clip after it is solved.
import math
import os
import re
import sys

import numpy as np

MAX_BEND = 85.0
HANDS = {"LeftHand": ("LeftUpperArm", "LeftLowerArm"), "RightHand": ("RightUpperArm", "RightLowerArm")}
_KEY = re.compile(r'<Item class="Keyframe".*?<float name="Time">([-\d.eE]+)</float>', re.S)
_POSE = re.compile(r'<CoordinateFrame name="CFrame">(.*?)</CoordinateFrame>(.*?)<string name="Name">(\w+)</string>', re.S)
_R = [re.compile(r"<R%d%d>([-\d.eE]+)</R%d%d>" % (i, j, i, j)) for i in range(3) for j in range(3)]


def keyframes(text):
    """[(time, {part: (3x3 turn, (start, end) of its CFrame's inner text)})] in file order."""
    starts = [(m.start(), float(m.group(1))) for m in _KEY.finditer(text)]
    out = []
    for n, (at, t) in enumerate(starts):
        end = starts[n + 1][0] if n + 1 < len(starts) else len(text)
        poses = {}
        for m in _POSE.finditer(text, at, end):
            inner = m.group(1)
            rot = np.array([float(r.search(inner).group(1)) for r in _R]).reshape(3, 3)
            poses[m.group(3)] = (rot, (m.start(1), m.end(1)))
        out.append((t, poses))
    return out


def quat(m):
    w = math.sqrt(max(0.0, 1 + m[0, 0] + m[1, 1] + m[2, 2])) / 2
    x = math.sqrt(max(0.0, 1 + m[0, 0] - m[1, 1] - m[2, 2])) / 2
    y = math.sqrt(max(0.0, 1 - m[0, 0] + m[1, 1] - m[2, 2])) / 2
    z = math.sqrt(max(0.0, 1 - m[0, 0] - m[1, 1] + m[2, 2])) / 2
    x = math.copysign(x, m[2, 1] - m[1, 2])
    y = math.copysign(y, m[0, 2] - m[2, 0])
    z = math.copysign(z, m[1, 0] - m[0, 1])
    q = np.array([w, x, y, z])
    return q / np.linalg.norm(q)


def matrix(q):
    w, x, y, z = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                     [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


def slerp(a, b, u):
    qa, qb = quat(a), quat(b)
    d = float(qa.dot(qb))
    if d < 0:
        qb, d = -qb, -d
    if d > 0.9995:
        q = qa + (qb - qa) * u
    else:
        th = math.acos(d)
        q = (math.sin((1 - u) * th) * qa + math.sin(u * th) * qb) / math.sin(th)
    return matrix(q / np.linalg.norm(q))


def about(axis, degrees):
    a = axis / np.linalg.norm(axis)
    c, s = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))
    k = np.array([[0, -a[2], a[1]], [a[2], 0, -a[0]], [-a[1], a[0], 0]])
    return np.eye(3) + s * k + (1 - c) * (k @ k)


# clip -> [(blend in from, full from, full until, blended out by, left palm faces, left fingers point, out to)]
# "out to": what the hand blends out to after "full until": "approved" = the approved animation's own direction,
# "arm" = the hand straight in line with the muscle forearm (wrist unturned) and kept so to the clip's end. Use "arm"
# when the approved direction is wrong on the way out too: blending palm-down hands back into the cartoon's palm-up
# ones as they lifted off the head spun the wrist (4,278 degrees a second on the 83 kg body).
ON_HEAD = ((0.15, -1.0, 0.0), (1.0, 0.1, 0.35))            # palms down, fingers to the middle and a little back
WIDE_UP = ((0.0, 0.9, -0.4), (-1.0, 0.0, -0.2))            # arms thrown wide: palms up and a little forward, fingers out
CORRECTED = {
    # hands flat ON the head: palms DOWN, fingers across the top toward the middle and a little back
    "Celebrate_MissHandsOnHead": [(0.0, 0.35, 2.55, 3.0, (0.15, -1.0, 0.0), (1.0, 0.1, 0.35), "arm")],
    # (2026-12-10: the other moves that hold the head, the same hands on it. An eighth value = that hand only)
    "Celebrate_ReliefRoar": [(1.75, 2.25, 3.2, 3.65, *ON_HEAD, "arm")],
    "Celebrate_LightsArmsWideHeadHands": [(2.25, 2.75, 3.3, 3.7, *ON_HEAD, "approved")],
    "Celebrate_HeadClampRoar": [(2.15, 2.75, 4.0, 4.6, *ON_HEAD, "through")],
    "Celebrate_RecordJumpRoar": [(3.1, 3.6, 4.45, 4.85, *ON_HEAD, "approved")],
    "Celebrate_DisbeliefPrayer": [(0.65, 1.0, 1.5, 1.95, *ON_HEAD, "approved", "RightHand"),
                                  (1.05, 1.45, 1.5, 1.95, *ON_HEAD, "approved", "LeftHand"),
                                  (5.55, 5.95, 6.05, 6.75, *ON_HEAD, "through", "RightHand")],
}


# A body may need ANOTHER GESTURE for the same clip (the biggest arms: thrown wide, palms up, not on the head; see
# celebration_animations.py _BIG_ARMS). Then the hand's direction is this variant's: VARIANT is set by the solver, or
# by MUSCLE_HAND_VARIANT when this file is run on its own.
VARIANT = os.environ.get("MUSCLE_HAND_VARIANT", "")
VARIANTS = {
    "wide": {
        # arms thrown wide: palms UP and a little forward, fingers out to the side
        "Celebrate_MissHandsOnHead": [(0.0, 0.35, 1.0, 1.5, (0.0, 0.9, -0.4), (-1.0, 0.0, -0.2), "arm")],
        # (the biggest arms never go on the head: wide in these too, at the same moments)
        **{clip: [(*span[:4], *WIDE_UP, *span[6:]) for span in spans] for clip, spans in CORRECTED.items()
           if clip != "Celebrate_MissHandsOnHead"},
    },
}


def hand_facing(hand, palm, fingers):
    """The hand's turn with its palm facing `palm` and fingers pointing `fingers` (given for the LEFT hand; at rest a
    hand hangs palm-in: +X on the left hand, -X on the right, fingers -Y, thumb -Z)."""
    p, f = np.array(palm, float), np.array(fingers, float)
    if hand == "RightHand":
        p[0], f[0] = -p[0], -f[0]
    f /= np.linalg.norm(f)
    p = p - f * p.dot(f)
    p /= np.linalg.norm(p)
    c0 = p if hand == "LeftHand" else -p
    c1 = -f
    return np.column_stack((c0, c1, np.cross(c0, c1)))


def corrected(clip, t, hand, turn, arm):
    for t0, t1, t2, t3, palm, fingers, out_to, *only in VARIANTS.get(VARIANT, {}).get(clip) or CORRECTED.get(clip, ()):
        if t <= t0 or (only and only[0] != hand) or (t >= t3 and out_to != "arm"):
            continue
        want = hand_facing(hand, palm, fingers)
        if t < t1:
            w = (t - t0) / (t1 - t0)
            if out_to == "through":
                a, b, u = (turn, arm, 2 * w) if w < 0.5 else (arm, want, 2 * w - 1)
                return slerp(a, b, u * u * (3 - 2 * u))
            return slerp(turn, want, w * w * (3 - 2 * w))
        if t <= t2:
            return want
        after = arm if out_to == "arm" else turn
        if t < t3:
            w = (t - t2) / (t3 - t2)
            if out_to == "through":        # (half a turn apart, the shortest way round flips from one frame to the next:
                #   4,200 degrees a second. By way of the hand in line with its forearm there is only one way)
                a, b, u = (want, arm, 2 * w) if w < 0.5 else (arm, turn, 2 * w - 1)
                return slerp(a, b, u * u * (3 - 2 * u))
            return slerp(want, after, w * w * (3 - 2 * w))
        return after
    return turn


def hand_turn(poses, hand):
    """The hand's turn relative to the chest: shoulder x elbow x wrist (a part missing from the keyframe = unturned)."""
    upper, lower = HANDS[hand]
    turn = np.eye(3)
    for part in (upper, lower, hand):
        if part in poses:
            turn = turn @ poses[part][0]
    return turn


def approved_at(frames, t, hand):
    if t <= frames[0][0]:
        return hand_turn(frames[0][1], hand)
    for (t0, p0), (t1, p1) in zip(frames, frames[1:]):
        if t0 <= t <= t1:
            u = (t - t0) / (t1 - t0) if t1 > t0 else 0.0
            return slerp(hand_turn(p0, hand), hand_turn(p1, hand), u)
    return hand_turn(frames[-1][1], hand)


DOWN = np.array([0.0, -1.0, 0.0])                         # (the hand's long axis at rest: fingers down)


def wrist_turn(clip, approved, t, hand, arm):
    """(the wrist's turn that gives `hand` its approved or corrected direction on an arm turned `arm`, shoulder x
    elbow; how far the wrist wanted to bend, degrees). The bend is held to MAX_BEND. celebration_rig.py calls this
    while it solves, so the hand is kept out of the body AS IT WILL BE TURNED: turned afterwards only, a fist swung
    0.64 into the thigh of the 59 kg body on its way down to one knee."""
    wrist = arm.T @ corrected(clip, t, hand, approved_at(approved, t, hand), arm)
    axis = wrist @ DOWN
    bend = math.degrees(math.acos(max(-1.0, min(1.0, float(axis.dot(DOWN))))))
    if bend > MAX_BEND:
        wrist = about(np.cross(DOWN, axis), -(bend - MAX_BEND)) @ wrist
    return wrist, bend


# JERKS. The solver corrects each frame on its own (a hand moved out of the clothes, a reach brought in), and on the
# biggest bodies a correction can switch on or off between two frames: one arm jumping 90 degrees in a frame (2,200
# degrees a second on the 120 kg trained body; anim_qa's limit is 1,300). After the wrists are set, any arm joint
# turning faster than POP_LIMIT between two keyframes is eased: those two frames are each drawn halfway toward the
# middle of their neighbours, again and again until it is under the limit. Only the frames at a jerk move.
POP_LIMIT = 1150.0
POP_PARTS = ("LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand")


def ease_jerks(frames, limit=POP_LIMIT, passes=12):
    """frames: [(time, {part: 3x3})] changed in place. Returns how many frame-turns were eased."""
    eased = 0
    for part in POP_PARTS:
        idx = [i for i, (_t, p) in enumerate(frames) if part in p]
        for _ in range(passes):
            fast = set()
            for a, b in zip(idx, idx[1:]):
                dt = frames[b][0] - frames[a][0]
                r = frames[a][1][part].T @ frames[b][1][part]
                ang = math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(r) - 1) / 2))))
                if dt > 0 and ang / dt > limit:
                    fast.update((a, b))
            fast = [i for i in fast if i != idx[0] and i != idx[-1]]
            if not fast:
                break
            new = {}
            for i in fast:
                k = idx.index(i)
                mid = slerp(frames[idx[k - 1]][1][part], frames[idx[k + 1]][1][part], 0.5)
                new[i] = slerp(frames[i][1][part], mid, 0.5)
            for i, rot in new.items():
                frames[i][1][part] = rot
            eased += len(new)
    return eased


def main(muscle_path, approved_path, out_path=None):
    text = open(muscle_path, encoding="utf-8").read()
    approved = keyframes(open(approved_path, encoding="utf-8").read())
    edits, worst_change, over = [], 0.0, []
    clip = muscle_path.replace("\\", "/").split("/")[-1].rsplit(".", 1)[0]
    for t, poses in keyframes(text):
        for hand, (upper, lower) in HANDS.items():
            if hand not in poses:
                continue
            arm = np.eye(3)
            for part in (upper, lower):
                if part in poses:
                    arm = arm @ poses[part][0]
            wrist, bend = wrist_turn(clip, approved, t, hand, arm)
            if bend > MAX_BEND:
                over.append((round(bend, 1), round(t, 2), hand))
            old = poses[hand][0]
            worst_change = max(worst_change, math.degrees(math.acos(max(-1.0, min(1.0, (np.trace(old.T @ wrist) - 1) / 2)))))
            edits.append((poses[hand][1], wrist))
    # the arm joints with the new wrists in, eased where they jerk, then every arm joint written back
    frames = keyframes(text)
    spans = [{part: span for part, (_rot, span) in poses.items()} for _t, poses in frames]
    turns = [(t, {part: rot for part, (rot, _span) in poses.items() if part in POP_PARTS}) for t, poses in frames]
    by_span = {span: rot for span, rot in edits}
    for i, (_t, parts) in enumerate(turns):
        for part in parts:
            if spans[i][part] in by_span:
                parts[part] = by_span[spans[i][part]]
    eased = ease_jerks(turns)
    edits = [(spans[i][part], rot) for i, (_t, parts) in enumerate(turns) for part, rot in parts.items()]
    for (start, end), rot in sorted(edits, key=lambda e: -e[0][0]):
        inner = text[start:end]
        for n, r in enumerate(_R):
            i, j = divmod(n, 3)
            inner = r.sub("<R%d%d>%.6f</R%d%d>" % (i, j, rot[i, j], i, j), inner, count=1)
        text = text[:start] + inner + text[end:]
    open(out_path or muscle_path, "w", encoding="utf-8", newline="").write(text)
    note = ""
    if over:
        top = sorted(over, reverse=True)[0]
        note = "; WRIST HELD at %g on %d hand-frames (worst wanted %.0f at t %.2f, %s): re-pose that arm" % (
            MAX_BEND, len(over), top[0], top[1], top[2])
    if eased:
        note += "; %d jerky frame-turns eased" % eased
    print("HANDS %s: wrists set, turned up to %.0f degrees from the solved ones%s" % (
        muscle_path.replace("\\", "/").split("/")[-1], worst_change, note))


if __name__ == "__main__":
    main(*sys.argv[1:4])
