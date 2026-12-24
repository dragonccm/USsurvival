"""Đòn rìu, chặt cây, choáng, nhặt đồ... của Viking, lấy cả người từ Universal Animation Library 2 (retarget.py: Retarget.whole).
Thời gian của thư viện được co giãn để lưỡi rìu chạm đúng hit_time trong data/weapons; bàn chân đặt theo bảng bước (footwork)
và trừ sẵn cú lao tới của thân vật lý, nên chân trụ đứng yên trên đất dù nhân vật đang trượt lên."""
import math
import numpy as np
from mathutils import Matrix, Quaternion
from lib_anim import FPS, ease, once, slerp
from retarget import drape_cape, mix, off_floor
from lib_rig import euler, rot
import viking_motion as M

USED = ("Sword_Regular_A", "Sword_Regular_A_Rec", "Sword_Regular_B", "Sword_Regular_B_Rec", "Sword_Regular_C", "TreeChopping_Loop",
        "Shield_Dash", "Idle_Shield_Break", "Hit_Knockback", "LayToIdle", "Farm_Harvest", "Chest_Open", "NinjaJump_Start", "Melee_Hook", "Melee_Hook_Rec")
# Cú lao của Player lúc ra đòn: CombatFeel.lunge_speed / lunge_time, CharacterDef.acceleration, MotionFeel.deceleration.
LUNGE, LEAD, GAIN, BRAKE = 2.4, 0.16, 28.0, 22.0


def lunge(hit):
    """Quãng đường thân vật lý đã lao tới sau t giây kể từ đầu nhát chém trúng đích ở giây thứ hit."""
    def f(t):
        x, up = t - (hit - LEAD), LUNGE / GAIN
        if x <= 0:
            return 0.0
        go = min(x, LEAD)
        far = GAIN * go * go / 2 if go < up else LUNGE * (go - up / 2)
        y = min(max(x - LEAD, 0), LUNGE / BRAKE)
        return far + LUNGE * y - BRAKE * y * y / 2
    return f


def warp(keys):
    """(giây của game, giây của thư viện) -> hàm nội suy đơn điệu, trơn: không bao giờ phát lùi giữa hai khoá."""
    t, u = (np.array(k, float) for k in zip(*keys))
    h, d = np.diff(t), np.diff(u) / np.diff(t)
    m = np.concatenate(([d[0]], [0 if a * b <= 0 else 2 * a * b / (a + b) for a, b in zip(d, d[1:])], [d[-1]]))

    def f(x):
        i = min(max(int(np.searchsorted(t, x, "right")) - 1, 0), len(h) - 1)
        k = min(max((x - t[i]) / h[i], 0), 1)
        return float((1 + 2 * k) * (1 - k) ** 2 * u[i] + k * (1 - k) ** 2 * h[i] * m[i] + k * k * (3 - 2 * k) * u[i + 1] + k * k * (k - 1) * h[i] * m[i + 1])
    return f


class Source:
    """Một hoặc nhiều clip thư viện nối đuôi nhau thành một dải thời gian."""

    def __init__(self, c, *clips, **options):
        self.rt, self.options = M.mover(c).rt, options
        self.parts = [(n, self.rt.lib.length(n)) for n in clips]

    def __call__(self, u):
        for n, length in self.parts:
            if u <= length or n == self.parts[-1][0]:
                return self.rt.whole(n, u, **self.options)
            u -= length


