"""The lifts: cable cars, chairs, pylons and stations. Part of kit.glb, see make_kit.py.

A car hangs from the cable at its origin and looks to -z. People get in and out on its right, at +x. So everything that
could be in its way (arms of pylons, posts and rails of stations) stays on the other side, or above the cable.
"""
import numpy as np

from make_kit import deck, lantern, lodge, railing, stairs, table
from parts import Part, model
from ropeway import CABLE, LANE, foot

FLOOR = -5.77  # of a cabin; level with the platform
SEAT = -5.16  # of a chair
RED, GREY, GOLD = "paint#a8322a", "paint#59616b", "paint#c9a227"


def rounded(half_x, half_z, corner, steps=4):
    """A rectangle with round corners, seen from above, anticlockwise."""
    out = []
    for cx, cz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for a in np.radians(np.linspace(start, start + 90, steps + 1)):
            out.append((cx * (half_x - corner) + np.cos(a) * corner, cz * (half_z - corner) + np.sin(a) * corner))
    return np.array(out)


# --- Cars ----------------------------------------------------------------------------------------

GLASS = (0.92, 2.36)  # lower and upper edge of the panes, above the floor
DOOR = 0.66  # half as wide as the opening


def shell(p, rings, stuff, door):
    """The skin of a cabin. door: leave the opening free on the right, or fill it only."""
    outline = []
    for y, hx, hz in rings:
        q = rounded(hx, hz, 0.42, 5)
        # Start just behind the door and go all the way round to its other side.
        order = np.argsort((np.arctan2(q[:, 1], q[:, 0]) + 2 * np.pi) % (2 * np.pi))
        q = q[order]
        q = q[(q[:, 0] < hx - 1e-6) | (np.abs(q[:, 1]) > DOOR)]
        q = np.concatenate([[(hx, DOOR)], q, [(hx, -DOOR)]])
        outline.append(np.column_stack([q[:, 0], np.full(len(q), FLOOR + y), q[:, 1]]))
    if door:
        p.skin([[row[-1], row[-1] * 0.5 + row[0] * 0.5, row[0]] for row in outline], stuff, flip=True)
    else:
        p.skin(outline, stuff, flip=True)


@model("cabin", "cabin_glass")
def cabin(glass):
    """A gondola with panes all round, two benches, and an opening for the door on its right."""
    p = Part(3)
    low, high = GLASS
    sides = [(0.0, 1.10, 1.44), (0.05, 1.18, 1.52), (0.32, 1.26, 1.60), (low - 0.07, 1.28, 1.62), (low, 1.275, 1.615),
             (high, 1.17, 1.51), (high + 0.07, 1.165, 1.505)]
    if glass:
        shell(p, sides[4:6], "glass", False)
        return p
    # Grip, spring box and the curved arm. It passes the wheels of a pylon on the outside.
    p.box((0, -0.02, 0), (0.30, 0.28, 1.4), "iron").box((0, 0.17, 0), (0.22, 0.12, 0.8), "steel")
    for z in (-0.56, -0.34, 0.34, 0.56):
        p.tube((-0.20, 0.12, z), (0.20, 0.12, z), 0.12, "iron", sides=10)
    arm = [(0.0, -0.05, 0), (0.44, -0.22, 0), (0.70, -0.70, 0), (0.72, -1.5, 0), (0.52, -2.25, 0), (0.12, -2.68, 0), (0.0, -2.92, 0)]
    p.path(arm, 0.10, "steel", 8)
    p.box((0, -2.98, 0), (0.8, 0.10, 1.4), "iron")
    shell(p, sides[:5], ["iron", "iron", "paint*!", "paint*!"], False)
    shell(p, [(0.0, 1.10, 1.44), (0.05, 1.18, 1.52), (0.07, 1.19, 1.525)], "iron", True)  # the sill
    # The roof goes over everything, also over the door.
    top = [(high, 1.17, 1.51), (high + 0.04, 1.215, 1.555), (high + 0.20, 1.17, 1.51), (high + 0.31, 0.98, 1.32), (high + 0.36, 0.6, 0.94)]
    rows = [np.column_stack([q[:, 0], np.full(len(q), FLOOR + y), q[:, 1]]) for y, hx, hz in top for q in [rounded(hx, hz, 0.40, 4)]]
    p.skin(rows, ["iron", "paint*", "paint*", "paint*"], closed=True, flip=True)
    p.add(rows[-1], [list(range(len(rows[-1])))[::-1]], "paint*")
    p.add([(x, FLOOR + high + 0.02, z) for x, z in rounded(1.13, 1.47, 0.40, 4)], [list(range(20))], "planks#d8c4a4!")
    # Floor and what is under it.
    under = rounded(1.08, 1.42, 0.36, 4)
    p.add([(x, FLOOR, z) for x, z in under], [list(range(20))[::-1]], "grate!")
    p.add([(x, FLOOR - 0.03, z) for x, z in under], [list(range(20))], "iron")
    p.box((0, FLOOR - 0.10, 0), (1.5, 0.12, 2.0), "iron")
    # Frames of the panes, one post at each corner and beside the door.
    for x, z in ((-1.275, -0.85), (-1.275, 0.0), (-1.275, 0.85), (1.275, -DOOR - 0.04), (1.275, DOOR + 0.04)):
        p.beam((x, FLOOR + low - 0.02, z), (x * 0.918, FLOOR + high + 0.02, z * 0.95), 0.07, 0.08, "iron", (0, 0, 1))
    for z in (-1.0, 1.0):
        p.beam((0, FLOOR + low, z * 1.615), (0, FLOOR + high, z * 1.51), 0.08, 0.07, "iron", (1, 0, 0))
    # Two benches, face to face. Rails and a holder for skis outside on the left.
    for s in (-1, 1):
        p.box((0, FLOOR + 0.50, s * 1.20), (1.9, 0.12, 0.56), "cloth#c9a06a!", 0.96, along=0)
        p.box((0, FLOOR + 0.22, s * 1.30), (1.7, 0.44, 0.30), "planks#a98a6c!", along=0)
        p.box((-1.36, FLOOR + 0.62, s * 0.8), (0.12, 0.22, 0.46), "steel")
    p.path([(-1.33, FLOOR + 0.30, z) for z in np.linspace(-1.2, 1.2, 4)], 0.045, "iron", 5)
    return p


