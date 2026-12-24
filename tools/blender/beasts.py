"""Loài mới nắn từ bộ xương thú có sẵn (animals.py): đổi tỉ lệ từng khúc xương, đắp bướu, thêm sừng, nanh, bờm rồi vẽ lông riêng.
Góc xoay của clip gốc giữ nguyên nên dáng đi vẫn thật; chân dài ngắn bao nhiêu thì nhịp nhún co giãn bấy nhiêu."""
import math
import bpy
import bmesh
import numpy as np
from mathutils import Vector
import animals as Z
import animals_paint as P
import beasts_coat as C
import lib_anim as A
import lib_scene as S
from lib_mesh import Mesh, tube
from lib_rig import Rig, rot

LIMBS = {"fore_upper": "fore_lower", "fore_lower": "fore_foot", "hind_thigh": "hind_shin", "hind_shin": "hind_lower", "hind_lower": "hind_foot"}
NEXT = {**LIMBS, "neck_1": "neck_2", "neck_2": "neck_3", "neck_3": "head"}
GROUPS = {"legs": tuple(LIMBS), "torso": ("hips", "spine_1", "spine_2", "chest"), "neck": ("neck_1", "neck_2", "neck_3"),
          "tail": ("tail_1", "tail_2", "tail_3", "tail_4"), "ears": ("ear_1", "ear_2"), "feet": ("fore_foot", "hind_foot"),
          "hocks": ("fore_shoulder", "hind_hip")}
HERD, HUNT, BITE, BUTT = Z.HERD, Z.HUNT, Z.BITE, Z.BUTT


def base_of(name):
    return name[:-2] if name.endswith(("_l", "_r")) else name


def spread(table):
    """Trải khoá nhóm ("legs", "neck"...) ra từng xương; khoá riêng ghi đè khoá nhóm."""
    out = {}
    for k in sorted(table, key=lambda k: k not in GROUPS):
        for b in GROUPS.get(k, (k,)):
            out[b] = table[k]
    return out


class Morph:
    """seg: {xương: (x, y, z)} co giãn theo trục, hoặc {xương chi: (dài, dày)}; bend: {xương: độ} gập quanh trục X ở tư thế nghỉ."""

    def __init__(self, bones, seg, bend, fore_foot=None):
        self.old = {n: np.array(b[0]) for n, b in bones.items()}
        self.tip = {n: np.array(b[1]) for n, b in bones.items()}
        self.bones = bones
        seg, bend = spread(seg), spread(bend)
        self.scale, self.turn = {}, {}
        for n, (_, _, parent, _) in bones.items():
            s = seg.get(base_of(n), (1, 1, 1))
            if len(s) == 2:
                side = n[-2:] if n != base_of(n) else ""
                a = self.old[NEXT[base_of(n)] + side] - self.old[n]
                a /= np.linalg.norm(a)
                self.scale[n] = s[0] * np.outer(a, a) + s[1] * (np.eye(3) - np.outer(a, a))
            else:
                self.scale[n] = np.diag(np.array(s, float))
            r = rot((1, 0, 0), bend.get(base_of(n), 0))
            self.turn[n] = (self.turn[parent] if parent else np.eye(3)) @ r
        self.place()
        # Hạ cả thân cho cổ chân sau về đúng độ cao, rồi co giãn chân trước cho chạm đất.
        foot = "hind_foot_l"
        lift = self.old[foot][2] * self.scale[foot][2, 2] - self.new[foot][2]
        self.root_shift = np.array((0, 0, lift))
        self.place()
        want = self.old["fore_foot_l"][2] * self.scale["fore_foot_l"][2, 2]
        for _ in range(4):
            top, low = self.new["fore_upper_l"][2], self.new["fore_foot_l"][2]
            k = (top - want) / (top - low)
            for s in "lr":
                for b in ("fore_upper_", "fore_lower_"):
                    a = self.old[LIMBS[b[:-1]] + "_" + s] - self.old[b + s]
                    a /= np.linalg.norm(a)
                    self.scale[b + s] = self.scale[b + s] @ (np.eye(3) + (k - 1) * np.outer(a, a))
            self.place()
        hip = lambda t: t["hind_thigh_l"][2]
        self.pace = hip(self.new) / hip(self.old)

    root_shift = np.zeros(3)

    def place(self):
        self.new = {}
        for n, (_, _, parent, _) in self.bones.items():
            if parent is None:
                self.new[n] = self.old[n] * (1, 1, 1) + self.root_shift * 0
                continue
            shift = self.root_shift if self.bones[parent][2] is None else 0
            self.new[n] = self.new[parent] + self.turn[parent] @ self.scale[parent] @ (self.old[n] - self.old[parent]) + shift

    def rig_bones(self):
        out = {}
        for n, (_, _, parent, z) in self.bones.items():
            way = self.turn[n] @ (self.tip[n] - self.old[n])
            out[n] = (tuple(self.new[n]), tuple(self.new[n] + way), parent, z)
        return out

    def points(self, co, weights):
        """Nắn lưới theo bộ xương mới, trộn mượt bằng chính trọng số của từng đỉnh."""
        out = np.zeros_like(co)
        for i, w in enumerate(weights):
            for n, k in w.items():
                out[i] += k * (self.new[n] + self.turn[n] @ self.scale[n] @ (co[i] - self.old[n]))
        return out


