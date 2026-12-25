"""Paints the opening picture: a huge mountain before sunrise, and the same one in the first light.

    .venv/bin/python tools/world/make_opening.py [quick]

The page around the browser version and the loading scene of the apps fade from one to the other while
everything loads. Writes both pictures, a tiny blurred one that fits into the page itself, another one
for the moment before an app can draw anything, and the line the skier draws. The mountain here is its own, made for this picture; it takes about three minutes."""

import base64
import io
import json
import math
import sys
from pathlib import Path

import bpy
import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

from noise import bilinear, erode, fbm, ridged, smoothstep

GAME = Path(__file__).resolve().parents[2] / "game/mountain"
QUICK = "quick" in sys.argv
WIDE, HIGH = 1600, 900
SCALE = 0.4 if QUICK else 1.0
VIEW = 58.0  # degrees from left to right
EYE = np.array([0.0, 0.0, 0.142])  # kilometres
PITCH = 11.5  # degrees up
SEED = 11
HUT = (0.150, 0.50)
#: Where the skier comes down, in dots of the picture: how far right, how far down, how wide the turns are.
WAY = [
    (668, 432, 0), (656, 492, 9), (672, 548, 15), (728, 602, 21), (822, 648, 25), (940, 682, 25),
    (1068, 704, 17), (1160, 713, 7), (1212, 712, 0),
]
#: Low wooded hills that reach into the valley from both sides, one behind the other, with mist between
#: them: which side, how far away, how high, and how far towards the middle.
HILLS = [(-1, 1.45, 0.075, 0.13), (1, 2.0, 0.105, -0.10), (-1, 2.75, 0.15, 0.06), (1, 3.6, 0.21, -0.20)]


def branch(field, x, y, from_, way, long, steep, rng, depth):
    """A sharp ridge that runs down from a point and has smaller ones on both sides, like a feather."""
    points, at, turn = [from_], np.array(from_[:2]), way
    high, drop = from_[2], from_[2] * rng.uniform(0.80, 0.95)
    steps = 7
    for i in range(1, steps + 1):
        turn += rng.normal(0.0, 0.20)
        at = at + np.array([math.cos(turn), math.sin(turn)]) * long / steps
        # Steep near the top, long and flat at the foot, with a tooth here and there.
        low = high - drop * (i / steps) ** 0.62 + rng.uniform(-0.02, 0.07) * high * (i < steps)
        points.append((*at, max(low, 0.0)))
        if depth and i < steps:
            for side in (-1.0, 1.0):
                if rng.random() < 0.85:
                    out = turn + side * rng.uniform(0.7, 1.15)
                    branch(field, x, y, (*at, max(low, 0.05) * 0.97), out, long * rng.uniform(0.28, 0.46), steep, rng, depth - 1)
    for (ax, ay, ah), (bx, by, bh) in zip(points[:-1], points[1:]):
        reach = max(ah, bh) / steep * 2.6 + 0.2
        cols = np.flatnonzero((x[0] > min(ax, bx) - reach) & (x[0] < max(ax, bx) + reach))
        rows = np.flatnonzero((y[:, 0] > min(ay, by) - reach) & (y[:, 0] < max(ay, by) + reach))
        if not len(cols) or not len(rows):
            continue
        here = np.s_[rows[0] : rows[-1] + 1, cols[0] : cols[-1] + 1]
        px, py = field["x"][here] - ax, field["y"][here] - ay
        ux, uy = bx - ax, by - ay
        t = np.clip((px * ux + py * uy) / (ux * ux + uy * uy + 1e-9), 0.0, 1.0)
        away = np.hypot(px - t * ux, py - t * uy)
        tall = np.maximum(ah + (bh - ah) * t, 1e-3)
        field["h"][here] = np.maximum(field["h"][here], tall * (np.exp(-away * steep / tall) - END) / (1.0 - END))


