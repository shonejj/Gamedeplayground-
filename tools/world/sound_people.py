"""What people sound like when they meet. Part of make_sounds.py."""
import numpy as np

from make_sounds import RATE, band, through, thud


def clap(rng, s=0.30):
    """Two thick gloves: a short dull smack with a little cloth in it, no sharp crack."""
    n = int(s * RATE)
    t = np.arange(n) / RATE
    smack = through(rng.normal(size=n), band(420 * rng.uniform(0.9, 1.1), 2300, 1.3)) * np.exp(-t / 0.013)
    # The palms do not land all at once.
    late = int(rng.uniform(0.004, 0.008) * RATE)
    smack[late:] += 0.6 * smack[: n - late]
    cloth = through(rng.normal(size=n), band(1500, 5200, 1.5)) * np.exp(-t / 0.045) * 0.13
    return smack * np.minimum(1, t / 0.0008) + cloth + thud(s, 210, 130, 0.022)[:n] * 0.7


SHORTS = {"clap": (clap, 3)}