def footwork(rest, at, slide, plan, t, arch):
    """Bàn chân theo bảng plan = {bên: [(từ, đến, "rest" | "src" | "back", giây tham chiếu)]}: trong khoảng đó chân đứng yên trên đất,
    ngoài khoảng đó là bước. at(t) = p["feet"] của thư viện ở giây t của game; slide(t) = quãng thân vật lý đã đi."""
    here, out = at(t), {}

    def spot(s, step, x):
        _, _, kind, ref = step
        if kind == "back":       # bước lùi: chỗ nghỉ lùi lại ref mét
            return rest[s][0] - (0, ref, 0), rest[s][1], rest[s][2]
        a, r, pole = (rest if kind == "rest" else at(ref))[s]
        live = rest[s] if kind == "rest" else here[s]        # đã đặt thì chỉ còn gót nhấc lên hạ xuống theo thư viện
        return np.array((a[0], a[1] + slide(ref) - slide(x), live[0][2])), live[1], live[2]
    for s, steps in plan.items():
        now = [k for k in steps if k[0] <= t <= k[1]]
        if now:
            out[s] = spot(s, now[0], t)
            continue
        a, b = max((k for k in steps if k[1] < t), key=lambda k: k[1]), min((k for k in steps if k[0] > t), key=lambda k: k[0])
        x = (t - a[1]) / (b[0] - a[1])
        w, (pa, ra, qa), (pb, rb, qb) = ease(0, 1, x), spot(s, a, a[1]), spot(s, b, b[0])
        p = pa * (1 - w) + pb * w
        far = np.linalg.norm(pb - pa + (0, slide(b[0]) - slide(a[1]), 0))      # quãng bước thật trên đất, kể cả thân đang lao
        p[2] = max(p[2] + arch * math.sin(math.pi * x) ** 2 * min(far / 0.3, 1), here[s][0][2] * math.sin(math.pi * x))
        out[s] = p, slerp(ra, rb, w), qa * (1 - w) + qb * w
    return out


RIM = 0.44           # bán kính khiên
HEAD = 0.52          # từ chỗ nắm tới lưỡi rìu


def lift_shield(c, p, face, follow):
    """Đặt mặt khiên rồi nâng cánh tay cho vành khiên không cắm xuống đất."""
    for _ in range(4):
        c.face_shield(p, face, follow)
        rot_, pos = c.rig.fk(p, ("hand_l",))
        n = rot_["hand_l"] @ (np.array((-1, 1, 1)) * c.human.hand_dir)
        short = 0.03 - (pos["hand_l"][2] - RIM * math.sqrt(max(1 - n[2] ** 2, 0)))
        if short <= 0.002:
            break
        reach = pos["hand_l"] - pos["upper_arm_l"]
        turn = rot(np.cross(reach, (0, 0, 1.0)), math.degrees(min(short / max(math.hypot(*reach[:2]), 0.25), 0.5)))
        up = rot_["shoulder_l"]
        p["upper_arm_l"] = up.T @ turn @ up @ p["upper_arm_l"]


def lift_axe(c, p):
    """Khuỵu xuống thì bẻ cổ tay cho đầu rìu nằm trên mặt đất, không cắm xuống dưới."""
    r, pos = c.rig.fk(p, ("wrist_r", "hand_r"))
    haft = r["hand_r"] @ c.human.grip_axis
    short = 0.10 - (pos["hand_r"][2] + haft[2] * (HEAD + 0.06))
    if short <= 0 or haft[2] > 0:
        return
    now = math.asin(np.clip(-haft[2], 0, 1))
    want = math.asin(np.clip(-haft[2] - short / (HEAD + 0.06), -0.6, 1))
    w = r["wrist_r"]
    p["wrist_r"] = p["wrist_r"] @ w.T @ rot(np.cross(haft, (0, 0, 1.0)), math.degrees(now - want)) @ w


def gaze(p, amount):
    """Mắt không rời đối thủ: kéo đầu về nhìn thẳng một phần, trừ lúc đang quay lưng (cú xoay)."""
    chest = p["hips"] @ p["spine"] @ p["chest"]
    neck = chest @ p["neck"]
    head = neck @ p["head"]
    amount *= ease(-0.1, 0.5, (chest @ np.array((0, 1.0, 0)))[1])
    want = slerp(head, np.eye(3), amount)
    p["neck"] = chest.T @ slerp(neck, want @ p["head"].T, 0.5)
    p["head"] = (chest @ p["neck"]).T @ want


