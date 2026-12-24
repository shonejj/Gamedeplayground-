"""Paint the surfaces buildings, lifts and gear are made of: 16 squares in one sheet, each repeating without seams.

    python tools/world/make_materials.py

materials.png: colour, and how rough in alpha. materials_n.png: slope (red, green) and how open to the light (blue).
"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, gaussian_filter1d

from make_surfaces import OUT, hollow, layers, slopes

N = 512
S = (N, N)
Y, X = (np.mgrid[0:N, 0:N] + 0.5) / N
# Which square is which, and how many metres it covers. parts.py reads this too.
LAYERS = {
    "planks": 2.4, "beam": 2.0, "logs": 2.4, "steel": 2.0, "iron": 2.0, "concrete": 4.0, "stone": 3.0, "snow": 3.0,
    "glass": 2.0, "roof": 2.4, "paint": 2.0, "window": 1.0, "cloth": 2.0, "rope": 0.5, "shingle": 2.4, "grate": 1.0,
}


def color(hex_code):
    return np.array([int(hex_code[i : i + 2], 16) / 255 for i in (1, 3, 5)])


def blend(a, b, t):
    return np.asarray(a) * (1 - np.clip(t, 0, 1)[..., None]) + np.asarray(b) * np.clip(t, 0, 1)[..., None]


def spread(x):
    x = x - x.mean()
    return x / (x.std() * 2 + 1e-9)


def grain(seed, fine=70):
    """Wood fibres along x."""
    wave = spread(layers((2, 14), seed, 3, S))
    lines = spread(layers((3, fine), seed + 5, 3, S, 0.7))
    return gaussian_filter1d(lines + 0.6 * wave, 2.0, axis=1, mode="wrap")


def cracks(seed, many=26):
    """Long dark splits along the fibres."""
    n = spread(layers((3, many), seed, 2, S))
    return np.clip(1 - np.abs(n - 0.75) / 0.05, 0, 1) * np.clip(spread(layers((4, 4), seed + 1, 2, S)) + 0.2, 0, 1)


def boards(rows, joints, seed):
    """Board number, distance to the board's long edges (0..0.5) and whether a joint is here."""
    rng = np.random.default_rng(seed)
    r = np.floor(Y * rows).astype(int)
    edge = 0.5 - np.abs(Y * rows % 1 - 0.5)
    at = rng.random((rows, joints)) * 0.5 / joints + np.arange(joints) / joints + rng.random((rows, 1)) / joints
    away = np.stack([np.abs((X - at[r, k] + 0.5) % 1 - 0.5) for k in range(joints)], -1)
    piece = np.stack([((X - at[r, k]) % 1) for k in range(joints)], -1).argmin(-1)
    return r * joints + piece, edge, away.min(-1)


def planks():
    rows = 12
    which, edge, joint = boards(rows, 2, 4)
    rng = np.random.default_rng(2)
    tone, warm = rng.normal(0, 1, rows * 2)[which], rng.random(rows * 2)[which]
    shift = (rng.random(rows * 2) * N).astype(int)[which]
    g = grain(10)[np.mgrid[0:N, 0:N][0], (np.mgrid[0:N, 0:N][1] + shift) % N]
    split = cracks(31)
    c = blend(color("#8d7a68"), color("#a5835f"), warm * 0.9)
    c = c * (1 + 0.10 * tone + 0.10 * g)[..., None]
    c = blend(c, color("#6d6a68"), np.clip(spread(layers((3, 5), 77, 4, S)) * 0.4 + 0.15, 0, 0.6))  # weathered grey
    gap = np.clip(1 - edge / 0.045, 0, 1) + np.clip(1 - joint / 0.0035, 0, 1)
    nails = sum(np.exp(-(((np.abs(joint - 0.018)) / 0.0035) ** 2 + ((edge - 0.22) / 0.035) ** 2)) for _ in (0,))
    h = np.minimum(edge / 0.12, 1) * 0.6 + tone * 0.12 + g * 0.05 - split * 0.25 - np.clip(gap, 0, 1) * 1.2 - nails * 0.2
    c = c * (1 - 0.82 * np.clip(gap, 0, 1) - 0.45 * split - 0.6 * nails)[..., None]
    return c, 0.80 - 0.05 * g, h, 5


def beam():
    g, split = grain(40, 46), cracks(51, 14)
    knots = np.zeros(S)
    rng = np.random.default_rng(8)
    for x, y in rng.random((7, 2)):
        d = np.hypot(((X - x + 0.5) % 1 - 0.5) * 0.6, (Y - y + 0.5) % 1 - 0.5)
        knots = np.maximum(knots, np.exp(-((d / 0.014) ** 2)) + 0.35 * np.exp(-(((d - 0.03) / 0.012) ** 2)))
    c = blend(color("#7d5a3f"), color("#a37850"), 0.5 + 0.35 * g)
    c = blend(c, color("#5a4334"), np.clip(spread(layers((2, 6), 61, 4, S)) * 0.5, 0, 0.7))
    c = c * (1 - 0.6 * split - 0.5 * knots)[..., None]
    return c, 0.78, g * 0.10 - split * 0.5 + knots * 0.12, 4


