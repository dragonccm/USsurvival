extends MeshInstance3D
## Bia đá mẫu để thử lời nhắc tương tác của HUD.

func _ready() -> void:
	add_to_group(Interactor.GROUP)


func interact_prompt() -> String:
	return "Đọc bia đá cổ"


func interact(_player: Node3D) -> void:
	Events.notice.emit("Những chữ rune khẽ sáng lên dưới tay bạn")
