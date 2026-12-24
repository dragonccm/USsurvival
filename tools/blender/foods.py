"""Mười món ăn nhặt được, mỗi món dưới 200 tam giác, một texture 128. Gốc ở đáy, cỡ lớn hơn thật một chút cho dễ thấy trong cỏ."""
import math
import numpy as np
import lib_tex as T
import lib_scene as S
from lib_mesh import Mesh, tube
from lib_paint import planks, tone
from props import finish, sheet

A, B, C_, D = (0, .5, .5, 1), (.5, .5, 1, 1), (0, 0, .5, .5), (.5, 0, 1, .5)      # bốn ô của atlas 128


def quads(*fns):
    """Ghép bốn hàm vẽ vào bốn ô A, B, C_, D."""
    def paint(u, v, w, h):
        out = [np.zeros((h, w, 3)), np.zeros((h, w)), np.full((h, w), 0.8), np.zeros((h, w)), np.zeros((h, w, 3))]
        for fn, (u0, v0, *_ ) in zip(fns, (A, B, C_, D)):
            s = slice(round((0.5 - v0) * h), round((1 - v0) * h)), slice(round(u0 * w), round((u0 + 0.5) * w))
            a, b = h // 2, w // 2
            y, x = np.mgrid[0:a, 0:b] + 0.5
            for o, val in zip(out, fn(x / b, 1 - y / a, b, a)):
                o[s] = val
        return tuple(out)
    return paint


def flat(base, seed, rough=0.8, lo=0.62, hi=0.7, freq=6, metal=0.0):
    def fn(u, v, w, h):
        g = T.fbm_tile(w, h, freq, freq, 4, seed)
        return tone(base, lo + hi * g), g * 1.5, np.full((h, w), rough), np.full((h, w), metal)
    return fn


def lathe(m, prof, rect, n=9, at=(0, 0, 0), sq=1.0):
    """Khối tròn xoay từ biên dạng (cao, bán kính)."""
    m.shell([[(at[0] + r * math.cos(a), at[1] + r * math.sin(a) * sq, at[2] + z) for a in np.arange(n) * math.tau / n] for z, r in prof], rect, "food")


def disc(m, z, r, rect, n=9, at=(0, 0), dome=0.0):
    ring_ = [m.vert((at[0] + r * math.cos(a), at[1] + r * math.sin(a), z)) for a in np.arange(n) * math.tau / n]
    c = m.vert((at[0], at[1], z + dome))
    uv = lambda i: (rect[0] + (rect[2] - rect[0]) * (0.5 + (m.verts[i][0] - at[0]) / r * 0.46), rect[1] + (rect[3] - rect[1]) * (0.5 + (m.verts[i][1] - at[1]) / r * 0.46))
    for i in range(n):
        f = [ring_[i], ring_[(i + 1) % n], c]
        m.face(f, [uv(x) for x in f], "food")


def export(name, m, paint, smooth=50, **kw):
    finish(name, m, {"food": sheet("food", paint, prefix=name, **kw)}, ao=(0.12, 0.5), smooth=smooth)
    return S.export(name, tint=True)


def meat():
    """Đùi nướng: thịt cháy cạnh, xương thò hai đầu."""
    S.reset()
    m = Mesh()
    path = [(-0.115, 0, 0.085), (-0.09, 0, 0.085), (-0.03, 0.005, 0.088), (0.04, 0.0, 0.080), (0.095, -0.005, 0.066), (0.115, -0.006, 0.062)]
    m.shell(tube(path, [(0.030, 0.030), (0.068, 0.066), (0.086, 0.082), (0.070, 0.066), (0.036, 0.034), (0.022, 0.022)], 9, ref=(0, 0, 1)), A, "food", cap0=True, cap1=True)
    m.shell(tube([(0.10, -0.005, 0.064), (0.17, -0.010, 0.058), (0.195, -0.012, 0.056), (0.213, -0.012, 0.055)], [0.013, 0.012, 0.024, 0.012], 6, ref=(0, 0, 1)), B, "food", cap1=True)
    m.shell(tube([(-0.105, 0, 0.085), (-0.140, 0, 0.085), (-0.150, 0, 0.085)], [0.016, 0.018, 0.010], 6, ref=(0, 0, 1)), B, "food", cap1=True)

    def roast(u, v, w, h):
        g, b = T.fbm_tile(w, h, 6, 6, 4, 3), T.fbm_tile(w, h, 4, 4, 4, 5)
        c = T.ramp(g, [(0.2, (0.225, 0.090, 0.045)), (0.55, (0.47, 0.205, 0.090)), (0.9, (0.68, 0.38, 0.185))])
        sear = np.abs(((v * 5 + u) % 1) - 0.5) < 0.09
        c = tone(T.mix(c, (0.60, 0.42, 0.28), T.step(0.62, 0.75, b) * 0.6), 1 - 0.55 * sear)
        return c, g * 2 - sear, 0.42 + 0.3 * b, np.zeros((h, w))
    bone = flat((0.80, 0.74, 0.60), 7, 0.6)
    return export("food_meat", m, quads(roast, bone, roast, bone))


