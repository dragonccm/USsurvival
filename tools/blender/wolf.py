"""Sói băng: linh hồn sói tuyết. Thân đặc phủ lông sáng dần ở ngọn, các vây lông cắt alpha phát sáng làm viền như sương."""
import math
import numpy as np
import lib_anim as A
import lib_scene as S
import lib_tex as T
import wolf_anim
from lib_human import blend
from lib_mesh import Mesh, tube
from lib_paint import Atlas, fur, tone
from lib_rig import Rig

FLANK, FACE, LEG, TAIL, WISP, EYE = (0, .5, .5, 1), (.5, .5, 1, 1), (0, 0, .25, .5), (.25, .25, .5, .5), (.5, .02, 1, .48), (.27, .02, .47, .22)
FROST = np.array((0.30, 0.72, 1.0))
JOINTS = {"hind": ((0.105, -0.40, 0.745), (0.120, -0.27, 0.485), (0.118, -0.505, 0.275), (0.118, -0.455, 0.045)),
          "fore": ((0.115, 0.340, 0.700), (0.122, 0.225, 0.465), (0.120, 0.290, 0.190), (0.120, 0.325, 0.045))}


def bones():
    b = {"hips": ((0, -0.36, 0.78), (0, -0.12, 0.79), None, None), "spine": ((0, -0.12, 0.79), (0, 0.14, 0.79), "hips", None), "chest": ((0, 0.14, 0.79), (0, 0.42, 0.84), "spine", None),
         "neck": ((0, 0.42, 0.84), (0, 0.64, 1.00), "chest", None), "head": ((0, 0.64, 1.00), (0, 0.96, 0.99), "neck", None), "jaw": ((0, 0.72, 0.960), (0, 0.92, 0.935), "head", None),
         "tail_1": ((0, -0.54, 0.80), (0, -0.74, 0.70), "hips", None), "tail_2": ((0, -0.74, 0.70), (0, -0.98, 0.56), "tail_1", None)}
    for s, x in (("r", 1), ("l", -1)):
        for leg, parent in (("hind", "hips"), ("fore", "chest")):
            p = [(x * q[0], q[1], q[2]) for q in JOINTS[leg]]
            names = [f"{leg}_{k}_{s}" for k in ("upper", "lower", "foot")]
            for i, n in enumerate(names):
                b[n] = (p[i], p[i + 1], parent if i == 0 else names[i - 1], None)
    return b


def hoop(y, z, rx, up, down, n=12, tilt=0.0):
    """Vòng quanh trục Y, bắt đầu từ dưới bụng; trên và dưới có bán kính riêng."""
    out = []
    for i in range(n):
        a = -math.pi / 2 + 2 * math.pi * i / n
        s = math.sin(a)
        h = s * (up if s > 0 else down)
        out.append((rx * math.cos(a), y - h * tilt, z + h))
    return out


BODY = ((-0.575, 0.795, 0.045, 0.045, 0.060, 0), (-0.50, 0.775, 0.105, 0.105, 0.140, 0), (-0.36, 0.755, 0.140, 0.120, 0.165, 0), (-0.14, 0.755, 0.122, 0.105, 0.130, 0), (0.08, 0.745, 0.142, 0.120, 0.195, 0),
        (0.27, 0.750, 0.158, 0.150, 0.225, 0), (0.41, 0.800, 0.135, 0.150, 0.200, 0.35), (0.53, 0.885, 0.108, 0.125, 0.150, 0.6), (0.64, 0.975, 0.088, 0.095, 0.105, 0.8))


def along(y):
    a, b, c = T.step(-0.22, -0.02, y), T.step(0.04, 0.24, y), T.step(0.38, 0.56, y)
    return blend(("hips", 1 - a), ("spine", a * (1 - b)), ("chest", b * (1 - c)), ("neck", c))


