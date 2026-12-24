"""Puts what the mountain is made of into the order in which the game needs it, so loading is one gulp
and not a long walk through every tree.
"""
import gzip

import numpy as np
from scipy.ndimage import minimum_filter

HALF = 1024
CELL = 16  # trees are looked up in squares of this size, in metres
TILE = 256  # and drawn from far away in squares of this size
SIDE = 160  # squares of CELL along one side of the table, around the middle of the world
CHUNK = 64  # cells along one piece of ground


def trim(v, bits=10):
    """Keep only as much of each number as anyone could see. The rest would not compress."""
    raw = np.asarray(v, "<f4").copy().view("<u4")
    half = np.uint32(1 << (22 - bits))
    return ((raw + half) & np.uint32(0xFFFFFFFF << (23 - bits) & 0xFFFFFFFF)).view("<f4")


def save(path, *parts):
    path.write_bytes(gzip.compress(b"".join(np.ascontiguousarray(p).tobytes() for p in parts), 9, mtime=0))


def trees(out, rows):
    """rows: x, y, z, size, turn, kind. Writes ready-made MultiMesh pieces: a turned and scaled box of
    axes, then a colour that says which kind of tree it is and how light."""
    rows = np.asarray(rows, float)
    tile = np.floor(rows[:, [2, 0]] / TILE).astype(int)
    cell = np.floor(rows[:, [2, 0]] / CELL).astype(int)
    kind = rows[:, 5].astype(int)
    rows = rows[np.lexsort((kind, cell[:, 1], cell[:, 0], tile[:, 1], tile[:, 0]))]
    x, y, z, size, turn, kind = rows.T
    c, s, o = np.cos(turn) * size, np.sin(turn) * size, np.zeros(len(rows))
    tone = np.round((x * 0.37 + z * 0.71) % 1.0, 2)
    axes = trim(np.stack([c, o, s, x, o, size, o, y, -s, o, c, z], 1), 9)
    axes[:, [3, 7, 11]] = np.round(np.stack([x, y, z], 1) * 16) / 16
    data = np.column_stack([axes, np.ones(len(rows)), kind, tone, np.ones(len(rows))]).astype("<f4")
    save(out / "trees.bin", data)

    # For every square: where its trees of each kind begin, and where the last ones end.
    tile = np.floor(rows[:, [2, 0]] / TILE).astype(int)
    cell = np.floor(rows[:, [2, 0]] / CELL).astype(int) + SIDE // 2
    table = np.zeros((SIDE, SIDE, 4), "<i4")
    inside = ((cell >= 0) & (cell < SIDE)).all(1)
    for i in np.flatnonzero(inside):
        spot = table[cell[i, 0], cell[i, 1]]
        if spot[3] == 0:
            spot[:] = i
        spot[int(kind[i]) + 1:] = i + 1
    edges = np.flatnonzero(np.r_[True, (np.diff(tile, axis=0) != 0).any(1), True])
    tiles = [[tile[a, 1], tile[a, 0], a, b - a, np.floor(y[a:b].min()), np.ceil(y[a:b].max())] for a, b in zip(edges, edges[1:])]
    save(out / "trees_at.bin", table, np.array(tiles, "<i4"))
    print(f"{len(rows)} trees in {len(tiles)} tiles, {(out / 'trees.bin').stat().st_size // 1024} KB")


def ground(out, h, stand):
    """h: the ground. stand: the same with the tops of rocks. Only where they differ is written down."""
    # Under rocks the drawn ground lies deeper, or it would show through where both nearly touch.
    under = minimum_filter(stand - h, 3)
    h = h - np.where(under > 0.2, 2.5, 0)
    save(out / "height.bin", h.astype("<f4"))
    more = np.round((stand - h) * 16) / 16
    where = np.flatnonzero(more > 0)
    # How far to walk from one such place to the next. These small numbers take up least space.
    save(out / "stand.bin", np.diff(where, prepend=0).astype("<i4"), more.ravel()[where].astype("<f4"))
    n = (h.shape[0] - 1) // CHUNK
    low = [[(p.min(), p.max()) for c in range(n) for p in [h[r * CHUNK:(r + 1) * CHUNK + 1, c * CHUNK:(c + 1) * CHUNK + 1]]] for r in range(n)]
    save(out / "spans.bin", np.array(low, "<f4"))


def cover(out, rock, piste, ice):
    """What lies on the ground, for the rules of the game: rougher than the picture it is painted with."""
    side = 512
    small = [v.reshape(side, v.shape[0] // side, side, -1).mean((1, 3)) for v in (rock, piste, ice)]
    save(out / "cover.bin", (np.clip(np.stack(small, -1), 0, 1) * 15 + 0.5).astype("u1") * 17)
