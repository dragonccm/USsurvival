"""Đồ trại và mũi tên: bếp đá, lều gỗ đầu rồng, giường lông, bàn, cột chiến tích."""
import math
import bpy
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
import stones
from lib_mesh import Mesh, tube
from lib_paint import Atlas, cloth, fur, planks, steel, tone
from lib_rig import euler


def sheet(name, fn, n=128, strength=0.75, **kw):
    """Vật liệu một texture vuông lát lặp hoặc một ô."""
    a = Atlas(n)
    a.put((0, 0, 1, 1), fn)
    alb, nor, orm = a.maps()
    return S.material(name, alb, normal=nor, orm=orm, emission=a.emi if a.emi.any() else None, prefix=kw.pop("prefix", name), **kw)


def finish(name, m, mats, ao=(0.5, 0.42), smooth=35, ground=0.0):
    ob = m.to_object(name, mats, smooth_angle=smooth, color=True)
    B.ao_to_colors(ob, *ao, ground=ground)
    return ob


def bark_log(u, v, w, h, char=0.0):
    c, k, r, m = planks(u, v, w, h, 7, 2, (0.29, 0.205, 0.135))
    n = T.fbm_tile(w, h, 7, 7, 4, 13)
    burnt = np.clip(T.step(0.75, 0.30, v + 0.35 * (n - 0.5)), 0, 1) * char
    c = T.mix(c, tone((0.055, 0.048, 0.045), 0.6 + 0.9 * n), burnt)
    crack = (np.abs(T.fbm_tile(w, h, 9, 9, 3, 17) - 0.5) < 0.028) * burnt * T.step(0.40, 0.18, v)
    return c, k - crack * 2, r, m, crack[..., None] * np.array((1.0, 0.34, 0.06))


def embers(u, v, w, h):
    """Than hồng: ruột cam đỏ giữa lớp tro xám."""
    a, b = T.fbm_tile(w, h, 9, 9, 4, 23), T.fbm_tile(w, h, 5, 5, 4, 27)
    rad = np.hypot(u - 0.5, v - 0.5) * 2
    hot = T.step(0.50, 0.68, a + 0.22 * (1 - rad)) * (1 - T.step(0.65, 0.95, rad))
    c = T.mix(T.ramp(b, [(0.2, (0.055, 0.05, 0.05)), (0.8, (0.36, 0.34, 0.33))]), (0.85, 0.25, 0.05), hot)
    return c, a * 3, np.full((h, w), 0.95), np.zeros((h, w)), hot[..., None] * T.mix((0.9, 0.13, 0.01), (1.0, 0.55, 0.14), a)


