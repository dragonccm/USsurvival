"""Khung dựng lưới: gom đỉnh/mặt/UV/trọng số trong Python rồi mới đẩy sang Blender một lần.
Trục Blender: X phải, +Y phía trước, Z lên  ->  Godot: X phải, -Z phía trước, Y lên."""
import math
import bpy
import numpy as np


class Mesh:
    def __init__(self):
        self.verts = []      # (x, y, z)
        self.faces = []      # chỉ số đỉnh
        self.uvs = []        # một list (u, v) cho mỗi mặt
        self.mats = []       # tên surface của từng mặt
        self.weights = []    # {xương: trọng số}
        self.colors = []     # (r, g, b) theo đỉnh
        self.normals = {}    # chỉ số đỉnh -> pháp tuyến bẻ tay (lá cây)

    def vert(self, p, weight=None, color=(0.0, 1.0, 0.0), normal=None):
        self.verts.append(tuple(float(c) for c in p))
        self.weights.append(dict(weight or {}))
        self.colors.append(color)
        if normal is not None:
            self.normals[len(self.verts) - 1] = tuple(normal)
        return len(self.verts) - 1

    def face(self, idx, uv, mat):
        self.faces.append(tuple(idx))
        self.uvs.append([tuple(c) for c in uv])
        self.mats.append(mat)

    def loft(self, rings, rect, mat, weights=None, close=True, cap0=False, cap1=False, v=None, flip=False):
        """Nối các vòng điểm cùng số đỉnh. rect = (u0, v0, u1, v1); u quấn quanh, v dọc theo ống.
        Vòng xếp ngược chiều kim đồng hồ nhìn từ ngọn xuống gốc thì mặt ngửa ra ngoài."""
        n = len(rings[0])
        cols = n if close else n - 1
        if v is None:
            c = [np.mean(np.array(r), axis=0) for r in rings]
            d = [0.0]
            for a, b in zip(c, c[1:]):
                d.append(d[-1] + float(np.linalg.norm(b - a)) + 1e-6)
            v = [x / d[-1] for x in d]
        u0, v0, u1, v1 = rect
        ids = []
        for i, r in enumerate(rings):
            w = weights[i] if weights else None
            ids.append([self.vert(p, w[j] if isinstance(w, (list, tuple)) else w) for j, p in enumerate(r)])
        for i in range(len(rings) - 1):
            for j in range(cols):
                k = (j + 1) % n
                ua, ub = u0 + (u1 - u0) * j / cols, u0 + (u1 - u0) * (j + 1) / cols
                va, vb = v0 + (v1 - v0) * v[i], v0 + (v1 - v0) * v[i + 1]
                f = [ids[i][j], ids[i][k], ids[i + 1][k], ids[i + 1][j]]
                t = [(ua, va), (ub, va), (ub, vb), (ua, vb)]
                self.face(f[::-1] if flip else f, t[::-1] if flip else t, mat)
        for do, ring, at, rev in ((cap0, ids[0], v[0], True), (cap1, ids[-1], v[-1], False)):
            if do:
                self.fan(ring, rect, v0 + (v1 - v0) * at, mat, rev != flip)
        return ids

    def shell(self, *args, **kw):
        """Như loft nhưng tự lật cho mặt ngửa ra ngoài trục ống, khỏi phải nhớ chiều quấn của vòng."""
        first = len(self.faces)
        ids = self.loft(*args, **kw)
        mid = [np.mean([self.verts[i] for i in r], axis=0) for r in ids]
        out = 0.0
        for k, r in enumerate(ids):
            n = len(r)
            for f in self.faces[first + k * n:first + (k + 1) * n] if k < len(ids) - 1 else ():
                a, b, c, d = (np.array(self.verts[i]) for i in f)
                out += np.cross(c - a, d - b) @ ((a + b + c + d) / 4 - (mid[k] + mid[k + 1]) / 2)
        if out < 0:
            for i in range(first, len(self.faces)):
                self.faces[i], self.uvs[i] = self.faces[i][::-1], self.uvs[i][::-1]
        return ids

    def box(self, center, size, mat, turn=np.eye(3), tile=1.0, taper=(1.0, 1.0), ends=None):
        """Hộp có UV tính theo mét (1 / tile lần lặp mỗi mét; tile=None: bề ngang mặt vừa đúng một ô, cho ván chạm), thớ gỗ chạy dọc cạnh dài nhất. taper thu mặt trên theo x, y."""
        c, h = np.array(center, float), np.array(size, float) / 2
        long_ = int(np.argmax(size))
        corner = lambda i, j, k: c + turn @ (np.array((i, j, k)) * h * (taper[0] if k > 0 else 1, taper[1] if k > 0 else 1, 1))
        for ax in range(3):
            for s in (-1, 1):
                p, q = (ax + 1) % 3, (ax + 2) % 3
                pts = []
                for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    v = [0, 0, 0]
                    v[ax], v[p], v[q] = s, a, b
                    pts.append(v)
                pts = pts if s > 0 else pts[::-1]
                # v chạy theo trục dài để vân gỗ đúng chiều.
                uax, vax = (p, q) if q == long_ or p != long_ else (q, p)
                off = (c[0] * 0.37 + c[1] * 0.61 + s * 0.13) % 1
                uv = [((v[uax] * h[uax]) / (tile or 1) + off, (v[vax] * h[vax]) / (tile or 1) + off * 0.7) for v in pts]
                if tile is None:
                    uv = [((v[uax] + 1) / 2, v[vax] * h[vax] / np.sort(size)[1]) for v in pts]
                self.face([self.vert(corner(*v)) for v in pts], uv, ends if ends and ax == long_ else mat)

    def fan(self, ring, rect, v, mat, rev=False):
        """Bịt một vòng bằng quạt tam giác quanh tâm."""
        p = np.array([self.verts[i] for i in ring])
        w = {}
        for i in ring:
            for b, x in self.weights[i].items():
                w[b] = w.get(b, 0.0) + x / len(ring)
        c = self.vert(p.mean(axis=0), w)
        n = len(ring)
        u0, _, u1, _ = rect
        for j in range(n):
            a, b = ring[j], ring[(j + 1) % n]
            ua, ub = u0 + (u1 - u0) * j / n, u0 + (u1 - u0) * (j + 1) / n
            tri, uv = [a, b, c], [(ua, v), (ub, v), ((ua + ub) / 2, v)]
            self.face(tri[::-1] if rev else tri, uv[::-1] if rev else uv, mat)

    def to_object(self, name, materials, smooth_angle=None, color=False):
        """materials: {tên surface: bpy material}. smooth_angle None = mượt hoàn toàn."""
        me = bpy.data.meshes.new(name)
        me.from_pydata(self.verts, [], self.faces)
        used = [m for m in materials if m in set(self.mats)]
        for m in used:
            me.materials.append(materials[m])
        if used:
            me.polygons.foreach_set("material_index", [used.index(m) for m in self.mats])
        uv = me.uv_layers.new(name="UVMap")
        uv.data.foreach_set("uv", np.array([c for f in self.uvs for c in f], dtype=np.float32).ravel())
        if color:
            attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            attr.data.foreach_set("color", np.array([(*c, 1.0) for c in self.colors], dtype=np.float32).ravel())
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        groups = {}
        for i, w in enumerate(self.weights):
            for b, x in w.items():
                if x > 1e-4:
                    groups.setdefault(b, ob.vertex_groups.new(name=b) if b not in groups else groups[b]).add([i], x, "REPLACE")
        if smooth_angle is not None:
            me.set_sharp_from_angle(angle=math.radians(smooth_angle))
        if self.normals:
            base = [tuple(v.normal) for v in me.vertices]
            me.normals_split_custom_set_from_vertices([self.normals.get(i, base[i]) for i in range(len(base))])
        return ob


