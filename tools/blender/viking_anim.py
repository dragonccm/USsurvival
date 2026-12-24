"""Các clip của Viking. Chân dùng IK nên bàn chân bám đất; hông, thân, tay đi theo pha bước.
Đi, chạy, lộn, bơi nằm ở viking_motion.py; ba nhát rìu, chặt cây, choáng, nhặt đồ... ở viking_moves.py (đều lấy từ thư viện chuyển động).
Các clip ở đây dùng IK tay: khoá là quỹ đạo nắm tay và hướng cán rìu tính từ khớp ngực, x phải, y trước, z lên."""
import numpy as np
from lib_anim import measure, perform, tumble
import viking_motion as M
import viking_moves as V

# --- Chiến đấu và sinh hoạt -------------------------------------------------------------

def rest_pose(c):
    """Tư thế nghỉ của perform(): trùng khung đầu của idle để vào và ra clip không giật."""
    p = M.rest(c)
    (ra, rs), (la, _) = measure(c, p, "r"), measure(c, p, "l")
    return {"turn": (4, -5), "lean": (2.5, 0), "at": (0, M.DROP), "r": (M.STANCE["r"][0], 0, 0), "l": (M.STANCE["l"][0], 0, 0), "ra": ra + rs, "la": la,
            "face": (-1.0, 0.18, 0.10), "look": (0, 0), "cape": (3, 2), "elbow_r": (0.45, -0.8, -0.3), "elbow_l": (0.55, -0.7, -0.4),
            "feet": {s: M.STANCE[s][1:] for s in "rl"}}


# Tay đã giơ cao sau nhát hai: điểm vào của nhát bổ lúc đang chạy.
HIGH_RIGHT = {"turn": (-14, -20), "lean": (-3, -4), "at": (0.05, -0.06), "l": (0.25, 0, 0), "r": (-0.09, 0, 0), "ra": (0.40, 0.02, 0.36, 0.30, -0.35, 0.90),
              "la": (-0.24, 0.34, -0.02), "face": (-0.45, 0.9, 0.0), "cape": (2, 4)}


def attack_3_run(c):
    """Nhát 3 khi đang di chuyển (cú xoay người của attack_3 cần cả đôi chân): bổ thẳng từ trên đầu xuống bằng cả thân người; chạm ở 0,46 s rồi ghìm lại cho thấy sức nặng."""
    a = HIGH_RIGHT
    return perform(c, 1.05, {
        "turn": [(0, *a["turn"]), (0.22, -10, -14), (0.32, -8, -12), (0.438, 8, 6), (0.62, 10, 8), (1, None)],
        "lean": [(0, *a["lean"]), (0.20, -13, 0), (0.32, -15, 0), (0.438, 26, 2), (0.50, 36, 2), (0.66, 35, 2), (1, None)],
        "at": [(0, *a["at"]), (0.22, 0.00, 0.0), (0.33, 0.06, 0.005), (0.438, 0.15, -0.17), (0.52, 0.16, -0.24), (0.66, 0.15, -0.23), (1, None)],
        "r": [(0, *a["r"]), (0.16, -0.05, 0.06, -20), (0.32, 0.26, 0.13, 6), (0.42, 0.40, 0, 0), (0.68, 0.40, 0, 0), (0.84, 0.16, 0.06, -8), (1, None)],
        "l": [(0, *a["l"]), (0.32, 0.12, 0.0, -4), (0.44, 0.0, 0.03, -26), (0.68, 0.0, 0.03, -26), (0.86, 0.04, 0.0, -4), (1, None)],
        "ra": [(0, *a["ra"]), (0.20, 0.22, -0.08, 0.56, 0.05, -0.90, 0.38), (0.33, 0.20, -0.08, 0.58, 0.0, -0.96, 0.10), (0.385, 0.18, 0.28, 0.56, 0.0, 0.0, 1.0), (0.438, 0.12, 0.56, 0.10, -0.04, 0.95, 0.20),
               (0.50, 0.08, 0.50, -0.20, -0.05, 0.94, -0.30), (0.66, 0.08, 0.49, -0.21, -0.05, 0.94, -0.30), (0.84, 0.32, 0.26, -0.26, 0.05, 0.92, 0.20), (1, None)],
        "la": [(0, *a["la"]), (0.22, -0.20, 0.36, 0.16), (0.33, -0.22, 0.34, 0.14), (0.46, -0.46, -0.06, 0.02), (0.68, -0.44, -0.02, 0.0), (1, None)],
        "face": [(0, *a["face"]), (0.30, -0.35, 0.95, 0.05), (0.48, -1.0, -0.1, 0.2), (1, None)],
        "look": [(0, 0, 0), (0.3, 4, 0), (0.45, -6, 0), (0.66, -4, 0), (1, 0, 0)],
        "cape": [(0, *a["cape"]), (0.30, -4, -4), (0.46, 34, 30), (0.62, 10, 20), (1, None)]}, rest_pose(c))


