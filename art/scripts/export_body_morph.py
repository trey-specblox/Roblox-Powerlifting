"""Pack the muscle body's key shapes for LIVE GROWTH in Roblox (user 2026-12-05: "Live growth").

Every build of art/scripts/build_muscle_pieces_01.py has the SAME points in the same order (only their places
change with the stats), so the game can blend them: the server mixes the 27 key shapes on a 3 x 3 x 3 grid of
(squat, deadlift, bench) = (0, 0.5, 1) with trilinear weights, builds each body part as an EditableMesh and turns
it into a MeshPart. One method for every part, so coincident seam points blend identically and seams stay closed.

Run inside Blender, once per key build, to dump its parts:
    blender -b <key>.blend --python art/scripts/export_body_morph.py -- dump <out.npz>
Then pack the dumps (any Python with numpy, e.g. Blender's) and cut the result into Rojo text files:
    blender -b --python art/scripts/export_body_morph.py -- pack <dir with g<sq>_<dl>_<bn>.npz> <out.bin>
    blender -b --python art/scripts/export_body_morph.py -- chunks <out.bin> src/server/Economy/MuscleBodyData
The key builds: PIECES_CUTS=1 PIECES_FORE_CUTS=2 build_muscle_pieces_01.py at (squat, deadlift, bench) in {0, 0.5, 1}.

Format: see pack() (MBD2).
"""
import struct
import sys

import numpy as np

PARTS = ["UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm", "LeftLowerArm", "RightLowerArm",
         "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot",
         "LeftHand", "RightHand"]
SRC = {"LeftHand": "FistLeft", "RightHand": "FistRight"}      # (the game's hand parts are the build's fists)
# what each part's shape depends on (measured 2026-12-05, art: dep.py): 0 = squat, deadlift and bench (27 keys,
# trilinear); 1 = the arms stat (deadlift + bench) / 2 only (5 keys); 2 = squat only (3 keys). Parts that share a
# seam give identical results there (their seam points are equal in every key)
KIND = {"UpperTorso": 0, "LowerTorso": 0, "LeftUpperLeg": 0, "RightUpperLeg": 0,
        "LeftUpperArm": 1, "RightUpperArm": 1, "LeftLowerArm": 1, "RightLowerArm": 1, "LeftHand": 1, "RightHand": 1,
        "LeftLowerLeg": 2, "RightLowerLeg": 2, "LeftFoot": 2, "RightFoot": 2}
LV = ["0", "0.5", "1"]
KEYS = {0: [(a, b, c) for a in LV for b in LV for c in LV],
        1: [("0", "0", "0"), ("0", "0", "0.5"), ("0", "0", "1"), ("0", "0.5", "1"), ("0", "1", "1")],
        2: [("0", "0", "0"), ("0.5", "0", "0"), ("1", "0", "0")]}
# the R15 joints (bone heads; the neck is the upper torso's top) and the root node (the HumanoidRootPart's centre)
JOINTS = {"Root": ("LowerTorso", "head"), "Waist": ("UpperTorso", "head"), "Neck": ("UpperTorso", "tail")}
for _s in ("Left", "Right"):
    for _j, _b in (("Shoulder", "UpperArm"), ("Elbow", "LowerArm"), ("Wrist", "Hand"), ("Hip", "UpperLeg"),
                   ("Knee", "LowerLeg"), ("Ankle", "Foot")):
        JOINTS[_s + _j] = (_s + _b, "head")
Q = 2000.0          # 1/2000 stud steps: +-16 studs from each part's centre


def dump(out):
    import bpy
    d = {}
    for n in PARTS:
        o = bpy.data.objects["Skinny_" + SRC.get(n, n)]
        me = o.data
        mw = np.array(o.matrix_world)
        co = np.array([v.co[:] for v in me.vertices]) @ mw[:3, :3].T + mw[:3, 3]
        nrm = np.zeros((len(me.vertices), 3))
        cn = me.corner_normals
        for li, lp in enumerate(me.loops):
            nrm[lp.vertex_index] = cn[li].vector[:]
        nrm = nrm @ mw[:3, :3].T
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
        me.calc_loop_triangles()
        d[n + "_P"] = co
        d[n + "_N"] = nrm
        d[n + "_T"] = np.array([t.vertices[:] for t in me.loop_triangles], dtype=np.int32)
    rig = bpy.data.objects["SkinnyRig"]
    for jn, (bn, end) in JOINTS.items():
        b = rig.data.bones[bn]
        d["J_" + jn] = np.array((rig.matrix_world @ (b.head_local if end == "head" else b.tail_local))[:])
    d["J__RootNode"] = np.array((rig.matrix_world @ rig.data.bones["HumanoidRootNode"].head_local)[:])
    np.savez(out, **d)
    print("[MorphExport] dumped", out)


