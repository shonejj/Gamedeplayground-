"""Shared builder: turns a simple description of parts and poses into a rigged .glb model."""
import math
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from palette import rgb  # noqa: E402


def wave(t):
    """One full sine cycle for t in 0..1."""
    return math.sin(t * math.tau)


def material(name):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    lin = [((c / 255 + 0.055) / 1.055) ** 2.4 if c > 10 else c / 255 / 12.92 for c in rgb(name)]
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*lin, 1)
    return m


def build(out, bones, parts, anims):
    """bones: {name: (head, tail, parent)}
    parts: (shape, bone, colour, centre, size) with shape cube, ball, cone or spike. Models face -Y.
    anims: {name: (frames, loops, pose)} where pose(t) gives {bone: (swing, side, lift[, scale])}
    """
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.object.armature_add()
    rig = bpy.context.object
    rig.name = "Rig"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = rig.data.edit_bones
    eb.remove(eb[0])
    for name, (head, tail, parent) in bones.items():
        b = eb.new(name)
        b.head, b.tail = head, tail
        if parent:
            b.parent = eb[parent]
    bpy.ops.object.mode_set(mode="OBJECT")

    made = []
    for shape, bone, colour, loc, size in parts:
        if shape == "cube":
            bpy.ops.mesh.primitive_cube_add(size=1, location=loc)
        elif shape == "ball":
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5, segments=16, ring_count=10, location=loc)
        else:
            tilt = -0.9 if shape == "cone" else 0  # "spike" is an upright cone
            bpy.ops.mesh.primitive_cone_add(radius1=0.5, depth=1, vertices=10, location=loc, rotation=(tilt, 0, 0))
        o = bpy.context.object
        o.scale = size
        bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
        o.data.materials.append(material(colour))
        o.vertex_groups.new(name=bone).add(range(len(o.data.vertices)), 1.0, "REPLACE")
        made.append(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.object.join()
    body = bpy.context.object
    body.name = "Body"
    body.parent = rig
    body.modifiers.new("Rig", "ARMATURE").object = rig

    rig.animation_data_create()
    for name, (count, loops, pose) in anims.items():
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        rig.animation_data.action = act
        for f in range(count + 1):  # looping clips repeat their first pose at the end
            p = pose((f % count) / count if loops else f / count)
            for pb in rig.pose.bones:
                swing, side, lift, *scale = p.get(pb.name, (0, 0, 0))
                rest = pb.bone.matrix_local.to_3x3()
                world = Matrix.Rotation(-swing, 3, "X") @ Matrix.Rotation(-side, 3, "Y")
                pb.rotation_mode = "QUATERNION"
                pb.rotation_quaternion = (rest.inverted() @ world @ rest).to_quaternion()
                pb.location = rest.inverted() @ Vector((0, 0, lift))
                wide, tall = scale[0] if scale else (1, 1)
                pb.scale = (wide, tall, wide)  # bones point up, so their Y is height
                for path in ("rotation_quaternion", "location", "scale"):
                    pb.keyframe_insert(path, frame=f)
    bpy.context.scene.render.fps = 10
    out = Path(out).resolve()
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(out), export_animation_mode="ACTIONS")
    print("wrote", out)
