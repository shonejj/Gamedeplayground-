"""Finds good ground for what people have built, and levels it: stations, houses and the arches over the runs.

Everything is worked out from the shape of the land and the runs, so it holds for any world."""
import numpy as np

from land import CELL, HALF, ICE, at

# Half the size of what a house needs at size 1, with its porch, its stack of wood and a doorstep.
YARD = (6.2, 5.4)
# From the middle of a station: to the left, to the foot of its stairs, half its length.
BIG, SMALL = (10.5, 28.0, 14.0), (9.5, 21.0, 10.0)
SQUARE = (26.0, 20.0)  # of the village: its fir, the lamps around it and the tables
ARCH = 14.2  # half the width of the model


def around(h, p, reach):
    """The part of the land around a place, as slices, with its x and z."""
    n = h.shape[0]
    i, j = (int(round((v + HALF) / CELL)) for v in (p[1], p[0]))
    k = int(reach / CELL) + 1
    rows, cols = slice(max(i - k, 0), min(i + k + 1, n)), slice(max(j - k, 0), min(j + k + 1, n))
    z, x = np.mgrid[rows, cols] * CELL - HALF
    return (rows, cols), x, z


def outside(x, z, p, turn, box):
    """Metres to a turned box: from -left to right along its own x, and half its length along its z."""
    left, right, half = box
    dx, dz = x - p[0], z - p[1]
    u, v = dx * np.cos(turn) - dz * np.sin(turn), dx * np.sin(turn) + dz * np.cos(turn)
    return np.hypot(np.maximum(np.maximum(-left - u, u - right), 0), np.maximum(np.abs(v) - half, 0))


def level(h, p, turn, box, high, steep=0.5, keep=None):
    """Make the ground flat under a box. Around it the ground goes back to what it was on an even slope.
    keep: where something else stands already, so its ground stays."""
    part, x, z = around(h, p, 70)
    away = np.maximum(outside(x, z, p, turn, box) - 1.0, 0)
    room = steep * away**2 / (away + 5)
    new = np.round(np.clip(h[part], high - room, high + room) * 64) / 64
    if keep is not None:
        new = np.where(keep[part], h[part], new)
        keep[part] |= away <= 0
    h[part] = new


def level_stations(w, h, lifts, halls):
    """Runs and roads that come close have cut into the ground of some stations."""
    for lift in lifts:
        first, last = (np.array(w["pads"][lift["stops"][k]]) for k in (0, -1))
        turn = np.arctan2(first[0] - last[0], first[2] - last[2])
        for stop in lift["stops"]:
            pad = w["pads"][stop]
            level(h, (pad[0], pad[2]), turn, BIG if stop in halls else SMALL, pad[1], 0.45)


def taken(w, h, lifts, halls):
    """Where nothing may be built: runs, swept ice, the gorge, the village square and the stations."""
    busy = np.maximum(w["piste"], w["gorge"] > 0.5).astype(float)
    x, z = w["x"], w["z"]
    vx, _, vz, _ = w["pads"]["village"]
    busy = np.maximum(busy, np.hypot((x - vx) / SQUARE[0], (z - vz) / SQUARE[1]) < 1)
    for name, (mx, mz, a, b, *_) in ICE.items():
        if name == "trail":
            ring = np.hypot((x - mx) / a, (z - mz) / b)
            busy = np.maximum(busy, np.abs(ring - 1) * min(a, b) < 4)
        else:
            busy = np.maximum(busy, (np.abs(x - mx) < a + 4) & (np.abs(z - mz) < b + 4))
    for lift in lifts:
        first, last = (np.array(w["pads"][lift["stops"][k]]) for k in (0, -1))
        turn = np.arctan2(first[0] - last[0], first[2] - last[2])
        for stop in lift["stops"]:
            p = w["pads"][stop]
            part, x, z = around(h, (p[0], p[2]), 45)
            busy[part] = np.maximum(busy[part], outside(x, z, (p[0], p[2]), turn, BIG if stop in halls else SMALL) < 1)
            # Cars come out at both ends.
            busy[part] = np.maximum(busy[part], outside(x, z, (p[0], p[2]), turn, (7, 7, 45)) < 1)
    return busy


def beside_runs(w, x, z, room=2.5):
    """The closest place to this one that is not on a run."""
    for r in np.arange(0, 40, 1.0):
        for a in np.arange(0, 2 * np.pi, np.pi / 8):
            q = (x + r * np.cos(a), z + r * np.sin(a))
            if max(at(w["piste"], q[0] + dx, q[1] + dz) for dx in (-room, 0, room) for dz in (-room, 0, room)) < 0.05:
                return q
    return x, z


