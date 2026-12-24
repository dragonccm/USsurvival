"""Rìu râu và trượng völva. Gốc toạ độ ở chỗ nắm tay, cán dọc +Z Blender (+Y Godot), lưỡi rìu hướng ra trước (-Z Godot)."""
import math
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring, tube

# Vùng atlas 256x256 dùng chung: gỗ, da quấn, thép, và mặt lưỡi có khắc.
WOOD, WRAP, STEEL, FACE = (0.0, 0.0, 0.25, 1.0), (0.26, 0.0, 0.48, 0.48), (0.26, 0.52, 0.48, 0.98), (0.5, 0.5, 1.0, 1.0)
CRYSTAL = (0.52, 0.02, 0.98, 0.48)


def _px(rect):
    """Ô atlas -> lát cắt mảng (hàng 0 ở trên)."""
    u0, v0, u1, v1 = rect
    return slice(round((1 - v1) * 256), round((1 - v0) * 256)), slice(round(u0 * 256), round(u1 * 256))


def atlas(seed, face_paint=None):
    """Vẽ từng vùng: màu, độ cao, nhám, kim loại, phát sáng."""
    col, hgt = np.zeros((256, 256, 3)), np.zeros((256, 256))
    rough, metal, emi = np.full((256, 256), 0.8), np.zeros((256, 256)), np.zeros((256, 256, 3))

    def grid(rect):
        s = _px(rect)
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        y, x = np.mgrid[0:h, 0:w] + 0.5
        return s, x / w, 1 - y / h, w, h
    s, u, v, w, h = grid(WOOD)
    g = T.fbm_tile(w, h, 9, 5, 4, seed)
    rings_ = np.abs(((u * 6 + g * 2.6) % 1) - 0.5) * 2
    col[s] = T.ramp(rings_ * 0.65 + g * 0.35, [(0.1, (0.135, 0.09, 0.06)), (0.5, (0.30, 0.205, 0.13)), (0.95, (0.47, 0.35, 0.23))])
    hgt[s], rough[s] = rings_ * 1.2, 0.72
    s, u, v, w, h = grid(WRAP)
    band = (v * 9 + u) % 1
    lace = (v * 9 - u + 0.5) % 1
    edge = T.step(0.0, 0.16, band) * T.step(1.0, 0.84, band)
    g = T.fbm_tile(w, h, 14, 20, 3, seed + 9)
    c = T.ramp(edge * 0.7 + g * 0.35, [(0.1, (0.09, 0.055, 0.04)), (0.6, (0.30, 0.175, 0.11)), (1.0, (0.43, 0.27, 0.17))])
    thong = np.abs(lace - 0.5) < 0.07
    col[s] = np.where(thong[..., None], np.array((0.50, 0.41, 0.28)) * (0.75 + 0.4 * g)[..., None], c)
    hgt[s], rough[s] = edge * 2.2 + thong * 1.2, 0.78
    s, u, v, w, h = grid(STEEL)
    col[s], hgt[s], rough[s], metal[s] = steel(w, h, seed + 20)
    if face_paint is not None:
        s, u, v, w, h = grid(FACE)
        c, k, r, m = steel(w, h, seed + 33)
        col[s], hgt[s], rough[s], metal[s] = face_paint(u, v, c, k, r, m)
    s, u, v, w, h = grid(CRYSTAL)
    f = np.abs(T.fbm_tile(w, h, 5, 5, 4, seed + 60) - 0.5) * 2
    core = 1 - T.step(0.02, 0.22, f)
    col[s] = T.mix((0.10, 0.42, 0.42), (0.75, 1.0, 0.95), core * 0.7)
    emi[s] = T.mix((0.03, 0.42, 0.38), (0.55, 1.0, 0.92), core) * (0.65 + 0.35 * v)[..., None]
    rough[s] = 0.15
    return col, hgt, rough, metal, emi


