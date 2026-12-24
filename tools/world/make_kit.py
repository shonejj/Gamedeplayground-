"""Model everything that stands, hangs, skis or flies on the mountain, and save it as one kit.glb.

    python tools/world/make_kit.py [preview.png]
"""
import sys
from pathlib import Path

import bpy
import numpy as np

from shapes import Model

OUT = Path(__file__).parents[2] / "game/mountain/world/kit.glb"
WOOD, WOOD_DARK, WOOD_LIGHT = "#7d5a42", "#553c2c", "#a07c5a"
STEEL, STEEL_DARK, GLASS = "#8b96a6", "#4c5666", "#27405a"
SNOW, SNOW_SHADE = "#f4f8fc", "#b9cbe0"
WARM = "#ffcf7a"
SKIN = "#e8b48e"
kit = {}


def tree(seed, tiers=6, sides=9, height=7.4):
    rng = np.random.default_rng(seed)
    m = Model().tube((0, -0.6, 0), (0, height * 0.3, 0), 0.22, "#4b3a33", 0.16, 5, False)
    for k in range(tiers):
        t = k / (tiers - 1)
        low, wide = 0.75 + t * (height - 2.0), (2.15 * (1 - t) ** 0.85 + 0.42) * rng.uniform(0.92, 1.08)
        tall = 1.95 - 0.5 * t
        spin = rng.uniform(0, 6.28)
        v, c = [(0, low + tall, 0)], ["#6f8484" if k < tiers - 1 else SNOW]
        for i in range(sides * 2):
            a = spin + i * np.pi / sides
            tip = i % 2 == 0
            r = wide * (rng.uniform(0.88, 1.12) if tip else 0.62)
            v.append((r * np.cos(a), low - (0.32 if tip else -0.12) + rng.uniform(-0.08, 0.08), r * np.sin(a)))
            c.append(SNOW if tip and rng.random() < 0.8 else "#4a625e" if tip else "#22383a")
        # A middle ring carries the snow load.
        base = len(v)
        for i in range(sides * 2):
            a = spin + i * np.pi / sides
            r = wide * (0.56 if i % 2 == 0 else 0.42)
            v.append((r * np.cos(a), low + tall * 0.40 + (0.1 if i % 2 == 0 else -0.04), r * np.sin(a)))
            c.append("#e6eef6" if i % 2 == 0 else "#334c4c")
        n = sides * 2
        f = [(0, base + (i + 1) % n, base + i) for i in range(n)]
        f += [(base + i, base + (i + 1) % n, 1 + (i + 1) % n, 1 + i) for i in range(n)]
        m.add(v, f, c, True)
        m.add([(0, low + tall * 0.3, 0)] + v[1 : n + 1], [(0, 1 + i, 1 + (i + 1) % n) for i in range(n)], ["#142425"] * (n + 1))
    return m


for i in range(3):
    kit[f"tree_{i}"] = tree(i + 1, 6 if i != 1 else 7, 8 + i % 2, (7.4, 8.4, 6.4)[i])
far = Model()
for low, tall, wide in ((0.4, 3.4, 2.3), (2.6, 3.1, 1.65), (4.7, 2.9, 1.0)):
    a = np.arange(5) * 2 * np.pi / 5 + low
    far.add([(0, low + tall, 0)] + [(wide * np.cos(q), low, wide * np.sin(q)) for q in a],
            [(0, 1 + (i + 1) % 5, 1 + i) for i in range(5)], ["#93a5a8"] + ["#b4c2c6", "#2f4847", "#7f9496", "#2c4443", "#c3cfd3"], True)
kit["tree_far"] = far

for i in range(3):
    rng = np.random.default_rng(40 + i)
    m = Model().ball((0, 0, 0), (1.0, 0.85, 0.9), "#6e7079", 6, 9)
    v = np.array(m.verts)
    for _ in range(7):  # chop flat faces off a ball
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        over = v @ d - rng.uniform(0.45, 0.75)
        v -= np.outer(np.clip(over, 0, None), d)
    m.verts = [tuple(q) for q in v]
    m.smooth = [False] * len(m.smooth)
    kit[f"rock_{i}"] = m


