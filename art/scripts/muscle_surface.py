"""The muscle body's skin as points, for placing hands ON it (2026-12-09): any weight class, training level and fat, read
from the game's own thinned data exactly as src/server/Economy/MuscleBody.luau builds it.

    surface(kg, level) -> {part: (points, normals)}   numpy, Roblox axes, studs, y from the floor, at rest
    use_for(S, kg, level)   makes station_animations' skin tools (_skin_near, contact_out, palm_contact, lock_hand's
                            clear_of) meet this body instead of the cartoon's; LIFTER_RIG=v2 only

level = 0 untrained .. 1 fully trained (the three lifts alike); the fat follows, as MuscleBody.fatAmount.
"""
import importlib.util
import os

import numpy as np

_HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location("slim_muscle_body", os.path.join(_HERE, "slim_muscle_body.py"))
M = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(M)


def class_size(kg):
    if kg < 59:
        return np.array([max(kg, 53) / 59.0] * 3)
    m = kg / 59.0
    h, w = m ** 0.30, m ** 0.56          # (GAME_DESIGN 38.2, user 2026-12-11 "120 kg at 7.2": height m^0.30, width m^0.56; was m^0.16 / sqrt(m/h))
    return np.array([w, h, w])


def surface(kg, level):
    thick, size = max(0.0, min(1.0, (kg - 59) / 61.0)), class_size(kg)
    fat = thick * (1.0 - level)
    big = M.parse_body(M.folder_bytes(os.path.join(M.ECO, "MuscleBodyData")))[1]
    lean = M.parse_body(M.folder_bytes(os.path.join(M.ECO, "MuscleBodyDataLean")))[1]
    fats = M.parse_fat(M.folder_bytes(os.path.join(M.ECO, "MuscleBodyDataFat")))[1]
    out = {}
    for name, d in big.items():
        if d["kind"] > 2:
            continue
        grid = [0.0, 0.5, 1.0] if d["kind"] != 1 else [0.0, 0.25, 0.5, 0.75, 1.0]
        step = {0: 13, 1: 1, 2: 1}[d["kind"]]                  # (the even-levels diagonal of the 3 x 3 x 3 grid)
        i = min(len(grid) - 2, int(level * (len(grid) - 1)))
        u = level * (len(grid) - 1) - i
        P = N = 0.0
        for part, share in ((d, thick), (lean[name], 1.0 - thick)):
            for j, w in ((i, 1.0 - u), (i + 1, u)):
                if w * share > 0:
                    p, n = M.key(part, j * step)
                    P, N = P + w * share * p, N + w * share * n
        if fat > 0 and name in fats:
            P, N = P + fat * fats[name][0] / M.Q, N + fat * fats[name][1] / 127.0
        N = N / size
        out[name] = (P * size, N / np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9))
    return out


def use_for(S, kg, level, parts=("UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg",
                                 "RightLowerLeg"), hand_half=None):
    from mathutils import Vector
    from mathutils.kdtree import KDTree
    assert S.RIG == "v2", "muscle_surface is for the muscle body's rig"
    made = {}
    for name, (P, N) in surface(kg, level).items():
        if name not in parts:
            continue
        pts = [(Vector((p[0], p[1] - S.HRP_STAND_Y, p[2])), Vector(n)) for p, n in zip(P, N)]
        tree = KDTree(len(pts))
        for i, (p, _n) in enumerate(pts):
            tree.insert(p, i)
        tree.balance()
        made[name] = (tree, pts)
    S._surface = lambda build=None: made
    if hand_half is not None:
        S.HAND_HALF = hand_half
    return made
