"""Thông (vân sam) và bạch dương: lod0 là các tán lá uốn, lod1 là tấm chiếu nướng từ chính lod0."""
import math
import random
import numpy as np
import lib_bake as B
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring

# Atlas lá 256x256: nửa trái là ảnh chiếu cả cây cho lod1, nửa phải là hai mẫu cành. Chừa mép 2 texel.
E_ = 2 / 256
IMPOSTOR = (E_, E_, 0.5 - E_, 1 - E_)
SPRIG_A = (0.5 + E_, 0.5 + E_, 1 - E_, 1 - E_)
SPRIG_B = (0.5 + E_, E_, 1 - E_, 0.5 - E_)


def spruce_sprig(seed, hue):
    """Cành vân sam nhìn từ trên: gốc ở đáy ảnh, nhánh phụ xiên về ngọn, kim ngắn hai bên."""
    r = random.Random(seed)
    c = T.Canvas(128, 128)
    dark, mid, tip = np.array((0.085, 0.135, 0.095)), np.array((0.17, 0.255, 0.15)), np.array((0.33, 0.42, 0.23))
    twigs = []
    n = 14
    for i in range(n):
        t = i / (n - 1)
        for side in (-1, 1):
            reach = 0.47 * (1 - t) ** 0.62 * min(1, 0.45 + t * 3.2) * r.choice((0.62, 0.85, 0.95, 1.06)) * r.uniform(0.9, 1.05)
            y = 0.03 + t * 0.86
            twigs.append((0.5, y, 0.5 + side * reach, y + reach * r.uniform(0.38, 0.62) + 0.02, t))
    twigs.append((0.5, 0.80, 0.5 + r.uniform(-0.02, 0.02), 0.985, 1.0))
    # Ba lượt từ dưới lên: kim tối phía sau, rồi sáng dần ra ngọn, để cành có chiều sâu.
    for layer, (ca, cb, ln, jitter) in enumerate(((dark, dark * 1.35, 0.050, 0.5), (dark * 1.25, mid, 0.044, 0.35), (mid, tip, 0.034, 0.25))):
        for x0, y0, x1, y1, t in twigs:
            d = np.array((x1 - x0, y1 - y0))
            length = np.linalg.norm(d)
            d /= length + 1e-9
            for k in range(int(length * (95 if layer < 2 else 60)) + 3):
                s = k / (length * (95 if layer < 2 else 60) + 3)
                p = np.array((x0, y0)) + d * length * s
                for side in (-1, 1):
                    if r.random() < 0.12 * layer:
                        continue
                    a = math.atan2(d[1], d[0]) + side * (0.75 + r.uniform(-jitter, jitter))
                    l = ln * r.uniform(0.6, 1.1) * (1.05 - 0.45 * s)
                    shade = r.uniform(0.82, 1.12) * (0.72 + 0.34 * s) * hue
                    c.line(p, p + np.array((math.cos(a), math.sin(a))) * l, ca * shade, 1.0, np.minimum(cb * shade, 1))
    for x0, y0, x1, y1, t in twigs[::2]:
        c.line((x0, y0), (x0 + (x1 - x0) * 0.6, y0 + (y1 - y0) * 0.6), (0.17, 0.115, 0.075), 1.0)
    c.line((0.5, 0.0), (0.5, 0.86), (0.20, 0.135, 0.085), 2.0, (0.19, 0.16, 0.09))
    return c.rgba()


