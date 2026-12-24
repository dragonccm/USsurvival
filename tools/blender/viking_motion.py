"""Di chuyển của Viking dựng từ thư viện chuyển động CC0 (retarget.py) cộng thế mang rìu và khiên.
Đi ngang và đi lùi không có trong thư viện: xoay hông theo hướng đi rồi giải lại bàn chân, ngực vẫn nhìn trước."""
import math
import numpy as np
from lib_anim import arm, cycle, ease, euler, keyed, once, slerp, tracks, wave
from lib_rig import MIRROR, frame, rot
from retarget import SOLE, Library, Retarget, Stride, drape_cape

USED = ("Walk_Loop", "Jog_Fwd_Loop", "Sprint_Loop", "Jump_Loop", "Jump_Land", "Roll", "Swim_Fwd_Loop", "Swim_Idle_Loop")
SIDE = (-1.0, 0.18, 0.10)      # khiên đeo sát sườn trái, mặt quay ra ngoài
UPRIGHT = np.eye(3)
STEP = 0.70        # mọi dáng đi bộ cùng chu kỳ thì trộn hai hướng cạnh nhau vẫn không trượt chân


class Mover:
    """Thư viện đã đọc sẵn, gắn với một nhân vật."""

    def __init__(self, c):
        self.c = c
        self.rt = Retarget(c, LIB)
        self.strides = {}

    def stride(self, clip, **options):
        key = clip, *options.values()
        if key not in self.strides:
            self.strides[key] = s = Stride(self.rt, clip, **options)
            print(f"     nguon {clip}: {s.length:.2f} s, tu nhien {s.speed:.2f} m/s, tru {s.duty:.2f}")
        return self.strides[key]


LIB = None


def load(more=()):
    """Gọi trước khi dựng nhân vật, vì đọc thư viện cần một cảnh trống. more = clip mà các tệp khác cần thêm."""
    global LIB
    LIB = Library((*USED, *more))


def mover(c):
    if not hasattr(c, "mover"):
        c.mover = Mover(c)
    return c.mover


def yaw(deg):
    return rot((0, 0, 1), deg)


def calm(m, k):
    """Giữ nguyên độ nghiêng, chỉ giảm phần quay quanh trục đứng."""
    return yaw(math.degrees(math.atan2(-m[0, 1], m[1, 1])) * (k - 1)) @ m


def travel(c, clip, speed, duration, carry, heading=0.0, hips=0.0, chest=0.0, back=False, lean=1.0, pitch=1.0, contact=0.035, widen=0.030,
           arms=(0.5, 0.4), drop=0.0, bob=1.0, follow=0.55, cape=(10, 4), lift=7.0, toes=None, twist=0.75, step=1.0):
    """Một dáng đi. heading = hướng đi so với hướng nhìn (độ, dương = sang trái), hips = góc hông xoay theo hướng đi,
    chest = góc ngực còn lại, twist = phần vặn vai giữ lại (rìu và khiên nặng hơn tay không), step = độ nhấc chân, lean = phần nghiêng thân lấy từ thư viện, arms = độ vung tay (phải cầm rìu, trái cầm khiên)."""
    m = mover(c)
    rt, st = m.rt, m.stride(clip, contact=contact, pitch=pitch, widen=widen)
    feet = st.plant(speed * duration)
    along = math.radians(heading - (180 if back else 0))      # phát ngược thì chân trụ đi ngược quỹ đạo gốc
    way = np.array((-math.sin(along), math.cos(along), 0))
    toes = hips if toes is None else toes
    height = np.mean([rt.lib.at(clip, i / 40 * st.length, True)[1]["thigh_r"][2] + rt.lib.at(clip, i / 40 * st.length, True)[1]["thigh_l"][2] for i in range(40)]) / 2 * rt.scale

    def f(p):
        q = (st.duty - p) % 1 if back else p
        r, pos = rt.lib.at(clip, (q + st.phase) * st.length, loop=True)
        for b in ("hips", "spine", "chest", "neck", "head"):
            r[b] = calm(slerp(UPRIGHT, r[b], lean), twist if b != "hips" else 1.0)
        t = rt.torso(r, pos)
        w = {b: yaw(a) @ r[b] for b, a in (("hips", hips), ("spine", hips * 0.5 + chest * 0.5), ("chest", chest), ("neck", chest * 0.5), ("head", 0.0))}
        off = t["hips_pos"]
        off[2] += drop + (bob - 1) * ((pos["thigh_r"][2] + pos["thigh_l"][2]) / 2 * rt.scale - height)
        t = {"hips": w["hips"], "hips_pos": yaw(hips) @ off}
        for b, parent in (("spine", "hips"), ("chest", "spine"), ("neck", "chest"), ("head", "neck")):
            t[b] = w[parent].T @ w[b]
        for s, k in zip("rl", arms):
            rt.swing_arm(t, clip, r, s, arm(s, **carry[s]), k)
        for s in "rl":
            (lat, lin, roll, z), sole = st.at(feet, q, s)
            flat = -(SOLE @ sole.T)[:, 2].min()
            z = flat + (z - flat) * step
            a = yaw(hips) @ np.array((lat, 0, 0)) + way * lin + yaw(toes) @ np.array((0, roll, 0)) + (0, 0, z)
            t.update(c.rig.solve_leg(t["hips"], t["hips_pos"], s, a, yaw(toes) @ sole, pole=yaw(hips) @ r[f"thigh_{s}"] @ (0.0, 1.0, 0.0)))
        c.face_shield(t, SIDE, follow)
        return t
    return drape_cape(c, cycle(c, duration, f), cape, True, lift=lift)


