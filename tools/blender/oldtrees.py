"""Cây non và cây già: vân sam con, thông cổ thụ rêu phong, thông lùn bạt gió trên cao nguyên."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring
from trees import SPRIG_A, SPRIG_B, bake_impostor, build_lod1, build_spruce, finish, pine_bark, spruce_sprig, trunk


def needle_pad(seed, hue):
    """Đám kim thông dài: nhiều chùm toả tròn, chùm sau tối, chùm trước sáng về phía trên."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    dark, mid, tip = np.array((0.045, 0.105, 0.075)), np.array((0.13, 0.25, 0.13)), np.array((0.38, 0.49, 0.22))
    for _ in range(8):
        a = r.uniform(-1.2, 1.2)
        c.line((0.5, 0.05), (0.5 + math.sin(a) * 0.36, 0.05 + math.cos(a) * 0.6), (0.20, 0.12, 0.07), 1.6)
    for layer, n in enumerate((34, 30, 24)):
        for _ in range(n):
            a, q = r.uniform(0, math.tau), math.sqrt(r.random()) * (0.38 - 0.03 * layer)
            p = np.array((0.5 + math.cos(a) * q, 0.50 + math.sin(a) * q * 0.92 + 0.02 * layer))
            lo, hi = ((dark * 0.8, mid * 0.7), (dark * 1.3, mid * 1.25), (mid, tip))[layer]
            shade = (0.60 + 0.55 * p[1]) * r.uniform(0.85, 1.12) * hue
            for k in range(19):
                b = math.tau * k / 19 + r.uniform(-0.15, 0.15)
                l = r.uniform(0.055, 0.090) * (1.1 if math.sin(b) > 0 else 0.7)
                c.line(p, p + np.array((math.cos(b), math.sin(b))) * l, lo * shade, 1.0, np.minimum(hi * shade, 1))
    return c.rgba()


def old_bark(seed, tall):
    """Vỏ cổ thụ trải một lần suốt thân: rêu ôm gốc, giữa nâu xám nứt sâu, trên cao bong vảy cam."""
    w, h = 128, 512
    v = 1 - np.mgrid[0:h, 0:w][0] / h
    x = np.mgrid[0:h, 0:w][1] / w
    n = T.fbm_tile(w, h, 4, 10, 4, seed)
    plates = np.abs(((x * 5 + n * 1.9) % 1) - 0.5) * 2
    cross = np.abs(((v * 34 + T.fbm_tile(w, h, 6, 12, 3, seed + 4) * 3.0) % 1) - 0.5) * 2
    rel = np.minimum(T.step(0.06, 0.45, plates), T.step(0.0, 0.25, cross) * 0.5 + 0.5)
    g = T.fbm_tile(w, h, 24, 60, 3, seed + 8)
    tone = rel * 0.72 + g * 0.28
    low = T.ramp(tone, [(0.1, (0.065, 0.045, 0.04)), (0.5, (0.215, 0.145, 0.11)), (0.95, (0.42, 0.31, 0.24))])
    high = T.ramp(tone, [(0.1, (0.19, 0.075, 0.035)), (0.5, (0.47, 0.215, 0.09)), (0.95, (0.74, 0.42, 0.20))])
    col = T.mix(low, high, T.step(0.52, 0.80, v + (n - 0.5) * 0.35) * tall)
    m = T.fbm_tile(w, h, 5, 20, 4, seed + 12)
    moss = T.step(0.44, 0.58, m + (0.46 - v * 1.15))
    col = T.mix(col, T.ramp(g, [(0.2, (0.075, 0.13, 0.03)), (0.8, (0.27, 0.40, 0.09))]), moss * 0.92)
    return T.quantize(col, 40), T.normal_map(rel * 2.4 + g + moss * 0.6, 0.9, True)


def bole(m, path, radii, sides, repeat, warp, flare):
    """Thân chính: v = (cao/tổng)^warp để gốc được nhiều texel hơn; các cạnh gốc phình thành rễ."""
    top = path[-1][2]
    rings = []
    for i, (p, r) in enumerate(zip(path, radii)):
        k = flare[i] if i < len(flare) else 0.0
        rings.append(ring(p, r, r, sides, bump=lambda a, k=k: 1 + k * max(0.0, math.cos(a * 3 + 0.6)) ** 1.5))
    m.loft(rings, (0, 0, repeat, 1), "bark", v=[max(p[2], 0.0) ** warp / top ** warp for p in path])