def raise_mountains():
    """Heights on a square grid, in kilometres: ridges first, then crags, then what the rain takes away."""
    cell = 0.022 if QUICK else 0.0125
    x, y = np.meshgrid(np.arange(-11.0, 11.0, cell), np.arange(0.4, 18.0, cell))
    bend = 0.16
    field = {
        "x": x + bend * fbm(x / 1.1, y / 1.1, 11, 5),
        "y": y + bend * fbm(x / 1.1, y / 1.1, 21, 5),
        "h": np.zeros_like(x),
    }
    rng = np.random.default_rng(SEED)
    for at, high, long, steep, turns in [
        ((0.42, 9.3), 2.55, 4.5, 1.35, (-2.75, -2.15, -1.5, 2.9)),  # the giant, with ridges to the left and towards us
        ((0.42, 9.3), 2.35, 3.2, 1.9, (-0.72, 0.5)),
        ((-3.9, 11.4), 1.95, 3.0, 1.3, (-2.2, -1.2, -0.2, 1.5)),
        ((4.2, 11.2), 2.15, 3.2, 1.35, (-2.7, -1.7, -0.8, 1.2)),
        ((-6.4, 8.6), 1.5, 2.8, 1.1, (-2.0, -0.9, 0.3, 2.0)),
        ((6.6, 8.4), 1.65, 2.8, 1.1, (-2.4, -1.4, 2.8, 0.8)),
        ((-1.6, 15.8), 2.7, 3.4, 1.3, (-2.3, -1.2, 0.0)),
        ((2.6, 16.2), 2.9, 3.4, 1.3, (-2.3, -1.3, 0.1)),
        ((-7.6, 14.6), 2.5, 3.6, 1.2, (-2.0, -1.0, 0.2)),
        ((8.2, 14.6), 2.7, 3.6, 1.2, (-2.2, -1.2, 3.0)),
    ]:
        for turn in turns:
            branch(field, x, y, (*at, high), turn, long * rng.uniform(0.85, 1.1), steep, rng, 2)
    # Its top is a horn that leans to the right: long and stepped on one side, a wall on the other.
    dx, dy = field["x"] - 0.50, field["y"] - 9.3
    away = np.hypot(dx, dy)
    fall = 1.35 + 2.5 * smoothstep(-0.25, 0.75, dx / (away + 1e-6))
    field["h"] = np.maximum(field["h"], 3.45 * (np.exp(-away * fall / 3.45) - END) / (1.0 - END))
    high = field["h"]
    rise = smoothstep(0.02, 0.7, high)
    high = high * (0.90 + 0.22 * ridged(field["x"] / 1.3, field["y"] / 1.3, 31, 5))
    high = high + rise * (0.20 * ridged(field["x"] / 0.55, field["y"] / 0.55, 41, 6) - 0.10)
    high = high + (0.05 + 0.02 * rise) * fbm(x / 0.7, y / 0.7, 51, 6) + 0.03
    return x, y, erode(high, cell, 60000 if QUICK else 320000, 55, 4, 0.55, 8), cell


END = math.exp(-2.6)  # a mountain ends here instead of getting flatter for ever
FAR = {}


def land(x, y):
    """How high it is here: the mountains, and the hill in front with a hollow for the hut."""
    if not FAR:
        gx, gy, FAR["h"], FAR["cell"] = raise_mountains()
        FAR["x"], FAR["y"] = gx[0, 0], gy[0, 0]
    far = bilinear(FAR["h"], (x - FAR["x"]) / FAR["cell"], (y - FAR["y"]) / FAR["cell"])
    valley = 0.05 * fbm(x / 0.9, y / 0.9, 61, 4) + 0.012 * fbm(x / 0.2, y / 0.2, 71, 4)
    height = valley + (far - valley) * smoothstep(1.7, 3.2, y)
    front = np.exp(-(((y - 0.50) / 0.62) ** 2))
    knoll = 0.046 * np.exp(-(((x - HUT[0]) / 0.075) ** 2) - ((y - HUT[1]) / 0.09) ** 2)
    for side, away, high, reach in HILLS:
        across = side * x / np.maximum(y, 0.1) + side * -reach
        long = smoothstep(0.0, 0.42, across) * (1.0 + 0.35 * fbm(x / 0.5, y / 0.5, 31 + int(away * 10), 3))
        height = height + high * long * np.exp(-(((y - away) / (0.17 * away)) ** 2))
    return height + knoll + front * (0.085 + 0.20 * np.abs(x - 0.05) ** 1.15)


