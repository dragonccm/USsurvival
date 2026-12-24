"""Tầng bụi: bụi lá, bụi quả mọng, đậu chổi vàng, bách xù và cỏ cao. lod1 là hai tấm chiếu nướng từ lod0."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh
from trees import bake_impostor

# Atlas 256x256: nửa trên là hai mẫu cành 128x128, nửa dưới là ảnh chiếu 2:1 cho lod1.
E_ = 2 / 256
SPRIGS = ((E_, 0.5 + E_, 0.5 - E_, 1 - E_), (0.5 + E_, 0.5 + E_, 1 - E_, 1 - E_))
IMPOSTOR = (E_, E_, 1 - E_, 0.5 - E_)


def leaf(c, p, l, w, ang, col):
    """Lá hình trứng: nửa sáng nửa tối quanh gân giữa."""
    d = np.array((math.cos(ang), math.sin(ang)))
    s = np.array((-d[1], d[0]))
    c.blob(p, l, w, ang, np.minimum(col, 1))
    c.blob(np.array(p) + s * w * 0.4 / 128 * (1 if s[1] > 0 else -1), l * 0.8, w * 0.5, ang, np.minimum(col * 1.28, 1))


def leafy_clump(seed, dark, mid, light, fruit=None, odd=None):
    """Cụm lá tròn: lớp sau tối, lớp trước sáng dần lên ngọn. odd = màu lá lẻ, fruit = màu quả."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for _ in range(9):
        a = r.uniform(-0.9, 0.9)
        c.line((0.5, 0.02), (0.5 + math.sin(a) * 0.40, 0.02 + math.cos(a) * 0.62), (0.13, 0.085, 0.06), 1.6)
    for layer, n in enumerate((95, 85, 70, 48)):
        for _ in range(n):
            a, q = r.uniform(0, math.tau), math.sqrt(r.random()) * (0.44 - 0.035 * layer)
            p = np.array((0.5 + math.cos(a) * q, 0.50 + math.sin(a) * q * 0.94 + 0.02 * layer))
            up = float(np.clip(p[1], 0, 1))
            col = T.mix(T.mix(dark, mid, layer / 2.0 if layer < 2 else 1.0), light, max(0, layer - 1) * 0.42 * up)
            if odd is not None and layer > 0 and r.random() < 0.05:
                col = np.array(odd) * (0.6 + 0.2 * layer)
            leaf(c, p, r.uniform(4.2, 6.0), r.uniform(2.1, 2.9), math.atan2(p[1] - 0.35, p[0] - 0.5) + r.uniform(-0.8, 0.8), col * r.uniform(0.82, 1.14) * (0.62 + 0.5 * up))
    if fruit is not None:
        for _ in range(15):
            p = np.array((r.uniform(0.18, 0.82), r.uniform(0.25, 0.86)))
            for k in range(4):
                q = p + (r.gauss(0, 0.022), r.gauss(0, 0.022))
                c.blob(q, 2.3, 2.3, 0, np.array(fruit) * 0.72)
                c.blob(q + (-0.004, 0.005), 1.3, 1.3, 0, np.minimum(np.array(fruit) * 1.3 + 0.06, 1))
    return c.rgba()