def true_edge(c, frames, hit, most=38.0):
    """Nhát chém mượn của kiếm: lăn cổ tay quanh cán cho lưỡi rìu dẫn đầu ở quãng chém, thay vì vỗ bằng má rìu."""
    h, axes = c.human, []
    for p in frames:
        r, pos = c.rig.fk(p, ("hand_r",))
        axes.append((pos["hand_r"] + r["hand_r"] @ h.grip_axis * HEAD, r["hand_r"] @ h.hand_dir, r["hand_r"] @ h.grip_axis))
    roll = np.zeros(len(frames))
    for i in range(1, len(frames) - 1):
        v, blade, haft = axes[i + 1][0] - axes[i - 1][0], axes[i][1], axes[i][2]
        v = v - haft * (v @ haft)
        near = 1 - ease(0.05, 0.16, abs(i / FPS - hit))
        roll[i] = near * np.clip(math.degrees(math.atan2(haft @ np.cross(blade, v), blade @ v)), -most, most)
    roll = np.convolve(np.pad(roll, 2, "edge"), (0.1, 0.2, 0.4, 0.2, 0.1), "valid")
    for p, a in zip(frames, roll):
        p["wrist_r"] = p["wrist_r"] @ rot(h.grip_axis, a)
    return frames


def play(c, seconds, source, keys, plan=None, slide=lambda t: 0.0, enter=0.06, leave=0.30, cape=(6, 4), shield=1.0, face=M.SIDE, arch=0.07, start=None, tune=None, look=0.4, edge=None):
    """Clip một lần, vào từ thế nghỉ và trả về thế nghỉ. keys = khoá co giãn thời gian (warp), theo giây. enter = 0: vào thẳng tư thế của thư viện
    (nhát nối tiếp, máy trạng thái của game tự hoà). tune(p, t) = chỉnh tay sau cùng; edge = giây lưỡi rìu chạm đích."""
    rt, when = M.mover(c).rt, warp(keys)
    rest = rt.footed(M.rest(c))
    at = lambda t: source(when(min(max(t, 0), seconds)))["feet"]

    def f(k):
        t = k * seconds
        p = source(when(t))
        feet = footwork(rest["feet"], at, slide, plan, t, arch) if plan else None
        if look:
            gaze(p, look)
        if tune:
            p = tune(p, t) or p
        lift_shield(c, p, face(t) if callable(face) else face, shield)
        lift_axe(c, p)
        if enter:
            p = mix(start or rest, p, ease(0, enter, t))
        if leave:
            p = mix(p, rest, ease(seconds - leave, seconds, t))
        if feet:
            p["feet"] = feet
        return rt.plant(p)
    frames = once(seconds, f)
    if edge:
        true_edge(c, frames, edge)
    calm(c, frames)
    return drape_cape(c, frames, cape, False)


def calm(c, frames, width=2.4):
    """Cổ tay khiên lật qua chỗ bí và vạt áo khi đùi dạng ngang có thể quay trăm độ trong một khung: trải ra vài khung bên cạnh."""
    n, at = len(frames), np.arange(-7, 8)
    bell = np.exp(-0.5 * (at / width) ** 2)
    near = [np.clip(i + at, 0, n - 1) for i in range(n)]
    q = np.array([Matrix(f["hand_l"].tolist()).to_quaternion() for f in frames])
    for i in range(1, n):
        q[i] *= 1 if q[i] @ q[i - 1] >= 0 else -1
    quick = [2 * math.degrees(math.acos(min(abs(q[max(i - 1, 0)] @ q[i]), 1))) for i in range(n)]
    for i, f in enumerate(frames):
        w = ease(18, 40, max(quick[k] for k in near[i]))      # chỗ vốn đã êm thì giữ nguyên
        if w > 0:
            f["hand_l"] = np.array(Quaternion(q[i] * (1 - w) + bell @ q[near[i]] / bell.sum() * w).normalized().to_matrix())
    for f in frames:
        c.drape(f)
    for bone, lo, hi in (("skirt_f_r", -10, 104), ("skirt_f_l", -10, 104), ("skirt_b_r", -60, 60), ("skirt_b_l", -60, 60)):
        if bone in frames[0]:
            x = np.clip([math.degrees(math.atan2(f[bone][2][1], f[bone][1][1])) for f in frames], lo, hi)
            for i, f in enumerate(frames):
                f[bone] = euler(x=float(x[near[i]] @ bell / bell.sum()))
    for f in frames:
        f["draped"] = True      # lúc nướng không tính lại vạt áo


