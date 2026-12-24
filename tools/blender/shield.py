"""Khiên tròn Viking: ván sơn xoắn ốc, núm sắt, vành da sống. Gốc ở thanh nắm, mặt khiên hướng +Y Blender (-Z Godot)."""
import math
import numpy as np
import lib_bake as B
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, tube
from lib_paint import Atlas, planks, steel, tone

R, HUB, FRONT = 0.42, 0.078, 0.062       # bán kính, lỗ giữa ván, khoảng cách từ nắm tay tới ván
FACE, BACK, IRON, RIM, BAR = (0, .34, .66, 1), (0, 0, .34, .34), (.68, .66, 1, 1), (.68, .34, 1, .64), (.36, 0, 1, .32)
OXBLOOD, BONE, SOOT = np.array((0.31, 0.075, 0.055)), np.array((0.56, 0.49, 0.36)), np.array((0.075, 0.065, 0.06))


def paint_face(u, v, w, h):
    """Tám cánh xoáy đỏ và trắng ngà, viền muội than, sơn tróc lộ gỗ, vài vết chém."""
    c, k, r, m = planks(u, v, w, h, 5, 7)
    x, z = u * 2 - 1, v * 2 - 1
    rad, a = np.hypot(x, z), np.arctan2(z, x)
    s = (a / (2 * math.pi) * 8 + 1.5 * rad ** 0.9) % 2
    paint = np.where((s < 1)[..., None], OXBLOOD, BONE)
    line = np.minimum(np.abs(s - 1), np.minimum(s, 2 - s)) * rad < 0.045
    ringed = (np.abs(rad - 0.40) < 0.028) | (np.abs(rad - 0.86) < 0.022)
    paint = np.where((line | ringed)[..., None], SOOT, paint)
    n = T.fbm_tile(w, h, 7, 7, 4, 41)
    paint = tone(paint, 0.72 + 0.5 * n)
    worn = T.step(0.56, 0.66, T.fbm_tile(w, h, 9, 5, 4, 43) + 0.10 * T.step(0.75, 1.0, rad))
    col = T.mix(paint, c, np.clip(worn + 0.10, 0, 1))
    cut = np.zeros_like(u)
    for x0, z0, x1, z1 in ((-0.62, 0.35, -0.18, 0.62), (0.30, -0.70, 0.66, -0.35), (0.35, 0.30, 0.62, 0.62), (-0.55, -0.42, -0.36, -0.75)):
        d, t = T.seg_dist(x, z, (x0, z0), (x1, z1))
        cut = np.maximum(cut, (d < 0.018 * np.sin(np.clip(t, 0.02, 0.98) * math.pi)) * 1.0)
    col = T.mix(col, (0.50, 0.38, 0.25), cut * 0.8)
    return tone(col, 1 - 0.25 * T.step(0.8, 1.0, rad)), k * 0.7 + (1 - worn) * 0.5 - cut * 3, np.full(u.shape, 0.74), m


def paint_back(u, v, w, h):
    c, k, r, m = planks(u, v, w, h, 5, 7, (0.33, 0.24, 0.16))
    return tone(c, 0.8), k, r, m


def paint_rim(u, v, w, h):
    """Da sống khâu quanh vành: mũi chỉ đều."""
    g = T.fbm_tile(w, h, 9, 5, 4, 47)
    st = (np.abs((u * 14) % 1 - 0.5) < 0.12) & (np.abs(v - 0.5) < 0.30)
    c = T.mix(tone((0.44, 0.33, 0.215), 0.6 + 0.7 * g), (0.13, 0.09, 0.06), st * 0.8)
    return c, g - st * 1.5, np.full(u.shape, 0.80), np.zeros(u.shape)


def paint_iron(u, v, w, h):
    c, k, r, m = steel(w, h, 61)
    stud = np.hypot(((u * 8) % 1 - 0.5) * 0.9, (v - 0.12) * 5) < 0.30
    return T.mix(tone(c, 0.85), (0.60, 0.60, 0.60), stud * 0.6), k + stud * 2, r, m


def shield():
    a = Atlas()
    for rect, fn in ((FACE, paint_face), (BACK, paint_back), (IRON, paint_iron), (RIM, paint_rim), (BAR, lambda u, v, w, h: planks(v, u, h, w, 9, 1, (0.30, 0.20, 0.13)))):
        a.put(rect, fn)
    alb, nor, orm = a.maps()
    m, n = Mesh(), 18
    dome = lambda r: FRONT + 0.034 * (1 - (r / R) ** 2)
    circle = lambda r, y, n=n: [(-r * math.cos(2 * math.pi * i / n), y, r * math.sin(2 * math.pi * i / n)) for i in range(n)]

    def disc(radii, off, rect, front):
        """Mặt đĩa chiếu phẳng vào ô atlas."""
        ids = [[m.vert(p) for p in circle(r, dome(r) + off)] for r in radii]
        uv = lambda i: (rect[0] + (rect[2] - rect[0]) * (0.5 - m.verts[i][0] / R * 0.495), rect[1] + (rect[3] - rect[1]) * (0.5 + m.verts[i][2] / R * 0.495))
        for p, q in zip(ids, ids[1:]):
            for i in range(n):
                j = (i + 1) % n
                f = [p[i], q[i], q[j], p[j]]
                f = f if front else f[::-1]
                m.face(f, [uv(x) for x in f], "shield")
    disc((HUB - 0.01, 0.24, R - 0.012), 0.016, FACE, True)
    disc((HUB - 0.01, R - 0.012), 0.0, BACK, False)
    y = dome(R)
    # Vành da: tiết diện chữ U ôm mép ván.
    m.loft([circle(R - 0.034, y + 0.021), circle(R, y + 0.024), circle(R, y - 0.010), circle(R - 0.034, y - 0.006)], RIM, "shield", v=[0, .4, .6, 1], flip=True)
    hub = dome(HUB) + 0.016
    b = 10
    ids = m.loft([circle(HUB + 0.042, hub, b), circle(HUB + 0.004, hub + 0.008, b), circle(HUB * 0.90, hub + 0.034, b), circle(HUB * 0.48, hub + 0.058, b)], IRON, "shield", v=[0, .28, .6, .9], flip=True)
    m.fan(ids[-1], IRON, 1.0, "shield", rev=True)
    m.verts[-1] = (0, hub + 0.066, 0)
    # Mặt trong lõm của núm sắt, chỗ nắm tay lọt vào.
    m.fan([m.vert(p) for p in circle(HUB, dome(HUB), b)], IRON, 0.9, "shield")
    m.verts[-1] = (0, hub + 0.035, 0)
    bar = [(0, dome(0.40) - 0.004, -0.385), (0, FRONT + 0.016, -0.12), (0, 0.0, -0.062), (0, 0.0, 0.062), (0, FRONT + 0.016, 0.12), (0, dome(0.40) - 0.004, 0.385)]
    m.loft(tube(bar, [(0.020, 0.008), (0.024, 0.012), (0.0165, 0.0165), (0.0165, 0.0165), (0.024, 0.012), (0.020, 0.008)], 4, ref=(0, 1, 0)), BAR, "shield", cap0=True, cap1=True)
    S.reset()
    mat = S.material("shield", alb, normal=nor, orm=orm, prefix="shield")
    ob = m.to_object("shield", {"shield": mat}, smooth_angle=48, color=True)
    B.ao_to_colors(ob, 0.10, 0.45)
    return S.export("shield", tint=True)


BUILD = {"shield": shield}
