"""Shared mixing for the gear sets' sound tracks (make_ferry_sound.py and the sets after it): ElevenLabs takes and one piece
of music laid on the seconds their picture happens, as make_lava_forge_sound.py does for the Lava cutscene.

A cue: (take, second, gain dB, (from, to) of the take, fade in, fade out[, speed]). `second` is where the part starts, or
(second, hit): the take's own second `hit` is heard at `second`.
Music: (second, (from, to), gain dB, fade in, fade out). Every take is brought to the same peak first.
"""
import pathlib

import numpy as np
import soundfile as sf

RATE = 44100


def read(path, stereo=False):
    x, rate = sf.read(path)
    x = x if x.ndim > 1 else np.stack([x, x], axis=1)
    if not stereo:
        x = x.mean(axis=1, keepdims=True)
    if rate != RATE:
        at = np.arange(0, len(x), rate / RATE)
        x = np.stack([np.interp(at, np.arange(len(x)), x[:, k]) for k in range(x.shape[1])], axis=1)
    x = x / max(1e-6, np.abs(x).max())
    return x if stereo else x[:, 0]


def low(x, hz):
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(x) / np.sqrt(1 + (f / hz) ** 6), len(x))


def heard_on_a_phone(x):
    """The part under 130 Hz a little lower, and its overtones (a soft squeeze) added over it."""
    bass = low(x, 130)
    edge = np.tanh(bass * 5)
    edge = edge - low(edge, 170)
    return (x - bass) + bass * 0.6 + low(edge, 1600) * 0.5


def faded(x, fade_in, fade_out):
    x = x.copy()
    for seconds, back in ((max(fade_in, 0.002), False), (max(fade_out, 0.01), True)):
        n = min(int(seconds * RATE), len(x))
        ramp = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
        ramp = ramp if x.ndim == 1 else ramp[:, None]
        if back:
            x[-n:] *= ramp[::-1]
        else:
            x[:n] *= ramp
    return x


def lay(out, x, at, gain):
    i = int(round(at * RATE))
    x = x[max(0, -i):]
    i = max(i, 0)
    x = x[:max(0, len(out) - i)]
    out[i:i + len(x)] += x * 10 ** (gain / 20)


def track(root, name, length, cues, music_take=None, music=(), duck=4.0, themed=False):
    """`themed`: the set's theme plays through the whole attempt on its own (make_set_themes.py), so the file holds the effects
    alone, as loud as they were in the mix with music, and is written as <name>_fx.ogg."""
    root = pathlib.Path(root)
    effects = np.zeros(int(length * RATE))
    for take, at, gain, (a, b), fade_in, fade_out, *speed in cues:
        x = heard_on_a_phone(read(root / "Takes" / f"{take}.mp3"))[int(a * RATE):int(b * RATE)]
        if speed:
            x = np.interp(np.arange(0, len(x), speed[0]), np.arange(len(x)), x)
        if isinstance(at, tuple):                     # (second, hit): the take's own second `hit` is heard at `second`
            at = at[0] - (at[1] - a) / (speed[0] if speed else 1)
        lay(effects, faded(x, fade_in, fade_out), at, gain)
    tune = np.zeros((len(effects), 2))
    if music_take:
        song = read(root / "Takes" / f"{music_take}.mp3", stereo=True)
        for at, (a, b), gain, fade_in, fade_out in music:
            lay(tune, faded(song[int(a * RATE):int(b * RATE)], fade_in, fade_out), at, gain)
        n = int(0.12 * RATE)
        loud = np.sqrt(np.maximum(np.convolve(effects ** 2, np.ones(n) / n, "same"), 0))
        tune *= 10 ** (-duck * np.clip(loud / 0.3, 0, 1) / 20)[:, None]
    x = np.tanh((effects[:, None] + tune) * 0.95)     # (loud moments pressed together, never clipped)
    loudest = np.abs(x).max()
    if themed:
        x = np.repeat(np.tanh(effects * 0.95)[:, None], 2, axis=1)
        name = f"{name}_fx"
        loudest = max(loudest, np.abs(x).max())
    x *= 0.89 / loudest
    with sf.SoundFile(root / f"{name}.ogg", "w", RATE, 2, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(x), RATE):              # (a second at a time: a long track crashes the Vorbis writer)
            f.write(x[i:i + RATE])
    step = RATE // 2
    for what, y in (("all", x), ("effects", effects), ("music", tune)):
        level = [20 * np.log10(np.sqrt((y[i:i + step] ** 2).mean()) + 1e-6) for i in range(0, len(y) - step + 1, step)]
        print(f"{name:14}{what:8}{len(y) / RATE:.1f}s", " ".join(f"{v:.0f}" for v in level))