# --- Chuỗi ba nhát --------------------------------------------------------------------------
# Nhát sau mở đầu bằng đúng tư thế kết của nhát trước; không bấm tiếp thì clip đi vào phần thu thế.

def attack(c):
    """Nhát 1: hạ người lấy đà bên hông phải, bước chân phải lên và quét chéo từ thấp phải lên cao trái."""
    s = lunge(0.37)
    return play(c, 1.20, Source(c, "Sword_Regular_A", "Sword_Regular_A_Rec"), [(0, 0), (0.14, 0.09), (0.26, 0.165), (0.37, 0.238), (0.44, 0.30), (0.54, 0.46), (0.62, 0.56), (0.86, 0.83), (1.20, 1.36)],
                {"r": [(0, 0.08, "rest", 0), (0.27, 0.86, "src", 0.37), (1.02, 1.21, "rest", 1.20)], "l": [(0, 0.06, "rest", 0), (0.25, 0.60, "src", 0.40), (0.82, 1.21, "rest", 1.20)]}, s,
                edge=0.37, cape=lambda k: (6 + 26 * ease(0.2, 0.34, k) - 22 * ease(0.42, 0.7, k), 4 + 18 * ease(0.24, 0.38, k) - 14 * ease(0.5, 0.8, k)))


def attack_2(c):
    """Nhát 2: cuộn vai sang trái rồi mở cả thân người quét ngang từ trái sang phải."""
    s = lunge(0.34)
    return play(c, 1.20, Source(c, "Sword_Regular_B", "Sword_Regular_B_Rec"), [(0, 0.02), (0.14, 0.11), (0.25, 0.19), (0.34, 0.245), (0.40, 0.29), (0.52, 0.50), (0.62, 0.80), (0.90, 1.18), (1.20, 1.52)],
                {"r": [(0, 0.12, "src", 0), (0.30, 0.94, "src", 0.36), (1.08, 1.21, "rest", 1.20)], "l": [(0, 0.20, "src", 0), (0.40, 0.66, "src", 0.46), (0.88, 1.21, "rest", 1.20)]}, s, enter=0,
                edge=0.34, cape=lambda k: (8 + 24 * ease(0.2, 0.32, k) - 24 * ease(0.42, 0.7, k), 4 + 18 * ease(0.22, 0.36, k) - 14 * ease(0.5, 0.8, k)))


def attack_3(c):
    """Nhát 3: bật người xoay một vòng rồi bổ xuống bằng cả sức nặng, ghìm lại, đứng lên."""
    s = lunge(0.46)
    return play(c, 1.45, Source(c, "Sword_Regular_C"), [(0, 0.02), (0.12, 0.15), (0.26, 0.34), (0.38, 0.54), (0.46, 0.675), (0.54, 0.76), (0.80, 1.02), (1.05, 1.32), (1.45, 1.95)],
                {"r": [(0, 0.10, "src", 0), (0.46, 0.80, "src", 0.50), (1.04, 1.46, "rest", 1.45)], "l": [(0, 0.02, "src", 0), (0.43, 1.10, "src", 0.48), (1.26, 1.46, "rest", 1.45)]}, s, enter=0,
                edge=0.46, cape=lambda k: (10 + 40 * ease(0.1, 0.3, k) - 40 * ease(0.36, 0.6, k), 6 + 26 * ease(0.12, 0.32, k) - 24 * ease(0.4, 0.7, k)))