def weights_of(ob):
    names = {g.index: g.name for g in ob.vertex_groups}
    out = []
    for v in ob.data.vertices:
        w = {names[g.group]: g.weight for g in v.groups if g.weight > 0}
        t = sum(w.values())
        out.append({n: k / t for n, k in w.items()})
    return out


def coords(ob):
    return np.array([v.co for v in ob.data.vertices])


def put(ob, co):
    ob.data.vertices.foreach_set("co", np.asarray(co, np.float32).ravel())
    ob.data.update()


def drop_faces(ob, regions, gone):
    """Xoá mặt thuộc vùng gone (sừng bò...) trước khi gộp đỉnh."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if regions[f.material_index] in gone], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()


def close_holes(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    edges = [e for e in bm.edges if e.is_boundary]
    if edges:
        bmesh.ops.holes_fill(bm, edges=edges, sides=40)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.polygons.foreach_set("use_smooth", [True] * len(ob.data.polygons))


# --- Đắp hình ---

def blob(co, at, radius, push):
    """Đẩy mọi đỉnh quanh at theo vectơ push, nhạt dần theo khoảng cách (radius từng trục)."""
    d = (co - np.array(at)) / np.array(radius)
    return co + np.exp(-(d ** 2).sum(-1))[:, None] * np.array(push)


def swell(co, at, radius, gain, about=None):
    """Phồng ra khỏi trục dọc thân đi qua (y, z) của at."""
    d = (co - np.array(at)) / np.array(radius)
    k = np.exp(-(d ** 2).sum(-1))[:, None]
    axis = np.array(about if about is not None else at)
    away = co - axis
    away[:, 1] = 0
    return co + away * k * gain


def tubes(name, runs, bone, n=6, cap=True):
    """Dựng sừng/nanh: runs = [(đường, bán kính)], tự soi gương sang bên kia."""
    m = Mesh()
    for path, radii in runs:
        for side in (1, -1):
            pts = [(p[0] * side, p[1], p[2]) for p in path]
            rings = tube(pts, radii, n, ref=(0.2, 1, 0.31))
            m.shell(rings, (0, 0, 1, 1), "x", [{bone: 1.0}] * len(rings), cap1=cap)
    return m.to_object(name, {"x": bpy.data.materials.new("x")})


def swatch(ob, name):
    uv = ob.data.uv_layers.active or ob.data.uv_layers.new(name="UVMap")
    for d in uv.data:
        d.uv = P.SWATCH[name], P.STRIP * 0.45
    return ob


# --- Từng loài ---

def curve(points, n):
    """Đường mượt qua các điểm (Catmull-Rom)."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for t in np.linspace(0, len(points) - 1, n):
        i = min(int(t), len(points) - 2)
        f = t - i
        a, b, c, d = p[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f ** 2 + (3 * b - a - 3 * c + d) * f ** 3))
    return out


def taper(r, n, end=0.12, power=1.0):
    return [r * (1 - (1 - end) * (i / (n - 1)) ** power) for i in range(n)]


def shape_boar(co, m):
    h = m.new
    top = h["neck_1"]
    co = blob(co, (0, top[1] - 0.02, top[2] + 0.18), (0.20, 0.24, 0.22), (0, 0, 0.13))   # u vai
    co = swell(co, (0, h["chest"][1], h["chest"][2]), (0.4, 0.30, 0.4), 0.10)
    # Mõm thuôn dài thành hình nêm.
    y0 = h["head"][1]
    k = np.clip((co[:, 1] - y0) / 0.22, 0, 1)[:, None]
    co = np.where(k > 0, co * (1 - k * np.array((0.30, 0, 0))), co)
    return co