def hearth():
    """Vòng đá, đống than (surface `ember`) và củi xếp nón. Tắt lửa: hạ emission của `ember` và `log`."""
    S.reset()
    rng = np.random.default_rng(9)
    m = Mesh()
    n = 11
    for i in range(n):
        a = 2 * math.pi * (i + rng.uniform(-0.15, 0.15)) / n
        s = np.array((rng.uniform(0.30, 0.40), rng.uniform(0.24, 0.32), rng.uniform(0.24, 0.36)))
        # block() chỉ xoay quanh trục ngang, nên dựng ở gốc rồi tự xoay quanh trục đứng.
        first = len(m.verts)
        stones.block(m, (0, 0, 0), s, 0, rng, (2, 1, 1), 0.022, -0.15, chip=0.6)
        turn = euler(z=math.degrees(a) + 90 + rng.uniform(-12, 12)) @ euler(y=rng.uniform(-7, 7))
        for k in range(first, len(m.verts)):
            m.verts[k] = tuple(turn @ np.array(m.verts[k]) + (math.cos(a) * 0.60, math.sin(a) * 0.60, s[2] * 0.36))
    ob = m.to_object("hearth", {})
    stones.shade(ob, 42)
    B.unwrap(ob, 60, 0.008)
    alb, nor, orm, _ = B.stone_maps(ob, 256, 61, moss=0.15, moss_top=0.10, ao_dist=0.35)
    # Mặt đá phía lửa ám muội.
    pos, nrm, _, _ = B.bake_attrs(ob, 256, 256)
    d = np.hypot(pos[..., 0], pos[..., 1]) + 1e-6
    inner = T.step(0.1, 0.8, -(nrm[..., 0] * pos[..., 0] + nrm[..., 1] * pos[..., 1]) / d)
    alb = tone(alb, 1 - 0.72 * inner)
    ob.data.materials.clear()
    ob.data.materials.append(S.material("stone", alb, normal=nor, orm=orm, prefix="hearth_stone"))
    w = Mesh()
    bed = [[(r * math.cos(a), r * math.sin(a), z + 0.012 * math.sin(a * 5 + r * 9)) for a in np.arange(10) * math.tau / 10] for r, z in ((0.50, 0.01), (0.34, 0.075), (0.15, 0.105))]
    ids = [[w.vert(p) for p in ring_] for ring_ in bed]
    uv = lambda i: (0.5 + w.verts[i][0], 0.5 + w.verts[i][1])
    for p, q in zip(ids, ids[1:]):
        for i in range(10):
            f = [p[i], p[(i + 1) % 10], q[(i + 1) % 10], q[i]]
            w.face(f, [uv(x) for x in f], "ember")
    w.face(ids[-1], [uv(x) for x in ids[-1]], "ember")
    for i in range(6):
        a = i * math.tau / 6 + 0.3
        out = np.array((math.cos(a), math.sin(a), 0))
        length, r = 0.62 + 0.06 * (i % 3), 0.042 + 0.008 * (i % 2)
        foot, top = out * 0.40 + (0, 0, 0.07), np.array((-out[1], out[0], 0)) * 0.05 + (0, 0, 0.07 + length * 0.72)
        w.shell(tube([foot, foot + (top - foot) * 0.5 + (0.008, 0, 0), top], [r, r * 1.05, r * 0.85], 6, ref=(0.2, 0.3, 1)), (0, 0, 1, 1), "log", v=[1.0, 0.5, 0.02], cap0=True, cap1=True)
    finish("hearth_wood", w, {"ember": sheet("ember", embers, emission_strength=3.5, prefix="hearth_ember"), "log": sheet("log", lambda *q: bark_log(*q, char=1.0), emission_strength=3.0, prefix="hearth_log")}, ao=(0.25, 0.5))
    return S.export("hearth", tint=True)


# --- Lều ---------------------------------------------------------------------------------
HALF, DEEP, EAVE, RIDGE, GAP = 2.45, 2.60, 1.62, 4.55, 0.20      # nửa rộng, nửa sâu, cao mép mái, cao nóc, nửa khe khói


def shingles(u, v, w, h):
    """Ngói gỗ xếp so le; lát lặp, v hướng lên nóc."""
    rows, per = 5, 6
    row = np.floor(v * rows)
    f = v * rows - row
    x = u * per + (row % 2) * 0.5
    i = np.floor(x) % per
    fx = x - np.floor(x)
    g = T.fbm_tile(w, h, 24, 5, 3, 31)
    shade = 0.62 + 0.55 * T._hash(i.astype(int), row.astype(int), i.astype(int) * 0, 5)
    c = tone(T.ramp(g, [(0.2, (0.215, 0.185, 0.155)), (0.8, (0.47, 0.405, 0.33))]), shade)
    lip = T.step(0.0, 0.10, f)
    gap = np.minimum(fx, 1 - fx) * w / per < 0.9
    c = tone(c, (0.42 + 0.58 * lip) * (1 - 0.6 * gap))
    moss = T.step(0.55, 0.72, T.fbm_tile(w, h, 5, 5, 4, 37))
    c = T.mix(c, (0.165, 0.195, 0.095), moss * 0.7)
    return c, (1 - f) * 3 - gap * 2 + moss, np.full(u.shape, 0.93), np.zeros(u.shape)


