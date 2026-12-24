"""Hai atlas 256x256 của draugr: da chết, giáp gỉ, vải mục; và sắt, gỗ, tấm choàng."""
import math
import numpy as np
import lib_scene as S
import lib_tex as T
from lib_paint import Atlas, cloth, dead_skin, rusted_mail, tone

HEAD, TORSO, SKIRT = (0, .5, .5, 1), (.5, .5, 1, 1), (.5, .25, 1, .5)
LEG, ARM, FEET, HAND, HAIR = (0, 0, .25, .5), (.25, .125, .5, .5), (.5, 0, .75, .25), (.25, 0, .5, .125), (.75, 0, 1, .25)
RAG, HELM, BLADE, WOOD = (0, .5, 1, 1), (0, 0, .5, .5), (.5, 0, .75, .5), (.75, 0, 1, .5)
WOOL = (0.215, 0.215, 0.180)


def paint_torso(u, v, w, h):
    """Áo xích mục: chỗ rách lộ bụng trương, xương sườn hằn."""
    c, k, r, m, hole = rusted_mail(u, v, w, h, 5, 0.42)
    s, sk, sr, sm = dead_skin(u, v, w, h, 11)
    ribs = np.abs(((v * 9 + 0.6 * np.abs(u - 0.5)) % 1) - 0.5) * 2 * T.step(0.45, 0.6, v)
    s = tone(s, 1 - 0.40 * ribs)
    belly = np.hypot((u - 0.52) * 2.6, (v - 0.34) * 2.3) + 0.35 * (T.fbm_tile(w, h, 8, 8, 3, 21) - 0.5) < 0.42
    bare = hole | belly
    rim = T.dilate(bare[..., None].astype(float), bare, 2)[..., 0] > 0.9
    out = np.where(bare[..., None], tone(s, 0.92), np.where((rim & ~bare)[..., None], tone(c, 0.45), c))
    return out, np.where(bare, sk, k + 1.5), np.where(bare, sr, r), np.where(bare, sm, m)


def paint_skirt(u, v, w, h):
    c, k = cloth(w, h, WOOL, 23, 0.14)
    rot_ = T.step(0.50, 0.70, T.fbm_tile(w, h, 7, 5, 4, 27) + 0.25 * (1 - v))
    c = T.mix(c, (0.085, 0.080, 0.065), rot_ * 0.8)
    mc, mk, mr, mm, hole = rusted_mail(u, v, w, h, 29, 0.35)
    on = (v > 0.72 + 0.10 * np.sin(u * 23) + 0.05 * np.sin(u * 57)) & ~hole
    belt = (np.abs(v - 0.90) < 0.055)
    c = np.where(on[..., None], mc, c)
    c = np.where(belt[..., None], tone((0.185, 0.115, 0.075), 0.7 + 0.6 * T.fbm_tile(w, h, 12, 4, 3, 31)), c)
    return c, np.where(on, mk + 1.5, k), np.where(on, mr, 0.95), np.where(on & ~belt, mm, 0)


def paint_arm(u, v, w, h):
    c, k, r, m = dead_skin(u, v, w, h, 41)
    mc, mk, mr, mm, _ = rusted_mail(u, v, w, h, 43)
    edge = 0.26 + 0.07 * np.sin(u * 19) + 0.04 * np.sin(u * 44)
    on = v < edge
    wrap = (v > 0.70) & (v < 0.93) & (T.fbm_tile(w, h, 6, 5, 3, 45) > 0.36)
    bc, bk = cloth(w, h, (0.31, 0.275, 0.215), 47)
    turn = T.step(0.0, 0.3, (v * 24 + u * 1.5) % 1)
    c = tone(c, 1 - 0.45 * T.step(edge + 0.06, edge, v))
    c = np.where(on[..., None], mc, np.where(wrap[..., None], tone(bc, 0.45 + 0.55 * turn), c))
    return c, np.where(on, mk + 1.5, np.where(wrap, turn * 1.5 + 0.8, k)), np.where(on, mr, np.where(wrap, 0.95, r)), np.where(on, mm, 0)


