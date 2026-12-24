"""Nhân vật chính: đầu, tay, quần áo lấy từ hai gói CC0 của Quaternius (hero_source.py), uốn về thế dựng của game, đổi trọng số sang bộ xương 27 khúc.
Vạt áo, áo choàng, áo lông, mũ, bím tóc, xà cạp là đồ tự dựng ở cuối file."""
import math
import numpy as np
import hero_bake as B
import hero_source as H
import lib_tex as T
from lib_human import Human, blend, skirt_w
from lib_mesh import Mesh, ring, tube


class Hero(Human):
    """Thân của gói Quaternius: vai cao hơn, cẳng chân dài hơn vóc cũ. Bàn tay phải nắm lòng tay về phía thân."""

    def __init__(self, **kw):
        super().__init__(**kw)
        self.palm_in = -self.palm_in
        # Tâm cán vũ khí trong nắm tay, đo từ lưới bàn tay đã khép ngón.
        self.grip = self.wrist + (self.hand_dir * 0.117 + self.palm_in * 0.026) * self.hand_size

    def bones(self, skirt=False, cape=None):
        b = super().bones(skirt, cape)
        b.update({"hips": ((0, 0, 0.99), (0, 0, 1.10), None, None), "spine": ((0, 0, 1.10), (0, 0.005, 1.28), "hips", None), "chest": ((0, 0.005, 1.28), (0, -0.005, 1.535), "spine", None),
                  "neck": ((0, -0.005, 1.535), (0, 0.018, 1.632), "chest", None), "head": ((0, 0.018, 1.632), (0, 0.018, self.head_top), "neck", None)})
        for s, x in (("r", 1), ("l", -1)):
            b[f"shoulder_{s}"] = ((x * 0.035, 0.0, 1.485), *b[f"shoulder_{s}"][1:])
        return b


BODY = Hero(shoulder=(0.216, -0.029, 1.470), upper=(0.1892, -0.0129, -0.1938), lower=(0.1760, 0.0405, -0.1912),
            hip=(0.118, 0, 0.990), knee=(0.131, 0.012, 0.553), ankle=(0.146, -0.036, 0.096), hand=1.04, head_top=1.87)
CURL = {"index": (62, 82, 58), "middle": (68, 84, 58), "ring": (72, 84, 58), "pinky": (76, 82, 56)}
THUMB = ((((0, 1, 0), -8), ((0, 0, 1), -12)), (((0, 1, 0), -14), ((0, 0, 1), -8)), (((0, 1, 0), -20),))


def bones():
    return BODY.bones(skirt=True, cape=((0, -0.170, 1.46), (0, -0.236, 1.08), (0, -0.278, 0.70)))


# --- Trọng số -----------------------------------------------------------------------------

DIRECT = {"root": "hips", "pelvis": "hips", "spine_01": "spine", "spine_03": "chest", "neck_01": "neck", "Head": "head", "clavicle": "shoulder", "upperarm": "upper_arm", "thigh": "thigh", "calf": "shin", "foot": "foot", "ball": "foot"}


def weights(src, part):
    """65 xương nguồn -> xương của game: cẳng tay chia độ vặn sang wrist, ngón tay theo wrist, tối đa 4 ảnh hưởng."""
    names = list(bones())
    out = np.zeros((len(part.t), len(names)))
    z = part.t[:, 2]
    for i, b in enumerate(src.names):
        w = part.w[:, i]
        if not w.any():
            continue
        base, _, side = b.rpartition("_") if b[-2:] in ("_r", "_l") else (b, "", "")
        base = base.replace("_leaf", "")
        if b == "spine_02":
            k = T.step(1.20, 1.38, z)
            out[:, names.index("spine")] += w * (1 - k)
            out[:, names.index("chest")] += w * k
        elif base == "lowerarm":
            a, e = src.joints[f"lowerarm_{side}"][0], src.joints[f"hand_{side}"][0]
            k = 0.45 * T.step(0.50, 1.0, (part.t[:, 0] - a) / (e - a))
            out[:, names.index(f"forearm_{side}")] += w * (1 - k)
            out[:, names.index(f"wrist_{side}")] += w * k
        else:
            to = DIRECT.get(base) or DIRECT.get(b) or "wrist"
            out[:, names.index(f"{to}_{side}" if side else to)] += w
    out[out < np.sort(out, 1)[:, -4:-3]] = 0
    out[out < 0.02] = 0
    return names, out / out.sum(1, keepdims=True)


