"""Scene, material, xuất glb và hậu kiểm file glb."""
import json
import os
import re
import struct
import tempfile
import zlib
import bpy
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets", "models")
# Lưới LOD tự sinh của Godot phá vỡ các tấm lá, nên tắt với cây cỏ.
FOLIAGE_IMPORT = {"meshes/generate_lods": "false"}
_tmp = tempfile.mkdtemp(prefix="ygg_tex_")
NEAREST, NEAREST_MIPMAP_LINEAR = 9728, 9986


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 50


def write_png(path, img):
    """PNG 8 bit không qua quản lý màu của Blender, để màu vẽ ra đúng từng bit."""
    a = np.clip(np.asarray(img, dtype=np.float64) * 255.0 + 0.5, 0, 255).astype(np.uint8)
    h, w, c = a.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), a.reshape(h, w * c)], axis=1).tobytes()

    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


def image(name, arr, data=False):
    path = os.path.join(_tmp, name + ".png")
    write_png(path, arr)
    im = bpy.data.images.load(path)
    im.name = name
    if data:
        im.colorspace_settings.name = "Non-Color"
    return im


def material(name, albedo, normal=None, orm=None, emission=None, emission_strength=1.0,
             roughness=0.9, cutout=False, prefix=""):
    """albedo/normal/orm/emission: mảng (h, w, 3|4) trong [0, 1], hàng 0 là mép trên ảnh.
    orm: G = roughness, B = metallic theo quy ước glTF."""
    m = bpy.data.materials.new(name)
    m.use_backface_culling = not cutout
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.5

    def tex(suffix, arr, data):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = image(f"{prefix or name}_{suffix}", arr, data)
        n.interpolation = "Closest"
        return n
    base = tex("albedo", albedo, False)
    nt.links.new(base.outputs["Color"], bsdf.inputs["Base Color"])
    if cutout:
        # Ngưỡng cứng: exporter đọc được nút Math này và ghi alphaMode MASK.
        cut = nt.nodes.new("ShaderNodeMath")
        cut.operation = "GREATER_THAN"
        cut.inputs[1].default_value = 0.5
        nt.links.new(base.outputs["Alpha"], cut.inputs[0])
        nt.links.new(cut.outputs[0], bsdf.inputs["Alpha"])
    if normal is not None:
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tex("normal", normal, True).outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    if orm is not None:
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(tex("orm", orm, True).outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
    if emission is not None:
        nt.links.new(tex("emission", emission, False).outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


def export(name, animated=False, tint=False, import_params=None):
    """tint = giữ màu đỉnh ở mọi surface (bóng che khuất nhân vào albedo)."""
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    part = os.path.join(_tmp, name + ".glb")
    bpy.ops.export_scene.gltf(
        filepath=part, export_format="GLB", export_yup=True, export_animations=animated,
        export_animation_mode="ACTIONS", export_vertex_color="ACTIVE", export_apply=False,
        export_optimize_animation_size=False, export_skins=animated, export_extras=False)
    gltf, blob = read_glb(part)
    _patch(gltf, tint)
    write_glb(path, gltf, blob)
    write_import(name, import_params or {})
    return summary(name, gltf)


def write_import(name, params):
    """Thiết lập nhập của Godot đi kèm glb. Texture nhúng không nén (3): nén VRAM làm nhoè texture 128-256 px
    và chế độ mặc định rải hàng chục file png ra thư mục model."""
    path = os.path.join(OUT, name + ".glb.import")
    head = (f'[remap]\n\nimporter="scene"\nimporter_version=1\ntype="PackedScene"\n\n'
            f'[deps]\n\nsource_file="res://assets/models/{name}.glb"\n\n')
    values = {}
    if os.path.exists(path):
        # Giữ uid và các mục Godot đã ghi, chỉ thay giá trị của mình. Giá trị từ điển có thể trải nhiều dòng.
        head, _, body = open(path, encoding="utf-8").read().partition("[params]")
        key = None
        for line in body.splitlines():
            m = re.match(r"([a-z_]+(?:/[a-z_]+)*)=(.*)", line)
            if m and (key is None or values[key].count("{") == values[key].count("}")):
                key = m[1]
                values[key] = m[2]
            elif key and line.strip():
                values[key] += "\n" + line
    values.update({"gltf/embedded_image_handling": "3", "import_script/path": '"res://assets/import_mipmaps.gd"', **params})
    with open(path, "w", encoding="utf-8") as f:
        f.write(head + "[params]\n\n" + "\n".join(f"{k}={v}" for k, v in values.items()) + "\n")


def _patch(g, tint):
    # Exporter không cho chọn bộ lọc thu nhỏ: giữ mipmap để không lấp lánh, vẫn nearest khi lại gần.
    for s in g.get("samplers", []):
        s["magFilter"], s["minFilter"] = NEAREST, NEAREST_MIPMAP_LINEAR
    # Chỉ lá mới dùng màu đỉnh (độ đung đưa); để lại ở thân thì vật liệu mặc định bị nhuộm màu.
    for m in g["meshes"]:
        for p in m["primitives"]:
            if g["materials"][p["material"]]["name"] != "leaves" and not tint:
                p["attributes"].pop("COLOR_0", None)


def read_glb(path):
    d = open(path, "rb").read()
    n = struct.unpack_from("<I", d, 12)[0]
    return json.loads(d[20:20 + n]), d[28 + n:]


def write_glb(path, g, blob):
    js = json.dumps(g, separators=(",", ":")).encode()
    js += b" " * (-len(js) % 4)
    body = struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(blob), 0x004E4942) + blob
    # Ghi qua file tạm rồi đổi tên: tiến trình khác không bao giờ đọc phải glb dở dang.
    with open(path + ".part", "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 12 + len(body)) + body)
    os.replace(path + ".part", path)


def summary(name, g):
    acc = g["accessors"]
    tris = {}
    lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    for n in g["nodes"]:
        if "mesh" in n:
            prims = g["meshes"][n["mesh"]]["primitives"]
            tris[n["name"]] = {g["materials"][p["material"]]["name"]: acc[p["indices"]]["count"] // 3 for p in prims}
            for p in prims:
                a = acc[p["attributes"]["POSITION"]]
                lo, hi = np.minimum(lo, a["min"]), np.maximum(hi, a["max"])
    return {"name": name, "tris": tris, "min": lo.round(2).tolist(), "max": hi.round(2).tolist(),
            "clips": {a["name"]: round(max(acc[s["input"]]["max"][0] for s in a["samplers"]), 3)
                      for a in g.get("animations", [])}}
