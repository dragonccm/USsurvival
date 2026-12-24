class_name BossFx
extends Node3D
## Kho hình ảnh của trận boss: dấu báo đòn, sóng, gai băng, luồng băng, mảnh vỡ. Tạo sẵn lúc nạp, khi đánh chỉ dùng lại.

const MARKS := 18
const SPIKES := 40
const WAVES := 2
const CLUSTERS := 3
const SHARDS := 56
const ICE_BLUE := Color(0.30, 0.76, 1.0)
const DEEP := Color(0.06, 0.32, 0.95)

static var _chip := ParticleStyle.make(ParticleStyle.Tile.CHIP, Color(0.42, 0.82, 1.0), Vector2(0.26, 0.10), Vector2(0.45, 1.0), {"last": DEEP, "gravity": -13.0, "drag": 0.8, "glow": 0.7})
static var _chunk := ParticleStyle.make(ParticleStyle.Tile.SHARD, Color(0.36, 0.76, 1.0), Vector2(0.55, 0.30), Vector2(0.7, 1.4), {"last": DEEP, "gravity": -15.0, "drag": 0.5, "glow": 0.5})
static var _mist := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.12, 0.48, 0.76), Vector2(0.55, 1.45), Vector2(0.6, 1.3), {"last": Color(0.20, 0.14, 0.58), "frames": 4, "gravity": 0.25, "drag": 2.8, "glow": 0.32, "wind": 0.6})
static var _flake := ParticleStyle.make(ParticleStyle.Tile.FLAKE, Color(0.60, 0.92, 1.0), Vector2(0.16, 0.06), Vector2(1.0, 2.4), {"last": SpellFx.VIOLET, "gravity": -0.8, "drag": 1.8, "glow": 1.0, "wind": 1.0})
static var _dirt := ParticleStyle.make(ParticleStyle.Tile.DIRT, Color(0.10, 0.30, 0.44), Vector2(0.24, 0.12), Vector2(0.6, 1.2), {"gravity": -15.0, "drag": 0.6, "glow": 0.0})
static var _streak := ParticleStyle.make(ParticleStyle.Tile.STREAK, Color(0.42, 0.86, 1.0), Vector2(0.10, 0.02), Vector2(0.25, 0.65), {"last": DEEP, "stretch": 0.05, "gravity": -12.0, "drag": 1.6, "glow": 1.5})
static var _rune_star := ParticleStyle.make(ParticleStyle.Tile.RUNE, Color(0.72, 0.48, 1.0), Vector2(0.46, 0.20), Vector2(0.7, 1.5), {"last": DEEP, "frames": 8, "gravity": 1.4, "drag": 1.4, "glow": 1.5})
static var _wisp := ParticleStyle.make(ParticleStyle.Tile.WISP, Color(0.24, 0.80, 1.0), Vector2(1.1, 2.2), Vector2(0.5, 1.1), {"last": SpellFx.VIOLET, "frames": 4, "gravity": 1.6, "drag": 2.0, "glow": 0.9})
static var _flash := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color(0.10, 0.46, 1.0), Vector2(2.6, 6.5), Vector2(0.18, 0.26), {"gravity": 0.0, "glow": 0.9})

var vfx: Vfx
var beam: FrostBeam
var shards: ShatterFx
var materials: Dictionary[StringName, ShaderMaterial] = {}

var _marks: Array[BossMark] = []
var _spikes: Array[TimedEffect] = []
var _clusters: Array[TimedEffect] = []
var _waves: Array[BossWave] = []