def body(m):
    m.shell([hoop(y, z, rx, up, dn, 12, t) for y, z, rx, up, dn, t in BODY], FLANK, "spirit", weights=[along(y) for y, *_ in BODY], v=[(y + 0.575) / 1.215 for y, *_ in BODY], cap0=True)
    skull = ((0.60, 0.985, 0.082, 0.082, 0.080), (0.70, 1.005, 0.095, 0.085, 0.066), (0.765, 1.000, 0.082, 0.070, 0.040), (0.815, 0.985, 0.048, 0.050, 0.026), (0.90, 0.975, 0.038, 0.034, 0.020), (0.950, 0.970, 0.030, 0.026, 0.018), (0.968, 0.968, 0.012, 0.012, 0.010))
    m.shell([hoop(y, z, rx, up, dn, 10) for y, z, rx, up, dn in skull], FACE, "spirit", weights=[{"head": 1.0}] * 7, v=[(y - 0.60) / 0.368 for y, *_ in skull], cap1=True)
    jaw = ((0.70, 0.955, 0.052, 0.010, 0.030), (0.80, 0.945, 0.036, 0.010, 0.022), (0.915, 0.940, 0.020, 0.008, 0.012))
    m.shell([hoop(y, z, rx, up, dn, 6) for y, z, rx, up, dn in jaw], (FACE[0], FACE[1], FACE[0] + .1, FACE[1] + .25), "spirit", weights=[{"head": .5, "jaw": .5}, {"jaw": 1.0}, {"jaw": 1.0}], cap1=True)
    for x in (-1, 1):
        # Tai dựng hơi ngả sau, mắt là hạt sáng.
        base = np.array((x * 0.058, 0.672, 1.066))
        tri = [m.vert(base + d, {"head": 1.0}) for d in ((x * 0.034, 0.006, -0.012), (-x * 0.026, 0.020, 0.006), (0, -0.040, -0.004), (x * 0.026, -0.022, 0.122))]
        for f in ((0, 1, 3), (1, 2, 3), (2, 0, 3)):
            m.face([tri[k] for k in f], [(FACE[0] + .30, .74), (FACE[0] + .36, .74), (FACE[0] + .33, .84)], "spirit")
        c = np.array((x * 0.066, 0.782, 1.022))
        eye = [m.vert(c + d, {"head": 1.0}) for d in ((x * 0.010, -0.022, 0.002), (x * 0.004, 0.0, 0.013), (-x * 0.006, 0.020, -0.003), (x * 0.006, -0.002, -0.009))]
        m.face(eye, [(EYE[0] + .02, .10), (EYE[0] + .10, .20), (EYE[0] + .18, .10), (EYE[0] + .10, .04)], "spirit")
    # Nanh.
    for x in (-1, 1):
        p = np.array((x * 0.022, 0.918, 0.958))
        q = [m.vert(p + d, {"head": 1.0}) for d in ((-0.007, 0, 0), (0.007, 0, 0), (0, -0.006, -0.040))]
        m.face(q, [(EYE[0] + .10, .10)] * 3, "spirit")
    tail = [(0, -0.53, 0.800), (0, -0.62, 0.765), (0, -0.74, 0.700), (0, -0.87, 0.625), (0, -0.99, 0.555)]
    w = [{"hips": 1.0}, blend(("hips", .3), ("tail_1", .7)), {"tail_1": .5, "tail_2": .5}, {"tail_2": 1.0}, {"tail_2": 1.0}]
    m.shell(tube(tail, [0.036, 0.058, 0.072, 0.056, 0.008], 6, ref=(0, 0, 1)), TAIL, "spirit", weights=w)


def legs(m, s):
    x = 1 if s == "r" else -1
    for leg, parent, spec in (("hind", "hips", ((0.0, 0.04, .074, .125), (0.55, 0, .064, .098), (1.0, 0, .042, .056), (1.45, 0, .030, .042), (1.95, 0, .026, .036), (2.05, 0, .026, .034), (2.6, 0, .024, .028), (3.0, .012, .032, .036))),
                              ("fore", "chest", ((0.0, 0.06, .062, .110), (0.6, 0, .056, .082), (1.0, 0, .042, .054), (1.5, 0, .032, .040), (2.0, 0, .030, .034), (2.5, 0, .028, .030), (3.0, .012, .032, .036)))):
        J = [np.array(p) for p in JOINTS[leg]]
        names = [f"{leg}_{k}_{s}" for k in ("upper", "lower", "foot")]
        path, rad, w = [], [], []
        for t, up, a, b in spec:
            i = min(int(t), 2)
            path.append(J[i] + (J[i + 1] - J[i]) * (t - i) + (0, 0, up))
            rad.append((a, b))
            near = t - round(t)
            if t == 0:
                w.append(blend((parent, .55), (names[0], .45)))
            elif abs(near) < 0.06 and 0 < round(t) < 3:
                w.append({names[round(t) - 1]: .5, names[round(t)]: .5})
            else:
                w.append({names[i]: 1.0})
        m.shell([[(x * p[0], p[1], p[2]) for p in r] for r in tube(path, rad, 6, ref=(0, 1, 0.15))], LEG, "spirit", weights=w, v=[1 - t / 3 for t, *_ in spec])
        paw = J[3]
        rings = [[(x * (paw[0] + a * px), paw[1] + y, h * pz) for px, pz in ((-1, 0), (1, 0), (1, .55), (.5, 1), (-.5, 1), (-1, .55))] for y, a, h in ((-0.045, .034, .050), (0.010, .046, .074), (0.062, .046, .050), (0.088, .030, .022))]
        m.shell(rings, (LEG[0], 0.0, LEG[2], 0.10), "spirit", weights=[{names[2]: 1.0}] * 4, cap0=True, cap1=True)


