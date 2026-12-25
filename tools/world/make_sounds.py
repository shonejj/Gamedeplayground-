"""Make every sound of the mountain from nothing but numbers.

    python tools/world/make_sounds.py game/mountain/sound game/assets/sfx

Snow is thousands of ice bridges breaking one after another. crunch() does just that: many tiny knocks, most of
them weak and few of them strong, each ringing for a few thousandths of a second. (Perry Cook, "Modeling Bill's
Gait", 2002; Fontana and Bresin, "Physics-based sound synthesis of crumpling", 2003.)
Loops are built as a circle, so their end runs into their start without a seam.

Every file called sound_*.py beside this one can add more: tables LOOPS, SHORTS and BELLS like the ones below.
"""
import subprocess
import sys
import tempfile
import wave
from importlib import import_module
from multiprocessing import Pool
from pathlib import Path

import numpy as np

RATE = 44100


def rng_of(name):
    return np.random.default_rng(sum(ord(c) * 31**i for i, c in enumerate(name)) % 2**32)


# --- Building blocks. Everything wraps around. ----------------------------------------------------


def shaped(rng, seconds, shape):
    """Noise whose loudness at every frequency follows shape(hz)."""
    n = int(seconds * RATE)
    hz = np.fft.rfftfreq(n, 1 / RATE)
    out = np.fft.irfft(np.fft.rfft(rng.normal(size=n)) * shape(np.maximum(hz, 1.0)), n)
    return out / (out.std() + 1e-12)


def band(low, high, slope=2.0):
    """Passes low to high Hz; slope: how steeply it falls off outside, as a power."""
    return lambda hz: 1 / np.sqrt(1 + (low / hz) ** (2 * slope)) / np.sqrt(1 + (hz / high) ** (2 * slope))


def peak(middle, width):
    return lambda hz: 1 / np.sqrt(1 + ((hz - middle) / width) ** 2)


def through(sound, shape):
    hz = np.fft.rfftfreq(len(sound), 1 / RATE)
    return np.fft.irfft(np.fft.rfft(sound) * shape(np.maximum(hz, 1.0)), len(sound))


