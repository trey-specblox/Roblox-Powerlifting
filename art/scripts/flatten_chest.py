"""THE CHEST LESS FORWARD (user 2026-12-11, live game, with pictures of trained bodies in a singlet and the fat Gym
Owner: "we need to make the Chest area smaller, because it looks too big in the real game looks like boobs").

On a fully trained body the pecs stood 0.30 studs out past the line of the stomach below them (0.06 untrained), and the
singlet, which spans from the chest straight down (it never copies the skin), turned that shelf into a bust. This
draws the part of the chest that stands out PAST the stomach line back toward it by AMOUNT, inside the chest's own
height band, nothing else: the same muscles, the same width, the stomach, back, shoulders and neck untouched.

    python art/scripts/flatten_chest.py <MuscleBodyData folder in> <folder out> [amount]   (numpy only, seconds)

Works on the MBD2 sets (MuscleBodyData = the big set, MuscleBodyDataLean = the lean set): the UpperTorso's 27 keys.
Only UpperTorso positions and shading change. The stomach line at each key = the front of the stomach just under the
chest (WAIST + 0.20 .. 0.30 of the waist-to-neck height), so each key keeps its own proportions.
"""
import base64, glob, os, struct, sys
import numpy as np

Q = 2000.0
AMOUNT = 0.40
BAND = (0.36, 0.48, 0.84, 0.96)   # (of waist -> neck: the band fades in from 0.36 to 0.48, out from 0.84 to 0.96)
STOMACH = (0.20, 0.32)            # (where the stomach line is read, same units)


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def vertex_normals(P, T):
    n = np.zeros_like(P)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for i in range(3):
        np.add.at(n, T[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]


def main(src, dst, amount):
    b = bytearray(base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(src, "c*.txt"))))))
    assert b[:4] == b"MBD2"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p, J = 7, {}
    for _ in range(n_joints):
        length = b[p]
        J[b[p + 1:p + 1 + length].decode()] = np.array(struct.unpack_from("<3f", b, p + 1 + length))
        p += 13 + length
    p += 12
    waist, neck = J["Waist"][1], J["Neck"][1]
    H = neck - waist
    for _ in range(n_parts):
        length = b[p]
        name = b[p + 1:p + 1 + length].decode()
        p += 1 + length
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        tri_at = p + 21 + (12 if kind == 3 else 48 if kind == 4 else 0)
        p = tri_at + nt * 6
        keys = {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}[kind]
        if name == "UpperTorso":
            T = np.frombuffer(bytes(b[tri_at:tri_at + nt * 6]), "<u2").reshape(-1, 3).astype(int)
            for key in range(keys):
                at = p + key * nv * 9
                P = np.frombuffer(bytes(b[at:at + nv * 6]), "<i2").reshape(-1, 3) / Q + org
                N = np.frombuffer(bytes(b[at + nv * 6:at + nv * 9]), "i1").reshape(-1, 3) / 127.0
                h = (P[:, 1] - waist) / H
                belly = (h > STOMACH[0]) & (h < STOMACH[1]) & (np.abs(P[:, 0]) < 0.3 * np.abs(P[:, 0]).max())
                line = P[belly, 2].min()                                   # (the stomach's front, -Z is forward)
                w = ss(BAND[0], BAND[1], h) * (1 - ss(BAND[2], BAND[3], h))
                past = np.minimum(P[:, 2] - line, 0.0)                     # (how far in front of the stomach line)
                new = P.copy()
                new[:, 2] = P[:, 2] - past * amount * w
                n0, n1 = vertex_normals(P, T), vertex_normals(new, T)
                M = N + (n1 - n0)
                M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
                b[at:at + nv * 6] = np.round((new - org) * Q).astype("<i2").tobytes()
                b[at + nv * 6:at + nv * 9] = np.clip(np.round(M * 127), -127, 127).astype("i1").tobytes()
                if key in (0, 13, 26):
                    print("[FlattenChest] key %2d: stomach line z %.3f, chest front %.3f -> %.3f" % (
                        key, line, P[:, 2][w > 0.5].min(), new[:, 2][w > 0.5].min()))
        p += keys * nv * 9
    assert p == len(b)
    text = base64.b64encode(bytes(b)).decode()
    os.makedirs(dst, exist_ok=True)
    for old in glob.glob(os.path.join(dst, "c*.txt")):
        os.remove(old)
    for i in range(0, len(text), 180000):
        with open(os.path.join(dst, "c%02d.txt" % (i // 180000)), "w", newline="") as f:
            f.write(text[i:i + 180000])
    print("[FlattenChest] written", dst, "amount", amount)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], float(sys.argv[3]) if len(sys.argv) > 3 else AMOUNT)
