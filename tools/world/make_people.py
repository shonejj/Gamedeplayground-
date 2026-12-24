"""Dress a real human body for the snow and save it with its skeleton.

    python tools/world/make_people.py [path to MPFB]
    python tools/world/make_people.py --preview picture.png

The body, its joints and how skin follows bones come from MakeHuman (public domain, CC0), read from a copy of
https://github.com/makehumancommunity/mpfb2. Clothes are grown from the body: thickened, smoothed and creased,
then photographed onto a light model. Makes people.glb (one skier with bones, and two light copies for the
crowd that carry their bones in a second set of texture coordinates) and its three pictures.
"""
import gzip
import json
import sys
from pathlib import Path

import bpy  # first: it brings bmesh and mathutils along
import bmesh
import numpy as np
from mathutils import Vector, noise
from scipy.spatial import cKDTree

from shapes import Model

OUT = Path(__file__).parents[2] / "game/mountain/world"
SIZE = 1024
# Name, parent, and the joint it turns around. Every bone points straight up at rest, so poses are plain turns.
BONES = [
    ("hips", None, "pelvis"), ("spine", "hips", "spine-3"), ("chest", "spine", "spine-2"), ("neck", "chest", "neck"), ("head", "neck", "head"),
    *[(f"{part}_{s}", up if up == "chest" or up == "hips" else f"{up}_{s}", joint and f"{s}-{joint}") for s in "lr" for part, up, joint in (
        ("collar", "chest", "clavicle"), ("arm", "collar", "shoulder"), ("forearm", "arm", "elbow"), ("hand", "forearm", "hand"),
        ("thigh", "hips", "upper-leg"), ("shin", "thigh", "knee"), ("foot", "shin", "ankle"), ("ski", "foot", None), ("pole", "hand", None))],
]
NAMES = [b[0] for b in BONES]
OWNERS = {  # which of our bones takes over each MakeHuman bone, by how its name starts
    "root": "hips", "pelvis": "hips", "spine05": "hips", "spine04": "spine", "spine03": "spine", "spine02": "chest", "spine01": "chest",
    "breast": "chest", "neck": "neck", "clavicle": "collar", "shoulder": "collar", "upperarm": "arm", "lowerarm": "forearm", "wrist": "hand",
    "metacarpal": "hand", "finger": "hand", "upperleg": "thigh", "lowerleg": "shin", "foot": "foot", "toe": "foot",
}
# What the paint means: plain colours stay, masks take the wearer's colours.
JACKET, TROUSERS, ACCENT = (1, 0, 0), (0, 1, 0), (0, 0, 1)


class Body:
    """The naked body, standing with arms half raised, in game coordinates: y up, facing -z, metres."""

    def __init__(self, home):
        data = home / "src/mpfb/data"
        v, groups, now = [], {}, None
        for line in (data / "3dobjs/base.obj").read_text().splitlines():
            k, *rest = line.split() or [""]
            if k == "v":
                v.append([float(q) for q in rest])
            elif k == "g":
                now = groups.setdefault(rest[0], [])
            elif k == "f":
                now.append([int(q.split("/")[0]) - 1 for q in rest])
        v = np.array(v)
        for kind, much in (("male", 0.6), ("female", 0.4)):
            for name in (f"caucasian-{kind}-young", f"universal-{kind}-young-averagemuscle-averageweight"):
                for line in gzip.decompress((data / f"targets/macrodetails/{name}.target.gz").read_bytes()).decode().splitlines():
                    if line and line[0] != "#":
                        i, *d = line.split()
                        v[int(i)] += np.array([float(q) for q in d]) * much
        self.v = np.column_stack([-v[:, 0], v[:, 1], -v[:, 2]]) * 0.1
        self.faces = np.array(groups["body"])
        self.v[:, 1] -= self.v[np.unique(self.faces), 1].min()
        self.joints = {k[6:]: self.v[np.unique(np.concatenate(f))].mean(0) for k, f in groups.items() if k.startswith("joint-")}
        table = json.loads((data / "rigs/standard/weights.default.json").read_text())["weights"]
        self.w = np.zeros((len(self.v), len(NAMES)))
        self.fingers = {}
        for name, rows in table.items():
            base, _, side = name.partition(".")
            owner = next((o for k, o in OWNERS.items() if base.startswith(k)), "head")
            owner = owner if owner in NAMES else f"{owner}_{side.lower()}"
            i = np.array([r[0] for r in rows], int)
            much = np.array([r[1] for r in rows])
            self.w[i, NAMES.index(owner)] += much
            if base.startswith("finger"):
                self.fingers[name.replace(".", "-").lower()] = (i, much)
        self.w /= np.maximum(self.w.sum(1), 1e-9)[:, None]
        self.curl()
        self.n = self.normals()

    def curl(self):
        """Close the hands around the ski poles."""
        for s, sign in (("l", 1), ("r", -1)):
            knuckles = [self.joints[f"{s}-finger-{k}-1"] for k in (2, 5)]
            across = knuckles[1] - knuckles[0]
            for k in (2, 3, 4, 5, 1):
                turn = np.eye(3)
                chain = [self.joints[f"{s}-finger-{k}-{j}"].copy() for j in (1, 2, 3)]
                moved = self.v.copy()
                total = np.zeros(len(self.v))
                shift = np.zeros_like(self.v)
                pivot = chain[0]
                for j in range(3):
                    i, much = self.fingers[f"finger{k}-{j + 1}-{s}"]
                    axis = across / np.linalg.norm(across)
                    angle = np.radians((62, 72, 50)[j] if k > 1 else (12, 30, 35)[j]) * sign
                    c, si = np.cos(angle), np.sin(angle)
                    K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
                    if j:
                        pivot = pivot + turn @ (chain[j] - chain[j - 1])
                    turn = (np.eye(3) + si * K + (1 - c) * K @ K) @ turn
                    shift[i] += ((self.v[i] - chain[j]) @ turn.T + pivot - self.v[i]) * much[:, None]
                    total[i] += much
                self.v = moved + shift

    def normals(self):
        a, b, c, d = (self.v[self.faces[:, i]] for i in range(4))
        n = np.cross(c - a, d - b)
        out = np.zeros_like(self.v)
        for i in range(4):
            np.add.at(out, self.faces[:, i], n)
        for _ in range(4):  # soft, so thick cloth does not bristle
            f = out[self.faces].mean(1)
            out[:] = 0
            for i in range(4):
                np.add.at(out, self.faces[:, i], f)
        return out / np.maximum(np.linalg.norm(out, axis=1), 1e-12)[:, None]