def extra_boar(m, kind):
    if kind == "boarlet":
        return []
    hd = m.skin[m.skin[:, 1] > m.new["head"][1]]
    tip = hd[np.argmax(hd[:, 1])]
    y, z = tip[1] - 0.075, tip[2] - 0.035
    tusk = curve([(0.030, y, z), (0.075, y + 0.03, z + 0.005), (0.088, y + 0.035, z + 0.055), (0.070, y + 0.015, z + 0.095)], 6)
    return [swatch(tubes("tusk", [(tusk, taper(0.017, 6, 0.1))], "head", 5), "white")]


def ridge(m, back, fall, size, way, n=9, side=0.02):
    """Hàng lông dựng dọc sống lưng/cổ, bám vào mặt trên của lưới. back, fall: y đầu và y cuối."""
    rows = []
    for x in (-side, side):
        pts = []
        for y in np.linspace(back, fall, n):
            near = m.skin[(np.abs(m.skin[:, 1] - y) < 0.07) & (np.abs(m.skin[:, 0]) < 0.08)]
            z = near[:, 2].max() if len(near) else 0.0
            pts.append((x, y, z))
        rows.append(P._row([(q[0], q[1], q[2] - 0.022) for q in pts], size + 0.022, (x * 4, *way), n))
    return rows


def rows_boar(m):
    h = m.new
    return ridge(m, h["neck_3"][1] + 0.03, h["spine_1"][1] - 0.1, 0.115, (-0.55, 0.85), 12)


def round_ears(co, m, tall, wide=1.0):
    """Tai nhọn thành tai tròn: nén chiều cao rồi kéo ngọn tai nở ra thành vành."""
    for s in "lr":
        k = np.array([sum(x for b, x in w.items() if b in (f"ear_1_{s}", f"ear_2_{s}")) for w in m.weights])
        on = k > 0.5
        if not on.any():
            continue
        e = co[on]
        low, mid = e[:, 2].min(), e.mean(0)
        t = (e[:, 2] - low) / max(np.ptp(e[:, 2]), 1e-6)
        e[:, 2] = low + np.ptp(e[:, 2]) * tall * np.sin(t * math.pi / 2)
        c = np.array((np.average(e[:, 0], weights=1.2 - t), np.average(e[:, 1], weights=1.2 - t)))
        fat = wide * (0.75 + 0.75 * t)[:, None]
        e[:, :2] = c + (e[:, :2] - e[:, :2].mean(0)) * fat + (e[:, :2].mean(0) - c) * 0.3
        co[on] = e
    return co


def shape_bear(co, m):
    h = m.new
    co = blob(co, (0, h["chest"][1] - 0.05, h["chest"][2] + 0.28), (0.26, 0.24, 0.20), (0, 0, 0.13))  # bướu vai
    co = swell(co, (0, h["spine_1"][1], h["spine_1"][2] - 0.05), (0.5, 0.36, 0.5), 0.16)
    head = h["head"]
    co = round_ears(co, m, 0.62, 1.15)
    co = blob(co, (0, head[1] + 0.04, head[2] + 0.12), (0.12, 0.08, 0.07), (0, 0.015, 0.03))
    return co


def shape_hare(co, m):
    h = m.new
    co = blob(co, (0, h["spine_1"][1] - 0.02, h["spine_1"][2] + 0.06), (0.1, 0.10, 0.08), (0, 0, 0.012))  # lưng gù
    co = swell(co, (0, h["hips"][1] + 0.01, h["hips"][2] - 0.02), (0.2, 0.08, 0.12), 0.26)               # mông nở
    co = swell(co, (0, h["head"][1] + 0.01, h["head"][2]), (0.1, 0.05, 0.08), 0.22)
    # Đuôi thành nắm bông.
    t = h["tail_1"]
    tail = (co[:, 1] < t[1] - 0.004) & (co[:, 2] > t[2] - 0.09) & (np.abs(co[:, 0]) < 0.028)
    c = np.array((0, t[1] - 0.014, t[2] - 0.004))
    C.SPOT["tail"] = c
    d = co[tail] - c
    co[tail] = c + d / (np.linalg.norm(d, axis=1)[:, None] + 1e-6) * np.minimum(np.linalg.norm(d, axis=1)[:, None], 0.030)
    return co


