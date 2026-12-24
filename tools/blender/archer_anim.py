"""Clip của cung thủ xương. Bước: walk 1,3 m/s, run 4,0 m/s.
draw (0,9 s) -> aim (lặp) -> shoot (buông tên ở 0,10 s): khung cuối clip trước trùng khung đầu clip sau.
Khi giương cung, tay phải luôn nằm trên dây và xương arrow nối thẳng từ dây qua tay cầm cung."""
import numpy as np
from lib_anim import ease, frame, gait, keyed, perform, slerp, tumble, unit

ARROW = 0.72         # chiều dài tên, khớp arrow.glb

REST = {"turn": (-6, 4), "lean": (12, 2), "at": (0, -0.045), "r": (-0.10, 0, 0), "l": (0.10, 0, 0), "ra": (0.34, 0.12, -0.42, 0.10, 0.75, -0.62), "la": (-0.34, 0.20, -0.32), "lb": (0.25, 0.42, 0.86),
        "look": (2, 0), "cape": (0, 0), "elbow_r": (0.6, -0.7, -0.2), "elbow_l": (0.6, -0.7, -0.2), "feet": {"r": (0.03, 20), "l": (0.02, 8)}}
# Đứng nghiêng, vai trái về phía mục tiêu; tay cung duỗi thẳng ra trước ngang vai.
AIM = {"turn": (-34, -30), "lean": (3, -2), "at": (0, -0.050), "l": (0.20, 0, 0), "r": (-0.18, 0, 0), "look": (0, 8)}
BOW_AT, DRAW_AT = np.array((-0.01, 0.800, 1.485)), np.array((0.050, 0.075, 1.515))     # hệ thế giới, hông ở gốc
FEET_AIM = {"r": (0.05, 58), "l": (0.02, 14)}


AHEAD = np.array((0.0, 1.0, 0.0))


def world_grasp(c, p, side, at, shaft, elbow):
    """Như Clip.grasp nhưng mọi toạ độ theo thế giới; bàn tay luôn chĩa về phía mục tiêu."""
    rot_, pos = c.rig.fk(p, ("chest",))
    base = rot_["chest"]
    elbow = base.T @ np.array(elbow) * (1 if side == "r" else -1, 1, 1)
    c.grasp(p, side, base.T @ (np.asarray(at, float) - pos["chest"]), base.T @ np.array(shaft), base.T @ AHEAD, elbow=elbow)


def string_to(c, p, at):
    """Kéo giữa dây tới at (thế giới)."""
    rot_, pos = c.rig.fk(p, ("bowstring",))
    p.setdefault("move", {})["bowstring"] = rot_["hand_l"].T @ (np.asarray(at) - pos["bowstring"])


def arrow_to(c, p, nock, through):
    """Đặt mũi tên: đuôi ở nock, thân hướng qua điểm through trên tay cung."""
    rig = c.rig
    d = unit(np.asarray(through) - nock)
    tip = np.asarray(nock) + d * ARROW
    rot_, pos = rig.fk(p, ("hand_r",))
    hand, h = rot_["hand_r"], c.human
    world = frame(d, np.array((0, 0, 1.0))) @ frame(h.grip_axis, h.hand_dir).T
    p["arrow"] = hand.T @ world
    p.setdefault("move", {})["arrow"] = hand.T @ (tip - pos["hand_r"]) - (rig.head["arrow"] - rig.head["hand_r"])


def shot(c, duration, table, bow, right, loose):
    """bow, right: khoá vị trí tay cung và tay phải (thế giới). loose(t) -> (tay phải còn trên dây?, độ rung của dây)."""
    rest = REST | {"feet": FEET_AIM}

    def after(p, t):
        b, r = keyed(bow, t), keyed(right, t)
        world_grasp(c, p, "l", b, (0.10, 0.0, 1.0), (-0.9, 0.0, -0.35))
        world_grasp(c, p, "r", r, (-0.25, 0.05, 1.0), (0.30, -0.5, -0.95))
        pos = c.rig.fk(p, ("bowstring", "hand_l", "hand_r"))[1]
        fingers = pos["hand_r"] + AHEAD * 0.045
        held, shake = loose(t)
        string_to(c, p, fingers if held else pos["bowstring"] + AHEAD * shake)
        if held or t < 0.5:
            arrow_to(c, p, fingers, pos["hand_l"] + (0.022, 0.0, 0.035))
        return p
    return perform(c, duration, table, rest, after=after)


