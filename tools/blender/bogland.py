"""Cây cỏ đầm Myrkmýrr: cây chết vặn vẹo rủ rêu, bạch dương chìm, sậy, bồn bồn, súng, nấm khổng lồ, bông lau trắng, diên vĩ."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from flora import COLS, Sheet, _cards, _finish, _leaves, _stem
from lib_mesh import Mesh, ring
from oldtrees import bole
from trees import SPRIG_A, SPRIG_B, birch_bark, finish, trunk


def bog_bark(seed):
    """Vỏ tím nâu khô nứt dọc, rêu ngọc bám trong khe."""
    g = T.fbm_tile(128, 128, 5, 4, 4, seed)
    x = np.mgrid[0:128, 0:128][1] / 128
    groove = np.abs(((x * 7 + g * 2.6) % 1) - 0.5) * 2
    fine = T.fbm_tile(128, 128, 30, 8, 3, seed + 3)
    tone = T.step(0.05, 0.6, groove) * 0.65 + fine * 0.35
    col = T.ramp(tone, [(0.1, (0.075, 0.045, 0.085)), (0.5, (0.25, 0.165, 0.235)), (0.95, (0.50, 0.37, 0.43))])
    moss = T.step(0.52, 0.64, T.fbm_tile(128, 128, 4, 5, 4, seed + 9))
    col = T.mix(col, T.ramp(fine, [(0.2, (0.03, 0.19, 0.13)), (0.8, (0.16, 0.46, 0.27))]), moss * 0.9)
    return T.quantize(col, 36), T.normal_map(tone * 2.0 + moss * 0.6, 0.9, True)


def moss_curtain(seed, low, high):
    """Màn rêu rủ: sợi dài so le, ngọn sáng."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for layer, shade in enumerate((0.55, 0.8, 1.05)):
        for _ in range((30, 26, 18)[layer]):
            x = r.uniform(0.06, 0.94)
            end = r.uniform(0.04, 0.62) + abs(x - 0.5) * 0.35
            wob, ph = r.uniform(0.008, 0.03), r.uniform(0, 6)
            pos = lambda t: np.array((x + math.sin(t * 7 + ph) * wob, 1.0 - (1.0 - end) * t))
            for k in range(12):
                c.line(pos(k / 12), pos((k + 1) / 12), T.mix(low, high, k / 11) * shade, 3.4 * (1 - k / 13))
                if k % 2:
                    c.line(pos(k / 12), pos(k / 12) + (r.uniform(-0.035, 0.035), -0.05), T.mix(low, high, k / 11) * shade * 1.1, 1.0)
    c.line((0.02, 0.985), (0.98, 0.985), np.array(low) * 0.8, 4)
    return c.rgba()


def leaf_tuft(seed, low, high):
    """Chùm lá thưa còn sót trên cành."""
    r, c = random.Random(seed), T.Canvas(128, 128)
    for _ in range(9):
        a = r.uniform(-1.3, 1.3)
        c.line((0.5, 0.04), (0.5 + math.sin(a) * 0.4, 0.06 + math.cos(a) * 0.75), (0.17, 0.10, 0.15), 1.7)
    for k in range(95):
        a, q = r.uniform(-1.45, 1.45), r.uniform(0.18, 0.86)
        p = (0.5 + math.sin(a) * q * 0.52, 0.06 + math.cos(a) * q * 0.95)
        c.blob(p, r.uniform(2.6, 4.6), r.uniform(1.6, 2.6), r.uniform(0, 3.1), np.clip(T.mix(low, high, p[1] * 0.7 + r.uniform(-0.2, 0.4)), 0, 1))
    return c.rgba()


