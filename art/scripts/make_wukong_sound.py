"""The Cloud King set's sound tracks (References/Sun Wukong Study.md): every effect, shout and the music made in ElevenLabs, laid
on the seconds of the scenes in src/client/Meet/WukongWalk.luau, WukongMoves.luau, WukongFail.luau, WukongLeaves.luau.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_wukong_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/CloudKing/Takes, writes the .ogg files beside it.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from functools import partial

from set_move_sound import track as mixed

# (user 2026-12-25: "just keep the theme song playing because it going off and on is weird": the music below only sets how loud
# the effects are; what is heard is the set's one theme, make_set_themes.py)
track = partial(mixed, themed=True)

ROOT = r"D:\Powerlifting Roblox Extras\Sounds\CloudKing"
# Measured: music_1 the band from 0, stops 6.4, silent to 11.4, the hit and the tune 11.5-35.5.
#           music_2 heartbeat to 5.9, a hit at 6.0, holds its breath 11.6-12.4, the great theme 12.5-36.
#           music_3 one lonely erhu 3.5-9, growls 9-15, the fury 17.0-28.
# scream_2: 0.25-1.8, 2.5-4.0, 4.5-6.5.  scream_1: 0.25-2.0, 2.85-5.0.  whoop_1: 0.2-3.2 and laughs 3.4-6.4.
# rage_2: 0.2-1.3, 1.5-3.0, 3.6-5.0.  strike_1: "HAAH" 0.05-0.35, "TCH" 1.0-1.5, "ARGH" 3.8-4.4.

# ONE LEAP: the cloud 0.40-0.80, off 1.00-2.25, the flight 2.85, leap 4.80, thrown 5.42, slams 5.85, lands 6.20, the fist 8.25.
track(ROOT, "OneLeap", 9.8, [
    ("cloud_2", (0.72, 1.32), -7, (0.5, 2.6), 0.15, 0.4), ("cloud_1", (1.45, 0.73), -2, (0.2, 2.4), 0.1, 0.5),
    ("cloud_1", (3.35, 0.73), -3, (0.2, 2.6), 0.1, 0.5, 0.9), ("whoop_1", (3.05, 0.25), 2, (0.1, 1.75), 0.03, 0.25),
    ("staff_1", 4.86, -5, (0.0, 0.85), 0.05, 0.12), ("strike_1", (5.40, 0.10), 4, (0.0, 0.7), 0.0, 0.2),
    ("slam_1", (5.85, 0.06), 5, (0.0, 4.0), 0.0, 1.2), ("mountain_1", (5.85, 0.30), -7, (0.1, 2.2), 0.0, 0.9),
    ("slam_2", (6.22, 0.06), -10, (0.0, 1.2), 0.0, 0.5, 0.8), ("snap_1", (8.25, 0.34), -3, (0.25, 0.7), 0.0, 0.2, 1.1),
], "music_1", [(0.10, (0.35, 5.95), 1, 0.04, 0.12), (5.85, (11.48, 15.4), 2, 0.0, 0.8)], duck=2.5)

# Under the bar: the curl shuts and opens, a foot through the floor.
track(ROOT, "CloudArrive", 2.8, [("snap_2", (0.10, 0.30), 0, (0.05, 0.9), 0.02, 0.2), ("slam_2", (0.37, 0.06), -6, (0.0, 1.4), 0.0, 0.6, 0.85)],
      "music_1", [(0.0, (11.10, 13.9), 0, 0.03, 0.9)])

# THE KING WAKES (user 2026-12-25: one shout, the last one): arms crossed 0.95, the yell 1.55-4.1, the fist up 3.00, the slabs drop
# 4.35-4.65; then CloudLeave takes them.
track(ROOT, "TheKingWakes", 6.4, [
    ("tremble_1", 0.0, -4, (1.2, 3.1), 0.4, 0.25),
    ("aura_1", (1.55, 0.24), 4, (0.1, 3.6), 0.0, 1.0, 0.8), ("aura_2", (1.60, 0.20), 0, (0.1, 3.4), 0.05, 1.2, 0.9),
    ("bolt_2", (1.85, 0.40), -6, (0.2, 3.0), 0.1, 0.8), ("crack_1", (1.60, 1.4), -9, (1.3, 3.2), 0.05, 0.8),
    ("scream_2", (1.55, 4.45), 6, (4.35, 6.72), 0.02, 0.25, 0.97),
    ("roar_2", (2.00, 0.15), 1, (0.0, 2.6), 0.05, 0.8, 0.85), ("mountain_1", (1.55, 0.40), 0, (0.1, 3.2), 0.0, 1.4),
    ("strike_1", (2.97, 0.10), 5, (0.0, 0.7), 0.0, 0.2), ("slam_1", (3.10, 0.06), -5, (0.0, 1.6), 0.0, 0.8, 0.8),
    ("mountain_2", (4.62, 1.05), -7, (0.9, 2.6), 0.0, 1.0),
], "music_2", [(0.0, (12.48, 18.9), 2, 0.3, 1.4)], duck=4.0)

# After a good lift: two fingers to the brow 0.30, gone 0.62 in a curl of cloud, there again 1.15.
track(ROOT, "CloudLeave", 2.4, [
    ("snap_1", (0.62, 0.34), 1, (0.25, 0.9), 0.0, 0.25, 1.1), ("cloud_1", (0.66, 0.73), -8, (0.5, 1.6), 0.05, 0.4, 1.15),
    ("slam_2", (1.18, 0.06), -12, (0.0, 0.8), 0.0, 0.4, 0.9),
], "music_1", [(0.0, (24.0, 26.4), 1, 0.05, 0.4)], duck=3.0)

# After a miss (user 2026-12-25: one shout; it is in MountainFail): stamps 0.85 1.25 1.65, gone 1.96, a "tch" at the waiting spot.
track(ROOT, "KingRage", 4.2, [
    ("slam_2", (0.85, 0.06), -4, (0.0, 0.7), 0.0, 0.3, 0.7), ("slam_2", (1.25, 0.06), -4, (0.0, 0.7), 0.0, 0.3, 0.72), ("slam_2", (1.65, 0.06), -3, (0.0, 0.7), 0.0, 0.3, 0.7),
    ("strike_1", (3.00, 1.10), 1, (0.9, 1.7), 0.02, 0.15),
], "music_3", [(0.0, (17.0, 21.2), 1, 0.02, 0.6)], duck=5.0)

# UNDER THE MOUNTAIN: down on them at 3.95 (= soundOut; the scene starts at 3.05), the threads 4.75 5.15 5.45, it bursts 5.80 on the scream.
track(ROOT, "MountainFail", 7.8, [
    ("tremble_1", 2.9, -5, (0.0, 1.2), 0.25, 0.2), ("cloud_1", (3.85, 0.73), -1, (0.1, 0.9), 0.1, 0.1, 0.7),
    ("mountain_1", (3.95, 0.24), 6, (0.05, 3.0), 0.0, 1.6), ("slam_1", (3.95, 0.06), -4, (0.0, 1.2), 0.0, 0.6, 0.6),
    ("crack_1", (4.75, 0.70), -2, (0.6, 1.75), 0.03, 0.15), ("crack_1", (5.45, 1.90), 1, (1.3, 2.25), 0.05, 0.1),
    ("crack_2", (5.80, 5.55), 5, (5.35, 8.0), 0.0, 1.0), ("rage_2", (5.86, 3.75), 6, (3.45, 5.1), 0.02, 0.2, 0.92),
    ("aura_1", (5.86, 0.24), -4, (0.1, 2.0), 0.0, 0.7),
], "music_3", [(3.95, (4.0, 6.0), -3, 0.5, 0.35), (5.80, (17.0, 18.8), 1, 0.0, 0.8)])

# The spotters: flat, with a rubbery wobble; and up again (client Meet/SpotterSquash).
track(ROOT, "SpotterSquash", 1.0, [("squash_1", 0.0, 2, (0.12, 0.40), 0.0, 0.08), ("squash_1", 0.24, -2, (1.58, 2.25), 0.02, 0.2)], "music_1", [])
track(ROOT, "SpotterPop", 0.5, [("pop_1", 0.0, 2, (0.0, 0.46), 0.0, 0.08)], "music_1", [])

# The curl of cloud on its own, where it shuts (client Meet/WukongKit.snap).
track(ROOT, "CloudSnap", 1.0, [("snap_2", (0.12, 0.30), 0, (0.1, 0.9), 0.02, 0.2)], "music_1", [])