def birch_sprig(seed, hue):
    """Nhánh bạch dương rủ: cuống mảnh, lá nhỏ hình trứng, vài lá ngả vàng."""
    r = random.Random(seed)
    c = T.Canvas(128, 128)
    stems = []
    for i in range(9):
        a = math.radians(r.uniform(-68, 68) if i else 0)
        l = r.uniform(0.55, 0.93) * (1 - abs(a) * 0.28)
        p = np.array((0.5, 0.02))
        prev = p
        for k in range(1, 9):
            q = p + np.array((math.sin(a * (1 - 0.35 * k / 8)), math.cos(a * (1 - 0.35 * k / 8)))) * l * k / 8
            c.line(prev, q, (0.22, 0.16, 0.12), 1.0)
            stems.append((q, a, k / 8))
            prev = q
    for layer, shade in enumerate((0.55, 0.78, 1.0, 1.18)):
        for _ in range(105 - layer * 16):
            q, a, s = r.choice(stems)
            if s < 0.25:
                continue
            p = q + np.array((r.gauss(0, 0.05), r.gauss(0, 0.05)))
            p = np.clip(p, 0.045, 0.955)
            gold = r.random() < 0.16
            col = np.array((0.52, 0.47, 0.17) if gold else (0.27, 0.36, 0.14)) * shade * r.uniform(0.85, 1.12) * hue
            c.blob(p, r.uniform(2.0, 3.3), r.uniform(1.4, 2.1), r.uniform(0, math.pi), np.minimum(col, 1))
    return c.rgba()


def pine_bark(seed):
    """Vỏ vảy dọc nâu đỏ xám, lát liền mạch hai chiều."""
    n = T.fbm_tile(128, 128, 5, 3, 4, seed)
    y, x = np.mgrid[0:128, 0:128]
    plates = np.abs(((x / 128 * 7 + n * 2.2) % 1) - 0.5) * 2
    cross = np.abs(((y / 128 * 5 + T.fbm_tile(128, 128, 7, 2, 3, seed + 4) * 3.0) % 1) - 0.5) * 2
    h = np.minimum(T.step(0.08, 0.42, plates), T.step(0.02, 0.22, cross) * 0.6 + 0.4)
    g = T.fbm_tile(128, 128, 24, 10, 3, seed + 8)
    col = T.ramp(h * 0.7 + g * 0.3, [(0.1, (0.085, 0.065, 0.055)), (0.5, (0.245, 0.18, 0.14)), (0.9, (0.42, 0.335, 0.27))])
    col = T.mix(col, (0.34, 0.37, 0.27), T.step(0.62, 0.72, T.fbm_tile(128, 128, 4, 4, 4, seed + 12)) * 0.5)
    return T.quantize(col, 36), T.normal_map(h * 2.2 + g, 0.9, True)


def birch_bark(seed):
    """Vỏ trắng ngà, vết ngang sẫm, mảng nứt đen."""
    r = random.Random(seed)
    g = T.fbm_tile(128, 128, 6, 14, 4, seed)
    col = T.ramp(g, [(0.2, (0.50, 0.47, 0.43)), (0.5, (0.74, 0.71, 0.66)), (0.85, (0.88, 0.86, 0.81))])
    h = g.copy()
    y, x = np.mgrid[0:128, 0:128] + 0.5
    for _ in range(64):
        cx, cy, big = r.uniform(0, 128), r.uniform(0, 128), r.random() < 0.16
        rx, ry = (r.uniform(9, 17), r.uniform(2.5, 5.5)) if big else (r.uniform(3, 9), r.uniform(0.7, 1.5))
        dx, dy = (x - cx + 64) % 128 - 64, (y - cy + 64) % 128 - 64
        m = np.clip(1.5 - ((dx / rx) ** 2 + ((dy + abs(dx) * (0.18 if big else 0)) / ry) ** 2) * (0.8 + g), 0, 1)
        col = T.mix(col, (0.12, 0.10, 0.095), m * (0.92 if big else 0.75))
        h = h - m * 0.7
    return T.quantize(col, 36), T.normal_map(h * 1.6, 0.8, True)


def trunk(m, path, radii, sides, mat="bark", flare=0.0, tile=0.9):
    """Thân cong; vân vỏ dài đều theo mét để không giãn."""
    n = len(path)
    v = [0.0]
    for a, b in zip(path, path[1:]):
        v.append(v[-1] + math.dist(a, b))
    rep = max(1, round(2 * math.pi * radii[min(1, n - 1)] / tile))
    rings = []
    for i, (p, r) in enumerate(zip(path, radii)):
        k = flare if i == 0 else 0.0
        rings.append(ring(p, r, r, sides, bump=lambda a, k=k: 1 + k * max(0, math.cos(a * 3 + 0.7))))
    m.loft(rings, (0, 0, rep, v[-1] / tile), mat, v=[x / v[-1] for x in v])


