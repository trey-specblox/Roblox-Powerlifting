"""The gym's CHILL music (user 2026-12-26: "I also dont like the gym music change that, to something chill"), made out of two of the
game's own ElevenLabs loops in the "slowed + reverb" way: slower and deeper, the hard top off, the drums pressed softer, a wide
hall round it. The loops stay loops (everything here goes round the end into the start).
uv run --with soundfile --with numpy python art/scripts/make_gym_chill.py    then upload_group_images.py art/sounds/music/music_uploads.json"""
import json
from pathlib import Path
import numpy as np
import soundfile as sf

HERE = Path(__file__).resolve().parents[1] / "sounds" / "music"
# name: (made of, speed, soft top from Hz, how much hall)
SONGS = {
    "gym_chill": ("plaza_funk", "Music_GymChill", 0.80, 3200, 0.55),
    "gym_night": ("wchews_lofi", "Music_GymNight", 0.88, 4200, 0.45),
}
RMS = 0.115
path = HERE / "music_uploads.json"
book = json.loads(path.read_text())
rng = np.random.default_rng(3)
for name, (source, key, speed, top, wet) in SONGS.items():
    d, sr = sf.read(HERE / f"{source}_loop.ogg", dtype="float32", always_2d=True)
    n = int(len(d) / speed)
    # slower and deeper together, as a tape: the whole loop is one period
    spec = np.fft.rfft(d, axis=0)
    d = np.fft.irfft(spec[: n // 2 + 1] if n < len(d) else np.pad(spec, ((0, n // 2 + 1 - len(spec)), (0, 0))), n, axis=0) * (n / len(d))
    f = np.fft.rfftfreq(n, 1 / sr)
    # the drums' hits pressed: a slow level follower, round the loop
    w = np.zeros(n); k = int(0.12 * sr); w[:k] = 1 / k
    level = np.sqrt(np.maximum(np.fft.irfft(np.fft.rfft((d ** 2).mean(1)) * np.fft.rfft(np.roll(w, -k // 2)), n), 1e-9))
    d = d * (np.median(level) / level)[:, None] ** 0.35
    soft = 1 / np.sqrt(1 + (f / top) ** 4)
    hall = np.zeros((n, 2)); t = np.arange(int(2.6 * sr)) / sr
    hall[: len(t)] = rng.standard_normal((len(t), 2)) * np.exp(-t / 0.62)[:, None]
    hall[: int(0.03 * sr)] = 0
    hs = np.fft.rfft(hall, axis=0) * (1 / np.sqrt(1 + (f / 1900) ** 4) * (f > 180))[:, None]
    hs /= np.sqrt((np.abs(np.fft.irfft(hs, n, axis=0)) ** 2).sum(0))
    dry = np.fft.rfft(d, axis=0) * soft[:, None]
    out = np.fft.irfft(dry + wet * dry * hs, n, axis=0)
    out *= RMS / np.sqrt((out ** 2).mean())
    out = np.tanh(out * 0.9) / 0.9
    with sf.SoundFile(HERE / f"{name}_loop.ogg", "w", sr, 2, format="OGG", subtype="VORBIS") as o:
        for i in range(0, n, 8192):
            o.write(out[i : i + 8192])
    print(name, round(n / sr, 2), "s peak", round(float(abs(out).max()), 2), "seam", round(float(abs(out[0] - out[-1]).max()), 3))
    book["images"].setdefault(key, {"ids": {}}).update(file=f"art/sounds/music/{name}_loop.ogg", seconds=round(n / sr, 2))
path.write_text(json.dumps(book, indent=1) + "\n")