# --- Chặt cây ---------------------------------------------------------------------------------

def _chop(c, seconds, hit, keys, enter):
    """Vặn hông bổ ngang vào thân cây; lưỡi rìu mắc lại trong gỗ một nhịp rồi mới giật ra. Hai chân dậm theo cú lao."""
    s, on = lunge(hit), hit - LEAD
    return play(c, seconds, Source(c, "TreeChopping_Loop", loop=True), keys,
                {"r": [(0, 0.02 if enter else on, "rest" if enter else "src", 0), (on + 0.02 if enter else hit + 0.10, seconds - 0.36, "src", hit + 0.10), (seconds - 0.16, seconds + 1, "rest", seconds)] if not enter else
                 [(0, 0.04, "rest", 0), (0.16, on + 0.06, "src", 0.16), (hit + 0.11, seconds - 0.36, "src", hit + 0.11), (seconds - 0.16, seconds + 1, "rest", seconds)],
                 "l": [(0, on, "rest" if enter else "src", 0), (hit, seconds - 0.24, "src", hit), (seconds - 0.06, seconds + 1, "rest", seconds)]}, s, enter=enter, leave=0.40,
                cape=lambda k: (6 + 14 * ease(hit - 0.08, hit + 0.02, k) - 12 * ease(hit + 0.08, hit + 0.3, k), 4 + 12 * ease(hit - 0.05, hit + 0.05, k) - 10 * ease(hit + 0.1, hit + 0.3, k)), arch=0.05, edge=hit)


def chop(c):
    return _chop(c, 1.05, 0.37, [(0, 0.64), (0.24, 0.94), (0.30, 1.03), (0.37, 1.125), (0.42, 1.15), (0.49, 1.28), (0.60, 1.45), (1.05, 1.80)], 0.14)


def chop_2(c):
    return _chop(c, 1.05, 0.34, [(0, 0.43), (0.20, 0.86), (0.27, 1.02), (0.34, 1.125), (0.39, 1.15), (0.46, 1.28), (0.58, 1.45), (1.05, 1.80)], 0)


def chop_3(c):
    return _chop(c, 1.30, 0.46, [(0, 0.43), (0.27, 0.88), (0.38, 1.01), (0.46, 1.125), (0.52, 1.15), (0.70, 1.28), (0.84, 1.45), (1.30, 1.80)], 0)


# --- Khiên, trúng đòn ---------------------------------------------------------------------------

def _pose(c, frames):
    """Một khung của clip khác làm điểm vào hoặc ra."""
    return M.mover(c).rt.footed(frames[0])


def parry(c, guard):
    """Thúc khiên gạt đòn: từ thế đỡ dồn cả vai lao vào sau khiên trong 0,1 s, ghìm lại rồi về thế đỡ. guard = các khung của clip block."""
    hold, rt = _pose(c, guard), M.mover(c).rt
    push = Source(c, "Shield_Dash")

    def f(k):
        t = k * 0.44
        p = push(0.10 + 0.22 * ease(0.04, 0.40, t))
        # Đứng tại chỗ mà thúc: giữ bàn chân của thế đỡ, hông chỉ đưa tới và hạ một phần.
        p["feet"], p["hips_pos"] = hold["feet"], hold["hips_pos"] + (0, 0.11, -0.05)
        gaze(p, 0.7)
        lift_shield(c, p, (-0.12, 1.0, 0.10), 0.0)
        return rt.plant(mix(hold, p, ease(0, 0.10, t) * (1 - ease(0.20, 0.44, t)) * 0.85))
    return drape_cape(c, once(0.44, f), lambda t: (6 + 18 * ease(0.1, 0.3, t) * (1 - ease(0.5, 0.9, t)), 4 + 12 * ease(0.1, 0.4, t) * (1 - ease(0.5, 0.9, t))), False)


