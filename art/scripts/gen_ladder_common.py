"""Shared helpers for the generated-avatar ladder (2026-12-03).

Reads the OBJ part meshes that Studio exported (AssetService:CreateEditableMeshAsync -> local receiver,
D:\\ClaudeScratch\\genmesh\\obj\\<Body>__<Part>.obj, Roblox coordinates, mesh-local studs) plus the part sizes /
CFrames saved in art/previews/GeneratedLadder01/*.json, and assembles each body.

Coordinates: everything is worked in Roblox axes (Y up, character faces -Z, character's left = -X) and only
converted to Blender (Z up, faces -Y) at the very end with rbx_to_blender: (x, y, z) -> (-x, z, y).
"""
import json, os
import numpy as np

OBJ_DIR = r"D:\ClaudeScratch\genmesh\obj"
REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
JSON_DIR = os.path.join(REPO, "art", "previews", "GeneratedLadder01")

BODIES = ["Novice", "Strong", "High", "Top", "FatUntrained", "FatStrong"]
JSON_NAME = {"Novice": "Ladder Novice", "Strong": "Ladder Strong", "High": "Ladder High", "Top": "Ladder Top",
             "FatUntrained": "Ladder Fat Untrained", "FatStrong": "Ladder Fat Strong"}
PARTS = ["UpperTorso", "LowerTorso", "Head",
         "LeftUpperArm", "LeftLowerArm", "LeftHand", "RightUpperArm", "RightLowerArm", "RightHand",
         "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot"]


def load_json():
    d = {}
    for fn in ("ladder01_assets.json", "ladder01_fat_assets.json"):
        with open(os.path.join(JSON_DIR, fn), encoding="utf-8") as f:
            d.update(json.load(f))
    return d


def read_obj(path):
    vs, fs = [], []
    with open(path) as f:
        for line in f:
            if line.startswith("v "):
                vs.append([float(x) for x in line.split()[1:4]])
            elif line.startswith("f "):
                fs.append([int(x) - 1 for x in line.split()[1:]])
    return np.array(vs, dtype=np.float64), fs


def weld(vs, fs, tol=1e-5):
    """Merge duplicate vertices (EditableMesh splits them at UV seams)."""
    key = np.round(vs / tol).astype(np.int64)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1)
    nv = vs[first]
    nf = []
    for f in fs:
        g = [int(inv[i]) for i in f]
        if len(set(g)) == len(g):
            nf.append(g)
    return nv, nf


def boundary_loops(nv, fs):
    """Return list of loops (vertex index lists) made of edges used by exactly one face."""
    from collections import defaultdict
    cnt = defaultdict(int)
    for f in fs:
        for i in range(len(f)):
            a, b = f[i], f[(i + 1) % len(f)]
            cnt[(min(a, b), max(a, b))] += 1
    adj = defaultdict(list)
    for (a, b), c in cnt.items():
        if c == 1:
            adj[a].append(b); adj[b].append(a)
    seen, loops = set(), []
    for s in list(adj):
        if s in seen:
            continue
        loop, cur, prev = [s], s, None
        seen.add(s)
        while True:
            nxt = [n for n in adj[cur] if n != prev and n not in seen]
            if not nxt:
                break
            prev, cur = cur, nxt[0]
            seen.add(cur); loop.append(cur)
        loops.append(loop)
    return loops


def loop_info(nv, loop):
    p = nv[loop]
    c = p.mean(axis=0)
    per = float(np.linalg.norm(np.roll(p, -1, axis=0) - p, axis=1).sum())
    return {"c": c, "per": per, "n": len(loop), "idx": loop}


def rbx_to_blender(p):
    p = np.asarray(p)
    return np.stack([-p[..., 0], p[..., 2], p[..., 1]], axis=-1)
