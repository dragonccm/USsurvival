"""Màu lông của các loài trong beasts.py. main/light/dark = (chỗ tối, chỗ sáng); MARKS thêm vệt theo vị trí trên thân."""
import numpy as np
import lib_tex as T

SPOT = {} # beasts.py ghi vị trí riêng của loài đang vẽ
GREY = ((0.5, 0.5, 0.5), (0.5, 0.5, 0.5))


def coat(main, light, dark, hoof=(0.10, 0.08, 0.08), nose=(0.07, 0.055, 0.06), horn=GREY):
    return {"main": main, "light": light, "dark": dark, "hoof": hoof, "nose": nose, "horn": horn}


COAT = {
    "boar": coat(((0.13, 0.075, 0.055), (0.45, 0.285, 0.185)), ((0.34, 0.24, 0.17), (0.62, 0.48, 0.35)), ((0.05, 0.035, 0.04), (0.14, 0.09, 0.08)), nose=(0.26, 0.16, 0.15)),
    "boarlet": coat(((0.42, 0.235, 0.10), (0.70, 0.43, 0.20)), ((0.66, 0.47, 0.26), (0.88, 0.70, 0.45)), ((0.17, 0.09, 0.05), (0.32, 0.18, 0.10)), nose=(0.36, 0.20, 0.17)),
    "bear": coat(((0.17, 0.085, 0.045), (0.50, 0.29, 0.15)), ((0.44, 0.29, 0.165), (0.74, 0.55, 0.34)), ((0.07, 0.04, 0.03), (0.18, 0.10, 0.07))),
    "hare": coat(((0.36, 0.25, 0.155), (0.71, 0.56, 0.38)), ((0.78, 0.73, 0.66), (0.98, 0.96, 0.91)), ((0.09, 0.065, 0.06), (0.24, 0.17, 0.13)), nose=(0.45, 0.25, 0.24)),
    "moose": coat(((0.105, 0.062, 0.048), (0.31, 0.19, 0.125)), ((0.36, 0.28, 0.225), (0.62, 0.52, 0.42)), ((0.055, 0.035, 0.035), (0.15, 0.09, 0.075)), horn=((0.36, 0.25, 0.16), (0.90, 0.80, 0.60))),
    "reindeer": coat(((0.27, 0.20, 0.17), (0.54, 0.44, 0.37)), ((0.74, 0.70, 0.66), (0.98, 0.96, 0.93)), ((0.11, 0.08, 0.075), (0.26, 0.19, 0.165)), nose=(0.20, 0.14, 0.14), horn=((0.34, 0.23, 0.16), (0.92, 0.84, 0.68))),
    "goat": coat(((0.62, 0.58, 0.55), (0.96, 0.94, 0.90)), ((0.80, 0.78, 0.75), (1.0, 0.99, 0.96)), ((0.17, 0.12, 0.11), (0.40, 0.29, 0.23)), nose=(0.22, 0.15, 0.15), horn=((0.20, 0.16, 0.15), (0.62, 0.53, 0.42))),
    "gazelle": coat(((0.60, 0.335, 0.135), (0.93, 0.62, 0.31)), ((0.86, 0.80, 0.72), (1.0, 0.98, 0.93)), ((0.12, 0.07, 0.055), (0.26, 0.15, 0.10)), horn=((0.13, 0.10, 0.10), (0.36, 0.29, 0.25))),
    "camel": coat(((0.50, 0.315, 0.155), (0.84, 0.62, 0.37)), ((0.72, 0.55, 0.36), (0.96, 0.83, 0.61)), ((0.25, 0.14, 0.075), (0.46, 0.28, 0.15)), hoof=(0.30, 0.20, 0.14), nose=(0.20, 0.13, 0.11)),
    "sand_fox": coat(((0.74, 0.50, 0.28), (0.99, 0.80, 0.53)), ((0.90, 0.84, 0.75), (1.0, 0.99, 0.95)), ((0.36, 0.20, 0.12), (0.60, 0.37, 0.22))),
    "otter": coat(((0.125, 0.075, 0.058), (0.40, 0.255, 0.175)), ((0.54, 0.44, 0.36), (0.86, 0.77, 0.66)), ((0.07, 0.045, 0.045), (0.18, 0.11, 0.09))),
    "horse": coat(((0.055, 0.115, 0.135), (0.13, 0.32, 0.345)), ((0.16, 0.42, 0.42), (0.38, 0.74, 0.68)), ((0.022, 0.045, 0.065), (0.06, 0.13, 0.16)), hoof=(0.03, 0.05, 0.06), nose=(0.03, 0.06, 0.07)),
    "squirrel": coat(((0.50, 0.17, 0.045), (0.93, 0.43, 0.12)), ((0.80, 0.70, 0.56), (1.0, 0.95, 0.84)), ((0.22, 0.07, 0.035), (0.42, 0.16, 0.07))),
}