def guard_break(c, guard):
    """Vỡ thế đỡ: khiên bị hất tung, người ngả ra, lùi một bước dài rồi hai tay kéo khiên về."""
    def tune(p, t):
        away = ease(0.02, 0.16, t) * (1 - ease(0.75, 1.15, t))
        p["hips_pos"] = p["hips_pos"] + np.array((0, -0.17, -0.05)) * away
        p["spine"] = p["spine"] @ rot((1, 0, 0), 9 * ease(0.02, 0.12, t) * (1 - ease(0.28, 0.6, t)))
    return play(c, 1.30, Source(c, "Idle_Shield_Break"), [(0, 0.02), (0.10, 0.10), (0.20, 0.17), (0.50, 0.34), (0.80, 0.56), (1.05, 0.80), (1.30, 1.06)],
                {"r": [(0, 0.05, "rest", 0), (0.22, 0.80, "back", 0.32), (1.02, 1.4, "rest", 1.3)], "l": [(0, 0.16, "rest", 0), (0.36, 0.94, "back", 0.16), (1.14, 1.4, "rest", 1.3)]}, enter=0.05, leave=0.32,
                start=_pose(c, guard), face=lambda t: tuple(np.array((-0.1, 1, 0.06)) * (1 - ease(0.8, 1.1, t)) + np.array(M.SIDE) * ease(0.8, 1.1, t) + np.array((-0.5, 0, 0.75)) * ease(0.02, 0.1, t) * (1 - ease(0.35, 0.75, t))),
                shield=0.2, tune=tune, look=0.3, cape=lambda k: (4 + 24 * ease(0.15, 0.3, k) * (1 - ease(0.4, 0.7, k)), 4 + 16 * ease(0.2, 0.35, k) * (1 - ease(0.45, 0.75, k))))


def stagger(c):
    """Trúng đòn nặng: gập người quanh chỗ trúng, bị hất lùi khuỵu xuống chống tay, rồi gượng đứng dậy."""
    hit, rise = Source(c, "Hit_Knockback"), Source(c, "LayToIdle")
    up = warp([(0.0, 0.86), (0.30, 0.90), (0.50, 0.99), (0.75, 1.22), (0.95, 1.50)])

    def source(t):
        a, b = hit(0.02 + 0.10 * ease(0, 0.26, t)), rise(up(t))
        a["hips_pos"] = a["hips_pos"] * (1, 1, 0) + (0, -0.10, 0.80)      # hất lùi chứ không bay lên: thân vật lý vẫn đứng trên đất
        return mix(a, b, ease(0.12, 0.32, t))
    return play(c, 0.96, source, [(0, 0), (0.96, 0.96)], {"r": [(0, 0.04, "rest", 0), (0.24, 0.66, "src", 0.40), (0.86, 1.0, "rest", 0.96)], "l": [(0, 0.06, "rest", 0), (0.30, 0.76, "src", 0.40), (0.93, 1.0, "rest", 0.96)]},
                enter=0.07, leave=0.24, look=0.35, cape=lambda k: (4 - 8 * ease(0, 0.1, k) + 20 * ease(0.14, 0.26, k) * (1 - ease(0.3, 0.6, k)), 4 + 12 * ease(0.16, 0.36, k) * (1 - ease(0.45, 0.8, k))))


# --- Nằm: ngã ngửa, tỉnh dậy -----------------------------------------------------------------------