def shape_moose(co, m):
    h = m.new
    co = blob(co, (0, h["chest"][1] + 0.12, h["chest"][2] + 0.36), (0.26, 0.40, 0.30), (0, 0, 0.30))   # u vai cao
    # Mũi to, chúc xuống: nét riêng của nai sừng tấm.
    y1 = m.nose[1]
    k = np.clip((co[:, 1] - (y1 - 0.34)) / 0.34, 0, 1)[:, None]
    head = (co[:, 1] > h["head"][1])[:, None]
    co = np.where(head, co + k * k * np.array((0, 0.03, -0.11)), co)
    return np.where(head, (co - (0, 0, m.nose[2])) * (1 + 0.75 * k * np.array((1, 0, 0.9))) + (0, 0, m.nose[2]), co)


def extra_moose(m, kind):
    """Gạc hình bàn tay xoè: một phiến cong có các mấu nhọn ở mép ngoài."""
    hz = m.new["head"]
    root = np.array((0.07, hz[1] + 0.015, hz[2] + 0.115))
    m2 = Mesh()
    for side in (1, -1):
        stem = [root + np.array(p) for p in ((0, 0, 0), (0.12, -0.005, 0.035), (0.23, -0.015, 0.085))]
        flip = lambda p: (p[0] * side, p[1], p[2])
        rings = tube([flip(p) for p in stem], [0.036, 0.030, 0.034], 6, ref=(0.1, 1, 0.3))
        m2.shell(rings, (0, 0, 1, 1), "x", [{"head": 1.0}] * 3)
        # Phiến: trục chạy ra ngoài và lên, bề rộng theo y; dày ở giữa.
        n = 9
        inner, outer = [], []
        for i in range(n):
            t = i / (n - 1)
            a = math.radians(-78 + 176 * t)
            cup = np.array((0.27, -0.015, 0.10)) + root
            spike = 1.0 if i % 2 == 0 else 0.66
            reach = (0.52 + 0.14 * math.sin(math.pi * t)) * spike
            way = np.array((0.58 * math.cos(a) + 0.18, math.sin(a) * 0.92, 0.62 * math.cos(a) + 0.22))
            outer.append(cup + way * reach)
            inner.append(cup + way * 0.20 + np.array((0, 0, -0.01)))
        core = m2.vert(flip(root + np.array((0.22, -0.015, 0.075))), {"head": 1.0})
        core2 = m2.vert(flip(root + np.array((0.27, -0.015, 0.045))), {"head": 1.0})
        for lay, off, c in ((0, 0.013, core), (1, -0.016, core2)):
            up = np.array((-0.5, 0, 0.86)) * off
            ii = [m2.vert(flip(p + up), {"head": 1.0}) for p in inner]
            oo = [m2.vert(flip(p + up * 0.15), {"head": 1.0}) for p in outer]
            for i in range(n - 1):
                f = [ii[i], ii[i + 1], oo[i + 1], oo[i]]
                g = [c, ii[i + 1], ii[i]]
                turn = (lay == 0) == (side == 1)
                m2.face(f if turn else f[::-1], [(0, 0)] * 4, "x")
                m2.face(g if turn else g[::-1], [(0, 0)] * 3, "x")
    return [("horn", m2.to_object("antler", {"x": bpy.data.materials.new("x")}))]


def rows_moose(m):
    h = m.new
    chin = [(0, h["head"][1] + 0.02, h["head"][2] - 0.10), (0, h["neck_3"][1] + 0.05, h["neck_3"][2] - 0.17), (0, h["neck_2"][1] + 0.06, h["neck_2"][2] - 0.20)]
    return [P._row(chin, 0.26, (0, -0.1, -1), 6, 0.2)] + ridge(m, h["neck_3"][1], h["chest"][1], 0.13, (-0.7, 0.45), 9)


def shape_reindeer(co, m):
    h = m.new
    return swell(co, (0, h["neck_1"][1] + 0.05, h["neck_1"][2]), (0.3, 0.2, 0.3), 0.22)


def rows_reindeer(m):
    k = 0.42 / 0.53
    return [[(tuple(np.array(p) * k * (1, 1, 0.93)), size * 0.95 * k, way) for p, size, way in row] for row in P._stag_rows()]


def shape_goat(co, m):
    h = m.new
    co = swell(co, (0, h["spine_1"][1], h["spine_1"][2] - 0.05), (0.4, 0.4, 0.4), 0.16)
    return blob(co, (0, h["head"][1], h["head"][2] + 0.10), (0.08, 0.06, 0.06), (0, 0.01, 0.02))


