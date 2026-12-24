"""Broken rock. A cliff piece is a wall of stone blocks: cells of a 3D Voronoi diagram laid in tilted beds.

Coordinates are the game's: x along the wall, y up, z out of the wall.
"""
import numpy as np
from scipy.spatial import Voronoi

WALL = (24.0, 26.0, 9.0)  # width, height and depth of a cliff piece
# How big the blocks of each piece are. The last three are for great buttresses, which are drawn two to three times
# as large: they need smaller blocks, or they would look like crystals.
BLOCKS = [1.0] * 5 + [0.55] * 3
GREAT = 5


def cells(low, high, step, seed, dip=12.0, jitter=0.36):
    """Convex stone blocks filling a box: a list of (middle, corner points, faces)."""
    rng = np.random.default_rng(seed)
    low, high, step = (np.array(v, float) for v in (low, high, step))
    n = np.ceil((high - low) / step).astype(int) + 3
    grid = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing="ij"), -1).reshape(-1, 3).astype(float)
    grid[:, 0] += 0.5 * (grid[:, 1] % 2)  # like bricks, joints do not line up
    p = low + (grid - 1 + rng.uniform(-jitter, jitter, grid.shape)) * step
    a = np.radians(dip)
    beds = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])
    middle = (low + high) / 2
    p = (p - middle) @ beds.T + middle
    v = Voronoi(p)
    faces = [[] for _ in p]
    for (a, b), ridge in zip(v.ridge_points, v.ridge_vertices):
        if -1 not in ridge:
            faces[a].append(ridge)
            faces[b].append(ridge)
    out = []
    for i, f in enumerate(faces):
        region = v.regions[v.point_region[i]]
        if -1 in region or not f:
            continue
        # Blocks at the rim can have a corner very far away.
        corners = v.vertices[region]
        if (corners < low - (high - low) * 0.3 - 1).any() or (corners > high + (high - low) * 0.3 + 1).any():
            continue
        out.append((p[i], v.vertices, f))
    return out


def noise(x, y, seed):
    rng = np.random.default_rng(seed)
    total = 0
    for k in range(5):
        a, b, c = rng.uniform(0, 6.28, 3)
        w = 0.16 * 1.75**k
        total = total + np.sin(x * w * np.cos(a) + y * w * np.sin(a) + b + 1.3 * np.sin(y * w * 0.7 + c)) / 1.55**k
    return total / 2.4


def collect(blocks, rng, shrink, shift, keep):
    """Turn blocks into triangles with flat sides. keep(middle, normal) drops faces nobody can see.

    The first corner of every triangle is the middle of its face, the other two lie on the face's edge.
    """
    verts, normals = [], []
    for middle, points, faces in blocks:
        push = shift(middle)
        turn = rng.normal(0, 0.03, 3)
        for ridge in faces:
            q = points[ridge]
            c = q.mean(0)
            n = np.cross(q[1] - q[0], q[2] - q[0])
            size = np.linalg.norm(n)
            if size < 1e-6:
                continue
            n /= size
            if n @ (c - middle) < 0:
                q, n = q[::-1], -n
            if not keep(middle, n):
                continue
            q = middle + (q - middle) * shrink
            q = q + np.cross(turn, q - middle) + push
            c = q.mean(0)
            for k in range(len(q)):
                tri = np.array([c, q[k], q[(k + 1) % len(q)]])
                if np.linalg.norm(np.cross(tri[1] - tri[0], tri[2] - tri[0])) > 0.02:
                    verts.append(tri)
                    normals.append(n)
    return np.array(verts), np.array(normals)


def wall(kind, afar=False):
    return cliff(100 + kind, BLOCKS[kind] * (1.7 if afar else 1.0))