def cabin():
    """Hangs from the cable at its origin."""
    m = Model()
    m.box((0, -0.05, 0), (0.5, 0.3, 1.5), STEEL_DARK).tube((0, 0, 0), (0, -1.1, 0), 0.09, STEEL_DARK)
    m.tube((0, -1.1, 0), (0, -2.55, 0), 0.13, STEEL)
    y = -4.1
    m.box((0, y - 1.05, 0), (2.5, 0.95, 3.0), "#d8dfe8", 1.06).box((0, y - 1.5, 0), (2.2, 0.2, 2.7), STEEL_DARK)
    m.box((0, y + 0.1, 0), (2.62, 1.4, 3.14), GLASS, 0.9).box((0, y + 0.95, 0), (2.42, 0.34, 2.9), "#d8dfe8", 0.8)
    for x in (-1, 1):
        for z in (-1.45, 0, 1.45):
            m.box((x * 1.25, y + 0.1, z), (0.12, 1.45, 0.14), "#eef2f7", roll=x * 5)
    m.box((0, y - 0.62, 0), (2.74, 0.16, 3.26), "#d9573f")
    return m.pillow((0, y + 1.1, 0), (2.2, 0.32, 2.6), steps=4)


kit["cabin"] = cabin()
chair = Model().box((0, -0.05, 0), (0.4, 0.3, 1.0), STEEL_DARK).tube((0, 0, 0), (0, -2.4, 0), 0.09, STEEL)
chair.tube((-1.9, -2.4, 0), (1.9, -2.4, 0), 0.08, STEEL)
for x in (-1.9, 1.9):
    chair.tube((x, -2.4, 0), (x, -4.5, -0.1), 0.07, STEEL)
chair.box((0, -4.5, -0.25), (3.9, 0.16, 0.95), "#d9573f").box((0, -3.85, 0.25), (3.9, 1.0, 0.14), "#c84a36", pitch=-10)
chair.tube((-1.9, -5.4, -0.9), (1.9, -5.4, -0.9), 0.06, STEEL)
kit["chair"] = chair

mast = Model()  # one 6 m piece of tower, stacked by the game
for sx in (-1, 1):
    for sz in (-1, 1):
        mast.tube((sx, 0, sz), (sx, 6, sz), 0.11, STEEL, sides=5, caps=False)
for y in (0, 3):
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        mast.tube((a[0], y, a[1]), (b[0], y, b[1]), 0.055, STEEL, sides=4, caps=False)
        mast.tube((a[0], y, a[1]), (b[0], y + 3, b[1]), 0.055, STEEL, sides=4, caps=False)
kit["mast"] = mast
head = Model().box((0, -0.6, 0), (9.0, 0.5, 0.9), STEEL).box((0, -1.4, 0), (2.3, 1.2, 2.3), STEEL_DARK, 0.8)
for x in (-3.4, 3.4):
    head.box((x, -0.15, 0), (0.35, 0.35, 5.2), STEEL_DARK)
    for z in (-2.2, -1.1, 0, 1.1, 2.2):
        head.tube((x - 0.25, -0.12, z), (x + 0.25, -0.12, z), 0.3, "#2f3744", sides=8)
head.pillow((0, -0.36, 0), (8.6, 0.3, 0.9), steps=8)
kit["mast_head"] = head
kit["mast_foot"] = Model().box((0, 0, 0), (3.6, 2.4, 3.6), "#8f959e", 0.85)


def rail(m, a, b, y):
    a, b = np.array(a, float), np.array(b, float)
    n = max(1, int(round(np.hypot(*(b - a)) / 2.2)))
    for i in range(n + 1):
        p = a + (b - a) * i / n
        m.box((p[0], y + 0.65, p[1]), (0.16, 1.3, 0.16), WOOD_DARK)
    for up in (0.65, 1.25):
        m.tube((a[0], y + up, a[1]), (b[0], y + up, b[1]), 0.08, WOOD_LIGHT, sides=4)


