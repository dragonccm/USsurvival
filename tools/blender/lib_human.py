"""Vóc người dùng chung cho Viking, draugr, bộ xương: vị trí khớp, bộ xương, và các ống loft tay chân.
Đổi bề ngang hay chiều dài chỉ cần đổi số ở Human(...): xương, lưới, trọng số và IK đi theo cùng nhau."""
import math
import numpy as np
from lib_mesh import ring, tube
import lib_tex as T


def blend(*pairs):
    """Chuẩn hoá trọng số {xương: w}, bỏ phần quá nhỏ."""
    w = {}
    for b, x in pairs:
        if x > 0.02:
            w[b] = w.get(b, 0) + x
    t = sum(w.values())
    return {b: x / t for b, x in w.items()}


def spine_w(z):
    a, b, c = T.step(1.02, 1.14, z), T.step(1.20, 1.32, z), T.step(1.47, 1.54, z)
    return blend(("hips", 1 - a), ("spine", a * (1 - b)), ("chest", b * (1 - c)), ("neck", c))


class Human:
    """shoulder/hip/knee/ankle: toạ độ bên phải; upper/lower: vectơ cánh tay và cẳng tay ở thế chữ A."""

    def __init__(self, shoulder, upper, lower, hip, knee, ankle, hand=1.0, head_top=1.84):
        self.shoulder = np.array(shoulder)
        self.elbow = self.shoulder + upper
        self.wrist = self.elbow + lower
        self.hip, self.knee, self.ankle = np.array(hip), np.array(knee), np.array(ankle)
        self.hand_size, self.head_top = hand, head_top
        d = np.array(lower) / np.linalg.norm(lower)
        self.hand_dir = d
        g = np.array((0, 1.0, 0)) - d * d[1]
        self.grip_axis = g / np.linalg.norm(g)
        self.palm_in = np.cross(d, self.grip_axis)      # hướng lòng bàn tay (về phía thân) của tay phải
        self.grip = self.wrist + (d * 0.082 + self.palm_in * 0.030) * hand

    def bones(self, skirt=False, cape=None):
        """cape = ba điểm (gốc, giữa, gấu) của áo choàng."""
        b = {"hips": ((0, 0, 0.98), (0, 0, 1.10), None, None),
             "spine": ((0, 0, 1.10), (0, 0.005, 1.27), "hips", None),
             "chest": ((0, 0.005, 1.27), (0, 0, 1.49), "spine", None),
             "neck": ((0, 0, 1.49), (0, 0.015, 1.585), "chest", None),
             "head": ((0, 0.015, 1.585), (0, 0.015, self.head_top), "neck", None)}
        if cape:
            b["cape_1"] = (cape[0], cape[1], "chest", None)
            b["cape_2"] = (cape[1], cape[2], "cape_1", None)
        toe = self.ankle + (0.010, 0.145, -0.068)
        for s in "rl":
            f = (lambda p: tuple(p)) if s == "r" else (lambda p: (-p[0], p[1], p[2]))
            b[f"shoulder_{s}"] = (f((0.035, 0, 1.465)), f(self.shoulder), "chest", None)
            b[f"upper_arm_{s}"] = (f(self.shoulder), f(self.elbow), f"shoulder_{s}", None)
            b[f"forearm_{s}"] = (f(self.elbow), f(self.wrist), f"upper_arm_{s}", None)
            b[f"wrist_{s}"] = (f(self.wrist), f(self.wrist + self.hand_dir * 0.10), f"forearm_{s}", None)
            # Xương gắn vũ khí: gốc ở tâm nắm tay, +Y dọc cán về phía ngón cái, -Z về phía các ngón.
            b[f"hand_{s}"] = (f(self.grip), f(self.grip + self.grip_axis * 0.08), f"wrist_{s}", f(-self.hand_dir))
            b[f"thigh_{s}"] = (f(self.hip), f(self.knee), "hips", None)
            b[f"shin_{s}"] = (f(self.knee), f(self.ankle), f"thigh_{s}", None)
            b[f"foot_{s}"] = (f(self.ankle), f(toe), f"shin_{s}", None)
            if skirt:
                # Vạt áo có xương riêng, xoay quanh khớp háng: phía trước luôn nằm ngoài đùi đang nhấc cao nhất.
                h = self.hip
                b[f"skirt_f_{s}"] = (f(h), f(h + (0, 0.16, -0.26)), "hips", None)
                b[f"skirt_b_{s}"] = (f(h), f(h + (0, -0.16, -0.26)), "hips", None)
        return b

    def held(self, blade, shaft, side=0.0, hand="r"):
        """Điểm trong hệ của nắm tay (theo hướng ngón, dọc cán, sang phía mu bàn tay) -> toạ độ thế dựng."""
        p = self.grip + self.hand_dir * blade + self.grip_axis * shaft - self.palm_in * side
        return tuple(p * ((1 if hand == "r" else -1), 1, 1))

    def leg_axis(self, z):
        h, k, a = self.hip, self.knee, self.ankle
        return h + (k - h) * (h[2] - z) / (h[2] - k[2]) if z > k[2] else k + (a - k) * (k[2] - z) / (k[2] - a[2])

    def leg(self, m, s, spec, rect, sides=10, mat="body"):
        """spec: (z, nửa rộng, nửa dày, lệch trước/sau) từ háng xuống cổ chân."""
        x = 1 if s == "r" else -1
        rings, w = [], []
        for z, a, b, dy in spec:
            c = self.leg_axis(z)
            rings.append([(x * p[0], p[1], p[2]) for p in ring((c[0], c[1] + dy, z), a, b, sides, 2.2)])
            k, h = T.step(0.445, 0.585, z), T.step(0.80, 0.97, z) * 0.45
            w.append(blend((f"thigh_{s}", k * (1 - h)), ("hips", h), (f"shin_{s}", 1 - k)))
        z0, z1 = spec[-1][0], spec[0][0]
        m.loft(rings[::-1], rect, mat, weights=w[::-1], v=[(z - z0) / (z1 - z0) for z, *_ in spec][::-1], flip=x < 0)

    def boot(self, m, s, rect, tube_spec, foot_spec, sides=10, mat="body"):
        """tube_spec: ống giày (z, a, b, y). foot_spec: tiết diện đứng từ gót tới mũi (y, nửa rộng, trên, dưới)."""
        x, ax = (1 if s == "r" else -1), self.ankle[0]
        rings, w = [], []
        for z, a, b, y in tube_spec:
            rings.append([(x * p[0], p[1], p[2]) for p in ring((ax, y, z), a, b, sides, 2.2)])
            k = T.step(0.06, 0.16, z)
            w.append(blend((f"foot_{s}", 1 - k), (f"shin_{s}", k)))
        if rings:
            m.loft(rings, (rect[0], rect[1] + 0.10, rect[2], rect[3]), mat, weights=w, v=[0, 0.3, 0.62, 0.95, 1], flip=x < 0)
        rings = []
        for y, half, top, bot in foot_spec:
            cx = ax + (y + 0.02) * 0.09
            prof = ((-0.92, 0), (0.92, 0), (1, 0.42), (0.62, 0.95), (0, 1.0), (-0.62, 0.95), (-1, 0.42))
            rings.append([(x * (cx + half * px), y, bot + (top - bot) * pz) for px, pz in prof])
        # Lùi 4 texel khỏi mép atlas, nếu không gót lấy mẫu cuộn sang ô bên cạnh.
        m.loft(rings, (rect[0], rect[1] + 0.016, rect[2], rect[1] + 0.13), mat, weights=[{f"foot_{s}": 1.0}] * len(rings), cap0=True, cap1=True, flip=x > 0)

    def tube(self, path, radii, x, n=8):
        """Ống dựng ở bên phải rồi lật sang trái khi x = -1."""
        return [[(x * p[0], p[1], p[2]) for p in r] for r in tube(path, radii, n, ref=(0, 1, 0))]

    def arm(self, m, s, rad, rect, sides=10, mat="body"):
        """rad: 10 bán kính (ngang, dày) từ hốc vai tới cổ tay."""
        x = 1 if s == "r" else -1
        sh, el = self.shoulder, self.elbow
        up, lo = el - sh, self.wrist - el
        pts = [sh - up * 0.30, sh + up * 0.02, sh + up * 0.35, sh + up * 0.74, el - up * 0.09, el + (0, -0.006, 0), el + lo * 0.12,
               el + lo * 0.34, el + lo * 0.70, el + lo * 0.97]
        u, f, c, h = f"upper_arm_{s}", f"forearm_{s}", f"shoulder_{s}", "chest"
        w = [blend((c, 0.5), (h, 0.5)), blend((u, 0.45), (c, 0.45), (h, 0.10)), blend((u, 0.92), (c, 0.08)), {u: 1.0}, blend((u, 0.80), (f, 0.20)), blend((u, 0.5), (f, 0.5)),
             blend((u, 0.18), (f, 0.82)), {f: 1.0}, {f: 1.0}, blend((f, 0.6), (f"wrist_{s}", 0.4))]
        m.loft(self.tube(pts, rad, x, sides), rect, mat, weights=w, flip=x < 0)

    def hand(self, m, s, rect, mat="body", thin=1.0):
        """Nắm tay: lòng bàn tay rồi bốn ngón gập quanh tâm nắm, chừa lỗ cho cán vũ khí."""
        x, q = (1 if s == "r" else -1), self.hand_size
        o, d, inn, g = self.wrist, self.hand_dir * q, self.palm_in * q, self.grip_axis * q
        k = q * thin
        path = [o - d * 0.012, o + d * 0.030 - inn * 0.002, o + d * 0.078 - inn * 0.006, o + d * 0.118 + inn * 0.014, o + d * 0.112 + inn * 0.052, o + d * 0.074 + inn * 0.062]
        half = [(a * k, b * q) for a, b in ((0.028, 0.036), (0.020, 0.042), (0.018, 0.047), (0.017, 0.046), (0.015, 0.043), (0.011, 0.038))]
        w = [blend((f"wrist_{s}", 0.7), (f"forearm_{s}", 0.3))] + [{f"wrist_{s}": 1.0}] * 5
        m.loft(self.tube(path, half, x, 6), rect, mat, weights=w, cap1=True, flip=x < 0)
        thumb = [o + d * 0.028 + g * 0.030 + inn * 0.010, o + d * 0.066 + g * 0.056 + inn * 0.030, o + d * 0.094 + g * 0.046 + inn * 0.054]
        m.loft(self.tube(thumb, [0.017 * k, 0.016 * k, 0.010 * k], x, 4), rect, mat, weights=[{f"wrist_{s}": 1.0}] * 3, cap1=True, flip=x < 0)