def cliff(seed, coarse=1.0):
    """A piece of wall. Its sides and foot run back into the hill, so pieces join without gaps. coarse: how big its blocks are."""
    rng = np.random.default_rng(seed)
    w, h, d = WALL
    step = np.array([2.9, 6.6, 2.8]) * rng.uniform(0.9, 1.15) * np.array([coarse, coarse ** (0.2 if coarse > 1 else 0.7), coarse])

    def front(x, y):
        """How far the wall sticks out here."""
        side = np.clip((w / 2 - abs(x)) / (w * 0.30), 0, 1) ** 0.6
        foot, top = np.clip((y + 1) / 6, 0, 1), np.clip((h - y) / 7, 0, 1) ** 0.5
        return d * (0.62 + 0.24 * noise(x, y * 0.6, seed + 50)) * side * (0.45 + 0.55 * foot) * (0.35 + 0.65 * top) - 1.0

    blocks = [b for b in cells((-w / 2, -3, -4), (w / 2, h, d), step, seed, rng.uniform(-16, 16))
              if front(*b[0][:2]) - 5.4 * coarse < b[0][2] < front(*b[0][:2]) and abs(b[0][0]) < w / 2 + 1 and -4 < b[0][1] < h]

    def shift(m):
        return np.array([rng.normal(0, 0.05), rng.normal(0, 0.05), rng.normal(0, 0.42)])

    return collect(blocks, rng, 1.0, shift, lambda m, n: n[2] > -0.45)


def boulder(seed):
    """A few blocks that broke off together, about 2 across, half buried."""
    rng = np.random.default_rng(seed)
    r = np.array([1.05, 0.8, 0.9]) * rng.uniform(0.85, 1.15, 3)
    blocks = [b for b in cells(-r * 1.3, r * 1.3, r * 0.95, seed, rng.uniform(-25, 25), 0.42) if np.linalg.norm(b[0] / r) < 1.02]
    return collect(blocks, rng, 0.98, lambda m: rng.normal(0, 0.05, 3), lambda m, n: not (n[1] < -0.8 and m[1] < 0))


def tops(verts, spots, h, half, cell):
    """Raise a copy of the ground to the top of every rock standing on it, for feet and skis."""
    out = h.copy()
    rows, cols = h.shape
    for (x, y, z, size, yaw, pitch, kind) in spots:
        tri = place(verts[int(kind)], x, y, z, size, yaw, pitch)
        p, q, r = tri[:, 0], tri[:, 1], tri[:, 2]
        det = (q[:, 2] - r[:, 2]) * (p[:, 0] - r[:, 0]) + (r[:, 0] - q[:, 0]) * (p[:, 2] - r[:, 2])
        fine = np.abs(det) > 1e-3
        p, q, r, det = p[fine], q[fine], r[fine], det[fine]
        flat = tri.reshape(-1, 3)
        i = np.arange(max(0, int((flat[:, 0].min() + half) / cell)), min(cols, int((flat[:, 0].max() + half) / cell) + 2))
        j = np.arange(max(0, int((flat[:, 2].min() + half) / cell)), min(rows, int((flat[:, 2].max() + half) / cell) + 2))
        gx, gz = (g.reshape(-1, 1) for g in np.meshgrid(i * cell - half, j * cell - half))
        u = ((q[:, 2] - r[:, 2]) * (gx - r[:, 0]) + (r[:, 0] - q[:, 0]) * (gz - r[:, 2])) / det
        v = ((r[:, 2] - p[:, 2]) * (gx - r[:, 0]) + (p[:, 0] - r[:, 0]) * (gz - r[:, 2])) / det
        top = np.where((u >= 0) & (v >= 0) & (u + v <= 1), u * p[:, 1] + v * q[:, 1] + (1 - u - v) * r[:, 1], -1e9).max(1)
        box = np.s_[j[0] : j[-1] + 1, i[0] : i[-1] + 1]
        out[box] = np.maximum(out[box], top.reshape(len(j), len(i)))
    return out


def turned(yaw, pitch):
    """pitch leans the wall back; yaw 0 faces +z."""
    cy, sy, cp, sp = np.cos(yaw), np.sin(yaw), np.cos(pitch), np.sin(pitch)
    lean = np.array([[1, 0, 0], [0, cp, sp], [0, -sp, cp]])
    face = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    return face @ lean


def place(tri, x, y, z, size, yaw, pitch):
    return (tri * size) @ turned(yaw, pitch).T + [x, y, z]
