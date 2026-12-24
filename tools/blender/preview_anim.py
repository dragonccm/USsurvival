"""Dải khung hình của các clip, nhìn từ bên phải nhân vật.
blender --background --factory-startup --python preview_anim.py -- ten.png model clip1 clip2 ...
Biến môi trường: YAW, STEPS, DX (khoảng cách), HOLD="hand_r:axe,hand_l:shield", MODELS (thư mục glb)"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import lib_scene as S


def main():
    out, model, *clips = sys.argv[sys.argv.index("--") + 1:]
    steps = int(os.environ.get("STEPS", 8))
    yaw = math.radians(float(os.environ.get("YAW", 90)))
    folder = os.environ.get("MODELS", S.OUT)
    S.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(folder, model + ".glb"))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    body = next(o for o in bpy.data.objects if o.name.startswith(model) and o.type == "MESH")
    held = []
    for bone, item in (h.split(":") for h in os.environ.get("HOLD", "").split(",") if h):
        bpy.ops.import_scene.gltf(filepath=os.path.join(S.OUT, item + ".glb"))
        held.append((next(o for o in bpy.data.objects if o.name == item), bone))
    sc = bpy.context.scene
    actions = {a.name.split("_Armature")[0]: a for a in bpy.data.actions}
    dx, dz = float(os.environ.get("DX", 1.25)), 2.25
    right = Vector((-math.cos(yaw), math.sin(yaw), 0))
    made = []
    for row, clip in enumerate(clips):
        act = actions[clip]
        arm.animation_data.action = act
        arm.animation_data.action_slot = act.slots[0]
        a, b = act.frame_range
        for i in range(steps):
            f = a + (b - a) * i / (steps - 1)
            sc.frame_set(int(f), subframe=f % 1)
            dg = bpy.context.evaluated_depsgraph_get()
            shift = right * (i * dx) + Vector((0, 0, -row * dz))
            parts = [(body, body.matrix_world.copy())]
            for item, bone in held:
                # Cùng phép gắn mà BoneAttachment3D làm trong Godot: +Y của xương trùng +Y của vật.
                parts.append((item, arm.matrix_world @ arm.pose.bones[bone].matrix @ Matrix.Rotation(math.radians(-90), 4, "X")))
            for src, mat in parts:
                ob = bpy.data.objects.new("pose", bpy.data.meshes.new_from_object(src.evaluated_get(dg)))
                ob.matrix_world = Matrix.Translation(shift) @ mat
                made.append(ob)
        bpy.ops.mesh.primitive_plane_add(size=1, location=right * ((steps - 1) * dx / 2) + Vector((0, 0, -row * dz)))
        bpy.context.object.scale = (30, 30, 1) if row == len(clips) - 1 else ((steps + 1) * dx, 1.2, 1)
        bpy.context.object.rotation_euler.z = math.pi - yaw
    for ob in made:
        sc.collection.objects.link(ob)
    for o in [body, *(h[0] for h in held)]:
        o.hide_render = True
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.45, 0.52, 0.62, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 3.0
    sun.rotation_euler = (math.radians(45), 0, math.pi - yaw + 0.6)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    wide, tall = steps * dx + 0.2, len(clips) * dz + 0.1
    cam.data.ortho_scale = max(wide, tall)
    sc.render.resolution_x = 1600
    sc.render.resolution_y = int(1600 * tall / wide)
    pitch = math.radians(4)
    mid = right * ((steps - 1) * dx / 2) + Vector((0, 0, dz * 0.44 - (len(clips) - 1) * dz / 2))
    cam.location = mid + Vector((math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch))) * 30
    cam.rotation_euler = (math.pi / 2 - pitch, 0, math.pi - yaw)
    for o in (sun, cam):
        sc.collection.objects.link(o)
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.join(S.ROOT, "captures", out)
    bpy.ops.render.render(write_still=True)


main()