def logs():
    rows = 8
    r = np.floor(Y * rows).astype(int)
    t = (Y * rows % 1) * 2 - 1
    rng = np.random.default_rng(5)
    round_ = np.sqrt(np.clip(1 - t * t, 0, 1))
    shift = (rng.random(rows) * N).astype(int)[r]
    g = grain(70, 60)[np.mgrid[0:N, 0:N][0], (np.mgrid[0:N, 0:N][1] + shift) % N]
    split = cracks(81, 18)
    c = blend(color("#7a5136"), color("#9c6d45"), 0.5 + 0.3 * g + 0.25 * rng.normal(0, 1, rows)[r])
    c = c * (0.42 + 0.58 * round_**0.7)[..., None] * (1 - 0.5 * split)[..., None]
    c = blend(c, color("#cfd3d4") * 0.75, np.clip((np.abs(t) - 0.93) / 0.04, 0, 1) * 0.55)  # packing between logs
    return c, 0.80, round_ * 3.2 + g * 0.08 - split * 0.4, 9


def steel():
    m, streak = spread(layers((5, 5), 91, 5, S, 0.65)), spread(layers((14, 2), 95, 3, S))
    c = blend(color("#8b939c"), color("#a4abb2"), 0.5 + 0.35 * m)
    c = blend(c, color("#6f6a66"), np.clip(streak * 0.5 - 0.25, 0, 0.5))
    return c, 0.42 + 0.06 * m, m * 0.03, 2


def iron():
    m, rust = spread(layers((6, 6), 101, 5, S, 0.65)), spread(layers((4, 4), 105, 5, S, 0.6))
    c = blend(color("#3a4048"), color("#4b525b"), 0.5 + 0.4 * m)
    c = blend(c, color("#5b4436"), np.clip(rust * 1.2 - 0.9, 0, 0.6))
    return c, 0.50 + 0.10 * m, m * 0.05, 2


def concrete():
    m, big = spread(layers((8, 8), 111, 5, S, 0.62)), spread(layers((2, 2), 115, 4, S))
    c = color("#8c8d8c") * (1 + 0.05 * m + 0.05 * big)[..., None]
    seam = np.clip(1 - np.abs((Y * 4) % 1 - 0.5) / 0.010, 0, 1) + np.clip(1 - np.abs((X * 2) % 1 - 0.5) / 0.005, 0, 1)
    drip = np.clip(spread(gaussian_filter1d(layers((22, 2), 117, 3, S), 3, axis=0, mode="wrap")) * 0.6 - 0.15, 0, 0.5)
    c = c * (1 - 0.25 * drip - 0.30 * np.clip(seam, 0, 1))[..., None]
    holes = np.clip(spread(layers((40, 40), 119, 2, S)) - 1.15, 0, 1)
    return c * (1 - 0.5 * holes)[..., None], 0.88, m * 0.06 - seam * 0.3 - holes * 0.8, 3


def stone():
    """Field stones laid in mortar."""
    from scipy.spatial import cKDTree

    rng = np.random.default_rng(9)
    p = np.array([[(i + 0.5 * (j % 2) + rng.uniform(-0.28, 0.28)) / 6, (j + rng.uniform(-0.25, 0.25) + 0.5) / 9] for j in range(9) for i in range(6)]) % 1
    q = np.concatenate([p + [i, j] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    wob = layers((6, 6), 131, 3, S)[..., None] * [0.014, 0.012]
    d, i = cKDTree(q * [1, 1.5]).query(((np.stack([X, Y], -1) + wob) * [1, 1.5]).reshape(-1, 2), 2)
    crack = (d[:, 1] - d[:, 0]).reshape(S)
    tone = rng.normal(0, 1, len(p))[i[:, 0] % len(p)].reshape(S)
    m = spread(layers((14, 14), 135, 4, S, 0.65))
    c = blend(color("#7f7c78"), color("#948a7c"), 0.5 + 0.3 * tone) * (1 + 0.10 * m + 0.08 * tone)[..., None]
    c = blend(c, color("#6d6c6b") * 0.8, 1 - np.clip(crack / 0.022, 0, 1))
    return c, 0.86, np.minimum(crack / 0.05, 1) ** 0.6 * 1.6 + m * 0.10 + tone * 0.1, 6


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
    m, dirt = spread(layers((4, 4), 171, 4, S)), spread(layers((3, 5), 175, 5, S, 0.65))
    c = np.ones((*S, 3)) * 0.86 * (1 + 0.012 * m)[..., None]
    c = blend(c, color("#8a8580"), np.clip(dirt * 0.4 - 0.32, 0, 0.35))
    return c, 0.35 + 0.08 * np.clip(dirt, 0, 1), m * 0.01, 1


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
    rows, cols = 8, 12
    j = np.floor(Y * rows).astype(int)
    x = X * cols + 0.5 * (j % 2)
    i = np.floor(x).astype(int) % cols
    rng = np.random.default_rng(6)
    tone = rng.normal(0, 1, (rows, cols))[j, i]
    down = Y * rows % 1
    gap = np.clip(1 - (0.5 - np.abs(x % 1 - 0.5)) / 0.05, 0, 1)
    c = blend(color("#5d4a3c"), color("#77604c"), 0.5 + 0.3 * tone) * (1 + 0.12 * grain(199, 40))[..., None]
    c = c * (1 - 0.55 * gap - 0.45 * np.clip(1 - down / 0.12, 0, 1))[..., None]
    return c, 0.85, down * 1.5 - gap, 5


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
        nx, ny = slopes(gaussian_filter(h, 0.6, mode="wrap"), strength * 0.5)
        sheet[here] = np.dstack([np.clip(c, 0, 1), np.clip(np.broadcast_to(rough, S), 0.02, 1)])
        bumps[here] = np.stack([nx, ny, 0.35 + 0.65 * np.clip(hollow(h, 6) * 1.5, 0, 1)], -1)
    for name, data in (("materials.png", sheet), ("materials_n.png", bumps)):
        Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype("uint8")).save(OUT / name, optimize=True)


if __name__ == "__main__":
    main()
