"""Where the pylons of a lift stand, how its cable hangs between them, and what has to make room for its cars.

The cable is worked out here and stored point by point, so the game shows exactly the line that was checked. Each car
needs a corridor: two lanes, as wide as a car that swings in the wind. Nothing may reach into it.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter1d

from land import CELL, at, normals
from noise import smoothstep

LANE = 3.4  # each cable hangs so far from the middle, as in game/mountain/lifts/track.gd
CABLE = 8.0  # above the foot of a station
STEP = 2.0  # metres between two stored points of the cable
SAG = 0.055  # share of a span that the cable hangs through, times 4 in its middle
LOW = {"cabin": 6.0, "chair": 6.2}  # from the cable to the lowest part of a car
WIDE = {"cabin": 1.45, "chair": 1.95}  # half of a car
LONG = 1.8  # half of a car, along the cable
SWING = 0.13  # radians a car may lean to the side
HALLS = ("base", "highdeck")  # stops with a big station
HALF = {True: 12.0, False: 8.0}  # half the length of the platform of a big and of a small station
BEND = 14.0  # metres in which the cable changes from level to its slope outside a station
WHEELS = 5.0  # the same on a tower
TALL = np.array([11.0, 14, 18, 23, 29, 36, 44, 54, 66, 78, 90])  # towers to choose from
SPANS = {"cabin": (48, 330, 170.0), "chair": (40, 170, 95.0)}  # shortest, longest, best
GRID = 8.0
OVER_SNOW, OVER_RUN, OVER_CLIFF = 4.0, 8.0, 7.0  # room between a car and what is below


def foot(tall):
    """Half the width of a tower on the ground, as in kit_lifts.py."""
    return 0.95 + tall * 0.062


def station_end(stop):
    """How far from its middle a station keeps the cable level."""
    return HALF[stop in HALLS] + LONG + 1.5


def footing(h, x, z, turn, half):
    """The lowest and the highest ground under the four legs of a tower."""
    c, s = np.cos(turn), np.sin(turn)
    spots = [at(h, x + (a * c + b * s) * half, z + (b * c - a * s) * half) for a in (-1, 1) for b in (-1, 1)]
    return np.min(spots, 0), np.max(spots, 0)


def string_lift(h, lift, pads, floor, taken):
    """floor: how high the underside of a car has to stay everywhere. taken: true where no pylon may stand."""
    stops = [pads[s] for s in lift["stops"]]
    a, b = np.array([stops[0][0], stops[0][2]], float), np.array([stops[-1][0], stops[-1][2]], float)
    length = np.hypot(*(b - a))
    way = (b - a) / length
    side = np.array([-way[1], way[0]])
    kind = lift["kind"]
    turn = np.arctan2(way[0], way[1])
    s = np.arange(0, length + 1, 2.0)
    out = LANE + WIDE[kind] + np.sin(SWING) * LOW[kind]
    rows = [at(floor, *(a[:, None] + way[:, None] * s + side[:, None] * o)) for o in np.linspace(-out, out, 9)]
    need = maximum_filter1d(np.max(rows, 0), 3) + LOW[kind]
    rows = [at(h, *(a[:, None] + way[:, None] * s + side[:, None] * o)) for o in np.linspace(-out, out, 9)]
    bare = maximum_filter1d(np.max(rows, 0), 3) + LOW[kind] + 0.8
    marks = [float((np.array([q[0], q[2]]) - a) @ way) for q in stops]

    # The places for pylons, and the ground there.
    spots = np.arange(0, length, GRID)
    px, pz = a[:, None] + way[:, None] * spots
    half = foot(30.0)
    low, high = footing(h, px, pz, turn, half)
    blocked = np.max([at(taken, px + dx * half * 1.2, pz + dz * half * 1.2) for dx in (-1, 0, 1) for dz in (-1, 0, 1)], 0) > 0.05

    points, towers = [], []
    wanted = need.copy()
    for k in range(len(stops) - 1):
        start, end = marks[k] + station_end(lift["stops"][k]) + BEND / 2, marks[k + 1] - station_end(lift["stops"][k + 1]) - BEND / 2
        y0, y1 = stops[k][1] + CABLE, stops[k + 1][1] + CABLE
        free = (spots > start + 24) & (spots < end - 24) & ~blocked
        # Close to a station the cars are low, and nobody can walk there.
        near = np.minimum(np.abs(s - start), np.abs(s - end))
        want = bare + (need - bare) * np.clip(near / 60, 0, 1)
        wanted[(s > start) & (s < end)] = want[(s > start) & (s < end)]
        chain = best_chain(s, want, spots[free], low[free], (high - low)[free], (start, y0), (end, y1), SPANS[kind])
        points += [(marks[k], y0, 0.0), (start, y0, BEND)] + [(q[0], q[1], WHEELS) for q in chain] + [(end, y1, BEND)]
        towers += [(q[0], q[2]) for q in chain]
    points.append((marks[-1], stops[-1][1] + CABLE, 0.0))
    level = [(m - station_end(q) - BEND / 2 - 0.1, m + station_end(q) + BEND / 2 + 0.1) for m, q in zip(marks, lift["stops"])]
    count = int(np.ceil(length / STEP))
    line = hang(points, np.linspace(0, length, count + 1), level)

    supports = []
    for q, top, _ in points:
        x, z = a + way * q
        ground = [t[1] for t in towers if t[0] == q]
        here = [name for m, name in zip(marks, lift["stops"]) if abs(m - q) < station_end(name) + BEND]
        y = float(np.interp(q, np.linspace(0, length, count + 1), line))
        supports.append({"p": [x, y, z], "ground": float(ground[0]) if ground else float(at(h, x, z)), "station": "" if ground else here[0]})
    spare = np.where([any(l < q < r for l, r in level) for q in s], 99.0, np.interp(s, np.linspace(0, length, count + 1), line) - wanted)
    k = int(np.argmin(spare))
    print(f"{lift['name']}: {length:.0f} m, pylons {[round(q['p'][1] - q['ground']) for q in supports if not q['station']]}, "
          f"spare room {spare[k]:.1f} m at {(a + way * s[k]).round()}")  # fmt: skip
    return {**lift, "supports": supports, "line": [round(float(v), 2) for v in line]}


def best_chain(s, need, spots, low, uneven, first, last, spans):
    """Choose places and heights of pylons all at once: few, not too tall, and the cable must press onto every one of
    them. Looks at every pair of neighbouring spans."""
    shortest, longest, best = spans
    nodes = [(first[0], np.array([first[1]]), np.zeros(1))]
    for q, ground, slope in zip(spots, low, uneven):
        nodes.append((q, ground + TALL, 26 + 1.1 * TALL + 0.012 * TALL**2 + 6 * np.maximum(slope - 3, 0)))
    nodes.append((last[0], np.array([last[1]]), np.zeros(1)))
    into = [[] for _ in nodes]  # for each node: (node before, best cost so far by both heights, slopes)
    back = {}
    for i, (q, ys, _) in enumerate(nodes[:-1]):
        if i and not into[i]:
            continue
        # Everything that arrives here, side by side.
        if i:
            arrive = np.concatenate([c for _, c, _ in into[i]])  # (ways in, heights here)
            slopes = np.concatenate([g for _, _, g in into[i]])
            origin = [(j, n) for j, c, _ in into[i] for n in range(len(c))]
        for j in range(i + 1, len(nodes)):
            q2, ys2, cost2 = nodes[j]
            span = q2 - q
            is_end = j == len(nodes) - 1
            if span < shortest * (0.6 if is_end or i == 0 else 1.0):
                continue
            if span > longest * 2.2 and not is_end:
                break
            inner = s[(s > q) & (s < q2)]
            t = (inner - q) / span
            under = need[(s > q) & (s < q2)] + SAG * span * t * (1 - t)
            lack = np.max(under[None, None] - (ys[:, None, None] * (1 - t) + ys2[None, :, None] * t), 2) if len(t) else np.zeros((len(ys), len(ys2)))
            slope = (ys2[None] - ys[:, None]) / span
            cost = cost2[None] + 150 * (span / best - 1) ** 2 * (1 if span > best else 0.2) + 400 * np.maximum(lack, 0)
            cost = cost + 90 * np.maximum(np.abs(slope) - 0.75, 0) + 0.8 * max(span - longest, 0)
            if i == 0:
                cost = cost + 60 * np.maximum(np.abs(slope) - 0.35, 0)
                into[j].append((i, cost, slope))
                back[(i, j)] = np.full(cost.shape, -1)
                continue
            if is_end:
                cost = cost + 60 * np.maximum(np.abs(slope) - 0.35, 0)
            bend = slopes[:, :, None] - slope[None] + 2 * SAG  # how far the cable turns down on this pylon
            total = arrive[:, :, None] + 900 * np.maximum(0.05 - bend, 0) + 160 * np.maximum(bend - 0.28, 0)
            pick = np.argmin(total, 0)
            into[j].append((i, np.min(total, 0) + cost, slope))
            back[(i, j)] = (pick, origin)
    # Back from the end.
    j = len(nodes) - 1
    k = min(range(len(into[j])), key=lambda n: into[j][n][1].min())
    i, cost, _ = into[j][k]
    a, b = np.unravel_index(np.argmin(cost), cost.shape)
    chain = []
    while i:
        q, ys, _ = nodes[i]
        chain.append((q, ys[a], ys[a] - TALL[a]))
        pick, origin = back[(i, j)]
        h, way_in = origin[pick[a, b]], None
        i, a, j, b = h[0], h[1], i, a
    return chain[::-1]


def hang(points, s, level):
    """The height of the cable at every s: hanging between its points, and rounded where it is held."""
    q, y, soft = (np.array(v, float) for v in zip(*points))
    fine = np.arange(s[0] - 20, s[-1] + 20.01, 0.25)
    i = np.clip(np.searchsorted(q, fine, "right") - 1, 0, len(q) - 2)
    span = q[i + 1] - q[i]
    t = np.clip((fine - q[i]) / span, 0, 1)
    slack = np.where([any(l <= m <= r for l, r in level) for m in (q[i] + q[i + 1]) / 2], 0, SAG)
    raw = y[i] * (1 - t) + y[i + 1] * t - slack * span * t * (1 - t)
    out = raw.copy()
    for place, r in zip(q, soft):
        if r == 0:
            continue
        # The average over a window that is widest right at the point.
        near = np.nonzero(np.abs(fine - place) < r / 2)[0]
        for k in near:
            wide = int((r / 2 - abs(fine[k] - place)) / 0.25)
            out[k] = raw[max(k - wide, 0) : k + wide + 1].mean()
    return np.interp(s, fine, out)


def sweep(lift):
    """Along the lift every STEP metres: x, z and height of the cable, and the direction to the side."""
    a, b = (np.array(lift["supports"][i]["p"])[[0, 2]] for i in (0, -1))
    y = np.array(lift["line"])
    t = np.linspace(0, 1, len(y))
    way = (b - a) / np.hypot(*(b - a))
    return a[0] + (b[0] - a[0]) * t, y, a[1] + (b[1] - a[1]) * t, np.array([-way[1], way[0]])


def in_the_way(lift, points, spare=0.8):
    """Which of these points a car could touch, for both lanes and with every sway."""
    x, y, z, side = sweep(lift)
    a, b = np.array([x[0], z[0]]), np.array([x[-1], z[-1]])
    length = np.hypot(*(b - a))
    way = (b - a) / length
    p = points[:, [0, 2]] - a
    s, off = p @ way, np.abs(p @ side)
    down = np.interp(s, np.linspace(0, length, len(y)), y) - points[:, 1]
    kind = lift["kind"]
    reach = WIDE[kind] + spare + np.sin(SWING) * np.clip(down, 0, LOW[kind])
    return (s > -8) & (s < length + 8) & (np.abs(off - LANE) < reach) & (down < LOW[kind] + spare) & (down > -1.6)


def keep_open(walls, place, lifts, bridges):
    """Leave out walls that stick into a bridge or into the path of a cable car. place: gives a wall's points."""
    out = []
    for q in walls:
        points = place(q)
        # Points between the corners of the big triangles too.
        points = np.concatenate([points, (points[0::3] + points[1::3] + points[2::3]) / 3])
        if any(in_the_way(lift, points).any() for lift in lifts):
            continue
        for a, b, beside, below in bridges:
            a, b = np.array(a), np.array(b)
            flat = (b - a)[[0, 2]]
            t = (points[:, [0, 2]] - a[[0, 2]]) @ flat / (flat @ flat)
            line = a + (b - a) * t[:, None]
            off = np.hypot(points[:, 0] - line[:, 0], points[:, 2] - line[:, 2])
            if ((t > -0.05) & (t < 1.05) & (off < beside) & (points[:, 1] > line[:, 1] - below)).any():
                break
        else:
            out.append(q)
    return np.array(out)


