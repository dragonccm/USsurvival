"""Hrímnir, Kẻ Gác Mùa Đông: Jötunn băng giá. Dựng theo vóc người (cao 1,84) rồi Godot phóng SCALE lần lúc nhập,
nhờ vậy dùng chung khớp, IK và dáng đi với các nhân vật khác."""
import math
import numpy as np
import lib_anim as A
import lib_scene as S
import lib_tex as T
import jotunn_anim
import jotunn_paint as P
from jotunn_paint import ARM, BONE, FEET, FUR, HAIR, HAND, HEAD, ICE, LEG, PELT, STRAP, TORSO
from lib_human import Human, blend, skirt, spine_w
from lib_mesh import Mesh, ring, tube
from lib_rig import Rig

SCALE = 2.55
BODY = Human(shoulder=(0.330, -0.030, 1.420), upper=(0.205, -0.015, -0.265), lower=(0.160, 0.055, -0.265),
             hip=(0.165, 0, 0.945), knee=(0.190, 0.018, 0.515), ankle=(0.205, -0.018, 0.098), hand=1.85)
HW, CH = {"head": 1.0}, {"chest": 1.0}
HS = 1.32       # đầu to hơn người một chút, vai rộng gấp rưỡi: ra dáng khổng lồ chứ không phải người phóng to
rng = np.random.default_rng(17)
TEAR = rng.uniform(-0.09, 0.07, 96)


def up(p):
    """Đầu phóng quanh gốc cổ, hơi đưa ra trước cho dáng gù."""
    return (p[0] * HS, p[1] * HS + 0.030, 1.560 + (p[2] - 1.560) * HS)


def crystal(m, base, tip, r, weight, sides=5, mat="ice", turn=0.0, squash=1.0, waist=0.62):
    """Tinh thể băng: mỗi mặt có đỉnh riêng để cạnh sắc."""
    a, b = np.array(base, float), np.array(tip, float)
    d = b - a
    d /= np.linalg.norm(d)
    x = np.cross(d, (0, 1.0, 0) if abs(d[1]) < 0.9 else (1.0, 0, 0))
    x /= np.linalg.norm(x)
    y = np.cross(d, x)
    mid = a + (b - a) * waist
    at = lambda k, c, q: c + (x * math.cos(turn + k * 2 * math.pi / sides) + y * math.sin(turn + k * 2 * math.pi / sides) * squash) * r * q
    u0, v0, u1, v1 = ICE
    off = rng.uniform(0, 0.75)
    for k in range(sides):
        lo, hi = u0 + (u1 - u0) * (off + 0.0), u0 + (u1 - u0) * (off + 0.24)
        q = [m.vert(p, weight) for p in (at(k, a, 0.86), at(k + 1, a, 0.86), at(k + 1, mid, 1.0), at(k, mid, 1.0))]
        vm = v0 + (v1 - v0) * waist
        m.face(q, [(lo, v0 + 0.004), (hi, v0 + 0.004), (hi, vm), (lo, vm)], mat)
        t = [m.vert(p, weight) for p in (at(k, mid, 1.0), at(k + 1, mid, 1.0), b)]
        m.face(t, [(lo, vm), (hi, vm), ((lo + hi) / 2, v1 - 0.004)], mat)


def torso(m):
    spec = ((0.96, 0.232, 0.184, 0.000), (1.04, 0.256, 0.214, 0.022), (1.13, 0.268, 0.226, 0.030), (1.23, 0.292, 0.224, 0.020),
            (1.33, 0.335, 0.216, 0.008), (1.415, 0.345, 0.196, -0.014), (1.485, 0.275, 0.168, -0.026), (1.545, 0.160, 0.130, -0.016), (1.600, 0.108, 0.112, 0.012))
    rings = []
    for z, a, b, y in spec:
        r = [list(p) for p in ring((0, y, z), a, b, 18, 2.35)]
        if abs(z - 1.33) < 0.01:         # hõm ngực chứa trái tim
            r[9][1] -= 0.050
            r[8][1] -= 0.018
            r[10][1] -= 0.018
        rings.append(r)
    m.loft(rings, TORSO, "body", weights=[spine_w(z) for z, *_ in spec], v=[(z - 0.96) / 0.64 for z, *_ in spec])