def drape(m, r, at, axis, wide, tall, center):
    """Hai tấm rêu chéo nhau treo dưới cành; mép dưới đung đưa."""
    u0, v0, u1, v1 = SPRIG_A
    phase = r.random()
    for k in range(2):
        d = np.array((math.cos(axis + k * 1.35), math.sin(axis + k * 1.35), 0.0))
        w, h = wide * (1.0 if k == 0 else 0.7), tall * (1.0 if k == 0 else 0.8)
        rows = []
        for j in range(3):
            row = []
            for s in (-1, 1):
                p = np.array(at) + d * s * w * 0.5 * (1 - 0.12 * j) - (0, 0, h * j / 2 - 0.05)
                n = (p - center) * (1, 1, 0.5)
                n = n / (np.linalg.norm(n) + 1e-6) + (0, 0, 0.55)
                row.append((m.vert(p, color=((0.03, 0.35, 0.85)[j], 1.0, phase), normal=n / np.linalg.norm(n)),
                            (u0 + (u1 - u0) * (s + 1) / 2, v1 - (v1 - v0) * j / 2)))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            q = [b[0], b[1], a[1], a[0]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")


def tuft(m, r, at, size, center):
    u0, v0, u1, v1 = SPRIG_B
    phase, turn = r.random(), r.uniform(0, 3)
    for k in range(2):
        d = np.array((math.cos(turn + k * 1.57), math.sin(turn + k * 1.57), 0.0))
        q = []
        for a, b in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
            p = np.array(at) + d * a * size * 0.5 + (0, 0, size * (b - 0.25))
            n = (p - center) / (np.linalg.norm(p - center) + 1e-6) + (0, 0, 0.5)
            q.append((m.vert(p, color=(0.4 + 0.5 * b, 1.0, phase), normal=n / np.linalg.norm(n)), (u0 + (u1 - u0) * (a + 1) / 2, v0 + (v1 - v0) * b)))
        m.face([c[0] for c in q], [c[1] for c in q], "leaves")


def bog_tree():
    """Cây chết cổ thụ 8,5 m: rễ kiềng nhấc thân khỏi nước, cành khuỷu, rêu rủ như màn."""
    r, m = random.Random(8), Mesh()
    path = [(0, 0, -0.6), (0, 0, 0.35), (0.28, 0.08, 1.5), (0.02, -0.34, 3.1), (0.60, -0.12, 4.7), (0.34, 0.42, 6.2), (0.80, 0.30, 7.6)]
    first = len(m.uvs)
    bole(m, path, [1.0, 0.74, 0.54, 0.47, 0.37, 0.24, 0.06], 8, 3, 1.0, (0.8, 0.55, 0.22))
    for f in range(first, len(m.uvs)):
        m.uvs[f] = [(u, v * 7) for u, v in m.uvs[f]]
    at = lambda z: np.array([float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)] + [z])
    for i in range(6): # rễ kiềng
        a, l = i * math.tau / 6 + r.uniform(-0.25, 0.25), r.uniform(1.5, 2.3)
        d = np.array((math.cos(a), math.sin(a), 0))
        trunk(m, [tuple(d * 0.35 + (0, 0, 1.0)), tuple(d * l * 0.62 + (0, 0, 0.62)), tuple(d * l + (0, 0, -0.5))], [0.24, 0.17, 0.07], 4)
    center = np.array((0.3, 0, 4.6))
    az = 0.3
    for i in range(8):
        t = i / 7
        z = 2.9 + 4.3 * t
        az += 2.39996
        l = (3.5 - 1.7 * t) * r.uniform(0.88, 1.12)
        d, s = np.array((math.cos(az), math.sin(az), 0)), np.array((-math.sin(az), math.cos(az), 0))
        k = r.choice((-1, 1)) * 0.28
        p = [at(z), at(z) + d * l * 0.34 + s * k + (0, 0, 0.55), at(z) + d * l * 0.68 - s * k + (0, 0, 0.42), at(z) + d * l + (0, 0, 1.15)]
        trunk(m, [tuple(q) for q in p], [0.19 - 0.08 * t, 0.14 - 0.06 * t, 0.085 - 0.03 * t, 0.015], 4)
        twig = p[2] + d * 0.5 + s * k * 3.4 + (0, 0, 0.55)
        trunk(m, [tuple(p[2]), tuple(twig)], [0.06, 0.012], 3)
        drape(m, r, p[2] - (0, 0, 0.02), az, 1.25, r.uniform(1.6, 2.5) * (1.1 - 0.35 * t), center)
        drape(m, r, p[1] - (0, 0, 0.05), az, 0.95, r.uniform(1.1, 1.8), center)
        tuft(m, r, p[3], 1.15, center)
        if i % 2:
            tuft(m, r, twig, 0.95, center)
    tuft(m, r, at(7.6), 1.3, center)
    low, high = np.array((0.06, 0.20, 0.15)), np.array((0.40, 0.66, 0.36))
    return finish("bog_tree", m, path, (moss_curtain(3, low, high), leaf_tuft(4, (0.16, 0.10, 0.24), (0.62, 0.34, 0.60))), bog_bark(5), 0.62, 1.8, 0.8)


