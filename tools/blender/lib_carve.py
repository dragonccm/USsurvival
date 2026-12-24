"""Hoạ tiết khắc: chữ Elder Futhark, dải thân rắn, cây Yggdrasil, nút bện. Mọi toạ độ tính bằng mét."""
import math
import numpy as np
import lib_tex as T

# Nét của 24 chữ rune trong ô [0,1]x[0,1], y hướng lên.
_S = {
    "f": [(.2, 0, .2, 1), (.2, .55, .9, .85), (.2, .3, .9, .6)], "u": [(.15, 0, .15, 1), (.15, 1, .85, .65), (.85, .65, .85, 0)],
    "th": [(.25, 0, .25, 1), (.25, .78, .8, .5), (.8, .5, .25, .22)], "a": [(.25, 0, .25, 1), (.25, 1, .85, .72), (.25, .7, .85, .42)],
    "r": [(.2, 0, .2, 1), (.2, 1, .8, .75), (.8, .75, .25, .5), (.25, .5, .85, 0)], "k": [(.75, .9, .25, .5), (.25, .5, .75, .1)],
    "g": [(.1, 0, .9, 1), (.1, 1, .9, 0)], "w": [(.25, 0, .25, 1), (.25, 1, .8, .75), (.8, .75, .25, .5)],
    "h": [(.15, 0, .15, 1), (.85, 0, .85, 1), (.15, .68, .85, .36)], "n": [(.5, 0, .5, 1), (.2, .66, .8, .38)], "i": [(.5, 0, .5, 1)],
    "j": [(.6, .95, .2, .68), (.2, .68, .55, .42), (.4, .58, .8, .32), (.8, .32, .4, .05)],
    "ei": [(.5, 0, .5, 1), (.5, 1, .85, .78), (.5, 0, .15, .22)],
    "p": [(.2, 0, .2, 1), (.2, 1, .55, .7), (.55, .7, .9, 1), (.2, 0, .55, .3), (.55, .3, .9, 0)],
    "z": [(.5, 0, .5, 1), (.5, .5, .12, .95), (.5, .5, .88, .95)], "s": [(.75, 1, .3, .68), (.3, .68, .72, .36), (.72, .36, .3, 0)],
    "t": [(.5, 0, .5, 1), (.5, 1, .12, .68), (.5, 1, .88, .68)],
    "b": [(.2, 0, .2, 1), (.2, 1, .8, .75), (.8, .75, .2, .5), (.2, .5, .8, .25), (.8, .25, .2, 0)],
    "e": [(.12, 0, .12, 1), (.88, 0, .88, 1), (.12, 1, .5, .68), (.5, .68, .88, 1)],
    "m": [(.12, 0, .12, 1), (.88, 0, .88, 1), (.12, 1, .88, .5), (.88, 1, .12, .5)], "l": [(.3, 0, .3, 1), (.3, 1, .8, .7)],
    "ng": [(.5, .9, .88, .5), (.88, .5, .5, .1), (.5, .1, .12, .5), (.12, .5, .5, .9)],
    "d": [(.1, 0, .1, 1), (.9, 0, .9, 1), (.1, 1, .9, 0), (.1, 0, .9, 1)], "o": [(.5, 1, .88, .66), (.88, .66, .2, 0), (.5, 1, .12, .66), (.12, .66, .8, 0)],
}
RUNES = [_S[k] for k in "f u th a r k g w h n i j ei p z s t b e m l ng d o".split()]


def strokes(x, y, segs, half):
    """Mặt nạ mềm 0..1 của các đoạn thẳng, half = nửa bề rộng nét."""
    d = np.full(np.shape(x), 1e9)
    for x0, y0, x1, y1 in segs:
        d = np.minimum(d, T.seg_dist(x, y, (x0, y0), (x1, y1))[0])
    return 1 - T.step(half * 0.75, half * 1.45, d)