def to_blender(p):
    p = np.asarray(p, float)
    return np.column_stack([p[:, 0], -p[:, 2], p[:, 1]])


def to_game(p):
    return np.column_stack([p[:, 0], p[:, 2], -p[:, 1]])


def new_object(name, verts, faces):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(q) for q in to_blender(verts)], [], [tuple(int(i) for i in f) for f in faces])
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def verts_of(obj):
    out = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("co", out)
    return to_game(out.reshape(-1, 3))


def set_verts(obj, p):
    obj.data.vertices.foreach_set("co", to_blender(p).ravel())
    obj.data.update()


def apply(obj, kind, **settings):
    mod = obj.modifiers.new("m", kind)
    for k, v in settings.items():
        setattr(mod, k, v)
    done = bpy.data.meshes.new_from_object(obj.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    obj.modifiers.clear()
    old, obj.data = obj.data, done
    bpy.data.meshes.remove(old)
    return obj


def close(obj):
    b = bmesh.new()
    b.from_mesh(obj.data)
    b.verts.ensure_lookup_table()
    bmesh.ops.delete(b, geom=[v for v in b.verts if not v.link_faces], context="VERTS")
    bmesh.ops.holes_fill(b, edges=[e for e in b.edges if e.is_boundary], sides=0)
    bmesh.ops.triangulate(b, faces=[f for f in b.faces if len(f.verts) > 4])
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    b.to_mesh(obj.data)
    b.free()
    return obj


class Piece:
    """One garment: a detailed version to photograph and a light one to use."""

    def __init__(self, name, high, faces, bones=None, low=None):
        self.name, self.high, self.count, self.bones, self.low = name, high, faces, bones, low
        self.color = self.mask = None

    def paint(self, color, mask=(0, 0, 0), where=None):
        p = verts_of(self.high)
        if self.color is None:
            self.color, self.mask = np.zeros((len(p), 3)), np.zeros((len(p), 3))
        w = np.ones(len(p)) if where is None else np.clip(where, 0, 1)
        for layer, value in ((self.color, color), (self.mask, mask)):
            layer[:] = layer * (1 - w[:, None]) + np.asarray(value, float) * w[:, None]
        return self


def grow(body, name, pick, thick, voxel=0.007, smooth=14, extra=(), shape=None):
    """Clothes from skin: take the picked part of the body, thicken it, melt it together and smooth it."""
    keep = pick[body.faces].all(1)
    v = body.v + body.n * thick[:, None]
    obj = close(new_object(name, v, body.faces[keep]))
    for more in extra:
        bpy.context.view_layer.update()
        join([obj, more])
    apply(obj, "REMESH", mode="VOXEL", voxel_size=voxel, use_smooth_shade=True)
    apply(obj, "SMOOTH", factor=0.5, iterations=smooth)
    if shape:
        set_verts(obj, shape(verts_of(obj)))
    return obj


def join(objects):
    with bpy.context.temp_override(active_object=objects[0], selected_editable_objects=objects, selected_objects=objects):
        bpy.ops.object.join()
    return objects[0]


def model(m, name):
    """A hand-made shape from shapes.py."""
    return new_object(name, np.array(m.verts), m.faces)


def crease(p, n, along, much, step=0.045, seed=0.0, slant=0.35):
    """Cloth folds: ripples across a limb that wander and split."""
    out = np.empty(len(p))
    for i, (q, a) in enumerate(zip(p, along)):
        wander = noise.noise(Vector(q * 7 + seed)) * 1.6
        ripple = noise.noise(Vector((a / step + wander, q[0] * 5 + q[2] * 5 * slant, q[1] * 2 + seed)))
        out[i] = (1 - abs(ripple) * 2.4) + 0.35 * noise.noise(Vector(q * 38 + seed))
    return p + n * (out * much)[:, None]


def vertex_normals(obj):
    out = np.empty(len(obj.data.vertices) * 3)
    obj.data.vertices.foreach_get("normal", out)
    return to_game(out.reshape(-1, 3))


def near(x, middle, width, soft=0.004):
    """1 within width of the middle, 0 outside, with a soft edge."""
    return np.clip((width - np.abs(x - middle)) / soft + 0.5, 0, 1)


def step(x, edge, soft=0.004):
    return np.clip((x - edge) / soft + 0.5, 0, 1)


def dress(body):
    j, v, w = body.joints, body.v, body.w
    skin = np.zeros(len(v), bool)
    skin[np.unique(body.faces)] = True
    part = lambda *names: sum(w[:, i] for i, n in enumerate(NAMES) if n.split("_")[0] in names)
    pieces = []
    hip_y, knee_y, ankle_y = j["l-upper-leg"][1], j["l-knee"][1], j["l-ankle"][1]
    waist_y, neck_y, head_y = j["spine-3"][1], j["neck"][1], j["head"][1]
    print("hip %.2f knee %.2f ankle %.2f neck %.2f top %.2f" % (hip_y, knee_y, ankle_y, neck_y, v[skin, 1].max()))

    def limb(a, b):
        """How far along a limb each body point lies, 0..1, and that limb's direction."""
        return lambda p: ((p - j[a]) @ (j[b] - j[a])) / ((j[b] - j[a]) @ (j[b] - j[a]))

    # Trousers: wide, bunched up over the boots.
    legs = skin & (v[:, 1] < waist_y + 0.06) & (v[:, 1] > ankle_y + 0.03) & (part("hips", "spine", "thigh", "shin", "foot") > 0.5)
    down = np.clip((knee_y + 0.05 - v[:, 1]) / 0.3, 0, 1)
    obj = grow(body, "trousers", legs, 0.022 + 0.012 * np.clip((hip_y - v[:, 1]) / 0.3, 0, 1) + 0.022 * down)
    p, n = verts_of(obj), vertex_normals(obj)
    loose = 0.0035 + 0.0055 * np.exp(-((p[:, 1] - knee_y) / 0.09) ** 2) + 0.007 * np.exp(-((p[:, 1] - ankle_y - 0.10) / 0.09) ** 2) + 0.004 * np.exp(-((p[:, 1] - hip_y) / 0.09) ** 2)
    set_verts(obj, crease(p, n, p[:, 1] + 0.25 * np.abs(p[:, 2]), loose, 0.05, 3.0))
    t = Piece("trousers", obj, 1500).paint((0, 0, 0), TROUSERS)
    p = verts_of(obj)
    seam = near(p[:, 2], j["l-knee"][2] * 0 + 0.0, 0.004) * step(np.abs(p[:, 0]), 0.13)
    t.paint((0, 0, 0), (0, 0.55, 0), seam)
    t.paint((0, 0, 0), (0, 0.72, 0), step(p[:, 1], knee_y - 0.13) * (1 - step(p[:, 1], knee_y + 0.10)) * step(-p[:, 2], 0.02))
    t.paint((0.03, 0.035, 0.045), (0, 0, 0), 1 - step(p[:, 1], p[:, 1].min() + 0.035))
    pieces.append(t)

    # Jacket: padded, longer at the back, with a collar, pockets, a zip and a coloured yoke.
    torso = skin & (part("hips", "spine", "chest", "collar", "arm", "forearm", "neck") > 0.5) & (v[:, 1] > hip_y - 0.03)
    for s in "lr":
        torso &= ~((limb(f"{s}-elbow", f"{s}-hand")(v) > 0.97) & (part("forearm", "hand") > 0.5))
    torso &= v[:, 1] < neck_y + 0.045
    pad = 0.030 + 0.010 * part("chest", "spine") + 0.012 * np.clip((waist_y - v[:, 1]) / 0.12, 0, 1) - 0.008 * part("forearm") + 0.004 * part("neck")
    hood = Model().ball((0, neck_y + 0.005, j["neck"][2] + 0.085), (0.125, 0.055, 0.075), "#ffffff", 8, 14)
    obj = grow(body, "jacket", torso, pad, 0.007, 16, [model(hood, "hood")])
    p, n = verts_of(obj), vertex_normals(obj)
    arm_part = np.zeros(len(p))
    along = p[:, 1].copy()
    for s in "lr":
        a, b, c = j[f"{s}-shoulder"], j[f"{s}-elbow"], j[f"{s}-hand"]
        side = step(np.abs(p[:, 0]), abs(a[0]) + 0.01, 0.05) * (np.sign(p[:, 0]) == np.sign(a[0]))
        d = (c - a) / np.linalg.norm(c - a)
        arm_part = np.maximum(arm_part, side)
        along = np.where(side > 0.5, (p - a) @ d, along)
    elbow = np.min([np.linalg.norm(p - j[f"{s}-elbow"], axis=1) for s in "lr"], 0)
    pit = np.min([np.linalg.norm(p - j[f"{s}-shoulder"] + [0, 0.09, 0], axis=1) for s in "lr"], 0)
    much = 0.0030 + 0.006 * np.exp(-(elbow / 0.09) ** 2) + 0.005 * np.exp(-(pit / 0.09) ** 2) + 0.005 * np.exp(-((p[:, 1] - waist_y + 0.02) / 0.08) ** 2) * (1 - arm_part)
    set_verts(obj, crease(p, n, along, much, 0.052, 11.0))
    p = verts_of(obj)
    jacket = Piece("jacket", obj, 2300).paint((0, 0, 0), JACKET)
    torso_y = p[:, 1]
    yoke = step(torso_y - 0.10 * np.abs(p[:, 0]) + 0.05 * (p[:, 2] < 0), neck_y - 0.135) * step(0.62, np.abs(p[:, 0]))
    jacket.paint((0, 0, 0), ACCENT, yoke)
    jacket.paint((0.02, 0.025, 0.03), (0, 0, 0), near(torso_y - 0.10 * np.abs(p[:, 0]) + 0.05 * (p[:, 2] < 0), neck_y - 0.135, 0.004) * step(0.62, np.abs(p[:, 0])))
    front = step(-p[:, 2], -j["spine-2"][2] + 0.05)
    jacket.paint((0.02, 0.025, 0.03), (0, 0, 0), near(p[:, 0], 0, 0.006) * front * (1 - arm_part))
    for x in (-0.095, 0.095):
        lean = (torso_y - waist_y + 0.02) * 0.35 * np.sign(x)
        jacket.paint((0.02, 0.025, 0.03), (0, 0, 0), near(p[:, 0] - lean, x, 0.005) * near(torso_y, waist_y - 0.0, 0.065) * front)
    jacket.paint((0.03, 0.035, 0.045), (0, 0, 0), 1 - step(torso_y, p[:, 1].min() + 0.022))
    for s in "lr":
        jacket.paint((0.03, 0.035, 0.045), (0, 0, 0), step(limb(f"{s}-elbow", f"{s}-hand")(p), 0.86, 0.02) * (np.sign(p[:, 0]) == np.sign(j[f"{s}-hand"][0])) * (np.abs(p[:, 0]) > 0.3))
    pieces.append(jacket)

    # Gloves with a wide cuff.
    for s in "lr":
        a, b = j[f"{s}-elbow"], j[f"{s}-hand"]
        reach = limb(f"{s}-elbow", f"{s}-hand")
        on = skin & (np.sign(v[:, 0]) == np.sign(b[0])) & (reach(v) > 0.80) & (part("forearm", "hand") > 0.5)
        obj = grow(body, "glove", on, 0.011 + 0.026 * np.clip((1.02 - reach(v)) / 0.12, 0, 1), 0.0055, 5)
        p = verts_of(obj)
        glove = Piece(f"glove_{s}", obj, 420).paint((0.035, 0.04, 0.05))
        glove.paint((0, 0, 0), ACCENT, near(reach(p), 0.93, 0.02, 0.01))
        glove.paint((0.09, 0.10, 0.12), (0, 0, 0), step(reach(p), 1.12, 0.03) * step(p[:, 1], b[1] - 0.05, 0.02))
        pieces.append(glove)

    # Head: a face with nothing else showing, a scarf around the neck.
    face = skin & (part("head", "neck") > 0.5) & (v[:, 1] > neck_y + 0.02)
    obj = close(new_object("face", v, body.faces[face[body.faces].all(1)]))
    p = verts_of(obj)
    eye_y = j["l-eye"][1] if "l-eye" in j else head_y + 0.11
    nose_z = v[skin, 2][v[skin, 1] > neck_y].min()
    head = Piece("face", obj, 420).paint((0.70, 0.43, 0.31))
    head.paint((0.78, 0.40, 0.31), (0, 0, 0), 0.5 * np.exp(-((np.abs(p[:, 0]) - 0.035) / 0.02) ** 2 - ((p[:, 1] - eye_y + 0.045) / 0.02) ** 2) * (p[:, 2] < nose_z + 0.07))
    head.paint((0.55, 0.22, 0.19), (0, 0, 0), 0.7 * np.exp(-(p[:, 0] / 0.022) ** 2 - ((p[:, 1] - eye_y + 0.073) / 0.008) ** 2) * (p[:, 2] < nose_z + 0.05))
    pieces.append(head)
    neck = skin & (part("head", "neck", "chest", "collar") > 0.5) & (v[:, 1] > neck_y - 0.03) & (v[:, 1] < eye_y - 0.082) & (np.abs(v[:, 0]) < 0.10)
    obj = grow(body, "scarf", neck, np.full(len(v), 0.017), 0.006, 8)
    p, n = verts_of(obj), vertex_normals(obj)
    set_verts(obj, crease(p, n, p[:, 1], np.full(len(p), 0.004), 0.03, 5.0))
    pieces.append(Piece("scarf", obj, 320).paint((0, 0, 0), ACCENT).paint((0, 0, 0), (0, 0, 0.6), near(p[:, 1] % 0.03, 0.015, 0.004)))

    # Helmet, with vents and a small peak.
    back = v[skin, 2][v[skin, 1] > neck_y + 0.05].max()
    rim = eye_y + 0.040 - 0.085 * np.clip((v[:, 2] - nose_z - 0.05) / 0.09, 0, 1)
    dome = skin & (part("head") > 0.5) & (v[:, 1] > rim)
    peak = Model().box((0, eye_y + 0.058, nose_z + 0.012), (0.15, 0.012, 0.055), "#ffffff", 0.9, pitch=-12)
    obj = grow(body, "helmet", dome, np.full(len(v), 0.026), 0.0055, 30, [model(peak, "peak")])
    p = verts_of(obj)
    helmet = Piece("helmet", obj, 620).paint((0, 0, 0), ACCENT)
    top = p[:, 1].max()
    middle = (nose_z + back) / 2
    for x in (-0.05, 0.0, 0.05):
        for z in (-0.045, 0.03):
            helmet.paint((0.015, 0.018, 0.022), (0, 0, 0), step(1 - ((p[:, 0] - x) / 0.011) ** 2 - ((p[:, 2] - middle - z) / 0.030) ** 2, 0, 0.3) * (p[:, 1] > top - 0.06))
    helmet.paint((0.80, 0.82, 0.85), (0, 0, 0), near(p[:, 0], 0.0255, 0.004) * (p[:, 1] > top - 0.10) + near(p[:, 0], -0.0255, 0.004) * (p[:, 1] > top - 0.10))
    helmet.paint((0.02, 0.022, 0.028), (0, 0, 0), 1 - step(p[:, 1], eye_y + 0.054 - 0.085 * np.clip((p[:, 2] - nose_z - 0.05) / 0.09, 0, 1)))
    pieces.append(helmet)

    # Goggles: a curved lens in a soft frame, and the strap around the helmet.
    lens, frame = Model(), Model()
    arc = np.linspace(-1.12, 1.12, 13)
    for m, r, half, color in ((frame, 0.098, 0.043, "#101216"), (lens, 0.104, 0.034, "#ff8a2a")):
        wide = 1 if m is frame else 0.93
        ring = [(np.sin(a * wide) * r * 0.93, np.cos(a * wide) * r) for a in arc]
        q = []
        for k, (x, z) in enumerate(ring):
            tall = half * (1 - 0.35 * max(0, abs(arc[k]) - 0.5)) - (0.012 if m is lens and abs(arc[k]) < 0.15 else 0) * 0.6
            q += [(x, eye_y + 0.002 - tall * 1.02, nose_z + 0.090 - z), (x, eye_y + 0.002 + tall, nose_z + 0.094 - z)]
        m.add(q, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(12)], color, True)
    for m, name, color, tris in ((frame, "goggles", (0.02, 0.022, 0.028), 0), (lens, "lens", (0.95, 0.36, 0.07), 0)):
        obj = model(m, name)
        apply(obj, "SOLIDIFY", thickness=0.012 if m is frame else 0.004, offset=0)
        piece = Piece(name, obj, tris).paint(color)
        if m is lens:
            p = verts_of(obj)
            piece.paint((0.25, 0.10, 0.55), (0, 0, 0), np.clip((p[:, 1] - eye_y) / 0.05 + 0.35, 0, 1))
        pieces.append(piece)
    band = skin & (part("head") > 0.5) & (np.abs(v[:, 1] - eye_y - 0.028 + 0.10 * (v[:, 2] - nose_z - 0.08)) < 0.026) & (v[:, 2] > nose_z + 0.05)
    obj = grow(body, "strap", band, np.full(len(v), 0.031), 0.006, 6)
    pieces.append(Piece("strap", obj, 160).paint((0.025, 0.028, 0.035)))

    # Boots: hard shells with buckles.
    for s in "lr":
        a, f = j[f"{s}-ankle"], j[f"{s}-foot-1"]
        x = a[0]
        shell = Model().tube((x, a[1] - 0.02, a[2] + 0.012), (x, a[1] + 0.12, a[2] - 0.004), 0.066, "#ffffff", 0.068, 14)
        shell.box((x, 0.012, (a[2] + f[2]) / 2 - 0.018), (0.092, 0.036, 0.315), "#ffffff", 0.97)
        on = skin & (np.sign(v[:, 0]) == np.sign(x)) & (v[:, 1] < a[1] + 0.05) & (part("foot", "shin") > 0.5)
        obj = grow(body, "boot", on, np.full(len(v), 0.017), 0.0065, 7, [model(shell, "shell")])
        p = verts_of(obj)
        boot = Piece(f"boot_{s}", obj, 560, f"foot_{s}").paint((0.66, 0.69, 0.73))
        boot.paint((0.03, 0.033, 0.04), (0, 0, 0), 1 - step(p[:, 1], 0.022))
        boot.paint((0.03, 0.033, 0.04), (0, 0, 0), step(p[:, 1], a[1] + 0.105))
        for y, z in ((0.075, f[2] + 0.05), (0.10, f[2] + 0.095), (a[1] + 0.04, a[2] - 0.05), (a[1] + 0.08, a[2] - 0.06)):
            low = y < 0.12
            boot.paint((0, 0, 0), ACCENT, near(p[:, 2] if low else p[:, 1], z if low else y, 0.009) * ((p[:, 1] > 0.05) if low else (p[:, 2] < a[2] + 0.02)))
        pieces.append(boot)

        # Ski: a waisted plank with a turned-up tip, and a binding.
        k = np.linspace(-1, 1, 25)
        z0, x0 = a[2] - 0.055, x
        ski = Model()
        q = []
        for t in k:
            half = 0.044 + 0.016 * t * t if abs(t) < 0.93 else 0.058 * np.sqrt(max(0, 1 - ((abs(t) - 0.93) / 0.075) ** 2)) + 0.002
            rise = 0.14 * max(0, (-t - 0.74) / 0.26) ** 2 + 0.03 * max(0, (t - 0.86) / 0.14) ** 2
            thick = 0.008 + 0.010 * (1 - abs(t))
            z = z0 + t * 0.88
            q += [(x0 - half, rise, z), (x0 + half, rise, z), (x0 + half * 0.94, rise + thick, z), (x0 - half * 0.94, rise + thick, z)]
        f4 = [(4 * i + c, 4 * i + 4 + c, 4 * i + 4 + (c + 1) % 4, 4 * i + (c + 1) % 4) for i in range(24) for c in range(4)]
        ski.add(q, f4 + [(0, 1, 2, 3), (99, 98, 97, 96)], "#ffffff")
        for z, size in ((z0 - 0.145, (0.075, 0.042, 0.085)), (z0 + 0.165, (0.075, 0.052, 0.10))):
            ski.box((x0, 0.036, z), size, "#222222", 0.8)
        obj = model(ski, "ski")
        p = verts_of(obj)
        board = Piece(f"ski_{s}", obj, 0, f"ski_{s}").paint((0, 0, 0), ACCENT)
        board.paint((0.86, 0.88, 0.90), (0, 0, 0), ((np.abs(p[:, 2] - z0) > 0.42) & (np.abs(p[:, 2] - z0) < 0.70)).astype(float))
        board.paint((0.04, 0.045, 0.055), (0, 0, 0), ((np.arange(len(p)) >= 100) | (p[:, 1] < 0.0005 + 0.14 * np.clip((-(p[:, 2] - z0) / 0.88 - 0.74) / 0.26, 0, 1) ** 2)).astype(float) * (np.abs(p[:, 2] - z0) < 0.95))
        pieces.append(board)

        # Pole: straight down from the fist.
        g = j[f"{s}-hand"] + (j[f"{s}-finger-3-1"] - j[f"{s}-hand"]) * 1.02
        g = g + np.array([0, -0.030, 0])
        pole = Model().tube((g[0], g[1] + 0.085, g[2]), (g[0], g[1] - 0.075, g[2]), 0.015, "#111111", 0.013, 8)
        pole.tube((g[0], g[1] - 0.075, g[2]), (g[0], g[1] - 0.98, g[2]), 0.0085, "#cccccc", 0.006, 6)
        pole.tube((g[0], g[1] - 0.90, g[2]), (g[0], g[1] - 0.905, g[2]), 0.046, "#222222", 0.044, 10)
        obj = model(pole, "pole")
        p = verts_of(obj)
        dark = (p[:, 1] > g[1] - 0.076) | (np.hypot(p[:, 0] - g[0], p[:, 2] - g[2]) > 0.02)
        pieces.append(Piece(f"pole_{s}", obj, 0, f"pole_{s}").paint((0.62, 0.65, 0.70)).paint((0.03, 0.033, 0.04), (0, 0, 0), dark.astype(float)))
        body.joints[f"{s}-grip"], body.joints[f"{s}-binding"] = g, np.array([x0, 0.0, z0])

    # Backpack.
    cx, cy, cz = 0, (waist_y + neck_y) / 2 + 0.005, v[skin & (np.abs(v[:, 0]) < 0.1) & (np.abs(v[:, 1] - neck_y + 0.15) < 0.06), 2].max() + 0.105
    pack = Model().ball((cx, cy, cz), (0.155, 0.215, 0.092), "#ffffff", 14, 20).box((cx, cy - 0.06, cz + 0.055), (0.20, 0.18, 0.07), "#ffffff", 0.85)
    pack.box((cx, cy + 0.02, cz - 0.02), (0.27, 0.36, 0.09), "#ffffff", 0.86)
    obj = model(pack, "pack")
    apply(obj, "REMESH", mode="VOXEL", voxel_size=0.007, use_smooth_shade=True)
    apply(obj, "SMOOTH", factor=0.5, iterations=16)
    p, n = verts_of(obj), vertex_normals(obj)
    set_verts(obj, crease(p, n, p[:, 1], np.full(len(p), 0.004), 0.06, 7.0))
    p = verts_of(obj)
    bag = Piece("pack", obj, 520, "chest").paint((0.05, 0.058, 0.07)).paint((0, 0, 0), ACCENT, near(p[:, 1], cy + 0.085, 0.007) + near(p[:, 1], cy - 0.01, 0.007) * (p[:, 2] > cz + 0.03))
    pieces.append(bag)
    p = verts_of(jacket.high)  # straps
    for x in (-0.105, 0.105):
        lean = (p[:, 1] - neck_y + 0.1) * -0.18 * np.sign(x)
        strap = near(p[:, 0] - lean, x, 0.021) * step(p[:, 1], waist_y - 0.01) * (1 - arm_part)
        jacket.paint((0.045, 0.05, 0.06), (0, 0, 0), strap)
        jacket.paint((0.12, 0.13, 0.15), (0, 0, 0), near(p[:, 0] - lean, x, 0.003) * strap)
    return pieces


