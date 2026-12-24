"""Gỗ chết trong rừng: thân đổ phủ rêu và gốc cây mọc nấm."""
import math
import random
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring

BARK = (0.0, 0.0, 0.5, 1.0)      # cột vỏ, lát dọc
RINGS = (0.75, 0.75, 0.235)      # tâm và bán kính ảnh vòng gỗ
CAP, GILL = (0.52, 0.02, 0.73, 0.48), (0.77, 0.02, 0.98, 0.48)


def wood_maps(seed, cap):
    """256x256: trái là vỏ mục phủ rêu, phải trên là mặt cắt vòng gỗ, phải dưới là mũ và chân nấm."""
    w = h = 256
    y, x = np.mgrid[0:h, 0:w] / 256.0
    n = T.fbm_tile(128, 256, 5, 5, 4, seed)
    lx = np.mgrid[0:256, 0:128][1] / 128
    plates = np.abs(((lx * 9 + n * 2.6) % 1) - 0.5) * 2
    cross = np.abs(((np.mgrid[0:256, 0:128][0] / 256 * 11 + n * 5.0) % 1) - 0.5) * 2
    rel = np.minimum(T.step(0.05, 0.6, plates), 0.45 + 0.55 * T.step(0.0, 0.25, cross))
    g = T.fbm_tile(128, 256, 24, 30, 3, seed + 8)
    bark = T.ramp(rel * 0.6 + g * 0.4, [(0.1, (0.05, 0.04, 0.035)), (0.5, (0.175, 0.125, 0.09)), (0.95, (0.38, 0.295, 0.22))])
    moss = T.step(0.50, 0.60, T.fbm_tile(128, 256, 4, 7, 4, seed + 20))
    bark = T.mix(bark, T.ramp(g, [(0.2, (0.075, 0.13, 0.03)), (0.8, (0.28, 0.41, 0.09))]), moss * 0.95)
    col, height = np.zeros((h, w, 3)), np.zeros((h, w))
    col[:, :128], height[:, :128] = bark, rel * 2.2 + g + moss * 0.7
    # Vòng gỗ lệch tâm, nứt toả tròn, lõi mục.
    dx, dy = x - RINGS[0], (1 - y) - RINGS[1]
    p = np.stack([x, y, np.zeros_like(x)], -1)
    rad, ang = np.hypot(dx, dy) / RINGS[2], np.arctan2(dy, dx)
    wob = T.fbm(p, 9, 3, seed + 30)
    line = np.abs(((rad * 9 + wob * 1.3) % 1) - 0.5) * 2
    wood = T.ramp(line * 0.6 + wob * 0.4, [(0.1, (0.27, 0.165, 0.09)), (0.6, (0.52, 0.36, 0.20)), (0.95, (0.68, 0.52, 0.32))])
    split = (np.abs(((ang * 7 / math.tau + wob * 0.6) % 1) - 0.5) < 0.05) & (rad > 0.25)
    wood = T.mix(wood, (0.10, 0.07, 0.05), split * 0.8)
    wood = T.mix(wood, (0.13, 0.09, 0.055), T.step(0.32, 0.10, rad + wob * 0.15) + T.step(0.90, 0.98, rad))
    top = (x >= 0.5) & (y < 0.5)
    col[top], height[top] = wood[top], (line - split * 2)[top]
    low = (x >= 0.5) & (y >= 0.5)
    v = (1 - y) / 0.5
    mush = np.array(cap) * (0.62 + 0.55 * v)[..., None]
    spots = T.fbm(p, 26, 2, seed + 40) > 0.63
    mush = np.where(spots[..., None], (0.86, 0.80, 0.66), mush)
    gill = T.mix((0.42, 0.33, 0.22), (0.80, 0.72, 0.56), np.abs(((x * 60) % 1) - 0.5) * 2)
    col[low] = np.where((x < 0.75)[..., None], mush, gill)[low]
    return T.quantize(col, 40), T.normal_map(height, 0.8)


def wrap(m, first, repeat):
    """Gói u của ống vào cột vỏ: mỗi mặt nằm trọn trong một lần lặp."""
    for f in range(first, len(m.uvs)):
        base = math.floor(min(u for u, _ in m.uvs[f]) + 1e-6)
        m.uvs[f] = [((u - base) * 0.48 + 0.01, v) for u, v in m.uvs[f]]


def pipe(m, rings, length, repeat=2):
    first = len(m.faces)
    m.shell(rings, (0, 0, repeat, length / 2.2), "bark")
    wrap(m, first, repeat)


def disc(m, pts, center, rough=0.0, r=None):
    """Bịt đầu gỗ bằng ảnh vòng gỗ."""
    n = len(pts)
    ids = [m.vert(p) for p in pts]
    c = m.vert(center)
    uv = [(RINGS[0] + math.cos(math.tau * k / n) * RINGS[2], RINGS[1] + math.sin(math.tau * k / n) * RINGS[2]) for k in range(n)]
    out = np.array(center) - m.verts[0]
    for k in range(n):
        j = (k + 1) % n
        m.face([ids[k], ids[j], c], [uv[k], uv[j], RINGS[:2]], "bark")