def broom_clump(seed):
    """Đậu chổi: roi xanh dựng đứng, hoa vàng dày về phía ngọn."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for layer, shade in enumerate((0.55, 0.8, 1.05)):
        for _ in range((34, 28, 20)[layer]):
            x = r.uniform(0.30, 0.70)
            lean = (x - 0.5) * 1.9 + r.uniform(-0.18, 0.18)
            top = r.uniform(0.60, 0.96) * (1 - abs(lean) * 0.42)
            pos = lambda t: np.array((x + lean * 0.62 * t ** 1.4, top * t))
            for k in range(7):
                c.line(pos(k / 7), pos((k + 1) / 7), T.mix((0.09, 0.14, 0.05), (0.27, 0.40, 0.12), k / 6) * shade, 1.5)
            for k in range(8 if r.random() < 0.7 else 0):
                t = r.uniform(0.52, 1.0)
                gold = T.mix((0.72, 0.42, 0.03), (0.98, 0.80, 0.16), r.random() * 0.5 + 0.25 * layer) * (0.62 + 0.19 * layer)
                c.blob(np.clip(pos(t) + (r.gauss(0, 0.016), 0), 0.04, 0.96), r.uniform(1.8, 2.9), r.uniform(1.3, 1.9), r.uniform(0, 3.1), gold)
    return c.rgba()


def juniper_clump(seed):
    """Bách xù: nhiều chồi mềm cong ra, mỗi chồi mang nhánh con ngắn; ngọn non ngả vàng, vài quả lam phấn."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    dark, mid, tip = np.array((0.045, 0.095, 0.070)), np.array((0.115, 0.215, 0.135)), np.array((0.36, 0.46, 0.25))
    for layer in range(3):
        lo, hi = (dark, mid) if layer == 0 else (mid * (0.55 + 0.2 * layer), tip * (0.58 + 0.2 * layer))
        for _ in range((20, 18, 15)[layer]):
            x = r.uniform(0.24, 0.76)
            lean = (x - 0.5) * 2.0 + r.uniform(-0.35, 0.35)
            top = r.uniform(0.42, 0.92) * (1 - abs(lean) * 0.34) * (1 - 0.07 * layer)
            pos = lambda t: np.array((x + lean * 0.46 * t ** 1.5, 0.02 + top * t))
            for k in range(15):
                t = 0.10 + 0.90 * k / 14
                side = (-1) ** k
                a = math.pi / 2 - lean * 0.7 * t + side * r.uniform(0.35, 0.8)
                l = 0.115 * (1.15 - t * 0.80) * r.uniform(0.7, 1.2)
                d = np.array((math.cos(a), math.sin(a)))
                for j in range(6):
                    q = np.clip(pos(t) + d * l * j / 5, 0.03, 0.97)
                    for e in (-0.8, 0.8):
                        c.line(q, q + np.array((math.cos(a + e), math.sin(a + e))) * 0.022, lo * (0.65 + 0.45 * t), 1.0, hi * (0.60 + 0.14 * j / 5 + 0.36 * t))
    for _ in range(12):
        c.blob((r.uniform(0.25, 0.75), r.uniform(0.2, 0.7)), 1.5, 1.5, 0, (0.27, 0.33, 0.50))
    return c.rgba()


def dome(seed, radius, height, cards, size, outward, squash=1.0):
    """Vòm tấm lá xoắn góc vàng: tấm dưới xoè ra, tấm trên khép dần; pháp tuyến toả từ tâm để bụi đổ bóng như một khối."""
    r, m = random.Random(seed), Mesh()
    for i in range(cards):
        t = (i + 0.5) / cards
        az = i * 2.39996 + r.uniform(-0.2, 0.2)
        d = np.array((math.cos(az), math.sin(az), 0.0))
        s = np.array((-d[1], d[0], 0.0))
        ring = math.sqrt(max(0.0, 1 - (t * 0.96) ** 2)) * r.uniform(0.80, 1.05)
        w = size * r.uniform(0.86, 1.14)
        base = d * radius * ring * 0.44 + (0, 0, height * 0.52 * t ** 1.15 - 0.07)
        lean = outward * (1.0 - 0.72 * t)
        up = np.array((0, 0, 1.0)) * math.cos(lean) + d * math.sin(lean)
        phase, uv, ids = r.random(), SPRIGS[i % 2], []
        flip = r.random() < 0.5
        for sx, sz in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
            p = base + s * sx * w * 0.5 + up * w * squash * sz + d * (0.08 * w if sz else 0)
            n = np.array((p[0], p[1], 0)) / radius + (0, 0, 0.25 + 0.75 * max(p[2], 0) / height)
            u = (1 - sx) / 2 if flip else (1 + sx) / 2
            ids.append((m.vert(p, color=(0.12 + 0.40 * sz + 0.2 * t, 1.0, phase), normal=n / np.linalg.norm(n)),
                        (uv[0] + (uv[2] - uv[0]) * u, uv[1] + (uv[3] - uv[1]) * sz)))
        m.face([q[0] for q in ids], [q[1] for q in ids], "leaves")
    return m