def extra_goat(m, kind):
    hz = m.new["head"]
    r = np.array((0.030, hz[1] - 0.005, hz[2] + 0.085))
    path = curve([r, r + (0.015, -0.03, 0.13), r + (0.045, -0.14, 0.235), r + (0.085, -0.28, 0.235), r + (0.12, -0.37, 0.14)], 11)
    # Sừng sơn dương có vành nổi: bán kính lên xuống.
    radii = [r * (1.16 if i % 2 else 0.92) for i, r in enumerate(taper(0.034, 11, 0.14, 1.3))]
    return [("horn", tubes("horn", [(path, radii)], "head", 6))]


def rows_goat(m):
    h = m.new["head"]
    beard = [(0, h[1] + 0.13, h[2] - 0.05), (0, h[1] + 0.08, h[2] - 0.075), (0, h[1] + 0.03, h[2] - 0.08)]
    out = [P._row(beard, 0.17, (0, -0.15, -1), 4, 0.3)]
    for x in (-1, 1):
        belly = [(x * 0.14, y, m.new["spine_1"][2] - 0.10) for y in (0.36, 0.1, -0.2, -0.42)]
        out.append(P._row(belly, 0.16, (x * 0.12, -0.1, -1), 8, 0.2))
    return out


def shape_gazelle(co, m):
    h = m.new
    return swell(co, (0, h["spine_1"][1] - 0.02, h["spine_1"][2]), (0.3, 0.16, 0.3), -0.14)   # eo thon


def extra_gazelle(m, kind):
    hz = m.new["head"]
    r = np.array((0.026, hz[1] - 0.012, hz[2] + 0.075))
    path = curve([r, r + (0.020, -0.035, 0.09), r + (0.058, -0.075, 0.17), r + (0.060, -0.075, 0.26), r + (0.030, -0.030, 0.33)], 10)
    radii = [r * (1.14 if i % 2 else 0.92) for i, r in enumerate(taper(0.018, 10, 0.16, 1.4))]
    return [("horn", tubes("horn", [(path, radii)], "head", 5))]


def shape_camel(co, m):
    h = m.new
    mid = (h["spine_1"][1] + h["spine_2"][1]) / 2
    co = blob(co, (0, mid - 0.02, h["spine_1"][2] + 0.30), (0.34, 0.27, 0.26), (0, 0, 0.50))   # bướu
    co = swell(co, (0, mid, h["spine_1"][2] + 0.62), (0.5, 0.35, 0.32), -0.25)
    co = round_ears(swell(co, (0, h["chest"][1], h["chest"][2] - 0.05), (0.5, 0.35, 0.5), 0.10), m, 0.6)
    y1 = m.nose[1]
    k = np.clip((co[:, 1] - (y1 - 0.20)) / 0.20, 0, 1)[:, None]
    head = (co[:, 1] > h["head"][1])[:, None]
    return np.where(head, (co - (0, 0, m.nose[2])) * (1 + 0.25 * k * np.array((1, 0, 0.5))) + (0, 0, m.nose[2]), co)


def rows_camel(m):
    h = m.new
    neck = []
    for a, b in (("neck_1", "neck_2"), ("neck_2", "neck_3"), ("neck_3", "head")):
        d = h[b] - h[a]
        out = np.array((0, d[2], -d[1])) / np.linalg.norm(d)   # phía cổ họng
        at = (h[a] + h[b]) / 2
        near = m.skin[(np.abs((m.skin - at) @ d) < 0.07 * np.linalg.norm(d)) & (np.linalg.norm(m.skin - at, axis=1) < 0.35)]
        neck.append(tuple(at + out * ((near - at) @ out).max() * 0.9) if len(near) else tuple(at))
    mid = (h["spine_1"][1] + h["spine_2"][1]) / 2
    return [P._row(neck, 0.17, (0, 0.25, -1), 7, 0.3)] + ridge(m, mid + 0.2, mid - 0.24, 0.12, (-0.2, 0.9), 6, 0.05) + ridge(m, h["head"][1], h["head"][1] - 0.12, 0.10, (0.1, 0.9), 4)


def shape_otter(co, m):
    h = m.new
    co = round_ears(swell(co, (0, h["head"][1] + 0.03, h["head"][2]), (0.1, 0.08, 0.1), 0.10), m, 0.45, 0.8)
    tail = np.clip((h["tail_1"][1] - co[:, 1]) / 0.4, 0, 1)[:, None]
    return co * (1, 1, 1) - tail * np.array((0, 0, 0.02))


