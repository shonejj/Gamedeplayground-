"""A small photo studio in Blender: photographs models with a path tracer, for textures the game can use.

What it takes is not a lit picture but what a game needs to light things itself: plain colour with soft
shade in the corners, and which way every spot faces.
"""
import bpy
import numpy as np


def reset(samples=24):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    import addon_utils

    addon_utils.enable("cycles")
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = samples
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 0
    s.cycles.transparent_max_bounces = 32
    s.render.film_transparent = True
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.view_settings.view_transform = "Standard"
    s.world = bpy.data.worlds.new("empty")
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.type = "ORTHO"
    camera.data.clip_end = 500
    s.collection.objects.link(camera)
    s.camera = camera
    return s


def paint(name="paint", reach=0.3, depth=0.75):
    """A material that shows vertex colours, darker in corners. set_look() switches it to show directions."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    new = t.nodes.new
    out, glow = new("ShaderNodeOutputMaterial"), new("ShaderNodeEmission")
    color, shade, mix = new("ShaderNodeVertexColor"), new("ShaderNodeAmbientOcclusion"), new("ShaderNodeVectorMath")
    color.layer_name = "Color"
    shade.inputs["Distance"].default_value = reach
    shade.samples = 8
    dim = new("ShaderNodeMapRange")
    dim.inputs["To Min"].default_value = 1 - depth
    mix.operation = "MULTIPLY"
    t.links.new(shade.outputs["AO"], dim.inputs["Value"])
    t.links.new(color.outputs["Color"], mix.inputs[0])
    t.links.new(dim.outputs["Result"], mix.inputs[1])
    where, view = new("ShaderNodeNewGeometry"), new("ShaderNodeVectorTransform")
    view.vector_type, view.convert_from, view.convert_to = "NORMAL", "WORLD", "CAMERA"
    half = new("ShaderNodeVectorMath")
    half.operation = "MULTIPLY_ADD"
    half.inputs[1].default_value = (0.5, 0.5, -0.5)
    half.inputs[2].default_value = (0.5, 0.5, 0.5)
    t.links.new(where.outputs["Normal"], view.inputs[0])
    t.links.new(view.outputs[0], half.inputs[0])
    t.links.new(glow.outputs[0], out.inputs[0])
    m["color"], m["facing"] = mix.name, half.name
    t.links.new(mix.outputs[0], glow.inputs["Color"])
    return m


def set_look(which):
    """which: "color" or "facing"."""
    s = bpy.context.scene
    s.view_settings.view_transform = "Raw" if which == "facing" else "Standard"
    for m in bpy.data.materials:
        if "color" in m:
            t = m.node_tree
            glow = next(n for n in t.nodes if n.type == "EMISSION")
            t.links.new(t.nodes[m[which]].outputs[0], glow.inputs["Color"])


def shoot(path, width, height, span):
    """span: metres shown across the picture. Returns the picture, 0..1, top row first."""
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y = width, height
    s.camera.data.sensor_fit = "HORIZONTAL"
    s.camera.data.ortho_scale = span
    s.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    from PIL import Image

    return np.asarray(Image.open(path).convert("RGBA")).astype(float) / 255


def mesh_object(name, verts, faces, colors, material=None, smooth=False):
    """Blender's own axes: z up. colors: one linear rgb per vertex."""
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    rgba = np.ones((len(verts), 4), "f")
    rgba[:, :3] = colors
    layer.data.foreach_set("color", rgba.ravel())
    if smooth:
        mesh.polygons.foreach_set("use_smooth", np.ones(len(mesh.polygons), bool))
    if material:
        mesh.materials.append(material)
    return bpy.data.objects.new(name, mesh)


def spread(rgba, steps=24):
    """Let colour bleed out under the see-through parts, so far-away pictures get no dark rims."""
    from scipy.ndimage import distance_transform_edt

    solid = rgba[..., 3] > 0.35
    if not solid.any():
        return rgba
    index = distance_transform_edt(~solid, return_distances=False, return_indices=True)
    out = rgba.copy()
    out[..., :3] = rgba[index[0], index[1]][..., :3]
    return out