def carved(u, v, w, h):
    """Ván chạm nút bện chạy dọc theo v, viền sẫm, vết sơn đỏ còn sót trong rãnh."""
    c, k, r, m = planks(u, v, w, h, 41, 1, (0.34, 0.235, 0.145))
    knot = np.maximum(C.braid(v - 0.25, (u - 0.5) * 0.5, 0.25, 0.115, 0.045), 0)
    rim = np.abs(np.abs(u - 0.5) - 0.42) < 0.022
    cut = np.maximum(knot, rim)
    c = T.mix(c, (0.165, 0.050, 0.035), cut * 0.80)
    lift = (np.abs((u - 0.5) * 0.5) < 0.16) & (cut < 0.2)
    return tone(c, 1 + 0.18 * lift), k - cut * 3.5, r, m


def dragon_head(m, base, out, up, thick=0.075, size=1.0, mat="wood"):
    """Đầu rồng phẳng khoét từ ván dày: cổ cong, mõm há, bờm. out = hướng mõm, up = hướng cổ."""
    prof = np.array(((-0.11, -0.10), (0.11, -0.10), (0.15, 0.16), (0.24, 0.31), (0.44, 0.34), (0.60, 0.29), (0.63, 0.36), (0.46, 0.43), (0.62, 0.47), (0.60, 0.56), (0.40, 0.61), (0.22, 0.64), (0.06, 0.72), (-0.07, 0.86), (-0.06, 0.62), (-0.20, 0.58), (-0.10, 0.42), (-0.20, 0.30), (-0.09, 0.18))) * size
    out, up = np.array(out, float), np.array(up, float)
    side = np.cross(out, up)
    for s in (-1, 1):
        ids = [m.vert(np.array(base) + out * a + up * b + side * s * thick / 2 * (0.55 if i in (5, 6, 7, 8, 9, 13, 15, 17) else 1)) for i, (a, b) in enumerate(prof)]
        # Chia tay thành các mảnh lồi để mặt không tự cắt.
        for f in ((0, 1, 2, 18), (2, 3, 16, 17, 18), (3, 4, 7, 10, 11, 16), (4, 5, 6, 7), (7, 8, 9, 10), (11, 12, 14, 15, 16), (12, 13, 14)):
            q = [ids[i] for i in f][::-s]
            m.face(q, [(0.5 + prof[i][0] * 0.8, 0.3 + prof[i][1] * 0.8) for i in f][::-s], mat)
        if s < 0:
            first = ids
    n = len(prof)
    for i in range(n):
        j = (i + 1) % n
        m.face([first[i], first[j], ids[j], ids[i]][::1], [(0.1, i / n), (0.1, (i + 1) / n), (0.2, (i + 1) / n), (0.2, i / n)], mat)
    # Mắt: đinh đồng hai bên.
    for s in (-1, 1):
        c = np.array(base) + (out * 0.27 + up * 0.52) * size + side * s * thick * 0.56
        q = [m.vert(c + (out * a + up * b) * 0.032 * size) for a, b in ((-1, 0), (0, -1), (1, 0), (0, 1))]
        m.face(q[::s], [(0.5, 0.5)] * 4, "bronze")


def bronze(u, v, w, h):
    g = T.fbm_tile(w, h, 6, 6, 4, 111)
    return tone((0.60, 0.44, 0.22), 0.6 + 0.7 * g), g, 0.35 + 0.2 * g, np.full((h, w), 0.75)