def pad(m, r, at, axis, size, sway, center):
    """Đám lá: một mái vồng bốn ô và hai tấm đứng chéo, đọc như khối mây từ mọi phía."""
    phase = r.random()

    def put(p, uv, s):
        n = (np.array(p) - center) / (1, 1, 0.8)
        n = n / (np.linalg.norm(n) + 1e-6) + (0, 0, 0.45)
        return m.vert(p, color=(sway * s, 1.0, phase), normal=n / np.linalg.norm(n)), uv
    d = np.array((math.cos(axis), math.sin(axis), 0.0))
    s = np.array((-d[1], d[0], 0.0))
    u0, v0, u1, v1 = SPRIG_A
    grid = {}
    for j in range(3):
        for i in range(3):
            edge = (i != 1) + (j != 1)
            p = at + d * (i - 1) * size * 0.56 + s * (j - 1) * size * 0.50 + (0, 0, size * (0.20 - 0.17 * edge))
            grid[i, j] = put(p, (u0 + (u1 - u0) * i / 2, v0 + (v1 - v0) * j / 2), 0.5 + 0.25 * edge)
    for j in (0, 1):
        for i in (0, 1):
            q = [grid[i, j], grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    u0, v0, u1, v1 = SPRIG_B
    for k in range(2):
        e = d * math.cos(k * 1.5 + 0.4) + s * math.sin(k * 1.5 + 0.4)
        q = [put(at + e * a * size * 0.52 + (0, 0, size * (b * 0.72 - 0.34)), (u0 + (u1 - u0) * (a + 1) / 2, v0 + (v1 - v0) * b), 0.5 + 0.4 * b)
             for a, b in ((-1, 0), (1, 0), (1, 1), (-1, 1))]
        m.face([c[0] for c in q], [c[1] for c in q], "leaves")


def limb(m, a, b, sag, ra, rb):
    mid = (np.array(a) + b) / 2 + (0, 0, sag)
    first = len(m.uvs)
    trunk(m, [tuple(a), tuple(mid), tuple(b)], [ra, (ra + rb) / 2, rb], 3)
    # Cành dùng phần vỏ trên cao của thân.
    for f in range(first, len(m.uvs)):
        m.uvs[f] = [(u * 0.4, 0.70 + (v * 0.06) % 0.28) for u, v in m.uvs[f]]


def finish_pine(name, mesh, path, bark, pads, lod_trunk, z0, **far_shape):
    leaf = np.array([mesh.verts[i] for f, mt in zip(mesh.faces, mesh.mats) if mt == "leaves" for i in f])
    half, height = float(np.abs(leaf[:, 0]).max()) * 1.01, float(leaf[:, 2].max()) * 1.005
    atlas = np.zeros((256, 256, 4))
    atlas[0:128, 128:], atlas[128:, 128:] = pads
    atlas[2:254, 2:126] = bake_impostor(mesh, atlas, bark[0], half, height)
    atlas[..., :3] = T.quantize(atlas[..., :3], 40)
    S.reset()
    mats = {"bark": S.material("bark", bark[0], normal=bark[1], roughness=0.92, prefix=name + "_bark"),
            "leaves": S.material("leaves", atlas, roughness=0.95, cutout=True, prefix=name + "_leaves")}
    mesh.to_object("lod0", mats, color=True)
    far = build_lod1(path, lod_trunk, half, height, z0, 0.9, **far_shape)
    # Thân lod1 lấy đúng khúc vỏ gốc.
    share = (z0 / path[-1][2]) ** 0.6
    for f, mt in enumerate(far.mats):
        if mt == "bark":
            top = max(v for _, v in far.uvs[f])
            far.uvs[f] = [(u, v / top * share) for u, v in far.uvs[f]]
    far.to_object("lod1", mats, color=True)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def pine_old():
    """Thông cổ thụ 20 m: thân to, tán mây cao, cành khô gãy bên dưới."""
    r, m = random.Random(41), Mesh()
    path = [(0, 0, -0.5), (0, 0, 0.25), (0.05, 0.02, 1.4), (0.20, 0.05, 6.0), (-0.10, 0.22, 11.5), (0.25, 0.10, 16.0), (0.10, 0.0, 19.0)]
    bole(m, path, [0.95, 0.72, 0.52, 0.43, 0.33, 0.19, 0.05], 9, 2, 0.6, (0.85, 0.55, 0.16))
    at = lambda z: np.array([float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)] + [z])
    for z, a, l in ((6.8, 0.7, 1.5), (8.6, 3.6, 1.9), (9.8, 5.3, 1.2)): # cành khô
        limb(m, at(z), at(z) + (math.cos(a) * l, math.sin(a) * l, 0.35), 0.18, 0.085, 0.02)
    center, az = np.array((0.1, 0.1, 13.0)), 0.4
    for i in range(13):
        t = i / 12
        z = 11.0 + 7.4 * t
        az += 2.39996
        reach = (3.9 - 2.5 * t ** 1.4) * r.uniform(0.85, 1.1)
        tip = at(z) + (math.cos(az) * reach, math.sin(az) * reach, 1.0 + 0.5 * r.random())
        if i < 10:
            limb(m, at(z), tip, 0.25, 0.13 - 0.07 * t, 0.03)
        pad(m, r, tip, az, 4.1 - 1.3 * t, 0.9, center)
        pad(m, r, at(z) + (tip - at(z)) * 0.52 + (0, 0, 0.75), az + 0.8, 3.6 - 1.0 * t, 0.7, center)
    pad(m, r, at(19.0) + (0, 0, 0.3), 0.3, 2.9, 1.0, center)
    return finish_pine("pine_old", m, path, old_bark(3, 1.0), (needle_pad(1, 1.0), needle_pad(2, 0.82)), 0.60, 10.0, taper=0.58)