def honey():
    """Hũ gốm, mật tràn mép, một miếng tầng ong tựa bên."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.058), (0.012, 0.070), (0.080, 0.094), (0.140, 0.078), (0.158, 0.062), (0.180, 0.070), (0.182, 0.058), (0.165, 0.052)), A)
    disc(m, 0.170, 0.054, C_, dome=0.008)
    # Dòng mật chảy qua mép.
    drip = [(0.030, 0.040, 0.176), (0.046, 0.058, 0.186), (0.052, 0.066, 0.165), (0.060, 0.074, 0.120), (0.056, 0.072, 0.088)]
    m.shell(tube(drip, [(0.016, 0.006), (0.018, 0.008), (0.015, 0.007), (0.010, 0.007), (0.012, 0.008)], 5, ref=(0.6, 0.8, 0)), C_, "food", cap0=True, cap1=True)
    m.box((0.120, 0.030, 0.052), (0.030, 0.110, 0.085), "food", np.eye(3), 0.25)
    comb_faces = range(len(m.faces) - 6, len(m.faces))
    for i in comb_faces:
        m.uvs[i] = [(D[0] + .02, .02), (D[2] - .02, .02), (D[2] - .02, D[3] - .02), (D[0] + .02, D[3] - .02)]

    def clay(u, v, w, h):
        g = T.fbm_tile(w, h, 7, 9, 4, 11)
        band = np.abs(v - 0.45) < 0.05
        zig = band & (np.abs(np.abs(((u * 9) % 1) - 0.5) * 2 - (v - 0.40) * 10) < 0.30)
        return tone(T.mix((0.47, 0.270, 0.165), (0.75, 0.62, 0.42), zig * 0.9), 0.62 + 0.6 * g), g, np.full((h, w), 0.72), np.zeros((h, w))

    def gold(u, v, w, h):
        g = T.fbm_tile(w, h, 4, 4, 3, 13)
        c = T.ramp(g, [(0.2, (0.62, 0.300, 0.035)), (0.8, (0.98, 0.650, 0.130))])
        return c, g, np.full((h, w), 0.16), np.zeros((h, w)), c * 0.10

    def comb(u, v, w, h):
        row = np.floor(v * 7)
        x = (u * 8 + (row % 2) * 0.5) % 1
        r = np.hypot(x - 0.5, (v * 7 - row) - 0.5)
        c = T.mix((0.80, 0.545, 0.180), (0.42, 0.200, 0.035), 1 - T.step(0.30, 0.44, r))
        return tone(c, 0.8 + 0.4 * T.fbm_tile(w, h, 5, 5, 3, 15)), T.step(0.3, 0.44, r) * 2, np.full((h, w), 0.40), np.zeros((h, w))
    return export("food_honey", m, quads(clay, clay, gold, comb))


def soup():
    """Bát gỗ tiện, nước súp sánh với củ và rau."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.058), (0.014, 0.060), (0.018, 0.072), (0.060, 0.120), (0.098, 0.136), (0.082, 0.118)), A, 10)
    disc(m, 0.084, 0.119, C_, 10, dome=0.004)
    rng = np.random.default_rng(5)
    for i in range(5):
        a = i * 1.35
        p = np.array((math.cos(a) * 0.062, math.sin(a) * 0.062, 0.088))
        m.box(p, (0.034, 0.028, 0.022), "food", euler_z(rng.uniform(0, 90)), 0.25)
        for k in range(len(m.faces) - 6, len(m.faces)):
            r = B if i % 2 else D
            m.uvs[k] = [(r[0] + .05 + .3 * q, r[1] + .05 + .3 * t) for q, t in ((0, 0), (1, 0), (1, 1), (0, 1))]
    # Thìa gỗ gác miệng bát.
    m.shell(tube([(-0.045, -0.055, 0.092), (-0.10, -0.10, 0.118), (-0.165, -0.150, 0.150)], [(0.010, 0.006), (0.008, 0.006), (0.012, 0.006)], 5, ref=(0, 0, 1)), A, "food", cap1=True)

    def wood(u, v, w, h):
        return planks(u, v, w, h, 21, 2, (0.40, 0.27, 0.165))

    def broth(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 4, 23)
        c = T.ramp(g, [(0.2, (0.36, 0.185, 0.070)), (0.8, (0.66, 0.425, 0.190))])
        leaf = T.fbm_tile(w, h, 16, 16, 2, 25) > 0.72
        return np.where(leaf[..., None], np.array((0.20, 0.31, 0.10)), c), g, np.full((h, w), 0.22), np.zeros((h, w))
    return export("food_soup", m, quads(wood, flat((0.78, 0.41, 0.14), 27, 0.6), broth, flat((0.74, 0.66, 0.44), 29, 0.6)))


