class_name Runestone
extends Node3D
## Điểm đọc bia rune (nhóm "interactable" mà Interactor quét). Saga mượn một bia làm chỗ völva lên tiếng.

var inscription: String
var speaker: Callable ## () -> bool: true là đã có người khác trả lời thay dòng khắc
var prompt := "Đọc bia rune"


func _ready() -> void:
	add_to_group(&"interactable")


func interact_prompt() -> String:
	return prompt


func interact(_player: Node3D) -> void:
	if not (speaker.is_valid() and speaker.call()):
		Events.notice.emit(inscription)
