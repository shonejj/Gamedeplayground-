"""What the air itself sounds like in different places, and a few things heard now and then."""
import numpy as np

from make_sounds import RATE, band, bump, drifting, shaped, through, tone


def air_summit(rng, s=16.0):
    """Thin and high, with a note of wind over an edge that comes and goes."""
    gust = drifting(rng, s, 0.5, 0.2, 1.0)
    thin = shaped(rng, s, band(700, 3800, 1.6)) * gust**1.5
    edge = shaped(rng, s, band(1500, 1750, 9)) * drifting(rng, s, 0.6, 0.0, 1.0) ** 4
    return thin * 0.6 + edge * 0.35 + shaped(rng, s, band(60, 220, 1.5)) * gust * 0.4


def air_forest(rng, s=18.0):
    """Soft and dull under the trees; now and then wood creaks in the cold."""
    out = shaped(rng, s, band(90, 650, 1.4)) * drifting(rng, s, 0.3, 0.45, 1.0)
    for start in (3.1, 9.7, 14.2):
        long = 0.5
        t = np.arange(int(long * RATE)) / RATE
        hz = rng.uniform(150, 260) * (1 + 0.12 * np.sin(2 * np.pi * 3 * t))
        phase = 2 * np.pi * np.cumsum(hz) / RATE
        ticks = (np.sin(phase * 0.12) > 0.2) * np.sin(phase)
        piece = through(ticks, band(120, 900, 1.5)) * np.sin(np.pi * t / long)
        k = int(start * RATE)
        out[k : k + len(piece)] += piece * 1.6
    return out


def air_gorge(rng, s=14.0):
    """A low hum between walls, and water somewhere that drips."""
    out = shaped(rng, s, band(45, 170, 2.2)) * drifting(rng, s, 0.25, 0.6, 1.0)
    out += shaped(rng, s, band(260, 420, 4)) * drifting(rng, s, 0.4, 0.0, 0.5)
    for start in (1.3, 4.8, 6.1, 10.4, 12.0):
        drop = tone(0.25, rng.uniform(900, 1500), 0.04)
        for late, loud in ((0.0, 1.0), (0.19, 0.4), (0.43, 0.18)):
            k = int((start + late) * RATE)
            out[k : k + len(drop)] += drop * loud * 1.3
    return out


def _ping(rng, s):
    """Ice cracking far off: high tones travel faster through it, so it arrives as a falling chirp."""
    t = np.arange(int(s * RATE)) / RATE
    hz = 280 + 3200 * np.exp(-t / rng.uniform(0.05, 0.09))
    out = np.sin(2 * np.pi * np.cumsum(hz) / RATE) * np.exp(-t / (s * 0.3))
    return out * np.minimum(1, t / 0.004)


def air_lake(rng, s=20.0):
    """Nearly silent: a breath of wind over the ice and a far ping."""
    out = shaped(rng, s, band(150, 900, 1.3)) * drifting(rng, s, 0.2, 0.3, 0.8) * 0.45
    for start in (4.5, 13.0):
        piece = _ping(rng, 1.2)
        k = int(start * RATE)
        out[k : k + len(piece)] += piece * 0.9
    return out


def air_cloud(rng, s=12.0):
    """Muffled, as with a scarf over both ears."""
    return shaped(rng, s, band(60, 300, 2.5)) * drifting(rng, s, 0.3, 0.55, 1.0)


def raven(rng, s=1.1):
    out = np.zeros(int(s * RATE))
    for start in (0.02, 0.48):
        t = np.arange(int(0.3 * RATE)) / RATE
        u = t / 0.3
        hz = (560 - 130 * u) * rng.uniform(0.96, 1.04)
        phase = 2 * np.pi * np.cumsum(hz) / RATE
        voice = sum(np.sin(phase * k) / k for k in range(1, 9))
        voice *= (0.6 + 0.4 * np.sin(2 * np.pi * 62 * t)) * np.sin(np.pi * u) ** 0.5
        k = int(start * RATE)
        out[k : k + len(t)] += through(voice, band(500, 2400, 2))
    return out


def ice_ping(rng, s=1.0):
    return _ping(rng, s)


def snow_slide(rng, s=1.3):
    """Snow slipping off a branch."""
    hiss = through(rng.normal(size=int(s * RATE)), band(900, 5000, 1.3)) * bump(s, 0.12, 0.25, 0.1)
    thump = through(rng.normal(size=int(s * RATE)), band(60, 300, 1.8)) * bump(s, 0.02, 0.09, 0.55)
    return hiss * 0.6 + thump * 1.4


def far_rumble(rng, s=3.0):
    low = through(rng.normal(size=int(s * RATE)), band(28, 140, 2.2))
    return low * bump(s, 0.6, 0.8, 0.1)


LOOPS = {name: (make, 1) for name, make in (("air_summit", air_summit), ("air_forest", air_forest),
         ("air_gorge", air_gorge), ("air_lake", air_lake), ("air_cloud", air_cloud))}  # fmt: skip
SHORTS = {"raven": (raven, 2), "ice_ping": (ice_ping, 2), "snow_slide": (snow_slide, 2), "far_rumble": (far_rumble, 1)}
