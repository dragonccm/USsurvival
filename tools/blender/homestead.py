"""Bộ mảnh dựng nhà dài Bắc Âu: mọi mảnh nằm chung homestead.glb (mỗi mảnh một node) để dùng chung texture.
Lưới 2 m, tường cao 2,4 m, nửa tường và một bậc mái 1,2 m. Gốc toạ độ khớp data/pieces/*.tres.
Chỗ hai mảnh chồng lên nhau được tính trước: cột tròn 7 cạnh lệch pha, mái lát theo mét, nên không nhấp nháy."""
import math
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
import props as P
from lib_mesh import Mesh
from lib_paint import cloth, fur, planks, steel, tone
from lib_rig import euler

H, HALF = 2.4, 1.2
STUD = 0.13          # bán kính cột đầu tường
VERGE = 0.22         # mái nhô khỏi mảnh hai bên, che bề dày tường hồi
EAVE = 0.42          # mép mái nhô ra khỏi tường
FLOOR_TOP = 0.02     # sàn nhô hơn mặt tường một chút, kẻo hai mặt trùng nhau


# --- Chất liệu -----------------------------------------------------------------------------
def thatch(u, v, w, h):
    """Rạ vàng xếp hai lớp mỗi mét, cọng rủ xuống theo dốc, rêu bám từng đám."""
    row = v * 2
    f = row - np.floor(row)
    straw = T.fbm_tile(w, h, 42, 5, 3, 201)
    broad = T.fbm_tile(w, h, 5, 4, 4, 203)
    c = T.ramp(straw * 0.75 + broad * 0.25, [(0.15, (0.235, 0.135, 0.045)), (0.5, (0.60, 0.40, 0.145)), (0.85, (0.90, 0.68, 0.30))])
    jag = 0.10 + 0.10 * T.fbm_tile(w, h, 30, 2, 2, 207)
    c = tone(c, 0.45 + 0.55 * T.step(0.0, jag, f))
    moss = T.step(0.56, 0.66, T.fbm_tile(w, h, 4, 4, 4, 211))
    c = T.mix(c, tone((0.30, 0.42, 0.11), 0.6 + 0.8 * straw), moss * 0.75)
    return c, straw * 2.2 + (1 - f) * 2.5, np.full((h, w), 0.95), np.zeros((h, w))


def painted(u, v, w, h):
    """Ván sơn son chạm nút bện mạ vàng: viền ấm trên cửa, nóc và đầu cột."""
    c, k, r, m = planks(u, v, w, h, 221, 1, (0.56, 0.135, 0.065))
    knot = np.maximum(C.braid(v - 0.25, (u - 0.5) * 0.5, 0.25, 0.115, 0.045), 0)
    rim = np.abs(np.abs(u - 0.5) - 0.42) < 0.035
    c = T.mix(c, tone((0.88, 0.62, 0.22), 0.75 + 0.5 * T.fbm_tile(w, h, 9, 9, 3, 223)), np.maximum(knot, rim) * 0.92)
    return c, k + knot * 2.5, r * 0.85, m


def runed(u, v, w, h):
    """Dải ván sẫm khắc rune sáng xanh: v chạy dọc dải."""
    c, k, r, m = planks(u, v, w, h, 231, 1, (0.21, 0.13, 0.085))
    cut = C.rune_line(v, (u - 0.5) * 0.5, 1.0, 0.24, 5, pitch=0.25, half=0.020)
    return T.mix(c, (0.10, 0.30, 0.34), cut), k - cut * 3, r, m, cut[..., None] * np.array((0.25, 0.85, 1.0))


def drystone(u, v, w, h):
    """Kè đá xếp khô: bốn hàng so le, mạch tối, rêu ở mạch."""
    rows, per = 4, 3
    warp = (T.fbm_tile(w, h, 6, 6, 3, 241) - 0.5) * 0.05
    y = (v + warp) * rows
    row = np.floor(y) % rows
    x = (u + warp) * per + row * 0.43
    i = np.floor(x) % per
    fx, fy = x - np.floor(x), y - np.floor(y)
    edge = np.minimum(np.minimum(fx, 1 - fx) * w / per, np.minimum(fy, 1 - fy) * h / rows)
    g = T.fbm_tile(w, h, 11, 11, 4, 243)
    shade = 0.72 + 0.5 * T._hash(i.astype(int), row.astype(int), i.astype(int) * 0, 9)
    c = tone(T.ramp(g, [(0.2, (0.27, 0.275, 0.31)), (0.6, (0.47, 0.455, 0.44)), (0.9, (0.66, 0.62, 0.55))]), shade)
    gap = 1 - T.step(0.8, 3.0, edge)
    c = T.mix(c, (0.10, 0.12, 0.075), gap * 0.9)
    c = T.mix(c, (0.26, 0.36, 0.12), T.step(0.56, 0.68, T.fbm_tile(w, h, 5, 5, 4, 247)) * 0.7)
    return c, g * 1.5 + T.step(0, 5, edge) * 4, np.full((h, w), 0.92), np.zeros((h, w))


