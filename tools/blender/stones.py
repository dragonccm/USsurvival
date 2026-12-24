"""Đá tảng, bia rune, đá dựng và tàn tích đền. Texture nướng từ chất liệu 3D nên không có đường nối."""
import math
import random
import bpy
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring

GLOW = np.array((0.08, 0.86, 0.70))


def decimate(ob, tris):
    """Giảm lưới tới đúng ngân sách, giữ hình khối."""
    ob.data.calc_loop_triangles()
    n = len(ob.data.loop_triangles)
    if n <= tris:
        return
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.ratio = tris / n
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    ob.modifiers.clear()
    ob.data = me


def shade(ob, angle):
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))
    ob.data.set_sharp_from_angle(angle=math.radians(angle))


def finish(ob, name, res, seed, emission_strength=1.0, **kw):
    ob.name = ob.data.name = name
    ob.data.uv_layers.active.name = "UVMap"
    alb, nor, orm, emi = B.stone_maps(ob, res, seed, **kw)
    ob.data.materials.clear()
    ob.data.materials.append(S.material("stone", alb, normal=nor, orm=orm, emission=emi, emission_strength=emission_strength, prefix=name))
    return S.export(name)


def boulder(seed, size, cuts, tris):
    """Khối cầu bị phạt bởi các mặt phẳng ngẫu nhiên: ra mặt vỡ to rõ thay vì cục khoai tây."""
    rng = np.random.default_rng(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, radius=1.0)
    ob = bpy.context.object
    p = np.array([v.co for v in ob.data.vertices])
    for _ in range(cuts):
        n = rng.normal(size=3) * (1, 1, 0.8)
        n /= np.linalg.norm(n)
        d = rng.uniform(0.62, 0.86)
        over = np.maximum(p @ n - d, 0)
        p -= over[:, None] * n * 0.97
    p *= 1 + 0.10 * (T.fbm(p, 1.8, 3, seed) - 0.5)[:, None]
    p = p * size
    p[:, 2] = np.maximum(p[:, 2] + size[2] * 0.55, -0.18)
    ob.data.vertices.foreach_set("co", p.ravel())
    decimate(ob, tris)
    shade(ob, 58)
    B.unwrap(ob, 60)
    return ob


def rock_a():
    S.reset()
    return finish(boulder(7, (0.95, 0.80, 0.78), 13, 190), "rock_a", 256, 7, moss=0.45, moss_top=0.42)


def rock_b():
    S.reset()
    return finish(boulder(23, (1.45, 1.0, 0.52), 15, 190), "rock_b", 256, 23, moss=0.5, moss_top=0.36)


def slab(seed, height, rx, ry, power, profile, lean, chip):
    """Phiến đá dựng: loft dày theo biên dạng rồi sứt cạnh bằng nhiễu."""
    m = Mesh()
    levels = np.concatenate([[-0.3], np.linspace(0, 1, 26) ** 0.9 * height])
    rings = []
    for z in levels:
        t = max(z, 0) / height
        k = profile(t)
        rings.append(ring((lean[0] * z, lean[1] * z, z), rx * k[0], ry * k[1], 32, power))
    m.loft(rings, (0, 0, 1, 1), "stone", cap1=True)
    p = np.array(m.verts)
    c = np.stack([lean[0] * p[:, 2], lean[1] * p[:, 2]], -1)
    q = p[:, :2] - c
    corner = np.clip(np.abs(q[:, 0]) / rx + np.abs(q[:, 1]) / ry - 1.0, 0, 1)
    bite = T.step(0.52, 0.66, T.fbm(p, 2.6, 3, seed)) * corner * chip
    wob = 0.10 * (T.fbm(p, 1.4, 3, seed + 3) - 0.5)
    p[:, :2] = c + q * (1 - bite + wob)[:, None]
    m.verts = [tuple(v) for v in p]
    ob = m.to_object("slab", {})
    return ob


