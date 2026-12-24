"""Bớt tam giác, xếp lại UV thành atlas mới và nướng màu: mỗi đảo UV là một ô chữ nhật cắt từ texture gốc rồi tô lại theo hàm của nhân vật."""
import os
import bmesh
import bpy
import numpy as np
import lib_bake as B
import lib_tex as T
import hero_source as H


def decimate(part, ratio, sharp=40):
    """Hàn đỉnh trùng, giảm lưới (giữ đường nối UV), tách lại theo góc UV và góc gãy."""
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(part.t.tolist(), [], part.f.tolist())
    me.uv_layers.new(name="uv").data.foreach_set("uv", part.uv[part.f.ravel()].astype(np.float32).ravel())
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.scene.collection.objects.link(ob)
    for i in range(part.w.shape[1]):
        g = ob.vertex_groups.new(name=str(i))
        for v in np.nonzero(part.w[:, i])[0]:
            g.add([int(v)], float(part.w[v, i]), "REPLACE")
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.to_mesh(me)
    bm.free()
    if ratio < 1:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio, m.use_collapse_triangulate = ratio, True
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = bpy.data.meshes.new_from_object(ev)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=np.radians(sharp))
    me.calc_loop_triangles()
    tri = np.array([t.loops for t in me.loop_triangles])
    vi = np.array([l.vertex_index for l in me.loops])
    uv, nr = np.empty(len(vi) * 2, np.float32), np.array([n.vector[:] for n in me.corner_normals])
    me.uv_layers[0].data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2)
    w = np.zeros((len(me.vertices), part.w.shape[1]))
    for v in me.vertices:
        for g in v.groups:
            w[v.index, g.group] = g.weight
    t = np.array([v.co[:] for v in me.vertices])
    key = np.concatenate([vi[:, None], (uv * 8192).round(), (nr * 50).round()], 1)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    bpy.data.objects.remove(ob)
    v = vi[first]
    part.f, part.t, part.p, part.uv, part.n = back.ravel()[tri], t[v], t[v].copy(), uv[first].astype(float), nr[first]
    part.w = w[v] / np.maximum(w[v].sum(1, keepdims=True), 1e-9)
    return part


def islands(part):
    """Nhóm tam giác theo đảo UV; các đảo phản chiếu chồng lên nhau gộp làm một."""
    key = np.unique((part.uv * 4096).round().astype(int), axis=0, return_inverse=True)[1].ravel()
    root = np.arange(key.max() + 1)

    def find(a):
        while root[a] != a:
            root[a] = root[root[a]]
            a = root[a]
        return a
    for a, b, c in key[part.f]:
        ra = find(a)
        root[find(b)] = ra
        root[find(c)] = find(ra)
    lab = np.array([find(a) for a in key[part.f[:, 0]]])
    boxes = []
    for l in np.unique(lab):
        f = np.nonzero(lab == l)[0]
        q = part.uv[part.f[f]].reshape(-1, 2)
        boxes.append([q.min(0), q.max(0), f])
    done = False
    while not done:
        done = True
        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                a, b = boxes[i], boxes[j]
                o = np.prod(np.maximum(np.minimum(a[1], b[1]) - np.maximum(a[0], b[0]), 0))
                if o > 0.6 * min(np.prod(a[1] - a[0]), np.prod(b[1] - b[0])) and o > 0:
                    boxes[i] = [np.minimum(a[0], b[0]), np.maximum(a[1], b[1]), np.concatenate([a[2], b[2]])]
                    del boxes[j]
                    done = False
                    break
            if not done:
                break
    return boxes


def pack(sizes, n):
    """Xếp hình chữ nhật kiểu đường chân trời; None nếu không vừa."""
    sky, out = np.zeros(n, int), [None] * len(sizes)
    for i in sorted(range(len(sizes)), key=lambda i: (-sizes[i][1], -sizes[i][0])):
        w, h = sizes[i]
        if w > n:
            return None
        tops = np.lib.stride_tricks.sliding_window_view(sky, w).max(1)
        x = int(tops.argmin())
        if tops[x] + h > n:
            return None
        out[i] = (x, int(tops[x]))
        sky[x:x + w] = tops[x] + h
    return out


_cache = {}


def picture(name):
    if name not in _cache:
        path = os.path.join(H.DIR, name + ".png")
        if not os.path.exists(path):
            return None
        im = bpy.data.images.load(path)
        w, h = im.size
        im.colorspace_settings.name = "Non-Color"
        a = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(a)
        _cache[name] = a.reshape(h, w, 4)[::-1, :, :3].copy()
        bpy.data.images.remove(im)
    return _cache[name]