def shape_horse(co, m):
    h = m.new
    co = swell(co, (0, h["hips"][1] + 0.02, h["hips"][2] - 0.08), (0.4, 0.24, 0.35), 0.20)       # mông tròn
    co = swell(co, (0, h["chest"][1] + 0.10, h["chest"][2] - 0.02), (0.4, 0.26, 0.4), 0.16)
    co = blob(co, (0, h["neck_1"][1] + 0.02, h["neck_1"][2] + 0.10), (0.2, 0.22, 0.2), (0, 0, 0.05))
    # Mũi ngựa: thẳng, vuông, hơi loe.
    y1 = m.nose[1]
    k = np.clip((co[:, 1] - (y1 - 0.14)) / 0.14, 0, 1)[:, None]
    head = (co[:, 1] > h["head"][1] + 0.05)[:, None]
    return np.where(head, (co - (0, 0, m.nose[2])) * (1 + 0.22 * k * np.array((1, 0, 0.6))) + (0, 0, m.nose[2]), co)


def rows_horse(m):
    h = m.new
    out = []
    for x, fall in ((-1, 0.50), (1, 0.44), (-1, 0.32)):
        out += [[(p, s, (x * (0.75 if fall > 0.25 else 0.35), -0.55, -0.55 if fall > 0.25 else 0.35)) for p, s, _ in row]
                for row in ridge(m, h["head"][1] + 0.05, h["neck_1"][1] - 0.10, fall, (-0.6, -0.5), 11, 0.012)[:1]]
    t = h["tail_1"]
    for a in range(5):
        w = math.radians(a * 72)
        d = np.array((math.sin(w) * 0.05, 0, math.cos(w) * 0.05))
        out.append([(tuple(t + d + (0, -0.03 - 0.05 * i, 0.0 + 0.012 * i)), 0.86, (d[0] * 3, -0.42 - 0.05 * i, -1)) for i in range(3)])
    return out


def shape_squirrel(co, m):
    h = m.new
    co = blob(co, (0, h["spine_1"][1], h["spine_1"][2] + 0.03), (0.05, 0.05, 0.04), (0, 0, 0.018))
    co = swell(co, (0, h["head"][1] + 0.012, h["head"][2] - 0.004), (0.06, 0.035, 0.05), 0.30)
    co = swell(co, (0, h["hips"][1], h["hips"][2] - 0.02), (0.1, 0.05, 0.08), 0.22)
    t = np.clip((h["tail_1"][1] - 0.012 - co[:, 1]) / 0.02, 0, 1)
    return co


