"""Vẽ texture bằng numpy: nhiễu, nét vẽ, loang màu, normal map. Hàng 0 của mảng là mép trên ảnh."""
import math
import numpy as np


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.int64) * 374761393 + iy.astype(np.int64) * 668265263
         + iz.astype(np.int64) * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise3(p, freq=1.0, seed=0, wrap=None):
    """Value noise [0, 1] tại các điểm p (..., 3). wrap = chu kỳ lưới để lát liền mạch."""
    q = np.asarray(p, float) * freq
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                c = [i[..., 0] + dx, i[..., 1] + dy, i[..., 2] + dz]
                if wrap:
                    c = [a % w if w else a for a, w in zip(c, wrap)]
                w = (f[..., 0] if dx else 1 - f[..., 0]) * (f[..., 1] if dy else 1 - f[..., 1]) \
                    * (f[..., 2] if dz else 1 - f[..., 2])
                out = out + w * _hash(*c, seed)
    return out


def fbm(p, freq=1.0, octaves=4, seed=0):
    s, a, t = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + a * noise3(p, freq * 2 ** o, seed + o * 17)
        t += a
        a *= 0.5
    return s / t


def fbm_tile(w, h, fx, fy, octaves=4, seed=0):
    """Nhiễu 2D lát liền mạch; fx, fy = số ô nhiễu trên mỗi chiều ảnh."""
    y, x = np.mgrid[0:h, 0:w]
    s, a, t = 0.0, 1.0, 0.0
    for o in range(octaves):
        k = 2 ** o
        p = np.stack([x / w * fx * k, y / h * fy * k, np.zeros_like(x, float)], -1)
        s = s + a * noise3(p, 1.0, seed + o * 31, (fx * k, fy * k, 0))
        t += a
        a *= 0.5
    return s / t


def step(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, float)
    a, b = np.asarray(a, float), np.asarray(b, float)
    if t.ndim and (a.ndim == 1 or a.ndim == t.ndim + 1):
        t = t[..., None]
    return a * (1 - t) + b * t


def ramp(t, stops):
    """Dải màu: stops = [(vị trí, (r, g, b)), ...]."""
    xs = [s[0] for s in stops]
    return np.stack([np.interp(t, xs, [s[1][c] for s in stops]) for c in range(3)], -1)


def quantize(img, levels=28):
    """Giảm bậc màu kèm dither 4x4: chất ảnh PS1/PS2, tránh dải chuyển mịn kiểu hiện đại."""
    b = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0 - 0.47
    h, w = img.shape[:2]
    d = np.tile(b, (h // 4 + 1, w // 4 + 1))[:h, :w, None]
    return np.clip(np.round(img * levels + d * 0.6) / levels, 0, 1)


def normal_map(height, strength=1.0, wrap=False):
    """height tính theo đơn vị texel; quy ước OpenGL (+Y lên) như glTF."""
    p = np.pad(height, 1, mode="wrap" if wrap else "edge")
    dx = (p[1:-1, 2:] - p[1:-1, :-2]) * 0.5 * strength
    dy = (p[:-2, 1:-1] - p[2:, 1:-1]) * 0.5 * strength
    n = np.stack([-dx, -dy, np.ones_like(dx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return n * 0.5 + 0.5


def dilate(img, mask, steps=8):
    """Loang màu ra ngoài vùng có dữ liệu để mipmap không kéo viền đen vào."""
    img, mask = img.copy(), mask.copy()
    for _ in range(steps):
        acc, cnt = np.zeros_like(img), np.zeros(mask.shape)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            m = np.roll(mask, (dy, dx), (0, 1))
            acc += np.roll(img, (dy, dx), (0, 1)) * m[..., None]
            cnt += m
        new = ~mask & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]
        mask |= new
    if not mask.all():
        img[~mask] = img[mask].mean(axis=0)
    return img


def edge_distance(mask, limit=6):
    """Khoảng cách (texel) tới mép vùng, chặn ở limit."""
    d = np.zeros(mask.shape)
    m = mask.copy()
    for _ in range(limit):
        d += m
        m = m & np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1)
    return d


def seg_dist(x, y, a, b):
    """Khoảng cách từ lưới (x, y) tới đoạn ab và tham số t dọc đoạn."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    l2 = dx * dx + dy * dy + 1e-12
    t = np.clip(((x - a[0]) * dx + (y - a[1]) * dy) / l2, 0, 1)
    return np.hypot(x - a[0] - t * dx, y - a[1] - t * dy), t


class Canvas:
    """Ảnh RGBA vẽ nét bằng toạ độ [0, 1], y hướng lên."""

    def __init__(self, w, h):
        self.w, self.h = w, h
        self.rgb = np.zeros((h, w, 3))
        self.a = np.zeros((h, w), bool)

    def line(self, p0, p1, color, width=1.0, color1=None):
        """Nét thẳng; color -> color1 chuyển dần từ gốc tới ngọn. width tính theo texel."""
        x0, y0, x1, y1 = p0[0] * self.w, (1 - p0[1]) * self.h, p1[0] * self.w, (1 - p1[1]) * self.h
        r = width / 2
        xa, xb = max(int(min(x0, x1) - r - 1), 0), min(int(max(x0, x1) + r + 2), self.w)
        ya, yb = max(int(min(y0, y1) - r - 1), 0), min(int(max(y0, y1) + r + 2), self.h)
        if xa >= xb or ya >= yb:
            return
        y, x = np.mgrid[ya:yb, xa:xb] + 0.5
        d, t = seg_dist(x, y, (x0, y0), (x1, y1))
        m = d <= max(r, 0.55)
        c = np.asarray(color, float)
        self.rgb[ya:yb, xa:xb][m] = c if color1 is None else c + (np.asarray(color1) - c) * t[m][:, None]
        self.a[ya:yb, xa:xb] |= m

    def blob(self, p, rx, ry, angle, color):
        """Elip đặc (lá cây)."""
        cx, cy = p[0] * self.w, (1 - p[1]) * self.h
        y, x = np.mgrid[0:self.h, 0:self.w] + 0.5
        c, s = math.cos(angle), math.sin(angle)
        u, v = (x - cx) * c - (y - cy) * s, (x - cx) * s + (y - cy) * c
        m = (u / rx) ** 2 + (v / ry) ** 2 <= 1
        self.rgb[m] = color
        self.a |= m

    def rgba(self):
        return np.concatenate([dilate(self.rgb, self.a, 6), self.a[..., None].astype(float)], -1)