def euler_z(deg):
    a = math.radians(deg)
    return np.array(((math.cos(a), -math.sin(a), 0), (math.sin(a), math.cos(a), 0), (0, 0, 1)))


def mead():
    """Vại gỗ đai đồng, rượu mật ong sủi bọt tràn miệng."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.080), (0.085, 0.077), (0.170, 0.071), (0.171, 0.060)), A, 10)
    lathe(m, ((0.160, 0.058), (0.180, 0.067), (0.202, 0.040), (0.208, 0.002)), C_, 8)
    m.shell(tube([(0.064, 0, 0.142), (0.112, 0, 0.140), (0.130, 0, 0.090), (0.108, 0, 0.042), (0.068, 0, 0.038)], [(0.012, 0.010)] * 5, 4, ref=(0, 1, 0)), B, "food")
    m.shell(tube([(0.0, 0.066, 0.186), (0.004, 0.080, 0.168), (0.002, 0.082, 0.130)], [0.016, 0.012, 0.007], 4, ref=(1, 0, 0)), C_, "food", cap1=True)

    def staves(u, v, w, h):
        c, k, r, met = planks(u, v, w, h, 31, 10, (0.40, 0.265, 0.155))
        hoop = (np.abs(v - 0.20) < 0.060) | (np.abs(v - 0.82) < 0.060)
        g = T.fbm_tile(w, h, 7, 7, 3, 33)
        return np.where(hoop[..., None], tone((0.60, 0.43, 0.21), 0.6 + 0.6 * g), c), k + hoop * 2, np.where(hoop, 0.38, r), hoop * 0.75
    foam = flat((0.93, 0.86, 0.68), 35, 0.7, 0.78, 0.34, 9)
    return export("food_mead", m, quads(staves, lambda u, v, w, h: planks(u, v, w, h, 37, 1, (0.33, 0.215, 0.13)), foam, foam))


def mushroom():
    """Cụm nấm rừng thiêng: mũ nâu đỏ, đốm phát sáng xanh nhạt hợp màu rune."""
    S.reset()
    m = Mesh()
    for x, y, h, r, lean, n in ((0, 0, 0.150, 0.092, 0.02, 8), (0.085, 0.045, 0.092, 0.060, 0.03, 6), (-0.070, 0.055, 0.070, 0.048, -0.03, 5)):
        top = np.array((x + lean, y, h))
        m.shell(tube([(x, y, 0), top], [r * 0.34, r * 0.22], 5, ref=(0, 1, 0)), B, "food")
        lathe(m, ((-0.10 * r, r * 0.25), (-0.22 * r, r * 0.97), (0.10 * r, r), (0.52 * r, r * 0.66), (0.80 * r, 0.002)), A, n, tuple(top))

    def cap(u, v, w, h):
        g = T.fbm_tile(w, h, 7, 7, 4, 41)
        c = T.ramp(g, [(0.2, (0.225, 0.080, 0.060)), (0.8, (0.52, 0.215, 0.120))])
        gills = v < 0.30
        c = np.where(gills[..., None], tone((0.70, 0.62, 0.48), 0.55 + 0.5 * (np.abs(((u * 24) % 1) - 0.5) * 2)), c)
        row = np.floor((v - 0.36) * 7)
        du = ((u * 6 + row * 0.5 + 0.21 * np.sin(row * 3)) % 1) - 0.5
        spot = (np.hypot(du * 1.1, ((v - 0.36) * 7) % 1 - 0.5) < 0.24) & (v > 0.40)
        c = np.where(spot[..., None], np.array((0.66, 0.93, 0.86)), c)
        return c, g + spot * 1.5, np.where(spot, 0.4, 0.55), np.zeros((h, w)), spot[..., None] * np.array((0.20, 0.72, 0.60))
    stem = flat((0.78, 0.71, 0.57), 43, 0.8)
    return export("food_mushroom", m, quads(cap, stem, cap, stem), emission_strength=1.2)

def paint_cell(m, first, rect):
    """Gán cả các mặt vừa thêm vào một ô atlas (0..1 theo ô)."""
    for k in range(first, len(m.faces)):
        m.uvs[k] = [(rect[0] + .04, rect[1] + .04), (rect[2] - .04, rect[1] + .04), (rect[2] - .04, rect[3] - .04), (rect[0] + .04, rect[3] - .04)]


def berries():
    """Bát gỗ đầy quả việt quất tím than, lá xanh lót miệng."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.048), (0.010, 0.052), (0.030, 0.096), (0.062, 0.106), (0.058, 0.092)), A, 7)
    disc(m, 0.050, 0.084, A, 7, dome=-0.012)
    for x, y, a, rect in ((0.078, 0.052, 42, B), (-0.070, 0.065, -55, D), (0.015, -0.082, 100, B)):
        start = len(m.faces)
        m.box((x, y, 0.066), (0.046, 0.105, 0.006), "food", euler_z(a), 0.3)
        paint_cell(m, start, rect)
    pts = ((0, 0, 0.066), (0.040, 0.018, 0.064), (-0.038, 0.026, 0.064), (0.022, -0.038, 0.065),
           (-0.032, -0.036, 0.064), (0.004, 0.040, 0.080))
    for i, at in enumerate(pts):
        lathe(m, ((0, 0.018), (0.012, 0.024), (0.030, 0.002)), C_ if i % 2 else D, 4, at)

    def leaf(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 3, 45)
        c = T.ramp(g, [(0.2, (0.10, 0.24, 0.07)), (0.8, (0.34, 0.54, 0.17))])
        vein = np.abs(u - 0.5 + 0.10 * np.sin(v * 9)) < 0.035
        return tone(c, 1 - 0.35 * vein), g, np.where(vein, 0.50, 0.38), np.zeros((h, w))

    def berry(u, v, w, h):
        g = T.fbm_tile(w, h, 5, 5, 3, 47)
        c = T.ramp(g, [(0.2, (0.085, 0.030, 0.185)), (0.8, (0.31, 0.115, 0.46))])
        hl = np.exp(-(((u - 0.34) / 0.13) ** 2 + ((v - 0.66) / 0.16) ** 2))
        return c + hl[..., None] * (0.28, 0.30, 0.34), g, np.full((h, w), 0.28), np.zeros((h, w))
    return export("food_berries", m, quads(lambda u, v, w, h: planks(u, v, w, h, 49, 2, (0.36, 0.245, 0.14)), leaf, berry, berry))


