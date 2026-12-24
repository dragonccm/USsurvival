"""Cỏ và dương xỉ: vài tấm lá, pháp tuyến ngửa lên để hoà màu với mặt đất."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh


def _curve(c, p, a, bend, length, col0, col1, width):
    """Lá cỏ cong, thon dần về ngọn."""
    n = 9
    prev = np.array(p, float)
    for k in range(n):
        t = k / n
        ang = a + bend * t * t
        q = prev + np.array((math.sin(ang), math.cos(ang))) * length / n
        c.line(prev, q, T.mix(col0, col1, t), max(1.0, width * (1 - t)), T.mix(col0, col1, (k + 1) / n))
        prev = q
    return prev


def grass_texture(seed):
    r = random.Random(seed)
    c = T.Canvas(128, 128)
    for layer, shade in enumerate((0.55, 0.78, 1.0)):
        for _ in range((34, 30, 22)[layer]):
            x = r.uniform(0.10, 0.90)
            lean = (x - 0.5) * 0.7 + r.uniform(-0.22, 0.22)
            l = r.uniform(0.42, 0.92) * (1 - abs(x - 0.5) * 0.55) * (0.9 if layer else 1.05)
            dry = r.random() < 0.18
            root = np.array((0.13, 0.17, 0.08)) * (0.8 + 0.3 * layer)
            tip = np.array((0.56, 0.52, 0.30) if dry else (0.42, 0.50, 0.22)) * shade * r.uniform(0.85, 1.1)
            end = _curve(c, (x, 0.0), lean * 0.7, lean * 1.6, l, root, tip, r.uniform(2.2, 4.0))
            if layer == 2 and r.random() < 0.22:
                for k in range(5):
                    c.line(end - (0, 0.022 * k), end + (r.uniform(-0.02, 0.02), 0.03 - 0.022 * k), (0.50, 0.43, 0.27), 1.6)
    return T.quantize(c.rgba(), 40)


def fern_texture(seed):
    """Một tàu dương xỉ: rộng nhất ở giữa rồi thuôn thẳng về mũi, khớp với tam giác mũi của lưới."""
    r = random.Random(seed)
    c = T.Canvas(128, 128)
    n = 19
    for layer, shade in enumerate((0.55, 1.0)):
        for i in range(n):
            t = i / (n - 1)
            y = 0.03 + 0.92 * t
            for side in (-1, 1):
                reach = 0.47 * min((0.12 + t / 0.42) ** 0.7, (1.02 - t) / 0.54) * r.uniform(0.90, 1.02)
                d = np.array((side, 0.38)) / 1.07
                base = np.array((0.5, y - (0.02 if layer == 0 else 0)))
                col = np.array((0.15, 0.225, 0.105)) * shade
                tip = np.array((0.34, 0.43, 0.19)) * shade * r.uniform(0.88, 1.1)
                k = max(2, int(reach * 128 / 1.5))
                for j in range(k):
                    s = j / k
                    # Lá chét dạng mũi mác, mép răng cưa theo từng cặp nét.
                    w = 0.030 * (1 - s) ** 0.7 * min(1, 0.4 + s * 5) * (1 if j % 3 else 0.55) + 0.004
                    q = base + d * reach * s
                    c.line(q - (0, w * 0.8), q + (0, w), T.mix(col, tip, s) * (0.92 if j % 2 else 1.05), 1.0)
                c.line(base, base + d * reach * 0.8, col * 0.8, 1.0)
    c.line((0.5, 0), (0.5, 0.96), (0.20, 0.15, 0.08), 2.0, (0.28, 0.32, 0.13))
    return T.quantize(c.rgba(), 40)


def _finish(name, m, tex):
    S.reset()
    m.to_object(name, {"leaves": S.material("leaves", tex, roughness=0.95, cutout=True, prefix=name)}, color=True)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def grass_a():
    r = random.Random(5)
    m = Mesh()
    for i in range(4):
        a = math.pi * i / 4 + r.uniform(-0.2, 0.2)
        d = np.array((math.cos(a), math.sin(a), 0.0))
        out = np.array((-d[1], d[0], 0.0)) * (1 if i % 2 else -1)
        half, h, phase = r.uniform(0.40, 0.50), r.uniform(0.50, 0.66), r.random()
        rows = []
        for k, (lean, z) in enumerate(((0.05, -0.04), (0.10, 0.52), (0.24, 1.0))):
            row = []
            for s in (-1, 1):
                p = d * s * half + out * lean * h + np.array((0, 0, z * h if k else z))
                n = np.array((p[0], p[1], 0)) * 0.5 + (0, 0, 1)
                row.append((m.vert(p, color=((k / 2) ** 1.3, 0.55 + 0.225 * k, phase), normal=n / np.linalg.norm(n)), ((s + 1) / 2, 0.01 + 0.98 * k / 2)))
            rows.append(row)
        for x, y in zip(rows, rows[1:]):
            q = [x[0], x[1], y[1], y[0]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return _finish("grass_a", m, grass_texture(2))


def fern_a():
    r = random.Random(8)
    m = Mesh()
    for i in range(5):
        a = 2 * math.pi * i / 5 + r.uniform(-0.25, 0.25)
        d = np.array((math.cos(a), math.sin(a), 0.0))
        s = np.array((-d[1], d[0], 0.0))
        l, phase = r.uniform(0.62, 0.82), r.random()
        # Gốc, vai (đoạn rộng nhất, vồng lên) rồi mũi rủ: 3 tam giác mỗi tàu lá.
        pts = [(0.02, -0.02, 0.09, 0.0), (0.50, 0.36, 0.165, 0.50), (1.0, 0.30, 0.0, 1.0)]
        rows = []
        for t, z, w, v in pts:
            for k in ((-1, 1) if w else (0,)):
                p = d * l * t + s * k * w + np.array((0, 0, z * l / 0.72))
                n = d * t * 0.6 + np.array((0, 0, 1.0))
                rows.append((m.vert(p, color=(t, 0.55 + 0.45 * t, phase), normal=n / np.linalg.norm(n)), (0.5 + k * (0.30 if t < 0.1 else 0.5), v)))
        for f in ((0, 1, 3, 2), (2, 3, 4)):
            m.face([rows[k][0] for k in f][::-1], [rows[k][1] for k in f][::-1], "leaves")
    return _finish("fern_a", m, fern_texture(3))


BUILD = {"grass_a": grass_a, "fern_a": fern_a}
