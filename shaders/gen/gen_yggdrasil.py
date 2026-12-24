"""Vẽ sẵn Yggdrasil vào 2 texture cho shader trời.

Cây được dựng 3D quanh người xem (gốc toạ độ), chiếu cầu đẳng cự phương vị rồi quét từng đốt cành
có z-buffer. Shader chỉ còn việc chiếu sáng nên mặt trời, trăng, đêm và rune đều động.
  yggdrasil_a: R,G = pháp tuyến (phải, lên)  B = sáng tối vỏ/lá + AO   A = độ phủ
  yggdrasil_b: R = lá  G = độ gần (1 = trên đầu)  A = rune (kênh riêng để nén khối không lem)
"""
import sys

import numpy as np

from common import noise, write_png

SCALE = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
PPD = 16.2 * SCALE  # pixel mỗi độ
LEFT, DOWN, UP = 95.0, 42.0, 95.0  # vùng phủ quanh tâm chiếu (độ); khớp hằng số trong sky.gdshader
ELEV = np.radians(40.0)
W, H = int(LEFT * 2 * PPD) // 4 * 4, int((DOWN + UP) * PPD) // 4 * 4

rng = np.random.default_rng(20)
nx = np.zeros((H, W), np.float32)
ny = np.zeros((H, W), np.float32)
shade = np.zeros((H, W), np.float32)
alpha = np.zeros((H, W), np.float32)
leaf = np.zeros((H, W), np.float32)
rune = np.zeros((H, W), np.float32)
depth = np.full((H, W), 1e9, np.float32)
BARK = noise(512, 1.0, 2, 160, 31, (1.0, 5.0)).astype(np.float32)  # sợi dài theo trục dọc
LUMP = noise(512, 1.4, 2, 60, 32).astype(np.float32)

FWD = np.array([0, np.sin(ELEV), np.cos(ELEV)])
UPV = np.array([0, np.cos(ELEV), -np.sin(ELEV)])


def project(p):
    """Điểm 3D (x phải, y lên, z về phía cây) -> pixel, khoảng cách."""
    dist = np.linalg.norm(p, axis=-1)
    d = p / dist[..., None]
    x, y, z = d[..., 0], d @ UPV, d @ FWD
    ang = np.degrees(np.arccos(np.clip(z, -1, 1)))
    s = ang / np.maximum(np.hypot(x, y), 1e-6)
    return np.stack([(LEFT + x * s) * PPD, (UP - y * s) * PPD], -1), dist


