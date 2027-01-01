"""The songs of the places (ElevenLabs eleven_music_v2_5, 2026-12-26) made into loops: the quiet ends off, the two moments
that sound most alike found (so the end runs into the start in the beat), joined with a short fade, one even loudness.
uv run --with soundfile --with numpy python art/scripts/make_game_music.py <song>    for each, then without a song, then upload_group_images.py music_uploads.json"""
import json
import sys
from pathlib import Path
import numpy as np
import soundfile as sf

HERE = Path(__file__).resolve().parents[1] / "sounds" / "music"
SONGS = {"gym_trap": "Music_GymTrap", "gym_phonk": "Music_GymPhonk", "plaza_funk": "Music_PlazaFunk", "meet_rock": "Music_MeetRock", "wchews_lofi": "Music_WChewsLofi",
         # (2026-12-27: "add more songs just so its not the same song playing over and over")
         "gym_lofi": "Music_GymLofi", "gym_dusk": "Music_GymDusk", "plaza_sun": "Music_PlazaSun", "meet_stomp": "Music_MeetStomp", "meet_drive": "Music_MeetDrive",
         # (2027-01-01: "I don't think state and nations has their own area song")
         "state_brass": "Music_StateBrass", "state_rush": "Music_StateRush", "nationals_titan": "Music_NationalsTitan", "nationals_crown": "Music_NationalsCrown"}
RMS, LOOK, FADE = 0.13, 3.0, 0.05
# Never looped (MusicConfig.Places has several songs, each blending into the next): the whole song, its quiet ends off.
WHOLE = {"gym_lofi", "gym_dusk", "plaza_sun", "meet_stomp", "meet_drive", "state_brass", "state_rush", "nationals_titan", "nationals_crown"}

# Long quiet beginnings or endings taken off (nationals_crown came with 12 s of almost nothing).
TIGHT = {"state_brass", "state_rush", "nationals_titan", "nationals_crown"}
# Where the song kicks in, in seconds (the eight bars before it are only half as loud: too quiet under a crowd).
STARTS = {"state_brass": 13.65}

def whole(name):
    d, sr = sf.read(HERE / f"{name}_01.mp3", dtype="float32", always_2d=True)
    hop = int(sr * 0.1)
    level = np.array([np.sqrt((d[i : i + hop] ** 2).mean()) for i in range(0, len(d) - hop, hop)])
    if name in TIGHT:  # (by the second, not by the single hit: a bare drum now and then is not the start)
        level = np.convolve(level, np.ones(10) / 10, "same")
    loud = np.where(level > np.median(level) * (0.6 if name in TIGHT else 0.3))[0]
    first = int(STARTS[name] * sr) if name in STARTS else loud[0] * hop
    out = d[first : (loud[-1] + 1) * hop].copy()
    x = int(FADE * sr)
    out[:x] *= np.linspace(0, 1, x)[:, None]
    out[-x:] *= np.linspace(1, 0, x)[:, None]
    out *= RMS / np.sqrt((out ** 2).mean())
    out = np.tanh(out * 0.9) / 0.9
    with sf.SoundFile(HERE / f"{name}_full.ogg", "w", sr, d.shape[1], format="OGG", subtype="VORBIS") as o:
        for i in range(0, len(out), 8192):
            o.write(out[i : i + 8192])
    print(name, "whole", round(len(out) / sr, 2), "s, peak", round(float(abs(out).max()), 2))


def features(mono, sr):
    hop, n = int(sr * 0.01), 2048
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(mono, (0, n)), n)[::hop] * np.hanning(n)
    spec = np.abs(np.fft.rfft(frames, axis=1))
    edges = np.unique(np.geomspace(2, spec.shape[1] - 1, 30).astype(int))
    bands = np.log1p(np.stack([spec[:, a:b].mean(axis=1) for a, b in zip(edges[:-1], edges[1:])], 1) * 10)
    return (bands - bands.mean(0)) / (bands.std(0) + 1e-6)


