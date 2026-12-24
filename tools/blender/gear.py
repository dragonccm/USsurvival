"""Sáu bộ đồ mặc: mũ sắt, giáp sắt, áo da, áo choàng lông, bùa than hồng, bốt đầm lầy.
Mọi mảnh dựng ở toạ độ nghỉ của nhân vật; Wardrobe gắn cứng mảnh vào xương tương ứng."""
import math
import numpy as np
import lib_tex as T
import lib_scene as S
from lib_mesh import Mesh, ring, tube
from lib_paint import cloth, fur, leather, steel
from props import finish, sheet

FUR_STOPS = [(0.15, (0.13, 0.10, 0.075)), (0.55, (0.40, 0.35, 0.28)), (0.92, (0.74, 0.69, 0.60))]


def mats():
    bronze = lambda u, v, w, h: (T.ramp(T.fbm_tile(w, h, 7, 7, 3, 125), [(0.2, (0.33, 0.22, 0.08)), (0.8, (0.74, 0.55, 0.24))]),
                                 u * 0 + 0.5, np.full((h, w), 0.32), np.full((h, w), 0.80))
    ember = lambda u, v, w, h: (T.ramp(T.fbm_tile(w, h, 6, 6, 3, 133), [(0.2, (0.55, 0.10, 0.03)), (0.8, (1.0, 0.58, 0.16))]),
                                u * 0 + 0.5, np.full((h, w), 0.30), np.full((h, w), 0.10),
                                T.ramp(T.fbm_tile(w, h, 6, 6, 3, 133), [(0.2, (0.25, 0.04, 0.01)), (0.8, (1.0, 0.38, 0.08))]) * 0.8)
    return {
        "iron": sheet("gear_iron", lambda u, v, w, h: steel(w, h, 121), prefix="gear_iron"),
        "bronze": sheet("gear_bronze", bronze, prefix="gear_bronze"),
        "leather": sheet("gear_leather", lambda u, v, w, h: leather(u, v, w, h, 123, (0.27, 0.185, 0.12)), prefix="gear_leather"),
        "fur": sheet("gear_fur", lambda u, v, w, h: fur(u, v, w, h, 127, FUR_STOPS, 28, 7), prefix="gear_fur"),
        "cloth": sheet("gear_cloth", lambda u, v, w, h: (*cloth(w, h, (0.24, 0.27, 0.23), 129, 0.12), np.full((h, w), 0.92), np.zeros((h, w))), prefix="gear_cloth"),
        "ember": sheet("gear_ember", ember, prefix="gear_ember"),
    }


def band(m, spec, mat, n=16, cap1=False):
    """Ống tròn xoay quanh trục đứng: spec = (z, cx, cy, rx, ry)."""
    pts = [ring((cx, cy, z), rx, ry, n, 2.0) for z, cx, cy, rx, ry in spec]
    m.shell(pts, (0, 0, 1, 1), mat, cap1=cap1)


def arm_tube(m, side, start, end, radii, mat):
    x = 1.0 if side == "r" else -1.0
    a, b = np.asarray(start, float), np.asarray(end, float)
    pts = [(a + (b - a) * t) * (x, 1, 1) for t in (0.0, 0.3, 0.62, 0.88, 1.0)]
    m.shell(tube(pts, list(radii), 8, ref=(0, 1, 0)), (0, 0, 1, 1), mat, cap0=True)


def helm(m, M):
    band(m, [(1.775, 0, 0.022, 0.110, 0.124), (1.790, 0, 0.022, 0.112, 0.126), (1.815, 0, 0.022, 0.107, 0.121)], "bronze", 14)
    band(m, [(1.790, 0, 0.022, 0.106, 0.120), (1.830, 0, 0.022, 0.102, 0.116), (1.868, 0, 0.022, 0.084, 0.098),
             (1.896, 0, 0.022, 0.050, 0.062), (1.910, 0, 0.022, 0.014, 0.018)], "iron", 14, cap1=True)
    m.box((0, 0.138, 1.748), (0.024, 0.018, 0.095), "bronze", tile=0.5)
    for x in (-1, 1):
        m.box((x * 0.094, 0.070, 1.726), (0.022, 0.090, 0.105), "iron", tile=0.5)


def cuirass(m, M):
    band(m, [(1.10, 0, 0.004, 0.204, 0.158), (1.14, 0, 0.004, 0.208, 0.162)], "bronze", 18)
    band(m, [(1.13, 0, 0.004, 0.204, 0.158), (1.24, 0, 0.004, 0.226, 0.171), (1.36, 0, 0.002, 0.244, 0.180),
             (1.45, 0, 0.0, 0.238, 0.170), (1.505, 0, 0.0, 0.190, 0.142)], "iron", 18)
    for s in (-1, 1):
        m.box((s * 0.095, 0.168, 1.36), (0.035, 0.020, 0.30), "bronze", tile=0.4)
    m.box((0, 0.182, 1.34), (0.050, 0.022, 0.18), "iron", tile=0.4)


def pauldron(m, side, M):
    x = 1 if side == "r" else -1
    band(m, [(1.372, x * 0.268, -0.018, 0.078, 0.090), (1.392, x * 0.268, -0.018, 0.088, 0.102)], "bronze", 12)
    band(m, [(1.390, x * 0.266, -0.018, 0.085, 0.098), (1.440, x * 0.258, -0.018, 0.096, 0.110),
             (1.492, x * 0.238, -0.018, 0.078, 0.092), (1.528, x * 0.212, -0.018, 0.040, 0.052)], "iron", 12, cap1=True)


