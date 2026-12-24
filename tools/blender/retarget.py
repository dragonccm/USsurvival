"""Lấy chuyển động từ thư viện CC0 của Quaternius rồi chuyển sang bộ xương của mình.
Khác tư thế dựng (chữ T và chữ A) được bù trong không gian thế giới; hông theo tỉ lệ chiều dài chân; chân giải lại bằng IK
với đế giày lăn trên đất như một khối cứng: gót, ức bàn chân, mũi giày lần lượt đứng yên nên không trượt, không lún."""
import math
import os
import bpy
import numpy as np
from lib_anim import FPS, ease, slerp
from lib_rig import MIRROR, euler, frame, rot

DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../vendor/quaternius")
SRC = [os.path.join(DIR, f) for f in ("universal_animation_library.glb", "UAL2_Standard.glb")]
RATE = 100           # mẫu mỗi giây khi đọc thư viện
TURN = np.diag((-1.0, -1.0, 1.0))      # thư viện quay mặt về -Y, mình quay về +Y
# Hai bộ của thư viện đặt tên xương khác nhau: bộ 1 kiểu Rigify, bộ 2 kiểu Unreal. Mỗi xương của mình: (tên bộ 1, tên bộ 2).
NAMES = {"hips": ("DEF-hips", "pelvis"), "spine": ("DEF-spine.002", "spine_02"), "chest": ("DEF-spine.003", "spine_03"), "neck": ("DEF-neck", "neck_01"), "head": ("DEF-head", "Head")}
KNUCKLES = {}        # gốc ngón trỏ, giữa, út: cho biết nắm tay đang hướng cán kiếm về đâu
for _s, _x in (("r", "R"), ("l", "L")):
    for _o, _u in (("shoulder", "clavicle"), ("upper_arm", "upperarm"), ("forearm", "lowerarm"), ("hand", "hand"), ("thigh", "thigh"), ("shin", "calf"), ("foot", "foot")):
        NAMES[f"{_o}_{_s}"] = f"DEF-{_o}.{_x}", f"{_u}_{_s}"
    for _f in ("index", "middle", "pinky"):
        KNUCKLES[f"{_f}_{_s}"] = f"DEF-f_{_f}.01.{_x}", f"{_f}_01_{_s}"
UP = np.array((0, 0, 1.0))
FORWARD = np.array((0, 1.0, 0))
# Đế giày so với mắt cá: gót, ức bàn chân, mũi (mũi giày hơi hếch).
SOLE = np.array(((0, -0.070, -0.098), (0, 0.120, -0.098), (0, 0.222, -0.084)))


def clean(m):
    """Đưa ma trận trộn tuyến tính về ma trận xoay."""
    u, _, v = np.linalg.svd(m)
    return u @ v


