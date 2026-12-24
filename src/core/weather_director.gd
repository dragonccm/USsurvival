class_name WeatherDirector
extends RefCounted
## Quyết định khi nào đổi sang thời tiết nào. Thuần logic: co-op thì chỉ máy chủ chạy.

const DIR := "res://data/weather"
const MIN_HOURS := 3.0
const MAX_HOURS := 8.0

var defs: Array[WeatherDef] = []
var _rng := RandomNumberGenerator.new()
var _hours_left := 0.0


func _init(world_seed: int) -> void:
	_rng.seed = hash([world_seed, "weather"])
	_hours_left = _rng.randf_range(MIN_HOURS, MAX_HOURS)
	# ResourceLoader.list_directory chạy đúng cả trong bản xuất, nơi .tres bị đổi tên.
	for file in ResourceLoader.list_directory(DIR):
		var def := load(DIR.path_join(file)) as WeatherDef
		if def:
			defs.append(def)


## Trả về id thời tiết mới, hoặc &"" nếu giữ nguyên.
func advance(hours: float, current: StringName) -> StringName:
	_hours_left -= hours
	if _hours_left > 0.0:
		return &""
	_hours_left = _rng.randf_range(MIN_HOURS, MAX_HOURS)
	return _pick(current)


func _pick(current: StringName) -> StringName:
	var total := 0.0
	for d in defs:
		if d.id != current:
			total += d.weight
	var roll := _rng.randf() * total
	for d in defs:
		if d.id == current:
			continue
		roll -= d.weight
		if roll <= 0.0 and d.weight > 0.0:
			return d.id
	return &""