def skirt_w(p, k):
    """Trọng số vạt áo: k tăng dần xuống gấu, chia trước/sau và trái/phải mềm qua đường giữa để không rách."""
    r, f = T.step(-0.12, 0.12, p[0]), T.step(-0.11, 0.09, p[1])
    return blend(("hips", 1 - k), ("skirt_f_r", k * f * r), ("skirt_f_l", k * f * (1 - r)), ("skirt_b_r", k * (1 - f) * r), ("skirt_b_l", k * (1 - f) * (1 - r)))


def skirt(m, spec, rect, sides=16, folds=8, fold=0.028, ragged=None, mat="body", v=None):
    """spec: (z, a, b, k) từ thắt lưng xuống gấu, vòng cuối gập vào trong làm mặt trái. ragged(j) = độ dài gấu rách."""
    rings, w = [], []
    last = len(spec) - 2
    for i, (z, a, b, k) in enumerate(spec):
        f = 0.0 if i < 2 else fold * (i - 1) / 3
        r = ring((0, 0, z), a, b, sides, 2.3, bump=lambda t, f=f: 1 + f * math.cos(folds * (t + math.pi / 2)))
        drop = lambda j: (ragged(j) if ragged else (0.018 if j % 2 else -0.018)) if i == last else 0.0
        r = [(x, y, zz + drop(j)) for j, (x, y, zz) in enumerate(r)]
        rings.append(r)
        w.append([skirt_w(p, k) for p in r])
    m.loft(rings, rect, mat, weights=w, v=v or [1, 0.78, 0.50, 0.24, 0.0, 0.03], flip=True)