def volume_normal(p, up):
    """Pháp tuyến toả từ trục cây để cả tán đổ bóng như một khối."""
    n = np.array((p[0], p[1], 0.0))
    l = np.linalg.norm(n)
    n = n / l if l > 0.05 else np.zeros(3)
    n = n + np.array((0, 0, up))
    return n / np.linalg.norm(n)


def spruce_bough(m, r, base, az, pitch, length, width, droop, uv, split, sway_scale):
    """Một cành lớn: mái lều hai cánh rủ xuống, mũi hơi vểnh. split = số đoạn dọc."""
    d = np.array((math.cos(az), math.sin(az), 0.0))
    s = np.array((-d[1], d[0], 0.0))
    roll = r.uniform(-0.28, 0.28)
    phase = r.random()
    u0, v0, u1, v1 = uv
    if r.random() < 0.5:
        u0, u1 = u1, u0
    rows = []
    for i in range(split + 1):
        t = i / split
        out = length * t * math.cos(pitch)
        z = length * (t * math.sin(pitch) - droop * math.sin(t * math.pi * 0.62) + 0.10 * droop * t ** 3)
        c = np.array(base) + d * out + np.array((0, 0, z))
        half = width * 0.5 * (1.0 if t < 0.99 else 0.86)
        row = []
        for k in (-1, 0, 1):
            fold = -0.62 * abs(k) * half + roll * k * half
            p = c + s * k * half + np.array((0, 0, fold))
            p[2] = max(p[2], 0.12 + 0.1 * phase)
            depth = 0.42 + 0.58 * T.step(0.05, 0.75, t)
            row.append((m.vert(p, color=(round(t ** 1.4 * sway_scale, 3), float(depth), phase),
                               normal=volume_normal(p, 0.55 + 0.25 * (k == 0))),
                        (u0 + (u1 - u0) * (k + 1) / 2, v0 + (v1 - v0) * t)))
        rows.append(row)
    for a, b in zip(rows, rows[1:]):
        for k in (0, 1):
            q = [a[k], a[k + 1], b[k + 1], b[k]]
            m.face([x[0] for x in q][::-1], [x[1] for x in q][::-1], "leaves")


def core_card(m, base, az, half, tall, sway):
    d = np.array((math.cos(az), math.sin(az), 0.0)) * half
    u0, v0, u1, v1 = SPRIG_B
    ids = []
    for sx, sz in ((-1, 0), (1, 0), (1, 1), (-1, 1)):
        p = np.array(base) + d * sx + np.array((0, 0, tall * (sz - 0.25)))
        ids.append(m.vert(p, color=(sway * (0.3 + 0.2 * sz), 0.4, 0.5), normal=volume_normal(p - (*base[:2], 0), 0.7)))
    m.face(ids, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], "leaves")


