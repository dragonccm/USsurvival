"""Đóng gói texture hiệu ứng vào assets/textures/vfx/. Chạy bằng python kèm Blender:
   <blender>/5.3/python/bin/python3.13 shaders/vfx_pack.py
Mặt nạ lửa, khói, bụi và nhiễu gốc của Vefects (Free Fire VFX) nằm trong starter-kit-3d-platformer/, chỉ đọc.
particles.png    8x8 ô 64 px: R = độ nóng/sáng, G = thứ tự tan (thấp tan trước), A = hình dạng
noise.png        bốn nhiễu lát kín: R khối mềm, G gân mảnh, B sợi xoắn, A mây
masks.png        R lưỡi lửa, G lửa bệt, B tia bụi thẳng
brand_*.png      dấu in trên đất cho Decal: vàng (Gungnir), sương (băng), sét; bản _glow là phần tự sáng"""
import math
import os
import struct
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "gen"))
from common import noise, write_png  # noqa: E402
import vfx_gen as old  # noqa: E402

ROOT = os.path.dirname(HERE)
KIT = os.path.join(ROOT, "starter-kit-3d-platformer/Vefects/Free Fire VFX/Textures")
OUT = os.path.join(ROOT, "assets/textures/vfx")
C = 64


def tga(name):
    """Ảnh xám [0,1]; bộ gốc chỉ dùng TGA thường hoặc nén RLE."""
    data = open(os.path.join(KIT, name + ".tga"), "rb").read()
    w, h, bpp, desc = struct.unpack("<HHBB", data[12:18])
    n, at = bpp // 8, 18 + data[0]
    if data[2] in (2, 3):
        raw = np.frombuffer(data, np.uint8, w * h * n, at)
    else:
        out = bytearray()
        while len(out) < w * h * n:
            head = data[at]
            at += 1
            many = (head & 127) + 1
            if head & 128:
                out += data[at:at + n] * many
                at += n
            else:
                out += data[at:at + many * n]
                at += many * n
        raw = np.frombuffer(bytes(out[:w * h * n]), np.uint8)
    img = raw.reshape(h, w, n)[..., 0 if n < 3 else 2] / 255.0
    return img if desc & 32 else img[::-1]


def shrink(img, n):
    k = img.shape[0] // n
    return img[:n * k, :n * k].reshape(n, k, n, k).mean((1, 3))


def rank(v, mask):
    """Trải đều giá trị trong vùng mask ra [0,1], để tan dần đều theo thời gian."""
    out = np.zeros_like(v)
    inside = v[mask]
    order = np.argsort(np.argsort(inside, kind="stable"), kind="stable")
    out[mask] = order / max(len(inside) - 1, 1)
    return out


def post(v, k):
    return np.floor(np.clip(v, 0, 0.999) * k) / (k - 1)


def put(img, i, heat, mask, last=None):
    y, x = i // 8 * C, i % 8 * C
    big = heat.shape[0] != C
    grow = (lambda a: np.kron(a, np.ones((2, 2)))) if big else (lambda a: a)
    alpha = grow(np.asarray(mask, float))
    img[y:y + C, x:x + C, 0] = np.clip(grow(heat), 0, 1)
    img[y:y + C, x:x + C, 1] = 1 if last is None else np.clip(grow(last), 0, 1)
    img[y:y + C, x:x + C, 2] = 0
    img[y:y + C, x:x + C, 3] = alpha