def heart(m):
    """Trái tim sáng trong hõm ngực; các phiến băng (mat plate) che nó tới giai đoạn cuối."""
    c = np.array((0, 0.186, 1.325))
    for k in range(7):
        a = k * 2 * math.pi / 7 + 0.3
        tip = c + (math.cos(a) * 0.080, 0.034, math.sin(a) * 0.095)
        crystal(m, c + (0, -0.020, 0), tip, 0.034, CH, 4, "heart", a)
    crystal(m, c + (0, 0.0, -0.06), c + (0, 0.058, 0.055), 0.062, CH, 6, "heart")
    for k, (x, z, dx, dz, l, r) in enumerate(((-0.085, 1.42, 0.10, -0.16, 1, 0.050), (0.090, 1.43, -0.10, -0.15, 1, 0.050), (-0.095, 1.23, 0.08, 0.15, 1, 0.046), (0.095, 1.24, -0.07, 0.15, 1, 0.046),
                                              (0.0, 1.46, 0.01, -0.20, 1, 0.056), (0.0, 1.18, 0.0, 0.17, 1, 0.050))):
        crystal(m, (x, 0.215, z), (x + dx, 0.262, z + dz), r, CH, 5, "plate", k, 0.6)


def limbs(m, s):
    BODY.leg(m, s, ((0.95, 0.128, 0.140, 0), (0.80, 0.118, 0.130, 0.004), (0.64, 0.096, 0.104, 0.006), (0.515, 0.092, 0.102, 0.012), (0.42, 0.090, 0.098, -0.008),
                    (0.32, 0.092, 0.102, -0.022), (0.20, 0.070, 0.078, -0.012), (0.095, 0.066, 0.078, -0.008)), LEG, sides=10)
    BODY.boot(m, s, FEET, (), ((-0.115, 0.046, 0.090, 0.004), (-0.075, 0.072, 0.150, 0.0), (0.030, 0.082, 0.138, 0.0), (0.130, 0.098, 0.082, 0.0), (0.225, 0.074, 0.046, 0.004)))
    BODY.arm(m, s, [(0.100, 0.112), (0.122, 0.130), (0.108, 0.116), (0.084, 0.092), (0.076, 0.084), (0.084, 0.090), (0.092, 0.098), (0.090, 0.098), (0.068, 0.078), (0.060, 0.070)], ARM, sides=10)
    BODY.hand(m, s, HAND, thin=0.92)
    x = 1 if s == "r" else -1
    # Băng mọc từ vai: gai dài ở ngoài, ngắn dần vào cổ; tay trái không cầm chuỳ nên vai trái um tùm hơn.
    shoulder = blend((f"shoulder_{s}", 0.75), ("chest", 0.25))
    spikes = ((0.30, 0.02, 1.47, 0.42, 0.02, 1.86, 0.052), (0.36, -0.06, 1.46, 0.56, -0.10, 1.76, 0.048), (0.36, 0.07, 1.45, 0.55, 0.12, 1.66, 0.042), (0.24, -0.09, 1.50, 0.30, -0.20, 1.80, 0.046),
              (0.40, 0.0, 1.42, 0.62, 0.02, 1.54, 0.038), (0.24, 0.08, 1.49, 0.29, 0.17, 1.65, 0.034), (0.18, -0.04, 1.54, 0.21, -0.09, 1.74, 0.032), (0.33, -0.12, 1.42, 0.45, -0.28, 1.56, 0.036))
    grow = 0.86 if s == "r" else 1.10
    for i, (a, b, c, d, e, f, r) in enumerate(spikes):
        base, tip = np.array((a, b, c)), np.array((d, e, f))
        tip = base + (tip - base) * grow
        crystal(m, base * (x, 1, 1), tip * (x, 1, 1), r * grow, shoulder, 5, "ice", i * 0.7)
    # Gai cẳng tay và ống chân.
    el, wr = BODY.elbow, BODY.wrist
    for k, (t, l, r) in enumerate(((0.12, 0.20, 0.030), (0.38, 0.16, 0.026), (0.62, 0.11, 0.020))):
        o = el + (wr - el) * t + (0.062, -0.050, 0.0)
        crystal(m, o * (x, 1, 1), (o + np.array((0.55, -0.62, 0.42)) * l) * (x, 1, 1), r, {f"forearm_{s}": 1.0}, 4, "ice", k)
    k = BODY.knee
    for i, (dx, dz, l) in enumerate(((0.0, 0.03, 0.13), (0.045, -0.04, 0.10), (-0.040, -0.05, 0.09))):
        crystal(m, ((k[0] + dx) * x, k[1] + 0.082, k[2] + dz), ((k[0] + dx * 1.8) * x, k[1] + 0.082 + l * 0.7, k[2] + dz + l), 0.030, blend((f"thigh_{s}", 0.4), (f"shin_{s}", 0.6)), 4, "ice", i)
    # Lông quấn ống chân: vành xoè xuống mu bàn chân.
    a = BODY.ankle
    rows = ((0.34, 0.104, 0.114), (0.26, 0.120, 0.132), (0.105, 0.118, 0.132))
    rings = [[(x * (a[0] + p[0]), p[1] - 0.010, p[2] + (TEAR[j] * 0.5 if i == 2 else 0)) for j, p in enumerate(ring((0, 0, z), p1, p2, 9, 2.1))] for i, (z, p1, p2) in enumerate(rows)]
    m.loft(rings, (PELT[0], PELT[1] + 0.12, PELT[2], PELT[3]), "gear", weights=[{f"shin_{s}": 1.0}] * 2 + [blend((f"shin_{s}", 0.7), (f"foot_{s}", 0.3))], v=[1, 0.6, 0], flip=x > 0)