def log_end(u, v, w, h):
    rad = np.hypot(u - 0.5, v - 0.5) * 2
    g = T.fbm_tile(w, h, 6, 6, 3, 251)
    ringed = 0.5 + 0.5 * np.sin(rad * 26 + g * 4)
    return tone((0.50, 0.335, 0.19), 0.72 + 0.28 * ringed + 0.2 * g), ringed, np.full((h, w), 0.9), np.zeros((h, w))


def pennant(u, v, w, h):
    """Cờ đỏ thêu cây Yggdrasil vàng, viền bện."""
    c, k = cloth(w, h, (0.62, 0.075, 0.055), 261, 0.12)
    tree = C.strokes(u, v, C.yggdrasil(0.5, 0.24, 0.62), 0.016)
    side = np.abs(np.abs(u - 0.5) - 0.44) < 0.022
    band = (np.abs(v - 0.94) < 0.018) | (np.abs(v - 0.13) < 0.018)
    gold = np.maximum(tree, np.maximum(side, band))
    c = T.mix(c, tone((0.95, 0.70, 0.26), 0.8 + 0.4 * T.fbm_tile(w, h, 20, 20, 2, 263)), gold)
    return c, k + gold * 2, np.full((h, w), 0.92), np.zeros((h, w))


def materials():
    flat = lambda *a, **k: (lambda u, v, w, h: planks(u, v, w, h, *a, **k))
    pelt = lambda stops, seed: (lambda u, v, w, h: fur(u, v, w, h, seed, stops, 26, 9))
    paint = {
        "wood": flat(73, 1, (0.40, 0.25, 0.145)), "plank": flat(271, 5, (0.64, 0.42, 0.235)), "floor": flat(273, 4, (0.64, 0.45, 0.265)),
        "thatch": thatch, "carved": painted, "rune": runed, "stone": drystone, "end": log_end, "pennant": pennant,
        "bear": pelt(P.BEAR, 81), "sheep": pelt(P.SHEEP, 85), "iron": lambda u, v, w, h: steel(w, h, 283),
    }
    return {k: P.sheet(k, fn, 128, prefix="homestead_" + k) for k, fn in paint.items()}


# --- Khối dùng chung -----------------------------------------------------------------------
class Piece(Mesh):
    def __init__(self):
        super().__init__()
        self.flat_ao = []        # (đỉnh đầu, đỉnh cuối, độ sáng): chỗ mái chồng nhau phải sáng y như nhau

    def log(self, x, y, z0, z1, r, phase=0.0, n=7, mat="wood"):
        rings = [[(x + r * math.cos(phase + math.tau * i / n), y + r * math.sin(phase + math.tau * i / n), z) for i in range(n)] for z in (z0, z1)]
        ids = self.shell(rings, (0, z0 / 1.2, 1, z1 / 1.2), mat)
        for ring, flip in ((ids[1], False), (ids[0], True)):
            uv = [(0.5 + 0.4 * math.cos(math.tau * i / n), 0.5 + 0.4 * math.sin(math.tau * i / n)) for i in range(n)]
            self.face(ring[::-1] if flip else ring, uv[::-1] if flip else uv, "end")

    def studs(self, height):
        """Hai cột tròn ở đầu tường. Lệch pha 6,4 độ: tường nối thẳng hay vuông góc đều không có mặt trùng nhau."""
        self.log(-1, 0, 0, height, STUD, 0.0)
        self.log(1, 0, 0, height, STUD, math.radians(6.43))

    def boards(self, x0, x1, z0, z1, n, thick=0.09):
        """Ván đứng so le dày mỏng để tường có khối."""
        w = (x1 - x0) / n
        for i in range(n):
            self.box((x0 + w * (i + 0.5), 0, (z0 + z1) / 2), (w, thick - 0.026 * (i % 2), z1 - z0), "plank", tile=1.1)

    def quad(self, pts, uv, mat):
        self.face([self.vert(p) for p in pts], uv, mat)


def done(name, m, mats, ground=None, ao=(0.45, 0.45), smooth=32):
    ob = P.finish(name, m, mats, ao=ao, smooth=smooth, ground=ground)
    data = ob.data.color_attributes[0].data
    for a, b, k in m.flat_ao:
        for i in range(a, b):
            data[i].color = (k, k, k, 1)


