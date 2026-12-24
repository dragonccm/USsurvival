"""Bộ xương và phép giải tư thế. Góc xoay viết theo trục của armature (X = gập trước/sau, Y = nghiêng, Z = vặn)
nên không phụ thuộc hướng riêng của từng xương."""
import math
import bpy
import numpy as np
from mathutils import Matrix, Vector
import lib_bake as B


def rot(axis, deg):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    x, y, z = np.array(axis, float) / np.linalg.norm(axis)
    k = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * k + (1 - c) * (k @ k)


def euler(x=0.0, y=0.0, z=0.0):
    """Xoay Y trước, rồi X, rồi Z."""
    return rot((0, 0, 1), z) @ rot((1, 0, 0), x) @ rot((0, 1, 0), y)


MIRROR = np.diag([-1.0, 1.0, 1.0])


def mirror(m):
    return MIRROR @ m @ MIRROR


def frame(d, pole):
    """Hệ trục có cột 0 = d, cột 1 = phần của pole vuông góc với d."""
    d = d / np.linalg.norm(d)
    p = pole - d * (pole @ d)
    p /= np.linalg.norm(p)
    return np.stack([d, p, np.cross(d, p)], 1)


def hinged(d, hinge):
    """Hệ trục của một khúc chi gập quanh trục bản lề (cột 2). Khác frame(): khớp gập quá 90 độ không bị lật."""
    d = d / np.linalg.norm(d)
    return np.stack([d, np.cross(hinge, d), hinge], 1)


