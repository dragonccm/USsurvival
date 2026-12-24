"""Nướng texture: quét tam giác vào không gian UV hoặc mặt phẳng chiếu, che khuất môi trường, chất liệu đá."""
import math
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
import lib_tex as T


def unwrap(ob, angle=50, margin=0.02):
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, scale_to_bounds=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)


def raster(tris2d, attrs, w, h, depth=None, accept=None):
    """tris2d (n, 3, 2) theo texel, attrs (n, 3, k) nội suy. depth (n, 3): lớn hơn = gần hơn.
    accept(attr) -> mask cho phép loại texel trong suốt. Trả về (ảnh k kênh, mask)."""
    out = np.zeros((h, w, attrs.shape[2]))
    mask = np.zeros((h, w), bool)
    zbuf = np.full((h, w), -np.inf)
    for i, t in enumerate(tris2d):
        x0, y0 = np.maximum(np.floor(t.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(t.max(0)).astype(int) + 1, (w, h))
        det = (t[1, 0] - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (t[1, 1] - t[0, 1])
        if x0 >= x1 or y0 >= y1 or abs(det) < 1e-9:
            continue
        y, x = np.mgrid[y0:y1, x0:x1] + 0.5
        b1 = ((x - t[0, 0]) * (t[2, 1] - t[0, 1]) - (t[2, 0] - t[0, 0]) * (y - t[0, 1])) / det
        b2 = ((t[1, 0] - t[0, 0]) * (y - t[0, 1]) - (x - t[0, 0]) * (t[1, 1] - t[0, 1])) / det
        b = np.stack([1 - b1 - b2, b1, b2], -1)
        m = (b > -0.02).all(-1)
        z = b @ depth[i] if depth is not None else np.zeros(m.shape)
        m &= z >= zbuf[y0:y1, x0:x1]
        a = b @ attrs[i]
        if accept is not None:
            m &= accept(a)
        out[y0:y1, x0:x1][m] = a[m]
        zbuf[y0:y1, x0:x1][m] = z[m]
        mask[y0:y1, x0:x1] |= m
    return out, mask


def corner_arrays(ob):
    """Mảng theo góc tam giác: uv, vị trí, pháp tuyến, chỉ số đỉnh."""
    me = ob.data
    me.calc_loop_triangles()
    tl = np.array([t.loops for t in me.loop_triangles])
    tv = np.array([t.vertices for t in me.loop_triangles])
    uv = np.empty(len(me.loops) * 2)
    me.uv_layers.active.data.foreach_get("uv", uv)
    pos = np.array([v.co for v in me.vertices])
    nrm = np.array([v.normal for v in me.vertices])
    return uv.reshape(-1, 2)[tl], pos[tv], nrm[tv], tv


def vertex_ao(ob, dist=0.6, rays=48, ground=None):
    """Che khuất theo đỉnh bằng dò tia; ground = độ cao mặt đất cũng chắn sáng."""
    me = ob.data
    me.calc_loop_triangles()
    vs = [v.co.copy() for v in me.vertices]
    bvh = BVHTree.FromPolygons(vs, [tuple(t.vertices) for t in me.loop_triangles])
    k = np.arange(rays) + 0.5
    ph, th = np.arccos(1 - 2 * k / rays), math.pi * (1 + 5 ** 0.5) * k
    dirs = np.stack([np.cos(th) * np.sin(ph), np.sin(th) * np.sin(ph), np.cos(ph)], -1)
    out = np.ones(len(vs))
    for i, v in enumerate(me.vertices):
        n = np.array(v.normal)
        hit = tot = 0.0
        o = v.co + v.normal * 0.004
        for d in dirs:
            c = float(d @ n)
            if c <= 0.05:
                continue
            tot += c
            q = bvh.ray_cast(o, d.tolist(), dist)
            if q[0] is not None:
                hit += c * (1 - 0.5 * q[3] / dist)
            elif ground is not None and d[2] < 0 and (o.z - ground) < -d[2] * dist:
                hit += c * 0.8
        out[i] = 1 - hit / max(tot, 1e-6)
    return out


def ao_to_colors(ob, dist, floor, rays=48, ground=None):
    """Che khuất vào màu đỉnh: dùng khi nhiều phần lưới chung một vùng texture."""
    ao = floor + (1 - floor) * vertex_ao(ob, dist, rays, ground)
    rgba = np.stack([ao, ao, ao, np.ones_like(ao)], -1).astype(np.float32)
    ob.data.color_attributes[0].data.foreach_set("color", rgba.ravel())


def bake_attrs(ob, w, h, extra=None):
    """Ảnh vị trí, pháp tuyến và các kênh phụ theo đỉnh trong không gian UV."""
    uv, pos, nrm, tv = corner_arrays(ob)
    px = np.stack([uv[..., 0] * w, (1 - uv[..., 1]) * h], -1)
    ch = [pos, nrm]
    if extra is not None:
        ch.append(extra[tv][..., None])
    img, mask = raster(px, np.concatenate(ch, -1), w, h)
    img = T.dilate(img, mask, 4)
    return img[..., :3], img[..., 3:6], (img[..., 6] if extra is not None else None), mask


STONE = [(0.0, (0.17, 0.17, 0.19)), (0.35, (0.31, 0.31, 0.33)), (0.65, (0.43, 0.42, 0.42)), (1.0, (0.60, 0.58, 0.55))]


def stone_maps(ob, res, seed, carve=None, moss=0.5, moss_top=0.3, scale=1.0, ground=0.0, relief=3.0, ao_dist=0.6):
    """Đá granite phong hoá: vân nhiễu 3D nên không lộ đường nối, cạnh sứt sáng màu, rêu bám chân và mặt ngửa.
    carve(pos, nrm) -> (độ sâu khắc 0..1, phát sáng rgb | None). Trả về albedo, normal, orm, emission."""
    ao_v = vertex_ao(ob, ao_dist, ground=ground)
    pos, nrm, ao, mask = bake_attrs(ob, res, res, ao_v)
    p = pos * scale
    big = T.fbm(p, 1.6, 4, seed)
    grain = T.fbm(p, 14.0, 3, seed + 50)
    ridge = np.abs(T.fbm(p * [1, 1, 0.7], 2.6, 4, seed + 90) - 0.5) * 2
    # Chỉ để lộ từng đoạn vết nứt, tránh vòng kín trông như đường đồng mức.
    crack = (1 - T.step(0.0, 0.05, ridge)) * T.step(0.50, 0.62, T.fbm(p, 1.7, 2, seed + 130))
    height = big * 1.1 + grain * 0.8 - crack * 0.9
    tone = np.clip(big * 0.75 + grain * 0.55 - 0.16, 0, 1)
    worn = (1 - T.step(0.5, 3.0, T.edge_distance(mask, 4))) * T.step(0.35, 0.6, grain)
    col = T.ramp(tone, STONE) * T.mix((1.03, 1.0, 0.95), (0.92, 0.98, 1.08), T.noise3(p, 0.9, seed + 5))
    col = T.mix(col, (0.62, 0.61, 0.58), worn * 0.45)
    col = col * (1 - 0.55 * crack[..., None])
    # Địa y vàng xám: đốm nhỏ, chỉ nơi thoáng.
    lichen = T.step(0.58, 0.70, T.fbm(p, 9.0, 4, seed + 200) * 0.7 + T.fbm(p, 2.2, 2, seed + 210) * 0.36) * T.step(0.5, 0.7, ao)
    col = T.mix(col, (0.52, 0.51, 0.39), lichen * 0.5)
    emission = None
    if carve is not None:
        depth, glow = carve(pos, nrm)
        height = height * (1 - 0.5 * depth) - depth * 2.2
        col = T.mix(col, col * 0.42, depth)
        emission = glow
    base = 1 - T.step(0.0, 0.9, pos[..., 2] - ground)
    up = T.step(0.35, 0.85, nrm[..., 2])
    mn = T.fbm(p, 4.0, 4, seed + 300)
    m = T.step(0.52, 0.64, mn * 0.75 + base * moss * 0.55 + up * moss_top + crack * 0.10 - 0.05)
    col = T.mix(col, T.ramp(T.fbm(p, 22, 2, seed + 400), [(0.2, (0.11, 0.14, 0.07)), (0.8, (0.30, 0.34, 0.17))]), m)
    height = height + m * (0.5 + 0.8 * T.fbm(p, 24, 2, seed + 401))
    col = col * (0.42 + 0.58 * ao)[..., None]
    rough = np.clip(0.86 - 0.12 * worn + 0.12 * m - 0.10 * grain, 0.5, 1)
    orm = np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1)
    return T.quantize(np.clip(col, 0, 1), 40), T.normal_map(height, relief * 0.5), orm, emission
