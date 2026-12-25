"""The Full Volume set's sound tracks (References/Full Volume Set Design.md): every effect and the music made in ElevenLabs,
laid on the seconds of the scenes in src/client/Meet/DrumMoves.luau, DrumWalk.luau and DrumFail.luau.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_drum_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/FullVolume/Takes, writes the .ogg files beside it.
"""
import pathlib
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from set_move_sound import RATE, read, track

ROOT = r"D:\Powerlifting Roblox Extras\Sounds\FullVolume"
TAKES = pathlib.Path(ROOT) / "Takes"
# The music (Takes/music_1): 125 beats a minute from its very first sample (measured): a beat 0.48 s, a bar 1.92 s. Snares and a
# filtered bass creep up from 0; the whole band from BAND; the last blow ends at 26.8.
BEAT, BAR, BAND = 0.48, 1.92, 15.36

# Made from it: as slow as the walk (a step every half second), and a tape that is stopped with a finger.
song = read(TAKES / "music_1.mp3", stereo=True)


def write(name, x):
    sf.write(TAKES / f"{name}.wav", x, RATE)
    (TAKES / f"{name}.mp3").write_bytes((TAKES / f"{name}.wav").read_bytes())  # (`track` asks for .mp3; the reader looks at the contents)
    (TAKES / f"{name}.wav").unlink()


def at_speed(x, places):
    return np.stack([np.interp(places, np.arange(len(x)), x[:, k]) for k in range(2)], axis=1)


SLOW = BEAT / 0.5
write("walk_music", at_speed(song, np.arange(0, len(song), SLOW)))
STOP = 0.95
u = np.linspace(0, 1, int(STOP * RATE))
place = BAND + BAR * 3 + np.cumsum((1 - u) ** 1.4) / RATE
write("stop_music", at_speed(song, place * RATE) * (1 - u[:, None] ** 6))

# THE WHOLE KIT: beats of 0.48 s; stamps 1 and 2, the clap 4, the drums from 5, cymbals 8, the spin to 5.0, the leap 6.02, the blow 6.72.
hits = [("tom_1", 0.18, 2.40, 0.92), ("tom_3", 0.80, 2.64, 1.05), ("tom_1", 0.18, 2.88, 0.92), ("tom_3", 0.80, 3.12, 1.05),
        ("tom_1", 0.18, 3.36, 0.92), ("tom_3", 0.80, 3.36, 1.05)]
answers = [(4.30, 1.18), (4.44, 1.02), (4.58, 0.88), (4.72, 1.12), (4.86, 0.94), (5.00, 0.78)]
track(ROOT, "TheWholeKit", 10.0, [
    ("stamp_4", (0.48, 0.26), -1, (0.2, 1.0), 0, 0.2), ("tom_1", (0.50, 0.18), -7, (0.14, 1.6), 0, 0.6, 0.72),
    ("stamp_4", (0.96, 0.26), -1, (0.2, 1.0), 0, 0.2, 0.94), ("tom_1", (0.98, 0.18), -7, (0.14, 1.6), 0, 0.6, 0.66),
    ("cymbal_2", (1.92, 0.19), -4, (0.15, 1.6), 0, 0.7),
    *[(take, (at, hit), 0, (hit - 0.03, hit + 0.9), 0, 0.3, speed) for take, hit, at, speed in hits],
    ("cymbal_1", 3.83, -1, (0, 1.8), 0, 0.5),
    ("swing_2", (4.20, 0.80), -6, (0.5, 1.2), 0.05, 0.1), ("swing_2", (4.62, 0.80), -6, (0.5, 1.2), 0.05, 0.1, 1.1),
    *[("tom_3", (at, 0.80), -5, (0.77, 1.6), 0, 0.3, speed) for at, speed in answers],
    ("swing_1", (5.30, 1.12), -5, (0.7, 1.4), 0.1, 0.1, 0.8),     # swept together
    ("boom_2", 5.40, -13, (0, 1.2), 0, 0.5),                      # the great drumhead opens
    ("roll_1", (6.62, 1.44), -7, (0.02, 1.44), 0.7, 0.05),        # up he goes
    ("swing_3", (6.60, 1.66), -3, (1.2, 1.8), 0.1, 0.05, 0.9),    # the beater
    ("boom_1", 6.72, 2, (0, 4.6), 0, 1.5), ("boom_4", 6.72, -1, (0, 3.0), 0, 1.0), ("cymbal_3", 6.72, -9, (0, 2.6), 0, 1.2),
    ("boom_2", 7.44, -10, (0, 2.0), 0, 0.8, 0.8), ("boom_2", 8.16, -14, (0, 1.6), 0, 0.8, 0.8),
    ("hey_3", (8.22, 0.62), -4, (0.1, 2.4), 0.05, 1.0),           # and the hall answers
], "music_1", [
    (0.0, (BAND - BAR, BAND), 0, 0.2, 0.005),
    (BAR, (BAND, BAND + BEAT * 7), -3, 0.0, 0.5),
    (BAR + BEAT * 7, (BAND - BAR + BEAT * 1.0, BAND - BAR + BEAT * 3), -4, 0.1, 0.05),
    (6.72, (BAND + BAR * 4, BAND + BAR * 4 + 1.9), -2, 0.0, 1.5),
])

