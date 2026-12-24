class_name RecipeCatalog
## Mọi công thức, theo thứ tự hiện trong bảng chế tạo.

const DIR := "res://data/recipes/%s.tres"
const ORDER: Array[StringName] = [&"shovel", &"hand_torch", &"arrow_stone", &"rope", &"pickaxe", &"bow", &"spear", &"arrow_feather",
	&"leather_armor", &"wolf_cloak", &"swamp_boots", &"charcoal", &"iron_ingot", &"iron_axe", &"iron_sword", &"iron_helm", &"iron_armor",
	&"ember_amulet", &"leather", &"grilled_meat", &"grilled_fish", &"soup", &"hunter_stew", &"berry_pie", &"healing_potion",
	&"healing_potion_herb", &"frost_potion", &"night_potion", &"antidote"]
const CATEGORIES: Array[StringName] = [&"tools", &"weapons", &"gear", &"materials", &"food", &"potions"]
const CATEGORY_NAMES: Dictionary[StringName, String] = {&"tools": "Đồ nghề", &"weapons": "Vũ khí", &"gear": "Đồ mặc",
	&"materials": "Vật liệu", &"food": "Món ăn", &"potions": "Thuốc"}
## Trạm. &"" là hai bàn tay.
const STATIONS: Array[StringName] = [&"", &"workbench", &"forge", &"tannery", &"hearth", &"cauldron"]
const STATION_NAMES: Dictionary[StringName, String] = {&"": "Tay không", &"workbench": "Bàn thợ", &"forge": "Lò rèn",
	&"tannery": "Giá thuộc da", &"hearth": "Bếp lửa", &"cauldron": "Vạc nấu"}
## Mẻ nung, nấu, thuộc: đặt vào rồi đi làm việc khác, quay lại lấy.
const SLOW: Array[StringName] = [&"tannery", &"hearth", &"cauldron"]


static func find(id: StringName) -> RecipeDef:
	return load(DIR % id) as RecipeDef if id in ORDER else null


static func all() -> Array[RecipeDef]:
	var out: Array[RecipeDef] = []
	for id in ORDER:
		out.append(find(id))
	return out


static func is_slow(recipe: RecipeDef) -> bool:
	return recipe.station in SLOW or (recipe.station == &"forge" and recipe.category == &"materials")


## Tên của thứ làm ra, dù là món ăn hay đồ vật.
static func output_name(id: StringName) -> String:
	var food := FoodCatalog.find(id) if id in FoodCatalog.ORDER else null
	return food.display_name if food else ItemCatalog.find(id).display_name


static func output_text(id: StringName) -> String:
	var food := FoodCatalog.find(id) if id in FoodCatalog.ORDER else null
	return food.description if food else ItemCatalog.find(id).description