def idle(c):
    def key(name, *steps):
        b = np.array(REST[name], float)
        return [(0, *b), *((t, *(b + d)) for t, d in steps), (1, *b)]
    return perform(c, 3.0, {"lean": key("lean", (0.4, (-3, -2)), (0.75, (1, 1))), "at": key("at", (0.4, (0, 0.010)), (0.75, (0, -0.006))), "look": key("look", (0.30, (0, 14)), (0.46, (2, 15)), (0.52, (8, 6)), (0.72, (0, -14)), (0.86, (0, -12))),
                            "la": key("la", (0.4, (0, 0.01, 0.02)))}, REST, loop=True)


def walk(c):
    return gait(c, 1.00, 1.3, 0.58, 0.36, [(0.32, -0.24, 0.12, -34), (0.64, 0.10, 0.07, -8), (0.87, 0.36, 0.055, 12)],
                dict(strike=12, toe_off=32, width=-0.015, bob=0.018, low=0.10, lean=6, hunch=9, drop=-0.055, hip_yaw=8, chest_yaw=6, arm=14, arm_bias=12, arm_out=13, left_swing=0.6, elbow=30, elbow_add=6, wrist_r=-40, sway=1.2, cape=0, flap=0))


def run(c):
    return gait(c, 0.66, 4.0, 0.33, 0.42, [(0.28, -0.40, 0.34, -68), (0.56, 0.02, 0.28, -44), (0.81, 0.42, 0.16, 0)],
                dict(strike=8, toe_off=44, width=-0.030, bob=0.038, low=0.16, lean=17, hunch=9, drop=-0.085, hip_yaw=11, chest_yaw=10, arm=26, arm_bias=18, arm_out=16, left_swing=0.5, elbow=58, elbow_add=10, wrist_r=-34, cape=0, flap=0))


HOLD = {n: [(0, *v)] for n, v in AIM.items()}
AT_STRING = BOW_AT + (0.012, -0.215, 0.0)          # nắm tay phải khi dây còn chùng


def draw(c):
    """Nâng cung, tra tên vào dây rồi kéo về gò má."""
    into = lambda n, t=0.42: [(0, None), (t, *AIM[n]), (1, *AIM[n])]
    frames = shot(c, 0.90, {"turn": [(0, None), (0.40, -26, -20), (0.72, -34, -32), (1, *AIM["turn"])], "lean": into("lean"), "at": into("at"), "look": into("look"),
                            "l": [(0, None), (0.16, 0.16, 0.05, 6), (0.32, *AIM["l"]), (1, *AIM["l"])], "r": [(0, None), (0.36, -0.14, 0.03, 0), (0.5, *AIM["r"]), (1, *AIM["r"])]},
                  [(0, -0.12, 0.40, 1.02), (0.22, -0.06, 0.46, 1.20), (0.42, *(BOW_AT + (0, -0.05, -0.04))), (0.66, *BOW_AT), (1, *BOW_AT)],
                  [(0, 0.10, 0.18, 0.98), (0.22, 0.0, 0.26, 1.18), (0.42, *(AT_STRING + (0, -0.05, -0.04))), (0.52, *(AT_STRING + (0, -0.03, -0.01))), (0.90, *DRAW_AT), (1, *DRAW_AT)],
                  lambda t: (t > 0.40, 0.0))
    # Vào thế từ idle bằng cách trộn vài khung đầu.
    return blend_in(c, frames, idle(c)[0], 0.40)