func _init(p_vfx: Vfx) -> void:
	vfx = p_vfx
	name = "BossFx"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	top_level = true # toạ độ cục bộ là toạ độ thế giới
	for id: String in ["mark", "wave", "beam", "icespike"]:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/vfx_%s.gdshader" % id)
		mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
		materials[StringName(id)] = mat
	var plane := TimedEffect.ground_plane()
	for i in MARKS:
		_marks.append(_keep(BossMark.new(plane, materials[&"mark"])))
	var band := BossWave.band()
	for i in WAVES:
		_waves.append(_keep(BossWave.new(band, materials[&"wave"])))
	var kinds: Array[ArrayMesh] = [spike_mesh(3), spike_mesh(8), spike_mesh(21)]
	for i in SPIKES:
		_spikes.append(_keep(TimedEffect.new(kinds[i % kinds.size()], materials[&"icespike"], &"progress")))
	for i in CLUSTERS:
		_clusters.append(_keep(TimedEffect.new(VfxMeshes.frost_cluster(40 + i), materials[&"icespike"], &"progress")))
	beam = _keep(FrostBeam.new(self))
	shards = _keep(ShatterFx.new(SHARDS))


## Mỗi loại chỉ cần vẽ thử một node: cùng lưới, cùng shader.
func warm() -> void:
	for node: Node3D in [_marks[0], _waves[0], _spikes[0], _clusters[0], beam, shards]:
		vfx.warm(node)


func _keep(node: Node3D) -> Node3D:
	add_child(node)
	return node


## Ba, bốn trụ băng chụm lại, cao 1; mọc rồi vỡ theo vfx_frost.gdshader.
static func spike_mesh(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var tool := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedFloat32Array()}
	for i in 4:
		var angle := i * 2.2 + rng.randf()
		var foot := Vector3(cos(angle), 0, sin(angle)) * (0.0 if i == 0 else 0.22) + Vector3.DOWN * 0.06
		var tall := 1.0 if i == 0 else rng.randf_range(0.42, 0.68)
		var lean := Vector3(cos(angle), 0, sin(angle)) * (0.08 if i == 0 else 0.34) * tall
		VfxMeshes._shard(tool, foot, foot + Vector3.UP * tall + lean, 0.17 if i == 0 else 0.11, 0.12 * i, rng)
	return VfxMeshes._build({Mesh.ARRAY_VERTEX: tool.v, Mesh.ARRAY_NORMAL: tool.n, Mesh.ARRAY_CUSTOM0: tool.c})


func mark() -> BossMark:
	for m in _marks:
		if m.is_free():
			return m
	return _marks[0]


func wave() -> BossWave:
	for w in _waves:
		if not w.visible:
			return w
	return _waves[0]


func spike(at: Vector3, tall: float, life := 1.5) -> void:
	var pick := Vfx._oldest(_spikes)
	pick.grow = Vector2(tall, tall)
	pick.basis = Basis(Vector3.UP, randf() * TAU)
	pick.start(at, life)
	vfx.burst(_chip, 5, at + Vector3.UP * 0.3, Vector3.UP * 5.0, 2.4, 0.3)
	vfx.burst(_mist, 1, at, Vector3.UP * 0.8, 0.8, 0.3)


func cluster(at: Vector3, size: float, life: float) -> void:
	var pick := Vfx._oldest(_clusters)
	pick.grow = Vector2(size, size)
	pick.start(at, life)


func chips(at: Vector3, from: Vector3) -> void:
	var back := (from - at).normalized()
	vfx.burst(_chip, 9, at, back * 3.0 + Vector3.UP * 2.0, 2.6, 0.2)
	vfx.burst(_streak, 6, at, back * 4.0, 4.0)