# --- Các mảnh lấy từ gói -------------------------------------------------------------------

def sturdy(part):
    """Eo dày như thùng rượu thay cho eo chữ V thể hình: nở ngang và trước sau quanh trục thân."""
    x, y, z = part.t.T
    k = T.step(1.00, 1.14, z) * (1 - T.step(1.24, 1.42, z)) * (1 - T.step(0.24, 0.30, np.abs(x)))
    part.t[:, 0] *= 1 + 0.13 * k
    part.t[:, 1] = (y - 0.005) * (1 + 0.13 * k) + 0.005
    return part


def cuffed(part):
    """Cổ tay thon lại phía trong để chui gọn vào ống hộ uyển."""
    x = part.t[:, 0]
    k = 1 - 0.42 * T.step(0.755, 0.700, np.abs(x))
    part.t[:, 1:] = (-0.018, 1.470) + (part.t[:, 1:] - (-0.018, 1.470)) * k[:, None]
    return part


def beard(part):
    """Râu ngắn của gói -> râu quai nón đầy, xuôi xuống ngực và hơi chìa ra trước."""
    x, y, z = part.t.T
    k = np.clip((1.665 - z) / 0.08, 0, 2)
    part.t = np.stack([x * (1.03 + 0.05 * k), y + 0.014 * k * (y > 0.06), z - 0.075 * k ** 1.2 * T.step(0.02, 0.10, y)], 1)
    return part


def locks(part):
    """Tóc dài: bỏ mái che trán, nới cho vừa sọ, nhấc lên để chân tóc chui vào mũ."""
    part.where(lambda c: ~((c[:, 1] > 0.085) & (c[:, 2] > 1.60)))
    c = np.array((0, 0.02, 1.70))
    part.t = c + (part.t - c) * (1.02, 1.03, 1.04) + (0, -0.006, 0.012)
    return part


def parts():
    """Các mảnh đã cắt chỗ khuất, bớt lưới và uốn về thế dựng."""
    src = H.Source()
    bend = H.Bend(src, BODY, CURL, THUMB, limb=(1.04, 1.04), hand=BODY.hand_size, foot=(1.0, 0.94))
    ax = lambda c: np.abs(c[:, 0])
    man = lambda: src.load("Superhero_Male_FullBody", "skin", "skin", "SuperHero")
    out = [B.decimate(man().where(lambda c: (c[:, 2] > 1.50) & (c[:, 2] < 1.815) & (ax(c) < 0.105)), 0.85),
           cuffed(B.decimate(man().where(lambda c: ax(c) > 0.690), 0.75)),
           src.load("Superhero_Male_FullBody", "eye", "eye", "Eyes").where(lambda c: c[:, 1] > 0.098),
           B.decimate(src.load("Eyebrows_Regular", "brow", "hair1"), 0.4),
           B.decimate(beard(src.load("Hair_Beard", "beard", "hair1")), 0.9, 60),
           locks(src.load("Hair_Long", "hair", "hair2"))]
    body = [src.load("Male_Peasant_Body", "tunic", "peasant").where(lambda c: c[:, 2] > 1.035),
            src.load("Male_Peasant_Legs", "trousers", "peasant"),
            B.decimate(src.load("Male_Peasant_Feet", "boots", "peasant"), 0.85),
            src.load("Male_Ranger_Arms", "sleeve", "ranger").where(lambda c: (ax(c) < 0.62) & (ax(c) > 0.24)),
            B.decimate(src.load("Male_Ranger_Arms_Bracer", "bracer", "ranger"), 0.36)]
    for p in out + body:
        bend(sturdy(p))
    return src, out, body


