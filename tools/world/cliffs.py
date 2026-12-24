"""Cliff pieces: reading them from rocks.glb, turning them into place, and walking over their tops.

Coordinates are the game's: x along the wall, y up, z out of the wall. A piece is about 26 wide and high.
"""
import json
import struct
from pathlib import Path

import numpy as np

MODELS = Path(__file__).parents[2] / "game/mountain/world/rocks.glb"  # from make_cliffs.py


def pieces():
    """For each kind of cliff its triangles, and which way they face."""
    data = MODELS.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    book, body = json.loads(data[20:20 + length]), data[28 + length:]

    def numbers(i):
        a = book["accessors"][i]
        view = book["bufferViews"][a["bufferView"]]
        wide = {"SCALAR": 1, "VEC3": 3}[a["type"]]
        kind = {5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(body, kind, a["count"] * wide, start).reshape(-1, wide)

    found = {}
    for node in book["nodes"]:
        name = node["name"]
        if name.startswith("cliff_") and "far" not in name:
            part = book["meshes"][node["mesh"]]["primitives"][0]
            tri = numbers(part["attributes"]["POSITION"])[numbers(part["indices"]).ravel()].reshape(-1, 3, 3).astype(float)
            n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            found[int(name[6:])] = tri, n / np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
    return [found[k] for k in sorted(found)]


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