HANG = {"r": dict(swing=2, out=14, elbow=30, twist=10, wrist=-20), "l": dict(swing=0, out=17, elbow=30, twist=10)}
JOG = {"r": dict(swing=-6, out=30, elbow=58, twist=12, wrist=-24), "l": dict(swing=-2, out=18, elbow=62, twist=10)}
DASH = {"r": dict(swing=-8, out=24, elbow=66, twist=12, wrist=-26), "l": dict(swing=-4, out=20, elbow=72, twist=10)}
READY = {"r": dict(swing=8, out=22, elbow=62, twist=10, wrist=-10), "l": dict(swing=14, out=20, elbow=62, twist=10)}


def walk(c):
    return travel(c, "Walk_Loop", 2.2, STEP, HANG, arms=(0.55, 0.45), cape=(9, 4), drop=-0.01)


def run(c):
    return travel(c, "Jog_Fwd_Loop", 5.0, 0.62, JOG, arms=(0.62, 0.5), cape=(30, 12), drop=-0.045, bob=0.6, twist=0.6, step=0.8, contact=0.10)


def sprint(c):
    return travel(c, "Sprint_Loop", 7.6, 0.52, DASH, arms=(0.75, 0.55), cape=(50, 18), lean=1.25, drop=-0.035, bob=0.85, twist=0.65, contact=0.07)


def _sidestep(c, heading, hips, back=False):
    """Bước chéo và ngang khi đang thủ. Hông xoay theo hướng đi để hai chân không vướng nhau, ngực vẫn nhìn trước."""
    return travel(c, "Walk_Loop", 2.2, STEP, READY, heading=heading, hips=hips, chest=hips * 0.13, toes=hips * 1.13, back=back, arms=(0.2, 0.15), lean=0.6, pitch=0.75, cape=(4, 3), drop=-0.055)


# Hướng đi: dương là sang trái, 180 là lùi. Lùi thì phát ngược nên hông xoay về phía đối diện.
SIDESTEPS = {"strafe_l": (90, 46), "strafe_r": (-90, -46), "walk_fl": (45, 24), "walk_fr": (-45, -24), "walk_bl": (135, -22, True), "walk_br": (-135, 22, True), "walk_back": (180, 0, True)}


# --- Đứng, xoay tại chỗ -------------------------------------------------------------------
STANCE = {"r": (-0.09, 0.055, 18), "l": (0.10, 0.040, 10)}      # bàn chân: trước/sau, ngang, xoay mũi
DROP = -0.032


def _stand(c, shift=0.0, drop=DROP, breath=0.0, turn=(4, -2, -3), look=(0, 0), lean=0.0, r=None, l=None, feet=None):
    """Đứng thế chiến binh. shift > 0 dồn trọng tâm sang chân phải: hông lệch, vai bù ngược."""
    p = c.pose((0.045 * shift, 0.010 * shift, drop - 0.010 * abs(shift) + 0.004 * breath), hips=(-lean * 0.3, 2.6 * shift, turn[0]),
               spine=(-1.5 - lean * 0.4 + 0.8 * breath, -1.6 * shift, turn[1]), chest=(-1.0 - lean * 0.3 - 1.6 * breath, -1.6 * shift, turn[2]),
               neck=(1 + 0.6 * breath + look[0] * 0.4, 0.3 * shift, look[1] * 0.4), head=(1 + look[0] * 0.6, 0.4 * shift, 1 + look[1] * 0.6),
               feet=feet or {s: (c.foot(s, y, 0, x), 0, a) for s, (y, x, a) in STANCE.items()},
               r={**dict(swing=4 + 1.5 * breath, out=14 + 1.2 * breath, elbow=34 + 1.8 * breath, twist=8), **(r or {})},
               l={**dict(swing=-4 + 1.2 * breath, out=17 + 1.2 * breath, elbow=34 + 1.8 * breath, twist=10), **(l or {})})
    c.face_shield(p, SIDE, 0.25)
    return p


