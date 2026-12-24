class_name GearCatalog
extends RefCounted
## Đồ mặc và chỗ mặc.

const DIR := "res://data/gear/%s.tres"
const SLOTS: Array[StringName] = [&"head", &"body", &"back", &"neck", &"feet"]
const SLOT_NAMES := {&"head": "Đầu", &"body": "Thân", &"back": "Lưng", &"neck": "Cổ", &"feet": "Chân"}
const WORDS := {
	&"resist_slash": "đòn chém", &"resist_pierce": "đòn đâm", &"resist_blunt": "đòn đập",
	&"resist_fire": "lửa", &"resist_frost": "băng giá", &"resist_lightning": "sét", &"resist_poison": "độc",
}
const PACE := {&"move_speed": "tốc độ", &"stamina_regen": "hồi thể lực", &"health_regen": "hồi máu", &"aether_regen": "hồi aether"}


static func find(id: StringName) -> GearDef:
	return load(DIR % id) as GearDef if ItemCatalog.GEAR.has(id) else null


## Mỗi dòng một tác dụng, viết cho người chơi đọc.
static func boons(gear: GearDef) -> Array[String]:
	var out: Array[String] = []
	if gear.max_health > 0.0:
		out.append("+%d máu tối đa" % roundi(gear.max_health))
	if gear.max_stamina > 0.0:
		out.append("+%d thể lực tối đa" % roundi(gear.max_stamina))
	# Ba loại vũ khí giảm bằng nhau thì gộp một dòng.
	var blows: Array[StringName] = [&"resist_slash", &"resist_pierce", &"resist_blunt"]
	var same := blows.all(func(key: StringName) -> bool:
		return gear.modifiers.has(key) and is_equal_approx(gear.modifiers[key], gear.modifiers[blows[0]]))
	if same:
		out.append("Giảm %d%% sát thương vũ khí" % roundi((1.0 - gear.modifiers[blows[0]]) * 100.0))
	for key in gear.modifiers:
		if same and blows.has(key):
			continue
		var share := gear.modifiers[key]
		if WORDS.has(key):
			out.append("Giảm %d%% sát thương %s" % [roundi((1.0 - share) * 100.0), WORDS[key]])
		elif PACE.has(key):
			out.append("%+d%% %s" % [roundi((share - 1.0) * 100.0), PACE[key]])
	for id in gear.shorten:
		var effect := load("res://data/effects/%s.tres" % id) as EffectDef if ResourceLoader.exists("res://data/effects/%s.tres" % id) else null
		if effect:
			out.append("%s ngắn hơn %d%%" % [effect.display_name, roundi((1.0 - gear.shorten[id]) * 100.0)])
	if gear.warmth > 0.0:
		out.append("Giữ ấm")
	return out