def lighten(piece):
    """The light copy of a piece that the game draws."""
    low = piece.high.copy()
    low.data = piece.high.data.copy()
    bpy.context.scene.collection.objects.link(low)
    low.name = f"low_{piece.name}"
    if piece.count:
        apply(low, "TRIANGULATE")
        apply(low, "DECIMATE", ratio=min(1.0, piece.count / len(low.data.polygons)))
    low.data.polygons.foreach_set("use_smooth", np.ones(len(low.data.polygons), bool))
    if not piece.count:
        low.data.set_sharp_from_angle(angle=0.7)
    piece.low = low


def weights(body, piece):
    """How much each bone moves each corner: at most four, borrowed from the skin below."""
    p = verts_of(piece.low)
    if piece.bones:
        out = np.zeros((len(p), len(NAMES)))
        out[:, NAMES.index(piece.bones)] = 1
        return out
    allowed = {"glove": ("forearm", "hand"), "face": ("head", "neck"), "helmet": ("head",), "strap": ("head",), "goggles": ("head",), "lens": ("head",), "scarf": ("neck", "chest", "head")}
    use = allowed.get(piece.name.split("_")[0])
    skin = np.unique(body.faces)
    far, i = cKDTree(body.v[skin]).query(p, 24)
    near_by = 1 / (far + 0.012) ** 2
    out = (body.w[skin][i] * near_by[..., None]).sum(1)
    if use:
        out *= [n.split("_")[0] in use for n in NAMES]
    out[out < np.sort(out, 1)[:, [-4]]] = 0
    return out / out.sum(1)[:, None]