@model("cabin_door", "cabin_pane")
def cabin_door(glass):
    """Slides back along the outside of the cabin."""
    p = Part(5)
    low, high = GLASS
    a, b = 1.325, 1.215  # how far out at the bottom and at the top
    if glass:
        q = [(a - 0.02, FLOOR + low, -DOOR), (a - 0.02, FLOOR + low, DOOR), (b - 0.02, FLOOR + high, DOOR), (b - 0.02, FLOOR + high, -DOOR)]
        return p.add(q, [(3, 2, 1, 0)], "glass")
    for z0, z1 in ((-DOOR, -0.015), (0.015, DOOR)):
        p.box((a - 0.02, FLOOR + 0.48, (z0 + z1) / 2), (0.05, 0.82, z1 - z0), "paint*!")
        for z in (z0 + 0.03, z1 - 0.03):
            p.beam((a - 0.01, FLOOR + low - 0.04, z), (b - 0.01, FLOOR + high, z), 0.05, 0.05, "iron", (0, 0, 1))
        p.beam((a - 0.01, FLOOR + low - 0.02, z0), (a - 0.01, FLOOR + low - 0.02, z1), 0.05, 0.06, "iron")
        p.beam((b - 0.01, FLOOR + high - 0.02, z0), (b - 0.01, FLOOR + high - 0.02, z1), 0.05, 0.06, "iron")
    return p