class HeroMesh(Mesh):
    """Lưới gộp: nhận cả mảnh numpy lẫn ống loft; pháp tuyến của mảnh giữ nguyên bản."""

    def add(self, part, w, mat, uv):
        """uv: (số tam giác, 3, 2)."""
        base, uv = len(self.verts), iter(uv)
        for p, k, n in zip(part.p, w, part.n):
            self.vert(p, k, normal=n)
        for f in part.f:
            self.face([base + i for i in f], [tuple(c) for c in next(uv)], mat)


# --- Đồ tự dựng (atlas "gear") ---------------------------------------------------------------

CAPE, FUR, SKIRT, HELM = (0, 0, .5, .625), (0, .625, .5, 1), (.5, 0, 1, .3125), (.5, .3125, 1, .5625)
FEATHER, BRONZE, BRAID, LINING, POUCH = (.5, .5625, .75, .8125), (.75, .5625, 1, .6875), (.75, .6875, 1, .8125), (.5, .8125, .75, 1), (.75, .8125, 1, 1)
HW = {"head": 1.0}


def wrapped(m, rings, rect, reps, **kw):
    """Loft mà texture lặp gương reps lần quanh vòng, để độ nét bằng quần áo."""
    first = len(m.faces)
    ids = m.loft(rings, rect, "gear", **kw)
    span = rect[2] - rect[0]
    for i in range(first, len(m.faces)):
        k = [(u - rect[0]) / span * reps for u, _ in m.uvs[i]]
        cell = math.floor(sum(k) / len(k))
        m.uvs[i] = [(rect[0] + span * (x - cell if cell % 2 == 0 else 1 - (x - cell)), v) for x, (_, v) in zip(k, m.uvs[i])]
    return ids


def skirt(m):
    """Vạt áo dài tới giữa đùi, nối tiếp thân áo dưới thắt lưng; hai mặt, nếp gấp tăng dần."""
    n, cy = 32, 0.036
    spec = ((1.080, 0.186, 0.152, 0.0), (1.02, 0.206, 0.172, 0.08), (0.94, 0.228, 0.194, 0.45), (0.86, 0.242, 0.210, 0.85), (0.78, 0.253, 0.222, 1.0), (0.695, 0.262, 0.232, 1.0), (0.710, 0.252, 0.222, 1.0), (0.91, 0.222, 0.188, 0.55))
    rings, w = [], []
    for i, (z, a, b, k) in enumerate(spec):
        f = 0.048 * min(i, 5) / 5
        r = ring((0, cy, z), a, b, n, 2.25, bump=lambda t, f=f: 1 + f * math.cos(8 * (t + math.pi / 2)) + f * 0.4 * math.sin(5 * t))
        rings.append(r)
        w.append([skirt_w(p, k) for p in r])
    wrapped(m, rings, SKIRT, 2, weights=w, v=[1, 0.86, 0.65, 0.42, 0.20, 0.0, 0.03, 0.55], flip=True)


def mantle_w(p):
    a = T.step(0.13, 0.34, abs(p[0]))
    s = "r" if p[0] > 0 else "l"
    return blend(("chest", 1 - 0.80 * a), (f"shoulder_{s}", 0.36 * a), (f"upper_arm_{s}", 0.44 * a))


