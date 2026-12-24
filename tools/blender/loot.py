"""Vật liệu nhặt được (gỗ, đá, nhựa thông, xương), đá rune, trái tim Jötunn, và gốc cây vừa bị đốn."""
import math
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
import stones
import trees
from foods import A, B as Q_B, C_, D, euler_z, flat, lathe, quads
from lib_mesh import Mesh, ring, tube
from lib_paint import tone
from props import finish, sheet


def rings_face(m, pts, center, rect, mat):
    """Bịt đầu gỗ bằng ảnh vòng gỗ nằm giữa ô rect."""
    n = len(pts)
    mid, half = ((rect[0] + rect[2]) / 2, (rect[1] + rect[3]) / 2), ((rect[2] - rect[0]) * 0.47, (rect[3] - rect[1]) * 0.47)
    ids, c = [m.vert(p) for p in pts], m.vert(center)
    uv = [(mid[0] + math.cos(math.tau * k / n) * half[0], mid[1] + math.sin(math.tau * k / n) * half[1]) for k in range(n)]
    for k in range(n):
        j = (k + 1) % n
        m.face([ids[k], ids[j], c], [uv[k], uv[j], mid], mat)


def wood_rings(seed, lines=8):
    """Mặt cắt tươi: vòng năm vàng ấm, viền vỏ sẫm."""
    def fn(u, v, w, h):
        dx, dy = u - 0.5, v - 0.5
        rad = np.hypot(dx, dy) / 0.47
        n = T.fbm(np.stack([u, v, np.zeros_like(u)], -1), 6, 3, seed)
        line = np.abs(((rad * lines + n * 1.2) % 1) - 0.5) * 2
        c = T.ramp(line * 0.65 + n * 0.35, [(0.1, (0.50, 0.29, 0.13)), (0.55, (0.79, 0.55, 0.29)), (0.95, (0.93, 0.74, 0.46))])
        c = T.mix(c, (0.62, 0.34, 0.15), T.step(0.30, 0.05, rad) * 0.7)
        split = (np.abs(((np.arctan2(dy, dx) * 5 / math.tau + n * 0.5) % 1) - 0.5) < 0.035) & (rad > 0.35)
        c = T.mix(c, (0.30, 0.17, 0.08), split * 0.8)
        c = T.mix(c, (0.20, 0.13, 0.09), T.step(0.90, 0.97, rad))
        return c, line - split * 2, np.full((h, w), 0.8), np.zeros((h, w))
    return fn


def split_wood(u, v, w, h):
    """Mặt gỗ chẻ: thớ dọc sáng."""
    g = T.fbm_tile(w, h, 16, 3, 3, 71)
    return T.ramp(g, [(0.2, (0.55, 0.34, 0.16)), (0.8, (0.90, 0.68, 0.40))]), g * 2, np.full((h, w), 0.82), np.zeros((h, w))


def bark(u, v, w, h):
    col = trees.pine_bark(1)[0][:h, :w]
    return np.clip(col * 1.25, 0, 1), col.mean(-1) * 4, np.full((h, w), 0.92), np.zeros((h, w))


def item_wood():
    """Hai khúc tròn và một khúc chẻ gác lên nhau, đầu cắt vàng tươi cho dễ thấy trong cỏ."""
    S.reset()
    m = Mesh()

    def log(a, b, r, sides=8):
        a, b = np.array(a, float), np.array(b, float)
        rr = tube([a, a + (b - a) * 0.5, b], [r * 1.05, r, r * 0.95], sides, ref=(0.1, 0.2, 1))
        m.shell(rr, A, "food")
        out = (b - a) / np.linalg.norm(b - a) * 0.008
        for pts, c in ((rr[0], a - out), (rr[-1][::-1], b + out)):
            rings_face(m, [np.array(p) for p in pts], c, Q_B, "food")
    log((-0.36, -0.085, 0.095), (0.34, -0.11, 0.090), 0.092)
    log((-0.33, 0.115, 0.088), (0.37, 0.095, 0.084), 0.086)
    log((-0.30, 0.10, 0.232), (0.31, -0.085, 0.238), 0.078, 7)
    return export("item_wood", m, quads(bark, wood_rings(61), split_wood, split_wood))


def export(name, m, paint, smooth=50, **kw):
    finish(name, m, {"food": sheet("food", paint, prefix=name, **kw)}, ao=(0.12, 0.55), smooth=smooth)
    return S.export(name, tint=True)