def flat_material(name, attribute, image):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    out, glow = t.nodes.new("ShaderNodeOutputMaterial"), t.nodes.new("ShaderNodeEmission")
    if attribute:
        a = t.nodes.new("ShaderNodeAttribute")
        a.attribute_name = attribute
        t.links.new(a.outputs["Color"], glow.inputs["Color"])
    t.links.new(glow.outputs[0], out.inputs[0])
    if image:
        node = t.nodes.new("ShaderNodeTexImage")
        node.image = image
        t.nodes.active = node
    return m


def bake(pieces, whole):
    """Photograph colour, masks, folds and soft shade of the detailed clothes onto the light ones."""
    s = bpy.context.scene
    import addon_utils

    addon_utils.enable("cycles")
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.world = bpy.data.worlds.new("w")
    s.render.bake.margin = 5
    s.render.bake.use_clear = False
    out = {}
    for kind in ("color", "mask", "NORMAL", "AO"):
        image = bpy.data.images.new(kind, SIZE, SIZE, float_buffer=True, is_data=True)
        image.generated_color = (0.5, 0.5, 1, 1) if kind == "NORMAL" else (1, 1, 1, 1) if kind == "AO" else (0, 0, 0, 1)
        target = flat_material("target", None, image)
        s.cycles.samples = {"AO": 48}.get(kind, 4)
        looks = flat_material(kind, kind if kind in ("color", "mask") else None, None)
        for piece in pieces:
            piece.high.hide_render = kind != "AO"
            piece.low.hide_render = True
        for piece in pieces:
            for o, m in ((piece.low, target), (piece.high, looks)):
                o.data.materials.clear()
                o.data.materials.append(m)
        for piece in pieces:
            if kind == "AO" and not piece.count:
                continue  # hard things without a detailed version would only shade themselves
            piece.low.hide_render = piece.high.hide_render = False
            for o in s.objects:
                o.select_set(False)
            piece.high.select_set(True)
            piece.low.select_set(True)
            bpy.context.view_layer.objects.active = piece.low
            bpy.ops.object.bake(type="EMIT" if kind in ("color", "mask") else kind, use_selected_to_active=True,
                                cage_extrusion=0.014 if piece.count else 0.002, max_ray_distance=0.035 if piece.count else 0.006, margin=5, use_clear=False)
            piece.low.hide_render = True
            piece.high.hide_render = kind != "AO"
        px = np.empty(SIZE * SIZE * 4, "f")
        image.pixels.foreach_get(px)
        out[kind] = px.reshape(SIZE, SIZE, 4)[::-1, :, :3].astype(float)
    return out


