class_name AxeTrail
extends MeshInstance3D
## Vệt sáng theo lưỡi rìu. Chỉ nhìn lưỡi đang ở đâu và nhanh cỡ nào, nên clip chém đổi dáng cũng không phải sửa ở đây.

const INNER := Vector3(0, 0.20, -0.02) ## trên cán rìu, toạ độ bàn tay
const OUTER := Vector3(0, 0.62, -0.19) ## mũi lưỡi
const FAST := 6.5 ## m/s của đầu rìu so với thân, chậm hơn thì không có vệt
const LIFE := 0.17
const FINISH_LIFE := 0.24
const KEEP := 24 ## số chỗ nhớ nhiều nhất
const SMOOTH := 4 ## số đoạn chia giữa hai chỗ để cung tròn không gãy
const COLORS: Array[Color] = [Color(0.20, 0.72, 1.0), Color(0.16, 0.86, 0.90), Color(1.0, 0.52, 0.10)]
const HIT_WINDOW := 0.12 ## giây sau khi lưỡi còn nhanh mà cú trúng vẫn tính là do rìu

class Spot:
	var inner: Vector3
	var outer: Vector3
	var run: float ## quãng đầu rìu đã đi
	var born: float


var _player: Node3D
var _vfx: Vfx
var _hand: Node3D
var _spots: Array[Spot] = []
var _mesh := ImmediateMesh.new()
var _last := Vector3.INF
var _last_at := 0.0
var _last_tick := 0
var _life := LIFE
var _mote := ParticleStyle.make(ParticleStyle.Tile.EMBER, COLORS[0], Vector2(0.045, 0.01), Vector2(0.18, 0.42), {"gravity": -1.5, "drag": 3.0, "glow": 1.4})


func _init(player: Node3D, vfx: Vfx) -> void:
	_player = player
	_vfx = vfx
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _mesh
	material_override = vfx.material(&"slash").duplicate() # mỗi người chơi một màu nhát chém
	custom_aabb = Vfx.EVERYWHERE
	visible = false


## Vài khung đầu phải có tam giác thật thì shader mới được biên dịch trước.
func warm() -> void:
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 4:
		_point(Vector3(i / 2, i % 2, 0), Vector2(0.2, i % 2), 0.0)
	_mesh.surface_end()
	_vfx.warm(self)


func _process(_delta: float) -> void:
	if not _vfx.is_warm():
		return
	transform = Transform3D.IDENTITY
	if _hand == null:
		_find_hand()
	while not _spots.is_empty() and _vfx.clock - _spots[0].born > _life:
		_spots.pop_front()
	visible = _spots.size() > 1
	if visible:
		_draw()


func _exit_tree() -> void:
	if is_instance_valid(_hand) and _hand.get_parent() is Skeleton3D:
		var bones := _hand.get_parent() as Skeleton3D
		if bones.skeleton_updated.is_connected(_on_pose):
			bones.skeleton_updated.disconnect(_on_pose)
	_hand = null
	_spots.clear()


## Nghe đúng lúc bộ xương vừa đổi dáng: đọc trong _process thì bàn tay luôn trễ một nhịp, vệt không chạm lưỡi.
func _find_hand() -> void:
	var avatar := _player.get(&"avatar") as Node
	_hand = avatar.find_child("Grip_hand_r", true, false) as Node3D if avatar else null
	if _hand and _hand.get_parent() is Skeleton3D:
		(_hand.get_parent() as Skeleton3D).skeleton_updated.connect(_on_pose)


## Cảnh đang đóng lại thì bộ xương vẫn báo thêm một nhịp, lúc người chơi đã tháo dở: phải thôi nghe trước đó.
func _on_pose() -> void:
	if not is_inside_tree() or not _player.is_inside_tree() or not _hand.is_inside_tree():
		return
	var combat: Object = _player.get(&"combat")
	if combat == null or not _vfx.is_warm():
		return
	var step: int = combat.combo.step
	if step >= 0:
		_follow(mini(step, COLORS.size() - 1))
	else:
		_last = Vector3.INF


func _follow(kind: int) -> void:
	var body := _player.global_transform
	var local := body.affine_inverse() * _hand.global_transform * OUTER
	var moved := local.distance_to(_last) if _last.is_finite() else 0.0
	if _last.is_finite() and moved < 0.004:
		return
	# Máy chậm thì một khung hình có vài tick: đếm theo tick, không theo khung hình.
	var ticks := Engine.get_physics_frames()
	var took := maxf(float(ticks - _last_tick) / Engine.physics_ticks_per_second, _vfx.clock - _last_at if ticks == _last_tick else 0.0)
	_last = local
	_last_at = _vfx.clock
	_last_tick = ticks
	if moved / maxf(took, 0.004) < FAST:
		return
	var grip := _hand.global_transform
	var spot := Spot.new()
	spot.inner = grip * INNER
	spot.outer = grip * OUTER
	spot.born = _vfx.clock
	if _spots.is_empty():
		_begin(kind)
		spot.run = randf() * 40.0
	else:
		spot.run = _spots[-1].run + _spots[-1].outer.distance_to(spot.outer)
		_vfx.blade = (spot.outer - _spots[-1].outer).normalized()
		_vfx.blade_until = _vfx.clock + HIT_WINDOW
		_vfx.burst(_mote, 1, spot.outer, _vfx.blade * 2.0, 0.8, 0.12)
	_spots.append(spot)
	if _spots.size() > KEEP:
		_spots.pop_front()
	visible = _spots.size() > 1
	if visible: # xương đổi sau _process: vẽ lại ngay để vệt chạm lưỡi ở đúng khung hình này
		_draw()


func _begin(kind: int) -> void:
	var heavy := kind == COLORS.size() - 1
	_life = FINISH_LIFE if heavy else LIFE
	var mat := material_override as ShaderMaterial
	mat.set_shader_parameter("tint", COLORS[kind])
	mat.set_shader_parameter("weight", float(heavy))
	_mote.color = COLORS[kind]
	_vfx.blade_color = COLORS[kind]
	_vfx.blade_heavy = heavy


func _draw() -> void:
	_mesh.clear_surfaces()
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _spots.size()
	for i in n - 1:
		var a := _spots[maxi(i - 1, 0)]
		var b := _spots[i]
		var c := _spots[i + 1]
		var d := _spots[mini(i + 2, n - 1)]
		for k in SMOOTH + (1 if i == n - 2 else 0):
			var t := float(k) / SMOOTH
			var age := clampf((_vfx.clock - lerpf(b.born, c.born, t)) / _life, 0.0, 1.0)
			var run := lerpf(b.run, c.run, t)
			_point(b.inner.cubic_interpolate(c.inner, a.inner, d.inner, t), Vector2(age, 0), run)
			_point(b.outer.cubic_interpolate(c.outer, a.outer, d.outer, t), Vector2(age, 1), run)
	_mesh.surface_end()


func _point(at: Vector3, uv: Vector2, run: float) -> void:
	_mesh.surface_set_uv(uv)
	_mesh.surface_set_uv2(Vector2(run, 0))
	_mesh.surface_add_vertex(at)
