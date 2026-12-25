"""Things to ride down on: snowboards, powder surfers, sledges and an airboard. Part of make_kit.py.

They are as big as real ones and lie on the snow with their noses at -z, the middle between both feet at the
origin. People and what belongs to them are drawn 1.25 times as large, see RiderBody.SIZE.
"""
import numpy as np

from parts import Part, model

BLACK = "paint#23272f!"


def flat(p, points, y, material):
    """A picture on the deck: a shape seen from above, points (x, z)."""
    q = np.array(points, float)
    if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) > 0:
        q = q[::-1]
    p.add(np.column_stack([q[:, 0], np.full(len(q), y), q[:, 1]]), [tuple(range(len(q)))], material)


def circle(x, z, r, n=18):
    a = np.arange(n) * 2 * np.pi / n
    return np.column_stack([x + np.cos(a) * r, z + np.sin(a) * r])


def plank(p, zs, left, right, rise, thick, top, side, base):
    """A board: for every z where its left and right edge are, how high its base lies, and its colours."""
    rows = []
    for z, a, b, y, t in zip(zs, left, right, rise, thick):
        cut = np.linspace(a, b, 5)
        # The deck is a little rounded, the edges are thin.
        up = y + t * np.array([0.55, 0.95, 1.0, 0.95, 0.55])
        rows.append([(a, y, z), *[(x, h, z) for x, h in zip(cut, up)], (b, y, z)])
    rows = np.array(rows)
    p.skin(rows[:, 1:6], top, flip=True)
    p.skin(rows[:, [6, 0]], base, flip=True)
    p.skin(rows[:, [0, 1]], side, flip=True).skin(rows[:, [5, 6]], side, flip=True)
    for row, flip in ((rows[0], False), (rows[-1], True)):
        p.add(row, [tuple(range(7)) if flip else tuple(range(7))[::-1]], side)
    return rows


def binding(p, z, turn, tint):
    """A plate, a high back behind the heel (at -x) and two straps, turned like the foot that stands in it."""
    q = Part(3)
    q.box((0.0, 0.008, 0), (0.24, 0.016, 0.115), BLACK).box((0.0, 0.018, 0), (0.12, 0.012, 0.10), f"paint#{tint}!")
    # The back leans forward and is cupped around the calf.
    rows = []
    for h, back, half in ((0.02, -0.135, 0.050), (0.09, -0.150, 0.058), (0.17, -0.140, 0.055), (0.225, -0.128, 0.036)):
        a = np.linspace(-1.1, 1.1, 6)
        rows.append([(back + 0.045 * (1 - np.cos(t)), h, half * np.sin(t) / np.sin(1.1)) for t in a])
    q.skin(rows, f"paint#{tint}!").skin(rows, BLACK, flip=True)
    for x, high in ((0.075, 0.075), (-0.045, 0.125)):
        a = np.linspace(0, np.pi, 8)
        arc = [(x + 0.02 * np.sin(t), 0.02 + high * np.sin(t) ** 0.7, 0.062 * np.cos(t)) for t in a]
        for i in range(len(arc) - 1):
            q.beam(arc[i], arc[i + 1], 0.034, 0.008, BLACK, (1, 0, 0) if abs(arc[i + 1][2] - arc[i][2]) > 0.02 else (0, 0, 1))
    p.join(q, (0, 0.012, z), yaw=turn)


# Deck, edge of the picture, first and second colour of the picture, bindings, base.
SHEETS = (
    ("f1e6d2", "e0563a", "f2a93b", "2c3a5c", "e0563a", "2c3a5c"),
    ("16364f", "2fa7a0", "f3f1ea", "e9c46a", "2fa7a0", "2fa7a0"),
    ("f4f2ee", "8b5fb0", "ef8fa3", "3f7f6b", "3a3f4b", "ef8fa3"),
)