def make_ground():
    k = 0.5 if QUICK else 1.0
    t = np.linspace(0.0, 1.0, int(1500 * k)) ** 1.35
    y = 0.05 + 17.0 * t
    side = np.linspace(-1.0, 1.0, int(1700 * k))
    x, y = side[None, :] * (0.25 + y[:, None] * 0.72), np.repeat(y[:, None], len(side), 1)
    z = land(x, y)
    return add_mesh("ground", np.stack([x, y, z], -1))


def add_mesh(name, points):
    rows, cols = points.shape[:2]
    index = np.arange(rows * cols).reshape(rows, cols)
    quads = np.stack([index[:-1, :-1], index[:-1, 1:], index[1:, 1:], index[1:, :-1]], -1).reshape(-1, 4)
    mesh = bpy.data.meshes.new(name)
    mesh.vertices.add(rows * cols)
    mesh.vertices.foreach_set("co", points.reshape(-1).astype(np.float32))
    mesh.loops.add(quads.size)
    mesh.loops.foreach_set("vertex_index", quads.reshape(-1).astype(np.int32))
    mesh.polygons.add(len(quads))
    mesh.polygons.foreach_set("loop_start", np.arange(0, quads.size, 4, dtype=np.int32))
    mesh.update(calc_edges=True)
    mesh.shade_smooth()
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing


def surface(name, color, light=None):
    look = bpy.data.materials.new(name)
    look.use_nodes = True
    base = look.node_tree.nodes["Principled BSDF"]
    base.inputs["Base Color"].default_value = (*color, 1.0)
    base.inputs["Roughness"].default_value = 0.9
    if light:
        base.inputs["Emission Color"].default_value = (*light, 1.0)
        base.inputs["Emission Strength"].default_value = 1.0
    return look


