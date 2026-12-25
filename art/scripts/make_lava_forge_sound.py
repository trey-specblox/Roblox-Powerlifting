"""Builds the Lava cutscene's three sound tracks from its ElevenLabs takes (user 2026-12-23: "Use eleven labs for sound
effects"): the crate shaking and pulling you in, the scene itself, and being thrown back out. Under all three runs one piece
of music ("there needs to be a music that fits the theme instead of just noises"), and the giant says his line in the scene
("loud and proud").

Every cue below is laid on the second its picture happens (LavaForgeConfig.Times, UI/CrateBurst). Each take is brought to
the same peak first, so the gains (dB) are the mix. Deep bass is squeezed into overtones as well: a phone's or a laptop's
speaker cannot play the bass itself, and the eruption would be nearly silent there.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_lava_forge_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/LavaForge/Takes and writes Crate.ogg, Scene.ogg and Out.ogg beside it.
"""
import pathlib

import numpy as np
import soundfile as sf

ROOT = pathlib.Path(r"D:\Powerlifting Roblox Extras\Sounds\LavaForge")
RATE = 44100

# take, second its part is laid at, gain dB, part of the take used (from, to), fade in, fade out
CRATE = (4.6, [
    ("latch_2", 0.00, -5, (0.0, 1.85), 0.05, 0.1),          # jolts at 0.6 and 1.0
    ("latch_1", 0.00, -2, (1.25, 1.85), 0.01, 0.08, 1.25),  # and the hard one at 1.4
    ("boot_2", 1.83, -3, (0, 2.0), 0.0, 0.6),               # the lid
    ("pull_1", 2.02, -1, (0, 2.5), 0.02, 0.9),
])
SCENE = (36.0, [
    ("riser_1", 0.18, -5, (0.35, 2.18), 0.3, 0.02),         # down the tunnel, up to the light
    ("pull_2", 0.95, -9, (0, 1.9), 0.1, 0.7),
    ("herolands_1", 2.40, -5, (0, 1.4), 0, 0.3),            # your feet
    ("boot_1", 2.68, -17, (0, 1.2), 0, 0.6),
    ("bed_1", 2.00, -12, (1.0, 7.0), 0.6, 0.02),            # the volcano, until it all stops
    ("bootB_2", 4.70, -4, (0.08, 2.0), 0, 0.9),             # lightning, close
    ("boot_1", 4.72, -12, (0, 2.0), 0, 1.0),
    ("riser_2", 5.80, -5, (0.2, 2.4), 0.4, 0.015),
    ("eruptB_1", 8.48, -1, (0, 5), 0, 1.5),                 # it erupts
    ("erupt_2", 8.45, -6, (0, 5), 0, 2.0),
    ("flow_1", 9.40, -10, (0.2, 4.6), 0.8, 0.8),
    ("herolands_2", 11.14, -6, (0, 1.4), 0, 0.4),           # you trip and go down
    ("flow_2", 10.77, -4, (1.2, 4.95), 0.5, 0.1, 1.2),      # the ride, climbing to his feet
    ("flow_1", 11.90, -9, (0.2, 3.5), 0.6, 0.3),
    ("bootB_1", 15.12, 1, (0, 2), 0, 0.5),
    ("boot_2", 15.20, -4, (0, 2.4), 0, 0.8),
    ("block_1", 16.22, 0, (0, 5), 0, 1.0),                  # he stops it
    ("block_2", 16.24, -5, (0, 5), 0, 1.0),
    ("flow_1", 16.55, -4, (0.2, 4.2), 0.5, 1.5),
    ("bed_1", 16.70, -13, (1.0, 11.8), 1.5, 0.05),          # (under him talking and the forge, until the black)
    ("scoop_1", 24.12, -3, (0, 2.4), 0, 0.5),
    ("scoop_2", 24.60, -8, (0.3, 2.0), 0.1, 0.4),
    ("smash_2", 25.99, -2, (0, 1.4), 0, 0.4),
    ("smash_1", 26.69, -1, (0, 0.78), 0, 0.05),
    ("smash_4", 26.60, -3, (0, 0.86), 0, 0.05),
    ("revealB_2", 27.77, 1, (0, 4), 0, 1.0),                # out of the black
    ("smash_3", 27.90, -3, (0, 1.4), 0, 0.4),
    ("reveal_2", 27.92, -9, (0, 3.5), 0, 1.2),
    ("bed_1", 28.40, -13, (4.0, 9.9), 1.0, 0.4),
    ("pull_2", 31.12, -8, (0, 0.95), 0.1, 0.05),            # it comes at you
    ("snap_1", 31.80, 0, (0, 1.4), 0, 0.4),
    ("snap_2", 32.00, -4, (0, 1.4), 0, 0.4),
    ("pull_2", 33.55, -1, (0, 2.4), 0.1, 0.9),
])
OUT = (4.4, [
    ("thrown_2", 0.12, -1, (1.10, 3.0), 0.01, 0.8, 0),      # bursts at 0.22
    ("herolands_2", 0.70, -3, (0, 1.4), 0, 0.4),            # lands at 0.92
    ("boot_1", 0.90, -16, (0, 1.2), 0, 0.6),
])
# The music: Takes/music_2, one ElevenLabs piece in D minor at 140 beats a minute (a bar is 1.714 s). Its parts: a dark
# build from 0, the full band from 13.71, the proud theme from 27.42 (the bright F chord at 30.86), the last chord at 44.57.
# second it is laid at, part of it used (from, to), gain dB, fade in, fade out
MUSIC_TAKE = "music_2"
MUSIC = {
    "Crate": [(0.0, (3.0, 7.6), -9, 1.6, 0.5)],
    "Scene": [
        (1.40, (6.62, 13.40), -7, 0.8, 0.01),       # the volcano looms: the build, cut dead with everything else
        (8.49, (13.70, 20.90), -6, 0.0, 0.45),      # it erupts: the whole band, all the way down the ride
        (16.38, (27.41, 38.60), -5, 0.01, 0.01),    # he stops it: his theme, through the line and the forge, to the black
        (27.94, (30.85, 37.60), -4, 0.0, 0.7),      # out of the black: the bright chord
    ],
    "Out": [(0.0, (43.66, 47.4), -4, 0.08, 0.6)],   # the last chord lands with you (0.92), and rings under the card
}
# The giant's line: the take, slowed (a bigger chest), and its echo off the mountains. The rest makes room for it.
LINE = ("line_boss_2", 21.74, 0.84, 1)
# (nothing at all sounds here: the hush before the eruption, the black before the last blow)
SILENT = [(8.02, 8.43), (27.52, 27.77)]