# --- Nền -------------------------------------------------------------------------------------
def floor_boards(m):
    for i in range(4):
        m.box(((i - 1.5) * 0.5, 0, FLOOR_TOP - 0.04 - 0.004 * (i % 2)), (0.496, 2.0, 0.08), "floor", tile=1.0)


def foundation(mats):
    m = Piece()
    floor_boards(m)
    for s in (-1, 1):
        m.box((s * 0.9, 0, -0.13), (0.2, 2.0, 0.22), "wood", tile=1.2)
        m.box((0, s * 0.9, -0.13), (2.0, 0.198, 0.218), "wood", tile=1.2)
    rng = np.random.default_rng(17)
    levels = (-0.24, -0.9, -1.55, -2.3)
    for k in range(4):       # bốn mặt kè; góc đứng thẳng để nền cạnh nhau liền mặt
        turn = euler(z=90 * k)
        cols = np.linspace(-1, 1, 5)
        ids = [[m.vert(turn @ np.array((x, -1.0 + (rng.uniform(-0.05, 0.03) if abs(x) < 1 and i else 0), z))) for x in cols] for i, z in enumerate(levels)]
        for i in range(len(levels) - 1):
            for j in range(4):
                uv = [(cols[a], levels[b]) for a, b in ((j, i), (j, i + 1), (j + 1, i + 1), (j + 1, i))]
                m.face([ids[i][j], ids[i + 1][j], ids[i + 1][j + 1], ids[i][j + 1]], uv, "stone")
    done("foundation", m, mats)


def floor(mats):
    m = Piece()
    floor_boards(m)
    for y in (-0.62, 0.62):
        m.box((0, y, -0.12), (2.0, 0.14, 0.12), "wood", tile=1.2)
    done("floor", m, mats)


def stairs(mats):
    m = Piece()
    n, run = 6, 2.0 / 6
    for i in range(n):
        m.box((0, -1 + run * (i + 0.5), HALF / n * (i + 1) - 0.035), (1.72, run + 0.05, 0.07), "floor", tile=1.0)
        m.box((0, -1 + run * i + 0.03, HALF / n * (i + 0.5) - 0.02), (1.70, 0.03, HALF / n - 0.03), "plank", tile=1.0)
    for s in (-1, 1):
        P.between(m, (s * 0.90, -1.02, -0.02), (s * 0.90, 1.0, HALF - 0.06), 0.30, 0.12, "wood", (s, 0, 0), 1.2)
    done("stairs", m, mats, ao=(0.3, 0.45))


def fence(mats):
    m = Piece()
    for i in range(6):
        x, tall = -5 / 6 + i / 3, 1.12 + 0.07 * math.sin(i * 2.3)
        m.box((x, 0, (tall - 0.6) / 2), (0.20, 0.07, tall + 0.6), "plank", euler(y=1.6 * math.sin(i * 1.7)), 1.1)
        m.box((x, 0, tall + 0.08), (0.20, 0.07, 0.17), "wood", tile=1.1, taper=(0.12, 0.6))
    for z in (0.36, 0.86):
        m.box((0, 0.065, z), (2.0, 0.06, 0.11), "wood", euler(x=0), 1.2)
    done("fence", m, mats, ground=0.0)


# --- Tường -----------------------------------------------------------------------------------
def frame(m, height, sill=((-1, 1),)):
    m.studs(height)
    for a, b in sill:
        m.box(((a + b) / 2, 0, 0.09), (b - a, 0.20, 0.18), "wood", tile=1.2)
    m.box((0, 0, height - 0.085), (2.0, 0.20, 0.17), "wood", tile=1.2)


def wall(mats):
    m = Piece()
    frame(m, H)
    m.boards(-0.94, 0.94, 0.16, H - 0.14, 8)
    m.box((0, 0, 1.26), (1.9, 0.135, 0.15), "carved", tile=None)
    done("wall", m, mats)


def wall_half(mats):
    m = Piece()
    frame(m, HALF)
    m.boards(-0.94, 0.94, 0.16, HALF - 0.14, 8)
    done("wall_half", m, mats)


OPEN, LINTEL = 0.64, 2.08


def wall_door(mats):
    m = Piece()
    frame(m, H, ((-1, -OPEN), (OPEN, 1)))
    for s in (-1, 1):
        m.boards(*sorted((s * 0.94, s * 0.74)), 0.16, H - 0.14, 1)
        m.box((s * (OPEN + 0.08), 0, LINTEL / 2), (0.16, 0.24, LINTEL), "carved", tile=None)
    m.box((0, 0, LINTEL + 0.10), (2 * OPEN + 0.42, 0.25, 0.20), "rune", tile=None)
    done("wall_door", m, mats)


