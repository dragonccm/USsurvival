class_name FoodCatalog
extends RefCounted
## Danh sách món ăn và thuốc. Năm món đầu nằm sẵn ở phím 5–9 (PlayerState.belt).

const DIR := "res://data/foods/%s.tres"
const ORDER: Array[StringName] = [&"meat", &"honey", &"soup", &"mead", &"mushroom",
	&"berries", &"grilled_meat", &"grilled_fish", &"hunter_stew", &"berry_pie",
	&"healing_potion", &"frost_potion", &"night_potion", &"antidote"]
const STARTING := {&"meat": 2, &"honey": 2, &"soup": 1, &"mead": 1, &"mushroom": 1}


## null khi không có món đó (id có thể tới từ file lưu hoặc mạng).
static func find(id: StringName) -> FoodDef:
	return load(DIR % id) as FoodDef if ORDER.has(id) else null
