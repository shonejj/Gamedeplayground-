"""Tiny model maker: collects coloured shapes and hands them to Blender for export.

Coordinates are the game's: x right, y up, -z forward. Colours are "#rrggbb"; add ", tint" (alpha 0)
on parts the game may recolour, such as jackets.
"""
import numpy as np


def rgb(color):
    """Hex to linear light, which is what the game's shaders work in."""
    tint = color.endswith("*")
    v = np.array([int(color[i : i + 2], 16) / 255 for i in (1, 3, 5)])
    v = np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)
    return (*v, 0.0 if tint else 1.0)


def turn(points, yaw=0.0, pitch=0.0, roll=0.0):
    """Rotate points around x (pitch), z (roll), then y (yaw), in degrees."""
    y, p, r = np.radians([yaw, pitch, roll])
    rx = np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]])
    rz = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    return np.asarray(points, float) @ (ry @ rz @ rx).T


class Model:
    def __init__(self):
        self.verts, self.faces, self.colors, self.smooth = [], [], [], []

    def add(self, verts, faces, color, smooth=False, at=(0, 0, 0), **angles):
        """color: one colour, or one per vertex."""
        verts = turn(verts, **angles) + np.asarray(at, float)
        base = len(self.verts)
        each = [rgb(c) for c in color] if isinstance(color, list) else [rgb(color)] * len(verts)
        self.verts += [tuple(v) for v in verts]
        for f in faces:
            self.faces.append([base + i for i in f])
            self.colors += [each[i] for i in f]
            self.smooth.append(smooth)
        return self

    def join(self, other, at=(0, 0, 0), scale=1.0, **angles):
        base = len(self.verts)
        verts = turn(np.array(other.verts) * scale, **angles) + np.asarray(at, float)
        self.verts += [tuple(v) for v in verts]
        self.faces += [[base + i for i in f] for f in other.faces]
        self.colors += other.colors
        self.smooth += other.smooth
        return self

    def box(self, at, size, color, top=1.0, **angles):
        """at: middle of the box. top: how much narrower the top is."""
        x, y, z = np.array(size) / 2
        v = [(sx * x * (top if sy > 0 else 1), sy * y, sz * z * (top if sy > 0 else 1))
             for sy in (-1, 1) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        f = [(0, 1, 2, 3), (7, 6, 5, 4), (4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3)]
        return self.add(v, f, color, at=at, **angles)

    def tube(self, a, b, r, color, r2=None, sides=8, caps=True, smooth=True):
        a, b = np.array(a, float), np.array(b, float)
        axis = (b - a) / np.linalg.norm(b - a)
        side = np.cross(axis, [0, 0, 1] if abs(axis[2]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(axis, side)
        ring = [side * np.cos(t) + up * np.sin(t) for t in np.arange(sides) * 2 * np.pi / sides]
        r2 = r if r2 is None else r2
        v = [a + q * r for q in ring] + [b + q * r2 for q in ring]
        f = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        self.add(v, f, color, smooth)
        if caps:
            self.add(v[:sides], [tuple(range(sides))[::-1]], color)
            self.add(v[sides:], [tuple(range(sides))], color)
        return self

    def ball(self, at, size, color, rings=6, sides=10, half=False):
        """An egg. half: only the upper dome."""
        size = np.broadcast_to(size, 3)
        low = 0 if half else -np.pi / 2
        v = [
            (np.cos(e) * np.cos(t) * size[0], np.sin(e) * size[1], np.cos(e) * np.sin(t) * size[2])
            for e in np.linspace(low, np.pi / 2, rings + 1) for t in np.arange(sides) * 2 * np.pi / sides
        ]
        f = [(r * sides + i, (r + 1) * sides + i, (r + 1) * sides + (i + 1) % sides, r * sides + (i + 1) % sides)
             for r in range(rings) for i in range(sides)]
        return self.add(v, f, color, True, at=at)

    def pillow(self, at, size, color="#f4f8fc", under="#b9cbe0", steps=5, seed=1, **angles):
        """A soft slab of snow lying on its underside (at = middle of the underside)."""
        w, t, d = size
        rng = np.random.default_rng(seed)
        nx, nz = steps, max(steps, int(steps * d / w))
        v, c = [], []
        for j in range(nz + 1):
            for i in range(nx + 1):
                u, q = i / nx * 2 - 1, j / nz * 2 - 1
                rim = max(abs(u), abs(q)) > 0.999
                wob = rng.uniform(-0.03, 0.03, 2) * (0 if rim else 1)
                y = 0.25 * t if rim else t * (0.86 + rng.uniform(0, 0.28))
                pull = 0.90 if not rim and max(abs(u), abs(q)) > 0.5 else 1
                v.append((u * w / 2 * (1 / pull if pull < 1 else 1) * (0.97 if not rim else 1) + wob[0] * w, y, q * d / 2 + wob[1] * d * 0.3))
                c.append(under if rim else color)
        f = [(j * (nx + 1) + i, (j + 1) * (nx + 1) + i, (j + 1) * (nx + 1) + i + 1, j * (nx + 1) + i + 1)
             for j in range(nz) for i in range(nx)]
        self.add(v, f, c, True, at=at, **angles)
        edge = [i for i in range(nx + 1)] + [j * (nx + 1) + nx for j in range(1, nz + 1)]
        edge += [nz * (nx + 1) + i for i in range(nx - 1, -1, -1)] + [j * (nx + 1) for j in range(nz - 1, 0, -1)]
        top = [v[i] for i in edge]
        low = [(p[0] * 0.98, 0, p[2] * 0.98) for p in top]
        m = len(edge)
        return self.add(top + low, [(i, (i + 1) % m, m + (i + 1) % m, m + i) for i in range(m)], [under] * (2 * m), True, at=at, **angles)

    def to_blender(self, name, bpy):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(x, -z, y) for x, y, z in self.verts], [], self.faces)
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        layer.data.foreach_set("color", np.array(self.colors, "f").ravel())
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj
