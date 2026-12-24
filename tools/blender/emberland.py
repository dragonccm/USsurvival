"""Cây cỏ Rìa Múspell: cọ ốc đảo, liễu bách hồng, bụi gai, cỏ lông vàng, lô hội than hồng, hoa sa mạc."""
import math
import random
import numpy as np
import lib_tex as T
import shrubs
from bogland import _blades, _tall_cards
from flora import COLS, Sheet, _cards, _finish, _leaves, _stem
from lib_mesh import Mesh
from trees import SPRIG_A, SPRIG_B, finish, trunk


def palm_bark(seed):
    """Vỏ cọ: vảy bẹ lá xếp vòng so le."""
    y, x = np.mgrid[0:128, 0:128] / 128.0
    v = 1 - y
    row = np.floor(v * 8)
    u = (x * 6 + row * 0.5) % 1
    f = (v * 8) % 1
    scale = np.clip(1.15 - np.abs(u - 0.5) * 1.6 - f * 0.55, 0, 1)
    g = T.fbm_tile(128, 128, 10, 10, 4, seed)
    tone = scale * 0.7 + g * 0.3
    col = T.ramp(tone, [(0.1, (0.13, 0.055, 0.03)), (0.5, (0.42, 0.22, 0.11)), (0.95, (0.80, 0.52, 0.28))])
    return T.quantize(col, 36), T.normal_map(tone * 2.4, 0.9, True)


def frond(seed, low, high, dry):
    """Một tàu lá cọ dựng đứng: gân giữa và lá chét xoè chữ V."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for layer, shade in enumerate((0.62, 1.0)):
        for i in range(30):
            t = 0.05 + 0.93 * i / 29
            reach = 0.47 * math.sin(math.pi * min(1.0, 0.16 + t * 0.86)) ** 0.7
            for side in (-1, 1):
                b = np.array((0.5, t * 0.93 + 0.01))
                tip = b + np.array((side * reach * r.uniform(0.86, 1.0), 0.13 + 0.05 * r.random() - 0.02 * layer))
                k = shade * r.uniform(0.82, 1.12)
                col = np.array(dry) if r.random() < 0.10 else T.mix(low, high, t)
                c.line(b, (b + tip) / 2, np.clip(col * k * 0.8, 0, 1), 3.4, np.clip(col * k, 0, 1))
                c.line((b + tip) / 2, tip, np.clip(col * k, 0, 1), 2.0, np.clip(T.mix(col, high, 0.6) * k * 1.12, 0, 1))
    c.line((0.5, 0), (0.5, 0.97), (0.46, 0.34, 0.12), 2.6, (0.66, 0.62, 0.22))
    return c.rgba()


def dates(seed):
    """Buồng chà là cam rủ xuống."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for _ in range(16):
        x, end = r.uniform(0.18, 0.82), r.uniform(0.06, 0.40)
        c.line((0.5, 0.99), (x, end), (0.66, 0.46, 0.12), 1.6)
        for k in range(9):
            p = np.array((0.5, 0.99)) + (np.array((x, end)) - (0.5, 0.99)) * (0.38 + 0.62 * k / 8)
            c.blob(p + (r.uniform(-0.03, 0.03), 0), 3.4, 4.4, 0, T.mix((0.52, 0.12, 0.05), (1.0, 0.56, 0.12), r.random()))
    return c.rgba()


def palm_a():
    """Cọ ốc đảo 7 m, thân cong, tán xoè, buồng quả cam."""
    r, m = random.Random(31), Mesh()
    path = [(0, 0, -0.4), (0.03, 0, 0.25), (0.42, 0.06, 1.9), (0.72, 0.02, 3.7), (0.80, -0.05, 5.6)]
    trunk(m, path, [0.42, 0.30, 0.21, 0.185, 0.20], 7, flare=0.25, tile=1.1)
    top = np.array(path[-1])
    center = top - (0, 0, 0.7)
    for i in range(15):
        a = i * 2.39996 + r.uniform(-0.12, 0.12)
        rise = 1.25 - 1.45 * (i / 14)
        l, w = r.uniform(2.5, 3.0), 0.62
        d, s = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0))
        u0, v0, u1, v1 = SPRIG_A
        phase, rows = r.random(), []
        for k in range(5):
            t = k / 4
            p = top + d * l * (t * math.cos(rise * 0.6) * 0.96) + (0, 0, l * (math.sin(rise) * t - 0.62 * t * t))
            n = (p - center) / np.linalg.norm(p - center) + (0, 0, 0.7)
            wide = w * (0.35 + 0.85 * math.sin(math.pi * min(1, 0.12 + t * 0.80)))
            row = []
            for e, side in enumerate((-1, 0, 1)):
                q = p + s * side * wide - (0, 0, abs(side) * wide * 0.38)
                row.append((m.vert(q, color=(0.08 + 0.80 * t, 1.0, phase), normal=n / np.linalg.norm(n)), (u0 + (u1 - u0) * e / 2, v0 + (v1 - v0) * t)))
            rows.append(row)
        for x, y in zip(rows, rows[1:]):
            for e in (0, 1):
                q = [x[e], x[e + 1], y[e + 1], y[e]]
                m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    u0, v0, u1, v1 = SPRIG_B
    for i in range(3):
        a = 0.6 + i * 2.1
        d = np.array((math.cos(a), math.sin(a), 0))
        s = np.array((-d[1], d[0], 0))
        at = top + d * 0.42
        q = [(m.vert(at + s * b * 0.42 - (0, 0, 1.05 * h - 0.05), color=(0.25 * h, 1.0, 0.4), normal=tuple(d)), (u0 + (u1 - u0) * (b + 1) / 2, v1 - (v1 - v0) * h)) for b, h in ((-1, 1), (1, 1), (1, 0), (-1, 0))]
        m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return finish("palm_a", m, path, (frond(2, np.array((0.07, 0.30, 0.13)), np.array((0.46, 0.68, 0.20)), (0.72, 0.50, 0.16)), dates(3)), palm_bark(4), 0.27, 4.0, 1.0)


