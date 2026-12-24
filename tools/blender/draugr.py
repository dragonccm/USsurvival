"""Draugr: xác chiến binh trương phình ở bụng, khô quắt ở tay chân; giáp xích gỉ, vải mục, kiếm gỉ dính liền tay phải."""
import math
import numpy as np
import lib_anim as A
import lib_scene as S
import lib_tex as T
import draugr_anim
import draugr_paint as P
from draugr_paint import ARM, BLADE, FEET, HAIR, HAND, HEAD, HELM, LEG, RAG, SKIRT, TORSO, WOOD
from lib_human import Human, blend, skirt, spine_w
from lib_mesh import Mesh, ring, tube
from lib_rig import Rig

BODY = Human(shoulder=(0.216, -0.020, 1.452), upper=(0.218, -0.015, -0.223), lower=(0.186, 0.042, -0.202),
             hip=(0.115, 0, 0.945), knee=(0.130, 0.014, 0.515), ankle=(0.142, -0.018, 0.098), hand=1.28)
HW = {"head": 1.0}
rng = np.random.default_rng(6)
TEAR = rng.uniform(-0.10, 0.09, 64)      # độ dài rách của từng điểm gấu vải


def torso(m):
    zs = ((0.98, 0.186, 0.160, 0.0), (1.08, 0.206, 0.200, 0.036), (1.18, 0.212, 0.206, 0.040), (1.30, 0.220, 0.166, 0.012),
          (1.42, 0.216, 0.142, -0.010), (1.485, 0.160, 0.106, -0.014), (1.545, 0.068, 0.068, 0.006))
    m.loft([ring((0, y, z), a, b, 14, 2.25) for z, a, b, y in zs], TORSO, "body", weights=[spine_w(z) for z, *_ in zs], v=[(z - 0.98) / 0.565 for z, *_ in zs])


def limbs(m, s):
    BODY.leg(m, s, ((0.93, 0.098, 0.108, 0), (0.76, 0.080, 0.090, 0), (0.60, 0.062, 0.068, 0.004), (0.515, 0.066, 0.074, 0.008), (0.43, 0.052, 0.060, -0.006),
                    (0.34, 0.058, 0.068, -0.018), (0.20, 0.040, 0.046, -0.010), (0.095, 0.042, 0.052, -0.008)), LEG, sides=8)
    # Chân trần quấn giẻ, ngón xoè.
    BODY.boot(m, s, FEET, (), ((-0.088, 0.030, 0.070, 0.006), (-0.060, 0.044, 0.118, 0.0), (0.030, 0.048, 0.104, 0.0), (0.120, 0.064, 0.060, 0.0), (0.200, 0.040, 0.030, 0.004)))
    BODY.arm(m, s, [(0.060, 0.068), (0.074, 0.082), (0.070, 0.076), (0.054, 0.058), (0.048, 0.052), (0.054, 0.058), (0.054, 0.058), (0.050, 0.056), (0.038, 0.044), (0.036, 0.042)], ARM, sides=8)
    BODY.hand(m, s, HAND, thin=0.86)


def shroud(m):
    """Tấm choàng mục phủ vai, gấu tả tơi."""
    n = 16
    layer = ((1.585, 0.085, 0.092, 0.0), (1.578, 0.180, 0.150, 0.010), (1.525, 0.300, 0.200, 0.036), (1.375, 0.335, 0.232, 0.060))
    rings, w = [], []
    for i, (z, a, b, sag) in enumerate(layer):
        out = []
        for j, p in enumerate(ring((0, -0.018, z), a, b, n, 2.1)):
            k = -abs(TEAR[j]) * 1.3 + 0.05 * (p[1] > 0) if i == 3 else 0.010 * (-1) ** (i + j)
            out.append((p[0], p[1], p[2] + k - sag * (abs(p[0]) / a) ** 2))
        rings.append(out)
        t = [T.step(0.13, 0.30, abs(p[0])) for p in out]
        w.append([blend(("chest", 1 - 0.75 * q), (f"shoulder_{'r' if p[0] > 0 else 'l'}", 0.33 * q), (f"upper_arm_{'r' if p[0] > 0 else 'l'}", 0.42 * q)) for p, q in zip(out, t)])
    m.loft(rings, RAG, "gear", weights=w, v=[1, 0.72, 0.40, 0.0], flip=True)