def atlas(parts, n, paint, density, pad=2):
    """Trả về ((màu, pháp tuyến, orm), [uv mới của từng mảnh]). density: {look: độ nét tương đối}. paint(look, màu, orm, vị trí T, pháp tuyến) -> (màu, nhám, kim loại, độ cao)."""
    todo = []
    for k, p in enumerate(parts):
        for lo, hi, f in islands(p):
            a, b, c = (p.p[p.f[f, i]] for i in range(3))
            u, v, w = (p.uv[p.f[f, i]] for i in range(3))
            real = np.linalg.norm(np.cross(b - a, c - a), axis=1).sum()
            flat = np.abs((v - u)[:, 0] * (w - u)[:, 1] - (v - u)[:, 1] * (w - u)[:, 0]).sum()
            todo.append((k, lo, hi, f, np.sqrt(real / max(flat, 1e-12)) * density.get(p.look, 1.0)))
    a, b = 20.0, 6000.0
    for _ in range(24):
        mid = (a + b) / 2
        size = [tuple(np.maximum(np.ceil((hi - lo) * s * mid), 2).astype(int) + 2 * pad) for _, lo, hi, _, s in todo]
        got = pack(size, n)
        a, b = (mid, b) if got else (a, mid)
    size = [tuple(np.maximum(np.ceil((hi - lo) * s * a), 2).astype(int) + 2 * pad) for _, lo, hi, _, s in todo]
    at = pack(size, n)
    print(f"     atlas {n}: {len(todo)} dao, {a:.0f} texel/m")
    uvs = [np.zeros((len(p.f), 3, 2)) for p in parts]
    col, nor, orm = np.full((n, n, 3), 0.2), np.full((n, n, 3), (0.5, 0.5, 1.0)), np.full((n, n, 3), (1.0, 0.85, 0.0))
    owner = np.full((n, n), -1)
    for (k, lo, hi, f, s), (w, h), (x, y) in zip(todo, size, at):
        p = parts[k]
        inner = np.array((w - 2 * pad, h - 2 * pad))
        q = (p.uv[p.f[f]] - lo) / np.maximum(hi - lo, 1e-9) * inner        # texel từ góc dưới trái
        uvs[k][f] = np.stack([x + pad + q[..., 0], n - (y + h - pad - q[..., 1])], -1) / n
        gy, gx = np.mgrid[0:h, 0:w]
        acc = {}
        for sy in range(4):
            for sx in range(4):
                u = lo[0] + (gx - pad + (sx + 0.5) / 4) / inner[0] * (hi - lo)[0]
                v = lo[1] + (h - pad - gy - (sy + 0.5) / 4) / inner[1] * (hi - lo)[1]
                for ch in ("color", "normal", "orm", "rough"):
                    im = picture(f"{p.tex}_{ch}")
                    if im is not None:
                        m = im.shape[0]
                        acc[ch] = acc.get(ch, 0) + im[(((1 - v) * m).astype(int)) % m, ((u * m).astype(int)) % m] / 16
        box = slice(y, y + h), slice(x, x + w)
        col[box], owner[box] = acc["color"], k
        nor[box] = acc.get("normal", np.array((0.5, 0.5, 1.0)))
        if "orm" in acc:
            orm[box] = acc["orm"]
        elif "rough" in acc:
            orm[box] = np.stack([np.ones((h, w)), acc["rough"][..., 0], np.zeros((h, w))], -1)
    # Vị trí 3D của từng texel để vẽ hoạ tiết bám theo thân người chứ không theo mảnh vải.
    height = np.zeros((n, n))
    for k, p in enumerate(parts):
        px = np.stack([uvs[k][..., 0] * n, (1 - uvs[k][..., 1]) * n], -1)
        img, mask = B.raster(px, np.concatenate([p.t[p.f], p.n[p.f]], -1), n, n)
        here = owner == k
        img = T.dilate(img, mask, pad + 1)
        c, r, m, g = paint(p.look, col, orm, img[..., :3], img[..., 3:6], here)
        col[here], orm[here, 1], orm[here, 2], height[here] = c[here], r[here], m[here], g[here]
    d = T.normal_map(height, 0.7) * 2 - 1
    v = nor * 2 - 1
    v = np.stack([v[..., 0] + d[..., 0], v[..., 1] + d[..., 1], np.maximum(v[..., 2], 0.2) * d[..., 2]], -1)
    nor = v / np.linalg.norm(v, axis=-1, keepdims=True) * 0.5 + 0.5
    orm[..., 0] = 1
    return (T.quantize(np.clip(col, 0, 1), 44), nor, np.clip(orm, 0, 1)), uvs