def item_stone():
    S.reset()
    return stones.finish(stones.boulder(41, (0.25, 0.20, 0.19), 12, 110), "item_stone", 128, 41, moss=0.12, moss_top=0.12, scale=3.2, ao_dist=0.12)


def item_resin():
    """Ba giọt nhựa hổ phách dính nhau, trong lòng còn giữ ánh nắng."""
    S.reset()
    m = Mesh()
    for x, y, h, r, n in ((0, 0, 0.21, 0.105, 8), (0.115, 0.04, 0.125, 0.070, 7), (-0.075, 0.085, 0.10, 0.058, 6)):
        lathe(m, ((0.0, r * 0.55), (h * 0.16, r * 0.98), (h * 0.42, r * 0.92), (h * 0.72, r * 0.50), (h, 0.004)), A, n, (x, y, 0))

    def amber(u, v, w, h):
        g = T.fbm_tile(w, h, 4, 4, 4, 81)
        c = T.ramp(g * 0.6 + v * 0.4, [(0.15, (0.62, 0.20, 0.02)), (0.5, (0.95, 0.48, 0.06)), (0.9, (1.0, 0.80, 0.28))])
        return c, g * 0.6, np.full((h, w), 0.16), np.zeros((h, w)), c * (0.30 + 0.5 * T.step(0.45, 0.75, g))[..., None]
    return export("item_resin", m, quads(amber, amber, amber, amber), 70, emission_strength=0.9)


def item_bone():
    """Hai xương ống bắt chéo và một đốt sống."""
    S.reset()
    m = Mesh()
    for a, b, r in (((-0.27, -0.10, 0.045), (0.26, 0.12, 0.050), 0.030), ((-0.23, 0.15, 0.052), (0.24, -0.13, 0.098), 0.026)):
        a, b = np.array(a), np.array(b)
        d = (b - a) / np.linalg.norm(b - a)
        side = np.array((-d[1], d[0], 0))
        m.shell(tube([a, a + (b - a) * 0.2, a + (b - a) * 0.8, b], [r * 1.3, r * 0.85, r * 0.9, r * 1.35], 5, ref=(0, 0, 1)), A, "food")
        for end, s in ((a, -1), (b, 1)):
            for k in (-1, 1):
                c = end + side * k * r * 0.95 + d * s * r * 0.5
                lathe(m, ((-r * 1.15, 0.002), (0.0, r * 1.15), (r * 1.15, 0.002)), A, 4, tuple(c))
    bone = flat((0.90, 0.84, 0.66), 91, 0.62, 0.62, 0.62, 7)
    return export("item_bone", m, quads(bone, bone, bone, bone))


RUNES = {
    # Kenaz: ngọn đuốc; Isa: băng; Thurisaz: gai. Nét trong ô (-1..1, -1..1).
    "rune_fire": ((1.0, 0.36, 0.06), [((0.45, 0.8), (-0.45, 0.0)), ((-0.45, 0.0), (0.45, -0.8))]),
    "rune_frost": ((0.22, 0.72, 1.0), [((0.0, 0.85), (0.0, -0.85))]),
    "rune_storm": ((0.58, 0.34, 1.0), [((-0.35, 0.9), (-0.35, -0.9)), ((-0.35, 0.45), (0.4, 0.05)), ((0.4, 0.05), (-0.35, -0.4))]),
}


def rune_item(name):
    glow, segs = RUNES[name]

    def build():
        """Phiến đá dựng nghiêng, hai mặt khắc cùng một rune rực sáng."""
        S.reset()
        ob = stones.boulder(53, (0.20, 0.085, 0.27), 9, 150)

        def carve(pos, nrm):
            x, z = pos[..., 0] / 0.13, (pos[..., 2] - 0.15) / 0.17
            x = x * np.where(nrm[..., 1] > 0, -1, 1)       # mặt sau cũng đọc xuôi
            face = T.step(0.35, 0.7, np.abs(nrm[..., 1]))
            d = np.min([T.seg_dist(x, z, a, b)[0] for a, b in segs], axis=0)
            cut = (1 - T.step(0.13, 0.22, d)) * face
            halo = (1 - T.step(0.15, 0.55, d)) * 0.14 * face
            return cut, np.clip(cut + halo, 0, 1)[..., None] * np.array(glow)
        return stones.finish(ob, "item_" + name, 128, 53, emission_strength=3.0, carve=carve, moss=0.0, moss_top=0.0, scale=2.6, ao_dist=0.1)
    return build