# Gộp vùng màu của bản gốc: loài mới tự quyết chỗ nào sáng, chỗ nào sẫm bằng MARKS.
REMAP = {"boar": {"light": "main"}, "boarlet": {"light": "main"}, "bear": {"light": "main", "dark": "main", "hoof": "nose"}, "hare": {"dark": "main", "light": "main", "hoof": "light"}, "moose": {"light": "main", "dark": "main"},
         "reindeer": {"dark": "main"}, "goat": {"light": "main", "dark": "main"}, "gazelle": {"dark": "main"}, "camel": {"light": "main", "dark": "main"}, "sand_fox": {"dark": "main"},
         "otter": {"light": "main", "dark": "main"}, "horse": {"light": "main", "dark": "main"}, "squirrel": {"dark": "main", "light": "main"}}
# Màu bờm, râu khi khác lông thân.
TUFT = {"boar": ((0.06, 0.04, 0.045), (0.30, 0.20, 0.15)), "moose": ((0.07, 0.045, 0.04), (0.26, 0.16, 0.11)), "reindeer": ((0.72, 0.68, 0.64), (1.0, 0.98, 0.95)),
        "goat": ((0.74, 0.70, 0.66), (1.0, 0.98, 0.94)), "camel": ((0.30, 0.17, 0.09), (0.62, 0.41, 0.22)), "horse": ((0.02, 0.10, 0.11), (0.20, 0.62, 0.55))}
TUFT_GLOW = {"horse": (0.10, 0.75, 0.62)}
GLOW_EYES = {"wolf": (1.0, 0.62, 0.12), "horse": (0.45, 1.0, 0.85)}
EYES = {"bear": (0.05, 0.03, 0.02), "goat": (0.62, 0.42, 0.10)}


def below(z, at, soft):
    return 1 - T.step(at - soft, at + soft, z)


def boar(x, y, z, n, s, w, p):
    top = T.step(0.35, 0.9, n[..., 2])
    ridge = top * (1 - T.step(0.02, 0.11, np.abs(x) + (w - 0.5) * 0.08))
    legs = below(z, s * 0.34, s * 0.12)
    cheek = T.step(0.45, 0.60, y / s) * T.step(0.0, 0.4, -n[..., 2] + 0.2)
    return cheek * 0.45, np.clip(ridge * 0.9 + legs * 0.8, 0, 1), 1 + 0.12 * (w - 0.5)


def boarlet(x, y, z, n, s, w, p):
    # Sọc dưa dọc thân: dấu hiệu heo con.
    a = np.arctan2(x, z - s * 0.52)
    band = np.cos(a * 9.0 + (w - 0.5) * 0.9)
    trunk = T.step(-0.72, -0.52, y / s) * (1 - T.step(0.35, 0.5, y / s)) * T.step(s * 0.36, s * 0.46, z)
    return T.step(0.15, 0.5, band) * trunk, T.step(0.15, 0.5, -band) * trunk * 0.8 + below(z, s * 0.22, s * 0.08) * 0.6, 1.0


def bear(x, y, z, n, s, w, p):
    snout = T.step(0.99, 1.06, y / s + 0.18 * (w - 0.5)) if False else T.step(p[..., 1].max() - 0.17, p[..., 1].max() - 0.10, y + (w - 0.5) * 0.05)
    hump = T.step(0.3, 0.8, n[..., 2]) * T.step(s * 0.78, s * 0.95, z)
    legs = below(z, s * 0.36, s * 0.16)
    return np.clip(snout * 0.95 + hump * 0.42 * T.step(0.35, 0.65, w), 0, 1), legs * 0.75, 1.0


def hare(x, y, z, n, s, w, p):
    head = T.step(p[..., 1].max() - 0.13, p[..., 1].max() - 0.10, y)
    belly = T.step(0.15, 0.55, -n[..., 2] + (w - 0.5) * 0.3) * (1 - head * 0.4)
    tail = 1 - T.step(0.024, 0.036, np.linalg.norm(p - SPOT["tail"], axis=-1))
    tips = T.step(s * 0.92, s * 0.955, z)
    feet = below(z, s * 0.10, s * 0.05)
    return np.clip(belly + tail + feet * 0.7, 0, 1), np.clip(tips + 0.55 * T.step(0.55, 0.8, w) * T.step(0.2, 0.8, n[..., 2]), 0, 1), 1.0


def moose(x, y, z, n, s, w, p):
    legs = below(z, s * 0.36, s * 0.05)
    nose = T.step(p[..., 1].max() - 0.30, p[..., 1].max() - 0.12, y)
    back = T.step(0.4, 0.9, n[..., 2]) * T.step(s * 0.62, s * 0.72, z)
    return np.clip(legs * 0.95 + nose * 0.35, 0, 1), np.clip(T.step(0.2, 0.8, -n[..., 2]) * 0.7, 0, 1) * (1 - legs), 1 + 0.35 * back