class Library:
    """Đọc sẵn hướng (so với tư thế dựng) và vị trí khớp của các clip cần dùng thành mảng numpy."""

    def __init__(self, clips):
        self.data, self.rest, self.grip, left = {}, {}, {}, list(clips)
        for kind, path in enumerate(SRC):
            left = self._read(kind, path, left)
        if left:
            raise KeyError(f"thu vien khong co clip {left}")

    def _read(self, kind, path, clips):
        old, acts = set(bpy.data.objects), set(bpy.data.actions)
        bpy.ops.import_scene.gltf(filepath=path)
        new = [o for o in bpy.data.objects if o not in old]
        arm = next(o for o in new if o.type == "ARMATURE")
        for o in new:
            if o is not arm:
                bpy.data.objects.remove(o)
        sc = bpy.context.scene
        fps = sc.render.fps / sc.render.fps_base
        names = {b: n[kind] for b, n in NAMES.items()}
        rest = {b: arm.data.bones[n].matrix_local for b, n in names.items()}
        rest_pos = {b: TURN @ np.array(m.translation) for b, m in rest.items()}
        knuckle = {b: TURN @ np.array(arm.data.bones[n[kind]].head_local) for b, n in KNUCKLES.items()}
        grip = {s: frame(knuckle[f"index_{s}"] - knuckle[f"pinky_{s}"], knuckle[f"middle_{s}"] - rest_pos[f"hand_{s}"]) for s in "rl"}
        inv = {b: np.array(m.to_3x3()).T for b, m in rest.items()}
        found = {a.name: a for a in bpy.data.actions if a not in acts}
        for clip in [c for c in clips if c in found]:
            act = found[clip]
            arm.animation_data.action, arm.animation_data.action_slot = act, act.slots[0]
            length = act.frame_range[1] / fps
            n = round(length * RATE)
            rot = {b: np.zeros((n + 1, 3, 3)) for b in NAMES}
            pos = {b: np.zeros((n + 1, 3)) for b in NAMES}
            for i in range(n + 1):
                f = i / n * act.frame_range[1]
                sc.frame_set(int(f), subframe=f % 1)
                for b, name in names.items():
                    m = arm.pose.bones[name].matrix
                    rot[b][i] = TURN @ np.array(m.to_3x3().normalized()) @ inv[b] @ TURN
                    pos[b][i] = TURN @ np.array(m.translation)
            self.data[clip], self.rest[clip], self.grip[clip] = (length, rot, pos), rest_pos, grip
        self.rest_pos = self.rest_pos if kind else rest_pos
        bpy.data.objects.remove(arm)
        for a in found.values():      # trùng tên với clip của mình hoặc của bộ kia thì Blender thêm đuôi .001
            bpy.data.actions.remove(a)
        return [c for c in clips if c not in found]

    def length(self, clip):
        return self.data[clip][0]

    def at(self, clip, seconds, loop=False):
        length, rot, pos = self.data[clip]
        x = (seconds % length if loop else min(max(seconds, 0.0), length)) / length
        n = len(pos["hips"]) - 1
        i = min(int(x * n), n - 1)
        w = x * n - i
        mix = lambda a: a[i] * (1 - w) + a[i + 1] * w
        return {b: clean(mix(rot[b])) for b in NAMES}, {b: mix(pos[b]) for b in NAMES}