@model("chair", "chair_bar")
def chair(bar):
    """Four seats side by side. The bar turns up around its joint at (0, SEAT + 0.62, 0.52)."""
    p = Part(4)
    y = SEAT
    if bar:
        p.tube((-1.74, y + 0.60, -0.44), (1.74, y + 0.60, -0.44), 0.040, "cloth#d8a02c!", sides=7)
        for x in (-1.72, 1.72):
            p.path([(x, y + 0.62, 0.52), (x, y + 0.70, 0.1), (x, y + 0.60, -0.44)], 0.035, "steel", 5)
        for x in (-0.86, 0.86):
            p.path([(x, y + 0.60, -0.44), (x, y - 0.1, -0.64), (x, y - 0.88, -0.80)], 0.028, "steel", 5)
            p.tube((x - 0.55, y - 0.88, -0.80), (x + 0.55, y - 0.88, -0.80), 0.035, "iron", sides=6)
        return p
    p.box((0, -0.02, 0), (0.28, 0.26, 0.95), "iron")
    for z in (-0.35, 0.35):
        p.tube((-0.18, 0.10, z), (0.18, 0.10, z), 0.12, "iron", sides=10)
    p.path([(0, -0.05, 0), (0.40, -0.22, 0.05), (0.62, -0.75, 0.16), (0.56, -1.7, 0.45), (0.15, -2.7, 0.70), (0, -3.9, 0.70)], 0.085, "steel", 8)
    p.tube((-1.80, -3.9, 0.66), (1.80, -3.9, 0.66), 0.06, "steel")
    for x in (-1.80, 1.80):
        p.path([(x, -3.9, 0.66), (x, y + 0.80, 0.62), (x, y + 0.05, 0.40), (x, y - 0.16, 0.28), (x, y - 0.20, -0.30)], 0.05, "steel", 6)
    p.tube((-1.80, y - 0.18, 0.1), (1.80, y - 0.18, 0.1), 0.05, "steel")
    for i in range(4):
        x = -1.29 + i * 0.86
        p.box((x, y - 0.06, -0.10), (0.80, 0.12, 0.62), "cloth*!", 0.94, along=0)
        p.box((x, y + 0.40, 0.34), (0.80, 0.76, 0.10), "cloth*!", 0.94, pitch=-14)
    return p


# --- Pylons --------------------------------------------------------------------------------------

TOWERS = (11.0, 15.0, 20.0, 27.0, 36.0, 48.0, 64.0, 86.0)  # as in game/mountain/lifts/pylons.gd
POSTS = (9.0, 14.0, 20.0)


@model(*[f"tower_{i}" for i in range(len(TOWERS))])
def tower(k):
    """A lattice tower, wider at its foot. The top is where the head sits."""
    p, tall = Part(k), TOWERS[k]
    base, neck = foot(tall), 0.62
    thick = 1 + tall / 60  # tall ones are made of stouter steel, which also flickers less from far away
    bend = max(tall * 0.6, tall - 9.0)  # slim from here up, where cars pass close by

    def half(y):
        return base + (neck - base) * min(y / bend, 1.0)

    levels = [0.0]
    while levels[-1] < tall - 1.2:
        wide = half(levels[-1])
        levels.append(levels[-1] + max(1.35, wide * 1.35))
    levels = np.array(levels) * tall / levels[-1]

    def corner(sx, sz, y):
        w = half(y)
        return np.array([sx * w, y, sz * w])

    legs = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for sx, sz in legs:
        a, b = corner(sx, sz, 0), corner(sx, sz, bend)
        # Deep feet: on a slope one side of them shows.
        p.beam(a + (a - b) / bend * 2.0, b, 0.20 * thick, 0.20 * thick, "steel", (0, 0, 1), cuts=max(2, int(tall / 6)))
        p.beam(b, corner(sx, sz, tall), 0.20 * thick, 0.20 * thick, "steel", (0, 0, 1), cuts=2)
        p.box((a[0], -1.1, a[2]), (1.1 * thick, 2.9, 1.1 * thick), "concrete", 0.86)
        p.box((a[0], 0.40, a[2]), (0.5 * thick, 0.08, 0.5 * thick), "iron")
    for i, y in enumerate(levels):
        for j in range(4):
            a, b = legs[j], legs[(j + 1) % 4]
            if i > 0:
                p.beam(corner(*a, y), corner(*b, y), 0.09 * thick, 0.09 * thick, "steel")
            if i < len(levels) - 1:
                p.beam(corner(*a, y), corner(*b, levels[i + 1]), 0.075 * thick, 0.075 * thick, "steel")
                p.beam(corner(*b, y), corner(*a, levels[i + 1]), 0.075 * thick, 0.075 * thick, "steel")
    # Ladder up one side.
    out = np.array([0, 0, 0.12])
    for y0, y1 in ((0.3, bend), (bend, tall)):
        a, b = corner(0, 1, y0), corner(0, 1, y1)
        for x in (-0.2, 0.2):
            p.beam(a + out + [x, 0, 0], b + out + [x, 0, 0], 0.045, 0.045, "steel")
    for y in np.arange(0.6, min(tall, 30), 0.65):  # higher up nobody can see the rungs
        q = corner(0, 1, y) + out
        p.beam(q - [0.2, 0, 0], q + [0.2, 0, 0], 0.03, 0.03, "steel")
    return p


