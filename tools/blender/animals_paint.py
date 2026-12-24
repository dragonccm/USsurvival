"""Vẽ lông thú vào một atlas 256 px: lông thân trải UV, móng/mắt/mũi/sừng lấy ô màu ở dải dưới cùng."""
import math
import bpy
import numpy as np
import beasts_coat as C
import lib_bake as B
import lib_scene as S
import lib_tex as T

N = 256
STRIP = 0.07  # phần đáy atlas dành cho các ô màu
SWATCH = {"hoof": 0.06, "eye": 0.18, "white": 0.30, "nose": 0.42}  # tâm ô theo u
HORN = (0.52, 0.98)  # dải sừng: gốc -> ngọn
REGION = {"Main": "main", "Main_Light": "light", "Main_Dark": "dark", "Grey": "dark", "Hooves": "hoof", "Horns": "horn",
          "Muzzle": "nose", "Nose": "nose", "Black": "nose", "Eyes": "eye", "Eyes_Black": "eye", "Eye_Black": "eye",
          "Eye_Lighter": "main", "Eye_White": "white",
          "Material": "main", "Material.003": "light", "Material.010": "dark", "Material.001": "hoof", "Material.011": "eye"}
RUNE = np.array((0.24, 0.92, 0.88))
# main/light/dark là (tối, sáng) của lông; ao = mức tối nhất ở chỗ khuất.
COAT = {
    "deer": {"main": ((0.36, 0.19, 0.085), (0.67, 0.41, 0.21)), "light": ((0.66, 0.53, 0.38), (0.90, 0.80, 0.64)), "dark": ((0.12, 0.07, 0.05), (0.27, 0.17, 0.11)),
             "hoof": (0.12, 0.09, 0.08), "nose": (0.08, 0.06, 0.06), "horn": ((0.4, 0.3, 0.2), (0.8, 0.7, 0.5))},
    "stag": {"main": ((0.20, 0.105, 0.065), (0.47, 0.27, 0.15)), "light": ((0.56, 0.47, 0.37), (0.86, 0.79, 0.67)), "dark": ((0.09, 0.055, 0.05), (0.20, 0.13, 0.10)),
             "hoof": (0.10, 0.08, 0.08), "nose": (0.07, 0.05, 0.05), "horn": ((0.30, 0.22, 0.16), (0.93, 0.95, 0.85))},
    "fox": {"main": ((0.55, 0.19, 0.045), (0.93, 0.47, 0.13)), "light": ((0.72, 0.63, 0.52), (0.97, 0.92, 0.82)), "dark": ((0.07, 0.05, 0.05), (0.21, 0.14, 0.12)),
            "hoof": (0.1, 0.08, 0.08), "nose": (0.06, 0.05, 0.05), "horn": ((0.5, 0.5, 0.5), (0.5, 0.5, 0.5))},
    "wolf": {"main": ((0.17, 0.17, 0.20), (0.46, 0.45, 0.47)), "light": ((0.50, 0.47, 0.44), (0.80, 0.77, 0.71)), "dark": ((0.08, 0.08, 0.10), (0.20, 0.20, 0.23)),
             "hoof": (0.1, 0.09, 0.09), "nose": (0.05, 0.05, 0.06), "horn": ((0.5, 0.5, 0.5), (0.5, 0.5, 0.5))},
    "bull": {"main": ((0.13, 0.065, 0.040), (0.36, 0.20, 0.115)), "light": ((0.33, 0.20, 0.11), (0.62, 0.43, 0.25)), "dark": ((0.07, 0.04, 0.03), (0.17, 0.10, 0.07)),
             "hoof": (0.12, 0.09, 0.07), "nose": (0.17, 0.12, 0.11), "horn": ((0.74, 0.66, 0.50), (0.13, 0.10, 0.09))},
}


COAT.update(C.COAT)


def region_names(ob):
    """Vùng của từng ô vật liệu, tra từ tên vật liệu gốc."""
    return [REGION[m.name] for m in ob.data.materials]


def unwrap(ob, region):
    me = ob.data
    me.uv_layers.new(name="UVMap")
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    fur = np.isin(region, ("main", "light", "dark"))
    me.polygons.foreach_set("select", fur)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_mode(type="FACE")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.006, scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=0.006, rotate=True, shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)
    uv = me.uv_layers.active.data
    for p in me.polygons:
        for li in p.loop_indices:
            if fur[p.index]:
                uv[li].uv.y = STRIP + (1 - STRIP) * uv[li].uv.y
            elif region[p.index] != "horn":
                uv[li].uv = SWATCH[region[p.index]], STRIP * 0.45
    return fur


