"""Paint the surfaces buildings, lifts and gear are made of: 16 squares in one sheet, each repeating without seams.

    python tools/world/make_materials.py

materials.png: colour, and how rough in alpha. materials_n.png: slope (red, green) and how open to the light (blue).
"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from make_surfaces import OUT, hollow, layers, slopes
from scans import scan

N = 512
S = (N, N)
Y, X = (np.mgrid[0:N, 0:N] + 0.5) / N
# Which square is which, and how many metres it covers. parts.py reads this too.
LAYERS = {
    "planks": 2.4, "beam": 1.0, "logs": 2.4, "steel": 2.0, "iron": 2.0, "concrete": 3.0, "stone": 2.6, "snow": 3.0,
    "glass": 2.0, "roof": 2.4, "paint": 2.0, "window": 1.0, "cloth": 2.0, "rope": 0.5, "shingle": 4.5, "grate": 1.0,
}


def color(hex_code):
    return np.array([int(hex_code[i : i + 2], 16) / 255 for i in (1, 3, 5)])


def blend(a, b, t):
    return np.asarray(a) * (1 - np.clip(t, 0, 1)[..., None]) + np.asarray(b) * np.clip(t, 0, 1)[..., None]


def spread(x):
    x = x - x.mean()
    return x / (x.std() * 2 + 1e-9)


def boards(rows, joints, seed):
    """Board number, distance to the board's long edges (0..0.5) and whether a joint is here."""
    rng = np.random.default_rng(seed)
    r = np.floor(Y * rows).astype(int)
    edge = 0.5 - np.abs(Y * rows % 1 - 0.5)
    at = rng.random((rows, joints)) * 0.5 / joints + np.arange(joints) / joints + rng.random((rows, 1)) / joints
    away = np.stack([np.abs((X - at[r, k] + 0.5) % 1 - 0.5) for k in range(joints)], -1)
    piece = np.stack([((X - at[r, k]) % 1) for k in range(joints)], -1).argmin(-1)
    return r * joints + piece, edge, away.min(-1)