@model(*[f"post_{i}" for i in range(3)])
def post(k):
    """A round steel post with a pad for people who do not look where they ski."""
    p, tall = Part(k), POSTS[k]
    p.tube((0, 0, 0), (0, tall, 0), 0.52, "steel", 0.36, 14, cuts=max(2, int(tall / 4)))
    p.tube((0, -1.6, 0), (0, 0.35, 0), 1.0, "concrete", 0.9, 12)
    p.tube((0, 0.35, 0), (0, 2.6, 0), 0.78, "cloth#e8781e!", 0.76, 14, cuts=2)
    for y in (0.75, 1.5, 2.25):
        p.tube((0, y - 0.05, 0), (0, y + 0.05, 0), 0.80, "cloth#23272c!", sides=14, caps=False)
    for x in (-0.2, 0.2):
        p.beam((x, 2.8, 0.62), (x, tall, 0.52), 0.05, 0.05, "steel")
    for y in np.arange(3.0, tall, 0.7):
        p.beam((-0.2, y, 0.6 - 0.1 * y / tall), (0.2, y, 0.6 - 0.1 * y / tall), 0.03, 0.03, "steel")
    return p


@model("head", "head_chair")
def head(k):
    """The arms on top of a tower. Wheels carry the cable; whoever looks after them walks between the lanes, because the
    cars pass outside."""
    p = Part(6 + k)
    count, gap = (8, 0.62) if k == 0 else (6, 0.55)
    long = count * gap
    inner = LANE - 0.34
    for z in (-0.42, 0.42):
        p.box((0, -1.05, z), (2 * inner + 0.2, 0.34, 0.16), "steel", cuts=(6, 1, 1))
    for x in np.linspace(-inner, inner, 7):
        p.box((x, -1.05, 0), (0.12, 0.26, 0.84), "steel")
    p.box((0, -1.35, 0), (1.5, 0.5, 1.5), "iron", 0.9)
    for s in (-1, 1):
        for z in (-1, 1):
            p.beam((s * 0.65, -2.0, z * 0.35), (s * (LANE - 1.0), -1.2, z * 0.42), 0.12, 0.12, "steel")
        x = s * LANE
        p.box((s * inner, -0.80, 0), (0.16, 0.40, 1.0), "iron")
        # Pairs of wheels on rocking beams.
        p.box((x - s * 0.20, -0.52, 0), (0.10, 0.20, long * 0.62), "iron")
        for i in range(0, count, 2):
            z = (i + 0.5 - (count - 1) / 2) * gap
            p.box((x - s * 0.15, -0.40, z), (0.10, 0.14, gap * 1.5), "steel")
        for i in range(count):
            z = (i - (count - 1) / 2) * gap
            p.tube((x - 0.09, -0.26, z), (x + 0.09, -0.26, z), 0.26, "iron", sides=12)
            p.tube((x - 0.12, -0.26, z), (x + 0.10, -0.26, z), 0.10, "steel", sides=8)
        # Catwalk on the inner side of the wheels.
        o = x - s * 0.86
        p.box((o, -0.86, 0), (0.60, 0.05, long + 0.6), "grate", cuts=(1, 1, 4))
        for z in np.linspace(-long / 2 - 0.2, long / 2 + 0.2, 5):
            p.beam((o - s * 0.30, -0.86, z), (o - s * 0.30, 0.16, z), 0.05, 0.05, "steel", (0, 0, 1))
        for y in (-0.36, 0.14):
            p.beam((o - s * 0.30, y, -long / 2 - 0.2), (o - s * 0.30, y, long / 2 + 0.2), 0.045, 0.045, "steel")
        # The frame used to lift the cable off its wheels.
        for z in (-0.38, 0.38):
            p.beam((s * (LANE - 0.62), -0.95, z), (s * (LANE - 0.62), 1.45, z), 0.09, 0.09, "steel", (0, 0, 1))
        p.box((s * (LANE + 0.1), 1.45, 0), (0.11, 0.11, 0.95), "steel")
    for z in (-0.38, 0.38):
        p.beam((-LANE - 0.2, 1.45, z), (LANE + 0.2, 1.45, z), 0.10, 0.12, "steel")
    for x in np.linspace(-LANE + 0.6, LANE - 0.6, 5):
        p.beam((x, 1.45, -0.38), (x + 0.6, 1.45, 0.38), 0.05, 0.05, "steel")
    return p


