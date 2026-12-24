"""Chất liệu vẽ tay dùng chung: vải, giáp xích, thép, gỗ, da, lông, và khung atlas nhiều ô."""
import math
import numpy as np
import lib_tex as T


class Atlas:
    """Atlas n x n texel gồm nhiều ô; mỗi ô vẽ độc lập trong toạ độ (u, v) của nó, v hướng lên."""

    def __init__(self, n=256):
        self.n = n
        self.col, self.h, self.emi = np.full((n, n, 3), 0.2), np.zeros((n, n)), np.zeros((n, n, 3))
        self.r, self.m = np.full((n, n), 0.85), np.zeros((n, n))

    def put(self, rect, fn):
        """fn(u, v, w, h) -> (màu, độ cao, nhám, kim loại[, phát sáng])."""
        (u0, v0, u1, v1), N = rect, self.n
        s = slice(round((1 - v1) * N), round((1 - v0) * N)), slice(round(u0 * N), round(u1 * N))
        h, w = s[0].stop - s[0].start, s[1].stop - s[1].start
        y, x = np.mgrid[0:h, 0:w] + 0.5
        out = fn(x / w, 1 - y / h, w, h)
        self.col[s], self.h[s], self.r[s], self.m[s] = out[:4]
        if len(out) > 4:
            self.emi[s] = out[4]

    def maps(self):
        orm = np.stack([np.ones_like(self.r), self.r, self.m], -1)
        return T.quantize(np.clip(self.col, 0, 1), 40), T.normal_map(self.h, 0.75), np.clip(orm, 0, 1)


def tone(c, k):
    return np.asarray(c) * np.asarray(k)[..., None]


def cloth(w, h, base, seed, weave=0.10):
    """Vải dệt thô: sợi ngang dọc và loang bẩn."""
    g = T.fbm_tile(w, h, 6, 6, 4, seed)
    y, x = np.mgrid[0:h, 0:w]
    t = ((x + y) % 3 == 0) * weave
    return tone(base, 0.72 + 0.56 * g - t), g * 0.8 - t * 3


def mail(u, v, w, h, seed):
    """Giáp xích: hàng vòng so le 4x4 texel."""
    y, x = np.mgrid[0:h, 0:w]
    row = y // 3
    k = ((x + (row % 2) * 2) % 4)
    lit = np.choose(k, [1.0, 0.72, 0.30, 0.62]) * np.choose(y % 3, [1.1, 0.85, 0.45])
    g = T.fbm_tile(w, h, 5, 5, 3, seed)
    return tone((0.52, 0.53, 0.56), 0.35 + 0.75 * lit * (0.7 + 0.5 * g)), lit * 1.8, 0.45 + 0.2 * g, 0.55 + 0.25 * lit


def steel(w, h, seed):
    a, b = T.fbm_tile(w, h, 9, 6, 4, seed), T.fbm_tile(w, h, 4, 3, 4, seed + 1)
    rust = T.step(0.55, 0.72, b)
    c = T.ramp(a, [(0.25, (0.27, 0.28, 0.30)), (0.75, (0.53, 0.54, 0.56))])
    return T.mix(c, (0.27, 0.165, 0.105), rust * 0.6), a * 1.5, 0.42 + 0.35 * rust, 0.80 - 0.5 * rust


def planks(u, v, w, h, seed, boards, base=(0.36, 0.26, 0.17), dark=0.45):
    """Ván dọc theo v: thớ gỗ, khe ván, mắt gỗ, mỗi tấm một sắc độ."""
    i = np.floor(u * boards)
    f = u * boards - i
    y, x = np.mgrid[0:h, 0:w]
    p = np.stack([u * boards * 7 + i * 3.7, v * 2.2 + i * 9.1, np.zeros_like(u)], -1)
    g = T.fbm(p, 1.0, 4, seed)
    grain = np.abs(((g * 5 + f * 1.5) % 1) - 0.5) * 2
    shade = 0.78 + 0.35 * T._hash(i.astype(int), i.astype(int) * 7, i.astype(int) * 0, seed)
    c = tone(T.ramp(grain * 0.6 + g * 0.4, [(0.1, np.array(base) * dark), (0.55, base), (1.0, np.array(base) * 1.45)]), shade)
    gap = np.minimum(f, 1 - f) * w / boards < 0.75
    return tone(c, 1 - 0.75 * gap), grain * 0.9 - gap * 2.5, np.full(u.shape, 0.82), np.zeros(u.shape)


def leather(u, v, w, h, seed, base=(0.235, 0.150, 0.100)):
    g = T.fbm_tile(w, h, 7, 7, 4, seed)
    return tone(base, 0.62 + 0.72 * g), g, np.full((h, w), 0.68), np.zeros((h, w))


def fur(u, v, w, h, seed, stops, strands=34, rows=6):
    """Lông thú xếp lọn; v = 0 là ngọn sáng."""
    warp = T.fbm_tile(w, h, 10, 6, 3, seed)
    y, x = np.mgrid[0:h, 0:w]
    p = np.stack([(x + warp * 9) / w * strands, y / h * rows, np.zeros((h, w))], -1)
    s = T.noise3(p, 1.0, seed + 2, (strands, rows, 0)) * 0.65 + T.noise3(p * [2, 1.5, 1], 1.0, seed + 3, (strands * 2, int(rows * 1.5), 0)) * 0.35
    return T.ramp(np.clip(s + 0.12 * (0.5 - v), 0, 1), stops), s * 3.0, np.full((h, w), 0.96), np.zeros((h, w))


def rusted_mail(u, v, w, h, seed, wear=0.45):
    """Giáp xích gỉ nâu; trả thêm mặt nạ chỗ đã mục rách."""
    c, k, r, m = mail(u, v, w, h, seed)
    b = T.fbm_tile(w, h, 6, 6, 4, seed + 5)
    rust = T.step(0.35, 0.62, b)
    c = T.mix(tone(c, 0.75), tone((0.30, 0.155, 0.085), 0.35 + 1.1 * c.mean(-1) * 1.6), rust * 0.85)
    hole = T.fbm_tile(w, h, 5, 5, 4, seed + 11) > 1 - wear
    return c, k, np.clip(r + rust * 0.4, 0, 1), m * (1 - 0.8 * rust), hole


def dead_skin(u, v, w, h, seed, base=(0.37, 0.435, 0.455)):
    """Da chết xanh xám: loang tím bầm, gân sẫm chạy ngoằn ngoèo."""
    g, b = T.fbm_tile(w, h, 7, 7, 4, seed), T.fbm_tile(w, h, 4, 4, 4, seed + 3)
    c = tone(base, 0.62 + 0.66 * g)
    c = T.mix(c, (0.235, 0.205, 0.275), T.step(0.52, 0.72, b) * 0.65)
    vein = (1 - T.step(0.0, 0.035, np.abs(T.fbm_tile(w, h, 5, 5, 3, seed + 7) - 0.5))) * T.step(0.40, 0.55, g)
    c = T.mix(c, (0.115, 0.165, 0.215), vein * 0.65)
    return c, g * 1.2 - vein * 0.5, 0.52 + 0.25 * g, np.zeros((h, w))