def door(mats):
    m = Piece()
    w = OPEN - 0.015
    for i in range(4):
        x = (i - 1.5) * w / 2
        m.box((x, 0, 1.045), (w / 2 - 0.006, 0.065, 2.05), "plank", tile=1.1)
    for z in (0.32, 1.72):
        m.box((0, 0, z), (2 * w - 0.02, 0.095, 0.13), "wood", tile=1.2)
        m.box((-0.10, 0, z), (2 * w - 0.25, 0.108, 0.045), "iron", tile=0.6)
    m.box((0, 0, 1.04), (0.30, 0.088, 0.62), "carved", tile=None)
    for s in (-1, 1):       # vòng kéo sắt
        n, c = 8, np.array((w - 0.16, s * 0.065, 1.04))
        for i in range(n):
            a, b = math.tau * i / n, math.tau * (i + 1) / n
            p = [c + np.array((math.cos(t) * r, 0, math.sin(t) * r)) for t, r in ((a, 0.075), (b, 0.075), (b, 0.050), (a, 0.050))]
            m.quad(p[::s], [(0, 0), (.2, 0), (.2, .2), (0, .2)][::s], "iron")
    done("door", m, mats, ao=(0.2, 0.55))


def wall_window(mats):
    m = Piece()
    frame(m, H)
    x, lo, hi = 0.46, 1.08, 1.84
    m.boards(-0.94, 0.94, 0.16, lo, 8)
    m.boards(-0.94, 0.94, hi, H - 0.14, 4)
    for s in (-1, 1):
        m.boards(*sorted((s * 0.94, s * x)), lo, hi, 2)
        m.box((s * x, 0, (lo + hi) / 2), (0.10, 0.17, hi - lo + 0.1), "carved", tile=None)
        m.box((s * 0.155, 0, (lo + hi) / 2), (0.045, 0.045, hi - lo), "wood", tile=1.2)
        # Cánh chớp mở áp vào tường phía ngoài.
        m.box((s * 0.735, 0.085, (lo + hi) / 2), (0.42, 0.05, hi - lo - 0.02), "carved", tile=None)
    for z in (lo, hi):
        m.box((0, 0, z), (2 * x + 0.24, 0.21, 0.10), "wood", tile=1.2)
    m.box((0, 0, (lo + hi) / 2), (2 * x, 0.05, 0.045), "wood", tile=1.2)
    done("wall_window", m, mats)


def gable(name, rise, mats):
    """Tam giác hồi: thấp ở x = -1, cao ở x = 1. Ván lấn 3 cm vào thân mái cho kín sáng."""
    m = Piece()
    line = lambda x: (x + 1) / 2 * rise
    m.log(1, 0, 0, rise - 0.22 * rise / HALF, STUD, math.radians(6.43))
    m.box((0.04, 0, 0.07), (1.92, 0.20, 0.14), "wood", tile=1.2)
    n = 8
    xs = np.linspace(-1, 1, n + 1)
    for i, (a, b) in enumerate(zip(xs, xs[1:])):
        t = 0.045 - 0.013 * (i % 2)
        za, zb = line(a) + 0.03, line(b) + 0.03
        for s in (-1, 1):
            pts = [(a, s * t, 0), (b, s * t, 0), (b, s * t, zb), (a, s * t, za)]
            uv = [(p[0] / 1.1, p[2] / 1.1) for p in pts]
            m.quad(pts[::-s], uv[::-s], "plank")
        if i:
            for s, q in ((-1, a), ):
                pts = [(q, -0.045, 0), (q, -0.045, za), (q, 0.045, za), (q, 0.045, 0)]
                m.quad(pts if i % 2 else pts[::-1], [(0, 0), (0, za), (.08, za), (.08, 0)][::1 if i % 2 else -1], "plank")
    d = np.array((2, 0, rise)) / math.hypot(2, rise)
    up = np.array((-d[2], 0, d[0]))
    a, b = np.array((-1, 0, 0)) + d * 0.22 - up * 0.075, np.array((1, 0, rise)) - d * 0.05 - up * 0.075
    P.between(m, a, b, 0.17, 0.135, "carved", (0, 1, 0), None)
    done(name, m, mats)


# --- Khung -----------------------------------------------------------------------------------
def post(mats):
    m = Piece()
    m.box((0, 0, H / 2), (0.28, 0.28, H), "wood", tile=1.2, ends="end")
    m.box((0, 0, 0.14), (0.36, 0.36, 0.28), "wood", tile=1.2, taper=(0.86, 0.86))
    m.box((0, 0, 1.50), (0.315, 0.315, 0.62), "rune", tile=None)
    m.box((0, 0, H - 0.17), (0.38, 0.38, 0.26), "carved", tile=0.5)
    done("post", m, mats)


