"""What snowboards and sledges sound like. Part of make_sounds.py."""
import numpy as np

from make_sounds import RATE, band, bump, crunch, drifting, peak, shaped, thud, through, tone


def rattle(rng, s=8.0):
    """A wooden sledge: steel under the runners hisses low, and every bump makes the slats knock."""
    hiss = shaped(rng, s, lambda f: band(420, 2600, 1.3)(f) * (1 + peak(1150, 300)(f))) * drifting(rng, s, 12, 0.5, 1.0)
    n = int(s * RATE)
    bumps = np.where(rng.random(n) < drifting(rng, s, 3, 5, 26) / RATE, rng.uniform(0.25, 1.0, n) ** 1.6, 0)
    wood = np.zeros(n)
    t = np.arange(int(0.16 * RATE)) / RATE
    # Every slat and post has its own note.
    for hz, ring, loud in ((212, 0.030, 1.0), (347, 0.022, 0.9), (518, 0.016, 0.7), (815, 0.010, 0.45), (1290, 0.006, 0.3)):
        part = bumps * (rng.random(n) < 0.6)
        knock = np.sin(2 * np.pi * hz * t) * np.exp(-t / ring) * np.minimum(1, t / 0.0006)
        wood += np.fft.irfft(np.fft.rfft(part) * np.fft.rfft(knock, n), n) * loud
    grit = crunch(rng, drifting(rng, s, 9, 200, 1300), [(900, 1.0), (1900, 0.6)], 0.003, 2.0)
    return hiss * 0.42 + wood / wood.std() * 0.42 + grit / grit.std() * 0.22


def strap(rng, s=0.42):
    """A binding is pulled tight: a boot steps in, and a ratchet clicks."""
    out = thud(s, 170, 95, 0.03) * 0.8
    out += through(rng.normal(size=int(s * RATE)), band(500, 3000, 1.2)) * bump(s, 0.008, 0.03) * 0.35
    for i in range(4):
        at = 0.11 + i * (0.045 + rng.uniform(-0.004, 0.004))
        k = int(at * RATE)
        click = tone(0.03, 2500 * rng.uniform(0.94, 1.06), 0.0035) + 0.6 * tone(0.03, 4700 * rng.uniform(0.95, 1.05), 0.002)
        out[k : k + len(click)] += click[: len(out) - k] * (0.5 + 0.12 * i)
    return out


def whee(rng, s=0.95):
    """Somebody enjoys the jump: a high, short "whee!"."""
    s = s * rng.uniform(0.85, 1.12)
    n = int(s * RATE)
    u = np.linspace(0, 1, n)
    top = rng.uniform(700, 840)
    hz = np.interp(u, [0, 0.16, 0.45, 1], [top * 0.62, top * 0.97, top, top * 0.60])
    soft = np.hanning(int(0.12 * RATE))
    hz = np.convolve(np.pad(hz, len(soft) // 2, mode="edge"), soft / soft.sum(), "same")[len(soft) // 2 :][:n]
    hz *= 1 + 0.012 * np.sin(2 * np.pi * 6.1 * u * s) * np.minimum(1, u * 4) + 0.006 * (drifting(rng, s, 14)[:n] - 0.5)
    phase = 2 * np.pi * np.cumsum(hz) / RATE
    # From a "w" with round lips to a wide "ee".
    open_ = np.clip(u / 0.13, 0, 1)
    out = np.zeros(n)
    for k in range(1, 12):
        f = hz * k
        first, second, third = 430 + 0 * u, 850 + (2650 - 850) * open_, 2700 + 700 * open_
        loud = 1.0 / (1 + ((f - first) / 260) ** 2) + 0.55 / (1 + ((f - second) / 260) ** 2) + 0.30 / (1 + ((f - third) / 420) ** 2)
        out += np.sin(phase * k + rng.uniform(0, 6)) * (loud + 0.03) / k**0.55
    breath = through(rng.normal(size=n), band(2200, 7000, 1.4)) * 0.05
    shape = np.interp(u, [0, 0.07, 0.3, 0.7, 1], [0, 0.55, 1.0, 0.7, 0])
    return (out / np.abs(out).max() + breath) * shape


LOOPS = {"rattle": (rattle, 1)}
SHORTS = {"strap": (strap, 2), "whee": (whee, 3)}