def plume_clump(seed):
    """Cành liễu bách: bông hồng tím mịn như lông."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for layer, shade in enumerate((0.55, 0.82, 1.08)):
        for _ in range((15, 13, 10)[layer]):
            a, l = r.uniform(-1.05, 1.05), r.uniform(0.55, 0.92)
            pos = lambda t: np.array((0.5 + math.sin(a * (0.35 + 0.65 * t)) * l * t * 0.52, 0.02 + math.cos(a * 0.8) * l * t))
            hue = T.mix((0.84, 0.24, 0.50), (1.0, 0.60, 0.68), r.random())
            for k in range(26):
                t = k / 25
                base = T.mix((0.24, 0.16, 0.12), T.mix((0.20, 0.42, 0.30), hue, T.step(0.30, 0.55, t)), T.step(0.05, 0.25, t))
                c.line(pos(t), pos(min(t + 0.05, 1)), base * shade, 1.4)
                if t > 0.15:
                    for side in (-1, 1):
                        c.line(pos(t), pos(t) + (side * 0.045 * (1.15 - t), 0.03), np.clip(base * shade * r.uniform(0.85, 1.2), 0, 1), 1.5)
    return c.rgba()


def tamarisk_a():
    return shrubs.finish("tamarisk_a", shrubs.dome(41, 1.45, 2.45, 30, 0.95, 0.9), (plume_clump(5), plume_clump(6)))


def thorn_clump(seed):
    """Cành gai xương xẩu, gai trắng, vài quả đỏ và lá tím xám."""
    r, c = random.Random(seed), T.Canvas(128, 128)

    def grow(p, a, l, w, depth):
        q = p + np.array((math.sin(a), math.cos(a))) * l
        k = 0.65 + 0.2 * depth
        c.line(p, q, np.array((0.30, 0.15, 0.13)) * k, w, np.array((0.60, 0.36, 0.26)) * k)
        for t in np.linspace(0.2, 0.95, 5):
            s = p + (q - p) * t
            b = a + r.choice((-1, 1)) * r.uniform(0.9, 1.5)
            c.line(s, s + np.array((math.sin(b), math.cos(b))) * 0.055, (0.96, 0.86, 0.66), 1.0)
        if depth < 3:
            for _ in range(3 if depth else 2):
                grow(p + (q - p) * r.uniform(0.55, 1.0), a + r.uniform(-0.95, 0.95), l * r.uniform(0.58, 0.80), max(w * 0.66, 1.0), depth + 1)
        elif r.random() < 0.5:
            c.blob(q, 2.8, 2.2, r.uniform(0, 3), (0.93, 0.26, 0.09) if r.random() < 0.4 else (0.52, 0.50, 0.26))
    for a in (-0.9, -0.45, 0.0, 0.4, 0.85):
        grow(np.array((0.5, 0.0)), a, 0.30, 3.6, 0)
    return c.rgba()


def thorn_a():
    return shrubs.finish("thorn_a", shrubs.dome(43, 1.05, 1.15, 22, 0.92, 1.0), (thorn_clump(7), thorn_clump(8)))


def stipa_a():
    """Cỏ lông thảo nguyên cao 1,1 m: thân vàng cháy, lông bạc óng cong theo gió."""
    r, s = random.Random(81), Sheet()
    for s.col in range(COLS):
        _blades(s, r, 20, 0.60, np.array((0.32, 0.17, 0.05)), np.array((0.92, 0.66, 0.24)), 2.0)
        for _ in range(9):
            pos = _stem(s, r, r.uniform(0.15, 0.85), r.uniform(0.68, 0.97), (0.72, 0.48, 0.16))
            for k in range(14):
                t = 0.60 + 0.40 * k / 13
                c = T.mix((0.98, 0.72, 0.34), (1.0, 0.94, 0.78), k / 13) * r.uniform(0.85, 1.0)
                s.line(pos(t), pos(t) + (0.10 * (1.2 - t) + r.uniform(-0.02, 0.05), 0.02), c, 1.2)
    return _tall_cards("stipa_a", s, 5, 0.55, 1.15, 9, 1.1)


def desertbloom_a():
    """Hoa sa mạc: cánh cam lửa, đỏ thắm, vàng nghệ; lòng hoa hơi rực."""
    r, s = random.Random(83), Sheet()
    hues = ((1.0, 0.42, 0.06), (0.95, 0.12, 0.26), (1.0, 0.74, 0.12), (0.90, 0.22, 0.62))
    for s.col in range(COLS):
        _leaves(s, r, 11, (0.40, 0.42, 0.20))
        for _ in range(5):
            pos = _stem(s, r, r.uniform(0.2, 0.8), r.uniform(0.42, 0.85), (0.42, 0.40, 0.18))
            c = np.array(hues[s.col]) * r.uniform(0.85, 1.05)
            for k in range(6):
                a = math.tau * k / 6 + 0.3
                s.blob(pos(1) + (math.cos(a) * 0.085, math.sin(a) * 0.034), 3.3, 2.2, -a, np.clip(c, 0, 1), c * 0.16)
            s.blob(pos(1), 1.9, 1.7, 0, (1.0, 0.92, 0.50), (1.0, 0.70, 0.20))
    m = Mesh()
    _cards(m, 4, 0.32, 0.44, random.Random(14), 0.22)
    return _finish("desertbloom_a", m, s)


def emberaloe_a():
    """Lô hội than hồng: hoa thị lá nhọn xanh lam tím, mép và mũi rực cam."""
    r, m = random.Random(29), Mesh()
    n = 64
    y, x = np.mgrid[0:n, 0:n] / float(n)
    v, w = 1 - y, np.abs(x - 0.5) * 2
    shape = w < np.clip(1.02 - v, 0, 1) ** 0.55 * (0.90 - 0.10 * (np.floor(v * 14) % 2))
    g = T.fbm_tile(n, n, 8, 8, 3, 6)
    edge = T.step(0.45, 0.95, w / np.maximum(np.clip(1.02 - v, 0, 1) ** 0.55, 0.05)) * T.step(0.05, 0.3, v)
    hot = np.clip(edge * 0.75 + T.step(0.66, 0.95, v), 0, 1)
    col = T.mix(T.mix((0.10, 0.26, 0.30), (0.34, 0.52, 0.46), g), (1.0, 0.44, 0.10), hot * 0.85)
    al = np.concatenate([col, shape[..., None].astype(float)], -1)
    al[..., :3] = T.dilate(al[..., :3], shape, 6)
    glow = hot[..., None] * np.array((1.0, 0.30, 0.05)) * shape[..., None]
    for i in range(14):
        a, up = i * 2.39996, 0.22 + 0.95 * i / 13
        d, s = np.array((math.cos(a), math.sin(a), 0)), np.array((-math.sin(a), math.cos(a), 0))
        l, half, rows = 0.78 - 0.16 * i / 13, 0.13, []
        for k in range(3):
            t = k / 2
            p = d * (0.05 + l * t * math.cos(up)) + (0, 0, l * (math.sin(up) * t + 0.10 * math.sin(math.pi * t)) - 0.05)
            nrm = np.array((0, 0, 1.0)) + d * 0.4
            rows.append([(m.vert(p + s * side * half, color=(0.05 * k, 1.0, 0.5), normal=nrm / np.linalg.norm(nrm)), ((side + 1) / 2, 0.01 + 0.98 * t)) for side in (-1, 1)])
        for p, q in zip(rows, rows[1:]):
            f = [p[0], p[1], q[1], q[0]]
            m.face([c[0] for c in f], [c[1] for c in f], "leaves")
    import lib_scene as S
    S.reset()
    m.to_object("emberaloe_a", {"leaves": S.material("leaves", T.quantize(al, 40), emission=T.quantize(glow, 40), roughness=0.7, cutout=True, prefix="emberaloe_a")}, color=True)
    return S.export("emberaloe_a", import_params=S.FOLIAGE_IMPORT)


BUILD = {"palm_a": palm_a, "tamarisk_a": tamarisk_a, "thorn_a": thorn_a, "stipa_a": stipa_a, "desertbloom_a": desertbloom_a, "emberaloe_a": emberaloe_a}