def rest(c):
    """Khung đầu của idle: tư thế nghỉ chung mà các động tác vào và ra."""
    if not hasattr(c, "rest_frame"):
        c.rest_frame = idle(c)[0]
    return dict(c.rest_frame)


def idle(c):
    """Thở sâu, trọng tâm trôi chậm giữa hai chân, đầu quét nhẹ."""
    def f(p):
        return _stand(c, shift=0.55 * wave(p), breath=wave(2 * p % 1), look=(0.8 * wave(p, 0.3), 5 * (wave(p, 0.18) + wave(0, -0.18))),
                      r=dict(wrist=2.5 * wave(p, 0.1) + 1.5), l=dict(wrist=0))
    return drape_cape(c, cycle(c, 4.0, f), lambda t: (3 + 1.8 * wave(t, 0.1), 2 + 2.4 * wave(t, 0.22)), True)


def idle_2(c):
    """Đứng lâu: dồn hẳn sang chân phải, ngó hai bên, nhấc rìu xoay cổ tay rồi thả vai về chỗ cũ."""
    keys = {"shift": [(0, 0), (0.12, 0.9), (0.45, 1.0), (0.60, -0.5), (0.85, -0.6), (1, 0)], "look": [(0, 0, 0), (0.10, 1, 6), (0.20, 2, 30), (0.34, 3, 32), (0.46, 0, -10), (0.56, 1, -30), (0.70, 2, -28), (0.84, -4, -4), (1, 0, 0)],
            "turn": [(0, 4, -2, -3), (0.20, 6, 3, 5), (0.36, 6, 3, 5), (0.58, 1, -5, -10), (0.72, 1, -5, -10), (1, 4, -2, -3)],
            "r": [(0, 4, 14, 34, 0), (0.42, 5, 15, 36, 0), (0.54, 20, 20, 74, 10), (0.61, 22, 22, 82, -26), (0.68, 22, 21, 80, 16), (0.76, 18, 19, 66, -8), (0.90, 3, 14, 32, 2), (1, 4, 14, 34, 0)],
            "l": [(0, -4, 17, 34), (0.2, -8, 19, 38), (0.6, -1, 18, 32), (1, -4, 17, 34)], "breath": [(0, 0), (0.08, 1), (0.2, -0.8), (0.34, 1), (0.5, -0.8), (0.64, 1), (0.78, 1.5), (0.9, -1), (1, 0)]}

    def f(t):
        k = tracks(keys, t)
        return _stand(c, shift=k["shift"][0], breath=k["breath"][0], look=k["look"], turn=k["turn"], r=dict(zip(("swing", "out", "elbow", "wrist"), k["r"])), l=dict(zip(("swing", "out", "elbow"), k["l"])))
    return drape_cape(c, once(5.2, f), (3, 2), False)


def _step_turn(c, side):
    """Bước xoay tại chỗ: chân phía trong mở mũi ra và nhấc trước, chân kia theo sau; vai dẫn, hông trễ."""
    def f(p):
        feet = {}
        for s, off in (("r", 0.0 if side < 0 else 0.5), ("l", 0.5 if side < 0 else 0.0)):
            q = (p + off) % 1
            y, x, a = STANCE[s]
            up = math.sin(math.pi * min(q / 0.42, 1)) ** 2 if q < 0.42 else 0.0
            # Chân trụ xoay ngược lại so với thân đúng bằng phần thân đã quay; chân nhấc mở mũi về hướng quay.
            open_ = (ease(0, 0.42, q) - 0.5) * 2 if q < 0.42 else 1 - 2 * (q - 0.42) / 0.58
            feet[s] = (c.foot(s, y + 0.02 * up, 0.085 * up, x + 0.02, -14 * up), -14 * up, a + 17 * open_ * side * (-1 if s == "r" else 1))
        return _stand(c, shift=0.7 * wave(p, 0.10) * side, drop=-0.050 + 0.012 * wave(2 * p % 1, 0.1), turn=(4 - 6 * side, -2 + 5 * side, -3 + 6 * side), look=(-2, 9 * side), lean=5,
                      r=dict(swing=8, out=18, elbow=44), l=dict(swing=2, out=20, elbow=42), feet=feet)
    return drape_cape(c, cycle(c, 0.52, f), (6, 4), True)