def wisp(m, root, tip, weights, u0, reps=0.25):
    """Dải vây lông: root và tip là hai đường cùng số điểm; ngọn có alpha tua và phát sáng."""
    n = len(root)
    ids = [[m.vert(p, w) for p, w in zip(line, weights)] for line in (root, tip)]
    for i in range(n - 1):
        a, b = (u0 + reps * i) % 1, (u0 + reps * i) % 1 + reps
        u = lambda t: WISP[0] + (WISP[2] - WISP[0]) * min(t, 1.0)
        m.face([ids[0][i], ids[0][i + 1], ids[1][i + 1], ids[1][i]], [(u(a), WISP[1]), (u(b), WISP[1]), (u(b), WISP[3]), (u(a), WISP[3])], "spirit")


def mane(m):
    ys = np.linspace(-0.50, 0.62, 9)
    prof = np.array(BODY)
    at = lambda y, k: np.interp(y, prof[:, 0], prof[:, k])
    for a, h, lay, u0 in ((90, 1.0, 0.075, 0.0), (58, 0.85, 0.080, 0.25), (122, 0.85, 0.080, 0.5), (18, 0.55, 0.070, 0.0), (162, 0.55, 0.070, 0.75)):
        t = math.radians(a)
        d = np.array((math.cos(t), 0, math.sin(t)))
        root, tip, w = [], [], []
        for i, y in enumerate(ys):
            up = at(y, 3) if d[2] > 0 else at(y, 4)
            p = np.array((d[0] * at(y, 2) * 0.94, y - d[2] * up * at(y, 5), at(y, 1) + d[2] * up * 0.94))
            # Lông gáy dựng cao nhất, xuôi về phía đuôi.
            k = h * (0.075 + 0.085 * math.exp(-((y - 0.40) / 0.22) ** 2) + 0.012 * (-1) ** i)
            root.append(p), tip.append(p + d * k + np.array((0, -lay, 0))), w.append(along(y))
        wisp(m, root, tip, w, u0)
    # Yếm lông dưới cổ và bụng, má, sau khuỷu, sau đùi, đuôi.
    ys = np.linspace(-0.30, 0.56, 6)
    root = [np.array((0, y + at(y, 4) * at(y, 5), at(y, 1) - at(y, 4) * 0.95)) for y in ys]
    wisp(m, root, [p + (0, -0.05, -0.045 - 0.06 * T.step(0.05, 0.45, y)) for p, y in zip(root, ys)], [along(y) for y in ys], 0.5)
    for x in (-1, 1):
        H = [{"head": 1.0}] * 3
        root = [(x * 0.080, 0.650, 1.055), (x * 0.092, 0.690, 0.995), (x * 0.070, 0.690, 0.935)]
        wisp(m, root, [np.array(p) + (x * 0.055, -0.085, dz) for p, dz in zip(root, (0.02, -0.02, -0.06))], H, 0.25 if x > 0 else 0.0)
        s = "r" if x > 0 else "l"
        for leg, back, i in (("fore", 0.045, 1), ("hind", 0.075, 0)):
            a, b = np.array(JOINTS[leg][i]), np.array(JOINTS[leg][i + 1])
            pts = [a + (b - a) * t + (0, -back * (1 - 0.4 * t), 0) for t in (0.05, 0.5, 0.95)]
            pts = [np.array((x * p[0], p[1], p[2])) for p in pts]
            wisp(m, pts, [p + (0, -0.075, -0.045) for p in pts], [{f"{leg}_{('upper', 'lower')[i]}_{s}": 1.0}] * 3, 0.5)
    tail = np.array([(0, -0.58, 0.785), (0, -0.74, 0.700), (0, -0.88, 0.62), (0, -1.00, 0.55)])
    w = [blend(("hips", .3), ("tail_1", .7)), {"tail_1": .5, "tail_2": .5}, {"tail_2": 1.0}, {"tail_2": 1.0}]
    for d in ((0, -0.02, 0.085), (0, -0.09, -0.100), (0.085, -0.05, 0), (-0.085, -0.05, 0)):
        wisp(m, tail + np.array(d) * 0.35, tail + np.array(d) * (1.35, 1.35, 1.35) + np.array((0, -0.05, -0.03)), w, 0.25 if d[2] else 0.75)


COAT = [(0.18, (0.100, 0.165, 0.255)), (0.40, (0.290, 0.415, 0.540)), (0.58, (0.570, 0.700, 0.800)), (0.80, (0.880, 0.945, 0.985))]


def frost_veins(w, h, seed):
    """Mạch sương sáng mảnh chạy dưới lông."""
    n = np.abs(T.fbm_tile(w, h, 5, 5, 3, seed) - 0.5)
    return (1 - T.step(0.004, 0.030, n)) * T.step(0.45, 0.62, T.fbm_tile(w, h, 4, 4, 3, seed + 9))