def head(m):
    n = 12
    spec = ((1.535, 0.068, 0.072, -0.002), (1.588, 0.066, 0.082, 0.018), (1.622, 0.068, 0.092, 0.022), (1.655, 0.076, 0.094, 0.016),
            (1.690, 0.078, 0.092, 0.010), (1.722, 0.082, 0.102, 0.012), (1.775, 0.078, 0.098, 0.004))
    # Hốc mắt lõm sâu, gò má và gờ mày nhô, hàm trễ xuống.
    push = {(3, 6): 0.016, (4, 6): 0.004, (4, 5): -0.022, (4, 7): -0.022, (5, 5): 0.006, (5, 7): 0.006, (3, 5): 0.004, (3, 7): 0.004, (1, 6): 0.010}
    rings = []
    for i, (z, a, b, y) in enumerate(spec):
        r = [list(p) for p in ring((0, y, z), a, b, n, 2.2)]
        for j in range(n):
            r[j][1] += push.get((i, j), 0.0)
        rings.append(r)
    m.loft(rings, HEAD, "body", weights=[blend(("neck", 0.7), ("head", 0.3))] + [HW] * 6, v=[(z - 1.535) / 0.24 for z, *_ in spec])
    # Mắt: hai hạt sáng nằm trong hốc.
    for x in (-1, 1):
        c = np.array((x * 0.033, 0.097, 1.692))
        rim = [m.vert(c + (0.0125 * math.cos(a), -abs(math.cos(a)) * 0.004, 0.0085 * math.sin(a)), HW) for a in np.arange(6) * math.pi / 3]
        m.fan(rim, (0, 0, 1, 1), 0.5, "eyes", rev=True)
        m.verts[-1] = tuple(c + (0, 0.006, 0))
    # Râu và tóc bết thành lọn dài.
    for x, y, z, l, r in ((0.0, 0.112, 1.606, 0.26, 0.020), (0.036, 0.100, 1.612, 0.20, 0.016), (-0.038, 0.100, 1.612, 0.23, 0.016), (0.060, 0.066, 1.640, 0.15, 0.013), (-0.060, 0.066, 1.640, 0.17, 0.013)):
        m.loft(tube([(x, y, z), (x * 1.15, y + 0.026, z - l * 0.45), (x * 0.9, y + 0.018, z - l)], [r, r * 0.8, 0.003], 4, ref=(0, 1, 0)), HAIR, "body", weights=[HW, blend(("head", 0.8), ("chest", 0.2)), blend(("head", 0.55), ("chest", 0.45))], v=[1, .5, 0], flip=True)
    cols, rows = 9, ((1.745, 0.084, 0.102, 0.004), (1.64, 0.090, 0.104, -0.004), (1.545, 0.104, 0.104, -0.030), (1.44, 0.116, 0.096, -0.085))
    rings, w = [], []
    for i, (z, a, b, y) in enumerate(rows):
        r = []
        for j in range(cols):
            t = math.radians(-90 + (j / (cols - 1) - 0.5) * 185)
            r.append((a * math.cos(t), y + b * math.sin(t), z + (TEAR[j + 20] * 0.9 if i == 3 else 0)))
        rings.append(r)
        k = T.step(1.60, 1.44, z) * 0.7
        w.append(blend(("head", 1 - k), ("chest", k)))
    m.loft(rings, HAIR, "body", weights=w, close=False, v=[1, 0.66, 0.33, 0], flip=True)


