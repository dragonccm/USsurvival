"""Thú rừng: lấy thú CC0 của Quaternius (tools/vendor), dựng lại bộ xương gọn, vẽ lông, đặt đúng cỡ và hướng của game."""
import math
import os
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree
import animals_paint as P
import lib_anim as A
import lib_scene as S
from lib_rig import Rig

VENDOR = os.path.join(S.ROOT, "tools", "vendor", "quaternius", "animals")
FPS = 24
LOOPS = ("idle", "idle_2", "eat", "low", "walk", "run")
# Đầu cúi hẳn xuống ở giữa clip gốc: cắt đoạn đó, chạy tới rồi chạy lui thành vòng lặp; game tự hoà vào và ra.
HERD = {"idle": "Idle", "idle_2": "Idle_2", "walk": "Walk", "run": "Gallop", "jump": "Gallop_Jump",
        "hurt": "Idle_HitReact_Left", "death": "Death", "eat": ("Eating", 24, 96), "low": ("Idle_Headlow", 12, 60)}
HUNT = {**HERD, "eat": ("Eating", 6, 18), "low": ("Idle_2_HeadLow", 28, 50)}
# Kéo dài lúc lấy đà cho người chơi kịp đọc: [(giây, khung gốc)]. Trúng đích ở hit_time trong data/animals.
BITE = ("Attack", ((0, 0), (0.24, 4), (0.50, 5), (0.62, 9), (0.95, 20), (1.40, 32)))
BUTT = ("Attack_Headbutt", ((0, 0), (0.30, 7), (0.50, 10), (0.62, 13.4), (0.85, 17), (1.20, 24)))
SPEC = {
    "deer": {"scale": 0.41, "clips": HERD},
    "stag": {"scale": 0.53, "clips": {**HERD, "eat": ("Eating", 48, 192), "attack": ("Attack_Headbutt", ((0, 0), (0.30, 5), (0.50, 8), (0.62, 10.4), (1.05, 19)))}},
    "fox": {"scale": 0.24, "clips": HUNT},
    "wolf": {"scale": 0.40, "clips": {**HUNT, "attack": BITE}},
    "bull": {"scale": 0.43, "clips": {**HERD, "attack": BUTT}},
}
BONES = {"Body": "body", "Back": "hips", "Torso": "spine_1", "Torso2": "spine_2", "Torso3": "chest", "Neck1": "neck_1",
         "Neck2": "neck_2", "Neck3": "neck_3", "Head": "head", "FrontShoulder": "fore_shoulder", "FrontUpperLeg": "fore_upper",
         "FrontLowerLeg": "fore_lower", "IKFrontLeg": "fore_foot", "BackShoulder": "hind_hip", "BackLeg": "hind_thigh",
         "BackUpperLeg": "hind_shin", "BackLowerLeg": "hind_lower", "IKBackLeg": "hind_foot", "Ear1": "ear_1", "Ear2": "ear_2",
         "Tail1": "tail_1", "Tail3": "tail_2", "Tail5": "tail_3", "Tail7": "tail_4"}
FEET = {"IKFrontLeg": "FrontLowerLeg", "IKBackLeg": "BackLowerLeg"}
# Bớt xương phụ: trọng số dồn về xương giữ lại gần nhất.
MERGE = {"Ear3": "Ear2", "Ear4": "Ear2", "Tail2": "Tail1", "Tail4": "Tail3", "Tail6": "Tail5", "Tail8": "Tail7", "FF": "IKFrontLeg", "FFB": "IKBackLeg"}


def split(bone):
    base, _, side = bone.partition(".")
    return base, side


def new_name(bone):
    base, side = split(bone)
    base = MERGE.get(base, base)
    return BONES[base] + (f"_{side.lower()}" if side else "") if base in BONES else None


