"""Model everything people built on the mountain, and save it as one kit.glb.

    python tools/world/make_kit.py [preview.png [name...]]
"""
import sys
from multiprocessing import Pool
from pathlib import Path

import bpy
import numpy as np

from parts import Part, norm

OUT = Path(__file__).parents[2] / "game/mountain/world/kit.glb"
LANE = 3.4
CABLE = 8.0  # how high the cable passes above the foot of a station
kit = {}


def model(*names):
    """Every function marked with this makes one model for each name."""

    def keep(make):
        for i, name in enumerate(names):
            kit[name] = (make, i)
        return make

    return keep


# --- Lifts ---------------------------------------------------------------------------------------


def rounded(half_x, half_z, corner, steps=4):
    """A rectangle with round corners, seen from above, anticlockwise."""
    out = []
    for cx, cz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for a in np.radians(np.linspace(start, start + 90, steps + 1)):
            out.append((cx * (half_x - corner) + np.cos(a) * corner, cz * (half_z - corner) + np.sin(a) * corner))
    return np.array(out)


@model("cabin")
def cabin(_):
    """A gondola with dark glass all round. It hangs from the cable at its origin."""
    p = Part(3)
    # Grip, spring box and the curved arm.
    p.box((0, -0.02, 0), (0.34, 0.30, 1.5), "iron").box((0, 0.20, 0), (0.24, 0.16, 0.8), "steel")
    for z in (-0.62, -0.38, 0.38, 0.62):
        p.tube((-0.24, 0.10, z), (0.24, 0.10, z), 0.13, "iron", sides=10)
    arm = [(0.0, -0.1, 0), (0.42, -0.35, 0), (0.62, -0.85, 0), (0.62, -1.5, 0), (0.42, -2.05, 0), (0.0, -2.34, 0)]
    p.path(arm, 0.095, "steel", 8)
    p.box((0, -2.42, 0), (0.7, 0.16, 1.3), "iron")
    for z in (-0.5, 0.5):
        p.tube((-0.28, -2.5, z), (-0.28, -2.36, z), 0.08, "iron").tube((0.28, -2.5, z), (0.28, -2.36, z), 0.08, "iron")
    # The body, ring by ring from the floor up.
    floor = -5.42
    rings = [(0.00, 0.98, 1.30), (0.05, 1.10, 1.42), (0.30, 1.22, 1.55), (0.86, 1.28, 1.62), (0.93, 1.28, 1.62), (0.96, 1.25, 1.59),
             (2.10, 1.17, 1.50), (2.42, 1.08, 1.40), (2.45, 1.12, 1.44), (2.62, 1.08, 1.40), (2.76, 0.94, 1.24), (2.84, 0.66, 0.92)]
    stuff = ["iron", "iron", "paint#59616b", "paint#59616b", "iron", "iron", "glass", "glass", "iron", "paint#59616b", "paint#59616b"]
    rows = []
    for y, hx, hz in rings:
        q = rounded(hx, hz, 0.36)
        rows.append(np.column_stack([q[:, 0], np.full(len(q), floor + y), q[:, 1]]))
    p.skin(rows, stuff, closed=True, flip=True)
    for row, flip in ((rows[0], False), (rows[-1], True)):
        order = list(range(len(row)))[::-1] if flip else list(range(len(row)))
        p.add(row, [order], "iron" if not flip else "paint#59616b")
    # Window frames, doors, bumper and ski holders.
    glass0, glass1 = floor + 0.96, floor + 2.44
    for z in (-0.55, 0.0, 0.55):
        for s in (-1, 1):
            p.beam((s * 1.262, glass0, z * 1.02), (s * 1.10, glass1, z * 0.92), 0.05, 0.07, "iron", (0, 0, 1))
    for s in (-1, 1):
        p.beam((0, glass0, s * 1.602), (0, glass1, s * 1.42), 0.07, 0.05, "iron", (1, 0, 0))
        p.box((s * 1.295, floor + 0.55, 0), (0.03, 0.75, 0.03), "iron")
        p.path([(s * 1.20, floor + 0.30, z) for z in np.linspace(-1.35, 1.35, 5)], 0.05, "iron", 5)
        for z in (-0.9, 0.85):
            p.box((s * 1.36, floor + 0.62, z), (0.14, 0.24, 0.50), "steel")
    p.box((0, floor - 0.06, 0), (1.5, 0.14, 2.0), "iron")
    return p


@model("chair")
def chair(_):
    """Four seats side by side."""
    p = Part(4)
    p.box((0, -0.02, 0), (0.28, 0.26, 0.95), "iron")
    for z in (-0.35, 0.35):
        p.tube((-0.2, 0.08, z), (0.2, 0.08, z), 0.12, "iron", sides=10)
    p.path([(0, -0.1, 0), (0.02, -0.8, 0.05), (0.0, -1.7, 0.45), (0, -2.6, 0.72), (0, -3.15, 0.70)], 0.075, "steel", 8)
    p.tube((-1.75, -3.15, 0.66), (1.75, -3.15, 0.66), 0.055, "steel")
    for x in (-1.75, 1.75):
        p.path([(x, -3.15, 0.66), (x, -3.6, 0.62), (x, -4.35, 0.40), (x, -4.56, 0.28), (x, -4.60, -0.30)], 0.05, "steel", 6)
        p.path([(x, -3.75, 0.55), (x * 1.0, -3.78, 0.1), (x, -3.80, -0.42)], 0.045, "iron", 6)  # arm rest
    p.tube((-1.75, -4.58, 0.1), (1.75, -4.58, 0.1), 0.05, "steel")
    for i in range(4):
        x = -1.29 + i * 0.86
        p.box((x, -4.46, -0.10), (0.80, 0.11, 0.62), "cloth*!", 0.94, along=0)
        p.box((x, -4.03, 0.34), (0.80, 0.72, 0.10), "cloth*!", 0.94, pitch=-14)
    # The bar in front, with a foot rest.
    p.tube((-1.75, -3.80, -0.42), (1.75, -3.80, -0.42), 0.035, "steel", sides=6)
    for x in (-1.0, 0.0, 1.0):
        p.path([(x, -3.80, -0.42), (x, -4.5, -0.62), (x, -5.32, -0.78)], 0.028, "steel", 5)
        p.tube((x - 0.36, -5.32, -0.78), (x + 0.36, -5.32, -0.78), 0.035, "iron", sides=6)
    return p


TOWERS = (9.0, 14.0, 20.0, 28.0, 40.0, 56.0)


@model(*[f"tower_{i}" for i in range(6)])
def tower(k):
    """A lattice tower, wider at its foot. The top is where the head sits."""
    p, tall = Part(k), TOWERS[k]
    foot, neck = 0.95 + tall * 0.062, 0.62
    levels = [0.0]
    while levels[-1] < tall - 1.2:
        wide = foot + (neck - foot) * levels[-1] / tall
        levels.append(levels[-1] + max(1.35, wide * 1.25))
    levels = np.array(levels) * tall / levels[-1]

    def corner(sx, sz, y):
        w = foot + (neck - foot) * y / tall
        return np.array([sx * w, y, sz * w])

    legs = ((-1, -1), (1, -1), (1, 1), (-1, 1))
    for sx, sz in legs:
        a, b = corner(sx, sz, 0), corner(sx, sz, tall)
        p.beam(a, b, 0.20, 0.20, "steel", (0, 0, 1), cuts=max(2, int(tall / 5)))
        p.box((a[0], -0.55, a[2]), (1.1, 1.5, 1.1), "concrete", 0.86)
        p.box((a[0], 0.22, a[2]), (0.5, 0.06, 0.5), "iron")
    for i, y in enumerate(levels):
        for j in range(4):
            a, b = legs[j], legs[(j + 1) % 4]
            if i > 0:
                p.beam(corner(*a, y), corner(*b, y), 0.09, 0.09, "steel")
            if i < len(levels) - 1:
                p.beam(corner(*a, y), corner(*b, levels[i + 1]), 0.075, 0.075, "steel")
                p.beam(corner(*b, y), corner(*a, levels[i + 1]), 0.075, 0.075, "steel")
    # Ladder up one side.
    a, b = corner(0, 1, 0.3), corner(0, 1, tall)
    out = np.array([0, 0, 0.12])
    for x in (-0.2, 0.2):
        p.beam(a + out + [x, 0, 0], b + out + [x, 0, 0], 0.045, 0.045, "steel")
    for y in np.arange(0.6, tall, 0.65):
        q = a + (b - a) * (y / tall) + out
        p.beam(q - [0.2, 0, 0], q + [0.2, 0, 0], 0.03, 0.03, "steel")
    return p


