class_name WindowGlow
extends MultiMeshInstance3D
## Nhà có người ở thì đêm nhìn từ xa thấy ấm: bếp cháy bên trong làm rực ô cửa sổ, cửa mở và hắt vệt sáng ra đất.
## Không phải đèn thật: mỗi lỗ ba thẻ ánh sáng, cả làng một lệnh vẽ.

const REACH := 6.0 ## m từ bếp tới cửa
const CARDS := 3 ## ô, quầng, vệt đất
const WINDOW := Rect2(-0.46, 1.08, 0.92, 0.76)
const DOOR := Rect2(-0.62, 0.05, 1.24, 1.95)
const OUT := 0.17 ## m, thẻ đứng ngoài mặt vách
const SPILL := 3.4 ## m vệt sáng vươn ra
const RECHECK := 0.35 ## giây giữa hai lần nhìn lại bếp, cửa, mái
const FADE := 1.6 ## mỗi giây

class Hole:
	var piece: Piece
	var glow := 0.0
	var wanted := 0.0
	var side := 0.0 ## -1 ngoài trời ở phía -Z, 1 ở phía +Z, 0 chưa đặt


var _ground: Callable
var _holes: Array[Hole] = []
var _hearths: Array[Piece] = []
var _wait := 0.0


func _init(ground: Callable) -> void:
	_ground = ground
	name = "WindowGlow"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/vfx_window.gdshader")
	mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	mat.render_priority = 1
	var card := QuadMesh.new()
	card.material = mat
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = card


func add(piece: Piece) -> void:
	if piece.def.id == &"hearth":
		_hearths.append(piece)
	elif piece.def.id in [&"wall_window", &"door"]:
		var hole := Hole.new()
		hole.piece = piece
		_holes.append(hole)
		_rebuild()
	_wait = 0.0


func remove(piece: Piece) -> void:
	_hearths.erase(piece)
	for i in range(_holes.size() - 1, -1, -1):
		if _holes[i].piece == piece:
			_holes.remove_at(i)
			_rebuild()
	_wait = 0.0


## Vẽ thử lúc màn hình chờ còn che, để cửa sổ đầu tiên không làm khựng.
func warm(vfx: Vfx) -> void:
	var sample := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = multimesh.mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D())
	mm.set_instance_custom_data(0, Color(0, 0, 1, 0))
	sample.multimesh = mm
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	get_parent().add_child(sample)
	vfx.warm(sample)


## Độ sáng đang hướng tới của một cửa, 0 là tối.
func shine_of(piece: Piece) -> float:
	for hole in _holes:
		if hole.piece == piece:
			return hole.wanted
	return 0.0


func recheck() -> void:
	for hole in _holes:
		_judge(hole)


func _process(delta: float) -> void:
	if _holes.is_empty():
		return
	_wait -= delta
	if _wait <= 0.0:
		_wait = RECHECK
		recheck()
	for i in _holes.size():
		var hole := _holes[i]
		if hole.glow != hole.wanted:
			hole.glow = move_toward(hole.glow, hole.wanted, FADE * delta)
			_write(i)


## Chỉ sáng khi một mặt trong nhà, một mặt ngoài trời, và bếp cháy ở phía trong.
func _judge(hole: Hole) -> void:
	var piece := hole.piece
	hole.wanted = 0.0
	if piece.open_front == piece.open_back:
		return
	if piece.def.id == &"door" and float(piece.data.get("open", 0.0)) == 0.0:
		return
	var side := -1.0 if piece.open_front else 1.0
	for hearth in _hearths:
		if not hearth.prop is Hearth or not hearth.prop.is_lit():
			continue
		var at := piece.at.affine_inverse() * hearth.at.origin
		if at.z * side < 0.0 and absf(at.y) < 4.0:
			hole.wanted = maxf(hole.wanted, smoothstep(REACH + 1.0, REACH * 0.45, at.length()))
	if side != hole.side and hole.wanted > 0.0:
		hole.side = side
		_place(_holes.find(hole))


func _rebuild() -> void:
	multimesh.instance_count = _holes.size() * CARDS
	visible = not _holes.is_empty()
	var bounds := AABB()
	for i in _holes.size():
		var at := _holes[i].piece.at.origin
		bounds = AABB(at, Vector3.ZERO) if i == 0 else bounds.expand(at)
		_place(i)
		_write(i)
	custom_aabb = bounds.grow(5.0)


func _write(i: int) -> void:
	var is_door := float(_holes[i].piece.def.id == &"door")
	for k in CARDS:
		multimesh.set_instance_custom_data(i * CARDS + k, Color(k, 0.37, _holes[i].glow, is_door))


func _place(i: int) -> void:
	var hole := _holes[i]
	var at := hole.piece.at
	var out := at.basis.z * (hole.side if hole.side != 0.0 else 1.0)
	var right := Vector3.UP.cross(out)
	var frame := WINDOW if hole.piece.def.id == &"wall_window" else DOOR
	var center := at * Vector3(0, frame.get_center().y, 0)
	# Ô nằm lọt trong vách, quầng đứng trước vách.
	multimesh.set_instance_transform(i * CARDS, Transform3D(Basis(right * frame.size.x, Vector3.UP * frame.size.y, out), center))
	multimesh.set_instance_transform(i * CARDS + 1, Transform3D(Basis(right * (frame.size.x + 2.0), Vector3.UP * (frame.size.y + 1.7), out), center + out * OUT))
	# Vệt nằm theo dốc đất: đo cao độ ở sát vách và ngoài xa.
	var near := _on_ground(center + out * OUT)
	var far := _on_ground(center + out * (OUT + SPILL))
	var along := far - near
	var up := along.cross(right).normalized()
	if up.y < 0.0:
		up = -up
	multimesh.set_instance_transform(i * CARDS + 2, Transform3D(Basis(right * 3.4, -along, up), (near + far) * 0.5 + up * 0.07))


func _on_ground(at: Vector3) -> Vector3:
	return Vector3(at.x, _ground.call(at.x, at.z), at.z)
