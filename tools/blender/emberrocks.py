"""Đá và di vật của hai vùng đất mới: cột bazan, vòm và tháp đá đỏ, xương khổng lồ, đá than hồng, bia chìm trong đầm."""
import math
import bpy
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
from crags import chunk
from lib_mesh import Mesh, tube
from stones import decimate, shade, slab


def painted(ob, name, res, seed, paint, angle=45, low=0, unwrapped=False, ground=0.0, ao_dist=0.8, relief=1.5):
    """Trải UV, nướng vị trí/pháp tuyến/che khuất rồi tô bằng paint(pos, nrm, ao, seed) -> (màu, độ cao, nhám, phát sáng | None)."""
    shade(ob, angle)
    if not unwrapped:
        B.unwrap(ob, 60)
    ob.name = ob.data.name = "lod0" if low else name
    ob.data.uv_layers.active.name = "UVMap"
    pos, nrm, ao, _ = B.bake_attrs(ob, res, res, B.vertex_ao(ob, ao_dist, ground=ground))
    col, height, rough, glow = paint(pos, nrm, ao, seed)
    col = np.clip(col * (0.40 + 0.60 * ao)[..., None], 0, 1)
    orm = np.stack([np.ones_like(rough), rough, np.zeros_like(rough)], -1)
    kw = {} if glow is None else {"emission": T.quantize(np.clip(glow, 0, 1), 40)}
    ob.data.materials.clear()
    ob.data.materials.append(S.material("stone", T.quantize(col, 40), normal=T.normal_map(height, relief), orm=orm, prefix=name, **kw))
    if low:
        far = ob.copy()
        far.data = ob.data.copy()
        bpy.context.scene.collection.objects.link(far)
        decimate(far, low)
        far.name = far.data.name = "lod1"
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def solid(m):
    """Lưới dựng tay thành object trống vật liệu."""
    ob = m.to_object("part", {})
    bpy.context.view_layer.objects.active = ob
    return ob


def merge(parts):
    bpy.ops.object.select_all(action="DESELECT")
    for ob in parts:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    return parts[0]


def sandstone(pos, nrm, ao, seed):
    """Sa thạch: vân tầng ngang từ mận tím, đỏ son tới cam vàng; gờ hứng sáng, cát vàng đọng mặt ngửa."""
    warp = T.fbm(pos, 0.5, 3, seed)
    grain = T.fbm(pos, 11.0, 3, seed + 20)
    bed = pos[..., 2] * 1.9 + warp * 2.6
    tier = bed % 1
    band = T._hash(np.floor(bed).astype(int), np.zeros(bed.shape, int), np.zeros(bed.shape, int), seed)
    col = T.ramp(band * 0.75 + grain * 0.35, [(0.05, (0.34, 0.09, 0.11)), (0.35, (0.66, 0.20, 0.10)), (0.65, (0.88, 0.38, 0.15)), (1.0, (0.98, 0.64, 0.32))])
    groove = 1 - T.step(0.0, 0.14, tier)
    col = col * (1 - 0.50 * groove + 0.20 * T.step(0.78, 0.98, tier))[..., None] * (0.80 + 0.40 * grain)[..., None]
    sand = T.step(0.55, 0.85, nrm[..., 2] + (grain - 0.5) * 0.5)
    col = T.mix(col, (1.0, 0.72, 0.36), sand * 0.75)
    return col, grain * 1.1 - groove * 2.2 + band * 0.7, 0.88 - 0.1 * grain, None


