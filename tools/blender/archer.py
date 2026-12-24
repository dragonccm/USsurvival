"""Cung thủ xương: bộ xương trơ, mũ sắt nứt, sót lại đai da, một miếng vai, bao tên và cây cung gỗ thuỷ tùng.
Xương `bowstring` (con của hand_l) kéo giữa dây; xương `arrow` (con của hand_r) đặt gốc ở mũi tên, -Z theo hướng bay."""
import math
import numpy as np
import archer_anim
import archer_paint as P
import lib_anim as A
import lib_scene as S
from archer_paint import BONE, BOW, HELM, HIDE, SKULL, STRIP
from lib_human import Human, blend, skirt, spine_w
from lib_mesh import Mesh, ring, tube
from lib_rig import Rig

BODY = Human(shoulder=(0.190, -0.012, 1.450), upper=(0.210, -0.014, -0.215), lower=(0.180, 0.041, -0.196),
             hip=(0.100, 0, 0.925), knee=(0.116, 0.014, 0.505), ankle=(0.128, -0.018, 0.098), hand=1.05)
HW = {"head": 1.0}
NOCK = 0.17                                       # dây nghỉ cách tay cầm cung
STRING = BODY.held(-NOCK, 0.0, hand="l")
TIP = BODY.held(0.0, archer_anim.ARROW, hand="r")   # tên cầm dọc nắm tay khi không ngắm


def bones():
    b = BODY.bones(skirt=True)
    d = np.array(BODY.hand_dir)
    b["bowstring"] = (STRING, tuple(np.array(STRING) + np.array(BODY.grip_axis) * (-1, 1, 1) * 0.08), "hand_l", None)
    b["arrow"] = (TIP, tuple(np.array(TIP) + d * 0.08), "hand_r", tuple(-BODY.grip_axis))
    return b


def stick(m, path, radii, w, n=5, rect=BONE):
    m.loft(tube(path, radii, n, ref=(0, 1, 0.02)), rect, "bone", weights=w if isinstance(w, list) else [w] * len(path))


def spine(m):
    pts = [(0, -0.040, 0.95), (0, -0.030, 1.04), (0, -0.026, 1.12), (0, -0.034, 1.20), (0, -0.056, 1.29), (0, -0.066, 1.38), (0, -0.046, 1.47), (0, -0.018, 1.545), (0, -0.004, 1.60)]
    path, rad, w = [], [], []
    for a, b in zip(pts, pts[1:]):
        for t, r in ((0.12, 0.031), (0.62, 0.020)):
            p = np.array(a) + (np.array(b) - a) * t
            path.append(p), rad.append((r, r * 1.15)), w.append(spine_w(p[2]))
    stick(m, path, rad, w, 6)
    # Chậu: hai cánh xương loe ra và xương cùng.
    for x in (-1, 1):
        r = [[(x * a, y, z) for a, y, z in q] for q in (((0.020, -0.062, 0.99), (0.020, -0.050, 0.90), (0.028, -0.030, 0.90), (0.028, -0.040, 0.99)),
                                                        ((0.090, -0.050, 1.055), (0.085, -0.025, 0.905), (0.090, 0.000, 0.905), (0.098, -0.028, 1.055)),
                                                        ((0.140, 0.010, 1.050), (0.118, 0.005, 0.915), (0.112, 0.028, 0.915), (0.128, 0.022, 1.045)),
                                                        ((0.105, 0.070, 0.985), (0.050, 0.055, 0.890), (0.048, 0.070, 0.900), (0.095, 0.082, 0.985)))]
        m.loft(r, BONE, "bone", weights=[{"hips": 1.0}] * 4, cap1=True, flip=x > 0)