def mantle(m, body):
    """Áo lông ba lớp ôm vai: mỗi vòng được đẩy ra ngoài thân áo nên không bị xuyên."""
    n = 48
    layers = (((1.530, 0.200, 0.155, 0.01), (1.548, 0.262, 0.180, 0.020), (1.500, 0.312, 0.198, 0.050), (1.400, 0.326, 0.210, 0.075)),
              ((1.545, 0.160, 0.140, 0.0), (1.572, 0.205, 0.165, 0.012), (1.548, 0.258, 0.182, 0.030), (1.465, 0.292, 0.198, 0.058)),
              ((1.555, 0.104, 0.104, 0.0), (1.582, 0.142, 0.138, 0.004), (1.590, 0.182, 0.158, 0.012), (1.525, 0.232, 0.178, 0.034)))
    for li, layer in enumerate(layers):
        rings, w = [], []
        for i, (z, a, b, sag) in enumerate(layer):
            hem = i == len(layer) - 1
            out = []
            for j, p in enumerate(ring((0, 0.018, z), a, b, n, 2.1)):
                front = math.exp(-(p[0] / 0.075) ** 2) if p[1] > 0.018 else 0.0
                tooth = ((-0.026, 0.013, -0.012, 0.016)[(j + li) % 4] if hem else 0.005 * (-1) ** (j + i))
                q = np.array((p[0], p[1], p[2] - sag * (abs(p[0]) / a) ** 2 + tooth + front * (0.045 if hem else -0.045)))
                near, nrm, _, _ = body.find_nearest(q.tolist())
                gap = (q - np.array(near)) @ np.array(nrm)
                want = 0.012 + 0.010 * li + 0.012 * (i in (1, 2))
                if gap < want:
                    q = q + np.array(nrm) * (want - gap)
                out.append(q)
            rings.append(out)
            w.append([mantle_w(p) for p in out])
        half = 0.5 * (li % 2)
        rect = (FUR[0], FUR[1] + (FUR[3] - FUR[1]) * half, FUR[2], FUR[1] + (FUR[3] - FUR[1]) * (half + 0.5))
        first = len(m.faces)
        wrapped(m, rings, rect, 6, weights=w, v=[1, 0.72, 0.40, 0.0], flip=True)
        # Hở cổ hình chữ V trước ngực cho thấy râu và nẹp áo.
        for i in range(len(m.faces) - 1, first - 1, -1):
            q = np.mean([m.verts[k] for k in m.faces[i]], axis=0)
            if q[1] > 0.05 and abs(q[0]) < 0.050 + 0.10 * T.step(1.42, 1.60, q[2]):
                del m.faces[i], m.uvs[i], m.mats[i]
    # Lớp tối sau các lọn tóc, để kẽ tóc không nhìn xuyên sang bên kia.
    back = [[(a * math.cos(t), 0.004 + b * math.sin(t), z) for t in [math.radians(-200 + 220 * k / 9) for k in range(10)]] for z, a, b in ((1.775, 0.084, 0.082), (1.68, 0.086, 0.088), (1.58, 0.092, 0.098))]
    m.loft(back, LINING, "gear", weights=[HW, HW, blend(("head", 0.5), ("chest", 0.5))], close=False, flip=True)
    for x in (-1, 1):       # trâm cài đồng giữ áo choàng
        c = np.array((x * 0.118, 0.0, 1.445))
        near, nrm, _, _ = body.ray_cast((c[0], 0.6, c[2]), (0, -1, 0))
        disc(m, np.array((c[0], near[1] + 0.034, c[2])), 0.033, 0.014, {"chest": 1.0})


def disc(m, c, r, bulge, w, n=10):
    """Đĩa đồng nổi hướng ra trước."""
    rings = [[(c[0] + k * r * math.cos(2 * math.pi * i / n), c[1] + y, c[2] + k * r * math.sin(2 * math.pi * i / n)) for i in range(n)] for k, y in ((1.0, -0.012), (1.0, 0.0), (0.72, bulge * 0.7), (0.70, bulge * 0.35), (0.30, bulge))]
    m.shell(rings, BRONZE, "gear", weights=[w] * 5, v=[0.1, 0.3, 0.6, 0.5, 0.9], cap1=True)