def take(name):
    x, rate = sf.read(ROOT / "Takes" / f"{name}.mp3")
    x = x.mean(axis=1) if x.ndim > 1 else x
    if rate != RATE:
        x = np.interp(np.arange(0, len(x), rate / RATE), np.arange(len(x)), x)
    return x / max(1e-6, np.abs(x).max())


def low(x, hz):
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / hz) ** 6), len(x))


def heard_on_a_phone(x):
    """The part under 130 Hz a little lower, and its overtones (a soft squeeze) added over it."""
    bass = low(x, 130)
    edge = np.tanh(bass * 5)
    edge = edge - low(edge, 170)
    return (x - bass) + bass * 0.6 + low(edge, 1600) * 0.5


def build(length, cues):
    out = np.zeros(int(length * RATE))
    for name, at, gain, (a, b), fade_in, fade_out, *origin in cues:
        x = heard_on_a_phone(take(name))
        # (with an origin, `at` is where the take's own start would be)
        start = at + (origin[0] if origin else 0)
        x = x[int(a * RATE):int(b * RATE)].copy()
        for n, edge in ((int(max(fade_in, 0.002) * RATE), "in"), (int(max(fade_out, 0.01) * RATE), "out")):
            n = min(n, len(x))
            ramp = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
            if edge == "in":
                x[:n] *= ramp
            else:
                x[-n:] *= ramp[::-1]
        i = int(start * RATE)
        x = x[:max(0, len(out) - i)]
        out[i:i + len(x)] += x * 10 ** (gain / 20)
    return out