SHIELD_UP = {"turn": (-14, -16), "lean": (12, 0), "at": (0.02, -0.11), "l": (0.20, 0, 0), "r": (-0.20, 0, 0), "ra": (0.40, -0.04, 0.10, 0.10, -0.12, 0.98),
             "la": (-0.06, 0.40, 0.00), "face": (-0.10, 1.0, 0.06), "look": (-2, 0), "cape": (6, 4)}


def block(c):
    """Giơ khiên: đứng tấn, vai trái đưa trước, mắt nhìn qua vành khiên."""
    s = SHIELD_UP
    br = lambda base, d: [(0, *base), (0.5, *(np.array(base) + d)), (1, *base)]
    return perform(c, 1.6, {n: [(0, *v)] for n, v in s.items()} | {"at": br(s["at"], (0, -0.008)), "la": br(s["la"], (0, 0.004, 0.010)), "lean": br(s["lean"], (1.2, 0)), "ra": br(s["ra"], (0, 0, 0.012, 0, 0, 0))},
                   rest_pose(c), loop=True)


def hurt(c):
    """Trúng đòn: ngực bật ra sau, vai trái xoay đi, lấy lại thăng bằng ngay."""
    return perform(c, 0.36, {
        "turn": [(0, None), (0.28, 12, 16), (0.55, 9, 10), (1, None)], "lean": [(0, None), (0.25, -17, 8), (0.55, 10, 4), (1, None)], "at": [(0, None), (0.30, -0.09, -0.06), (0.6, -0.04, -0.07), (1, None)],
        "r": [(0, None), (0.25, -0.17, 0.05, -6), (0.45, -0.22, 0, 0), (0.75, -0.14, 0.03, 0), (1, None)], "look": [(0, 0, 0), (0.22, -20, -14), (0.6, -4, -4), (1, 0, 0)],
        "ra": [(0, None), (0.30, 0.50, 0.12, -0.10, 0.25, 0.85, 0.45), (1, None)], "la": [(0, None), (0.30, -0.42, 0.20, -0.06), (1, None)], "face": [(0, None), (0.30, -0.85, 0.5, 0.1), (1, None)],
        "cape": [(0, None), (0.3, -4, -8), (0.6, 14, 10), (1, None)]}, rest_pose(c))


def cast(c):
    """Thu khiên về ngực gom lực rồi thúc cả nắm tay trái ra trước; phép bật ra ở 0,35 s."""
    return perform(c, 0.76, {
        "turn": [(0, None), (0.30, 16, 20), (0.36, 15, 20), (0.46, -16, -20), (0.66, -14, -18), (1, None)], "lean": [(0, None), (0.32, -4, 4), (0.46, 15, -3), (0.66, 12, -2), (1, None)],
        "at": [(0, None), (0.32, -0.06, -0.08), (0.46, 0.10, -0.11), (0.66, 0.09, -0.10), (1, None)],
        "l": [(0, None), (0.30, 0.12, 0.05, 6), (0.44, 0.27, 0, 0), (0.70, 0.27, 0, 0), (0.86, 0.17, 0.04, 0), (1, None)],
        "la": [(0, None), (0.20, -0.30, 0.26, 0.00), (0.34, -0.20, 0.22, 0.08), (0.46, -0.13, 0.62, 0.20), (0.66, -0.14, 0.60, 0.19), (1, None)],
        "face": [(0, None), (0.20, -0.8, 0.6, 0.1), (0.34, -0.45, 0.9, 0.1), (0.46, -0.1, 1.0, 0.10), (0.66, -0.12, 1.0, 0.10), (1, None)],
        "ra": [(0, None), (0.34, 0.40, 0.16, -0.18, 0.15, 0.75, 0.65), (0.50, 0.46, -0.14, -0.22, 0.25, 0.60, 0.75), (0.68, 0.45, -0.12, -0.24, 0.25, 0.65, 0.70), (1, None)],
        "cape": [(0, None), (0.3, 0, -2), (0.5, 26, 20), (0.7, 14, 12), (1, None)]}, rest_pose(c))


