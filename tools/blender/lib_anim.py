"""Khung dựng hoạt ảnh người: khoá Hermite, IK tay chân, dáng đi, vạt áo và khiên. Từng nhân vật chỉ khai báo khoá tư thế."""
import math
import numpy as np
from lib_rig import MIRROR, euler, frame, hinged, mirror, rot

FPS = 50
ARM_DOWN = 35.0      # tư thế dựng là chữ A; góc này hạ tay xuôi thân
ELBOW_AXIS = (0.707, 0, 0.707)


def wave(p, phase=0.0):
    return math.sin(2 * math.pi * (p - phase))


def keyed(keys, x, period=None):
    """Nội suy Hermite qua các khoá (vị trí, giá trị...); period = lặp vòng liền mạch."""
    ks = [(k[0], np.array(k[1:], float)) for k in keys]
    if period:
        x = (x - ks[0][0]) % period + ks[0][0]
        ks = [(ks[-1][0] - period, ks[-1][1])] + ks + [(ks[0][0] + period, ks[0][1]), (ks[1][0] + period, ks[1][1])]
    else:
        ks = [ks[0]] + ks + [ks[-1]]
    lo = 1 if not period else 0
    i = max(j for j in range(lo, len(ks) - 1) if ks[j][0] <= x or j == lo)
    i = min(i, len(ks) - 2 if period else len(ks) - 3)

    def tangent(j):
        a, b = ks[max(j - 1, 0)], ks[min(j + 1, len(ks) - 1)]
        return (b[1] - a[1]) / (b[0] - a[0]) if b[0] > a[0] else np.zeros_like(b[1])
    (x0, y0), (x1, y1) = ks[i], ks[i + 1]
    h = x1 - x0
    t = min(max((x - x0) / h, 0), 1)
    return ((1 + 2 * t) * (1 - t) ** 2 * y0 + t * (1 - t) ** 2 * h * tangent(i) + t * t * (3 - 2 * t) * y1 + t * t * (t - 1) * h * tangent(i + 1))


def arm(side, swing, out=0.0, elbow=25.0, twist=0.0, wrist=0.0, shrug=0.0):
    """swing > 0 đưa tay ra trước, out > 0 dang ra, twist xoay cẳng tay vào trong."""
    m = {"shoulder": euler(z=swing * 0.12, y=-shrug), "upper_arm": euler(x=swing) @ euler(z=twist) @ euler(y=ARM_DOWN - out),
         "forearm": rot(ELBOW_AXIS, elbow), "wrist": rot(ELBOW_AXIS, wrist)}
    return {f"{k}_{side}": (v if side == "r" else mirror(v)) for k, v in m.items()}