def beam(mats):
    m = Piece()
    m.box((0, 0, -0.13), (2.0, 0.23, 0.24), "wood", tile=1.2, ends="end")
    m.box((0, 0, -0.13), (0.9, 0.255, 0.13), "carved", tile=None)
    done("beam", m, mats)


# --- Mái -------------------------------------------------------------------------------------
COLUMNS = (-1 - VERGE, -1 + VERGE, 0.0, 1 - VERGE, 1 + VERGE)       # đối xứng theo chu kỳ 2 m: hai mái kề nhau trùng khít


def slab(m, at, rows, mat, light, flip):
    """Tấm trải theo dốc: rows = [(s dọc dốc, độ nhô)], at(x, s, o) -> điểm."""
    first = len(m.verts)
    ids = [[m.vert(at(x, s, o)) for x in COLUMNS] for s, o in rows]
    for i in range(len(rows) - 1):
        for j in range(len(COLUMNS) - 1):
            f = [ids[i][j], ids[i][j + 1], ids[i + 1][j + 1], ids[i + 1][j]]
            drop = abs(rows[i][0] - rows[i + 1][0]) < 1e-4      # mặt đứng ở mép: lát theo độ nhô
            uv = [(COLUMNS[b], rows[a][1] if drop else rows[a][0]) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
            m.face(f[::-1] if flip else f, uv[::-1] if flip else uv, mat)
    m.flat_ao.append((first, len(m.verts), light))


def roof(name, rise, mats):
    m = Piece()
    L = math.hypot(2, rise)
    d, n = np.array((0, 2, rise)) / L, np.array((0, -rise, 2)) / L
    at = lambda x, s, o: np.array((x, -1, 0)) + d * s + n * o
    top = [(-EAVE, 0.17), (-EAVE * 0.4, 0.165), (L * 0.30, 0.135), (L * 0.68, 0.095), (L, 0.055)]
    slab(m, at, top, "thatch", 1.0, False)
    slab(m, at, [(-EAVE, 0.035), (-EAVE, 0.17)], "thatch", 0.62, False)
    slab(m, at, [(0, 0.035), (-EAVE, 0.035)], "thatch", 0.45, False)
    slab(m, at, [(0, 0.0), (0, 0.035)], "plank", 0.45, False)
    slab(m, at, [(0, 0.0), (L, 0.0)], "plank", 0.70, True)
    for s in (-1, 1):       # mép hồi: diềm sơn đỏ
        x = s * (1 + VERGE)
        for (s0, o0), (s1, o1) in zip(top, top[1:]):
            low = lambda q: 0.035 if q < 0 else 0.0
            pts = [at(x, s0, low(s0)), at(x, s1, low(s1)), at(x, s1, o1), at(x, s0, o0)]
            m.quad(pts[::s], [(0.02, s0), (0.02, s1), (0.98, s1), (0.98, s0)][::s], "carved")
        P.between(m, at(s * 0.5, 0.10, -0.055), at(s * 0.5, L - 0.04, -0.055), 0.12, 0.12, "wood", n, 1.2)
    done(name, m, mats, smooth=20)


def roof_ridge(mats):
    m = Piece()
    r, angles = 0.25, np.radians([-50, -12, 26, 64, 116, 154, 192, 230])
    first = len(m.verts)
    ids = [[m.vert((x, r * math.cos(a), 0.03 + r * math.sin(a))) for x in COLUMNS] for a in angles]
    for i in range(len(angles) - 1):
        for j in range(len(COLUMNS) - 1):
            uv = [(COLUMNS[b], a * 0.16) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
            m.face([ids[i][j], ids[i][j + 1], ids[i + 1][j + 1], ids[i + 1][j]][::-1], uv[::-1], "thatch")
    m.flat_ao.append((first, len(m.verts), 1.0))
    for s in (-1, 1):
        x = s * (1 + VERGE)
        loop = [(x, r * math.cos(a), 0.03 + r * math.sin(a)) for a in angles]
        m.quad(loop[::s], [(0.5 + p[1] * 1.6, 0.5 + p[2] * 1.6) for p in loop][::s], "end")
        for q in (-1, 1):   # kẹp nóc bắt chéo
            P.between(m, (s * 0.5 + 0.035 * q, -q * 0.34, -0.13), (s * 0.5 + 0.035 * q, q * 0.13, 0.46), 0.075, 0.06, "wood", (1, 0, 0), 1.2)
    m.box((0, 0, 0.29), (2.0, 0.09, 0.07), "carved", tile=0.5)
    m.box((0, 0, -0.20), (2.0, 0.15, 0.17), "wood", tile=1.2)
    done("roof_ridge", m, mats, smooth=45)


def dragon_head(mats):
    """Hai ván hồi bắt chéo trên nóc, ngọn thành đầu rồng; mặt hướng +Y ra ngoài hồi nhà."""
    m = Piece()
    y = VERGE + 0.055
    for s in (-1, 1):
        base = np.array((s * 0.30, y + 0.035 * s, 0.34))
        P.between(m, (-s * 0.62, y + 0.035 * s, -0.58), base, 0.24, 0.065, "carved", (0, 1, 0), None)
        P.dragon_head(m, base, (s * 0.92, 0, 0.39), (-s * 0.20, 0, 0.98), thick=0.10, size=1.05)
    m.box((0, y + 0.02, 0.0), (0.24, 0.17, 0.24), "rune", euler(y=45), None)
    done("dragon_head", m, {**mats, "bronze": mats["iron"]})


# --- Đồ trong nhà ----------------------------------------------------------------------------
def bed(mats):
    m = Piece()
    for x in (-0.56, 0.56):
        m.box((x, 0, 0.30), (0.09, 2.0, 0.26), "carved", tile=None)
        for y, tall in ((-1.0, 0.62), (1.0, 1.02)):
            m.box((x, y, tall / 2), (0.13, 0.13, tall), "wood", tile=1.2)
            m.box((x, y, tall + 0.06), (0.15, 0.15, 0.12), "carved", tile=0.4, taper=(0.4, 0.4))
    m.box((0, 1.0, 0.62), (1.06, 0.07, 0.62), "plank", tile=1.1)
    m.box((0, 1.0, 0.95), (1.06, 0.095, 0.14), "rune", tile=None)
    m.box((0, -1.0, 0.36), (1.06, 0.07, 0.32), "plank", tile=1.1)
    m.box((0, 0, 0.33), (1.06, 1.96, 0.14), "floor", tile=1.0)
    rng = np.random.default_rng(3)
    blob = lambda rx, ry, n, cy: [(rx * abs(math.cos(a)) ** 0.4 * np.sign(math.cos(a)) * k, cy + ry * abs(math.sin(a)) ** 0.4 * np.sign(math.sin(a)) * k)
                                  for a, k in ((math.tau * i / n, 1 - 0.05 * (-1) ** i * rng.uniform(0.3, 1)) for i in range(n))]
    P.pelt(m, blob(0.52, 0.96, 16, 0.0), 0.415, "sheep", 0.06, 1.0)
    P.pelt(m, blob(0.63, 0.66, 16, -0.26), 0.455, "bear", 0.09, 1.0)
    m.box((0, 0.72, 0.53), (0.86, 0.34, 0.15), "sheep", tile=0.8, taper=(0.86, 0.7))
    done("bed", m, mats, ground=0.0, ao=(0.25, 0.45), smooth=60)


def table(mats):
    m = Piece()
    for i in range(4):
        m.box((0, (i - 1.5) * 0.215, 0.76), (1.84 + 0.04 * (i % 2), 0.208, 0.06), "floor", tile=1.0)
    for x in (-0.66, 0.66):
        m.box((x, 0, 0.69), (0.12, 0.80, 0.08), "carved", tile=None)
        for s in (-1, 1):
            P.between(m, (x + 0.03 * s, s * 0.38, 0), (x + 0.03 * s, -s * 0.24, 0.66), 0.12, 0.058, "wood", (1, 0, 0), 1.2)
    m.box((0, 0, 0.32), (1.46, 0.07, 0.10), "wood", tile=1.2)
    turned = lambda x, y, prof, mat, n=8: m.shell([[(x + r * math.cos(a), y + r * math.sin(a), 0.79 + z) for a in np.arange(n) * math.tau / n] for z, r in prof], (0, 0, 1, .5), mat)
    turned(0.36, 0.14, ((0, 0.055), (0.03, 0.10), (0.07, 0.12), (0.071, 0.10), (0.03, 0.06), (0.022, 0.002)), "wood")
    turned(-0.24, -0.15, ((0, 0.048), (0.12, 0.046), (0.121, 0.037), (0.09, 0.002)), "end")
    turned(-0.52, 0.12, ((0, 0.065), (0.014, 0.062), (0.016, 0.022), (0.17, 0.020), (0.172, 0.002)), "iron", 6)
    done("table", m, mats, ground=0.0, ao=(0.35, 0.42))


def bench(mats):
    m = Piece()
    for s in (-1, 1):
        m.box((0, s * 0.10, 0.45), (1.80, 0.19, 0.06), "floor", tile=1.0)
        m.box((s * 0.70, 0, 0.21), (0.09, 0.36, 0.42), "carved", tile=None, taper=(1, 0.8))
    m.box((0, 0, 0.27), (1.36, 0.05, 0.10), "wood", tile=1.2)
    done("bench", m, mats, ground=0.0, ao=(0.3, 0.42))


def torch(mats):
    """Đuốc đứng: chân ba chạc, cột, giỏ sắt. Lửa cháy ở cao 1,62 m."""
    m = Piece()
    m.box((0, 0, 0.78), (0.085, 0.085, 1.40), "wood", tile=1.0)
    m.box((0, 0, 1.02), (0.11, 0.11, 0.30), "carved", tile=None)
    for i in range(3):
        a = math.tau * i / 3
        out = np.array((math.cos(a), math.sin(a), 0))
        P.between(m, out * 0.30, (0, 0, 0.46), 0.06, 0.055, "wood", (0, 0, 1), 1.0)
    ring = lambda z, r: [(r * math.cos(t), r * math.sin(t), z) for t in np.arange(7) * math.tau / 7]
    m.shell([ring(1.44, 0.045), ring(1.50, 0.12), ring(1.62, 0.15), ring(1.62, 0.125), ring(1.55, 0.002)], (0, 0, 1, 0.6), "iron")
    for i in range(5):
        a = math.tau * i / 5 + 0.3
        P.between(m, (math.cos(a) * 0.09, math.sin(a) * 0.09, 1.54), (-math.sin(a) * 0.05, math.cos(a) * 0.05, 1.74), 0.045, 0.04, "end", (0, 0, 1), 0.5)
    done("torch", m, mats, ground=0.0, ao=(0.2, 0.5))


def banner(mats):
    """Cờ treo tường: gốc ở giữa cờ, lưng áp tường, mặt cờ hướng +Y."""
    m = Piece()
    m.box((0, 0.09, 0.86), (1.06, 0.055, 0.055), "wood", tile=1.0)
    for s in (-1, 1):
        m.box((s * 0.40, 0.045, 0.86), (0.05, 0.09, 0.05), "iron", tile=0.5)
        m.box((s * 0.55, 0.09, 0.86), (0.06, 0.09, 0.09), "carved", tile=0.3)
    cols, rows = np.linspace(-0.44, 0.44, 5), np.linspace(0.85, -0.72, 6)
    wave = lambda x, z: 0.10 + 0.03 * math.sin(x * 7 + z * 2.4) * (0.86 - z)
    for s, off in ((1, 0.004), (-1, -0.004)):
        ids = [[m.vert((x, wave(x, z) + off, z - (0.20 * (1 - abs(x) / 0.44) if z < -0.7 else 0))) for x in cols] for z in rows]
        for i in range(len(rows) - 1):
            for j in range(4):
                q = ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))
                uv = [(b / 4, 1 - a / 5.6) for a, b in q]
                m.face([ids[a][b] for a, b in q][::s], uv[::s], "pennant")
    done("banner", m, mats, ao=(0.15, 0.6), smooth=60)