class Rig:
    """bones: {tên: (đầu, đuôi, cha, trục Z cục bộ | None)} theo thứ tự cha trước con."""

    def __init__(self, bones):
        self.bones = bones
        arm = bpy.data.armatures.new("Armature")
        self.ob = bpy.data.objects.new("Armature", arm)
        bpy.context.scene.collection.objects.link(self.ob)
        bpy.context.view_layer.objects.active = self.ob
        bpy.ops.object.mode_set(mode="EDIT")
        for name, (h, t, parent, zaxis) in bones.items():
            b = arm.edit_bones.new(name)
            b.head, b.tail = h, t
            if zaxis is not None:
                b.align_roll(Vector(zaxis))
            if parent:
                b.parent = arm.edit_bones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")
        self.rest = {b.name: np.array(b.matrix_local.to_3x3()) for b in arm.bones}
        self.head = {n: np.array(b[0], float) for n, b in bones.items()}
        self.tail = {n: np.array(b[1], float) for n, b in bones.items()}
        for p in self.ob.pose.bones:
            p.rotation_mode = "QUATERNION"

    def solve_leg(self, hips_rot, hips_pos, side, ankle, foot_rot, knee_out=0.06, pole=None):
        """pole = hướng đầu gối, bỏ trống thì theo hông và mũi chân. IK hai khúc giải tích: bàn chân đứng yên trên đất khi hông nhấp nhô."""
        th, sh, ft = f"thigh_{side}", f"shin_{side}", f"foot_{side}"
        root = hips_pos + hips_rot @ (self.head[th] - self.head["hips"])
        l1 = np.linalg.norm(self.head[sh] - self.head[th])
        l2 = np.linalg.norm(self.head[ft] - self.head[sh])
        d = np.asarray(ankle, float) - root
        dist = min(np.linalg.norm(d), (l1 + l2) * 0.9985)
        d /= np.linalg.norm(d)
        if pole is None:
            pole = hips_rot @ np.array(((knee_out if side == "r" else -knee_out), 1.0, 0.0)) + foot_rot @ np.array((0, 0.6, 0))
        fr = frame(d, pole)
        c = np.clip((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
        knee = root + fr[:, 0] * l1 * c + fr[:, 1] * l1 * math.sqrt(1 - c * c)
        end = root + d * dist
        fwd = np.array((0, 1.0, 0))
        w_th = hinged(knee - root, fr[:, 2]) @ frame(self.head[sh] - self.head[th], fwd).T
        w_sh = hinged(end - knee, fr[:, 2]) @ frame(self.head[ft] - self.head[sh], fwd).T
        return {th: hips_rot.T @ w_th, sh: w_th.T @ w_sh, ft: w_sh.T @ foot_rot}

    def fk(self, pose, want):
        """Hướng và vị trí đầu xương (hệ armature) của các xương cần biết và mọi tổ tiên."""
        rot_, pos = {}, {}

        def walk(n):
            if n in rot_:
                return
            parent, local = self.bones[n][2], pose.get(n, np.eye(3))
            if parent:
                walk(parent)
                rot_[n] = rot_[parent] @ local
                pos[n] = pos[parent] + rot_[parent] @ (self.head[n] - self.head[parent] + pose.get("move", {}).get(n, 0.0))
            else:
                rot_[n], pos[n] = local, pose["hips_pos"]
        for n in want:
            walk(n)
        return rot_, pos

    def skin(self, name, mesh, mats, ao, loose=()):
        """Dựng lưới, nướng che khuất vào màu đỉnh, gắn vào bộ xương. ao = (tầm dò, mức tối nhất)."""
        self.bind(mesh, skip=loose)
        ob = mesh.to_object(name, mats, color=True)
        B.ao_to_colors(ob, *ao)
        ob.parent = self.ob
        ob.modifiers.new("Armature", "ARMATURE").object = self.ob
        return ob

    def bind(self, mesh, skip=()):
        """Nhớ đỉnh và trọng số để tự kiểm tra tư thế; skip = xương mà đỉnh của nó không tính chạm đất."""
        names = list(self.bones)
        keep = [i for i, w in enumerate(mesh.weights) if not any(b in w for b in skip)]
        self._v = np.array([mesh.verts[i] for i in keep])
        self._w = np.array([[mesh.weights[i].get(b, 0.0) for b in names] for i in keep])

    def lowest(self, pose):
        """Độ cao đỉnh thấp nhất của lưới đã biến dạng theo tư thế."""
        (rot_, pos), z = self.fk(pose, self.bones), np.zeros(len(self._v))
        for k, n in enumerate(self.bones):
            z += self._w[:, k] * (pos[n][2] + (self._v - self.head[n]) @ rot_[n][2])
        return float(z.min())

    def action(self, name, frames):
        """frames: list các tư thế {xương: ma trận xoay so với cha, "hips_pos": vị trí hông, "move": {xương: độ dời theo hệ xương cha}},
        cách nhau một khung hình."""
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        slot = act.slots.new("OBJECT", "Armature")
        curves = act.layers.new("Layer").strips.new(type="KEYFRAME").channelbag(slot, ensure=True).fcurves
        n = len(frames)
        t = np.arange(n, dtype=np.float32)

        def put(path, idx, vals):
            fc = curves.new(path, index=idx)
            fc.keyframe_points.add(n)
            fc.keyframe_points.foreach_set("co", np.stack([t, np.asarray(vals, np.float32)], 1).ravel())
            fc.keyframe_points.foreach_set("interpolation", [1] * n)  # 1 = LINEAR
            fc.update()
        for b in self.bones:
            r = self.rest[b]
            q = [Matrix((r.T @ f.get(b, np.eye(3)) @ r).tolist()).to_quaternion() for f in frames]
            for i in range(1, n):
                if q[i].dot(q[i - 1]) < 0:
                    q[i].negate()
            for k in range(4):
                put(f'pose.bones["{b}"].rotation_quaternion', k, [x[k] for x in q])
        root = next(iter(self.bones))
        shifts = {root: [f["hips_pos"] - self.head[root] for f in frames]}
        for b in {b for f in frames for b in f.get("move", {})}:
            shifts[b] = [np.asarray(f.get("move", {}).get(b, (0, 0, 0)), float) for f in frames]
        for b, moves in shifts.items():
            off = [self.rest[b].T @ m for m in moves]
            for k in range(3):
                put(f'pose.bones["{b}"].location', k, [o[k] for o in off])
        self.ob.animation_data_create()
        self.ob.animation_data.action = act
        self.ob.animation_data.action_slot = slot