def item_giant_heart():
    """Trái tim băng: khối tinh thể xanh, mạch sáng chạy bên trong."""
    S.reset()
    ob = stones.boulder(67, (0.27, 0.21, 0.31), 16, 180)
    for v in ob.data.vertices:                       # thắt đáy, chẻ đỉnh thành hai thuỳ
        t = np.clip(v.co.z / 0.46, 0, 1)
        v.co.x *= 0.45 + 0.75 * t ** 0.7
        v.co.y *= 0.55 + 0.55 * t ** 0.7
        v.co.z -= 0.16 * max(0.0, 1 - abs(v.co.x) / 0.10) * T.step(0.6, 1.0, t)

    def carve(pos, nrm):
        n = np.abs(T.fbm(pos, 7.0, 3, 97) - 0.5) * 2
        vein = 1 - T.step(0.03, 0.15, n)
        return vein * 0.4, (vein[..., None] * np.array((0.35, 0.95, 1.0)) + np.array((0.03, 0.16, 0.24)))
    return stones.finish(ob, "item_giant_heart", 128, 67, emission_strength=2.2, carve=carve, moss=0.0, moss_top=0.0, scale=3.0, ao_dist=0.1)


# --- Gốc vừa đốn: bán kính mặt cắt 1, cao 1; Godot co theo từng cây ---------------------------------
def stump_maps(barks, seed):
    """256x128: trái là vỏ, phải là mặt cắt."""
    y, x = np.mgrid[0:128, 0:128] + 0.5
    c, k, _, _ = wood_rings(seed, 11)(x / 128, 1 - y / 128, 128, 128)
    flat_n = T.normal_map(k, 0.6)
    return np.concatenate([barks[0], np.clip(T.quantize(c, 40), 0, 1)], 1), np.concatenate([barks[1], flat_n], 1)


def _in_shade(barks):
    """Gốc bạch dương đứng giữa nắng trưa, để nguyên màu vỏ thì cháy trắng."""
    return barks[0] * (0.66, 0.64, 0.60), barks[1]


def stump(name, barks, seed):
    def build():
        """`lod0` là gốc còn lại, `cap` là mặt cắt gắn dưới thân đang đổ."""
        S.reset()
        rng, m, sides = np.random.default_rng(seed), Mesh(), 10
        jag = rng.uniform(-0.06, 0.10, sides)
        root = lambda k: (lambda a: 1 + k * max(0.0, math.cos(a * 4 + 0.5)) ** 2)
        rr = [[np.array(p) for p in ring((0, 0, z), q, q, sides, bump=root(k))] for z, q, k in ((-0.7, 1.75, 0.6), (0.1, 1.32, 0.32), (0.55, 1.08, 0.08), (1.0, 1.0, 0.0))]
        rr[-1] = [p + (0, 0, jag[k]) for k, p in enumerate(rr[-1])]
        first = len(m.faces)
        m.shell(rr, (0, 0, 2, 1.2), "bark")
        for f in range(first, len(m.uvs)):         # vỏ lặp hai vòng, gói vào nửa trái
            base = math.floor(min(u for u, _ in m.uvs[f]) + 1e-6)
            m.uvs[f] = [((u - base) * 0.48 + 0.01, v) for u, v in m.uvs[f]]
        rings_face(m, rr[-1], np.array((0.05, 0.03, 0.97)), (0.5, 0, 1, 1), "bark")
        cap = Mesh()
        rings_face(cap, [np.array(p) for p in ring((0, 0, 0), 1.0, 1.0, sides)][::-1], np.array((0, 0, -0.06)), (0.5, 0, 1, 1), "bark")
        alb, nor = stump_maps(barks, seed)
        mats = {"bark": S.material("bark", alb, normal=nor, roughness=0.92, prefix=name)}
        m.to_object("lod0", mats, smooth_angle=50)
        cap.to_object("cap", mats, smooth_angle=50)
        return S.export(name, import_params=S.FOLIAGE_IMPORT)
    return build


BUILD = {"item_wood": item_wood, "item_stone": item_stone, "item_resin": item_resin, "item_bone": item_bone,
         **{"item_" + k: rune_item(k) for k in RUNES}, "item_giant_heart": item_giant_heart,
         "stump_pine": stump("stump_pine", trees.pine_bark(1), 101), "stump_birch": stump("stump_birch", _in_shade(trees.birch_bark(3)), 103)}