def station(left, right, half, big):
    """Lift line runs along z through x = -3.4 and 3.4, cables 8 m up. The deck is 2.2 m high."""
    m = Model()
    mid, wide = (right - left) / 2, right + left
    m.box((mid, 2.0, 0), (wide, 0.4, half * 2), WOOD)
    for i in range(int(half * 2 / 0.8)):
        m.box((mid, 2.215, -half + 0.4 + i * 0.8), (wide, 0.04, 0.7), WOOD_LIGHT if i % 3 else "#a37349")
    m.box((mid, 0.3, 0), (wide - 1.6, 3.2, half * 2 - 1.6), WOOD_DARK)
    for i in range(7):
        m.box((right + 0.35 + i * 0.7, 1.95 - i * 0.31, 0), (0.75, 0.3, 7.0), WOOD_LIGHT)
    for s in (-1, 1):
        rail(m, (right, s * 3.7), (right, s * half), 2.2)
        rail(m, (7.5, s * half), (right, s * half), 2.2)
    rail(m, (-left, -half), (-left, half), 2.2)
    # The hall: open ends for the cars, glass sides, a rounded roof.
    hz = half - 2.5
    for x in (-6.4, 6.4):
        for z in (-hz, 0, hz):
            m.box((x, 6.2, z), (0.7, 8.2, 0.7), STEEL)
        if big or x < 0:
            m.box((x, 7.4, 0), (0.25, 3.6, hz * 2), GLASS)
            for z in np.arange(-hz, hz, 2.6):
                m.box((x, 7.4, z), (0.4, 3.6, 0.16), STEEL)
    for x in (-3.4, 3.4):
        m.box((x, 8.5, 0), (0.6, 0.5, hz * 2 + 4), STEEL_DARK)
    for z in (-hz, hz):
        m.tube((0, 7.5, z), (0, 8.1, z), 3.4, STEEL_DARK, sides=18)
    arc = np.linspace(-1, 1, 11)
    for lift, color, grow in ((0, STEEL_DARK, 0), (0.55, SNOW, 0.35)):
        v, f, c = [], [], []
        for i, q in enumerate(arc):
            for z in (-hz - 2.4 - grow, hz + 2.4 + grow):
                v.append((q * (7.8 + grow), 10.0 + 2.9 * np.sqrt(max(0, 1 - (q * 0.98) ** 2)) + lift, z))
                c.append(color if lift == 0 or 0 < i < 10 else SNOW_SHADE)
        for i in range(10):
            f.append((2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2))
        m.add(v, f, c, True)
        if lift:
            for end in (0, 1):
                low = [(p[0] * 0.98, p[1] - 0.6, p[2]) for p in v[end::2]]
                m.add(v[end::2] + low, [(i, i + 1, 12 + i, 11 + i) for i in range(10)], [SNOW_SHADE] * 22)
        else:
            for z in (-hz - 2.3, hz + 2.3):
                m.add([(q * 7.8, 10.0 + 2.9 * np.sqrt(max(0, 1 - (q * 0.98) ** 2)), z) for q in arc] + [(-7.6, 9.4, z), (7.6, 9.4, z)][::-1],
                      [tuple(range(13))], GLASS)
    if big:  # a small lodge on the deck, with benches
        x = right - 4.6
        m.box((x, 4.0, -half + 4.2), (6.4, 3.6, 5.6), WOOD).box((x, 4.0, -half + 7.05), (1.3, 2.6, 0.12), WOOD_DARK)
        for q in (-2.1, 2.1):
            m.box((x + q, 4.3, -half + 7.03), (1.2, 1.2, 0.12), WARM)
        m.box((x - 3.23, 4.3, -half + 4.2), (0.12, 1.2, 2.4), WARM)
        for s in (-1, 1):
            m.box((x + s * 1.9, 6.75, -half + 4.2), (4.6, 0.25, 7.0), WOOD_DARK, roll=-s * 27)
            m.pillow((x + s * 1.95, 6.86, -half + 4.2), (4.7, 0.55, 7.3), roll=-s * 27, seed=5 + s)
        for z in (1.0, 5.0, 8.6):
            m.box((right - 3.0, 2.75, z), (2.6, 0.14, 0.8), WOOD_LIGHT).box((right - 3.0, 2.45, z), (0.3, 0.5, 0.6), WOOD_DARK)
    return m


kit["station_big"] = station(9, 18, 12, True)
kit["station_small"] = station(8, 11, 8, False)