def fell(lifts, trees, tall=9.4, wide=2.7):
    """Trees (x, foot, z, size, ...) that stay: a car passes over or beside them."""
    stay = np.ones(len(trees), bool)
    for lift in lifts:
        for up in np.linspace(0, 1, 6):
            for turn in np.arange(6) * np.pi / 3 if up < 1 else [0]:
                r = wide * trees[:, 3] * (1 - up)
                p = np.column_stack([trees[:, 0] + np.cos(turn) * r, trees[:, 1] + tall * trees[:, 3] * up, trees[:, 2] + np.sin(turn) * r])
                stay &= ~in_the_way(lift, p, 1.0)
        for q in lift["supports"]:
            if not q["station"]:
                r = foot(q["p"][1] - q["ground"]) * 1.42 + 2.0
                stay &= np.hypot(trees[:, 0] - q["p"][0], trees[:, 2] - q["p"][2]) > r + wide * trees[:, 3] * 0.6
    return trees[stay]


def plan(w, h, lifts, houses, bridges, flags, arches, slalom):
    """String all lifts over the finished land and everything built on it."""
    x, z, pads = w["x"], w["z"], w["pads"]
    up = normals(gaussian_filter(h, 1.5), CELL)[..., 1]
    floor = h + np.where(w["piste"] > 0.05, OVER_RUN, np.where(up < 0.72, OVER_CLIFF, OVER_SNOW))
    taken = np.maximum(gaussian_filter(w["piste"], 1.5), w["ice"]) + w["gorge"] + (up < 0.62)
    things = [(q["p"][0], q["p"][2], 7 * q["size"], q["p"][1] + 9.5 * q["size"], 12) for q in houses]
    things += [(q["p"][0], q["p"][2], 3, q["p"][1] + 9, 9) for q in flags]
    things += [(q[0], q[2], 15 * q[4], q[1] + 10 * q[4], 17 * q[4]) for q in arches]
    for q in bridges:
        a, b = np.array(q["a"]), np.array(q["b"])
        things += [(*(a + (b - a) * t)[[0, 2]], 4, (a + (b - a) * t)[1] + 4, 9) for t in np.linspace(0, 1, 40)]
    things += [(q[0], q[2], 2, q[1] + 3, 5) for q in slalom]
    for tx, tz, r, top, apart in things:
        away = np.hypot(x - tx, z - tz)
        floor = np.where(away < r, np.maximum(floor, top + 2), floor)
        taken = np.where(away < apart, 1, taken)
    for px, _, pz, r in pads.values():
        taken = np.where(np.hypot(x - px, z - pz) < min(r + 4, 40), 1, taken)
    strung = [string_lift(h, lift, pads, floor, np.clip(taken, 0, 1)) for lift in lifts]
    for lift in strung:
        dig(lift, h, x, z)
    for run in w["runs"].values():
        run[:, 1] = at(h, run[:, 0], run[:, 2])
    return strung


