"""Paint the close-up textures: snow, ski tracks, rock and clouds. They repeat without seams.

    python tools/world/make_surfaces.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, gaussian_filter1d, map_coordinates
from scipy.spatial import cKDTree

OUT = Path(__file__).parents[2] / "game/mountain/world"


def tile_noise(cells, seed, size):
    """Gradient noise that wraps around. cells: across, down. size: pixels down, across."""
    rng = np.random.default_rng(seed)
    rows, cols = size
    a = rng.random((cells[1], cells[0])) * 2 * np.pi
    x, y = np.meshgrid((np.arange(cols) + 0.5) / cols * cells[0], (np.arange(rows) + 0.5) / rows * cells[1])
    i, j = x.astype(int), y.astype(int)
    u, v = (x - i).astype("f4"), (y - j).astype("f4")
    fu, fv = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)

    def corner(di, dj):
        g = a[(j + dj) % cells[1], (i + di) % cells[0]]
        return np.cos(g) * (u - di) + np.sin(g) * (v - dj)

    return ((corner(0, 0) * (1 - fu) + corner(1, 0) * fu) * (1 - fv) + (corner(0, 1) * (1 - fu) + corner(1, 1) * fu) * fv) * 1.5


def layers(cells, seed, count, size, gain=0.5):
    return sum(gain**k * tile_noise(np.array(cells) * 2**k, seed + k, size) for k in range(count))


def ridges(cells, seed, count, size, gain=0.55):
    """Sharp crests with worn gullies between them."""
    out, weight = 0, 1
    for k in range(count):
        crest = (1 - np.abs(tile_noise(np.array(cells) * 2**k, seed + k, size)) * 1.6) ** 2
        out = out + gain**k * crest * weight
        weight = np.clip(crest * 1.4, 0, 1)
    return out


def bend(h, dx, dy):
    y, x = np.mgrid[0 : h.shape[0], 0 : h.shape[1]]
    return map_coordinates(h, [y + dy, x + dx], order=1, mode="grid-wrap")


def slopes(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    length = np.sqrt(gx * gx + gy * gy + 1)
    return -gx / length * 0.5 + 0.5, -gy / length * 0.5 + 0.5


def save(name, *channels):
    Image.fromarray((np.clip(np.stack(channels, -1), 0, 1) * 255 + 0.5).astype("uint8")).save(OUT / name, optimize=True)


def hollow(h, reach):
    """Darker in dents than on bumps, 0..1."""
    return np.clip(0.5 + (h - gaussian_filter(h, reach, mode="wrap")) / (4 * h.std() + 1e-6), 0, 1)


def snow():
    """12 m of open snow: wind ridges with one steep side, soft lumps, fine grain."""
    size = (1024, 1024)
    wx = layers((3, 3), 11, 3, size) * 60
    dune = bend(tile_noise((5, 26), 57, size) + 0.5 * tile_noise((9, 41), 58, size), wx, wx * 0.4)
    ridge = np.where(dune > 0, dune, dune * 0.35)
    patch = np.clip(layers((3, 4), 61, 3, size) * 1.6 + 0.35, 0, 1)
    lumps = layers((7, 6), 51, 4, size, 0.55)
    grain = layers((90, 90), 71, 3, size, 0.7)
    h = ridge * patch * 0.050 + lumps * 0.055 + grain * 0.0035
    cell = 12 / 1024
    return h, cell


def skiers(size, metres, count, swings, spread, seed, groomed):
    """Height of snow after many people skied over it. Down the picture is down the hill."""
    rng = np.random.default_rng(seed)
    rows, cols = size
    wide, long = metres
    px = wide / cols
    x = (np.arange(cols) + 0.5) * px - wide / 2
    s = (np.arange(rows) + 0.5) / rows * long
    if groomed:  # the comb marks of the grooming machine
        h = 0.010 * np.sin(x * 2 * np.pi / 0.235)[None, :] + 0.006 * layers((30, 60), seed + 1, 2, size)
        h += 0.05 * np.exp(-(((x[None, :] + 2.6) % 5.2 - 2.6) / 0.10) ** 2)  # seams between two passes
    else:
        h = 0.01 * layers((20, 60), seed + 1, 3, size)
    h = h.astype("f4")
    soft = np.zeros_like(h)
    rough = layers((60, 120), seed + 5, 3, size, 0.6).astype("f4")
    for i in range(count):
        n = rng.choice(swings)
        a = rng.uniform(0.35, 1.0) * spread / n
        middle = rng.normal(0, wide * (0.17 if groomed else 0.12))
        phase, phase2 = rng.random(2) * 2 * np.pi
        w = 2 * np.pi * n / long
        drift = rng.uniform(0, 1.6)
        path = middle + a * np.sin(w * s + phase) + drift * np.sin(2 * np.pi * s / long + phase2)
        lean = np.gradient(path, long / rows)
        across = 1 / np.sqrt(1 + lean**2)  # width measured square to the track
        curve = np.gradient(lean, long / rows)
        curve = curve / (np.abs(curve).max() + 1e-6)
        skid = rng.uniform(0.0, 1.0) ** 2  # some carve cleanly, some slide
        d = (x[None, :] - path[:, None]) * across[:, None]
        for lane in (-1, 1):
            q = d - lane * (0.20 + 0.05 * rng.random())
            out = -np.sign(curve)[:, None]  # snow is pushed to the outside of the turn
            push = np.abs(curve)[:, None]
            half = 0.055 + (0.05 + 0.42 * skid) * push**1.5
            shape = -0.075 * (0.6 + 0.4 * push) * np.exp(-((q / half) ** 4))
            berm = 0.060 * push * np.exp(-(((q * out - half * 1.45) / (0.07 + 0.10 * skid)) ** 2)) * (1 + 1.4 * rough)
            cover = np.clip(1.6 * np.exp(-((q / (half * 2.2)) ** 2)), 0, 1)
            h += cover * (shape + berm - h)
            soft = np.maximum(soft * (1 - 0.35 * cover), cover * (0.25 + 0.75 * skid * push))
    return gaussian_filter(h, 0.6, mode="wrap"), soft, px


def blocks(size, count, seed, stretch):
    """Broken stone: every piece has its own flat, tilted face. Returns height and distance to the nearest crack."""
    rng = np.random.default_rng(seed)
    rows, cols = size
    p = rng.random((count, 2))
    q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    scale = np.array([1.0, stretch])
    y, x = np.mgrid[0:rows, 0:cols]
    at = np.stack([(x + 0.5) / cols, (y + 0.5) / rows], -1)
    warp = layers((4, 4), seed + 3, 4, size, 0.6)[..., None] * [0.045, 0.03]
    d, i = cKDTree(q * scale).query(((at + warp) * scale).reshape(-1, 2), 2, workers=-1)
    i0 = i[:, 0]
    tilt = rng.normal(0, 1.0, (count, 2))
    level = rng.random(count)
    off = at.reshape(-1, 2) - q[i0]
    h = level[i0 % count] + (off * tilt[i0 % count]).sum(1) * np.sqrt(count) * 0.55
    return h.reshape(size), (d[:, 1] - d[:, 0]).reshape(size) * np.sqrt(count)


def rock():
    """12 m of cliff: beds of stone, broken into blocks, with cracks and a rough skin."""
    size = (1024, 1024)
    big, crack = blocks(size, 46, 3, 1.5)
    mid, crack2 = blocks(size, 420, 5, 1.7)
    y = np.mgrid[0:1024, 0:1024][0] / 1024
    beds = (y * 6 + layers((2, 2), 23, 4, size) * 0.8 + big * 0.25) % 1
    shelf = np.where(beds < 0.12, beds / 0.12, 1 - (beds - 0.12) / 0.88 * 0.7)
    skin = ridges((14, 11), 41, 5, size, 0.62)
    h = big * 0.50 + mid * 0.17 + shelf * 0.20 + skin * 0.085
    h -= 0.30 * np.exp(-((crack / 0.055) ** 2)) + 0.10 * np.exp(-((crack2 / 0.10) ** 2))
    h = gaussian_filter(h, 0.7, mode="wrap")
    stain = layers((5, 3), 81, 5, size, 0.6)
    tone = 0.42 + 0.20 * (big - big.mean()) + 0.13 * (mid - mid.mean()) + 0.20 * (skin - skin.mean()) + 0.16 * stain
    tone *= 0.45 + 0.55 * np.clip(crack / 0.12, 0, 1) ** 0.7
    tone *= 0.72 + 0.28 * np.clip(crack2 / 0.16, 0, 1)
    tone *= 0.62 + 0.62 * hollow(h, 9)
    form = gaussian_filter(h, 5, mode="wrap")
    ledge = np.roll(form, 9, 0) - np.roll(form, -9, 0)  # faces that look up catch snow
    save("rock.png", *slopes(h, 20), tone, 0.5 - ledge * 1.1)


def plates(size, count, seed):
    """Ice breaks into plates. How far every point is from the nearest crack (1 = a plate's width), and
    a number of its own for each plate."""
    rng = np.random.default_rng(seed)
    at = np.stack(np.meshgrid(np.arange(count), np.arange(count)), -1).reshape(-1, 2) + rng.random((count * count, 2))
    at = (at / count) % 1.0
    y, x = (np.mgrid[0:size, 0:size] + 0.5) / size
    # Cracks wander a little instead of running dead straight.
    x = x + layers((count, count), seed + 1, 4, (size, size)) * 0.10 / count
    y = y + layers((count, count), seed + 7, 4, (size, size)) * 0.10 / count
    here = np.stack([x, y], -1) % 1.0
    tree = cKDTree(at, boxsize=1.0)
    _, near = tree.query(here, k=7)
    away = at[near] - here[..., None, :]
    away -= np.round(away)
    first, other = away[..., :1, :], away[..., 1:, :]
    apart = other - first
    edge = ((other**2).sum(-1) - (first**2).sum(-1)) / (2 * np.sqrt((apart**2).sum(-1)))
    return edge.min(-1) * count, rng.random(count * count)[near[..., 0]]


def ice():
    """Red: metres to the nearest long crack. Green: how broken this plate is. Blue: metres to a small crack."""
    metres = 240
    far, own = plates(1024, 7, 31)
    near, _ = plates(1024, 22, 47)
    save("ice.png", far * metres / 7 / 1.6, own, near * metres / 22 / 1.6)


def clouds():
    size = (512, 512)
    y, x = (np.mgrid[0:512, 0:512] - 255.5) / 256
    r = np.hypot(x, y * 1.45)
    puff = np.clip(1 - r, 0, 1) ** 0.8 + 0.85 * layers((4, 4), 71, 7, size, 0.56)
    puff = np.clip(puff * 1.25 - 0.30, 0, 1) * np.clip((1 - r) * 2.0, 0, 1)
    light = 0
    for k in range(1, 26, 3):  # how much cloud the light from above has crossed
        light = light + np.roll(gaussian_filter(puff, 1.5 + k * 0.12), k, 0)
    white = 0.70 + 0.30 * np.exp(-light * 0.24)
    save("cloud.png", white, white, white, gaussian_filter(puff, 0.8))
    y, x = (np.mgrid[0:64, 0:64] - 31.5) / 32
    dot = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.3
    save("flake.png", *[np.ones_like(dot)] * 3, dot)
    # Four different puffs of thrown snow, side by side.
    out = []
    for k in range(4):
        y, x = (np.mgrid[0:128, 0:128] - 63.5) / 64
        n = layers((4, 4), 90 + k * 7, 5, (128, 128), 0.62)
        a = np.clip((1 - np.hypot(x, y)) * 1.5 + n * 1.2 - 0.25, 0, 1) * np.clip((1 - np.hypot(x, y)) * 3, 0, 1)
        lit = 0.80 + 0.20 * np.clip(0.5 + (np.roll(gaussian_filter(a, 3), 6, 0) - np.roll(gaussian_filter(a, 3), -6, 0)) * -1.2, 0, 1)
        out.append(np.stack([lit, lit, lit, a], -1))
    save("puff.png", *np.moveaxis(np.concatenate(out, 1), -1, 0))


def main():
    h, cell = snow()
    rng = np.random.default_rng(5)
    spark = rng.random(h.shape)  # a different number in every grain, for glitter
    save("snow.png", *slopes(h, 0.5 / cell * 1.0), hollow(h, 30), spark)

    for name, size, metres, count, swings, spread, groomed in (
        ("tracks.png", (2048, 1024), (39.0, 80.0), 46, (2, 3, 3, 4, 4, 5, 6, 7), 17, True),
        ("lines.png", (2048, 512), (18.0, 80.0), 5, (5, 6, 7, 8), 13, False),
    ):
        h, soft, px = skiers(size, metres, count, swings, spread, 7, groomed)
        save(name, *slopes(h, 0.5 / px), np.clip(0.5 + (h - gaussian_filter(h, 7, mode="wrap")) * 7, 0, 1), soft)
    rock()
    ice()
    clouds()


if __name__ == "__main__":
    main()