def crossed(half, height, cards=2):
    """lod1: vài tấm đứng cắt nhau, mỗi tấm hai ô để pháp tuyến cong theo khối."""
    m = Mesh()
    u0, v0, u1, v1 = IMPOSTOR
    for i in range(cards):
        a = math.pi * i / cards
        d = np.array((math.cos(a), math.sin(a), 0.0))
        ids = {}
        for iz in (0, 1):
            for ix in (0, 1, 2):
                n = d * (ix - 1) * 0.8 + (0, 0, 0.5 + 0.5 * iz)
                ids[ix, iz] = (m.vert(d * (ix - 1) * half + (0, 0, height * iz), color=(0.55 * iz, 1.0, i / cards), normal=n / np.linalg.norm(n)),
                               (u0 + (u1 - u0) * ix / 2, v0 + (v1 - v0) * iz))
        for ix in (0, 1):
            q = [ids[ix, 0], ids[ix + 1, 0], ids[ix + 1, 1], ids[ix, 1]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return m


def finish(name, mesh, sprigs):
    v = np.array(mesh.verts)
    half, height = float(np.abs(v[:, 0]).max()) * 1.01, float(v[:, 2].max()) * 1.01
    atlas = np.zeros((256, 256, 4))
    atlas[:128, :128], atlas[:128, 128:] = sprigs
    atlas[130:254, 2:254] = bake_impostor(mesh, atlas, np.zeros((4, 4, 3)), half, height, (252, 124))
    atlas[..., :3] = T.quantize(atlas[..., :3], 40)
    S.reset()
    mats = {"leaves": S.material("leaves", atlas, roughness=0.95, cutout=True, prefix=name + "_leaves")}
    mesh.to_object("lod0", mats, color=True)
    crossed(half, height).to_object("lod1", mats, color=True)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def bush_a():
    """Bụi phỉ xanh tươi, cao khoảng 1,4 m."""
    pal = ((0.035, 0.095, 0.035), (0.10, 0.235, 0.06), (0.36, 0.50, 0.12))
    return finish("bush_a", dome(5, 0.95, 1.40, 26, 0.92, 0.95), (leafy_clump(1, *pal), leafy_clump(2, *pal)))


def bush_b():
    """Bụi quả đỏ: lá sẫm ngả lam, lẫn lá đỏ thắm."""
    pal = ((0.03, 0.075, 0.05), (0.07, 0.185, 0.095), (0.20, 0.36, 0.14))
    kw = {"fruit": (0.80, 0.07, 0.05), "odd": (0.50, 0.13, 0.05)}
    return finish("bush_b", dome(9, 0.85, 1.12, 24, 0.80, 1.05), (leafy_clump(11, *pal, **kw), leafy_clump(12, *pal, **kw)))


def broom_a():
    return finish("broom_a", dome(14, 0.90, 1.30, 20, 0.98, 0.70), (broom_clump(3), broom_clump(4)))


def juniper_a():
    """Bách xù bò sườn dốc: thấp, xoè rộng, ngọn nhọn."""
    return finish("juniper_a", dome(18, 1.15, 1.10, 34, 0.80, 1.05), (juniper_clump(5), juniper_clump(6)))


def tallgrass_texture(seed):
    """Cỏ cao hai tông, bông lau hồng nâu ở ngọn."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for layer, shade in enumerate((0.55, 0.8, 1.05)):
        for _ in range((36, 32, 22)[layer]):
            x = r.uniform(0.08, 0.92)
            lean = (x - 0.5) * 0.28 + r.uniform(-0.16, 0.16)
            top = r.uniform(0.50, 0.97) * (1 - abs(x - 0.5) * 0.42)
            pos = lambda t: np.array((np.clip(x + lean * t * t, 0.02, 0.98), top * t))
            tip = np.array((0.60, 0.50, 0.24) if r.random() < 0.3 else (0.38, 0.52, 0.17)) * shade
            for k in range(9):
                c.line(pos(k / 9), pos((k + 1) / 9), T.mix((0.10, 0.17, 0.06), tip, k / 8), max(1.0, 2.8 * (1 - k / 9)))
            if layer > 0 and r.random() < 0.45:
                for k in range(9):
                    t = 0.80 + 0.20 * k / 8
                    c.blob(pos(t), 1.4, 2.4, r.uniform(-0.5, 0.5), T.mix((0.42, 0.22, 0.17), (0.74, 0.52, 0.38), k / 8) * shade)
    return T.quantize(c.rgba(), 40)


def tallgrass_a():
    """Khóm cỏ lau rộng 1,7 m: nhìn được từ xa hơn cỏ thường nhiều."""
    r, m = random.Random(7), Mesh()
    for i in range(5):
        a = math.pi * i / 5 + r.uniform(-0.2, 0.2)
        d = np.array((math.cos(a), math.sin(a), 0.0))
        out = np.array((-d[1], d[0], 0.0)) * (1 if i % 2 else -1)
        half, h, phase = r.uniform(0.68, 0.88), r.uniform(0.95, 1.20), r.random()
        at = out * r.uniform(0.0, 0.32)
        rows = []
        for k, (lean, z) in enumerate(((0.0, 0.0), (0.08, 0.5), (0.24, 1.0))):
            row = []
            for s in (-1, 1):
                p = at + d * s * half + out * lean * h + (0, 0, z * h - 0.05)
                n = np.array((p[0], p[1], 0)) * 0.5 + (0, 0, 1)
                row.append((m.vert(p, color=((k / 2) ** 1.4, 1.0, phase), normal=n / np.linalg.norm(n)), ((s + 1) / 2, 0.01 + 0.98 * k / 2)))
            rows.append(row)
        for x, y in zip(rows, rows[1:]):
            q = [x[0], x[1], y[1], y[0]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    S.reset()
    mat = S.material("leaves", tallgrass_texture(8), roughness=0.95, cutout=True, prefix="tallgrass_a")
    m.to_object("tallgrass_a", {"leaves": mat}, color=True)
    return S.export("tallgrass_a", import_params=S.FOLIAGE_IMPORT)


def bilberry_a():
    """Thảm việt quất rộng 1,8 m cao ngang gối: phủ nền rừng trống bằng rất ít tam giác."""
    pal = ((0.035, 0.085, 0.035), (0.095, 0.205, 0.075), (0.29, 0.42, 0.13))
    atlas = np.concatenate([leafy_clump(21, *pal, fruit=(0.17, 0.20, 0.46)), leafy_clump(22, *pal, odd=(0.46, 0.17, 0.07))], 1)
    r, m = random.Random(27), Mesh()
    n = 10
    for i in range(n):
        az, far = i * 2.39996, math.sqrt((i + 0.3) / n)
        d = np.array((math.cos(az), math.sin(az), 0.0))
        s = np.array((-d[1], d[0], 0.0))
        lean, w, phase, ids = 0.25 + 0.75 * far, r.uniform(0.62, 0.78), r.random(), []
        base = d * far * 0.62 + (0, 0, -0.09)
        for sx, sz in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
            p = base + s * sx * w * 0.5 + (d * math.sin(lean) + (0, 0, math.cos(lean))) * 0.52 * sz
            nrm = np.array((p[0], p[1], 0)) * 0.6 + (0, 0, 1)
            ids.append((m.vert(p, color=(0.25 + 0.6 * sz, 1.0, phase), normal=nrm / np.linalg.norm(nrm)), (((i % 2) + 0.01 + 0.98 * (sx + 1) / 2) / 2, 0.02 + 0.96 * sz)))
        m.face([q[0] for q in ids], [q[1] for q in ids], "leaves")
    S.reset()
    mat = S.material("leaves", T.quantize(atlas, 40), roughness=0.95, cutout=True, prefix="bilberry_a")
    m.to_object("bilberry_a", {"leaves": mat}, color=True)
    return S.export("bilberry_a", import_params=S.FOLIAGE_IMPORT)


BUILD = {"bilberry_a": bilberry_a, "bush_a": bush_a, "bush_b": bush_b, "broom_a": broom_a, "juniper_a": juniper_a, "tallgrass_a": tallgrass_a}