def grilled_meat():
    """Miếng thịt nướng trên ván gỗ, vết khía cháy đậm, lá thơm bên cạnh."""
    S.reset()
    m = Mesh()
    start = len(m.faces)
    m.box((0, 0, 0.014), (0.35, 0.23, 0.022), "food", np.eye(3), 0.4)
    paint_cell(m, start, A)
    lathe(m, ((0.026, 0.022), (0.027, 0.078), (0.038, 0.100), (0.052, 0.090), (0.058, 0.032), (0.060, 0.002)), B, 9, sq=0.66)
    for x, a in ((-0.055, 14), (0.0, 14), (0.055, 14)):
        start = len(m.faces)
        m.box((x, 0, 0.052), (0.013, 0.145, 0.007), "food", euler_z(a), 0.3)
        paint_cell(m, start, D)
    for x, y, a in ((0.145, 0.075, 28), (0.150, 0.030, -22)):
        start = len(m.faces)
        m.box((x, y, 0.032), (0.032, 0.075, 0.006), "food", euler_z(a), 0.3)
        paint_cell(m, start, C_)

    def roast(u, v, w, h):
        g, b = T.fbm_tile(w, h, 6, 6, 4, 51), T.fbm_tile(w, h, 4, 4, 4, 53)
        c = T.ramp(g, [(0.2, (0.155, 0.068, 0.038)), (0.55, (0.43, 0.185, 0.080)), (0.85, (0.66, 0.365, 0.175))])
        sear = np.abs(((v * 5 + u * 0.4) % 1) - 0.5) < 0.08
        return tone(T.mix(c, (0.62, 0.43, 0.28), T.step(0.64, 0.78, b) * 0.55), 1 - 0.5 * sear), g, np.where(sear, 0.32, 0.55), np.zeros((h, w))

    def char(u, v, w, h):
        g = T.fbm_tile(w, h, 7, 7, 4, 55)
        return T.ramp(g, [(0.2, (0.045, 0.030, 0.022)), (0.8, (0.21, 0.105, 0.055))]), g, np.full((h, w), 0.42), np.zeros((h, w))
    return export("food_grilled_meat", m, quads(lambda u, v, w, h: planks(u, v, w, h, 57, 2, (0.38, 0.255, 0.145)), roast, leaf_flat(), char))


