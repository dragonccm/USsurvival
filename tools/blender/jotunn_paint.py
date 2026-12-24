"""Chất liệu Hrímnir: da băng xanh thẫm có mạch rune sáng, lông gấu trắng, xương ngà, băng trong."""
import math
import numpy as np
import lib_carve as C
import lib_scene as S
import lib_tex as T
from lib_paint import Atlas, fur, leather, tone

HEAD, TORSO, HAIR = (0, .5, .375, 1), (.375, .375, 1, 1), (.75, 0, 1, .375)
LEG, ARM, FEET, HAND = (0, 0, .25, .5), (.25, 0, .5, .375), (.5, 0, .75, .25), (.5, .25, .75, .375)
FUR, PELT, BONE, STRAP, ICE = (0, .5, .5, 1), (.5, .5, 1, 1), (0, 0, .25, .5), (.25, 0, .5, .25), (.5, 0, 1, .5)
RUNE = np.array((0.30, 0.85, 1.0))
SKIN = [(0.15, (0.055, 0.115, 0.215)), (0.45, (0.130, 0.255, 0.400)), (0.75, (0.235, 0.420, 0.560)), (1.0, (0.480, 0.690, 0.780))]


def frost_skin(u, v, w, h, seed, crack=1.0):
    """Da xanh đêm, sương muối bám chỗ lồi, vết nứt phát sáng."""
    a, b = T.fbm_tile(w, h, 9, 9, 5, seed), T.fbm_tile(w, h, 4, 4, 4, seed + 3)
    c = T.ramp(np.clip(a * 0.75 + b * 0.35 - 0.05, 0, 1), SKIN)
    rime = T.step(0.56, 0.74, T.fbm_tile(w, h, 14, 14, 4, seed + 5) * 0.6 + b * 0.45)
    c = T.mix(c, (0.62, 0.82, 0.90), rime * 0.75)
    ridge = np.abs(T.fbm_tile(w, h, 5, 5, 4, seed + 9) - 0.5)
    where = T.step(0.42, 0.60, T.fbm_tile(w, h, 3, 3, 3, seed + 11))
    line = (1 - T.step(0.004, 0.016, ridge)) * where * crack
    halo = (1 - T.step(0.0, 0.050, ridge)) * where * crack
    c = T.mix(c, (0.015, 0.045, 0.090), halo * 0.75)
    c = T.mix(c, (0.65, 0.95, 1.0), line)
    return c, a * 2 + rime - line * 3, 0.62 - 0.25 * rime, np.zeros((h, w)), np.clip(line + halo * 0.20, 0, 1)


def rune_row(u, v, y, size, n, start, aspect):
    """Hàng chữ rune lớn khắc vào da. aspect = bề ngang vùng / bề cao vùng."""
    k = np.floor(u * n)
    x, z = (u * n - k - 0.5) * aspect / n / size + 0.5, (v - y) / size
    out = np.zeros(u.shape)
    for i in range(n):
        on = (k == i) & (z > -0.1) & (z < 1.1)
        out = np.maximum(out, C.strokes(x, z, C.RUNES[(start + i * 5) % 24], 0.085) * on)
    return out


def carved(skin, mark):
    c, k, r, m, e = skin
    return T.mix(T.mix(c, (0.02, 0.05, 0.10), T.step(0.0, 0.25, mark) * 0.8), (0.65, 0.95, 1.0), T.step(0.5, 1.0, mark)), k - mark * 3, r, m, (np.clip(e + mark, 0, 1))[..., None] * RUNE


def paint_torso(u, v, w, h):
    """u = 0.5 là chính diện. Hõm ngực ở v = 0.57, khe nứt toả ra từ đó; dải rune vắt ngang bụng và lưng."""
    c, k, r, m, e = frost_skin(u, v, w, h, 5, 0.8)
    x, z = (u - 0.5) * 2.9, v - 0.57
    d, a = np.hypot(x, z), np.arctan2(z, x)
    warp = T.fbm_tile(w, h, 8, 8, 3, 21) - 0.5
    ray = np.abs(np.sin(a * 4.5 + warp * 5))
    star = (1 - T.step(0.02, 0.05 + 0.05 * d, ray * d)) * (1 - T.step(0.22, 0.46, d)) * (d > 0.09)
    pit = 1 - T.step(0.08, 0.15, d)
    chest = np.abs(((u - 0.5) * 2)) < 0.42
    fold = np.exp(-((v - 0.40 - 0.10 * np.abs(x)) / 0.014) ** 2) * chest       # nếp dưới ngực
    belly = np.exp(-((v - 0.24) / 0.010) ** 2) * (np.abs(x) < 0.45) * 0.6
    c = tone(c, (1 - 0.45 * fold) * (1 - 0.45 * belly) * (1 - 0.85 * pit))
    mark = np.maximum(star, rune_row(u, v, 0.27, 0.085, 14, 2, 2.6) * (np.abs(x) > 0.25))
    return carved((c, k, r, m, e * (1 - pit)), mark)