def stroke(points, radii, seed, rune_line=0.0, is_leaf=False):
    """Quét một cành cong: dãy nón cụt có pháp tuyến trụ và thớ vỏ."""
    px, dist = project(points)
    rad = np.degrees(radii / dist) * PPD
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))])
    twist = seed * 0.37 % 1.0
    for i in range(len(points) - 1):
        a, b, ra, rb = px[i], px[i + 1], rad[i], rad[i + 1]
        r = max(ra, rb, 0.6) + 1.5
        x0, x1 = int(max(min(a[0], b[0]) - r, 0)), int(min(max(a[0], b[0]) + r + 1, W))
        y0, y1 = int(max(min(a[1], b[1]) - r, 0)), int(min(max(a[1], b[1]) + r + 1, H))
        d = b - a
        ll = d @ d
        if x0 >= x1 or y0 >= y1 or ll < 1e-6 or ll > (W * .3) ** 2:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        t = np.clip(((xx - a[0]) * d[0] + (yy - a[1]) * d[1]) / ll, 0, 1)
        ex, ey = xx - (a[0] + d[0] * t), yy - (a[1] + d[1] * t)
        rr = np.maximum(ra + (rb - ra) * t, 0.55)
        inv = 1 / np.sqrt(ll)
        side = (ex * -d[1] + ey * d[0]) * inv / rr  # -1..1 qua bề ngang cành
        e = np.hypot(ex, ey) / rr
        s = along[i] + (along[i + 1] - along[i]) * t
        ang = np.arcsin(np.clip(side, -1, 1)) / np.pi + .5
        width = radii[i] + (radii[i + 1] - radii[i]) * t
        u = ((ang + twist) * 190 + s * 14).astype(np.int32) % 512
        v = (s * 46 + seed * 91).astype(np.int32) % 512
        bark = BARK[v, u]
        # Mép cành sần sùi thay vì ống nhẵn.
        rough = 1 + (LUMP[(s * 60 + seed * 13).astype(np.int32) % 512, (np.sign(side) * 90 + 256).astype(np.int32)] - .5) * .34
        z = dist[i] + (dist[i + 1] - dist[i]) * t - width * np.sqrt(np.clip(1 - e * e, 0, 1)) - bark * width * .12
        mask = (e < rough) & (z < depth[y0:y1, x0:x1])
        if not mask.any():
            continue
        sel = (slice(y0, y1), slice(x0, x1))
        slope = (BARK[v, (u + 3) % 512] - BARK[v, (u - 3) % 512]) * 1.7
        c = np.clip(side + slope * (rr > 3), -1, 1) * .96
        ux, uy = -d[1] * inv, d[0] * inv
        depth[sel][mask] = z[mask]
        nx[sel][mask] = (ux * c)[mask]
        ny[sel][mask] = (-uy * c)[mask]
        shade[sel][mask] = ((.38 + .62 * bark) * (1 - .45 * np.clip(e, 0, 1) ** 3))[mask]
        alpha[sel][mask] = 1
        leaf[sel][mask] = 1.0 if is_leaf else 0.0
        vein = 0.0
        if rune_line > 0:
            # Mạch sáng mảnh uốn theo thớ, sáng tối từng đoạn.
            wob = (LUMP[(s * 34 + seed * 7).astype(np.int32) % 512, seed * 53 % 512] - .5) * .6
            flow = np.clip((LUMP[(s * 60).astype(np.int32) % 512, (seed * 29 + 11) % 512] - .22) * 2.0, .12, 1)
            vein = np.clip(1.5 - np.abs(side - wob) * rr / (1.0 + rr * .03), 0, 1) * flow
            if max(ra, rb) > 7:
                # Chữ rune khắc ngang cành: một nét đứng và hai nét chéo, chọn theo ô.
                size = width * 2.0
                cell = np.floor(s / size)
                q = (s / size - cell - .5) * 3.6
                pick = (np.sin(cell * 12.9898 + seed * 4.1) * 43758.5453) % 1.0
                y2 = side - wob
                lim = np.abs(y2) < .52
                stem = np.abs(q)
                arm = np.where(pick < .5, np.abs(np.abs(q - .30) + (y2 - .15) * 1.2 - .30), np.abs(q - (y2 + .1) * (pick * 3 - 2.2)))
                line = np.minimum(np.where(lim, stem, 9), np.where(lim & (np.abs(q) < .62), arm, 9))
                carved = np.clip(1.5 - line * rr * .85 / (1.0 + rr * .035), 0, 1) * (pick > .45) * flow * .7
                vein = np.maximum(vein * .85, carved)
            vein = vein * rune_line
        rune[sel][mask] = np.broadcast_to(vein, mask.shape)[mask]


dabs = []  # gom đốm lá, vẽ một lượt ở cuối cho nhanh


def leaf_clump(center, radius, count, droop):
    """Cụm lá: đốm nhỏ quanh khối cầu dẹt, một phần rủ thành dải bên dưới."""
    q = rng.normal(size=(count, 3)) * np.array([1.0, .45, 1.0])
    q *= (rng.random((count, 1)) ** .4) / np.linalg.norm(q, axis=1, keepdims=True)
    lit = np.clip(.52 + q[:, 1] * .55, .14, 1)
    hang = rng.random(count) < droop
    fall = rng.random(hang.sum()) ** 1.5 * 2.6
    q[hang, 1] = -np.abs(q[hang, 1]) * .5 - fall
    q[hang, 0] = np.round(q[hang, 0] * 4) / 4 + rng.normal(size=hang.sum()) * .03
    lit[hang] = .5 - fall * .09
    p, dist = project(center + q * radius)
    size = np.clip(np.degrees(radius * .085 / dist) * PPD, .9, 5.0 * SCALE + 1) * rng.uniform(.6, 1.4, count)
    lit *= rng.uniform(.62, 1.15, count)
    dabs.append(np.column_stack([p, dist, size, lit, np.clip(q[:, 0] * .8, -.9, .9), np.clip(q[:, 1] * .6 + .3, -.8, .9)]).astype(np.float32))


