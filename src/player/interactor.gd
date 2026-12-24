class_name Interactor
extends Node3D
## Tìm vật tương tác gần nhất trước mặt. Vật chỉ cần ở nhóm "interactable" và có
## interact_prompt() -> String, interact(player) -> void.

const GROUP := &"interactable"
const REACH := 2.4
const SCAN_INTERVAL := 0.1

var announces := true ## chỉ người chơi của máy này mới hiện lời nhắc lên HUD

var _target: Node3D
var _prompt := ""
var _wait := 0.0


func tick(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = SCAN_INTERVAL
	_target = _nearest()
	var prompt: String = _target.interact_prompt() if _target else ""
	if prompt != _prompt:
		_prompt = prompt
		if announces:
			Events.interact_focus_changed.emit(prompt)


## Người chơi bị thay bằng bản mới thì lời nhắc cũ không được kẹt lại trên HUD.
func _exit_tree() -> void:
	if _prompt != "":
		_prompt = ""
		if announces:
			Events.interact_focus_changed.emit("")


## Trả về vật vừa dùng, null nếu trước mặt không có gì.
func use(player: Node3D) -> Node3D:
	if not is_instance_valid(_target):
		return null
	_target.interact(player)
	_wait = 0.0 # lời nhắc có thể đổi ngay sau khi dùng
	return _target


func _nearest() -> Node3D:
	var best: Node3D
	var best_score := INF
	for node: Node3D in get_tree().get_nodes_in_group(GROUP):
		var offset := node.global_position - global_position
		var distance := offset.length()
		if distance > REACH:
			continue
		# Ưu tiên vật ở phía trước mặt hơn vật sau lưng cùng khoảng cách.
		var facing := offset.normalized().dot(-global_basis.z)
		var score := distance - facing
		if facing > -0.3 and score < best_score:
			best_score = score
			best = node
	return best