def horn_uv(ob, faces, reach):
    """u chạy từ gốc tới ngọn theo reach(điểm) trong [0, 1]."""
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    uv = ob.data.uv_layers.active.data
    for p in faces:
        for li, vi in zip(p.loop_indices, p.vertices):
            t = reach(ob.data.vertices[vi].co)
            uv[li].uv = HORN[0] + (HORN[1] - HORN[0]) * t, STRIP * (0.2 + 0.5 * ((vi * 7) % 5) / 5)


def vertex_share(ob, region, name):
    """Phần mặt quanh mỗi đỉnh thuộc vùng name, để ranh giới màu lông loang ra thay vì gãy theo tam giác."""
    hit, total = np.zeros(len(ob.data.vertices)), np.zeros(len(ob.data.vertices))
    for p in ob.data.polygons:
        for v in p.vertices:
            total[v] += 1
            hit[v] += region[p.index] == name
    out = hit / np.maximum(total, 1)
    edges = np.array([e.vertices for e in ob.data.edges])
    for _ in range(2):  # loang thêm hai vòng đỉnh
        acc, cnt = out.copy(), np.ones(len(out))
        for a, b in (edges.T, edges.T[::-1]):
            np.add.at(acc, a, out[b])
            np.add.at(cnt, a, 1)
        out = acc / cnt
    return out


def strands(p, seed):
    """Nhiễu kéo dài theo chiều lông: dọc thân, và rủ xuống ở chân."""
    body = T.noise3(p * [26, 6, 24], 1.0, seed) * 0.6 + T.noise3(p * [62, 14, 58], 1.0, seed + 1) * 0.4
    legs = T.noise3(p * [40, 40, 9], 1.0, seed + 3)
    down = 1 - T.step(0.25, 0.5, p[..., 2] / p[..., 2].max())
    return T.mix(body, legs, down) * 0.6 + T.fbm(p, 4.0, 3, seed + 2) * 0.4


def markings(kind, p, n, size):
    """Trả về (thêm sáng, thêm tối, nhân màu) theo vị trí: đốm, sọc lưng, yên, tất chân."""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    none = np.zeros(x.shape)
    top = T.step(0.45, 0.95, n[..., 2])
    wob = T.fbm(p, 9.0, 3, 71)
    if kind in C.MARKS:
        return C.MARKS[kind](x, y, z, n, size, wob, p)
    if kind == "deer":
        # Đốm trắng hai bên lưng, sọc sẫm dọc sống lưng.
        # Mỗi ô lưới một đốm, vị trí xê dịch.
        cell = np.stack([y * 8.5 + np.sign(x) * 3.1, z * 9.5, np.zeros(x.shape)], -1)
        cell[..., 0] += 0.5 * (np.floor(cell[..., 1]) % 2)
        ij = np.floor(cell[..., :2])
        jit = np.stack([T._hash(ij[..., 0].astype(int), ij[..., 1].astype(int), none.astype(int), s) for s in (5, 6)], -1)
        d = np.linalg.norm(cell[..., :2] - ij - 0.32 - 0.36 * jit, axis=-1)
        flank = T.step(0.80, 0.92, z / size * 1.55) * T.step(-0.62, -0.5, y) * (1 - T.step(0.30, 0.45, y))
        return (d < 0.27) * flank * 0.95, top * T.step(0.72, 0.95, 1 - np.abs(x) * 9) * flank * 0.8, 1.0
    if kind == "stag":
        # Bờm cổ và chân sẫm dần, lưng ánh đồng.
        legs = 1 - T.step(0.45, 0.95, z + (wob - 0.5) * 0.4)
        return none, legs * 0.65, 1.0 + 0.18 * top
    if kind == "fox":
        return none, none, 1.0 + 0.10 * top
    if kind == "wolf":
        saddle = T.step(0.35, 0.8, n[..., 2] + (wob - 0.5) * 0.9) * T.step(0.62, 0.74, z)
        return none, saddle * 0.75, 1.0
    stripe = top * (1 - T.step(0.05, 0.14, np.abs(x) + (wob - 0.5) * 0.1))
    mane = T.step(0.2, 0.65, y + (wob - 0.5) * 0.5) * T.step(1.0, 1.3, z)
    return np.clip(stripe * 0.9 + mane * 0.55, 0, 1), (1 - T.step(0.3, 0.7, z)) * 0.8, 1.0


