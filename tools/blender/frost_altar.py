"""Đấu trường của Hrímnir: đá vòng có mạch băng, tế đàn ba hốc rune, cụm tinh thể băng."""
import math
import numpy as np
import jotunn
import jotunn_paint as P
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
from lib_mesh import Mesh, ring
from stones import block, decimate, finish, shade, slab

ICE = np.array((0.16, 0.72, 1.0))
SOCKETS = (-0.52, 0.0, 0.52)      # hoành độ ba hốc trên mặt bàn, khớp BossAltar.SOCKET_X


def veins(pos, seed, scale=1.5):
    """Mạch băng sáng len trong đá, đặc hơn ở chân."""
    n = np.abs(T.fbm(pos * [1, 1, 0.6], scale, 4, seed) - 0.5)
    where = T.step(0.42, 0.62, T.fbm(pos, 0.9, 3, seed + 7) + 0.12 * (1 - np.clip(pos[..., 2] / 3, 0, 1)))
    return (1 - T.step(0.004, 0.018, n)) * where


def frost_stone():
    S.reset()
    h = 4.7

    def profile(t):
        hook = 1 - 0.62 * max(0.0, (t - 0.55) / 0.45) ** 1.7
        return (0.96 + 0.10 * math.sin(t * 3)) * hook, (1 - 0.42 * t) * (0.55 + 0.45 * hook)
    ob = slab(83, h, 0.70, 0.36, 4.5, profile, (0.02, 0.055), 0.6)     # đỉnh ngả vào tâm vòng
    decimate(ob, 300)
    shade(ob, 48)
    B.unwrap(ob, 62)

    def carve(pos, nrm):
        x, z = pos[..., 0] - 0.02 * pos[..., 2], pos[..., 2]
        front = T.step(0.30, 0.6, nrm[..., 1])
        text = np.zeros(x.shape)
        for i, r in enumerate((9, 10, 2, 17)):         # hàng rune lớn đọc từ trên xuống
            text = np.maximum(text, C.strokes((x / 0.62) + 0.5, (z - 3.35 + i * 0.72) / 0.56, C.RUNES[r], 0.075) * (np.abs(x) < 0.42))
        rim = C.braid(z, np.abs(x) - 0.52, 0.42, 0.055, 0.024) * (np.abs(np.abs(x) - 0.52) < 0.10) * (z > 0.35) * (z < 3.1)
        v = veins(pos, 14)
        glow = np.clip(text * front + v * 0.75, 0, 1)
        return np.maximum(np.maximum(text, rim * 0.8) * front, v * 0.6), glow[..., None] * ICE
    return finish(ob, "frost_stone", 256, 83, 2.2, carve=carve, moss=0.35, moss_top=0.1, relief=2.6)


def frost_altar():
    S.reset()
    rng = np.random.default_rng(8)
    m = Mesh()
    for z0, z1, r in ((-0.35, 0.26, 2.05), (0.24, 0.52, 1.55)):
        lip = [[(x + rng.uniform(-0.03, 0.03), y + rng.uniform(-0.03, 0.03), z) for x, y, z in ring((0, 0, z), q, q, 14)] for z, q in ((z0, r + 0.05), (z1 - 0.05, r), (z1, r - 0.06))]
        m.loft(lip, (0, 0, 1, 1), "stone", cap1=True)
    block(m, (0, 0, 0.86), (1.44, 0.66, 0.80), 0, rng, (3, 1, 2), 0.018, 0.12, chip=0.2)
    block(m, (0, 0, 1.33), (1.90, 0.94, 0.20), 0, rng, (4, 2, 1), 0.012, chip=0.35)
    for x in (-1, 1):          # hai sừng đá ôm lấy bàn
        path = [(x * 1.02, -0.20, 0.45), (x * 1.24, -0.26, 1.15), (x * 1.20, -0.30, 1.90), (x * 0.86, -0.26, 2.55)]
        rings = [ring(p, a, b, 7) for p, a, b in zip(path, (0.21, 0.19, 0.14, 0.03), (0.24, 0.21, 0.15, 0.03))]
        m.loft(rings, (0, 0, 1, 1), "stone", cap1=True)
    ob = m.to_object("altar", {})
    shade(ob, 38)
    B.unwrap(ob, 60, 0.006)

    def carve(pos, nrm):
        x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
        top = (nrm[..., 2] > 0.7) & (z > 1.30)
        pit, halo = np.zeros(x.shape), np.zeros(x.shape)
        for s in SOCKETS:
            d = np.hypot(x - s, y)
            pit = np.maximum(pit, (1 - T.step(0.15, 0.19, d)) * top)
            halo = np.maximum(halo, (1 - T.step(0.010, 0.024, np.abs(d - 0.215))) * top)
        r, a = np.hypot(x, y), np.arctan2(y, x)
        step = (nrm[..., 2] > 0.7) & (z < 0.6)
        circle = C.rune_line((a + math.pi) * 1.80, r - 1.80, 2 * math.pi * 1.80, 0.26, 6) * step * (z < 0.35)
        front = (np.abs(nrm[..., 1]) > 0.7) & (z < 1.2) & (z > 0.5)
        text = C.rune_line(x + 0.62, z - 0.88, 1.24, 0.34, 21) * front
        v = veins(pos, 61, 1.9) * 0.7
        glow = np.clip(halo + circle * 0.8 + text + v, 0, 1)
        return np.maximum(np.maximum(pit, halo), np.maximum(np.maximum(circle, text), v * 0.6)), glow[..., None] * ICE
    return finish(ob, "frost_altar", 256, 8, 2.4, carve=carve, moss=0.3, moss_top=0.05, relief=2.4)


def frost_crystals():
    """Cụm tinh thể mọc từ đất, cao 1,7; dùng quanh chân đá và cho tảng băng, mảnh vỡ."""
    S.reset()
    mats = P.materials()
    m, rng = Mesh(), np.random.default_rng(3)
    for i in range(11):
        a, d = i * 2.39996, 0.07 * i
        l = 1.75 - 0.115 * i + rng.uniform(-0.12, 0.12)
        base = np.array((math.cos(a) * d, math.sin(a) * d, -0.15))
        jotunn.crystal(m, base, base + (math.cos(a) * l * 0.10 * i * 0.55, math.sin(a) * l * 0.10 * i * 0.55, l), 0.19 - 0.008 * i, None, 5, "ice", a)
    ob = m.to_object("frost_crystals", {"ice": mats["ice"]})
    ob.data.uv_layers.active.name = "UVMap"
    return S.export("frost_crystals")


BUILD = {"frost_stone": frost_stone, "frost_altar": frost_altar, "frost_crystals": frost_crystals}
