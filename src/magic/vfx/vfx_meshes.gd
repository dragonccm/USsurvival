class_name VfxMeshes
## Lưới dựng bằng code cho hiệu ứng: thẻ, tia sét, vòng rune, vỏ khiên, chùm băng.

const BOLT_KNOTS := 18
const BRANCHES := 5
const BRANCH_KNOTS := 5


static func card() -> QuadMesh:
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE
	return mesh


## Dải tam giác cho một thân và năm nhánh; vị trí thật do vfx_bolt.gdshader tính từ UV.
static func bolt() -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	_ribbon(verts, uv, uv2, idx, BOLT_KNOTS, Vector2.ZERO)
	for b in BRANCHES:
		_ribbon(verts, uv, uv2, idx, BRANCH_KNOTS, Vector2(b + 1, (3.0 * b + 2.0) / BOLT_KNOTS))
	return _build({Mesh.ARRAY_VERTEX: verts, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: uv2, Mesh.ARRAY_INDEX: idx})


static func _ribbon(verts: PackedVector3Array, uv: PackedVector2Array, uv2: PackedVector2Array,
		idx: PackedInt32Array, knots: int, info: Vector2) -> void:
	for k in knots + 1:
		for side: float in [-1.0, 1.0]:
			verts.append(Vector3(side, 0, 0))
			uv.append(Vector2(float(k) / knots, side))
			uv2.append(info)
		if k > 0:
			var v := verts.size()
			idx.append_array([v - 4, v - 3, v - 2, v - 2, v - 3, v - 1])


## Vành quanh trục Y cho vfx_surge: mỗi hàng là (bán kính, cao độ) từ chân ra mép, bán kính ngoài cùng bằng 1.
static func hoop(rows: Array[Vector2]) -> ArrayMesh:
	const SIDES := 40
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rows.size():
		for s in SIDES + 1:
			var a := s * TAU / SIDES
			verts.append(Vector3(sin(a) * rows[r].x, rows[r].y, cos(a) * rows[r].x))
			uv.append(Vector2(float(s) / SIDES, float(r) / (rows.size() - 1)))
			if r > 0 and s > 0:
				var v := verts.size() - 1
				var below := v - SIDES - 1
				idx.append_array([below - 1, below, v - 1, v - 1, below, v])
	return _build({Mesh.ARRAY_VERTEX: verts, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_INDEX: idx})


static func crown() -> ArrayMesh:
	return hoop([Vector2(0.42, 0.0), Vector2(0.58, 0.34), Vector2(0.80, 0.70), Vector2(1.0, 1.0)])


static func ring() -> ArrayMesh:
	return hoop([Vector2(0.45, 0.02), Vector2(0.75, 0.03), Vector2(0.93, 0.10), Vector2(1.0, 0.04)])


## Các thẻ chữ rune rải đều quanh vòng.
static func rune_band(count: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var glyphs := PackedFloat32Array()
	var idx := PackedInt32Array()
	for i in count:
		var base := verts.size()
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			verts.append(Vector3(corner.x - 0.5, 0.5 - corner.y, 0))
			uv.append(corner)
			uv2.append(Vector2(float(i) / count, 0))
			glyphs.append_array([i * 7 % 24, 0.0, 0.0, 0.0])
		idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	return _build({Mesh.ARRAY_VERTEX: verts, Mesh.ARRAY_TEX_UV: uv, Mesh.ARRAY_TEX_UV2: uv2,
			Mesh.ARRAY_CUSTOM0: glyphs, Mesh.ARRAY_INDEX: idx})


## Vỏ khiên hình trứng, mỗi mặt tách rời và nhớ tâm của mình để vỡ thành mảnh được.
static func shell(radius: float, height: float) -> ArrayMesh:
	var source := SphereMesh.new()
	source.radius = 1.0
	source.height = 2.0
	source.radial_segments = 14
	source.rings = 8
	var arrays := source.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var tris: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var centers := PackedFloat32Array()
	var size := Vector3(radius, height * 0.5, radius)
	for t in range(0, tris.size(), 3):
		var a := points[tris[t]] * size
		var b := points[tris[t + 1]] * size
		var c := points[tris[t + 2]] * size
		if (b - a).cross(c - a).length_squared() < 1e-8:
			continue # tam giác suy biến ở hai cực
		var center := (a + b + c) / 3.0
		for p: Vector3 in [a, b, c]:
			verts.append(p)
			normals.append((p / (size * size)).normalized())
			centers.append_array([center.x, center.y, center.z, 0.0])
	return _build({Mesh.ARRAY_VERTEX: verts, Mesh.ARRAY_NORMAL: normals, Mesh.ARRAY_CUSTOM0: centers})


## Vành mảnh băng nghiêng ra ngoài; mảnh gần tâm mọc trước.
static func frost_cluster(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var tool := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedFloat32Array()}
	for i in 17:
		var angle := i * 2.39996 + rng.randf_range(-0.3, 0.3)
		var out := 0.55 + 0.75 * sqrt((i + 0.5) / 17.0)
		var foot := Vector3(cos(angle) * out, -0.08, sin(angle) * out)
		var tall := rng.randf_range(0.45, 1.15) * (1.35 - out * 0.45)
		var lean := Vector3(cos(angle), 0, sin(angle)) * tall * rng.randf_range(0.35, 0.75)
		_shard(tool, foot, foot + Vector3.UP * tall + lean, tall * rng.randf_range(0.10, 0.17), out - 0.5, rng)
	return _build({Mesh.ARRAY_VERTEX: tool.v, Mesh.ARRAY_NORMAL: tool.n, Mesh.ARRAY_CUSTOM0: tool.c})


static func _shard(tool: Dictionary, foot: Vector3, tip: Vector3, thick: float, delay: float, rng: RandomNumberGenerator) -> void:
	const SIDES := 5
	var up := (tip - foot).normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var y := up.cross(x)
	var waist := foot.lerp(tip, 0.62)
	var turn := rng.randf() * TAU
	for s in SIDES:
		var a0 := turn + s * TAU / SIDES
		var a1 := turn + (s + 1) * TAU / SIDES
		var r0 := (x * cos(a0) + y * sin(a0)) * thick
		var r1 := (x * cos(a1) + y * sin(a1)) * thick
		var faces: Array[Vector3] = [
			foot + r0, waist + r1 * 0.85, foot + r1, foot + r0, waist + r0 * 0.85, waist + r1 * 0.85,
			waist + r0 * 0.85, tip, waist + r1 * 0.85]
		for f in range(0, 9, 3):
			var n := (faces[f + 2] - faces[f]).cross(faces[f + 1] - faces[f]).normalized()
			if n.dot(r0 + r1) < 0.0: # mặt phải quay ra ngoài
				n = -n
				var held := faces[f + 1]
				faces[f + 1] = faces[f + 2]
				faces[f + 2] = held
			for k in 3:
				tool.v.append(faces[f + k])
				tool.n.append(n)
				tool.c.append_array([foot.x, foot.y, foot.z, delay])


static func _build(channels: Dictionary) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for channel: int in channels:
		arrays[channel] = channels[channel]
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT if channels.has(Mesh.ARRAY_CUSTOM0) else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh
