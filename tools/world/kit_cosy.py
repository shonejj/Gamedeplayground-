"""Things to enjoy: deck chairs with blankets, a stall with hot chocolate, a bell on the summit, skis stuck in the snow."""
import numpy as np

from parts import Part, model

BRONZE = "paint#b98a45!"


def lathe(p, rows, material, sides=20, flip=False):
    """rows: (radius, height)."""
    a = -np.arange(sides) * 2 * np.pi / sides
    return p.skin([[(np.cos(t) * r, y, np.sin(t) * r) for t in a] for r, y in rows], material, closed=True, flip=flip)


CHAIR = ((-1.04, 0.25), (-0.72, 0.40), (-0.36, 0.50), (-0.10, 0.41), (0.14, 0.33), (0.36, 0.52), (0.62, 0.82), (0.84, 1.08), (1.04, 1.32))


@model("deck_chair")
def deck_chair(_):
    """You lie in it facing -z. The seat is cloth in the colour of each copy."""
    p = Part(301)
    u = np.linspace(-0.40, 0.40, 5)
    rows = [[(x, y - 0.03 * (1 - (x / 0.40) ** 2), z) for x in u] for z, y in CHAIR]
    p.skin(rows, "cloth*!", flip=True).skin([[(x, y - 0.012, z) for x, y, z in r] for r in rows], "cloth*!")
    wood = "beam#d8b088!"
    for s in (-1, 1):
        x = s * 0.43
        for a, b in zip(CHAIR, CHAIR[1:]):
            p.beam((x, a[1], a[0]), (x, b[1], b[0]), 0.045, 0.06, wood, (1, 0, 0))
        p.beam((x, 0.0, -0.78), (x, 0.44, -0.62), 0.045, 0.05, wood, (1, 0, 0)).beam((x, 0.0, 0.62), (x, 0.64, 0.46), 0.045, 0.05, wood, (1, 0, 0))
        p.beam((x, 0.0, -0.10), (x, 0.66, 0.34), 0.045, 0.05, wood, (1, 0, 0))
        p.box((x, 0.70, 0.12), (0.075, 0.035, 0.62), wood).beam((x, 0.38, -0.12), (x, 0.69, -0.12), 0.04, 0.04, wood)
    for z, y in (CHAIR[0], CHAIR[-1]):
        p.tube((-0.43, y, z), (0.43, y, z), 0.025, wood, sides=6)
    p.ball((0, 1.28, 0.93), (0.27, 0.085, 0.12), "cloth#f1ede4!", 5, 10)
    return p


@model("blanket")
def blanket(_):
    """A checked blanket over the legs of whoever lies in a deck chair."""
    p = Part(302)
    path = ((0.10, 0.70), (-0.14, 0.76), (-0.36, 0.80), (-0.56, 0.72), (-0.78, 0.60), (-0.96, 0.54))
    across = np.linspace(-1, 1, 11)
    for k in range(len(path) - 1):
        for i in range(len(across) - 1):
            q = []
            for z, y in path[k : k + 2]:
                q.append([(a * 0.40, y - 0.30 * abs(a) ** 3.2 + 0.018 * np.cos(a * 7.5), z + 0.03 * a) for a in across[i : i + 2]])
            tint = ("b8382c", "f1e7d6", "d9573f")[(i % 2) + (k % 2)]
            p.skin(q, f"cloth#{tint}!", flip=True)
    return p


@model("cocoa_stall")
def cocoa_stall(_):
    """A little wooden kiosk with a copper kettle. The counter faces -z."""
    p = Part(303)
    for x in (-1.15, 1.15):
        for z in (-0.62, 0.62):
            p.box((x, 1.25, z), (0.11, 2.7, 0.11), "beam", cuts=(1, 2, 1))
        p.box((x, 0.50, 0), (0.05, 1.0, 1.15), "planks", along=1)
    p.box((0, 0.48, -0.60), (2.2, 0.96, 0.06), "planks#a9563c", cuts=(3, 1, 1), along=1)
    p.box((0, 0.98, -0.68), (2.6, 0.06, 0.42), "planks!", cuts=(3, 1, 1), along=0)
    p.box((0, 1.10, 0.62), (2.2, 2.2, 0.05), "planks", cuts=(3, 2, 1), along=1)
    for y in (1.35, 1.80):
        p.box((0, y, 0.50), (2.1, 0.04, 0.24), "planks!", along=0)
    tints = ("c8352b", "f1ede4", "2f7f8a", "e0a53a")
    for k, y in enumerate((1.37, 1.82)):
        for i in range(8):
            x = -0.90 + i * 0.25
            p.tube((x, y, 0.48), (x, y + 0.15, 0.48), 0.062, f"paint#{tints[(i * 3 + k) % 4]}!", sides=8)
    # The kettle on its little stove, with a tap.
    lathe(p, ((0.02, 1.01), (0.22, 1.01), (0.25, 1.10), (0.25, 1.42), (0.21, 1.50), (0.06, 1.56), (0.03, 1.60), (0.045, 1.64), (0.01, 1.67)), "paint#c4713a!", 16)
    p.join(Part(1).tube((0, 1.12, -0.24), (0, 1.12, -0.36), 0.022, BRONZE, sides=6).tube((0, 1.12, -0.35), (0, 1.05, -0.35), 0.018, BRONZE, sides=6))
    for x in (0.62, 0.84):  # two mugs, just filled
        lathe(p, ((0.070, 1.01), (0.074, 1.17), (0.062, 1.17), (0.060, 1.145), (0.002, 1.145)), ["paint#c8352b!", "paint#f4f1ea!", "paint#4a2c1c!", "paint#6b3f28!"], 10)
        p.verts[-50:] = [(a + x, b, c - 0.68) for a, b, c in p.verts[-50:]]
    # Roof, bulbs, and a mug on a board so that everyone can read it.
    for s in (-1, 1):
        p.box((0, 2.72, s * 0.46), (2.9, 0.07, 1.10), "shingle", cuts=(3, 1, 2), along=0, pitch=s * 22)
        p.drift((0, 2.76, s * 0.47), (2.95, 1.12), 0.24, seed=5 + s, pitch=s * 22, round_=0.2, step=0.4)
    for i in range(7):
        x = -1.2 + i * 0.4
        p.ball((x, 2.33 - 0.05 * np.sin(i * 1.7), -1.0), 0.055, "window!", 3, 6)
    p.box((0, 2.30, -0.80), (1.1, 0.42, 0.05), "planks#6d4a34!", along=0)
    q = Part(2).box((-0.06, 0, 0), (0.26, 0.24, 0.02), "paint#f4f1ea!", 1.1)
    q.path([(0.07, 0.08, 0), (0.17, 0.06, 0), (0.17, -0.05, 0), (0.06, -0.08, 0)], 0.017, "paint#f4f1ea!", 5)
    p.join(q, (0.0, 2.28, -0.835), yaw=180)
    return p.ball((0, -0.1, 0.1), (1.9, 0.26, 1.25), "snow", 3, 16, True, 0.04)


@model("mug")
def mug(_):
    """Made for the hand of a person 1.7 m tall, and a bit too big. The origin is inside the fist, the handle at -z."""
    p = Part(304)
    rows = ((0.002, -0.070), (0.050, -0.070), (0.056, -0.055), (0.058, 0.068), (0.050, 0.070), (0.048, 0.048), (0.002, 0.052))
    lathe(p, rows, ["paint#c8352b!", "paint#c8352b!", "paint#c8352b!", "paint#f4f1ea!", "paint#f4f1ea!", "paint#7a4a30!"], 14)
    p.ball((0.012, 0.052, 0.006), (0.030, 0.012, 0.026), "paint#fffaf0!", 3, 7)
    return p.path([(0, 0.045, -0.056), (0, 0.040, -0.098), (0, -0.030, -0.098), (0, -0.045, -0.054)], 0.010, "paint#c8352b!", 6)


