class_name CreatureSenses
extends RefCounted
## Nhìn, nghe và trí nhớ về mục tiêu. Chạy theo nhịp quyết định, không theo khung hình.

const TOUCH := 1.6 ## sát người thì nhận ra dù ở sau lưng
const TERRAIN_CHECK := 16.0

var target: Node3D
var last_seen := Vector3.ZERO
var sees_target := false
var noise := Vector3.INF ## tiếng động chưa kiểm tra; INF = không có

var _c: Creature
var _unseen := 0.0
var _grudge := 0.0 ## giây còn thù kẻ vừa đánh mình
var _alert_target: Node3D
var _alert_wait := 0.0


func _init(creature: Creature) -> void:
	_c = creature


func reset() -> void:
	forget()
	noise = Vector3.INF
	_grudge = 0.0


func forget() -> void:
	target = null
	sees_target = false
	_alert_target = null
	_unseen = 0.0
	_c.manager.slots.release(_c) # bỏ cuộc thì trả lượt, kẻo cả bầy đứng vây mãi


func has_target() -> bool:
	return is_instance_valid(target) and target.is_alive()


func set_target(node: Node3D) -> void:
	target = node
	last_seen = node.global_position
	_unseen = 0.0


## Bị đánh: nhớ mặt, kể cả khi kẻ đó đứng trong ánh bếp.
func provoke(node: Node3D) -> void:
	set_target(node)
	_grudge = Sanctuary.GRUDGE


func cool_down(delta: float) -> void:
	_grudge = maxf(_grudge - delta, 0.0)


## Thú rừng không phải kẻ địch, trừ con đang nhắm vào mình hoặc người triệu hồi. Bị đánh thì đã có provoke().
func ignores(node: Node3D) -> bool:
	if not Wild.is_animal(node):
		return false
	var prey := (node as Animal).quarry()
	return prey == null or (prey != _c and prey != _c.summoner)


func _is_warded(node: Node3D) -> bool:
	return _grudge <= 0.0 and _c.faction == Combat.UNDEAD and Sanctuary.covers(_c.get_tree(), node.global_position)


## Đồng loại gọi: phản ứng trễ một chút cho tự nhiên và để người chơi kịp thấy.
func alert(node: Node3D) -> void:
	if not has_target() and not is_instance_valid(_alert_target):
		_alert_target = node
		_alert_wait = randf_range(0.25, 0.7)


func hear(at: Vector3) -> void:
	noise = at


## Tìm mục tiêu mới. Trả về true nếu vừa có mục tiêu.
func scan(step: float) -> bool:
	if is_instance_valid(_alert_target):
		_alert_wait -= step
		if _alert_wait <= 0.0:
			var called := _alert_target
			_alert_target = null
			if called.is_alive() and not _is_warded(called):
				set_target(called)
				return true
	var def := _c.def
	for node in Combat.enemies_near(_c.get_tree(), _c.aim_point(), def.sight_range, _c.faction):
		if _is_warded(node) or ignores(node):
			continue
		if can_see(node):
			set_target(node)
			sees_target = true
			return true
		if noise == Vector3.INF and _c.global_position.distance_to(node.global_position) < def.hearing_range * loudness(node):
			noise = node.global_position
	return false


## Cập nhật mục tiêu đang đuổi. Trả về false khi đã quên hoặc mục tiêu chết.
func track(step: float) -> bool:
	if not has_target() or _is_warded(target):
		forget()
		return false
	var near := _c.global_position.distance_to(target.global_position) < _c.def.sight_range * 1.4
	sees_target = near and has_line(target)
	if sees_target:
		_unseen = 0.0
		last_seen = target.global_position
	else:
		_unseen += step
		# Vừa khuất thì còn đoán được hướng chạy; lâu hơn chỉ biết chỗ thấy cuối cùng.
		if _unseen < 1.0:
			last_seen = target.global_position
	return _unseen < _c.def.memory


func can_see(node: Node3D) -> bool:
	var to := node.global_position - _c.global_position
	to.y = 0.0
	if to.length() > TOUCH and rad_to_deg(_c.motor.forward().angle_to(to)) > _c.def.sight_arc_deg * 0.5:
		return false
	return has_line(node)


func has_line(node: Node3D) -> bool:
	var eye := _c.eye_point()
	var aim: Vector3 = node.aim_point()
	if not Combat.clear_line(_c, eye, aim):
		return false
	return eye.distance_to(aim) < TERRAIN_CHECK or _c.motor.ground.clear_line(eye, aim)


## Hệ số tầm nghe theo tốc độ: đi bộ gần như im, nước rút vang xa hơn gấp đôi.
static func loudness(node: Node3D) -> float:
	var body := node as CharacterBody3D
	if body == null:
		return 1.0
	return remap(clampf(Vector2(body.velocity.x, body.velocity.z).length(), 0.0, 7.5), 0.0, 7.5, 0.1, 2.2)