def eat(c):
    """Đưa đồ ăn ở tay phải lên miệng hai lần, đầu ngửa ở miếng sau. Rìu nên được giấu trong lúc này."""
    mouth, low = (0.07, 0.235, 0.335, 0.55, 0.70, 0.30), (0.20, 0.34, 0.10, 0.45, 0.80, 0.35)
    return perform(c, 1.6, {
        "ra": [(0, None), (0.18, *low), (0.30, *mouth), (0.40, *mouth), (0.52, *low), (0.62, *mouth), (0.76, 0.07, 0.24, 0.365, 0.50, 0.66, 0.45), (0.88, *low), (1, None)],
        "look": [(0, 0, 0), (0.28, -7, 4), (0.42, -5, 4), (0.52, 0, 0), (0.64, 4, 3), (0.76, 13, 3), (0.9, 0, 0), (1, 0, 0)], "lean": [(0, None), (0.3, 6, 0), (0.6, 2, 0), (0.75, -4, 0), (1, None)],
        "elbow_r": [(0, None), (0.25, 0.75, -0.2, -0.65), (0.8, 0.75, -0.2, -0.65), (1, None)]}, rest_pose(c))


def sit(c):
    """Ngồi bệt bên lửa: gối co, hai cẳng tay gác lên gối, khiên dựng bên trái, thở chậm."""
    rest = rest_pose(c) | {"feet": {"r": (0.06, 14), "l": (0.05, 12)}, "elbow_r": (0.9, -0.3, -0.4), "elbow_l": (0.9, -0.3, -0.4)}
    base = {"turn": (0, 0), "lean": (24, 0), "at": (-0.16, -0.800), "r": (0.40, 0, 0), "l": (0.34, 0, 0), "ra": (0.22, 0.40, -0.16, -0.35, 0.72, 0.60), "la": (-0.40, 0.30, 0.07), "face": (-1.0, 0.10, 0.12), "cape": (24, 38)}
    table = {n: [(0, *v)] for n, v in base.items()}
    table["lean"] = [(0, 24, 0), (0.45, 21.5, 0.6), (1, 24, 0)]
    table["look"] = [(0, 6, 4), (0.3, 4, 8), (0.65, 7, -8), (1, 6, 4)]
    return perform(c, 3.2, table, rest, loop=True, after=lambda p, t: p | {"skirt_back": -42.0})


def death(c):
    """Khuỵu gối, rìu và khiên buông thõng, rồi đổ sấp về trước; áo choàng phủ lên lưng."""
    tr = {"pitch": [(0, 2), (0.10, -12), (0.30, 6), (0.44, 12), (0.60, 48), (0.72, 86), (0.80, 82), (0.88, 86), (1, 86)], "roll": [(0, 0), (0.4, 0), (0.72, 7), (1, 8)],
          "h": [(0, 0, 0.958), (0.10, -0.06, 0.93), (0.32, 0.02, 0.50), (0.46, 0.06, 0.50), (0.72, 0.42, 0.24), (1, 0.44, 0.24)],
          "bend": [(0, 2), (0.10, -14), (0.32, 22), (0.46, 28), (0.62, 16), (0.75, 4), (1, 5)], "head": [(0, 0), (0.10, 14), (0.34, -26), (0.48, -30), (0.66, 12), (0.75, 6), (1, 4)],
          "thigh": [(0, 4, 6), (0.12, 30, 22), (0.32, 2, 8), (0.46, 6, 10), (0.70, 2, 12), (1, 0, 14)], "shin": [(0, -6, -8), (0.12, -58, -44), (0.32, -96, -98), (0.46, -98, -100), (0.70, -26, -48), (0.80, -8, -26), (1, -6, -24)],
          "foot": [(0, 2), (0.12, 25), (0.20, 42), (0.33, -46), (1, -58)], "ar": [(0, 4, 14, 34), (0.12, 30, 46, 30), (0.34, 14, 20, 20), (0.48, 24, 20, 26), (0.72, 128, 36, 40), (1, 134, 40, 44)],
          "al": [(0, -4, 17, 34), (0.12, 20, 52, 40), (0.34, 6, 26, 24), (0.48, 10, 30, 20), (0.72, 58, 62, 40), (1, 62, 66, 44)],
          "face": [(0, -1, 0.18, 0.10), (0.34, -1, 0.2, -0.1), (0.52, -0.9, 0.3, -0.4), (0.72, -0.16, 0.1, -1.0), (1, -0.10, 0.0, -1.0)], "lay": [(0, 0.5, 0.8, 0, 0), (0.50, 0.5, 0.8, 0, 0), (0.72, 0.5, 0.8, 0, 1), (1, 0.5, 0.8, 0, 1)], "cape": [(0, 3, 2), (0.12, -6, -6), (0.32, 34, 26), (0.48, 6, 6), (0.62, 40, 20), (0.74, 84, 4), (1, 86, 2)]}
    return tumble(c, 1.6, tr)


BOW_UP = {"turn": (-12, -18), "lean": (2, 0), "at": (0.0, -0.040), "l": (0.24, 0, 0), "r": (-0.18, 0, 0),
          "la": (-0.10, 0.56, 0.12), "ra": (0.17, 0.10, 0.16, 0.0, -1.0, 0.15),
          "elbow_r": (0.85, 0.35, 0.20), "elbow_l": (0.30, 0.20, -0.80),
          "face": (-0.8, 0.55, 0.10), "look": (0, 0), "cape": (4, 3)}