def snow_and_rock():
    """Snow lies where it is not too steep, and in the cracks of what is."""
    look = surface("ground", (0.8, 0.85, 0.92))
    tree = look.node_tree
    nodes, links = tree.nodes, tree.links
    place = nodes.new("ShaderNodeNewGeometry")
    cut = nodes.new("ShaderNodeSeparateXYZ")
    links.new(place.outputs["Normal"], cut.inputs[0])
    where = nodes.new("ShaderNodeVectorMath")
    where.operation = "MULTIPLY"
    where.inputs[1].default_value = (9.0, 9.0, 26.0)
    links.new(place.outputs["Position"], where.inputs[0])
    grain = nodes.new("ShaderNodeTexNoise")
    grain.inputs["Scale"].default_value = 1.6
    grain.inputs["Detail"].default_value = 9.0
    grain.inputs["Roughness"].default_value = 0.68
    links.new(where.outputs[0], grain.inputs["Vector"])
    add = nodes.new("ShaderNodeMath")
    add.operation = "MULTIPLY_ADD"
    add.inputs[1].default_value = 0.55
    links.new(grain.outputs["Fac"], add.inputs[0])
    links.new(cut.outputs["Z"], add.inputs[2])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.865
    ramp.color_ramp.elements[0].color = (0.085, 0.080, 0.088, 1.0)
    ramp.color_ramp.elements[1].position = 0.925
    ramp.color_ramp.elements[1].color = (0.80, 0.85, 0.92, 1.0)
    middle = ramp.color_ramp.elements.new(0.897)
    middle.color = (0.24, 0.23, 0.25, 1.0)
    links.new(add.outputs[0], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return look


def fir(seed):
    """A tree of eight skirts of branches, with snow on them."""
    rng = np.random.default_rng(seed)
    points, faces, snowy = [], [], []
    around = 11
    for i in range(8):
        low, wide = 0.10 + 0.105 * i, 0.20 * (1.0 - i / 8.6)
        ring = len(points)
        for j in range(around):
            turn = math.tau * j / around + i
            out = wide * (1.0 if j % 2 else 0.62) * rng.uniform(0.85, 1.15)
            points.append((math.cos(turn) * out, math.sin(turn) * out, low - out * 0.25 + rng.uniform(-0.01, 0.01)))
        points.append((0.0, 0.0, low + 0.21))
        for j in range(around):
            faces.append((ring + j, ring + (j + 1) % around, ring + around))
            snowy.append(int(rng.random() < 0.42))
    mesh = bpy.data.meshes.new("fir")
    mesh.from_pydata(points, [], faces)
    mesh.materials.append(bpy.data.materials["needles"])
    mesh.materials.append(bpy.data.materials["white"])
    mesh.polygons.foreach_set("material_index", snowy)
    return mesh


def on_picture(x, y, z):
    """Where a place is seen, in dots of the picture."""
    long = WIDE / 2 / math.tan(math.radians(VIEW / 2))
    up, turn = z - EYE[2], math.radians(PITCH)
    deep = y * math.cos(turn) + up * math.sin(turn)
    high = up * math.cos(turn) - y * math.sin(turn)
    return WIDE / 2 + long * x / deep, HIGH / 2 - long * high / deep


def make_woods():
    surface("needles", (0.028, 0.045, 0.050))
    surface("white", (0.72, 0.78, 0.86))
    kinds = [fir(i) for i in range(4)]
    rng = np.random.default_rng(5)
    spots = []
    # A few great ones frame the picture, more at both sides, then thinner woods up the valley.
    for side, y in [(-1, 0.16), (-1, 0.20), (-1, 0.23), (1, 0.21), (1, 0.24)]:
        spots.append((side * y * rng.uniform(0.47, 0.60) + side * 0.004, y))
    for _ in range(190):
        side = -1.0 if rng.random() < 0.55 else 1.0
        y = rng.uniform(0.24, 0.95)
        spots.append((side * (0.12 + 0.20 * y + abs(rng.normal(0.0, 0.16))), y))
    for _ in range(9000 if not QUICK else 4000):
        y = rng.uniform(1.0, 6.2)
        spots.append((rng.uniform(-0.7, 0.7) * y, y))
    for side, away, _, reach in HILLS:
        for _ in range(2200 if not QUICK else 900):
            y = away * (1.0 + rng.normal(0.0, 0.12))
            spots.append((side * (rng.uniform(0.03, 0.75) + side * reach) * y, y))
    x, y = np.array(spots).T
    z = land(x, y)
    on_hill = len(x) - len(HILLS) * (2200 if not QUICK else 900)
    line = np.array(swings()).reshape(-1, 2)
    seen = np.stack(on_picture(x, y, z), axis=-1)
    patch = fbm(x * 0.9 + 5.0, y * 0.9, 90, 3)
    slope = (land(x, y + 0.02) - z) / 0.02
    for i in range(len(x)):
        is_near = y[i] < 1.0
        if not is_near and (patch[i] < (0.02 if i < on_hill else -0.28) + rng.normal(0, 0.10) or z[i] > 0.75 or slope[i] > 0.75):
            continue
        if not is_near and np.min(np.hypot(*(line - seen[i] + (0.0, 8.0)).T)) < 24.0:
            continue  # room for the skier
        if abs(x[i] - HUT[0]) < 0.022 and y[i] < HUT[1] + 0.01:
            continue  # and for the view of the hut
        tree = bpy.data.objects.new("fir", kinds[i % 4])
        size = rng.uniform(0.024, 0.038) if y[i] > 0.24 else rng.uniform(0.034, 0.050)
        tree.location = (x[i], y[i], z[i] - 0.001)
        tree.scale = (size, size, size * rng.uniform(1.0, 1.35))
        tree.rotation_euler = (0.0, 0.0, rng.uniform(0, 6.28))
        bpy.context.scene.collection.objects.link(tree)


def box(name, size, at, turn, look):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=at, rotation=(turn[0], turn[1], turn[2]))
    thing = bpy.context.object
    thing.name, thing.scale = name, size
    thing.data.materials.append(look)
    return thing


