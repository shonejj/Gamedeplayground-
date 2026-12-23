"""Turn any animated 3D model into an 8-direction pixel-art sprite sheet.

    python tools/sprites/render_sprites.py art/models/hero.glb game/assets/sprites/hero \
        --anim idle:4 --anim walk:8 --anim jump:2:once

Writes <out>.png and <out>.json. Works with .glb, .gltf, .fbx and .blend files.
Sheet layout: one row per direction, one column per frame, animations side by side.
Row 0 faces the camera; each next row turns the character 45 degrees to its left.
"""
import argparse
import json
import math
import sys
import tempfile
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from palette import PALETTE, rgb  # noqa: E402

DIRECTIONS = 8


def toon_material(mat):
    """Replace a material with three flat light steps, so edges stay crisp."""
    colour, image = (0.8, 0.8, 0.8, 1), None
    if mat.node_tree:
        for n in mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                colour = tuple(n.inputs["Base Color"].default_value)
                for link in n.inputs["Base Color"].links:
                    image = getattr(link.from_node, "image", None)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    new, link = nt.nodes.new, nt.links.new
    geo, dot, ramp = new("ShaderNodeNewGeometry"), new("ShaderNodeVectorMath"), new("ShaderNodeValToRGB")
    dot.operation = "DOT_PRODUCT"
    d = (-0.45, -0.62, 0.64)
    dot.inputs[1].default_value = d
    ramp.color_ramp.interpolation = "CONSTANT"
    e = ramp.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.34, 0.30, 0.46, 1)
    e[1].position, e[1].color = 0.12, (0.72, 0.70, 0.80, 1)
    top = e.new(0.62)
    top.color = (1.0, 1.0, 1.0, 1)
    mix, emit, out = new("ShaderNodeVectorMath"), new("ShaderNodeEmission"), new("ShaderNodeOutputMaterial")
    mix.operation = "MULTIPLY"
    link(geo.outputs["Normal"], dot.inputs[0])
    link(dot.outputs["Value"], ramp.inputs["Fac"])
    link(ramp.outputs["Color"], mix.inputs[0])
    if image:
        tex = new("ShaderNodeTexImage")
        tex.image, tex.interpolation = image, "Closest"
        link(tex.outputs["Color"], mix.inputs[1])
    else:
        mix.inputs[1].default_value = colour[:3]
    link(mix.outputs["Vector"], emit.inputs["Color"])
    link(emit.outputs["Emission"], out.inputs["Surface"])


def render_rows(job):
    """Runs in a worker process: render every frame for some directions."""
    import bpy
    from mathutils import Vector

    a, rows, tmp = job
    path = str(Path(a["model"]).resolve())
    if path.endswith(".blend"):
        bpy.ops.wm.open_mainfile(filepath=path)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if path.endswith(".fbx"):
            bpy.ops.import_scene.fbx(filepath=path)
        else:
            bpy.ops.import_scene.gltf(filepath=path)
    scene = bpy.context.scene
    for m in bpy.data.materials:
        toon_material(m)

    pivot = bpy.data.objects.new("Pivot", None)
    scene.collection.objects.link(pivot)
    for o in list(scene.objects):
        if o.parent is None and o is not pivot and o.type in {"MESH", "ARMATURE", "EMPTY"}:
            o.parent = pivot
    pivot.scale = (a["scale"],) * 3
    rig = next((o for o in scene.objects if o.type == "ARMATURE"), None)
    if rig and rig.animation_data:
        for t in list(rig.animation_data.nla_tracks):
            rig.animation_data.nla_tracks.remove(t)

    size, pitch = a["size"], math.radians(a["pitch"])
    cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam"))
    scene.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", size / a["ppu"]
    centre = Vector((0, 0, (a["origin_y"] - size / 2) / a["ppu"] / math.cos(pitch)))
    cam.location = centre + Vector((0, -math.cos(pitch), math.sin(pitch))) * 20
    cam.rotation_euler = (math.pi / 2 - pitch, 0, 0)
    scene.camera = cam

    r = scene.render
    r.engine, r.film_transparent = "CYCLES", True
    r.resolution_x = r.resolution_y = size
    r.resolution_percentage, r.threads_mode, r.threads = 100, "FIXED", 1
    r.use_persistent_data = True
    r.image_settings.file_format, r.image_settings.color_mode = "PNG", "RGBA"
    c = scene.cycles
    c.device, c.samples, c.use_denoising, c.use_adaptive_sampling = "CPU", 1, False, False
    c.pixel_filter_type, c.max_bounces = "BOX", 0
    c.filter_width = 0.01
    scene.view_settings.view_transform = "Standard"

    for row in rows:
        pivot.rotation_euler = (0, 0, math.radians(360 / DIRECTIONS * row))
        col = 0
        for anim in a["anims"]:
            if rig and rig.animation_data:
                act = next((x for x in bpy.data.actions if x.name.split("|")[-1].lower() == anim["name"].lower()), None)
                if act is None:
                    raise SystemExit(f"animation '{anim['name']}' not found. Model has: {[x.name for x in bpy.data.actions]}")
                rig.animation_data.action = act
                if getattr(act, "slots", None):
                    rig.animation_data.action_slot = act.slots[0]
                start, end = act.frame_range
            for f in range(anim["frames"]):
                if rig and rig.animation_data:
                    span = anim["frames"] if anim["loop"] else max(anim["frames"] - 1, 1)
                    at = start + (end - start) * f / span
                    scene.frame_set(int(at), subframe=at - int(at))
                r.filepath = f"{tmp}/{row}_{col}.png"
                bpy.ops.render.render(write_still=True)
                col += 1
    return len(rows)


