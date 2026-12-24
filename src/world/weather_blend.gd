class_name WeatherBlend
extends RefCounted
## Thời tiết đang hiển thị: chuyển mềm giữa hai WeatherDef. Các hệ khác chỉ đọc số đã trộn.

const FIELDS: Array[StringName] = [&"cloud_cover", &"sun_multiplier", &"fog_density", &"fog_tint", &"wind_strength",
		&"rain", &"snow", &"wetness", &"lightning", &"aurora", &"dusk"]
const TRANSITION_SEC := 22.0

var cloud_cover := 0.3
var sun_multiplier := 1.0
var fog_density := 0.004
var fog_tint := Color.WHITE
var wind_strength := 0.3
var rain := 0.0
var snow := 0.0
var wetness := 0.0
var lightning := 0.0
var aurora := 0.0
var dusk := 0.0

var _target: WeatherDef
var _from: Dictionary = {}
var _progress := 1.0
var _seconds := TRANSITION_SEC


func set_target(def: WeatherDef, instant: bool, seconds := TRANSITION_SEC) -> void:
	_target = def
	_seconds = seconds
	_progress = 1.0 if instant else 0.0
	for f in FIELDS:
		_from[f] = get(f)
	if instant:
		_mix(1.0)


func advance(delta: float) -> void:
	if _progress < 1.0:
		_progress = minf(_progress + delta / _seconds, 1.0)
		_mix(smoothstep(0.0, 1.0, _progress))


## 0 trong, 1 đặc sương; dùng cho trời và sương chiều sâu.
func murk() -> float:
	return smoothstep(0.012, 0.05, fog_density)


func _mix(t: float) -> void:
	for f in FIELDS:
		set(f, lerp(_from[f], _target.get(f), t))