def house(seed):
    rng = np.random.default_rng(seed)
    wall = ("#8f5c3b", "#a06a45", "#7a4c33")[seed]
    m = Model().box((0, 0.2, 0), (8.2, 1.6, 6.6), "#8d9099").box((0, 2.7, 0), (7.8, 3.6, 6.2), wall)
    for y in np.arange(1.2, 4.4, 0.55):
        m.box((0, y, 0), (7.95, 0.12, 6.35), WOOD_DARK)
    m.add([(-3.9, 4.5, 3.1), (3.9, 4.5, 3.1), (0, 7.2, 3.1)], [(0, 1, 2)], wall)
    m.add([(-3.9, 4.5, -3.1), (3.9, 4.5, -3.1), (0, 7.2, -3.1)], [(2, 1, 0)], wall)
    for s in (-1, 1):
        m.box((s * 2.35, 5.85, 0), (5.9, 0.28, 8.0), WOOD_DARK, roll=-s * 35)
        m.pillow((s * 2.38, 6.0, 0), (5.7, 0.75, 8.3), roll=-s * 35, seed=seed * 7 + s + 2)
    m.box((-1.9, 2.3, 3.16), (1.3, 2.5, 0.14), WOOD_DARK)
    for x, y, z, w, d in ((1.6, 2.9, 3.16, 1.7, 0.14), (0, 5.4, 3.16, 1.1, 0.14), (3.96, 2.9, 0, 0.14, 1.7), (-3.96, 2.9, 0, 0.14, 1.7)):
        m.box((x, y, z), (w, 1.35, d), WARM)
        m.box((x, y, z), (max(0.1, w - 0.02) if w > 0.2 else 0.18, 0.12, max(0.1, d - 0.02) if d > 0.2 else 0.18), WOOD_LIGHT)
        m.box((x, y - 0.8, z), (w + 0.25, 0.16, d + 0.25), SNOW)
    x = rng.choice([-2.0, 2.0])
    m.box((x, 7.0, -1.4), (0.95, 2.6, 0.95), "#7d7f88").pillow((x, 8.25, -1.4), (1.15, 0.3, 1.15), steps=3)
    for i in range(4):
        m.tube((4.5, 0.6 + 0.42 * (i % 2), -1.6 + 0.5 * i), (6.2, 0.6 + 0.42 * (i % 2), -1.6 + 0.5 * i), 0.24, WOOD_LIGHT, sides=6)
    return m


for i in range(3):
    kit[f"house_{i}"] = house(i)

arch = Model()
for x in (-6, 6):
    arch.tube((x, -1, 0), (x, 6.2, 0), 0.42, WOOD, sides=8).tube((x, 3.6, 0), (x * 0.72, 5.9, 0), 0.2, WOOD_DARK, sides=6)
    arch.ball((x, 0, 0), (1.3, 0.55, 1.2), SNOW, 3, 9, True)
arch.tube((-7.2, 6.2, 0), (7.2, 6.2, 0), 0.4, WOOD, sides=8).tube((-6.6, 5.1, 0), (6.6, 5.1, 0), 0.18, WOOD_DARK, sides=6)
arch.box((0, 5.65, 0), (5.2, 1.0, 0.16), "#d9573f").box((0, 5.65, 0), (4.8, 0.7, 0.2), "#f3e3c3")
arch.pillow((0, 6.5, 0), (13.6, 0.5, 0.95), steps=12)
kit["arch"] = arch

gate = Model().tube((0, -0.4, 0), (0, 3.3, 0), 0.07, "#3b414d", sides=5)
gate.box((0.75, 2.45, 0), (1.4, 1.5, 0.06), "#d9573f*")
kit["slalom"] = gate
pole = Model().tube((0, -0.6, 0), (0, 8.6, 0), 0.15, WOOD_LIGHT, 0.1).ball((0, 8.7, 0), 0.24, "#f3e3c3")
pole.ball((0, -0.1, 0), (1.25, 0.6, 1.1), SNOW, 4, 12, True)
kit["flag_pole"] = pole
cloth = Model()
v = [(0.12 + x * 0.32, y, 0) for x in range(9) for y in ((0, 1.75) if x < 8 else (0.35, 1.4))]
cloth.add(v, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(8)], "#d9573f*", True)
kit["flag_cloth"] = cloth