class Source:
    """Bản gốc trong scene: đọc tư thế nghỉ và từng khung hình, đã đổi sang hệ trục và cỡ của game."""

    def __init__(self, name, scale):
        S.reset()
        bpy.context.scene.render.fps = FPS
        bpy.ops.import_scene.gltf(filepath=os.path.join(VENDOR, name + ".glb"))
        bpy.data.objects.remove(bpy.data.objects["Icosphere"])
        self.arm = bpy.data.objects["AnimalArmature"]
        self.meshes = [o for o in bpy.data.objects if o.type == "MESH"]
        # Bản gốc nhìn về -Y; game nhìn về -Z tức +Y trong Blender.
        self.turn = Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(scale, 4)
        self.ankles, self.size = {}, scale / 0.4
        self.rest = {b.name: self.arm.matrix_world @ b.matrix_local for b in self.arm.data.bones}
        self.keep = [b.name for b in self.arm.data.bones if new_name(b.name) and split(b.name)[0] not in MERGE]

    def bones(self):
        out = {}
        for n in self.keep:
            base, side = split(n)
            b = self.arm.data.bones[n]
            up = self.arm.data.bones[f"{FEET[base]}.{side}"] if base in FEET else b.parent
            while up and up.name not in self.keep:
                up = up.parent
            m = self.turn @ self.rest[n]
            head, along = m.to_translation(), (m.to_3x3() @ Vector((0, 1, 0))).normalized()
            size = max(self.turn.to_scale()[0] * b.length * self.rest[n].to_scale()[0], 0.02)
            if base in FEET:
                self.ankles[new_name(n)] = np.array(head)
            out[new_name(n)] = (tuple(head), tuple(head + along * size), new_name(up.name) if up else None, None)
        # Cha phải đứng trước con.
        ordered = {}
        while len(ordered) < len(out):
            for k, v in out.items():
                if k not in ordered and (v[2] is None or v[2] in ordered):
                    ordered[k] = v
        roots = [k for k, v in ordered.items() if v[2] is None]
        assert roots == ["body"], roots
        return ordered

    def deform(self):
        """Phép biến dạng (xoay, dời) của từng xương ở khung hiện tại."""
        out = {}
        for n in self.keep:
            now = self.arm.matrix_world @ self.arm.pose.bones[n].matrix
            d = self.turn @ now @ self.rest[n].inverted() @ self.turn.inverted()
            out[new_name(n)] = np.array(d.to_quaternion().to_matrix()), np.array(d.to_translation())
        for foot, shin in FEET.items():
            for side in "lr":
                self.attach(out, f"{BONES[foot]}_{side}", f"{BONES[shin]}_{side}")
        return out

    def attach(self, pose, foot, shin):
        """Bản gốc có clip để đích IK của bàn chân bay xa ống chân (chân bị kéo dài như kẹo): gắn lại vào ống chân.
        Lệch nhiều thì cả góc xoay cũng sai, khi đó bàn chân đặt phẳng trên đất."""
        ankle = self.ankles[foot]
        r, t = pose[foot]
        rs, ts = pose[shin]
        end = rs @ ankle + ts
        if np.linalg.norm(r @ ankle + t - end) > 0.09 * self.size and end[2] < ankle[2] + 0.12 * self.size:
            r = np.eye(3)
        pose[foot] = r, end - r @ ankle

    def clip(self, spec):
        """spec: tên | (tên, từ, đến) cắt và lặp tới lui | (tên, [(giây, khung)]) kéo giãn thời gian."""
        name = spec if isinstance(spec, str) else spec[0]
        act = bpy.data.actions[name]
        self.arm.animation_data.action, self.arm.animation_data.action_slot = act, act.slots[0]
        if isinstance(spec, str):
            frames = list(range(int(round(act.frame_range[1])) + 1))
        elif len(spec) == 3:
            frames = list(range(spec[1], spec[2] + 1))
            frames += frames[-2::-1]
        else:
            t, f = zip(*spec[1])
            frames = np.interp(np.arange(int(round(t[-1] * FPS)) + 1) / FPS, t, f).tolist()
        out = []
        for f in frames:
            bpy.context.scene.frame_set(int(f), subframe=f - int(f))
            out.append(self.deform())
        return out


def to_pose(rig, deform):
    """Biến dạng tuyệt đối -> góc xoay so với cha và độ dời, đúng quy ước của Rig.action."""
    pose, move = {}, {}
    at = {n: r @ rig.head[n] + t for n, (r, t) in deform.items()}
    for n, (_, _, parent, _) in rig.bones.items():
        r = deform[n][0]
        if parent is None:
            pose[n], pose["hips_pos"] = r, at[n]
            continue
        rp = deform[parent][0]
        pose[n] = rp.T @ r
        move[n] = rp.T @ (at[n] - at[parent]) - (rig.head[n] - rig.head[parent])
    pose["move"] = move
    return pose


def drop_still(clip):
    """Xương không dời chỗ trong cả clip thì bỏ kênh vị trí."""
    moving = {b for p in clip for b, m in p["move"].items() if np.abs(m).max() > 0.002}
    for p in clip:
        p["move"] = {b: m for b, m in p["move"].items() if b in moving}
    return clip


def weld(ob, src):
    """Gộp đỉnh trùng (bản gốc tách theo mặt phẳng), đổi trục, dồn trọng số sang bộ xương mới."""
    me = ob.data
    me.transform(src.turn @ ob.matrix_world)
    groups = {g.index: g.name for g in ob.vertex_groups}
    weights = []
    for v in me.vertices:
        w = {}
        for g in v.groups:
            n = new_name(groups[g.group])
            if n and g.weight > 0.02:
                w[n] = w.get(n, 0.0) + g.weight
        weights.append(w or {"head": 1.0})
    ob.parent = None
    ob.matrix_world = Matrix.Identity(4)
    ob.modifiers.clear()
    ob.vertex_groups.clear()
    set_weights(ob, weights)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0015)
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    ob.select_set(False)
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))


def set_weights(ob, weights, start=0):
    for i, w in enumerate(weights):
        top = sorted(w.items(), key=lambda k: -k[1])[:4]
        total = sum(k for _, k in top)
        for n, k in top:
            (ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)).add([start + i], k / total, "REPLACE")


