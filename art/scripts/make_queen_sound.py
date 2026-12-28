"""Brunhild's sound tracks (References/Brunhild Study.md): every effect made in ElevenLabs, laid on the seconds of the scenes in
src/client/Meet/QueenWalk.luau. Her music is her one theme (make_set_themes.py Brunhild).

    uv run --no-project --with numpy --with soundfile python art/scripts/make_queen_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/WarriorQueen/Takes, writes the .ogg files beside it.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from functools import partial

from set_move_sound import track as mixed

track = partial(mixed, themed=True)
ROOT = r"D:\Powerlifting Roblox Extras\Sounds\WarriorQueen"
# Measured: gate_2 fire running round to 4.35, the gate bursts open at 4.42.  drag_2 scraping 0.6-8.8.  men_3 heaves at 0.2 0.85 1.9
#           2.8 3.65 4.3.  men_2 all of them groan at 12.45-13.3.  clang_2 rolls, and is stopped at 2.80.  steps_2 a step at 0.80 2.20.

# THROUGH THE FIRE: the ring runs round 0.15-0.85, opens 0.95; her steps; the shield comes through 2.2, heave after heave; they let
# go 5.30, it rolls, and her palm stops it at 6.20.
STEPS = [1.62 + 0.485 * i for i in range(6)]
track(ROOT, "ThroughTheFire", 8.6, [
    ("gate_2", (0.95, 4.42), 1, (3.45, 6.8), 0.35, 1.0), ("flare_1", (0.95, 0.24), -7, (0.1, 1.4), 0.0, 0.6, 0.8),
    *[("steps_2", (t, 2.20), -8, (2.14, 2.50), 0.0, 0.12, 0.96 + 0.05 * (i % 2)) for i, t in enumerate(STEPS)],
    ("drag_2", 2.25, -4, (0.7, 3.75), 0.25, 0.25), ("men_3", 2.30, 0, (0.1, 3.05), 0.05, 0.1),
    ("men_2", (5.34, 12.45), 1, (12.38, 13.4), 0.02, 0.2), ("clang_2", (6.20, 2.80), 4, (1.85, 3.8), 0.12, 0.6), ("clang_1", (6.20, 3.60), 0, (3.55, 4.6), 0.0, 0.5),
    ("men_1", 6.75, -5, (0.25, 0.75), 0.05, 0.15),
], "music_1", [(0.0, (14.6, 23.0), 1, 0.05, 1.0)], duck=2.5)

# Under the bar: the petals shut and open.
track(ROOT, "FireArrive", 2.8, [("flare_2", (0.10, 0.12), 0, (0.0, 0.9), 0.0, 0.25), ("flare_3", (0.40, 0.22), 0, (0.05, 0.9), 0.0, 0.3, 0.9)], "music_1", [(0.0, (23.0, 25.8), 0, 0.03, 0.9)])

# The petals on their own (client Meet/QueenKit.bloom).
track(ROOT, "FireBloom", 1.0, [("flare_2", (0.08, 0.12), 0, (0.0, 0.9), 0.0, 0.25)], "music_1", [])

# Her stone (client Meet/QueenMoves: they bring it 0-1.2, she tosses it 2.28, catches it 3.30, gives it back 4.50, it presses them down 5.06). Her one shout, a proud battle cry (user 2026-12-25), 3.80 with the stone overhead.
track(ROOT, "TheQueensStone", 5.8, [
    ("men_3", 0.0, -1, (1.75, 3.10), 0.05, 0.2), ("drag_1", 0.0, -9, (0.3, 1.5), 0.05, 0.3),
    *[("steps_2", (t, 2.20), -7, (2.14, 2.50), 0.0, 0.12, 0.9 + 0.06 * (i % 2)) for i, t in enumerate([0.12, 0.30, 0.52, 0.70, 0.92, 1.10])],
    ("toss_2", (2.45, 1.40), -4, (0.5, 2.0), 0.15, 0.4), ("toss_3", (3.24, 1.90), -3, (1.1, 2.0), 0.35, 0.05),
    ("boom_2", (3.30, 0.02), 3, (0.0, 1.0), 0.0, 0.7), ("boom_4", (3.32, 0.15), -1, (0.0, 2.0), 0.0, 0.8),
    ("cry_1", (3.80, 0.08), 3, (0.0, 1.15), 0.0, 0.45),
    ("whoa_4", 4.42, -4, (0.15, 0.95), 0.03, 0.15), ("boom_2", (5.06, 0.02), -7, (0.0, 0.75), 0.0, 0.4), ("men_2", (5.08, 12.45), -1, (12.38, 13.15), 0.02, 0.2),
], "music_1", [])

# What comes after (client Meet/QueenCarry): they strain out with it, and it falls. The straining is cut off when it falls.
track(ROOT, "StoneStrain", 8.6, [("men_1", 0.0, 0, (0.2, 8.8), 0.1, 0.4)] + [("steps_2", (1.0 + 0.55 * i, 2.20), -9, (2.14, 2.50), 0.0, 0.12, 0.9 + 0.06 * (i % 2)) for i in range(13)], "music_1", [])
track(ROOT, "StoneDrop", 3.0, [("boom_2", (0.04, 0.02), -1, (0.0, 2.2), 0.0, 0.9), ("flare_2", (0.12, 0.12), -5, (0.0, 0.9), 0.0, 0.3), ("men_2", (0.7, 12.45), -5, (12.38, 13.4), 0.05, 0.3)], "music_1", [])

# Her way off (client Meet/QueenLeaves BeltLeave): the strap cracks 0.50 and winds, he is pulled off his feet 0.70, lands on her shoulder 1.16, and complains.
track(ROOT, "BeltLeave", 3.9, [
    ("whip_3", (0.50, 0.76), -3, (0.40, 1.0), 0.15, 0.1), ("whip_1", (0.59, 1.22), -5, (1.14, 1.4), 0.0, 0.08), ("whip_1", (0.67, 1.22), -7, (1.14, 1.4), 0.0, 0.08, 1.1),
    ("slung_4", (0.68, 0.33), 2, (0.24, 0.80), 0.0, 0.12), ("boom_2", (1.16, 0.02), -11, (0.0, 0.5), 0.0, 0.3), ("slung_4", (1.36, 5.35), 0, (5.2, 7.75), 0.02, 0.2),
], "music_1", [])
# She lets him down where she waits (seatHim; it starts as he sits, 0.50): a bump, and he starts again 0.60 later.
track(ROOT, "BeltSit", 3.2, [("boom_2", (0.02, 0.02), -10, (0.0, 0.5), 0.0, 0.3), ("whip_4", (0.10, 1.02), -12, (0.95, 1.2), 0.0, 0.08), ("slung_2", (0.60, 7.42), 0, (7.3, 9.4), 0.02, 0.3)], "music_1", [])

# Her miss (client Meet/QueenFail): the bar leaves her hands at 2.00. The fire flares and is out 1.90, open 2.36, a yawn 2.52, the men come
# running 2.2-3.3, she goes back against the shield 3.1, they catch it, it is on the floor 4.00.
track(ROOT, "FireFail", 4.7, [
    ("dies_2", (1.92, 0.35), 0, (0.05, 3.0), 0.1, 1.2), ("yawn_3", (2.66, 1.55), 7, (0.7, 3.3), 0.25, 0.3),
    *[("steps_2", (t, 2.20), -7, (2.14, 2.50), 0.0, 0.12, 0.94 + 0.06 * (i % 3)) for i, t in enumerate([2.24, 2.36, 2.50, 2.60, 2.74, 2.86, 2.98, 3.12])],
    ("whoa_4", 3.36, -3, (0.15, 0.95), 0.03, 0.15), ("clang_1", (4.02, 3.70), -1, (3.66, 4.6), 0.0, 0.45), ("boom_2", (4.00, 0.02), -7, (0.0, 0.7), 0.0, 0.4),
    ("men_2", (4.05, 12.45), -6, (12.38, 13.0), 0.02, 0.2),
], "music_1", [])
# On her shield: up over their heads by 0.60, little steps, and she snores. (She is there after 3.6, awake 4.1: the second snore stops short.)
track(ROOT, "ShieldLeave", 4.3, [
    ("men_3", (0.08, 0.85), 1, (0.75, 1.75), 0.03, 0.2),
    *[("steps_2", (0.55 + 0.155 * i, 2.20), -10, (2.14, 2.50), 0.0, 0.12, 0.92 + 0.07 * (i % 3)) for i in range(20)],
    ("snore_2", (0.75, 0.30), 8, (0.25, 2.2), 0.1, 0.2), ("snore_2", (2.75, 5.10), 8, (5.05, 6.42), 0.1, 0.06),
], "music_1", [])
# Down where she waits: the edge of it on the floor, and they let go.
track(ROOT, "ShieldDown", 1.6, [("clang_1", (0.03, 3.70), -4, (3.66, 4.6), 0.0, 0.45), ("boom_2", (0.02, 0.02), -9, (0.0, 0.6), 0.0, 0.35), ("men_2", (0.12, 12.45), -6, (12.38, 13.0), 0.02, 0.2)], "music_1", [])

# What rises round her as she drives a weight up, one for each dress (client World/QueenPowers): each swells to 0.60 and dies away.
track(ROOT, "PowerSquat", 1.5, [("pow_bloom_2", (0.60, 0.82), 4, (0.20, 1.70), 0.10, 0.5)], "music_1", [])
track(ROOT, "PowerBench", 1.5, [("pow_lights_2", (0.60, 0.55), 2, (0.0, 1.45), 0.10, 0.6)], "music_1", [])
track(ROOT, "PowerDeadlift", 1.5, [("pow_plumes_4", (0.60, 0.70), 0, (0.12, 1.60), 0.10, 0.5)], "music_1", [])
