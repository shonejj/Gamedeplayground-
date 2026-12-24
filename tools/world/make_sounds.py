"""Make the mountain's sounds from noise and sine waves: wind, skis, chimes.

    python tools/world/make_sounds.py game/mountain/sound game/assets/sfx

The first folder gets endless loops, the second short sounds. Needs ffmpeg for the loops.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

RATE = 44100
rng = np.random.default_rng(3)


def save(path, sound, loud):
    sound = sound / np.abs(sound).max() * loud
    with wave.open(str(path), "wb") as f:
        f.setparams((1, 2, RATE, 0, "NONE", ""))
        f.writeframes((sound * 32767).astype("<i2").tobytes())


def hiss(seconds, shape):
    """Noise that repeats without a seam. shape(hz) gives how loud each pitch is."""
    n = int(seconds * RATE)
    hz = np.fft.rfftfreq(n, 1 / RATE)
    return np.fft.irfft(np.exp(2j * np.pi * rng.random(len(hz))) * shape(hz), n)


def slow(seconds, waves, depth):
    """Loudness that drifts up and down, also without a seam."""
    t = np.linspace(0, 1, int(seconds * RATE), endpoint=False)
    out = sum(np.sin(2 * np.pi * (k * t + rng.random())) for k in waves) / len(waves)
    return 1 + depth * out


def band(low, high, soft=1.0):
    return lambda hz: np.exp(-((np.log(np.maximum(hz, 1) / np.sqrt(low * high)) / (np.log(high / low) * 0.6 * soft)) ** 2))


def fade(seconds, attack, decay):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.minimum(t / attack, 1) * np.exp(-np.maximum(t - attack, 0) / decay) * np.minimum((seconds - t) / 0.02, 1)


def bell(note, seconds, decay):
    t = np.arange(int(seconds * RATE)) / RATE
    hz = 440 * 2 ** ((note - 69) / 12)
    parts = ((1, 1, 1), (2.0, 0.35, 0.6), (3.01, 0.16, 0.35), (5.4, 0.06, 0.15))
    return sum(a * np.sin(2 * np.pi * hz * k * t) * np.exp(-t / (decay * d)) for k, a, d in parts) * np.minimum(t / 0.004, 1)


def chord(notes, gap, seconds, decay):
    out = np.zeros(int((seconds + gap * len(notes)) * RATE))
    for i, note in enumerate(notes):
        one, at = bell(note, seconds, decay), int(i * gap * RATE)
        out[at : at + len(one)] += one
    return out


def glide(seconds, start, end, attack, decay):
    """A soft whoosh whose pitch moves from start to end, in Hz."""
    out = hiss(seconds, band(120, 5000, 2))
    n = len(out)
    pieces, size = np.zeros(n), 2048
    window = np.hanning(size)
    hz = np.fft.rfftfreq(size, 1 / RATE)
    for at in range(0, n - size, size // 4):
        mid = start * (end / start) ** (at / n)
        pieces[at : at + size] += np.fft.irfft(np.fft.rfft(out[at : at + size] * window) * band(mid * 0.7, mid * 1.4)(hz), size) * window
    return pieces * fade(seconds, attack, decay)


def main(loops, shorts):
    loops, shorts = Path(loops), Path(shorts)
    loops.mkdir(parents=True, exist_ok=True)
    wind = hiss(12, band(140, 700)) * slow(12, (1, 2, 5), 0.35) + 0.5 * hiss(12, band(500, 1300)) * slow(12, (2, 3, 7), 0.6)
    ski = hiss(5, band(1500, 6500)) * slow(5, (4, 9, 13, 31), 0.35) + 0.5 * hiss(5, band(250, 700)) * slow(5, (6, 11), 0.4)
    for name, sound in (("wind", wind), ("ski", ski)):
        with tempfile.TemporaryDirectory() as tmp:
            save(f"{tmp}/a.wav", sound, 0.6)
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{tmp}/a.wav", "-c:a", "libvorbis", "-q:a", "2",
                            "-fflags", "+bitexact", "-flags:a", "+bitexact", str(loops / f"{name}.ogg")], check=True)
    save(shorts / "hop.wav", glide(0.28, 500, 1500, 0.03, 0.08), 0.32)
    save(shorts / "puff.wav", glide(0.45, 700, 180, 0.008, 0.10), 0.6)
    save(shorts / "bump.wav", glide(0.5, 260, 110, 0.004, 0.11), 0.75)
    wing = glide(0.8, 260, 1200, 0.14, 0.16)
    snap, at = glide(0.3, 1000, 350, 0.004, 0.04), int(0.26 * RATE)  # the cloth pulls tight
    wing[at : at + len(snap)] += snap * 1.3
    save(shorts / "wing.wav", wing, 0.6)
    save(shorts / "fold.wav", glide(0.5, 1100, 280, 0.03, 0.13), 0.45)
    save(shorts / "ring.wav", chord((86, 93), 0.06, 1.0, 0.30), 0.35)
    save(shorts / "chime.wav", chord((81, 88), 0.09, 1.0, 0.32), 0.34)
    save(shorts / "flag.wav", chord((74, 78, 81, 86, 90), 0.13, 2.0, 0.65), 0.45)
    save(shorts / "tap.wav", bell(84, 0.25, 0.05), 0.25)
    print("wrote 2 loops and 9 sounds")


main(*sys.argv[1:3])