def drowned_birch():
    """Bạch dương chìm 6,5 m: thân trắng gãy ngọn, vài cành, ít lá vàng chanh và rêu mỏng."""
    r, m = random.Random(15), Mesh()
    path = [(0, 0, -0.9), (0.02, 0, 0.3), (0.22, 0.05, 2.2), (0.50, 0.02, 4.2), (0.62, 0.10, 5.9)]
    trunk(m, path, [0.24, 0.17, 0.135, 0.10, 0.055], 6, flare=0.4)
    at = lambda z: np.array([float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)] + [z])
    center = np.array((0.4, 0, 3.8))
    for i, z in enumerate((2.3, 3.0, 3.7, 4.4, 5.0, 5.6)):
        a, l = 0.8 + i * 2.39996, 1.75 - 0.17 * i
        d = np.array((math.cos(a), math.sin(a), 0))
        mid, tip = at(z) + d * l * 0.5 + (0, 0, 0.55), at(z) + d * l + (0, 0, 0.72)
        trunk(m, [tuple(at(z)), tuple(mid), tuple(tip)], [0.05, 0.032, 0.008], 3)
        if i % 2 == 0:
            drape(m, r, mid, a, 0.75, r.uniform(0.9, 1.4), center)
        tuft(m, r, tip, 0.95, center)
        tuft(m, r, mid + (0, 0, 0.2), 0.8, center)
    tuft(m, r, at(5.9), 1.0, center)
    low, high = np.array((0.07, 0.17, 0.15)), np.array((0.34, 0.58, 0.42))
    return finish("drowned_birch", m, path, (moss_curtain(13, low, high), leaf_tuft(14, (0.28, 0.36, 0.10), (0.88, 0.80, 0.26))), birch_bark(21), 0.17, 1.5, 0.9)


def _blades(s, r, n, top, low, high, width=2.4):
    for _ in range(n):
        x, lean, h = r.uniform(0.10, 0.90), r.uniform(-0.17, 0.17), top * r.uniform(0.6, 1.0)
        pos = lambda t: np.array((x + lean * t * t, h * t))
        k = r.uniform(0.7, 1.1)
        for i in range(8):
            s.line(pos(i / 8), pos((i + 1) / 8), T.mix(low, high, i / 7) * k, max(1.0, width * (1 - i / 9)))


def _tall_cards(name, sheet, n, half, h, seed, lean):
    """Tấm lá cao ba hàng đỉnh để gió uốn cong được."""
    r, m = random.Random(seed), Mesh()
    for i in range(n):
        a = math.pi * i / n + r.uniform(-0.2, 0.2)
        d, phase = np.array((math.cos(a), math.sin(a), 0.0)), r.random()
        out = np.array((-d[1], d[0], 0.0)) * (1 if i % 2 else -1)
        at, tall = out * r.uniform(0, half * 0.5), h * r.uniform(0.85, 1.1)
        rows = []
        for k, (bend, z) in enumerate(((0.0, 0.0), (0.05, 0.5), (0.18, 1.0))):
            row = []
            for side in (-1, 1):
                p = at + d * side * half + out * lean * bend * tall * 4 + (0, 0, z * tall - 0.08)
                nrm = np.array((p[0], p[1], 0)) * 0.5 + (0, 0, 1)
                row.append((m.vert(p, color=((k / 2) ** 1.4, 1.0, phase), normal=nrm / np.linalg.norm(nrm)),
                            ((i % COLS + 0.01 + 0.98 * (side + 1) / 2) / COLS, 0.01 + 0.98 * k / 2)))
            rows.append(row)
        for x, y in zip(rows, rows[1:]):
            q = [x[0], x[1], y[1], y[0]]
            m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return _finish(name, m, sheet)


def reed_a():
    """Lùm sậy cao 2,7 m, cờ lau tím hồng."""
    r, s = random.Random(61), Sheet()
    low, high = np.array((0.05, 0.17, 0.12)), np.array((0.34, 0.62, 0.26))
    for s.col in range(COLS):
        _blades(s, r, 15, 0.72, low, high)
        for _ in range(6):
            pos = _stem(s, r, r.uniform(0.22, 0.78), r.uniform(0.72, 0.95), (0.42, 0.46, 0.20))
            for k in range(12):
                t = 0.74 + 0.26 * k / 11
                c = T.mix((0.42, 0.18, 0.40), (0.92, 0.62, 0.70), k / 11) * r.uniform(0.85, 1.1)
                s.line(pos(t), pos(t) + (r.uniform(-0.10, 0.10) * (1.4 - t), -0.035), c, 1.8)
    return _tall_cards("reed_a", s, 6, 0.62, 2.6, 5, 0.6)


