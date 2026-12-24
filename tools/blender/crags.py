"""Đá sườn dốc: vách phiến xếp lớp và cụm đá vỡ, mỗi thứ có lod1 giảm lưới từ lod0."""
import math
import bpy
import numpy as np
import lib_bake as B
import lib_scene as S
import lib_tex as T
from stones import decimate, shade


def chunk(rng, center, size, turn, cuts, detail=3):
    """Khối đá góc cạnh: khối hộp bo bị phạt bởi các mặt phẳng, rồi xoay và đặt vào chỗ."""
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=1.0)
    ob = bpy.context.object
    p = np.array([v.co for v in ob.data.vertices])
    p = np.sign(p) * np.abs(p) ** 0.62
    p /= np.abs(p).max()
    for _ in range(cuts):
        n = rng.normal(size=3) * (1, 1, 0.7)
        n /= np.linalg.norm(n)
        over = np.maximum(p @ n - rng.uniform(0.72, 0.98), 0)
        p -= over[:, None] * n * 0.97
    p = p * size
    # Gờ lớp ngang: mỗi tầng thụt ra thụt vào.
    p[:, :2] *= 1 + 0.05 * np.sign(np.sin(p[:, 2:3] * 7.0 + rng.uniform(0, 6)))
    (cx, sx), (cz, sz) = [(math.cos(a), math.sin(a)) for a in turn]
    p = p @ np.array(((1, 0, 0), (0, cx, sx), (0, -sx, cx))) @ np.array(((cz, sz, 0), (-sz, cz, 0), (0, 0, 1)))
    ob.data.vertices.foreach_set("co", (p + center).ravel())
    ob.data.update()
    return ob


def build(name, parts, tris, low, seed, floor, **kw):
    """Gộp các khối, giảm lưới, nướng đá. lod1 dùng chung UV nên chung texture."""
    share = tris // len(parts)
    for ob in parts:
        decimate(ob, share)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    ob = parts[0]
    for v in ob.data.vertices:
        v.co.z = max(v.co.z, floor)
    shade(ob, 40)
    B.unwrap(ob, 62)
    ob.name = ob.data.name = "lod0"
    ob.data.uv_layers.active.name = "UVMap"
    alb, nor, orm, _ = B.stone_maps(ob, 256, seed, **kw)
    ob.data.materials.clear()
    ob.data.materials.append(S.material("stone", alb, normal=nor, orm=orm, prefix=name))
    far = ob.copy()
    far.data = ob.data.copy()
    bpy.context.scene.collection.objects.link(far)
    decimate(far, low)
    far.name = far.data.name = "lod1"
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def cliff_a():
    """Vách đá phiến cao 2,6 m ngả về phía dốc, chôn chân 0,8 m."""
    S.reset()
    rng = np.random.default_rng(61)
    parts = [chunk(rng, c, s, t, 9) for c, s, t in (
        ((-0.9, -0.1, 0.55), (1.15, 0.80, 1.45), (0.16, 0.12)), ((0.75, 0.15, 0.25), (1.05, 0.90, 1.10), (0.22, -0.25)),
        ((0.05, 0.75, 0.0), (1.30, 0.60, 0.62), (0.10, 0.1)), ((-2.05, 0.2, 0.0), (0.65, 0.65, 0.75), (0.2, 0.5)), ((1.95, 0.35, -0.1), (0.60, 0.55, 0.55), (0.1, -0.6)))]
    return build("cliff_a", parts, 255, 56, 61, -0.85, moss=0.35, moss_top=0.30, ground=-0.2, ao_dist=0.9)


def rocks_a():
    """Cụm đá vỡ năm hòn quây quanh một hòn lớn."""
    S.reset()
    rng = np.random.default_rng(83)
    parts = [chunk(rng, c, s, t, 8, 2) for c, s, t in (
        ((0, 0, 0.30), (0.72, 0.60, 0.62), (0.25, 0.3)), ((0.95, 0.20, 0.10), (0.42, 0.36, 0.34), (-0.2, 1.0)),
        ((-0.80, 0.45, 0.12), (0.46, 0.40, 0.40), (0.3, -0.5)), ((0.25, 0.90, 0.03), (0.34, 0.28, 0.24), (0.1, 0.2)), ((-0.45, -0.75, 0.04), (0.36, 0.30, 0.26), (-0.3, 0.8)))]
    return build("rocks_a", parts, 250, 56, 83, -0.18, moss=0.45, moss_top=0.32)


BUILD = {"cliff_a": cliff_a, "rocks_a": rocks_a}