def _grounded(c, frames, lying):
    """Đoạn nằm: hai tay duỗi ra hai bên, rìu và khiên nằm bẹp trên đất, cả người không lún. lying(t) = mức nằm 0..1."""
    for i, p in enumerate(frames):
        w = lying(i / FPS)
        if w > 0:
            _, pos = c.rig.fk(p, ("chest",))
            q = dict(p)
            c.grasp(q, "l", (-0.50, 0.06, 0.13 - pos["chest"][2]), elbow=(0.3, 0.5, 0.3), body=0.0)
            c.grasp(q, "r", (0.52, 0.10, 0.08 - pos["chest"][2]), (0.75, 0.6, 0.0), (0.6, -0.75, 0.0), elbow=(0.3, 0.5, 0.3), body=0.0)
            c.face_shield(q, (-0.2, 0.05, 1.0), 0.0)
            for b in [f"{n}_{s}" for n in ("upper_arm", "forearm", "wrist", "hand") for s in "rl"]:
                p[b] = slerp(p.get(b, np.eye(3)), q.get(b, np.eye(3)), w)
        lift_axe(c, p)
        low = c.rig.lowest(c.drape(p))
        if low < 0:
            p["hips_pos"] = p["hips_pos"] - (0, 0, low)
        off_floor(c, p)
    return frames


def death_back(c):
    """Bị đánh văng: gập người, bay ngửa, lưng nện xuống đất rồi nằm yên."""
    frames = play(c, 1.40, Source(c, "Hit_Knockback"), [(0, 0.0), (0.12, 0.05), (0.30, 0.17), (0.46, 0.27), (0.62, 0.36), (0.80, 0.47), (1.02, 0.62), (1.40, 0.82)], enter=0.09, leave=0, look=0,
                  cape=lambda k: (-10 * ease(0, 0.1, k) + 10, 10))
    return _grounded(c, frames, lambda t: ease(0.30, 0.56, t))


def wake(c):
    """Tỉnh dậy bên bếp: chống khuỷu ngồi lên, đưa tay che mắt, thu chân rồi đứng dậy."""
    frames = play(c, 2.30, Source(c, "LayToIdle"), [(0, 0.0), (0.35, 0.05), (0.90, 0.44), (1.20, 0.66), (1.50, 0.88), (1.72, 1.05), (2.30, 1.53)], enter=0, leave=0.35, look=0.15, cape=(5, 6))
    return _grounded(c, frames, lambda t: 1 - ease(0.45, 1.05, t))


# --- Sinh hoạt ------------------------------------------------------------------------------------

def gather(c):
    """Cúi nhặt đồ dưới đất: tay phải vơ sát mặt đất, rìu cầm ngang cho khỏi cắm xuống."""
    def tune(p, t):
        w = ease(0.06, 0.26, t) * (1 - ease(0.66, 0.92, t))
        if w:
            for b in ("spine", "chest"):       # chùng gối thay cho gập đôi lưng
                p[b] = slerp(p[b], np.eye(3), 0.45 * w)
            p["hips"] = slerp(p["hips"], np.eye(3), 0.25 * w)
            p["hips_pos"] = p["hips_pos"] + np.array((0, -0.04, -0.16)) * w
            r, pos = c.rig.fk(p, ("chest", "hand_r"))
            q = c.grasp(dict(p), "r", pos["hand_r"] - pos["chest"] + (0.02, 0.02, 0.05), (0.62, 0.78, 0.06), (0.15, 0.0, -1.0), elbow=(0.7, -0.6, 0.2), body=0.0)
            for b in ("upper_arm_r", "forearm_r", "wrist_r"):
                p[b] = slerp(p[b], q[b], w)
    return play(c, 1.06, Source(c, "Farm_Harvest"), [(0, 0.12), (0.18, 0.42), (0.34, 0.72), (0.52, 1.12), (0.72, 1.62), (1.06, 2.2)], enter=0.12, leave=0.32, tune=tune, look=0)