def mantle(m):
    """Áo choàng lông gấu trắng phủ vai và lưng, gấu tua tủa."""
    n = 20
    layer = ((1.600, 0.120, 0.128, 0.0), (1.590, 0.235, 0.190, 0.006), (1.520, 0.395, 0.250, 0.030), (1.36, 0.440, 0.285, 0.055))
    rings, w = [], []
    for i, (z, a, b, sag) in enumerate(layer):
        out = []
        for j, p in enumerate(ring((0, -0.034, z), a, b, n, 2.15)):
            back = T.step(0.10, -0.20, p[1])
            drop = (-0.30 * back - abs(TEAR[j]) * 0.9 + 0.16 * T.step(0.16, 0.0, abs(p[0])) * (p[1] > 0)) if i == 3 else 0.012 * (-1) ** (i + j)
            out.append((p[0], p[1] - 0.05 * back * (i == 3), p[2] + drop - sag * (abs(p[0]) / a) ** 2))
        rings.append(out)
        t = [T.step(0.18, 0.40, abs(p[0])) for p in out]
        w.append([blend(("chest", 1 - 0.75 * q), (f"shoulder_{'r' if p[0] > 0 else 'l'}", 0.40 * q), (f"upper_arm_{'r' if p[0] > 0 else 'l'}", 0.35 * q)) for p, q in zip(out, t)])
    m.loft(rings, FUR, "gear", weights=w, v=[1, 0.74, 0.40, 0.0], flip=True)