@model("snowboard", "snowboard_b", "snowboard_c")
def snowboard(k):
    p = Part(60 + k)
    deck, one, two, three, strap, base = SHEETS[k]
    long, tip = 0.78, 0.17  # half of its length, and how much of that is a round end
    zs = np.concatenate([-long + tip * (1 - np.cos(np.linspace(0, np.pi / 2, 8))), np.linspace(-long + tip, long - tip, 17)[1:-1], long - tip * (1 - np.cos(np.linspace(np.pi / 2, 0, 8)))])
    a = np.abs(zs)
    waist = 0.122 + 0.024 * (np.minimum(a, long - tip) / (long - tip)) ** 2
    half = np.where(a > long - tip, waist * np.sqrt(np.clip(1 - ((a - long + tip) / tip) ** 2, 0, 1)) + 0.004, waist)
    rise = 0.072 * np.clip((a - 0.56) / 0.22, 0, 1) ** 1.7
    thick = 0.017 - 0.006 * (a / long) ** 2
    plank(p, zs, -half, half, rise, thick, f"paint#{deck}!", "steel!", f"paint#{base}!")
    y = 0.0185
    # A mountain with the sun behind it between the feet, and bands of colour towards both ends.
    flat(p, circle(0.0, -0.045, 0.072), y, f"paint#{two}!")
    flat(p, [(-0.118, 0.06), (-0.052, -0.050), (-0.022, -0.010), (0.020, -0.085), (0.118, 0.06)], y + 0.001, f"paint#{one}!")
    flat(p, [(0.020, -0.085), (-0.004, -0.045), (0.012, -0.050), (0.024, -0.035), (0.046, -0.050)], y + 0.002, "paint#ffffff!")
    for s in (-1, 1):
        for z0, z1, tint in ((0.39, 0.435, one), (0.445, 0.475, two), (0.485, 0.505, three)):
            w0, w1 = 0.112, 0.115
            flat(p, [(-w0, s * (z0 + 0.025)), (w0, s * (z0 - 0.025)), (w1, s * (z1 - 0.025)), (-w1, s * (z1 + 0.025))], y - 0.0025, f"paint#{tint}!")
    binding(p, -0.26, 15, strap)
    binding(p, 0.26, -9, strap)
    return p


@model("surfer", "surfer_b", "surfer_c")
def surfer(k):
    """A board for deep snow: wide nose, a tail like a swallow's, and nothing that holds the feet."""
    p = Part(64 + k)
    wood, rail, pad, band = (
        ("planks#e8b777!", "paint#2f8f92!", "paint#f1eadb!", "paint#e0563a!"),
        ("paint#f2ede2!", "paint#d9573f!", "paint#2c3a5c!", "paint#f0b429!"),
        ("paint#23425e!", "paint#f0b429!", "paint#e8e2d4!", "paint#e88aa0!"),
    )[k]
    nose, split, end = -0.86, 0.40, 0.74
    zs = nose + (split - nose) * np.linspace(0, 1, 22) ** 1.5
    t = (zs - nose) / (end - nose)

    def half(t):
        """Half the width, from the nose to the ends of the tail."""
        return 0.215 * np.interp(t, [0, 0.03, 0.08, 0.16, 0.28, 0.45, 0.62, 0.80, 1.0], [0.05, 0.28, 0.52, 0.78, 0.96, 1.0, 0.93, 0.80, 0.62])

    def rise(z):
        return 0.20 * np.clip((-z - 0.22) / 0.64, 0, 1) ** 2.0 + 0.012 * np.clip((z - 0.45) / 0.3, 0, 1)

    def thick(z):
        return 0.026 - 0.008 * np.abs(z / 0.86) ** 2

    plank(p, zs, -half(t), half(t), rise(zs), thick(zs), wood, rail, rail)
    ends = np.linspace(split, end, 8)
    e = (ends - split) / (end - split)
    out = half((ends - nose) / (end - nose))
    gap = 0.115 * e**1.3
    outer = np.maximum(out * np.where(e > 0.8, np.sqrt(np.clip(1 - ((e - 0.8) / 0.2) ** 2 * 0.55, 0, 1)), 1), gap + 0.012)
    for s in (-1, 1):
        a, b = (gap, outer) if s > 0 else (-outer, -gap)
        plank(p, ends, a, b, rise(ends), thick(ends), wood, rail, rail)
    # Grip for the boots: rows of little bars, and a pin line along the rails.
    for z0, rows in ((-0.34, 5), (0.14, 6)):
        for i in range(rows):
            z = z0 + i * 0.047
            w = 0.125 if i % 2 else 0.145
            p.box((0, rise(z) + thick(z) + 0.004, z + 0.0), (2 * w, 0.009, 0.026), pad, 0.92, along=0)
    line = np.linspace(-0.62, 0.36, 12)
    for s in (-1, 1):
        pts = [(s * (half((z - nose) / (end - nose)) - 0.028), rise(z) + thick(z) * 0.98 + 0.002, z) for z in line]
        for a, b in zip(pts, pts[1:]):
            p.beam(a, b, 0.010, 0.004, band)
    flat(p, circle(0, -0.47, 0.052), rise(-0.47) + thick(-0.47) + 0.010, band)
    # A cord to the front ankle, so that it does not run away.
    p.path([(0.0, 0.10, -0.50), (0.05, 0.075, -0.42), (0.10, 0.05, -0.30), (0.115, 0.045, -0.20)], 0.006, BLACK, 5)
    return p