def runestone():
    S.reset()
    h = 2.65

    def profile(t):
        w = 0.90 + 0.12 * math.sin(min(t, 0.7) / 0.7 * math.pi) - 0.10 * t
        dome = math.sqrt(max(0.0, 1 - max(0.0, (t - 0.74) / 0.262) ** 2.3))
        return max(0.05, w * dome), max(0.12, (1 - 0.30 * t) * (0.35 + 0.65 * dome))
    ob = slab(31, h, 0.60, 0.20, 7.0, profile, (0.018, -0.02), 0.55)
    decimate(ob, 420)
    shade(ob, 50)
    # Mặt khắc chiếm gần nửa texture (khoảng 88 texel mỗi mét) để chữ rune còn đọc được.
    me = ob.data
    uv = me.uv_layers.active.data
    for poly in me.polygons:
        n = poly.normal
        for li in poly.loop_indices:
            x, y, z = me.vertices[me.loops[li].vertex_index].co
            v = 0.008 + (z + 0.3) / (h + 0.32) * 0.984
            if n.y > 0.45:
                u = 0.226 - x * 0.345
            elif n.y < -0.45:
                u = 0.668 + x * 0.31
            else:
                u = (0.895 if n.x > 0 else 0.964) + y * 0.115
            uv[li].uv = (u, v)
    path = C.smooth_path([(0.10, 0.62), (-0.12, 0.42), (-0.36, 0.40), (-0.455, 0.72), (-0.47, 1.25), (-0.43, 1.80), (-0.31, 2.20),
                          (0.02, 2.38), (0.35, 2.20), (0.46, 1.78), (0.49, 1.25), (0.47, 0.74), (0.37, 0.40), (0.13, 0.42), (-0.10, 0.64), (-0.20, 0.80)], 6)

    def carve(pos, nrm):
        x, z = pos[..., 0] - 0.018 * pos[..., 2], pos[..., 2]
        front = T.step(0.35, 0.6, nrm[..., 1])
        s, lat, d, total = C.path_coords(x, z, path)
        # Thân rắn thon về đuôi và phình ở đầu.
        w = 0.092 * T.step(-0.05, 0.42, s) * (1 + 0.35 * T.step(total - 0.24, total - 0.10, s) * (1 - T.step(total - 0.08, total, s)))
        rim = np.abs(np.abs(lat) - w)
        body = (1 - T.step(0.008, 0.021, rim)) * (d < w + 0.03)
        body = np.maximum(body, (1 - T.step(0.010, 0.022, np.abs(d - 0.05))) * (s > total - 0.001))
        text = C.rune_line(s - 0.42, lat, total - 0.42 - 0.30, 0.122, 5) * (d < w)
        eye = 1 - T.step(0.012, 0.026, np.hypot(s - (total - 0.10), lat - 0.03))
        tree = C.strokes(x, z, C.yggdrasil(0.015, 0.90, 1.12), 0.0135)
        # Rune mòn không đều: chỗ rực, chỗ gần tắt.
        uneven = 0.25 + 0.95 * T.step(0.30, 0.62, T.fbm(pos, 2.4, 3, 77))
        glow = np.clip(text * uneven + eye + tree * 0.5 * uneven + body * 0.10, 0, 1) * front
        return np.maximum(np.maximum(body * 0.75, text), np.maximum(tree, eye)) * front, glow[..., None] * GLOW
    return finish(ob, "runestone", 256, 31, 2.4, carve=carve, moss=0.75, moss_top=0.45, relief=2.6)