DEER_LONG = {"eat": ("Eating", 24, 96)}
SPEC = {
    "boar": dict(base="bull", scale=0.265, clips={**HERD, "attack": BUTT}, shape=shape_boar, extra=extra_boar, rows=rows_boar, dense=3.2, drop=("horn",),
                 seg={"torso": (0.95, 0.80, 1.02), "hips": (0.84, 0.8, 0.88), "neck": (1.10, 0.62, 1.12), "head": (0.86, 1.32, 0.94), "legs": (0.74, 0.86), "tail": (0.9, 0.5, 0.55), "feet": (0.8, 0.8, 0.8)},
                 bend={"neck_1": -8, "neck_2": -8, "head": -8}),
    "boarlet": dict(base="bull", scale=0.125, clips={**HERD, "attack": BUTT}, shape=shape_boar, extra=extra_boar, drop=("horn",),
                    seg={"torso": (1.0, 0.72, 1.02), "neck": (1.10, 0.55, 1.10), "head": (0.98, 1.30, 1.02), "legs": (0.82, 1.0), "tail": (1.2, 0.6, 0.6)}, bend={"neck_1": -8, "head": -6}),
    "bear": dict(base="wolf", scale=0.62, clips={**HUNT, "attack": BITE}, shape=shape_bear,
                 seg={"torso": (1.65, 0.92, 1.42), "neck": (1.55, 0.80, 1.50), "head": (1.34, 0.86, 1.22), "legs": (0.80, 1.62), "hocks": (1.25, 1, 1), "feet": (1.6, 1.25, 1.15), "tail": (0.8, 0.16, 0.8), "ears": (1.15, 0.9, 0.55)}),
    "hare": dict(base="fox", scale=0.165, clips=HUNT, shape=shape_hare,
                 seg={"torso": (1.12, 0.90, 1.06), "neck": (1.25, 0.62, 1.2), "head": (1.18, 0.66, 1.24), "ear_1": (0.85, 1.0, 1.9), "ear_2": (0.72, 0.9, 4.0),
                      "fore_upper": (0.6, 0.95), "fore_lower": (0.6, 0.95), "hind_thigh": (0.85, 1.75), "hind_shin": (0.72, 1.5), "hind_lower": (0.62, 1.2), "feet": (1.0, 1.5, 0.9), "tail": (0.8, 0.13, 1.0)},
                 bend={"spine_2": -6, "neck_1": 20, "neck_2": 14, "head": -26, "ear_1": 16, "tail_1": -20}),
    "moose": dict(base="stag", scale=0.62, clips={**HERD, "eat": ("Eating", 48, 192), "attack": Z.SPEC["stag"]["clips"]["attack"]}, shape=shape_moose, extra=extra_moose, rows=rows_moose, horns=False,
                  seg={"torso": (1.06, 0.92, 1.04), "hips": (0.96, 0.92, 0.94), "neck": (1.18, 0.86, 0.90), "head": (1.05, 1.34, 1.05), "legs": (1.10, 1.0), "tail": (1, 0.5, 0.8)}, bend={"neck_1": -16, "neck_2": -10, "head": 2}),
    "reindeer": dict(base="stag", scale=0.42, clips={**HERD, "eat": ("Eating", 48, 192), "attack": Z.SPEC["stag"]["clips"]["attack"]}, shape=shape_reindeer, rows=rows_reindeer, horns=True, grow=1.30,
                     seg={"torso": (1.12, 0.98, 1.05), "neck": (1.15, 1.02, 0.94), "head": (1.10, 1.02, 1.05), "legs": (0.90, 1.18), "feet": (1.3, 1.25, 1.0)}, bend={"neck_1": -14, "head": 4}),
    "goat": dict(base="deer", scale=0.37, clips=HERD, shape=shape_goat, extra=extra_goat, rows=rows_goat, dense=3.0,
                 seg={"torso": (1.16, 0.90, 1.10), "neck": (1.22, 0.98, 0.84), "head": (1.10, 1.0, 1.05), "legs": (0.80, 1.18), "ears": (0.85, 0.85, 0.7), "tail": (1.1, 0.8, 1)}),
    "gazelle": dict(base="deer", scale=0.365, clips=HERD, shape=shape_gazelle, extra=extra_gazelle,
                    seg={"torso": (0.92, 0.94, 0.94), "neck": (0.82, 1.0, 1.08), "head": (0.88, 0.96, 0.92), "legs": (1.05, 0.82), "ears": (1.1, 1.1, 1.1)}),
    "camel": dict(base="stag", scale=0.60, clips={**HERD, "eat": ("Eating", 48, 192)}, shape=shape_camel, rows=rows_camel, horns=False,
                  seg={"torso": (1.12, 0.92, 1.05), "neck": (1.52, 0.66), "head": (0.98, 1.12, 0.84), "legs": (1.16, 1.0), "feet": (1.65, 1.5, 1.0), "tail": (0.8, 0.8, 1.0)},
                  bend={"neck_1": -44, "neck_2": 30, "neck_3": 34, "head": -32, "tail_1": 50}),
    "sand_fox": dict(base="fox", scale=0.175, clips=HUNT, seg={"ear_1": (1.6, 1.2, 1.5), "ear_2": (1.7, 1.1, 2.3), "head": (1.10, 0.90, 1.08), "torso": (0.95, 0.92, 0.95), "tail": (1.05, 1.0, 1.1)}),
    "otter": dict(base="fox", scale=0.235, clips=HUNT, shape=shape_otter,
                  seg={"torso": (1.22, 1.22, 1.02), "neck": (1.40, 1.0, 1.38), "head": (1.12, 0.72, 0.98), "legs": (0.46, 1.15), "ears": (0.8, 0.8, 0.28), "tail": (0.82, 1.0, 0.72), "tail_4": (0.35, 0.9, 0.35), "feet": (1.2, 1.2, 1)}),
    "horse": dict(base="stag", scale=0.515, clips={**HERD, "eat": ("Eating", 48, 192)}, shape=shape_horse, rows=rows_horse, horns=False,
                  seg={"torso": (1.10, 0.86, 1.04), "neck": (1.16, 1.02), "head": (0.96, 1.30, 1.10), "legs": (1.12, 1.02), "tail": (0.5, 0.35, 0.6)}, bend={"neck_1": -6, "neck_2": -2, "neck_3": -6, "head": -24}),
    "squirrel": dict(base="fox", scale=0.115, clips=HUNT, shape=shape_squirrel,
                     seg={"torso": (1.0, 0.76, 1.05), "neck": (1.2, 0.62, 1.15), "head": (1.20, 0.60, 1.24), "ears": (0.8, 0.9, 1.0), "legs": (0.58, 1.2), "hind_thigh": (0.75, 1.6), "tail_1": (1.7, 0.9, 1.7), "tail_2": (1.7, 1.15, 1.7), "tail_3": (1.5, 1.2, 1.5), "tail_4": (1.4, 1.0, 1.3)},
                     bend={"spine_2": 8, "neck_1": 22, "neck_2": 10, "head": -30, "tail_1": -78, "tail_2": -38, "tail_3": 20, "tail_4": 70}),
}