def paint_leg(u, v, w, h):
    """v = 1 ở háng: quần mục tới gối, dưới là da khô với giẻ quấn."""
    s, sk, sr, sm = dead_skin(u, v, w, h, 51, (0.335, 0.40, 0.425))
    c, k = cloth(w, h, (0.150, 0.135, 0.115), 53, 0.14)
    on = v > 0.52 + 0.06 * np.sin(u * 21) + 0.04 * np.sin(u * 47)
    band = (v * 17 + np.abs(u - 0.5) * 1.8) % 1
    wrap = (v < 0.33) & (T.fbm_tile(w, h, 5, 6, 3, 55) > 0.40)
    bc = tone((0.285, 0.25, 0.195), 0.35 + 0.6 * T.step(0, 0.25, band))
    out = np.where(on[..., None], c, np.where(wrap[..., None], bc, s))
    return out, np.where(on, k + 1, np.where(wrap, band * 1.5 + .6, sk)), np.where(on | wrap, 0.95, sr), sm


def paint_feet(u, v, w, h):
    c, k, r, m = dead_skin(u, v, w, h, 61, (0.28, 0.33, 0.35))
    toe = (np.abs(((u * 7) % 1) - 0.5) > 0.40) & (v < 0.5)
    mud = T.fbm_tile(w, h, 6, 6, 4, 63)
    return T.mix(tone(c, 1 - 0.5 * toe), (0.10, 0.08, 0.06), T.step(0.45, 0.65, mud) * 0.8), k - toe, r, m


def paint_hand(u, v, w, h):
    c, k, r, m = dead_skin(u, v, w, h, 71, (0.34, 0.395, 0.415))
    gap = (np.abs(((u * 6) % 1) - 0.5) > 0.38) & (v > 0.45)
    return T.mix(tone(c, 1 - 0.55 * gap), (0.06, 0.06, 0.07), T.step(0.90, 0.97, v) * 0.8), k - gap * 1.4, r, m


def paint_head(u, v, w, h):
    """Mặt: u = 0.5 là chính diện. Môi co lại lộ răng, hốc mắt tối."""
    c, k, r, m = dead_skin(u, v, w, h, 81, (0.41, 0.475, 0.49))
    x, z = (u - 0.5) * 2 * math.pi * 0.085, 1.535 + v * 0.24
    sock = np.exp(-((np.abs(x) - 0.034) ** 2 / 0.00036 + (z - 1.692) ** 2 / 0.00026))
    cheek = np.exp(-((np.abs(x) - 0.050) ** 2 / 0.0003 + (z - 1.632) ** 2 / 0.0005))
    c = tone(c, (1 - 0.92 * np.clip(sock * 1.25, 0, 1)) * (1 - 0.55 * cheek))
    mouth = (np.abs(z - 1.612) < 0.013 - 0.12 * np.abs(x)) & (np.abs(x) < 0.034)
    teeth = mouth & (np.abs(((x * 150) % 1) - 0.5) < 0.36) & (np.abs(np.abs(z - 1.612) - 0.005) < 0.0042)
    c = np.where(mouth[..., None], np.array((0.05, 0.035, 0.04)), c)
    c = np.where(teeth[..., None], np.array((0.52, 0.48, 0.36)), c)
    nose = (np.abs(x) < 0.007) & (np.abs(z - 1.650) < 0.008)
    c = tone(c, 1 - 0.7 * nose)
    scalp = T.step(0.055, 0.08, np.abs(x)) * T.step(1.60, 1.66, z)
    return T.mix(c, (0.15, 0.155, 0.145), scalp * 0.9), k - mouth * 1.5, r, m


def paint_hair(u, v, w, h):
    s = T.fbm_tile(w, h, 18, 3, 3, 91)
    t = np.clip(0.6 * s + 0.25 * np.sin((u * 8 + 0.3 * np.sin(v * 11)) * 2 * math.pi) + 0.25, 0, 1)
    c = T.ramp(t, [(0.1, (0.055, 0.060, 0.058)), (0.55, (0.185, 0.190, 0.170)), (0.95, (0.40, 0.40, 0.355))])
    return c, t * 2.2, np.full((h, w), 0.8), np.zeros((h, w))