def helmet(m):
    """Mũ sắt gỉ méo, vỡ một mảng bên trái, sống mũi dài."""
    spec = ((1.712, 0.093, 0.114, 0.010), (1.752, 0.093, 0.114, 0.010), (1.805, 0.080, 0.099, 0.004), (1.848, 0.046, 0.058, 0.0), (1.872, 0.010, 0.012, -0.002))
    rings = []
    for i, (z, a, b, y) in enumerate(spec):
        r = [list(p) for p in ring((0, y, z), a, b, 12, 2.1)]
        if i == 0:
            for j, dz in ((8, 0.050), (9, 0.036), (10, 0.012)):
                r[j][2] += dz
        if i == 2:
            r[4][0] *= 0.80
            r[4][2] -= 0.014
        rings.append(r)
    m.loft(rings, HELM, "gear", weights=[HW] * 5, v=[0, 0.28, 0.6, 0.9, 1], cap1=True)
    m.loft(tube([(0, 0.128, 1.742), (0, 0.130, 1.695), (0, 0.136, 1.645)], [(0.016, 0.006), (0.012, 0.006), (0.009, 0.004)], 4, ref=(0, 1, 0)), HELM, "gear", weights=[HW] * 3, flip=True)


def sword(m):
    """Kiếm Viking bản to, mép mẻ. Lưỡi dọc theo cán về phía ngón cái."""
    W = [{"hand_r": 1.0}]
    at = BODY.held
    box = lambda s, half, thick: [at(half, s, -thick), at(half, s, thick), at(-half, s, thick), at(-half, s, -thick)]
    m.loft([box(-0.085, 0.030, 0.012), box(-0.105, 0.034, 0.014), box(-0.128, 0.016, 0.010)][::-1], HELM, "gear", weights=W * 3, cap0=True, cap1=True, flip=True)
    m.loft([box(-0.09, 0.013, 0.015), box(0.075, 0.015, 0.016)], WOOD, "gear", weights=W * 2, flip=True)
    m.loft([box(0.072, 0.062, 0.015), box(0.098, 0.066, 0.013)], HELM, "gear", weights=W * 2, cap0=True, cap1=True, flip=True)
    rings = []
    for i, s in enumerate((0.095, 0.26, 0.42, 0.56, 0.70, 0.82, 0.90)):
        half = (0.034, 0.033, 0.031, 0.029, 0.026, 0.019, 0.002)[i]
        a, b = half * (1 - 0.28 * (i in (2, 4))), half * (1 - 0.32 * (i == 3))
        t = 0.0065 * (1 - i / 9)
        rings.append([at(a, s, 0), at(0, s, t), at(-b, s, 0), at(0, s, -t)])
    m.loft(rings, BLADE, "gear", weights=W * 7, v=[0, .18, .37, .54, .71, .86, 1], flip=True)


def build():
    m = Mesh()
    torso(m)
    skirt(m, ((1.06, 0.212, 0.186, 0.0), (0.98, 0.212, 0.184, 0.12), (0.86, 0.236, 0.206, 0.65), (0.70, 0.262, 0.236, 1.0), (0.92, 0.208, 0.180, 0.35)), SKIRT, folds=5, fold=0.05, ragged=lambda j: TEAR[j + 30], v=[1, 0.80, 0.52, 0.0, 0.2])
    m.loft([ring((0, 0, z), a, b, 8, 2.2) for z, a, b in ((0.835, 0.045, 0.070), (0.870, 0.130, 0.110), (0.985, 0.184, 0.158))], (SKIRT[0], SKIRT[1] + .1, SKIRT[2], SKIRT[3]), "body", weights=[{"hips": 1.0}] * 3, cap0=True)
    for s in "rl":
        limbs(m, s)
    shroud(m), head(m), helmet(m), sword(m)
    return m


def draugr():
    S.reset()
    mats = P.materials()
    rig = Rig(BODY.bones(skirt=True))
    rig.skin("draugr", build(), mats, ao=(0.22, 0.34), loose=("hand_r",))
    A.make(A.Clip(rig, BODY, skirt=True), draugr_anim.CLIPS)
    return S.export("draugr", animated=True, tint=True, import_params=A.import_params(draugr_anim.LOOPS))


BUILD = {"draugr": draugr}