def head(m):
    n = 12
    spec = ((1.535, 0.074, 0.078, -0.002), (1.588, 0.074, 0.088, 0.018), (1.622, 0.078, 0.098, 0.022), (1.655, 0.084, 0.098, 0.016),
            (1.690, 0.084, 0.096, 0.010), (1.722, 0.088, 0.110, 0.014), (1.775, 0.080, 0.100, 0.004), (1.815, 0.050, 0.066, -0.004))
    push = {(3, 6): 0.026, (4, 6): 0.012, (2, 6): 0.014, (4, 5): -0.024, (4, 7): -0.024, (5, 5): 0.012, (5, 6): 0.008, (5, 7): 0.012, (3, 5): 0.006, (3, 7): 0.006, (1, 6): 0.012}
    rings = []
    for i, (z, a, b, y) in enumerate(spec):
        r = [list(p) for p in ring((0, y, z), a, b, n, 2.2)]
        for j in range(n):
            r[j][1] += push.get((i, j), 0.0)
        rings.append([up(p) for p in r])
    m.loft(rings, HEAD, "body", weights=[blend(("neck", 0.7), ("head", 0.3))] + [HW] * 7, v=[(z - 1.535) / 0.28 for z, *_ in spec], cap1=True)
    for x in (-1, 1):
        c = np.array((x * 0.036, 0.101, 1.690))
        rim = [m.vert(up(c + (0.017 * math.cos(a), -abs(math.cos(a)) * 0.004, 0.0095 * math.sin(a) + x * 0.004 * math.cos(a))), HW) for a in np.arange(6) * math.pi / 3]
        m.fan(rim, (0, 0, 1, 1), 0.5, "eyes", rev=True)
        m.verts[-1] = up(c + (0, 0.007, 0))
    # Tóc dài phủ lưng.
    cols, rows = 11, ((1.785, 0.088, 0.106, 0.002), (1.66, 0.100, 0.112, -0.006), (1.55, 0.122, 0.112, -0.036), (1.42, 0.140, 0.100, -0.100), (1.30, 0.120, 0.080, -0.150))
    rings, w = [], []
    for i, (z, a, b, y) in enumerate(rows):
        r = []
        for j in range(cols):
            t = math.radians(-90 + (j / (cols - 1) - 0.5) * 200)
            r.append(up((a * math.cos(t), y + b * math.sin(t), z + (TEAR[j + 40] * 0.8 if i == 4 else 0))))
        rings.append(r)
        k = T.step(1.62, 1.42, z) * 0.85
        w.append(blend(("head", 1 - k), ("chest", k)))
    m.loft(rings, HAIR, "body", weights=w, close=False, v=[1, 0.75, 0.5, 0.25, 0], flip=True)
    beard(m), crown(m)


def beard(m):
    """Râu băng chẻ đôi như thạch nhũ: hai bên dài, giữa ngắn để lộ trái tim trong ngực."""
    for x, l, r in ((0.0, 0.15, 0.036), (0.046, 0.25, 0.032), (-0.046, 0.27, 0.032), (0.078, 0.17, 0.024), (-0.078, 0.18, 0.024)):
        y = 0.108 - abs(x) * 0.42
        m.loft(tube([up((x, y, 1.618)), up((x * 1.2, y + 0.030, 1.618 - l * 0.45)), up((x * 1.1, y + 0.020, 1.618 - l))], [r * HS, r * HS * 0.8, 0.004], 5, ref=(0, 1, 0)), HAIR, "body",
               weights=[HW, blend(("head", 0.85), ("chest", 0.15)), blend(("head", 0.65), ("chest", 0.35))], v=[1, .5, 0], flip=True)
    for i, (x, dy, l, r) in enumerate(((0.0, 0.034, 0.17, 0.026), (0.034, 0.036, 0.29, 0.026), (-0.036, 0.036, 0.31, 0.026), (0.060, 0.026, 0.34, 0.025), (-0.062, 0.026, 0.33, 0.025),
                                       (0.086, 0.006, 0.23, 0.020), (-0.086, 0.006, 0.24, 0.020), (0.018, 0.050, 0.19, 0.019), (-0.018, 0.050, 0.18, 0.019))):
        y = 0.106 - abs(x) * 0.42 + dy
        crystal(m, up((x, y, 1.614)), up((x * 1.55, y + 0.035, 1.614 - l)), r * HS, blend(("head", 0.8), ("chest", 0.2)), 4, "ice", i, waist=0.30)