def between(m, a, b, width, thick, mat, face=(0, 0, 1), tile=1.0):
    """Thanh gỗ nối hai điểm; face = hướng mặt rộng quay về."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    z = d / np.linalg.norm(d)
    y = np.array(face, float) - z * (np.array(face, float) @ z)
    y /= np.linalg.norm(y)
    m.box((a + b) / 2, (width, thick, np.linalg.norm(d)), mat, np.stack([np.cross(y, z), y, z], 1), tile)


def shelter():
    """Nhà gỗ mở một đầu (phía -Z Godot), lòng rộng 4,6 m, cửa 3,2 x 2,5 m, khe khói dọc nóc."""
    S.reset()
    m = Mesh()
    slope = np.array((HALF - GAP, 0, EAVE - RIDGE))
    run = slope / np.linalg.norm(slope)
    height = lambda x: RIDGE - (abs(x) - GAP) * (RIDGE - EAVE) / (HALF - GAP)
    # Tường dọc: ván đứng trên dầm chân, thấp vì mái chúc sát đất.
    for s in (-1, 1):
        x = s * (HALF - 0.12)
        m.box((x, 0, 0.09), (0.24, 2 * DEEP, 0.20), "wood", tile=1.2)
        m.box((x, 0, 0.88), (0.08, 2 * DEEP - 0.1, 1.42), "plank", euler(x=0), tile=1.4)
        m.box((x, 0, EAVE - 0.03), (0.20, 2 * DEEP + 0.5, 0.18), "wood", tile=1.2)
        for y in (-DEEP + 0.1, -0.85, 0.85, DEEP - 0.1):
            m.box((x - s * 0.02, y, EAVE / 2), (0.20, 0.20, EAVE), "wood", tile=1.2)
        # Mái: hai tấm dày, vượt mép tường; mặt dưới là ván.
        top, low = np.array((s * GAP, 0, RIDGE)), np.array((s * GAP, 0, RIDGE)) + run * (s, 1, 1) * (np.linalg.norm(slope) + 0.42)
        nrm = np.array((-run[2] * s, 0, run[0]))
        L, Y = np.linalg.norm(low - top), DEEP + 0.42
        for off, mat, flip in ((0.075, "shingle", s < 0), (-0.02, "plank", s > 0)):
            rows, cols = 3, 4
            ids = [[m.vert(top + (low - top) * i / rows + nrm * (off + 0.018 * math.sin(i * 2.1 + j * 1.7) * (off > 0)) + (0, -Y + 2 * Y * j / cols, -0.05 * math.sin(math.pi * j / cols))) for j in range(cols + 1)] for i in range(rows + 1)]
            for i in range(rows):
                for j in range(cols):
                    f = [ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]]
                    uv = [(2 * Y * b / cols / 1.5, -L * a / rows / 1.5) for a, b in ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))]
                    uv = uv if mat == "shingle" else [(q[0], q[1]) for q in uv]
                    m.face(f[::-1] if flip else f, uv[::-1] if flip else uv, mat)
        # Diềm bịt mép dưới và mép trên của mái.
        for at in (low, top):
            between(m, at + (0, -Y, 0) + nrm * 0.025, at + (0, Y, 0) + nrm * 0.025, 0.05, 0.13, "wood", nrm)
        # Kèo trong nhà.
        for y in (-0.85, 0.85):
            between(m, top + (0, y, 0) - nrm * 0.09, low + (0, y, 0) - nrm * 0.09 - run * (s, 1, 1) * 0.35, 0.13, 0.13, "wood", nrm)
        # Ván diềm hồi chạm trổ, bắt chéo trên nóc rồi thành đầu rồng.
        for e in (-1, 1):
            y = e * (Y + 0.03)
            a, b = low + (0, y, 0) + nrm * 0.03, top + (0, y + e * 0.035 * s, 0) + nrm * 0.03 - run * (s, 1, 1) * 0.42
            between(m, a, b, 0.30, 0.065, "carved", (0, e, 0), None)
            dragon_head(m, b, (-s * 0.95, 0, -0.31), (-s * 0.31, 0, 0.95), thick=0.10, size=1.25)
    # Đòn nóc hai bên khe khói, dầm ngang, và hai cột cửa có xà chạm.
    for y in (-0.85, 0.85):
        m.box((0, y, 2.62), (2 * 1.55, 0.16, 0.18), "wood", tile=1.2)
        m.box((0, y, 3.55), (0.15, 0.15, 1.70), "wood", tile=1.2)
        m.box((0, y, RIDGE - 0.10), (2 * GAP + 0.2, 0.14, 0.14), "wood", tile=1.2)
    front = DEEP
    for s in (-1, 1):
        m.box((s * 1.72, front, 1.18), (0.24, 0.24, 2.36), "carved", tile=None)
        m.box((s * 2.08, front, 0.90), (0.50, 0.07, 1.75), "plank", tile=1.4)
    m.box((0, front, 2.57), (3.24, 0.16, 0.18), "carved", tile=None)
    # Đầu hồi: phía sau kín tới nóc, phía trước chỉ bịt phần trên xà.
    for y, z0, half, sg in ((-DEEP + 0.05, 0.05, HALF - 0.15, -1), (front, 2.72, 1.60, 1)):
        n = 8
        xs = np.linspace(-half, half, n + 1)
        for a, b in zip(xs, xs[1:]):
            za, zb = height(a) - 0.06, height(b) - 0.06
            mid = (a + b) / 2
            if abs(mid) < GAP + 0.15 and sg > 0:
                za = zb = RIDGE - 0.55      # lỗ thoáng trên cửa
            for off, f in ((0.035, 1), (-0.035, -1)):
                q = [m.vert((x, y + off, z)) for x, z in ((a, z0), (b, z0), (b, zb), (a, za))][::-f]
                m.face(q, [(x / 1.4, z / 1.4) for x, z in ((a, z0), (b, z0), (b, zb), (a, za))][::-f], "plank")
    mats = {"plank": sheet("plank", lambda u, v, w, h: planks(u, v, w, h, 71, 6, (0.30, 0.215, 0.145)), 256, prefix="shelter_plank"), "wood": sheet("wood", lambda u, v, w, h: planks(u, v, w, h, 73, 1, (0.265, 0.185, 0.120)), prefix="shelter_wood"),
            "shingle": sheet("shingle", shingles, 256, prefix="shelter_shingle"), "carved": sheet("carved", carved, prefix="shelter_carved"), "bronze": sheet("bronze", bronze, 32, prefix="shelter_bronze")}
    ob = finish("shelter", m, mats, ao=(1.4, 0.30), smooth=28)
    bpy.context.view_layer.objects.active = ob
    return S.export("shelter", tint=True)


# --- Đồ tiện nghi ------------------------------------------------------------------------
BEAR = [(0.15, (0.085, 0.060, 0.045)), (0.5, (0.235, 0.165, 0.115)), (0.9, (0.44, 0.335, 0.235))]
SHEEP = [(0.15, (0.33, 0.30, 0.255)), (0.5, (0.585, 0.545, 0.47)), (0.9, (0.80, 0.765, 0.68))]


def pelt(m, outline, z, mat, dome, lay):
    """Tấm da thú: viền lởm chởm, gồ ở giữa, sát đất ở mép."""
    n = len(outline)
    o = np.array(outline)
    c = o.mean(0)
    rings = [[(*(c + (p - c) * k), z + dome * (1 - k ** 2.2) + 0.012 * math.sin(i * 2.3 + k * 7)) for i, p in enumerate(o)] for k in (1.0, 0.82, 0.45)]
    rings[0] = [(x, y, z - 0.012) for x, y, _ in rings[0]]
    ids = [[m.vert(p) for p in r] for r in rings] + [[m.vert((*c, z + dome))] * n]
    uv = lambda i: (m.verts[i][0] * 0.75 + 0.5, m.verts[i][1] * 0.75 * lay + 0.5)
    for p, q in zip(ids, ids[1:]):
        for i in range(n):
            f = [p[i], p[(i + 1) % n], q[(i + 1) % n], q[i]]
            f = f[:3] if q[0] == q[1] else f
            m.face(f, [uv(x) for x in f], mat)


def furs():
    """Giường lông: nền rơm, da gấu trải, da cừu phủ lệch và gối cuộn."""
    S.reset()
    m = Mesh()
    rng = np.random.default_rng(3)
    blob = lambda rx, ry, n, cx=0, cy=0, turn=0.0: [(cx + math.cos(turn) * x - math.sin(turn) * y, cy + math.sin(turn) * x + math.cos(turn) * y) for x, y in
                                                    ((rx * abs(math.cos(a)) ** 0.55 * np.sign(math.cos(a)) * k, ry * abs(math.sin(a)) ** 0.55 * np.sign(math.sin(a)) * k) for a, k in ((math.tau * i / n, 1 + 0.10 * (-1) ** i * rng.uniform(0.3, 1)) for i in range(n)))]
    m.shell([[(x * k, y * k, z) for x, y in ((-0.56, -0.98), (0.56, -0.98), (0.60, 0), (0.56, 0.98), (-0.56, 0.98), (-0.60, 0))] for k, z in ((1.0, 0.0), (1.0, 0.075), (0.94, 0.10))], (0, 0, 3, 0.4), "straw", cap1=True)
    pelt(m, blob(0.70, 1.08, 22), 0.085, "bear", 0.075, 1.0)
    pelt(m, blob(0.55, 0.62, 18, 0.05, -0.36, 0.25), 0.135, "sheep", 0.085, 1.0)
    path = [(-0.50, 0.80, 0.215), (-0.46, 0.80, 0.215), (0.0, 0.83, 0.225), (0.46, 0.80, 0.215), (0.50, 0.80, 0.215)]
    m.shell(tube(path, [(0.03, 0.03), (0.135, 0.105), (0.15, 0.115), (0.135, 0.105), (0.03, 0.03)], 8, ref=(0, 1, 0)), (0, 0, 1, 1), "sheep", cap0=True, cap1=True)
    pelts = lambda stops, seed: lambda u, v, w, h: fur(u, v, w, h, seed, stops, 26, 9)
    straw = lambda u, v, w, h: (tone((0.52, 0.41, 0.21), 0.45 + 0.85 * T.fbm_tile(w, h, 40, 5, 3, 7)), T.fbm_tile(w, h, 40, 5, 3, 7) * 2, np.full((h, w), 0.95), np.zeros((h, w)))
    finish("furs", m, {"bear": sheet("bear", pelts(BEAR, 81), prefix="furs_bear"), "sheep": sheet("sheep", pelts(SHEEP, 85), prefix="furs_sheep"), "straw": sheet("straw", straw, 64, prefix="furs_straw")}, ao=(0.25, 0.45), smooth=75)
    return S.export("furs", tint=True)


def table():
    """Bàn gỗ sồi hai chân chữ X có chạm, trên bày cốc sừng và bát."""
    S.reset()
    m = Mesh()
    for i in range(4):
        m.box(((i - 1.5) * 0.198, 0, 0.745), (0.192, 1.72 + 0.03 * (i % 2), 0.055), "wood", tile=1.0)
    for y in (-0.60, 0.60):
        m.box((0, y, 0.69), (0.70, 0.10, 0.07), "carved", tile=None)
        for s in (-1, 1):
            between(m, (s * 0.36, y + 0.03 * s, 0.0), (-s * 0.25, y + 0.03 * s, 0.67), 0.115, 0.055, "carved", (0, 1, 0), None)
    m.box((0, 0, 0.30), (0.07, 1.32, 0.09), "wood", tile=1.0)
    turned = lambda x, y, prof, mat, n=8: m.shell([[(x + r * math.cos(a), y + r * math.sin(a), 0.773 + z) for a in np.arange(n) * math.tau / n] for z, r in prof], (0, 0, 1, .5), mat)
    turned(0.16, 0.34, ((0, 0.055), (0.03, 0.095), (0.065, 0.115), (0.066, 0.100), (0.030, 0.060), (0.022, 0.002)), "wood")
    turned(-0.14, -0.22, ((0, 0.045), (0.01, 0.050), (0.115, 0.044), (0.116, 0.036), (0.085, 0.034), (0.085, 0.002)), "wood")
    turned(0.10, -0.55, ((0, 0.060), (0.012, 0.060), (0.014, 0.022), (0.16, 0.020), (0.162, 0.002)), "bronze", 6)
    finish("table", m, {"wood": sheet("wood", lambda u, v, w, h: planks(u, v, w, h, 91, 1, (0.36, 0.25, 0.155)), prefix="table_wood"), "carved": sheet("carved", carved, prefix="table_carved"), "bronze": sheet("bronze", bronze, 32, prefix="table_bronze")}, ao=(0.35, 0.40), smooth=40)
    return S.export("table", tint=True)


def old_bone(u, v, w, h):
    a = T.fbm_tile(w, h, 8, 8, 4, 95)
    c = T.ramp(a, [(0.2, (0.41, 0.36, 0.26)), (0.55, (0.66, 0.61, 0.49)), (0.9, (0.82, 0.78, 0.66))])
    return c, a * 1.4, 0.6 + 0.2 * a, np.zeros((h, w))


def trophy():
    """Cột chiến tích: sọ nai sừng tấm trên cột chạm, tua vải đỏ buộc dưới, chân kê đá."""
    S.reset()
    m = Mesh()
    m.box((0, 0, 0.86), (0.17, 0.15, 1.72), "carved", tile=None, taper=(0.85, 0.85))
    for a in range(3):
        t = math.tau * a / 3 + math.pi / 2
        between(m, (math.cos(t) * 0.36, math.sin(t) * 0.36, 0.0), (0, 0, 0.42), 0.08, 0.07, "wood", (0, 0, 1), 0.9)
    m.box((0, 0.02, 1.62), (0.30, 0.10, 0.44), "wood", euler(x=-6), 0.9)
    # Sọ: hộp sọ rộng thuôn xuống mõm dài, chúc nhẹ.
    c = np.array((0, 0.11, 1.70))
    down = euler(x=20) @ np.array((0, 0, -1.0))
    out = euler(x=20) @ np.array((0, 1.0, 0))
    rings = []
    for d, a, b in ((-0.09, 0.050, 0.040), (-0.05, 0.088, 0.070), (0.05, 0.098, 0.080), (0.13, 0.070, 0.066), (0.26, 0.046, 0.046), (0.38, 0.044, 0.036), (0.43, 0.024, 0.018)):
        rings.append([tuple(c + down * d + np.array((a * math.cos(t), 0, 0)) + out * b * math.sin(t)) for t in np.arange(10) * math.tau / 10 - math.pi / 2])
    m.shell(rings, (0, 0, 1, 1), "bone", cap0=True, cap1=True)
    for s in (-1, 1):
        e = c + down * 0.055 + np.array((s * 0.076, 0, 0)) + out * 0.052
        q = [m.vert(e + np.array((s * 0.010 * a, 0, 0)) + down * 0.032 * b + out * (0.016 - 0.026 * a)) for a, b in ((-1, 0), (0, 1), (1, 0), (0, -1))]
        m.face(q[::s], [(0.5, 0.5)] * 4, "dark")
        beam = [c + np.array(p) * (s, 1, 1) for p in ((0.05, -0.01, 0.06), (0.17, -0.05, 0.13), (0.34, -0.06, 0.26), (0.40, -0.02, 0.44), (0.34, 0.05, 0.60))]
        m.shell(tube(beam, [0.024, 0.024, 0.021, 0.015, 0.004], 5, ref=(0, 1, 0.1)), (0, 0, 1, 1), "bone")
        for at, tip in ((1, (0.18, 0.12, 0.26)), (2, (0.24, 0.03, 0.44)), (2, (0.50, 0.03, 0.34)), (3, (0.53, 0.02, 0.54))):
            tip = c + np.array(tip) * (s, 1, 1)
            m.shell(tube([beam[at], (beam[at] + tip) / 2 + (0, 0.015, -0.015), tip], [0.017, 0.013, 0.003], 4, ref=(0, 1, 0.1)), (0, 0, 1, 1), "bone")
        # Tua vải hai mặt.
        for k in range(2):
            x0, l = s * (0.045 + 0.045 * k), 0.42 + 0.10 * k
            pts = [(x0 - 0.026, 0.088, 1.36), (x0 + 0.026, 0.088, 1.36), (x0 + 0.024 + s * 0.02, 0.105, 1.36 - l), (x0 - 0.022 + s * 0.02, 0.100, 1.36 - l + 0.06)]
            for f in (1, -1):
                m.face([m.vert(p) for p in pts][::f], [(0.1, 1), (0.4, 1), (0.4, 0.1), (0.1, 0.2)][::f], "cloth")
    m.box((0, 0, 1.36), (0.20, 0.18, 0.05), "cloth", tile=0.5)
    finish("trophy", m, {"wood": sheet("wood", lambda u, v, w, h: planks(u, v, w, h, 97, 1, (0.30, 0.21, 0.135)), prefix="trophy_wood"), "carved": sheet("carved", carved, prefix="trophy_carved"), "bone": sheet("bone", old_bone, prefix="trophy_bone"),
                         "cloth": sheet("cloth", lambda u, v, w, h: (*cloth(w, h, (0.33, 0.085, 0.065), 99, 0.14), np.full((h, w), 0.95), np.zeros((h, w))), 64, prefix="trophy_cloth"),
                         "dark": sheet("dark", lambda u, v, w, h: (np.full((h, w, 3), 0.04), u * 0, u * 0 + 1, u * 0), 16, prefix="trophy_dark")}, ao=(0.25, 0.42), smooth=45)
    return S.export("trophy", tint=True)


def arrow():
    """Tên bay theo +Y Blender (-Z Godot), gốc ở đầu mũi sắt, dài 0,72 m."""
    S.reset()
    m = Mesh()
    y = lambda t, r, n=5: [(r * math.cos(a), -t, r * math.sin(a)) for a in np.arange(n) * math.tau / n]
    m.shell([y(0.055, 0.0062), y(0.70, 0.0056), y(0.72, 0.0070)], (0, 0, .5, 1), "arrow", cap1=True)
    head = [[(w, -t, 0), (0, -t, h), (-w, -t, 0), (0, -t, -h)] for t, w, h in ((0.0, 0.0005, 0.0005), (0.045, 0.0150, 0.0045), (0.062, 0.0080, 0.0070), (0.085, 0.0070, 0.0070))]
    m.shell(head, (.5, .5, 1, 1), "arrow")
    for i in range(3):
        a = math.tau * i / 3 + math.pi / 2
        d = np.array((math.cos(a), 0, math.sin(a)))
        q = [np.array((0, -t, 0)) + d * r for t, r in ((0.565, 0.004), (0.590, 0.026), (0.695, 0.030), (0.690, 0.004))]
        for f in (1, -1):
            m.face([m.vert(p) for p in q][::f], [(.52, .1), (.60, .45), (.95, .45), (.95, .1)][::f], "arrow")

    def paint(u, v, w, h):
        c, k, r, met = planks(u, v, w, h, 5, 1, (0.40, 0.29, 0.18))
        sc, sk, sr, sm = steel(w, h, 9)
        feather = tone((0.62, 0.58, 0.50), 0.55 + 0.6 * T.fbm_tile(w, h, 30, 6, 2, 11)) * np.where((v % 0.25 < 0.10)[..., None], 0.45, 1.0)
        iron = (u > 0.5) & (v > 0.5)
        c = np.where((u > 0.5)[..., None], np.where(iron[..., None], sc, feather), c)
        return c, np.where(iron, sk, k), np.where(iron, sr, 0.85), np.where(iron, sm, 0)
    finish("arrow", m, {"arrow": sheet("arrow", paint, prefix="arrow")}, ao=(0.03, 0.8), smooth=40, ground=None)
    return S.export("arrow", tint=True)


BUILD = {"arrow": arrow, "hearth": hearth, "shelter": shelter, "furs": furs, "table": table, "trophy": trophy}