def standing_stone():
    S.reset()

    def profile(t):
        return 0.92 + 0.16 * math.sin(t * 2.6) - 0.58 * t ** 2.2, 1.0 - 0.45 * t ** 1.6
    ob = slab(52, 3.3, 0.50, 0.34, 3.4, profile, (0.05, 0.03), 0.75)
    decimate(ob, 300)
    shade(ob, 50)
    B.unwrap(ob, 60)

    def carve(pos, nrm):
        x, z = pos[..., 0] - 0.05 * pos[..., 2], pos[..., 2] - 1.95
        r, a = np.hypot(x, z), np.arctan2(z, x)
        # Mặt trời xoáy thời đồ đồng: xoắn ốc trong hai vòng tròn.
        spiral = np.abs(((r / 0.075 - a / (2 * math.pi)) % 1) - 0.5) * 2
        d = np.maximum(T.step(0.45, 0.75, spiral) * (r < 0.20), 1 - T.step(0.011, 0.024, np.abs(r - 0.255)))
        return d * T.step(0.35, 0.6, nrm[..., 1]) * T.step(0.30, 0.42, T.fbm(pos, 4, 3, 9)), None
    return finish(ob, "standing_stone", 256, 52, carve=carve, moss=0.7, moss_top=0.4)


def block(m, center, size, rot, rng, div=(1, 1, 1), jitter=0.02, taper=0.0, chip=0.0):
    """Khối đá đẽo méo tay. rot = góc quay quanh trục Y (cho đá vòm); taper thu mặt dưới."""
    nx, ny, nz = div
    ids = {}
    c, s = math.cos(rot), math.sin(rot)

    def v(i, j, k):
        if (i, j, k) not in ids:
            p = np.array((i / nx - 0.5, j / ny - 0.5, k / nz - 0.5)) * size
            p[0] *= 1 + taper * (k / nz - 0.5)
            corner = i in (0, nx) and j in (0, ny) and k in (0, nz)
            p += rng.normal(size=3) * jitter
            if corner and rng.random() < chip:
                p *= rng.uniform(0.70, 0.88, 3)
            ids[i, j, k] = m.vert((center[0] + p[0] * c + p[2] * s, center[1] + p[1], center[2] - p[0] * s + p[2] * c))
        return ids[i, j, k]
    quad = lambda q: m.face(q, [(0, 0), (1, 0), (1, 1), (0, 1)], "stone")
    for i in range(nx):
        for j in range(ny):
            quad([v(i, j, nz), v(i + 1, j, nz), v(i + 1, j + 1, nz), v(i, j + 1, nz)])
            quad([v(i, j, 0), v(i, j + 1, 0), v(i + 1, j + 1, 0), v(i + 1, j, 0)])
    for k in range(nz):
        for i in range(nx):
            quad([v(i, 0, k), v(i + 1, 0, k), v(i + 1, 0, k + 1), v(i, 0, k + 1)])
            quad([v(i + 1, ny, k), v(i, ny, k), v(i, ny, k + 1), v(i + 1, ny, k + 1)])
        for j in range(ny):
            quad([v(nx, j, k), v(nx, j + 1, k), v(nx, j + 1, k + 1), v(nx, j, k + 1)])
            quad([v(0, j + 1, k), v(0, j, k), v(0, j, k + 1), v(0, j + 1, k + 1)])


def ruin_pillar():
    S.reset()
    rng = np.random.default_rng(4)
    m = Mesh()
    block(m, (0, 0, 0.06), (1.30, 1.30, 0.52), 0, rng, (2, 2, 1), 0.02, chip=0.5)
    block(m, (0, 0, 0.42), (1.06, 1.06, 0.26), 0, rng, (2, 2, 1), 0.015, -0.08, chip=0.3)
    n = 12
    rings = []
    for z, r in ((0.50, 0.46), (0.66, 0.46), (0.72, 0.40), (1.5, 0.405), (1.56, 0.44), (1.94, 0.44), (2.0, 0.40), (3.1, 0.37)):
        rings.append(ring((0, 0, z), r, r, n))
    # Đỉnh gãy chéo, răng cưa.
    top = ring((0, 0, 3.35), 0.35, 0.35, n, tilt=(0.75, 0.35))
    rings.append([(x, y, z + rng.uniform(-0.13, 0.13)) for x, y, z in top])
    m.loft(rings, (0, 0, 1, 1), "stone", cap1=True)
    m.verts[-1] = (0.03, 0.02, 3.18)
    ob = m.to_object("p", {})
    shade(ob, 38)
    B.unwrap(ob, 66)

    def carve(pos, nrm):
        a, z = np.arctan2(pos[..., 1], pos[..., 0]), pos[..., 2]
        side = np.abs(nrm[..., 2]) < 0.6
        r = np.hypot(pos[..., 0], pos[..., 1]) < 0.52
        s = a * 0.44
        band = C.braid(s, z - 1.75, 0.44 * 2 * math.pi / 5, 0.095, 0.036) * (np.abs(z - 1.75) < 0.17)
        flute = T.step(0.80, 0.95, np.abs(np.sin(a * 6))) * (((z > 2.1) & (z < 3.0)) | ((z > 0.8) & (z < 1.45))) * 0.6
        runes = C.rune_line(s + 1.38, z - 0.585, 2.76, 0.12, 3)
        return np.maximum(np.maximum(band, flute), runes) * side * r, None
    return finish(ob, "ruin_pillar", 256, 4, carve=carve, moss=0.7, moss_top=0.35)


