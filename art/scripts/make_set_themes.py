"""The gear sets' THEMES (user 2026-12-25: "If a set has a theme song, lets just keep the theme song playing"): one piece of music
per set, from the first second of the walk-out to the end of the way off, over the lift and the celebration. It starts as the
walk-out's own music did (its hits fall where they did) and then goes round a loop nobody can hear the join of.

    uv run --no-project --with numpy --with soundfile python art/scripts/make_set_themes.py [Wukong|Senpu|Ryo|Brunhild]
reads each set's Takes, writes <set folder>/Theme.ogg and prints the loop (src/shared/Config/SetThemeConfig.luau).
"""
import pathlib
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, str(pathlib.Path(__file__).parent))
from set_move_sound import RATE, read

SOUNDS = pathlib.Path(r"D:\Powerlifting Roblox Extras\Sounds")
# take, the parts laid end to end (second it starts in the file, from the take's second, to), and the loop in the take's seconds:
# from the end of the last part back to `back` of the part that starts the loop.
THEMES = {
    "Wukong": ("CloudKing", "music_1", [(0.10, 0.35, 5.80), (5.85, 11.48, 30.46)], 12.28),
    "Senpu": ("GoldGale", "music_1", [(0.32, 0.0, 19.46)], 7.45),
    "Ryo": ("LastEclipse", "music_2", [(0.0, 0.76, 17.58)], 3.99),
    # (her big hit falls on the gate of fire opening, 0.95)
    "Brunhild": ("WarriorQueen", "music_1", [(0.0, 18.15, 40.92)], 22.74),
}
JOIN = 0.12  # seconds of cross-fade at the join


def notes(x, a, b, hop):
    """How much new sound begins, every `hop` samples from second `a` to `b`."""
    size = 4096
    part = x[int(a * RATE):int(b * RATE) + size]
    frames = np.lib.stride_tricks.sliding_window_view(part, size)[::hop] * np.hanning(size)
    level = np.log1p(np.abs(np.fft.rfft(frames)) * 10)
    lag = 11
    return np.maximum(level[lag:] - level[:-lag], 0).sum(axis=1)


def main(who):
    folder, take, parts, back = THEMES[who]
    x = read(SOUNDS / folder / "Takes" / f"{take}.mp3", stereo=True)
    mono = x.mean(axis=1)
    start, first, last = parts[-1]
    # the join on the beat: the notes that begin round the loop's end laid over those round its beginning, to 2 ms
    e, hop = int(last * RATE), RATE // 500
    here = notes(mono, last - 0.5, last + 2.0, hop)
    there = notes(mono, back - 0.6, back + 2.1, hop)
    found = [(float(np.corrcoef(here, there[s:s + len(here)])[0, 1]), s) for s in range(len(there) - len(here) + 1)]
    best, shift = max(found)
    shift = int((shift * hop / RATE - 0.1) * RATE)
    b = int(back * RATE) + shift
    out = np.zeros((int((start + last - first) * RATE) + 1, 2))
    for at, a, z in parts:
        piece = x[int(a * RATE):int(z * RATE)].copy()
        edge = int(0.02 * RATE)
        if a > 0.01:
            piece[:edge] *= np.linspace(0, 1, edge)[:, None]
        if (at, a, z) != parts[-1]:
            piece[-edge * 3:] *= np.linspace(1, 0, edge * 3)[:, None]
        i = int(at * RATE)
        out[i:i + len(piece)] += piece[:len(out) - i]
    end = int(start * RATE) + e - int(first * RATE)
    j = int(JOIN * RATE)
    ramp = np.linspace(0, np.pi / 2, j)[:, None]
    # (alike music adds up evenly, unlike music by its power: between the two)
    p = 2 if best > 0.6 else 1
    out[end - j:end] = out[end - j:end] * np.cos(ramp) ** p + x[b - j:b] * np.sin(ramp) ** p
    tail = int(0.4 * RATE)                                    # (what follows the loop's end: the loop's beginning, never heard whole)
    out = np.concatenate([out[:end], x[b:b + tail]])
    out *= 0.89 / np.abs(out).max()
    loop = (end - (e - b)) / RATE
    path = SOUNDS / folder / "Theme.ogg"
    with sf.SoundFile(path, "w", RATE, 2, format="OGG", subtype="VORBIS") as f:
        for i in range(0, len(out), RATE):
            f.write(out[i:i + RATE])
    level = lambda y: 20 * np.log10(np.sqrt((y ** 2).mean()) + 1e-6)
    k = int(0.5 * RATE)
    lb = int(loop * RATE)
    print(f"{who}: loop {loop:.3f} -> {end / RATE:.3f} s ({end / RATE - loop:.1f} s round), beats alike {best:.2f} (moved {shift / RATE * 1000:.0f} ms), level at the join {level(out[end - k:end]):.1f} / {level(out[lb:lb + k]):.1f} dB")
    print("   level each second", " ".join("%.0f" % level(out[i:i + RATE]) for i in range(0, end, RATE)))


for name in sys.argv[1:] or THEMES:
    main(name)
