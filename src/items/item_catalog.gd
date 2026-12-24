class_name ItemCatalog
extends RefCounted
## Vật liệu, đồ nghề, đồ mặc và vật phẩm sử thi. Thứ tự này là thứ tự hiện trong túi.

const DIR := "res://data/items/%s.tres"
const MATERIALS: Array[StringName] = [&"wood", &"stone", &"fiber", &"resin", &"bone", &"hide", &"feather", &"clay", &"dirt",
	&"charcoal", &"rope", &"leather", &"iron_ore", &"iron_ingot", &"ember_shard", &"fish_raw", &"venom_gland", &"troll_blood", &"spirit_dust"]
const TOOLS: Array[StringName] = [&"axe", &"shovel", &"pickaxe", &"spear", &"bow", &"hand_torch", &"iron_axe", &"iron_sword"]
const AMMO: Array[StringName] = [&"arrow"]
const GEAR: Array[StringName] = [&"wolf_cloak", &"leather_armor", &"iron_armor", &"iron_helm", &"swamp_boots", &"ember_amulet"]
const RUNES: Array[StringName] = [&"rune_fire", &"rune_frost", &"rune_storm"]
const ORDER: Array[StringName] = MATERIALS + AMMO + TOOLS + GEAR + RUNES + [&"giant_heart"]


static func find(id: StringName) -> ItemDef:
	return load(DIR % id) as ItemDef if ORDER.has(id) else null


## Có thật trong game không: vật liệu, vật sử thi hoặc món ăn.
static func knows(id: StringName) -> bool:
	return ORDER.has(id) or FoodCatalog.ORDER.has(id)


static func name_of(id: StringName) -> String:
	if ORDER.has(id):
		return find(id).display_name
	var food := FoodCatalog.find(id)
	return food.display_name if food else String(id)