def paint_rag(u, v, w, h):
    """Dạ mục: loang mốc, sợi tua ở gấu."""
    c, k = cloth(w, h, (0.205, 0.225, 0.220), 101, 0.16)
    b = T.fbm_tile(w, h, 9, 6, 4, 103)
    c = T.mix(c, (0.28, 0.31, 0.23), T.step(0.55, 0.72, b) * 0.6)
    c = T.mix(c, (0.065, 0.060, 0.055), T.step(0.42, 0.25, v) * T.fbm_tile(w, h, 40, 3, 2, 105))
    seam = np.abs(v - 0.80) < 0.018
    return tone(c, 1 - 0.5 * seam), k + b, np.full((h, w), 0.96), np.zeros((h, w))


def rust(w, h, seed):
    a, b = T.fbm_tile(w, h, 9, 9, 4, seed), T.fbm_tile(w, h, 5, 5, 4, seed + 1)
    k = T.step(0.36, 0.58, b)
    c = T.mix(T.ramp(a, [(0.2, (0.26, 0.275, 0.29)), (0.8, (0.50, 0.52, 0.54))]), T.ramp(a, [(0.2, (0.20, 0.105, 0.065)), (0.8, (0.46, 0.25, 0.14))]), k * 0.9)
    return c, a * 2 + k, 0.5 + 0.4 * k, 0.55 - 0.45 * k


def paint_helm(u, v, w, h):
    c, k, r, m = rust(w, h, 111)
    band = (v < 0.26) | (np.abs((u * 4) % 1 - 0.5) > 0.46)
    rivet = np.hypot(((u * 20) % 1 - 0.5) * 0.8, (v - 0.13) * 8) < 0.28
    crack = np.abs(u - 0.72 - 0.05 * np.sin(v * 17)) < 0.010
    return tone(c, (1 - 0.22 * band) * (1 + 0.5 * rivet) * (1 - 0.8 * crack)), k + band + rivet - crack * 3, r, m


def paint_blade(u, v, w, h):
    """u quấn quanh lưỡi: mép ở 0 và 0,5, rãnh thoát máu ở giữa hai mặt."""
    c, k, r, m = rust(w, h, 121)
    e = np.minimum(np.abs(u - 0.5), np.minimum(u, 1 - u)) * 4
    edge = T.step(0.30, 0.05, e)
    fuller = T.step(0.72, 0.86, e) * (v < 0.72)
    c = T.mix(c, (0.52, 0.53, 0.54), edge * 0.55 * T.fbm_tile(w, h, 6, 14, 3, 123))
    return tone(c, 1 - 0.40 * fuller), k - fuller * 2, r, m


def paint_wood(u, v, w, h):
    g = T.fbm_tile(w, h, 6, 16, 3, 131)
    turn = T.step(0, 0.3, (v * 12 + u) % 1)
    return tone((0.17, 0.12, 0.085), (0.5 + 0.7 * g) * (0.5 + 0.5 * turn)), turn * 2 + g, np.full((h, w), 0.85), np.zeros((h, w))


def eyes(color=(0.35, 0.78, 1.0), strength=5.0):
    """Mắt phát sáng lạnh, tâm trắng hơn viền."""
    glow = np.ones((16, 16, 3)) * np.array(color)
    return S.material("eyes", glow, emission=glow, emission_strength=strength, prefix="eyes", roughness=0.4)


def materials():
    out = {}
    for name, cells in (("body", ((HEAD, paint_head), (TORSO, paint_torso), (SKIRT, paint_skirt), (LEG, paint_leg), (ARM, paint_arm), (FEET, paint_feet), (HAND, paint_hand), (HAIR, paint_hair))),
                        ("gear", ((RAG, paint_rag), (HELM, paint_helm), (BLADE, paint_blade), (WOOD, paint_wood)))):
        a = Atlas()
        for rect, fn in cells:
            a.put(rect, fn)
        alb, nor, orm = a.maps()
        out[name] = S.material(name, alb, normal=nor, orm=orm, prefix="draugr_" + name)
    out["eyes"] = eyes()
    return out