POSTS = (9.0, 14.0, 20.0)


@model(*[f"post_{i}" for i in range(3)])
def post(k):
    """A round steel post with a pad for people who do not look where they ski."""
    p, tall = Part(k), POSTS[k]
    p.tube((0, 0, 0), (0, tall, 0), 0.52, "steel", 0.36, 14, cuts=max(2, int(tall / 4)))
    p.tube((0, -0.8, 0), (0, 0.35, 0), 1.0, "concrete", 0.9, 12)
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
    """The arms on top of a tower: wheels carry the cable, people can walk beside them to look after it."""
    p = Part(6 + k)
    count, gap = (8, 0.62) if k == 0 else (6, 0.55)
    long = count * gap
    for z in (-0.42, 0.42):
        p.box((0, -1.05, z), (2 * LANE + 1.6, 0.34, 0.16), "steel", cuts=(6, 1, 1))
    for x in np.linspace(-LANE - 0.6, LANE + 0.6, 7):
        p.box((x, -1.05, 0), (0.12, 0.26, 0.84), "steel")
    p.box((0, -1.35, 0), (1.5, 0.5, 1.5), "iron", 0.9)
    for s in (-1, 1):
        p.beam((s * 0.65, -2.2, 0.35), (s * (LANE - 0.6), -1.2, 0.42), 0.12, 0.12, "steel")
        p.beam((s * 0.65, -2.2, -0.35), (s * (LANE - 0.6), -1.2, -0.42), 0.12, 0.12, "steel")
        x = s * LANE
        p.box((x, -0.78, 0), (0.30, 0.34, 1.0), "iron")
        # Pairs of wheels on rocking beams.
        p.box((x, -0.52, 0), (0.10, 0.20, long * 0.62), "iron")
        for i in range(0, count, 2):
            z = (i + 0.5 - (count - 1) / 2) * gap
            p.box((x, -0.40, z), (0.14, 0.14, gap * 1.5), "steel")
        for i in range(count):
            z = (i - (count - 1) / 2) * gap
            p.tube((x - 0.09, -0.26, z), (x + 0.09, -0.26, z), 0.26, "iron", sides=12)
            p.tube((x - 0.11, -0.26, z), (x + 0.11, -0.26, z), 0.10, "steel", sides=8)
        # Catwalk outside the wheels.
        o = x + s * 0.72
        p.box((o, -0.92, 0), (0.62, 0.05, long + 0.6), "grate", cuts=(1, 1, 4))
        for z in np.linspace(-long / 2 - 0.2, long / 2 + 0.2, 5):
            p.beam((o + s * 0.30, -0.92, z), (o + s * 0.30, 0.12, z), 0.045, 0.045, "steel", (0, 0, 1))
        for y in (-0.42, 0.10):
            p.beam((o + s * 0.30, y, -long / 2 - 0.2), (o + s * 0.30, y, long / 2 + 0.2), 0.04, 0.04, "steel")
    # The frame used to lift the cable off its wheels.
    for s in (-1, 1):
        for z in (-0.38, 0.38):
            p.beam((s * (LANE + 0.2), -0.95, z), (s * (LANE + 0.2), 1.25, z), 0.09, 0.09, "steel", (0, 0, 1))
        p.box((s * (LANE + 0.2), 1.25, 0), (0.11, 0.11, 0.95), "steel")
    for z in (-0.38, 0.38):
        p.beam((-LANE - 0.4, 1.25, z), (LANE + 0.4, 1.25, z), 0.10, 0.12, "steel")
    for x in np.linspace(-LANE + 0.6, LANE - 0.6, 5):
        p.beam((x, 1.25, -0.38), (x + 0.6, 1.25, 0.38), 0.05, 0.05, "steel")
    return p


# --- Stations ------------------------------------------------------------------------------------