def paint(kind, skin, horns, names):
    remap = C.REMAP.get(kind, {})
    region = np.array([remap.get(names[p.material_index], names[p.material_index]) for p in skin.data.polygons])
    coat = COAT[kind]
    unwrap(skin, region)
    ao = B.vertex_ao(skin, 0.35, 32, ground=0.0)
    extra = np.stack([ao, vertex_share(skin, region, "light"), vertex_share(skin, region, "dark")], -1)
    uv, pos, nrm, tv = B.corner_arrays(skin)
    me = skin.data
    fur = np.isin(region[[t.polygon_index for t in me.loop_triangles]], ("main", "light", "dark"))
    px = np.stack([uv[..., 0] * N, (1 - uv[..., 1]) * N], -1)
    img, mask = B.raster(px[fur], np.concatenate([pos, nrm, extra[tv]], -1)[fur], N, N)
    img = T.dilate(img, mask, 6)
    p, n = img[..., :3], img[..., 3:6]
    size = float(max(v.co.z for v in me.vertices))
    s = strands(p, 11)
    ragged = (s - 0.5) * 0.7
    if kind == "stag":  # mặt sẫm hẳn, chỉ yếm cổ mới sáng
        img[..., 7] *= 1 - 0.85 * T.step(1.9, 2.0, p[..., 2]) * T.step(1.12, 1.22, p[..., 1])
    more_light, more_dark, gain = markings(kind, p, n, size)
    light = np.maximum(T.step(0.38, 0.62, img[..., 7] + ragged), more_light)
    dark = np.maximum(T.step(0.38, 0.62, img[..., 8] + ragged), more_dark)
    k = np.clip((s - 0.5) * 1.6 + 0.5, 0, 1)
    tint = lambda c: T.mix(np.array(c[0]), np.array(c[1]), k)
    col = T.mix(T.mix(tint(coat["main"]), tint(coat["light"]), light), tint(coat["dark"]), dark)
    col = col * np.asarray(gain)[..., None] if np.ndim(gain) == 2 else col * gain
    # Chỗ khuất ngả lạnh, mặt ngửa ấm hơn: hợp ánh sáng huyền ảo của game.
    shade = 0.42 + 0.58 * img[..., 6]
    col = col * shade[..., None] * T.mix(np.array((0.90, 0.95, 1.12)), np.array((1.06, 1.0, 0.94)), T.step(-0.6, 0.8, n[..., 2]))
    glow = np.zeros((N, N, 3))
    strip(kind, col, glow, coat)
    emission = glow if glow.any() else None
    mat = S.material("hide", T.quantize(np.clip(col, 0, 1), 40), emission=emission, emission_strength=1.0, roughness=0.92, prefix="animal_" + kind)
    if kind == "bull":
        tips = [q for q in me.polygons if region[q.index] == "horn"]
        far = max(abs(me.vertices[v].co.x) for q in tips for v in q.vertices)
        horn_uv(skin, tips, lambda c: min(max((abs(c.x) - 0.15) / (far - 0.15), 0.0), 1.0))
    for h in horns:
        co = np.array([v.co for v in h.data.vertices])
        foot = np.array((0.0, co[co[:, 2] < co[:, 2].min() + 0.06, 1].mean(), co[:, 2].min()))
        far = np.linalg.norm(co - foot, axis=1).max()
        horn_uv(h, h.data.polygons, lambda c: float(np.linalg.norm(np.array(c) - foot) / far))
    for ob in (skin, *horns):
        ob.data.materials.clear()
        ob.data.materials.append(mat)
        ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))
    return f"phu atlas {mask.mean():.2f}"


def strip(kind, col, glow, coat):
    rows = slice(N - round(STRIP * N), N)
    h = rows.stop - rows.start
    col[rows] = 0.1
    for name, u in SWATCH.items():
        c = {"hoof": coat["hoof"], "nose": coat["nose"], "white": (0.85, 0.82, 0.76), "eye": (0.03, 0.025, 0.03)}[name]
        cols = slice(round((u - 0.06) * N), round((u + 0.06) * N))
        col[rows, cols] = c
        if name == "eye" and kind in C.GLOW_EYES:
            col[rows, cols] = glow[rows, cols] = np.array(C.GLOW_EYES[kind]) * 0.9
        elif name == "eye" and kind in C.EYES:
            col[rows, cols] = C.EYES[kind]
    a, b = round((HORN[0] - 0.02) * N), N
    t = np.clip((np.arange(a, b) + 0.5 - HORN[0] * N) / ((HORN[1] - HORN[0]) * N), 0, 1)
    y, x = np.mgrid[0:h, 0:b - a]
    grain = 0.8 + 0.4 * T.noise3(np.stack([x * 0.9, y * 0.8, np.zeros(x.shape)], -1), 1.0, 3)
    base, tip = (np.array(c) for c in coat["horn"])
    col[rows, a:b] = (base + (tip - base) * (t ** 1.2)[:, None])[None] * grain[..., None]
    if kind == "stag":
        glow[rows, a:b] = RUNE[None, None] * (0.10 + 0.90 * t ** 1.5)[None, :, None] * grain[..., None]