class Retarget:
    def __init__(self, c, lib):
        self.c, self.lib = c, lib
        h, src = c.human, lib.rest_pos
        leg = np.linalg.norm(h.knee - h.hip) + np.linalg.norm(h.ankle - h.knee)
        self.scale = leg / (np.linalg.norm(src["shin_r"] - src["thigh_r"]) + np.linalg.norm(src["foot_r"] - src["shin_r"]))
        self.fit = self._fit(src)
        self.fits = {}       # clip của bộ 2 có tư thế dựng riêng
        self.mean = {}

    def _fit(self, src):
        """Xoay từ hướng xương của mình sang hướng xương thư viện, trong tư thế dựng."""
        h, fit = self.c.human, {}
        for s, x in (("r", 1), ("l", -1)):
            flip = np.array((x, 1, 1))
            for b, mine, ref in (("upper_arm", h.elbow - h.shoulder, "forearm"), ("forearm", h.wrist - h.elbow, "hand"), ("thigh", h.knee - h.hip, "shin"), ("shin", h.ankle - h.knee, "foot")):
                fit[f"{b}_{s}"] = frame(src[f"{ref}_{s}"] - src[f"{b}_{s}"], FORWARD) @ frame(mine * flip, FORWARD).T
        return fit

    # --- Thân ---
    def torso(self, rot, pos, amount=1.0):
        """Hông, lưng, đầu. Vị trí hông suy từ điểm giữa hai khớp háng nên không phụ thuộc gốc xương hông."""
        rig = self.c.rig
        w = {b: rot[b] if amount == 1.0 else slerp(np.eye(3), rot[b], amount) for b in ("hips", "spine", "chest", "neck", "head")}
        p = {"hips": w["hips"]}
        for b, parent in (("spine", "hips"), ("chest", "spine"), ("neck", "chest"), ("head", "neck")):
            p[b] = w[parent].T @ w[b]
        mid = (pos["thigh_r"] + pos["thigh_l"]) / 2 * self.scale
        joint = (rig.head["thigh_r"] + rig.head["thigh_l"]) / 2
        p["hips_pos"] = mid - w["hips"] @ (joint - rig.head["hips"])
        return p

    # --- Tay ---
    def _arm(self, rot, s):
        up, lo = rot[f"upper_arm_{s}"] @ self.fit[f"upper_arm_{s}"], rot[f"forearm_{s}"] @ self.fit[f"forearm_{s}"]
        return rot["chest"].T @ up, up.T @ lo

    def arm_mean(self, clip, s):
        """Tư thế tay trung bình của cả clip, làm gốc để tính độ vung."""
        if (clip, s) not in self.mean:
            _, rot, _ = self.lib.data[clip]
            both = [self._arm({b: rot[b][i] for b in rot}, s) for i in range(len(rot["hips"]))]
            self.mean[clip, s] = tuple(clean(np.mean([a[k] for a in both], 0)) for k in (0, 1))
        return self.mean[clip, s]

    def swing_arm(self, p, clip, rot, s, carry, amount, elbow=None):
        """Tay = thế mang vũ khí của mình + độ vung của thư viện nhân amount. carry là kết quả của lib_anim.arm()."""
        now, mean = self._arm(rot, s), self.arm_mean(clip, s)
        d = [slerp(np.eye(3), a @ m.T, k) for a, m, k in zip(now, mean, (amount, amount if elbow is None else elbow))]
        sh = carry[f"shoulder_{s}"]
        p[f"shoulder_{s}"] = sh
        p[f"upper_arm_{s}"] = sh.T @ d[0] @ sh @ carry[f"upper_arm_{s}"]
        p[f"forearm_{s}"] = d[1] @ carry[f"forearm_{s}"]
        p[f"wrist_{s}"] = carry[f"wrist_{s}"]

    def copy_arm(self, p, rot, s, wrist=None):
        """Chép nguyên cánh tay của thư viện."""
        up, lo = self._arm(rot, s)
        p.update({f"shoulder_{s}": np.eye(3), f"upper_arm_{s}": up, f"forearm_{s}": lo, f"wrist_{s}": np.eye(3) if wrist is None else wrist})

    # --- Chép cả người (bộ 2: chém, đỡ, chặt cây) ---
    def whole(self, clip, seconds, loop=False, clav=0.6, grip="r", shift=(0, 0), flip=False):
        """Tư thế đầy đủ của thư viện: thân, vai, tay, cổ tay cầm đúng hướng cán, và chỗ đặt hai bàn chân trong p["feet"].
        clav = phần nhún vai giữ lại; grip = tay nào lấy hướng cán từ các đốt ngón, tay kia cổ tay thẳng theo cẳng tay; flip = soi gương trái phải."""
        rot, pos = self.lib.at(clip, seconds, loop)
        if flip:
            rot = {swap(b): MIRROR @ m @ MIRROR for b, m in rot.items()}
            pos = {swap(b): MIRROR @ v for b, v in pos.items()}
        key = id(self.lib.rest[clip])
        if key not in self.fits:
            self.fits[key] = self._fit(self.lib.rest[clip])
        fit, src, h = self.fits[key], self.lib.rest[clip], self.c.human
        p = self.torso(rot, pos)
        off = np.array((*shift, 0.0))
        p["hips_pos"] = p["hips_pos"] + off
        for s, x in (("r", 1), ("l", -1)):
            side = np.array((x, 1, 1))
            chest, up, lo = rot["chest"], rot[f"upper_arm_{s}"] @ fit[f"upper_arm_{s}"], rot[f"forearm_{s}"] @ fit[f"forearm_{s}"]
            sh = slerp(np.eye(3), chest.T @ rot[f"shoulder_{s}"], clav)
            hand = lo
            if s in grip:
                hand = rot[f"hand_{s}"] @ self.lib.grip[clip][s] @ frame(h.grip_axis * side, h.hand_dir * side).T
                lo = untwist(lo, hand, (h.wrist - h.elbow) * side, h.grip_axis * side)
            p.update({f"shoulder_{s}": sh, f"upper_arm_{s}": (chest @ sh).T @ up, f"forearm_{s}": up.T @ lo, f"wrist_{s}": lo.T @ hand})
        p["feet"] = {}
        for s, x in (("r", 1), ("l", -1)):
            a = pos[f"foot_{s}"] * self.scale + np.array((0.035 * x, 0, self.c.ankle[2] - src["foot_r"][2] * self.scale)) + off
            a[2] = max(a[2], -(SOLE @ rot[f"foot_{s}"].T)[:, 2].min())
            p["feet"][s] = a, rot[f"foot_{s}"], rot[f"thigh_{s}"] @ np.array((0, 1.0, 0))
        return p

    def plant(self, p):
        """Giải chân từ p["feet"] rồi bỏ khoá đó đi."""
        for s, (a, r, pole) in p.pop("feet").items():
            a = a + (0, 0, max(-sole_low(a, r)[1], 0))
            p.update(self.c.rig.solve_leg(p["hips"], p["hips_pos"], s, a, r, pole=pole))
        return p

    def footed(self, p):
        """Tư thế có sẵn, thêm p["feet"] suy từ chính nó để trộn được với whole()."""
        rot, pos = self.c.rig.fk(p, ("foot_r", "foot_l"))
        return p | {"feet": {s: (pos[f"foot_{s}"], rot[f"foot_{s}"], rot[f"thigh_{s}"] @ np.array((0, 1.0, 0))) for s in "rl"}}

    # --- Chân ---
    def legs_fk(self, p, rot):
        for s in "rl":
            th, sh = rot[f"thigh_{s}"] @ self.fit[f"thigh_{s}"], rot[f"shin_{s}"] @ self.fit[f"shin_{s}"]
            p[f"thigh_{s}"], p[f"shin_{s}"] = p["hips"].T @ th, th.T @ sh
            p[f"foot_{s}"] = sh.T @ rot[f"foot_{s}"]

    def ankle(self, rot, pos, s, widen=0.035):
        """Mắt cá theo tỉ lệ chân; đế giày thấp nhất không được dưới mặt đất."""
        a = pos[f"foot_{s}"] * self.scale + np.array((widen if s == "r" else -widen, 0, self.c.ankle[2] - self.lib.rest_pos["foot_r"][2] * self.scale))
        a[2] = max(a[2], -(SOLE @ rot[f"foot_{s}"].T)[:, 2].min())
        return a