def workbench(mats):
    """Bàn thợ: mặt dày, giàn dụng cụ sau lưng, cưa và búa treo sẵn."""
    m = Piece()
    for i in range(4):
        m.box((0, (i - 1.5) * 0.19, 0.92), (1.84 + 0.03 * (i % 2), 0.188, 0.07), "floor", tile=1.0)
    for x in (-0.76, 0.76):
        for y in (-0.28, 0.28):
            m.box((x, y, 0.45), (0.11, 0.11, 0.90), "wood", tile=1.2)
        m.box((x, 0, 0.22), (0.09, 0.64, 0.08), "wood", tile=1.2)
    m.box((0, 0, 0.24), (1.50, 0.07, 0.10), "wood", tile=1.2)
    for x in (-0.66, 0.66):
        m.box((x, -0.30, 1.28), (0.08, 0.08, 0.66), "carved", tile=None)
    m.box((0, -0.30, 1.58), (1.42, 0.07, 0.08), "wood", tile=1.1)
    m.box((-0.30, -0.34, 1.30), (0.86, 0.035, 0.16), "iron", tile=0.6)
    m.box((-0.14, -0.40, 1.35), (0.20, 0.06, 0.09), "carved", tile=None)
    m.box((0.42, -0.34, 1.28), (0.07, 0.07, 0.46), "end", tile=0.6)
    m.box((0.42, -0.34, 1.49), (0.24, 0.13, 0.12), "carved", tile=None)
    m.box((0.30, 0.08, 0.99), (0.26, 0.16, 0.09), "iron", tile=0.5)
    done("workbench", m, mats, ground=0.0, ao=(0.30, 0.42))


