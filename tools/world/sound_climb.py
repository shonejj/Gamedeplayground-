"""Sounds of climbing: a glove on stone, a boot that finds a ledge, an axe, front points, small stones."""
import numpy as np

import make_sounds as m


def grab(rng, s=0.30):
    """A glove slaps onto rock and rubs a little."""
    f = rng.uniform(0.85, 1.15)
    n = int(s * m.RATE)
    rub = m.through(rng.normal(size=n), m.band(500 * f, 2600 * f, 1.6)) * m.bump(s, 0.02, 0.05, 0.02)
    slap = m.through(rng.normal(size=n), m.band(250 * f, 1500 * f, 1.5)) * m.bump(s, 0.002, 0.018)
    return slap * 0.9 + rub * 0.35 + m.thud(s, 210 * f, 110 * f, 0.03) * 0.8


def scuff(rng, s=0.34):
    """The edge of a boot scrapes over stone and holds."""
    f = rng.uniform(0.85, 1.2)
    grit = m.crunch(rng, 4200 * m.bump(s, 0.02, 0.05), [(1200 * f, 1.0), (2300 * f, 0.8), (4100 * f, 0.4)], 0.002, 1.7)
    return grit / (np.abs(grit).max() + 1e-9) * 0.7 + m.thud(s, 180 * f, 95 * f, 0.03) * 0.7


def axe(rng, s=0.75):
    """A pick goes into hard ice: a dry knock, a short ring of the steel, splinters."""
    f = rng.uniform(0.93, 1.08)
    chips = m.crunch(rng, 7000 * m.bump(s, 0.002, 0.03) + 260 * m.bump(s, 0.03, 0.14, 0.05),
                     [(1700 * f, 1.0), (3100 * f, 0.9), (5600 * f, 0.6)], 0.0025, 1.5)  # fmt: skip
    out = chips / (np.abs(chips).max() + 1e-9) * 0.75 + m.thud(s, 260 * f, 120 * f, 0.045) * 0.9
    for hz, loud, decay in ((1870, 0.10, 0.07), (3140, 0.08, 0.05), (4720, 0.05, 0.035)):
        out += m.tone(s, hz * f, decay) * loud
    return out


def kick(rng, s=0.45):
    """Front points: like the axe, but lower and with more snow."""
    f = rng.uniform(0.9, 1.1)
    chips = m.crunch(rng, 6000 * m.bump(s, 0.004, 0.035) + 300 * m.bump(s, 0.03, 0.09, 0.04),
                     [(700 * f, 1.0), (1500 * f, 0.9), (3000 * f, 0.5)], 0.004, 1.5)  # fmt: skip
    return chips / (np.abs(chips).max() + 1e-9) * 0.7 + m.thud(s, 150 * f, 70 * f, 0.05)


def pebbles(rng, s=1.7):
    """A few small stones break off, hit the wall and are gone."""
    out = np.zeros(int(s * m.RATE))
    at, wait = 0.02, 0.05
    for i in range(int(rng.integers(6, 11))):
        f = rng.uniform(0.7, 1.4)
        knock = m.thud(0.12, 900 * f, 520 * f, 0.010) + m.tone(0.12, 1900 * f, 0.007) * 0.5
        k = int(at * m.RATE)
        n = min(len(knock), len(out) - k)
        if n <= 0:
            break
        out[k : k + n] += knock[:n] * rng.uniform(0.3, 1.0) * np.exp(-at * 1.3)
        at, wait = at + wait * rng.uniform(0.5, 1.6), wait * 1.25
    return m.outdoors(out, rng, 0.12, 0.6)


SHORTS = {"grab": (grab, 4), "scuff": (scuff, 4), "axe": (axe, 4), "kick": (kick, 4), "pebbles": (pebbles, 2)}
