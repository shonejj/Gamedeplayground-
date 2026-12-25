"""The colossal landmarks: a ring of rock and an arch of blue ice. They are modelled at a tenth of their
size, so that light and snow reach as far into them as they would on something so big; places/landmarks.gd puts them up
ten times larger. Their colours are the shader's own, see places/colossal.gdshader."""
import numpy as np

from noise import fbm, ridged
from parts import Part, model, norm


def rough(p, size, seed, octaves=3):
    """Bumps on a curved surface, from two flat pictures of noise seen from different sides."""
    p = np.asarray(p) / size
    a = fbm(p[..., 0] + 0.31 * p[..., 1], p[..., 2] - 0.27 * p[..., 1], seed, octaves)
    b = fbm(p[..., 1] + 0.4 * p[..., 0], p[..., 1] * 0.2 - p[..., 2] + p[..., 0], seed + 5, octaves)
    return a + b


def limb(line, wide, deep, sides, bump, size, seed, closed=False, turn=0.0):
    """Rows of points around a bent line. wide and deep: half the thickness across the bend and along it."""
    line = np.asarray(line, float)
    n = len(line)
    rows = []
    for i in range(n):
        before, after = (line[(i - 1) % n], line[(i + 1) % n]) if closed else (line[max(i - 1, 0)], line[min(i + 1, n - 1)])
        way = norm(after - before)
        flat = np.array([0.0, 0.0, 1.0])  # every line lies in a plane that looks along z
        out = norm(np.cross(way, flat))
        a = np.arange(sides) * 2 * np.pi / sides + turn
        rows.append(line[i] + np.outer(np.cos(a) * wide[i], out) + np.outer(np.sin(a) * deep[i], flat))
    rows = np.array(rows)
    middle = line[:, None]
    away = rows - middle
    rows = middle + away * (1 + bump * rough(rows, size, seed)[..., None])
    if closed:
        rows = np.concatenate([rows, rows[:1]])
    return rows


@model("sun_gate")
def sun_gate(_):
    """A ring of rock 100 m across, broken out of a ridge by frost: thick at the foot, thin above."""
    p = Part(3)
    a = np.linspace(0, 2 * np.pi, 72, endpoint=False) - np.pi / 2
    low = 0.5 - 0.5 * np.sin(a)
    far = 4.4 + 0.5 * fbm(np.cos(a) * 1.7 + 9, np.sin(a) * 1.7, 5, 3)
    line = np.column_stack([np.cos(a) * far * 1.06, np.sin(a) * far + 3.5, 0.4 * fbm(np.cos(a) * 1.3, np.sin(a) * 1.3, 8, 2)])
    thick = 0.72 + 0.95 * low**1.6 + 0.35 * fbm(np.cos(a) * 3, np.sin(a) * 3 + 4, 6, 3)
    p.skin(limb(line, thick, thick * 1.35, 14, 0.42, 1.5, 11, closed=True), "stone", closed=True, smooth=False, flip=True)
    return p


@model("blue_door")
def blue_door(_):
    """What is left of a glacier's gate: an arch of clear ice, with icicles below."""
    p = Part(5)
    t = np.linspace(-1, 1, 44)
    line = np.column_stack([t * 4.0 + 0.5 * t**3, 5.6 * (1 - np.abs(t) ** 2.6) - 0.9, 0.35 * np.sin(t * 2.0)])
    thick = 0.62 + 0.95 * np.abs(t) ** 2.4
    p.skin(limb(line, thick, thick * 1.5, 14, 0.26, 2.0, 21), "snow", closed=True, flip=True)
    rng = np.random.default_rng(4)
    for _k in range(26):
        s = rng.uniform(-0.72, 0.72)
        i = int((s + 1) / 2 * 43)
        long = rng.uniform(0.35, 1.5) * (1 - s * s)
        top = line[i] + [0, -thick[i] * 0.75, rng.uniform(-0.6, 0.6) * thick[i]]
        p.tube(top, top - [0, long, 0], 0.13 * long**0.5, "snow", r2=0.01, sides=6, caps=False)
    return p