def redarch_a():
    """Vòm đá đỏ: rộng 10 m, cao 6 m, đi xuyên qua được."""
    S.reset()
    rng = np.random.default_rng(5)
    path, radii = [], []
    for i in range(15):
        a = math.pi * i / 14
        thick = 1.05 + 0.85 * abs(math.cos(a)) ** 2.2
        path.append((-math.cos(a) * 4.1, 0.35 * math.sin(a * 2), -0.9 + math.sin(a) ** 0.72 * 5.9))
        radii.append((thick * rng.uniform(0.88, 1.12), thick * rng.uniform(0.95, 1.2)))
    m = Mesh()
    m.shell(tube(path, radii, 9, power=2.8), (0, 0, 1, 1), "stone")
    ob = solid(m)
    for v in ob.data.vertices:
        p = np.array(v.co)
        v.co += v.normal * float((T.fbm(p[None], 0.75, 3, 8)[0] - 0.5) * 0.9 + 0.13 * math.copysign(1, math.sin(p[2] * 3.4)))
    return painted(ob, "redarch_a", 256, 5, sandstone, 38, 58, ao_dist=1.6)


def redspire_a():
    """Tháp đá đỏ 8 m: cổ thắt, mũ đá cứng nhô ra."""
    S.reset()
    rng = np.random.default_rng(9)
    prof = ((-0.8, 2.3), (0.4, 1.95), (1.3, 1.45), (2.3, 1.62), (3.1, 1.12), (4.2, 1.30), (5.0, 0.82), (5.8, 0.98), (6.3, 1.42), (7.2, 1.30), (7.7, 0.55))
    m = Mesh()
    rings = []
    for z, r in prof:
        k = rng.uniform(0.86, 1.14, 9)
        rings.append([(0.10 * z + math.cos(math.tau * i / 9) * r * k[i], 0.05 * z + math.sin(math.tau * i / 9) * r * k[i] * 0.86, z) for i in range(9)])
    m.shell(rings, (0, 0, 1, 1), "stone")
    top = [m.vert(p) for p in rings[-1]]
    m.face(top, [(0, 0)] * 9, "stone")
    return painted(solid(m), "redspire_a", 256, 9, sandstone, 38, 56, ao_dist=1.4)


def redrock_a():
    """Cụm đá sa thạch thấp."""
    S.reset()
    rng = np.random.default_rng(12)
    ob = merge([chunk(rng, c, s, t, 8, 2) for c, s, t in (((0, 0, 0.45), (1.25, 0.95, 0.80), (0.12, 0.3)), ((1.35, 0.35, 0.12), (0.62, 0.52, 0.44), (-0.2, 1.0)), ((-1.05, 0.65, 0.10), (0.58, 0.50, 0.42), (0.2, -0.6)))])
    decimate(ob, 230)
    return painted(ob, "redrock_a", 128, 12, lambda p, n, a, s: sandstone(p * 1.5, n, a, s), 40, 48)


def basalt_paint(pos, nrm, ao, seed):
    """Bazan đen lam, đốt ngang, đỉnh cột bụi cát; than hồng le lói ở kẽ chân."""
    g, f = T.fbm(pos, 1.4, 4, seed), T.fbm(pos, 15.0, 3, seed + 7)
    col = T.ramp(g * 0.6 + f * 0.4, [(0.1, (0.055, 0.055, 0.095)), (0.5, (0.165, 0.155, 0.225)), (0.95, (0.40, 0.36, 0.44))])
    joint = 1 - T.step(0.0, 0.06, np.abs(((pos[..., 2] * 1.15 + g * 1.6) % 1) - 0.5))
    col = col * (1 - 0.6 * joint)[..., None]
    col = T.mix(col, (0.92, 0.60, 0.30), T.step(0.75, 0.95, nrm[..., 2]) * T.step(0.40, 0.62, g) * 0.7)
    hot = T.step(0.72, 0.38, ao) * T.step(1.3, 0.1, pos[..., 2]) * T.step(0.42, 0.62, T.fbm(pos, 2.2, 3, seed + 30))
    return col, f - joint * 1.6, 0.62 + 0.2 * f, hot[..., None] * np.array((1.0, 0.30, 0.04))