def leaf_flat():
    def fn(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 3, 59)
        return T.ramp(g, [(0.2, (0.11, 0.25, 0.07)), (0.8, (0.32, 0.50, 0.16))]), g, np.full((h, w), 0.4), np.zeros((h, w))
    return fn


def grilled_fish():
    """Cá suối nướng nguyên con trên xiên gỗ, vảy xém cạnh."""
    S.reset()
    m = Mesh()
    path = [(-0.17, 0.005, 0.060), (-0.115, 0.0, 0.072), (-0.03, 0.0, 0.084), (0.06, 0.0, 0.084), (0.13, 0.0, 0.070), (0.17, 0.0, 0.062)]
    m.shell(tube(path, [(0.010, 0.006), (0.030, 0.026), (0.048, 0.040), (0.040, 0.032), (0.022, 0.016), (0.008, 0.006)], 7, ref=(0, 0, 1)), A, "food", cap0=True, cap1=True)
    start = len(m.faces)
    m.box((0.196, 0.0, 0.076), (0.055, 0.004, 0.062), "food", euler_z(0), 0.3)
    paint_cell(m, start, B)
    start = len(m.faces)
    m.box((0.0, 0.0, 0.121), (0.075, 0.004, 0.030), "food", euler_z(0), 0.3)
    paint_cell(m, start, B)
    m.shell(tube([(-0.245, 0.012, 0.058), (0.250, 0.012, 0.058)], [0.006, 0.006], 5, ref=(0, 1, 0)), C_, "food", cap0=True, cap1=True)

    def skin(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 8, 4, 61)
        c = T.ramp(g, [(0.2, (0.20, 0.19, 0.135)), (0.55, (0.50, 0.42, 0.26)), (0.85, (0.70, 0.64, 0.45))])
        scales = np.sin(u * math.pi * 26) * np.sin(v * math.pi * 18) > 0.45
        bars = np.abs(((u * 0.5 + v) * 6) % 1 - 0.5) < 0.08
        c = T.mix(c, (0.13, 0.085, 0.055), bars * 0.78)
        return tone(c, 1 - 0.16 * scales), g + bars, np.where(bars, 0.5, 0.34), np.zeros((h, w))
    return export("food_grilled_fish", m, quads(skin, flat((0.42, 0.29, 0.15), 63, 0.45), lambda u, v, w, h: planks(u, v, w, h, 65, 2, (0.38, 0.26, 0.15)), skin))