def crown(m):
    """Sừng băng cong và vương miện gai: bóng dáng nhận ra từ xa."""
    for x in (-1, 1):
        path = [(0.070, 0.010, 1.765), (0.140, 0.012, 1.790), (0.208, 0.030, 1.850), (0.236, 0.050, 1.945), (0.214, 0.062, 2.050), (0.170, 0.060, 2.130)]
        rad = [0.036, 0.034, 0.030, 0.023, 0.014, 0.002]
        r = [[(x * p[0], p[1], p[2]) for p in q] for q in tube([up(p) for p in path], [k * HS for k in rad], 7, ref=(0, 1, 0))]
        m.shell(r, BONE, "gear", weights=[HW] * 6, v=[0, .2, .4, .6, .8, 1])
    for i in range(9):
        a = math.radians(90 + (i - 4) * 27)
        c, s = math.cos(a), math.sin(a)
        l = 0.21 - 0.028 * abs(i - 4) + 0.03 * (i % 2)
        base = np.array((0.080 * c, 0.100 * s + 0.006, 1.765))
        crystal(m, up(base), up(base + (0.34 * l * c, 0.30 * l * s, l)), 0.019 * HS, HW, 4, "ice", i)
    r0, r1 = (ring((0, 0.008, z), a, b, 12, 2.15) for z, a, b in ((1.748, 0.093, 0.117), (1.786, 0.091, 0.114)))
    m.loft([[up(p) for p in r0], [up(p) for p in r1]], STRAP, "gear", weights=[HW] * 2, v=[0, 1])


def mace(m):
    """Chuỳ: cán xương đùi thú khổng lồ, đầu là tảng băng gai có xương sườn ôm quanh."""
    W = {"hand_r": 1.0}
    at = lambda f, s, q=0.0: BODY.held(f, s, q)
    oval = lambda s, r, n=8, e=1.0: [at(r * math.cos(a), s, r * e * math.sin(a)) for a in np.arange(n) * 2 * math.pi / n]
    m.shell([oval(s, r) for s, r in ((-0.36, 0.018), (-0.33, 0.052), (-0.27, 0.050), (-0.22, 0.034), (0.10, 0.030), (0.45, 0.034), (0.70, 0.046), (0.80, 0.060))], BONE, "gear", weights=[W] * 8, cap0=True)
    m.shell([oval(s, 0.041) for s in (-0.11, 0.13)], STRAP, "gear", weights=[W] * 2)
    r = np.random.default_rng(5)
    prof = ((0.70, 0.075), (0.78, 0.150), (0.90, 0.186), (1.04, 0.178), (1.14, 0.120), (1.19, 0.040))
    rings = [[at(q * math.cos(a), s + dz, q * math.sin(a)) for a, q, dz in ((k * 2 * math.pi / 8 + 0.1 * i, h * r.uniform(0.86, 1.12), r.uniform(-0.018, 0.018)) for k in range(8))] for i, (s, h) in enumerate(prof)]
    # Mỗi mặt đỉnh riêng cho băng vỡ góc cạnh.
    u0, v0, u1, v1 = ICE
    mid = np.array(at(0, 0.95))
    for i in range(5):
        for k in range(8):
            q = [np.array(p) for p in (rings[i][k], rings[i][(k + 1) % 8], rings[i + 1][(k + 1) % 8], rings[i + 1][k])]
            if np.cross(q[2] - q[0], q[3] - q[1]) @ (sum(q) / 4 - mid) < 0:
                q = q[::-1]
            uv = [(u0 + (u1 - u0) * (0.1 + 0.4 * (k % 2) + 0.4 * e), v0 + (v1 - v0) * (0.10 + 0.13 * i + 0.13 * f)) for e, f in ((0, 0), (1, 0), (1, 1), (0, 1))]
            m.face([m.vert(p, W) for p in q], uv, "ice")
    for k in range(11):
        a, s = k * 2.39996, 0.80 + 0.034 * k
        l = r.uniform(0.13, 0.20)
        crystal(m, at(0.13 * math.cos(a), s, 0.13 * math.sin(a)), at((0.15 + l) * math.cos(a), s + (s - 0.95) * 0.5, (0.15 + l) * math.sin(a)), r.uniform(0.034, 0.048), W, 5, "ice", a)
    crystal(m, at(0, 1.10), at(0, 1.40), 0.055, W, 6)
    for k in range(4):
        a = k * math.pi / 2 + 0.5
        path = [at(q * math.cos(a), s, q * math.sin(a)) for s, q in ((0.68, 0.050), (0.76, 0.170), (0.90, 0.218), (1.05, 0.200), (1.15, 0.120))]
        m.shell(tube(path, [0.022, 0.024, 0.021, 0.017, 0.004], 5, ref=(0.3, 0.2, 0.9)), BONE, "gear", weights=[W] * 5)


