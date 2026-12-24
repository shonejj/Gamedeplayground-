"""Export the rock pieces of cliffs.py with soft shade in their cracks, as rocks.glb.

    python tools/world/make_cliffs.py
"""
from pathlib import Path

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

import cliffs

OUT = Path(__file__).parents[2] / "game/mountain/world/rocks.glb"


def shade(verts, normals, reach, floor=None):
    """How much open sky every corner sees, 0..1."""
    flat = verts.reshape(-1, 3)
    tree = BVHTree.FromPolygons([tuple(v) for v in flat], [(i, i + 1, i + 2) for i in range(0, len(flat), 3)])
    rng = np.random.default_rng(1)
    ways = rng.normal(size=(26, 3))
    ways /= np.linalg.norm(ways, axis=1)[:, None]
    out = np.zeros((len(verts), 3))
    for i, (tri, n) in enumerate(zip(verts, normals)):
        middle = tri.mean(0)
        up = ways * np.sign(ways @ n)[:, None] + n * 0.35
        for k in range(3):
            start = Vector(tri[k] + (middle - tri[k]) * 0.12 + n * 0.05)
            out[i, k] = np.mean([tree.ray_cast(start, Vector(w), reach)[0] is None for w in up])
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pieces = {f"cliff_{k}": (cliffs.cliff(100 + k), 7.0) for k in range(5)}
    pieces |= {f"cliff_far_{k}": (cliffs.cliff(100 + k, 2.0), 9.0) for k in range(5)}
    pieces |= {f"rock_{k}": (cliffs.boulder(200 + k), 0.9) for k in range(4)}
    for name, ((verts, normals), reach) in pieces.items():
        light = shade(verts, normals, reach)
        seen = light.max(1) > 0.13  # the rest is hidden between blocks
        verts, light = verts[seen], light[seen]
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([(p[0], -p[2], p[1]) for p in verts.reshape(-1, 3)], [], [(i, i + 1, i + 2) for i in range(0, len(verts) * 3, 3)])
        tone = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        rgba = np.repeat(light.reshape(-1, 1), 4, 1).astype("f")
        rgba[:, 3] = 1
        tone.data.foreach_set("color", rgba.ravel())
        bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, mesh))
        print(name, len(verts), "triangles", verts.reshape(-1, 3).min(0).round(1), verts.reshape(-1, 3).max(0).round(1))
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_materials="NONE",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_yup=True)


if __name__ == "__main__":
    main()
