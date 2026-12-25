"""The Gold Gale set's sound tracks (References/Haruki Senpu (Naruto) Study.md): every effect, shout and the music made in
ElevenLabs, laid on the seconds of the scenes in src/client/Meet/SenpuWalk.luau, SenpuMoves.luau, SenpuFail.luau, SenpuLeaves.luau.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_senpu_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/GoldGale/Takes, writes the .ogg files beside it. The puffs of smoke are not in these:
each one plays where it goes up (client World/Puff.luau; Puff_1..3 below).
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from functools import partial

from set_move_sound import track as mixed

# (user 2026-12-25: "just keep the theme song playing because it going off and on is weird": the music below only sets how loud
# the effects are; what is heard is the set's one theme, make_set_themes.py)
track = partial(mixed, themed=True)

ROOT = r"D:\Powerlifting Roblox Extras\Sounds\GoldGale"
# Measured: music_1 four hits from 0.5, the whole band from 6.5, stops 25.0-26.5, the great hit 27.0, then the flute's tune to 41.
#           music_2 a lonely flute to 18.5, it turns hopeful at 19.0.   music_3 builds 0-14, holds its breath, the hit at 18.5, the tune to 28.
SIGN = [0.20, 0.80, 1.20]                                              # signs_1: a hand clap each

# MANY HANDS: signs 1.12, 1.40, 1.68; plates 4.30, 4.62, 5.55 (the last a light one); lands 6.82 as the whole band comes in.
track(ROOT, "ManyHands", 9.8, [
    *[("signs_1", (at, hit), 0, (max(0, hit - 0.05), hit + 0.26), 0.01, 0.10, 1 + 0.06 * i) for i, (at, hit) in enumerate(zip((1.12, 1.40, 1.68), SIGN))],
    ("signs_2", (1.68, 0.30), -10, (0.25, 0.9), 0.02, 0.3),
    ("plate_1", (4.30, 1.30), 0, (1.0, 3.0), 0.05, 0.5), ("plate_2", (4.62, 1.40), 1, (1.15, 3.0), 0.05, 0.5),
    ("plate_3", (5.55, 1.20), -5, (1.0, 2.4), 0.05, 0.4, 1.12),
    ("gale_2", (6.42, 0.10), -12, (0, 1.2), 0.02, 0.5),
    ("land_2", (6.82, 0.45), 3, (0.3, 2.4), 0.02, 0.7),
], "music_1", [(0.32, (0.0, 9.45), 2, 0.05, 0.6)], duck=2.0)

# Under the bar in a puff: the music's great hit.
track(ROOT, "GaleArrive", 2.8, [("land_1", (0.38, 0.35), -6, (0.25, 1.4), 0.02, 0.4)], "music_1", [(0.0, (27.0 - 0.38, 29.4), 0, 0.03, 0.9)])

# THE WHOLE GALE (user 2026-12-25: "also too long", 4.9 s now): the ball lights 0.50, all hands 0.85, gold 1.05, over the head 2.00,
# the leap 2.60, the slam 3.04.
track(ROOT, "TheWholeGale", 5.9, [
    ("ball_1", 0.46, 2, (0.0, 0.9), 0.08, 0.3), ("ball_2", 0.80, -5, (1.9, 4.1), 0.3, 0.10),
    ("gale_2", (1.07, 0.10), -4, (0, 1.9), 0, 0.5), ("signs_2", (2.00, 2.60), -8, (2.0, 2.8), 0.3, 0.2),
    ("shout_4", (2.57, 0.25), 4, (0.05, 1.3), 0.02, 0.3),
    ("gale_1", (3.04, 0.03), 3, (0, 2.8), 0, 1.2), ("land_2", (3.04, 0.45), 4, (0.40, 2.6), 0.0, 0.8),
], "music_3", [(0.0, (10.95, 13.95), 2, 0.3, 0.06), (3.04, (18.5, 21.3), 3, 0.0, 1.0)])

# CARRIED TO THE DOOR: on their shoulders at 0.92; the ride is as long as the way is, so only its start is in here.
track(ROOT, "GaleLeave", 5.0, [
    ("shout_2", (0.84, 0.30), 1, (0.1, 1.6), 0.02, 0.3), ("laugh_1", 2.0, 1, (0.0, 1.9), 0.05, 0.4),
], "music_1", [(0.1, (26.15, 31.0), 2, 0.05, 0.8)], duck=3.0)

# AFTER A MISS: knees 0.36, the fist 0.86, the scream 0.98-2.00, the headband pulled tight 2.48, the smoke bomb 3.10.
track(ROOT, "GaleRage", 5.2, [
    ("land_1", (0.35, 0.35), -7, (0.25, 1.0), 0.02, 0.3),
    ("land_2", (0.86, 0.45), 4, (0.3, 2.4), 0.02, 0.8), ("shout_3", (1.06, 0.20), 5, (0.0, 1.35), 0.02, 0.30),
    ("gale_2", (1.06, 0.10), -12, (0, 1.3), 0.1, 0.4),
    ("signs_1", (2.48, SIGN[0]), 1, (0.15, 0.5), 0.0, 0.12, 0.85),
], "music_2", [(0.0, (1.0, 1.8), -5, 0.2, 0.2), (1.8, (17.95, 21.2), 2, 0.3, 0.9)], duck=5.0)

# ONE MORE TIME (the miss itself): the wind gutters; the bar leaves the hands at 3.20 (soundOut), and only the flute is left.
track(ROOT, "GaleFail", 7.4, [
    ("gale_2", 0.6, -10, (0.6, 3.1), 0.6, 0.15), ("ball_2", 1.0, -14, (0.5, 2.6), 0.6, 0.12, 0.8),
    ("land_2", (3.22, 0.45), 0, (0.35, 2.4), 0.0, 0.8, 0.85),
], "music_2", [(3.45, (0.6, 4.4), 1, 0.2, 1.2)])

# The puffs, each on its own: short, the hit at once.
for i, take in enumerate(("poof_1", "poof_2", "poof_3")):
    track(ROOT, f"Puff_{i + 1}", 1.3, [(take, (0.03, 0.05), 0, (0, 1.25), 0, 0.4)], "music_1", [])
