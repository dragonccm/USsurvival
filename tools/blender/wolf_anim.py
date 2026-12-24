"""Clip của sói băng: chân giải IK theo vị trí bàn chân nên bám đất. Bước: walk 1,5 m/s (bốn nhịp), run 7,0 m/s (phi)."""
import math
import numpy as np
from lib_anim import cycle, ease, keyed, once, tracks, unit, wave
from lib_rig import euler, frame

LEGS = [(leg, s) for leg in ("hind", "fore") for s in "rl"]


class Wolf:
    def __init__(self, rig, joints):
        self.rig = rig
        self.paw = {(leg, s): np.array(joints[leg][3]) * ((1 if s == "r" else -1), 1, 1) for leg, s in LEGS}

    def drape(self, p):
        return p

    def pose(self, at=(0, 0, 0), hips=(0, 0, 0), spine=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), jaw=0.0, tail=(0, 0), paws=None):
        """Góc (ngẩng, nghiêng, quay). tail = (nâng, vẫy). paws = {(chân, bên): (trước, cao, góc cổ chân, ngang)} lệch so với thế đứng."""
        rig = self.rig
        p = {"hips": euler(*hips), "spine": euler(*spine), "chest": euler(*chest), "neck": euler(*neck), "head": euler(*head), "jaw": euler(x=-jaw), "tail_1": euler(x=-tail[0], z=tail[1]), "tail_2": euler(x=-tail[0] * 0.6, z=tail[1] * 1.3),
             "hips_pos": rig.head["hips"] + np.array(at, float)}
        for key in LEGS:
            y, z, pitch, x = (*(paws or {}).get(key, ()), 0, 0, 0, 0)[:4]
            side = 1 if key[1] == "r" else -1
            self.reach(p, *key, self.paw[key] + (x * side, y, z), euler(x=pitch))
        return p

    def reach(self, p, leg, s, paw, foot):
        """IK: bàn chân cho trước cả vị trí lẫn góc, hai khúc trên tự gập (gối hướng trước, khuỷu hướng sau)."""
        rig = self.rig
        up, lo, ft = (f"{leg}_{k}_{s}" for k in ("upper", "lower", "foot"))
        parent = rig.bones[up][2]
        rot_, pos = rig.fk(p, (parent, up))
        base, root = rot_[parent], pos[up]
        ankle = paw - foot @ (self.paw[leg, s] - rig.head[ft])
        a0, b0 = rig.head[lo] - rig.head[up], rig.head[ft] - rig.head[lo]
        l1, l2 = np.linalg.norm(a0), np.linalg.norm(b0)
        d = ankle - root
        dist = min(max(np.linalg.norm(d), abs(l1 - l2) + 0.02), (l1 + l2) * 0.998)
        d, bend = unit(d), np.array((0, 1.0 if leg == "hind" else -1.0, 0))
        fr = frame(d, base @ bend)
        c = np.clip((l1 * l1 + dist * dist - l2 * l2) / (2 * l1 * dist), -1, 1)
        knee = root + fr[:, 0] * l1 * c + fr[:, 1] * l1 * math.sqrt(1 - c * c)
        end = root + d * dist
        w1 = frame(knee - root, base @ bend) @ frame(a0, bend).T
        w2 = frame(end - knee, base @ bend) @ frame(b0, bend).T
        p[up], p[lo], p[ft] = base.T @ w1, w1.T @ w2, w2.T @ foot


def stride(q, travel, front, stance, lift, curl):
    """Đường đi của bàn chân theo pha q: trụ thì lùi đều, đưa thì vòng cung co cổ chân."""
    if q < stance:
        t = q / stance
        return front - travel * t, 0.0, -14 * ease(0.70, 1.0, t)
    t = (q - stance) / (1 - stance)
    y, z, pitch = keyed([(0, front - travel, 0.0, -14), (0.30, front - travel * 0.85, lift * 0.85, -curl), (0.62, front - travel * 0.25, lift, -curl * 0.55), (0.88, front + 0.03, lift * 0.35, 8), (1, front, 0.0, 0)], t)
    # Khớp vận tốc hai đầu với pha trụ để chân không khựng.
    return y - travel / stance * (1 - stance) * (t * (1 - t) ** 4 - t ** 4 * (1 - t)) * 0.7, z, pitch