def build_spruce(seed, height, radius, z0, gap, taper, lean, radius_trunk, tris_leaves):
    r = random.Random(seed)
    m = Mesh()
    path = [(lean * math.sin(t * 2.4) * height, lean * 0.6 * math.sin(t * 3.7) * height, t * height) for t in (0, 0.05, 0.4, 0.97)]
    path[0] = (0, 0, -0.25)
    trunk(m, path, [radius_trunk * 1.5, radius_trunk, radius_trunk * 0.62, 0.025], 6, flare=0.35)

    def axis(z):
        return [float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)]
    # Lõi: tấm đứng tối nằm sát thân, che khe hở giữa các tầng cành.
    core = 6
    for i in range(core):
        t = (i + 0.15) / core
        z = z0 + (height * 0.93 - z0) * t
        core_card(m, (*axis(z), z), i * 1.05, radius * (0.62 * (1 - t) + 0.10), (height - z0) / core * 1.5, 0.3 + 0.5 * t)
    # Cành mọc theo xoắn ốc góc vàng thay vì từng vòng đều: tán dày mà không thành hình tháp chùa.
    budget = tris_leaves - core * 2
    big = int(budget * 0.40) // 8
    count = big + (budget - big * 8) // 4
    az = r.random() * 6
    for i in range(count):
        t = (i + r.uniform(-0.8, 0.8)) / (count - 1)
        t = min(max(t, 0.0), 1.0) ** 0.92
        az += 2.39996 + r.uniform(-0.25, 0.25)
        if t < 0.6 and r.random() < gap:
            continue
        z = z0 + (height * 0.95 - z0) * t
        reach = radius * ((1 - t) ** taper * 0.90 + 0.10) * (0.80 + 0.20 * min(1, t * 7))
        length = reach * r.uniform(0.74, 1.18)
        pitch = -0.36 + 1.0 * t ** 1.5 + r.uniform(-0.12, 0.12)
        spruce_bough(m, r, (*axis(z), z), az, pitch, length, length * (0.86 if t < 0.5 else 1.0), 0.17,
                     SPRIG_A if r.random() < 0.72 else SPRIG_B, 2 if i < big else 1, 0.35 + 0.65 * t)
    # Ngọn: hai tấm đứng chéo nhau cho mũi nhọn rõ dáng vân sam.
    for a in (0.4, 0.4 + math.pi / 2):
        x, y = axis(height * 0.9)
        w = radius * 0.17
        q = []
        for sx, sz, u, v in ((-1, 0, 0, 0.35), (1, 0, 1, 0.35), (1, 1, 1, 1), (-1, 1, 0, 1)):
            p = (x + math.cos(a) * w * sx, y + math.sin(a) * w * sx, height * (0.875 + 0.125 * sz))
            q.append((m.vert(p, color=(1.0 if sz else 0.8, 1.0, 0.5), normal=volume_normal(np.array(p) - (x, y, 0), 0.8)),
                      (SPRIG_A[0] + (SPRIG_A[2] - SPRIG_A[0]) * u, SPRIG_A[1] + (SPRIG_A[3] - SPRIG_A[1]) * v)))
        m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return m, path