# --- Stations ------------------------------------------------------------------------------------


@model("wheel")
def wheel(_):
    """The big wheel the cable turns around. The game turns it. Its origin is its middle."""
    p = Part(9)
    r = LANE - 0.18
    t = np.linspace(0, 2 * np.pi, 37)
    prof = [(-0.15, r), (0.15, r), (0.15, r - 0.10), (0.06, r - 0.16), (0.06, r - 0.36), (-0.06, r - 0.36), (-0.06, r - 0.16), (-0.15, r - 0.10), (-0.15, r)]
    p.skin([[(np.cos(a) * q, h, np.sin(a) * q) for a in t] for h, q in prof], GOLD, scale=0.5)
    for a in np.arange(8) * np.pi / 4:
        p.beam((np.cos(a) * 0.4, 0, np.sin(a) * 0.4), (np.cos(a) * (r - 0.3), 0, np.sin(a) * (r - 0.3)), 0.24, 0.14, GOLD)
    return p.tube((0, -0.42, 0), (0, 0.35, 0), 0.50, "iron", sides=14)


@model("drive")
def drive(_):
    """The motor above the big wheel, hanging from the roof between the lanes. Same origin as the wheel."""
    p = Part(10)
    p.tube((0, 0.3, 0), (0, 0.9, 0), 0.30, "steel", sides=12)
    p.box((0, 1.22, 0), (2.0, 0.75, 2.2), GREY, cuts=(1, 1, 2)).tube((0, 1.25, -1.0), (0, 1.25, -2.1), 0.42, "paint#3f6d8f", sides=14)
    for x in (-0.8, 0.8):
        p.beam((x, 1.5, 0), (x, 2.3, 0), 0.14, 0.14, "steel", (0, 0, 1))
    return p.box((0, -0.62, 0), (0.7, 0.4, 0.7), "iron")


def lanes(p, half, high):
    """Floor plates where the cars pass, and the rails above that carry them."""
    for s in (-1, 1):
        p.box((s * LANE, high + 0.02, 0), (2.9, 0.04, half * 2), "grate!", cuts=(2, 1, int(half)))
        for x in (-1.52, 1.52):
            p.box((s * LANE + x, high + 0.03, 0), (0.12, 0.05, half * 2), "paint#d9a520!", cuts=(1, 1, int(half)))
        p.beam((s * LANE, CABLE + 0.92, -half + 0.6), (s * LANE, CABLE + 0.92, half - 0.6), 0.26, 0.34, "steel", cuts=8)
        for z in np.arange(-half + 1.0, half - 0.9, 0.95):  # tyres that push the cars along
            p.tube((s * (LANE - 0.45) - 0.08, CABLE + 0.52, z), (s * (LANE - 0.45) + 0.08, CABLE + 0.52, z), 0.25, "iron", sides=10)


def barrier(p, a, b, y):
    """Shows people where to queue."""
    a, b = np.array(a, float), np.array(b, float)
    for t in (0, 0.5, 1):
        q = a + (b - a) * t
        p.tube((q[0], y, q[1]), (q[0], y + 1.12, q[1]), 0.045, "steel", sides=7)
    for up in (0.62, 1.10):
        p.beam((a[0], y + up, a[1]), (b[0], y + up, b[1]), 0.05, 0.06, "cloth#b8382c!" if up > 1 else "steel")


def hut(p, at_, size, y):
    """The room of the lift operator: windows all round and a lamp inside."""
    x, z = at_
    w, d = size
    p.box((x, y + 0.5, z), (w, 1.0, d), "planks#8a6a50", cuts=(2, 1, 2), along=1)
    p.box((x, y + 1.55, z), (w - 0.10, 1.1, d - 0.10), "window!")
    for a in (-1, 1):
        for b in (-1, 1):
            p.box((x + a * (w / 2 - 0.06), y + 1.55, z + b * (d / 2 - 0.06)), (0.14, 1.15, 0.14), "beam")
    p.box((x, y + 2.18, z), (w + 0.5, 0.14, d + 0.5), "roof").drift((x, y + 2.25, z), (w + 0.5, d + 0.5), 0.22, seed=8, round_=0.3)


