"""Compose the music in code and render it to loops with FluidSynth.

    python tools/music/make_music.py game/assets/music

Needs: fluidsynth, fluid-soundfont-gm (MIT licence) and ffmpeg. Change the chords and melodies to taste.
"""
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np

SOUNDFONT = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
RATE, TICKS = 44100, 480
HARP, CELLO, FLUTE = 46, 42, 73
MUSIC_BOX, GUITAR, PAD, BASS = 10, 24, 89, 32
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


def camp():
    """Yield (channel, start beat, length in beats, note, loudness)."""
    for bar, (bass, chord) in enumerate(CHORDS):
        yield 1, bar * 4, 3.9, bass, 52
        pattern = [0, 1, 2, 3, 2, 3, 2, 1]
        for i, step in enumerate(pattern):
            yield 0, bar * 4 + i / 2, 1.5, chord[step], 62 - (i % 2) * 10
    for bar, beat, note, length in MELODY:
        yield 2, bar * 4 + beat, length * 0.95, note, 66


# The mountain theme: slow guitar picking, a warm pad and a few music box notes. D major, 32 bars.
SNOW_CHORDS = [
    (38, (57, 62, 66, 69)), (43, (55, 59, 62, 66)), (47, (54, 59, 62, 66)), (45, (57, 61, 64, 69)),
    (43, (55, 59, 62, 67)), (42, (57, 62, 66, 69)), (40, (55, 59, 62, 64)), (45, (57, 61, 64, 67)),
] * 4
SNOW_MELODY = [
    (0, 0, 81, 2), (0, 2, 78, 1), (0, 3, 76, 1), (1, 0, 74, 3), (2, 0, 78, 2), (2, 2, 76, 1), (2, 3, 74, 1), (3, 0, 76, 3.5),
    (4, 0, 79, 2), (4, 2, 78, 1), (4, 3, 74, 1), (5, 0, 78, 3), (6, 0, 76, 1.5), (6, 1.5, 74, 0.5), (6, 2, 71, 2), (7, 0, 73, 3.5),
    (16, 0, 86, 2), (16, 2, 85, 1), (16, 3, 81, 1), (17, 0, 83, 3), (18, 0, 81, 1), (18, 1, 78, 1), (18, 2, 74, 2),
    (19, 0, 76, 2), (19, 2, 81, 2), (20, 0, 83, 2), (20, 2, 79, 2), (21, 0, 81, 2), (21, 2, 78, 2),
    (22, 0, 79, 1), (22, 1, 78, 1), (22, 2, 76, 2), (23, 0, 74, 1), (23, 1, 76, 2.5),
]


def snow():
    picking = [(0, 0), (0.5, 2), (1, 1), (1.5, 3), (2, 2), (2.5, 1), (3, 3), (3.5, 2)]
    for bar, (bass, chord) in enumerate(SNOW_CHORDS):
        quiet = 8 <= bar < 12  # room to breathe
        yield 3, bar * 4, 3.8, bass, 50
        for note in chord[:3]:
            yield 2, bar * 4, 4.1, note, 38
        for i, (beat, step) in enumerate(picking):
            if quiet and i % 2:
                continue
            yield 1, bar * 4 + beat + (i % 3) * 0.012, 2.2, chord[step], 56 - (i % 2) * 9 - 6 * quiet
    for bar, beat, note, length in SNOW_MELODY:
        yield 0, bar * 4 + beat, length, note, 58
    for bar in (9, 11, 13, 25, 27, 29):  # little echoes, like bells across the valley
        for i, step in enumerate((3, 2, 1)):
            yield 0, bar * 4 + 1 + i * 0.75, 1.5, SNOW_CHORDS[bar][1][step] + 12, 44 - i * 6


# file name: notes, instruments by channel, bars, beats per minute, loudest point
SONGS = {
    "camp": (camp, (HARP, CELLO, FLUTE), len(CHORDS), 76, 0.7),
    "snow": (snow, (MUSIC_BOX, GUITAR, PAD, BASS), len(SNOW_CHORDS), 66, 0.55),
}


def midi(notes, instruments, bpm):
    events = [(0, 0, bytes([0xC0 | ch, prog])) for ch, prog in enumerate(instruments)]
    events += [(0, 0, bytes([0xB0 | ch, 91, 70])) for ch in range(len(instruments))]  # reverb
    for ch, start, length, note, vel in notes():
        events.append((round(start * TICKS), 2, bytes([0x90 | ch, note, vel])))
        events.append((round((start + length) * TICKS), 1, bytes([0x80 | ch, note, 0])))
    track, now = b"\x00\xff\x51\x03" + round(60e6 / bpm).to_bytes(3, "big"), 0
    for at, _, data in sorted(events):
        track += var_len(at - now) + data
        now = at
    track += b"\x00\xff\x2f\x00"
    return (b"MThd" + (6).to_bytes(4, "big") + (0).to_bytes(2, "big") + (1).to_bytes(2, "big")
            + TICKS.to_bytes(2, "big") + b"MTrk" + len(track).to_bytes(4, "big") + track)


def render(name, folder):
    notes, instruments, bars, bpm, loud = SONGS[name]
    out = Path(folder) / f"{name}.ogg"
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        song, raw, loop = f"{tmp}/a.mid", f"{tmp}/a.wav", f"{tmp}/b.wav"
        Path(song).write_bytes(midi(notes, instruments, bpm))
        subprocess.run(["fluidsynth", "-ni", "-q", "-g", "0.9", "-r", str(RATE), "-F", raw, SOUNDFONT, song], check=True)
        with wave.open(raw) as f:
            sound = np.frombuffer(f.readframes(f.getnframes()), "<i2").reshape(-1, 2).astype(float)
        # Fold the fading tail back onto the start, so the loop has no gap or click.
        length = round(bars * 4 * 60 / bpm * RATE)
        body = sound[:length].copy()
        tail = sound[length : length * 2]
        body[: len(tail)] += tail
        body *= loud * 32767 / np.abs(body).max()
        with wave.open(loop, "wb") as f:
            f.setparams((2, 2, RATE, 0, "NONE", ""))
            f.writeframes(body.astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", loop, "-c:a", "libvorbis", "-q:a", "2",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", str(out)], check=True)
    print(f"wrote {out}, {length / RATE:.1f} s loop")


def main(folder, *names):
    for name in names or SONGS:
        render(name, folder)


if __name__ == "__main__":
    main(*sys.argv[1:])
