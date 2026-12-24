"""Cliffs and boulders for the game, from real ones that Poly Haven photographed and measured (CC0).

    python tools/world/make_cliffs.py

Each cliff has hundreds of thousands of triangles. The game gets a few hundred, and a picture (cliffs.png)
that remembers which way every bit of stone faced, how deep the cracks are and how light the stone is.
Writes rocks.glb and cliffs.png. The scans stay in .tools/scans and are checked against their fingerprints.
"""
import hashlib
import json
import tempfile
import urllib.request
from pathlib import Path

import bpy  # makes bmesh and mathutils available
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter
from scipy.spatial import cKDTree

OUT = Path(__file__).parents[2] / "game/mountain/world"
CACHE = Path(__file__).parents[2] / ".tools/scans/models"
HOME = "https://api.polyhaven.com/files/"
# Name, which share of its width to use, how many metres wide it becomes, and how much it is stretched upwards.
WALLS = [
    ("mountainside", (0.0, 1.0), 25.0, 1.05),
    ("rock_face_01", (0.0, 1.0), 25.0, 1.05),
    ("rock_face_02", (0.0, 1.0), 23.0, 1.0),
    ("namaqualand_cliff_02", (0.0, 0.52), 27.0, 1.25),
    ("namaqualand_cliff_02", (0.48, 1.0), 27.0, 1.25),
    ("namaqualand_cliff_01", (0.0, 1.0), 26.0, 1.3),
]
BOULDERS = ["namaqualand_boulder_03", "namaqualand_boulder_04", "namaqualand_boulder_02", "namaqualand_boulder_05"]
BOOK = Path(__file__).parent / "scans.json"
FINGERPRINTS = json.loads(BOOK.read_text()) if BOOK.exists() else {}
NEAR, FAR, SMALL = 700, 200, 130  # triangles
CELL = 768  # pixels for each cliff in cliffs.png, three in a row
TILT = np.radians(35)  # the picture is taken from above, as the player sees it


def fetch(name):
    """The scan's folder, downloaded once."""
    folder = CACHE / name
    if not (folder / f"{name}.gltf").exists():
        ask = lambda url: urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "asset-fetch"})).read()
        files = json.loads(ask(HOME + name))["gltf"]["1k"]["gltf"]
        for path, f in [*files["include"].items(), (f"{name}.gltf", files)]:
            data = ask(f["url"])
            assert ".." not in path and hashlib.md5(data).hexdigest() == f["md5"], path
            (folder / path).parent.mkdir(parents=True, exist_ok=True)
            (folder / path).write_bytes(data)
    whole = hashlib.sha256(b"".join(p.read_bytes() for p in sorted(folder.rglob("*")) if p.is_file())).hexdigest()
    assert FINGERPRINTS.get(name, whole) == whole, f"{name} is not the scan this was made with"
    FINGERPRINTS[name] = whole
    return folder / f"{name}.gltf"