def reindeer(x, y, z, n, s, w, p):
    neck = T.step(s * 0.20, s * 0.33, y + (w - 0.5) * 0.25) * (1 - T.step(s * 0.56, s * 0.62, y))
    socks = below(z, 0.10, 0.04)
    rump = 1 - T.step(-0.62 * s, -0.52 * s, y + (w - 0.5) * 0.1)
    legs = below(z, s * 0.36, s * 0.1)
    return np.clip(neck + socks + rump * 0.8 + T.step(0.2, 0.7, -n[..., 2]) * 0.8 * (1 - legs), 0, 1), legs * 0.8, 1.0


def goat(x, y, z, n, s, w, p):
    legs = below(z, s * 0.30, s * 0.06)
    stripe = T.step(0.4, 0.8, n[..., 2]) * (1 - T.step(0.015, 0.05, np.abs(x) + (w - 0.5) * 0.05))
    face = T.step(p[..., 1].max() - 0.15, p[..., 1].max() - 0.05, y) * (1 - T.step(0.02, 0.05, np.abs(x)))
    saddle = T.step(0.56, 0.66, w) * T.step(s * 0.42, s * 0.5, z) * 0.75
    return 0 * x, np.clip(legs * 0.9 + stripe + face * 0.8 + saddle, 0, 1), np.stack([1 + 0 * w, 0.985 - 0.03 * w, 0.95 - 0.08 * w], -1)


def gazelle(x, y, z, n, s, w, p):
    zz = z / s + (w - 0.5) * 0.02
    trunk = T.step(-0.60, -0.45, y / s) * (1 - T.step(0.34, 0.42, y / s))
    band = T.step(0.475, 0.49, zz) * (1 - T.step(0.545, 0.56, zz)) * trunk
    under = below(zz, 0.475, 0.012) * trunk * T.step(0.34, 0.40, zz)
    rump = 1 - T.step(-0.62, -0.56, y / s)
    cheek = np.exp(-((np.abs(x) - 0.03) / 0.012) ** 2) * T.step(p[..., 1].max() - 0.17, p[..., 1].max() - 0.13, y) * (1 - T.step(p[..., 1].max() - 0.05, p[..., 1].max() - 0.03, y))
    return np.clip(under + rump * 0.9, 0, 1), np.clip(band * 1.1 + cheek * 0.8, 0, 1), 1.0


def camel(x, y, z, n, s, w, p):
    hump = T.step(s * 0.80, s * 0.92, z) * (1 - T.step(0.35, 0.5, y))
    legs = below(z, s * 0.42, s * 0.08)
    throat = T.step(0.55, 0.70, y) * T.step(0.0, 0.6, -n[..., 2] + 0.1)
    return legs * 0.55, np.clip(hump * 0.55 + throat * 0.7 + 0.25 * T.step(0.6, 0.8, w), 0, 1), 1 + 0.10 * T.step(0.2, 0.9, n[..., 2])


def sand_fox(x, y, z, n, s, w, p):
    tail = 1 - T.step(p[..., 1].min() + 0.03, p[..., 1].min() + 0.07, y)
    legs = below(z, s * 0.22, s * 0.08)
    return legs * 0.9, tail * 0.95, 1.0


def otter(x, y, z, n, s, w, p):
    front = T.step(0.18, 0.26, y + (w - 0.5) * 0.1)
    belly = T.step(-0.05, 0.45, -n[..., 2] + (w - 0.5) * 0.3)
    return np.clip(belly * (0.55 + 0.45 * front) + T.step(p[..., 1].max() - 0.05, p[..., 1].max() - 0.02, y) * 0.5, 0, 1), below(z, 0.07, 0.03) * 0.6, 1 + 0.30 * T.step(0.3, 0.9, n[..., 2]) * T.step(0.5, 0.75, w)


def horse(x, y, z, n, s, w, p):
    # Da ngựa nước: vân nước xanh loang trên nền gần đen.
    ripple = np.abs(T.fbm(p * [1, 1, 1.6], 5.0, 3, 91) - 0.5)
    line = 1 - T.step(0.012, 0.045, ripple)
    legs = below(z, s * 0.30, s * 0.12)
    return np.clip(line * 0.8, 0, 1) * (1 - legs * 0.5), legs * 0.9, 1.0


def squirrel(x, y, z, n, s, w, p):
    front = T.step(-0.02, 0.03, y)
    belly = T.step(0.05, 0.5, -n[..., 2]) * T.step(-0.10, -0.04, y)
    tuft = T.step(s * 0.0, 1, 0 * z)
    return np.clip(belly, 0, 1), 0 * x + 0.35 * T.step(0.62, 0.85, w), 1 + 0.12 * T.step(0.2, 0.9, n[..., 2]) + tuft * 0


MARKS = {k: globals()[k] for k in REMAP}