def person(pose):
    m = Model()
    jacket, trousers = "#d9573f*", "#2f3a4f"
    bend = {"stand": 0, "ski": 1, "sit": 2}[pose]
    hip = (0.86, 0.66, 0.0)[bend]
    lean = (0, 26, 4)[bend]
    for x in (-0.13, 0.13):
        knee = (x, hip - 0.4, (0, -0.24, -0.42)[bend]) if bend < 2 else (x, -0.02, -0.44)
        foot = (x, hip - 0.82 if bend == 0 else 0.04, 0) if bend < 2 else (x, -0.45, -0.5)
        m.tube((x, hip, 0), knee, 0.11, trousers, sides=6).tube(knee, foot, 0.1, trousers, sides=6)
        m.box((foot[0], foot[1], foot[2] - 0.05), (0.17, 0.16, 0.34), "#222a38")
    body = Model().box((0, 0.3, 0), (0.44, 0.62, 0.28), jacket, 0.92).ball((0, 0.78, 0), (0.155, 0.18, 0.165), SKIN)
    body.ball((0, 0.85, 0), (0.175, 0.15, 0.185), "#3b6ea5" if bend else "#f3e3c3", 3, 9, True)
    for x in (-1, 1):
        hand = ((x * 0.3, 0.02, -0.06), (x * 0.36, 0.12, -0.36), (x * 0.2, 0.1, -0.3))[bend]
        body.tube((x * 0.24, 0.54, 0), hand, 0.085, jacket, sides=6).ball(hand, 0.09, "#222a38", 3, 6)
        if bend == 1:
            body.tube(hand, (x * 0.45, -0.45, 0.45), 0.02, STEEL_DARK, sides=4)
    m.join(body, (0, hip, 0), pitch=-lean)
    if bend == 1:
        for x in (-0.15, 0.15):
            m.box((x, 0.0, -0.05), (0.11, 0.04, 1.75), "#f2b33d").box((x, 0.06, -1.0), (0.11, 0.04, 0.26), "#f2b33d", pitch=25)
    return Model().join(m, scale=1.4)


for pose in ("stand", "ski", "sit"):
    kit[f"person_{pose}"] = person(pose)

# The player, in parts that the game poses. Each part's origin is the joint it turns around.
kit["r_hips"] = Model().box((0, 0.04, 0), (0.36, 0.22, 0.25), "#26334a")
torso = Model().box((0, 0.32, 0), (0.46, 0.56, 0.30), "#e8703a", 1.06).box((0, 0.06, 0), (0.45, 0.1, 0.31), "#c9552a")
torso.box((0, 0.34, 0.24), (0.36, 0.46, 0.2), "#2f7f8c", 0.85).box((0, 0.57, 0.22), (0.3, 0.1, 0.2), "#256873")
torso.tube((-0.1, 0.63, 0), (0.1, 0.63, 0), 0.13, "#f3d35c", sides=8)
kit["r_torso"] = torso
kit["r_head"] = Model().ball((0, 0.17, 0), (0.165, 0.19, 0.175), SKIN).ball((0, 0.21, 0.01), (0.2, 0.2, 0.21), "#2fa39b", 4, 10, True)
kit["r_head"].box((0, 0.19, -0.15), (0.3, 0.13, 0.1), "#1c2433").box((0, 0.19, -0.205), (0.25, 0.09, 0.02), "#ffb347")
kit["r_upper"] = Model().tube((0, 0.02, 0), (0, -0.3, 0), 0.095, "#e8703a", 0.085, 7)
kit["r_lower"] = Model().tube((0, 0, 0), (0, -0.25, 0), 0.085, "#e8703a", 0.075, 7).ball((0, -0.31, 0), 0.1, "#26334a", 4, 7)
kit["r_thigh"] = Model().tube((0, 0.03, 0), (0, -0.42, 0), 0.125, "#26334a", 0.1, 7)
kit["r_shin"] = Model().tube((0, 0, 0), (0, -0.34, 0), 0.1, "#26334a", 0.09, 7).box((0, -0.42, -0.04), (0.18, 0.2, 0.36), "#d8dfe8")
ski = Model().box((0, 0, -0.05), (0.13, 0.045, 1.8), "#ff5a3c").box((0, 0.024, -0.05), (0.05, 0.01, 1.7), "#ffe08a")
kit["r_ski"] = ski.box((0, 0.07, -1.05), (0.13, 0.04, 0.3), "#ff5a3c", pitch=28)
kit["r_pole"] = Model().tube((0, 0.05, 0), (0, -1.02, 0), 0.018, "#2c3444", sides=4).tube((0, -0.95, 0), (0, -0.97, 0), 0.07, "#2c3444", sides=6)