def paint_arm(u, v, w, h):
    s = frost_skin(u, v, w, h, 41, 0.9)
    return carved(s, rune_row(u, v, 0.26, 0.10, 4, 7, 0.62))


def paint_leg(u, v, w, h):
    s = frost_skin(u, v, w, h, 51, 0.8)
    return carved(s, rune_row(u, v, 0.60, 0.09, 4, 11, 0.62) * 0.9)


def paint_feet(u, v, w, h):
    c, k, r, m, e = frost_skin(u, v, w, h, 61, 0.3)
    toe = (np.abs(((u * 7) % 1) - 0.5) > 0.40) & (v < 0.5)
    return tone(c, 1 - 0.55 * toe), k - toe, r, m, e[..., None] * RUNE


def paint_hand(u, v, w, h):
    c, k, r, m, e = frost_skin(u, v, w, h, 71, 0.4)
    gap = (np.abs(((u * 6) % 1) - 0.5) > 0.38) & (v > 0.45)
    return tone(c, 1 - 0.6 * gap), k - gap * 1.4, r, m, e[..., None] * RUNE


def paint_head(u, v, w, h):
    c, k, r, m, e = frost_skin(u, v, w, h, 81, 0.35)
    x, z = (u - 0.5) * 2 * math.pi * 0.090, 1.535 + v * 0.28
    sock = np.exp(-((np.abs(x) - 0.036) ** 2 / 0.00042 + (z - 1.691) ** 2 / 0.00030))
    brow = np.exp(-(((z - 1.722) - 0.25 * (np.abs(x) - 0.03)) / 0.008) ** 2) * (np.abs(x) < 0.075)
    cheek = np.exp(-((np.abs(x) - 0.056) ** 2 / 0.0004 + (z - 1.640) ** 2 / 0.0006))
    mouth = (np.abs(z - 1.620 - 0.10 * np.abs(x)) < 0.007) & (np.abs(x) < 0.036)
    c = tone(c, (1 - 0.90 * np.clip(sock * 1.2, 0, 1)) * (1 - 0.45 * cheek))
    c = T.mix(c, (0.70, 0.86, 0.92), brow * 0.8)
    c = np.where(mouth[..., None], np.array((0.02, 0.03, 0.06)), c)
    # Dấu rune Isa (băng) giữa trán.
    mark = ((np.abs(x) < 0.0055) & (z > 1.735) & (z < 1.785)) * 1.0
    scar = (np.abs(x - 0.045 - (z - 1.69) * 0.4) < 0.003) & (z > 1.64) & (z < 1.76)
    return carved((c, k, r, m, e), np.maximum(mark, scar * 0.55))


def paint_hair(u, v, w, h):
    s = T.fbm_tile(w, h, 18, 3, 3, 91)
    t = np.clip(0.6 * s + 0.25 * np.sin((u * 8 + 0.3 * np.sin(v * 11)) * 2 * math.pi) + 0.25, 0, 1)
    c = T.ramp(t, [(0.1, (0.13, 0.22, 0.33)), (0.55, (0.38, 0.54, 0.66)), (0.95, (0.80, 0.92, 0.97))])
    return T.mix(c, (0.85, 0.96, 1.0), T.step(0.4, 0.0, v) * 0.5), t * 2.2, np.full((h, w), 0.7), np.zeros((h, w))


def paint_fur(u, v, w, h):
    c, k, r, m = fur(u, 1 - v, w, h, 101, [(0.1, (0.22, 0.27, 0.36)), (0.45, (0.55, 0.61, 0.68)), (0.9, (0.93, 0.95, 0.96))], 40, 7)
    return T.mix(c, (0.62, 0.86, 1.0), T.step(0.22, 0.0, v) * 0.7), k, r, m