def photo(name, mean, contrast=1.0, own=0.35, times=1, turn=False):
    """A scanned surface in our own colour. own: how much of its colour changes to keep. Ends with its height and slopes."""
    s = scan(name, N // times)
    grey = s.color.mean(-1)
    even = grey / gaussian_filter(grey, N // times // 6, mode="wrap") ** 0.6  # soften patches: they would show as a grid
    even = (even / even.mean()) ** contrast
    hue = s.color / (grey[..., None] + 1e-3)
    hue = 1 + (hue / hue.mean((0, 1)) - 1) * own
    parts = np.asarray(mean) * even[..., None] * hue, s.rough, s.height, s.nx - 0.5, s.ny - 0.5
    if turn:  # a quarter turn, so the fibres run along x
        c, rough, h, nx, ny = parts
        parts = c.swapaxes(0, 1), rough.T, h.T, ny.T, nx.T
    c, rough, h, nx, ny = (np.tile(i, (times, times) + (1,) * (i.ndim - 2)) for i in parts)
    return c, rough, (h, nx, ny)


def planks():
    """Every board is cut from another place of the scanned timber, then laid with gaps and nailed."""
    rows = 12
    which, edge, joint = boards(rows, 2, 4)
    rng = np.random.default_rng(2)
    tone, warm = rng.normal(0, 1, rows * 2)[which], rng.random(rows * 2)[which]
    down, along = (rng.random((2, rows * 2)) * N).astype(int)
    wood, rough, (h, nx, ny) = photo("timber", np.ones(3), 0.9, 0.2, times=2, turn=True)
    ys, xs = np.mgrid[0:N, 0:N]
    at = (ys + down[which]) % N, (xs + along[which]) % N
    c = wood[at] * blend(color("#8d7a68"), color("#a5835f"), warm * 0.9) * (1 + 0.10 * tone)[..., None]
    gap = np.clip(np.clip(1 - edge / 0.045, 0, 1) + np.clip(1 - joint / 0.0035, 0, 1), 0, 1)
    nails = np.exp(-(((np.abs(joint - 0.018)) / 0.0035) ** 2 + ((edge - 0.22) / 0.035) ** 2))
    laid = np.minimum(edge / 0.12, 1) * 0.6 + tone * 0.12 - gap * 1.2 - nails * 0.2
    sx, sy = (i - 0.5 for i in slopes(gaussian_filter(laid, 0.6, mode="wrap"), 2.5))
    c = c * (1 - 0.82 * gap - 0.6 * nails)[..., None]
    return c, rough[at] + 0.28, (laid + h[at] * 0.4, nx[at] + sx, ny[at] + sy), 1.0


def beam():
    c, rough, lean = photo("timber", color("#8f6a4a"), 1.1, turn=True)
    return c, rough + 0.26, lean, 1.3


def logs():
    rows = 8
    r = np.floor(Y * rows).astype(int)
    t = (Y * rows % 1) * 2 - 1
    rng = np.random.default_rng(5)
    round_ = np.sqrt(np.clip(1 - t * t, 0, 1))
    wood, rough, (h, nx, ny) = photo("timber", color("#8b6040"), 1.1, times=2, turn=True)
    ys, xs = np.mgrid[0:N, 0:N]
    at = (ys, (xs + (rng.random(rows) * N).astype(int)[r]) % N)  # every log is cut from another place
    c = wood[at] * (1 + 0.10 * rng.normal(0, 1, rows)[r])[..., None] * (0.42 + 0.58 * round_**0.7)[..., None]
    c = blend(c, color("#cfd3d4") * 0.75, np.clip((np.abs(t) - 0.93) / 0.04, 0, 1) * 0.55)  # packing between logs
    bend = slopes(round_ * 3.2, 4.5)[1] - 0.5
    return c, rough[at] + 0.28, (round_ + h[at] * 0.2, nx[at], ny[at] * (0.4 + 0.6 * round_) + bend), 1.0


def steel():
    m, streak = spread(layers((5, 5), 91, 5, S, 0.65)), spread(layers((14, 2), 95, 3, S))
    c = blend(color("#8b939c"), color("#a4abb2"), 0.5 + 0.35 * m)
    c = blend(c, color("#6f6a66"), np.clip(streak * 0.5 - 0.25, 0, 0.5))
    return c, 0.42 + 0.06 * m, m * 0.03, 2


def iron():
    """Dark paint on old steel plate."""
    c, rough, lean = photo("plate", color("#424951"), 1.0, 0.5)
    return c, 0.25 + 0.4 * rough, lean, 0.8


def concrete():
    c, rough, lean = photo("concrete", color("#8c8d8c"), 1.0, 0.25)
    seam = np.clip(1 - np.abs((Y * 2) % 1 - 0.5) / 0.007, 0, 1) + np.clip(1 - np.abs(X - 0.5) / 0.004, 0, 1)  # its mould
    return c * (1 - 0.35 * np.clip(seam, 0, 1))[..., None], rough + 0.10, lean, 1.0


def stone():
    c, rough, lean = photo("wall", color("#837f79"), 1.1, 0.5)
    return c, rough + 0.06, lean, 1.3


def snow():
    m, f = spread(layers((3, 3), 141, 4, S)), spread(layers((50, 50), 145, 3, S, 0.7))
    return np.ones((*S, 3)) * color("#f1f4f9") * (1 + 0.012 * m)[..., None], 0.75, m * 0.5 + f * 0.03, 3


def glass():
    m = spread(layers((2, 2), 151, 3, S))
    c = blend(color("#20303c"), color("#2c404e"), 0.5 + 0.4 * m)
    return c, 0.08, m * 0.004, 1


def roof():
    """Folded sheet metal: a standing seam every 0.4 m."""
    m = spread(layers((6, 3), 161, 4, S))
    seam = np.exp(-((((X * 6) % 1 - 0.5) / 0.035) ** 2))
    c = color("#4d5359") * (1 + 0.06 * m + 0.18 * seam)[..., None]
    return c, 0.45 + 0.05 * m, seam * 1.5 + m * 0.04, 4


def paint():
    """Coated metal, white: the model gives it its colour. Its scars are pale in the photograph, so turn them dark."""
    c, rough, lean = photo("coat", np.full(3, 0.86), -0.8, 0.10)
    return c, 0.33 + 0.3 * (rough - rough.mean()), lean, 1.0


def window():
    """Warm rooms behind small panes. One square is one window."""
    bar = np.maximum.reduce([np.abs(X * 2 % 1 - 0.5) > 0.455, np.abs(Y * 2 % 1 - 0.5) > 0.455]).astype(float)
    bar = gaussian_filter(bar, 0.7)
    room = 0.55 + 0.45 * np.exp(-(((X - 0.4) / 0.4) ** 2 + ((Y - 0.45) / 0.4) ** 2)) + 0.12 * spread(layers((3, 3), 181, 3, S))
    curtain = np.clip((np.abs(X - 0.5) - 0.34) / 0.03, 0, 1) * (0.8 + 0.2 * np.sin(X * 90))
    c = blend(color("#e0a350") * room[..., None], color("#c8b79c") * 0.8, curtain * 0.8)
    return blend(c, color("#5b402c"), bar), 0.25 + 0.5 * bar, bar * 2.0, 5


def cloth():
    """Thin nylon with a square weave of stronger threads."""
    weave = np.maximum(np.abs(X * 40 % 1 - 0.5), np.abs(Y * 40 % 1 - 0.5)) > 0.44
    folds = spread(gaussian_filter(layers((5, 4), 191, 4, S), 3, mode="wrap"))
    c = np.ones((*S, 3)) * 0.90 * (1 - 0.05 * weave + 0.03 * folds)[..., None]
    return c, 0.62, folds * 0.35 + weave * 0.03, 3


def rope():
    twist = np.abs(((X * 4 + Y * 2) % 1) - 0.5) * 2
    f = spread(layers((40, 60), 195, 2, S))
    c = blend(color("#6d5a45"), color("#a68c6b"), twist + 0.2 * f)
    return c, 0.85, np.sqrt(np.clip(twist, 0, 1)) * 1.4 + f * 0.05, 5


def shingle():
    c, rough, lean = photo("shakes", color("#6f5a48"), 1.0, 0.4)
    return c, rough + 0.02, lean, 1.6


def grate():
    """Open steel floor."""
    bars = np.maximum(np.abs(X * 16 % 1 - 0.5) > 0.36, np.abs(Y * 6 % 1 - 0.5) > 0.42).astype(float)
    m = spread(layers((5, 5), 201, 4, S))
    return blend(color("#23282e"), color("#8f969d") * (1 + 0.08 * m)[..., None], bars), 0.5, bars * 1.5, 4


def main():
    sheet, bumps = np.zeros((4 * N, 4 * N, 4)), np.zeros((4 * N, 4 * N, 3))
    for k, name in enumerate(LAYERS):
        c, rough, h, strength = globals()[name]()
        here = np.s_[(k // 4) * N : (k // 4 + 1) * N, (k % 4) * N : (k % 4 + 1) * N]
        if isinstance(h, tuple):  # measured, not worked out
            h, nx, ny = h[0], 0.5 + h[1] * strength, 0.5 + h[2] * strength
        else:
            nx, ny = slopes(gaussian_filter(h, 0.6, mode="wrap"), strength * 0.5)
        sheet[here] = np.dstack([np.clip(c, 0, 1), np.clip(np.broadcast_to(rough, S), 0.02, 1)])
        bumps[here] = np.stack([nx, ny, 0.35 + 0.65 * np.clip(hollow(h, 6) * 1.5, 0, 1)], -1)
    for name, data in (("materials.png", sheet), ("materials_n.png", bumps)):
        Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype("uint8")).save(OUT / name, optimize=True)


if __name__ == "__main__":
    main()