def main():
    from PIL import Image

    home = Path(sys.argv[1]) if len(sys.argv) > 1 else Path.home() / "makehumancommunity/mpfb2"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body = Body(home)
    pieces = dress(body)
    for piece in pieces:
        for name in ("color", "mask"):
            layer = piece.high.data.color_attributes.new(name, "FLOAT_COLOR", "POINT")
            layer.data.foreach_set("color", np.column_stack([getattr(piece, name), np.ones(len(piece.color))]).astype("f").ravel())
        lighten(piece)

    # One sheet for everything: unwrap all pieces together.
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for piece in pieces:
        piece.low.data.uv_layers.new(name="UVMap")
        piece.low.select_set(True)
    bpy.context.view_layer.objects.active = pieces[0].low
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.006, area_weight=0.0, correct_aspect=True)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.006, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")

    maps = bake(pieces, None)
    shade = maps["AO"][..., :1]
    to_srgb = lambda c: np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
    save = lambda name, a: Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype("u1")).save(OUT / name, optimize=True)
    save("people.png", to_srgb(maps["color"]))
    save("people_mask.png", np.concatenate([maps["mask"], shade], 2))
    save("people_n.png", maps["NORMAL"])

    # Bones.
    where = {n: body.joints[f] if f else body.joints[f"{n[-1]}-{'binding' if n.startswith('ski') else 'grip'}"] for n, _, f in BONES}
    where["hips"] = np.array([0, body.joints["l-upper-leg"][1] + 0.05, body.joints["l-upper-leg"][2]])
    rig = bpy.data.objects.new("rig", bpy.data.armatures.new("rig"))
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    for name, parent, _ in BONES:
        b = rig.data.edit_bones.new(name)
        b.head = to_blender([where[name]])[0]
        b.tail = b.head + Vector((0, 0, 0.05))
        b.parent = rig.data.edit_bones[parent] if parent else None
    bpy.ops.object.mode_set(mode="OBJECT")

    each = [weights(body, p) for p in pieces]
    kinds = [np.full(len(w), i) for i, w in enumerate(each)]
    for piece in pieces:
        piece.low.data.materials.clear()
        for name in list(piece.low.data.color_attributes.keys()):
            piece.low.data.color_attributes.remove(piece.low.data.color_attributes[name])
        bpy.data.objects.remove(piece.high)
    lows = [p.low for p in pieces]
    for o, w, k in zip(lows, each, kinds):
        o.vertex_groups.clear()
        for i, name in enumerate(NAMES):
            g = o.vertex_groups.new(name=name)
            for q in np.nonzero(w[:, i] > 0.004)[0]:
                g.add([int(q)], float(w[q, i]), "REPLACE")
        a = o.data.attributes.new("piece", "INT", "POINT")
        a.data.foreach_set("value", k.astype("i4"))
    skier = join(lows)
    skier.name = skier.data.name = "skier"
    apply(skier, "TRIANGULATE")
    leave_out = {pieces.index(p) for p in pieces if p.name in ("pack",)}

    def crowd(name, ratio):
        """A copy without bones of its own: two bones per corner, written into the second texture coordinates."""
        o = skier.copy()
        o.data = skier.data.copy()
        bpy.context.scene.collection.objects.link(o)
        b = bmesh.new()
        b.from_mesh(o.data)
        layer = b.verts.layers.int["piece"]
        bmesh.ops.delete(b, geom=[q for q in b.verts if q[layer] in leave_out], context="VERTS")
        b.to_mesh(o.data)
        b.free()
        apply(o, "DECIMATE", ratio=ratio)
        o.name = o.data.name = name
        n = len(o.data.vertices)
        w = np.zeros((n, len(NAMES)))
        for q in o.data.vertices:
            for g in q.groups:
                w[q.index, g.group] = g.weight
        order = np.argsort(-w, 1)[:, :2]
        two = np.take_along_axis(w, order, 1)
        first = two[:, 0] / two.sum(1)
        uv = o.data.uv_layers.new(name="bones")
        loops = np.empty(len(o.data.loops), "i4")
        o.data.loops.foreach_get("vertex_index", loops)
        data = np.column_stack([order[:, 0] + 32.0 * order[:, 1], 1 - first])[loops]  # glTF counts v from the top
        uv.data.foreach_set("uv", data.astype("f").ravel())
        o.vertex_groups.clear()
        print(name, len(o.data.polygons), "triangles")
        return o

    light = [crowd("person_near", 0.30), crowd("person_far", 0.075)]
    skier.data.attributes.remove(skier.data.attributes["piece"])
    for o in light:
        o.data.attributes.remove(o.data.attributes["piece"])
    skier.parent = rig
    skier.modifiers.new("rig", "ARMATURE").object = rig
    print("skier", len(skier.data.polygons), "triangles")
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / "people.glb"), export_format="GLB", export_materials="NONE", export_yup=True,
                              export_skins=True, export_animations=False, export_tangents=False)
    marks = {k: [round(float(q), 4) for q in body.joints[k]] for k in ("l-finger-3-1", "l-foot-1", "head", "l-eye") if k in body.joints}
    print(marks)