def swap(b):
    """Tên xương bên kia."""
    return b[:-1] + {"r": "l", "l": "r"}[b[-1]] if b[-2:] in ("_r", "_l") else b


def mix(a, b, w):
    """Trộn hai tư thế có p["feet"]: khớp thì slerp, hông và bàn chân đi thẳng trong không gian nên chân đã đặt không trôi."""
    if w <= 0.0 or w >= 1.0:
        return dict(b if w >= 1.0 else a)
    out = {}
    for k in {**a, **b}:
        if k == "feet":
            out[k] = {s: (a[k][s][0] * (1 - w) + b[k][s][0] * w, slerp(a[k][s][1], b[k][s][1], w), a[k][s][2] * (1 - w) + b[k][s][2] * w) for s in "rl"}
        elif k == "hips_pos":
            out[k] = a[k] * (1 - w) + b[k] * w
        else:
            out[k] = slerp(a.get(k, np.eye(3)), b.get(k, np.eye(3)), w)
    return out


def untwist(lo, hand, bone, side, share=0.55):
    """Dồn một phần độ vặn của bàn tay vào cẳng tay, nếu không da cổ tay bị xoắn. bone = hướng cẳng tay, side = trục cán, trong thế dựng."""
    ax = lo @ bone
    ax = ax / np.linalg.norm(ax)
    a, b = lo @ side, hand @ side
    a, b = a - ax * (a @ ax), b - ax * (b @ ax)
    if min(np.linalg.norm(a), np.linalg.norm(b)) < 0.2:
        return lo
    return rot(ax, math.degrees(math.atan2(ax @ np.cross(a, b), a @ b)) * share) @ lo


def sole_low(a, r):
    pts = a + SOLE @ r.T
    return pts[:, 2].argmin(), pts[:, 2].min()