def ring(center, rx, ry, n, power=2.0, phase=0.0, tilt=(0.0, 0.0), bump=None):
    """Vòng siêu-elip nằm ngang. phase 0: điểm đầu ở phía sau (-Y) để đường nối UV ra sau lưng.
    tilt = độ dốc theo x, y. bump(angle) nhân bán kính."""
    out = []
    for i in range(n):
        a = -math.pi / 2 + phase + 2 * math.pi * i / n
        c, s = math.cos(a), math.sin(a)
        k = (abs(c) ** power + abs(s) ** power) ** (-1.0 / power)
        if bump:
            k *= bump(a)
        x, y = rx * c * k, ry * s * k
        out.append((center[0] + x, center[1] + y, center[2] + x * tilt[0] + y * tilt[1]))
    return out


def tube(path, radii, n, ref=(0, 1, 0), aspect=1.0, power=2.0):
    """Các vòng vuông góc với một đường gấp khúc; aspect < 1 làm dẹt theo hướng ref."""
    pts = [np.array(p, float) for p in path]
    out = []
    ref = np.array(ref, float)
    for i, p in enumerate(pts):
        t = pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]
        t /= np.linalg.norm(t)
        side = np.cross(ref, t)
        side /= np.linalg.norm(side)
        fwd = np.cross(t, side)
        r = radii[i] if isinstance(radii[i], (tuple, list)) else (radii[i], radii[i] * aspect)
        vs = []
        for j in range(n):
            a = -math.pi / 2 + 2 * math.pi * j / n
            c, s = math.cos(a), math.sin(a)
            k = (abs(c) ** power + abs(s) ** power) ** (-1.0 / power)
            vs.append(tuple(p + side * r[0] * c * k + fwd * r[1] * s * k))
        out.append(vs)
    return out