def music(name, length, effects):
    """The music for one track, in stereo, a little lower under loud effects."""
    x, rate = sf.read(ROOT / "Takes" / f"{MUSIC_TAKE}.mp3")
    at = np.arange(0, len(x), rate / RATE)
    x = np.stack([np.interp(at, np.arange(len(x)), x[:, side]) for side in (0, 1)], axis=1)
    x /= np.abs(x).max()
    out = np.zeros((int(length * RATE), 2))
    for start, (a, b), gain, fade_in, fade_out in MUSIC[name]:
        part = x[int(a * RATE):int(b * RATE)].copy()
        for seconds, back in ((max(fade_in, 0.003), False), (max(fade_out, 0.003), True)):
            n = int(seconds * RATE)
            ramp = (np.sin(np.linspace(0, np.pi / 2, n)) ** 2)[:, None]
            if back:
                part[-n:] *= ramp[::-1]
            else:
                part[:n] *= ramp
        i = int(start * RATE)
        part = part[:max(0, len(out) - i)]
        out[i:i + len(part)] += part * 10 ** (gain / 20)
    n = int(0.12 * RATE)
    loud = np.sqrt(np.maximum(np.convolve(effects ** 2, np.ones(n) / n, "same"), 0))
    return out * 10 ** (-4 * np.clip(loud / 0.3, 0, 1) / 20)[:, None]


def line(length):
    """His line, and how far everything else steps back for it (0 to 1)."""
    name, at, speed, gain = LINE
    x = take(name)
    said = np.flatnonzero(np.abs(x) > 0.05)
    x = x[max(0, said[0] - int(0.02 * RATE)):said[-1] + int(0.12 * RATE)]
    x = heard_on_a_phone(np.interp(np.arange(0, len(x), speed), np.arange(len(x)), x))
    n = int(0.05 * RATE)
    x[-n:] *= np.linspace(1, 0, n)
    out, room, i = np.zeros(int(length * RATE)), np.zeros(int(length * RATE)), int(at * RATE)
    for late, down in ((0, 0), (0.31, -15), (0.62, -21)):
        j = i + int(late * RATE)
        out[j:j + len(x)] += (x if late == 0 else low(x, 2200)) * 10 ** ((gain + down) / 20)
    edge = int(0.22 * RATE)
    room[i:i + len(x)] = 1
    room[i - edge:i] = np.linspace(0, 1, edge)
    room[i + len(x):i + len(x) + edge] = np.linspace(1, 0, edge)
    print(f"  his line {at:.2f}-{at + len(x) / RATE:.2f}")
    return out, room


for name, (length, cues) in (("Crate", CRATE), ("Scene", SCENE), ("Out", OUT)):
    effects = build(length, cues)
    tune = music(name, length, effects)
    x = effects[:, None] + tune
    if name == "Scene":
        said, room = line(length)
        x = x * 10 ** (-9 * room / 20)[:, None] + said[:, None]
    if name == "Scene":
        for a, b in SILENT:
            i, j, n = int(a * RATE), int(b * RATE), int(0.02 * RATE)
            x[i:j] = 0
            x[i - n:i] *= np.linspace(1, 0, n)[:, None]
    x = np.tanh(x * 0.95)                       # (loud moments pressed together, never clipped)
    x *= 0.89 / np.abs(x).max()
    sf.write(ROOT / f"{name}.wav", x, RATE)
    # (a second at a time: written in one go, a long track crashes the Vorbis writer)
    with sf.SoundFile(ROOT / f"{name}.ogg", "w", RATE, 2, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), RATE):
            f.write(x[i:i + RATE])
    step = RATE // 2
    for what, y in (("all", x), ("effects", effects), ("music", tune)):
        level = [20 * np.log10(np.sqrt((y[i:i + step] ** 2).mean()) + 1e-6) for i in range(0, len(y) - step + 1, step)]
        print(f"{name:6}{what:8}{len(y) / RATE:.1f}s", " ".join(f"{v:.0f}" for v in level))
