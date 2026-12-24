class_name PieceCatalog
extends RefCounted
## Mọi mảnh nhà, theo thứ tự hiện trong thanh xây.

const DIR := "res://data/pieces/%s.tres"
const CATEGORIES: Array[String] = ["Nền", "Tường", "Khung", "Mái", "Đồ đạc"]
const ORDER: Array[StringName] = [
	&"foundation", &"floor", &"stairs", &"fence",
	&"wall", &"wall_half", &"wall_door", &"door", &"wall_window", &"gable_low", &"gable_steep",
	&"post", &"beam",
	&"roof_low", &"roof_steep", &"roof_ridge", &"dragon_head",
	&"hearth", &"workbench", &"forge", &"tannery", &"cauldron", &"bed", &"table", &"bench", &"torch", &"banner",
]


## null nếu id lạ (file lưu của bản khác).
static func find(id: StringName) -> PieceDef:
	return load(DIR % id) as PieceDef if ORDER.has(id) else null


static func in_category(category: int) -> Array[StringName]:
	return ORDER.filter(func(id: StringName) -> bool: return find(id).category == category)