def forge(mats):
    """Lò rèn đá: bụng mở phía trước để lộ than, ống khói thấp sau, ống thổi bên trái."""
    m = Piece()
    m.box((0, -0.02, 0.27), (1.40, 1.15, 0.54), "stone", tile=1.0)
    m.box((0, -0.44, 0.80), (1.40, 0.32, 0.54), "stone", tile=1.0)
    for x in (-0.62, 0.62):
        m.box((x, 0.10, 0.80), (0.16, 0.90, 0.54), "stone", tile=1.0)
    m.box((0, -0.10, 1.25), (1.46, 0.86, 0.34), "stone", tile=1.0)
    m.box((0, -0.34, 1.72), (0.72, 0.40, 0.60), "stone", tile=1.0)
    m.box((0, -0.34, 2.04), (0.86, 0.50, 0.10), "iron", tile=0.5)
    m.box((-0.95, 0.10, 0.46), (0.32, 0.58, 0.16), "sheep", tile=0.8)
    m.box((-0.95, 0.42, 0.50), (0.10, 0.50, 0.10), "wood", tile=1.0)
    m.box((-0.95, 0.10, 0.78), (0.05, 0.40, 0.63), "wood", tile=1.1)
    done("forge", m, mats, ground=0.0, ao=(0.28, 0.44))