def pixel_finish(img, outline):
    """Hard alpha, snap to the palette, then add a 1-pixel outline."""
    px = np.array(img.convert("RGBA")).astype(int)
    solid = px[..., 3] > 127
    pal = np.array([rgb(n) for n in PALETTE])
    dist = ((px[:, :, None, :3] - pal[None, None]) ** 2 * np.array([2, 4, 3])).sum(-1)
    out = np.zeros_like(px)
    out[solid, :3] = pal[dist.argmin(-1)][solid]
    out[solid, 3] = 255
    if outline:
        p = np.pad(solid, 1)
        near = p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        edge = near & ~solid
        out[edge] = (*rgb(outline), 255)
    return Image.fromarray(out.astype("uint8"))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("model")
    p.add_argument("out")
    p.add_argument("--anim", action="append", required=True, help="name:frames or name:frames:once")
    p.add_argument("--size", type=int, default=64, help="frame size in pixels")
    p.add_argument("--ppu", type=int, default=32, help="pixels per world unit, same as the game")
    p.add_argument("--pitch", type=float, default=30, help="camera tilt in degrees")
    p.add_argument("--scale", type=float, default=1.0, help="resize the model")
    p.add_argument("--fps", type=int, default=10)
    p.add_argument("--outline", default="ink", help="palette colour, or 'none'")
    p.add_argument("--jobs", type=int, default=4)
    a = vars(p.parse_args())
    a["anims"] = []
    for spec in a["anim"]:
        name, frames, *rest = spec.split(":")
        a["anims"].append({"name": name, "frames": int(frames), "loop": rest != ["once"]})
    size = a["size"]
    a["origin_y"] = size - 8
    cols = sum(x["frames"] for x in a["anims"])
    sheet = Image.new("RGBA", (cols * size, DIRECTIONS * size))
    with tempfile.TemporaryDirectory() as tmp:
        jobs = [(a, list(range(i, DIRECTIONS, a["jobs"])), tmp) for i in range(min(a["jobs"], DIRECTIONS))]
        with ProcessPoolExecutor(len(jobs)) as ex:
            list(ex.map(render_rows, jobs))
        for row in range(DIRECTIONS):
            for col in range(cols):
                f = pixel_finish(Image.open(f"{tmp}/{row}_{col}.png"), None if a["outline"] == "none" else a["outline"])
                sheet.paste(f, (col * size, row * size))
    out = Path(a["out"])
    out.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out.with_suffix(".png"), optimize=True)
    start, anims = 0, {}
    for x in a["anims"]:
        anims[x["name"]] = {"start": start, "frames": x["frames"], "fps": a["fps"], "loop": x["loop"]}
        start += x["frames"]
    meta = {"frame_size": size, "columns": cols, "directions": DIRECTIONS, "pixels_per_unit": a["ppu"],
            "origin": [size // 2, a["origin_y"]], "animations": anims}
    out.with_suffix(".json").write_text(json.dumps(meta, indent=2) + "\n")
    print(f"wrote {out}.png  {sheet.width}x{sheet.height}, {cols * DIRECTIONS} frames")


if __name__ == "__main__":
    main()