def steel(w, h, seed):
    """Thép rèn tối: vết búa, gỉ ở chỗ trũng. Metallic dưới 1 để vẫn đọc được khi không có phản xạ."""
    a, b = T.fbm_tile(w, h, 7, 7, 4, seed), T.fbm_tile(w, h, 3, 3, 4, seed + 1)
    rust = T.step(0.56, 0.70, b)
    col = T.ramp(a, [(0.25, (0.30, 0.31, 0.33)), (0.75, (0.55, 0.56, 0.58))])
    col = T.mix(col, (0.30, 0.18, 0.11), rust * 0.6)
    return col, a * 1.6, 0.42 + 0.35 * rust + 0.12 * a, 0.85 - 0.6 * rust


def finish(name, m, maps, glow=False, smooth=42):
    col, hgt, rough, metal, emi = maps
    orm = np.stack([np.ones_like(rough), rough, metal], -1)
    mat = S.material("body", T.quantize(col, 40), normal=T.normal_map(hgt, 0.7), orm=orm,
                     emission=emi if glow else None, emission_strength=3.0, prefix=name)
    ob = m.to_object(name, {"body": mat}, smooth_angle=smooth, color=True)
    B.ao_to_colors(ob, 0.10, 0.45)
    return S.export(name, tint=True)


def wobble(z, amp, seed):
    return amp * math.sin(z * 7 + seed), amp * math.sin(z * 5.3 + seed * 2)


def shaft(m, zs, radius, sides, rect, wob=0.0, cap0=False, cap1=False, tile=1.0, oval=1.0):
    rings = [ring((*wobble(z, wob, 1.0), z), radius(z), radius(z) * oval, sides) for z in zs]
    v = [(z - zs[0]) / (zs[-1] - zs[0]) * tile for z in zs]
    m.loft(rings, rect, "body", v=v, cap0=cap0, cap1=cap1)


def axe_face(u, v, col, hgt, rough, metal):
    """Mặt lưỡi: khắc nút bện và khảm bạc, mép lưỡi mài sáng."""
    y, z = -0.06 + 0.28 * u, 0.32 + 0.28 * v
    edge = 1 - T.step(0.010, 0.026, blade_edge(z) - y)
    s, lat = y - 0.03, z - (0.500 - 0.22 * (y - 0.03))
    knot = C.braid(s, lat, 0.085, 0.017, 0.0065) * ((s > 0.0) & (s < 0.105))
    border = C.strokes(blade_edge(z) - y, z, [(0.034, 0.30, 0.034, 0.60)], 0.0022)
    inlay = np.maximum(knot, border * (z > 0.37))
    col = T.mix(col, (0.76, 0.75, 0.70), edge * 0.8)
    col = T.mix(col, (0.78, 0.72, 0.55), inlay * 0.85)
    return col, hgt + inlay * 1.2, T.mix(rough, 0.28, np.maximum(edge, inlay) * 0.8), T.mix(metal, 0.9, np.maximum(edge, inlay))


def blade_edge(z):
    """Hoành độ mép lưỡi theo độ cao: cong đều, râu kéo xuống dưới."""
    t = (np.asarray(z) - 0.345) / 0.235
    return 0.158 + 0.044 * np.sin(np.clip(t, 0, 1) * math.pi) ** 0.8 - 0.004 * t