## Chuỳ hoặc bàn chân nện xuống: băng vỡ, bụi tuyết, chớp xanh.
func impact(at: Vector3, size: float) -> void:
	vfx.burst(_chunk, int(9 * size), at + Vector3.UP * 0.2, Vector3.UP * 6.5, 4.2 * size, 0.6 * size)
	vfx.burst(_chip, int(16 * size), at + Vector3.UP * 0.2, Vector3.UP * 5.0, 6.0 * size, 0.6 * size)
	vfx.burst(_dirt, int(10 * size), at, Vector3.UP * 5.0, 4.0 * size, 0.7 * size)
	vfx.burst(_mist, int(9 * size), at, Vector3.UP * 0.7, 6.0 * size, 0.9 * size)
	vfx.burst(_flash, 1, at + Vector3.UP * 0.6)
	vfx.burst(_wisp, int(4 * size), at + Vector3.UP * 0.4, Vector3.UP * 1.5, 3.0 * size, 0.8 * size)
	vfx.shock(at, 4.2 * size, ICE_BLUE, 0.5, 1.4)
	vfx.crown(at, 1.5 * size, 2.6 * size, DEEP, 0.42)
	vfx.brand(&"frost", at, Vector3.UP, 2.6 * size)
	vfx.burst(_streak, int(14 * size), at + Vector3.UP * 0.2, Vector3.UP * 4.0, 9.0 * size, 0.2)
	vfx.lights.flash(at + Vector3.UP * 1.2, ICE_BLUE, 7.0 * size, 11.0 * size, 0.4, VfxLights.Priority.BLAST)


func collapse(at: Vector3) -> void:
	vfx.burst(_mist, 14, at, Vector3.UP * 0.6, 6.0, 1.4)
	vfx.burst(_chunk, 14, at + Vector3.UP * 1.0, Vector3.UP * 4.0, 5.0, 1.2)
	vfx.ground_circle(at, 4.2, Color(1.0, 0.78, 0.36), 2.4)
	vfx.lights.flash(at + Vector3.UP * 2.0, Color(1.0, 0.82, 0.45), 6.0, 14.0, 0.7, VfxLights.Priority.BLAST)


func roar(head: Vector3, feet: Vector3) -> void:
	vfx.burst(_mist, 16, head, Vector3.ZERO, 9.0, 0.6)
	vfx.burst(_flake, 60, head, Vector3.UP * 1.0, 12.0, 1.2)
	vfx.burst(_streak, 24, head, Vector3.ZERO, 14.0, 0.3)
	vfx.ground_circle(feet, 9.0, ICE_BLUE, 1.6)
	vfx.shock(feet, 13.0, ICE_BLUE, 0.8, 1.2)
	vfx.burst(_wisp, 12, head, Vector3.ZERO, 7.0, 0.8)
	vfx.lights.flash(head, ICE_BLUE, 9.0, 24.0, 0.9, VfxLights.Priority.BLAST)


func gather(at: Vector3) -> void:
	vfx.burst(_rune_star, 7, at, Vector3.UP * 0.6, 2.4, 1.3)
	vfx.burst(_flake, 5, at, Vector3.UP * 1.5, 2.0, 1.6)


func breath(head: Vector3, feet: Vector3) -> void:
	vfx.burst(_flake, 2, feet + Vector3.UP * 2.6, Vector3.DOWN * 0.3, 0.7, 1.7)
	if randf() < 0.3:
		vfx.burst(_mist, 1, head, Vector3.DOWN * 0.5, 0.3, 0.1)


func shatter(hips: Vector3, head: Vector3, floor_y: float) -> void:
	shards.blow(hips, head, floor_y)
	impact(Vector3(hips.x, floor_y, hips.z), 1.6)
	for k in 4:
		var at := hips.lerp(head, k / 3.0)
		vfx.burst(_chunk, 9, at, Vector3.UP * 5.0, 5.0, 0.6)
		vfx.burst(_chip, 14, at, Vector3.UP * 4.0, 6.5, 0.6)
		vfx.burst(_wisp, 4, at, Vector3.UP * 2.0, 3.0, 0.8)
	vfx.burst(_rune_star, 40, hips, Vector3.UP * 4.0, 7.0, 1.6)
	vfx.lights.flash(hips + Vector3.UP * 1.5, Color(0.40, 0.78, 1.0), 10.0, 26.0, 1.4, VfxLights.Priority.HEARTH)


## Dọn sạch hình đang chạy khi trận bị huỷ.
func clear() -> void:
	for m in _marks:
		m.cancel()
	for w in _waves:
		w.visible = false
	beam.stop()