def drifting(rng, seconds, fastest, low=0.0, high=1.0):
    """A value that wanders between low and high, changing up to so many times a second."""
    n = int(seconds * RATE)
    k = max(2, int(seconds * fastest))
    f = np.zeros(n // 2 + 1, complex)
    f[1 : k + 1] = rng.normal(size=k) + 1j * rng.normal(size=k)
    out = np.fft.irfft(f, n)
    rank = (np.tanh(out / out.std()) + 1) / 2
    return low + (high - low) * rank


def crunch(rng, much, bands, ring=0.004, rough=1.6):
    """Tiny breaks. much: how many a second at every moment. bands: (Hz, loudness). rough: how much stronger the
    strongest are than the rest (smaller is rougher)."""
    n = len(much)
    out = np.zeros(n)
    t = np.arange(int(RATE * 0.05)) / RATE
    for hz, loud in bands:
        knocks = np.where(rng.random(n) < much / RATE, rng.pareto(rough, n) + 0.2, 0) * rng.choice([-1, 1], n)
        knocks = np.clip(knocks, -14, 14)
        # Each break sounds a little higher or lower than the next: spread them over three voices.
        for detune in (0.8, 1.0, 1.27):
            pick = rng.random(n) < 0.33
            tone = np.sin(2 * np.pi * hz * detune * t + rng.uniform(0, 6)) * np.exp(-t / (ring * (900 / hz) ** 0.35))
            out += np.fft.irfft(np.fft.rfft(knocks * pick) * np.fft.rfft(tone, n), n) * loud
    return out


def bump(seconds, attack, decay, at=0.0):
    t = np.arange(int(seconds * RATE)) / RATE - at
    return np.where(t < 0, 0, np.minimum(1, t / attack) * np.exp(-np.maximum(t - attack, 0) / decay))


def thud(seconds, start, end, decay, at=0.0):
    """A dull knock that drops in pitch."""
    t = np.maximum(np.arange(int(seconds * RATE)) / RATE - at, 0)
    hz = end + (start - end) * np.exp(-t / (decay * 0.4))
    return np.sin(2 * np.pi * np.cumsum(hz) / RATE) * np.exp(-t / decay) * (t > 0) * np.minimum(1, t / 0.003)


def tone(seconds, hz, decay):
    t = np.arange(int(seconds * RATE)) / RATE
    return np.sin(2 * np.pi * hz * t) * np.exp(-t / decay)


def outdoors(sound, rng, much=0.10, tail=0.9):
    """The answer of the valley: soft, late and dull."""
    n = len(sound) + int(tail * RATE)
    t = np.arange(int(tail * RATE)) / RATE
    room = rng.normal(size=len(t)) * np.exp(-t / (tail * 0.22)) * np.minimum(1, t / 0.05)
    far = np.fft.irfft(np.fft.rfft(sound, n) * np.fft.rfft(through(room, band(150, 1400)), n), n)
    out = np.zeros(n)
    out[: len(sound)] = sound
    return out + far / (np.abs(far).max() + 1e-9) * np.abs(sound).max() * much


# --- Loops ---------------------------------------------------------------------------------------


def two(make):
    """The same sound made twice, for left and right."""
    return lambda rng: np.column_stack([make(rng), make(rng)])


def glide(rng, s=8.0):
    """Skis running flat over firm snow: a dry hiss with fine crackle and a soft rumble in the feet."""
    hiss = shaped(rng, s, lambda f: band(900, 5200, 1.4)(f) * (1 + 0.8 * peak(2600, 900)(f)))
    hiss *= drifting(rng, s, 14, 0.55, 1.0) * drifting(rng, s, 45, 0.75, 1.0)
    grit = crunch(rng, drifting(rng, s, 9, 250, 1500), [(1700, 1.0), (3300, 0.7), (5200, 0.4)], 0.0022, 2.2)
    feet = shaped(rng, s, band(60, 190, 2)) * drifting(rng, s, 11, 0.2, 1.0)
    return hiss * 0.55 + grit / grit.std() * 0.30 + feet * 0.32


def powder(rng, s=9.0):
    """Deep snow: hardly any hiss, a broad soft rush that breathes."""
    rush = shaped(rng, s, band(140, 900, 1.1)) * drifting(rng, s, 3, 0.45, 1.0) * drifting(rng, s, 12, 0.7, 1.0)
    air = shaped(rng, s, band(1200, 4200, 1.2)) * drifting(rng, s, 5, 0.1, 1.0)
    fluff = crunch(rng, drifting(rng, s, 6, 60, 500), [(420, 1.0), (900, 0.6)], 0.006, 2.4)
    return rush * 0.75 + air * 0.16 + fluff / fluff.std() * 0.22


def carve(rng, s=7.0):
    """Edges cutting: a tight, tearing sound that chatters."""
    chatter = 0.62 + 0.38 * np.sin(np.cumsum(drifting(rng, s, 5, 34, 58)) * 2 * np.pi / RATE)
    tear = shaped(rng, s, lambda f: band(500, 3800, 1.3)(f) * (1 + 1.6 * peak(1500, 420)(f) + 1.1 * peak(3100, 600)(f)))
    tear *= chatter * drifting(rng, s, 8, 0.45, 1.0)
    ice = crunch(rng, 500 + 2600 * chatter * drifting(rng, s, 7), [(950, 1.0), (1900, 0.9), (3700, 0.6)], 0.003, 1.7)
    low = shaped(rng, s, band(90, 260, 2)) * chatter
    out = tear * 0.5 + ice / ice.std() * 0.5 + low * 0.25
    return out * np.tile(np.ones(1), len(out))


def scrape(rng, s=6.0):
    """Skis turned across the slope, pushing snow: wide and rough."""
    push = shaped(rng, s, band(260, 4600, 1.0)) * drifting(rng, s, 22, 0.4, 1.0)
    lumps = crunch(rng, drifting(rng, s, 8, 900, 3600), [(380, 1.0), (820, 1.0), (1700, 0.8), (3300, 0.5)], 0.0045, 1.5)
    return push * 0.5 + lumps / lumps.std() * 0.6


def blade(rng, s=7.0):
    """Skates gliding: a thin hiss of steel, fine scratches, and the lake humming underneath."""
    hiss = shaped(rng, s, lambda f: band(1800, 9500, 1.5)(f) * (1 + 1.2 * peak(5200, 1100)(f) + 0.7 * peak(2900, 420)(f)))
    hiss *= drifting(rng, s, 5, 0.35, 1.0) * drifting(rng, s, 30, 0.75, 1.0)
    scratch = crunch(rng, drifting(rng, s, 7, 150, 1400), [(3400, 1.0), (5600, 0.8), (7800, 0.4)], 0.0016, 2.0)
    hum = shaped(rng, s, lambda f: peak(118, 22)(f) + 0.6 * peak(236, 30)(f)) * drifting(rng, s, 4, 0.1, 1.0)
    return hiss * 0.55 + scratch / scratch.std() * 0.26 + hum * 0.26


def wind(rng, s=22.0):
    """Air moving over a wide slope, in slow gusts."""
    gust = drifting(rng, s, 0.45, 0.25, 1.0)
    low = shaped(rng, s, band(45, 260, 1.3)) * gust
    body = shaped(rng, s, band(200, 850, 1.5)) * gust**1.6 * drifting(rng, s, 2.2, 0.6, 1.0)
    top = shaped(rng, s, band(900, 3000, 1.6)) * gust**2.6 * drifting(rng, s, 4, 0.5, 1.0)
    return low * 0.75 + body * 0.55 + top * 0.16


def rush(rng, s=10.0):
    """Air past your ears when you are fast: close, low flutter and a bright edge."""
    ears = shaped(rng, s, band(35, 420, 1.0)) * drifting(rng, s, 16, 0.35, 1.0)
    air = shaped(rng, s, band(500, 2600, 1.0)) * drifting(rng, s, 6, 0.6, 1.0)
    return ears * 0.8 + air * 0.42


def whistle(rng, s=14.0):
    """Wind singing in thin lines."""
    n = int(s * RATE)
    out = np.zeros(n)
    noise = shaped(rng, s, band(300, 4000, 1.0))
    for middle in (690, 1040, 1560):
        # A narrow filter that slides up and down.
        turn = np.cumsum(middle * (1 + 0.05 * (drifting(rng, s, 1.2) - 0.5))) * 2 * np.pi / RATE
        # Whole number of turns, so the circle closes.
        turn *= np.round(turn[-1] / (2 * np.pi)) * 2 * np.pi / turn[-1]
        breath = shaped(rng, s, band(2, 26, 2))
        other = shaped(rng, s, band(2, 26, 2))
        out += (np.cos(turn) * breath + np.sin(turn) * other) * drifting(rng, s, 0.8, 0.0, 1.0) ** 2 * (700 / middle)
    return out + noise * 0.05


def flutter(rng, s=8.0):
    """A big wing of thin cloth: it hums with air and its edge flaps."""
    n = int(s * RATE)
    flaps = np.zeros(n)
    beat = drifting(rng, s, 2.0, 8.0, 15.0)
    at = np.nonzero(np.diff(np.floor(np.cumsum(beat) / RATE)))[0]
    flaps[at] = rng.uniform(0.3, 1.0, len(at)) * rng.choice([1.0, 1.0, 0.35], len(at))
    t = np.arange(int(0.09 * RATE)) / RATE
    slap = through(rng.normal(size=len(t)), band(180, 1500, 1.5)) * np.exp(-t / 0.014) * np.minimum(1, t / 0.002)
    slaps = np.fft.irfft(np.fft.rfft(flaps) * np.fft.rfft(slap, n), n)
    air = shaped(rng, s, band(120, 700, 1.3)) * drifting(rng, s, 9, 0.4, 1.0)
    silk = shaped(rng, s, band(2500, 7000, 1.5)) * drifting(rng, s, 30, 0.0, 1.0) ** 2
    return slaps / slaps.std() * 0.45 + air * 0.6 + silk * 0.10


def motor(rng, s=8.0):
    """The drive of a lift: a big electric motor, a gearbox and rubber wheels."""
    t = np.arange(int(s * RATE)) / RATE
    out = np.zeros(len(t))
    for hz, loud in ((50, 0.7), (100, 1.0), (150, 0.45), (200, 0.30), (300, 0.18), (437.5, 0.16), (875, 0.07)):
        out += np.sin(2 * np.pi * hz * t + rng.uniform(0, 6)) * loud * (1 + 0.18 * np.sin(2 * np.pi * rng.integers(3, 30) / s * t))
    roll = shaped(rng, s, band(70, 480, 1.2)) * (0.75 + 0.25 * np.sin(2 * np.pi * 5 * t))
    rubber = shaped(rng, s, band(900, 2600, 1.6)) * (0.5 + 0.5 * np.sin(2 * np.pi * 9.5 * t)) ** 4
    return out * 0.30 + roll * 0.75 + rubber * 0.14


def forest(rng, s=24.0):
    """Firs in the wind, near and far."""
    gust = drifting(rng, s, 0.35, 0.2, 1.0)
    needles = shaped(rng, s, band(700, 3600, 1.1)) * gust**1.5 * drifting(rng, s, 3, 0.7, 1.0)
    trunks = shaped(rng, s, band(150, 700, 1.4)) * gust
    out = needles * 0.45 + trunks * 0.55
    creak_at = rng.uniform(2, s - 3, 2)
    t = np.arange(len(out)) / RATE
    for a in creak_at:  # a trunk creaks now and then
        k = (t > a) & (t < a + 0.9)
        u = (t[k] - a) / 0.9
        pulses = np.sin(2 * np.pi * np.cumsum(38 + 30 * np.sin(np.pi * u)) / RATE) > 0.96
        wood = through(np.concatenate([pulses.astype(float), np.zeros(2000)]), lambda f: peak(520, 60)(f) + 0.6 * peak(1150, 90)(f))[: k.sum()]
        out[k] += wood / (np.abs(wood).max() + 1e-9) * 0.35 * np.sin(np.pi * u)
    return out


def chirp(notes):
    """Small whistled notes: (start, length, from Hz, to Hz, loudness)."""
    end = max(a + b for a, b, *_ in notes) + 0.05
    out = np.zeros(int(end * RATE))
    for start, long, low, high, loud in notes:
        t = np.arange(int(long * RATE)) / RATE
        u = t / long
        hz = low + (high - low) * u + 40 * np.sin(2 * np.pi * 28 * t)
        voice = np.sin(2 * np.pi * np.cumsum(hz) / RATE)
        voice += 0.12 * np.sin(4 * np.pi * np.cumsum(hz) / RATE)
        i = int(start * RATE)
        out[i : i + len(t)] += voice * np.sin(np.pi * u) ** 0.7 * loud
    return out


def titmouse(rng):
    """A mountain tit: two high clear notes, a few times."""
    f, out = rng.uniform(0.94, 1.06), []
    for i in range(rng.integers(2, 5)):
        out += [(i * 0.42, 0.13, 5200 * f, 5000 * f, 1.0), (i * 0.42 + 0.17, 0.17, 3900 * f, 3750 * f, 0.9)]
    return outdoors(chirp(out), rng, 0.22, 1.2)


def chough(rng):
    """An alpine chough: a rolling, falling whistle, far up on the rocks."""
    f, out = rng.uniform(0.95, 1.05), []
    for i in range(rng.integers(1, 4)):
        t = np.arange(int(0.34 * RATE)) / RATE
        u = t / 0.34
        hz = (3300 - 1300 * u + 260 * np.sin(2 * np.pi * 31 * t)) * f
        phase = 2 * np.pi * np.cumsum(hz) / RATE
        call = (np.sin(phase) + 0.35 * np.sin(2 * phase) + 0.12 * np.sin(3 * phase)) * np.sin(np.pi * u) ** 0.6
        call *= 0.7 + 0.3 * np.sin(2 * np.pi * 31 * t)
        out.append(np.concatenate([call * rng.uniform(0.7, 1), np.zeros(int(rng.uniform(0.10, 0.30) * RATE))]))
    return outdoors(np.concatenate(out), rng, 0.45, 1.6)


def village(rng, s=26.0):
    """People on a terrace a little way off: steps in the snow, wood, cups, a cow bell somewhere."""
    n = int(s * RATE)
    out = shaped(rng, s, band(110, 420, 1.4)) * 0.10

    def put(sound, at, loud):
        k = (int(at * RATE) + np.arange(len(sound))) % n
        np.add.at(out, k, sound / np.abs(sound).max() * loud)

    for walk in range(3):
        at, pace = rng.uniform(0, s), rng.uniform(0.50, 0.62)
        for i in range(rng.integers(6, 11)):
            put(step(rng), at + i * pace * rng.uniform(0.96, 1.04), 0.16)
    for i in range(7):
        put(through(plank(rng), band(150, 1500)), rng.uniform(0, s), rng.uniform(0.08, 0.2))
    for i in range(5):
        hz = rng.uniform(2300, 3600)
        put(outdoors(tone(0.25, hz, 0.05) + 0.6 * tone(0.25, hz * 2.71, 0.03), rng, 0.3), rng.uniform(0, s), 0.10)
    for i in range(6):  # a cow bell hung on a door
        hz = rng.choice([620, 634])
        bell = tone(1.1, hz, 0.22) + 0.7 * tone(1.1, hz * 1.51, 0.14) + 0.4 * tone(1.1, hz * 2.38, 0.09)
        put(outdoors(bell, rng, 0.35, 1.4), 4 + i * 0.37 + (9 if i > 3 else 0) + rng.uniform(0, 0.1), 0.12)
    return out


# --- Short sounds --------------------------------------------------------------------------------


def step(rng):
    """A boot in cold snow: heel, then toe."""
    s = 0.42
    toe = rng.uniform(0.10, 0.15)
    press = bump(s, 0.012, 0.045) + 0.75 * bump(s, 0.02, 0.06, toe)
    f = rng.uniform(0.85, 1.15)
    ice = crunch(rng, 5200 * press, [(430 * f, 1.0), (900 * f, 1.0), (1800 * f, 0.7), (3400 * f, 0.4)], 0.0045, 1.6)
    squeak = np.sin(2 * np.pi * np.cumsum(420 * f + 160 * bump(s, 0.05, 0.05, 0.03)) / RATE) * bump(s, 0.03, 0.03, 0.03)
    return ice / np.abs(ice).max() + thud(s, 120, 70, 0.035) * 0.5 + squeak * 0.06


def plank(rng):
    """A boot on a wooden deck."""
    f = rng.uniform(0.85, 1.2)
    out = thud(0.35, 190 * f, 105 * f, 0.045)
    for hz, loud, decay in ((310, 0.5, 0.035), (540, 0.35, 0.022), (980, 0.2, 0.012)):
        out += tone(0.35, hz * f * rng.uniform(0.96, 1.04), decay) * loud
    grit = crunch(rng, 1500 * bump(0.35, 0.004, 0.03), [(1500, 1), (2900, 0.6)], 0.002, 1.8)
    return out + grit / (np.abs(grit).max() + 1e-9) * 0.18


def thump(rng, s=0.9):
    """Landing in snow: a deep whump, then what flew up comes down."""
    out = thud(s, 150, 48, 0.11) * 1.0 + through(rng.normal(size=int(s * RATE)), band(70, 420, 1.5)) * bump(s, 0.008, 0.09) * 1.6
    ice = crunch(rng, 9000 * bump(s, 0.006, 0.05) + 1200 * bump(s, 0.08, 0.16, 0.1), [(500, 1), (1100, 0.8), (2500, 0.5)], 0.004, 1.5)
    return outdoors(out + ice / np.abs(ice).max() * 0.55, rng, 0.07)


def tumble(rng, s=1.7):
    """Going head over heels."""
    out = np.zeros(int(s * RATE))
    at = 0.0
    for i in range(4):
        one = thump(rng, 0.6)[: len(out) - int(at * RATE)]
        out[int(at * RATE) :][: len(one)] += one * 0.8**i
        at += rng.uniform(0.22, 0.36)
    slide = through(rng.normal(size=len(out)), band(400, 3000, 1.1)) * bump(s, 0.15, 0.55)
    return out + slide * 0.35


def shed(rng, s=1.6):
    """Snow slides off a branch and patters down."""
    fall = through(rng.normal(size=int(s * RATE)), band(300, 2400, 1.0)) * bump(s, 0.16, 0.22, 0.05)
    bits = crunch(rng, 900 * bump(s, 0.3, 0.35, 0.15), [(600, 1), (1500, 0.6)], 0.005, 1.8)
    branch = thud(s, 95, 60, 0.05, 0.02)
    return fall * 0.8 + bits / np.abs(bits).max() * 0.6 + branch * 0.8 + thud(s, 90, 45, 0.09, 0.55) * 0.7


def gate(rng):
    """A plastic pole slaps the snow and whips back."""
    s = 0.7
    out = through(rng.normal(size=int(s * RATE)), band(700, 4200, 1.4)) * bump(s, 0.001, 0.010) * 2.2
    out += thud(s, 420, 210, 0.03) * 0.8 + tone(s, 1240 * rng.uniform(0.95, 1.05), 0.018) * 0.5
    out += through(rng.normal(size=int(s * RATE)), band(900, 3500, 1.4)) * bump(s, 0.05, 0.07, 0.10) * 0.35
    return out + thud(s, 260, 160, 0.03, 0.24) * 0.35


def clack(rng):
    """The grip of a cabin runs over the wheels of a tower."""
    s, out = 1.1, 0
    for i in range(8):
        at = i * 0.075 + rng.uniform(0, 0.006)
        f = rng.uniform(0.95, 1.06)
        out = out + thud(s, 210 * f, 120, 0.028, at) * 0.8
        ring = tone(s, 820 * f, 0.03) * 0.3 + tone(s, 1730 * f, 0.018) * 0.2
        out = out + np.concatenate([np.zeros(int(at * RATE)), ring])[: int(s * RATE)]
    return outdoors(out, rng, 0.06) + 0


def door(rng, s=1.3):
    """A cabin door: air, a roller and a soft click."""
    air = through(rng.normal(size=int(s * RATE)), band(1800, 7000, 1.5)) * bump(s, 0.02, 0.13)
    roll = through(rng.normal(size=int(s * RATE)), band(150, 900, 1.4)) * bump(s, 0.12, 0.35, 0.1)
    return air * 0.35 + roll * 0.6 + thud(s, 230, 130, 0.035, 0.86) * 0.9 + thud(s, 320, 210, 0.02, 0.93) * 0.4


def pole(rng):
    """A pole tip pricks the snow."""
    ice = crunch(rng, 6000 * bump(0.16, 0.002, 0.016), [(1300, 1), (2600, 0.8), (4300, 0.4)], 0.0025, 1.6)
    return ice / np.abs(ice).max() + tone(0.16, 930 * rng.uniform(0.9, 1.1), 0.012) * 0.15


def stroke(rng, s=0.62):
    """One push with a skate: the edge bites, slides out and lets go."""
    n = int(s * RATE)
    f = rng.uniform(0.9, 1.12)
    bite = crunch(rng, 5200 * bump(s, 0.035, 0.07) + 1500 * bump(s, 0.10, 0.12), [(2300 * f, 1.0), (3900 * f, 0.9), (6400 * f, 0.4)], 0.002, 1.6)
    low = through(rng.normal(size=n), band(900 * f, 3600 * f, 1.6)) * bump(s, 0.05, 0.10)
    high = through(rng.normal(size=n), band(3200 * f, 8200 * f, 1.6)) * bump(s, 0.13, 0.10)
    return bite / np.abs(bite).max() * 0.55 + low * 0.6 + high * 0.5 + thud(s, 150, 90, 0.03) * 0.25


def puck(rng, s=0.9):
    """Hard rubber against wood, and the ice rings."""
    f = rng.uniform(0.92, 1.08)
    knock = thud(s, 640 * f, 330 * f, 0.022) + tone(s, 1180 * f, 0.014) * 0.45 + tone(s, 2350 * f, 0.008) * 0.25
    ping = tone(s, 1900 * f, 0.09) * 0.05 + tone(s, 870 * f, 0.13) * 0.05
    return outdoors(knock + ping, rng, 0.12, 0.7)


def wing_open(rng, s=1.9):
    """Cloth streams out, fills cell by cell and snaps tight."""
    n = int(s * RATE)
    u = np.arange(n) / n
    cloth = through(rng.normal(size=n), band(350, 3000, 1.0)) * np.interp(u, [0, 0.12, 0.38, 0.5, 1], [0, 0.6, 1.0, 0.35, 0])
    beat = np.abs(np.sin(2 * np.pi * np.cumsum(np.interp(u, [0, 0.4, 1], [15, 34, 9])) / RATE)) ** 3
    out = cloth * (0.45 + 0.55 * beat)
    k = int(0.40 * n)
    snap = through(rng.normal(size=n), band(160, 2200, 1.2)) * bump(s, 0.004, 0.05, 0.40 * s) * 3.0
    out += snap + thud(s, 130, 62, 0.13, k / RATE) * 1.6
    return outdoors(out, rng, 0.10)


def wing_fold(rng, s=1.2):
    """The air goes out of the wing and it rustles together."""
    n = int(s * RATE)
    u = np.arange(n) / n
    beat = np.abs(np.sin(2 * np.pi * np.cumsum(np.interp(u, [0, 1], [26, 7])) / RATE)) ** 2
    out = through(rng.normal(size=n), band(280, 3600, 1.0)) * np.interp(u, [0, 0.08, 0.5, 1], [0, 1, 0.45, 0]) * (0.35 + 0.65 * beat)
    return out + thud(s, 100, 55, 0.08, 0.04) * 0.9


def leap(rng, s=0.6):
    """Skis leave the snow: a short scuff and a breath of air."""
    ice = crunch(rng, 5200 * bump(s, 0.02, 0.05), [(700, 1), (1500, 0.8), (3000, 0.5)], 0.0035, 1.6)
    n = int(s * RATE)
    air = through(rng.normal(size=n), band(400, 2200, 1.2)) * bump(s, 0.10, 0.13, 0.03)
    return ice / np.abs(ice).max() * 0.7 + air * 0.8


# --- Small bells for what is not a thing in the world: a flag raised, a ring flown through -------


def bell(note, seconds, decay):
    hz = 440 * 2 ** ((note - 69) / 12)
    t = np.arange(int(seconds * RATE)) / RATE
    tones = sum(loud * np.sin(2 * np.pi * hz * k * t) * np.exp(-t * k**0.7 / decay) for k, loud in ((1, 1.0), (2, 0.32), (3, 0.12), (4.2, 0.05)))
    return tones * np.minimum(1, t / 0.004)


def chord(notes, gap, seconds, decay):
    out = np.zeros(int((seconds + gap * len(notes)) * RATE))
    for i, note in enumerate(notes):
        one, at = bell(note, seconds, decay), int(i * gap * RATE)
        out[at : at + len(one)] += one
    return out


LOOPS = {"glide": (glide, 1), "powder": (powder, 1), "carve": (carve, 1), "scrape": (scrape, 1), "blade": (blade, 1), "wind": (two(wind), 2),
         "rush": (two(rush), 2), "whistle": (whistle, 1), "flutter": (flutter, 1), "motor": (motor, 1),
         "forest": (two(forest), 2), "village": (village, 1)}  # fmt: skip
SHORTS = {"step": (step, 6), "plank": (plank, 5), "thump": (thump, 3), "tumble": (tumble, 2), "shed": (shed, 3),
          "gate": (gate, 3), "clack": (clack, 2), "door": (door, 1), "pole": (pole, 3), "wing_open": (wing_open, 1),
          "stroke": (stroke, 5), "puck": (puck, 3),
          "wing_fold": (wing_fold, 1), "leap": (leap, 2), "titmouse": (titmouse, 4), "chough": (chough, 4)}  # fmt: skip
BELLS = {"ring": ((86, 93), 0.06, 1.0, 0.30, 0.35), "chime": ((81, 88), 0.09, 1.0, 0.32, 0.34),
         "flag": ((74, 78, 81, 86, 90), 0.13, 2.0, 0.65, 0.45), "tap": ((84,), 0.0, 0.25, 0.05, 0.25)}  # fmt: skip


def save(path, sound, loud):
    """loud: the highest peak. Short sounds end in silence."""
    sound = np.atleast_2d(sound.T).T
    sound = sound - sound.mean(0)
    sound = sound / np.abs(sound).max() * loud
    with wave.open(str(path), "wb") as out:
        out.setnchannels(sound.shape[1])
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes((sound * 32767).astype("<i2").tobytes())


def level(sound, rms):
    """Loops all get the same loudness; rare peaks are bent instead of cut."""
    return np.tanh(sound / sound.std() * rms / 0.9) * 0.9


def job(args):
    kind, name, i, folder = args
    if kind == "loop":
        sound = level(LOOPS[name][0](rng_of(name)), 0.16)
        with tempfile.TemporaryDirectory() as tmp:
            save(f"{tmp}/a.wav", sound, np.abs(sound).max())
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{tmp}/a.wav", "-c:a", "libvorbis", "-q:a", "3",
                            "-fflags", "+bitexact", "-flags:a", "+bitexact", str(folder / f"{name}.ogg")], check=True)  # fmt: skip
    elif kind == "short":
        make, count = SHORTS[name]
        sound = make(rng_of(f"{name}{i}"))
        n = min(len(sound), int(0.03 * RATE))
        sound[-n:] *= np.linspace(1, 0, n)
        save(folder / (f"{name}_{i + 1}.wav" if count > 1 else f"{name}.wav"), sound, 0.8)
    else:
        *how, loud = BELLS[name]
        save(folder / f"{name}.wav", chord(*how), loud)
    return name


def main(world, small):
    for more in sorted(Path(__file__).parent.glob("sound_*.py")):
        module = import_module(more.stem)
        for table, mine in ((LOOPS, "LOOPS"), (SHORTS, "SHORTS"), (BELLS, "BELLS")):
            table.update(getattr(module, mine, {}))
    world, small = Path(world), Path(small)
    world.mkdir(parents=True, exist_ok=True)
    jobs = [("loop", n, 0, world) for n in LOOPS]
    jobs += [("short", n, i, world) for n, (_, count) in SHORTS.items() for i in range(count)]
    jobs += [("bell", n, 0, small) for n in BELLS]
    with Pool() as pool:
        print("wrote", len(pool.map(job, jobs, chunksize=1)), "sounds")


if __name__ == "__main__":
    main(*sys.argv[1:3])
