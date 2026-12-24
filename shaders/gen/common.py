"""Hàm dùng chung cho các script sinh texture (chạy bằng python kèm Blender vì có numpy)."""
import os
import struct
import zlib

import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures")


def write_png(name, img):
    """img: float [0,1] hoặc uint8, HxWxC với C = 3 hoặc 4."""
    if img.dtype != np.uint8:
        img = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    h, w, c = img.shape
    raw = np.concatenate([np.zeros((h, 1), np.uint8), img.reshape(h, w * c)], axis=1).tobytes()
    chunk = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    path = name if os.path.isabs(name) else os.path.join(OUT, name)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, {3: 2, 4: 6}[c], 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 7)) + chunk(b"IEND", b""))


def noise(n, beta, lo=1, hi=None, seed=0, stretch=(1.0, 1.0)):
    """Nhiễu lát kín 1/f^beta sinh trong miền tần số, chuẩn hoá về [0,1]."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]
    fx = np.fft.fftfreq(n)[None, :] * n * stretch[0]
    f = np.sqrt(fx * fx + fy * fy)
    amp = np.where((f >= lo) & (f <= (hi or n)), 1.0 / np.maximum(f, 1e-3) ** beta, 0.0)
    v = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * amp).real
    lo_v, hi_v = np.percentile(v, [0.5, 99.5])
    return np.clip((v - lo_v) / (hi_v - lo_v), 0, 1)


def worley(n, count, seed=0, stretch=(1.0, 1.0)):
    """Khoảng cách tới điểm gần nhất, gần nhì và chỉ số ô (lát kín)."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * n
    y, x = np.mgrid[0:n, 0:n]
    d = []
    for px, py in pts:
        dx = np.minimum(np.abs(x - px), n - np.abs(x - px)) * stretch[0]
        dy = np.minimum(np.abs(y - py), n - np.abs(y - py)) * stretch[1]
        d.append(np.hypot(dx, dy))
    d = np.array(d)
    order = np.argsort(d, axis=0)
    return np.take_along_axis(d, order[:1], 0)[0], np.take_along_axis(d, order[1:2], 0)[0], order[0]


def ramp(v, stops):
    """Tô màu theo thang; stops = [(vị trí, (r,g,b)), ...]"""
    xs = [s[0] for s in stops]
    return np.stack([np.interp(v, xs, [s[1][i] for s in stops]) for i in range(3)], -1)


def normal_from_height(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    n = np.stack([-dx, dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5
