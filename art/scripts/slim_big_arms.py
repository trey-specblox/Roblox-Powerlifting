"""THE BIG TRAINED LIFTERS' ARMS, 30% SLIMMER (user 2026-12-10: "We can lessen the size of the big muscluar people arms",
"i do see that it is unporportionally huge", then "B, 30% slimmer" on art/previews/SlimmerArms_120kg.png). At 120 kg the
upper arm was as wide as the chest and its shoulder sat against the head, so any raised arm went into it.

Draws the arms of the BIG body's key shapes in toward their own bones: same length, same muscles, the same joints and
hands, only thinner, by AMOUNT on a fully trained arm, in step with the arms' level below that, nothing on an untrained one.
The game blends the big set into the lean one by weight class (MuscleBody.luau), so the classes get their share by
themselves: 120 kg 30%, 105 kg 25%, 93 kg 21%, 83 kg 17%, 59 kg and below none. The forearm's taper ends at the wrist, which keeps
its size, so the hand fits as before.
    python art/scripts/slim_big_arms.py <MuscleBodyData folder in> <folder out>       (numpy only, seconds)
Only positions and shading of the four arm pieces change. Run it once, on a folder it has not touched (after
export_body_morph / slim_muscle_body rebuild it)."""
import base64, glob, os, struct, sys
import numpy as np

AMOUNT = 0.30
Q = 2000.0


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def main(src, dst):
    b = bytearray(base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(src, "c*.txt"))))))
    assert b[:4] == b"MBD2"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p, J = 7, {}
    for _ in range(n_joints):
        length = b[p]
        J[b[p + 1:p + 1 + length].decode()] = np.array(struct.unpack_from("<3f", b, p + 1 + length))
        p += 13 + length
    p += 12
    for _ in range(n_parts):
        length = b[p]
        name = b[p + 1:p + 1 + length].decode()
        p += 1 + length
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        p += 21 + (12 if kind == 3 else 48 if kind == 4 else 0) + nt * 6
        keys = {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}[kind]
        if name.endswith("UpperArm") or name.endswith("LowerArm"):
            assert kind == 1, name
            side = name[:-8]
            a, e = (J[side + "Shoulder"], J[side + "Elbow"]) if name.endswith("UpperArm") else (J[side + "Elbow"], J[side + "Wrist"])
            long = np.linalg.norm(e - a)
            v = (e - a) / long
            for key in range(keys):
                k = AMOUNT * key / (keys - 1)                        # (the five keys: the arms' level 0, 0.25 .. 1)
                if k == 0:
                    continue
                at = p + key * nv * 9
                P = np.frombuffer(bytes(b[at:at + nv * 6]), "<i2").reshape(-1, 3) / Q + org
                N = np.frombuffer(bytes(b[at + nv * 6:at + nv * 9]), "i1").reshape(-1, 3) / 127.0
                t = (P - a) @ v
                bone = a + np.outer(t, v)
                f = 1 - k * (np.ones(nv) if name.endswith("UpperArm") else ss(1.0, 0.45, t / long))
                new = bone + (P - bone) * f[:, None]
                along = np.outer(N @ v, v)
                M = along * f[:, None] + (N - along)                 # (shading stays square to the drawn-in surface)
                M /= np.maximum(np.linalg.norm(M, axis=1), 1e-9)[:, None]
                b[at:at + nv * 6] = np.round((new - org) * Q).astype("<i2").tobytes()
                b[at + nv * 6:at + nv * 9] = np.clip(np.round(M * 127), -127, 127).astype("i1").tobytes()
                if key == keys - 1:
                    r = lambda X: np.percentile(np.linalg.norm(X - bone, axis=1), 90)
                    print("%-14s %.3f -> %.3f thick, moved up to %.3f" % (name, r(P), r(new), np.linalg.norm(new - P, axis=1).max()))
        p += keys * nv * 9
    assert p == len(b)
    text = base64.b64encode(bytes(b)).decode()
    os.makedirs(dst, exist_ok=True)
    for old in glob.glob(os.path.join(dst, "c*.txt")):
        os.remove(old)
    for i in range(0, len(text), 180000):
        with open(os.path.join(dst, "c%02d.txt" % (i // 180000)), "w", newline="") as f:
            f.write(text[i:i + 180000])
    print("[SlimArms] written", dst)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