def belt(m):
    r0 = [ring((0, 0.004, z), a, b, 16, 2.3) for z, a, b in ((0.985, 0.262, 0.216), (1.060, 0.276, 0.236))]
    m.loft(r0, STRAP, "gear", weights=[{"hips": 1.0}, blend(("hips", 0.8), ("spine", 0.2))], v=[0, 1])
    # Sọ thú treo thắt lưng.
    for x, z, k in ((0.0, 0.965, 1.25), (0.155, 0.945, 0.85), (-0.155, 0.945, 0.85)):
        y = 0.236 - abs(x) * 0.38
        path = [(x, y - 0.03, z + 0.075 * k), (x, y + 0.03, z + 0.045 * k), (x * 1.02, y + 0.040, z - 0.02 * k), (x * 1.04, y + 0.030, z - 0.085 * k)]
        w = blend(("hips", 0.6), (f"skirt_f_{'r' if x >= 0 else 'l'}", 0.4)) if x else blend(("hips", 0.6), ("skirt_f_r", 0.2), ("skirt_f_l", 0.2))
        m.shell(tube(path, [(0.030 * k, 0.026 * k), (0.052 * k, 0.040 * k), (0.036 * k, 0.030 * k), (0.018 * k, 0.014 * k)], 6, ref=(0, 1, 0)), BONE, "gear", weights=[w] * 4, cap0=True, cap1=True)


def build():
    m = Mesh()
    torso(m), heart(m)
    skirt(m, ((1.045, 0.262, 0.220, 0.0), (0.96, 0.270, 0.226, 0.12), (0.82, 0.310, 0.262, 0.65), (0.61, 0.345, 0.296, 1.0), (0.90, 0.262, 0.214, 0.35)), PELT, sides=20, folds=6, fold=0.05,
          ragged=lambda j: TEAR[j + 60], v=[1, 0.80, 0.45, 0.0, 0.2], mat="gear")
    m.loft([ring((0, 0, z), a, b, 10, 2.2) for z, a, b in ((0.83, 0.050, 0.080), (0.870, 0.170, 0.140), (0.985, 0.240, 0.190))], (TORSO[0], TORSO[1], TORSO[2], TORSO[1] + 0.08), "body", weights=[{"hips": 1.0}] * 3, cap0=True)
    for s in "rl":
        limbs(m, s)
    mantle(m), head(m), belt(m), mace(m)
    return m


def jotunn():
    S.reset()
    mats = P.materials()
    rig = Rig(BODY.bones(skirt=True))
    rig.skin("jotunn", build(), mats, ao=(0.26, 0.40), loose=("hand_r",))
    A.make(A.Clip(rig, BODY, skirt=True), jotunn_anim.CLIPS)
    params = A.import_params(jotunn_anim.LOOPS)
    params.update({"nodes/root_scale": str(SCALE), "nodes/apply_root_scale": "true"})
    return S.export("jotunn", animated=True, tint=True, import_params=params)


BUILD = {"jotunn": jotunn}