@model("bell_frame")
def bell_frame(_):
    """Heavy timber on stone feet, with a little roof. The bell hangs at a height of 3.45."""
    p = Part(305)
    for s in (-1, 1):
        x = s * 1.15
        p.box((x, 0.15, 0), (0.62, 1.0, 1.9), "stone", 0.86, cuts=(1, 1, 2))
        for z in (-1, 1):
            p.beam((x, 0.5, z * 0.72), (x, 3.62, z * 0.10), 0.20, 0.22, "beam", (1, 0, 0), cuts=3)
        p.beam((x, 1.75, -0.44), (x, 1.75, 0.44), 0.14, 0.16, "beam", (1, 0, 0))
        p.beam((x, 2.75, 0), (x - s * 0.55, 3.60, 0), 0.13, 0.15, "beam", (0, 0, 1))
    p.beam((-1.5, 3.72, 0), (1.5, 3.72, 0), 0.24, 0.26, "beam", cuts=3)
    for s in (-1, 1):
        p.box((0, 4.12, s * 0.40), (3.3, 0.08, 1.05), "shingle", cuts=(3, 1, 2), along=0, pitch=s * 30)
        p.drift((0, 4.17, s * 0.42), (3.35, 1.06), 0.26, seed=8 + s, pitch=s * 30, round_=0.2, step=0.4)
    for x in (-1.4, 1.4):
        p.beam((x, 3.80, 0), (x, 4.36, 0), 0.13, 0.13, "beam")
    p.box((0.0, 3.52, 0), (0.62, 0.07, 0.10), "iron")
    for s in (-1, 1):
        p.ball((s * 1.2, -0.08, 0), (0.95, 0.42, 1.35), "snow", 3, 14, True, 0.05)
    return p


@model("bell")
def bell(_):
    """Bronze. It hangs from its origin and swings around x."""
    p = Part(306)
    rows = ((0.02, -0.08), (0.15, -0.10), (0.24, -0.17), (0.275, -0.30), (0.30, -0.50), (0.35, -0.68), (0.44, -0.82), (0.475, -0.88))
    lathe(p, rows[::-1], BRONZE, 24)
    lathe(p, [(r - 0.045, y - 0.02) for r, y in rows[::-1]], "paint#7d5a2c!", 24, True)
    lathe(p, ((0.43, -0.90), (0.475, -0.88)), BRONZE, 24)
    for y, r in ((-0.36, 0.292), (-0.64, 0.342)):
        lathe(p, ((r + 0.004, y - 0.022), (r + 0.016, y - 0.011), (r + 0.016, y + 0.011), (r + 0.002, y + 0.022)), BRONZE, 24)
    return p.box((0, -0.03, 0), (0.42, 0.10, 0.16), "iron").tube((-0.32, 0, 0), (0.32, 0, 0), 0.04, "iron", sides=8)


@model("clapper")
def clapper(_):
    p = Part(307).tube((0, 0, 0), (0, -0.80, 0), 0.022, "iron!", sides=6)
    return p.ball((0, -0.84, 0), (0.085, 0.10, 0.085), "iron!", 6, 10)


@model("bell_rope")
def bell_rope(_):
    """One metre long, hanging down from its origin, with a red grip and a knot at the end."""
    p = Part(308).tube((0, 0, 0), (0, -1, 0), 0.022, "rope!", sides=6, cuts=3)
    return p.tube((0, -0.70, 0), (0, -0.93, 0), 0.036, "cloth#b8382c!", sides=8)


@model("ski_pair")
def ski_pair(_):
    """Skis and poles, stuck into the snow by somebody who has better things to do."""
    p = Part(309)
    for s in (-1, 1):
        q = Part(5 + s).beam((0, -0.3, 0), (0, 1.75, 0), 0.095, 0.022, "paint#2f7f8a!", (0, 0, 1), cuts=3)
        q.beam((0, 1.75, 0), (0, 1.98, -0.10), 0.088, 0.018, "paint#f4f1ea!", (0, 0, 1)).box((0, 0.85, 0.035), (0.07, 0.30, 0.06), "iron!")
        p.join(q, (s * 0.09, 0, 0), roll=-s * 5, pitch=6)
        p.tube((s * 0.30, -0.1, 0.05), (s * 0.24, 1.45, 0.14), 0.013, "steel!", sides=5).tube((s * 0.24, 1.32, 0.13), (s * 0.24, 1.50, 0.143), 0.024, "iron!", sides=6)
        p.tube((s * 0.297, 0.03, 0.055), (s * 0.297, 0.045, 0.056), 0.055, "iron!", sides=8)
    return p.ball((0, -0.06, 0), (0.42, 0.13, 0.30), "snow", 3, 10, True, 0.06)


@model("snowball")
def snowball(_):
    """Radius 1."""
    return Part(310).ball((0, 0, 0), 1.0, "snow", 6, 10, False, 0.04)