def curtain(points, seed):
    """Màn lá/dây rủ dọc mặt dưới cành lớn, cho cảm giác khổng lồ."""
    r = np.random.default_rng(seed)
    for k in range(len(points) // 2):
        p = points[int(r.uniform(.18, 1) * (len(points) - 1))] + r.normal(size=3) * .08
        n = int(130 * SCALE + 20)
        ln = r.uniform(.25, 1.5)
        t = r.random(n) ** .8
        pos = p + np.stack([np.sin(t * 5 + k) * .02 + r.normal(size=n) * .03 * (1.1 - t), -t * ln, r.normal(size=n) * .03], -1)
        px, dist = project(pos)
        size = np.clip(np.degrees(.016 / dist) * PPD, .8, 4) * r.uniform(.7, 1.4, n)
        dabs.append(np.column_stack([px, dist, size, (.62 - .3 * t) * r.uniform(.7, 1.1, n), r.normal(size=n) * .3, np.full(n, .25)]).astype(np.float32))


def flush_dabs():
    d = np.concatenate(dabs)
    print("đốm lá", len(d))
    cls = np.clip(np.round(d[:, 3]).astype(int), 1, 9)
    fields = ((shade, 4), (nx, 5), (ny, 6))
    for s in range(1, 10):
        yy, xx = np.mgrid[-s:s + 1, -s:s + 1]
        keep = np.abs(xx) + np.abs(yy) * 1.25 <= s * 1.05 if s > 1 else (xx >= 0) & (yy >= 0)
        off = np.stack([xx[keep], yy[keep]], -1)
        group = d[cls == s]
        for start in range(0, len(group), 100000):
            g = group[start:start + 100000]
            g = g[np.argsort(-g[:, 2])]  # xa trước, gần đè sau
            for ox, oy in off:
                x, y = g[:, 0].astype(int) + ox, g[:, 1].astype(int) + oy
                ok = (x >= 0) & (y >= 0) & (x < W) & (y < H)
                ok[ok] = g[ok, 2] < depth[y[ok], x[ok]]
                x, y, h = x[ok], y[ok], g[ok]
                depth[y, x] = h[:, 2]
                for buf, col in fields:
                    buf[y, x] = h[:, col]
                alpha[y, x] = 1
                leaf[y, x] = 1
                rune[y, x] = 0


def bezier(p0, p1, p2, p3, n):
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 3 * p0 + 3 * (1 - t) ** 2 * t * p1 + 3 * (1 - t) * t * t * p2 + t ** 3 * p3


def wobble(points, amount, seed):
    n = len(points)
    r = np.random.default_rng(seed)
    t = np.linspace(0, 1, n)
    out = points.copy()
    for k in (2, 4, 7):
        out += (np.sin(t * np.pi * k + r.random() * 6.28) * np.sin(t * np.pi))[:, None] * r.normal(size=3) * amount / k
    return out


strokes = 0


def branch(points, r0, r1, level, glow):
    """Vẽ cành rồi mọc nhánh con; cành càng nhỏ càng rủ và mang lá."""
    global strokes
    strokes += 1
    n = len(points)
    t = np.linspace(0, 1, n)
    radii = r1 + (r0 - r1) * (1 - t) ** .8
    stroke(points, radii, strokes, glow)
    length = np.linalg.norm(np.diff(points, axis=0), axis=1).sum()
    if level >= 3:
        for k in range(4):
            leaf_clump(points[int((n - 1) * (.25 + .25 * k))], length * rng.uniform(.17, .32), 125, .45)
        return
    if level == 0:
        curtain(points, strokes)
    kids = (15, 8, 5)[level]
    for k in range(kids):
        f = .2 + .8 * (k + rng.random()) / kids
        i = min(int(f * (n - 1)), n - 2)
        p = points[i]
        tan = points[i + 1] - p
        tan /= np.linalg.norm(tan)
        side = np.cross(tan, rng.normal(size=3))
        side /= np.linalg.norm(side)
        side[1] = side[1] * .55 + (.35 if level == 0 else .12)
        ln = min(length, 9) * rng.uniform(.28, .52) * (1.2 - f * .55)
        d1 = tan * .55 + side * .85
        end = p + d1 * ln + np.array([0, -.16 * ln * level, 0])
        c = bezier(p, p + d1 * ln * .4 + [0, ln * .10, 0], p + d1 * ln * .8 + [0, ln * .08, 0], end, max(10, 22 - level * 5))
        branch(wobble(c, ln * .13, strokes * 7 + k), max(radii[i] * .62, .012), max(radii[i] * .10, .006), level + 1, glow * .7 if k % 2 else 0.0)


def trunk():
    base = np.array([0.0, -.25, 12.0])
    top = 7.2
    # Thân bện từ nhiều thớ xoắn: đọc ra ngay là đại thụ cổ, không phải cột trơn.
    for k in range(13):
        a = k / 13 * 2 * np.pi
        t = np.linspace(0, 1, 70)
        tw = a + t * 2.3 + np.sin(t * 5 + k) * .12
        spread = 1.02 - .36 * np.sin(np.clip(t * 1.25, 0, 1) * np.pi / 2) + 1.9 * np.exp(-t * 11) + .5 * np.clip(t - .8, 0, 1) ** 1.2
        pts = np.stack([np.cos(tw) * spread, t * top, np.sin(tw) * spread], -1) + base
        r = (.50 - .16 * t) * (1 + .25 * np.sin(k * 2.1))
        stroke(pts, r, 200 + k, 1.0 if k % 2 == 0 else 0.0)
    # Rễ bò ngang chân trời.
    for k in range(16):
        s = -1 if k % 2 else 1
        reach = rng.uniform(2.2, 6.5)
        p0 = base + [s * rng.uniform(.5, 1.3), rng.uniform(.7, 1.7), -rng.uniform(.2, .9)]
        p3 = base + [s * reach, rng.uniform(-.25, .1), -rng.uniform(.0, 2.2)]
        c = bezier(p0, p0 + [s * .5, -.7, -.2], p3 + [-s * reach * .4, rng.uniform(.1, .5), 0], p3, 40)
        stroke(wobble(c, .22, k), np.linspace(.42, .05, 40), 300 + k, .8 if k % 3 == 0 else 0)
    return base + [0, top, 0]


def main():
    crown = trunk()
    # (đích, độ võng lên, bán kính gốc): hai bên trải dọc chân trời, giữa vươn qua đầu người xem.
    limbs = [
        ((-19.0, 3.6, 1.5), 6.4, .52), ((19.5, 4.0, .5), 6.8, .54),
        ((-15.0, 7.0, 1.0), 6.0, .42), ((15.0, 7.4, 2.0), 6.2, .44),
        ((-10.5, 3.7, 12.5), 3.8, .38), ((11.0, 4.0, 13.0), 3.9, .38),
        ((-13.0, 6.2, 9.0), 4.4, .34), ((13.0, 6.6, 9.5), 4.4, .34),
        ((-10.5, 11.0, -3.5), 6.4, .46), ((11.0, 11.6, -3.0), 6.6, .48),
        ((-3.2, 13.0, -4.5), 6.0, .44), ((5.0, 13.6, -1.0), 5.6, .40),
        ((-7.5, 12.5, 5.5), 4.6, .36), ((8.4, 13.2, 6.5), 4.6, .36), ((-1.0, 15.5, 9.0), 3.4, .38),
        ((-6.0, 5.6, 8.0), 2.6, .26), ((6.6, 6.2, 8.4), 2.6, .26), ((2.5, 12.0, 14.0), 2.4, .30),
    ]
    for k, (end, lift, r) in enumerate(limbs):
        end = np.array(end)
        a = np.arctan2(end[2] - crown[2], end[0])
        p0 = crown + np.array([np.cos(a) * .55, -1.1 - .12 * (k % 4), np.sin(a) * .55])
        out = end - p0
        p1 = p0 + out * np.array([.16, 0, .16]) + [0, lift * .62, 0]
        p2 = p0 + out * np.array([.68, .7, .68]) + [0, lift * .6, 0]
        branch(wobble(bezier(p0, p1, p2, end, 64), .55, 900 + k), r * 1.12, .05, 0, 1.0)

    flush_dabs()
    # Độ gần: cành trên đầu rõ hơn, thân xa chìm trong khí quyển.
    near = np.where(alpha > 0, np.clip((14.5 - depth) / 12.0, 0, 1), 0)
    n2 = np.where(alpha > 0, nx, 0)
    write_png("yggdrasil_a.png", np.dstack([n2 * .5 + .5, np.where(alpha > 0, ny, 0) * .5 + .5, shade, alpha]))
    write_png("yggdrasil_b.png", np.dstack([leaf, near, np.zeros_like(leaf), rune]))
    print(W, H, "cành", strokes, "phủ %.3f" % alpha.mean())


main()