def ribs(m):
    """Sáu đôi sườn cong từ cột sống ra trước nối vào xương ức."""
    for i in range(6):
        z, wide = 1.455 - i * 0.050, (0.105, 0.135, 0.150, 0.155, 0.150, 0.132)[i]
        end = (0.022, 0.094 + 0.004 * i, z - 0.075) if i < 5 else (0.075, 0.078, z - 0.080)
        for x in (-1, 1):
            broken = i == 3 and x == 1
            path = [(x * 0.018, -0.070, z), (x * wide * 0.72, -0.092, z + 0.006), (x * wide, -0.012, z - 0.030), (x * wide * 0.80, 0.062, z - 0.060), (x * end[0], end[1], end[2])]
            path = path[:3] if broken else path
            stick(m, path, [(0.0085, 0.013)] * (len(path) - 1) + [(0.004, 0.006) if broken else (0.008, 0.011)], {"chest": 1.0} if i < 4 else spine_w(z), 3)
    stick(m, [(0, 0.086, 1.42), (0, 0.108, 1.34), (0, 0.112, 1.20)], [(0.022, 0.009), (0.020, 0.008), (0.008, 0.005)], {"chest": 1.0}, 4)
    for x, s in ((1, "r"), (-1, "l")):
        # Xương đòn và bả vai.
        stick(m, [(x * 0.02, 0.078, 1.435), (x * 0.10, 0.060, 1.468), (x * 0.185, 0.0, 1.475)], [0.010, 0.009, 0.013], [{"chest": 1.0}, blend(("chest", .6), (f"shoulder_{s}", .4)), {f"shoulder_{s}": 1.0}], 4)
        ids = [m.vert(p, blend(("chest", .5), (f"shoulder_{s}", .5))) for p in ((x * 0.185, -0.030, 1.470), (x * 0.060, -0.098, 1.450), (x * 0.085, -0.112, 1.290))]
        ids += [m.vert(np.array(m.verts[i]) + (0, 0.014, 0), m.weights[i]) for i in ids]
        for f in ((0, 1, 2), (5, 4, 3)):
            f = f if x > 0 else f[::-1]
            m.face([ids[k] for k in f], [(BONE[0] + .02 * k, .3 + .05 * k) for k in range(3)], "bone")


def limbs(m, s):
    x = 1 if s == "r" else -1
    f = lambda p: (x * p[0], p[1], p[2])
    knob = lambda a, b, w, r0, r1, thin, off=(0, 0, 0), n=5: stick(m, [f(np.array(a) + (np.array(b) - a) * t + off) for t in (0.0, 0.07, 0.22, 0.75, 0.93, 1.0)], [r0 * 0.7, r0, thin, thin, r1, r1 * 0.7], w, n)
    H = BODY
    knob(H.shoulder, H.elbow + (H.elbow - H.shoulder) * 0.04, {f"upper_arm_{s}": 1.0}, 0.030, 0.026, 0.014)
    for o, r in ((0.013, 0.012), (-0.013, 0.010)):
        knob(H.elbow, H.wrist, {f"forearm_{s}": 1.0}, 0.017, 0.016, r * 0.75, H.grip_axis * o, 4)
    knob(H.hip, H.knee - (0, 0, 0.012), {f"thigh_{s}": 1.0}, 0.034, 0.038, 0.018)
    knob(H.knee, H.ankle, {f"shin_{s}": 1.0}, 0.034, 0.024, 0.016)
    knob(H.knee + (0.026, -0.012, -0.03), H.ankle + (0.020, -0.010, 0.0), {f"shin_{s}": 1.0}, 0.012, 0.014, 0.008, (0, 0, 0), 4)
    # Bàn chân: gót và ba tia ngón.
    foot = {f"foot_{s}": 1.0}
    a = H.ankle
    stick(m, [f(a + (0, -0.050, -0.088)), f(a + (0, -0.032, -0.060)), f(a + (0, 0.030, -0.030)), f(a + (0.004, 0.080, -0.066))], [0.012, 0.026, 0.024, 0.026], foot)
    for dx in (-0.024, 0.002, 0.028):
        stick(m, [f(a + (dx * 0.5, 0.060, -0.066)), f(a + (dx, 0.130, -0.082)), f(a + (dx * 1.3, 0.195, -0.088))], [0.011, 0.010, 0.006], foot, 3)
    # Bàn tay: khối cổ tay, bốn ngón co quanh tâm nắm, ngón cái.
    h, q = {f"wrist_{s}": 1.0}, H.hand_size
    o, d, inn, g = H.wrist, H.hand_dir * q, H.palm_in * q, H.grip_axis * q
    stick(m, [f(o - d * 0.004), f(o + d * 0.026), f(o + d * 0.050)], [(0.018, 0.022), (0.016, 0.026), (0.010, 0.020)], h)
    for k in range(4):
        e = g * (0.033 - 0.022 * k)
        stick(m, [f(o + d * 0.040 + e * 0.7), f(o + d * 0.094 + e), f(o + d * 0.122 + e + inn * 0.020), f(o + d * 0.106 + e + inn * 0.054), f(o + d * 0.078 + e + inn * 0.058)], [0.008, 0.0095, 0.009, 0.008, 0.005], h, 3)
    stick(m, [f(o + d * 0.020 + g * 0.022 + inn * 0.010), f(o + d * 0.058 + g * 0.050 + inn * 0.026), f(o + d * 0.092 + g * 0.044 + inn * 0.048)], [0.010, 0.009, 0.006], h, 3)