def cape(m):
    """Áo choàng tới bắp chân: hai mặt, nếp gấp dọc xoè dần xuống gấu."""
    cols = 13
    rows = ((1.500, 0.205, -0.128), (1.40, 0.262, -0.176), (1.28, 0.292, -0.206), (1.14, 0.312, -0.228), (1.00, 0.330, -0.246), (0.86, 0.346, -0.262), (0.72, 0.360, -0.276), (0.60, 0.370, -0.286))
    last = len(rows) - 1
    for back in (True, False):
        rings, w = [], []
        for i, (z, half, y) in enumerate(rows):
            r = []
            for j in range(cols):
                t = j / (cols - 1) * 2 - 1
                fold = (0.027 * math.cos(t * math.pi * 3) + 0.006 * math.sin(t * 9)) * min(1, i / 3)
                r.append((t * half, y + 0.085 * t * t * (1 - 0.30 * i / last) - fold + (0 if back else 0.008), z - (0.030 * (1 - t * t) if i == last else 0)))
            rings.append(r)
            a, b = T.step(1.46, 1.16, z), T.step(1.18, 0.98, z)
            w.append(blend(("chest", 1 - a), ("cape_1", a * (1 - b)), ("cape_2", a * b)))
        m.loft(rings, CAPE if back else LINING, "gear", weights=w, close=False, v=[(z - 0.60) / 0.90 for z, *_ in rows], flip=back)


def helmet(m):
    """Mũ hở mặt: chỏm sắt bốn mảnh, đai và sống đồng, mấu che trán ngắn, cánh đồng ép sát hai bên."""
    n, y0 = 24, 0.027
    spec = ((1.766, 0.0950, 0.1160), (1.768, 0.1035, 0.1250), (1.800, 0.1020, 0.1235), (1.806, 0.0965, 0.1170), (1.838, 0.0890, 0.1080), (1.868, 0.0690, 0.0850), (1.888, 0.0400, 0.0500), (1.897, 0.0100, 0.0120))
    tilt = lambda y, z: z + 0.10 * (y - y0) * (1.9 - z) / 0.13 - 0.004
    wrapped(m, [[(x, y, tilt(y, z)) for x, y, _ in ring((0, y0, z), a, b, n, 2.05)] for z, a, b in spec], HELM, 2, weights=[HW] * len(spec), v=[0, 0.03, 0.27, 0.32, 0.56, 0.78, 0.93, 1.0], cap1=True)
    for axis in ((0, 1), (1, 0)):
        pts = []
        for k in range(9):
            t = math.radians(16 + 148 * k / 8)
            c, h = math.cos(t), math.sin(t)
            r = 0.121 if axis[1] else 0.100
            y = y0 + axis[1] * r * c
            pts.append((axis[0] * r * c, y, tilt(y, 1.786 + 0.113 * h)))
        m.shell(tube(pts, [(0.010, 0.007)] * 9, 4, ref=(axis[1], axis[0], 0)), BRONZE, "gear", weights=[HW] * 9)
    m.shell(tube([(0, 0.156, 1.806), (0, 0.157, 1.786), (0, 0.161, 1.766), (0, 0.160, 1.759)], [(0.017, 0.006), (0.013, 0.007), (0.011, 0.007), (0.003, 0.003)], 4, ref=(0, 1, 0)), BRONZE, "gear", weights=[HW] * 4)
    # Cánh: bốn lông vũ dẹt, xoè từ núm tròn sau thái dương.
    for x in (-1, 1):
        root = np.array((x * 0.104, 0.040, 1.796))
        for k, (deg, long_) in enumerate(((56, 0.128), (39, 0.138), (22, 0.126), (6, 0.100))):
            a = math.radians(deg)
            d = np.array((x * 0.16, -math.cos(a), math.sin(a)))
            pts = [root + d * long_ * t + np.array((x * (0.004 * k + 0.018 * t * t), 0, -0.018 * k * (1 - t) * 0.4)) for t in (0, 0.35, 0.75, 1.0)]
            m.shell(tube(pts, [(0.009, 0.005), (0.017, 0.005), (0.013, 0.004), (0.002, 0.001)], 4, ref=(1, 0, 0)), FEATHER, "gear", weights=[HW] * 4, v=[0, 0.35, 0.75, 1])
        rings = [[(root[0] + x * o, root[1] + r * math.cos(t), root[2] + r * math.sin(t)) for t in [2 * math.pi * i / 10 for i in range(10)]] for r, o in ((0.026, -0.008), (0.025, 0.010), (0.012, 0.019))]
        m.shell(rings, BRONZE, "gear", weights=[HW] * 3, v=[0.1, 0.5, 0.9], cap1=True)


