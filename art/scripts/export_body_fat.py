"""Pack the muscle body's FAT offsets (art/scripts/make_body_fat_01.py -> fat01.npz) for the game (MuscleBody.luau).

    python art/scripts/export_body_fat.py <fat01.npz> src/server/Economy/MuscleBodyDataFat

Format MBF1 (little endian, Roblox axes (x, y, z) = (-bx, bz, by), studs, the plain 59 kg body's space, FULL fat):
    "MBF1", u16 parts, u8 joints
    per joint: u8 name length, name, f32 x3 (how far the joint moves at full fat)
    per part:  u8 name length, name, u32 points (must equal the MBD2 part's), points x3 i16 (offset, 1/2000 stud),
               points x3 i8 (change of the shading direction x 127, plain body -> full fat)
The joints: the fat arms hang ARM_OUT wider below the shoulder (make_body_fat_01.py), so the elbow and wrist move out
with them (the shoulder a little), keeping each rigid arm piece turning about its own joint.
The points are the FULL-DETAIL body's (art/exports/muscle_body_full/lean.bin.xz). So write to a scratch folder, then
thin everything together:  python art/scripts/slim_muscle_body.py <that folder>   (2026-12-09; it writes the game's
MuscleBodyDataFat).
"""
import base64
import glob
import lzma
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
LEAN = os.path.join(ROOT, "art", "exports", "muscle_body_full", "lean.bin.xz")
Q = 2000.0
ARM_OUT = 0.14          # (as make_body_fat_01.py)


def rbx(a):
    a = np.atleast_2d(a)
    return np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)


def ss(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def read_mbd2(path):
    with lzma.open(path) as f:
        b = f.read()
    assert b[:4] == b"MBD2"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p = 7
    joints = {}
    for _ in range(n_joints):
        L = b[p]
        joints[b[p + 1:p + 1 + L].decode()] = np.array(struct.unpack_from("<3f", b, p + 1 + L))
        p += 1 + L + 12
    p += 12
    kc = {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}
    parts = {}
    for _ in range(n_parts):
        L = b[p]
        name = b[p + 1:p + 1 + L].decode()
        p += 1 + L
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        p += 21 + (12 if kind == 3 else 48 if kind == 4 else 0)
        T = np.frombuffer(b, "<u2", nt * 3, p).reshape(-1, 3).astype(int)
        p += nt * 6
        key0 = np.frombuffer(b, "<i2", nv * 3, p).reshape(-1, 3) / Q + org
        p += kc[kind] * nv * 9
        parts[name] = (kind, key0, T)
    assert p == len(b)
    return joints, parts


def vnormals(X, T):
    n = np.cross(X[T[:, 1]] - X[T[:, 0]], X[T[:, 2]] - X[T[:, 0]])
    N = np.zeros_like(X)
    for k in range(3):
        np.add.at(N, T[:, k], n)
    return N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]


def main(src, folder):
    fat = np.load(src)
    joints, parts = read_mbd2(LEAN)
    buf = bytearray(b"MBF1")
    names = [n for n, (kind, _, _) in parts.items() if kind not in (3, 4)]
    arm_joints = [j for j in joints if j.endswith(("Shoulder", "Elbow", "Wrist"))]
    buf += struct.pack("<HB", len(names), len(arm_joints))
    for j in arm_joints:
        x, y, z = joints[j]
        off = np.array([np.sign(x) * ARM_OUT * float(ss(4.45, 3.85, y)), 0.0, 0.0])   # (Roblox x out, y up)
        nb = j.encode()
        buf += struct.pack("<B", len(nb)) + nb + struct.pack("<3f", *off)
        print("joint %-14s moves %.3f" % (j, off[0]))
    worst = 0.0
    for n in names:
        kind, X0, T = parts[n]
        D = rbx(fat[n + "_D"])
        assert len(D) == len(X0), (n, len(D), len(X0))
        q = np.round(D * Q)
        assert np.abs(q).max() < 32767
        worst = max(worst, float(np.abs(D).max()))
        dN = vnormals(X0 + D, T) - vnormals(X0, T)
        nb = n.encode()
        buf += struct.pack("<B", len(nb)) + nb + struct.pack("<I", len(D))
        buf += q.astype("<i2").tobytes()
        buf += np.clip(np.round(dN * 127), -127, 127).astype("i1").tobytes()
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "c*.txt")):
        os.remove(old)
    b = base64.b64encode(bytes(buf)).decode()
    size = 180000
    for i in range(0, len(b), size):
        open(os.path.join(folder, "c%02d.txt" % (i // size)), "w").write(b[i:i + size])
    print("[FatExport] %d parts, biggest move %.3f studs, %.2f MB -> %d chunks in %s"
          % (len(names), worst, len(buf) / 1e6, (len(b) + size - 1) // size, folder))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