def runs(on):
    """(bắt đầu, độ dài) của đoạn True dài nhất trên vòng tròn."""
    n, best = len(on), (0, 0)
    for i in range(n):
        if on[i] and not on[i - 1]:
            k = 0
            while k < n and on[(i + k) % n]:
                k += 1
            best = max(best, (i, k), key=lambda b: b[1])
    return best


class Stride:
    """Quỹ đạo hai bàn chân của một clip bước, đã chuẩn hoá: pha 0 = chân phải chạm đất, chân trụ lùi đều đúng travel mỗi vòng."""

    def __init__(self, rt, clip, contact=0.035, pitch=1.0, widen=0.035):
        self.rt, self.clip = rt, clip
        self.length = rt.lib.length(clip)
        n = self.n = 200
        data = [rt.lib.at(clip, i / n * self.length, loop=True) for i in range(n)]
        self.ank, self.foot, self.stance = {}, {}, {}
        speeds = []
        for s in "rl":
            ident = [slerp(np.eye(3), r[f"foot_{s}"], pitch) for r, _ in data]
            ank = np.array([rt.ankle({**r, f"foot_{s}": f}, p, s, widen) for (r, p), f in zip(data, ident)])
            low = np.array([sole_low(a, f)[1] for a, f in zip(ank, ident)])
            ball = np.array([(a + f @ SOLE[1])[1] for a, f in zip(ank, ident)])
            back = np.roll(ball, -1) - ball < 0
            start, count = runs((low < low.min() + contact) & back)
            self.ank[s], self.foot[s], self.stance[s] = ank, np.array(ident), (start, count)
            speeds.append(-(ball[(start + int(count * 0.7)) % n] - ball[(start + int(count * 0.3)) % n]) / (int(count * 0.7) - int(count * 0.3)) * n / self.length)
        self.phase = self.stance["r"][0] / n
        self.speed = float(np.mean(speeds))
        self.duty = float(np.mean([self.stance[s][1] / n for s in "rl"]))

    def plant(self, travel):
        """Kéo sải chân cho mỗi vòng đi đúng travel mét rồi khoá đế giày vào mặt đất trong pha trụ."""
        n, out = self.n, {}
        stretch = travel / (self.speed * self.length)
        for s in "rl":
            ank, rot, (start, count) = self.ank[s].copy(), self.foot[s], self.stance[s]
            mean = (self.ank["r"][:, 1].mean() + self.ank["l"][:, 1].mean()) / 2
            ank[:, 1] = mean + (ank[:, 1] - mean) * stretch
            idx = (start + np.arange(count)) % n
            # Đế lăn: mỗi điểm của đế đứng yên khi nó đang chạm, nên mắt cá xê dịch thêm một đoạn "roll" so với bàn chân áp đất.
            touch = [SOLE[sole_low(ank[i], rot[i])[0]] for i in idx]
            spin = np.array([t - rot[i] @ t for i, t in zip(idx, touch)])
            want = np.stack((spin[:, 0], spin[:, 1] - travel * np.arange(count) / n, spin[:, 2] - SOLE[0, 2] - np.array([t[2] - SOLE[0, 2] for t in touch])), 1)
            base = np.array((np.median(ank[idx, 0] - want[:, 0]), np.median(ank[idx, 1] - want[:, 1]), 0))
            fix, roll = np.zeros((n, 3)), np.zeros(n)
            fix[idx], roll[idx] = want + base - ank[idx], spin[:, 1]
            # Pha vung: chuyển dần từ độ lệch lúc rời đất sang độ lệch lúc chạm đất.
            gap = n - count
            for k in range(gap):
                i, w = (start + count + k) % n, ease(0, 1, (k + 1) / (gap + 1))
                fix[i] = fix[idx[-1]] * (1 - w) + fix[idx[0]] * w
                roll[i] = roll[idx[-1]] * (1 - w) + roll[idx[0]] * w
            ank += fix
            # Ngang, tịnh tiến theo hướng đi, xê dịch theo hướng mũi giày, cao.
            out[s] = np.stack((ank[:, 0], ank[:, 1] - roll, roll, ank[:, 2]), 1)
        return out

    def at(self, table, p, s):
        x = (p + self.phase) % 1 * self.n
        i, w = int(x), x % 1
        j = (i + 1) % self.n
        return table[s][i % self.n] * (1 - w) + table[s][j] * w, clean(self.foot[s][i % self.n] * (1 - w) + self.foot[s][j] * w)