def railing(p, a, b, y, material="beam"):
    a, b = np.array(a, float), np.array(b, float)
    long = np.hypot(*(b - a))
    n = max(1, int(round(long / 1.9)))
    for i in range(n + 1):
        q = a + (b - a) * i / n
        p.box((q[0], y + 0.52, q[1]), (0.15, 1.24, 0.15), material)
    for up, w, h in ((0.36, 0.06, 0.13), (0.70, 0.06, 0.13), (1.14, 0.20, 0.09)):
        p.beam((a[0], y + up, a[1]), (b[0], y + up, b[1]), w, h, material, cuts=max(1, n // 2))


def stairs(p, x, half, high, rise, count, run):
    """Steps going down towards +x from (x, high)."""
    for i in range(count):
        top = high - rise * (i + 1)
        for q in (0.0, 0.17):
            p.box((x + run * (i + 0.28) + q * 1.0, top + rise * 0.86, 0), (0.15, 0.06, half * 2), "planks!", cuts=(1, 1, 4), along=2)
    end = (x + run * count, high - rise * count)
    for z in (-half, -half / 3, half / 3, half):
        p.beam((x - 0.1, high - 0.22, z), (end[0], end[1] - 0.05, z), 0.12, 0.34, "beam", cuts=4)
    for z in (-half, 0, half):
        for i in range(0, count + 1, 2):
            q = (x + run * i, high - rise * i)
            p.box((q[0], q[1] + 0.55, z), (0.13, 1.2, 0.13), "beam")
        for up in (0.62, 1.10):
            p.beam((x, high + up, z), (end[0], end[1] + up, z), 0.12, 0.09, "beam", cuts=3)


def deck(p, left, right, half, high, stilts=True):
    """A wooden platform on posts, with a dark space below."""
    mid, wide = (right - left) / 2, right + left
    p.box((mid, high - 0.06, 0), (wide, 0.12, half * 2), "planks!", cuts=(int(wide / 1.4), 1, int(half * 2 / 1.4)), along=0)
    for z in (-half, half):
        p.beam((-left, high - 0.30, z), (right, high - 0.30, z), 0.16, 0.38, "beam", cuts=8)
    for x in (-left, right):
        p.beam((x, high - 0.30, -half), (x, high - 0.30, half), 0.16, 0.38, "beam", cuts=8)
    p.box((mid, high / 2 - 1.2, 0), (wide - 1.4, high + 1.9, half * 2 - 1.4), "stone", cuts=(8, 2, 8))
    if stilts:
        for z in np.linspace(-half + 0.15, half - 0.15, int(half * 2 / 2.6) + 1):
            for x in (-left + 0.15, right - 0.15):
                p.tube((x, -2.0, z), (x, high - 0.4, z), 0.17, "beam", 0.15, 8)
        for x in np.linspace(-left + 0.15, right - 0.15, int(wide / 2.6) + 1):
            for z in (-half + 0.15, half - 0.15):
                p.tube((x, -2.0, z), (x, high - 0.4, z), 0.17, "beam", 0.15, 8)
        for z in (-half + 0.10, half - 0.10):
            xs = np.linspace(-left + 0.15, right - 0.15, int(wide / 2.6) + 1)
            for i in range(0, len(xs) - 1, 2):
                p.beam((xs[i], 0.1, z), (xs[i + 1], high - 0.5, z), 0.07, 0.16, "beam")


def bullwheel(p, z, y):
    """The big wheel the cable turns around."""
    r = LANE
    t = np.linspace(0, 2 * np.pi, 37)
    prof = [(-0.16, r + 0.10), (0.16, r + 0.10), (0.16, r - 0.02), (0.06, r - 0.10), (0.06, r - 0.32), (-0.06, r - 0.32), (-0.06, r - 0.10), (-0.16, r - 0.02), (-0.16, r + 0.10)]
    p.skin([[(np.cos(a) * q, y + h, z + np.sin(a) * q) for a in t] for h, q in prof], "paint#c9a227", scale=0.5)
    for a in np.arange(8) * np.pi / 4:
        p.beam((np.cos(a) * 0.4, y, z + np.sin(a) * 0.4), (np.cos(a) * (r - 0.3), y, z + np.sin(a) * (r - 0.3)), 0.20, 0.14, "paint#c9a227")
    p.tube((0, y - 0.5, z), (0, y + 0.35, z), 0.48, "iron", sides=14)


def lodge(p, at, size, wall, roof_deg=30, along_x=True, seed=1, base=0.5, windows=True):
    """A log cabin with deep snow on its roof. at: middle of its floor. size: along the ridge, across, wall height."""
    q = Part(seed)
    long, wide, high = size
    q.box((0, base / 2 - 0.6, 0), (long + 0.25, base + 1.2, wide + 0.25), "stone", cuts=(4, 1, 4))
    for s in (-1, 1):
        q.box((0, base + high / 2, s * (wide / 2 - 0.12)), (long, high, 0.24), wall, cuts=(5, 3, 1), along=0)
        q.box((s * (long / 2 - 0.12), base + high / 2, 0), (0.24, high, wide), wall, cuts=(1, 3, 4), along=2)
        for t in (-1, 1):  # log ends sticking out at the corners
            for i in range(int(high / 0.6)):
                y = base + 0.15 + i * 0.6
                q.tube((s * long / 2, y, t * (wide / 2 - 0.12)), (s * (long / 2 + 0.32), y, t * (wide / 2 - 0.12)), 0.145, "beam", sides=8)
                q.tube((s * (long / 2 - 0.12), y + 0.3, t * wide / 2), (s * (long / 2 - 0.12), y + 0.3, t * (wide / 2 + 0.32)), 0.145, "beam", sides=8)
    slope = np.radians(roof_deg)
    rise = np.tan(slope) * wide / 2
    top = base + high
    for s in (-1, 1):
        f = [(0, 1, 2)] if s > 0 else [(2, 1, 0)]
        q.add([(s * (long / 2 - 0.02), top, wide / 2), (s * (long / 2 - 0.02), top, -wide / 2), (s * (long / 2 - 0.02), top + rise, 0)], f, wall, along=2)
        over, eave = long + 1.7, wide / 2 + 0.85
        run = eave / np.cos(slope)
        mid = (0, top + rise - np.sin(slope) * run / 2 + 0.10, s * eave / 2)
        q.box(mid, (over, 0.14, run), "shingle", cuts=(6, 1, 3), along=0, pitch=s * roof_deg)
        for x in np.linspace(-over / 2 + 0.1, over / 2 - 0.1, 7):
            q.beam((x, top + rise - 0.08, 0), (x, top + rise - np.tan(slope) * eave - 0.02, s * eave), 0.11, 0.18, "beam", cuts=2)
        n = np.array([0, np.cos(slope), s * np.sin(slope)]) * 0.08
        # Thick snow, rolled over at the eaves.
        q.drift(np.array(mid) + n, (over + 0.12, run + 0.12), 0.52, seed=seed * 5 + s, pitch=s * roof_deg, sag=0.10, round_=0.42)
        for x in (-over / 2 + 0.05, over / 2 - 0.05):
            q.beam((x, top + rise + 0.02, 0), (x, top + rise - np.tan(slope) * eave + 0.05, s * eave), 0.07, 0.30, "beam", cuts=2)
        for x in np.arange(-over / 2 + 0.3, over / 2, 0.42):  # icicles
            if q.rng.random() < 0.6:
                y = top + rise - np.tan(slope) * eave + 0.02
                q.tube((x, y, s * (eave + 0.03)), (x, y - q.rng.uniform(0.15, 0.55), s * (eave + 0.03)), 0.035, "snow#cfe4f2!", 0.004, 5, caps=False)
    q.tube((-over / 2, top + rise + 0.10, 0), (over / 2, top + rise + 0.10, 0), 0.12, "beam")
    q.drift((0, top + rise + 0.30, 0), (over + 0.1, 1.1), 0.34, seed=seed + 40, round_=0.4)
    if windows:
        def pane(x, y, z, w, h, side):
            size_ = (w, h, 0.06) if side == "z" else (0.06, h, w)
            uv = [(0, 1), (1, 1), (1, 0), (0, 0)]
            s = np.sign(z) if side == "z" else np.sign(x)
            c = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]
            if side == "z":
                v = [(x + s * a, y + b, z + s * 0.045) for a, b in c]
            else:
                v = [(x + s * 0.045, y + b, z - s * a) for a, b in c]
            q.add(v, [(0, 1, 2, 3)], "window!", uv=[uv])
            for a in (-1, 1):
                if side == "z":
                    q.box((x + a * (w / 2 + 0.06), y, z + s * 0.05), (0.12, h + 0.24, 0.12), "beam#d8c8b8")
                    q.box((x + a * (w / 2 + 0.36), y, z + s * 0.04), (0.42, h + 0.1, 0.05), "paint#4d6b57!")
                else:
                    q.box((x + s * 0.05, y, z + a * (w / 2 + 0.06)), (0.12, h + 0.24, 0.12), "beam#d8c8b8")
                    q.box((x + s * 0.04, y, z + a * (w / 2 + 0.36)), (0.05, h + 0.1, 0.42), "paint#4d6b57!")
            for b, d in ((-1, 0.30), (1, 0.14)):
                if side == "z":
                    q.box((x, y + b * (h / 2 + 0.06), z + s * d / 2), (w + 0.36, 0.12, d), "beam#d8c8b8")
                else:
                    q.box((x + s * d / 2, y + b * (h / 2 + 0.06), z), (d, 0.12, w + 0.36), "beam#d8c8b8")

        y = base + high * 0.52
        pane(long * 0.22, y, wide / 2, 1.25, 1.15, "z")
        pane(-long * 0.05, y, -wide / 2, 1.25, 1.15, "z")
        pane(long / 2, y, 0.0, 1.3, 1.15, "x")
        pane(-long / 2, y, wide * 0.1, 1.3, 1.15, "x")
        pane(long / 2, top + rise * 0.40, 0, 0.8, 0.75, "x")
        x = -long * 0.24
        q.box((x, base + 1.05, wide / 2 + 0.02), (1.05, 2.1, 0.10), "planks#a98a6c!", along=1)
        for a in (-1, 1):
            q.box((x + a * 0.60, base + 1.08, wide / 2 + 0.05), (0.14, 2.3, 0.14), "beam#d8c8b8")
        q.box((x, base + 2.24, wide / 2 + 0.05), (1.4, 0.16, 0.16), "beam#d8c8b8")
        q.box((x, base - 0.10, wide / 2 + 0.55), (1.7, 0.22, 0.9), "planks!")
    p.join(q, at, yaw=0 if along_x else 90)
    return top + rise


@model("station_big")
def station_big(_):
    """Valley and summit station: a wide wooden terrace, a log lodge, and the wheel under an open roof of beams."""
    p = Part(11)
    left, right, half, high = 9.0, 18.0, 12.0, 2.2
    deck(p, left, right, half, high)
    stairs(p, right, 3.5, high, 0.31, 7, 0.70)
    for s in (-1, 1):
        railing(p, (right - 0.1, s * 3.6), (right - 0.1, s * (half - 0.1)), high)
        railing(p, (7.6, s * (half - 0.1)), (right - 0.1, s * (half - 0.1)), high)
        railing(p, (-left + 0.1, s * (half - 0.1)), (-6.4, s * (half - 0.1)), high)
    railing(p, (-left + 0.1, -half + 0.1), (-left + 0.1, half - 0.1), high)
    # Steel floor where the cabins pass.
    for s in (-1, 1):
        p.box((s * LANE, high + 0.02, 0), (2.9, 0.04, half * 2), "grate!", cuts=(2, 1, 14))
        p.box((s * LANE + 1.52, high + 0.03, 0), (0.12, 0.05, half * 2), "paint#d9a520!", cuts=(1, 1, 10))
        p.box((s * LANE - 1.52, high + 0.03, 0), (0.12, 0.05, half * 2), "paint#d9a520!", cuts=(1, 1, 10))
    # Heavy posts on stone feet carry the roof beams.
    ends = (-9.6, -3.2, 3.2, 9.6)
    for x in (-6.3, 6.3):
        for z in ends:
            p.box((x, high + 0.45, z), (1.05, 0.9, 1.05), "stone", 0.88)
            p.box((x, high + 3.95, z), (0.46, 6.2, 0.46), "beam", cuts=(1, 4, 1))
            for t in (-1, 1):
                p.beam((x, high + 5.2, z), (x, high + 6.9, z + t * 1.7), 0.18, 0.22, "beam", (1, 0, 0))
            p.beam((x, high + 5.2, z), (x - np.sign(x) * 1.7, high + 6.9, z), 0.18, 0.22, "beam", (0, 0, 1))
        p.beam((x, high + 7.10, -11.2), (x, high + 7.10, 11.2), 0.36, 0.44, "beam", cuts=10)
    for z in np.linspace(-10.8, 10.8, 10):
        p.beam((-7.4, high + 7.50, z), (7.4, high + 7.50, z), 0.22, 0.36, "beam", cuts=8)
    for x in np.linspace(-6.9, 6.9, 7):
        p.beam((x, high + 7.76, -11.4), (x, high + 7.76, 11.4), 0.16, 0.14, "beam#c9b8a4", cuts=10)
    # A real roof over the uphill third keeps the machines dry.
    p.box((0, high + 7.92, -8.0), (15.0, 0.12, 7.2), "roof", cuts=(8, 1, 5), along=0)
    p.drift((0, high + 7.98, -8.0), (15.1, 7.3), 0.46, seed=7, sag=0.08, round_=0.45)
    # Machines.
    bullwheel(p, 4.6, CABLE)
    p.box((0, CABLE - 0.95, 4.6), (2.0, 0.9, 2.4), "iron", cuts=(2, 1, 2))
    p.tube((0, CABLE - 0.95, 5.6), (0, CABLE - 0.95, 7.6), 0.55, "paint#3f6d8f", sides=14)
    p.box((0, CABLE - 0.95, 8.1), (1.3, 1.2, 0.9), "paint#59616b")
    for s in (-1, 1):
        p.beam((s * 0.8, CABLE - 0.6, -10.5), (s * 0.8, CABLE - 0.6, 10.5), 0.22, 0.40, "steel", cuts=8)
        p.beam((s * LANE, CABLE + 0.75, -11.0), (s * LANE, CABLE + 0.75, 11.0), 0.26, 0.34, "steel", cuts=8)
        for z in np.arange(-10.4, 10.6, 0.95):  # tyres that push the cabins along
            p.tube((s * (LANE - 0.55) - 0.08, CABLE + 0.42, z), (s * (LANE - 0.55) + 0.08, CABLE + 0.42, z), 0.27, "iron", sides=10)
            if int(z * 10) % 2:
                p.beam((s * (LANE - 0.55), CABLE + 0.42, z), (s * LANE, CABLE + 0.75, z), 0.06, 0.06, "steel")
        for z in ends:
            p.beam((s * LANE, CABLE + 0.9, z), (s * LANE, high + 7.3, z), 0.14, 0.14, "steel", (0, 0, 1))
            p.beam((s * 0.8, CABLE - 0.6, z), (s * 6.2, CABLE - 0.6, z), 0.16, 0.24, "steel")
    # The hut with the controls, between the lanes.
    p.box((0, high + 1.2, -8.2), (2.6, 2.4, 3.2), "planks#8a6a50", cuts=(2, 2, 2), along=1)
    p.box((0, high + 1.65, -8.2), (2.68, 0.95, 2.5), "glass!").box((0, high + 1.65, -8.2), (2.0, 0.95, 3.28), "glass!")
    p.box((0, high + 2.46, -8.2), (3.0, 0.12, 3.6), "roof")
    # Lodge, tables, a rack of skis, lights.
    lodge(p, (13.2, high - 0.45, -7.8), (7.6, 5.6, 2.7), "logs", 30, True, 3, base=0.45)
    p.box((15.6, high + 5.0, -8.8), (0.9, 2.4, 0.9), "stone", cuts=(1, 2, 1))
    p.box((15.6, high + 6.25, -8.8), (1.1, 0.14, 1.1), "concrete")
    for z in (4.6, 7.4, 10.0):
        table(p, (14.8, high, z))
    for z in (-3.9, 11.3):
        lantern(p, (right - 0.5, high, z), 3.0)
    lantern(p, (7.9, high, 11.3), 3.0)
    return p


def table(p, at):
    x, y, z = at
    p.box((x, y + 0.76, z), (2.1, 0.07, 0.8), "planks", cuts=(2, 1, 1))
    for s in (-1, 1):
        p.box((x, y + 0.45, z + s * 0.72), (2.1, 0.06, 0.3), "planks")
        p.beam((x + s * 0.75, y, z - 0.75), (x + s * 0.75, y + 0.74, z + 0.1), 0.08, 0.09, "beam", (1, 0, 0))
        p.beam((x + s * 0.75, y, z + 0.75), (x + s * 0.75, y + 0.74, z - 0.1), 0.08, 0.09, "beam", (1, 0, 0))
        p.box((x + s * 0.75, y + 0.41, z), (0.08, 0.08, 1.7), "beam")


def lantern(p, at, tall):
    x, y, z = at
    p.box((x, y + tall / 2, z), (0.16, tall, 0.16), "beam")
    p.beam((x, y + tall - 0.15, z), (x + 0.55, y + tall - 0.15, z), 0.08, 0.10, "beam")
    p.beam((x, y + tall - 0.75, z), (x + 0.42, y + tall - 0.2, z), 0.06, 0.07, "beam")
    p.box((x + 0.48, y + tall - 0.50, z), (0.22, 0.34, 0.22), "window!", 1.15)
    p.box((x + 0.48, y + tall - 0.29, z), (0.36, 0.06, 0.36), "iron", 0.5)


@model("station_small")
def station_small(_):
    """A modern hall of glass ribs on concrete legs, beside a wooden terrace."""
    p = Part(12)
    left, right, half, high = 8.0, 11.0, 8.0, 2.2
    mid, wide = (right - left) / 2, right + left
    p.box((mid, high - 0.22, 0), (wide, 0.44, half * 2), "concrete", cuts=(12, 1, 10))
    p.box((8.6, high + 0.03, 0), (4.6, 0.07, half * 2 - 0.2), "planks!", cuts=(3, 1, 10), along=0)
    p.box((mid, high / 2 - 1.3, 0), (wide - 1.6, high + 1.8, half * 2 - 1.6), "concrete", cuts=(8, 2, 7))
    stairs(p, right, 3.5, high, 0.31, 7, 0.70)
    for s in (-1, 1):
        railing(p, (right - 0.1, s * 3.6), (right - 0.1, s * (half - 0.1)), high, "iron")
        railing(p, (6.6, s * (half - 0.1)), (right - 0.1, s * (half - 0.1)), high, "iron")
        p.box((s * LANE, high + 0.02, 0), (2.9, 0.04, half * 2), "grate!", cuts=(2, 1, 9))
        p.box((s * LANE + 1.52, high + 0.03, 0), (0.12, 0.05, half * 2), "paint#d9a520!", cuts=(1, 1, 6))
        p.box((s * LANE - 1.52, high + 0.03, 0), (0.12, 0.05, half * 2), "paint#d9a520!", cuts=(1, 1, 6))
    railing(p, (-left + 0.1, -half + 0.1), (-left + 0.1, half - 0.1), high, "iron")
    # Two concrete legs between the lanes hold the hall up.
    for z in (-3.6, 3.6):
        p.box((0, high + 2.4, z), (1.5, 4.9, 1.9), "concrete", 0.92, cuts=(1, 4, 1))
        p.beam((-5.2, high + 5.1, z), (5.2, high + 5.1, z), 0.9, 0.6, "concrete", cuts=5)
    hz = 7.0
    p.box((0, high + 5.55, 0), (3.0, 0.5, hz * 2 - 1), "iron", cuts=(1, 1, 6))
    bullwheel(p, 0.4, CABLE)
    p.box((0, CABLE - 0.95, 0.4), (1.9, 0.9, 3.0), "paint#59616b", cuts=(1, 1, 2))
    # The hood: a skirt of painted steel, curved glass between ribs, a flat top.
    arc = [(5.75, 6.55), (5.95, 7.25), (5.95, 7.35), (5.80, 8.55), (5.25, 9.75), (4.25, 10.65), (2.9, 11.15), (2.7, 11.25), (0, 11.42)]
    outline = [(x, y, 0) for x, y in arc] + [(-x, y, 0) for x, y in arc[-2::-1]]
    stuff = ["paint#cfd4d8", "iron", "glass", "glass", "glass", "glass", "iron", "roof"]
    zs = np.linspace(-hz, hz, 9)
    rows = [[(x, y, z + (0.35 if z > 0 else -0.35) * (y > 9) * (abs(z) > hz - 0.1)) for z in zs] for x, y, _ in outline]
    p.skin(rows, stuff + stuff[::-1])
    p.skin([[(x * 0.985, y - 0.06, z) for x, y, z in r] for r in rows], "iron", flip=True)
    for z in zs:
        rib = [(x * 1.012, y + 0.05, z + (0.35 if z > 0 else -0.35) * (y > 9) * (abs(z) > hz - 0.1)) for x, y, _ in outline]
        for a, b in zip(rib[2:-3], rib[3:-2]):
            p.beam(a, b, 0.13, 0.10, "paint#cfd4d8", (0, 0, 1))
    p.drift((0, 11.18, 0), (6.4, hz * 2 + 0.5), 0.40, seed=5, round_=0.5)
    # Glass at both ends, above the way in.
    for s in (-1, 1):
        z = s * (hz + 0.02)
        pts = [(x * 0.985, y, z + s * 0.33 * (y > 9)) for x, y, _ in outline if y > 9.0]
        order = list(range(len(pts)))
        p.add(pts, [order if s < 0 else order[::-1]], "glass")
        for x in (-3.6, -1.8, 0, 1.8, 3.6):
            p.beam((x, 9.0, z), (x, 10.9 - abs(x) * 0.1, z + s * 0.3), 0.08, 0.08, "paint#cfd4d8", (1, 0, 0))
        p.beam((-5.7, 9.0, z), (5.7, 9.0, z), 0.18, 0.24, "paint#cfd4d8", cuts=4)
        p.beam((s * LANE, CABLE + 0.75, -hz), (s * LANE, CABLE + 0.75, hz), 0.24, 0.32, "steel", cuts=6)
        for z in np.arange(-6.6, 6.7, 0.95):
            p.tube((s * (LANE - 0.55) - 0.08, CABLE + 0.42, z), (s * (LANE - 0.55) + 0.08, CABLE + 0.42, z), 0.27, "iron", sides=10)
    p.tube((0, 11.3, -4.5), (0, 14.6, -4.5), 0.05, "steel").tube((0, 13.6, -4.5), (0.7, 13.6, -4.5), 0.03, "steel")
    table(p, (8.9, high + 0.06, -5.6))
    for z in (-7.3, 7.3):
        lantern(p, (right - 0.45, high, z), 3.0)
    p.box((-7.0, high + 1.2, 5.4), (1.6, 2.4, 3.4), "planks#8a6a50", cuts=(1, 2, 2), along=1)
    p.box((-7.0, high + 2.46, 5.4), (2.1, 0.12, 3.9), "roof")
    return p


# --- Houses --------------------------------------------------------------------------------------


@model("house_0", "house_1", "house_2")
def house(k):
    p = Part(20 + k)
    wall = ("logs", "logs#d2bfae", "logs#b59c88")[k]
    size = ((7.8, 6.2, 3.2), (8.6, 5.8, 2.8), (6.8, 6.4, 4.0))[k]
    base = 0.7
    top = lodge(p, (0, 0, 0), size, wall, (34, 30, 38)[k], True, 20 + k, base=base)
    long, wide, high = size
    x = (-1.9, 2.3, 1.6)[k]
    p.box((x, top - 0.1, -1.0), (0.95, 2.6, 0.95), "stone", cuts=(1, 3, 1))
    p.box((x, top + 1.25, -1.0), (1.2, 0.16, 1.2), "concrete").drift((x, top + 1.33, -1.0), (1.2, 1.2), 0.2, round_=0.3)
    if k == 1:  # a porch along the front
        z = wide / 2
        p.box((0, base - 0.12, z + 1.1), (long, 0.16, 2.2), "planks!", cuts=(5, 1, 2), along=0)
        for a in np.linspace(-long / 2 + 0.2, long / 2 - 0.2, 4):
            p.box((a, base + 1.2, z + 2.0), (0.18, 2.6, 0.18), "beam")
        p.box((0, base + 2.62, z + 1.25), (long + 0.6, 0.12, 2.9), "shingle", cuts=(5, 1, 2), along=0, pitch=12)
        p.drift((0, base + 2.70, z + 1.28), (long + 0.7, 2.9), 0.40, seed=9, pitch=12, sag=0.08)
        railing(p, (-long / 2 + 0.2, z + 2.0), (-long * 0.24 - 0.9, z + 2.0), base)
        railing(p, (-long * 0.24 + 0.9, z + 2.0), (long / 2 - 0.2, z + 2.0), base)
    if k == 2:  # a balcony below the gable
        x = long / 2 + 0.55
        p.box((x, base + 2.7, 0), (1.3, 0.12, 4.2), "planks!", cuts=(1, 1, 3), along=2)
        for z in (-1.9, 1.9):
            p.beam((long / 2, base + 1.7, z), (x + 0.5, base + 2.65, z), 0.14, 0.16, "beam", (0, 0, 1))
        railing(p, (x + 0.55, -2.0), (x + 0.55, 2.0), base + 2.7)
    # Firewood under a little roof.
    rng, fx = p.rng, -long / 2 - 0.65
    for row in range(5):
        for i in range(9):
            z = -1.6 + i * 0.36 + (row % 2) * 0.18
            p.tube((fx - 0.38, 0.25 + row * 0.29, z), (fx + 0.38, 0.25 + row * 0.29, z), rng.uniform(0.13, 0.18), "beam#e0c8a8", sides=7)
    p.box((fx, 1.95, 0), (1.3, 0.10, 4.0), "planks", along=2, roll=10).drift((fx, 2.0, 0), (1.3, 4.0), 0.26, seed=4, roll=10)
    for z in (-1.95, 1.95):
        p.box((fx - 0.4, 0.9, z), (0.12, 2.1, 0.12), "beam")
    # Snow pushed up against the walls.
    for s in (-1, 1):
        p.ball((s * long * 0.2, 0.0, -wide / 2 - 0.3), (long * 0.42, 0.75, 1.1), "snow", 4, 14, True, 0.04)
        p.ball((s * (long / 2 + 0.2), 0.0, s * wide * 0.26), (1.0, 0.65, wide * 0.32), "snow", 4, 12, True, 0.04)
    return p


# --- Along the runs ------------------------------------------------------------------------------


@model("arch")
def arch(_):
    p = Part(31)
    for s in (-1, 1):
        x = s * 6
        p.box((x, 0.15, 0), (1.35, 1.5, 1.35), "stone", 0.88)
        p.tube((x, 0.6, 0), (x, 6.2, 0), 0.36, "beam", 0.33, 12, cuts=3)
        p.tube((x, 0.95, 0), (x, 1.15, 0), 0.41, "iron", sides=12, caps=False)
        p.tube((x - s * 0.1, 4.1, 0), (x - s * 2.1, 6.0, 0), 0.20, "beam", sides=9)
        p.ball((x, -0.1, 0.2), (1.5, 0.75, 1.35), "snow", 4, 13, True, 0.05)
        p.tube((x, 5.92, 0), (x, 6.12, 0), 0.40, "iron", sides=12, caps=False)
    for z in (-0.27, 0.27):
        p.tube((-7.3, 6.42, z), (7.3, 6.42, z), 0.27, "beam", 0.25, 10, cuts=6)
    p.tube((-6.0, 5.35, 0), (6.0, 5.35, 0), 0.15, "beam", sides=8, cuts=4)
    p.box((0, 5.55, 0.32), (4.6, 0.95, 0.10), "planks#8a6448!", along=0)
    p.drift((0, 6.60, 0), (14.5, 0.95), 0.30, seed=3, round_=0.34)
    return p


@model("slalom")
def slalom(_):
    """Two poles with a cloth panel between them. The origin is the inner pole."""
    p = Part(32)
    for x in (0.0, 1.15):
        p.tube((x, -0.4, 0), (x, 2.25, 0), 0.028, "paint*!", sides=6)
        p.tube((x, 0.0, 0), (x, 0.22, 0), 0.045, "iron", sides=6)
    u = np.linspace(0.03, 1.12, 7)
    rows = [[(a, y, 0.03 * np.sin(a * 5 + y * 2)) for a in u] for y in np.linspace(1.18, 2.12, 5)]
    p.skin(rows, "cloth*!").skin(rows, "cloth*!", flip=True)
    return p


@model("flag_pole")
def flag_pole(_):
    p = Part(33)
    p.tube((0, -0.6, 0), (0, 8.6, 0), 0.10, "beam#e8dccb", 0.055, 10, cuts=3).ball((0, 8.66, 0), 0.13, "paint#d9b45a", 5, 10)
    for a in np.arange(3) * 2 * np.pi / 3:  # stones around its foot
        p.ball((np.cos(a) * 0.42, 0.0, np.sin(a) * 0.42), (0.42, 0.34, 0.36), "stone", 4, 8, True, 0.10)
    return p.ball((0, -0.15, 0), (1.35, 0.55, 1.2), "snow", 5, 14, True, 0.05)


@model("flag_cloth")
def flag_cloth(_):
    p = Part(34)
    u = np.linspace(0, 1, 13)
    rows = [[(0.07 + x * 2.6, y + (0.875 - y) * 0.22 * x, 0) for x in u] for y in np.linspace(0, 1.75, 6)]
    return p.skin(rows, "cloth*!")


@model("plank")
def plank(_):
    return Part(35).box((0, 0, 0), (2.9, 0.09, 0.58), "planks!", cuts=(3, 1, 1), along=0)


@model("bridge_post")
def bridge_post(_):
    p = Part(36).tube((0, -2, 0), (0, 2.5, 0), 0.22, "beam", 0.19, 10, cuts=2)
    p.tube((0, 1.32, 0), (0, 1.62, 0), 0.25, "rope", sides=10, caps=False).box((0, 0.1, 0), (0.9, 1.0, 0.9), "stone", 0.85)
    return p.drift((0, 2.47, 0), (0.44, 0.44), 0.16, round_=0.2, step=0.2)


@model("net")
def net(_):
    """Orange safety net: threads, because holes in a picture look wrong from far away."""
    p = Part(37)
    for x in (0, 2, 4, 6):
        p.tube((x, -0.4, 0), (x, 1.62, 0), 0.035, "paint#3b414d", sides=6)
    for y in np.arange(0.25, 1.5, 0.155):
        pts = [(x, y - 0.05 * np.sin((x % 2) / 2 * np.pi), 0.02 * np.sin(x * 3)) for x in np.linspace(0, 6, 13)]
        for a, b in zip(pts, pts[1:]):
            p.beam(a, b, 0.012, 0.030, "cloth#f0743a!")
    for x in np.arange(0.1, 6, 0.28):
        p.beam((x, 0.22, 0), (x, 1.46, 0), 0.030, 0.012, "cloth#f0743a!")
    return p


@model("bench")
def bench(_):
    p = Part(38)
    for z in (-0.22, 0.0, 0.22):
        p.box((0, 0.48, z), (2.1, 0.06, 0.18), "planks")
    for y in (0.78, 1.0):
        p.box((0, y, 0.36 + (y - 0.7) * 0.2), (2.1, 0.16, 0.05), "planks", pitch=-12)
    for x in (-0.85, 0.85):
        p.box((x, 0.22, -0.18), (0.09, 0.52, 0.09), "beam").beam((x, -0.05, 0.28), (x, 1.12, 0.44), 0.09, 0.09, "beam", (1, 0, 0))
        p.box((x, 0.42, 0.05), (0.08, 0.08, 0.66), "beam")
    return p


@model("lamp")
def lamp(_):
    p = Part(39)
    p.box((0, 1.9, 0), (0.17, 4.6, 0.17), "beam", cuts=(1, 3, 1)).box((0, 0.05, 0), (0.5, 0.5, 0.5), "stone", 0.85)
    for s in (-1, 1):
        p.beam((0, 3.95, 0), (s * 0.62, 3.95, 0), 0.09, 0.10, "beam").beam((0, 3.35, 0), (s * 0.46, 3.90, 0), 0.06, 0.07, "beam")
        p.box((s * 0.55, 3.58, 0), (0.24, 0.38, 0.24), "window!", 1.15).box((s * 0.55, 3.82, 0), (0.40, 0.07, 0.40), "iron", 0.5)
    return p.ball((0, -0.12, 0), (0.75, 0.3, 0.7), "snow", 3, 10, True, 0.05)


@model("snowman")
def snowman(_):
    p = Part(40)
    p.ball((0, 0.62, 0), (0.86, 0.74, 0.86), "snow", 9, 16, False, 0.02).ball((0, 1.68, 0), (0.60, 0.56, 0.60), "snow", 9, 14, False, 0.02)
    p.ball((0, 2.46, 0), (0.41, 0.39, 0.41), "snow", 8, 14, False, 0.02).tube((0, 2.47, -0.36), (0, 2.43, -0.86), 0.055, "paint#e8782e", 0.008, 8)
    p.tube((0, 2.74, 0), (0, 2.79, 0), 0.46, "cloth#2a2f38", sides=16).tube((0, 2.79, 0), (0, 3.12, 0), 0.29, "cloth#2a2f38", 0.31, 16)
    p.tube((0, 2.80, 0), (0, 2.88, 0), 0.31, "cloth#b8382c", 0.31, 16, caps=False)
    p.tube((0, 2.02, 0), (0, 2.18, 0), 0.40, "cloth#b8382c", 0.36, 14).box((0.22, 1.82, -0.52), (0.18, 0.55, 0.07), "cloth#b8382c", roll=6, pitch=12)
    for x in (-1, 1):
        p.ball((x * 0.14, 2.56, -0.36), 0.04, "iron", 4, 7)
        p.path([(x * 0.5, 1.75, 0), (x * 0.9, 2.0, -0.05), (x * 1.3, 2.35, -0.12)], 0.028, "beam", 5)
        p.path([(x * 1.05, 2.12, -0.07), (x * 1.32, 2.12, -0.1)], 0.018, "beam", 4)
    for y in (1.45, 1.68, 1.9):
        p.ball((0, y, -0.59), 0.04, "iron", 4, 7)
    return p.ball((0, -0.1, 0), (1.4, 0.3, 1.3), "snow", 3, 14, True, 0.05)


@model("ski_rack")
def ski_rack(_):
    p = Part(41)
    for x in (-1.75, 1.75):
        p.box((x, 0.55, 0), (0.13, 1.5, 0.13), "beam").beam((x, 0.0, -0.45), (x, 0.8, 0), 0.08, 0.10, "beam", (1, 0, 0))
    p.beam((-1.85, 1.15, 0), (1.85, 1.15, 0), 0.10, 0.12, "beam", cuts=2).beam((-1.85, 0.35, -0.2), (1.85, 0.35, -0.2), 0.10, 0.10, "beam", cuts=2)
    colors = ("c8452f", "2f5fae", "d9a02c", "3d8f86", "8a4f9e", "30363f")
    for i in range(8):
        x = -1.45 + i * 0.41
        for s in (-0.055, 0.055):
            q = Part(i)
            q.beam((0, 0, 0), (0, 1.55, 0), 0.085, 0.018, f"paint#{colors[i % 6]}!", (0, 0, 1), cuts=2)
            q.beam((0, 1.55, 0), (0, 1.72, -0.07), 0.080, 0.014, f"paint#{colors[i % 6]}!", (0, 0, 1))
            q.box((0, 0.72, 0.03), (0.06, 0.24, 0.05), "iron!")
            p.join(q, (x + s, 0.02, -0.16), pitch=8)
    return p


@model("signpost")
def signpost(_):
    p = Part(42).tube((0, -0.4, 0), (0, 3.0, 0), 0.10, "beam", 0.085, 9, cuts=2)
    for y, a, tint in ((2.55, 12, "2f5fae"), (2.08, -28, "b8382c"), (1.61, 40, "26292e")):
        q = Part(int(y * 10))
        q.add([(-0.5, -0.18, 0), (0.85, -0.18, 0), (1.12, 0, 0), (0.85, 0.18, 0), (-0.5, 0.18, 0), (-0.5, -0.18, 0.05), (0.85, -0.18, 0.05), (1.12, 0, 0.05), (0.85, 0.18, 0.05), (-0.5, 0.18, 0.05)],
              [(4, 3, 2, 1, 0), (5, 6, 7, 8, 9), (0, 1, 6, 5), (1, 2, 7, 6), (2, 3, 8, 7), (3, 4, 9, 8), (4, 0, 5, 9)], f"paint#{tint}!")
        q.box((0.1, 0, 0.055), (0.8, 0.07, 0.01), "paint#ffffff!")
        p.join(q, (0, y, -0.14), yaw=a)
    return p.drift((0, 2.98, 0), (0.26, 0.26), 0.12, round_=0.12, step=0.1).ball((0, -0.1, 0), (0.8, 0.35, 0.8), "snow", 3, 10, True, 0.05)


# --- Showing the way, and feeling at home ----------------------------------------------------------


@model("piste_pole")
def piste_pole(_):
    """Marks the edge of a run in the colour of the run."""
    p = Part(43).tube((0, -0.5, 0), (0, 1.55, 0), 0.036, "paint#e9ecef!", sides=5, caps=False)
    p.tube((0, 1.55, 0), (0, 2.25, 0), 0.040, "paint*!", sides=5)
    return p.tube((0, 1.93, -0.02), (0, 1.93, 0.02), 0.22, "paint*!", sides=10, smooth=False)


@model("run_sign")
def run_sign(_):
    """A board with an arrow down the run, which begins at +z of it."""
    p = Part(44)
    for x in (-0.95, 0.95):
        p.tube((x, -0.5, 0), (x, 2.75, 0), 0.075, "beam", sides=7, cuts=2)
        p.ball((x, -0.08, 0), (0.5, 0.3, 0.5), "snow", 3, 9, True, 0.05)
    p.box((0, 2.02, 0.09), (2.3, 1.05, 0.06), "planks", cuts=(2, 1, 1), along=0).drift((0, 2.54, 0.09), (2.4, 0.26), 0.16, round_=0.14, step=0.3)
    for s in (-1, 1):
        q = [(0.0, 1.62, 0), (0.62, 2.06, 0), (0.62, 2.38, 0), (0.0, 1.94, 0), (-0.62, 2.38, 0), (-0.62, 2.06, 0)]
        q = [(x, y, 0.09 + s * 0.036) for x, y, _ in q]
        p.add(q, [(0, 1, 2, 3), (0, 3, 4, 5)] if s > 0 else [(3, 2, 1, 0), (5, 4, 3, 0)], "paint*!")
    return p


@model("light_string")
def light_string(_):
    """Warm bulbs on a wire between two posts 12 m apart. Its ends are at height 0."""
    p = Part(45)
    x = np.linspace(-6, 6, 25)
    y = 1.05 * ((x / 6) ** 2 - 1)
    p.path([(a, b, 0) for a, b in zip(x[::2], y[::2])], 0.014, "iron!", 3)
    for a, b in zip(x[1::2], y[1::2]):
        p.tube((a, b - 0.02, 0), (a, b - 0.09, 0), 0.030, "iron!", sides=4, caps=False).ball((a, b - 0.16, 0), 0.085, "window!", 3, 6)
    return p


@model("tree_lights")
def tree_lights(_):
    """Bulbs wound around a fir 10 m high, and a star on top."""
    p = Part(46)
    for i in range(96):
        t = (i + 0.5) / 96
        y = 1.5 + 7.7 * t
        r = 2.75 * (1 - t) ** 0.85 + 0.12
        a = i * 2.399 if i % 2 else t * 2 * np.pi * 9
        p.ball((np.cos(a) * r, y, np.sin(a) * r), 0.10, "window!", 2, 5)
    star = [(np.cos(a) * r, 10.0 + np.sin(a) * r) for a, r in zip(np.arange(10) * np.pi / 5 + np.pi / 2, [0.62, 0.26] * 5)]
    for s in (-1, 1):
        verts = [(x, y, 0) for x, y in star] + [(0, 10.0, s * 0.17)]
        p.add(verts, [(i, (i + 1) % 10, 10) if s > 0 else ((i + 1) % 10, i, 10) for i in range(10)], "window!")
    return p


@model("cafe")
def cafe(_):
    p = Part(47)
    table(p, (0, 0, 0))
    return p


@model("parasol")
def parasol(_):
    """Stands in the middle of a table. With mugs."""
    p = Part(49)
    p.tube((0, 0.0, 0), (0, 2.95, 0), 0.035, "beam", sides=6).box((0, 0.07, 0), (0.5, 0.14, 0.5), "stone", 0.9)
    a = np.arange(9) * np.pi / 4 + np.pi / 8
    rows = [[(np.cos(t) * r, y, np.sin(t) * r) for t in -a] for r, y in ((1.62, 2.28), (1.60, 2.42), (0.85, 2.72), (0.04, 2.94))]
    p.skin(rows, "cloth*", smooth=False).skin(rows, "cloth*!", smooth=False, flip=True)
    for x, z in ((-0.6, 0.2), (0.35, -0.22), (0.7, 0.18)):  # mugs
        p.tube((x, 0.79, z), (x, 0.90, z), 0.045, "paint#d9573f!", sides=7).box((x, 0.90, z), (0.05, 0.005, 0.05), "paint#4a2c1c!")
    return p


@model("sled")
def sled(_):
    p = Part(48)
    for x in (-0.24, 0.24):
        p.path([(x, 0.03, 0.75), (x, 0.03, -0.45), (x, 0.09, -0.72), (x, 0.24, -0.88), (x, 0.40, -0.84)], 0.022, "beam#c89868!", 5)
        for z in (0.5, 0.0, -0.45):
            p.tube((x, 0.03, z), (x * 0.86, 0.27, z), 0.018, "beam#c89868!", sides=4, caps=False)
    for x in (-0.18, -0.06, 0.06, 0.18):
        p.box((x, 0.28, 0.05), (0.09, 0.025, 1.35), "planks#d9a878!", along=2)
    return p.path([(-0.24, 0.40, -0.84), (-0.1, 0.12, -1.3), (0.1, 0.05, -1.5), (0.24, 0.40, -0.84)], 0.010, "cloth#b8382c!", 4)


# --- On the ice ------------------------------------------------------------------------------------


@model("bank")
def bank(_):
    """Snow swept to the side. Many of these in a row make the edge of a rink."""
    p = Part(50)
    for i, (x, z, r, high) in enumerate(((-0.75, 0.08, 1.05, 0.44), (0.70, -0.06, 1.15, 0.50), (0.0, 0.18, 0.95, 0.40), (1.55, 0.10, 0.75, 0.33))):
        p.ball((x, -0.04, z), (r, high, 0.70 + 0.05 * (i % 2)), "snow", 4, 11, True, 0.09)
    return p


def skate(p, at, tint, **angles):
    """A boot with a blade, 30 cm long, heel at +z. Its origin is where the laces are tied."""
    q = Part(51)
    q.tube((0, 0.02, 0.06), (0, -0.20, 0.07), 0.062, f"cloth#{tint}!", 0.066, 8)
    q.box((0, -0.235, -0.02), (0.105, 0.09, 0.27), f"cloth#{tint}!", 0.8)
    q.box((0, -0.292, -0.01), (0.10, 0.03, 0.28), "paint#20242c!")
    blade(q, (0, -0.306, 0))
    p.join(q, at, **angles)


def blade(p, at):
    x, y, z = at
    for dz in (-0.09, 0.10):
        p.box((x, y - 0.022, z + dz), (0.030, 0.045, 0.06), "paint#eef2f5!")
    p.box((x, y - 0.056, z), (0.016, 0.030, 0.31), "paint#c9d4dc!")
    p.box((x, y - 0.046, z - 0.17), (0.016, 0.026, 0.05), "paint#c9d4dc!", pitch=38)


@model("skate_blade")
def skate_blade(_):
    """Goes under a boot. The origin is the middle of its sole."""
    p = Part(52)
    blade(p, (0, 0, 0))
    return p


@model("skate_rack")
def skate_rack(_):
    """Pairs of skates to borrow, under a board that shows one."""
    p = Part(53)
    for x in (-1.7, 1.7):
        p.box((x, 1.05, 0), (0.14, 2.7, 0.14), "beam", cuts=(1, 2, 1)).beam((x, 0.0, 0.5), (x, 1.0, 0), 0.08, 0.10, "beam", (1, 0, 0))
        p.ball((x, -0.06, 0), (0.55, 0.28, 0.5), "snow", 3, 10, True, 0.05)
    for y in (0.80, 1.45):
        p.beam((-1.8, y, 0), (1.8, y, 0), 0.10, 0.10, "beam", cuts=2)
    tints = ("f1ede4", "23262e", "f1ede4", "b8382c", "f1ede4", "2f5fae", "23262e")
    for k, y in enumerate((0.80, 1.45)):
        for i in range(6 + k):
            x = -1.40 + i * 0.47 + (0.0 if k else 0.22)
            for side in (-1, 1):
                skate(p, (x + side * 0.075, y - 0.10, -0.10), tints[(i * 3 + k) % 7], yaw=side * 7 + 90, pitch=side * 4)
                p.beam((x, y + 0.05, -0.04), (x + side * 0.075, y - 0.10, -0.10), 0.012, 0.012, "cloth#f4f4f0!")
    p.box((0, 2.18, 0), (2.5, 0.95, 0.08), "planks", cuts=(2, 1, 1), along=0).drift((0, 2.65, 0), (3.7, 0.34), 0.20, round_=0.17, step=0.3)
    boot = [(0.12, 0.34), (-0.16, 0.34), (-0.17, -0.02), (-0.12, -0.12), (0.36, -0.12), (0.40, -0.02), (0.32, 0.05), (0.14, 0.08)]
    blade_ = [(-0.18, -0.20), (0.40, -0.20), (0.47, -0.14), (0.50, -0.17), (0.42, -0.255), (-0.18, -0.255)]
    for s in (-1, 1):
        for shape, tint in ((boot, "f4f1ea"), (blade_, "f4f1ea"), ([(-0.10, -0.12), (-0.04, -0.12), (-0.04, -0.21), (-0.10, -0.21)], "f4f1ea"),
                            ([(0.22, -0.12), (0.28, -0.12), (0.28, -0.21), (0.22, -0.21)], "f4f1ea")):  # fmt: skip
            q = [(-a * s * 1.05, 2.13 + b * 1.05, s * 0.046) for a, b in shape]
            # Both ways round: only one of them faces outwards.
            area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(q, q[1:] + q[:1]))
            order = list(range(len(q)))
            p.add(q, [tuple(order if (area > 0) == (s > 0) else order[::-1])], f"paint#{tint}!")
    return p