def particles():
    img = np.zeros((C * 8, C * 8, 4))
    y, x = (np.mgrid[0:C, 0:C] + 0.5) / C
    r, a = np.hypot(x - .5, y - .5), np.arctan2(y - .5, x - .5)
    fire, ground = shrink(tga("T_VFX_Fire_Mask_01"), C), shrink(tga("T_VFX_Fire_Ground_Mask_01"), C)
    strand, cloud = shrink(tga("T_VFX_Noise_07"), C), shrink(tga("T_VFX_Noise_08"), C)
    # 0-3 lưỡi lửa: gốc nóng, ngọn xé thành sợi; tan từ ngọn và mép vào.
    for f, source in enumerate((fire, ground[:, ::-1], fire[:, ::-1], ground)):
        tear = np.roll(strand, f * 17, 0)
        v = source * (1.15 - 0.55 * tear * (1.15 - y))
        mask = (v > 0.20) & (y > 0.03) & (y < 0.97)
        heat = v * 0.75 + y * 0.35 - 0.12
        put(img, f, post(heat, 6), mask, rank(v * 0.8 + y * 0.45 + tear * 0.25, mask))
    # 4-7 khói: mép mềm chia nấc, lòng cuộn; alpha 4 bậc.
    smoke, dust = shrink(tga("T_VFX_Smoke_01"), C), shrink(tga("T_VFX_Dust_01"), C)
    puff = np.clip(1.0 - r / 0.46, 0, 1)
    for f, source in enumerate((smoke, dust[::-1], smoke[::-1, ::-1], dust[:, ::-1])):
        lump = source ** 0.7 * 0.75 + np.roll(cloud, f * 13, 1) * 0.55
        v = np.clip(lump * puff ** 0.55 * 1.35, 0, 1) * np.clip(puff * 6, 0, 1)
        alpha = np.floor(np.clip(v, 0, 0.999) * 5) / 4
        shade = lump * 0.7 + (1 - y) * 0.45 - 0.1
        put(img, 4 + f, post(shade, 5), np.clip(alpha, 0, 1), rank(v + lump * 0.3, alpha > 0))
    # 8-15 mảnh cứng: vẽ ở 32 px như cũ rồi phóng đôi, giữ nét pixel.
    small = np.zeros((128, 128, 4))
    keep, old.write_png = old.write_png, lambda _name, made: small.__setitem__(slice(None), made)
    old.atlas()
    old.write_png = keep
    for i in range(8, 16):
        cell = small[i // 4 * 32:(i // 4 + 1) * 32, i % 4 * 32:(i % 4 + 1) * 32]
        put(img, i, cell[..., 0], cell[..., 3])
    # 16 quầng sáng chia nấc có răng, 17 vòng xung kích, 18 lá, 19 nhát cắt.
    bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
    grain = np.tile(bayer, (C // 4, C // 4))
    glow = np.clip(1 - r / 0.49, 0, 1) ** 1.6
    put(img, 16, glow, np.floor(glow * 7 + grain * 0.9) / 7)
    ragged = 0.42 + (np.roll(cloud, 9, 0) - .5) * 0.05
    ring = np.clip(1 - np.abs(r - ragged) / (0.022 + 0.035 * strand), 0, 1)
    tail = np.clip(1 - np.abs(r - 0.36) / 0.09, 0, 1) * (strand > 0.42) * 0.5
    v = np.maximum(ring, tail)
    put(img, 17, post(v, 4), v > 0.15, rank(v + strand * 0.8, v > 0.15))
    u, w = (x - .5) * math.cos(.7) + (y - .5) * math.sin(.7), -(x - .5) * math.sin(.7) + (y - .5) * math.cos(.7)
    leaf = np.abs(w) < 0.17 * np.clip(1 - (np.abs(u) / 0.42) ** 2, 0, 1)
    put(img, 18, np.where(np.abs(w) < 0.022, 0.35, np.where(w > 0, 0.95, 0.65)), leaf)
    cut = np.abs(w + 0.55 * u * u) < 0.055 * np.clip(1 - (np.abs(u) / 0.48) ** 2, 0, 1)
    put(img, 19, np.where(np.abs(w + 0.55 * u * u) < 0.02, 1.0, 0.5), cut)
    # 20-23 tia điện ngoằn ngoèo.
    for f in range(4):
        rng = np.random.default_rng(300 + f)
        d = np.full((C, C), 9.0)
        for _ in range(3):
            turn = rng.uniform(0, math.tau)
            p = np.array([.5, .5]) - 0.10 * np.array([math.cos(turn), math.sin(turn)])
            for _step in range(7):
                turn += rng.uniform(-1.0, 1.0)
                q = p + rng.uniform(0.04, 0.10) * np.array([math.cos(turn), math.sin(turn)])
                d = np.minimum(d, old.seg_dist(x, y, p, q))
                p = q
        d = np.where(r < 0.48, d, 9)
        put(img, 20 + f, np.where(d < 0.013, 1.0, 0.5), d < 0.032)
    # 24-31 chữ rune bay.
    ry, rx = np.mgrid[0:32, 0:32] + 0.5
    for f, glyph in enumerate((0, 2, 8, 15, 16, 19, 22, 23)):
        d = old.rune_dist(rx - 10.0, ry - 5.0, old.RUNES[glyph], 12, 22)
        put(img, 24 + f, np.where(d < 0.9, 1.0, 0.55), d < 1.9)
    # 32-35 dải sương thẳng đứng, 36 vốc tàn.
    beam = shrink(tga("T_VFX_Directional_Dust_01"), C)
    for f in range(4):
        v = np.roll(beam, f * 5, 0) * np.clip(np.minimum(y, 1 - y) * 7, 0, 1) * (0.6 + 0.8 * np.roll(strand, f * 21, 1))
        v = v[:, ::-1] if f % 2 else v
        alpha = np.floor(np.clip(v * 1.2, 0, 0.999) * 5) / 4
        put(img, 32 + f, post(v, 5), alpha, rank(v + y * 0.3, alpha > 0))
    ash = shrink(tga("T_VFX_Ashes_01"), C)
    put(img, 36, post(ash * 2.2, 4), ash > 0.22, rank(ash + strand, ash > 0.22))
    write_png(os.path.join(OUT, "particles.png"), img)


def fields():
    img = np.stack([tga("T_VFX_Noise_%s" % n) for n in ("01", "03", "07", "08")], -1)
    lo, hi = img.min((0, 1)), img.max((0, 1))
    write_png(os.path.join(OUT, "noise.png"), (img - lo) / (hi - lo))
    write_png(os.path.join(OUT, "masks.png"), np.stack([shrink(tga(n), 128) for n in
                                                        ("T_VFX_Fire_Mask_01", "T_VFX_Fire_Ground_Mask_01", "T_VFX_Directional_Dust_01")], -1))


def brand(name, cover, color, heat, ramp):
    n = cover.shape[0]
    img = np.zeros((n, n, 4))
    img[..., :3] = color
    img[..., 3] = np.floor(np.clip(cover, 0, 1) * 6) / 6
    write_png(os.path.join(OUT, "brand_%s.png" % name), img)
    glow = np.ones((n, n, 4))
    heat = np.floor(np.clip(heat, 0, 1) * 5.99) / 5
    for i in range(3):
        glow[..., i] = np.interp(heat, [0, 0.5, 1], [0, ramp[0][i], ramp[1][i]])
    write_png(os.path.join(OUT, "brand_%s_glow.png" % name), glow)


def brands():
    n = 256
    y, x = np.mgrid[0:n, 0:n] + 0.5 - n / 2
    r, a = np.hypot(x, y) / (n / 2), np.arctan2(x, -y)
    vein, strand, cloud = tga("T_VFX_Noise_03"), tga("T_VFX_Noise_07"), tga("T_VFX_Noise_08")
    grit = noise(n, 0.8, lo=5, seed=5)
    fade = np.clip((1 - r) * 5, 0, 1)
    # Gungnir: đất nung quanh lỗ cắm, vết nứt toả ra, vòng rune khắc vào đất.
    crack = np.zeros((n, n))
    rng = np.random.default_rng(12)
    for k in range(11):
        turn = k * math.tau / 11 + rng.uniform(-.2, .2)
        p, wide = np.array([0.0, 0.0]), rng.uniform(2.0, 3.4)
        for s in range(11):
            turn += rng.uniform(-.42, .42)
            q = p + 9.5 * np.array([math.sin(turn), -math.cos(turn)])
            crack = np.maximum(crack, np.clip(1.4 - old.seg_dist(x, y, p, q) / (wide * (1 - s / 12.5) + .4), 0, 1))
            p = q
    ink = np.clip(1.6 - np.abs(r * 128 - 104) / 1.5, 0, 1)
    ink = np.maximum(ink, np.clip(1.6 - np.abs(r * 128 - 76) / 1.2, 0, 1))
    for i in range(16):
        t = i * math.tau / 16
        u, v = x * math.cos(t) + y * math.sin(t), -x * math.sin(t) + y * math.cos(t)
        ink = np.maximum(ink, old.rune_dist(u + 6.5, v + 101, old.RUNES[i * 5 % 24], 13, 22) < 1.7)
    ink = ink * (grit > 0.22)
    soil = np.array([0.075, 0.046, 0.030]) * (0.6 + grit[..., None])
    brand("gold", np.maximum(np.clip(1.25 - r * 1.35 + (grit - .5) * .6, 0, .85), np.maximum(crack, ink)) * fade, soil,
          np.maximum(crack * np.clip(1.15 - r * .55, 0, 1), ink * .85) * fade, [(1.0, .34, .03), (1.0, .80, .30)])
    # Băng: dương xỉ sương mọc từ tâm ra, gân sáng theo nhiễu tế bào.
    fern = np.zeros((n, n))
    for k in range(18):
        t = k * math.tau / 18 + rng.uniform(-.12, .12)
        u, v = x * math.cos(t) + y * math.sin(t), -(-x * math.sin(t) + y * math.cos(t))
        reach = rng.uniform(88, 122)
        stem = (np.abs(u) < 1.4) & (v > 4) & (v < reach)
        rib = np.abs((v - np.abs(u) * 1.15) % 11 - 5.5) < 1.1
        fern = np.maximum(fern, stem | (rib & (np.abs(u) < 0.17 * np.clip(reach - v, 0, 60)) & (v > 10)))
    sheet = np.clip(1.35 - r * 1.25 + (vein - .5) * .9 + (cloud - .5) * .5, 0, 1)
    ice = np.stack([.05 + .22 * vein + .2 * fern, .30 + .34 * vein + .25 * fern, .46 + .36 * vein + .15 * fern], -1)
    brand("frost", np.maximum(sheet * .8, fern * .95) * fade, ice, np.maximum(fern * .75, np.clip(vein * 1.7 - .95, 0, 1) * sheet) * fade,
          [(.02, .30, .62), (.32, .85, 1.0)])
    # Sét: hình Lichtenberg.
    fork = np.zeros((n, n))

    def grow(p, turn, wide, left):
        nonlocal fork
        while left > 0:
            turn += rng.uniform(-.55, .55)
            q = p + 7.0 * np.array([math.sin(turn), -math.cos(turn)])
            fork = np.maximum(fork, np.clip(1.5 - old.seg_dist(x, y, p, q) / wide, 0, 1))
            if wide > .9 and rng.random() < .42:
                grow(q, turn + rng.choice([-1, 1]) * rng.uniform(.5, .9), wide * .62, left * .6)
            p, wide, left = q, wide * .93, left - 1

    for k in range(7):
        grow(np.zeros(2), k * math.tau / 7 + rng.uniform(-.3, .3), 2.4, 15)
    char = np.array([0.030, 0.028, 0.050]) * (0.6 + grit[..., None])
    brand("storm", np.maximum(np.clip(.9 - r * 2.2 + (strand - .5) * .8, 0, .8), fork) * fade, char, fork * fade, [(.10, .16, 1.0), (.55, .85, 1.0)])


os.makedirs(OUT, exist_ok=True)
for make in (particles, fields, brands):
    make()
