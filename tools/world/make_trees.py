"""Grow snow-laden firs: photograph real needle branches, then build trees from the pictures.

    python tools/world/make_trees.py              all of it
    python tools/world/make_trees.py --branches   the branch pictures only

Writes game/mountain/world/: branches.png and branches_n.png (branch pictures), trees.glb (near trees),
and firs.png and firs_n.png (whole trees seen from 32 directions, for everything further away).
"""
import sys
import tempfile
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector
from PIL import Image

import studio

OUT = Path(__file__).parents[2] / "game/mountain/world"
TMP = Path(tempfile.mkdtemp())
CELL = (512, 256)  # one branch picture
KINDS = 8
DROOP = 0.20
# name: height, widest radius, rings of branches, branches a ring, snow (0..1), seed
TREES = {
    "fir_0": (8.6, 2.20, 21, 6, 0.95, 1),
    "fir_1": (7.4, 2.05, 18, 6, 0.75, 2),
    "fir_2": (6.0, 1.60, 15, 5, 1.0, 3),
}
VIEWS, PITCHES = 8, (6.0, 27.0, 48.0, 72.0)
FRAME = (128, 192)
NEEDLE_DARK, NEEDLE_LIGHT = np.array([0.012, 0.030, 0.020]), np.array([0.055, 0.095, 0.060])
SNOWY = 0.42  # how bright a spot must be to count as snow
FROST, SNOW, BARK = np.array([0.50, 0.58, 0.64]), np.array([0.86, 0.90, 0.95]), np.array([0.055, 0.038, 0.028])