@model("goal")
def goal(_):
    """For ice hockey, a little larger than life. The goal line runs along x, the net hangs at +z."""
    p = Part(54)
    wide, high, deep = 1.55, 1.55, 1.05
    red, thread = "paint#c8352b!", "cloth#eef1f4!"
    for x in (-wide, wide):
        p.tube((x, -0.05, 0), (x, high, 0), 0.055, red, sides=8).path([(x, high, 0), (x, high, 0.35), (x, 0.9, deep * 0.9), (x, 0.03, deep)], 0.035, red, 6)
    p.tube((-wide - 0.04, high, 0), (wide + 0.04, high, 0), 0.055, red, sides=8).tube((-wide, 0.03, deep), (wide, 0.03, deep), 0.035, red, sides=6)
    back = [np.array(q, float) for q in ((high, 0.0), (high, 0.35), (0.9, deep * 0.9), (0.03, deep))]
    for x in np.linspace(-wide, wide, 15):
        for a, b in zip(back, back[1:]):
            p.beam((x, *a), (x, *b), 0.014, 0.014, thread)
    for a, b in zip(back, back[1:]):
        for t in np.linspace(0, 1, 3 if a[0] == b[0] else 5)[:-1]:
            y, z = a + (b - a) * t
            p.beam((-wide, y, z), (wide, y, z), 0.014, 0.014, thread)
    for x in (-wide, wide):
        for y in np.arange(0.2, high, 0.24):
            p.beam((x, y, 0), (x, y, deep * (0.97 if y < 0.9 else 0.33 + 0.6 * (high - y) / 0.65)), 0.014, 0.014, thread)
        for z in np.arange(0.2, deep, 0.2):
            p.beam((x, 0.02, z), (x, high if z < 0.36 else high - (z - 0.35) * 1.1, z), 0.014, 0.014, thread)
    return p