def basalt_a():
    """Bó cột bazan lục giác cao tới 4 m."""
    S.reset()
    rng = np.random.default_rng(21)
    m, r = Mesh(), 0.46
    cells = [(q, w) for q in range(-2, 3) for w in range(-2, 3) if abs(q + w) <= 2]
    for q, w in cells:
        x, y = r * 1.74 * (q + w / 2), r * 1.51 * w
        far = math.hypot(x, y)
        h = (4.1 - far * 1.35) * rng.uniform(0.68, 1.12)
        if h < 0.35:
            continue
        lean = np.array((x, y)) * 0.035
        ring = lambda z, k: [(x + lean[0] * z + math.cos(math.tau * i / 6 + 0.52) * r * k, y + lean[1] * z + math.sin(math.tau * i / 6 + 0.52) * r * k, z + (0.05 * math.cos(i * 2 + q) if z > 0 else 0)) for i in range(6)]
        m.shell([ring(-0.5, 1.0), ring(h, 0.97)], (0, 0, 1, 1), "stone")
        top = [m.vert(p) for p in ring(h, 0.97)]
        m.face(top, [(0, 0)] * 6, "stone")
    return painted(solid(m), "basalt_a", 256, 21, basalt_paint, 30, 56, ao_dist=0.7)


def emberstone_a():
    """Đá than: vỏ đen nứt, dung nham cam vàng chảy trong khe."""
    S.reset()
    rng = np.random.default_rng(33)
    ob = merge([chunk(rng, c, s, t, 7, 2) for c, s, t in (((0, 0, 0.40), (0.95, 0.80, 0.85), (0.2, 0.4)), ((0.95, -0.30, 0.10), (0.46, 0.42, 0.42), (-0.3, 0.9)), ((-0.70, -0.65, 0.05), (0.40, 0.36, 0.32), (0.2, -0.4)))])
    decimate(ob, 220)

    def paint(pos, nrm, ao, seed):
        g, f = T.fbm(pos, 2.0, 3, seed), T.fbm(pos, 16.0, 3, seed + 5)
        ridge = np.abs(T.fbm(pos, 1.9, 3, seed + 40) - 0.5) * 2
        vein = 1 - T.step(0.02, 0.13, ridge)
        core = 1 - T.step(0.0, 0.055, ridge)
        col = T.ramp(g * 0.5 + f * 0.5, [(0.1, (0.05, 0.03, 0.05)), (0.6, (0.19, 0.12, 0.15)), (1.0, (0.42, 0.28, 0.27))])
        glow = vein[..., None] * np.array((0.95, 0.20, 0.02)) * 0.75 + core[..., None] * np.array((1.0, 0.62, 0.14))
        return T.mix(col, (1.0, 0.45, 0.10), vein * 0.8), f - vein * 2.0, 0.70 + 0.2 * f, glow
    return painted(ob, "emberstone_a", 128, 33, paint, 40, 48)


def bone_paint(pos, nrm, ao, seed):
    g, f = T.fbm(pos, 1.3, 3, seed), T.fbm(pos, 9.0, 3, seed + 3)
    col = T.ramp(g * 0.55 + f * 0.45, [(0.1, (0.60, 0.44, 0.33)), (0.5, (0.90, 0.80, 0.64)), (0.95, (1.0, 0.96, 0.86))])
    crack = 1 - T.step(0.0, 0.05, np.abs(T.fbm(pos * (1, 1, 0.6), 3.0, 3, seed + 60) - 0.5))
    col = T.mix(col, (0.42, 0.24, 0.17), crack * 0.55)
    col = T.mix(col, (0.98, 0.62, 0.32), T.step(0.7, 0.0, pos[..., 2]) * 0.55)
    return col, f * 0.8 - crack * 1.2, 0.72 + 0.1 * f, None