def branch(seed, snow, material):
    """One branch, 1 long and up to 0.5 wide, growing along +x and bending down."""
    rng = np.random.default_rng(seed)
    bend = lambda p: np.array([p[0], p[1], p[2] - DROOP * p[0] ** 2])
    twigs = [(np.zeros(3), np.array([1.0, 0, 0]), 0.98, 0.012)]
    for side in (-1, 1):
        x = 0.05 + rng.uniform(0, 0.03)
        while x < 0.95:
            size = 0.27 * np.sin(np.pi * min(1, 0.22 + x * 0.86)) ** 0.8 * rng.uniform(0.8, 1.12) + 0.035
            a = np.radians(rng.uniform(42, 58))
            way = np.array([np.cos(a), side * np.sin(a), rng.uniform(-0.14, 0.02)])
            start = np.array([x, 0, 0.0])
            twigs.append((start, way, size, 0.006))
            y = 0.35
            while y < 0.9 and size > 0.12:
                for s2 in (-1, 1):
                    a2 = a + s2 * np.radians(rng.uniform(35, 50))
                    twigs.append((start + way * size * y, np.array([np.cos(a2), side * np.sin(a2), rng.uniform(-0.2, 0)]),
                                  size * 0.42 * (1 - y * 0.6), 0.004))
                y += 0.24
            x += rng.uniform(0.050, 0.075)
    verts, faces, colors, lumps = [], [], [], []
    for start, way, size, thick in twigs:
        way = way / np.linalg.norm(way)
        side = np.cross(way, [0, 0, 1])
        side /= np.linalg.norm(side)
        up = np.cross(side, way)
        a, b = bend(start), bend(start + way * size)
        k = len(verts)
        verts += [a + side * thick, a - side * thick, b + side * thick * 0.4, b - side * thick * 0.4]
        faces.append((k, k + 1, k + 3, k + 2))
        colors += [BARK] * 4
        for t in np.arange(0.02, 1.0, 0.0085 / size):
            root = start + way * size * t
            for turn in np.radians([rng.uniform(-30, 10), rng.uniform(70, 110), rng.uniform(170, 210)]):
                out = side * np.cos(turn) + up * np.sin(turn) * 0.8
                needle = (way * rng.uniform(0.7, 1.0) + out) * rng.uniform(0.024, 0.036)
                flat = np.cross(needle, up + side * 0.3)
                flat *= 0.0021 / np.linalg.norm(flat)
                p, q = bend(root), bend(root + needle)
                k = len(verts)
                verts += [p - flat, p + flat, q]
                faces.append((k, k + 1, k + 2))
                tone = NEEDLE_DARK + (NEEDLE_LIGHT - NEEDLE_DARK) * rng.random() ** 1.5
                tip = tone + (FROST - tone) * rng.uniform(0.0, 0.75) * snow
                colors += [tone, tone, tip]
        # Snow lies along the twig in uneven cushions.
        load = snow * rng.uniform(0.7, 1.15)
        t = 0.06
        while t < 1.02:
            if rng.random() < load:
                r = (0.0085 + 0.0115 * rng.random() ** 1.4) * (1.3 if thick > 0.01 else 1.0) * (1.15 - 0.45 * t)
                lumps.append((bend(start + way * size * t) + up * r * 0.6 + side * rng.uniform(-0.004, 0.004), r))
            t += 0.016 / size
    plant = studio.mesh_object(f"branch_{seed}", verts, faces, colors, material)
    if not lumps:
        return [plant]
    ball = [(np.cos(e) * np.cos(a), np.cos(e) * np.sin(a), np.sin(e)) for e in np.linspace(-1.35, 1.35, 5) for a in np.arange(8) * np.pi / 4]
    ball = np.array(ball) * [1.35, 1.35, 0.85]
    quads = [(r * 8 + i, r * 8 + (i + 1) % 8, r * 8 + 8 + (i + 1) % 8, r * 8 + 8 + i) for r in range(4) for i in range(8)]
    quads += [tuple(range(7, -1, -1)), tuple(range(32, 40))]
    v = np.concatenate([p + ball * r for p, r in lumps])
    f = [tuple(i + 40 * k for i in q) for k in range(len(lumps)) for q in quads]
    white = studio.mesh_object(f"snow_{seed}", v, f, np.tile(SNOW, (len(v), 1)))
    # Melt the cushions into one soft cover.
    bpy.context.scene.collection.objects.link(white)
    bpy.context.view_layer.objects.active = white
    remesh = white.modifiers.new("melt", "REMESH")
    remesh.mode, remesh.voxel_size, remesh.use_smooth_shade = "VOXEL", 0.0042, True
    soft = white.modifiers.new("soft", "SMOOTH")
    soft.factor, soft.iterations = 0.5, 3
    done = bpy.data.meshes.new_from_object(white.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(white)
    for old in list(done.color_attributes):
        done.color_attributes.remove(old)
    layer = done.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", np.tile([*SNOW, 1.0], len(done.vertices)).astype("f"))
    done.materials.clear()
    done.materials.append(material)
    return [plant, bpy.data.objects.new(f"snow_{seed}", done)]


def plan(height, radius, rings, each, snow, seed):
    """Where every branch of a tree sits: (transform, which branch picture)."""
    rng = np.random.default_rng(seed)
    out = []
    for i in range(rings):
        t = (i + 0.4) / rings
        y = 0.35 + (height - 0.75) * t**0.92
        reach = radius * ((1 - t) ** 0.80 * 0.95 + 0.07) * (0.78 + 0.22 * min(1, t * 9))
        spin = rng.uniform(0, 2 * np.pi)
        count = each if t < 0.8 else max(3, each - 2)
        for k in range(count):
            a = spin + 2 * np.pi * (k + rng.uniform(-0.22, 0.22)) / count
            size = reach * rng.uniform(0.80, 1.18)
            pitch = np.radians(14 + 16 * (1 - t) - 46 * max(0, t - 0.72) / 0.28 + rng.uniform(-7, 7))
            wide = size * rng.uniform(0.95, 1.2)
            m = Matrix.Translation((0, 0, y + rng.uniform(-0.1, 0.1))) @ Matrix.Rotation(a, 4, "Z")
            m = m @ Matrix.Rotation(pitch, 4, "Y") @ Matrix.Rotation(rng.uniform(-0.2, 0.2), 4, "X")
            out.append((m @ Matrix.Diagonal((size, wide, size, 1)), rng.integers(0, KINDS)))
    # The crown: upright, or it would thin out to nothing below the tip when seen from the side.
    for long, wide in ((1.05, 0.55), (0.26 * height, 0.12 * height)):
        top = Matrix.Translation((0, 0, height + 0.1 - long)) @ Matrix.Rotation(-np.pi / 2, 4, "Y")
        for k in range(3):
            turn = Matrix.Rotation(k * np.pi / 3 + long, 4, "X")
            out.append((top @ turn @ Matrix.Diagonal((long, wide, 0.3, 1)), k))
    return out


def trunk(height, material):
    a = np.arange(7) * 2 * np.pi / 7
    ring = np.stack([np.cos(a), np.sin(a), 0 * a], 1)
    v = np.concatenate([ring * 0.16 + [0, 0, -0.8], ring * 0.03 + [0, 0, height * 0.93]])
    f = [(i, (i + 1) % 7, 7 + (i + 1) % 7, 7 + i) for i in range(7)]
    return studio.mesh_object("trunk", v, f, np.tile(BARK, (14, 1)), material)


def photograph_branches(scene, needles):
    cols, rows = 2, KINDS // 2
    pages = [np.zeros((CELL[1] * rows, CELL[0] * cols, 4)) for _ in range(2)]
    camera = scene.camera
    camera.location, camera.rotation_euler = (0.5, 0, 5), (0, 0, 0)
    for k, parts in enumerate(needles):
        for o in parts:
            scene.collection.objects.link(o)
        for page, look in zip(pages, ("color", "facing")):
            studio.set_look(look)
            picture = studio.shoot(TMP / "b.png", CELL[0] * 2, CELL[1] * 2, 1.0)
            small = np.stack([np.asarray(Image.fromarray((picture[..., c] * picture[..., 3]).astype("f4")).resize(CELL, Image.BOX))
                              for c in range(3)] + [np.asarray(Image.fromarray(picture[..., 3].astype("f4")).resize(CELL, Image.BOX))], -1)
            small[..., :3] /= np.maximum(small[..., 3:], 1e-3)
            r, c = divmod(k, cols)
            page[r * CELL[1] : (r + 1) * CELL[1], c * CELL[0] : (c + 1) * CELL[0]] = studio.spread(small)
        for o in parts:
            scene.collection.objects.unlink(o)
    save("branches.png", dress(pages[0]))
    save("branches_n.png", pages[1][..., :3])


def dress(picture):
    """Fresh snow on the tops of the branches only: dark needles below make a wood stand out.

    This has to be in the picture. Done while drawing, the snow of small, distant trees is lost: their
    points are a mixture of snow and needles, too dark to count as snow."""
    def smooth(a, b, x):
        t = np.clip((x - a) / (b - a), 0, 1)
        return t * t * (3 - 2 * t)

    c = picture[..., :3]
    c = np.where(c <= 0.04045, c / 12.92, ((np.maximum(c, 0) + 0.055) / 1.055) ** 2.4)
    light = c.mean(-1, keepdims=True)
    dark, green = np.array([0.012, 0.028, 0.024]), np.array([0.085, 0.135, 0.115])
    needles = dark + (green - dark) * smooth(0.02, 0.36, light)
    c = needles + (c - needles) * smooth(SNOWY - 0.10, SNOWY + 0.16, light)
    c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
    return np.concatenate([c, picture[..., 3:]], -1)


def save(name, picture):
    Image.fromarray((np.clip(picture, 0, 1) * 255 + 0.5).astype("uint8")).save(OUT / name, optimize=True)


def card_tree(name, size, thin):
    """The same tree from flat pictures. thin: keep only every n-th branch, wider."""
    height, radius, rings, each, snow, seed = size
    places = plan(*size)
    verts, faces, uvs, normals, colors = [], [], [], [], []
    steps = 3 if thin == 1 else 2
    grow = 1.0 if thin == 1 else 1.32
    for i, (m, kind) in enumerate(places):
        if i % thin and i < len(places) - 3:
            continue
        row, col = divmod(int(kind), 2)
        base = len(verts)
        for s in range(steps + 1):
            x = s / steps
            for side in (-1, 1):
                p = Vector((x, side * 0.25 * grow, -DROOP * x * x - (0.05 if side else 0)))
                w = m @ p
                verts.append(w)
                uvs.append(((col + 0.004 + x * 0.992) / 2, 1 - (row + 0.5 - side * 0.494) / (KINDS / 2)))
                # Light the tree as one soft shape instead of many flat cards.
                out = Vector((w.x, w.y, 0)) / max(radius, 0.1)
                normals.append((out * 1.1 + Vector((0, 0, 0.75))).normalized())
                deep = min(1.0, 0.36 + 0.64 * x)
                colors.append((deep, deep, deep, 1.0))
        for s in range(steps):
            a = base + s * 2
            faces.append((a, a + 2, a + 3, a + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    layer = mesh.uv_layers.new(name="UVMap")
    order = np.array([i for f in faces for i in f])
    layer.data.foreach_set("uv", np.array(uvs)[order].astype("f").ravel())
    tone = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    tone.data.foreach_set("color", np.array(colors, "f").ravel())
    mesh.polygons.foreach_set("use_smooth", np.ones(len(faces), bool))
    mesh.normals_split_custom_set_from_vertices([tuple(n) for n in normals])
    return bpy.data.objects.new(name, mesh)


def photograph_trees(scene, needles, material):
    """Every tree from all sides in one go: 8 turns across, 4 heights down."""
    pages = []
    span = 9.6  # metres in the height of one frame
    wide = span * FRAME[0] / FRAME[1]
    names = list(TREES)[:2]
    for name in names:
        made = []
        height = TREES[name][0]
        stem = trunk(height, material)
        for row, pitch in enumerate(PITCHES):
            for col in range(VIEWS):
                turn = Matrix.Rotation(np.radians(pitch), 4, "X") @ Matrix.Rotation(col * 2 * np.pi / VIEWS, 4, "Z")
                at = Matrix.Translation(((col + 0.5 - VIEWS / 2) * wide, 0, (len(PITCHES) / 2 - row - 0.5) * span))
                put = at @ turn @ Matrix.Translation((0, 0, -height / 2))
                for m, kind in plan(*TREES[name]):
                    for part in needles[int(kind)]:
                        o = bpy.data.objects.new("i", part.data)
                        o.matrix_world = put @ m
                        scene.collection.objects.link(o)
                        made.append(o)
                o = bpy.data.objects.new("i", stem.data)
                o.matrix_world = put
                scene.collection.objects.link(o)
                made.append(o)
        camera = scene.camera
        camera.location, camera.rotation_euler = (0, -60, 0), (np.pi / 2, 0, 0)
        shots = []
        for look in ("color", "facing"):
            studio.set_look(look)
            scene.cycles.samples = 10 if look == "color" else 4
            size = (FRAME[0] * VIEWS, FRAME[1] * len(PITCHES))
            big = studio.shoot(TMP / "t.png", size[0] * 2, size[1] * 2, wide * VIEWS)
            a = big[..., 3:]
            small = (big * np.concatenate([a, a, a, np.ones_like(a)], -1)).reshape(size[1], 2, size[0], 2, 4).mean((1, 3))
            small[..., :3] /= np.maximum(small[..., 3:], 1e-3)
            shots.append(studio.spread(small))
        pages.append(shots)
        for o in made:
            bpy.data.objects.remove(o)
    save("firs.png", dress(np.concatenate([p[0] for p in pages], 0)))
    save("firs_n.png", np.concatenate([p[1] for p in pages], 0)[..., :3])


def main():
    scene = studio.reset(12)
    material = studio.paint(reach=0.05, depth=0.7)
    loads = (0.52, 0.44, 0.34, 0.58, 0.24, 0.48, 0.38, 0.64)
    needles = [branch(10 + k, loads[k], material) for k in range(KINDS)]
    photograph_branches(scene, needles)
    if "--branches" in sys.argv:
        return
    for node in material.node_tree.nodes:
        if node.type == "AMBIENT_OCCLUSION":
            node.inputs["Distance"].default_value = 0.8
    scene.cycles.samples = 12
    photograph_trees(scene, needles, material)
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for name, size in TREES.items():
        for level, thin in enumerate((1, 2)):
            scene.collection.objects.link(card_tree(f"{name}_{level}", size, thin))
    bpy.ops.export_scene.gltf(filepath=str(OUT / "trees.glb"), export_format="GLB", export_materials="NONE",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_yup=True)
    print({o.name: len(o.data.polygons) * 2 for o in bpy.data.objects})


if __name__ == "__main__":
    main()