def wing(colors):
    """Paraglider: harness at the origin, canopy above."""
    m = Model()
    span, foil = np.linspace(-1, 1, 25), [(0, 0.05), (0.06, 0.3), (0.28, 0.42), (0.6, 0.26), (1, 0.0), (0.6, 0.03), (0.28, -0.02), (0.06, -0.04)]
    v, c = [], []
    for i, s in enumerate(span):
        a = s * 1.02
        chord = 2.9 * (1 - 0.42 * abs(s) ** 3)
        puff = 1.0 if i % 2 else 0.9
        mid = np.array([5.9 * np.sin(a), 2.6 + 5.1 * np.cos(a)])
        out = np.array([np.sin(a), np.cos(a)])
        for u, t in foil:
            p = mid + out * t * 1.1 * puff
            v.append((p[0], p[1], (u - 0.34) * chord))
            q = abs(s) + (u - 0.3) * 0.22
            c.append(colors[0] if q < 0.42 else colors[1] if q < 0.62 else colors[2] if q < 0.80 else colors[3])
    k = len(foil)
    f = [(j * k + i, (j + 1) * k + i, (j + 1) * k + (i + 1) % k, j * k + (i + 1) % k) for j in range(24) for i in range(k)]
    m.add(v, f, c, True)
    for side in (-1, 1):
        for s in (0.12, 0.34, 0.56, 0.78, 0.96):
            a = side * s * 1.02
            for u in (-0.55, 0.75):
                top = (5.9 * np.sin(a), 2.6 + 5.1 * np.cos(a), u * (1 - 0.3 * s**3))
                m.tube((side * 0.24, 0.62, 0.02), top, 0.018, "#dfe6ee", sides=3, caps=False, smooth=False)
    return m


kit["wing"] = wing(["#fbf6ec", "#3b6fd1", "#f0b429", "#e0533a"])
kit["wing_b"] = wing(["#f0b429", "#e8703a", "#d9573f", "#f0b429"])
kit["wing_c"] = wing(["#6cc3b5", "#fbf6ec", "#3f8f9e", "#6cc3b5"])

kit["plank"] = Model().box((0, 0, 0), (2.9, 0.14, 0.62), WOOD_LIGHT)
kit["bridge_post"] = Model().tube((0, -2, 0), (0, 2.5, 0), 0.24, WOOD, sides=7).ball((0, 2.5, 0), (0.34, 0.2, 0.34), SNOW, 3, 7, True)
net = Model()
for x in (0, 3, 6):
    net.tube((x, -0.4, 0), (x, 1.6, 0), 0.06, "#3b414d", sides=4)
for y in (0.35, 0.75, 1.15, 1.5):
    net.box((3, y, 0), (6, 0.12, 0.03), "#ec7a4b")
kit["net"] = net
bench = Model().box((0, 0.7, 0), (2.6, 0.12, 0.8), WOOD_LIGHT).box((0, 1.15, 0.4), (2.6, 0.5, 0.1), WOOD_LIGHT, pitch=-12)
for x in (-1, 1):
    bench.box((x, 0.3, 0), (0.16, 0.8, 0.7), WOOD_DARK)
