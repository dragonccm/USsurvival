"""Ba bệ thờ cổ rune (lửa, băng, sấm) và linh ảnh völva bên bia đá.
Mặt trước để trống cho người chơi bước lên. Rune lơ lửng ở cao 1,75 trên bệ, khớp RuneShrine.RUNE_AT."""
import math
import numpy as np
import lib_bake as B
import lib_carve as C
import lib_scene as S
import lib_tex as T
from frost_altar import veins
from lib_mesh import Mesh, ring, tube
from stones import finish, shade

FIRE, FROST, STORM = np.array((1.0, 0.30, 0.05)), np.array((0.14, 0.70, 1.0)), np.array((0.55, 0.28, 1.0))
TOP = 0.56          # mặt bậc trên
PLINTH = 1.12       # mặt bệ


def shrine(name, seed, spikes, tint, rune, vein_scale):
    S.reset()
    rng = np.random.default_rng(seed)
    m = Mesh()
    # Kè chìm sâu 1,6 m để đứng được trên sườn dốc.
    for z0, z1, r in ((-1.6, 0.28, 2.15), (0.24, TOP, 1.62)):
        lip = [[(x + rng.uniform(-0.04, 0.04), y + rng.uniform(-0.04, 0.04), z) for x, y, z in ring((0, 0, z), q, q, 14)]
               for z, q in ((z0, r + 0.12), (z1 - 0.06, r), (z1, r - 0.07))]
        m.loft(lip, (0, 0, 1, 1), "stone", cap1=True)
    m.loft([ring((0, 0, z), r, r, 8, 2.6) for z, r in ((TOP - 0.05, 0.50), (TOP + 0.12, 0.36), (PLINTH - 0.16, 0.33), (PLINTH - 0.10, 0.47), (PLINTH, 0.45))], (0, 0, 1, 1), "stone", cap1=True)
    for path, radii in spikes(rng):
        m.shell(tube(path, radii, 6, ref=(0.13, 0.09, 1) if abs(path[1][2] - path[0][2]) < 0.2 else (path[0][0], path[0][1], 0.01)), (0, 0, 1, 1), "stone", cap1=True)
    ob = m.to_object(name, {})
    shade(ob, 36)
    B.unwrap(ob, 60, 0.006)

    def carve(pos, nrm):
        x, y, z = pos[..., 0], pos[..., 1], pos[..., 2]
        r, a = np.hypot(x, y), np.arctan2(y, x)
        flat = nrm[..., 2] > 0.7
        circle = C.rune_line((a + math.pi) * 1.88, r - 1.88, 2 * math.pi * 1.88, 0.27, seed + 6) * flat * (z < 0.4)
        halo = (1 - T.step(0.012, 0.03, np.abs(r - 1.20))) * flat * (z > 0.4) * (z < 0.8)
        # Chữ rune lớn của bệ này khắc ngay chỗ người chơi bước lên.
        mark = C.strokes((-x + 0.17) / 0.34, (y - 0.68) / -0.42 + 1.0, C.RUNES[rune], 0.10) * flat * (z > 0.4) * (z < 0.8) * (np.abs(x) < 0.3)
        v = veins(pos, seed + 40, vein_scale) * (r > 0.55) * (z > 0.3)
        tip = T.step(2.2, 3.6, z) * 0.35
        glow = np.clip(circle * 0.8 + halo + mark + v * 0.9 + tip * v, 0, 1)
        return np.maximum(np.maximum(circle, halo), np.maximum(mark, v * 0.6)), glow[..., None] * tint
    return finish(ob, name, 256, seed, 2.4, carve=carve, moss=0.35, moss_top=0.10, relief=2.4)


def around(count, gap=72):
    """Góc quanh bệ, chừa phía trước (+Y) một quãng gap độ mỗi bên."""
    for i in range(count):
        yield math.radians(90 + gap + (360 - 2 * gap) * i / (count - 1))


def claws(rng):
    """Bốn móng đá cong chụm lại trên ngọn lửa."""
    for a in around(5, 62):
        c, s, h = math.cos(a), math.sin(a), rng.uniform(0.92, 1.08)
        path = [(c * r, s * r, z * h) for r, z in ((1.22, 0.45), (1.50, 1.20), (1.42, 2.10), (1.02, 2.90), (0.48, 3.42))]
        yield path, (0.25, 0.23, 0.18, 0.11, 0.02)


def blades(rng):
    """Lăng trụ thẳng như băng vỡ, cao dần về sau."""
    for i, a in enumerate(around(7, 58)):
        c, s = math.cos(a), math.sin(a)
        h = 1.7 + 1.9 * math.sin(math.pi * (i + 0.5) / 7) + rng.uniform(-0.25, 0.25)
        lean = rng.uniform(0.02, 0.13)
        yield [(c * (1.25 + lean * z), s * (1.25 + lean * z), 0.4 + z) for z in (0.0, h * 0.78, h)], (0.27, 0.22, 0.015)


