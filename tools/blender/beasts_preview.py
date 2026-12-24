"""Ảnh soi từng loài: hàng trên là ba góc cận, hàng dưới là các tư thế. blender -b --factory-startup --python beasts_preview.py -- thư_mục tên_glb ..."""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Matrix, Vector
import lib_scene as S

TOP = [(("idle", 0.2), 40), (("idle", 0.2), 90), (("idle", 0.2), 150)]
LOW = [(("eat", 0.5), 75), (("walk", 0.3), 90), (("run", 0.15), 90), (("run", 0.6), 60), (("attack", 0.45), 60), (("death", 1.0), 60)]


def main():
    folder, *names = sys.argv[sys.argv.index("--") + 1:]
    for name in names:
        shot(os.path.join(folder, name + ".png"), name)


def shot(out, name):
    S.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(S.OUT, name + ".glb"))
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    bodies = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith("Icosphere")]
    sc = bpy.context.scene
    actions = {a.name.split("_Armature")[0]: a for a in bpy.data.actions}
    if arm is None:
        rows = [TOP, [(("x", 0), a) for a in (0, 180, 60, 90)]]
    else:
        rows = [TOP, [p for p in LOW if p[0][0] in actions]]
    dg = bpy.context.evaluated_depsgraph_get()
    box = [b.matrix_world @ Vector(c) for b in bodies for c in b.bound_box]
    size = max(max(c[i] for c in box) - min(c[i] for c in box) for i in range(3))
    made, z = [], 0.0
    wide = 3 * size * 1.15
    for row, poses in enumerate(rows):
        k = 1.0 if row == 0 else 3 / len(poses)
        z -= size * k * (1.0 if row else 0)
        for i, ((clip, t), yaw) in enumerate(poses):
            if arm:
                act = actions[clip]
                arm.animation_data.action, arm.animation_data.action_slot = act, act.slots[0]
                f = act.frame_range[0] + (act.frame_range[1] - act.frame_range[0]) * t
                sc.frame_set(int(f), subframe=f % 1)
                dg = bpy.context.evaluated_depsgraph_get()
            x = (i + 0.5) * wide / len(poses)
            for b in bodies:
                ob = bpy.data.objects.new("pose", bpy.data.meshes.new_from_object(b.evaluated_get(dg)))
                ob.matrix_world = Matrix.Translation((x, -row * 2 * size, z)) @ Matrix.Scale(k, 4) @ Matrix.Rotation(math.radians(90 - yaw + 90), 4, "Z") @ b.matrix_world
                made.append(ob)
        bpy.ops.mesh.primitive_plane_add(size=1, location=(wide / 2, -row * 2 * size, z))
        bpy.context.object.scale = (wide * 1.1, size * 1.2, 1)
        gm = bpy.data.materials.new("g")
        next(n for n in gm.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value = (0.10, 0.14, 0.05, 1)
        bpy.context.object.data.materials.append(gm)
    for b in bodies:
        b.hide_render = True
    for ob in made:
        sc.collection.objects.link(ob)
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.40, 0.50, 0.66, 1)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.color = 3.4, (1.0, 0.92, 0.80)
    sun.rotation_euler = (math.radians(48), 0, math.radians(35))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    top, bottom = size * 0.95, z - 0.12 * size
    cam.data.ortho_scale = max(wide, (top - bottom) * 1.6)
    sc.render.resolution_x, sc.render.resolution_y = 1600, 1000
    pitch = math.radians(9)
    mid = Vector((wide / 2, 0, (top + bottom) / 2))
    cam.location = mid + Vector((0, -math.cos(pitch), math.sin(pitch))) * 40
    cam.rotation_euler = (math.pi / 2 - pitch, 0, 0)
    for o in (sun, cam):
        sc.collection.objects.link(o)
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = out
    bpy.ops.render.render(write_still=True)


main()
