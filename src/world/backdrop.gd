class_name Backdrop
extends MeshInstance3D
## Vòng núi vịnh hẹp quanh đảo: mũi đất có rừng, dãy núi giữa, đỉnh tuyết xa. Một mesh, một lần vẽ, sinh theo seed.
## Chừa trống hướng Yggdrasil như cửa vịnh, núi hai bên cao lên để đóng khung thân cây.

const MAX_TRIANGLES := 6000
const SINK := 9.0 ## m, chân núi chìm dưới biển
const GATE_OPEN := 0.17 ## rad mỗi bên Yggdrasil, không có núi
const GATE_FULL := 0.54
const LEASH := 430.0 ## bơi xa tâm đảo hơn mức này thì núi lùi theo, không bao giờ chạm tới
const CLEAR_FOG := 0.0028 ## mật độ sương của trời quang
const THICK_FOG := 0.0135 ## từ đây trở lên thì mất hẳn
const SKY_COLORS: Array[StringName] = [&"zenith_color", &"horizon_color", &"glow_color", &"sun_dir",
		&"tree_light", &"tree_light_dir", &"tree_ambient"]
## Xa trước gần sau: lớp gần vẽ đè lên lớp xa. gap = mức chia cắt thành từng khối núi.
const LAYERS: Array[Dictionary] = [
	{"near": 1300.0, "far": 1620.0, "height": 500.0, "wave": 640.0, "columns": 160, "rows": 6, "gap": 0.25, "depth": 1.0},
	{"near": 860.0, "far": 1170.0, "height": 270.0, "wave": 430.0, "columns": 138, "rows": 7, "gap": 0.5, "depth": 0.5},
	{"near": 590.0, "far": 740.0, "height": 100.0, "wave": 260.0, "columns": 126, "rows": 4, "gap": 0.85, "depth": 0.0},
]

var _material := ShaderMaterial.new()
var _ridge := FastNoiseLite.new()
var _massif := FastNoiseLite.new()
var _eye_line: Vector2 ## tâm tàn tích: nơi khung cảnh chính được ngắm
var _verts := PackedVector3Array()
var _normals := PackedVector3Array()
var _colors := PackedColorArray()


func setup(generator: IslandGenerator) -> void:
	_eye_line = generator.ruin_center
	_ridge.seed = hash([generator.world_seed, "backdrop"]) & 0x7fffffff
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = 1.0
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_ridge.fractal_gain = 0.5
	_massif.seed = _ridge.seed + 1
	_massif.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_massif.frequency = 1.0 / 520.0
	_massif.fractal_type = FastNoiseLite.FRACTAL_NONE

	for layer in LAYERS:
		_add_range(layer)
	_add_pines(LAYERS[-1], generator.world_seed)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = out
	_verts.clear()
	_normals.clear()
	_colors.clear()

	_material.shader = preload("res://shaders/backdrop.gdshader")
	_material.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	material_override = _material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## sky: vật liệu của bầu trời, nguồn duy nhất cho màu trời, nắng và trăng.
func update(sky: ShaderMaterial, eye: Vector3, fog_density: float) -> void:
	var haze := smoothstep(CLEAR_FOG, THICK_FOG, fog_density)
	visible = haze < 1.0
	if not visible:
		return
	for key in SKY_COLORS:
		_material.set_shader_parameter(key, sky.get_shader_parameter(key))
	_material.set_shader_parameter("haze", haze)
	var flat := Vector3(eye.x, 0.0, eye.z)
	position = flat.normalized() * maxf(flat.length() - LEASH, 0.0)


func _add_range(layer: Dictionary) -> void:
	var columns: int = layer.columns
	var rows: int = layer.rows
	var tint := Color(layer.depth, 0.0, 0.0)
	var grid := PackedVector3Array()
	for j in rows + 1:
		for i in columns:
			# Lệch nửa ô mỗi hàng để cạnh tam giác không thẳng hàng như lưới.
			grid.append(_point(layer, TAU * (i + 0.5 * (j % 2)) / columns, float(j) / rows))
	for j in range(rows - 1, -1, -1):
		for i in columns:
			var next := (i + 1) % columns
			var a := grid[j * columns + i]
			var b := grid[j * columns + next]
			var c := grid[(j + 1) * columns + i]
			var d := grid[(j + 1) * columns + next]
			if maxf(maxf(a.y, b.y), maxf(c.y, d.y)) < -1.0:
				continue
			if j % 2 == 0:
				_add_face(a, b, c, tint)
				_add_face(b, d, c, tint)
			else:
				_add_face(a, b, d, tint)
				_add_face(a, d, c, tint)


## t = 0 ở mép nước phía đảo, 1 ở lưng núi khuất phía sau.
func _point(layer: Dictionary, angle: float, t: float) -> Vector3:
	var p := Vector2.from_angle(angle) * lerpf(layer.near, layer.far, t)
	var ridge := _ridge.get_noise_2dv(p / layer.wave) * 0.5 + 0.5
	var massif := lerpf(1.0, smoothstep(-0.30, 0.42, _massif.get_noise_3d(p.x, p.y, layer.near)), layer.gap)
	var off := absf((p - _eye_line).angle_to(IslandGenerator.TREE_DIR))
	var gate := smoothstep(GATE_OPEN, GATE_FULL, off) * (1.35 - 0.35 * smoothstep(GATE_FULL, 1.0, off))
	var climb := smoothstep(0.0, 0.72, t) * (1.0 - 0.45 * smoothstep(0.75, 1.0, t))
	var h: float = layer.height * climb * massif * gate * (0.18 + 0.82 * pow(ridge, 1.5))
	return Vector3(p.x, h - SINK, p.y)


func _add_face(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	_verts.append_array([a, b, c])
	_normals.append_array([n, n, n])
	_colors.append_array([tint, tint, tint])


## Mỗi cây thông một tam giác: đủ để mũi đất gần có viền rừng lởm chởm. Dùng nốt số tam giác còn lại.
func _add_pines(layer: Dictionary, world_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([world_seed, "backdrop_pines"])
	var tint := Color(layer.depth, 1.0, 0.0)
	for attempt in 6000:
		if _verts.size() >= MAX_TRIANGLES * 3:
			return
		var at := _point(layer, rng.randf() * TAU, rng.randf_range(0.2, 0.95))
		if at.y < 3.0:
			continue
		var side := Vector3(-at.z, 0.0, at.x).normalized() * rng.randf_range(3.4, 5.0)
		_add_face(at - side - Vector3.UP * 3.0, at + side - Vector3.UP * 3.0, at + Vector3.UP * rng.randf_range(13.0, 21.0), tint)