@model("puck")
def puck(_):
    """Four times as big as a real one, or nobody would see it from up here."""
    p = Part(55).tube((0, 0.0, 0), (0, 0.17, 0), 0.31, "paint#1d2027!", 0.31, 18)
    return p.tube((0, 0.17, 0), (0, 0.185, 0), 0.20, "paint#e8e4da!", 0.20, 16)


@model("ice_lantern")
def ice_lantern(_):
    """Blocks of clear ice around a candle."""
    p = Part(56)
    for row, (r, n) in enumerate(((0.34, 7), (0.30, 6), (0.24, 5))):
        for i in range(n):
            a = 360 / n * (i + row * 0.5) + p.rng.uniform(-4, 4)
            c = np.radians(a)
            p.box((np.sin(c) * r, 0.13 + row * 0.25, np.cos(c) * r), (0.25, 0.22, 0.13), "snow#b9dcee!", yaw=a)
    p.tube((0, 0.02, 0), (0, 0.46, 0), 0.13, "window!", 0.10, 8)
    return p.ball((0, -0.08, 0), (0.75, 0.20, 0.7), "snow", 3, 10, True, 0.05)


# --- The wing ------------------------------------------------------------------------------------


@model("wing", "wing_b", "wing_c")
def wing(k):
    """A paraglider: swollen cells of thin cloth, lines, risers. The origin is where the harness hooks in."""
    p = Part(50 + k)
    # Middle, panels towards the tips, tips, and the band along the front edge.
    white, near, far, tip, front = (
        ("f4f5f2", "f4f5f2", "2f62c4", "d8402f", "2f62c4"),
        ("f0b62e", "ea8a2c", "d9502c", "b8322c", "f4f5f2"),
        ("d63a3e", "d63a3e", "f0c23c", "2b2f3a", "f4f5f2"),
    )[k]
    cells, half_arc, radius = 34, 1.02, 5.9
    foil = [(1.0, 0.0), (0.80, 0.105), (0.55, 0.235), (0.32, 0.325), (0.16, 0.315), (0.06, 0.230), (0.012, 0.120), (0.0, 0.03),
            (0.03, -0.045), (0.12, -0.075), (0.35, -0.060), (0.65, -0.025), (1.0, 0.0)]
    sub = 4  # points across one cell, to round it
    spans = np.linspace(-1, 1, cells * sub + 1)
    rows = []
    for u, t in foil:
        row = []
        for i, s in enumerate(spans):
            swell = np.sin((i % sub) / sub * np.pi)  # 0 at a seam, 1 in the middle of a cell
            a = s * half_arc
            chord = 3.0 * np.sqrt(max(0.05, 1 - 0.86 * abs(s) ** 2.6))
            out = np.array([np.sin(a), np.cos(a)])
            edge = 1 - 0.6 * abs(s) ** 6
            lift = t * 1.05 * edge * (1 + 0.20 * swell) + (0.035 * swell if t > 0 else -0.05 * swell) * min(1, (1 - u) * 5)
            mid = np.array([radius * np.sin(a), 2.55 + 5.15 * np.cos(a)])
            q = mid + out * lift
            row.append((q[0], q[1], (u - 0.30) * chord + 0.55 * abs(s) ** 3))
        rows.append(row)
    rows = np.array(rows)
    for i in range(len(foil) - 1):
        top = foil[i][1] > 0 and i < 7
        for c in range(cells):
            s = abs((c + 0.5) / cells * 2 - 1)
            sweep = s + (foil[i][0] - 0.4) * 0.26
            tint = tip if sweep > 0.86 else far if sweep > 0.66 else near if sweep > 0.5 else white
            if top and 0.0 <= foil[i][0] < 0.10 or i == 6:
                tint = front if s < 0.86 else tip
            if not top:
                tint = "e3e6ea" if s < 0.7 else far
            here = rows[i : i + 2, c * sub : (c + 1) * sub + 1]
            p.skin(here, f"cloth#{tint}!", smooth=True)
    # Lines gather into two risers on each side.
    for side in (-1, 1):
        hook = np.array([side * 0.26, 0.0, 0.0])
        riser = np.array([side * 0.30, 0.55, -0.02])
        p.beam(hook, riser, 0.05, 0.02, "cloth#1c2027!")
        for u, back in ((0.10, -0.10), (0.38, 0.0), (0.68, 0.10), (0.98, 0.22)):
            for s0 in (0.16, 0.48, 0.80):
                a = side * s0 * half_arc
                joint = np.array([radius * 0.52 * np.sin(a) + side * 0.12, 2.35 + 1.55 * np.cos(a), 0.4 * back + (u - 0.4) * 1.2])
                start = riser + [0, 0, back * 0.5]
                p.tube(start, joint, 0.008, "cloth#39404c!", sides=3, caps=False)
                for ds in (-0.11, 0.05, 0.16):
                    s = min(0.97, s0 + ds)
                    b = side * s * half_arc
                    chord = 3.0 * np.sqrt(max(0.05, 1 - 0.86 * s**2.6))
                    end = (radius * np.sin(b), 2.55 + 5.15 * np.cos(b) - 0.03, (u - 0.30) * chord + 0.55 * s**3)
                    p.tube(joint, end, 0.006, "cloth#39404c!", sides=3, caps=False)
    return p


# --- Saving --------------------------------------------------------------------------------------


def build(name):
    make, i = kit[name]
    part = make(i)
    big = name.startswith(("station", "tower"))
    return name, part.light(24 if big else 32)


def main():
    wanted = sys.argv[2:]
    names = [n for n in kit if not wanted or n in wanted]
    names.sort(key=lambda n: not n.startswith(("station", "house", "wing", "tower")))
    with Pool() as pool:
        made = dict(pool.imap_unordered(build, names))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for name in names:
        made[name].to_blender(name, bpy)
    if not wanted:
        bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                                  export_all_vertex_colors=True, export_materials="NONE", export_animations=False)
    print({n: sum(len(f) - 2 for f in made[n].faces) for n in names})


if __name__ == "__main__":
    main()
