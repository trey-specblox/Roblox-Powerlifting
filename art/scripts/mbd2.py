"""Read and write the muscle body's data sets (MBD2: src/server/Economy/MuscleBodyData*, base64 text in c*.txt).

The layout is the one MuscleBody.luau reads (and art/scripts/flatten_chest.py edits):
  "MBD2", u16 parts, u8 joints; per joint: u8 name length, name, 3 f32; then 3 f32 (the root node);
  per part: u8 name length, name, u8 kind, u32 points, u32 triangles, 3 f32 origin, [12 bytes kind 3 | 48 bytes kind 4],
  triangles (u16 x 3 each), then for each key: points (i16 x 3, / Q, + origin) and normals (i8 x 3, / 127).
Keys per kind: 0 -> 27 (the lift levels' grid), 1 -> 5, 2 -> 3, 3 -> 1, 4 -> 4.

    import mbd2
    data = mbd2.read(folder)        # {"joints": {...}, "parts": [...], "raw": bytearray}
    part = mbd2.part(data, "UpperTorso")   # {"kind", "T" (n x 3 int), "keys": [(P n x 3, N n x 3)], ...}
    mbd2.write(data, folder_out)    # puts every part's keys back and writes c*.txt
"""
import base64
import glob
import os
import struct

import numpy as np

Q = 2000.0
KEYS = {0: 27, 1: 5, 2: 3, 3: 1, 4: 4}
CHUNK = 180000


def read(folder):
    b = bytearray(base64.b64decode("".join(open(f).read() for f in sorted(glob.glob(os.path.join(folder, "c*.txt"))))))
    assert b[:4] == b"MBD2", "not an MBD2 set"
    n_parts, n_joints = struct.unpack_from("<HB", b, 4)
    p, joints = 7, {}
    for _ in range(n_joints):
        length = b[p]
        joints[b[p + 1:p + 1 + length].decode()] = np.array(struct.unpack_from("<3f", b, p + 1 + length))
        p += 13 + length
    root = np.array(struct.unpack_from("<3f", b, p))
    p += 12
    parts = []
    for _ in range(n_parts):
        length = b[p]
        name = b[p + 1:p + 1 + length].decode()
        p += 1 + length
        kind, nv, nt = struct.unpack_from("<BII", b, p)
        org = np.array(struct.unpack_from("<3f", b, p + 9))
        tri_at = p + 21 + (12 if kind == 3 else 48 if kind == 4 else 0)
        T = np.frombuffer(bytes(b[tri_at:tri_at + nt * 6]), "<u2").reshape(-1, 3).astype(int)
        p = tri_at + nt * 6
        keys = []
        for key in range(KEYS[kind]):
            at = p + key * nv * 9
            P = np.frombuffer(bytes(b[at:at + nv * 6]), "<i2").reshape(-1, 3) / Q + org
            N = np.frombuffer(bytes(b[at + nv * 6:at + nv * 9]), "i1").reshape(-1, 3) / 127.0
            keys.append([P.copy(), N.copy(), at])
        p += KEYS[kind] * nv * 9
        parts.append({"name": name, "kind": kind, "nv": nv, "T": T, "org": org, "keys": keys})
    assert p == len(b)
    return {"joints": joints, "root": root, "parts": parts, "raw": b}


def part(data, name):
    for entry in data["parts"]:
        if entry["name"] == name:
            return entry
    raise KeyError(name)


def vertex_normals(P, T):
    n = np.zeros_like(P)
    fn = np.cross(P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]])
    for i in range(3):
        np.add.at(n, T[:, i], fn)
    return n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]


def write(data, folder):
    b = data["raw"]
    for entry in data["parts"]:
        nv, org = entry["nv"], entry["org"]
        for P, N, at in entry["keys"]:
            b[at:at + nv * 6] = np.round((P - org) * Q).astype("<i2").tobytes()
            b[at + nv * 6:at + nv * 9] = np.clip(np.round(N * 127), -127, 127).astype("i1").tobytes()
    text = base64.b64encode(bytes(b)).decode()
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "c*.txt")):
        os.remove(old)
    for i in range(0, len(text), CHUNK):
        with open(os.path.join(folder, "c%02d.txt" % (i // CHUNK)), "w", newline="") as f:
            f.write(text[i:i + CHUNK])
