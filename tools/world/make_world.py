"""Build everything the game needs to know about the mountain.

    python tools/world/make_world.py            writes game/mountain/world/

Same input, same world, every time. Change the numbers in land.py or the lists below and run it again.
"""
import gzip
import hashlib
import json
import pickle
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

import cliffs
import land
import landmarks
import pack
from land import CELL, FAR_CELL, FAR_HALF, HALF, N, at, curve, normals
from noise import fbm, smoothstep

OUT = Path(__file__).parents[2] / "game/mountain/world"
TO_SUN = np.array([-0.70, 0.44, 0.52]) / np.linalg.norm([-0.70, 0.44, 0.52])  # a low afternoon sun

LIFTS = [
    {"name": "Highdeck Gondola", "kind": "cabin", "stops": ["base", "midway", "highdeck"]},
    {"name": "Pine Chair", "kind": "chair", "stops": ["pine_base", "pine_top"]},
]
# id: (name, building place it belongs to, metres east and south of it)
FLAGS = {
    "highdeck": ("Highdeck", "highdeck", -52, 11),
    "midway": ("Halfway Hut", "midway", 28, 12),
    "base": ("Hollow Station", "base", 48, -15),
    "crown": ("Crown Summit", "crown", 0, 0),
    "sister": ("Little Sister", "sister", 0, 0),
    "raven": ("Raven Ledge", "raven", 0, 0),
    "saddle": ("Windy Saddle", "saddle", 0, 0),
    "pine": ("Pine Shoulder", "pine_top", 22, 16),
    "lake": ("Mirror Lake", "lakeside", 0, 0),
    "owl": ("Owl Wood", "owl", 0, 0),
    "bridge": ("Echo Gorge", "", 0, 0),  # placed at a bridge below
    "village": ("Hollow Village", "village", 0, -18),
    "falls": ("Silent Falls", "falls", 0, 0),
    "gate": ("Sun Gate", "gate", 0, 0),
    "ribs": ("Whale Ribs", "", 0, 0),  # these three beside their landmark
    "door": ("Blue Door", "", 0, 0),
    "star": ("Star Hut", "", 0, 0),
}
BRIDGES = (0.36, 0.52, 0.7)  # how far along the gorge
CABINS = [  # beside which building place, metres east and south of it, turn in degrees, size
    ("midway", -28, 18, 200, 1.0), ("owl", -12, -12, 40, 1.0), ("lakeside", -16, 22, 120, 1.0),
    ("lakeside", 18, 30, 60, 0.85), ("pine_base", -45, 25, 20, 1.0), ("pine_base", 45, 35, -30, 0.9),
    ("pine_top", 50, -22, 250, 0.9), ("base", -45, 45, 30, 1.0), ("base", -52, -40, 80, 0.85), ("base", -130, 25, 10, 0.9),
]


def sunlight(h, cell, reach):
    """1 in the sun, 0 in shade, with soft edges."""
    flat = np.hypot(TO_SUN[0], TO_SUN[2])
    rise = TO_SUN[1] / flat
    rows, cols = np.mgrid[0 : h.shape[0], 0 : h.shape[1]]
    light = np.ones_like(h)
    s = cell * 1.5
    while s < reach:
        there = map_coordinates(
            h, [rows + TO_SUN[2] / flat * s / cell, cols + TO_SUN[0] / flat * s / cell], order=1, mode="nearest"
        )
        light = np.minimum(light, 0.5 + (h + rise * s - there) / (s * 0.09 + cell))
        s *= 1.045 if s > 40 * cell else 1
        s += cell
    return np.clip(light, 0, 1)


def hollows(h, sizes):
    """Darker in dips and at the foot of cliffs."""
    dark = sum(np.clip((gaussian_filter(h, s) - h) / (s * k), 0, 1) for s, k in sizes)
    return np.clip(1 - dark * 0.5, 0.25, 1)


def centres(values, size):
    """Resample a grid with values on its corners to texture pixels, whose values sit in the middle."""
    step = (values.shape[0] - 1) / size
    p = (np.arange(size) + 0.5) * step
    return map_coordinates(values, np.meshgrid(p, p, indexing="ij"), order=1)


