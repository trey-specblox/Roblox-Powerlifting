"""thin.py <in .rbxmx> <out .rbxmx> [degrees] [studs] : the same move with the keyframes that add nothing taken out.
The solvers write every joint 24 to 30 times a second; a joint between two kept keys is turned evenly by Roblox, so a key is
only needed where that even turn would be off by more than `degrees` (default 0.6) at any joint, or the body `studs` (0.006).
Whole keyframes are dropped, never single joints, so nothing depends on how Roblox fills in a missing joint."""
import math, re, sys, os
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import muscle_hand_direction as mh

FRAME = re.compile(r'<Item class="Keyframe".*?(?=<Item class="Keyframe"|</Item>\s*</roblox>)', re.S)
NUM = re.compile(r"(<(?:X|Y|Z|R\d\d)>)([-\d.eE]+)(</)")


def quats(frames, part):
    q = np.array([mh.quat(p[part][0]) for _t, p in frames])
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] = -q[i]
    return q


def thin(text, degrees=0.6, studs=0.006):
    fr = mh.keyframes(text)
    T = np.array([t for t, _ in fr])
    parts = [p for p in fr[0][1] if all(p in poses for _t, poses in fr)]
    Q = np.stack([quats(fr, p) for p in parts], 1)                       # frames x parts x 4
    cf = re.compile(r"<X>([-\d.eE]+)</X><Y>([-\d.eE]+)</Y><Z>([-\d.eE]+)</Z>")
    M = np.array([[[float(v) for v in cf.search(text, poses[p][1][0], poses[p][1][1]).groups()] for p in parts] for _t, poses in fr])

    def worst(a, b):
        """how far off the frames between a and b are if only a and b stay (1 = at the limit), and where"""
        u = ((T[a + 1:b] - T[a]) / (T[b] - T[a]))[:, None, None]
        d = np.clip((Q[a] * Q[b]).sum(-1), -1, 1)
        th = np.arccos(np.abs(d))
        s = np.where(th < 1e-4, 1, np.sin(th))
        wa = np.where(th < 1e-4, 1 - u[..., 0], np.sin((1 - u[..., 0]) * th) / s)
        wb = np.where(th < 1e-4, u[..., 0], np.sin(u[..., 0] * th) / s)
        q = wa[..., None] * Q[a] + wb[..., None] * Q[b] * np.where(d < 0, -1, 1)[:, None]
        q /= np.linalg.norm(q, axis=-1, keepdims=True)
        e = np.degrees(2 * np.arccos(np.clip(np.abs((q * Q[a + 1:b]).sum(-1)), 0, 1))).max(1) / degrees
        m = np.abs(M[a] + (M[b] - M[a]) * u - M[a + 1:b]).max((1, 2)) / studs
        e = np.maximum(e, m)
        return e.max(), a + 1 + int(e.argmax())
    keep, todo = {0, len(T) - 1}, [(0, len(T) - 1)]
    while todo:
        a, b = todo.pop()
        if b - a < 2:
            continue
        e, i = worst(a, b)
        if e > 1:
            keep.add(i)
            todo += [(a, i), (i, b)]
    starts = [m.start() for m in re.finditer(r'<Item class="Keyframe"', text)]
    end = text.rindex("</Item>")                                          # (the sequence's own end)
    cuts = starts + [end]
    out = text[:starts[0]] + "".join(text[cuts[i]:cuts[i + 1]] for i in sorted(keep)) + text[end:]
    out = NUM.sub(lambda m: "%s%s%s" % (m.group(1), ("%.5f" % float(m.group(2))).rstrip("0").rstrip(".") or "0", m.group(3)), out)
    return out, len(T), len(keep)


if __name__ == "__main__":
    src = open(sys.argv[1], encoding="utf-8").read()
    new, n, k = thin(src, *(float(v) for v in sys.argv[3:5]))
    open(sys.argv[2], "w", encoding="utf-8", newline="\n").write(new)
    print("THIN %s: %d -> %d keyframes, %.0f -> %.0f KB" % (os.path.basename(sys.argv[1]), n, k, len(src) / 1e3, len(new) / 1e3))
