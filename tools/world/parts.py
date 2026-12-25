"""Build things from timber, steel, stone and snow. Used by make_kit.py.

Every face knows what it is made of (a square of materials.png), how much light reaches it and whether snow can
fall on it. Coordinates are the game's: x right, y up, -z forward, in metres.

A material is written "beam", "paint#c8402e" (with a colour laid over it), and may end in
  *  the game gives each copy its own colour
  !  people keep it free of snow
"""
import numpy as np

from make_materials import LAYERS
from shapes import turn

NAMES = list(LAYERS)
UP = np.array([0.0, 1.0, 0.0])
kit = {}  # every model of the game: how to make it, and which of its kind it is


def model(*names):
    """Every function marked with this makes one model for each name."""

    def keep(make):
        for i, name in enumerate(names):
            kit[name] = (make, i)
        return make

    return keep


def norm(v):
    v = np.asarray(v, float)
    return v / max(np.linalg.norm(v), 1e-9)


def read(material):
    """Colour in linear light and the code the shader gets."""
    free, own = "!" in material, "*" in material
    name, _, tint = material.replace("!", "").replace("*", "").partition("#")
    v = np.array([int(tint[i : i + 2], 16) / 255 for i in (0, 2, 4)]) if tint else np.ones(3)
    v = np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)
    return v, NAMES.index(name) + 16 * own + 32 * free, LAYERS[name]