def idle(c):
    def f(p):
        br, look = wave(2 * p % 1), keyed([(0, 0, 0), (0.25, 3, 10), (0.45, 2, 12), (0.70, -3, -8), (1, 0, 0)], p, 1.0)
        return c.pose(at=(0.006 * wave(p), 0, -0.022 + 0.004 * br), chest=(1.2 * br, 0, 0), neck=(-6 - br + look[0], 0, look[1] * 0.5), head=(2 + look[0], 0, look[1] * 0.6), jaw=3 + 2 * br, tail=(2 + 2 * br, 7 * wave(p)),
                      paws={("hind", "r"): (-0.05,), ("hind", "l"): (0.03,), ("fore", "r"): (0.03,), ("fore", "l"): (-0.02,)})
    return cycle(c, 2.4, f)


def walk(c):
    """Bốn nhịp: sau phải, trước phải, sau trái, trước trái; đầu hạ thấp rình mồi."""
    speed, dur, stance = 1.5, 0.76, 0.62
    travel = speed * dur * stance

    def f(p):
        paws = {}
        for key, off in ((("hind", "r"), 0.0), (("fore", "r"), 0.75), (("hind", "l"), 0.5), (("fore", "l"), 0.25)):
            y, z, a = stride((p + off) % 1, travel, travel * 0.5, stance, 0.10, 52)
            paws[key] = (y, z, a, -0.025)
        s, b = wave(p, 0.05), wave(2 * p % 1, 0.1)
        return c.pose(at=(0.010 * s, 0, -0.058 + 0.007 * b), hips=(1.5 * b, 2.5 * s, 3.5 * s), spine=(0, -1.5 * s, -3 * s), chest=(-1.5 * b, -2 * s, -3 * s), neck=(-17 + 2.5 * b, 0, 2 * s), head=(13 - 2 * b, 0, 1.5 * s), jaw=4, tail=(-6 + 2 * b, 8 * wave(p, 0.2)), paws=paws)
    return cycle(c, dur, f)


def run(c):
    """Phi: hai chân sau đạp gần nhau, bay, hai chân trước đón; lưng gập rồi duỗi."""
    speed, dur, stance = 7.0, 0.44, 0.23
    travel = speed * dur * stance

    def f(p):
        paws = {}
        for key, off, front in ((("hind", "r"), 0.0, 0.44), (("hind", "l"), -0.11, 0.48), (("fore", "r"), -0.44, 0.40), (("fore", "l"), -0.57, 0.46)):
            y, z, a = stride((p + off) % 1, travel, front, stance, 0.27 if key[0] == "fore" else 0.22, 88 if key[0] == "fore" else 60)
            paws[key] = (y, z, a, -0.030)
        # bend > 0: lưng cong, chân sau thu về trước; < 0: duỗi dài.
        bend = math.cos(2 * math.pi * (p - 0.02))
        pitch = wave(p, 0.02)
        return c.pose(at=(0, 0, -0.075 + 0.035 * wave(p, 0.10)), hips=(13 * bend - 5 * pitch, 0, 1.5 * pitch), spine=(-13 * bend, 0, 0), chest=(-11 * bend + 1, 0, 0), neck=(-20 + 8 * bend + 3 * pitch, 0, 0), head=(17 + 2 * bend, 0, 0), jaw=11,
                      tail=(24 - 12 * bend, 5 * pitch), paws=paws)
    return cycle(c, dur, f)


def act(c, duration, table):
    """Clip một lần từ bảng khoá: at, hips, spine, chest, neck, head, jaw, tail, và bốn bàn chân hr hl fr fl."""
    rest = {"at": (0, 0, -0.022), "hips": (0, 0, 0), "spine": (0, 0, 0), "chest": (0, 0, 0), "neck": (-6, 0, 0), "head": (2, 0, 0), "jaw": (3,), "tail": (2, 0), "hr": (-0.05, 0, 0), "hl": (0.03, 0, 0), "fr": (0.03, 0, 0), "fl": (-0.02, 0, 0)}
    keys = {n: [(k[0], *rest[n]) if len(k) == 2 and k[1] is None else k for k in table.get(n, [(0, None), (1, None)])] for n in rest}

    def f(t):
        k = tracks(keys, t)
        paws = {(leg, s): tuple(k[a + s]) for leg, a in (("hind", "h"), ("fore", "f")) for s in "rl"}
        return c.pose(**{n: k[n] for n in ("at", "hips", "spine", "chest", "neck", "head", "tail")}, jaw=k["jaw"][0], paws=paws)
    return once(duration, f)


def attack(c):
    """Thu mình rồi phóng cổ tới, hàm sập ở 0,32 s (t = 0,457), giật đầu xé rồi lùi về."""
    return act(c, 0.70, {
        "at": [(0, None), (0.20, 0, -0.13, -0.12), (0.30, 0, -0.10, -0.12), (0.457, 0, 0.30, -0.03), (0.60, 0, 0.27, -0.07), (0.82, 0, 0.06, -0.05), (1, None)], "hips": [(0, None), (0.22, 5, 0, 0), (0.44, 12, 0, 0), (0.62, -2, 0, 0), (1, None)],
        "chest": [(0, None), (0.24, -10, 0, 0), (0.42, 9, 0, 0), (0.60, -9, 0, 0), (1, None)], "neck": [(0, None), (0.24, 16, 0, 0), (0.40, -12, 0, 0), (0.457, -22, 0, 0), (0.56, -26, 0, 14), (0.66, -24, 0, -14), (1, None)],
        "head": [(0, None), (0.24, -10, 0, 0), (0.38, 20, 0, 0), (0.457, 6, 0, 0), (0.56, -2, 0, 12), (0.66, 0, 0, -12), (1, None)], "jaw": [(0, None), (0.20, 14), (0.38, 46), (0.43, 44), (0.457, 3), (0.70, 4), (1, None)], "tail": [(0, None), (0.25, 22, 0), (0.5, 34, 0), (1, None)],
        "fr": [(0, None), (0.28, 0.03, 0, 0), (0.38, 0.22, 0.14, -30), (0.47, 0.44, 0, 0), (0.68, 0.44, 0, 0), (0.82, 0.22, 0.08, -26), (0.94, 0.03, 0, 0), (1, None)], "fl": [(0, None), (0.30, -0.02, 0, 0), (0.42, 0.16, 0.12, -30), (0.51, 0.34, 0, 0), (0.74, 0.34, 0, 0), (0.88, 0.12, 0.07, -26), (1, None)],
        "hr": [(0, None), (0.46, -0.05, 0.0, -20), (0.66, -0.05, 0.0, -14), (1, None)], "hl": [(0, None), (0.46, 0.03, 0.0, -14), (0.66, 0.03, 0, -8), (1, None)]})


def hurt(c):
    return act(c, 0.36, {"at": [(0, None), (0.28, -0.05, -0.12, -0.08), (0.6, -0.02, -0.07, -0.07), (1, None)], "hips": [(0, None), (0.28, -4, 6, -10), (1, None)], "chest": [(0, None), (0.28, 4, 8, 14), (0.6, 0, 2, 5), (1, None)],
                         "neck": [(0, None), (0.25, 14, 0, 22), (0.6, -10, 0, 6), (1, None)], "head": [(0, None), (0.25, -20, 12, 16), (1, None)], "jaw": [(0, None), (0.25, 26), (0.7, 8), (1, None)], "tail": [(0, None), (0.3, -24, 12), (1, None)],
                         "fr": [(0, None), (0.25, -0.06, 0.07, -20), (0.5, -0.08, 0, 0), (0.8, 0, 0.03, -8), (1, None)]})


