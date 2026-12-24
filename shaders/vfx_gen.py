"""Sinh texture VFX (pixel art, lấy mẫu nearest). Chạy bằng python kèm Blender:
   <blender>/5.3/python/bin/python3.13 shaders/vfx_gen.py
vfx_atlas.png  4x4 ô 32 px: R = độ nóng/sáng, A = hình dạng (cứng, không mờ dần)
vfx_runes.png  24 chữ Elder Futhark, ô 16x32 px, 8 cột x 4 hàng (hàng cuối trống)
vfx_circle.png vòng nghi lễ có đủ 24 chữ; R = nét, G = độ mòn
vfx_scorch.png / vfx_scorch_glow.png  vết cháy và than hồng cho Decal"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "gen"))
from common import noise, write_png  # noqa: E402

N = 32
RNG = np.random.default_rng(7)

# Nét khắc trong ô đơn vị, y đi xuống. Chữ rune chỉ có nét đứng và nét chéo vì khắc ngang thớ gỗ.
RUNES = [
    [[(.2, 0), (.2, 1)], [(.2, .38), (.85, .04)], [(.2, .66), (.85, .32)]],  # f
    [[(.15, 1), (.15, 0), (.85, .3), (.85, 1)]],  # u
    [[(.25, 0), (.25, 1)], [(.25, .25), (.8, .5), (.25, .75)]],  # th
    [[(.25, 0), (.25, 1)], [(.25, 0), (.85, .28)], [(.25, .3), (.85, .58)]],  # a
    [[(.2, 1), (.2, 0), (.8, .25), (.2, .5), (.85, 1)]],  # r
    [[(.75, .15), (.25, .5), (.75, .85)]],  # k
    [[(.1, .1), (.9, .9)], [(.9, .1), (.1, .9)]],  # g
    [[(.25, 1), (.25, 0), (.8, .25), (.25, .5)]],  # w
    [[(.15, 0), (.15, 1)], [(.85, 0), (.85, 1)], [(.15, .35), (.85, .65)]],  # h
    [[(.5, 0), (.5, 1)], [(.2, .35), (.8, .65)]],  # n
    [[(.5, 0), (.5, 1)]],  # i
    [[(.55, .08), (.15, .32), (.55, .56)], [(.45, .44), (.85, .68), (.45, .92)]],  # j
    [[(.85, .25), (.5, 0), (.5, 1), (.15, .75)]],  # ei
    [[(.15, 0), (.15, 1)], [(.15, 0), (.5, .25), (.85, .02)], [(.15, 1), (.5, .75), (.85, .98)]],  # p
    [[(.5, 0), (.5, 1)], [(.1, .04), (.5, .42), (.9, .04)]],  # z
    [[(.75, 0), (.25, .33), (.75, .66), (.25, 1)]],  # s
    [[(.5, 0), (.5, 1)], [(.1, .3), (.5, 0), (.9, .3)]],  # t
    [[(.2, .5), (.8, .25), (.2, 0), (.2, 1), (.8, .75), (.2, .5)]],  # b
    [[(.12, 1), (.12, 0), (.5, .28), (.88, 0), (.88, 1)]],  # e
    [[(.12, 1), (.12, 0), (.88, .45)], [(.88, 1), (.88, 0), (.12, .45)]],  # m
    [[(.3, 1), (.3, 0), (.85, .3)]],  # l
    [[(.5, .18), (.88, .5), (.5, .82), (.12, .5), (.5, .18)]],  # ng
    [[(.12, 0), (.12, 1), (.88, 0), (.88, 1), (.12, 0)]],  # d
    [[(.1, 1), (.88, .36), (.5, 0), (.12, .36), (.9, 1)]],  # o
]


def seg_dist(px, py, a, b):
    dx, dy = b[0] - a[0], b[1] - a[1]
    t = np.clip(((px - a[0]) * dx + (py - a[1]) * dy) / max(dx * dx + dy * dy, 1e-9), 0, 1)
    return np.hypot(px - a[0] - t * dx, py - a[1] - t * dy)


def rune_dist(px, py, glyph, w, h):
    """Khoảng cách (px) tới nét gần nhất; px, py tính từ góc ô chữ w x h."""
    d = np.full(np.broadcast(px, py).shape, 1e9)
    for line in glyph:
        for a, b in zip(line, line[1:]):
            d = np.minimum(d, seg_dist(px, py, (a[0] * w, a[1] * h), (b[0] * w, b[1] * h)))
    return d


def runes():
    img = np.zeros((128, 128, 4))
    y, x = np.mgrid[0:32, 0:16] + 0.5
    for i, glyph in enumerate(RUNES):
        d = rune_dist(x - 2.5, y - 4.5, glyph, 11, 23)
        cell = img[(i // 8) * 32:(i // 8 + 1) * 32, (i % 8) * 16:(i % 8 + 1) * 16]
        heat = np.where(d < 0.8, 1.0, 0.62)
        cell[..., :3] = heat[..., None]
        cell[..., 3] = d < 1.75
    write_png(os.path.join(HERE, "vfx_runes.png"), img)


def circle():
    n = 256
    y, x = np.mgrid[0:n, 0:n] + 0.5 - n / 2
    r, a = np.hypot(x, y), np.arctan2(x, -y)
    ink = (np.abs(r - 124) < 1.6) | (np.abs(r - 119.5) < 0.8) | (np.abs(r - 87) < 1.4) | (np.abs(r - 40) < 1.0)
    for i, glyph in enumerate(RUNES):
        t = i * math.tau / 24
        u, v = x * math.cos(t) + y * math.sin(t), -x * math.sin(t) + y * math.cos(t)
        ink |= rune_dist(u + 6.5, v + 115, glyph, 13, 23) < 1.35
        # Vạch chia giữa các chữ.
        t += math.tau / 48
        u, v = x * math.cos(t) + y * math.sin(t), -x * math.sin(t) + y * math.cos(t)
        ink |= (np.abs(u) < 0.9) & (np.abs(v + 91) < 3.5)
    # Valknut: ba tam giác lồng nhau.
    for k in range(3):
        t = k * math.tau / 3
        cx, cy = math.sin(t) * 13, -math.cos(t) * 13
        pts = [(cx + math.sin(q) * 25, cy - math.cos(q) * 25) for q in (0, math.tau / 3, 2 * math.tau / 3, 0)]
        for p, q in zip(pts, pts[1:]):
            ink |= seg_dist(x, y, p, q) < 1.3
    # Aegishjalmur: tám nhánh nối vòng trong ra vòng ngoài.
    for k in range(8):
        t = k * math.tau / 8 + math.tau / 16
        u, v = x * math.cos(t) + y * math.sin(t), -x * math.sin(t) + y * math.cos(t)
        ink |= (np.abs(u) < 1.1) & (v < -40) & (v > -84)
        for q in (-54, -64):
            ink |= (np.abs(v - q) < 1.0) & (np.abs(u) < 7)
        ink |= (np.abs(np.hypot(u, v + 84) - 7) < 1.0) & (v > -84)
    wear = noise(n, 0.8, lo=6, seed=3)
    img = np.zeros((n, n, 4))
    img[..., 0] = ink
    img[..., 1] = wear
    img[..., 3] = 1
    write_png(os.path.join(HERE, "vfx_circle.png"), img)


def tile(img, i, heat, mask):
    y, x = i // 4 * N, i % 4 * N
    img[y:y + N, x:x + N, :3] = np.clip(heat, 0, 1)[..., None]
    img[y:y + N, x:x + N, 3] = mask


def atlas():
    img = np.zeros((128, 128, 4))
    y, x = (np.mgrid[0:N, 0:N] + 0.5) / N
    post = lambda h, k=5: np.floor(np.clip(h, 0, 0.999) * k) / (k - 1)
    for f in range(4):  # 0-3 lưỡi lửa tàn dần
        n1 = noise(N, 1.2, hi=7, seed=10 + f)
        cx = 0.5 + 0.1 * np.sin(y * 5 + f * 1.9) * (1 - y)
        width = 0.36 * np.sin(np.clip(y, 0, 1) ** 0.75 * math.pi) ** 0.7 * (1 - f * 0.12)
        d = 1 - np.abs(x - cx) / np.maximum(width, 0.02) - (n1 - 0.3) * (0.35 + f * 0.4)
        tile(img, f, post(d * 0.75 + y * 0.35 - f * 0.12), (d > 0.02 + f * 0.05) & (y > 0.04) & (y < 0.96))
    for f in range(4):  # 4-7 khói xé dần
        blob = np.zeros((N, N))
        rng = np.random.default_rng(40 + f)
        for _ in range(7):
            a, r = rng.uniform(0, math.tau), rng.uniform(0.05, 0.22)
            blob = np.maximum(blob, 1 - np.hypot(x - 0.5 - r * math.cos(a), y - 0.5 - r * math.sin(a)) / rng.uniform(0.2, 0.3))
        n1 = noise(N, 1.0, lo=2, hi=7, seed=50 + f)
        shade = blob * 0.45 + (1 - y) * 0.45 + (n1 - 0.5) * 0.5
        tile(img, 4 + f, post(shade, 4), blob - n1 * f * 0.26 > 0.03)
    def shard(ax, ay, bx, by, w):
        t = ((x - ax) * (bx - ax) + (y - ay) * (by - ay)) / ((bx - ax) ** 2 + (by - ay) ** 2)
        side = ((x - ax) * (by - ay) - (y - ay) * (bx - ax)) / math.hypot(bx - ax, by - ay)
        half = w * np.minimum(t / 0.3, (1 - t) / 0.7)
        return (t > 0) & (t < 1) & (np.abs(side) < half), np.where(side > 0, 0.9, 0.45)
    m, h = shard(0.5, 0.97, 0.5, 0.03, 0.17)
    tile(img, 8, h, m)  # mảnh băng dài
    m, h = shard(0.2, 0.7, 0.85, 0.25, 0.24)
    tile(img, 9, h, m)  # mảnh băng vỡ
    r, a = np.hypot(x - .5, y - .5), np.arctan2(y - .5, x - .5)
    k = (a + math.pi / 6) % (math.pi / 3) - math.pi / 6
    u, v = r * np.cos(k), np.abs(r * np.sin(k))
    flake = (r < 0.47) & ((v < 0.035) | (np.abs(u - v * 0.8 - 0.26) < 0.035) & (v < 0.13))
    tile(img, 10, 1 - r, flake)  # bông tuyết
    n1 = noise(N, 0.7, lo=2, hi=5, seed=71)
    tile(img, 11, post(1 - y + (n1 - .5), 3), r + (n1 - .5) * 0.35 < 0.3)  # cục đất
    tile(img, 12, np.where(np.abs(x - .5) < 0.06, 1, 0.55), np.abs(x - .5) < 0.14 * np.sin(y * math.pi) + 0.01)  # vệt tia lửa
    star = np.minimum(np.abs(x - .5), np.abs(y - .5)) * np.maximum(np.abs(x - .5), np.abs(y - .5))
    tile(img, 13, np.where(star < 0.006, 1, 0.5), (star < 0.015) & (r < 0.47))  # loé bốn cánh
    tile(img, 14, np.where(r < 0.24, 1, 0.55), np.abs(x - .5) + np.abs(y - .5) < 0.42)  # tàn lửa
    m, h = shard(0.35, 0.95, 0.62, 0.05, 0.1)
    tile(img, 15, h * 0.8, m)  # dăm gỗ
    write_png(os.path.join(HERE, "vfx_atlas.png"), img)


def scorch():
    n = 128
    y, x = np.mgrid[0:n, 0:n] + 0.5 - n / 2
    r, a = np.hypot(x, y) / (n / 2), np.arctan2(y, x)
    n1, n2 = noise(n, 1.2, seed=90), noise(n, 0.8, lo=4, seed=91)
    vein = noise(n, 1.0, lo=3, hi=14, seed=93)
    ray = 0.12 * np.sin(a * 9 + n1 * 7) + 0.10 * np.sin(a * 17 + 2)
    d = 1 - r / (0.72 + ray + (n1 - .5) * 0.4)
    img = np.zeros((n, n, 4))
    img[..., :3] = np.array([0.045, 0.036, 0.032]) * (0.6 + n2[..., None])
    img[..., 3] = np.floor(np.clip(d * 2.4 + (n2 - .5) * 0.7, 0, 1) * 5) / 5
    write_png(os.path.join(HERE, "vfx_scorch.png"), img)
    crack = np.abs(vein - 0.5)
    heat = np.clip(1.25 - crack / 0.045, 0, 1) * np.clip(d * 2.2, 0, 1)
    heat = np.floor(heat * 4.99) / 4
    glow = np.zeros((n, n, 4))
    glow[..., 0], glow[..., 1], glow[..., 2] = heat, heat ** 2 * 0.45, heat ** 4 * 0.12
    glow[..., 3] = 1
    write_png(os.path.join(HERE, "vfx_scorch_glow.png"), glow)


if __name__ == "__main__": # vfx_pack.py mượn chữ rune và mảnh vụn ở đây
    for make in (runes, circle, atlas, scorch):
        make()