def hunter_stew():
    """Nồi gang đầy stew thịt khói, củ và hành, hai quai bên."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.082), (0.016, 0.090), (0.040, 0.130), (0.105, 0.150), (0.120, 0.142), (0.134, 0.156), (0.127, 0.136)), A, 8)
    disc(m, 0.112, 0.140, C_, 8, dome=0.002)
    for x in (-0.166, 0.166):
        start = len(m.faces)
        m.box((x, 0, 0.100), (0.046, 0.118, 0.022), "food", np.eye(3), 0.4)
        paint_cell(m, start, A)
    rng = np.random.default_rng(7)
    for i in range(5):
        a = i * 1.25
        p = (math.cos(a) * 0.062, math.sin(a) * 0.062, 0.118)
        start = len(m.faces)
        m.box(p, (0.046, 0.035, 0.028), "food", euler_z(rng.uniform(0, 90)), 0.3)
        paint_cell(m, start, B if i % 3 else D)

    def iron(u, v, w, h):
        g = T.fbm_tile(w, h, 7, 7, 4, 67)
        c = T.ramp(g, [(0.2, (0.050, 0.052, 0.058)), (0.8, (0.165, 0.155, 0.145))])
        return c, g, np.full((h, w), 0.48), np.full((h, w), 0.35)

    def stew(u, v, w, h):
        g = T.fbm_tile(w, h, 7, 7, 4, 69)
        c = T.ramp(g, [(0.2, (0.20, 0.095, 0.040)), (0.8, (0.50, 0.285, 0.120))])
        herb = T.fbm_tile(w, h, 14, 14, 2, 71) > 0.74
        return np.where(herb[..., None], np.array((0.17, 0.29, 0.10)), c), g, np.full((h, w), 0.32), np.zeros((h, w))

    def meat(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 4, 73)
        return T.ramp(g, [(0.2, (0.155, 0.070, 0.042)), (0.8, (0.46, 0.225, 0.115))]), g, np.full((h, w), 0.52), np.zeros((h, w))

    def veg(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 3, 75)
        c = T.ramp(g, [(0.2, (0.62, 0.27, 0.06)), (0.8, (0.86, 0.50, 0.14))])
        return np.where((v > 0.62)[..., None], np.array((0.30, 0.42, 0.14)), c), g, np.full((h, w), 0.40), np.zeros((h, w))
    return export("food_hunter_stew", m, quads(iron, meat, stew, veg))


def berry_pie():
    """Bánh việt quất tròn: vỏ vàng giòn, mạng bột chéo, mứt tím sẫm."""
    S.reset()
    m = Mesh()
    lathe(m, ((0, 0.075), (0.012, 0.100), (0.030, 0.120), (0.052, 0.128), (0.062, 0.120), (0.058, 0.108)), A, 12)
    disc(m, 0.046, 0.112, C_, 12, dome=0.008)
    for i in range(4):
        start = len(m.faces)
        m.box((0, 0, 0.058), (0.226, 0.019, 0.010), "food", euler_z(i * 45), 0.3)
        paint_cell(m, start, B)

    def crust(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 4, 77)
        c = T.ramp(g, [(0.2, (0.47, 0.27, 0.10)), (0.6, (0.76, 0.50, 0.20)), (0.9, (0.90, 0.70, 0.36))])
        crimp = np.abs(((u * 14) % 1) - 0.5) < 0.10
        return tone(c, 1 - 0.28 * crimp * (v > 0.72)), g, np.full((h, w), 0.58), np.zeros((h, w))

    def lattice(u, v, w, h):
        g = T.fbm_tile(w, h, 6, 6, 4, 79)
        c = T.ramp(g, [(0.2, (0.62, 0.39, 0.16)), (0.8, (0.92, 0.73, 0.40))])
        flour = T.fbm_tile(w, h, 12, 12, 2, 81) > 0.78
        return np.where(flour[..., None], np.array((0.93, 0.88, 0.76)), c), g, np.full((h, w), 0.55), np.zeros((h, w))

    def filling(u, v, w, h):
        g = T.fbm_tile(w, h, 8, 8, 4, 83)
        c = T.ramp(g, [(0.2, (0.13, 0.025, 0.14)), (0.7, (0.40, 0.085, 0.33)), (0.92, (0.62, 0.19, 0.44))])
        berry = T.fbm_tile(w, h, 16, 16, 2, 85) > 0.68
        return np.where(berry[..., None], np.array((0.21, 0.06, 0.32)), c), g, np.full((h, w), 0.24), np.zeros((h, w))
    return export("food_berry_pie", m, quads(crust, lattice, filling, filling))

def potion(name, profile, base, seed):
    """Lọ thuỷ tinh có nút bần và nhãn giấy, màu nước theo loại."""
    S.reset()
    m = Mesh()
    lathe(m, profile, A, 8)
    top_z, top_r = profile[-1]
    lathe(m, ((top_z, top_r * 0.72), (top_z + 0.020, top_r * 0.82), (top_z + 0.042, top_r * 0.58)), B, 6)
    mid = profile[len(profile) // 2]
    start = len(m.faces)
    m.box((0, mid[1] + 0.004, mid[0]), (0.060, 0.012, 0.046), "food", np.eye(3), 0.3)
    paint_cell(m, start, C_)

    def body(u, v, w, h):
        g = T.fbm_tile(w, h, 5, 8, 3, seed)
        c = T.ramp(g, [(0.2, tuple(x * 0.42 for x in base)), (0.7, tuple(base)), (0.94, tuple(min(1.0, x * 1.28 + 0.08) for x in base))])
        hl = np.exp(-(((u - 0.30) / 0.11) ** 2 + ((v - 0.64) / 0.26) ** 2))
        c = np.clip(c + hl[..., None] * np.array((0.32, 0.32, 0.32)), 0.0, 1.0)
        return c, g, np.full((h, w), 0.16), np.zeros((h, w)), c * 0.32 * (0.6 + 0.4 * g[..., None])
    return export(name, m, quads(body, flat((0.50, 0.37, 0.21), seed + 2, 0.8), flat((0.86, 0.80, 0.64), seed + 4, 0.7), body), emission_strength=1.1)


def healing_potion():
    """Bình cầu đỏ nâu: máu troll pha mật, sáng rực trong veo."""
    return potion("food_healing_potion", ((0, 0.040), (0.014, 0.064), (0.070, 0.090), (0.108, 0.074), (0.128, 0.030), (0.160, 0.026), (0.166, 0.032)), (0.86, 0.15, 0.20), 91)


def frost_potion():
    """Lọ cao màu hổ phách: rượu ấm máu, giữ cái rét ngoài da."""
    return potion("food_frost_potion", ((0, 0.044), (0.012, 0.054), (0.130, 0.052), (0.150, 0.030), (0.172, 0.026), (0.178, 0.031)), (0.95, 0.50, 0.16), 93)


def night_potion():
    """Bình bầu tím lam: thuốc mắt cú, ánh sao lẫn trong cặn."""
    return potion("food_night_potion", ((0, 0.052), (0.014, 0.080), (0.082, 0.098), (0.116, 0.076), (0.136, 0.030), (0.160, 0.026), (0.166, 0.032)), (0.42, 0.44, 0.92), 95)


def antidote():
    """Lọ nhỏ màu lá độc: lấy độc trị độc, pha chút mật."""
    return potion("food_antidote", ((0, 0.030), (0.018, 0.060), (0.098, 0.076), (0.124, 0.034), (0.148, 0.026), (0.154, 0.031)), (0.42, 0.82, 0.24), 97)


BUILD = {"food_meat": meat, "food_honey": honey, "food_soup": soup, "food_mead": mead, "food_mushroom": mushroom,
         "food_berries": berries, "food_grilled_meat": grilled_meat, "food_grilled_fish": grilled_fish, "food_hunter_stew": hunter_stew, "food_berry_pie": berry_pie,
         "food_healing_potion": healing_potion, "food_frost_potion": frost_potion, "food_night_potion": night_potion, "food_antidote": antidote}