def simplify(ob, tris):
    m = ob.modifiers.new("Decimate", "DECIMATE")
    m.ratio = tris / len(ob.data.polygons)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="Decimate")


def antlers(ob, grow):
    """Phóng gạc quanh chân gạc cho uy nghi; gạc gốc lệch nên cân lại quanh trục giữa."""
    co = np.array([v.co for v in ob.data.vertices])
    co[:, 0] -= (co[:, 0].min() + co[:, 0].max()) / 2
    foot = np.array((0.0, np.interp(0.02, (0, 1), (co[:, 1].min(), co[:, 1].max())), co[:, 2].min()))
    foot[1] = co[co[:, 2] < foot[2] + 0.08, 1].mean()
    co = foot + (co - foot) * grow
    ob.data.vertices.foreach_set("co", co.ravel())
    ob.data.update()


def bulk_up(ob, k):
    """Bò mộng thành bò rừng: bướu vai cao, ngực và cổ dày; chân giữ nguyên. Số đo viết cho cỡ 0,5; k = cỡ thật so với nó."""
    for v in ob.data.vertices:
        y, z = v.co.y / k, v.co.z / k
        hump = math.exp(-((y - 0.62) / 0.52) ** 2) * min(max((z - 1.0) / 0.6, 0.0), 1.0)
        chest = math.exp(-((y - 0.75) / 0.6) ** 2) * min(max((z - 0.75) / 0.3, 0.0), 1.0)
        v.co.z += 0.24 * k * hump
        v.co.x *= 1.0 + 0.20 * chest
    ob.data.update()


def fringe(ob, rows, slot, dense=1.6):
    """Tấm lông rủ: mỗi hàng là dãy (điểm gốc, độ dài, hướng); gốc hút về mặt da gần nhất và lấy luôn trọng số ở đó."""
    me = ob.data
    tree = KDTree(len(me.vertices))
    for v in me.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    names = {g.index: g.name for g in ob.vertex_groups}
    verts, faces, uvs, weights = [], [], [], []
    for row in rows:
        base = len(verts)
        run = 0.0
        for i, (p, size, way) in enumerate(row):
            co, index, _ = tree.find(p)
            w = {names[g.group]: g.weight for g in me.vertices[index].groups}
            root = co + (Vector(p) - co) * 0.25
            if i:
                run += (Vector(p) - Vector(row[i - 1][0])).length
            verts += [root, root + Vector(way).normalized() * size]
            weights += [w, w]
            uvs += [(run * dense, 0.98), (run * dense, 0.03)]
        for i in range(len(row) - 1):
            a = base + i * 2
            faces.append((a, a + 1, a + 3, a + 2))
    card = bpy.data.meshes.new("fringe")
    card.from_pydata(verts, [], faces)
    uv = card.uv_layers.new(name="UVMap")
    for loop in card.loops:
        uv.data[loop.index].uv = uvs[loop.vertex_index]
    card.materials.append(slot)
    out = bpy.data.objects.new("fringe", card)
    bpy.context.scene.collection.objects.link(out)
    set_weights(out, weights)
    return out


def join(obs, name):
    for o in bpy.data.objects:
        o.select_set(o in obs)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]


def build(kind):
    spec = SPEC[kind]
    src = Source(kind, spec["scale"])
    rig = Rig(src.bones())
    clips = {n: [to_pose(rig, d) for d in src.clip(c)] for n, c in spec["clips"].items()}
    src.arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    skin = next(o for o in src.meshes if "Horns" not in o.name)
    horns = [o for o in src.meshes if "Horns" in o.name]
    masks = P.region_names(skin)
    weld(skin, src)
    if kind == "bull":
        bulk_up(skin, spec["scale"] / 0.5)
    for h in horns:
        weld(h, src)
        simplify(h, 440)
        antlers(h, 1.38)
    body = P.paint(kind, skin, horns, masks)
    parts = [skin, *horns]
    if kind in P.FRINGE:
        parts.append(fringe(skin, P.fringe_rows(kind, spec["scale"]), P.fringe_material(kind)))
    ob = join(parts, "animal_" + kind)
    print(f"     {kind}: xuong {len(rig.bones)}, dinh {len(ob.data.vertices)}, vat lieu {[m.name for m in ob.data.materials]}", body)
    for o in list(bpy.data.objects):
        if o not in (ob, rig.ob):
            bpy.data.objects.remove(o)
    for a in list(bpy.data.actions):
        bpy.data.actions.remove(a)
    ob.parent = rig.ob
    ob.modifiers.new("Armature", "ARMATURE").object = rig.ob
    for n, frames in clips.items():
        rig.action(n, drop_still(frames))
    return S.export("animal_" + kind, animated=True, import_params={**A.import_params(LOOPS), "animation/fps": FPS})


BUILD = {"animal_" + k: (lambda k=k: build(k)) for k in SPEC}