def blend_in(c, frames, start, span):
    """Trộn các khung đầu từ tư thế start; các xương có dời chỗ (dây, tên) cũng trộn."""
    out = []
    for i, f in enumerate(frames):
        w = ease(0.0, span, i / (len(frames) - 1))
        if w >= 1:
            out.append(f)
            continue
        g = {b: slerp(start.get(b, np.eye(3)), f.get(b, np.eye(3)), w) for b in c.rig.bones}
        g["hips_pos"] = start["hips_pos"] * (1 - w) + f["hips_pos"] * w
        g["move"] = {b: np.asarray(m) * w for b, m in f.get("move", {}).items()}
        out.append(g)
    return out


def aim(c):
    """Giữ cung căng, run nhẹ."""
    j = [(0, 0, 0, 0), (0.25, 0.002, 0, 0.004), (0.5, 0, 0, 0.001), (0.75, -0.003, 0, 0.004), (1, 0, 0, 0)]
    f = shot(c, 1.60, HOLD, [(t, *(BOW_AT + (x, y, z))) for t, x, y, z in j], [(t, *(DRAW_AT + (x, y, z * 0.6))) for t, x, y, z in j], lambda t: (True, 0.0))
    return f[:-1] + [f[0]]


def shoot(c):
    """Buông dây ở 0,10 s: tay phải bật ra sau, cung chúi tới, rồi hạ cung về thế nghỉ."""
    t0 = 0.10 / 0.60
    back = lambda n: [(0, *AIM[n]), (0.50, *AIM[n]), (1, None)]
    wobble = lambda t: 0.030 * np.cos((t - t0) * 95) * np.exp(-(t - t0) * 14)
    frames = shot(c, 0.60, {n: back(n) for n in ("lean", "at", "look", "l", "r")} | {"turn": [(0, *AIM["turn"]), (t0, *AIM["turn"]), (0.30, -37, -36), (0.5, -34, -30), (1, None)]},
                  [(0, *BOW_AT), (t0, *BOW_AT), (0.26, *(BOW_AT + (-0.03, 0.02, -0.03))), (0.5, *(BOW_AT + (-0.03, -0.03, -0.05))), (1, -0.20, 0.36, 1.02)],
                  [(0, *DRAW_AT), (t0, *DRAW_AT), (0.24, *(DRAW_AT + (0.10, -0.20, 0.0))), (0.5, *(DRAW_AT + (0.12, -0.16, -0.10))), (1, 0.34, 0.06, 0.92)],
                  lambda t: (t <= t0 + 1e-6, wobble(t)))
    return blend_in(c, frames[::-1], idle(c)[0], 0.45)[::-1]


def hurt(c):
    return perform(c, 0.40, {
        "turn": [(0, None), (0.25, 14, 26), (0.6, 4, 12), (1, None)], "lean": [(0, None), (0.22, -22, 12), (0.55, 18, 4), (1, None)], "at": [(0, None), (0.28, -0.12, -0.08), (1, None)], "look": [(0, 2, 0), (0.18, -22, -30), (0.5, 8, 14), (1, 2, 0)],
        "r": [(0, None), (0.25, -0.20, 0.05, -8), (0.45, -0.24, 0, 0), (0.8, -0.14, 0.03, 0), (1, None)], "ra": [(0, None), (0.28, 0.52, 0.06, -0.10, 0.55, 0.65, 0.10), (1, None)], "la": [(0, None), (0.28, -0.50, 0.16, -0.05), (1, None)]}, REST)


