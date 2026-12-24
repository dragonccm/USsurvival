class_name StatusEffects
extends RefCounted
## Tập trạng thái đang có trên một nhân vật hay quái vật. Thuần dữ liệu.

var shorten: Dictionary[StringName, float] = {} ## id -> phần thời gian còn lại, nhờ đồ đang mặc
var _active: Dictionary[StringName, Dictionary] = {} ## id -> {def, left}


## Cùng loại thì làm mới thời gian, giữ mức dài hơn; không cộng dồn.
func apply(def: EffectDef, duration := -1.0) -> void:
	var time: float = (duration if duration >= 0.0 else def.duration) * shorten.get(def.id, 1.0)
	if _active.has(def.id):
		time = maxf(time, _active[def.id].left)
	_active[def.id] = {"def": def, "left": time}


func remove(id: StringName) -> void:
	_active.erase(id)


func has(id: StringName) -> bool:
	return _active.has(id)


func time_left(id: StringName) -> float:
	return _active[id].left if _active.has(id) else 0.0


func defs() -> Array[EffectDef]:
	var list: Array[EffectDef] = []
	for entry in _active.values():
		list.append(entry.def)
	return list


## Tích các hệ số của mọi trạng thái; 1.0 khi không có gì.
func multiplier(key: StringName) -> float:
	var product := 1.0
	for entry in _active.values():
		product *= float(entry.def.modifiers.get(key, 1.0))
	return product


func resist() -> Dictionary:
	var out := {}
	for entry in _active.values():
		for key: StringName in entry.def.modifiers:
			var name := String(key)
			if name.begins_with("resist_"):
				var type := StringName(name.trim_prefix("resist_"))
				out[type] = float(out.get(type, 1.0)) * float(entry.def.modifiers[key])
	return out


## Trả về tổng sát thương theo thời gian của bước này: loại -> lượng.
func tick(delta: float) -> Dictionary:
	var harm := {}
	for id: StringName in _active.keys():
		var entry := _active[id]
		var step := minf(delta, entry.left)
		for type: StringName in entry.def.damage_per_second:
			harm[type] = float(harm.get(type, 0.0)) + float(entry.def.damage_per_second[type]) * step
		entry.left -= delta
		if entry.left <= 0.0:
			_active.erase(id)
	return harm


func to_dict() -> Dictionary:
	var out := {}
	for id: StringName in _active:
		out[String(id)] = _active[id].left
	return out


## Nạp lại từ to_dict(); định nghĩa đọc từ data/effects/<id>.tres.
func load_dict(d: Dictionary) -> void:
	_active.clear()
	for id: String in d:
		var path := "res://data/effects/%s.tres" % id
		if id.is_valid_filename() and ResourceLoader.exists(path):
			apply(load(path) as EffectDef, float(d[id]))