def load(name):
    """The scan as one welded object, in the game's axes: x right, y up, z towards the viewer."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(fetch(name)))
    parts = [o for o in set(bpy.data.objects) - before if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = parts[0]
    turn = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))
    o.data.transform(turn @ o.matrix_world)
    o.parent, o.matrix_world = None, Matrix()
    weld(o, 0.0004)
    return o


def weld(o, reach):
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("weld", "WELD")
    m.merge_threshold = reach
    bpy.ops.object.modifier_apply(modifier="weld")


def points(o):
    p = np.empty(len(o.data.vertices) * 3, "f")
    o.data.vertices.foreach_get("co", p)
    return p.reshape(-1, 3).astype(float)


def set_points(o, p):
    o.data.vertices.foreach_set("co", np.asarray(p, "f").ravel())
    o.data.update()


def rim(o):
    """Edges with a face on one side only."""
    use, edges = {}, o.data.edges
    count = np.zeros(len(edges), int)
    loops = np.empty(len(o.data.loops), int)
    o.data.loops.foreach_get("edge_index", loops)
    np.add.at(count, loops, 1)
    ends = np.empty(len(edges) * 2, int)
    edges.foreach_get("vertices", ends)
    return ends.reshape(-1, 2)[count == 1]


def upright(o):
    """Turn a leaning rock face so it stands straight and looks at the viewer."""
    n, a = np.empty(len(o.data.polygons) * 3, "f"), np.empty(len(o.data.polygons), "f")
    o.data.polygons.foreach_get("normal", n)
    o.data.polygons.foreach_get("area", a)
    face = (n.reshape(-1, 3) * a[:, None]).sum(0)
    return Vector(face).rotation_difference(Vector((0, 0, 1))).to_matrix()


def wall(name, part, wide, taller):
    o = load(name)
    p = points(o) @ np.array(upright(o)).T
    low, high = np.percentile(p[:, 0], [0.5, 99.5])
    keep = (p[:, 0] > low + (high - low) * part[0]) & (p[:, 0] < low + (high - low) * part[1])
    if part != (0.0, 1.0):
        set_points(o, p)
        cut = bmesh.new()
        cut.from_mesh(o.data)
        cut.verts.ensure_lookup_table()
        bmesh.ops.delete(cut, geom=[cut.verts[i] for i in np.flatnonzero(~keep)], context="VERTS")
        cut.to_mesh(o.data)
        cut.free()
        p = points(o)
    size = wide / np.ptp(p[:, 0])
    p = p * [size, size * taller, size]
    p[:, 0] -= (p[:, 0].min() + p[:, 0].max()) / 2
    p[:, 1] += 11.5 - (p[:, 1].min() + p[:, 1].max()) / 2
    # Its rim sinks into the hill, so that pieces join without gaps.
    edge = p[np.unique(rim(o))]
    away = cKDTree(edge[:, :2]).query(p[:, :2])[0]
    inner = np.clip(away / 6.0, 0, 1)
    inner = inner * inner * (3 - 2 * inner)
    depth = p[:, 2] - np.percentile(p[:, 2], 30)
    p[:, 2] = -2.0 + (np.clip(depth, -4, 9) + 3.4) * inner
    set_points(o, p)
    return o


def light_copy(o, name, triangles):
    """The same shape with few triangles, and a skirt that runs back into the hill."""
    c = bpy.data.objects.new(name, o.data.copy())
    bpy.context.scene.collection.objects.link(c)
    bpy.context.view_layer.objects.active = c
    c.data.materials.clear()
    m = c.modifiers.new("few", "DECIMATE")
    count = sum(len(f.vertices) - 2 for f in c.data.polygons)
    m.ratio = triangles / count
    bpy.ops.object.modifier_apply(modifier="few")
    return c


def triangles_of(o):
    o.data.calc_loop_triangles()
    t = np.empty(len(o.data.loop_triangles) * 3, int)
    o.data.loop_triangles.foreach_get("vertices", t)
    return t.reshape(-1, 3)


def with_skirt(p, tri, edges):
    """Every open edge gets a strip going 5 m back and a little outwards."""
    where = {v: len(p) + i for i, v in enumerate(np.unique(edges))}
    rim_points = p[list(where)]
    out = rim_points - [0, 11.5, 0]
    out[:, 2] = 0
    out /= np.maximum(np.linalg.norm(out, axis=1), 1e-6)[:, None]
    p = np.vstack([p, rim_points + out * 1.5 - [0, 0, 5.0]])
    faces = [f for a, b in edges for f in ((a, b, where[b]), (a, where[b], where[a]))]
    return p, np.vstack([tri, faces])


def normals_of(p, tri):
    n = np.cross(p[tri[:, 1]] - p[tri[:, 0]], p[tri[:, 2]] - p[tri[:, 0]])
    out = np.zeros_like(p)
    for k in range(3):
        np.add.at(out, tri[:, k], n)
    return out / np.maximum(np.linalg.norm(out, axis=1), 1e-9)[:, None]


UP = np.array([0, np.cos(TILT), -np.sin(TILT)])  # up in the picture
VIEW = np.array([0, np.sin(TILT), np.cos(TILT)])  # towards the camera


def on_picture(p, frame):
    """Where in its square of cliffs.png a point is, 0..1, from the top left."""
    middle, side = frame
    return np.stack([p[:, 0] / side + 0.5, 0.5 - (p @ UP - middle) / side], 1)


def photograph(o, frame, what):
    """A picture of the whole scan, seen from the front and above, without any light on it."""
    middle, side = frame
    scene = bpy.context.scene
    for slot in o.material_slots:
        tree = slot.material.node_tree
        principled = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
        end = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
        glow = tree.nodes.get("glow") or tree.nodes.new("ShaderNodeEmission")
        glow.name = "glow"
        if what == "colour":
            source = principled.inputs["Base Color"].links[0].from_socket
            tree.links.new(source, glow.inputs["Color"])
        elif what == "facing":
            half = tree.nodes.new("ShaderNodeVectorMath")
            half.operation = "MULTIPLY_ADD"
            half.inputs[1].default_value = half.inputs[2].default_value = (0.5, 0.5, 0.5)
            tree.links.new(principled.inputs["Normal"].links[0].from_socket, half.inputs[0])
            tree.links.new(half.outputs[0], glow.inputs["Color"])
        else:
            sky = tree.nodes.new("ShaderNodeAmbientOcclusion")
            sky.inputs["Distance"].default_value = 5.0
            sky.samples = 8
            tree.links.new(sky.outputs["AO"], glow.inputs["Color"])
        tree.links.new(glow.outputs[0], end.inputs["Surface"])
    data = bpy.data.cameras.get("eye") or bpy.data.cameras.new("eye")
    data.type, data.ortho_scale, data.clip_end = "ORTHO", side, 400
    eye = bpy.data.objects.get("eye") or bpy.data.objects.new("eye", data)
    if eye.name not in scene.collection.objects:
        scene.collection.objects.link(eye)
    at = UP * middle + VIEW * 100
    eye.matrix_world = Matrix(((1, UP[0], VIEW[0], at[0]), (0, UP[1], VIEW[1], at[1]), (0, UP[2], VIEW[2], at[2]), (0, 0, 0, 1)))
    scene.camera = eye
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 16 if what == "open" else 8
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 0
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = CELL
    scene.view_settings.view_transform = "Raw"
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.render.image_settings.color_depth = "32"
    with tempfile.TemporaryDirectory() as folder:
        scene.render.filepath = folder + "/p.exr"
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(folder + "/p.exr")
        image.colorspace_settings.name = "Non-Color"
        out = np.empty(CELL * CELL * 4, "f")
        image.pixels.foreach_get(out)
        bpy.data.images.remove(image)
    out = out.reshape(CELL, CELL, 4)[::-1]
    solid = out[..., 3] > 0.98
    near = distance_transform_edt(~solid, return_distances=False, return_indices=True)
    return out[..., :3][tuple(near)]


def picture(o, frame):
    """Red, green: which way the stone faces, seen from the camera. Blue: open sky. Alpha: light or dark stone."""
    n = photograph(o, frame, "facing") * 2 - 1
    n /= np.maximum(np.linalg.norm(n, axis=-1), 1e-6)[..., None]
    grey = photograph(o, frame, "colour") @ [0.3, 0.6, 0.1]
    grey = np.sqrt(np.clip(grey, 0, 1))
    grey = grey - 0.75 * gaussian_filter(grey, 90, mode="nearest")
    grey = 0.5 + (grey - grey.mean()) / max(grey.std(), 1e-6) * 0.17
    sky = photograph(o, frame, "open")[..., 0]
    return np.clip(np.stack([n[..., 0] * 0.5 + 0.5, (n @ UP) * 0.5 + 0.5, sky, grey], -1), 0, 1)


def shade(p, n, tri, reach):
    """How much open sky each corner sees, 0..1."""
    tree = BVHTree.FromPolygons(p.tolist(), tri.tolist())
    ways = np.random.default_rng(1).normal(size=(40, 3))
    ways /= np.linalg.norm(ways, axis=1)[:, None]
    out = np.ones(len(p))
    for i in range(len(p)):
        up = ways * np.sign(ways @ n[i])[:, None] + n[i] * 0.35
        out[i] = np.mean([tree.ray_cast(Vector(p[i] + n[i] * 0.03), Vector(w), reach)[0] is None for w in up])
    return out


def add(name, p, n, tri, uv, rgb):
    """A finished model. rgb: open sky, then 1 if cliffs.png belongs to it."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([(q[0], -q[2], q[1]) for q in p], [], tri.tolist())
    mesh.uv_layers.new(name="UV").data.foreach_set("uv", (uv[tri.ravel()] * [1, -1] + [0, 1]).astype("f").ravel())
    tone = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    tone.data.foreach_set("color", np.column_stack([rgb, np.ones(len(p))]).astype("f").ravel())
    mesh.normals_split_custom_set_from_vertices([(q[0], -q[2], q[1]) for q in n])
    o = bpy.data.objects.new(name, mesh)
    o.hide_render = True  # not in the photographs of the others
    bpy.context.scene.collection.objects.link(o)
    print(f"{name}: {len(tri)} triangles {p.min(0).round(1)} {p.max(0).round(1)}", flush=True)
    return o