def _bow_rest(c):
    return rest_pose(c) | {"lb": (0.0, 1.0, 0.0)}


def bow_aim(c):
    """Giương cung: tay trái đẩy cung ra trước, tay phải kéo dây về má; thân hơi ngả sau, thở đều."""
    s = BOW_UP
    br = lambda base, d: [(0, *base), (0.5, *(np.array(base) + d)), (1, *base)]
    table = {n: [(0, *v)] for n, v in s.items()}
    table["ra"] = br(s["ra"], (0.0, 0.012, 0.0, 0, 0, 0))
    table["la"] = br(s["la"], (0.0, -0.006, -0.006))
    table["lean"] = br(s["lean"], (0.8, 0))
    table["at"] = br(s["at"], (0, -0.004))
    return perform(c, 2.0, table, _bow_rest(c), loop=True)


def bow_shoot(c):
    """Buông dây: tay phải bật ra sau má, cung giật nhẹ, rồi về thế giương."""
    s = BOW_UP
    table = {n: [(0, *v)] for n, v in s.items()}
    table["ra"] = [(0, *s["ra"]), (0.05, *s["ra"]), (0.12, 0.26, -0.12, 0.20, 0, -1.0, 0.15), (0.26, 0.28, -0.18, 0.20, 0, -1.0, 0.15), (0.40, *s["ra"]), (0.52, *s["ra"])]
    table["la"] = [(0, *s["la"]), (0.10, -0.12, 0.52, 0.16), (0.26, -0.10, 0.55, 0.13), (0.52, *s["la"])]
    table["turn"] = [(0, *s["turn"]), (0.12, -16, -22), (0.30, -10, -16), (0.52, *s["turn"])]
    table["lean"] = [(0, *s["lean"]), (0.10, -2, 0), (0.30, 3, 0), (0.52, *s["lean"])]
    return perform(c, 0.52, table, _bow_rest(c), loop=False)


def dig(c):
    """Xúc đất: cúi gập người ấn xẻng xuống trước chân rồi hất đất lên."""
    return V.play(c, 0.62, V.Source(c, "Farm_Harvest", loop=True), [(0, 0.0), (0.22, 0.85), (0.37, 1.40), (0.46, 1.70), (0.62, 2.45)],
                  enter=0.08, leave=0.20)


def mine(c):
    """Bổ cuốc: giơ cao rồi giáng mạnh xuống đất đá trước mặt, khựng lại khi chạm."""
    return V.play(c, 0.60, V.Source(c, "TreeChopping_Loop", loop=True), [(0, 0.02), (0.20, 0.30), (0.37, 0.58), (0.47, 0.72), (0.60, 0.95)],
                  enter=0.10, leave=0.20, edge=0.37)


def thrust(c):
    """Đâm giáo: thu tay về hông rồi thọc thẳng ra trước, chân trái bước theo."""
    return V.play(c, 0.86, V.Source(c, "Melee_Hook", "Melee_Hook_Rec"), [(0, 0.0), (0.10, 0.05), (0.26, 0.20), (0.34, 0.27), (0.54, 0.55), (0.86, 1.07)],
                  enter=0.06, leave=0.30, edge=0.26)


def thrust_2(c):
    """Nhát đâm nối: đã ở thế thọc, giật về rồi lao sâu hơn, chân trụ giữ nguyên."""
    return V.play(c, 0.95, V.Source(c, "Melee_Hook", "Melee_Hook_Rec"), [(0, 0.01), (0.12, 0.06), (0.30, 0.22), (0.38, 0.30), (0.58, 0.58), (0.95, 1.07)],
                  enter=0, leave=0.30, edge=0.30)


def stow(c):
    """Cất đồ vào thắt lưng rồi thả tay về."""
    return V.play(c, 0.50, V.Source(c, "Chest_Open"), [(0, 0.0), (0.14, 0.36), (0.26, 0.62), (0.40, 0.92), (0.50, 1.18)],
                  enter=0.06, leave=0.20)


CLIPS = M.CLIPS | {"attack_3_run": attack_3_run, "block": block, "hurt": hurt, "cast": cast, "eat": eat, "sit": sit, "death": death,
                   "bow_aim": bow_aim, "bow_shoot": bow_shoot, "dig": dig, "mine": mine, "thrust": thrust, "thrust_2": thrust_2, "stow": stow} | V.CLIPS | {n: (lambda c, f=f: f(c, block(c)[:1])) for n, f in V.AFTER_BLOCK.items()}
LOOPS = M.LOOPS + ("block", "sit", "bow_aim")