def axe():
    m = Mesh()
    r = lambda z: 0.0165 + 0.0045 * max(0.0, -z / 0.24)
    shaft(m, [-0.26, -0.245, -0.12], lambda z: r(z) * (0.75 if z < -0.25 else 1.0), 8, WOOD, cap0=True, tile=0.3, oval=1.3)
    shaft(m, [-0.12, -0.115, 0.10, 0.105], lambda z: r(z) + (0.0035 if -0.12 < z < 0.105 else 0.0), 8, WRAP, tile=1.0, oval=1.3)
    shaft(m, [0.105, 0.30, 0.575, 0.585], lambda z: r(z) * (0.8 if z > 0.58 else 1.0), 8, WOOD, cap1=True, tile=0.9, oval=1.3)
    # Đầu rìu: cột theo Y từ gáy tới lưỡi, mỗi cột có 5 hàng theo chiều cao, dày dần về phía cán.
    cols = ((-0.048, 0.475, 0.545, 0.016), (-0.022, 0.468, 0.552, 0.0255), (0.022, 0.468, 0.552, 0.0245),
            (0.050, 0.478, 0.548, 0.0125), (0.098, 0.440, 0.556, 0.0080), (0.140, 0.352, 0.572, 0.0050), (None, 0.345, 0.580, 0.0))
    rows = 5
    side = {}
    for s in (-1, 1):
        for i, (y, z0, z1, t) in enumerate(cols):
            for k in range(rows):
                z = z0 + (z1 - z0) * k / (rows - 1)
                if y is None and s == 1:
                    side[s, i, k] = side[-1, i, k]
                    continue
                yy = float(blade_edge(z)) if y is None else y
                side[s, i, k] = m.vert((s * t, yy, z))
    uv = lambda i: (FACE[0] + (m.verts[i][1] + 0.06) / 0.28 * 0.5, FACE[1] + (m.verts[i][2] - 0.32) / 0.28 * 0.5)
    for s in (-1, 1):
        for i in range(len(cols) - 1):
            for k in range(rows - 1):
                q = [side[s, i, k], side[s, i + 1, k], side[s, i + 1, k + 1], side[s, i, k + 1]]
                q = q if s == 1 else q[::-1]
                m.face(q, [uv(x) for x in q], "body")
    for i in range(len(cols) - 1):
        last = i == len(cols) - 2
        for k, flip in ((0, False), (rows - 1, True)):
            q = [side[-1, i, k], side[-1, i + 1, k], side[1, i + 1, k], side[1, i, k]]
            q = [q[0], q[1], q[3]] if last else q
            q = q[::-1] if flip else q
            m.face(q, [(0.30 + 0.03 * (j % 2), 0.6 + 0.1 * (j // 2)) for j in range(len(q))], "body")
    for k in range(rows - 1):
        q = [side[-1, 0, k + 1], side[-1, 0, k], side[1, 0, k], side[1, 0, k + 1]]
        m.face(q, [(0.28, 0.6 + k * 0.05), (0.28, 0.65 + k * 0.05), (0.40, 0.65 + k * 0.05), (0.40, 0.6 + k * 0.05)], "body")
    S.reset()
    return finish("axe", m, atlas(3, axe_face))


def staff():
    m = Mesh()
    shaft(m, [-1.12, -0.98], lambda z: 0.008 if z < -1.1 else 0.0215, 6, STEEL, cap0=True, tile=0.4)
    shaft(m, [-1.0, -0.75, -0.5, -0.30, -0.13], lambda z: 0.0185 + 0.002 * math.sin(z * 23), 6, WOOD, 0.007, tile=0.8)
    shaft(m, [-0.13, -0.125, 0.125, 0.13], lambda z: 0.0225 if abs(z) < 0.128 else 0.018, 6, WRAP, 0.004)
    shaft(m, [0.13, 0.52], lambda z: 0.0185 + 0.003 * math.sin(z * 19), 6, WOOD, 0.006, tile=0.4)
    # Dây rễ xoắn quanh cán, ôm lên tới lồng sắt.
    for z0, z1, turns, ph in ((-0.92, -0.16, 1.8, 0.0), (0.16, 0.50, 1.2, 2.0)):
        n = round(turns * 5)
        path = []
        for i in range(n + 1):
            t = i / n
            z = z0 + (z1 - z0) * t
            a = ph + t * turns * 2 * math.pi
            w = wobble(z, 0.006, 1.0)
            path.append((w[0] + math.cos(a) * 0.021, w[1] + math.sin(a) * 0.021, z))
        m.loft(tube(path, [0.0035 + 0.0055 * math.sin(math.pi * min(1, i / n * 1.02 + 0.03)) for i in range(n + 1)], 3, ref=(0.3, 0.2, 1)), WOOD, "body")
    shaft(m, [0.50, 0.507, 0.55], lambda z: 0.022 if z == 0.50 else 0.031, 6, STEEL, cap1=True, tile=0.3)
    # Lồng sắt bốn nan như gậy völva khai quật được, vặn nhẹ.
    for i in range(4):
        path = []
        for k in range(5):
            t = k / 4
            a = math.pi / 2 * i + 0.9 * t
            rr = 0.016 + 0.048 * math.sin(math.pi * t) ** 0.8
            path.append((math.cos(a) * rr, math.sin(a) * rr, 0.54 + 0.23 * t))
        m.loft(tube(path, [0.0065] * 5, 3, ref=(0.3, 0.2, 1)), STEEL, "body")
    shaft(m, [0.755, 0.76, 0.785, 0.84], lambda z: {0.755: 0.012, 0.76: 0.024, 0.785: 0.020, 0.84: 0.003}[z], 6, STEEL, cap0=True, tile=0.3)
    gem = [ring((0, 0, z), rr, rr, 4, phase=p) for z, rr, p in ((0.565, 0.002, 0), (0.625, 0.026, 0), (0.675, 0.029, 0.2), (0.745, 0.002, 0.2))]
    m.loft(gem, CRYSTAL, "body")
    S.reset()
    return finish("staff", m, atlas(8), glow=True, smooth=35)


def _blade(m, rows, rect, n=8):
    rings = [ring((0, 0, z), w, t, n, power=3.0) for z, w, t in rows]
    m.shell(rings, rect, "body", cap0=True, cap1=True)

def tool_shovel():
    m = Mesh()
    shaft(m, [-0.28, -0.255, -0.23], lambda z: 0.020 if z < -0.27 else 0.026, 8, WOOD, cap0=True, tile=0.5, oval=1.15)
    shaft(m, [-0.23, -0.20, 0.16, 0.19], lambda z: 0.0225 + (0.003 if -0.20 < z < 0.18 else 0.0), 8, WRAP, tile=1.0, oval=1.15)
    shaft(m, [0.19, 0.30, 0.43, 0.45], lambda z: 0.021 if z > 0.42 else 0.023, 8, WOOD, cap1=True, tile=0.5, oval=1.15)
    _blade(m, [(0.42, 0.055, 0.020), (0.48, 0.105, 0.018), (0.66, 0.135, 0.012), (0.80, 0.120, 0.005)], FACE, 10)
    S.reset()
    return finish("tool_shovel", m, atlas(13), smooth=38)

def tool_pickaxe():
    m = Mesh()
    shaft(m, [-0.28, -0.255, -0.23], lambda z: 0.020 if z < -0.27 else 0.026, 8, WOOD, cap0=True, tile=0.5, oval=1.15)
    shaft(m, [-0.23, -0.20, 0.12, 0.15], lambda z: 0.0225 + (0.003 if -0.20 < z < 0.14 else 0.0), 8, WRAP, tile=1.0, oval=1.15)
    shaft(m, [0.15, 0.42, 0.58, 0.60], lambda z: 0.022, 8, WOOD, cap1=True, tile=0.5, oval=1.15)
    path = [(-0.36, 0, 0.50), (-0.20, 0, 0.535), (0, 0, 0.56), (0.20, 0, 0.535), (0.36, 0, 0.50)]
    m.loft(tube(path, [0.006, 0.028, 0.038, 0.028, 0.006], 8, ref=(0, 1, 0)), STEEL, "body", cap0=True, cap1=True)
    S.reset()
    return finish("tool_pickaxe", m, atlas(17), smooth=38)

def tool_spear():
    m = Mesh()
    shaft(m, [-0.34, -0.32, -0.28], lambda z: 0.018 if z < -0.33 else 0.024, 8, WRAP, cap0=True, tile=1.0, oval=1.1)
    shaft(m, [-0.28, 0.10, 0.60, 1.18, 1.28], lambda z: 0.019 - 0.003 * max(0.0, z) / 1.3, 8, WOOD, tile=0.45, oval=1.1)
    shaft(m, [0.74, 0.745, 0.79, 0.795], lambda z: 0.022 if z in (0.745, 0.79) else 0.019, 8, WRAP, tile=1.0)
    _blade(m, [(1.27, 0.022, 0.020), (1.35, 0.055, 0.014), (1.50, 0.036, 0.010), (1.65, 0.004, 0.004)], FACE, 8)
    S.reset()
    return finish("tool_spear", m, atlas(19), smooth=38)

def tool_hand_torch():
    m = Mesh()
    shaft(m, [-0.22, -0.20, -0.16], lambda z: 0.018 if z < -0.21 else 0.025, 8, WOOD, cap0=True, tile=0.5, oval=1.1)
    shaft(m, [-0.16, -0.13, 0.10, 0.13], lambda z: 0.0235 + (0.004 if -0.13 < z < 0.11 else 0.0), 8, WRAP, tile=1.0, oval=1.1)
    shaft(m, [0.13, 0.34, 0.48, 0.56], lambda z: 0.022 + 0.01 * max(0.0, z - 0.3), 8, WOOD, tile=0.5, oval=1.05)
    _blade(m, [(0.49, 0.035, 0.035), (0.54, 0.050, 0.050), (0.59, 0.040, 0.040), (0.615, 0.012, 0.012)], STEEL, 8)
    S.reset()
    return finish("tool_hand_torch", m, atlas(23), smooth=38)

def tool_bow():
    m = Mesh()
    path = []
    radii = []
    for i in range(13):
        t = i / 12.0
        z = -0.55 + 1.10 * t
        y = 0.19 * (1.0 - (2.0 * t - 1.0) ** 2)
        path.append((0.0, y, z))
        radii.append(0.010 + 0.012 * (1.0 - abs(2.0 * t - 1.0)))
    m.loft(tube(path, radii, 6, ref=(1, 0, 0)), WOOD, "body", cap0=True, cap1=True)
    for z in (-0.42, 0.42):
        shaft(m, [z - 0.018, z + 0.018], lambda _z: 0.022, 6, WRAP, tile=1.0)
    string = [(0.0, 0.0, -0.55), (0.0, 0.0, 0.55)]
    m.loft(tube(string, [0.0045, 0.0045], 4, ref=(1, 0, 0)), WRAP, "body", cap0=True, cap1=True)
    S.reset()
    return finish("tool_bow", m, atlas(29), smooth=40)

def tool_iron_sword():
    m = Mesh()
    shaft(m, [-0.23, -0.20, -0.18], lambda z: 0.026 if z < -0.20 else 0.018, 6, STEEL, cap0=True, tile=0.4)
    shaft(m, [-0.18, -0.16, -0.02, 0.0], lambda z: 0.021, 8, WRAP, tile=1.0, oval=1.15)
    path = [(-0.17, 0, 0.02), (-0.06, 0, 0.035), (0.06, 0, 0.035), (0.17, 0, 0.02)]
    m.loft(tube(path, [0.012, 0.022, 0.022, 0.012], 6, ref=(0, 0, 1)), STEEL, "body", cap0=True, cap1=True)
    _blade(m, [(0.035, 0.032, 0.016), (0.09, 0.052, 0.013), (0.80, 0.042, 0.009), (0.96, 0.018, 0.005), (1.04, 0.003, 0.003)], FACE, 8)
    S.reset()
    return finish("tool_iron_sword", m, atlas(31), smooth=35)

def tool_iron_axe():
    m = Mesh()
    shaft(m, [-0.27, -0.245, -0.22], lambda z: 0.020 if z < -0.26 else 0.026, 8, WOOD, cap0=True, tile=0.5, oval=1.15)
    shaft(m, [-0.22, -0.19, 0.10, 0.13], lambda z: 0.0225 + (0.004 if -0.19 < z < 0.11 else 0.0), 8, WRAP, tile=1.0, oval=1.15)
    shaft(m, [0.13, 0.38, 0.57, 0.59], lambda z: 0.022, 8, WOOD, cap1=True, tile=0.5, oval=1.15)
    path = [(0, -0.055, 0.52), (0, 0.055, 0.515), (0, 0.16, 0.48)]
    m.loft(tube(path, [(0.028, 0.085), (0.022, 0.105), (0.006, 0.135)], 8, ref=(0, 0, 1)), FACE, "body", cap0=True, cap1=True)
    S.reset()
    return finish("tool_iron_axe", m, atlas(37), smooth=38)


BUILD = {"axe": axe, "staff": staff, "tool_shovel": tool_shovel, "tool_pickaxe": tool_pickaxe, "tool_spear": tool_spear,
         "tool_hand_torch": tool_hand_torch, "tool_bow": tool_bow, "tool_iron_sword": tool_iron_sword, "tool_iron_axe": tool_iron_axe}
