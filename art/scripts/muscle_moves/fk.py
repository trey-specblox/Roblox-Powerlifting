"""fk.py : a solved move played on any muscle body, by numbers (no Blender): where every joint is, frame by frame.
Joints come from the game's own body data, so this is what MuscleBody.luau builds. Used by share.py and thin.py."""
import base64, glob, math, os, re, struct, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import muscle_hand_direction as mh

ECON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "src", "server", "Economy")
# part -> (its parent, the joint between them)
CHAIN = [("LowerTorso", None, "Root"), ("UpperTorso", "LowerTorso", "Waist"), ("Head", "UpperTorso", "Neck")]
for _s in ("Left", "Right"):
    CHAIN += [(_s + "UpperArm", "UpperTorso", _s + "Shoulder"), (_s + "LowerArm", _s + "UpperArm", _s + "Elbow"),
              (_s + "Hand", _s + "LowerArm", _s + "Wrist"), (_s + "UpperLeg", "LowerTorso", _s + "Hip"),
              (_s + "LowerLeg", _s + "UpperLeg", _s + "Knee"), (_s + "Foot", _s + "LowerLeg", _s + "Ankle")]


def _bytes(folder):
    return base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(ECON, folder, "c*.txt")))))


def _joints(b):
    n, p, out = b[6], 7, {}
    for _ in range(n):
        length = b[p]
        out[b[p + 1:p + 1 + length].decode()] = np.array(struct.unpack_from("<3f", b, p + 1 + length))
        p += 13 + length
    return out


_BIG, _LEAN, _FAT = _joints(_bytes("MuscleBodyData")), _joints(_bytes("MuscleBodyDataLean")), _joints(_bytes("MuscleBodyDataFat"))


def size(kg):
    if kg < 59:
        return np.array([kg / 59] * 3)
    m = kg / 59
    h, w = m ** 0.30, m ** 0.56          # (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))
    return np.array([w, h, w])


def joints(kg, lifts):
    """the body's joints at rest, Roblox axes, feet on y 0 (lifts 0 or 1)"""
    t = min(max((kg - 59) / 61, 0), 1)
    return {k: (t * _BIG[k] + (1 - t) * _LEAN[k] + t * (1 - lifts) * _FAT.get(k, 0)) * size(kg) for k in _BIG}


def head(kg):
    """the game's head size on this class against the 59 kg's 1.2 (MuscleBody.headScale, 2026-12-11)"""
    return 1.0 if kg < 59 else (kg / 59) ** 0.30


_CF = re.compile(r"<X>([-\d.eE]+)</X><Y>([-\d.eE]+)</Y><Z>([-\d.eE]+)</Z>")


def read(path):
    """(times, {part: n x 3 x 3 turns}, {part: n x 3 moves}, hip height the file was made for)"""
    text = open(path, encoding="utf-8").read()
    fr = mh.keyframes(text)
    names = sorted({p for _t, poses in fr for p in poses})
    turns = {p: np.array([poses[p][0] if p in poses else np.eye(3) for _t, poses in fr]) for p in names}
    moves = {}
    for p in ("LowerTorso", "HumanoidRootPart"):
        if p in names:
            moves[p] = np.array([[float(v) for v in _CF.search(text, poses[p][1][0] - 5, poses[p][1][1]).groups()] if p in poses else [0, 0, 0]
                                 for _t, poses in fr])
    hip = float(re.search(r'AuthoredHipHeight">([-\d.eE]+)<', text).group(1))
    return np.array([t for t, _ in fr]), turns, moves, hip


def play(clip, kg, lifts):
    """{joint or tip: n x 3 places} of the clip on this body ("LeftPalm" = the middle of the hand)"""
    times, turns, moves, hip = clip
    J = joints(kg, lifts)
    n = len(times)
    at, rot = {}, {}
    k = J["LeftHip"][1] / hip                       # (Roblox scales a clip's body movement by the hip heights)
    for part, parent, joint in CHAIN:
        t = turns.get(part, np.repeat(np.eye(3)[None], n, 0))
        if parent is None:
            at[joint] = J[joint][None] + moves.get("LowerTorso", np.zeros((n, 3))) * k
            rot[part] = t
        else:
            pj = next(j for p, _q, j in CHAIN if p == parent)
            at[joint] = at[pj] + np.einsum("nij,j->ni", rot[parent], J[joint] - J[pj])
            rot[part] = rot[parent] @ t
    s = float(np.prod(size(kg))) ** (1 / 3)
    for side in ("Left", "Right"):
        at[side + "Palm"] = at[side + "Wrist"] + np.einsum("nij,j->ni", rot[side + "Hand"], np.array([0, -0.2 * s, 0]))
        at[side + "Sole"] = at[side + "Ankle"] + np.einsum("nij,j->ni", rot[side + "Foot"], np.array([0, -J[side + "Ankle"][1], 0]))
    return at, rot