def fringe_material(kind):
    """Tua lông cắt alpha, mép dưới thưa dần."""
    w, h = 64, 32
    light, main = COAT[kind]["light"], COAT[kind]["main"]
    if kind in C.TUFT:
        light, main = C.TUFT[kind], C.TUFT[kind]
    lo, hi = (T.mix(np.array(a), np.array(b), 0.0 if kind == "stag" else 0.45) for a, b in zip(light, main))
    y, x = np.mgrid[0:h, 0:w] + 0.5
    v = 1 - y / h
    p = np.stack([x / w * 22, v * 1.4, np.zeros(x.shape)], -1)
    s = T.noise3(p, 1.0, 5, (22, 3, 0)) * 0.65 + T.noise3(p * [2, 1, 1], 1.0, 6, (44, 3, 0)) * 0.35
    col = T.mix(lo * 0.85, hi * 1.05, np.clip(s * 1.3 - 0.15 + 0.25 * (1 - v), 0, 1))
    alpha = (s > 0.12 + 0.55 * (1 - v) ** 1.6).astype(float)
    glow = None
    if kind in C.TUFT_GLOW:
        glow = np.array(C.TUFT_GLOW[kind])[None, None] * ((1 - v) ** 1.5 * (0.4 + 0.8 * s))[..., None]
    return S.material("fringe", np.concatenate([T.quantize(np.clip(col, 0, 1), 40), alpha[..., None]], -1), roughness=0.95, cutout=True, emission=glow, prefix=f"animal_{kind}_fringe")


def _row(points, size, way, n=6, taper=0.35):
    """Hàng tua trải đều theo đường gấp khúc points: (n điểm gốc, độ dài, hướng rủ), ngắn dần ở hai đầu."""
    pts = np.array(points, float)
    t = np.linspace(0, len(pts) - 1, n)
    at = np.stack([np.interp(t, range(len(pts)), pts[:, i]) for i in range(3)], -1)
    return [(q, size * (1.0 - taper * abs(2 * i / (n - 1) - 1)), way) for i, q in enumerate(at)]


def _bull_rows():
    rows = [_row([(0, 2.25, 1.45), (0, 1.8, 1.43), (0, 1.2, 1.07), (0, 0.5, 1.01), (0, -0.4, 1.18)], 0.34, (0, -0.25, -1), 9)]
    for x in (-1, 1):
        rows += [_row([(x * 0.18, 2.1, 1.55), (x * 0.26, 1.6, 1.42), (x * 0.42, 1.1, 1.2), (x * 0.45, 0.6, 1.1), (x * 0.36, 0.1, 1.12)], 0.30, (x * 0.12, -0.3, -1), 8),
                 _row([(x * 0.30, 1.75, 1.85), (x * 0.56, 1.2, 1.62), (x * 0.72, 0.75, 1.5), (x * 0.60, 0.3, 1.5)], 0.30, (x * 0.35, -0.3, -1), 7),
                 _row([(x * 0.36, 1.45, 2.12), (x * 0.52, 0.95, 2.1), (x * 0.5, 0.4, 2.1)], 0.26, (x * 0.55, -0.3, -1), 6)]
    # Tóc trán giữa hai sừng.
    rows += [_row([(-0.24, 2.02, 2.14), (0, 2.1, 2.24), (0.24, 2.02, 2.14)], 0.30, (0, 0.75, -0.75), 5), _row([(-0.20, 2.2, 2.0), (0, 2.26, 2.06), (0.20, 2.2, 2.0)], 0.24, (0, 0.6, -0.9), 5)]
    return rows


def _stag_rows():
    rows = [_row([(0, 1.42, 1.78), (0, 1.2, 1.32), (0, 0.95, 1.05), (0, 0.6, 1.01)], 0.20, (0, -0.2, -1), 7)]
    for x in (-1, 1):
        rows.append(_row([(x * 0.13, 1.25, 1.75), (x * 0.17, 1.1, 1.45), (x * 0.20, 0.9, 1.2), (x * 0.20, 0.62, 1.08)], 0.17, (x * 0.25, -0.35, -1), 6))
    return rows


# Hàng lông rủ (m): thú -> (dựng hàng, cỡ model mà toạ độ được đo).
FRINGE = {"bull": (_bull_rows, 0.5), "stag": (_stag_rows, 0.53)}


def fringe_rows(kind, scale):
    make, measured = FRINGE[kind]
    k = scale / measured
    return [[(tuple(p * k), size * k, way) for p, size, way in row] for row in make()]
