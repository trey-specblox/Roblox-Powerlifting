"""The Last Eclipse set's sound tracks (References/Ryo Tachi (Ichigo) Study.md): every effect and the music made in ElevenLabs,
laid on the seconds of the scenes in src/client/Meet/EclipseMoves.luau, EclipseWalk.luau and EclipseFail.luau.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_eclipse_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/LastEclipse/Takes, writes the .ogg files beside it.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from functools import partial

from set_move_sound import track as mixed

# (user 2026-12-25: "just keep the theme song playing because it going off and on is weird": the music below only sets how loud
# the effects are; what is heard is the set's one theme, make_set_themes.py)
track = partial(mixed, themed=True)

ROOT = r"D:\Powerlifting Roblox Extras\Sounds\LastEclipse"
# The music (Takes/music_1), measured: a lonely piano from 0 to 20 (its notes at 1.67, 6.67, 8.34, 13.34), strings and choir swell
# from 20, the one great hit at 26.58, and it stops dead at 40.2.
HIT, STOP = 26.58, 40.2

# THE LAST ECLIPSE: light 1.05, the black goes up 2.0, sinks 2.75, blade 3.75, raised 4.7, the cut 5.62, breaks 7.15, over 9.4.
track(ROOT, "TheLastEclipse", 10.4, [
    ("beam_1", (1.55, 1.0), -7, (0.1, 1.9), 0.1, 0.5),
    ("tear_1", (2.12, 0.30), 0, (0, 2.2), 0, 0.6),
    *[("rise_1", (2.60 + i * 0.14, 0.35), -11 + (i % 2), (0, 1.1), 0, 0.3, 0.92 + 0.05 * i) for i in range(6)],
    ("form_1", 3.75, -6, (0.1, 1.2), 0.05, 0.3) if (pathlib.Path(ROOT) / "Takes" / "form_1.mp3").exists() else ("form_2", (4.05, 0.40), -6, (0.1, 1.2), 0.05, 0.3),
    ("tear_2", (4.85, 0.6), -12, (0.2, 1.5), 0.2, 0.5, 1.15),
    ("cut_1", (5.66, 0.50), 3, (0, 4.0), 0, 1.5), ("cut_3", (5.78, 0.35), -5, (0.0, 1.9), 0, 0.8),
    ("break_2", (7.22, 0.95), -2, (0.75, 3.0), 0.02, 0.6), ("break_2", (7.95, 1.6), -11, (1.2, 2.9), 0.2, 0.6, 0.85),
], "music_1", [
    (0.0, (HIT - 5.62, HIT - 0.05), 4, 0.4, 0.06),               # (it swells all the way, and holds its breath as the arm falls)
    (5.74, (HIT, HIT + 1.42), 3, 0.0, 0.35),                       # the night comes down
    (7.55, (6.62, 9.40), 8, 0.02, 1.2),                           # and only the piano is left
])

# THE LONG DARK (client EclipseWalk's rise): the floor opens 0-0.5; out of the platform 1.15-3.05; the head comes up at 3.30 on
# music_2's first hit (4.06); stomps land at 5.38, 6.18 and 6.98, the last on its second hit (7.74). music_2's hits: 4.06, 7.74,
# 11.32, 14.96, 17.64.
LEAD = 0.76
track(ROOT, "DarkWalk", 8.6, [
    ("tear_2", (0.10, 0.6), -6, (0.35, 1.1), 0.05, 0.25, 1.25), ("stab_2", (0.48, 0.03), -7, (0, 1.2), 0, 0.5, 0.8),
    ("riser_2", 0.95, -7, (0.6, 3.05), 0.5, 0.12),
    ("slam_3", (3.30, 0.13), -1, (0, 2.4), 0, 0.8),
    ("stomp_1", (5.38, 0.12), -2, (0, 1.4), 0, 0.3), ("stomp_4", (6.18, 0.10), 0, (0, 1.2), 0, 0.3, 0.94), ("stomp_3", (6.98, 0.14), 2, (0, 1.4), 0, 0.3, 0.88),
], "music_2", [(0.0, (LEAD, LEAD + 8.6), 2, 0.05, 0.5)], duck=1.0)

# THE SHADOW STEP (the times are StationAnimationConfig.QuickSetups): 0 the shadow opens under the lifter, 0.36 they are up at the
# bar. DarkArrive is the first one on the music's last great hit; ShadowStep is the second one of the squat (the bar with them:
# heavier), played by the scene itself.
track(ROOT, "DarkArrive", 2.6, [
    ("tear_2", (0.06, 0.6), -5, (0.35, 1.1), 0.05, 0.25, 1.25),
    ("stab_2", (0.37, 0.03), -2, (0, 1.2), 0, 0.5), ("stomp_4", (0.38, 0.10), -3, (0, 1.2), 0, 0.4),
], "music_2", [(0.0, (17.64 - 0.37, 19.6), 0, 0.03, 0.8)])

# LEAVING (client ShadowLeaves). After a good lift: the fist up, the floor opens 0.35, gone at 1.95, home at 2.60.
track(ROOT, "ShadowLeave", 4.2, [
    ("riser_1", 0.30, -12, (1.0, 2.7), 0.3, 0.2), ("stomp_2", (0.36, 0.05), -4, (0, 1.2), 0, 0.3),
    ("tear_2", (1.55, 0.6), -7, (0.1, 1.45), 0.2, 0.2, 0.9), ("slam_2", (1.86, 0.33), -3, (0.2, 2.2), 0.02, 0.6),
    ("stab_2", (2.62, 0.03), -9, (0, 1.2), 0, 0.5, 1.1),
], "music_2", [(0.0, (11.32 - 0.36, 14.6), -1, 0.05, 1.0)])

# After a miss: it builds, the fist into the floor at 1.14 on the music's crash, the roar from 1.20, the floor gives at 3.30, gone
# at 3.66, home at 4.30.
track(ROOT, "ShadowRage", 6.0, [
    ("roar_2", (1.36, 0.46), 5, (0, 2.4), 0.02, 0.10, 0.96),
    ("slam_3", (1.14, 0.13), 2, (0, 2.4), 0, 0.8), ("break_2", (1.24, 0.95), -8, (0.75, 2.6), 0.02, 0.6),
    ("slam_4", (3.32, 0.11), 0, (0, 2.2), 0, 0.8, 0.86), ("tear_2", (3.55, 0.6), -7, (0.1, 1.45), 0.1, 0.3, 0.8),
    ("stab_2", (4.32, 0.03), -11, (0, 1.2), 0, 0.5, 0.9),
], "music_3", [(1.12, (0.0, 2.05), -5, 0.0, 0.25), (3.30, (6.0, 9.4), -4, 0.0, 1.2)], duck=5.0)

track(ROOT, "ShadowStep", 1.7, [
    ("tear_2", (0.06, 0.6), -4, (0.35, 1.1), 0.05, 0.25, 1.1),
    ("stab_2", (0.37, 0.03), 0, (0, 1.2), 0, 0.5, 0.86), ("break_2", (0.42, 0.95), -10, (0.75, 2.0), 0.02, 0.5),
], "music_1", [])

# THE DARK LETS GO: the columns stand up from 0.3, shake from 1.8; the bar leaves the hands at 3.2 (soundOut) and they break.
track(ROOT, "DarkFail", 7.4, [
    *[("rise_2", (0.75 + i * 0.32, 0.45), -9, (0, 1.3), 0, 0.4, 0.9 + 0.08 * i) for i in range(3)],
    ("tear_2", (2.7, 0.9), -10, (0.1, 1.45), 0.4, 0.1, 0.8),
    ("break_2", (3.24, 0.95), 0, (0.75, 3.0), 0.0, 0.7), ("cut_1", (3.22, 0.55), -13, (0.45, 2.0), 0.02, 0.9),
], "music_1", [
    (0.0, (HIT - 3.24, HIT - 0.05), -4, 0.3, 0.03),
    (4.0, (6.62, 9.90), 0, 0.02, 1.2),
])
