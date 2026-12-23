"""Compose the camp theme in code and render it to a loop with FluidSynth.

    python tools/music/make_music.py game/assets/music

Needs: fluidsynth, fluid-soundfont-gm (MIT licence) and ffmpeg. Change CHORDS or MELODY to taste.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

SOUNDFONT = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
RATE, BPM, TICKS = 44100, 76, 480
HARP, CELLO, FLUTE = 46, 42, 73
# One chord per bar: bass note, then the notes the harp plays (MIDI numbers, 60 = middle C).
CHORDS = [(45, (57, 60, 64, 69)), (41, (53, 57, 60, 65)), (48, (55, 60, 64, 67)), (43, (55, 59, 62, 67))] * 3 + [
    (45, (57, 60, 64, 69)), (41, (53, 57, 60, 65)), (40, (52, 56, 59, 64)), (45, (57, 60, 64, 69))]
# Bar, beat, note, length in beats.
MELODY = [
    (4, 0, 76, 1.5), (4, 1.5, 74, 0.5), (4, 2, 72, 2), (5, 0, 69, 3), (6, 0, 67, 1), (6, 1, 72, 1), (6, 2, 76, 2),
    (7, 0, 74, 3), (8, 0, 76, 1.5), (8, 1.5, 79, 0.5), (8, 2, 81, 2), (9, 0, 77, 2), (9, 2, 76, 1), (9, 3, 72, 1),
    (10, 0, 74, 2), (10, 2, 72, 2), (11, 0, 71, 3), (12, 0, 72, 2), (12, 2, 76, 2), (13, 0, 77, 1), (13, 1, 76, 1),
    (13, 2, 72, 2), (14, 0, 71, 2), (14, 2, 68, 2), (15, 0, 69, 3.5),
]


def var_len(n):
    out = [n & 0x7F]
    while n := n >> 7:
        out.append((n & 0x7F) | 0x80)
    return bytes(reversed(out))


def notes():
    """Yield (channel, start beat, length in beats, note, loudness)."""
    for bar, (bass, chord) in enumerate(CHORDS):
        yield 1, bar * 4, 3.9, bass, 52
        pattern = [0, 1, 2, 3, 2, 3, 2, 1]
        for i, step in enumerate(pattern):
            yield 0, bar * 4 + i / 2, 1.5, chord[step], 62 - (i % 2) * 10
    for bar, beat, note, length in MELODY:
        yield 2, bar * 4 + beat, length * 0.95, note, 66


def midi():
    events = [(0, 0, bytes([0xC0 | ch, prog])) for ch, prog in enumerate((HARP, CELLO, FLUTE))]
    events += [(0, 0, bytes([0xB0 | ch, 91, 70])) for ch in range(3)]  # reverb
    for ch, start, length, note, vel in notes():
        events.append((round(start * TICKS), 2, bytes([0x90 | ch, note, vel])))
        events.append((round((start + length) * TICKS), 1, bytes([0x80 | ch, note, 0])))
    track, now = b"\x00\xff\x51\x03" + round(60e6 / BPM).to_bytes(3, "big"), 0
    for at, _, data in sorted(events):
        track += var_len(at - now) + data
        now = at
    track += b"\x00\xff\x2f\x00"
    return (b"MThd" + (6).to_bytes(4, "big") + (0).to_bytes(2, "big") + (1).to_bytes(2, "big")
            + TICKS.to_bytes(2, "big") + b"MTrk" + len(track).to_bytes(4, "big") + track)


def main(folder):
    out = Path(folder) / "camp.ogg"
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        song, raw, loop = f"{tmp}/a.mid", f"{tmp}/a.wav", f"{tmp}/b.wav"
        Path(song).write_bytes(midi())
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.9", "-r", str(RATE), "-F", raw, SOUNDFONT, song], check=True)
        with wave.open(raw) as f:
            sound = np.frombuffer(f.readframes(f.getnframes()), "<i2").reshape(-1, 2).astype(float)
        # Fold the fading tail back onto the start, so the loop has no gap or click.
        length = round(len(CHORDS) * 4 * 60 / BPM * RATE)
        body = sound[:length].copy()
        tail = sound[length : length * 2]
        body[: len(tail)] += tail
        body *= 0.7 * 32767 / np.abs(body).max()
        with wave.open(loop, "wb") as f:
            f.setparams((2, 2, RATE, 0, "NONE", ""))
            f.writeframes(body.astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", loop, "-c:a", "libvorbis", "-q:a", "2",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", str(out)], check=True)
    print(f"wrote {out}, {length / RATE:.1f} s loop")


if __name__ == "__main__":
    main(sys.argv[1])