def pine_bent():
    """Thông lùn bạt gió 4,5 m: thân vặn xiên, tán dạt hết về +X."""
    r, m = random.Random(17), Mesh()
    path = [(0, 0, -0.3), (0.02, 0, 0.12), (0.10, 0.06, 0.8), (0.55, 0.0, 1.9), (0.85, 0.12, 2.9), (1.55, 0.05, 3.9)]
    bole(m, path, [0.34, 0.25, 0.18, 0.145, 0.10, 0.03], 6, 1, 0.8, (0.8, 0.4, 0.1))
    at = lambda z: np.array([float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)] + [z])
    limb(m, at(1.5), at(1.5) + (-0.75, 0.25, 0.30), 0.08, 0.05, 0.012)
    center = np.array((1.2, 0, 2.6))
    for z, a, l, size in ((1.9, 0.9, 1.0, 1.45), (2.3, -0.8, 1.15, 1.55), (2.8, 0.3, 1.45, 1.6), (3.2, 1.5, 0.8, 1.35), (3.5, -0.5, 1.15, 1.45), (3.9, 0.2, 0.35, 1.35)):
        tip = at(z) + (math.cos(a) * l, math.sin(a) * l, 0.22)
        limb(m, at(z), tip, 0.05, 0.05, 0.015)
        pad(m, r, tip, a, size, 0.7, center)
    pad(m, r, at(3.0) + (-0.15, 0.1, 0.35), 0.5, 1.2, 0.6, center)
    return finish_pine("pine_bent", m, path, old_bark(9, 0.35), (needle_pad(7, np.array((0.95, 1.0, 1.08))), needle_pad(8, np.array((0.78, 0.84, 0.92)))), 0.2, 1.3, angles=(-0.42, 0.42))


def pine_young():
    m, path = build_spruce(21, 2.7, 0.98, 0.16, 0.0, 0.95, 0.008, 0.045, 138)
    return finish("pine_young", m, path, (spruce_sprig(9, np.array((1.05, 1.12, 0.95))), spruce_sprig(10, 0.85)), pine_bark(9), 0.045, 0.2, 0.9)


BUILD = {"pine_old": pine_old, "pine_bent": pine_bent, "pine_young": pine_young}
