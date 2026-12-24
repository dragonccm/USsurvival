"""Hoa dại, thạch nam, hoa chuông trăng và nấm phát sáng. Phần sáng nằm ở texture emission, shader tăng lên về đêm."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh

COLS = 4  # mỗi texture 256x128 chứa 4 khóm khác nhau, mỗi tấm lá dùng một cột


class Sheet:
    """Vẽ song song màu và phần phát sáng; x tính trong cột hiện tại."""

    def __init__(self):
        self.c, self.e, self.col = T.Canvas(256, 128), T.Canvas(256, 128), 0

    def at(self, p):
        return np.array(((self.col + min(max(p[0], 0.04), 0.96)) / COLS, p[1]))

    def line(self, a, b, col, w=1.0, glow=(0, 0, 0)):
        self.c.line(self.at(a), self.at(b), col, w)
        self.e.line(self.at(a), self.at(b), glow, w)

    def blob(self, p, rx, ry, ang, col, glow=(0, 0, 0)):
        self.c.blob(self.at(p), rx, ry, ang, col)
        self.e.blob(self.at(p), rx, ry, ang, glow)

    def maps(self):
        return T.quantize(self.c.rgba(), 40), T.quantize(self.e.rgb * self.c.a[..., None], 40)


def _stem(s, r, x, top, col=(0.16, 0.30, 0.09)):
    """Thân hơi cong; trả về hàm vị trí theo t."""
    lean = r.uniform(-0.16, 0.16)
    pos = lambda t: np.array((x + lean * t * t, top * t))
    for k in range(8):
        s.line(pos(k / 8), pos((k + 1) / 8), np.array(col) * (0.6 + 0.6 * k / 8), 1.8)
    return pos


def _leaves(s, r, n=9, col=(0.20, 0.38, 0.11)):
    for _ in range(n):
        x = r.uniform(0.18, 0.82)
        tip = (x + r.uniform(-0.28, 0.28), r.uniform(0.18, 0.42))
        s.line((x, 0), tip, np.array(col) * r.uniform(0.6, 1.1), r.uniform(1.6, 3.0))


def _cards(m, n, half, h, r, lean=0.16):
    for i in range(n):
        a = math.pi * i / n + r.uniform(-0.25, 0.25)
        d, phase = np.array((math.cos(a), math.sin(a), 0.0)), r.random()
        out = np.array((-d[1], d[0], 0.0)) * (1 if i % 2 else -1)
        at = np.array((r.uniform(-1, 1), r.uniform(-1, 1), 0)) * half * 0.35
        rows = []
        for t in (0.0, 1.0):
            row = []
            for side in (-1, 1):
                p = at + d * side * half + out * lean * h * t + (0, 0, t * h - 0.03)
                nrm = np.array((p[0], p[1], 0)) * 0.5 + (0, 0, 1)
                row.append((m.vert(p, color=(t, 1.0, phase), normal=nrm / np.linalg.norm(nrm)),
                            ((i % COLS + 0.01 + 0.98 * (side + 1) / 2) / COLS, 0.01 + 0.98 * t)))
            rows.append(row)
        q = [rows[0][0], rows[0][1], rows[1][1], rows[1][0]]
        m.face([c[0] for c in q], [c[1] for c in q], "leaves")


def _finish(name, m, sheet):
    S.reset()
    albedo, glow = sheet.maps()
    m.to_object(name, {"leaves": S.material("leaves", albedo, emission=glow, roughness=0.95, cutout=True, prefix=name)}, color=True)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def _daisy(s, p, r, petal, heart, size, glow):
    turn = r.random()
    for k in range(7):
        a = math.tau * (k + turn) / 7
        q = np.array(p) + np.array((math.cos(a) * 2.0, math.sin(a) * 0.8)) * size / 128
        s.blob(q, size * 0.62, size * 0.36, a, np.array(petal) * r.uniform(0.82, 1.1), np.array(petal) * glow)
    s.blob(p, size * 0.42, size * 0.36, 0, heart, np.array(heart) * glow * 1.5)


def flowers_a():
    """Đồng cỏ: cúc trắng, thanh cúc lam, liễu lan hồng tím, mao lương vàng."""
    r, s = random.Random(21), Sheet()
    for s.col in range(COLS):
        _leaves(s, r)
        for _ in range(7 if s.col != 2 else 4):
            x, top = r.uniform(0.18, 0.82), r.uniform(0.50, 0.90)
            pos = _stem(s, r, x, top)
            if s.col == 0:
                _daisy(s, pos(1), r, (0.80, 0.76, 0.70), (0.86, 0.58, 0.12), 4.2, 0.10)
            elif s.col == 1:
                _daisy(s, pos(1), r, (0.27, 0.34, 0.84), (0.36, 0.14, 0.54), 3.9, 0.20)
            elif s.col == 3:
                _daisy(s, pos(1), r, (0.86, 0.60, 0.10), (0.76, 0.36, 0.06), 3.3, 0.12)
            else:
                for k in range(15):
                    t = 0.50 + 0.50 * k / 14
                    c = T.mix((0.78, 0.22, 0.48), (0.50, 0.18, 0.66), (t - 0.5) * 2) * r.uniform(0.85, 1.12)
                    s.blob(pos(t) + ((-1) ** k * 0.09 * (1.25 - t), 0), 2.8 * (1.4 - t) + 0.8, 1.8, 0.4 * (-1) ** k, c, c * 0.14)
    m = Mesh()
    _cards(m, 4, 0.34, 0.50, random.Random(3))
    return _finish("flowers_a", m, s)


def heather_a():
    """Cao nguyên: bụi thạch nam tím hồng, thấp và dày."""
    r, s = random.Random(33), Sheet()
    for s.col in range(COLS):
        for _ in range(17):
            x = r.uniform(0.14, 0.86)
            top = r.uniform(0.45, 0.94) * (1 - abs(x - 0.5) * 0.7)
            pos = _stem(s, r, x, top, (0.24, 0.26, 0.12))
            hue = T.mix((0.40, 0.16, 0.56), (0.66, 0.30, 0.60), r.random())
            for k in range(11):
                t = 0.40 + 0.60 * k / 10
                c = hue * r.uniform(0.70, 1.15)
                s.blob(pos(t) + (r.uniform(-0.05, 0.05), 0), 2.0, 1.6, 0, np.clip(c, 0, 1), c * 0.08)
    m = Mesh()
    _cards(m, 4, 0.44, 0.42, random.Random(6), 0.30)
    return _finish("heather_a", m, s)


def moonbell_a():
    """Hoa chuông trăng: chuông rủ lam ngọc, tự sáng về đêm."""
    r, s = random.Random(47), Sheet()
    for s.col in range(COLS):
        _leaves(s, r, 7, (0.10, 0.32, 0.22))
        body = T.mix((0.42, 0.92, 0.98), (0.68, 0.62, 1.0), s.col / 3)
        for _ in range(3):
            x, top = r.uniform(0.25, 0.75), r.uniform(0.66, 0.93)
            pos = _stem(s, r, x, top, (0.12, 0.34, 0.26))
            for k in range(5):
                side = (-1) ** k
                hook = pos(0.55 + 0.45 * k / 4) + (side * 0.12, -0.015)
                s.line(pos(0.55 + 0.45 * k / 4), hook, (0.14, 0.36, 0.28), 1.0)
                s.blob(hook - (0, 0.035), 3.4, 4.8, 0, body, body * 0.55)
                s.blob(hook - (0, 0.065), 4.2, 1.8, 0, T.mix(body, (1, 1, 1), 0.5), T.mix(body, (1, 1, 1), 0.35))
    m = Mesh()
    _cards(m, 3, 0.26, 0.58, random.Random(9), 0.22)
    return _finish("moonbell_a", m, s)


def glowcap_a():
    """Cụm nấm phát sáng bốn cây: mũ lam tím viền sáng, đốm và phiến nấm rực."""
    m = Mesh()
    ring = lambda c, rad, z, n: [np.array((c[0] + math.cos(math.tau * k / n) * rad, c[1] + math.sin(math.tau * k / n) * rad, z)) for k in range(n)]
    for x, y, h, rad, lean, n in ((0, 0, 0.30, 0.135, 0.03, 7), (0.15, 0.07, 0.19, 0.090, 0.03, 6), (-0.12, 0.09, 0.14, 0.072, -0.02, 5), (0.03, -0.15, 0.10, 0.055, 0.01, 5)):
        top = (x + lean, y)
        m.shell([ring((x, y), rad * 0.26, -0.03, 4), ring(top, rad * 0.18, h, 4)], (0.52, 0.0, 0.98, 1.0), "glow")
        m.shell([ring(top, rad * 0.2, h - rad * 0.10, n), ring(top, rad, h - rad * 0.30, n), ring(top, rad * 0.66, h + rad * 0.40, n), ring(top, 0.004, h + rad * 0.72, n)],
                (0.0, 0.0, 0.48, 1.0), "glow", v=[0, 0.34, 0.74, 1.0])
    y, x = np.mgrid[0:128, 0:128] / 128.0
    v = 1 - y
    g = T.fbm_tile(128, 128, 6, 6, 4, 12)
    cap = T.mix((0.16, 0.20, 0.52), (0.10, 0.48, 0.62), g)
    row = np.floor(v * 9)
    spot = (np.hypot(((x * 10 + row * 0.5) % 1) - 0.5, (v * 9) % 1 - 0.5) < 0.27) & (v > 0.42)
    rim = T.step(0.46, 0.34, v)
    gills = v < 0.34
    lamella = 0.45 + 0.55 * (np.abs(((x * 30) % 1) - 0.5) * 2)
    cap = np.where(spot[..., None], (0.75, 1.0, 0.95), np.where(gills[..., None], np.array((0.35, 0.90, 0.85)) * lamella[..., None], cap))
    glow = spot[..., None] * np.array((0.45, 1.0, 0.90)) + ((rim * 0.55) * (np.where(gills, lamella, 1)))[..., None] * np.array((0.20, 0.95, 0.85)) + np.array((0.02, 0.07, 0.12))
    stem = T.mix((0.62, 0.74, 0.72), (0.40, 0.55, 0.62), g)
    right = (x > 0.5)[..., None]
    albedo = np.where(right, stem, cap)
    glow = np.where(right, np.array((0.10, 0.42, 0.40)) * v[..., None] ** 2, glow)
    S.reset()
    m.to_object("glowcap_a", {"glow": S.material("glow", T.quantize(albedo, 32), emission=T.quantize(np.clip(glow, 0, 1), 32), roughness=0.6, prefix="glowcap_a")})
    return S.export("glowcap_a", import_params=S.FOLIAGE_IMPORT)


BUILD = {"flowers_a": flowers_a, "heather_a": heather_a, "moonbell_a": moonbell_a, "glowcap_a": glowcap_a}
