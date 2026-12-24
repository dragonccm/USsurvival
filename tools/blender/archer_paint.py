"""Atlas của cung thủ xương: xương ố vàng nứt nẻ, sọ, da mục, sắt gỉ, gỗ cung."""
import math
import numpy as np
import lib_scene as S
import lib_tex as T
from draugr_paint import eyes, rust
from lib_paint import Atlas, leather, tone

SKULL, BONE = (0, .5, 1, 1), (0, 0, 1, .5)                       # surface "bone"
HELM, HIDE, STRIP, BOW = (0, .5, .5, 1), (.5, .5, 1, 1), (0, 0, .72, .5), (.75, 0, 1, .5)   # surface "gear"


def bone(u, v, w, h, seed):
    """Xương già: loang trà, đốm rêu, vết nứt dọc mảnh."""
    a, b = T.fbm_tile(w, h, 8, 8, 4, seed), T.fbm_tile(w, h, 4, 4, 4, seed + 1)
    c = T.ramp(a, [(0.2, (0.36, 0.315, 0.225)), (0.55, (0.60, 0.555, 0.430)), (0.9, (0.78, 0.74, 0.61))])
    c = T.mix(c, (0.285, 0.215, 0.130), T.step(0.52, 0.74, b) * 0.75)
    crack = np.abs(T.fbm_tile(w, h, 9, 3, 3, seed + 4) - 0.5) < 0.012
    return tone(c, 1 - 0.6 * crack), a * 1.4 - crack * 2, 0.62 + 0.25 * b, np.zeros((h, w))


def paint_skull(u, v, w, h):
    """u = 0.5 là chính diện: hốc mắt, hốc mũi, răng, đường khớp sọ."""
    c, k, r, m = bone(u, v, w, h, 3)
    x, z = (u - 0.5) * 2 * math.pi * 0.076, 1.606 + v * 0.236
    ex, ez = np.abs(x) - 0.031, z - 1.691
    eye = (ex / 0.0185) ** 2 + (ez / 0.0165) ** 2
    dark = 1 - T.step(0.7, 1.15, eye)
    nose = 1 - T.step(0.7, 1.2, (np.abs(x) / (0.011 * np.clip((1.668 - z) / 0.02, 0.05, 1))) ** 2 + ((z - 1.656) / 0.013) ** 2)
    c = T.mix(c, (0.035, 0.030, 0.035), np.maximum(dark, nose) * 0.96)
    tooth = (np.abs(z - 1.619) < 0.011) & (np.abs(x) < 0.042)
    gap = tooth & (np.abs(((x * 110) % 1) - 0.5) > 0.36)
    c = np.where(tooth[..., None], T.mix(c, (0.74, 0.68, 0.50), 0.5), c)
    c = tone(c, (1 - 0.8 * gap) * (1 - 0.6 * (np.abs(z - 1.6315) < 0.0022) * (np.abs(x) < 0.042)))
    cheek = np.exp(-((np.abs(x) - 0.052) ** 2 / 0.00022 + (z - 1.640) ** 2 / 0.00022))
    return tone(c, 1 - 0.65 * cheek), k - dark * 2, r, m


def paint_strip(u, v, w, h):
    c, k, r, m = leather(u, v, w, h, 21, (0.225, 0.150, 0.100))
    slit = np.abs(((u * 12) % 1) - 0.5) > 0.44
    belt = v > 0.84
    stud = np.hypot(((u * 14) % 1 - 0.5) * 0.9, (v - 0.92) * 9) < 0.26
    c = tone(c, (1 - 0.6 * (slit & ~belt)) * (0.75 + 0.35 * v))
    return np.where(stud[..., None], np.array((0.42, 0.34, 0.20)), c), k + belt + stud, r, m


def paint_hide(u, v, w, h):
    c, k, r, m = leather(u, v, w, h, 31, (0.275, 0.180, 0.115))
    seam = (np.abs(((v * 4) % 1) - 0.5) < 0.05)
    return tone(c, 1 - 0.55 * seam), k - seam, r, m


def paint_helm(u, v, w, h):
    c, k, r, m = rust(w, h, 41)
    band = (v < 0.26) | (np.abs((u * 4) % 1 - 0.5) > 0.45)
    crack = np.abs(u - 0.36 - 0.06 * np.sin(v * 15)) < 0.014
    return tone(c, (1 - 0.25 * band) * (1 - 0.85 * crack)), k + band - crack * 3, r, m


def paint_bow(u, v, w, h):
    g = T.fbm_tile(w, h, 5, 14, 4, 51)
    wrap = np.abs(v - 0.5) < 0.085
    turn = T.step(0, 0.3, (v * 34 + u) % 1)
    c = T.ramp(g, [(0.2, (0.155, 0.095, 0.055)), (0.8, (0.40, 0.265, 0.150))])
    c = np.where(wrap[..., None], tone((0.24, 0.155, 0.10), 0.45 + 0.6 * turn), c)
    c = np.where((v > 0.985)[..., None], np.array((0.55, 0.50, 0.40)), c)
    return c, g + wrap * turn * 2, np.full((h, w), 0.75), np.zeros((h, w))


def materials():
    out = {}
    for name, cells in (("bone", ((SKULL, paint_skull), (BONE, lambda u, v, w, h: bone(u, v, w, h, 11)))),
                        ("gear", ((HELM, paint_helm), (HIDE, paint_hide), (STRIP, paint_strip), (BOW, paint_bow)))):
        a = Atlas()
        for rect, fn in cells:
            a.put(rect, fn)
        alb, nor, orm = a.maps()
        out[name] = S.material(name, alb, normal=nor, orm=orm, prefix="archer_" + name)
    out["eyes"] = eyes((0.40, 0.85, 1.0), 4.0)
    return out