@model("sledge", "sledge_b")
def sledge(k):
    """The wooden one from Davos: ash runners with steel under them, slats, a rope, and a cushion."""
    p = Part(68 + k)
    ash, dark = ("beam#dba56b!", "planks#e3b27a!") if k == 0 else ("beam#b8382c!", "planks#e9dcc4!")
    curve = [(0.030, 0.52), (0.020, 0.30), (0.016, 0.0), (0.018, -0.30), (0.040, -0.46), (0.095, -0.575), (0.175, -0.625), (0.250, -0.605)]
    for s in (-1, 1):
        x = s * 0.17
        pts = [np.array([x + s * 0.012 * (1 - y / 0.25), y, z]) for y, z in curve]
        for a, b in zip(pts, pts[1:]):
            p.beam(a + [0, 0.014, 0], b + [0, 0.014, 0], 0.024, 0.030, ash)
            p.beam(a - [0, 0.003, 0], b - [0, 0.003, 0], 0.020, 0.005, "steel!")
        for z in (0.33, 0.02, -0.30):
            foot, top = np.array([x + s * 0.010, 0.03, z]), np.array([x - s * 0.030, 0.235, z])
            p.beam(foot, top, 0.024, 0.032, ash, (0, 0, 1))
            p.path([foot + [0, 0.10, 0.012], foot + [-s * 0.045, 0.175, 0], top + [-s * 0.10, -0.012, 0]], 0.006, "iron!", 4)
        # The seat's outer slats run on to the tips of the runners.
        p.beam((x - s * 0.012, 0.252, 0.44), (x - s * 0.012, 0.252, -0.60), 0.045, 0.018, ash)
    for z in (0.33, 0.02, -0.30):
        p.box((0, 0.236, z), (0.32, 0.026, 0.040), ash, along=0)
    for x in (-0.095, -0.032, 0.032, 0.095):
        p.box((x, 0.258, -0.02), (0.046, 0.014, 0.90), dark, along=2)
    p.beam((-0.20, 0.245, -0.612), (0.20, 0.245, -0.612), 0.026, 0.026, ash)
    # A knitted cushion with stripes.
    for i, tint in enumerate(("b8382c", "f1e6d2", "b8382c", "f1e6d2", "b8382c") if k == 0 else ("2c3a5c", "f1e6d2", "2c3a5c", "f1e6d2", "2c3a5c")):
        p.box((0, 0.281, 0.03 + i * 0.066), (0.30, 0.034, 0.066), f"cloth#{tint}!", 0.95 if i in (0, 4) else 1.0, along=0)
    return p


@model("sledge_rope")
def sledge_rope(_):
    """The rope of a sledge pulled tight, one metre long. It begins at the sledge and leads to -z."""
    p = Part(70)
    for s in (-1, 1):
        p.path([(s * 0.16, 0, 0), (s * 0.02, 0, -0.42)], 0.008, "rope!", 5)
    return p.path([(0, 0, -0.40), (0, 0, -0.7), (0, 0, -1.0)], 0.010, "rope!", 5)


@model("airboard", "airboard_b")
def airboard(k):
    """A cushion of air to lie on, head first: two thick tubes, grooves underneath, two handles."""
    p = Part(72 + k)
    main, side, grip = (("d9573f", "f1e6d2", "23272f"), ("2f6fc4", "f0b429", "23272f"))[k]
    zs = np.array([-0.62, -0.60, -0.55, -0.46, -0.30, 0.0, 0.30, 0.48, 0.56, 0.60, 0.61])
    size = np.array([0.03, 0.42, 0.66, 0.86, 0.97, 1.0, 1.0, 0.96, 0.84, 0.55, 0.03])
    lift = 0.10 * np.clip((-zs - 0.25) / 0.37, 0, 1) ** 2
    a = np.linspace(0, 2 * np.pi, 21)[:-1]
    for x, r, tint in ((-0.235, 0.085, main), (0.235, 0.085, main), (-0.08, 0.078, side), (0.08, 0.078, side)):
        rows = [[(x * (0.80 + 0.20 * s) + np.cos(t) * r * s, 0.085 + y + np.sin(t) * 0.085 * s, z) for t in -a] for z, s, y in zip(zs, size, lift)]
        p.skin(rows, f"cloth#{tint}!", closed=True)
    for s in (-1, 1):
        p.path([(s * 0.20, 0.17, -0.36), (s * 0.20, 0.215, -0.33), (s * 0.20, 0.215, -0.24), (s * 0.20, 0.17, -0.21)], 0.016, f"paint#{grip}!", 6)
    return p