def turn_l(c):
    return _step_turn(c, 1)


def turn_r(c):
    return _step_turn(c, -1)


# --- Trên không --------------------------------------------------------------------------
def _air(c, clip, seconds, carry, loop=False, amount=0.6, lift=0.0, lean=1.0, widen=1.0, shield=0.6):
    """Khung trên không: chép góc khớp chân, hông giữ ở độ cao đứng vì thân vật lý mới là thứ bay lên."""
    rt = mover(c).rt
    r, pos = rt.lib.at(clip, seconds, loop)
    for b in ("hips", "spine", "chest", "neck", "head"):
        r[b] = slerp(UPRIGHT, r[b], lean)
    p = rt.torso(r, pos)
    for s in "rl":
        rt.swing_arm(p, "Jump_Loop", r, s, arm(s, **carry[s]), amount)
    rt.legs_fk(p, r)
    p["hips_pos"] = np.array((0, p["hips_pos"][1], c.rig.head["hips"][2] + lift))
    c.face_shield(p, SIDE, shield)
    return p


ALOFT = {"r": dict(swing=16, out=48, elbow=54, twist=8, wrist=-8), "l": dict(swing=12, out=46, elbow=52, twist=10)}


def fall(c):
    """Rơi: tay dang giữ thăng bằng, áo choàng bốc ngược, chân đạp nhẹ tìm đất."""
    return drape_cape(c, cycle(c, 1.0, lambda p: _air(c, "Jump_Loop", 0.25 * wave(p) + 0.6, ALOFT, amount=1.6, lift=0.085 + 0.004 * wave(p))),
                      lambda t: (50 + 9 * wave(3 * t % 1), 26 + 14 * wave(3 * t % 1, 0.2)), True)


def land(c):
    """Chùng gối nhận lực trong 0,1 s, nén lại một nhịp rồi đứng lên về thế nghỉ."""
    rt, still = mover(c).rt, rest(c)
    stand = {s: c.foot(s, STANCE[s][0], 0, STANCE[s][1]) for s in "rl"}

    def f(t):
        r, pos = rt.lib.at("Jump_Land", keyed([(0, 0.03), (0.20, 0.17), (0.34, 0.25), (0.62, 0.62), (1, 1.05)], t)[0])
        p = rt.torso(r, pos)
        carry = {s: {k: READY[s].get(k, 0) + (ALOFT[s].get(k, 0) - READY[s].get(k, 0)) * (1 - ease(0, 0.45, t)) for k in {*READY[s], *ALOFT[s]}} for s in "rl"}
        for s in "rl":
            rt.swing_arm(p, "Jump_Land", r, s, arm(s, **carry[s]), 0.35)
        back = ease(0.45, 1.0, t)
        p["hips_pos"] = p["hips_pos"] * (1 - back) + still["hips_pos"] * back
        for b in [b for b in p if b != "hips_pos"]:
            p[b] = slerp(p[b], still.get(b, UPRIGHT), back)
        for s, x in (("r", 1), ("l", -1)):
            at = rt.ankle(r, pos, s) * (1 - back) + stand[s] * back
            p.update(c.rig.solve_leg(p["hips"], p["hips_pos"], s, at, slerp(r[f"foot_{s}"], yaw(-STANCE[s][2] * x), back), pole=p["hips"] @ (0.0, 1.0, 0.25)))
        c.face_shield(p, SIDE, 0.6 - 0.35 * back)
        return p
    return drape_cape(c, once(0.48, f), lambda t: (44 * (1 - ease(0, 0.35, t)) + 3, 24 * (1 - ease(0.05, 0.45, t)) + 2), False, lift=2.5)


