class_name FrostNova
extends Node3D
## Hình của Fimbulvetr: sóng băng chạy ra, hoa băng mọc theo, tuyết xoáy, rồi mặt đất lấp lánh vài giây.

const SPREAD := 0.42 ## giây sóng chạy hết vòng
const FLOWERS := 13
const ICE := Color(0.26, 0.80, 1.0)
const DEEP := Color(0.06, 0.34, 0.95)
const VIOLET := Color(0.42, 0.26, 1.0)

static var _snow := ParticleStyle.make(ParticleStyle.Tile.FLAKE, Color(0.55, 0.90, 1.0), Vector2(0.17, 0.06), Vector2(0.9, 2.2), {"last": VIOLET, "gravity": -0.6, "drag": 2.4, "glow": 1.0, "wind": 0.6})
static var _chip := ParticleStyle.make(ParticleStyle.Tile.CHIP, Color(0.40, 0.82, 1.0), Vector2(0.22, 0.08), Vector2(0.4, 0.9), {"last": DEEP, "gravity": -11.0, "drag": 1.2, "glow": 0.9})
static var _mist := ParticleStyle.make(ParticleStyle.Tile.SMOKE, Color(0.10, 0.50, 0.80), Vector2(0.45, 1.15), Vector2(0.55, 1.2), {"last": Color(0.18, 0.14, 0.62), "frames": 4, "gravity": 0.3, "drag": 3.0, "glow": 0.40})
static var _wisp := ParticleStyle.make(ParticleStyle.Tile.WISP, Color(0.18, 0.80, 0.98), Vector2(0.8, 1.5), Vector2(0.5, 1.1), {"last": VIOLET, "frames": 4, "gravity": 1.6, "drag": 2.0, "glow": 0.9})
static var _flash := ParticleStyle.make(ParticleStyle.Tile.GLOW, Color(0.12, 0.50, 1.0), Vector2(1.5, 4.2), Vector2(0.20, 0.26), {"gravity": 0.0, "glow": 0.9})
static var _glint := ParticleStyle.make(ParticleStyle.Tile.STAR, Color(0.62, 0.94, 1.0), Vector2(0.24, 0.02), Vector2(0.35, 0.8), {"last": ICE, "gravity": 0.25, "drag": 1.0, "glow": 1.8})

var _vfx: Vfx
var _ring: BossWave
var _flowers: Array[TimedEffect] = []
var _pending: Array[Dictionary] = []
var _radius := 1.0
var _life := 1.0
var _age := 0.0


func _init(vfx: Vfx) -> void:
	_vfx = vfx
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vfx_wave.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	_ring = BossWave.new(BossWave.band(), mat)
	_ring.set_instance_shader_parameter(&"height", 1.5)
	_ring.set_instance_shader_parameter(&"tint", Color(0.16, 0.62, 1.0, 0.75))
	add_child(_ring)
	_ring.visible = true # node cha giữ việc ẩn hiện
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://shaders/vfx_icespike.gdshader")
	ice.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	var kinds: Array[ArrayMesh] = [VfxMeshes.frost_cluster(61), VfxMeshes.frost_cluster(62), VfxMeshes.frost_cluster(63)]
	for i in FLOWERS + 6:
		var flower := TimedEffect.new(kinds[i % 3], ice, &"progress")
		vfx.add_child(flower)
		_flowers.append(flower)
	vfx.warm(_flowers[0])
	visible = false


func _ready() -> void:
	set_process(false)


func bloom(at: Vector3, radius: float, life: float, ground: Node) -> void:
	transform = Transform3D(Basis.IDENTITY, at)
	_radius = radius
	_life = life
	_age = 0.0
	_pending.clear()
	for i in FLOWERS:
		# Hai vòng so le cho băng trải đều mà không thành hàng rào.
		var outer := i % 2 == 0
		var a := i * TAU / FLOWERS + randf_range(-0.12, 0.12)
		var out := radius * (0.86 if outer else 0.52) * randf_range(0.92, 1.06)
		var spot := at + Vector3(sin(a), 0, cos(a)) * out
		if ground and ground.has_method(&"height_at"):
			spot.y = ground.height_at(spot.x, spot.z)
		_pending.append({"left": out / radius * SPREAD, "at": spot, "size": randf_range(0.75, 1.15) if outer else randf_range(0.5, 0.8)})
	visible = true
	set_process(true)
	_vfx.ground_circle(at, radius, ICE, 1.9)
	_vfx.ground_circle(at + Vector3.UP * 0.04, radius * 0.55, VIOLET, 1.5)
	_vfx.burst(_snow, 70, at + Vector3.UP * 0.8, Vector3.UP * 1.2, radius * 1.9, 0.5)
	_vfx.burst(_chip, 34, at + Vector3.UP * 0.3, Vector3.UP * 4.0, radius * 1.3, 0.5)
	_vfx.burst(_flash, 1, at + Vector3.UP * 0.8)
	# Sương chạy sát đất theo đầu sóng, không trùm lên người niệm.
	for i in 14:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 14.0 + randf() * 0.3)
		_vfx.burst(_mist, 1, at + out * 1.8 + Vector3.UP * 0.25, out * radius * 2.1 + Vector3.UP * 0.4, 0.8, 0.3)
	_vfx.shock(at, radius * 1.12, DEEP, 0.62, 1.4)
	_vfx.shock(at, radius * 0.75, VIOLET, 0.50)
	_vfx.brand(&"frost", at, Vector3.UP, radius * 1.02)
	_vfx.lights.flash(at + Vector3.UP * 1.6, ICE, 3.2, radius * 2.4, 0.9, VfxLights.Priority.BLAST)


## Kẻ trúng đòn bị hoa băng ôm chân.
func encase(enemy: Node3D) -> void:
	_grow(enemy.global_position, 0.9 if not GiantBody.is_giant(enemy) else 1.9, 2.6)


func _process(delta: float) -> void:
	_age += delta
	var share := _age / SPREAD
	_ring.set_instance_shader_parameter(&"reach", maxf(_radius * (1.0 - pow(1.0 - minf(share, 1.0), 2.0)), 0.4))
	_ring.set_instance_shader_parameter(&"fade", clampf((share - 0.75) / 0.6, 0.0, 1.0))
	_ring.visible = share < 1.35
	for i in range(_pending.size() - 1, -1, -1):
		_pending[i].left -= delta
		if _pending[i].left <= 0.0:
			_grow(_pending[i].at, _pending[i].size, _life)
			_vfx.burst(_chip, 5, _pending[i].at + Vector3.UP * 0.3, Vector3.UP * 4.2, 2.0, 0.3)
			_vfx.burst(_wisp, 1, _pending[i].at + Vector3.UP * 0.5, Vector3.UP * 1.0, 0.3, 0.2)
			_pending.remove_at(i)
	if randf() < delta * 26.0:
		var a := randf() * TAU
		_vfx.burst(_glint, 1, global_position + Vector3(sin(a), 0, cos(a)) * _radius * sqrt(randf()) + Vector3.UP * randf_range(0.1, 0.8))
	if _age > _life:
		visible = false
		set_process(false)


func _grow(at: Vector3, size: float, life: float) -> void:
	var pick := Vfx._oldest(_flowers)
	pick.grow = Vector2(size, size)
	pick.basis = Basis(Vector3.UP, randf() * TAU)
	pick.start(at, life)