class Part:
    def __init__(self, seed=1):
        self.verts, self.faces, self.uvs, self.paint, self.smooth = [], [], [], [], []
        self.rng = np.random.default_rng(seed)

    def add(self, verts, faces, material, smooth=False, at=(0, 0, 0), uv=None, along=None, **angles):
        """uv: metres for every corner of every face. Without it the grain runs along the longest side."""
        verts = np.asarray(verts, float)
        tint, code, metres = read(material)
        if uv is None:
            g = int(np.argmax(np.ptp(verts, axis=0))) if along is None else along
            off = self.rng.random(2) * metres
            uv = []
            for f in faces:
                p = verts[list(f)]
                n = np.abs(np.cross(p[1] - p[0], p[2] - p[0]) + (np.cross(p[2] - p[0], p[3] - p[0]) if len(f) > 3 else 0))
                k = int(np.argmax(n))
                a = g if k != g else (g + 1) % 3
                b = 3 - k - a
                uv.append(p[:, [a, b]] * [1, -1 if b == 1 else 1] + off)
        base = len(self.verts)
        self.verts += [tuple(v) for v in turn(verts, **angles) + np.asarray(at, float)]
        for f, q in zip(faces, uv):
            self.faces.append([base + i for i in f])
            self.uvs.append(np.asarray(q) / metres)
            self.paint.append((*tint, code))
            self.smooth.append(smooth)
        return self

    def join(self, other, at=(0, 0, 0), scale=1.0, **angles):
        base = len(self.verts)
        self.verts += [tuple(v) for v in turn(np.array(other.verts) * scale, **angles) + np.asarray(at, float)]
        self.faces += [[base + i for i in f] for f in other.faces]
        self.uvs += other.uvs
        self.paint += other.paint
        self.smooth += other.smooth
        return self

    def box(self, at, size, material, top=1.0, cuts=(1, 1, 1), along=None, **angles):
        """at: the middle. top: how much narrower the top is. cuts: split long sides so shade can change along them."""
        size = np.array(size, float)
        v, f = [], []
        for k in range(3):
            a, b = (k + 1) % 3, (k + 2) % 3
            na, nb = cuts[a], cuts[b]
            for side in (-1, 1):
                base = len(v)
                for j in range(nb + 1):
                    for i in range(na + 1):
                        p = np.zeros(3)
                        p[k], p[a], p[b] = side, i / na * 2 - 1, j / nb * 2 - 1
                        p = p * size / 2
                        if p[1] > 0:
                            p[[0, 2]] *= top
                        v.append(p)
                for j in range(nb):
                    for i in range(na):
                        q = [base + j * (na + 1) + i, base + j * (na + 1) + i + 1, base + (j + 1) * (na + 1) + i + 1, base + (j + 1) * (na + 1) + i]
                        f.append(q if side > 0 else q[::-1])
        return self.add(v, f, material, at=at, along=along, **angles)

    def beam(self, a, b, wide, high, material, up=UP, cuts=1):
        """A squared timber or bar from a to b."""
        a, b = np.array(a, float), np.array(b, float)
        y = norm(b - a)
        x = np.cross(y, up)
        x = norm(x if np.linalg.norm(x) > 0.01 else np.cross(y, [1, 0, 0]))
        z = np.cross(x, y)
        n = cuts + 1
        ring = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        v = [a + (b - a) * i / cuts + x * s * wide / 2 + z * t * high / 2 for i in range(n) for s, t in ring]
        long = np.linalg.norm(b - a)
        off = self.rng.random(2) * 2
        f, uv = [], []
        for i in range(cuts):
            for k in range(4):
                w = wide if k % 2 == 0 else high
                f.append((4 * i + k, 4 * i + (k + 1) % 4, 4 * i + 4 + (k + 1) % 4, 4 * i + 4 + k))
                u0, u1, v0 = long * i / cuts, long * (i + 1) / cuts, k * 0.37
                uv.append(np.array([(u0, v0), (u0, v0 + w), (u1, v0 + w), (u1, v0)]) + off)
        end = np.array([(0, 0), (wide, 0), (wide, high), (0, high)])
        f += [(3, 2, 1, 0), tuple(4 * cuts + k for k in range(4))]
        return self.add(v, f, material, uv=uv + [end[::-1], end])

    def tube(self, a, b, r, material, r2=None, sides=8, caps=True, smooth=True, cuts=1):
        a, b = np.array(a, float), np.array(b, float)
        axis = norm(b - a)
        side = norm(np.cross(axis, [0, 0, 1] if abs(axis[2]) < 0.9 else [1, 0, 0]))
        up = np.cross(axis, side)
        ring = [side * np.cos(t) + up * np.sin(t) for t in np.arange(sides) * 2 * np.pi / sides]
        r2 = r if r2 is None else r2
        long = np.linalg.norm(b - a)
        v = [a + (b - a) * i / cuts + q * (r + (r2 - r) * i / cuts) for i in range(cuts + 1) for q in ring]
        off = self.rng.random(2) * 2
        f, uv = [], []
        step = 2 * np.pi * max(r, r2) / sides
        for i in range(cuts):
            for k in range(sides):
                f.append((i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k))
                u0, u1 = long * i / cuts, long * (i + 1) / cuts
                uv.append(np.array([(u0, k * step), (u0, k * step + step), (u1, k * step + step), (u1, k * step)]) + off)
        self.add(v, f, material, smooth, uv=uv)
        if caps:
            for start, rad, flip in ((0, r, True), (cuts * sides, r2, False)):
                t = np.arange(sides) * 2 * np.pi / sides
                q = np.column_stack([np.cos(t), np.sin(t)]) * rad
                order = list(range(sides))[::-1] if flip else list(range(sides))
                self.add(v[start : start + sides], [tuple(order)], material, uv=[q[order]])
        return self

    def path(self, points, r, material, sides=6):
        """A bent pipe or rope."""
        p = np.array(points, float)
        way = np.gradient(p, axis=0)
        v, side = [], None
        for q, w in zip(p, way):
            w = norm(w)
            side = norm(np.cross(w, [0.1, 0.2, 1]) if side is None else side - w * side.dot(w))
            up = np.cross(w, side)
            v += [q + (side * np.cos(t) + up * np.sin(t)) * r for t in np.arange(sides) * 2 * np.pi / sides]
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        step = 2 * np.pi * r / sides
        f, uv = [], []
        for i in range(len(p) - 1):
            for k in range(sides):
                f.append((i * sides + k, i * sides + (k + 1) % sides, (i + 1) * sides + (k + 1) % sides, (i + 1) * sides + k))
                uv.append([(far[i], k * step), (far[i], k * step + step), (far[i + 1], k * step + step), (far[i + 1], k * step)])
        ends = [tuple(range(sides))[::-1], tuple(range(len(v) - sides, len(v)))]
        return self.add(v, f + ends, material, True, uv=uv + [np.zeros((sides, 2))] * 2)

    def skin(self, rows, material, closed=False, smooth=True, flip=False, scale=1.0):
        """A sheet through rows of points. material: one, or one for each strip between two rows."""
        rows = np.array(rows, float)
        n, m = rows.shape[:2]
        u = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rows, axis=1), axis=2).mean(0))]) * scale
        w = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rows, axis=0), axis=2).mean(1))]) * scale
        last = u[-1] + np.linalg.norm(rows[:, 0] - rows[:, -1], axis=1).mean() * scale
        for i in range(n - 1):
            f, uv = [], []
            for k in range(m if closed else m - 1):
                j = (k + 1) % m
                q = [i * m + k, i * m + j, i * m + m + j, i * m + m + k]
                u1 = u[k + 1] if k + 1 < m else last
                t = [(u[k], -w[i]), (u1, -w[i]), (u1, -w[i + 1]), (u[k], -w[i + 1])]
                f.append(q[::-1] if flip else q)
                uv.append(t[::-1] if flip else t)
            base = i * m
            strip = material if isinstance(material, str) else material[i]
            if strip:
                self.add(rows[i : i + 2].reshape(-1, 3), [[a - base for a in q] for q in f], strip, smooth, uv=uv)
        return self

    def ball(self, at, size, material, rings=6, sides=10, half=False, lumps=0.0):
        size = np.broadcast_to(size, 3)
        low = 0 if half else -np.pi / 2
        rows = []
        for e in np.linspace(low, np.pi / 2 - 0.02, rings + 1):
            wob = 1 + self.rng.normal(0, lumps, sides) if lumps else np.ones(sides)
            t = -np.arange(sides) * 2 * np.pi / sides
            rows.append(np.column_stack([np.cos(e) * np.cos(t) * size[0] * wob, np.full(sides, np.sin(e)) * size[1], np.cos(e) * np.sin(t) * size[2] * wob]) + np.array(at))
        return self.skin(rows, material, closed=True)

    def drift(self, at, size, thick, material="snow", step=0.7, sag=0.0, seed=1, round_=0.35, **angles):
        """Settled snow on a slab: full in the middle, rolled over at the edges. at: middle of the underside."""
        w, d = size
        rng = np.random.default_rng(seed)
        nx, nz = max(3, int(np.ceil(w / step))), max(3, int(np.ceil(d / step)))

        def cut(n, long):
            inner = np.linspace(-1, 1, n + 1) * (long / 2 - round_)
            return np.concatenate([[-long / 2 - 0.02, -long / 2 + round_ * 0.25], inner, [long / 2 - round_ * 0.25, long / 2 + 0.02]])

        xs, zs = cut(nx, w), cut(nz, d)
        phase = rng.random(6) * 6.28
        rows = []
        for z in zs:
            row = []
            for x in xs:
                e = min(w / 2 + 0.02 - abs(x), d / 2 + 0.02 - abs(z), round_) / round_
                lump = 1 + 0.16 * np.sin(x * 0.9 + phase[0]) * np.sin(z * 1.1 + phase[1]) + 0.10 * np.sin(x * 2.3 + phase[2] + z) + rng.normal(0, 0.03)
                y = thick * np.sqrt(max(0, 1 - (1 - e) ** 2)) * (lump if e > 0.9 else 1)
                row.append((x, y - (sag if e < 0.05 else 0), z))
            rows.append(row)
        rows = np.array(rows)
        flat = turn(rows.reshape(-1, 3), **angles) + np.asarray(at, float)
        return self.skin(flat.reshape(rows.shape), material, flip=True)

    # --- Shade ---------------------------------------------------------------------------------

    def light(self, rays=40, far=7.0, ground=None):
        """For every corner of every face: how open it is to light, and whether snow can fall on it."""
        from mathutils.bvhtree import BVHTree

        v = np.array(self.verts)
        tree = BVHTree.FromPolygons([tuple(p) for p in v], self.faces, epsilon=0.0)
        k = np.arange(rays) + 0.5
        z, a = np.sqrt(1 - k / rays), np.pi * (1 + 5**0.5) * k  # even over the half sphere, weighted to its top
        r = np.sqrt(k / rays)
        local = np.column_stack([r * np.cos(a), r * np.sin(a), z])
        falls = [norm(q) for q in ((0, 1, 0), (0.35, 1, 0), (-0.35, 1, 0), (0, 1, 0.35), (0, 1, -0.35))]
        out = []
        for f in self.faces:
            p = v[f]
            n = norm(np.cross(p[1] - p[0], p[2] - p[0]) + (np.cross(p[2] - p[0], p[3] - p[0]) if len(f) > 3 else 0))
            side = norm(np.cross(n, [0, 0, 1] if abs(n[2]) < 0.9 else [1, 0, 0]))
            dirs = local @ np.array([side, np.cross(n, side), n])
            middle = p.mean(0)
            each = []
            for q in p:
                start = q + (middle - q) * 0.12 + n * 0.02
                open_ = 0.0
                for d in dirs:
                    hit = tree.ray_cast(start, d, far)
                    if hit[0] is None:
                        open_ += 1.0
                    else:
                        open_ += min(1.0, hit[3] / far) ** 0.7
                sky = 0.0
                if n[1] > 0.15:
                    sky = sum(tree.ray_cast(start, d, 60.0)[0] is None for d in falls) / len(falls)
                each.append((open_ / rays, sky))
            out.append(each)
        self.shade = out
        return self

    def to_blender(self, name, bpy):
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(x, -z, y) for x, y, z in self.verts], [], self.faces)
        count = [len(f) for f in self.faces]
        paint = np.repeat(np.array(self.paint), count, axis=0)
        paint[:, 3] = (paint[:, 3] * 4 + 2) / 255
        mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER").data.foreach_set("color", paint.astype("f").ravel())
        first = mesh.uv_layers.new(name="UVMap")
        uv = np.concatenate(self.uvs)
        first.data.foreach_set("uv", np.column_stack([uv[:, 0], 1 - uv[:, 1]]).astype("f").ravel())
        second = mesh.uv_layers.new(name="Shade")
        s = np.concatenate([np.array(q) for q in self.shade])
        second.data.foreach_set("uv", np.column_stack([s[:, 0], 1 - s[:, 1]]).astype("f").ravel())
        mesh.polygons.foreach_set("use_smooth", self.smooth)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        return obj