def cattail_a():
    """Bồn bồn cao 1,6 m: bắp nâu nhung, lá gươm xanh ngọc."""
    r, s = random.Random(67), Sheet()
    for s.col in range(COLS):
        _blades(s, r, 9, 0.92, np.array((0.04, 0.17, 0.12)), np.array((0.24, 0.60, 0.33)), 3.0)
        for _ in range(3):
            pos = _stem(s, r, r.uniform(0.25, 0.75), r.uniform(0.78, 0.97), (0.36, 0.48, 0.18))
            for k in range(9):
                t = 0.74 + 0.16 * k / 8
                s.blob(pos(t), 2.7, 2.6, 0, T.mix((0.30, 0.12, 0.06), (0.62, 0.31, 0.13), k / 8))
            s.line(pos(0.92), pos(1.0), (0.80, 0.66, 0.34), 1.0)
    m = Mesh()
    _cards(m, 4, 0.34, 1.55, random.Random(4), 0.10)
    return _finish("cattail_a", m, s)


def bogcotton_a():
    """Bông lau đầm: cầu bông trắng ánh lam, đêm hơi sáng."""
    r, s = random.Random(71), Sheet()
    for s.col in range(COLS):
        _leaves(s, r, 9, (0.14, 0.40, 0.22))
        for _ in range(6):
            pos = _stem(s, r, r.uniform(0.2, 0.8), r.uniform(0.55, 0.90), (0.22, 0.40, 0.20))
            for _ in range(9):
                q = pos(1) + (r.uniform(-0.07, 0.07), r.uniform(-0.055, 0.035))
                c = np.array((0.88, 0.92, 1.0)) * r.uniform(0.80, 1.0)
                s.blob(q, 2.6, 2.3, r.uniform(0, 3), c, c * (0.14, 0.24, 0.32))
    m = Mesh()
    _cards(m, 4, 0.34, 0.62, random.Random(5), 0.20)
    return _finish("bogcotton_a", m, s)


def marshlight_a():
    """Diên vĩ ma trơi: cánh tím chàm, lòng hoa rực xanh lục lam."""
    r, s = random.Random(73), Sheet()
    for s.col in range(COLS):
        _blades(s, r, 7, 0.62, np.array((0.03, 0.20, 0.16)), np.array((0.16, 0.52, 0.34)), 3.0)
        for _ in range(2):
            pos = _stem(s, r, r.uniform(0.28, 0.72), r.uniform(0.66, 0.90), (0.12, 0.36, 0.24))
            c = T.mix((0.42, 0.20, 0.92), (0.80, 0.26, 0.82), r.random())
            for a in (-2.5, -0.6, 0.9, 1.57, 2.3):
                q = pos(1) + np.array((math.cos(a) * 0.12, math.sin(a) * 0.055))
                s.blob(q, 4.4, 2.5, -a * 0.8, c * r.uniform(0.8, 1.15), c * 0.30)
            s.blob(pos(1), 2.4, 3.0, 0, (0.70, 1.0, 0.75), (0.45, 1.0, 0.72))
    m = Mesh()
    _cards(m, 3, 0.30, 0.78, random.Random(12), 0.14)
    return _finish("marshlight_a", m, s)


