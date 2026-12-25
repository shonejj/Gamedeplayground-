"""The shape of the mountain. All positions are metres: x east, z south, height up."""
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra

import peaks
import rivers
from noise import bilinear, fbm, ridged, smoothstep
from peaks import VALLEY

HALF = 2048.0  # the playable square runs from -HALF to HALF
CELL = 3.2
STEP = 4.0  # metres between the points of a run or a path
N = 1281
FAR_HALF = 12288.0  # the scenery around it
FAR_CELL = 16.0
FAR_N = 1537

TREE_LINE = 900.0  # no forest above this height

# Flat places to build on: (x, z, radius, height or None to use the ground there). Everything people built is placed
# from the middle of one of these, in real metres, so the mountain can grow without moving a single bench.
PADS = {
    "highdeck": (0, -670, 30, None),
    "base": (-340, 1230, 44, None),
    "midway": (-160, 220, 24, None),
    "pine_top": (1180, -60, 26, None),
    "pine_base": (850, 1230, 32, None),
    "crown": (-340, -1280, 8, None),
    "sister": (1180, -1120, 12, None),
    "raven": (-1280, -880, 12, None),
    "village": (-230, 1415, 80, None),
    "owl": (-1600, 220, 14, None),
    "saddle": (-770, -800, 12, None),
    "lakeside": (-905, 918, 14, None),
    "falls": (-196, -905, 10, None),
    "gate": (-838, -128, 12, None),
}

NEEDLE = (450.0, -660.0)  # a finger of rock in the middle of the gorge


def soft_edge(r):
    """How far around a building place the ground is levelled. Summits stay sharp."""
    return r * 3 if r < 10 else r * 2.2 + 40


def beside(pad, x=0.0, z=0.0):
    """So many metres east and south of the middle of a building place."""
    return PADS[pad][0] + x, PADS[pad][1] + z


# Runs: half width, how steep they like to be, and the places they pass. A planner finds the way between.
PISTES = {
    "Long Ribbon": (20, 0.25, [beside("highdeck", -34, 17), (-460, -310), (-30, 60), (-460, 480), beside("base", 0, -25)]),
    "Great White": (18, 0.33, [beside("crown", -15, 12), (-930, -1340), (-960, -900), (-1090, -440), (-790, 260), (-600, 740), beside("base", -36, 0)]),
    "Flag Run": (21, 0.24, [beside("pine_top", -25, 40), (860, 380), (1000, 700), beside("pine_base", 0, -30)]),
    "Moonlight": (15, 0.30, [beside("raven", 0, 16), (-1340, -380), (-1480, 120), (-1250, 600), (-1080, 730)]),
    "Sister's Way": (16, 0.28, [beside("sister", -20, 20), (880, -740), (960, -480), beside("pine_top", 0, -40)]),
    "Valley Road": (13, 0.05, [beside("pine_base", -25, -5), (480, 1400), (60, 1420), beside("base", 90, 40), beside("base", 30, 10)]),
}
# How hard a run is, as ski areas show it: blue for everybody, red, black.
LEVELS = {"Long Ribbon": 0, "Great White": 2, "Flag Run": 0, "Moonlight": 1, "Sister's Way": 1, "Valley Road": 0}
JUMPS = {"Long Ribbon": (0.16, 0.47, 0.8), "Great White": (0.22, 0.45, 0.68, 0.9), "Flag Run": (0.5,), "Moonlight": (0.3, 0.7), "Sister's Way": (0.4, 0.75)}
GORGE = [(660, -1520), (600, -1280), (410, -960), (450, -660), (600, -380), (500, -80), (360, 180), (480, 460),
         (430, 740), (300, 940), (220, 1110), (170, 1270)]
LAKE = (-1200, 1000, 260, 112.0)  # x, z, radius, water level
# Swept ice. Fields: x, z, half their size, radius of the corners. Trail: middle x and z, half its width and depth.
ICE = {"rink": (-985, 940, 34, 18, 18), "hockey": (-975, 992, 21, 11.5, 6), "trail": (-1199, 976, 250, 200)}


