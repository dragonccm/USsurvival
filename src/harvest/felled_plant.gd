class_name FelledPlant
extends Node3D
## Một cây đang đổ, hoặc tảng đá, khúc gỗ đang vỡ. Lấy từ pool của Harvest; hình y hệt cây vừa bị giấu trong bộ rải.

signal landed(plant: FelledPlant) ## thân vừa chạm đất
signal lying(plant: FelledPlant) ## hết nảy, bắt đầu tan: tới lúc nhả gỗ

enum Phase { IDLE, FALL, REST, FADE }

const GRAVITY := 9.8
const HURRY := 1.7 ## đổ nhanh hơn thật một chút, kẻo cây cao hạ xuống lâu quá
const FIRST_LEAN := 0.035 ## radian
const FIRST_SPEED := 0.12
const BOUNCE := 0.16
const REST_TIME := 0.55
const FADE_TIME := 1.1
const CRUMBLE_TIME := 0.42
const LEAN_MAX := 2.2 ## radian: đổ qua vách thì thân chúc xuống
const BOUGHS := 0.35 ## m, cành kê thân cao hơn mặt đất

var spot: PlantSpot
var phase := Phase.IDLE
var direction := Vector3.FORWARD ## ngã về phía này
var length := 0.0 ## từ chỗ cắt tới ngọn

var _body := MultiMeshInstance3D.new()
var _cap := MultiMeshInstance3D.new()
var _foot := Transform3D() ## tư thế lúc còn đứng
var _cut := 0.0
var _axis := Vector3.RIGHT
var _lean := 0.0
var _speed := 0.0
var _rest_lean := 0.0
var _bounced := false
var _clock := 0.0
var _fade_time := FADE_TIME
var _tint := Color()


func _init() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	for part: MultiMeshInstance3D in [_body, _cap]:
		part.multimesh = MultiMesh.new()
		part.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		part.multimesh.use_custom_data = true
		add_child(part)
	hide()


## mesh: bản dùng shader tan rã của loài này. cap: mặt cắt thân, null nếu không có.
func wear(mesh: Mesh, cap: Mesh, tint := Color()) -> void:
	_dress(_body, mesh)
	_dress(_cap, cap)
	_tint = tint


func topple(p_spot: PlantSpot, toward: Vector3, ground: Callable) -> void:
	_begin(p_spot)
	var kind: Dictionary = StumpField.KINDS.get(spot.id(), {"height": 0.0, "radius": 0.0})
	_cut = float(kind.height) * spot.size
	length = spot.slot.lods[0].get_aabb().end.y * spot.size - _cut
	direction = toward
	_axis = Vector3.UP.cross(toward).normalized()
	_lean = FIRST_LEAN
	_speed = FIRST_SPEED
	_rest_lean = _find_rest(ground)
	_bounced = false
	_cap.position = Vector3.UP * float(kind.height)
	_cap.scale = Vector3(kind.radius, 1.0, kind.radius) * 0.97
	phase = Phase.FALL
	_paint(0.0)
	_place()


## Đá và gỗ mục vỡ tại chỗ.
func crumble(p_spot: PlantSpot) -> void:
	_begin(p_spot)
	_cut = 0.0
	length = spot.height()
	_lean = 0.0
	_fade_time = CRUMBLE_TIME
	phase = Phase.FADE
	_paint(0.0)
	_place()


func is_idle() -> bool:
	return phase == Phase.IDLE


## Điểm trên thân, cách chỗ cắt chừng ấy mét.
func along(meters: float) -> Vector3:
	return _pivot() + Vector3.UP.rotated(_axis, _lean) * meters


func _begin(p_spot: PlantSpot) -> void:
	spot = p_spot
	_foot = spot.transform()
	_clock = 0.0
	_fade_time = FADE_TIME
	show()


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	match phase:
		Phase.FALL: _fall(delta)
		Phase.REST:
			_clock += delta
			if _clock >= REST_TIME:
				_clock = 0.0
				phase = Phase.FADE
				lying.emit(self)
		Phase.FADE:
			_clock += delta
			_paint(_clock / _fade_time)
			if _clock >= _fade_time:
				phase = Phase.IDLE
				hide()


func _fall(delta: float) -> void:
	_speed += 1.5 * GRAVITY * HURRY / maxf(length, 2.0) * sin(maxf(_lean, 0.02)) * delta
	_lean += _speed * delta
	if _lean >= _rest_lean and _speed > 0.0:
		_lean = _rest_lean
		if _bounced:
			phase = Phase.REST
		else:
			_bounced = true
			_speed *= -BOUNCE
			landed.emit(self)
	_place()


func _place() -> void:
	var turn := Basis(_axis, _lean) if _lean != 0.0 else Basis.IDENTITY
	global_transform = Transform3D(turn * _foot.basis, _pivot() - turn * Vector3.UP * _cut)


func _pivot() -> Vector3:
	return _foot.origin + Vector3.UP * _cut


## Góc ngã cuối cùng: ngọn hoặc thân chạm gò đất đầu tiên trên đường đổ.
func _find_rest(ground: Callable) -> float:
	var from := _pivot()
	var highest := -INF
	for i in 8:
		var out := length * (0.3 + 0.1 * i)
		var h: float = ground.call(from.x + direction.x * out, from.z + direction.z * out)
		highest = maxf(highest, atan2(h + BOUGHS * minf(spot.size, 1.3) - from.y, out))
	return clampf(PI * 0.5 - highest, 0.5, LEAN_MAX)


## Shader đọc: x độ tan, y mức cắt bỏ gốc, a sắc riêng của cây.
func _paint(gone: float) -> void:
	var cut := _cut / spot.size if _cut > 0.0 else -100.0
	_body.multimesh.set_instance_custom_data(0, Color(gone, cut, 0.0, _tint.a))
	_cap.multimesh.set_instance_custom_data(0, Color(gone, -100.0, 0.0, 0.0))


static func _dress(part: MultiMeshInstance3D, mesh: Mesh) -> void:
	part.visible = mesh != null
	if mesh == null or part.multimesh.mesh == mesh:
		return
	part.multimesh.mesh = mesh
	if part.multimesh.instance_count == 0:
		part.multimesh.instance_count = 1
		part.multimesh.set_instance_transform(0, Transform3D.IDENTITY)