def lily_a():
    """Đám lá súng rộng 2,4 m nằm trên nước, hai đoá sen sáng dịu."""
    n = 128
    y, x = np.mgrid[0:n, 0:n * 2] / n
    al, gl = np.zeros((n, n * 2, 4)), np.zeros((n, n * 2, 3))
    dx, dy = x - 0.5, 0.5 - y
    rad, ang = np.hypot(dx, dy) / 0.48, np.arctan2(dy, dx)
    vein = np.abs(((ang * 11 / math.tau) % 1) - 0.5) * 2
    g = T.fbm_tile(n * 2, n, 12, 6, 3, 5)
    pad = T.ramp(np.clip(g * 0.7 + rad * 0.3, 0, 1), [(0.2, (0.05, 0.27, 0.15)), (0.6, (0.13, 0.46, 0.21)), (0.95, (0.40, 0.62, 0.24))])
    pad = T.mix(pad, (0.34, 0.66, 0.36), T.step(0.86, 1.0, vein) * 0.7)
    pad = T.mix(pad, (0.56, 0.20, 0.34), T.step(0.86, 0.97, rad)) # viền đỏ tía
    on = (rad < 1) & ~((np.abs(ang - 0.4) < 0.17) & (rad > 0.12))
    al[..., :3], al[..., 3] = pad, on
    # Nửa phải: đoá sen nhìn nghiêng.
    c, e, r = T.Canvas(n, n), T.Canvas(n, n), random.Random(3)
    for layer, k in enumerate((9, 7, 5)):
        for i in range(k):
            a = (i / (k - 1) - 0.5) * (2.7 - 0.7 * layer)
            for t in np.linspace(0, 1, 9):
                q = (0.5 + math.sin(a) * 0.40 * t, 0.14 + math.cos(a) * 0.60 * t)
                col = T.mix((1.0, 0.80, 0.92), (0.95, 0.32, 0.66), t) * (0.72 + 0.14 * layer)
                w = 9.0 * math.sin(math.pi * (0.18 + 0.78 * t))
                c.blob(q, w, 5.5, 0, np.clip(col, 0, 1))
                e.blob(q, w, 5.5, 0, col * (0.34, 0.16, 0.34) * (1.2 - t))
    c.blob((0.5, 0.30), 11, 8, 0, (1.0, 0.86, 0.36))
    e.blob((0.5, 0.30), 11, 8, 0, (1.0, 0.75, 0.25))
    al[:, n:], gl[:, n:] = c.rgba(), e.rgb * c.a[..., None]
    m = Mesh()

    def quad(at, d, s, z, uv):
        ids = [m.vert(np.array(at) + d * a + s * b + (0, 0, z if b > 0 or z == 0 else 0), color=(0.0, 1.0, 0.3), normal=(0, 0, 1)) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        m.face(ids, [(uv + u * 0.498 + 0.001, v * 0.99 + 0.005) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))], "leaves")
    for px, py, size in ((0, 0, 0.52), (0.88, 0.30, 0.42), (-0.55, 0.75, 0.46), (-0.80, -0.35, 0.36), (0.36, -0.82, 0.47), (0.52, 1.05, 0.30)):
        a = r.uniform(0, 6)
        quad((px, py, 0.012 * r.randint(0, 3)), np.array((math.cos(a), math.sin(a), 0)) * size, np.array((-math.sin(a), math.cos(a), 0)) * size, 0, 0.0)
    for px, py, size in ((0.10, 0.12, 0.25), (-0.72, 0.62, 0.19)):
        for a in (0.3, 1.87):
            d = np.array((math.cos(a), math.sin(a), 0)) * size
            ids = [m.vert(np.array((px, py, 0.0)) + d * u + (0, 0, h * size * 1.8), color=(0.0, 1.0, 0.3), normal=(0, 0, 1)) for u, h in ((-1, 0), (1, 0), (1, 1), (-1, 1))]
            m.face(ids, [(0.501 + u * 0.498, v * 0.99 + 0.005) for u, v in ((0, 0), (1, 0), (1, 1), (0, 1))], "leaves")
    S.reset()
    m.to_object("lily_a", {"leaves": S.material("leaves", T.quantize(al, 40), emission=T.quantize(np.clip(gl, 0, 1), 40), roughness=0.6, cutout=True, prefix="lily_a")}, color=True)
    return S.export("lily_a", import_params=S.FOLIAGE_IMPORT)