def curve(points, step=STEP):
    p = np.array(points, float)
    t = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(p, axis=0).T) ** 0.5)])
    fine = CubicSpline(t, p)(np.linspace(0, t[-1], 2000))
    d = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(fine, axis=0).T))])
    s = np.linspace(0, d[-1], int(d[-1] / step) + 1)
    return np.stack([np.interp(s, d, fine[:, 0]), np.interp(s, d, fine[:, 1])], 1)


def finer(h, count):
    k = np.linspace(0, h.shape[0] - 1, count)
    return map_coordinates(h, np.meshgrid(k, k, indexing="ij"), order=3)


def slope(h, cell, soft):
    gz, gx = np.gradient(gaussian_filter(h, soft), cell)
    return np.hypot(gx, gz)


def scenery():
    """The mountains around, from the bones in peaks.py: first the great valleys, then the gullies."""
    f = peaks.bones(FAR_HALF, FAR_N // 2 + 1)
    cell = f.cell
    wild = smoothstep(100, 1100, f.h - VALLEY) * smoothstep(0.35, 0.9, slope(f.h, cell, 2))
    hard = np.clip(1 + 1.5 * fbm(f.x / 900, f.z / 900, 171, 3), 0.2, 2.6)  # some rock gives way sooner
    # Only taken away, never added: the crests stay as sharp as they were drawn.
    h = f.h - wild * (520 * (1 - ridged(f.wx / 1700, f.wz / 1700, 141, 5, 0.5)) - 120)
    h = h + (1 - wild) * 40 * fbm(f.x / 700, f.z / 700, 161, 4)
    h = rivers.carve(h, cell, 3.0 * hard * (0.02 + 0.98 * wild), 30, limit=1.9)
    h = finer(h, FAR_N)
    axis = np.linspace(-FAR_HALF, FAR_HALF, FAR_N)
    x, z = np.meshgrid(axis, axis)
    wild = smoothstep(0.5, 1.1, slope(h, FAR_CELL, 2))
    h = h - wild * 90 * (1 - ridged(x / 420, z / 420, 181, 4, 0.55))
    return rivers.carve(h, FAR_CELL, 1.2 * (0.02 + 0.98 * wild), 8, limit=2.2)


def mountain(x, z):
    """The playable mountain: calm snowfields between walls of rock, which water has cut into ribs and gullies."""
    f = peaks.bones(HALF, N // 2 + 1)
    wild = smoothstep(0.55, 1.0, slope(f.h, f.cell, 4)) * (1 - f.calm)
    hard = np.clip(1 + 1.4 * fbm(f.x / 330, f.z / 330, 171, 3), 0.15, 2.6)
    h = f.h - wild * (170 * (1 - ridged(f.wx / 420, f.wz / 420, 141, 4, 0.5)) + 45 * fbm(f.x / 170, f.z / 170, 143, 3) - 30)
    h = h + (1 - wild) * (34 * fbm(f.x / 420, f.z / 420, 151, 3) + 9 * fbm(f.x / 130, f.z / 130, 153, 2))
    h = rivers.carve(h, f.cell, 2.6 * hard * (0.01 + 0.99 * wild), 24, limit=2.9 + 6 * f.sheer)
    h, sheer = finer(h, N), np.clip(finer(f.sheer, N), 0, 1)
    # Layers of hard and soft rock lie a little askew. The hard ones stand out as walls, the soft ones hold snow.
    steep = slope(h, CELL, 3)
    wild = smoothstep(0.7, 1.1, steep)
    broken = 60 * fbm(x / 110, z / 110, 83, 3)
    for band, much, seed in ((135.0, 0.85, 71), (46.0, 0.7, 77)):
        level = (h + 0.10 * x - 0.06 * z + 70 * fbm(x / 420, z / 420, 81, 4) + broken) / band
        frac = level - np.floor(level)
        some = smoothstep(-0.25, 0.15, fbm(x / 260, z / 260, seed, 3) + 0.35 * smoothstep(1.2, 2.2, steep)) * smoothstep(0.45, 0.85, steep)
        h = h + some * band * (smoothstep(0.34, 0.66, frac) - frac) * much
    h = h - wild * 14 * (1 - ridged(x / 95, z / 95, 191, 3, 0.55))
    return rivers.carve(h, CELL, 0.8 * (0.02 + 0.98 * wild), 4, limit=5.5 + 5 * sheer)


def path_distance(points, x, z, reach):
    """Distance to a path, and the (fractional) index of the nearest point on it, for cells within reach."""
    dist = np.full(x.shape, 1e9)
    index = np.zeros(x.shape)
    for i, ((ax, az), (bx, bz)) in enumerate(zip(points[:-1], points[1:])):
        c0, c1 = (np.clip(int((min(v) + HALF - reach) / CELL), 0, N) for v in ((ax, bx), (az, bz)))
        e0, e1 = (np.clip(int((max(v) + HALF + reach) / CELL) + 2, 0, N) for v in ((ax, bx), (az, bz)))
        box = np.s_[c1:e1, c0:e0]
        ux, uz = bx - ax, bz - az
        t = np.clip(((x[box] - ax) * ux + (z[box] - az) * uz) / (ux * ux + uz * uz), 0, 1)
        d = np.hypot(x[box] - ax - t * ux, z[box] - az - t * uz)
        closer = d < dist[box]
        dist[box] = np.where(closer, d, dist[box])
        index[box] = np.where(closer, i + t, index[box])
    return dist, index


def soft_bed(points, heights, d, x, z):
    """The height of a run beside its line. Inside a bend two parts of the line are equally near: they are mixed,
    so the ground has no step there. On the line itself a run keeps its own height."""
    total, weight = np.zeros_like(x), np.zeros_like(x)
    use = d < 1e8
    px, pz, dd = x[use], z[use], d[use] ** 2
    t, w = np.zeros_like(px), np.zeros_like(px)
    soft = 2 * (2.0 + np.sqrt(dd) * 0.55) ** 2
    for (a, b), h in zip(points, heights):
        share = np.exp(-np.minimum(((px - a) ** 2 + (pz - b) ** 2 - dd) / soft, 60.0))
        t += share * h
        w += share
    total[use], weight[use] = t, w
    return total / np.maximum(weight, 1e-20)


def ribbon(field, line, x, z, reach, kind):
    """Write (across, along, direction, kind) of a path into the field, where it is nearer than what is there."""
    d, near = path_distance(line, x, z, reach)
    here = (d < reach) & (d / reach < field["share"]) & (near > 0.01) & (near < len(line) - 1.01)
    k = np.clip(near[here].astype(int), 0, len(line) - 2)
    way = np.gradient(gaussian_filter1d(line, 2, axis=0, mode="nearest"), axis=0)
    way /= np.hypot(way[:, 0], way[:, 1])[:, None]
    ux, uz = way[k, 0], way[k, 1]
    side = np.sign((x[here] - line[k, 0]) * -uz + (z[here] - line[k, 1]) * ux)
    field["share"][here] = (d / reach)[here]
    field["across"][here] = d[here] * side
    field["along"][here] = near[here] * STEP
    field["turn"][here] = np.arctan2(np.interp(near[here], np.arange(len(way)), way[:, 0]),
                                     np.interp(near[here], np.arange(len(way)), way[:, 1]))
    field["kind"][here] = kind


def free_lines(h, avoid, rng, count=70):
    """Ways people ski down through deep snow: from high places, along the fall line, with some swing."""
    n = normals(gaussian_filter(h, 5), CELL)
    out = []
    while len(out) < count:
        p = rng.uniform(-1700, 1700, 2)
        if at(h, *p) < 450 or at(avoid, *p) > 0.1:
            continue
        way, line = np.zeros(2), [p]
        for _ in range(420):
            g = np.array([at(n[..., 0], *p), at(n[..., 2], *p)])
            if np.hypot(*g) < 0.09 or at(avoid, *p) > 0.3 or np.abs(p).max() > 1900:
                break
            way = way * 0.86 + g / np.hypot(*g) * 0.14
            p = p + way / max(np.hypot(*way), 1e-3) * STEP
            line.append(p)
        if len(line) > 45:
            out.append(gaussian_filter1d(np.array(line), 5, axis=0, mode="nearest"))
    return out


def along(values, index):
    return np.interp(index, np.arange(len(values)), values)


def plan_route(h, stops, grade, avoid):
    """Find a winding way down that keeps close to the wanted steepness, like a real piste."""
    skip = 8
    g = gaussian_filter(h, 5)[::skip, ::skip]
    block = avoid[::skip, ::skip]
    n = g.shape[0]
    ids = np.arange(n * n).reshape(n, n)
    rows, cols, costs = [], [], []
    for dx, dz in ((1, 0), (0, 1), (1, 1), (1, -1), (2, 1), (1, 2), (2, -1), (1, -2), (3, 1), (1, 3), (3, -1), (1, -3)):
        for sx, sz in ((dx, dz), (-dx, -dz)):
            z0, z1, x0, x1 = max(0, -sz), n - max(0, sz), max(0, -sx), n - max(0, sx)
            here, there = np.s_[z0:z1, x0:x1], np.s_[z0 + sz : z1 + sz, x0 + sx : x1 + sx]
            run = np.hypot(sx, sz) * skip * CELL
            fall = (g[here] - g[there]) / run
            off = np.where(fall < grade, (grade - fall) * 2.6, (fall - grade) * 9)
            cost = run * (1 + off * off * 6 + np.where(fall < 0, 6 * -fall * 4, 0) + 14 * block[there])
            rows.append(ids[here].ravel())
            cols.append(ids[there].ravel())
            costs.append(cost.ravel())
    graph = coo_matrix((np.concatenate(costs), (np.concatenate(rows), np.concatenate(cols))), (n * n, n * n)).tocsr()

    def node(p):
        i, j = (int(round((v + HALF) / (CELL * skip))) for v in p)
        return j * n + i

    way = []
    for start, end in zip(stops[:-1], stops[1:]):
        before = dijkstra(graph, indices=node(start), return_predecessors=True)[1]
        k, leg = node(end), []
        while k != node(start):
            leg.append(((k % n) * skip * CELL - HALF, (k // n) * skip * CELL - HALF))
            k = before[k]
        way += [start] + leg[::-1][:-1]
    way = np.array(way + [stops[-1]], float)
    line = curve(way)
    ramp = np.linspace(0, 1, len(line))[:, None]
    ends = line[0] + (line[-1] - line[0]) * ramp
    line = gaussian_filter1d(line - ends, 13, axis=0, mode="constant") + ends
    return curve(line[::3])


def at(h, x, z):
    return bilinear(h, (np.asarray(x, float) + HALF) / CELL, (np.asarray(z, float) + HALF) / CELL)


def build():
    far = scenery()
    axis = np.linspace(-HALF, HALF, N)
    x, z = np.meshgrid(axis, axis)
    to_far = [(z + FAR_HALF) / FAR_CELL, (x + FAR_HALF) / FAR_CELL]
    border = map_coordinates(far, to_far, order=3)
    h = mountain(x, z)

    # The gorge.
    line = curve(GORGE)
    d, near = path_distance(line, x + 14 * fbm(x / 120, z / 120, 91, 3), z, 330)
    t = near / len(line)
    rim = gaussian_filter(h, 14)
    lip = at(rim, line[:, 0], line[:, 1])
    deep = np.interp(np.linspace(0, 1, len(line)), [0, 0.12, 0.45, 0.75, 0.93, 1], [10, 130, 200, 150, 40, 0])
    bed = gaussian_filter1d(np.minimum.accumulate(lip - deep), 6)
    floor = along(bed, near)
    wide = 22 + 11 * np.sin(near * 0.026) + 8 * np.sin(near * 0.063 + 1) + 24 * smoothstep(0.75, 1, t)
    wide = wide + 34 * np.exp(-((x - NEEDLE[0]) ** 2 + (z - NEEDLE[1]) ** 2) / 120**2)  # room for what stands in it
    wall = smoothstep(wide, wide + 52 + 22 * fbm(x / 80, z / 80, 95, 2), d + 9 * fbm(x / 44, z / 44, 93, 3))
    wall = np.maximum(wall, smoothstep(0.93, 1.0, t))
    h = np.where(d < 1e8, h * wall + np.minimum(floor, h) * (1 - wall), h)
    gorge = (d < wide + 58) & (t < 0.95)

    # Snow fills hollows and rounds gentle ground, rock faces stay sharp.
    for _ in range(2):
        soft = gaussian_filter(h, 3.0)
        flat = smoothstep(0.64, 0.80, normals(gaussian_filter(h, 1.5), CELL)[..., 1])
        h = h + (soft - h) * flat

    # The frozen lake.
    lx, lz, radius, water = LAKE
    shore = np.hypot((x - lx) * 0.8, z - lz) + 55 * fbm(x / 200, z / 200, 101, 3)
    bowl = smoothstep(radius, radius + 300, shore)
    h = water * (1 - bowl) + h * bowl
    ice = (shore < radius).astype(float)

    # Flat pads for buildings.
    pads = {}
    for name, (px, pz, r, fixed) in PADS.items():
        top = fixed if fixed is not None else float(at(gaussian_filter(h, 3), px, pz))
        if name in ("crown", "sister", "raven"):
            top += 4
        blend = smoothstep(r, soft_edge(r), np.hypot(x - px, z - pz))
        h = top * (1 - blend) + h * blend
        pads[name] = (px, top, pz, r)

    # The broken teeth of rock around the summits.
    teeth = peaks.teeth(x, z, h)
    h = np.maximum(h, teeth)

    # Wind has shaped the open snow into low waves and drifts.
    steep = normals(gaussian_filter(h, 2), CELL)[..., 1]
    drifts = 0.9 * fbm(x / 34, z / 52, 111, 3) + 0.38 * ridged(x / 17, z / 30, 121, 2) + 0.16 * fbm(x / 7, z / 9, 131, 2)
    level = np.min([smoothstep(r, soft_edge(r), np.hypot(x - px, z - pz)) for px, _, pz, r in pads.values()], 0)
    h = h + drifts * smoothstep(0.55, 0.8, steep) * (1 - ice) * level

    # Runs: smooth ribbons cut into the slope.
    field = {k: np.zeros_like(h) for k in ("across", "along", "turn", "kind")} | {"share": np.ones_like(h)}
    piste = np.zeros_like(h)
    runs = {}
    avoid = np.maximum(gaussian_filter(gorge.astype(float), 6) * 2, ice)
    for name, (width, grade, stops) in PISTES.items():
        line = plan_route(h, stops, grade, avoid)
        ground = at(gaussian_filter(h, 5), line[:, 0], line[:, 1])
        ground[0], ground[-1] = at(h, *line[0]), at(h, *line[-1])
        ramp = np.linspace(0, 1, len(line))
        ends = ground[0] + (ground[-1] - ground[0]) * ramp
        # Long and even in the middle, and exactly on the ground at both ends.
        far_in = smoothstep(4, 34, np.minimum(np.arange(len(line)), np.arange(len(line))[::-1]))
        smooth, rough = (gaussian_filter1d(ground - ends, much, mode="constant") + ends for much in (20, 5))
        profile = rough + (smooth - rough) * far_in
        if grade > 0.1:
            profile = gaussian_filter1d(np.minimum.accumulate(profile), 6, mode="nearest")
        profile = profile + 0.5 * np.sin(np.arange(len(line)) * STEP / 19.0) * np.sin(np.pi * ramp)
        d, near = path_distance(line, x, z, width + 80)
        bed = soft_bed(line, profile, d, x, z)
        # Shoulders spread further where the run cuts deep into the hill.
        edge = smoothstep(width, width + 12 + np.clip(np.abs(h - bed) * 1.6, 0, 60), d)
        carved = np.where(d < 1e8, bed * (1 - edge) + h * edge, h)
        blend = smoothstep(width - 1, width + 8, d) * (1 - smoothstep(width + 40, width + 78, d))
        h = carved + (gaussian_filter(carved, 3.5) - carved) * blend
        piste = np.maximum(piste, 1 - smoothstep(width - 1.5, width + 2.5, d))
        avoid = np.maximum(avoid, 1 - smoothstep(width + 10, width + 40, d))
        for px, top, pz, r in pads.values():  # whatever is built stays on level ground
            away = np.hypot(x - px, z - pz)
            h = h + (top - h) * (1 - smoothstep(r, r * 1.35 + 12, away))
        # Jumps: a short ramp in the middle of the run.
        for spot in JUMPS.get(name, ()):
            s = (near - spot * len(line)) * STEP
            ramp_up = np.where(s <= 0, np.clip(1 + s / 15, 0, 1) ** 1.6, np.clip(1 - s / 3, 0, 1))
            h = h + 2.7 * ramp_up * (1 - smoothstep(width * 0.45, width * 0.6, d))
        ribbon(field, line, x, z, width * 1.45, 1)
        runs[name] = np.column_stack([line[:, 0], profile, line[:, 1]])

    cliffs = gaussian_filter((normals(gaussian_filter(h, 1), CELL)[..., 1] < 0.62).astype(float), 3)
    for line in free_lines(h, np.maximum.reduce([avoid, cliffs * 2, ice]), np.random.default_rng(17)):
        ribbon(field, line, x, z, 9.0, 2)

    # Meet the scenery exactly at the border.
    rim = np.maximum(np.abs(x), np.abs(z))
    h = h + (border - h) * smoothstep(1700, 2030, rim)
    # A sharp brink cut slantwise by the grid turns into a row of teeth, so it is rounded a little.
    round_ = gaussian_filter(h, 1.2)
    h = h + (round_ - h) * smoothstep(0.3, 1.5, np.abs(round_ - h)) * (1 - piste)
    h = np.round(h * 32) / 32
    for name, run in runs.items():
        run[:, 1] = at(h, run[:, 0], run[:, 2])
    return {"h": h, "far": far, "x": x, "z": z, "piste": piste, "ice": ice, "gorge": gorge, "pads": pads, "runs": runs, "field": field}


def normals(h, cell):
    gz, gx = np.gradient(h, cell)
    n = np.stack([-gx, np.ones_like(h), -gz], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


if __name__ == "__main__":  # quick look: python land.py out.png
    import sys

    from PIL import Image

    w = build()
    for key, cell in (("h", CELL), ("far", FAR_CELL)):
        n = normals(w[key], cell)
        light = np.clip(n @ np.array([-0.5, 0.62, -0.6]), 0, 1)
        steep = n[..., 1] < 0.72
        rgb = np.stack([light * 0.9 + 0.1, light * 0.85 + 0.15, light * 0.7 + 0.3], -1)
        rgb[steep] *= 0.5
        if key == "h":
            rgb[w["piste"] > 0.5] *= [1, 0.8, 0.8]
            rgb[w["ice"] > 0.5] *= [0.6, 0.9, 1]
        Image.fromarray((rgb * 255).clip(0, 255).astype("uint8")).save(sys.argv[1].replace(".png", f"_{key}.png"))
    h = w["h"]
    print("height", h.min(), h.max(), "steep share", round(float((normals(h, CELL)[..., 1] < 0.72).mean()), 3))
    for name, run in w["runs"].items():
        s = np.hypot(*np.diff(run[:, [0, 2]], axis=0).T)
        g = np.degrees(np.arctan(-np.diff(run[:, 1]) / s))
        print(f"{name:14s} {s.sum():5.0f} m long, drop {run[0,1]-run[-1,1]:4.0f} m, slope {g.mean():4.1f} avg {g.min():5.1f}..{g.max():4.1f}")
    print({k: round(v[1]) for k, v in w["pads"].items()})