def coat(u, v, w, h, seed, shade, rows=16, strands=30):
    c, k, r, m = fur(u, v, w, h, seed, COAT, strands, rows)
    c = tone(c, shade)
    vein = frost_veins(w, h, seed + 40)
    glow = np.clip(vein * 0.75 + 0.06 + 0.10 * T.step(0.62, 0.85, c.mean(-1)), 0, 1)
    return T.mix(c, (0.62, 0.90, 1.0), vein * 0.6), k, r, m, glow[..., None] * FROST


def paint_flank(u, v, w, h):
    """u = 0.5 là sống lưng: lưng sẫm, bụng trắng."""
    back = np.exp(-((u - 0.5) / 0.17) ** 2)
    return coat(u, v, w, h, 5, 1.12 - 0.50 * back)


def paint_face(u, v, w, h):
    c, k, r, m, e = coat(u, v, w, h, 17, 1.05 - 0.38 * np.exp(-((u - 0.5) / 0.13) ** 2), 12, 24)
    nose = v > 0.93
    lip = (np.abs(np.abs(u - 0.5) - 0.30) < 0.03) & (v > 0.5)
    mask = np.exp(-(((np.abs(u - 0.5) - 0.13) / 0.07) ** 2 + ((v - 0.50) / 0.09) ** 2))
    c = tone(c, (1 - 0.9 * nose) * (1 - 0.7 * lip) * (1 - 0.75 * mask))
    return c, k, r, m, e * ((1 - nose) * (1 - mask))[..., None]


def paint_leg(u, v, w, h):
    c, k, r, m, e = coat(u, v, w, h, 29, 0.78 + 0.34 * v, 13, 13)
    toe = (v < 0.12) & (np.abs(((u * 6) % 1) - 0.5) > 0.42)
    return tone(c, 1 - 0.6 * toe), k, r, m, e


def paint_wisp(u, v, w, h):
    """Tua lông: gốc đặc trùng màu thân, ngọn thưa dần thành sợi sáng xanh."""
    y, x = np.mgrid[0:h, 0:w]
    p = np.stack([x / w * 26 + 1.6 * v, v * 1.6, np.zeros((h, w))], -1)
    s = T.noise3(p, 1.0, 51, (26, 3, 0)) * 0.6 + T.noise3(p * [2, 1, 1], 1.0, 52, (52, 3, 0)) * 0.4
    c = T.mix(T.ramp(np.clip(s, 0, 1), COAT), (0.66, 0.90, 1.0), T.step(0.25, 0.9, v) * 0.75)
    alpha = s > 0.16 + 0.52 * v ** 1.1
    glow = T.step(0.15, 0.95, v)[..., None] * FROST * (0.45 + 0.75 * s)[..., None]
    return c, s * 2, np.full((h, w), 0.9), np.zeros((h, w)), np.clip(glow, 0, 1), alpha


def ice_wolf():
    S.reset()
    a = Atlas()
    for rect, fn in ((FLANK, paint_flank), (FACE, paint_face), (LEG, paint_leg), (TAIL, lambda u, v, w, h: coat(u, 1 - v, w, h, 37, 0.95, 9, 16)), (WISP, lambda *q: paint_wisp(*q)[:5]),
                     (EYE, lambda u, v, w, h: (np.ones((h, w, 3)) * (0.75, 0.95, 1.0), u * 0, u * 0 + 0.4, u * 0, np.ones((h, w, 3)) * (0.70, 0.95, 1.0)))):
        a.put(rect, fn)
    alb, nor, orm = a.maps()
    alpha = np.ones((256, 256))
    rows, cols = slice(round((1 - WISP[3]) * 256), round((1 - WISP[1]) * 256)), slice(round(WISP[0] * 256), 256)
    h, w = rows.stop - rows.start, cols.stop - cols.start
    y, x = np.mgrid[0:h, 0:w] + 0.5
    alpha[rows, cols] = paint_wisp(x / w, 1 - y / h, w, h)[5]
    mat = S.material("spirit", np.concatenate([alb, alpha[..., None]], -1), normal=nor, orm=orm, emission=a.emi, emission_strength=1.6, cutout=True, prefix="ice_wolf")
    m = Mesh()
    body(m), mane(m)
    for s in "rl":
        legs(m, s)
    rig = Rig(bones())
    rig.skin("ice_wolf", m, {"spirit": mat}, ao=(0.20, 0.55), loose=("tail_1", "tail_2"))
    A.make(wolf_anim.Wolf(rig, JOINTS), wolf_anim.CLIPS)
    return S.export("ice_wolf", animated=True, tint=True, import_params=A.import_params(wolf_anim.LOOPS))


BUILD = {"ice_wolf": ice_wolf}