def rbx(a):
    a = np.atleast_2d(a)
    return np.stack([-a[:, 0], a[:, 2], a[:, 1]], 1)


def pack(src, out):
    """MBD2 (little endian, Roblox axes (x, y, z) = (-bx, bz, by), studs):
    "MBD2", u16 parts, u8 joints, per joint: u8 name length, name, f32 x3 (world); f32 x3 root node
    per part: u8 name length, name, u8 kind, u32 points, u32 triangles, f32 x3 origin (centre of key 0's bounds),
              triangles x3 u16 (key 0's triangulation), per key (27 / 5 / 3 in KEYS order):
              points x3 i16 (position - origin, 1/2000 stud), points x3 i8 (normal x 127)"""
    cache = {}

    def load(k):
        if k not in cache:
            cache[k] = np.load("%s/g%s_%s_%s.npz" % (src, *k))
        return cache[k]
    base = load(("0", "0", "0"))
    buf = bytearray(b"MBD2")
    buf += struct.pack("<H", len(PARTS))
    jn = [k for k in base.files if k.startswith("J_") and k != "J__RootNode"]
    buf += struct.pack("<B", len(jn))
    for k in jn:
        nm = k[2:].encode()
        buf += struct.pack("<B", len(nm)) + nm + struct.pack("<3f", *rbx(base[k])[0])
    buf += struct.pack("<3f", *rbx(base["J__RootNode"])[0])
    worst = 0.0
    for n in PARTS:
        kind = KIND[n]
        P0 = rbx(base[n + "_P"])
        T = base[n + "_T"]
        org = (P0.min(0) + P0.max(0)) / 2
        nv, nt = len(P0), len(T)
        assert nv < 65536
        nb = n.encode()
        buf += struct.pack("<B", len(nb)) + nb + struct.pack("<BII", kind, nv, nt) + struct.pack("<3f", *org)
        buf += T.astype("<u2").tobytes()
        for k in KEYS[kind]:
            d = load(k)
            assert d[n + "_P"].shape == base[n + "_P"].shape, (n, k)
            P = rbx(d[n + "_P"]) - org
            q = np.round(P * Q)
            assert np.abs(q).max() < 32767, n
            worst = max(worst, float(np.abs(q / Q - P).max()))
            buf += q.astype("<i2").tobytes()
            buf += np.clip(np.round(rbx(d[n + "_N"]) * 127), -127, 127).astype("i1").tobytes()
    open(out, "wb").write(bytes(buf))
    print("[MorphExport] packed %d parts -> %s (%.2f MB, rounding %.4f studs)" % (len(PARTS), out, len(buf) / 1e6, worst))


def chunks(binfile, folder, size=180000):
    """The packed file as base64 text files of at most `size` characters (StringValues hold 200,000), for Rojo."""
    import base64
    import glob
    import os
    os.makedirs(folder, exist_ok=True)
    for old in glob.glob(os.path.join(folder, "c*.txt")):
        os.remove(old)
    b = base64.b64encode(open(binfile, "rb").read()).decode()
    for i in range(0, len(b), size):
        open(os.path.join(folder, "c%02d.txt" % (i // size)), "w").write(b[i:i + size])
    print("[MorphExport] %d characters in %d chunks -> %s" % (len(b), (len(b) + size - 1) // size, folder))


argv = sys.argv[sys.argv.index("--") + 1:]
if argv[0] == "dump":
    dump(argv[1])
elif argv[0] == "pack":
    pack(argv[1], argv[2])
elif argv[0] == "chunks":
    chunks(argv[1], argv[2])