def off_floor(c, p, step=3.0):
    """Ngồi, khuỵu hay nằm: gấu áo choàng trải trên mặt đất chứ không xuyên xuống. Xoay về phía nào nâng được đuôi vải thì xoay."""
    rig, names = c.rig, ("cape_1", "cape_2")
    ends = [(rig.tail[b] - rig.head[b]) for b in names]
    if rig.fk(p, ("chest",))[1]["chest"][2] > 1.25:       # đứng thì gấu còn cách đất xa
        return

    def tail(b, d):
        r, pos = rig.fk(p, (b,))
        return (pos[b] + r[b] @ d)[2]
    for b, d in zip(names, ends):
        for _ in range(30):
            z = tail(b, d)
            if z >= 0.03:
                break
            old, tries = p[b], []
            for k in (step, -step):
                p[b] = old @ euler(x=k)
                tries.append((tail(b, d), p[b]))
            best = max(tries, key=lambda x: x[0])
            p[b] = best[1] if best[0] > z else old
            if best[0] <= z:
                break


def drape_cape(c, frames, base, loop, lift=7.0, whip=0.55, wave=(0.0, 0.0)):
    """Áo choàng hai khúc như con lắc có quán tính: thân nẩy lên thì vải trĩu xuống, thân hạ thì vải bốc lên, gấu trễ hơn vai.
    base = góc bay (vai, gấu) trung bình, hoặc hàm của phần thời gian."""
    n = len(frames) - 1 if loop else len(frames)
    at = base if callable(base) else lambda t: base
    chest = []
    for f in frames[:n]:
        r, pos = c.rig.fk(f, ("chest",))
        # Gập lưng: vải trượt theo sống lưng xuống mông thay vì chìa ra như tấm ván.
        up = f["hips"].T @ r["chest"] @ UP
        bend = max(math.degrees(math.atan2(up[1], up[2])) - 18.0, 0.0)
        chest.append((pos["chest"][2], *(r["chest"] @ UP), *(r["chest"] @ FORWARD)[:2], bend))
    chest = np.array(chest)
    dt = 1 / FPS
    ahead = np.roll(chest, -1, 0) if loop else np.vstack((chest[1:], chest[-1:]))
    rise = (ahead[:, 0] - chest[:, 0]) / dt
    a, va, b, vb = *(float(at(0)[0]), 0.0), *(float(at(0)[1]), 0.0)
    result = []
    for step in range(n * (4 if loop else 1)):
        i = step % n
        up, lo = at(i / max(n - 1, 1))
        for _ in range(4):
            h = dt / 4
            va += (120.0 * (up - lift * rise[i] * 2.2 - a) - 9.0 * va) * h
            a += va * h
            vb += (90.0 * (lo - whip * va * 0.06 * lift / 7.0 - b) - 6.5 * vb) * h
            b += vb * h
        result.append((a, b))
    result = result[-n:]
    for i, f in enumerate(frames):
        k = i % n
        lean = math.degrees(math.atan2(-chest[k][2], chest[k][3]))
        # Vai vặn thì vải chỉ theo một phần, phần còn lại vẫn buông về phía sau hướng đi.
        side = 65.0 * math.tanh(math.degrees(math.atan2(-chest[k][4], chest[k][5])) / 65.0)      # vặn quá thì vải quấn theo người, không hất lên đầu
        f["cape_1"] = euler(z=-side * 0.6) @ euler(x=min(-lean - result[k][0], 4.0 + 0.8 * chest[k][6]))
        f["cape_2"] = euler(z=-side * 0.15) @ euler(x=-result[k][1] + 0.5 * chest[k][6])
        off_floor(c, f)
    return frames
