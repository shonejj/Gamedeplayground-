"""Paint the top of a sea of clouds, which the sky uses for its clouds too. It repeats without a seam.

    python tools/world/make_sky.py

Red: how high the cloud reaches. Green: how much sun gets to it. Blue: thin wisps.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates

from make_surfaces import layers, save

SIDE = 512
METRES = 2400.0  # across the picture, as in cloud_sea.gdshader
DEEP = 190.0  # from the lowest to the highest cloud
TO_SUN = np.array([-0.72, 0.45, 0.53])  # as in land.py


def puffy(cells, seed, count):
    """Round tops with sharp creases in between."""
    out, much = 0.0, 1.0
    for i in range(count):
        out = out + much * (1 - np.abs(layers((cells * 2**i,) * 2, seed + i, 1, (SIDE, SIDE))) * 2.2)
        much *= 0.45
    return out


def even(v):
    """The same number of points at every height, 0 to 1."""
    rank = np.empty(v.size)
    rank[np.argsort(v.ravel())] = np.linspace(0, 1, v.size)
    return rank.reshape(v.shape)


def main():
    wide = layers((3, 3), 5, 3, (SIDE, SIDE))
    round_ = -puffy(5, 21, 5)  # creases become tops' edges: the heaps stand up like cauliflowers
    h = even(gaussian_filter(even(round_) * 0.62 + even(wide) * 0.50, 0.8, mode="wrap"))
    h = h**0.8
    y, x = np.mgrid[0:SIDE, 0:SIDE].astype(float)
    cell = METRES / SIDE
    aside = np.hypot(TO_SUN[0], TO_SUN[2])
    way = TO_SUN / aside
    open_ = np.ones_like(h)
    for step in np.geomspace(1.5, 60, 14):  # what stands between here and the sun
        there = map_coordinates(h, [y + way[2] * step, x + way[0] * step], order=1, mode="grid-wrap")
        block = (there - h) * DEEP - step * cell * way[1]
        open_ = np.minimum(open_, 1 - np.clip(block / 40, 0, 0.9))
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * DEEP / (2 * cell)
    gz = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * DEEP / (2 * cell)
    facing = (-gx * TO_SUN[0] - gz * TO_SUN[2] + TO_SUN[1]) / np.sqrt(1 + gx**2 + gz**2)
    lit = np.clip(facing * 0.75 + 0.30, 0, 1) * gaussian_filter(open_, 1.0, mode="wrap")
    lit = lit * 0.8 + 0.2 * h  # light finds its way into cloud, more of it near the top
    wisps = even(layers((3, 9), 77, 6, (SIDE, SIDE), 0.6))
    save("clouds.png", h, gaussian_filter(lit, 0.7, mode="wrap"), wisps)


if __name__ == "__main__":
    main()