# The hall of a big station: wooden arches from side to side.
ARCHES = (-9.8, -5.9, -2.0, 2.0, 5.9, 9.8)
SPAN, SPRING, RISE = 7.0, 5.6, 8.2


def vault(t, out=0.0):
    """A point on the arch, t from 0 on the right over 90 at the top to 180."""
    a = np.radians(t)
    return np.array([np.cos(a) * (SPAN + out), SPRING + np.sin(a) * (RISE + out)])


@model("station_big", "station_big_glass")
def station_big(glass):
    """Valley and summit station: a hall of curved timber and glass over the lanes, a wide terrace and a log lodge."""
    p = Part(11)
    left, right, half, high = 9.0, 18.0, 12.0, 2.2
    end = ARCHES[-1] + 0.35
    if glass:
        for t0, t1 in ((20, 60), (120, 160)):
            rows = [[(*vault(t, 0.10), z) for z in np.linspace(-end, end, 11)] for t in np.linspace(t0, t1, 7)]
            p.skin(rows, "glass")
        for s in (-1, 1):  # both gables, above the cars
            ts = [t for t in np.linspace(20, 160, 21)]
            pts = [(*vault(t, -0.1), s * ARCHES[-1]) for t in ts]
            order = list(range(len(pts)))
            p.add(pts, [order if s > 0 else order[::-1]], "glass")
        return p
    deck(p, left, right, half, high)
    stairs(p, right, 3.5, high, 0.31, 7, 0.70)
    for s in (-1, 1):
        railing(p, (right - 0.1, s * 3.6), (right - 0.1, s * (half - 0.1)), high)
        railing(p, (7.6, s * (half - 0.1)), (right - 0.1, s * (half - 0.1)), high)
        railing(p, (-left + 0.1, s * (half - 0.1)), (-6.4, s * (half - 0.1)), high)
    railing(p, (-left + 0.1, -half + 0.1), (-left + 0.1, half - 0.1), high)
    lanes(p, half, high)
    for k, z in enumerate(ARCHES):
        for s in (-1, 1):
            p.box((s * SPAN, high + 0.45, z), (0.95, 0.9, 0.95), "stone", 0.88)
            p.box((s * SPAN, (high + 0.9 + SPRING) / 2, z), (0.50, SPRING - high - 0.9, 0.42), "beam", cuts=(1, 2, 1))
        ts = np.linspace(0, 180, 19)
        for a, b in zip(ts, ts[1:]):
            q0, q1 = vault(a), vault(b)
            p.beam((*q0, z), (*(q1 + (q1 - q0) * 0.04), z), 0.40, 0.52, "beam", (0, 0, 1))
        # A tie across, high above the cars, that carries rails and lamps.
        y, reach = CABLE + 1.65, 5.95
        p.beam((-reach, y, z), (reach, y, z), 0.20, 0.30, "beam", cuts=5)
        for s in (-1, 1):
            p.beam((s * LANE, CABLE + 1.0, z), (s * LANE, y, z), 0.12, 0.12, "steel", (0, 0, 1))
        p.beam((0, y, z), (0, SPRING + RISE, z), 0.16, 0.16, "steel", (0, 0, 1))
    for t in (20, 40, 60, 90, 120, 140, 160):  # beams from arch to arch
        q = vault(t, -0.02)
        p.beam((*q, -end), (*q, end), 0.18, 0.20, "beam", cuts=10)
    # A closed strip along the top with deep snow on it.
    ts = np.linspace(60, 120, 9)
    p.skin([[(*vault(t, 0.16), z) for z in np.linspace(-end - 0.3, end + 0.3, 11)] for t in ts], "roof")
    p.skin([[(*vault(t, 0.02), z) for z in np.linspace(-end - 0.3, end + 0.3, 11)] for t in ts], "planks", flip=True)
    rows = []
    for t in np.linspace(59.5, 120.5, 13):
        edge = min(1.0, (30.5 - abs(t - 90)) / 5)
        rows.append([(*vault(t, 0.16 + 0.55 * np.sqrt(max(0.0, edge * (2 - edge))) * min(1, (1.05 - abs(u)) / 0.05 + 0.1)
                              + 0.05 * np.sin(u * 9 + t)), u * (end + 0.32)) for u in np.linspace(-1, 1, 21)])  # fmt: skip
    p.skin(rows, "snow")
    for s in (-1, 1):  # frames of the gables, with a clock of light in the middle
        z = s * (ARCHES[-1] + 0.02)
        p.beam((-6.45, 8.45, z), (6.45, 8.45, z), 0.26, 0.34, "beam", cuts=5)
        for x in (-4.4, -2.2, 0, 2.2, 4.4):
            p.beam((x, 8.5, z), (x, SPRING + RISE * np.sqrt(1 - (x / SPAN) ** 2), z), 0.12, 0.14, "beam", (1, 0, 0))
        p.tube((0, 11.4, z), (0, 11.4, z + s * 0.34), 1.02, "beam", sides=20).tube((0, 11.4, z + s * 0.34), (0, 11.4, z + s * 0.38), 0.86, "window!", sides=20)
        p.beam((0, 11.4, z + s * 0.42), (0, 12.02, z + s * 0.42), 0.06, 0.03, "iron", (1, 0, 0)).beam((0, 11.4, z + s * 0.42), (0.42, 11.55, z + s * 0.42), 0.07, 0.03, "iron")
    for z in (-7.85, -3.95, 0.0, 3.95, 7.85):  # warm lamps over both lanes
        for s in (-1, 1):
            p.box((s * 5.35, CABLE + 1.30, z), (0.34, 0.40, 0.34), "window!", 1.15).box((s * 5.35, CABLE + 1.54, z), (0.5, 0.07, 0.5), "iron", 0.5)
            p.beam((s * 5.35, CABLE + 1.5, z), (s * 5.35, SPRING + RISE * np.sqrt(1 - (5.35 / SPAN) ** 2) - 0.1, z), 0.04, 0.04, "iron", (0, 0, 1))
    hut(p, (-7.35, 3.95), (2.0, 2.9), high)
    for z in (-1.55, 1.55):
        barrier(p, (8.0, z), (10.4, z), high)
    # Lodge, tables, lights.
    lodge(p, (13.2, high - 0.45, -7.8), (7.6, 5.6, 2.7), "logs", 30, True, 3, base=0.45)
    p.box((15.6, high + 5.0, -8.8), (0.9, 2.4, 0.9), "stone", cuts=(1, 2, 1))
    p.box((15.6, high + 6.25, -8.8), (1.1, 0.14, 1.1), "concrete")
    for z in (4.6, 7.4, 10.0):
        table(p, (14.8, high, z))
    for x, z in ((right - 0.5, -3.95), (right - 0.5, 11.3), (7.9, 11.3)):
        lantern(p, (x, high, z), 4.0)
    return p