def make_wall(k, sheet):
    o = wall(*WALLS[k])
    p = points(o)
    v = p @ UP
    frame = ((v.min() + v.max()) / 2, max(np.ptp(v), np.ptp(p[:, 0])) * 1.02)
    row, col = divmod(k, 3)
    sheet[row * CELL:(row + 1) * CELL, col * CELL:(col + 1) * CELL] = picture(o, frame)
    made = []
    for name, count in ((f"cliff_{k}", NEAR), (f"cliff_far_{k}", FAR)):
        c = light_copy(o, name + "_", count)
        q, tri = points(c), triangles_of(c)
        edges = rim(c)
        ordered = {(a, b) for t in tri for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))}
        edges = np.array([(b, a) if (a, b) in ordered else (a, b) for a, b in edges])
        q, tri = with_skirt(q, tri, edges)
        uv = np.clip(on_picture(q, frame), 0.004, 0.996)
        uv = (uv + [col, row]) / [3, 2]
        made.append(add(name, q, normals_of(q, tri), tri, uv, np.tile([1.0, 1.0, 0.0], (len(q), 1))))
        bpy.data.objects.remove(c)
    bpy.data.objects.remove(o)
    return made


def make_boulder(k):
    o = load(BOULDERS[k])
    c = light_copy(o, f"b{k}", SMALL)
    p, tri = points(c), triangles_of(c)
    middle = (p.min(0) + p.max(0)) / 2
    p = (p - middle) * 2.2 / np.ptp(p, axis=0)[[0, 2]].max()
    p[:, 1] = p[:, 1] * 1.1 + 0.05
    n = normals_of(p, tri)
    light = shade(p, n, tri, 0.9)
    bpy.data.objects.remove(c)
    bpy.data.objects.remove(o)
    return [add(f"rock_{k}", p, n, tri, np.full((len(p), 2), 0.5), np.column_stack([light, 0 * light, 0 * light]))]


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.world = bpy.data.worlds.new("none")
    sheet = np.zeros((2 * CELL, 3 * CELL, 4))
    made = [o for k in range(len(WALLS)) for o in make_wall(k, sheet)]
    made += [o for k in range(len(BOULDERS)) for o in make_boulder(k)]
    Image.fromarray(np.round(sheet * 255).astype("uint8")).save(OUT / "cliffs.png", optimize=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "rocks.glb"), export_format="GLB", export_materials="NONE", use_selection=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_yup=True)
    BOOK.write_text(json.dumps(FINGERPRINTS, indent=1, sort_keys=True) + "\n")


if __name__ == "__main__":
    main()