def skull(m):
    n = 12
    spec = ((1.606, 0.040, 0.050, 0.012), (1.632, 0.058, 0.078, 0.014), (1.660, 0.068, 0.088, 0.010), (1.690, 0.071, 0.090, 0.006), (1.722, 0.080, 0.100, 0.002), (1.770, 0.080, 0.102, -0.006), (1.815, 0.062, 0.082, -0.010), (1.842, 0.022, 0.030, -0.012))
    push = {(3, 5): -0.026, (3, 7): -0.026, (3, 6): -0.004, (2, 6): -0.014, (4, 5): 0.004, (4, 7): 0.004, (1, 6): 0.012, (2, 4): 0.004, (2, 8): 0.004}
    rings = []
    for i, (z, a, b, y) in enumerate(spec):
        r = [list(p) for p in ring((0, y, z), a, b, n, 2.15)]
        for j in range(n):
            r[j][1] += push.get((i, j), 0.0)
        rings.append(r)
    m.loft(rings, SKULL, "bone", weights=[HW] * len(spec), v=[(z - 1.606) / 0.236 for z, *_ in spec], cap0=True, cap1=True)
    # Hàm dưới há hé.
    jaw = [(-0.064, -0.010, 1.655), (-0.056, 0.040, 1.590), (0, 0.092, 1.572), (0.056, 0.040, 1.590), (0.064, -0.010, 1.655)]
    m.loft(tube(jaw, [(0.008, 0.012), (0.012, 0.013), (0.015, 0.014), (0.012, 0.013), (0.008, 0.012)], 5, ref=(0, 0, 1)), BONE, "bone", weights=[HW] * 5)
    for x in (-1, 1):
        c = np.array((x * 0.031, 0.074, 1.690))
        rim = [m.vert(c + (0.011 * math.cos(a), 0, 0.010 * math.sin(a)), HW) for a in np.arange(5) * math.tau / 5]
        m.fan(rim, (0, 0, 1, 1), 0.5, "eyes", rev=True)
        m.verts[-1] = tuple(c + (0, 0.007, 0))