def mushroom(m, x, y, z, h, rad, n=6):
    circle = lambda rr, zz: [np.array((x + math.cos(math.tau * k / n) * rr, y + math.sin(math.tau * k / n) * rr, zz)) for k in range(n)]
    m.shell([circle(rad * 0.24, z - 0.04)[::2], circle(rad * 0.2, z + h)[::2]], GILL, "bark")
    m.shell([circle(rad * 0.2, z + h), circle(rad, z + h - rad * 0.12)], GILL, "bark")
    m.shell([circle(rad, z + h - rad * 0.12), circle(rad * 0.62, z + h + rad * 0.36), circle(0.004, z + h + rad * 0.52)], CAP, "bark")


def across(p, r, n, squash=1.0, jag=None):
    """Vòng đứng vuông góc trục Y."""
    return [np.array((p[0] + math.cos(math.tau * k / n) * r, p[1] + (jag[k % len(jag)] if jag else 0), p[2] + math.sin(math.tau * k / n) * r * squash)) for k in range(n)]


def export(name, near, far, maps):
    S.reset()
    mats = {"bark": S.material("bark", maps[0], normal=maps[1], roughness=0.95, prefix=name)}
    near.to_object("lod0", mats, smooth_angle=50)
    far.to_object("lod1", mats, smooth_angle=50)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def log_mesh(sides, detail):
    r, m = random.Random(6), Mesh()
    ys = np.linspace(-2.6, 2.6, 6 if detail else 2)
    axis = [(0.10 * math.sin(y * 1.1), y, 0.30 + 0.05 * math.sin(y * 1.9)) for y in ys]
    radii = np.interp(ys, (-2.6, -1.9, 2.6), (0.47, 0.39, 0.27))
    jag = [r.uniform(-0.16, 0.16) for _ in range(sides)]
    rings = [across(p, rr, sides, 0.94, jag if detail and k in (0, len(ys) - 1) else None) for k, (p, rr) in enumerate(zip(axis, radii))]
    pipe(m, rings, 5.2)
    disc(m, rings[0], np.array(axis[0]) + (0, 0.12, 0))
    disc(m, rings[-1][::-1], np.array(axis[-1]) - (0, 0.12, 0))
    if detail:
        for y, a, l in ((-0.9, 0.7, 0.55), (0.7, 2.3, 0.75), (1.7, 1.2, 0.42)): # gốc cành gãy
            d = np.array((math.cos(a), 0.35, math.sin(a)))
            b = np.array((0, y, 0.30)) + d * 0.24
            circle = lambda c, rr: [c + np.array((-math.sin(a) * math.cos(t), math.sin(t), math.cos(a) * math.cos(t))) * rr for t in (0, 2.09, 4.19)]
            pipe(m, [circle(b, 0.085), circle(b + d * l, 0.04)], l, 1)
        for x, y, z, h, rad in ((0.05, 0.1, 0.66, 0.10, 0.10), (0.17, 0.28, 0.60, 0.07, 0.075), (-0.08, -1.5, 0.68, 0.11, 0.115), (0.08, -1.32, 0.68, 0.07, 0.07)):
            mushroom(m, x, y, z, h, rad, 6)
    return m


def log_a():
    return export("log_a", log_mesh(9, True), log_mesh(6, False), wood_maps(5, (0.74, 0.36, 0.10)))


def stump_mesh(sides, detail):
    m = Mesh()
    r = random.Random(12)
    root = lambda k: (lambda a: 1 + k * max(0.0, math.cos(a * 4 + 0.5)) ** 2)
    jag = [r.uniform(-0.09, 0.13) for _ in range(sides)]
    spec = [(-0.15, 0.62, 1.0), (0.10, 0.50, 0.55), (0.34, 0.41, 0.12), (0.62, 0.38, 0.0)] if detail else [(-0.15, 0.60, 0.4), (0.62, 0.38, 0.0)]
    rings = [[np.array(p) for p in ring((0, 0, z), q, q, sides, bump=root(k))] for z, q, k in spec]
    if detail:
        rings[-1] = [p + (0, 0, jag[k]) for k, p in enumerate(rings[-1])]
    pipe(m, rings, 0.9)
    disc(m, rings[-1], np.array((0.03, 0.02, 0.58)))
    if detail:
        for x, y, z, h, rad in ((0.16, 0.10, 0.60, 0.13, 0.125), (0.02, 0.22, 0.60, 0.09, 0.09), (0.52, 0.18, 0.10, 0.17, 0.15), (0.62, -0.02, 0.05, 0.11, 0.10), (-0.46, 0.28, 0.12, 0.14, 0.12)):
            mushroom(m, x, y, z, h, rad, 6)
    return m


def stump_a():
    return export("stump_a", stump_mesh(12, True), stump_mesh(6, False), wood_maps(15, (0.72, 0.10, 0.05)))


BUILD = {"log_a": log_a, "stump_a": stump_a}