def stagger(c):
    """Choáng 2,2 s: xương lỏng khớp, gập đôi người, đầu lủng lẳng, rồi ráp lại."""
    return perform(c, 2.20, {
        "turn": [(0, None), (0.06, 16, 30), (0.16, -10, -26), (0.30, 6, 14), (0.70, 0, 4), (1, None)], "lean": [(0, None), (0.06, -24, 14), (0.18, 40, -8), (0.32, 58, 6), (0.52, 52, -5), (0.70, 56, 3), (0.86, 14, 0), (1, None)],
        "at": [(0, None), (0.07, -0.14, -0.08), (0.20, -0.10, -0.17), (0.45, -0.08, -0.21), (0.70, -0.10, -0.19), (0.88, 0.0, -0.06), (1, None)], "r": [(0, None), (0.06, -0.20, 0.06, -8), (0.12, -0.30, 0, 0), (0.78, -0.30, 0, 0), (0.88, -0.18, 0.05, -8), (0.95, -0.10, 0, 0), (1, None)],
        "ra": [(0, None), (0.08, 0.56, 0.0, 0.10, 0.5, 0.5, 0.7), (0.24, 0.30, 0.34, -0.40, 0.2, 0.9, 0.3), (0.45, 0.26, 0.38, -0.42, 0.2, 0.9, 0.3), (0.70, 0.30, 0.34, -0.42, 0.2, 0.9, 0.3), (1, None)],
        "la": [(0, None), (0.08, -0.56, 0.0, 0.10), (0.24, -0.32, 0.36, -0.34), (0.45, -0.28, 0.40, -0.36), (0.70, -0.32, 0.36, -0.34), (1, None)], "look": [(0, 2, 0), (0.06, 20, 30), (0.18, -30, -24), (0.32, -40, 20), (0.46, -36, -16), (0.62, -40, 10), (0.76, -24, 0), (0.88, 8, 0), (1, 2, 0)]}, REST)


def death(c):
    """Đứt mối: đầu gục, gối khuỵu, cả bộ xương sập nghiêng về trước."""
    return tumble(c, 1.60, {
        "pitch": [(0, 3), (0.10, -8), (0.26, 10), (0.40, 24), (0.56, 84), (0.64, 80), (0.72, 87), (1, 87)], "roll": [(0, 0), (0.25, -8), (0.45, 18), (0.60, 14), (1, 12)], "h": [(0, 0, 0.935), (0.12, -0.04, 0.90), (0.28, 0.02, 0.48), (0.42, 0.10, 0.46), (0.60, 0.34, 0.2), (1, 0.36, 0.2)],
        "bend": [(0, 9), (0.10, -20), (0.28, 34), (0.42, 50), (0.60, 14), (0.70, 4), (1, 4)], "head": [(0, 8), (0.08, 26), (0.26, -40), (0.44, -34), (0.60, 20), (0.70, -10), (1, -12)],
        "thigh": [(0, -2, 14), (0.12, 26, 34), (0.28, 6, 0), (0.42, 16, 4), (0.62, 14, 8), (1, 10, 5)], "shin": [(0, -14, -16), (0.12, -56, -62), (0.28, -100, -96), (0.42, -108, -96), (0.62, -40, -20), (1, -26, -10)], "foot": [(0, 6), (0.12, 25), (0.20, 42), (0.30, -46), (1, -50)], "lay": [(0, -1, 0.4, 0, 0), (0.36, -1, 0.4, 0, 0), (0.58, -1, 0.4, 0, 1), (1, -1, 0.4, 0, 1)], "lay_l": [(0, 0.3, 1, 0, 0), (0.36, 0.3, 1, 0, 0), (0.58, 0.3, 1, 0, 1), (1, 0.3, 1, 0, 1)],
        "ar": [(0, 12, 14, 30), (0.12, 40, 50, 30), (0.30, 10, 14, 10), (0.44, 40, 20, 20), (0.60, 140, 34, 30), (1, 152, 36, 26)], "al": [(0, 14, 16, 30), (0.12, 30, 56, 40), (0.30, 6, 18, 14), (0.44, 34, 30, 24), (0.60, 40, 62, 20), (1, 34, 66, 16)]})


CLIPS = {"idle": idle, "walk": walk, "run": run, "draw": draw, "aim": aim, "shoot": shoot, "hurt": hurt, "stagger": stagger, "death": death}
LOOPS = ("idle", "walk", "run", "aim")
