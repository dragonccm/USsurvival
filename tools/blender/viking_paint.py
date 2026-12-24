"""Màu của nhân vật chính. recolor(): nhuộm lại texture của Quaternius thành len chàm, da thuộc, đồng, tóc đỏ vàng, hoạ tiết vẽ theo vị trí 3D trên thế chữ T.
gear_maps(): atlas 512 của đồ tự dựng (áo choàng, lông, vạt áo, mũ). Không có màu xám thuần: thép ngả lam, bóng ngả tím."""
import math
import numpy as np
import lib_carve as C
import lib_tex as T
import viking_body as V
from lib_paint import Atlas, tone

DENSITY = {"skin": 1.35, "eye": 2.4, "brow": 1.0, "beard": 1.15, "hair": 0.62, "tunic": 1.05, "trousers": 0.75, "boots": 0.95, "sleeve": 0.8, "bracer": 1.0}

WOOL = [(0.0, (0.024, 0.045, 0.110)), (0.45, (0.052, 0.125, 0.275)), (0.8, (0.098, 0.225, 0.415)), (1.0, (0.200, 0.375, 0.545))]
MADDER = [(0.0, (0.120, 0.022, 0.030)), (0.45, (0.330, 0.060, 0.055)), (0.8, (0.510, 0.120, 0.080)), (1.0, (0.660, 0.230, 0.120))]
LEATHER = [(0.0, (0.060, 0.030, 0.024)), (0.4, (0.190, 0.098, 0.058)), (0.75, (0.360, 0.200, 0.110)), (1.0, (0.560, 0.350, 0.190))]
TROUSER = [(0.0, (0.095, 0.060, 0.070)), (0.45, (0.270, 0.175, 0.150)), (0.8, (0.430, 0.295, 0.220)), (1.0, (0.560, 0.410, 0.300))]
GOLD = [(0.0, (0.190, 0.095, 0.035)), (0.4, (0.520, 0.320, 0.110)), (0.75, (0.840, 0.600, 0.230)), (1.0, (1.000, 0.860, 0.500))]
LINEN = [(0.0, (0.130, 0.085, 0.070)), (0.45, (0.360, 0.270, 0.190)), (0.8, (0.560, 0.445, 0.310)), (1.0, (0.720, 0.600, 0.430))]
HAIR = [(0.0, (0.150, 0.055, 0.030)), (0.3, (0.355, 0.150, 0.062)), (0.6, (0.600, 0.310, 0.125)), (0.85, (0.800, 0.505, 0.225)), (1.0, (0.940, 0.720, 0.400))]
STEEL = [(0.0, (0.110, 0.115, 0.155)), (0.5, (0.345, 0.375, 0.430)), (1.0, (0.720, 0.750, 0.780))]


def level(x, on, lo=3, hi=97):
    """Kéo giãn độ sáng của vùng on về 0..1."""
    if not on.any():
        return x * 0
    a, b = np.percentile(x[on], (lo, hi))
    return np.clip((x - a) / max(b - a, 1e-3), 0, 1)


def tablet(along, across, pitch):
    """Dải dệt thẻ: across 0..1 ngang dải. Trả về mặt nạ chỉ vàng."""
    z = np.abs((along / pitch) % 1 - 0.5) * 2
    d = np.abs(across - 0.5) * 2
    return (np.abs(d - z) < 0.26) | (d > 0.80) | ((z > 0.80) & (d < 0.22))