def dodge(c):
    """Lao người lộn vai 0,62 s: đạp đất phóng ra, tay chạm, lăn qua lưng, bung dậy theo đà chạy."""
    rt, stride = mover(c).rt, run(c)
    ball = {"r": dict(swing=70, out=12, elbow=86, twist=20), "l": dict(swing=66, out=14, elbow=92, twist=24)}

    def f(t):
        r, pos = rt.lib.at("Roll", keyed([(0, 0.05), (0.14, 0.17), (0.42, 0.52), (0.76, 0.90), (1, 1.22)], t)[0])
        p = rt.torso(r, pos)
        tuck = ease(0.30, 0.45, t) * (1 - ease(0.74, 0.92, t))
        for s in "rl":
            rt.copy_arm(p, r, s)
            for b, m in arm(s, **ball[s]).items():
                p[b] = slerp(p[b], m, 0.25 + 0.6 * tuck)
            for b, m in arm(s, **JOG[s]).items():
                p[b] = slerp(p[b], m, ease(0.80, 1.0, t))
        rt.legs_fk(p, r)
        # Thân vật lý đã tự lao tới: chỉ giữ độ cao và một phần xê dịch trước sau.
        p["hips_pos"][:2] *= 0.0
        c.face_shield(p, (-1.0, 0.1, 0.0), 1.0)
        low = c.rig.lowest(c.drape(p))
        p["hips_pos"][2] -= low if low < 0 else low * ease(0.36, 0.48, t)
        # Bung dậy thẳng vào sải chạy (chân trái chạm đất ở khung cuối), không khựng lại một nhịp rồi mới bước.
        out = ease(0.80, 1.0, t)
        if out > 0:
            goal = stride[round((0.5 + (t - 1)) * (len(stride) - 1))]
            for b in {**p, **goal}:
                p[b] = p[b] * (1 - out) + goal[b] * out if b == "hips_pos" else slerp(p.get(b, UPRIGHT), goal.get(b, UPRIGHT), out)
        return p
    frames = once(0.62, f)
    drape_cape(c, frames, (20, 8), False)
    for i, p in enumerate(frames):      # cuộn tròn thì vải ôm lưng
        t = i / (len(frames) - 1)
        wrap = ease(0.05, 0.28, t) * (1 - ease(0.78, 1.0, t))
        p["cape_1"], p["cape_2"] = slerp(p["cape_1"], euler(x=-6), wrap), slerp(p["cape_2"], euler(x=30), wrap)
    return frames


# --- Dưới nước ---------------------------------------------------------------------------
def _swim(c, clip, duration, height, reach, cape):
    """height = độ cao đỉnh ngực so với chân lúc đứng; mặt nước nằm ở 1,35 m."""
    rt = mover(c).rt
    length = rt.lib.length(clip)
    # Khiên úp theo mu bàn tay, không ngắm hướng cố định: tay quạt vòng sẽ làm nó lật.
    bar, out = MIRROR @ c.human.grip_axis, MIRROR @ -c.human.palm_in
    flat = frame(out, bar) @ frame(MIRROR @ c.human.hand_dir, bar).T
    level = np.mean([rt.torso(*rt.lib.at(clip, i / 20 * length, True))["hips_pos"][2] for i in range(20)])

    def f(q):
        r, pos = rt.lib.at(clip, q * length, True)
        p = rt.torso(r, pos)
        p["hips_pos"] = np.array((0, 0, height + p["hips_pos"][2] - level))
        for s in "rl":
            rt.copy_arm(p, r, s)
            for b, m in arm(s, **READY[s]).items():
                p[b] = slerp(m, p[b], reach[s])
        rt.legs_fk(p, r)
        p["hand_l"] = flat
        return p
    return drape_cape(c, cycle(c, duration, f), cape, True, lift=4)


def swim(c):
    return _swim(c, "Swim_Fwd_Loop", 1.30, 1.16, {"r": 0.9, "l": 0.8}, (78, 6))


def swim_idle(c):
    return _swim(c, "Swim_Idle_Loop", 2.6, 0.80, {"r": 0.7, "l": 0.6}, (26, 20))


CLIPS = {"idle": idle, "idle_2": idle_2, "walk": walk, "run": run, "sprint": sprint, **{n: (lambda c, a=a: _sidestep(c, *a)) for n, a in SIDESTEPS.items()}, "turn_l": turn_l, "turn_r": turn_r,
         "fall": fall, "land": land, "dodge": dodge, "swim": swim, "swim_idle": swim_idle}
LOOPS = ("idle", "walk", "run", "sprint", *SIDESTEPS, "turn_l", "turn_r", "fall", "swim", "swim_idle")
