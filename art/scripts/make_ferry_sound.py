"""The Last Ferry set's sound tracks (References/Last Ferry Set Design.md): every effect and the music made in ElevenLabs,
laid on the seconds of the scenes in src/client/Meet/FerryMoves.luau.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_ferry_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/LastFerry/Takes, writes the .ogg files beside it.
"""
import pathlib
import sys

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from set_move_sound import track

ROOT = r"D:\Powerlifting Roblox Extras\Sounds\LastFerry"
# The music (Takes/music_1): D minor, a bar is 2.88 s; drums and accordion creep up from 11.6, rise from 17.46, the whole
# band from 23.16, the last chord at 34.66 (measured).
BAR = 2.88
BAND, CHORD = 23.16, 34.66

track(ROOT, "NightCrossing", 10.4, [
    ("knock_2", (0.78, 0.265), 0, (0, 1.0), 0, 0.2),            # the oar lands (0.78)
    ("knock_1", (0.78, 0.252), -5, (0, 1.0), 0, 0.2),
    ("spread_2", 0.80, -9, (0.1, 2.4), 0.12, 1.2),             # the water runs out
    ("spread_1", 1.60, -20, (0, 7.4), 0.8, 0.8),               # and laps
    ("lantern_1", (1.36, 1.23), -5, (0.9, 3.2), 0.05, 0.6),     # the lantern, off the oar
    ("cloth_2", 1.66, -8, (0.3, 1.1), 0.05, 0.2),              # round, and round, and round
    ("cloth_2", 2.12, -6, (0.35, 1.1), 0.05, 0.2, 1.08),
    ("cloth_2", 2.52, -5, (0.4, 1.1), 0.05, 0.2, 1.16),
    ("cloth_1", 2.86, -3, (0.95, 1.6), 0.05, 0.25, 1.05),      # drawn tight (3.2)
    ("sail_1", (3.98, 1.72), 0, (1.55, 5.0), 0.02, 1.2),        # it fills (3.98)
    ("sail_2", (4.34, 1.55), -6, (1.4, 4.0), 0.05, 1.0),        # and flies off
    ("stroke_1", 4.94, -2, (0, 1.0), 0, 0.3),                  # the blade goes in
    ("stroke_2", 5.02, -1, (0, 1.0), 0, 0.3),
    ("wave_2", (6.45, 1.5), 0, (0.3, 4.0), 0.3, 0.9),           # the wave, highest at 6.3, breaking at 7
    ("wave_1", (6.95, 1.2), -4, (0.8, 4.0), 0.1, 1.2),
    ("reeds_1", 5.55, -9, (0.2, 1.6), 0.1, 0.4),               # the reeds spring up behind it
    ("reeds_1", 6.25, -8, (0.3, 4.4), 0.1, 1.2, 1.1),
    ("bell_1", (7.35, 0.14), -3, (0.05, 3.2), 0, 1.4),          # the lantern is up
    ("drain_2", 8.20, -5, (0.1, 1.45), 0.05, 0.1, 0.9),        # the water runs away
    ("drain_1", 8.95, -7, (0.05, 0.5), 0.02, 0.1, 0.8),
], "music_1", [
    (0.0, (BAND - 3.98, BAND), -1, 0.4, 0.005),                # the rise
    (3.98, (BAND, BAND + BAR * 1.5), -4, 0.0, 0.03),           # the whole band
    (3.98 + BAR * 1.5, (CHORD, 38.6), -3, 0.0, 1.6),           # the last chord, over the raised lantern
])