def recolor(look, col, orm, pos, nrm, on):
    """Trả về (màu, nhám, kim loại, độ cao) cho cả ảnh; chỉ vùng on được dùng."""
    lum = col @ (0.35, 0.50, 0.15)
    x, y, z = np.abs(pos[..., 0]), pos[..., 1], pos[..., 2]
    r, m = orm[..., 1].copy(), orm[..., 2].copy()
    g = T.fbm(pos, 9.0, 3, 5)
    fine = T.noise3(pos, 170.0, 9)
    h = np.zeros_like(lum)
    metal = m > 0.45
    if look == "skin":
        t = np.clip(col / np.maximum(lum[..., None], 1e-3), 0, 2)
        ruddy = T.step(1.16, 1.42, t[..., 0])                        # má, mũi, khớp ngón
        c = T.ramp(level(lum, on, 1, 99), [(0.0, (0.300, 0.125, 0.095)), (0.35, (0.590, 0.330, 0.235)), (0.7, (0.800, 0.540, 0.390)), (1.0, (0.950, 0.735, 0.565))])
        c = T.mix(c, (0.780, 0.360, 0.270), ruddy * 0.45)
        lip = (z > 1.638) & (z < 1.668) & (x < 0.032) & (y > 0.115) & (col[..., 0] - col[..., 1] > 0.17)
        c = T.mix(c, (0.560, 0.215, 0.185), lip * 0.55)
        # Chân râu và chân tóc cùng màu tóc, để không hở da đầu trắng.
        scalp = T.step(1.795, 1.812, z) + T.step(0.055, 0.030, y) * T.step(1.66, 1.70, z)
        c = T.mix(c, (0.420, 0.170, 0.060), np.clip(scalp, 0, 1) * 0.85)
        stub = T.step(1.660, 1.625, z) * T.step(1.555, 1.590, z) * T.step(0.02, 0.05, y)
        c = T.mix(c, (0.520, 0.250, 0.110), stub * 0.55)
        # Một vệt sơn chiến chàm dọc qua mắt trái.
        war = (np.abs(pos[..., 0] + 0.033 + 0.003 * np.sin(z * 260)) < 0.0062) & (z > 1.665) & (z < 1.775) & (y > 0.05) & (g > 0.30)
        c = T.mix(c, (0.070, 0.190, 0.400), war * 0.80)
        return tone(c, 0.94 + 0.12 * fine), np.clip(r * 0.9, 0.42, 0.75), m * 0, h
    if look == "eye":
        white = (col.min(-1) > 0.45)
        iris = T.ramp(level(lum, on & ~white), [(0, (0.010, 0.020, 0.050)), (0.4, (0.045, 0.260, 0.480)), (1, (0.350, 0.800, 0.950))])
        return np.where(white[..., None], tone((0.93, 0.90, 0.86), 0.5 + 0.55 * lum), iris), r * 0 + 0.18, m * 0, h
    if look in ("hair", "beard", "brow"):
        t = level(lum, on, 2, 98)
        strand = T.noise3(pos * (260, 260, 14), 1.0, 21)
        c = T.ramp(np.clip(t * 0.72 + strand * 0.34 - 0.03 - (0.25 if look == "brow" else 0), 0, 1), HAIR)
        return c, r * 0 + 0.78, m * 0, strand * 0.9
    if look == "sleeve":
        cloth = col[..., 1] > col[..., 0]
        t = level(lum, on & cloth)
        a = (x - 0.24) / 0.38
        c = T.ramp(np.clip(0.16 + t * 0.55 + g * 0.35 + (fine - 0.5) * 0.12, 0, 1), MADDER)
        rib = np.abs((a * 26) % 1 - 0.5) < 0.12
        return tone(c, 1 - 0.18 * rib), r * 0 + 0.90, m * 0, fine * 0.7 - rib * 0.8
    if look == "bracer":
        c = T.ramp(np.clip(level(lum, on & ~metal) * 0.85 + g * 0.22 - 0.05, 0, 1), LEATHER)
        c = np.where(metal[..., None], T.ramp(level(lum, on & metal), GOLD), c)
        return c, np.where(metal, 0.34, np.clip(r, 0.5, 0.8)), np.where(metal, 0.85, 0), (fine - 0.5) * 0.5 * ~metal
    if look == "trousers":
        t = level(lum, on)
        weave = np.sin((z + x * 0.25) * 520) * 0.5
        c = T.ramp(np.clip(0.10 + t * 0.60 + g * 0.30 + weave * 0.05, 0, 1), TROUSER)
        return c, r * 0 + 0.92, m * 0, fine * 0.6
    if look == "boots":
        shaft = (z < 0.392) & (z > 0.112) & (lum > 0.13) & ~metal
        t = level(lum, on & ~metal)
        c = T.ramp(np.clip(t * 0.80 + g * 0.25, 0, 1), LEATHER)
        cuff = (z > 0.385) & ~metal
        hairy = T.noise3(pos * (190, 190, 26), 1.0, 31)
        c = np.where(cuff[..., None], T.ramp(np.clip(hairy * 0.75 + g * 0.35, 0, 1), FUR_RAMP), c)
        # Xà cạp len quấn chéo thay cho ống vải vàng của gói.
        turn = np.arctan2(pos[..., 0] - 0.119 * np.sign(pos[..., 0]), y + 0.03) / (2 * math.pi) * np.sign(pos[..., 0])
        band = ((z / 0.043) + turn) % 1
        edge = T.step(0, 0.20, band) * T.step(1.0, 0.86, band)
        wrap = T.ramp(np.clip(0.12 + edge * 0.45 + g * 0.35 + (fine - 0.5) * 0.18, 0, 1), LINEN)
        c = np.where(shaft[..., None], wrap, c)
        c = np.where(metal[..., None], T.ramp(level(lum, on & metal), GOLD), c)
        return c, np.where(shaft | cuff, 0.93, np.where(metal, 0.35, 0.66)), np.where(metal, 0.85, 0), np.where(shaft, edge * 1.6, hairy * 1.5 * cuff)
    # Áo chùng: vải kem -> len chàm; viền da sẫm -> dải dệt thẻ vàng trên nền đỏ; khoá -> đồng.
    wool = (lum > 0.36) & ~metal
    t = level(lum, on & wool)
    c = T.ramp(np.clip(0.14 + t * 0.50 + g * 0.36 + (fine - 0.5) * 0.14, 0, 1), WOOL)
    belt = (z > 1.045) & (z < 1.118) & ~metal
    dark = ~wool & ~metal
    lt = T.ramp(np.clip(level(lum, on & dark) * 0.9 + g * 0.2, 0, 1), LEATHER)
    c = np.where((dark | belt)[..., None], lt, c)
    # Đai tay áo và cổ áo.
    a = (x - 0.300) / 0.040
    around = np.arctan2(z - 1.485, y + 0.029) * 0.085
    cuff = (a > 0) & (a < 1)
    th = tablet(around, a, 0.030)
    cc = np.where(th[..., None], T.ramp(0.55 + 0.45 * fine, GOLD), T.ramp(0.35 + 0.3 * fine, MADDER))
    front = (x < 0.034) & (y > 0.05) & (z > 1.125) & ~metal
    ft = tablet(z, (pos[..., 0] + 0.034) / 0.068, 0.034)
    fc = np.where(ft[..., None], T.ramp(0.50 + 0.45 * fine, GOLD), T.ramp(0.32 + 0.3 * fine, MADDER))
    c = np.where(front[..., None], fc, np.where(cuff[..., None], cc, c))
    c = np.where(metal[..., None], T.ramp(level(lum, on & metal), GOLD), c)
    thread = (cuff & th) | (front & ft)
    return c, np.where(metal, 0.32, np.where(thread, 0.45, np.where(wool, 0.90, 0.66))), np.where(metal, 0.85, np.where(thread, 0.35, 0)), (fine * 0.6 + thread * 0.8) * ~metal