@model("station_small", "station_small_glass")
def station_small(glass):
    """A modern hall of glass ribs on two concrete legs, beside a wooden terrace."""
    p = Part(12)
    left, right, half, high = 8.0, 11.0, 8.0, 2.2
    mid, wide = (right - left) / 2, right + left
    hz = 7.0
    arc = [(5.95, 7.35), (5.80, 8.75), (5.25, 10.05), (4.25, 11.05), (2.9, 11.65), (2.7, 11.72), (0, 11.88)]
    outline = [(x, y) for x, y in arc] + [(-x, y) for x, y in arc[-2::-1]]
    zs = np.linspace(-hz, hz, 9)

    def nose(y, z):  # both ends lean out towards their top
        return z + (0.45 if z > 0 else -0.45) * (y > 9.5) * (abs(z) > hz - 0.1)

    rows = [[(x, y, nose(y, z)) for z in zs] for x, y in outline]
    if glass:
        p.skin(rows[:5], "glass").skin(rows[-5:], "glass")
        for s in (-1, 1):
            pts = [(x * 0.985, y, nose(y, s * hz)) for x, y in outline if y > 8.6]
            order = list(range(len(pts)))
            p.add(pts, [order if s > 0 else order[::-1]], "glass")
        return p
    p.box((mid, high - 0.22, 0), (wide, 0.44, half * 2), "concrete", cuts=(12, 1, 10))
    p.box((8.2, high + 0.03, 0), (5.4, 0.07, half * 2 - 0.2), "planks!", cuts=(3, 1, 10), along=0)
    p.box((mid, high / 2 - 1.3, 0), (wide - 1.6, high + 1.8, half * 2 - 1.6), "concrete", cuts=(8, 2, 7))
    stairs(p, right, 3.5, high, 0.31, 7, 0.70)
    for s in (-1, 1):
        railing(p, (right - 0.1, s * 3.6), (right - 0.1, s * (half - 0.1)), high, "iron")
        railing(p, (6.6, s * (half - 0.1)), (right - 0.1, s * (half - 0.1)), high, "iron")
    railing(p, (-left + 0.1, -half + 0.1), (-left + 0.1, half - 0.1), high, "iron")
    lanes(p, half, high)
    # The legs between the lanes hold the hall up. A big wheel can turn above them.
    for z in (-2.4, 2.4):
        p.box((0, (high + 7.1) / 2, z), (1.0, 7.1 - high, 1.2), "concrete", 0.90, cuts=(1, 4, 1))
        p.beam((0, 7.0, z), (0, 9.7, z), 0.50, 0.50, "iron", (0, 0, 1))
        p.beam((-5.0, 9.9, z), (5.0, 9.9, z), 0.36, 0.44, "steel", cuts=5)
    p.box((0, 9.9, 0), (1.6, 0.36, hz * 2 - 1), "iron", cuts=(1, 1, 6))
    for s in (-1, 1):
        for z in (-6.0, -2.4, 2.4, 6.0):
            p.beam((s * LANE, CABLE + 1.0, z), (s * LANE, 9.8, z), 0.12, 0.12, "steel", (0, 0, 1))
        p.beam((s * LANE, 9.9, -hz + 0.6), (s * LANE, 9.9, hz - 0.6), 0.20, 0.24, "steel", cuts=6)
        for z in (-4.4, 0.0, 4.4):
            p.box((s * 4.9, 9.35, z), (0.30, 0.30, 1.3), "window!").box((s * 4.9, 9.54, z), (0.42, 0.08, 1.42), "iron")
            p.beam((s * 4.9, 9.5, z), (s * 4.9, 10.2, z), 0.05, 0.05, "iron", (0, 0, 1))
    # The hood: a skirt of painted steel, ribs that hold the glass, a flat top.
    skirt = [[(x, y, z) for z in zs] for x, y in ((5.72, 6.75), (5.92, 7.25), (5.97, 7.42))]
    p.skin(skirt, ["paint#cfd4d8", "iron"]).skin([[(-x, y, z) for x, y, z in r] for r in skirt[::-1]], ["iron", "paint#cfd4d8"])
    p.skin(rows[4:9], ["iron", "roof", "roof", "iron"]).skin([[(x, y - 0.08, z) for x, y, z in r] for r in rows[4:9]], "planks#d8c4a4", flip=True)
    for z in zs:
        rib = [(x * 1.012, y + 0.05, nose(y, z)) for x, y in outline]
        for a, b in zip(rib[:-1], rib[1:]):
            p.beam(a, b, 0.13, 0.12, "paint#cfd4d8", (0, 0, 1))
    p.drift((0, 11.62, 0), (6.6, hz * 2 + 0.7), 0.45, seed=5, round_=0.5)
    for s in (-1, 1):
        z = s * (hz + 0.02)
        for x in (-3.6, -1.8, 0, 1.8, 3.6):
            p.beam((x, 8.7, z), (x, 11.4 - abs(x) * 0.12, z + s * 0.42), 0.08, 0.08, "paint#cfd4d8", (1, 0, 0))
        p.beam((-5.8, 8.65, z), (5.8, 8.65, z), 0.18, 0.24, "paint#cfd4d8", cuts=4)
    p.tube((0, 11.7, -4.5), (0, 15.0, -4.5), 0.05, "steel").tube((0, 14.0, -4.5), (0.7, 14.0, -4.5), 0.03, "steel")
    table(p, (8.9, high + 0.06, -5.6))
    for z in (-7.3, 7.3):
        lantern(p, (right - 0.45, high, z), 4.0)
    for z in (-1.55, 1.55):
        barrier(p, (7.4, z), (9.2, z), high)
    hut(p, (-6.75, 5.3), (1.6, 3.2), high)
    return p