def save_rgba(name, *channels):
    rgba = np.stack(channels, -1)
    Image.fromarray((np.clip(rgba, 0, 1) * 255 + 0.5).astype("uint8")).save(OUT / name, optimize=True)


def save_floats(name, values):
    data = np.asarray(values, "<f4").tobytes()
    (OUT / name).write_bytes(gzip.compress(data, 9, mtime=0))


def plant_trees(w, keep_clear, rng):
    """Forests grow in patches, below the tree line, away from runs, cliffs and buildings."""
    h, n = w["h"], normals(gaussian_filter(w["h"], 1), CELL)
    g = np.arange(-HALF + 8, HALF - 8, 5.0)
    x, z = np.meshgrid(g, g)
    x, z = (v.ravel() + rng.uniform(-2.2, 2.2, v.size) for v in (x, z))
    y, up, clear = at(h, x, z), at(n[..., 1], x, z), at(keep_clear, x, z)
    patch = fbm(x / 380, z / 380, 301, 4) + 0.30 * fbm(x / 60, z / 60, 311, 2)
    line = land.TREE_LINE + 110 * fbm(x / 260, z / 260, 321, 2)
    chance = smoothstep(0.02, 0.26, patch) * smoothstep(0.76, 0.86, up) * (1 - smoothstep(line - 170, line, y))
    chance = np.maximum(chance * 0.80, 0.004 * (up > 0.8) * (y < line))
    edge = np.maximum(np.abs(x), np.abs(z))
    chance *= 1 - smoothstep(0.55, 1.0, (edge - 1800) / 220 + 0.5 * fbm(x / 90, z / 90, 331, 2))
    grow = (rng.random(x.size) < chance) & (clear > 0.5)
    x, y, z = x[grow], y[grow], z[grow]
    size = rng.normal(1.0, 0.17, x.size).clip(0.55, 1.5) * (1 - 0.4 * smoothstep(land.TREE_LINE - 400, land.TREE_LINE, y))
    size *= np.where(rng.random(x.size) < 0.16, 0.6, 1)
    return np.column_stack([x, y - 0.25, z, size, rng.uniform(0, 2 * np.pi, x.size), rng.integers(0, 3, x.size)])


def scatter_rocks(w, keep_clear, rng):
    h, n = w["h"], normals(gaussian_filter(w["h"], 1), CELL)
    x, z = rng.uniform(-HALF + 60, HALF - 60, (2, 160000))
    up, clear = at(n[..., 1], x, z), at(keep_clear, x, z)
    steep = gaussian_filter((n[..., 1] < 0.66).astype(float), 5)
    chance = 0.16 * smoothstep(0.04, 0.4, at(steep, x, z)) * (up > 0.6) + 0.003
    grow = (rng.random(x.size) < chance) & (clear > 0.5)
    x, z = x[grow], z[grow]
    size = rng.gamma(2.2, 0.75, x.size).clip(0.5, 5)
    return np.column_stack([x, at(h, x, z) - size * 0.25, z, size, rng.uniform(0, 6.28, x.size), rng.integers(0, 4, x.size)])


