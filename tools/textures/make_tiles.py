"""Generate the pixel-art world textures and effect sprites.

    python tools/textures/make_tiles.py game/assets/textures

32 pixels = 1 metre in the game. All tiles repeat without visible seams.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from palette import rgb  # noqa: E402

N = 32


def canvas(colour, w=N, h=N):
    a = np.zeros((h, w, 4), "uint8")
    a[:] = (*rgb(colour), 255)
    return a


def speckle(a, rng, colour, count, w=1, h=1):
    for _ in range(count):
        x, y = rng.integers(0, a.shape[1]), rng.integers(0, a.shape[0])
        for dx in range(w):
            for dy in range(h):
                a[(y + dy) % a.shape[0], (x + dx) % a.shape[1]] = (*rgb(colour), 255)


def grass(rng):
    a = canvas("leaf")
    speckle(a, rng, "moss", 16, 2, 1)
    speckle(a, rng, "lime", 11, 1, 2)
    speckle(a, rng, "gold", 1)
    return a


def dirt(rng, lip=False):
    a = canvas("clay")
    speckle(a, rng, "bark", 26, 3, 1)
    speckle(a, rng, "sand", 14, 2, 1)
    speckle(a, rng, "stone", 4, 2, 2)
    if lip:
        for x in range(N):
            d = 5 + int(rng.integers(0, 4))
            a[:d, x] = (*rgb("leaf"), 255)
            a[d, x] = (*rgb("moss"), 255)
            if rng.random() < 0.3:
                a[0:2, x] = (*rgb("lime"), 255)
    return a


def bricks(rng, base, dark, light):
    a = canvas(base)
    for row in range(4):
        y = row * 8
        a[y + 7, :] = (*rgb(dark), 255)
        a[y, :] = (*rgb(light), 255)
        for x in range((row % 2) * 8, N, 16):
            a[y : y + 8, x] = (*rgb(dark), 255)
    speckle(a, rng, dark, 14, 2, 1)
    return a


def flagstone(rng):
    a = canvas("stone")
    for x0, y0 in ((0, 0), (16, 0), (0, 16), (16, 16)):
        a[y0, x0 : x0 + 16] = a[y0 : y0 + 16, x0] = (*rgb("slate"), 255)
        a[y0 + 1, x0 + 1 : x0 + 15] = (*rgb("fog"), 255)
    speckle(a, rng, "slate", 16, 2, 1)
    speckle(a, rng, "moss", 5, 2, 1)
    return a


def planks(rng):
    a = canvas("amber")
    for y in range(0, N, 8):
        a[y + 7, :] = (*rgb("bark"), 255)
        a[y, :] = (*rgb("sand"), 255)
        a[y : y + 8, int(rng.integers(2, 30))] = (*rgb("bark"), 255)
    speckle(a, rng, "clay", 20, 5, 1)
    return a


def path(rng):
    a = canvas("sand")
    speckle(a, rng, "clay", 20, 3, 1)
    speckle(a, rng, "cream", 12, 2, 1)
    return a


def disc(size, colour, r, inner=0.0, cut=None):
    y, x = np.mgrid[0:size, 0:size] - (size - 1) / 2
    d = np.hypot(x, y)
    m = (d <= r) & (d >= inner)
    if cut is not None:
        m &= cut(x, y)
    a = np.zeros((size, size, 4), "uint8")
    a[m] = (*rgb(colour), 255)
    return a


def over(base, top):
    m = top[..., 3] > 0
    base[m] = top[m]
    return base


def slash():
    """Four-frame crescent sword swing, 64x64 each."""
    frames = []
    for i, (r, inner, sweep) in enumerate([(24, 16, 0.6), (28, 17, 1.5), (29, 22, 1.9), (29, 26, 1.3)]):
        mid = -0.9 + i * 0.55
        cut = lambda x, y, m=mid, s=sweep: np.abs(np.arctan2(y, x) - m) < s / 1.6  # noqa: E731
        f = disc(64, "sky", r, inner, cut)
        frames.append(over(f, disc(64, "cream", r - 1, inner + (r - inner) * 0.4, cut)) if i < 3 else f)
    return np.concatenate(frames, 1)


def puff():
    """Four-frame dust puff, 16x16 each."""
    out = []
    for r, inner in ((3, 0), (5, 0), (6, 3), (7, 5.6)):
        f = disc(16, "sand", r, inner)
        out.append(over(f, disc(16, "cream", max(r - 2, 0), inner)))
    return np.concatenate(out, 1)


def orb():
    a = disc(16, "teal", 7)
    over(a, disc(16, "sky", 6))
    over(a, disc(16, "ice", 4))
    a[4:6, 5:7] = (*rgb("cream"), 255)
    return a


def shadow():
    a = disc(32, "ink", 13)
    a[..., 3] = np.where(a[..., 3] > 0, 110, 0)
    return a


def button(colour, glyph):
    """Round 48x48 touch button with a simple pixel glyph (rows of '#')."""
    a = disc(48, "cream", 23)
    over(a, disc(48, colour, 21))
    a[..., 3] = np.where(a[..., 3] > 0, 200, 0)
    for y, row in enumerate(glyph):
        for x, ch in enumerate(row):
            if ch == "#":
                top, left = 24 - len(glyph) * 2 + y * 4, 24 - len(row) * 2 + x * 4
                a[top : top + 4, left : left + 4] = (*rgb("cream"), 255)
    return a


GLYPHS = {
    "jump": ("teal", ["..#..", ".###.", "#####", "..#..", "..#.."]),
    "attack": ("wine", ["....#", "...#.", "#.#..", ".#...", "#.#.."]),
    "dodge": ("plum", ["#.#..", ".#.#.", "..#.#", ".#.#.", "#.#.."]),
    "pause": ("slate", ["##.##", "##.##", "##.##", "##.##", "##.##"]),
    "interact": ("moss", ["..#..", "..#..", "..#..", ".....", "..#.."]),
}


def pad():
    a = disc(32, "gold", 15, 13)
    over(a, disc(32, "slate", 12))
    a[14:18, 8:24] = a[8:24, 14:18] = (*rgb("gold"), 255)
    return a


def icon():
    """1024x1024 app icon made from a 32x32 pixel drawing."""
    a = canvas("night")
    over(a, disc(32, "teal", 14))
    over(a, disc(32, "plum", 11))
    a[14:20, 9:23] = (*rgb("skin"), 255)
    a[15:19, 12:14] = a[15:19, 18:20] = (*rgb("ink"), 255)
    a[20:24, 8:24] = (*rgb("red"), 255)
    a[22:28, 22:26] = (*rgb("wine"), 255)
    return np.kron(a, np.ones((32, 32, 1), "uint8"))


def main(out):
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    rng = np.random.default_rng(7)  # fixed seed: same files every time
    tiles = {
        "grass": grass(rng), "dirt": dirt(rng), "dirt_lip": dirt(rng, True),
        "brick": bricks(rng, "slate", "night", "stone"), "ruin": bricks(rng, "mauve", "plum", "peach"),
        "flagstone": flagstone(rng), "planks": planks(rng), "path": path(rng),
        "fx_slash": slash(), "fx_puff": puff(), "orb": orb(), "shadow": shadow(), "icon": icon(), "pad": pad(),
        **{f"button_{k}": button(*v) for k, v in GLYPHS.items()},
    }
    for name, a in tiles.items():
        Image.fromarray(a).save(out / f"{name}.png", optimize=True)
    print(f"wrote {len(tiles)} textures to {out}")


if __name__ == "__main__":
    main(sys.argv[1])
