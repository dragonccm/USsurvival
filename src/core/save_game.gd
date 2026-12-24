class_name SaveGame
extends RefCounted
## Một ô lưu duy nhất, JSON. Ghi ra file tạm rồi mới thay, giữ bản trước làm dự phòng: mất điện giữa chừng không mất saga.

const VERSION := 1

static var path := "user://saga.json" ## test đổi sang chỗ khác


## {} khi chưa có, hỏng, hoặc của bản mới hơn.
static func read() -> Dictionary:
	for file: String in [path, path + ".bak"]:
		if not FileAccess.file_exists(file):
			continue
		var data := _parse(file)
		if data.is_empty():
			push_warning("Không đọc được file lưu %s" % file)
		else:
			return data
	return {}


static func _parse(file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK or not json.data is Dictionary:
		return {}
	var data: Dictionary = json.data
	var whole: bool = int(data.get("version", 0)) == VERSION and data.get("world") is Dictionary and data.get("player") is Dictionary
	return data if whole else {}


static func write(world: WorldState, player: Dictionary, at: Vector3, yaw: float) -> bool:
	var data := {"version": VERSION, "world": world.to_dict(), "player": player, "at": [at.x, at.y, at.z], "yaw": yaw}
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(data)
	file.store_string(text)
	file.close()
	# Đĩa đầy thì chỉ lộ ra lúc đóng file: đọc lại cho chắc rồi mới thay bản cũ.
	if FileAccess.get_file_as_string(path + ".tmp") != text:
		DirAccess.remove_absolute(path + ".tmp")
		return false
	if FileAccess.file_exists(path) and not _parse(path).is_empty(): # bản hỏng không được đè lên bản dự phòng tốt
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


## Bắt đầu saga mới: bản cũ vẫn còn dưới tên .old, .old2, .old3... không bao giờ đè lên nhau.
static func retire() -> void:
	if FileAccess.file_exists(path):
		var shelf := path + ".old"
		var count := 1
		while FileAccess.file_exists(shelf):
			count += 1
			shelf = "%s.old%d" % [path, count]
		DirAccess.rename_absolute(path, shelf)
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