def make_hut():
    """Somebody is home: warm windows at the end of the way down."""
    wood, snow = surface("wood", (0.045, 0.028, 0.020)), bpy.data.materials["white"]
    glow = surface("glow", (0.0, 0.0, 0.0), (1.0, 0.50, 0.16))
    glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 2.0
    x, y = HUT
    z = float(land(np.array([x]), np.array([y]))[0])
    unit = 0.001
    hut = bpy.data.objects.new("hut", None)
    bpy.context.scene.collection.objects.link(hut)
    for thing in [
        box("walls", (9 * unit, 7 * unit, 5 * unit), (0, 0, 2.5 * unit), (0, 0, 0), wood),
        box("left", (7.6 * unit, 8.6 * unit, 0.8 * unit), (-2.75 * unit, 0, 6.5 * unit), (0, -0.785, 0), snow),
        box("right", (7.6 * unit, 8.6 * unit, 0.8 * unit), (2.75 * unit, 0, 6.5 * unit), (0, 0.785, 0), snow),
        box("gable", (6.0 * unit, 6.9 * unit, 6.0 * unit), (0, 0, 3.9 * unit), (0, math.pi / 4, 0), wood),
        box("one", (1.6 * unit, 0.3 * unit, 1.7 * unit), (-2.2 * unit, -3.6 * unit, 2.7 * unit), (0, 0, 0), glow),
        box("two", (1.6 * unit, 0.3 * unit, 1.7 * unit), (2.0 * unit, -3.6 * unit, 2.7 * unit), (0, 0, 0), glow),
        box("top", (1.2 * unit, 0.3 * unit, 1.2 * unit), (0, -3.6 * unit, 6.0 * unit), (0, 0, 0), glow),
        box("chimney", (1.1 * unit, 1.1 * unit, 4 * unit), (2.4 * unit, 1.5 * unit, 8.4 * unit), (0, 0, 0), wood),
    ]:
        thing.parent = hut
    hut.location, hut.rotation_euler, hut.scale = (x, y, z), (0, 0, -0.45), (1.6, 1.6, 1.6)
    lamp = bpy.data.lights.new("lamp", "POINT")
    lamp.color, lamp.energy, lamp.shadow_soft_size = (1.0, 0.55, 0.22), 0.006, 0.002
    shine = bpy.data.objects.new("lamp", lamp)
    shine.location = (x - 0.006, y - 0.014, z + 0.007)
    bpy.context.scene.collection.objects.link(shine)


def render(name):
    scene = bpy.context.scene
    folder = Path("/tmp") if len(sys.argv) < 3 else Path(sys.argv[2])
    scene.render.filepath = str(folder / f"{name}.exr")
    bpy.ops.render.render(write_still=True)
    picture = bpy.data.images.load(scene.render.filepath)
    wide, high = picture.size
    data = np.array(picture.pixels[:], dtype=np.float32).reshape(high, wide, 4)[::-1]
    bpy.data.images.remove(picture)
    return data[..., :3]


def scene_up():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 24 if QUICK else 44
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 3
    scene.cycles.seed = 1
    scene.render.resolution_x, scene.render.resolution_y = int(WIDE * SCALE), int(HIGH * SCALE)
    scene.render.image_settings.file_format = "OPEN_EXR"
    scene.view_settings.view_transform = "Raw"
    lens = bpy.data.cameras.new("eye")
    lens.angle, lens.clip_start, lens.clip_end = math.radians(VIEW), 0.001, 100.0
    eye = bpy.data.objects.new("eye", lens)
    eye.location = EYE
    eye.rotation_euler = (math.radians(90.0 + PITCH), 0.0, 0.0)
    scene.collection.objects.link(eye)
    scene.camera = eye
    scene.world = bpy.data.worlds.new("sky")
    scene.world.use_nodes = True
    return scene


def lights(sky, sun, lamp_at=(79.0, 64.0)):
    scene = bpy.context.scene
    scene.world.node_tree.nodes["Background"].inputs[0].default_value = (*sky, 1.0)
    scene.world.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    lamp = bpy.data.objects.get("sun")
    if lamp is None:
        lamp = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
        scene.collection.objects.link(lamp)
    lamp.data.energy, lamp.data.angle = sun, math.radians(0.6)
    # The sun is low on the right, a little behind us.
    lamp.rotation_euler = (math.radians(lamp_at[0]), 0.0, math.radians(lamp_at[1]))