class Clip:
    """Dựng tư thế cho một bộ xương người. toe = khoảng cách mắt cá tới mũi giày; shield = có khiên ở tay trái."""

    def __init__(self, rig, human, cape=False, skirt=False, shield=False):
        self.rig, self.human = rig, human
        self.cape, self.skirt, self.shield = cape, skirt, shield
        self.ankle = rig.head["foot_r"]

    def foot(self, side, y=0.0, z=0.0, x=0.0, pitch=0.0):
        """Vị trí mắt cá. Mũi giày chúc xuống (pitch < 0) thì mắt cá phải đủ cao để mũi không xuyên đất."""
        if z >= 0.0:        # z âm: cố ý chôn dưới đất (draugr chui lên)
            z = max(z, 0.228 * math.sin(math.radians(-pitch)) - 0.012 if pitch < 0 else 0.0)
        return np.array(((self.ankle[0] + x) * (1 if side == "r" else -1), self.ankle[1] + y, self.ankle[2] + z))

    def pose(self, hips_pos, hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), cape=(0, 0), feet=None, shield=None, **arms):
        """hips_pos lệch so với tư thế dựng. feet = {bên: (vị trí mắt cá, góc bàn chân, xoay ngang)}. cape = góc bay (độ) so với phương đứng.
        shield = (hướng mặt khiên, phần xoay theo thân 0..1)."""
        rig = self.rig
        p = {"hips": euler(*hips), "spine": euler(*spine), "chest": euler(*chest), "neck": euler(*neck), "head": euler(*head)}
        pos = rig.head["hips"] + np.array(hips_pos, float)
        p["hips_pos"] = pos
        for s, a in arms.items():
            p.update(arm(s, **a))
        for s, (ank, pitch, yaw) in (feet or {}).items():
            x = 1 if s == "r" else -1
            p.update(rig.solve_leg(p["hips"], pos, s, ank, euler(x=pitch, z=-yaw * x)))
        body = p["hips"] @ p["spine"] @ p["chest"]
        if self.cape:
            # Áo choàng tính theo phương đứng của thế giới: thân cúi thì nó vẫn rủ hoặc bay ra sau.
            up = body @ np.array((0, 0, 1.0))
            lean = math.degrees(math.atan2(-up[1], up[2]))
            p["cape_1"] = euler(x=min(-lean - cape[0], 4.0))
            p["cape_2"] = euler(x=-cape[1])
        if self.shield and shield is not None:
            self.face_shield(p, *shield)
        return p

    def face_shield(self, p, normal, follow=0.0):
        """Xoay hand_l quanh thanh nắm để mặt khiên hướng về normal mà nắm tay vẫn ôm thanh."""
        world, _ = self.rig.fk(p, ("wrist_l",))
        body, _ = self.rig.fk(p, ("chest",))
        n = np.array(normal, float)
        n = unit((1 - follow) * n + follow * (body["chest"] @ n))
        bar, face = MIRROR @ self.human.grip_axis, MIRROR @ self.human.hand_dir
        w = world["wrist_l"]
        p["hand_l"] = w.T @ frame(n, w @ bar) @ frame(face, bar).T

    def grasp(self, p, side, at, shaft=None, blade=None, elbow=(0.3, -0.6, -0.75), body=1.0):
        """IK tay: đưa tâm nắm tay tới at, tính từ khớp ngực theo hướng thân (body = 1) hoặc theo phương thế giới (0).
        shaft = hướng cán (phía ngón cái), blade = hướng các ngón; bỏ trống thì cổ tay thẳng theo cẳng tay."""
        rig, x = self.rig, 1 if side == "r" else -1
        rot_, pos = rig.fk(p, ("chest", f"shoulder_{side}"))
        base = rot_["chest"] if body else np.eye(3)
        # Vai đưa theo tay một phần để tầm với tự nhiên.
        target = pos["chest"] + base @ np.array(at, float)
        root = pos[f"shoulder_{side}"] + rot_[f"shoulder_{side}"] @ (rig.head[f"upper_arm_{side}"] - rig.head[f"shoulder_{side}"])
        flip = np.diag((x, 1.0, 1.0))
        up0, lo0 = flip @ (self.human.elbow - self.human.shoulder), flip @ (self.human.wrist - self.human.elbow)
        hand0, grip0 = flip @ self.human.hand_dir, flip @ self.human.grip_axis
        held0 = flip @ (self.human.grip - self.human.wrist)
        pole = base @ (np.array(elbow, float) * (x, 1, 1))
        l1, l2 = np.linalg.norm(up0), np.linalg.norm(lo0)
        back = np.array((0, -1.0, 0))
        hand, wrist = None, target
        # Tâm nắm lệch khỏi cổ tay theo hướng bàn tay, mà hướng này lại tuỳ cẳng tay: lặp vài lần là hội tụ.
        for _ in range(6):
            d = wrist - root
            dist = min(max(np.linalg.norm(d), abs(l1 - l2) + 0.02), (l1 + l2) * 0.998)
            d = unit(d)
            fr = frame(d, pole)
            c = np.clip((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
            el = root + fr[:, 0] * l1 * c + fr[:, 1] * l1 * math.sqrt(1 - c * c)
            end = root + d * dist
            w_up = hinged(el - root, fr[:, 2]) @ frame(up0, back).T
            w_lo = hinged(end - el, fr[:, 2]) @ frame(lo0, back).T
            if shaft is None:
                hand = w_lo
            else:
                g = unit(base @ np.array(shaft, float))
                f = base @ np.array(blade, float) if blade is not None else end - el
                hand = frame(g, f) @ frame(grip0, hand0).T
            wrist = target - hand @ held0
        # Một nửa độ vặn của bàn tay dồn vào cẳng tay, nếu không da cổ tay bị xoắn như giấy gói kẹo.
        ax = unit(end - el)
        q = hand @ w_lo.T
        a = w_lo @ grip0
        b = q @ a
        a, b = a - ax * (a @ ax), b - ax * (b @ ax)
        if np.linalg.norm(a) > 0.2 and np.linalg.norm(b) > 0.2:
            twist = math.degrees(math.atan2(ax @ np.cross(a, b), a @ b))
            w_lo = rot(ax, twist * 0.55) @ w_lo
        s = rot_[f"shoulder_{side}"]
        p[f"upper_arm_{side}"], p[f"forearm_{side}"], p[f"wrist_{side}"] = s.T @ w_up, w_up.T @ w_lo, w_lo.T @ hand
        return p

    def drape(self, p):
        """Vạt áo theo đùi: tấm trước bám đùi nhấc cao nhất, tấm sau bám đùi đưa ra sau nhất, bên kia bị kéo theo một phần.
        p["skirt_back"] = góc tấm sau đặt tay (ngồi: vải trải ra sau lưng)."""
        if not self.skirt or "draped" in p:
            return p
        flex = {}
        for s in "rl":
            d = p.get(f"thigh_{s}", np.eye(3)) @ np.array((0, 0, -1.0))
            flex[s] = math.degrees(math.atan2(d[1], -d[2]))
        hi, lo = soft_max(flex["r"], flex["l"]), -soft_max(-flex["r"], -flex["l"])
        for s in "rl":
            front = soft_max(flex[s], hi * (0.75 if hi > 0 else 1.0))
            back = -soft_max(-flex[s], -lo * (0.75 if lo < 0 else 1.0))
            p[f"skirt_f_{s}"] = euler(x=min(max(front, -10.0), 104.0))
            p[f"skirt_b_{s}"] = euler(x=p.get("skirt_back", min(back, 60.0)))
        return p


def soft_max(a, b, soft=8.0):
    """Lớn nhất nhưng bo tròn chỗ đổi vai để vải không giật."""
    return 0.5 * (a + b + math.sqrt((a - b) ** 2 + soft * soft)) - soft * 0.25


def unit(v):
    return v / np.linalg.norm(v)


def cycle(c, duration, fn):
    """Clip lặp: khung cuối trùng khung đầu."""
    n = round(duration * FPS)
    return [fn((i % n) / n) for i in range(n + 1)]


def once(duration, fn):
    n = round(duration * FPS)
    return [fn(i / n) for i in range(n + 1)]


def tracks(table, t):
    return {k: keyed(v, t) for k, v in table.items()}


def ease(a, b, x):
    t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)


def slerp(a, b, w):
    from mathutils import Matrix
    q = Matrix(a.tolist()).to_quaternion().slerp(Matrix(b.tolist()).to_quaternion(), min(max(w, 0), 1))
    return np.array(q.to_matrix())


def gait(c, duration, speed, stance, front, swing_keys, body):
    """Dựng bước chạy/đi. Pha 0 = chân phải chạm đất. Trong pha trụ, bàn chân lùi đúng bằng vận tốc thân nên không trượt."""
    travel = speed * duration * stance
    back = front - travel

    def leg_path(q):
        """q trong [0, 1): vị trí mắt cá (y, z) và góc bàn chân."""
        if q < stance:
            t = q / stance
            y = front - travel * t
            lift = max(0.0, (t - 0.55) / 0.45)
            flat = max(0.0, 1 - t / 0.18)
            pitch = body["strike"] * flat - body["toe_off"] * lift ** 1.6
            # Nhón gót: mắt cá quay quanh mũi giày nên phải nâng lên và tiến tới tương ứng.
            a = math.radians(-min(pitch, 0))
            r = math.radians(max(pitch, 0))
            return y + 0.160 * (1 - math.cos(a)) * 0.9 - 0.02 * math.sin(r), 0.153 * math.sin(a) + 0.065 * math.sin(r), pitch
        t = (q - stance) / (1 - stance)
        a, r = math.radians(body["toe_off"]), math.radians(body["strike"])
        first = (0.0, back + 0.13 * (1 - math.cos(a)), 0.153 * math.sin(a), -body["toe_off"])
        last = (1.0, front - 0.02 * math.sin(r), 0.065 * math.sin(r), body["strike"])
        slope0 = -travel / stance * (1 - stance)
        y, z, pitch = keyed([first, *swing_keys, last], t)
        # Bù vận tốc hai đầu để không giật khi rời và chạm đất.
        y += slope0 * t * (1 - t) ** 4 * 0.6
        return y, z, pitch

    def f(p):
        feet = {}
        for s, off in (("r", 0.0), ("l", 0.5)):
            y, z, pitch = leg_path((p + off) % 1)
            feet[s] = (c.foot(s, y, z, body["width"]), pitch, 5)
        step = 2 * p % 1
        bob = body["bob"] * math.cos(2 * math.pi * (step - body["low"]))
        tw = math.cos(2 * math.pi * p)          # +1 khi chân phải ở trước
        side = wave(p, body.get("side", 0.0))   # dồn trọng tâm về chân trụ
        lean = body["lean"]
        sw, el = body["arm"], body["elbow"]
        arms = {}
        for s, k in (("r", -1), ("l", 1)):
            a = k * math.cos(2 * math.pi * (p - 0.03))
            # Tay phải cầm vũ khí: vung ngắn hơn, khuỷu mở và cổ tay gập xuống để rìu không quẹt qua đầu.
            grip = 0.62 if s == "r" else body.get("left_swing", 1.0)
            arms[s] = dict(swing=sw * a * grip + body["arm_bias"], out=body["arm_out"] + body.get(f"out_{s}", 0), elbow=(el + body["elbow_add"] * a) * grip, twist=10, wrist=body.get("wrist_r", -22) if s == "r" else 6 * a)
        flap = wave(step, 0.15)
        hunch = body.get("hunch", 0.0)
        return c.pose((0.022 * side * body.get("sway", 1), 0, body["drop"] - bob),
                      hips=(-lean * 0.35 + 1.5 * flap, 2.6 * side, body["hip_yaw"] * tw),
                      spine=(-lean * 0.35 - hunch * 0.45, -1.8 * side, -body["hip_yaw"] * 0.9 * tw), chest=(-lean * 0.30 - 1.5 * flap - hunch * 0.55, -1.0 * side, -body["chest_yaw"] * tw),
                      neck=(lean * 0.35 + hunch * 0.3, 0, body["chest_yaw"] * 0.4 * tw), head=(lean * 0.45 + hunch * 0.45, 0, body["chest_yaw"] * 0.5 * tw),
                      cape=(body["cape"] + body["flap"] * flap, body["cape"] * 0.35 + body["flap"] * 1.4 * wave(step, 0.38)), feet=feet, shield=body.get("shield"), **arms)
    return cycle(c, duration, f)


def measure(c, p, side):
    """Vị trí nắm tay và hướng cán của một tư thế có sẵn, viết theo khoá của perform()."""
    rot_, pos = c.rig.fk(p, ("chest", f"wrist_{side}"))
    flip = np.diag((1.0 if side == "r" else -1.0, 1.0, 1.0))
    h, w, base = c.human, rot_[f"wrist_{side}"], rot_["chest"]
    at = base.T @ (pos[f"wrist_{side}"] + w @ flip @ (h.grip - h.wrist) - pos["chest"])
    return tuple(at), tuple(base.T @ w @ flip @ h.grip_axis)


def perform(c, duration, table, rest, loop=False, after=None):
    """Clip diễn từ bảng khoá; thiếu dòng nào thì đứng theo rest, khoá (t, None) nghĩa là đúng bằng rest.
    turn (xoay hông, xoay ngực) | lean (cúi trước, nghiêng) | at (hông: trước, cao) | r, l (bàn chân: trước, cao, góc)
    ra (nắm tay phải xyz, hướng cán xyz) | la (nắm tay trái xyz) | lb (hướng cán tay trái) | face (hướng mặt khiên)
    look (ngẩng, quay đầu) | cape | elbow_r, elbow_l (hướng cùi chỏ). Tay tính từ khớp ngực, theo hướng thân."""
    keys = {}
    for name, base in rest.items():
        if isinstance(base, tuple):
            keys[name] = [(k[0], *base) if len(k) == 2 and k[1] is None else k for k in table.get(name, [(0, None)])]
    fr = rest["feet"]

    def f(t):
        k = {n: keyed(v, t, 1.0 if loop and len(v) > 2 else None) if len(v) > 1 else np.array(v[0][1:], float) for n, v in keys.items()}
        (hy, cy), (l, side) = k["turn"], k["lean"]
        feet = {s: (c.foot(s, k[s][0], k[s][1], fr[s][0], k[s][2]), k[s][2], fr[s][1]) for s in "rl"}
        yaw = hy + cy
        p = c.pose((0, k["at"][0], k["at"][1]), hips=(-l * 0.25, side * 0.2, hy), spine=(-l * 0.4, side * 0.4, cy * 0.45), chest=(-l * 0.35, side * 0.4, cy * 0.55),
                   neck=(l * 0.30 + k["look"][0] * 0.4, 0, -yaw * 0.35 + k["look"][1] * 0.4), head=(l * 0.45 + k["look"][0] * 0.6, -side * 0.6, -yaw * 0.45 + k["look"][1] * 0.6),
                   cape=k["cape"], feet=feet)
        c.grasp(p, "r", k["ra"][:3], k["ra"][3:], elbow=k["elbow_r"])
        c.grasp(p, "l", k["la"], k["lb"] if "lb" in k else None, elbow=k["elbow_l"])
        if c.shield:
            c.face_shield(p, k["face"])
        return after(p, t) if after else p
    return cycle(c, duration, f) if loop else once(duration, f)


def lay_weapon(c, p, along, amount, side="r"):
    """Xoay riêng xương gắn vũ khí của một tay cho cán nằm dọc along và lưỡi áp mặt đất."""
    w, mirror = c.rig.fk(p, (f"wrist_{side}",))[0][f"wrist_{side}"], np.array((1 if side == "r" else -1, 1, 1))
    g = unit(np.array(along, float))
    flat = frame(g, np.cross(np.array((0, 0, 1.0)), g)) @ frame(c.human.grip_axis * mirror, c.human.hand_dir * mirror).T
    p[f"hand_{side}"] = slerp(np.eye(3), w.T @ flat, amount)


def tumble(c, duration, table, brace=(0.46, 0.74)):
    """Clip ngã gục: khoá bằng góc khớp rồi hạ cả người xuống sát đất theo đỉnh thấp nhất của lưới.
    pitch (đổ trước +, sau -) | roll | h (hông trước, cao tuyệt đối) | bend (gập lưng) | head | thigh, shin (phải, trái) | foot
    ar, al (đưa trước, dang, khuỷu) | face | cape | lay (hướng cán trên mặt đất, mức 0..1: vũ khí tuột nằm bẹp thay vì dựng đứng; lay_l cho tay trái). brace = khoảng thời gian đùi thôi thẳng đứng mà đổ theo thân."""
    def f(t):
        k = tracks(table, t)
        b, pos = k["bend"][0], np.array((0, k["h"][0], k["h"][1])) - c.rig.head["hips"]
        p = c.pose(pos, hips=(-k["pitch"][0], k["roll"][0], 0), spine=(-b * 0.5, 0, 0), chest=(-b * 0.5, 0, 0), neck=(k["head"][0] * 0.4, 0, 0), head=(k["head"][0] * 0.6, 0, k["roll"][0] * 4),
                   cape=k.get("cape", (0, 0)), shield=(k["face"], 0.0) if "face" in k else None,
                   **{s: dict(zip(("swing", "out", "elbow"), k["a" + s])) for s in "rl"})
        # Đùi viết theo phương đứng để đầu gối chạm đất đúng chỗ dù hông đang đổ.
        fall = euler(x=-k["pitch"][0] * ease(*brace, t))
        for i, s in enumerate("rl"):
            p[f"thigh_{s}"] = p["hips"].T @ fall @ euler(x=k["thigh"][i])
            p[f"shin_{s}"], p[f"foot_{s}"] = euler(x=k["shin"][i]), euler(x=k["foot"][0])
        if "lay" in k:
            lay_weapon(c, p, k["lay"][:3], k["lay"][3])
        if "lay_l" in k:
            lay_weapon(c, p, k["lay_l"][:3], k["lay_l"][3], "l")
        c.drape(p)
        low = c.rig.lowest(p)
        p["hips_pos"] = p["hips_pos"] - np.array((0, 0, low if low < 0 or t > 0.05 else 0))
        return p
    return once(duration, f)


def make(clip, clips, only=None):
    """clips: {tên: hàm(clip) -> các khung}. Báo điểm thấp nhất để thấy ngay chân xuyên đất hay lơ lửng."""
    for name, fn in clips.items():
        if only and name not in only:
            continue
        frames = [clip.drape(f) for f in fn(clip)]
        low = [clip.rig.lowest(f) for f in frames]
        print(f"     {name}: {len(frames)} khung, diem thap nhat {min(low):+.3f} .. {max(low):+.3f} m")
        clip.rig.action(name, frames)


def import_params(loops):
    """Cờ lặp và tần số khung; giữ cả track bất biến vì thiếu track thì khi trộn hai clip xương bị kéo về tư thế chữ A."""
    items = ", ".join(f'"{n}": {{"settings/loop_mode": 1}}' for n in loops)
    return {"animation/fps": FPS, "animation/remove_immutable_tracks": "false", "_subresources": f'{{"animations": {{{items}}}}}'}
