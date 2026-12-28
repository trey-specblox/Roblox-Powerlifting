"""The head referee's commands (user 2026-12-26: "you should be able to hear SQUAT, RACK, and START, PRESS, RACK, and DOWN"),
made with ElevenLabs (eleven_v4, voice "Jacob L. - Military & Tactical Commander"), one take each in art/sounds/referee/<WORD>.mp3.
The silent start off (a command must come at once), all four equally loud, a short hall behind them.
uv run --with soundfile --with numpy python art/scripts/make_referee_voice.py    then upload_group_images.py art/sounds/referee/referee_uploads.json"""
import json
from pathlib import Path
import numpy as np
import soundfile as sf

HERE = Path(__file__).resolve().parents[1] / "sounds" / "referee"
WORDS = ("SQUAT", "RACK", "START", "PRESS", "DOWN")
LOUD, LEAD, TAIL = 0.30, 0.02, 0.55  # (the loudest 0.15 s, what is kept before the word, the echo's room after it)

path = HERE / "referee_uploads.json"
book = json.loads(path.read_text()) if path.exists() else {"about": __doc__.splitlines()[0], "images": {}}
rng = np.random.default_rng(7)
for word in WORDS:
    take = HERE / f"{word}.mp3"
    if not take.exists():
        print(word, "not recorded yet")
        continue
    d, sr = sf.read(take, dtype="float32", always_2d=True)
    m = d.mean(1)
    n = int(sr * 0.01)
    level = np.sqrt(np.convolve(m ** 2, np.ones(n) / n, "same"))
    heard = np.where(level > level.max() * 0.06)[0]
    m = m[max(0, heard[0] - int(LEAD * sr)) : heard[-1] + int(0.05 * sr)]
    m[: int(0.005 * sr)] *= np.linspace(0, 1, int(0.005 * sr))
    m[-int(0.04 * sr) :] *= np.linspace(1, 0, int(0.04 * sr))
    # a hall: a soft fading echo, darker than the voice
    t = np.arange(int(0.5 * sr)) / sr
    room = rng.standard_normal(len(t)).astype("float32") * np.exp(-t / 0.13)
    room = np.convolve(room, np.ones(6) / 6, "same")
    room[: int(0.018 * sr)] = 0
    room /= np.sqrt((room ** 2).sum())
    size = 1 << int(np.ceil(np.log2(len(m) + len(room))))
    wet = np.fft.irfft(np.fft.rfft(m, size) * np.fft.rfft(room, size), size)
    out = np.zeros(len(m) + int(TAIL * sr), "float32")
    out[: len(m)] += m
    out += 0.28 * wet[: len(out)]
    w = int(0.15 * sr)
    out *= LOUD / np.sqrt(np.convolve(out ** 2, np.ones(w) / w, "valid").max())
    out = np.tanh(out * 1.15) / 1.15
    out[-int(0.1 * sr) :] *= np.linspace(1, 0, int(0.1 * sr))
    sf.write(HERE / f"{word}.wav", out, sr, subtype="PCM_16")
    print(word, round(len(out) / sr, 2), "s, voice", round((len(m)) / sr, 2), "peak", round(float(abs(out).max()), 2))
    book["images"].setdefault(f"Referee_{word.title()}", {"ids": {}}).update(file=f"art/sounds/referee/{word}.wav")
path.write_text(json.dumps(book, indent=1) + "\n")