def use(c):
    """Với tay trái chạm vào vật trước mặt: cửa, bếp lửa, bia đá."""
    return play(c, 1.00, Source(c, "Chest_Open"), [(0, 0.10), (0.20, 0.36), (0.40, 0.60), (0.58, 0.80), (0.76, 1.02), (1.00, 1.3)], enter=0.14, leave=0.30, look=0.2)


def idle_3(c):
    """Đứng lâu: gác rìu lên vai phải, dồn trọng tâm, đảo mắt nhìn quanh rồi hạ xuống."""
    def f(k):
        t = k * 6.4
        up = ease(0.25, 1.15, t) * (1 - ease(5.3, 6.2, t))
        breath = math.sin(2 * math.pi * t / 3.2)
        p = M._stand(c, shift=0.9 * up, breath=breath, turn=(4 + 3 * up, -2 + 4 * up, -3 + 6 * up), look=(3 * up, 26 * ease(1.4, 2.1, t) * (1 - ease(2.9, 3.6, t)) - 24 * ease(3.3, 4.0, t) * (1 - ease(4.6, 5.3, t))))
        # Cán rìu đi vòng ra trước rồi mới ngả lên vai, không quét qua mặt.
        lift = ease(0.25, 0.85, t) * (1 - ease(5.7, 6.2, t))
        lean = ease(0.65, 1.15, t) * (1 - ease(5.3, 5.85, t))
        shaft = np.array((0.62, 0.50, 0.66)) * (1 - lean) + np.array((0.16, -0.78, 0.60)) * lean
        blade = np.array((0.2, 0.85, -0.45)) * (1 - lean) + np.array((0.25, 0.55, 0.80)) * lean
        q = c.grasp(dict(p), "r", (0.27 + 0.05 * (1 - lean), 0.27, 0.02 + 0.012 * breath), shaft, blade, elbow=(0.55, -0.35, -0.8))
        for b in ("upper_arm_r", "forearm_r", "wrist_r"):
            p[b] = slerp(p[b], q[b], lift)
        return p
    return drape_cape(c, once(6.4, f), (3, 2), False)


def jump(c):
    """Bật lên co gối, rìu vung ra sau, khiên che trước ngực. Thân vật lý bay ngay nên bỏ đoạn lấy đà, hông giữ ở độ cao đứng."""
    rt = M.mover(c).rt

    def f(k):
        t = 0.40 * k
        p = rt.whole("NinjaJump_Start", 0.045 + 0.115 * ease(-0.3, 0.9, k))      # quá 0,16 s thì co cả hai gối lên ngực, vạt áo lật ngửa
        gaze(p, 0.35)
        c.face_shield(p, (-0.9, 0.5, 0.05), 0.7)
        move = np.array((0, p["hips_pos"][1], c.rig.head["hips"][2] - 0.06 * (1 - ease(0, 0.3, k)))) - p["hips_pos"]
        p["hips_pos"] = p["hips_pos"] + move
        p["feet"] = {s: (a + move, r, q) for s, (a, r, q) in p["feet"].items()}
        for s, (a, r, q) in p["feet"].items():
            p.update(c.rig.solve_leg(p["hips"], p["hips_pos"], s, a, r, pole=q))
        del p["feet"]
        p["hips_pos"] = p["hips_pos"] - (0, 0, min(c.rig.lowest(p), 0))
        return p
    return drape_cape(c, once(0.40, f), lambda t: (12 - 14 * ease(0, 0.5, t) + 22 * ease(0.6, 1, t), 4 + 14 * ease(0.6, 1, t)), False)


CLIPS = {"attack": attack, "attack_2": attack_2, "attack_3": attack_3, "chop": chop, "chop_2": chop_2, "chop_3": chop_3,
         "stagger": stagger, "death_back": death_back, "wake": wake, "gather": gather, "use": use, "idle_3": idle_3, "jump": jump}
AFTER_BLOCK = {"parry": parry, "guard_break": guard_break}      # vào từ thế đỡ nên cần các khung của block