def build_birch(seed, height, radius, tris_leaves):
    r = random.Random(seed)
    m = Mesh()
    path = [(0, 0, -0.25), (0.02, 0.0, 0.3), (0.16, 0.05, height * 0.33), (0.05, 0.16, height * 0.66), (0.22, 0.05, height * 0.93)]
    trunk(m, path, [0.20, 0.135, 0.10, 0.06, 0.015], 6, flare=0.3)
    tips = []
    for i in range(6):
        t = 0.33 + 0.095 * i
        a = i * 2.4 + 0.5
        z = height * t
        b = [float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)]
        l = radius * (1.02 - 0.5 * (t - 0.3))
        p1 = (b[0] + math.cos(a) * l * 0.5, b[1] + math.sin(a) * l * 0.5, z + l * 0.62)
        p2 = (b[0] + math.cos(a) * l * 0.95, b[1] + math.sin(a) * l * 0.95, z + l * 0.90)
        trunk(m, [(b[0], b[1], z), p1, p2], [0.045, 0.028, 0.008], 3)
        tips += [(np.array(p1), 0.8), (np.array(p2), 1.0), ((np.array(p1) + p2) / 2, 0.9)]
    for t in (0.68, 0.78, 0.87, 0.94):
        z = height * t
        tips.append((np.array([float(np.interp(z, [p[2] for p in path], [p[k] for p in path])) for k in (0, 1)] + [z]), 0.8))
    center = np.array((0.1, 0.08, height * 0.63))
    n_cards = tris_leaves // 4
    for i in range(n_cards):
        c, sway = tips[i % len(tips)]
        a = r.uniform(0, 2 * math.pi)
        d = np.array((math.cos(a), math.sin(a), 0.0))
        size = r.uniform(1.25, 1.75) * radius / 2.0
        top = c + np.array((r.gauss(0, 0.22), r.gauss(0, 0.22), 0.30 + r.gauss(0, 0.16)))
        side = np.array((-d[1], d[0], 0.0)) * size * 0.5
        side[2] = r.uniform(-0.12, 0.12)
        # Tấm rủ: đi ra ngoài rồi gập xuống, mép dưới đung đưa nhiều nhất.
        spine = [top, top + d * size * 0.44 - np.array((0, 0, size * 0.16)), top + d * size * 0.62 - np.array((0, 0, size * 0.80))]
        uv = SPRIG_A if r.random() < 0.6 else SPRIG_B
        phase, rows = r.random(), []
        for k, p in enumerate(spine):
            row = []
            for s in (-1, 1):
                q = p + side * s
                n = (q - center) / (radius, radius, height * 0.34)
                n = n / (np.linalg.norm(n) + 1e-6) + (0, 0, 0.35)
                depth = 0.45 + 0.55 * T.step(0.25, 0.95, float(np.linalg.norm((q - center) / (radius, radius, height * 0.36))))
                row.append((m.vert(q, color=(sway * (0.25, 0.6, 1.0)[k], float(depth), phase), normal=n / np.linalg.norm(n)),
                            (uv[0] + (uv[2] - uv[0]) * (s + 1) / 2, uv[1] + (uv[3] - uv[1]) * k / 2)))
            rows.append(row)
        for a_, b_ in zip(rows, rows[1:]):
            q = [a_[0], a_[1], b_[1], b_[0]]
            m.face([x[0] for x in q], [x[1] for x in q], "leaves")
    return m, path


def bake_impostor(mesh, atlas, bark, half, height, size=(124, 252)):
    """Chiếu lod0 lên size texel (lấy mẫu dư 3 lần) để lod1 cùng dáng, cùng màu với lod0."""
    k = 3
    iw, ih = size
    w, h = iw * k, ih * k
    wood = np.concatenate([bark, np.ones((*bark.shape[:2], 1))], -1)
    t2, dep, att = [], [], []
    for f, uv, mat in zip(mesh.faces, mesh.uvs, mesh.mats):
        for a, b, c in ((0, 1, 2), (0, 2, 3)):
            p = np.array([mesh.verts[f[i]] for i in (a, b, c)])
            t2.append(np.stack([(p[:, 0] / half * 0.5 + 0.5) * w, (1 - p[:, 2] / height) * h], -1))
            dep.append(-p[:, 1])
            att.append([(*uv[i], float(mat == "bark"), -p[j, 1]) for j, i in enumerate((a, b, c))])

    def texel(a):
        def pick(tex):
            n, k = tex.shape[:2]
            return tex[((1 - a[..., 1]) * n).astype(int) % n, (a[..., 0] * k).astype(int) % k]
        return np.where(a[..., 2:3] > 0.5, pick(wood), pick(atlas))
    img, mask = B.raster(np.array(t2), np.array(att, float), w, h, np.array(dep), lambda a: texel(a)[..., 3] > 0.5)
    col = texel(img)[..., :3]
    # Cành phía xa lùi vào tối: thay cho bóng tự che mà tấm phẳng không có.
    front = T.step(-0.9 * half, 0.55 * half, img[..., 3])
    col = col * (0.66 + 0.34 * front)[..., None]
    m = mask.reshape(ih, k, iw, k).swapaxes(1, 2).astype(float)
    c = (col.reshape(ih, k, iw, k, 3).swapaxes(1, 2) * m[..., None]).sum((2, 3))
    cov = m.sum((2, 3))
    rgb = np.where(cov[..., None] > 0, c / np.maximum(cov, 1)[..., None], 0)
    solid = cov >= 3.5
    return np.concatenate([T.dilate(rgb, solid, 8), solid[..., None].astype(float)], -1)