# ON THE BEAT: the first foot lands FIRST after the start (measured in the game), then one every half second; claps on the
# fourth of every four. As long as the longest walk; the arrival cuts it off with a short fade.
FIRST = 0.90
steps = []
for n in range(30):
    strong = n % 2 == 0
    steps.append(("stamp_3" if strong else "stamp_1", (FIRST + n * 0.5, 0.10 if strong else 0.025), -9 if strong else -13, (0.0, 0.5), 0, 0.15))
    if n % 4 == 3:
        steps.append(("hey_4", (FIRST + n * 0.5, 0.265), -5, (0.02, 1.4), 0.03, 0.6))
        steps.append(("cymbal_2", (FIRST + n * 0.5, 0.19), -13, (0.15, 0.7), 0, 0.3))
S = 1 / SLOW                                                       # (the slowed music's own seconds)
track(ROOT, "BeatWalk", 16.0, steps, "walk_music", [
    (0.0, (BAND * S - FIRST, BAND * S), -1, 0.1, 0.005),
    (FIRST, (BAND * S, (BAND + BAR * 5) * S), -3, 0.0, 0.01),
    (FIRST + BAR * 5 * S, ((BAND + BAR) * S, (BAND + BAR) * S + 16.0 - FIRST - BAR * 5 * S), -3, 0.01, 0.4),
])

# The bar: 0 = arrived. The roll 0.36 to 1.76, a hoop every 0.24 from 0.48, the blow 2.16.
track(ROOT, "BeatArrive", 4.4, [
    ("roll_3", 0.30, -5, (0.10, 1.56), 0.25, 0.05),
    *[("tom_3", (0.56 + i * 0.24, 0.80), -7 + i, (0.77, 1.4), 0, 0.3, 0.80 + i * 0.10) for i in range(5)],
    ("swing_1", (2.06, 1.12), -7, (0.8, 1.3), 0.1, 0.05),
    ("boom_1", 2.16, 1, (0, 2.2), 0, 0.9), ("tom_1", (2.16, 0.18), 0, (0.15, 1.0), 0, 0.3, 0.8), ("cymbal_3", 2.16, -7, (0, 1.6), 0, 0.9),
], "music_1", [
    (0.0, (BAND - 1.76, BAND), -4, 0.05, 0.02),
    (2.16, (BAND + BAR * 4, BAND + BAR * 4 + 0.95), -3, 0.0, 0.6),
])

# DROPPED THE BEAT: one track for every lift, started so that OUT falls on the release (the config's soundOut); the hoop is flat
# 1.1 s later (DrumFail's FLAT_AFTER).
OUT = 3.2
track(ROOT, "DroppedBeat", 5.6, [
    ("rattle_1", (OUT + 1.1, 3.55), 10, (0.6, 3.56), 1.4, 0.02),    # round and round, quicker and quicker
    ("rattle_4", (OUT + 1.1, 0.265), -2, (0.24, 0.50), 0, 0.12),    # flat
    ("stamp_1", (OUT + 1.1, 0.025), -12, (0, 0.5), 0, 0.2, 1.3),
], "music_1", [
    (OUT - BAR, (BAND + BAR * 2, BAND + BAR * 3), -9, 0.5, 0.003),
], duck=2.0)
# (the tape stopping, laid over it)
x, _ = sf.read(pathlib.Path(ROOT) / "DroppedBeat.ogg")
y = read(TAKES / "stop_music.mp3", stereo=True)
i = int(OUT * RATE)
x[i:i + len(y)] += y * 10 ** (-9 / 20)
x *= 0.89 / np.abs(x).max()
with sf.SoundFile(pathlib.Path(ROOT) / "DroppedBeat.ogg", "w", RATE, 2, format="OGG", subtype="VORBIS") as f:
    for i in range(0, len(x), RATE):
        f.write(x[i:i + RATE])
# The slaps on the thigh: off (a slack skin), and right, twice.
track(ROOT, "SlapWrong", 0.8, [("tom_4", (0.02, 0.475), 0, (0.46, 0.9), 0, 0.2, 0.62), ("rattle_4", (0.05, 0.265), -14, (0.25, 0.45), 0, 0.1, 0.8)], "music_1", [])
track(ROOT, "SlapRight", 1.4, [("tom_3", (0.02, 0.80), 0, (0.77, 1.5), 0, 0.3), ("tom_3", (0.26, 0.80), 1, (0.77, 1.8), 0, 0.4, 1.12),
    ("cymbal_2", (0.26, 0.19), -14, (0.15, 1.0), 0, 0.5)], "music_1", [])
# Rorik at his drum in the cardio room: one soft tap, played for every stroke (quietly, at his own times).
track(ROOT, "RoomTap", 0.7, [("tom_1", (0.02, 0.18), 0, (0.15, 0.8), 0, 0.3, 1.1)], "music_1", [])
