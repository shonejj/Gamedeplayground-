"""Paint the close-up textures: rock, snow and a soft cloud. They repeat without seams.

    python tools/world/make_surfaces.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

OUT = Path(__file__).parents[2] / "game/mountain/world"
SIZE = 512


def tile_noise(cells, seed, size=SIZE):
    """Gradient noise that wraps around."""
    rng = np.random.default_rng(seed)
    cells = np.broadcast_to(cells, 2)
    a = rng.random((cells[1], cells[0])) * 2 * np.pi
    x, y = np.meshgrid(*[(np.arange(size) + 0.5) / size * c for c in cells])
    i, j = x.astype(int), y.astype(int)
    u, v = x - i, y - j
    fu, fv = u * u * u * (u * (u * 6 - 15) + 10), v * v * v * (v * (v * 6 - 15) + 10)

    def corner(di, dj):
        g = a[(j + dj) % cells[1], (i + di) % cells[0]]
        return np.cos(g) * (u - di) + np.sin(g) * (v - dj)

    return ((corner(0, 0) * (1 - fu) + corner(1, 0) * fu) * (1 - fv) + (corner(0, 1) * (1 - fu) + corner(1, 1) * fu) * fv) * 1.5


def layers(cells, seed, count, gain=0.5):
    return sum(gain**k * tile_noise(np.array(cells) * 2**k, seed + k) for k in range(count))


def cracks(cells, seed):
    """Broken rock: distance to the nearest crack, and a randomly leaning face for every slab."""
    rng = np.random.default_rng(seed)
    p = rng.random((cells, cells, 2))
    y, x = (np.mgrid[0:SIZE, 0:SIZE] + 0.5) / SIZE * cells
    x, y = x + 0.35 * tile_noise(cells, seed + 1), y + 0.35 * tile_noise(cells, seed + 2)
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    lean = rng.normal(0, 1, (cells, cells, 3))
    first = np.full((SIZE, SIZE), 9.0)
    second, face = first.copy(), np.zeros_like(first)
    for dj in (-2, -1, 0, 1, 2):
        for di in (-1, 0, 1):
            q, t = p[(j + dj) % cells, (i + di) % cells], lean[(j + dj) % cells, (i + di) % cells]
            dx, dy = x - i - di - q[..., 0], y - j - dj - q[..., 1]
            d = np.hypot(dx * 1.5, dy * 0.72)  # tall, narrow slabs
            closer = d < first
            second = np.where(closer, first, np.minimum(second, d))
            face = np.where(closer, t[..., 0] * dx + t[..., 1] * dy * 0.6 + t[..., 2] * 0.35, face)
            first = np.minimum(first, d)
    return second - first, face


def slopes(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    length = np.sqrt(gx * gx + gy * gy + 1)
    return -gx / length * 0.5 + 0.5, -gy / length * 0.5 + 0.5


def save(name, *channels):
    Image.fromarray((np.clip(np.stack(channels, -1), 0, 1) * 255).astype("uint8")).save(OUT / name, optimize=True)


def main():
    (gap, slab), (gap2, slab2) = cracks(5, 1), cracks(13, 9)
    split = np.clip(gap * 9, 0, 1) * 0.30 + np.clip(gap2 * 7, 0, 1) * 0.16
    beds = np.abs(tile_noise((2, 9), 21))
    grain = layers((8, 6), 31, 5, 0.6)
    rock = split + 0.62 * slab + 0.26 * slab2 + 0.2 * beds + 0.20 * grain
    rock = (rock - rock.min()) / (rock.max() - rock.min())
    ledge = np.roll(rock, 5, 0) - rock  # faces that look up catch snow
    save("rock.png", *slopes(gaussian_filter(rock, 0.8, mode="wrap"), 11), 0.25 + 0.75 * rock, 0.5 + ledge * 1.4)

    drift = layers((3, 5), 51, 4, 0.55) + 0.35 * np.abs(tile_noise((6, 20), 57))
    rng = np.random.default_rng(5)
    glint = gaussian_filter((rng.random((SIZE, SIZE)) > 0.9975).astype(float), 0.6, mode="wrap") * 5
    save("snow.png", *slopes(drift, 5), 0.5 + drift * 0.3, glint)

    y, x = (np.mgrid[0:256, 0:256] - 127.5) / 128
    r = np.hypot(x, y * 1.35)
    puff = np.clip(1 - r, 0, 1) ** 0.9 + 0.75 * layers((3, 3), 71, 5, 0.55)[::2, ::2]
    puff = np.clip(puff * 1.35 - 0.28, 0, 1) * np.clip((1 - r) * 2.2, 0, 1)
    soft = gaussian_filter(puff, 1.5)
    white = 0.86 + 0.14 * np.clip(0.5 + (np.roll(soft, 6, 0) - np.roll(soft, -6, 0)) * -1.6, 0, 1)
    save("cloud.png", white, white, white, soft)
    y, x = (np.mgrid[0:32, 0:32] - 15.5) / 16
    dot = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.3
    save("flake.png", *[np.ones_like(dot)] * 3, dot)


main()