def build_lod1(path, radius_trunk, half, height, z0, up, taper=0.85, angles=(0, math.pi / 3, math.pi * 2 / 3)):
    """Ba tấm đứng cắt nhau 60 độ, mỗi tấm 2x2 ô để pháp tuyến vẫn cong theo khối tán."""
    m = Mesh()
    # Thân thật chỉ tới chân tán; phần trên đã có trong ảnh chiếu, để cả hai sẽ thành thân nằm đè lên lá.
    trunk(m, [path[0], (0, 0, z0)], [radius_trunk * 1.25, radius_trunk * taper], 4)
    u0, v0, u1, v1 = IMPOSTOR
    for i, a in enumerate(angles):
        d = np.array((math.cos(a), math.sin(a), 0.0))
        ids = {}
        for iz in range(3):
            for ix in range(3):
                x, z = (ix - 1) * half, height * iz / 2
                n = d * (ix - 1) * 0.7 + np.array((0, 0, up + 0.25 * (iz - 1)))
                ids[ix, iz] = (m.vert(d * x + np.array((0, 0, z)), color=(iz / 2 * (0.4 if ix == 1 else 1.0), 1.0, i / 3), normal=n / np.linalg.norm(n)),
                               (u0 + (u1 - u0) * ix / 2, v0 + (v1 - v0) * iz / 2))
        for iz in range(2):
            for ix in range(2):
                q = [ids[ix, iz], ids[ix + 1, iz], ids[ix + 1, iz + 1], ids[ix, iz + 1]]
                m.face([c[0] for c in q], [c[1] for c in q], "leaves")
    return m


def finish(name, mesh, path, sprigs, bark, radius_trunk, z0, up):
    leaf = np.array([v for v, i in ((mesh.verts[i], i) for f, mt in zip(mesh.faces, mesh.mats) if mt == "leaves" for i in f)])
    half, height = float(np.abs(leaf[:, 0]).max()) * 1.01, float(leaf[:, 2].max()) * 1.005
    atlas = np.zeros((256, 256, 4))
    for (x, y), s in zip(((128, 0), (128, 128)), sprigs):
        atlas[y:y + 128, x:x + 128] = s
    atlas[2:254, 2:126] = bake_impostor(mesh, atlas, bark[0], half, height)
    atlas[..., :3] = T.quantize(atlas[..., :3], 40)
    S.reset()
    mats = {"bark": S.material("bark", bark[0], normal=bark[1], roughness=0.92, prefix=name + "_bark"),
            "leaves": S.material("leaves", atlas, roughness=0.95, cutout=True, prefix=name + "_leaves")}
    mesh.to_object("lod0", mats, color=True)
    build_lod1(path, radius_trunk, half, height, z0, up).to_object("lod1", mats, color=True)
    return S.export(name, import_params=S.FOLIAGE_IMPORT)


def pine_a():
    m, path = build_spruce(3, 9.0, 2.15, 0.85, 0.0, 0.88, 0.006, 0.19, 452)
    return finish("pine_a", m, path, (spruce_sprig(1, 1.0), spruce_sprig(2, 0.72)), pine_bark(1), 0.19, 0.9, 0.9)


def pine_b():
    m, path = build_spruce(11, 12.0, 1.95, 2.7, 0.08, 0.68, 0.012, 0.22, 452)
    hue = np.array((0.92, 1.0, 1.06))
    return finish("pine_b", m, path, (spruce_sprig(5, hue), spruce_sprig(6, hue * 0.72)), pine_bark(5), 0.22, 2.4, 0.9)


def birch_a():
    m, path = build_birch(4, 7.6, 1.9, 372)
    return finish("birch_a", m, path, (birch_sprig(1, 1.0), birch_sprig(2, 0.95)), birch_bark(3), 0.135, 2.6, 0.9)


BUILD = {"pine_a": pine_a, "pine_b": pine_b, "birch_a": birch_a}