def plait(m, path, thick, w, rings=11):
    """Bím tóc: ống phình thót theo từng nút bện, vòng đồng gần ngọn, chòm nhỏ ở cuối."""
    p = np.array(path, float)
    t = np.linspace(0, len(p) - 1, rings)
    pts = np.stack([np.interp(t, np.arange(len(p)), p[:, i]) for i in range(3)], 1)
    k = t / t[-1]
    rad = [thick * (1.06 - 0.35 * a) * (1.0 if i % 2 else 0.78) for i, a in enumerate(k)]
    rad[-1], rad[-2] = 0.002, thick * 0.55
    m.shell(tube(pts, rad, 6, ref=(0, 1, 0)), BRAID, "gear", weights=[w(a) for a in k], v=list(k))
    c = [pts[-3] * (1 - s) + pts[-2] * s for s in (0.1, 0.5, 0.9)]
    m.shell(tube(c, [thick * 0.72, thick * 0.92, thick * 0.72], 6, ref=(0, 1, 0)), BRONZE, "gear", weights=[w(k[-3])] * 3)


def braids(m):
    down = lambda a: blend(("head", 1 - 0.75 * T.step(0.35, 0.95, a)), ("chest", 0.75 * T.step(0.35, 0.95, a)))
    for x in (-1, 1):
        plait(m, [(x * 0.082, 0.076, 1.800), (x * 0.095, 0.082, 1.715), (x * 0.103, 0.100, 1.630), (x * 0.106, 0.162, 1.560), (x * 0.098, 0.206, 1.470)], 0.0165, down)
    chin = lambda a: blend(("head", 1 - 0.5 * a), ("chest", 0.5 * a))
    plait(m, [(0, 0.140, 1.560), (0, 0.178, 1.500), (0, 0.206, 1.440), (0, 0.222, 1.385)], 0.0215, chin, 9)


def pouch(m):
    c = np.array((0.182, 0.115, 0.995))
    rings = [ring(c + (0, 0, z), a, b, 8, 3) for z, a, b in ((-0.066, 0.024, 0.026), (-0.045, 0.042, 0.040), (0.03, 0.038, 0.036), (0.058, 0.024, 0.026))]
    m.shell(rings, POUCH, "gear", weights=[blend(("hips", 0.7), ("skirt_f_r", 0.3))] * 4, cap0=True, cap1=True)


def gear(m, body):
    """body: BVHTree của quần áo đã uốn, để đồ khoác nằm ngoài nó."""
    skirt(m), pouch(m), cape(m), mantle(m, body), helmet(m), braids(m)


def build(paint, sizes):
    """paint: module viking_paint. sizes: cạnh atlas của {"body", "cloth"}. Trả về lưới và texture của hai atlas ghép."""
    from mathutils.bvhtree import BVHTree
    src, flesh, clothes = parts()
    m, maps = HeroMesh(), {}
    for mat, group in (("body", flesh), ("cloth", clothes)):
        maps[mat], uvs = B.atlas(group, sizes[mat], paint.recolor, paint.DENSITY)
        for p, uv in zip(group, uvs):
            names, w = weights(src, p)
            if p.look in ("hair", "beard"):      # ngọn tóc nằm trên áo lông thì theo ngực một phần
                k = T.step(1.60, 1.50, p.p[:, 2]) * (0.6 if p.look == "hair" else 0.35)
                w = w * (1 - k[:, None])
                w[:, names.index("chest")] += k
            m.add(p, [{names[i]: r[i] for i in np.nonzero(r)[0]} for r in w], mat, uv)
            print(f"     {p.look}: {len(p.f)} tam giac")
    v, f, at = [], [], 0
    for p in clothes:
        if p.look in ("tunic", "sleeve", "trousers"):
            v.append(p.p), f.append(p.f + at)
            at += len(p.p)
    gear(m, BVHTree.FromPolygons(np.concatenate(v).tolist(), np.concatenate(f).tolist()))
    return m, maps
