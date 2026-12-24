"""Ảnh kiểm tra trong Blender từ chính file glb đã xuất.
blender --background --factory-startup --python preview.py -- ten.png glb1 glb2 ...  (vd. pine_a)"""
import math
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
from mathutils import Vector
import lib_scene as S


def place(name, x):
    """Nhập glb, xếp lod0/lod1 cạnh nhau; trả về mép phải và chiều cao."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(S.OUT, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    top = 0.0
    # Màu đỉnh của lá là dữ liệu gió, trong game không nhân vào màu: ngắt ra để xem đúng màu thật.
    for m in {s.material for o in new for s in o.material_slots if s.material and s.material.name.startswith("leaves")}:
        base = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"]
        img = next(n for n in m.node_tree.nodes if n.type == "TEX_IMAGE")
        nt = m.node_tree
        nt.links.new(img.outputs["Color"], base)
        # Shader lá trong game giữ nguyên pháp tuyến khối tán ở cả hai mặt; Blender tự lật nên phải lật lại.
        geo, k, v = nt.nodes.new("ShaderNodeNewGeometry"), nt.nodes.new("ShaderNodeMath"), nt.nodes.new("ShaderNodeVectorMath")
        k.operation, v.operation = "MULTIPLY_ADD", "SCALE"
        k.inputs[1].default_value, k.inputs[2].default_value = -2.0, 1.0
        nt.links.new(geo.outputs["Backfacing"], k.inputs[0])
        nt.links.new(geo.outputs["Normal"], v.inputs[0])
        nt.links.new(k.outputs[0], v.inputs["Scale"])
        nt.links.new(v.outputs[0], base.node.inputs["Normal"])
    for o in sorted((o for o in new if o.type == "MESH" and not o.name.startswith("Icosphere")), key=lambda o: o.name):
        box = [o.matrix_world @ Vector(c) for c in o.bound_box]
        lo, hi = min(c.x for c in box), max(c.x for c in box)
        root = o.parent or o
        root.location.x += x - lo
        # Vũ khí có gốc ở tay cầm nên phần dưới nằm dưới đất; nâng lên cho thấy hết.
        low = min(c.z for c in box)
        root.location.z += -low if low < -0.35 or name == "axe" else 0.0
        x += hi - lo + 0.12 * max(1.0, hi - lo)
        top = max(top, max(c.z for c in box))
    return x, top


def main():
    out, *names = sys.argv[sys.argv.index("--") + 1:]
    S.reset()
    x = top = 0.0
    for n in names:
        x, h = place(n, x)
        top = max(top, h)
    for im in bpy.data.images:
        im.alpha_mode = "CHANNEL_PACKED"
    bpy.ops.mesh.primitive_plane_add(size=200)
    ground = bpy.data.materials.new("ground")
    ground.node_tree.nodes[0].inputs["Base Color"].default_value = (0.06, 0.07, 0.05, 1)
    bpy.context.object.data.materials.append(ground)
    w = bpy.data.worlds.new("w")
    bpy.context.scene.world = w
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.30, 0.40, 0.55, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy, sun.data.color, sun.data.angle = 3.6, (1.0, 0.86, 0.68), 0.02
    sun.rotation_euler = (math.radians(52), 0, math.radians(142))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type = "ORTHO"
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y = 1400, 800
    cam.data.ortho_scale = max(x, top * 1.12 * 1.75) * 1.02 / float(os.environ.get('ZOOM', 1))
    # Biến môi trường ZOOM, PX, PZ, YAW, CLIP, FRAME để soi cận cảnh.
    # Đứng ở +Y nhìn về -Y: thấy mặt trước (model quay về +Y Blender = -Z Godot).
    pitch = math.radians(8)
    mid = Vector((x / 2, 0, top * 0.5)) + Vector((float(os.environ.get('PX', 0)), 0, float(os.environ.get('PZ', 0))))
    turn = math.radians(float(os.environ.get("YAW", 0)))
    cam.location = mid + Vector((math.sin(turn) * math.cos(pitch), math.cos(turn) * math.cos(pitch), math.sin(pitch))) * 40
    cam.rotation_euler = (math.pi / 2 - pitch, 0, math.pi - turn)
    for o in (sun, cam):
        sc.collection.objects.link(o)
    sc.camera = cam
    sc.render.engine = "BLENDER_EEVEE"
    sc.view_settings.view_transform = "Standard"
    sc.render.filepath = os.path.join(S.ROOT, "captures", out)
    bpy.ops.render.render(write_still=True)


main()
