"""Paint the close-up textures: rock, snow and a soft cloud. They repeat without seams.

    python tools/world/make_surfaces.py
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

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


def ridges(cells, seed, count, gain=0.55):
    """Sharp crests with worn gullies between them."""
    out, weight = 0, 1
    for k in range(count):
        crest = (1 - np.abs(tile_noise(np.array(cells) * 2**k, seed + k)) * 1.6) ** 2
        out = out + gain**k * crest * weight
        weight = np.clip(crest * 1.4, 0, 1)  # fine detail sits on the crests, gullies stay smooth
    return out


def bend(h, dx, dy):
    """Shift every point by a little, wrapping round the edges."""
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    return map_coordinates(h, [y + dy, x + dx], order=1, mode="grid-wrap")


def slopes(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    length = np.sqrt(gx * gx + gy * gy + 1)
    return -gx / length * 0.5 + 0.5, -gy / length * 0.5 + 0.5


def save(name, *channels):
    Image.fromarray((np.clip(np.stack(channels, -1), 0, 1) * 255).astype("uint8")).save(OUT / name, optimize=True)


def main():
    wx, wy = layers((3, 3), 11, 4) * 26, layers((3, 3), 17, 4) * 26
    crag = bend(ridges((5, 3), 1, 5), wx, wy)  # taller than wide: gullies run down the face
    y = np.mgrid[0:SIZE, 0:SIZE][0] / SIZE
    beds = (y * 7 + layers((2, 2), 23, 4) * 0.9 + crag * 0.35) % 1  # layers of stone, each with a ledge on top
    shelf = np.where(beds < 0.16, beds / 0.16, 1 - (beds - 0.16) / 0.84 * 0.75)
    rock = crag * 0.62 + shelf * 0.30 + layers((9, 7), 31, 4, 0.6) * 0.16
    rock = (rock - rock.min()) / (rock.max() - rock.min())
    form = gaussian_filter(rock, 2.5, mode="wrap")
    ledge = np.roll(form, 7, 0) - np.roll(form, -7, 0)  # faces that look up catch snow
    save("rock.png", *slopes(gaussian_filter(rock, 0.7, mode="wrap"), 15), np.clip(0.12 + 0.95 * rock, 0, 1), 0.5 - ledge * 1.6)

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
