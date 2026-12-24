"""Đọc thẳng glTF của Quaternius thành mảng numpy (không qua Blender) và uốn từ tư thế chữ T về thế dựng của mình.
Hệ trục sau khi đọc: X phải, +Y phía trước, Z lên, đã nhân SCALE và dời để khớp háng nằm ở y = 0."""
import json
import os
import numpy as np
from lib_rig import frame, rot

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "vendor", "quaternius", "hero")
SCALE, SHIFT = 1.02, 0.037
_TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
_WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def turn(v):
    """glTF nhìn về +Z, Y lên -> nhìn về +Y, Z lên."""
    return np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1)


def place(v):
    return turn(v) * SCALE + (0, SHIFT, 0)


class Part:
    """Một mảnh lưới: t vị trí thế chữ T, p vị trí đã uốn, n pháp tuyến, uv (v hướng lên), f tam giác, w trọng số (n, số xương nguồn), look = cách tô."""

    def __init__(self, look, t, n, uv, f, w, tex):
        self.look, self.t, self.p, self.n, self.uv, self.f, self.w, self.tex = look, t, t.copy(), n, uv, f, w, tex

    def keep(self, faces):
        """Giữ lại các tam giác được chọn, bỏ đỉnh thừa."""
        f = self.f[faces]
        used, back = np.unique(f, return_inverse=True)
        self.f = back.reshape(-1, 3)
        for k in ("t", "p", "n", "uv", "w"):
            setattr(self, k, getattr(self, k)[used])
        return self

    def where(self, test):
        """test(t của tâm tam giác) -> giữ."""
        return self.keep(test(self.t[self.f].mean(1)))


class Source:
    """joints: {tên: vị trí khớp thế chữ T}. Tên xương phải là _r, nằm ở x > 0."""

    def __init__(self):
        g, _ = self._open("Superhero_Male_FullBody")
        self.names = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
        parent = {c: i for i, n in enumerate(g["nodes"]) for c in n.get("children", [])}

        def world(i):
            n, m = g["nodes"][i], np.eye(4)
            x, y, z, w = n.get("rotation", (0, 0, 0, 1))
            m[:3, :3] = np.array(((1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)), (2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)),
                                  (2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)))) * np.array(n.get("scale", (1, 1, 1)))
            m[:3, 3] = n.get("translation", (0, 0, 0))
            return world(parent[i]) @ m if i in parent else m
        ids = {n["name"]: i for i, n in enumerate(g["nodes"]) if n.get("name") in self.names}
        self.joints = {n: place(world(i)[None, :3, 3])[0] for n, i in ids.items()}
        self.parent = {n: (g["nodes"][parent[i]]["name"] if i in parent and g["nodes"][parent[i]].get("name") in ids else None) for n, i in ids.items()}

    def _open(self, name):
        g = json.load(open(os.path.join(DIR, name + ".gltf"), encoding="utf-8"))
        blob = open(os.path.join(DIR, g["buffers"][0]["uri"]), "rb").read()

        def read(i):
            a = g["accessors"][i]
            k, t = _WIDTH[a["type"]], _TYPES[a["componentType"]]
            raw = lambda s, t, n: np.frombuffer(blob, t, n, g["bufferViews"][s["bufferView"]].get("byteOffset", 0) + s.get("byteOffset", 0))
            d = raw(a, t, a["count"] * k).reshape(-1, k) if "bufferView" in a else np.zeros((a["count"], k), t)
            if "sparse" in a:       # khoá hình chỉ ghi những đỉnh có xê dịch
                s, d = a["sparse"], d.copy()
                d[raw(s["indices"], _TYPES[s["indices"]["componentType"]], s["count"])] = raw(s["values"], t, s["count"] * k).reshape(-1, k)
            return d / np.iinfo(t).max if a.get("normalized") and t is not np.float32 else d
        return g, read

    def load(self, name, look, tex, mesh=None, size=1.0):
        """size = khoá hình "Size" của bộ đồ: 1 vừa thân lực lưỡng."""
        g, read = self._open(name)
        node = next(n for n in g["nodes"] if "mesh" in n and "skin" in n and (mesh is None or n["name"].startswith(mesh)))
        prim, at = g["meshes"][node["mesh"]]["primitives"][0], g["meshes"][node["mesh"]]["primitives"][0]["attributes"]
        v, n = read(at["POSITION"]).astype(float), read(at["NORMAL"]).astype(float)
        if prim.get("targets"):
            v, n = v + size * read(prim["targets"][0]["POSITION"]), n + size * read(prim["targets"][0]["NORMAL"])
        joints = [self.names.index(g["nodes"][j]["name"]) for j in g["skins"][node["skin"]]["joints"]]
        w = np.zeros((len(v), len(self.names)))
        for j, x in zip(read(at["JOINTS_0"]).T, read(at["WEIGHTS_0"]).T):
            np.add.at(w, (np.arange(len(v)), np.array(joints)[j]), x)
        uv = read(at["TEXCOORD_0"]).astype(float) * (1, -1) + (0, 1)
        return Part(look, place(v), turn(n), uv, read(prim["indices"]).reshape(-1, 3).astype(int), w / w.sum(1, keepdims=True), tex)