def ruin_arch():
    S.reset()
    rng = np.random.default_rng(12)
    m = Mesh()
    half, spring = 1.75, 2.55
    for side in (-1, 1):
        x = side * (half + 0.42)
        block(m, (x, 0, 0.02), (1.12, 1.12, 0.60), 0, rng, (2, 2, 1), 0.02, chip=0.5)
        z = 0.32
        for h in (0.80, 0.68, 0.72):
            block(m, (x + rng.uniform(-0.03, 0.03), rng.uniform(-0.03, 0.03), z + h / 2), (0.84, 0.82, h - 0.015), 0, rng, (1, 2, 1), 0.018, chip=0.22)
            z += h
        block(m, (x, 0, spring + 0.08), (1.02, 0.96, 0.20), 0, rng, (1, 1, 1), 0.012, 0.10, chip=0.2)
    # Vòm: đá nêm xếp theo cung; mất ba viên bên phải để ra dáng phế tích.
    n, r0, r1 = 11, half, half + 0.72
    for i in range(n):
        if i in (7, 8, 9):
            continue
        a = math.pi - math.pi * (i + 0.5) / n
        rm = (r0 + r1) / 2 + (0.09 if i == n // 2 else 0.0)
        w = math.pi / n * (r0 + r1) / 2
        sag = -0.05 if i == 6 else 0.0
        block(m, (math.cos(a) * rm, rng.uniform(-0.03, 0.03), spring + 0.18 + math.sin(a) * rm + sag),
              (w * 0.985, 0.78 + (0.10 if i == n // 2 else 0), (r1 - r0) * (1.12 if i == n // 2 else 1)), math.pi / 2 - a, rng, (1, 1, 1), 0.012,
              2 * (r1 - r0) / (r0 + r1), chip=0.18)
    # Viên rơi nằm dưới chân.
    block(m, (1.0, -0.95, 0.20), (0.62, 0.74, 0.60), 0.5, rng, (1, 1, 1), 0.03, 0.3, chip=0.4)
    ob = m.to_object("a", {})
    shade(ob, 40)
    B.unwrap(ob, 60, 0.006)

    def carve(pos, nrm):
        x, y, z = pos[..., 0], pos[..., 1], pos[..., 2] - spring - 0.18
        r, a = np.hypot(x, z), np.arctan2(z, x)
        face = (np.abs(nrm[..., 1]) > 0.7) & (z > 0.1) & (np.abs(y) < 0.6)
        ringm = C.braid(a * 2.1, r - 2.11, 2.1 * math.pi / 11, 0.105, 0.042) * (np.abs(r - 2.11) < 0.19) * face
        return ringm, None
    return finish(ob, "ruin_arch", 256, 12, carve=carve, moss=0.7, moss_top=0.35)


BUILD = {"rock_a": rock_a, "rock_b": rock_b, "runestone": runestone, "standing_stone": standing_stone,
         "ruin_pillar": ruin_pillar, "ruin_arch": ruin_arch}