def tannery(mats):
    """Giá thuộc da: khung gỗ chăng tấm da bò còn ẩm, dây buộc bốn góc."""
    m = Piece()
    for x in (-0.74, 0.74):
        for y in (-0.16, 0.16):
            m.box((x, y, 0.84), (0.10, 0.10, 1.68), "wood", tile=1.2)
        m.box((x, 0, 1.64), (0.10, 0.46, 0.10), "plank", tile=1.1)
    m.box((0, 0, 1.62), (1.62, 0.12, 0.12), "floor", tile=1.0)
    m.box((0, 0, 0.36), (1.50, 0.10, 0.10), "wood", tile=1.2)
    cols = np.linspace(-0.58, 0.58, 7)
    rows = [(0.40, 0.44), (0.56, 0.64), (0.82, 0.70), (1.08, 0.68), (1.32, 0.54), (1.46, 0.30)]
    for flip in (False, True):
        pts = [[(x * (w / 0.70), -0.02 + 0.05 * math.sin(z * 3.1 + x * 2.0) + 0.004 * flip, z) for x in cols] for z, w in rows]
        m.loft(pts, (0, 0, 1, 0.6), "bear", close=False, flip=flip)
    for x in (-0.52, 0.52):
        for z in (0.44, 1.41):
            m.box((x, 0.0, z), (0.07, 0.07, 0.20), "carved", tile=None, turn=euler(z=45))
    done("tannery", m, mats, ground=0.0, ao=(0.28, 0.45))


def cauldron(mats):
    """Vạc gang treo trên giá ba chân, miệng mở để thấy ánh nước thuốc bên trong."""
    m = Piece()
    apex = np.array((0.0, 0.0, 1.56))
    for i in range(3):
        a = math.tau * i / 3 + 0.4
        foot = np.array((math.cos(a) * 0.50, math.sin(a) * 0.50, 0.02))
        P.between(m, foot, apex, 0.055, 0.045, "wood", (0, 0, 1), 1.1)
    ring = lambda z, r: [(r * math.cos(t), r * math.sin(t), z) for t in np.arange(10) * math.tau / 10]
    m.shell([ring(0.94, 0.36), ring(0.92, 0.42), ring(0.94, 0.44), ring(0.86, 0.42)], (0, 0, 1, .5), "iron")
    profile = ((0.50, 0.14), (0.55, 0.28), (0.68, 0.37), (0.82, 0.40), (0.92, 0.37), (0.96, 0.40))
    m.shell([[(r * math.cos(t), r * math.sin(t), z) for t in np.arange(12) * math.tau / 12] for z, r in profile], (0, 0, 1, .5), "iron", cap0=True)
    for x in (-0.42, 0.42):
        m.box((x, 0, 0.95), (0.08, 0.12, 0.08), "iron", tile=0.4)
    m.box((0, 0, 1.54), (0.12, 0.12, 0.08), "carved", tile=None)
    m.box((0, 0, 1.16), (0.05, 0.05, 0.68), "iron", tile=0.4)
    done("cauldron", m, mats, ground=0.0, ao=(0.26, 0.45))


def homestead():
    S.reset()
    mats = materials()
    for make in (foundation, floor, stairs, fence, wall, wall_half, wall_door, door, wall_window, post, beam, roof_ridge, dragon_head, bed, table, bench, torch, banner, workbench, forge, tannery, cauldron):
        make(mats)
    gable("gable_low", HALF, mats)
    gable("gable_steep", H, mats)
    roof("roof_low", HALF, mats)
    roof("roof_steep", H, mats)
    return S.export("homestead", tint=True, import_params=S.FOLIAGE_IMPORT)


BUILD = {"homestead": homestead}