def remains(m):
    """Mũ nứt, đai và tua da, một miếng vai phải, bao tên sau lưng."""
    spec = ((1.735, 0.092, 0.114, 0.002), (1.775, 0.091, 0.113, -0.002), (1.830, 0.070, 0.088, -0.006), (1.872, 0.010, 0.012, -0.010))
    rings = []
    for i, (z, a, b, y) in enumerate(spec):
        r = [list(p) for p in ring((0, y, z), a, b, 10, 2.1)]
        if i < 2:
            for j, dz in ((3, 0.052), (4, 0.030)) if i == 0 else ((3, 0.018),):
                r[j][2] += dz
        rings.append(r)
    m.loft(rings, HELM, "gear", weights=[HW] * 4, v=[0, 0.3, 0.7, 1])
    rag = [-0.10, 0.03, -0.02, 0.06, -0.07, 0.04, 0.05, -0.05, 0.02, -0.09, 0.05, 0.00]
    skirt(m, ((1.01, 0.158, 0.112, 0.0), (0.95, 0.166, 0.122, 0.1), (0.84, 0.182, 0.142, 0.75), (0.70, 0.204, 0.166, 1.0), (0.93, 0.158, 0.114, 0.2)), STRIP, sides=12, folds=6, fold=0.05, ragged=lambda j: rag[j], mat="gear", v=[1, .82, .5, 0, .2])
    sh = BODY.shoulder
    w = [blend(("shoulder_r", .5), ("upper_arm_r", .5))] * 2 + [{"upper_arm_r": 1.0}] * 2
    up = BODY.elbow - sh
    m.loft(tube([sh - up * 0.16, sh + up * 0.02, sh + up * 0.26, sh + up * 0.46], [(0.030, 0.032), (0.058, 0.064), (0.068, 0.076), (0.074, 0.082)], 7, ref=(0, 1, 0)), HIDE, "gear", weights=w)
    # Dây đeo chéo ngực và bao tên.
    strap = [(-0.150, -0.07, 1.46), (-0.095, 0.075, 1.455), (0.020, 0.125, 1.32), (0.140, 0.080, 1.18), (0.120, -0.06, 1.13), (-0.02, -0.125, 1.28), (-0.150, -0.07, 1.46)]
    m.loft(tube(strap, [(0.020, 0.005)] * 7, 4, ref=(0.5, 0.0, 0.86)), HIDE, "gear", weights=[{"chest": 1.0}] * 7)
    a, b = np.array((0.095, -0.165, 1.12)), np.array((-0.105, -0.175, 1.56))
    m.loft(tube([a, a + (b - a) * 0.5, b], [0.040, 0.048, 0.056], 7, ref=(0, 1, 0)), HIDE, "gear", weights=[{"chest": 1.0}] * 3, cap0=True)
    for i in range(4):
        e = np.array((0.020 * math.cos(i * 1.7), 0.020 * math.sin(i * 1.7), 0))
        d = (b - a) / np.linalg.norm(b - a)
        base = b + e - d * 0.02
        stick(m, [base, base + d * (0.10 + 0.02 * (i % 2)) + e * 0.5], [0.006, 0.006], {"chest": 1.0}, 3)
        q = [base + d * 0.03 + e * .2, base + d * 0.13 + e * .5]
        u = np.array((math.cos(i * 1.3), math.sin(i * 1.3), 0)) * 0.018
        for sgn in (1, -1):
            ids = [m.vert(p, {"chest": 1.0}) for p in (q[0] - u, q[0] + u, q[1] + u, q[1] - u)][::sgn]
            m.face(ids, [(STRIP[0] + .02, .3), (STRIP[0] + .1, .3), (STRIP[0] + .1, .4), (STRIP[0] + .02, .4)], "gear")


def bow(m):
    """Cánh cung cong về phía người bắn; dây ba điểm, điểm giữa theo xương bowstring."""
    W = {"hand_l": 1.0}
    at = lambda d, s: BODY.held(d, s, hand="l")
    path = [(-0.155, -0.70), (-0.150, -0.665), (-0.075, -0.46), (-0.015, -0.22), (0.0, -0.07), (0.0, 0.07), (-0.015, 0.22), (-0.075, 0.46), (-0.150, 0.665), (-0.155, 0.70)]
    rad = [0.005, 0.010, 0.013, 0.017, 0.0175, 0.0175, 0.017, 0.013, 0.010, 0.005]
    m.loft(tube([at(*p) for p in path], rad, 5, ref=(0.3, 1, 0.2)), BOW, "gear", weights=[W] * 10, v=[i / 9 for i in range(10)], cap0=True, cap1=True)
    m.loft(tube([at(-0.150, -0.668), STRING, at(-0.150, 0.668)], [0.0035] * 3, 3, ref=(0.3, 1, 0.2)), (BOW[0], .98, BOW[0] + .02, 1), "gear", weights=[W, {"bowstring": 1.0}, W])


def build():
    m = Mesh()
    spine(m), ribs(m), skull(m), remains(m), bow(m)
    for s in "rl":
        limbs(m, s)
    return m


def skeleton_archer():
    S.reset()
    rig = Rig(bones())
    rig.skin("skeleton_archer", build(), P.materials(), ao=(0.16, 0.40), loose=("hand_l", "bowstring"))
    A.make(A.Clip(rig, BODY, skirt=True), archer_anim.CLIPS)
    return S.export("skeleton_archer", animated=True, tint=True, import_params=A.import_params(archer_anim.LOOPS))


BUILD = {"skeleton_archer": skeleton_archer}