def giantcap_mesh(near):
    m = Mesh()
    circle = lambda c, rad, z, n, wob=0.0: [np.array((c[0] + math.cos(math.tau * k / n) * rad * (1 + wob * math.sin(k * 2.3)), c[1] + math.sin(math.tau * k / n) * rad * (1 + wob * math.cos(k * 1.7)), z)) for k in range(n)]
    caps = ((0, 0, 3.1, 1.55, 0.30, 11), (1.15, 0.45, 1.75, 0.88, 0.22, 9), (-0.85, 0.75, 1.15, 0.62, -0.14, 8), (0.25, -1.05, 0.75, 0.42, 0.06, 7))
    for x, y, h, rad, lean, n in caps[:4 if near else 2]:
        n = n if near else 6
        top = (x + lean, y)
        stem = [circle((x, y), rad * 0.24, -0.4, n - 4), circle((x + lean * 0.25, y), rad * 0.15, h * 0.4, n - 4), circle(top, rad * 0.13, h, n - 4)] if near else [circle((x, y), rad * 0.2, -0.4, 3), circle(top, rad * 0.14, h, 3)]
        m.shell(stem, (0.51, 0.0, 0.99, 1.0), "glow")
        prof = ((0.14, -0.02, 0.0), (0.98, -0.20, 0.30), (1.0, -0.12, 0.38), (0.80, 0.20, 0.62), (0.45, 0.42, 0.82), (0.02, 0.50, 1.0)) if near else ((0.14, -0.02, 0.0), (1.0, -0.17, 0.34), (0.62, 0.34, 0.75), (0.02, 0.50, 1.0))
        m.shell([circle(top, rad * a, h + rad * b, n, 0.05) for a, b, _ in prof], (0.0, 0.0, 0.49, 1.0), "glow", v=[c for _, _, c in prof])
        if near and rad > 0.8: # váy nấm rách dưới mũ
            m.shell([circle((x + lean * 0.8, y), rad * 0.15, h * 0.80, n - 4), circle((x + lean * 0.75, y), rad * 0.36, h * 0.70, n - 4, 0.15)], (0.51, 0.80, 0.99, 1.0), "glow")
    return m


def giantcap_a():
    """Nấm khổng lồ cao 3,9 m: mũ tím thẫm đốm sáng, phiến nấm rực lục lam."""
    n = 256
    y, x = np.mgrid[0:n, 0:n] / float(n)
    v = 1 - y
    g, f = T.fbm_tile(n, n, 8, 6, 4, 12), T.fbm_tile(n, n, 40, 24, 3, 19)
    cap = T.mix(T.mix((0.24, 0.07, 0.42), (0.58, 0.14, 0.62), g), (0.16, 0.30, 0.72), T.step(0.62, 0.34, v) * 0.6) * (0.72 + 0.5 * f)[..., None]
    spots = np.zeros((n, n))
    r = random.Random(4)
    for _ in range(46):
        cx, cy, q = r.uniform(0, 0.5), r.uniform(0.42, 0.97), r.uniform(0.010, 0.026)
        d = np.abs(x - cx)
        spots = np.maximum(spots, 1 - T.step(q * 0.7, q, np.hypot(np.minimum(d, 0.5 - d) * (0.7 + v * 1.5) ** -1 * 1.2, v - cy)))
    gill = v < 0.30
    lam = 0.35 + 0.65 * (np.abs(((x * 72) % 1) - 0.5) * 2)
    cap = T.mix(cap, (0.62, 1.0, 0.90), spots)
    cap = np.where(gill[..., None], np.array((0.28, 0.82, 0.72)) * lam[..., None], cap)
    rim = T.step(0.42, 0.33, v) * ~gill
    glow = spots[..., None] * np.array((0.35, 0.95, 0.80)) + gill[..., None] * (lam * (0.35 + v * 2.0))[..., None] * np.array((0.14, 0.80, 0.62)) + rim[..., None] * np.array((0.55, 0.18, 0.80)) * 0.7
    fibre = np.abs(((x * 34 + g * 1.5) % 1) - 0.5) * 2
    stem = T.mix((0.36, 0.30, 0.50), (0.80, 0.80, 0.86), fibre * 0.6 + f * 0.4)
    right = (x > 0.5)[..., None]
    albedo = np.where(right, stem, cap)
    glow = np.where(right, np.array((0.10, 0.44, 0.40)) * (v ** 3)[..., None], glow)
    S.reset()
    mats = {"glow": S.material("glow", T.quantize(np.clip(albedo, 0, 1), 36), normal=T.normal_map(np.where(gill, lam * 1.5, f + spots), 0.7), emission=T.quantize(np.clip(glow, 0, 1), 36), roughness=0.55, prefix="giantcap_a")}
    giantcap_mesh(True).to_object("lod0", mats, smooth_angle=60)
    giantcap_mesh(False).to_object("lod1", mats, smooth_angle=60)
    return S.export("giantcap_a", import_params=S.FOLIAGE_IMPORT)


BUILD = {"bog_tree": bog_tree, "drowned_birch": drowned_birch, "reed_a": reed_a, "cattail_a": cattail_a, "bogcotton_a": bogcotton_a,
         "marshlight_a": marshlight_a, "lily_a": lily_a, "giantcap_a": giantcap_a}