kit["bench"] = bench.pillow((0, 0.75, 0.05), (1.2, 0.2, 0.6), steps=3)
lamp = Model().tube((0, -0.4, 0), (0, 4.2, 0), 0.1, "#3b414d", sides=6).box((0, 4.5, 0), (0.5, 0.6, 0.5), WARM, 1.2)
kit["lamp"] = lamp.box((0, 4.88, 0), (0.8, 0.14, 0.8), "#3b414d").ball((0, 4.93, 0), (0.42, 0.2, 0.42), SNOW, 3, 8, True)
man = Model().ball((0, 0.7, 0), (0.95, 0.85, 0.95), SNOW).ball((0, 1.95, 0), 0.65, SNOW).ball((0, 2.85, 0), 0.46, SNOW)
man.tube((0, 2.85, -0.4), (0, 2.8, -0.95), 0.1, "#ec7a4b", 0.01, 6).tube((0, 3.15, 0), (0, 3.6, 0), 0.34, "#2c3444", sides=10)
man.tube((0, 3.15, 0), (0, 3.2, 0), 0.55, "#2c3444", sides=10).tube((0, 2.35, 0), (0, 2.55, 0), 0.52, "#d9573f", sides=10)
for x in (-1, 1):
    man.ball((x * 0.16, 2.98, -0.4), 0.06, "#1c2433", 3, 5).tube((x * 0.55, 2.0, 0), (x * 1.45, 2.6, -0.1), 0.05, WOOD_DARK, sides=4)
kit["snowman"] = man
rack = Model().box((0, 1.1, 0), (3.6, 0.14, 0.14), WOOD_DARK)
for i in range(7):
    rack.box((-1.5 + i * 0.5, 1.15, 0.15), (0.14, 2.5, 0.06), ("#ff5a3c", "#3b6fd1", "#f0b429", "#6cc3b5")[i % 4], pitch=-8)
for x in (-1.75, 1.75):
    rack.box((x, 0.5, 0), (0.16, 1.4, 0.16), WOOD_DARK)
kit["ski_rack"] = rack
sign = Model().tube((0, -0.4, 0), (0, 3.0, 0), 0.12, WOOD_DARK, sides=6)
for y, a, c in ((2.6, 12, WOOD_LIGHT), (2.05, -28, WOOD)):
    sign.box((0.35, y, -0.12), (1.9, 0.42, 0.1), c, yaw=a)
kit["signpost"] = sign.ball((0, 3.0, 0), (0.24, 0.16, 0.24), SNOW, 3, 7, True)

bpy.ops.wm.read_factory_settings(use_empty=True)
for name, model in kit.items():
    model.to_blender(name, bpy)
bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_yup=True, export_vertex_color="ACTIVE",
                          export_all_vertex_colors=True, export_materials="NONE", export_animations=False)
print(len(kit), "models,", {k: sum(len(f) - 2 for f in m.faces) for k, m in kit.items()})

if len(sys.argv) > 1:  # a contact sheet to look at
    scene = bpy.context.scene
    mat = bpy.data.materials.new("m")
    mat.use_nodes = True
    color = mat.node_tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Color"
    mat.node_tree.links.new(color.outputs[0], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    x = z = row = 0.0
    for name in kit:
        o = bpy.data.objects[name]
        o.data.materials.append(mat)
        big = 0.35 if name.startswith("station") else 0.55 if name.startswith(("house", "wing", "arch", "mast")) else 2.4 if name.startswith(("r_", "person")) else 1
        o.scale = [big] * 3
        bpy.context.view_layer.update()
        c = [o.matrix_world @ __import__("mathutils").Vector(q) for q in o.bound_box]
        w = max(q.x for q in c) - min(q.x for q in c)
        if x + w > 62:
            x, z = 0, z - 11
        o.location = (x - min(q.x for q in c), 0, z - min(q.z for q in c))
        x += w + 1.2
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    scene.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", 64
    cam.location, cam.rotation_euler = (31, -90, z / 2 + 20), (np.radians(80), 0, 0)
    cam.data.clip_end = 400
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.5, (0.7, 0.5, 0.4)
    scene.collection.objects.link(sun)
    scene.world = bpy.data.worlds.new("w")
    scene.world.color = (0.5, 0.6, 0.75)
    scene.camera, scene.render.filepath = cam, sys.argv[1]
    scene.render.engine, scene.cycles.samples, scene.cycles.device = "CYCLES", 12, "CPU"
    scene.render.resolution_x, scene.render.resolution_y = 1600, 1000
    bpy.ops.render.render(write_still=True)