# The walk out, THROUGH THE MIST (src/client/Meet/FerryWalk.luau): the river, the lantern swinging and creaking with the
# steps, the drums coming nearer. It is as long as the longest walk; the arrival cuts it off with a short fade.
track(ROOT, "MistWalk", 16.0, [
    ("river_1", 0.0, -4, (0.4, 11.0), 0.6, 1.5),
    ("river_2", 9.0, -4, (0.4, 7.4), 1.5, 0.4),
    ("spread_1", 0.1, -12, (0, 5.0), 0.4, 1.5),                # the mist rolling out
    ("lantern_2", (0.9, 0.75), -10, (0.6, 1.4), 0.05, 0.3),
    ("lantern_2", (2.6, 1.75), -12, (1.6, 2.2), 0.05, 0.3),
    ("lantern_2", (4.3, 0.75), -11, (0.6, 1.4), 0.05, 0.3, 1.05),
    ("lantern_2", (6.0, 2.48), -12, (2.35, 3.3), 0.05, 0.3),
    ("lantern_2", (7.7, 1.75), -11, (1.6, 2.2), 0.05, 0.3, 0.96),
    ("lantern_2", (9.4, 0.75), -12, (0.6, 1.4), 0.05, 0.3),
    ("lantern_2", (11.1, 2.48), -12, (2.35, 3.3), 0.05, 0.3, 1.04),
    ("bell_2", 0.5, -12, (0.0, 3.0), 0.02, 1.2),               # a ferry bell, far off
], "music_1", [
    (0.0, (11.6, BAND), -2, 0.25, 0.01),
    (BAND - 11.6, (BAND, BAND + 16.0 - (BAND - 11.6)), -9, 0.01, 0.4),
])

# The arrival: 0 = the lifter is at the bar. The oar's butt knocks down (0.60), a breath, the lamp is blown (1.52), out (1.84).
track(ROOT, "MistArrive", 4.6, [
    ("river_1", 0.0, -6, (3.0, 7.4), 0.01, 1.6),
    ("cloth_1", 0.12, -12, (0.5, 1.2), 0.05, 0.2),             # the oar swings off the shoulder
    ("knock_2", (0.60, 0.265), 0, (0, 1.0), 0, 0.2),
    ("knock_1", (0.60, 0.252), -5, (0, 1.0), 0, 0.2),
    ("lantern_1", (1.05, 1.23), -9, (1.0, 2.2), 0.05, 0.4),     # the lantern lifted
    ("blow_2", (1.52, 0.28), 0, (0.18, 0.95), 0.03, 0.15),
    ("flame_1", (1.84, 0.34), -3, (0.2, 2.6), 0.02, 0.8),       # out, and the smoke
    ("spread_1", 2.3, -14, (0, 2.2), 0.3, 0.9),                # the mist takes them
], "music_1", [
    (0.0, (BAND - 1.84, BAND), -4, 0.01, 0.005),
    (1.84, (CHORD, 38.0), -4, 0.0, 1.4),                       # the chord as the light goes
])

# The miss, LAMP GOES OUT (src/client/Meet/FerryFail.luau): one track for every lift, started so that its flame dies as the
# bar leaves the hands. OUT must be FerryFail's SOUND_OUT.
OUT = 3.2
track(ROOT, "LampFail", 6.2, [
    ("river_1", 0.0, -16, (3.0, 9.2), 0.3, 1.4),
    ("gutter_1", (OUT - 2.2, 0.48), -3, (0.3, 0.95), 0.03, 0.15),
    ("gutter_1", (OUT - 1.5, 1.15), -2, (1.0, 1.33), 0.03, 0.08),
    ("gutter_1", (OUT - 0.9, 1.42), 0, (1.34, 1.7), 0.03, 0.1),
    ("gutter_1", (OUT - 0.4, 0.48), 1, (0.4, 0.8), 0.03, 0.1, 0.9),
    ("flame_2", (OUT, 0.48), 0, (0.3, 2.8), 0.03, 0.8),         # out
    ("wheeze_1", OUT + 0.10, -2, (0, 2.0), 0.02, 0.4),         # and the band's air with it
], "music_1", [])
track(ROOT, "LampMask", 1.0, [("mask_1", (0.26, 1.90), 0, (1.64, 2.6), 0.05, 0.3)], "music_1", [])
track(ROOT, "LampLaugh", 2.4, [("laugh_1", 0.0, 0, (0.5, 2.3), 0.05, 0.5)], "music_1", [])