def ribs_a():
    """Lồng ngực thú khổng lồ dài 9 m nửa vùi trong cát, sườn cao 4 m."""
    S.reset()
    rng = np.random.default_rng(41)
    m = Mesh()
    for i in range(6):
        y, k = 3.7 - i * 1.45, math.sin(math.pi * (0.24 + 0.62 * i / 5))
        for side in (-1, 1):
            tall, wide = 4.3 * k * rng.uniform(0.93, 1.05), 2.15 * k
            cut = 0.62 if (i, side) in ((1, 1), (4, -1)) else 1.0 # xương gãy
            path = []
            for t in np.linspace(0, 1, 6):
                a = t * cut * 2.35
                path.append((side * (0.15 + math.sin(a) * wide), y - 0.55 * t, -0.55 + (1 - math.cos(a)) * tall * 0.60 - 0.0))
            m.shell(tube(path, [(0.23 * (1 - 0.72 * t), 0.15 * (1 - 0.70 * t)) for t in np.linspace(0, 1, 6)], 5), (0, 0, 1, 1), "stone")
    for i in range(8): # đốt sống lấp ló
        y = 4.4 - i * 1.22
        m.box((0, y, 0.02 + 0.10 * math.sin(i * 2.0)), (0.62, 0.72, 0.62), "stone", taper=(0.55, 0.7))
    return painted(solid(m), "ribs_a", 256, 41, bone_paint, 50, 0, ao_dist=0.8)


def bogstone_a():
    """Bia rune chìm trong đầm: đá lam phủ rêu ngọc, rune tím lục."""
    S.reset()
    ob = slab(52, 3.1, 0.62, 0.24, 6.0, lambda t: (max(0.08, 0.95 + 0.10 * math.sin(t * 3) - 0.75 * max(0, t - 0.72) ** 1.2), max(0.15, 1 - 0.35 * t)), (0.02, -0.03), 0.6)
    decimate(ob, 300)

    def paint(pos, nrm, ao, seed):
        g, f = T.fbm(pos, 1.8, 4, seed), T.fbm(pos, 13.0, 3, seed + 5)
        x, z = pos[..., 0], pos[..., 2]
        col = T.ramp(g * 0.6 + f * 0.4, [(0.1, (0.11, 0.13, 0.20)), (0.5, (0.28, 0.32, 0.42)), (0.95, (0.56, 0.60, 0.68))])
        face = T.step(0.35, 0.6, np.abs(nrm[..., 1]))
        rune = np.zeros(x.shape)
        for lane in (-0.27, 0.0, 0.27):
            s, lat = z - 0.55, x - lane - 0.02 * z
            rune = np.maximum(rune, C.rune_line(s, lat, 1.95, 0.105, seed + int(lane * 100)) * (np.abs(lat) < 0.12) * (s > 0) * (s < 1.95))
        rune = rune * face
        moss = T.step(0.50, 0.62, T.fbm(pos, 3.6, 4, seed + 30) + 0.34 * T.step(0.9, 0.0, z) + 0.20 * T.step(0.3, 0.8, nrm[..., 2])) * (1 - rune * 0.7)
        col = T.mix(col, T.ramp(f, [(0.2, (0.03, 0.20, 0.13)), (0.8, (0.20, 0.52, 0.27))]), moss * 0.92)
        glow = rune[..., None] * T.mix((0.62, 0.20, 1.0), (0.20, 1.0, 0.62), T.step(0.6, 2.4, z)) * (0.35 + 0.8 * g)[..., None]
        return T.mix(col, (0.10, 0.10, 0.16), rune * 0.6), f + moss * 0.6 - rune * 2.0, 0.80 + 0.1 * f, glow
    return painted(ob, "bogstone_a", 256, 52, paint, 48, 48, ao_dist=0.6)


BUILD = {"redarch_a": redarch_a, "redspire_a": redspire_a, "redrock_a": redrock_a, "basalt_a": basalt_a, "emberstone_a": emberstone_a,
         "ribs_a": ribs_a, "bogstone_a": bogstone_a}
