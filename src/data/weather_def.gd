class_name WeatherDef
extends Resource
## Một kiểu thời tiết. Thêm thời tiết mới = thêm một file .tres trong data/weather/.

@export var id: StringName
@export var display_name: String
@export_range(0, 1) var cloud_cover := 0.3
@export_range(0, 1) var sun_multiplier := 1.0
@export var fog_density := 0.004 ## mật độ volumetric fog
@export var fog_tint := Color(0.75, 0.82, 0.9)
@export_range(0, 1) var wind_strength := 0.35
@export_range(0, 1) var rain := 0.0
@export_range(0, 1) var snow := 0.0
@export_range(0, 1) var wetness := 0.0
@export_range(0, 1) var lightning := 0.0
@export_range(0, 1) var aurora := 0.0 ## chỉ hiện vào ban đêm
@export_range(0, 1) var dusk := 0.0 ## tối sầm giữa ban ngày (trận boss): trời sẫm lại, cực quang và rune sáng như đêm
@export var weight := 1.0 ## xác suất tương đối khi đổi thời tiết
