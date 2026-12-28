"""Levels the coaches' work sounds (art/sounds/rooms/<name>_01.mp3 -> <name>_02.wav): the quiet ends cut, 0.7 at the loudest,
short fades. uv run --no-project --with soundfile --with numpy python art/scripts/make_room_sounds.py"""
import glob
import os

import numpy as np
import soundfile as sf

for path in glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds", "rooms", "*_01.mp3")):
    data, rate = sf.read(path)
    data = data if data.ndim == 1 else data.mean(axis=1)
    loud = np.where(np.abs(data) > np.abs(data).max() * 0.04)[0]
    data = data[max(0, loud[0] - rate // 200): loud[-1] + rate // 50]
    data = data * 0.7 / np.abs(data).max()
    n = min(rate // 60, len(data) // 4)
    data[:rate // 500] *= np.linspace(0, 1, rate // 500)
    data[-n:] *= np.linspace(1, 0, n)
    sf.write(path.replace("_01.mp3", "_02.wav"), data, rate, subtype="PCM_16")
    print(os.path.basename(path), round(len(data) / rate, 2), "s")
