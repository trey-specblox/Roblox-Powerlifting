"""Builds the three sound tracks of Santa's factory (SantaFactoryConfig, the Winter Crate's cutscene) from its ElevenLabs takes: the crate
pulling you in, the scene, and being thrown back out. One piece of music runs under all of it (132 beats a minute, its orchestra comes in
on the opening doors, 7.40) and the machines strike on its beats. The mixing is make_lava_forge_sound.py's: takes brought to the same
peak, deep bass made audible on a phone, the music lower under loud effects and under Santa's line.

    UV_CACHE_DIR=D:/ClaudeScratch/uv-cache uv run --no-project --with numpy --with soundfile python art/scripts/make_santa_factory_sound.py
reads D:/Powerlifting Roblox Extras/Sounds/SantaFactory/Takes (and a few of LavaForge/Takes) and writes Crate, Scene and Out beside it.
"""
import pathlib

import numpy as np
import soundfile as sf

ROOT = pathlib.Path(r"D:\Powerlifting Roblox Extras\Sounds\SantaFactory")
RATE = 44100

LAVA = ROOT.parent / "LavaForge" / "Takes"

# take, second its part is laid at, gain dB, part of the take used (from, to), fade in, fade out
CRATE = (4.6, [
    ("crate_2", 0.00, -3, (0.4, 4.4), 0.05, 0.6),           # the bells inside it, jolts, and the lid
    ("lava:boot_2", 1.83, -9, (0, 2.0), 0.0, 0.6),
    ("lava:pull_1", 2.02, -5, (0, 2.5), 0.02, 0.9),
])
SCENE = (37.8, [
    ("wind_1", 0.00, -7, (0.4, 7.7), 0.3, 1.5),             # the North Pole, your steps in the snow
    ("doors_2", 5.60, -4, (0, 6.4), 0.05, 1.5),             # the latch at 6.2, the doors swing from 6.9
    ("open_1", 7.35, -13, (0, 2.0), 0, 0.8),                # the light on you
    ("hall_2", 7.20, -13, (0, 11.6), 1.2, 0.8),             # the factory, to the end
    ("hall_1", 18.0, -13, (0.2, 11.6), 0.8, 0.8),
    ("hall_2", 28.8, -15, (0.6, 9.4), 0.8, 0.8),
    ("press_1", 14.47, -1, (0, 1.6), 0, 0.6),               # the press: on you, then behind you
    ("press_2", 16.49, -8, (0, 1.6), 0, 0.6),
    ("candy_2", 16.95, -4, (0, 1.6), 0, 0.5),
    ("candy_1", 17.40, -5, (0, 1.2), 0, 0.5),
    ("hammer_2", 18.99, -1, (0, 0.9), 0, 0.3),
    ("wrap_2", 21.35, -5, (0, 1.6), 0, 0.2),                # into the box, the lid, the bow
    ("wrap_1", 21.20, -4, (0.7, 1.5), 0, 0.2, 0.7),
    ("open_2", 29.70, -3, (0, 1.5), 0, 0.4),                # the lid flies
    ("open_1", 29.74, -5, (0, 2.6), 0, 0.8),
    ("cheer_1", 30.20, -14, (0, 2.2), 0, 0.8),
    ("slam_1", 33.25, -1, (0, 1.6), 0, 0.5),                # it is yours
    ("lava:snap_2", 33.55, -7, (0, 1.4), 0, 0.4),
    ("cheer_2", 33.75, -6, (0, 2.4), 0, 0.8),
    ("lava:pull_2", 35.60, -4, (0, 2.0), 0.1, 0.9),
])
OUT = (4.4, [
    ("thrown_1", 0.02, -2, (0, 2.6), 0.01, 0.8),
    ("lava:herolands_2", 0.70, -3, (0, 1.4), 0, 0.4),       # lands at 0.92
])
MUSIC_TAKE = "music_1"
# second it is laid at, part of it used (from, to), gain dB, fade in, fade out
MUSIC = {
    "Crate": [(0.0, (4.97, 9.45), -8, 0.8, 0.3)],
    "Scene": [(0.0, (2.11, 39.6), -5, 0.3, 0.8)],
    "Out": [(0.0, (37.68, 42.0), -4, 0.08, 0.6)],
}
# Santa's line ("Ho ho ho! You've been lifting all year! This one's yours!"): the take, the second, its speed, dB
LINE = ("line_4", 22.9, 1.0, 1)
SILENT = []


def take(name):
    x, rate = sf.read(LAVA / f"{name[5:]}.mp3" if name.startswith("lava:") else ROOT / "Takes" / f"{name}.mp3")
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
    for late, down in ((0, 0), (0.17, -19), (0.34, -25)):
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