def preview(path):
    """What was saved, on its own under a sun, to judge it without the game."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils

    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine, s.cycles.device = "CYCLES", "CPU"
    s.world = bpy.data.worlds.new("w")
    bpy.ops.import_scene.gltf(filepath=str(OUT / "people.glb"))
    find = lambda name: next(o for o in s.objects if o.type == "MESH" and o.name.startswith(name))
    skier, others = find("skier"), [find("person_near"), find("person_far")]
    m = bpy.data.materials.new("look")
    m.use_nodes = True
    t = m.node_tree
    main = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")

    def picture(name, space):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = bpy.data.images.load(str(OUT / name))
        n.image.colorspace_settings.name = space
        return n

    color, mask, bumps = picture("people.png", "sRGB"), picture("people_mask.png", "Non-Color"), picture("people_n.png", "Non-Color")
    split = t.nodes.new("ShaderNodeSeparateColor")
    t.links.new(mask.outputs[0], split.inputs[0])
    total = color.outputs[0]
    for i, tint in enumerate(((0.75, 0.10, 0.03, 1), (0.03, 0.05, 0.11, 1), (0.03, 0.36, 0.36, 1))):
        mul = t.nodes.new("ShaderNodeVectorMath")
        mul.operation = "MULTIPLY_ADD"
        mul.inputs[1].default_value = tint[:3]
        t.links.new(split.outputs[i], mul.inputs[0])
        t.links.new(total, mul.inputs[2])
        total = mul.outputs[0]
    t.links.new(total, main.inputs["Base Color"])
    main.inputs["Roughness"].default_value = 0.75
    nm = t.nodes.new("ShaderNodeNormalMap")
    t.links.new(bumps.outputs[0], nm.inputs["Color"])
    t.links.new(nm.outputs[0], main.inputs["Normal"])
    for o in (skier, *others):
        o.rotation_mode = "XYZ"
        o.data.materials.clear()
        o.data.materials.append(m)
    back = skier.copy()
    s.collection.objects.link(back)
    back.parent = None
    back.modifiers.clear()
    back.location, back.rotation_euler = (1.5, 0, 0), (0, 0, np.pi)
    side = back.copy()
    s.collection.objects.link(side)
    side.location, side.rotation_euler = (3.0, 0, 0), (0, 0, np.pi / 2)
    for i, o in enumerate(others):
        o.location, o.rotation_euler = (4.3 + 1.3 * i, 0, 0), (0, 0, np.pi)
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = 1900, 700, 100
    camera = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    camera.data.type, camera.data.ortho_scale = "ORTHO", 6.2
    camera.location, camera.rotation_euler = (2.7, -8, 1.95), (np.radians(82), 0, 0)
    s.collection.objects.link(camera)
    s.camera = camera
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.5, (0.9, 0.2, 0.6)
    s.collection.objects.link(sun)
    s.world.color = (0.35, 0.42, 0.55)
    s.view_settings.view_transform = "Standard"
    s.cycles.samples = 24
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--preview"]:
        preview(sys.argv[2])
    else:
        main()
