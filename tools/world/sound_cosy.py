"""Sounds of things to enjoy: the bell on the summit, snowballs, a mug set down on wood."""
import numpy as np

from make_sounds import RATE, band, bump, crunch, thud, through, tone


def summit_bell(rng, s=7.5):
    """A bronze bell tuned like church bells are: an octave below the note, a minor third, a fifth and an octave above
    it. Each part comes twice, a hair apart, because no bell is quite round: that is what makes it sing. Then the
    mountains answer, each later, softer and duller."""
    note, n = 392.0, int(s * RATE)
    t = np.arange(n) / RATE
    out = np.zeros(n)
    for part, loud, decay in ((0.5, 0.55, 3.4), (1.0, 0.80, 2.3), (1.2, 0.70, 1.9), (1.5, 0.28, 1.3), (2.0, 1.0, 1.25), (2.52, 0.30, 0.6),
                              (3.0, 0.42, 0.55), (4.05, 0.28, 0.32), (5.3, 0.16, 0.18), (6.7, 0.09, 0.10)):  # fmt: skip
        beat = rng.uniform(0.25, 0.7)
        for side in (-1, 1):
            out += loud * 0.5 * np.sin(2 * np.pi * (note * part + side * beat) * t + rng.uniform(0, 6)) * np.exp(-t / decay)
    out *= np.minimum(1, t / 0.0025)
    out += through(rng.normal(size=n), band(900, 4200)) * np.exp(-t / 0.018) * 0.35  # iron on bronze
    dry = out.copy()
    for late, loud, high in ((0.62, 0.30, 1500), (1.15, 0.20, 1000), (1.95, 0.13, 700)):
        k = int(late * RATE)
        out[k:] += through(dry, band(120, high, 1.5))[: n - k] * loud
    return out * np.minimum(1, (s - t) / 1.2)


def throw(rng, s=0.34):
    air = through(rng.normal(size=int(s * RATE)), band(500, 2400, 1.3))
    return air * bump(s, 0.09, 0.055, 0.02)


def splat(rng, s=0.5):
    """A snowball bursts: one soft knock, then crumbs."""
    crumbs = crunch(rng, 9000 * bump(s, 0.003, 0.035) + 500 * bump(s, 0.03, 0.12), [(520, 1.0), (1200, 0.8), (2600, 0.4)], 0.004, 1.7)
    return crumbs / np.abs(crumbs).max() * 0.75 + thud(s, 190, 85, 0.035) * 0.8


def mug(rng, s=0.5):
    """Enamel on wood."""
    ring = sum(tone(s, hz * rng.uniform(0.99, 1.01), d) * a for hz, d, a in ((1240, 0.045, 0.5), (2830, 0.030, 0.35), (4310, 0.018, 0.2)))
    return ring + thud(s, 330, 190, 0.030) * 0.9


SHORTS = {"summit_bell": (summit_bell, 1), "throw": (throw, 2), "splat": (splat, 3), "mug": (mug, 2)}
