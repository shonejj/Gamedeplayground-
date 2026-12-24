"""Build everything the game needs to know about the mountain.

    python tools/world/make_world.py            writes game/mountain/world/

Same input, same world, every time. Change the numbers in land.py or the lists below and run it again.
"""
import gzip
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, zoom

import land
from land import CELL, FAR_CELL, FAR_HALF, HALF, N, at, curve, normals
from noise import fbm, smoothstep

OUT = Path(__file__).parents[2] / "game/mountain/world"
TO_SUN = np.array([-0.76, 0.62, -0.04]) / np.linalg.norm([-0.76, 0.62, -0.04])

LIFTS = [
    {"name": "Highdeck Gondola", "kind": "cabin", "stops": ["base", "midway", "highdeck"]},
    {"name": "Pine Chair", "kind": "chair", "stops": ["pine_base", "pine_top"]},
]
# id: (name, x, z)
FLAGS = {
    "highdeck": ("Highdeck", 14, -309),
    "midway": ("Halfway Hut", -52, 122),
    "base": ("Hollow Station", -122, 600),
    "crown": ("Crown Summit", -170, -640),
    "sister": ("Little Sister", 590, -560),
    "raven": ("Raven Ledge", -640, -440),
    "saddle": ("Windy Saddle", -385, -400),
    "pine": ("Pine Shoulder", 612, -14),
    "lake": ("Mirror Lake", -430, 440),
    "owl": ("Owl Wood", -800, 110),
    "bridge": ("Echo Gorge", 0, 0),  # placed at a bridge below
    "village": ("Hollow Village", -60, 782),
}
BRIDGES = (0.36, 0.52, 0.7)  # how far along the gorge
CABINS = [  # x, z, turn in degrees, size
    (-108, 128, 200, 1.0), (-812, 98, 40, 1.0), (-446, 462, 120, 1.0), (-412, 470, 60, 0.85), (380, 640, 20, 1.0),
    (470, 650, -30, 0.9), (640, -52, 250, 0.9), (-215, 660, 30, 1.0), (-222, 575, 80, 0.85), (-300, 640, 10, 0.9),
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
    g = np.arange(-HALF + 8, HALF - 8, 6.6)
    x, z = np.meshgrid(g, g)
    x, z = (v.ravel() + rng.uniform(-2.8, 2.8, v.size) for v in (x, z))
    y, up, clear = at(h, x, z), at(n[..., 1], x, z), at(keep_clear, x, z)
    patch = fbm(x / 190, z / 190, 301, 3) + 0.35 * fbm(x / 45, z / 45, 311, 2)
    line = 540 + 70 * fbm(x / 160, z / 160, 321, 2)
    chance = smoothstep(-0.02, 0.24, patch) * smoothstep(0.76, 0.86, up) * (1 - smoothstep(line - 90, line, y))
    chance = np.maximum(chance * 0.92, 0.012 * (up > 0.8) * (y < line))
    edge = np.maximum(np.abs(x), np.abs(z))
    chance *= 1 - smoothstep(0.55, 1.0, (edge - 860) / 160 + 0.5 * fbm(x / 90, z / 90, 331, 2))
    grow = (rng.random(x.size) < chance) & (clear > 0.5)
    x, y, z = x[grow], y[grow], z[grow]
    size = rng.normal(1.0, 0.17, x.size).clip(0.55, 1.5) * (1 - 0.4 * smoothstep(340, 580, y))
    size *= np.where(rng.random(x.size) < 0.16, 0.6, 1)
    return np.column_stack([x, y - 0.25, z, size, rng.uniform(0, 2 * np.pi, x.size), rng.integers(0, 3, x.size)])


def scatter_rocks(w, keep_clear, rng):
    h, n = w["h"], normals(gaussian_filter(w["h"], 1), CELL)
    x, z = rng.uniform(-HALF + 60, HALF - 60, (2, 60000))
    up, clear = at(n[..., 1], x, z), at(keep_clear, x, z)
    steep = gaussian_filter((n[..., 1] < 0.66).astype(float), 5)
    chance = 0.16 * smoothstep(0.04, 0.4, at(steep, x, z)) * (up > 0.6) + 0.003
    grow = (rng.random(x.size) < chance) & (clear > 0.5)
    x, z = x[grow], z[grow]
    size = rng.gamma(2.2, 0.75, x.size).clip(0.5, 5)
    return np.column_stack([x, at(h, x, z) - size * 0.25, z, size, rng.uniform(0, 6.28, x.size), rng.integers(0, 3, x.size)])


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


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(7)
    w = land.build()
    h, x, z, pads = w["h"], w["x"], w["z"], w["pads"]
    n = normals(h, CELL)
    lifts = [string_lift(w, lift, pads) for lift in LIFTS]

    # Bridges over the gorge, from rim to rim.
    line = curve(land.GORGE)
    bridges = []
    smooth_up = gaussian_filter(n[..., 1], 1)
    for middle in BRIDGES:
        best = None
        for t in np.linspace(middle - 0.06, middle + 0.06, 41):
            i = int(t * len(line))
            way = line[i + 3] - line[i - 3]
            side = np.array([-way[1], way[0]]) / np.hypot(*way)
            ends = []
            for sign in (-1, 1):
                reach = np.arange(24, 80, 1.0)
                p = line[i] + sign * side * reach[:, None]
                ground = at(h, p[:, 0], p[:, 1])
                good = np.nonzero((at(smooth_up, p[:, 0], p[:, 1]) > 0.86) & (ground > ground.max() - 18))[0]
                k = good[0] + 3 if len(good) and good[0] < 50 else 55
                ends.append([p[k][0], ground[k] + 0.3, p[k][1]])
            a, b = np.array(ends)
            span = np.hypot(*(a - b)[[0, 2]])
            score = abs(a[1] - b[1]) / span + span / 600
            if best is None or score < best[0]:
                best = (score, ends)
        bridges.append({"a": best[1][0], "b": best[1][1]})
    end = bridges[1]["a"]

    flags = []
    for key, (name, fx, fz) in FLAGS.items():
        if key == "bridge":
            away = np.array(end) - np.array(bridges[1]["b"])
            fx, fz = np.array([end[0], end[2]]) + away[[0, 2]] / np.hypot(away[0], away[2]) * 7
        flags.append({"id": key, "name": name, "p": [fx, float(at(h, fx, fz)), fz]})

    # Hollow Village: houses around a small square, all facing it.
    vx, vy, vz, _ = pads["village"]
    houses = [(cx, cz, turn, size) for cx, cz, turn, size in CABINS]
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

    deck = pads["highdeck"][1]
    ring_lines = [
        rings([(70, -290), (150, -230), (225, -140), (262, -30), (215, 70)], deck + 4, 0.17),
        rings([(-90, -230), (-150, -60), (-260, 90), (-420, 250), (-560, 420)], deck - 8, 0.2),
        rings([(-120, -560), (60, -520), (210, -470), (300, -380)], pads["crown"][1] + 2, 0.2),
    ]
    updrafts = [
        [px, float(at(h, px, pz)), pz, r, top]
        for px, pz, r, top in (
            (120, -250, 42, deck + 110), (-330, -250, 45, 740), (330, 150, 42, 500), (-500, -250, 46, 780),
            (480, -330, 46, 860), (-120, -440, 44, 1010), (-700, 200, 44, 520),
        )
    ]

    # Where nothing may grow.
    clear = 1 - smoothstep(0.02, 0.2, gaussian_filter(w["piste"], 2.5))
    clear *= 1 - gaussian_filter(w["ice"], 2) * 1.2
    blocks = [(q[0], q[2], q[3] + 6) for q in pads.values()] + [(q["p"][0], q["p"][2], 13) for q in houses]
    blocks += [(q["p"][0], q["p"][2], 10) for q in flags]
    for lift in lifts:
        a, b = (np.array(lift["supports"][i]["p"])[[0, 2]] for i in (0, -1))
        blocks += [(*(a + (b - a) * t), 9) for t in np.linspace(0, 1, 160)]
    for q in bridges:
        blocks += [(q[e][0], q[e][2], 12) for e in "ab"]
    for bx, bz, r in blocks:
        clear = np.where(np.hypot(x - bx, z - bz) < r, 0, clear)
    vx, _, vz, _ = pads["village"]
    clear = np.where(np.hypot((x - vx) / 1.3, z - vz) < 64, 0, clear)
    trees, rocks = plant_trees(w, clear, rng), scatter_rocks(w, clear, rng)

    # Baked light and ground cover.
    sun = sunlight(h, CELL, 1100)
    dips = hollows(h, ((2, 0.9), (6, 0.8), (16, 0.7)))
    tilt = normals(gaussian_filter(h, 0.5), CELL)
    save_rgba("surface.png", *(centres(c, 1024) for c in (tilt[..., 0] * 0.5 + 0.5, tilt[..., 2] * 0.5 + 0.5, sun, dips)))

    fine = 2048
    shade = Image.new("L", (fine, fine), 0)
    draw = ImageDraw.Draw(shade)
    throw = -TO_SUN[[0, 2]] / TO_SUN[1]
    for tx, _, tz, size, _, _ in trees:
        for f, r in ((0.05, 1.9), (0.25, 1.6), (0.5, 1.15), (0.75, 0.7)):
            c = np.array([tx, tz]) + throw * 7.4 * size * f + HALF
            draw.ellipse([*(c - r * size), *(c + r * size)], fill=255)
    shade = gaussian_filter(np.asarray(shade) / 255.0, 0.8)
    rough = fbm(*(v / 14 for v in np.meshgrid(*[np.arange(fine) * 1.0] * 2)), 401, 3)
    rock = 1 - smoothstep(0.60, 0.76, centres(gaussian_filter(n[..., 1], 0.7), fine) + 0.10 * rough)
    save_rgba("cover.png", rock, centres(w["piste"], fine), centres(gaussian_filter(w["ice"], 0.6), fine), shade)

    far = w["far"]
    fn = normals(far, FAR_CELL)
    fg = np.linspace(-FAR_HALF, FAR_HALF, far.shape[0])
    fx, fz = np.meshgrid(fg, fg)
    woods = smoothstep(0, 0.25, fbm(fx / 420, fz / 420, 501, 4) + 0.12) * (1 - smoothstep(480, 760, far))
    woods *= smoothstep(0.7, 0.82, fn[..., 1])
    save_rgba("far.png", *(centres(c, 512) for c in (fn[..., 0] * 0.5 + 0.5, fn[..., 2] * 0.5 + 0.5, sunlight(far, FAR_CELL, 5000), woods)))

    save_floats("height.bin", h)
    save_floats("far_height.bin", np.round(far * 8) / 8)
    save_floats("trees.bin", trees)
    save_floats("rocks.bin", rocks)

    # The map picture.
    lit = np.clip(tilt @ TO_SUN, 0, 1) * (0.35 + 0.65 * sun)
    base = np.stack([0.60 + 0.42 * lit, 0.70 + 0.33 * lit, 0.84 + 0.18 * lit], -1)
    base = base * (0.75 + 0.25 * dips[..., None])
    cliffs = (1 - smoothstep(0.6, 0.76, tilt[..., 1]))[..., None]
    base = base * (1 - cliffs * 0.62) + cliffs * 0.62 * np.array([0.36, 0.38, 0.45])
    ice = gaussian_filter(w["ice"], 1)[..., None]
    base = base * (1 - ice) + ice * np.array([0.56, 0.80, 0.90])
    picture = Image.fromarray((base.clip(0, 1) * 255).astype("uint8")).resize((2048, 2048), Image.LANCZOS)
    draw = ImageDraw.Draw(picture)
    for name, run in w["runs"].items():
        path = [(q[0] + HALF, q[2] + HALF) for q in run]
        draw.line(path, fill=(255, 255, 255), width=int(land.PISTES[name][0] * 1.7), joint="curve")
    for tx, _, tz, size, _, _ in trees:
        c = (tx + HALF, tz + HALF)
        draw.ellipse([c[0] - 3 * size, c[1] - 3.4 * size, c[0] + 3 * size, c[1] + 2.6 * size], fill=(74, 106, 112))
    for lift in lifts:
        draw.line([(q["p"][0] + HALF, q["p"][2] + HALF) for q in lift["supports"]], fill=(60, 66, 84), width=4)
    for q in bridges:
        draw.line([(q[e][0] + HALF, q[e][2] + HALF) for e in "ab"], fill=(134, 92, 60), width=5)
    for q in houses:
        c = (q["p"][0] + HALF, q["p"][2] + HALF)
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
        "lifts": lifts, "bridges": bridges, "flags": flags, "houses": houses, "slalom": slalom, "arches": arches,
        "rings": ring_lines, "updrafts": updrafts, "lake": list(land.LAKE),
    }
    (OUT / "places.json").write_text(json.dumps(tidy(places), separators=(",", ":")) + "\n")
    print(f"{len(trees)} trees, {len(rocks)} rocks, {len(houses)} houses, {len(slalom)} flags")
    for lift in lifts:
        print(lift["name"], [round(q["p"][1] - q["ground"]) for q in lift["supports"]])
    print("bridges", [(round(float(np.hypot(q["a"][0] - q["b"][0], q["a"][2] - q["b"][2]))), round(q["a"][1] - q["b"][1])) for q in bridges])


if __name__ == "__main__":
    main()
