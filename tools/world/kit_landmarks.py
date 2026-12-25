"""The colossal landmarks: rings of rock, arches, ribs and towers of blue ice. They are modelled at a tenth of their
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


@model("ice_rib")
def ice_rib(_):
    """One rib of a whale as long as a street. Two of them, face to face, make a gate."""
    p = Part(6)
    t = np.linspace(0, 1, 26)
    bend = np.pi * 0.62 * t
    line = np.column_stack([-3.0 - 0.7 * np.sin(np.pi * t) + 2.75 * t**2.4, 5.2 * np.sin(bend * 0.82) - 0.7, 0.5 * np.sin(np.pi * t)])
    thick = 0.50 * (1 - t) ** 0.65 + 0.05
    p.skin(limb(line, thick, thick * 0.72, 10, 0.16, 1.4, 31), "snow", closed=True, flip=True)
    return p


@model("serac_0", "serac_1", "serac_2")
def serac(k):
    """A tower of ice where a glacier breaks."""
    p = Part(40 + k)
    rng = np.random.default_rng(50 + k)
    sides = 7
    a = (np.arange(sides) + rng.uniform(-0.3, 0.3, sides)) * 2 * np.pi / sides
    r = rng.uniform(0.7, 1.25, sides)
    high = [2.6, 1.7, 3.4][k]
    lean = rng.uniform(-0.25, 0.25, 2)
    rows = []
    for t, s in ((-0.4, 1.12), (0.15, 1.05), (0.42, 0.98), (0.44, 0.90), (0.8, 0.84), (1.0, 0.72)):
        ring = np.column_stack([np.cos(a) * r * s + lean[0] * t * high, np.full(sides, t * high), np.sin(a) * r * s + lean[1] * t * high])
        ring[:, 1] += (np.cos(a - 1.0) * 0.22 * high * 0.4) * max(t, 0)
        rows.append(ring * [1, 1, 1] + rng.normal(0, 0.05, (sides, 3)))
    rows.append(np.repeat(rows[-1].mean(0)[None] + [0, 0.12, 0], sides, 0))
    p.skin(rows, "snow", closed=True, smooth=False, flip=True)
    return p


@model("needle")
def needle(_):
    """A finger of granite 250 m high. Its foot stands 1 below the origin, its flat top at 24."""
    p = Part(7)
    t = np.linspace(0, 1, 34)
    high = -1 + 25 * t
    shoulders = 0.55 * (1 - np.clip((t - 0.16) / 0.03, 0, 1)) + 0.38 * (1 - np.clip((t - 0.47) / 0.02, 0, 1)) + 0.2 * (1 - np.clip((t - 0.74) / 0.02, 0, 1))
    wide = 0.98 + 0.45 * (1 - t) + shoulders + 0.12 * np.sin(t * 23)
    line = np.column_stack([0.35 * np.sin(t * 5) * (1 - t), high, np.zeros_like(t)])
    rows = limb(line, wide, wide * 0.9, 15, 0.30, 1.3, 71)
    rows[-1] = rows[-1] * [1, 0, 1] + [0, 24.0, 0]
    rows[-2, :, 1] = np.minimum(rows[-2, :, 1], 23.7)
    p.skin(rows, "stone", closed=True, smooth=False, flip=True)
    p.add(rows[-1], [[0, *range(k, k + 2)][::-1] for k in range(1, 14)], "stone")
    return p


@model("sleeper_0", "sleeper_1")
def sleeper(k):
    """A boulder as big as a house that a glacier left standing on a thin neck."""
    p = Part(60 + k)
    t = np.linspace(0, 1, 15)
    high = np.array([-0.5, -0.1, 0.3, 0.62, 0.8, 0.9, 1.05, 1.3, 1.65, 2.05, 2.4, 2.65, 2.82, 2.92, 2.95]) * [1.0, 0.92][k]
    wide = np.array([1.0, 0.72, 0.46, 0.36, 0.42, 0.72, 1.12, 1.42, 1.55, 1.5, 1.3, 1.0, 0.66, 0.32, 0.02]) * [1.0, 1.12][k]
    line = np.column_stack([0.22 * np.maximum(t - 0.35, 0) * [1, -1.6][k], high, 0.1 * t])
    p.skin(limb(line, wide, wide * [1.25, 0.95][k], 13, 0.30, 1.1, 81 + k), "stone", closed=True, smooth=False, flip=True)
    return p