def settle_houses(w, h, houses, blocked):
    """Move every house to the most even ground close by, clear of runs, stations and its neighbours."""
    done, keep = [], blocked > 0.3
    for x, z, turn, size in houses:
        yard = (YARD[0] * size, YARD[0] * size, YARD[1] * size)
        best = None
        for r in (0, 3, 6, 10, 14, 19, 25, 32):
            for a in np.arange(0, 2 * np.pi, 1 if r == 0 else np.pi / 6)[: 1 if r == 0 else 12]:
                q = (x + r * np.cos(a), z + r * np.sin(a))
                part, gx, gz = around(h, q, 14)
                under = outside(gx, gz, q, np.radians(turn), yard) < 1.5
                if blocked[part][under].max() > 0.05:
                    continue
                if any(np.hypot(q[0] - o[0], q[1] - o[1]) < 7.6 * (size + o[3]) for o in done):
                    continue
                uneven = np.ptp(h[part][under])
                cost = uneven + 0.12 * r
                if best is None or cost < best[0]:
                    best = (cost, q, float(np.median(h[part][under])))
        if best is None:
            print(f"  no room for the house at {x:.0f}, {z:.0f}")
            continue
        _, q, high = best
        level(h, q, np.radians(turn), yard, high, 0.55, keep)
        done.append((q[0], q[1], turn, size))
    return done


def inside_run(w, pistes, x, z):
    """How far a place is inside the edge of a run, below 0 beside it."""
    deep = -np.inf
    for name, run in w["runs"].items():
        a, b = run[:-1, [0, 2]], run[1:, [0, 2]]
        way = b - a
        t = np.clip((([x, z] - a) * way).sum(1) / np.maximum((way**2).sum(1), 1e-9), 0, 1)
        deep = max(deep, pistes[name][0] - np.hypot(*(a + way * t[:, None] - [x, z]).T).min())
    return deep


def skied(run):
    """The way people really take down a run: they look 24 m ahead and cut its corners, as in life/ski_line.gd."""
    line = run[:, [0, 2]]
    here, way, goal, last = line[0].copy(), line[1] - line[0], 0.0, len(line) - 1.0
    way, out = way / np.hypot(*way), [line[0]]
    for _ in range(int(last * 4.5)):
        aim = here
        while goal < last and np.hypot(*(aim - here)) < 24:
            goal = min(goal + 0.1, last)
            i = int(goal)
            aim = line[i] + (line[min(i + 1, len(line) - 1)] - line[i]) * (goal - i)
        if goal >= last:
            break
        to = aim - here
        turn = np.clip(np.arctan2(way[0] * to[1] - way[1] * to[0], way @ to), -1 / 3, 1 / 3)
        way = np.array([way[0] * np.cos(turn) - way[1] * np.sin(turn), way[0] * np.sin(turn) + way[1] * np.cos(turn)])
        here = here + way * 4
        out.append(here)
    return np.array(out)


def set_arches(w, h, pistes, wanted):
    """Arches stand across a run with their posts beside it, where the ground is even on both sides."""
    out = []
    for name, spots in wanted.items():
        run, half = w["runs"][name], pistes[name][0] + 2.4
        people = skied(run)
        for t in spots:
            middle, best = int(t * (len(run) - 3)) + 1, None
            for i in range(max(middle - 14, 1), min(middle + 40, len(run) - 2)):
                q, way = run[i], run[i + 1] - run[i - 1]
                side = np.array([-way[2], way[0]]) / np.hypot(way[0], way[2])
                ground = [float(at(h, q[0] + side[0] * o, q[2] + side[1] * o)) for o in (-half, 0.0, half)]
                # Another run beside it, or a drop: no place for a post.
                feet = [inside_run(w, pistes, q[0] + side[0] * o, q[2] + side[1] * o) for o in (-half, half)]
                # People swing up to 8 m to each side of their way.
                near = min(np.hypot(*(people - [q[0] + side[0] * o, q[2] + side[1] * o]).T).min() for o in (-half, half))
                cost = 30 * (near < 10.6) + np.ptp(ground) + 0.06 * abs(i - middle) + 30 * (max(feet) > -1.7)
                if best is None or cost < best[0]:
                    best = (cost, [float(q[0]), min(ground), float(q[2])], way, np.ptp(ground))
            if best[3] > 3.5 or best[0] > 25:
                print(f"  no even place for an arch over {name} at {t}")
                continue
            _, p, way, _ = best
            # The last number is the size of the model, whose posts are ARCH from its middle.
            out.append([*p, float(np.degrees(np.arctan2(way[0], way[2]))), round(half / ARCH, 3)])
    return out