def places():
    """For every dot of the picture: how far away it is and how high up."""
    keep = {thing: list(thing.data.materials) for thing in bpy.data.objects if thing.type == "MESH"}
    look = bpy.data.materials.new("where")
    look.use_nodes = True
    nodes = look.node_tree.nodes
    nodes.clear()
    where, shine = nodes.new("ShaderNodeNewGeometry"), nodes.new("ShaderNodeEmission")
    out = nodes.new("ShaderNodeOutputMaterial")
    look.node_tree.links.new(where.outputs["Position"], shine.inputs["Color"])
    look.node_tree.links.new(shine.outputs[0], out.inputs["Surface"])
    scene = bpy.context.scene
    scene.view_layers[0].material_override = look
    samples, scene.cycles.samples = scene.cycles.samples, 1
    scene.cycles.use_denoising = False
    scene.cycles.filter_width = 0.01
    lights((0.0, 0.0, 0.0), 0.0)
    found = render("where")
    scene.view_layers[0].material_override = None
    scene.cycles.samples, scene.cycles.use_denoising, scene.cycles.filter_width = samples, True, 1.5
    return found, keep


def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0.0, 1.0)


def film(light):
    """Bright parts roll off softly, as on film."""
    light = np.maximum(light, 0.0)
    return light * (1.0 + light / 2.6) / (1.0 + light)


def rgb(text):
    return np.array([int(text[i : i + 2], 16) / 255.0 for i in (0, 2, 4)]) ** 2.2


def develop(shade, sun, lamps, where, colors):
    high, wide = shade.shape[:2]
    down, across = np.mgrid[0:high, 0:wide]
    down, across = (down + 0.5) / high, (across + 0.5) / wide
    is_sky = np.linalg.norm(where, axis=-1) < 1e-6
    # The sky: from the top to the ridge, warmer towards the place where the sun comes up.
    glow = np.exp(-((((across - 1.06) / 0.52) ** 2) + ((down - 0.52) / 0.34) ** 2))
    sky = mix(rgb(colors["top"]), rgb(colors["middle"]), (smoothstep(0.0, 0.46, down)[..., None]))
    sky = mix(sky, rgb(colors["low"]), smoothstep(0.20, 0.62, down)[..., None])
    sky = mix(sky, rgb(colors["glow"]), glow[..., None] * colors["shine"])
    # The air between us and the mountains, thicker in the valley.
    far = np.linalg.norm(where - EYE, axis=-1)
    up = np.where(is_sky, 0.0, where[..., 2])
    rise = np.maximum(np.abs(up - EYE[2]), 1e-3)
    thin = 0.42  # kilometres until the mist is much thinner
    low = 0.045  # and a thin layer that lies on the valley floor, between the woods
    sea = far * low / rise * np.abs(np.exp(-EYE[2] / low) - np.exp(-np.maximum(up, 0.0) / low))
    deep = far * thin / rise * np.abs(np.exp(-np.maximum(EYE[2], 0.0) / thin) - np.exp(-np.maximum(up, 0.0) / thin))
    air = 1.0 - np.exp(-(far * 0.034 + deep * 0.17 + sea * 0.75 * smoothstep(1.0, 3.0, far)) * colors["mist"])
    air = np.where(is_sky, 0.0, np.where(far < 0.9, air * 0.4, air))[..., None]
    hue = mix(rgb(colors["air"]), rgb(colors["glow"]), glow[..., None] * colors["shine"] * 0.8)
    first = 0.55 + 0.75 * smoothstep(0.25, 2.3, up)[..., None]  # the first light touches the top
    light = shade * np.array(colors["shade"]) + sun * np.array(colors["sun"]) * first
    light = mix(film(light * colors["bright"]), hue, air) + film(lamps)
    light = np.where(is_sky[..., None], sky, light)
    if colors.get("stars"):
        rng = np.random.default_rng(8)
        for _ in range(130):
            x, y = int(rng.random() * wide), int(rng.random() ** 1.5 * high * 0.42)
            if is_sky[max(y - 2, 0) : y + 3, max(x - 2, 0) : x + 3].all():
                light[y, x] += rng.random() ** 3 * colors["stars"]
    grain = np.random.default_rng(2).normal(0.0, 0.0085, (high, wide, 1))  # no steps in the sky
    dark = 1.0 - 0.09 * (((across - 0.5) * 2.0) ** 2 + ((down - 0.5) * 1.6) ** 2)[..., None] ** 1.3
    return Image.fromarray((np.clip(np.clip(light, 0, 1) ** (1 / 2.2) * dark + grain, 0, 1) * 255).astype(np.uint8))