def thorns(rng):
    """Gai gãy khúc như tia sét mọc từ đất."""
    for i, a in enumerate(around(5, 60)):
        c, s = math.cos(a), math.sin(a)
        h = 2.6 + 1.3 * math.sin(math.pi * i / 4)
        path = []
        for k, t in enumerate((0.0, 0.30, 0.52, 0.78, 1.0)):
            side = (0.20 if k % 2 else -0.16) * (0 if k == 0 else 1)
            r = 1.22 + 0.42 * t
            path.append((c * r - s * side, s * r + c * side, 0.4 + h * t))
        yield path, (0.24, 0.20, 0.17, 0.11, 0.015)


def volva():
    """Bà tiên tri trùm áo choàng, cầm gậy seiðr. Chỉ cần hình khối: chất linh ảnh do shader vẽ."""
    S.reset()
    m = Mesh()
    ragged = lambda a: 1 + 0.10 * math.sin(a * 9) + 0.05 * math.sin(a * 4 + 1)
    folds = lambda a: 1 + 0.05 * math.sin(a * 9)
    robe = [ring((0, -0.10, 0.02), 0.52, 0.56, 18, 2.0, bump=ragged), ring((0, -0.06, 0.45), 0.40, 0.42, 18, 2.0, bump=folds), ring((0, -0.02, 0.95), 0.29, 0.27, 18, 2.0, bump=folds),
            ring((0, 0.0, 1.28), 0.31, 0.22, 18), ring((0, 0.0, 1.44), 0.25, 0.18, 18), ring((0, 0.0, 1.52), 0.13, 0.13, 18)]
    m.shell(robe, (0, 0, 1, 0.7), "robe")
    hood = [ring((0, 0.0, 1.45), 0.19, 0.17, 12), ring((0, 0.02, 1.60), 0.17, 0.18, 12), ring((0, 0.03, 1.74), 0.155, 0.175, 12), ring((0, -0.01, 1.87), 0.10, 0.12, 12), ring((0, -0.09, 1.95), 0.02, 0.03, 12)]
    m.shell(hood, (0, 0.7, 1, 1), "robe", cap1=True)
    m.shell(tube([(0, 0.150, 1.66), (0, 0.215, 1.66)], (0.115, 0.085), 8, ref=(0, 0, 1), aspect=1.25), (0, 0, 1, 1), "dark", cap1=True)
    for x in (-0.040, 0.040):
        ids = [m.vert(p) for p in ((x - 0.022, 0.222, 1.675), (x, 0.222, 1.688), (x + 0.022, 0.222, 1.675), (x, 0.222, 1.664))]
        m.face(ids, [(0, 0), (0, 1), (1, 1), (1, 0)], "eyes")
    for x in (-1, 1):
        sleeve = [(x * 0.24, 0.02, 1.36), (x * 0.33, 0.16, 1.14), (x * (0.25 if x > 0 else 0.12), 0.38, 1.12)]
        m.shell(tube(sleeve, (0.10, 0.105, 0.13), 7, ref=(0, 0, 1)), (0, 0.2, 1, 0.6), "robe", cap1=True)
    m.shell(tube([(0.27, 0.42, 0.02), (0.26, 0.42, 1.2), (0.28, 0.42, 2.02)], (0.022, 0.020, 0.018), 5, ref=(0, 1, 0)), (0, 0, 1, 1), "robe")
    curl = [(0.28 + 0.13 * (1 - t * 0.7) * math.sin(t * 8) , 0.42, 2.02 + 0.16 - 0.16 * (1 - t * 0.7) * math.cos(t * 8)) for t in np.linspace(0, 1, 10)]
    m.shell(tube(curl, [0.02] * 10, 4, ref=(0, 1, 0)), (0, 0, 1, 1), "eyes")
    flat = np.ones((8, 8, 3)) * 0.5
    ob = m.to_object("volva", {k: S.material(k, flat, prefix="volva_" + k) for k in ("robe", "dark", "eyes")})
    shade(ob, 60)
    ob.data.uv_layers.active.name = "UVMap"
    return S.export("volva")


BUILD = {"shrine_fire": lambda: shrine("shrine_fire", 31, claws, FIRE, 5, 1.4),
         "shrine_frost": lambda: shrine("shrine_frost", 47, blades, FROST, 10, 1.9),
         "shrine_storm": lambda: shrine("shrine_storm", 59, thorns, STORM, 2, 1.7), "volva": volva}
