"""Measure the recording made by tools/listen.sh: loudness and pitch range of every moment, and one picture."""
import sys
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

RATE = 44100


def main(folder):
    folder = Path(folder)
    with wave.open(str(folder / "sound.wav")) as file:
        rate, channels = file.getframerate(), file.getnchannels()
        sound = np.frombuffer(file.readframes(file.getnframes()), "<i2").reshape(-1, channels)[:, :2] / 32768
    tiles = []
    print(f"{'moment':10} {'loud':>6} {'peak':>6} {'swing':>6}   half of the energy lies between")
    for line in (folder / "moments.txt").read_text().splitlines():
        name, start, long = line.split()
        x = sound[int(float(start) * rate) : int((float(start) + float(long)) * rate)]
        mono = x.mean(1)
        blocks = np.array([b.std() for b in np.array_split(mono, max(int(float(long) * 10), 1))])
        power = np.abs(np.fft.rfft(mono)) ** 2
        hz = np.fft.rfftfreq(len(mono), 1 / rate)
        total = np.cumsum(power) / power.sum()
        low, high = (hz[np.searchsorted(total, p)] for p in (0.25, 0.75))
        db = [20 * np.log10(v + 1e-9) for v in (mono.std(), np.abs(x).max(), blocks.max() / (blocks.min() + 1e-6))]
        print(f"{name:10} {db[0]:6.1f} {db[1]:6.1f} {db[2]:6.1f}   {low:5.0f} and {high:5.0f} Hz")
        size = 1024
        steps = np.linspace(0, len(mono) - size, 300).astype(int)
        spectrum = np.array([np.abs(np.fft.rfft(mono[i : i + size] * np.hanning(size))) for i in steps]).T
        rows = (np.geomspace(60, 14000, 130) / rate * size).astype(int)
        shades = np.clip((20 * np.log10(spectrum[rows] + 1e-6) + 45) / 75, 0, 1)[::-1]
        tile = Image.fromarray((shades * 255).astype("uint8"))
        ImageDraw.Draw(tile).text((4, 2), name, fill=255)
        tiles.append(np.array(tile))
    while len(tiles) % 5:
        tiles.append(np.zeros_like(tiles[0]))
    Image.fromarray(np.vstack([np.hstack(tiles[i : i + 5]) for i in range(0, len(tiles), 5)])).save(folder / "sound.png")


main(sys.argv[1])