def ground(rig, frames, source_low, pace):
    """Kê lại độ cao từng khung: chỗ thấp nhất của lưới mới trùng với bản gốc (đã nhân tỉ lệ), nên chân không lún, không hụt."""
    for f, low in zip(frames, source_low):
        gap = low * pace - rig.lowest(f)
        f["hips_pos"] = f["hips_pos"] + np.array((0, 0, gap))
    return frames


def bind_points(rig, co, weights, skip=()):
    names = list(rig.bones)
    keep = [i for i, w in enumerate(weights) if not any(b in w for b in skip)]
    rig._v = co[keep]
    rig._w = np.array([[weights[i].get(b, 0.0) for b in names] for i in keep])


def build(kind):
    spec = SPEC[kind]
    src = Z.Source(spec["base"], spec["scale"])
    bones = src.bones()
    morph = Morph(bones, spec["seg"], spec.get("bend", {}))
    plain = Rig(bones)
    poses = {n: [Z.to_pose(plain, d) for d in src.clip(c)] for n, c in spec["clips"].items()}
    src.arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    skin = next(o for o in src.meshes if "Horns" not in o.name)
    horns = [o for o in src.meshes if "Horns" in o.name]
    masks = P.region_names(skin)
    if spec.get("drop"):
        drop_faces(skin, masks, spec["drop"])
    Z.weld(skin, src)
    if spec.get("drop"):
        close_holes(skin)
    for h in horns:
        if spec.get("horns"):
            Z.weld(h, src)
            Z.simplify(h, 440)
            Z.antlers(h, spec.get("grow", 1.3))
        else:
            bpy.data.objects.remove(h)
    horns = horns if spec.get("horns") else []
    # Nhớ độ cao thấp nhất của bản gốc ở từng khung trước khi nắn.
    legs = lambda w: any(b.startswith(("fore_", "hind_")) for b in w)
    w0, co0 = weights_of(skin), coords(skin)
    feet = [i for i, w in enumerate(w0) if legs(w)]
    lows = {}
    for n, frames in poses.items():
        only = feet if n not in ("death",) else range(len(co0))
        bind_points(plain, co0[list(only)], [w0[i] for i in only])
        lows[n] = [plain.lowest(f) for f in frames]
    co = morph.points(co0, w0)
    morph.weights = w0
    morph.nose = co[np.argmax(co[:, 1])]
    if spec.get("shape"):
        co = spec["shape"](co, morph)
    put(skin, co)
    morph.skin = co
    for h in horns:
        put(h, morph.points(coords(h), weights_of(h)))
    parts = []
    for e in (spec["extra"](morph, kind) if spec.get("extra") else []):
        if isinstance(e, tuple):
            horns.append(e[1])
        else:
            parts.append(e)
    bpy.data.objects.remove(plain.ob)
    rig = Rig(morph.rig_bones())
    P.paint(kind, skin, horns, masks)
    for o in parts:
        o.data.materials.clear()
        o.data.materials.append(skin.data.materials[0])
    all_ = [skin, *horns, *parts]
    if spec.get("rows"):
        all_.append(Z.fringe(skin, spec["rows"](morph), P.fringe_material(kind), spec.get("dense", 1.6)))
    clips = {}
    for n, frames in poses.items():
        for f in frames:
            f["hips_pos"] = morph.new["body"] + (f["hips_pos"] - plain.head["body"]) * morph.pace
            f["move"] = {b: m * morph.pace for b, m in f["move"].items()}
        only = feet if n != "death" else range(len(co))
        bind_points(rig, co[list(only)], [w0[i] for i in only])
        clips[n] = ground(rig, frames, lows[n], morph.pace)
    ob = Z.join(all_, "animal_" + kind)
    for o in list(bpy.data.objects):
        if o not in (ob, rig.ob):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    ob.parent = rig.ob
    ob.modifiers.new("Armature", "ARMATURE").object = rig.ob
    for n, frames in clips.items():
        rig.action(n, Z.drop_still(frames))
    return S.export("animal_" + kind, animated=True, import_params={**A.import_params(Z.LOOPS), "animation/fps": Z.FPS})


BUILD = {"animal_" + k: (lambda k=k: build(k)) for k in SPEC}