def howl(c):
    """Tru: hạ thấp lấy hơi, ngửa cổ lên trời, ngân, rồi hạ đầu."""
    return act(c, 2.40, {"at": [(0, None), (0.14, 0, -0.02, -0.07), (0.32, 0, -0.03, -0.080), (0.75, 0, -0.03, -0.076), (1, None)], "hips": [(0, None), (0.14, -4, 0, 0), (0.32, 6, 0, 0), (0.76, 6, 0, 0), (1, None)], "chest": [(0, None), (0.14, -5, 0, 0), (0.32, 2, 0, 0), (0.76, 2, 0, 0), (1, None)],
                         "neck": [(0, None), (0.13, -30, 0, 0), (0.32, 40, 0, 0), (0.50, 43, 0, 3), (0.66, 41, 0, -3), (0.76, 39, 0, 0), (0.92, -10, 0, 0), (1, None)], "head": [(0, None), (0.13, -6, 0, 0), (0.32, 24, 0, 0), (0.55, 27, 0, 0), (0.76, 24, 0, 0), (0.92, 0, 0, 0), (1, None)],
                         "jaw": [(0, None), (0.14, 2), (0.34, 25), (0.50, 21), (0.64, 26), (0.74, 18), (0.82, 4), (1, None)], "tail": [(0, None), (0.34, -14, 0), (0.55, -14, 6), (0.76, -12, -4), (1, None)]})


def death(c):
    """Chân trước khuỵu, cả thân đổ nghiêng sang phải, chân duỗi ra và đầu đặt xuống đất."""
    tr = {"roll": [(0, 0), (0.18, -6), (0.36, 16), (0.56, 80), (0.64, 86), (0.72, 84), (1, 86)], "pitch": [(0, 0), (0.20, -5), (0.38, -4), (0.58, 0), (1, 0)], "h": [(0, 0, 0.758), (0.20, 0.05, 0.62), (0.38, 0.06, 0.48), (1, 0.05, 0.3)],
          "neck": [(0, -6, 0), (0.12, 22, 14), (0.36, -30, 0), (0.60, 6, -10), (1, -4, 0)], "head": [(0, 2), (0.12, -14), (0.40, -10), (1, 4)], "jaw": [(0, 3), (0.12, 28), (0.40, 10), (1, 14)], "tail": [(0, 2), (0.3, -20), (0.7, 10), (1, 4)],
          "fold": [(0, 0, 0), (0.20, 30, 20), (0.38, 46, 42), (0.60, 16, 20), (0.72, 4, 10), (1, 6, 8)]}

    def f(t):
        k = tracks(tr, t)
        p = {"hips": euler(x=k["pitch"][0], y=k["roll"][0]), "spine": euler(z=3 * ease(0.5, 0.8, t)), "chest": euler(z=5 * ease(0.5, 0.8, t)), "neck": euler(x=k["neck"][0], z=k["neck"][1]), "head": euler(x=k["head"][0]), "jaw": euler(x=-k["jaw"][0]),
             "tail_1": euler(x=-k["tail"][0]), "tail_2": euler(x=-k["tail"][0]), "hips_pos": np.array((0, c.rig.head["hips"][1] + k["h"][0], k["h"][1]))}
        for i, leg in enumerate(("fore", "hind")):
            a = k["fold"][i]
            for s, q in (("r", 1.0), ("l", 0.75)):
                sgn = 1 if leg == "hind" else -1
                p[f"{leg}_upper_{s}"], p[f"{leg}_lower_{s}"], p[f"{leg}_foot_{s}"] = euler(x=sgn * a * q), euler(x=-sgn * 1.9 * a * q), euler(x=sgn * a * q)
        # Khung đầu trùng thế đứng, sau đó hạ sát đất theo lưới.
        w = ease(0.0, 0.10, t)
        low = c.rig.lowest(p)
        p["hips_pos"][2] -= low * w if low > 0 else low
        return p
    return once(1.40, f)


CLIPS = {"idle": idle, "walk": walk, "run": run, "attack": attack, "hurt": hurt, "howl": howl, "death": death}
LOOPS = ("idle", "walk", "run")