class Bend:
    """Uốn bằng chính bộ xương nguồn. human = vóc người đích. curl = {ngón: góc ba đốt}, thumb = ba phép xoay của ngón cái."""

    def __init__(self, src, human, curl, thumb, limb=(1.0, 1.0), hand=1.0, foot=(1.0, 1.0)):
        self.names, j = src.names, src.joints
        self.move = {}
        k = human
        for s, x in (("r", 1), ("l", -1)):
            m = np.array((x, 1, 1.0))
            chain = {"upperarm": (k.shoulder, k.elbow, "lowerarm"), "lowerarm": (k.elbow, k.wrist, "hand"), "thigh": (k.hip, k.knee, "calf"), "calf": (k.knee, k.ankle, "foot")}
            for b, (a, e, nxt) in chain.items():
                d0, d1 = j[f"{nxt}_{s}"] - j[f"{b}_{s}"], (e - a) * m
                r = frame(d1, np.array((0, 1.0, 0))) @ frame(d0, np.array((0, 1.0, 0))).T
                # Kéo dài theo trục chi cho vừa khớp đích, dày thêm theo limb.
                ax = d0 / np.linalg.norm(d0)
                fat = limb[0] if "arm" in b else limb[1]
                stretch = fat * np.eye(3) + (np.linalg.norm(d1) / np.linalg.norm(d0) - fat) * np.outer(ax, ax)
                self.move[f"{b}_{s}"] = (j[f"{b}_{s}"], r @ stretch, a * m)
            c0, c1 = j[f"upperarm_{s}"] - j[f"clavicle_{s}"], k.shoulder * m - j[f"clavicle_{s}"]
            r = frame(c1, np.array((0, 0, 1.0))) @ frame(c0, np.array((0, 0, 1.0))).T
            self.move[f"clavicle_{s}"] = (j[f"clavicle_{s}"], r, j[f"clavicle_{s}"])
            wrist = frame((k.wrist - k.elbow) * m, np.array((0, 1.0, 0))) @ frame(np.array((x, 0, 0.0)), np.array((0, 1.0, 0))).T
            self.move[f"hand_{s}"] = (j[f"hand_{s}"], wrist * hand, k.wrist * m)
            for f in ("index", "middle", "ring", "pinky", "thumb"):
                r, at, back = np.eye(3), j[f"hand_{s}"], j[f"hand_{s}"]
                for i in (1, 2, 3):
                    here = j[f"{f}_0{i}_{s}"]
                    at = at + r @ (here - back)
                    step = np.eye(3)
                    for axis, deg in (thumb[i - 1] if f == "thumb" else (((0, 1, 0), curl[f][i - 1]),)):
                        ax = np.array(axis, float)      # viết cho tay phải; tay trái là ảnh gương
                        step = step @ rot(ax * (1, x, x), deg * (1 if x > 0 else 1))
                    r, back = r @ step, here
                    self.move[f"{f}_0{i}_{s}"] = (here, wrist @ r * hand, k.wrist * m + wrist @ (at - j[f"hand_{s}"]) * hand)
                self.move[f"{f}_04_leaf_{s}"] = self.move[f"{f}_03_{s}"]
            shoe = np.diag((foot[0], foot[1], 1.0))
            for b in ("foot", "ball", "ball_leaf"):
                self.move[f"{b}_{s}"] = (j[f"foot_{s}"], shoe, k.ankle * m)

    def __call__(self, part):
        p, n = np.zeros_like(part.t), np.zeros_like(part.n)
        for i, b in enumerate(self.names):
            w = part.w[:, i:i + 1]
            if not w.any():
                continue
            a, m, q = self.move.get(b, (np.zeros(3), np.eye(3), np.zeros(3)))
            p += w * (q + (part.t - a) @ m.T)
            n += w * (part.n @ np.linalg.inv(m))      # pháp tuyến theo nghịch đảo chuyển vị
        part.p, part.n = p, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        return part