def jerkin(m, M):
    band(m, [(1.075, 0, 0.004, 0.196, 0.152), (1.16, 0, 0.004, 0.218, 0.166), (1.29, 0, 0.002, 0.236, 0.175),
             (1.41, 0, 0.0, 0.226, 0.164), (1.475, 0, 0.0, 0.180, 0.136)], "leather", 16)
    for i in range(4):
        m.box((0, 0.176 - 0.003 * i, 1.17 + i * 0.075), (0.036, 0.016, 0.024), "bronze", tile=0.4)


def guard(m, side, M):
    arm_tube(m, side, (0.268, -0.024, 1.424), (0.400, -0.042, 1.284), [0.072, 0.080, 0.083, 0.076, 0.068], "leather")
    arm_tube(m, side, (0.360, -0.032, 1.333), (0.390, -0.039, 1.301), [0.086, 0.089, 0.087, 0.079, 0.072], "bronze")


def pelt(m, rows, mat="fur"):
    for flip in (False, True):
        pts = []
        for z, y, hw in rows:
            pts.append([(x, y - 0.040 * (1.0 - (x / hw) ** 2), z) for x in np.linspace(-hw, hw, 9)])
        m.loft(pts, (0, 0, 1, 1), mat, close=False, flip=flip)


def cloak(m, M):
    band(m, [(1.36, 0, 0.0, 0.268, 0.192), (1.43, 0, 0.0, 0.300, 0.214), (1.50, 0, 0.0, 0.284, 0.202),
             (1.55, 0, 0.0, 0.190, 0.150)], "fur", 18)
    pelt(m, [(1.48, -0.172, 0.255), (1.34, -0.205, 0.272), (1.20, -0.226, 0.280), (1.06, -0.240, 0.272)], "fur")
    pelt(m, [(1.10, -0.246, 0.270), (0.98, -0.258, 0.278), (0.84, -0.272, 0.268), (0.70, -0.284, 0.236)], "fur")


def amulet(m, M):
    for s in (-1, 1):
        m.box((s * 0.085, 0.128, 1.455), (0.030, 0.016, 0.150), "bronze", np.eye(3), 0.4)
    m.box((0, 0.152, 1.345), (0.068, 0.016, 0.076), "bronze", np.eye(3), 0.4)
    m.box((0, 0.164, 1.345), (0.038, 0.012, 0.042), "ember", np.eye(3), 0.3)


def boot(m, side, M):
    x = 1.0 if side == "r" else -1.0
    knee = np.array((x * 0.131, 0.012, 0.553))
    ankle = np.array((x * 0.146, -0.036, 0.096))
    pts = [knee + (ankle - knee) * t for t in (0.06, 0.30, 0.58, 0.82, 0.98)]
    m.shell(tube(pts, [0.079, 0.074, 0.068, 0.072, 0.078], 9, ref=(0, 1, 0)), (0, 0, 1, 1), "leather", cap0=True)
    foot = [(x * 0.146, -0.045, 0.060), (x * 0.148, 0.030, 0.048), (x * 0.150, 0.105, 0.040), (x * 0.150, 0.160, 0.035)]
    m.shell(tube(foot, [0.070, 0.082, 0.070, 0.040], 8, ref=(0, 0, 1)), (0, 0, 1, 1), "leather", cap0=True, cap1=True)
    band(m, [(0.500, x * 0.134, 0.006, 0.083, 0.083), (0.525, x * 0.133, 0.007, 0.086, 0.086)], "bronze", 10)


def gear():
    S.reset()
    M = mats()
    for name, maker in (("helm", helm), ("cuirass", cuirass), ("jerkin", jerkin), ("mantle", cloak), ("amulet", amulet)):
        m = Mesh()
        maker(m, M)
        finish(name, m, M, ao=(0.22, 0.45), smooth=55, ground=None)
    for name, maker in (("pauldron_r", pauldron), ("pauldron_l", pauldron), ("guard_r", guard), ("guard_l", guard)):
        m = Mesh()
        maker(m, "r" if name.endswith("_r") else "l", M)
        finish(name, m, M, ao=(0.22, 0.45), smooth=55, ground=None)
    m = Mesh()
    pelt(m, [(1.48, -0.172, 0.255), (1.34, -0.205, 0.272), (1.20, -0.226, 0.280), (1.06, -0.240, 0.272)], "fur")
    finish("pelt_1", m, M, ao=(0.25, 0.45), smooth=55, ground=None)
    m = Mesh()
    pelt(m, [(1.10, -0.246, 0.270), (0.98, -0.258, 0.278), (0.84, -0.272, 0.268), (0.70, -0.284, 0.236)], "fur")
    finish("pelt_2", m, M, ao=(0.25, 0.45), smooth=55, ground=None)
    for name in ("boot_r", "boot_l"):
        m = Mesh()
        boot(m, "r" if name.endswith("_r") else "l", M)
        finish(name, m, M, ao=(0.22, 0.45), smooth=55, ground=None)
    return S.export("gear", tint=True)


BUILD = {"gear": gear}