FUR_RAMP = [(0.05, (0.090, 0.050, 0.045)), (0.38, (0.270, 0.170, 0.120)), (0.68, (0.540, 0.390, 0.270)), (1.0, (0.880, 0.750, 0.570))]


# --- Đồ tự dựng ---------------------------------------------------------------------------

def woven(w, h, stops, seed, shade=0.0):
    g = T.fbm_tile(w, h, 6, 7, 4, seed)
    y, x = np.mgrid[0:h, 0:w]
    thread = T._hash(x // 1, y // 2, x * 0, seed) * 0.6 + ((x + y) % 2) * 0.4      # sợi len to nhỏ không đều
    return T.ramp(np.clip(0.10 + 0.62 * g + 0.13 * thread + shade, 0, 1), stops), g * 0.8 + thread * 0.7


def paint_fur(u, v, w, h):
    """Hai lớp lông; mỗi lớp từ v = 0 (ngọn sáng) lên 1 (gốc tối)."""
    k = (v * 2) % 1
    warp = T.fbm_tile(w, h, 10, 6, 3, 71)
    y, x = np.mgrid[0:h, 0:w]
    p = np.stack([(x + warp * 16) / w * 40, y / h * 7.0, np.zeros((h, w))], -1)
    s = T.noise3(p, 1.0, 73, (40, 7, 0)) * 0.60 + T.noise3(p * [2.5, 1.6, 1], 1.0, 74, (100, 11, 0)) * 0.40
    t = np.clip(s * 0.95 + 0.42 * (1 - k) - 0.20 + 0.25 * (T.fbm_tile(w, h, 5, 4, 3, 75) - 0.5), 0, 1)
    return T.ramp(t, FUR_RAMP), s * 3.2, np.full((h, w), 0.95), np.zeros((h, w))


def paint_cape(u, v, w, h):
    fold = np.cos((u * 2 - 1) * math.pi * 3)
    c, k = woven(w, h, MADDER, 91, 0)
    c = tone(c, (0.88 + 0.16 * fold) * (0.80 + 0.26 * v))
    X, Y = u * 0.70, v * 0.88                              # mét
    e = np.minimum(np.minimum(X, 0.70 - X), Y)
    band = (e > 0.016) & (e < 0.082)
    along = np.where(Y < np.minimum(X, 0.70 - X), X - 0.35, Y)
    t = (e - 0.016) / 0.066
    knot = C.braid(along, (t - 0.5) * 0.066, 0.100, 0.0155, 0.0085)
    n = T.fbm_tile(w, h, 12, 14, 3, 92)
    thread = band & ((knot > 0.42) | (t < 0.10) | (t > 0.90))
    c = np.where(band[..., None], T.ramp(0.10 + 0.35 * n, WOOL), c)
    # Quạ của Odin thêu mờ giữa lưng: cây Yggdrasil chỉ vàng.
    tree = C.strokes(X, Y, C.yggdrasil(0.35, 0.30, 0.40), 0.0042) > 0.5
    thread = thread | tree
    c = np.where(thread[..., None], T.ramp(np.clip(0.42 + 0.55 * n + 0.10 * fold, 0, 1), GOLD), c)
    mud = T.step(0.16, 0.0, v) * T.fbm_tile(w, h, 8, 8, 4, 94)
    return T.mix(c, (0.150, 0.080, 0.070), mud * 0.6), k + fold * 0.6 + thread * 1.6, np.where(thread, 0.42, 0.92), thread * 0.45


def paint_lining(u, v, w, h):
    c, k = woven(w, h, MADDER, 97, -0.14)
    return tone(c, 0.75), k, np.full((h, w), 0.95), np.zeros((h, w))


def paint_skirt(u, v, w, h):
    c, k = woven(w, h, WOOL, 5)
    fold = np.cos(u * 8 * math.pi)
    c = tone(c, 0.90 + 0.14 * fold)
    a = (v - 0.045) / 0.165
    band = (a > 0) & (a < 1)
    knot = C.braid(u * 0.90 - 0.45, (a - 0.5) * 0.070, 0.090, 0.0165, 0.0085) > 0.42
    n = T.fbm_tile(w, h, 14, 9, 2, 6)
    thread = band & (knot | (a < 0.12) | (a > 0.88)) | (np.abs(v - 0.245) < 0.008)
    c = np.where(band[..., None], T.ramp(0.22 + 0.4 * n, MADDER), c)
    c = np.where(thread[..., None], T.ramp(0.42 + 0.55 * n, GOLD), c)
    return c, k + thread * 1.4 + fold * 0.4, np.where(thread, 0.42, 0.92), thread * 0.45


def paint_helm(u, v, w, h):
    a, g = T.fbm_tile(w, h, 9, 6, 4, 81), T.fbm_tile(w, h, 9, 9, 3, 83)
    c, k, r, m = T.ramp(np.clip(a * 1.1 - 0.05, 0, 1), STEEL), a * 1.2, 0.36 + 0.2 * a, np.full((h, w), 0.80)
    hammer = np.hypot(((u * 22 + (np.floor(v * 14) % 2) * 0.5) % 1 - 0.5), (v * 14) % 1 - 0.5)
    c, k = tone(c, 0.90 + 0.18 * T.step(0.5, 0.1, hammer)), k - T.step(0.5, 0.1, hammer) * 0.8
    band = v < 0.29
    b = T.ramp(np.clip(0.30 + 0.55 * g, 0, 1), GOLD)
    rune = C.rune_line(u * 0.36, (v - 0.150) * 0.12, 0.36, 0.0175, 7, pitch=0.0190, half=0.0014)
    lip = band & ((v < 0.045) | (v > 0.245))
    b = tone(b, 1 - 0.72 * rune + 0.12 * lip)
    rivet = np.hypot(((u * 14) % 1 - 0.5) * 0.026, (v - 0.36) * 0.12) < 0.0036
    c = np.where((band | rivet)[..., None], np.where(rivet[..., None], T.ramp(0.8 + 0.2 * g, GOLD), b), c)
    return c, k + band * 1.2 + lip * 1.2 - rune * band * 1.6 + rivet * 1.6, np.where(band | rivet, 0.34, r), np.where(band | rivet, 0.85, m)


def paint_feather(u, v, w, h):
    """Lông cánh dát đồng: sống giữa mỗi mặt, tia lông chéo."""
    s = np.abs((u * 2) % 1 - 0.5) * 2
    barb = ((v * 26 + s * 3.0) % 1)
    g = T.fbm_tile(w, h, 6, 8, 3, 111)
    t = np.clip(0.28 + 0.34 * T.step(0.1, 0.8, barb) + 0.35 * g + 0.20 * v, 0, 1)
    c = T.ramp(t, GOLD)
    spine = s < 0.13
    return np.where(spine[..., None], T.ramp(0.88 + 0.1 * g, GOLD), c), barb * 1.4 + spine * 1.6, 0.34 + 0.12 * g, np.full((h, w), 0.85)


def paint_bronze(u, v, w, h):
    g = T.fbm_tile(w, h, 8, 5, 4, 113)
    verd = T.step(0.62, 0.74, T.fbm_tile(w, h, 5, 4, 4, 115))
    c = T.mix(T.ramp(np.clip(0.20 + 0.75 * g, 0, 1), GOLD), (0.130, 0.330, 0.290), verd * 0.45)
    return c, g * 1.2, 0.32 + 0.3 * verd, 0.86 - 0.4 * verd


def paint_braid(u, v, w, h):
    """Bím ba lọn: vân chữ V chạy dọc."""
    s = np.abs((u * 3) % 1 - 0.5) * 2
    k = (v * 11 + s * 0.9) % 1
    strand = T.fbm_tile(w, h, 40, 5, 2, 61)
    t = np.clip(0.18 + 0.62 * np.sin(k * math.pi) + 0.32 * strand - 0.05, 0, 1)
    return T.ramp(t, HAIR), t * 2.4, np.full((h, w), 0.55), np.zeros((h, w))


def paint_pouch(u, v, w, h):
    g = T.fbm_tile(w, h, 7, 7, 4, 121)
    flap = np.abs(v - 0.52) < 0.03
    stitch = (np.abs(v - 0.60) < 0.014) & ((u * 28) % 1 < 0.55)
    c = tone(T.ramp(np.clip(0.2 + 0.7 * g, 0, 1), LEATHER), 1 - 0.55 * flap)
    return np.where(stitch[..., None], np.array((0.70, 0.55, 0.34)), c), g - flap, np.full((h, w), 0.68), np.zeros((h, w))


def gear_maps(n=512):
    a = Atlas(n)
    for rect, fn in ((V.CAPE, paint_cape), (V.FUR, paint_fur), (V.SKIRT, paint_skirt), (V.HELM, paint_helm), (V.FEATHER, paint_feather), (V.BRONZE, paint_bronze), (V.BRAID, paint_braid), (V.LINING, paint_lining), (V.POUCH, paint_pouch)):
        a.put(rect, fn)
    return a.maps()