def set_cliffs(w, keep_clear, kinds, rng):
    """Put a piece of rock wall wherever the ground is too steep for snow, facing the way the slope faces."""
    h = w["h"]
    n = normals(gaussian_filter(h, 3.2), CELL)
    steep = 1 - smoothstep(0.62, 0.74, gaussian_filter(normals(gaussian_filter(h, 1), CELL)[..., 1], 2))
    z, x = np.nonzero((steep > 0.70) & (keep_clear > 0.5))
    order = rng.permutation(len(x))[:120000]
    px, pz = x[order] * CELL - HALF, z[order] * CELL - HALF
    ok = np.maximum(np.abs(px), np.abs(pz)) < 1950
    px, pz = px[ok], pz[ok]
    up, nx, nz = (at(n[..., k], px, pz) for k in (1, 0, 2))
    flat = np.maximum(np.hypot(nx, nz), 1e-6)
    wx, wz = nx / flat, nz / flat
    # The wall reaches as far up and down the slope as it stays steep.
    reach = np.arange(3, 150, 3.0)[:, None]
    ends = []
    for sign in (-1, 1):
        bad = at(steep, px + sign * wx * reach, pz + sign * wz * reach) <= 0.3
        far = np.where(bad.any(0), reach[np.argmax(bad, 0), 0], 150) * 0.8
        ends.append(at(h, px + sign * wx * far, pz + sign * wz * far))
    tall = np.maximum(ends[0] - ends[1], 6)
    lean = np.clip(np.pi / 2 - np.arccos(np.clip(up, 0, 1)), 0, 0.9) * 0.85
    # High faces carry a few great buttresses with ledges and small walls between them, not one size of stone.
    size = np.clip(tall / 25, 0.40, 4.2) * rng.choice([0.92, 0.65, 0.42, 0.28], len(px), p=[0.35, 0.25, 0.25, 0.15])
    size = np.maximum(size, 0.24) * rng.uniform(0.85, 1.06, len(px))
    here = at(h, px, pz)
    half = 13 * size * np.cos(lean)
    fits = (here + half < ends[0] + 0.6) & (here - half > ends[1] - 5 * size)  # never above the brink
    yaw = np.arctan2(nx, nz) + rng.uniform(-0.2, 0.2, len(px))
    # Nothing of a wall may reach into places that must stay open.
    for across in range(-14, 15, 4):
        for out_by in range(-4, 13, 4):
            fits &= at(keep_clear, px + (np.cos(yaw) * across + np.sin(yaw) * out_by) * size, pz + (np.cos(yaw) * out_by - np.sin(yaw) * across) * size) > 0.5
    taken, out = {}, []
    for a, b, y, s, t, l, f, fit in np.column_stack([px, pz, here, size, yaw, lean, flat, fits])[np.argsort(-size)]:
        if f < 0.35 or not fit:
            continue
        key, room = (int(a // 36), int(b // 36)), 12.5 * s
        near = [q for i in (-1, 0, 1) for j in (-1, 0, 1) for q in taken.get((key[0] + i, key[1] + j), ())]
        if any((q[0] - a) ** 2 + (q[1] - b) ** 2 + ((q[3] - y) * 0.5) ** 2 < max(room, q[2]) ** 2 for q in near):
            continue
        taken.setdefault(key, []).append((a, b, room, y))
        # Middle of the wall on the slope, its back buried.
        wall = cliffs.turned(t, l) @ np.array([0, 12.0, 1.6]) * s
        kind = rng.integers(0, kinds)
        out.append([a - wall[0], y - wall[1], b - wall[2], s, t, l, kind])
    return np.array(out)


def keep_open(walls, pieces, ways):
    """Leave out walls that stick into a bridge or into the path of a cable car."""
    out = []
    for q in walls:
        points = cliffs.place(pieces[int(q[6])], *q[:6]).reshape(-1, 3)
        for a, b, beside, below in ways:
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


def string_lift(w, lift, pads):
    """Pylons stand where a tight cable would touch the hill, plus some to share long spans."""
    stops = [pads[s] for s in lift["stops"]]
    a, b = np.array([stops[0][0], stops[0][2]]), np.array([stops[-1][0], stops[-1][2]])
    length = np.hypot(*(b - a))
    s = np.arange(0, length, 4.0)
    p = a + (b - a) * (s / length)[:, None]
    need = at(w["h"], p[:, 0], p[:, 1]) + 15
    marks = [np.hypot(q[0] - a[0], q[2] - a[1]) for q in stops]
    points = [(marks[0], stops[0][1] + 8.0)]
    for start, end, stop in zip(marks[:-1], marks[1:], stops[1:]):
        inner = (s > start + 26) & (s < end - 26)
        chain = [points[-1]]
        goal = (end, stop[1] + 8.0)
        for q in [*zip(s[inner], need[inner]), goal]:
            while len(chain) > 1 and (chain[-1][1] - chain[-2][1]) * (q[0] - chain[-2][0]) <= (
                q[1] - chain[-2][1]
            ) * (chain[-1][0] - chain[-2][0]):
                chain.pop()
            chain.append(q)
        full = [chain[0]]
        for q in chain[1:]:
            gap = q[0] - full[-1][0]
            if gap < 38 and q is not chain[-1]:
                continue
            if gap < 38:
                full.pop()
            before = full[-1]
            pieces = max(1, int(np.ceil((q[0] - before[0]) / 150)))
            full += [
                (before[0] + (q[0] - before[0]) * i / pieces, before[1] + (q[1] - before[1]) * i / pieces)
                for i in range(1, pieces + 1)
            ]
        points += full[1:]
    supports = []
    for at_s, top in points:
        x, z = a + (b - a) * at_s / length
        near = min(range(len(stops)), key=lambda i: abs(marks[i] - at_s))
        station = lift["stops"][near] if abs(marks[near] - at_s) < 1 else ""
        supports.append({"p": [x, top, z], "ground": float(at(w["h"], x, z)), "station": station})
    return {**lift, "supports": supports}


def span_gorge(w):
    """Bridges over the gorge, from rim to rim: short ones, as level as the rims allow."""
    h, x, z = w["h"], w["x"], w["z"]
    line = curve(land.GORGE)
    bridges = []
    smooth_up = gaussian_filter(normals(h, CELL)[..., 1], 1)
    reach = np.arange(30, 100, 2.0)
    for middle in BRIDGES:
        best = None
        for t in np.linspace(middle - 0.08, middle + 0.08, 41):
            i = int(t * len(line))
            way = line[i + 3] - line[i - 3]
            for turn in np.radians([-30, -15, 0, 15, 30]):
                side = np.array([-way[1], way[0]]) / np.hypot(*way)
                side = np.array([side[0] * np.cos(turn) - side[1] * np.sin(turn), side[0] * np.sin(turn) + side[1] * np.cos(turn)])
                p, q = (line[i] + sign * side * reach[:, None] for sign in (-1, 1))
                a, b = at(h, p[:, 0], p[:, 1]), at(h, q[:, 0], q[:, 1])
                lost = [np.where(at(smooth_up, e[:, 0], e[:, 1]) > 0.86, 0, 9) for e in (p, q)]
                lost = lost[0][:, None] + lost[1][None] + np.maximum(at(h, *line[i]) + 60 - np.minimum(a[:, None], b[None]), 0) * 0.1
                span = reach[:, None] + reach[None]
                cost = np.abs(a[:, None] - b[None]) / span * 5 + span / 90 + lost
                for k in np.argsort(cost, None)[:3]:
                    m, n = np.unravel_index(k, cost.shape)
                    ends = np.array([[p[m, 0], a[m] + 0.3, p[m, 1]], [q[n, 0], b[n] + 0.3, q[n, 1]]])
                    deck = ends[0] + (ends[1] - ends[0]) * np.linspace(0, 1, 90)[:, None]
                    blocked = np.max(at(h, deck[:, 0], deck[:, 2]) - deck[:, 1])  # no hill may stand in the way
                    score = cost[m, n] + max(blocked - 0.4, 0)
                    if best is None or score < best[0]:
                        best = (score, ends.tolist())
        bridges.append({"a": best[1][0], "b": best[1][1]})
        # Dig away whatever still stands in the way.
        a, b = np.array(best[1])
        flat = (b - a)[[0, 2]]
        t = ((x - a[0]) * flat[0] + (z - a[2]) * flat[1]) / (flat @ flat)
        off = np.hypot(x - a[0] - flat[0] * t, z - a[2] - flat[1] * t)
        room = a[1] + (b[1] - a[1]) * t - 0.7 + np.maximum(off - 5, 0) * 1.4
        h[:] = np.where((t > 0.04) & (t < 0.96), np.minimum(h, room), h)
    return bridges, line


def build_land():
    """The land takes a minute to shape, so keep the result until its recipe changes."""
    here = Path(__file__).parent
    recipe = hashlib.sha1(b"".join((here / f"{part}.py").read_bytes() for part in ("land", "peaks", "rivers", "noise"))).hexdigest()[:12]
    kept = Path(__file__).parents[2] / f"build/land-{recipe}.pickle"
    if not kept.exists():
        kept.parent.mkdir(exist_ok=True)
        for old in kept.parent.glob("land-*.pickle"):
            old.unlink()
        kept.write_bytes(pickle.dumps(land.build()))
    return pickle.loads(kept.read_bytes())


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(7)
    w = build_land()
    h, x, z, pads = w["h"], w["x"], w["z"], w["pads"]
    n = normals(h, CELL)
    lifts = [string_lift(w, lift, pads) for lift in LIFTS]

    bridges, line = span_gorge(w)
    n = normals(h, CELL)
    end = bridges[1]["a"]

    flags = []
    for key, (name, pad, fx, fz) in FLAGS.items():
        if pad:
            fx, fz = land.beside(pad, fx, fz)
        if key == "bridge":
            away = np.array(end) - np.array(bridges[1]["b"])
            fx, fz = np.array([end[0], end[2]]) + away[[0, 2]] / np.hypot(away[0], away[2]) * 7
        flags.append({"id": key, "name": name, "p": [fx, float(at(h, fx, fz)), fz]})
    great = landmarks.place(w)
    spots = {q["id"]: q["p"] for q in flags}
    rib = great["ribs"][-2]
    spots["ribs"][:] = [rib[0] + np.cos(rib[3]) * 15, 0.0, rib[2] - np.sin(rib[3]) * 15]
    spots["door"][:] = [great["door"][0] + 16, 0.0, great["door"][2] + 9]
    for key in ("ribs", "door"):
        spots[key][1] = float(at(h, spots[key][0], spots[key][2]))
    spots["star"][:] = [land.NEEDLE[0] + 5.0, landmarks.NEEDLE_TOP, land.NEEDLE[1] + 3.0]

    # Hollow Village: houses around a small square, all facing it.
    vx, vy, vz, _ = pads["village"]
    houses = [(*land.beside(pad, cx, cz), turn, size) for pad, cx, cz, turn, size in CABINS]
    for i in range(15):
        a = i * 2.4 + 0.4
        r = 25 + 14.5 * np.sqrt(i) * 1.15
        hx, hz = vx + r * np.cos(a) * 1.25, vz + r * np.sin(a) * 0.8
        houses.append((hx, hz, np.degrees(np.arctan2(vx - hx, vz - hz)) + rng.uniform(-14, 14), rng.uniform(0.85, 1.25)))
    run_mask = gaussian_filter(w["piste"], 2)
    houses = [q for q in houses if at(run_mask, q[0], q[1]) < 0.2]
    houses = [{"p": [q[0], float(at(h, q[0], q[1])) - 0.2, q[1]], "turn": q[2], "size": q[3]} for q in houses]

    # Things to steer around or fly through.
    slalom = []
    run = w["runs"]["Flag Run"]
    for k, i in enumerate(range(12, len(run) - 14, 8)):
        way = run[i + 1] - run[i - 1]
        side = np.array([-way[2], way[0]]) / np.hypot(way[0], way[2])
        px, pz = run[i, [0, 2]] + side * (5.0 if k % 2 else -5.0)
        slalom.append([px, float(at(h, px, pz)), pz, np.degrees(np.arctan2(way[0], way[2])), k % 2])
    arches = []
    for name, spots in {"Long Ribbon": (0.05, 0.42, 0.95), "Flag Run": (0.05, 0.95), "Moonlight": (0.06, 0.55),
                        "Sister's Way": (0.08,)}.items():
        for t in spots:
            i = int(t * (len(w["runs"][name]) - 3)) + 1
            q, way = w["runs"][name][i], w["runs"][name][i + 1] - w["runs"][name][i - 1]
            arches.append([*q, np.degrees(np.arctan2(way[0], way[2])), land.PISTES[name][0]])

    def rings(points, top, drop):
        path = curve(points, 34.0)
        out = []
        for i, (px, pz) in enumerate(path):
            way = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
            y = max(top - drop * 34.0 * i, float(at(gaussian_filter(h, 2), px, pz)) + 12)
            out.append([px, y, pz, np.degrees(np.arctan2(way[0], way[1]))])
        return out

    # Mist lies on the floor of the gorge.
    mist = []
    for i in range(40, len(line) - 40, 44):
        px, pz = line[i]
        low = float(at(h, px, pz))
        mist.append([px, low + 44, pz, 210, 125 + 36 * np.sin(i)])

    deck = pads["highdeck"][1]
    ring_lines = [
        rings([(140, -580), (300, -460), (450, -280), (524, -60), (430, 140)], deck + 4, 0.17),
        rings([(-180, -460), (-300, -120), (-520, 180), (-840, 500), (-1120, 840)], deck - 8, 0.2),
        rings([(-240, -1120), (120, -1040), (420, -940), (600, -760)], pads["crown"][1] - 40, 0.2),
    ]
    updrafts = [
        [px, float(at(h, px, pz)), pz, r, float(at(h, px, pz)) + rise]
        for px, pz, r, rise in (
            (240, -500, 75, 520), (-660, -500, 80, 620), (660, 300, 75, 480), (-1000, -500, 80, 560),
            (960, -660, 82, 700), (-240, -880, 78, 640), (-1400, 400, 78, 480),
        )
    ]

    # Where nothing may grow.
    clear = 1 - smoothstep(0.02, 0.2, gaussian_filter(w["piste"], 2.5))
    clear *= 1 - gaussian_filter(w["ice"], 2) * 1.2
    blocks = [(q[0], q[2], q[3] + 6) for q in pads.values()] + [(q["p"][0], q["p"][2], 13) for q in houses]
    blocks += [(q["p"][0], q["p"][2], 10) for q in flags]
    for lift in lifts:
        a, b = (np.array(lift["supports"][i]["p"])[[0, 2]] for i in (0, -1))
        blocks += [(*(a + (b - a) * t), 9) for t in np.linspace(0, 1, 320)]
    for q in bridges:
        blocks += [(q[e][0], q[e][2], 14) for e in "ab"]
        a, b = np.array(q["a"]), np.array(q["b"])
        blocks += [(*(a + (b - a) * t)[[0, 2]], 5) for t in np.linspace(0, 1, 50)]
    blocks += landmarks.keep_free()
    for bx, bz, r in blocks:
        clear = np.where(np.hypot(x - bx, z - bz) < r, 0, clear)
    vx, _, vz, _ = pads["village"]
    clear = np.where(np.hypot((x - vx) / 1.3, z - vz) < 64, 0, clear)
    trees, rocks = plant_trees(w, clear, rng), scatter_rocks(w, clear, rng)
    fir = [vx, float(at(h, vx, vz)) - 0.25, vz, 1.32, 0.0, 0]  # the big one on the village square, with lights
    trees = np.concatenate([trees, [fir]])
    room = 1 - smoothstep(0.004, 0.05, gaussian_filter(w["piste"], 3.5))
    for bx, bz, r in blocks:
        room = np.where(np.hypot(x - bx, z - bz) < r + 4, 0, room)
    # The two slow sums run beside everything else.
    pool = ProcessPoolExecutor(4)
    sun = pool.submit(sunlight, h, CELL, 3600)
    far_sun = pool.submit(sunlight, w["far"], FAR_CELL, 11000)
    pieces = cliffs.pieces()
    walls = set_cliffs(w, room, len(pieces), rng)
    ways = [(q["a"], q["b"], 3.5, 2.0) for q in bridges]  # from, to, room to each side, room below
    ways += [(p["p"], q["p"], 6, 10) for lift in lifts for p, q in zip(lift["supports"], lift["supports"][1:])]
    walls = keep_open(walls, [v for v, _ in pieces], ways)
    lids = [v[n[:, 1] > 0.12] for v, n in pieces]
    parts = [pool.submit(cliffs.tops, lids, walls[k::3], h, HALF, CELL) for k in range(3)]
    stand = np.maximum.reduce([part.result() for part in parts])

    # Baked light and ground cover.
    sun = sun.result()
    dips = hollows(h, ((2, 0.9), (6, 0.8), (16, 0.7)))
    tilt = normals(gaussian_filter(h, 0.5), CELL)
    save_rgba("surface.png", *(centres(c, 1280) for c in (tilt[..., 0] * 0.5 + 0.5, tilt[..., 2] * 0.5 + 0.5, sun, dips)))

    # Where you are on a run or a line through deep snow, exact to a few centimetres.
    field = w["field"]
    inside = field["kind"] > 0
    across = np.where(inside, np.clip(field["across"] * 100 + 32768, 0, 65535), 0).astype(int)
    far_along = np.where(inside, field["along"] * 10, 0).astype(int)
    angle = np.where(inside, (field["turn"] / (2 * np.pi) % 1) * 255.99, 0).astype(int)
    rgba = np.stack([across >> 8, across & 255, far_along >> 8, far_along & 255], -1).astype("uint8")
    Image.fromarray(rgba).save(OUT / "path.png", optimize=True)
    fade = np.where(inside, 1 - smoothstep(0.86, 1.0, field["share"]), 0)
    jump = (np.abs(np.gradient(field["along"])).max(0) > 14) & inside  # where two ways meet
    fade = fade * (1 - gaussian_filter(jump.astype(float), 1.6).clip(0, 0.4) * 2.5)
    rgb = np.stack([angle, field["kind"] * 100, fade * 255], -1).astype("uint8")
    Image.fromarray(rgb).save(OUT / "path_way.png", optimize=True)

    fine = 2048
    grain = fine / (2 * HALF)  # pixels for each metre
    shade = Image.new("L", (fine, fine), 0)
    draw = ImageDraw.Draw(shade)
    throw = -TO_SUN[[0, 2]] / TO_SUN[1]
    for tx, _, tz, size, _, _ in trees:
        for f, r in ((0.05, 1.9), (0.25, 1.6), (0.5, 1.15), (0.75, 0.7)):
            c = (np.array([tx, tz]) + throw * 7.4 * size * f + HALF) * grain
            draw.ellipse([*(c - r * size * grain), *(c + r * size * grain)], fill=255)
    shade = gaussian_filter(np.asarray(shade) / 255.0, 0.8)
    rough = fbm(*(v / 14 for v in np.meshgrid(*[np.arange(fine) * 1.0] * 2)), 401, 3)
    rock = 1 - smoothstep(0.60, 0.76, centres(gaussian_filter(n[..., 1], 0.7), fine) + 0.10 * rough)
    rock *= 1 - smoothstep(0.2, 0.7, centres(w["piste"], fine))  # runs are snow all over, also behind a jump
    cover = [rock, centres(w["piste"], fine), centres(gaussian_filter(w["ice"], 0.6), fine)]
    save_rgba("cover.png", *cover, shade)
    pack.cover(OUT, *cover)

    far = w["far"]
    fn = normals(far, FAR_CELL)
    fg = np.linspace(-FAR_HALF, FAR_HALF, far.shape[0])
    fx, fz = np.meshgrid(fg, fg)
    woods = smoothstep(0, 0.25, fbm(fx / 700, fz / 700, 501, 4) + 0.12) * (1 - smoothstep(land.TREE_LINE - 150, land.TREE_LINE + 200, far))
    woods *= smoothstep(0.7, 0.82, fn[..., 1])
    # Trees beyond the border, thinner and bigger the further they are.
    spots = rng.uniform(-4600, 4600, (150000, 2))
    away = np.abs(spots).max(1)
    here = [map_coordinates(c, [(spots[:, 1] + FAR_HALF) / FAR_CELL, (spots[:, 0] + FAR_HALF) / FAR_CELL], order=1) for c in (woods, far)]
    grow = (away > HALF + 6) & (rng.random(len(spots)) < here[0] * np.clip(0.75 - away / 7000, 0.10, 1))
    outer = np.column_stack([spots[grow, 0], here[1][grow] - 0.6, spots[grow, 1], rng.normal(1.35, 0.2, grow.sum()).clip(0.8, 2),
                             rng.uniform(0, 6.28, grow.sum()), rng.integers(0, 3, grow.sum())])
    trees = np.concatenate([trees, outer])
    save_rgba("far.png", *(centres(c, 1280) for c in (fn[..., 0] * 0.5 + 0.5, fn[..., 2] * 0.5 + 0.5, far_sun.result(), woods)))

    pack.ground(OUT, h, stand)
    pack.skyline(OUT, h, HALF, far, FAR_HALF)
    save_floats("far_height.bin", np.round(far[::2, ::2] * 2) / 2)
    pack.trees(OUT, trees)
    save_floats("rocks.bin", rocks)
    save_floats("cliffs.bin", walls)

    # The map picture.
    lit = np.clip(tilt @ TO_SUN, 0, 1) * (0.35 + 0.65 * sun)
    base = np.stack([0.60 + 0.42 * lit, 0.70 + 0.33 * lit, 0.84 + 0.18 * lit], -1)
    base = base * (0.75 + 0.25 * dips[..., None])
    bare = (1 - smoothstep(0.6, 0.76, tilt[..., 1]))[..., None]
    base = base * (1 - bare * 0.62) + bare * 0.62 * np.array([0.36, 0.38, 0.45])
    ice = gaussian_filter(w["ice"], 1)[..., None]
    base = base * (1 - ice) + ice * np.array([0.56, 0.80, 0.90])
    picture = Image.fromarray((base.clip(0, 1) * 255).astype("uint8")).resize((2048, 2048), Image.LANCZOS)
    draw = ImageDraw.Draw(picture)

    def spot(p):
        return (p[0] + HALF) * grain, (p[2] + HALF) * grain

    for name, run in w["runs"].items():
        path = [spot(q) for q in run]
        draw.line(path, fill=(255, 255, 255), width=int(land.PISTES[name][0] * 0.95), joint="curve")
    for tx, _, tz, size, _, _ in trees:
        c = spot((tx, 0, tz))
        draw.ellipse([c[0] - 2 * size, c[1] - 2.4 * size, c[0] + 2 * size, c[1] + 1.8 * size], fill=(74, 106, 112))
    for lift in lifts:
        draw.line([spot(q["p"]) for q in lift["supports"]], fill=(60, 66, 84), width=4)
    for q in bridges:
        draw.line([spot(q[e]) for e in "ab"], fill=(134, 92, 60), width=5)
    for q in houses:
        c = spot(q["p"])
        draw.rectangle([c[0] - 5, c[1] - 4, c[0] + 5, c[1] + 4], fill=(150, 92, 66))
    picture.resize((1024, 1024), Image.LANCZOS).save(OUT / "map.webp", quality=88)

    def tidy(v):
        if isinstance(v, dict):
            return {k: tidy(q) for k, q in v.items()}
        if isinstance(v, (list, tuple, np.ndarray)):
            return [tidy(q) for q in v]
        return round(float(v), 2) if isinstance(v, (float, np.floating)) else int(v) if isinstance(v, np.integer) else v

    places = {
        "to_sun": [round(float(v), 4) for v in TO_SUN],
        "pads": {k: list(v) for k, v in pads.items()},
        "runs": {k: v[::3] for k, v in w["runs"].items()},
        "looks": {k: [v[0], land.LEVELS[k]] for k, v in land.PISTES.items()},  # half width, how hard
        "square_fir": fir[:4], "lifts": lifts, "bridges": bridges, "flags": flags, "houses": houses, "slalom": slalom, "arches": arches,
        "rings": ring_lines, "updrafts": updrafts, "mist": mist, "lake": list(land.LAKE), "landmarks": great,
        "ice": land.ICE,
    }
    (OUT / "places.json").write_text(json.dumps(tidy(places), separators=(",", ":")) + "\n")
    print(f"{len(trees)} trees, {len(rocks)} rocks, {len(walls)} walls, {len(houses)} houses, {len(slalom)} flags")
    for lift in lifts:
        print(lift["name"], [round(q["p"][1] - q["ground"]) for q in lift["supports"]])
    print("bridges", [(round(float(np.hypot(q["a"][0] - q["b"][0], q["a"][2] - q["b"][2]))), round(q["a"][1] - q["b"][1])) for q in bridges])


if __name__ == "__main__":
    main()