def paint_pelt(u, v, w, h):
    c, k, r, m = fur(u, 1 - v, w, h, 111, [(0.1, (0.085, 0.060, 0.055)), (0.5, (0.27, 0.185, 0.135)), (0.95, (0.56, 0.43, 0.32))], 34, 7)
    return T.mix(c, (0.68, 0.84, 0.94), T.step(0.20, 0.0, v) * 0.75), k, r, m


def paint_bone(u, v, w, h):
    g, b = T.fbm_tile(w, h, 8, 20, 4, 121), T.fbm_tile(w, h, 4, 5, 3, 123)
    c = T.ramp(np.clip(g * 0.8 + b * 0.3, 0, 1), [(0.2, (0.30, 0.245, 0.195)), (0.55, (0.66, 0.59, 0.47)), (0.9, (0.90, 0.86, 0.74))])
    crack = (1 - T.step(0.0, 0.03, np.abs(b - 0.5))) * 0.7
    c = T.mix(tone(c, 1 - crack), (0.50, 0.80, 0.95), T.step(0.62, 1.0, v) * 0.75)
    return c, g * 1.5 - crack * 2, 0.55 + 0.2 * g, np.zeros((h, w))


def paint_strap(u, v, w, h):
    c, k, r, m = leather(u, v, w, h, 131, (0.20, 0.125, 0.085))
    stud = np.hypot(((u * 14) % 1 - 0.5) * 1.1, (v - 0.5) * 3.2) < 0.32
    edge = np.abs(v - 0.5) > 0.40
    c = np.where(stud[..., None], np.array((0.82, 0.62, 0.30)), tone(c, 1 - 0.35 * edge))
    return c, k + stud * 2.5, np.where(stud, 0.35, r), np.where(stud, 0.85, m)


def paint_ice(u, v, w, h):
    """Băng: gốc lam thẫm, ngọn gần trắng, vân nứt; tự sáng nhẹ để không thành khối xám ban đêm."""
    a = T.fbm_tile(w, h, 7, 5, 4, 141)
    c = T.ramp(np.clip(v * 0.75 + (a - 0.5) * 0.8 + 0.1, 0, 1), [(0.0, (0.045, 0.200, 0.420)), (0.4, (0.150, 0.500, 0.760)), (0.75, (0.470, 0.830, 0.950)), (1.0, (0.880, 0.990, 1.0))])
    vein = 1 - T.step(0.0, 0.028, np.abs(T.fbm_tile(w, h, 6, 4, 3, 143) - 0.5))
    c = T.mix(c, (0.93, 1.0, 1.0), vein * 0.7)
    glow = np.clip(0.10 + 0.22 * v ** 2 + vein * 0.55, 0, 1)
    return c, a + vein * 1.5, np.full((h, w), 0.18), np.zeros((h, w)), glow[..., None] * np.array((0.16, 0.62, 0.95))


def materials():
    out = {}
    for name, size, cells in (("body", 512, ((HEAD, paint_head), (TORSO, paint_torso), (LEG, paint_leg), (ARM, paint_arm), (FEET, paint_feet), (HAND, paint_hand), (HAIR, paint_hair))),
                              ("gear", 256, ((FUR, paint_fur), (PELT, paint_pelt), (BONE, paint_bone), (STRAP, paint_strap))),
                              ("ice", 256, ((ICE, paint_ice),))):
        a = Atlas(size)
        for rect, fn in cells:
            a.put(rect, fn)
        alb, nor, orm = a.maps()
        out[name] = S.material(name, alb, normal=nor, orm=orm, emission=a.emi if name != "gear" else None, emission_strength=1.0, prefix="jotunn_" + name)
        if name == "ice":
            # Phiến che ngực dùng chung hình với băng nhưng là surface riêng để vỡ ra ở giai đoạn cuối.
            out["plate"] = out["ice"].copy()
            out["plate"].name = "plate"
    glow = np.ones((16, 16, 3)) * np.array((0.45, 0.95, 1.0))
    out["heart"] = S.material("heart", glow, emission=glow, emission_strength=1.0, prefix="jotunn_heart", roughness=0.2)
    out["eyes"] = S.material("eyes", glow, emission=glow, emission_strength=1.0, prefix="jotunn_eyes", roughness=0.4)
    return out