def path_coords(x, y, pts):
    """Toạ độ theo đường gấp khúc: (quãng đường, độ lệch có dấu, khoảng cách)."""
    best, s_out, l_out, s0 = np.full(x.shape, 1e9), np.zeros(x.shape), np.zeros(x.shape), 0.0
    for a, b in zip(pts, pts[1:]):
        d, t = T.seg_dist(x, y, a, b)
        l = math.dist(a, b)
        side = ((b[0] - a[0]) * (y - a[1]) - (b[1] - a[1]) * (x - a[0])) / l
        m = d < best
        best = np.where(m, d, best)
        s_out = np.where(m, s0 + t * l, s_out)
        l_out = np.where(m, side, l_out)
        s0 += l
    return s_out, l_out, best, s0


def smooth_path(pts, n=6):
    """Catmull-Rom qua các điểm điều khiển."""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(n):
            t = k / n
            a, b, c, d = p[i - 1:i + 3]
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)))
    out.append(tuple(p[-2]))
    return out


def rune_line(s, lat, length, height, seed, pitch=None, half=None):
    """Chữ rune nối nhau dọc một dải. s = quãng đường, lat = độ lệch so với giữa dải."""
    pitch = pitch or height * 0.80
    half = half or height * 0.075
    n = int(length // pitch)
    out = np.zeros(np.shape(s))
    rng = np.random.default_rng(seed)
    order = rng.integers(0, len(RUNES), n)
    for i in range(n):
        u = (s - i * pitch) / height
        m = (u > -0.1) & (u < 0.9) & (np.abs(lat) < height * 0.62)
        if m.any():
            segs = [(a * 0.66 * height, b * height, c * 0.66 * height, d * height) for a, b, c, d in RUNES[order[i]]]
            out[m] = np.maximum(out[m], strokes(u[m] * height, lat[m] + height / 2, segs, half))
    return out


def yggdrasil(cx, y0, h):
    """Cây thế giới: thân đôi, ba cặp cành cong lên có nhánh lá, ba rễ xoắn."""
    segs = [(cx - 0.013, y0 + 0.16 * h, cx, y0 + h * 0.97), (cx + 0.013, y0 + 0.16 * h, cx, y0 + h * 0.97)]
    for a, w, up in ((0.42, 0.32, 0.22), (0.57, 0.26, 0.21), (0.71, 0.17, 0.17)):
        for s in (-1, 1):
            c = smooth_path([(cx, y0 + a * h), (cx + s * w * h * 0.65, y0 + (a + up * 0.22) * h), (cx + s * w * h, y0 + (a + up) * h)], 4)
            segs += [(*p, *q) for p, q in zip(c, c[1:])]
            for p in (c[2], c[4], c[6]):
                segs += [(*p, p[0] + s * 0.012, p[1] + 0.062 * h)]
    for s in (-1, 1):
        c = smooth_path([(cx, y0 + 0.2 * h), (cx + s * 0.14 * h, y0 + 0.09 * h), (cx + s * 0.31 * h, y0 + 0.05 * h), (cx + s * 0.34 * h, y0 + 0.15 * h), (cx + s * 0.25 * h, y0 + 0.16 * h)], 4)
        segs += [(*p, *q) for p, q in zip(c, c[1:])]
    segs.append((cx, y0 + 0.16 * h, cx, y0))
    return segs


def braid(s, lat, period, amp, half):
    """Nút bện hai sợi: độ sâu của rãnh hai bên mỗi sợi, sợi trên đè sợi dưới luân phiên."""
    k = 2 * math.pi / period
    a, b = lat - amp * np.sin(k * s), lat + amp * np.sin(k * s)
    slope = np.sqrt(1 + (amp * k * np.cos(k * s)) ** 2)
    a, b = np.abs(a) / slope, np.abs(b) / slope
    over = np.cos(k * s) > 0
    top, low = np.where(over, a, b), np.where(over, b, a)
    line = lambda d: T.step(half * 0.45, half * 0.75, d) * (1 - T.step(half * 1.2, half * 1.5, d))
    return np.maximum(line(top), line(low) * (top > half * 1.3))