def loop(name):
    d, sr = sf.read(HERE / f"{name}_01.mp3", dtype="float32", always_2d=True)
    mono = d.mean(1)
    f = features(mono, sr)
    run = np.concatenate([[0.0], np.cumsum(np.pad(mono.astype(np.float64) ** 2, (sr // 2, sr - sr // 2)))])
    level = np.sqrt(np.maximum(run[sr:] - run[:-sr], 0)[: len(mono)][:: int(sr * 0.01)] / sr)
    loud = np.where(level > np.median(level) * 0.75)[0]
    first, last = loud[0], loud[-1]
    k = int(LOOK * 100)
    best = (-9.0, 0, 0)
    # (starts in the first 14 s, ends in the last 24 s of the loud part; every distance between the two in one go)
    starts = np.arange(first, first + 1400)
    size = f.shape[1]
    for lag in range(max(first, last - 2400) - first - 1400, last - k - first, 2):
        s_ok = starts[(starts + lag >= last - 2400) & (starts + lag < last - k)]
        if lag < 2000 or len(s_ok) == 0:
            continue
        lo, hi = s_ok[0], s_ok[-1] + k
        same = np.concatenate([[0], np.cumsum(np.einsum("ij,ij->i", f[lo:hi], f[lo + lag : hi + lag]))])
        score = (same[k:] - same[:-k])[: len(s_ok)] / (k * size)
        i = int(np.argmax(score))
        if score[i] > best[0]:
            best = (float(score[i]), int(s_ok[i]), int(s_ok[i] + lag))
    c, s, e = best
    s0 = int(s * 0.01 * sr)
    # sample-exact: the offset where the two waves lie on each other best
    w, r = int(0.4 * sr), int(0.06 * sr)
    ref, zone = mono[s0 : s0 + w], mono[int(e * 0.01 * sr) - r : int(e * 0.01 * sr) + w + r]
    n = 1 << int(np.ceil(np.log2(len(zone) + w)))
    cc = np.fft.irfft(np.fft.rfft(zone, n) * np.conj(np.fft.rfft(ref, n)), n)[: 2 * r]
    e0 = int(e * 0.01 * sr) - r + int(np.argmax(cc))
    out = d[s0:e0].copy()
    x = int(FADE * sr)
    t = np.linspace(0, 1, x)[:, None]
    out[:x] = out[:x] * np.sin(t * np.pi / 2) + d[e0 : e0 + x] * np.cos(t * np.pi / 2)
    out *= RMS / np.sqrt((out ** 2).mean())
    out = np.tanh(out * 0.9) / 0.9
    with sf.SoundFile(HERE / f"{name}_loop.ogg", "w", sr, d.shape[1], format="OGG", subtype="VORBIS") as o:
        for i in range(0, len(out), 8192):
            o.write(out[i : i + 8192])
    print(name, "alike", round(c, 2), "from", round(s0 / sr, 2), "to", round(e0 / sr, 2), "=", round(len(out) / sr, 2), "s, peak", round(float(abs(out).max()), 2), "loud", first / 100, last / 100)
    return round(len(out) / sr, 2)


path = HERE / "music_uploads.json"
book = json.loads(path.read_text()) if path.exists() else {"about": "ElevenLabs eleven_music_v2_5 instrumental songs, flow OgE2Tk7sjMvVhvUbJpAj, 2026-12-26, made into loops by make_game_music.py", "images": {}}
if len(sys.argv) > 1:  # (one song: only its loop, so all can be made at the same time)
    (whole if sys.argv[1] in WHOLE else loop)(sys.argv[1])
    raise SystemExit
for name, key in SONGS.items():
    file = f"{name}_full.ogg" if name in WHOLE else f"{name}_loop.ogg"
    seconds = round(sf.info(HERE / file).duration, 2)
    book["images"].setdefault(key, {"ids": {}}).update(file=f"art/sounds/music/{file}", seconds=seconds)
path.write_text(json.dumps(book, indent=1) + "\n")