NIGHT = {
    "top": "16264d", "middle": "33507f", "low": "7f8fbd", "glow": "d8a3ac", "shine": 0.60, "air": "5f78ad", "mist": 0.75,
    "shade": (0.13, 0.20, 0.40), "sun": (0.20, 0.27, 0.42), "stars": 0.8, "bright": 1.15,
}
DAWN = {
    "top": "4a7cb8", "middle": "8db6e2", "low": "f0cdbf", "glow": "ffc79a", "shine": 0.9, "air": "a9bce0", "mist": 0.60,
    "shade": (0.24, 0.34, 0.60), "sun": (2.15, 1.10, 0.60), "bright": 1.25,
}


def swings():
    """The line of the skier: long turns that get wider as they come closer."""
    way = np.array(WAY, float)
    steps = np.concatenate([[0.0], np.cumsum(np.hypot(*np.diff(way[:, :2], axis=0).T))])
    along = np.linspace(0.0, steps[-1], 220)
    x, y, wide = (np.interp(along, steps, way[:, i]) for i in range(3))
    x, y = ndimage.gaussian_filter1d(x, 6, mode="nearest"), ndimage.gaussian_filter1d(y, 6, mode="nearest")
    turn = np.cumsum(1.0 / (7.0 + wide * 1.35)) * (along[1] - along[0]) * 1.9
    ahead = np.stack([np.gradient(x), np.gradient(y)])
    ahead /= np.hypot(*ahead)
    aside = np.sin(turn) * wide
    return [round(float(v), 1) for pair in zip(x + ahead[1] * aside, y - ahead[0] * aside) for v in pair]


def main():
    scene_up()
    ground = make_ground()
    ground.data.materials.append(snow_and_rock())
    make_woods()
    make_hut()
    where, _ = places()
    glow = bpy.data.materials["glow"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
    lamp = bpy.data.lights["lamp"]
    shining, strong = glow.default_value, lamp.energy
    glow.default_value = lamp.energy = 0.0
    lights((1.0, 1.0, 1.0), 0.0)
    shade = render("shade")
    lights((0.0, 0.0, 0.0), 3.2)
    sun = render("sun")
    lights((0.0, 0.0, 0.0), 3.2, (58.0, -72.0))
    moon = render("moon")
    glow.default_value, lamp.energy = shining, strong
    lights((0.0, 0.0, 0.0), 0.0)
    lamps = render("lamps")
    line = swings()
    for name, colors in (("night", NIGHT), ("dawn", DAWN)):
        picture = develop(shade, moon if name == "night" else sun, lamps, where, colors)
        picture.save(GAME / f"web/opening_{name}.webp", quality=82, method=6)
        if name == "night":
            start = picture.resize((160, 90), Image.LANCZOS).filter(ImageFilter.GaussianBlur(2.2))
            start.save(GAME / "ui/opening_start.png", optimize=True)
            tiny = picture.resize((48, 27), Image.LANCZOS).filter(ImageFilter.GaussianBlur(0.8))
            file = io.BytesIO()
            tiny.save(file, "webp", quality=40, method=6)
            small = "data:image/webp;base64," + base64.b64encode(file.getvalue()).decode()
    (GAME / "ui/opening.json").write_text(json.dumps({"line": line, "small": small}) + "\n")


if __name__ == "__main__":
    main()