def dig(lift, h, x, z):
    """Near a station the cars are low. Snow that still lies too high there is taken away, with gentle sides."""
    lx, ly, lz, side = sweep(lift)
    kind = lift["kind"]
    out = LANE + WIDE[kind] + 1.5
    a = np.array([lx[0], lz[0]])
    length = np.hypot(lx[-1] - lx[0], lz[-1] - lz[0])
    way = np.array([lx[-1] - lx[0], lz[-1] - lz[0]]) / length
    s, off = (x - a[0]) * way[0] + (z - a[1]) * way[1], np.abs((x - a[0]) * side[0] + (z - a[1]) * side[1])
    marks = np.linspace(0, length, len(ly))
    top = np.interp(s, marks, ly) - LOW[kind] - 1.9
    over = np.where((off < out) & (s > -10) & (s < length + 10), h - top, 0)
    # How much too high the snow is under each metre of the line.
    count = int(length) + 21
    each = np.zeros(count)
    np.maximum.at(each, np.clip(s + 10, 0, count - 1).astype(int), np.maximum(over, 0))
    each = gaussian_filter1d(maximum_filter1d(each, 13), 4)
    deep = np.where((s > -30) & (s < length + 30), np.interp(s + 10, np.arange(count), each), 0)
    lower = h - deep * (1 - smoothstep(out, out + 5 + 4 * deep, off))
    print(f"  dug away {np.max(h - lower):.1f} m at most, {np.sum(h - lower > 0.1) * CELL**2:.0f} square metres")
    h[:] = np.round(lower * 64) / 64
