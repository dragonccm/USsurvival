class_name World
extends Node3D
## Mặt tiền của mô-đun thế giới: ghép địa hình, trời, biển, thời tiết và chuyển trạng thái xuống từng phần.

signal ready_to_play
signal ground_changed(area: Rect2) ## đất vừa bị đào hay đắp trong khung này (mét, trên mặt XZ)

const WEATHER_PATH := "res://data/weather/%s.tres"
const SNOW_SETTLE_SEC := 45.0
const CHEST := 1.05 ## m: giữa thân nhân vật, lá chắn chỗ này thì rã ra
## Thứ tự phải khớp IslandGenerator.biome_weights().
const BIOMES: Array[BiomeDef] = [
	preload("res://data/biomes/meadow.tres"),
	preload("res://data/biomes/forest.tres"),
	preload("res://data/biomes/highland.tres"),
	preload("res://data/biomes/swamp.tres"),
	preload("res://data/biomes/steppe.tres"),
	preload("res://data/biomes/sand.tres"),
	preload("res://data/biomes/oasis.tres"),
	preload("res://data/biomes/ember.tres"),
]

var state: WorldState
var blessing := 0.0 ## 0..1: tán Yggdrasil bừng sáng và đêm nào cũng có cực quang. Saga ghi
var generator: IslandGenerator
var digger: Digger ## luật đào đất; Nature gán, null thì đào đâu cũng được

var _focus: Node3D
var _weather := WeatherBlend.new()
var _shown_weather: StringName
var _time := 0.0
var _snow := 0.0 ## lớp tuyết đang phủ; đọng và tan chậm hơn thời tiết
var _ground: ShaderMaterial
var _library: ScatterLibrary
var _waves: OceanWaves
var _air := MagicAir.new()

@onready var _streamer: ChunkStreamer = $Chunks
@onready var _far: FarIsland = $FarIsland
@onready var _backdrop: Backdrop = $Backdrop
@onready var _ruins: Ruins = $Ruins
@onready var _ocean: Ocean = $Ocean
@onready var _sky: SkyController = $Sky
@onready var _precipitation: Precipitation = $Precipitation


func setup(p_state: WorldState) -> void:
	state = p_state
	generator = IslandGenerator.new(state.world_seed)
	_waves = OceanWaves.new(generator)
	_library = ScatterLibrary.new(BIOMES)
	var builder := ChunkBuilder.new(generator, BIOMES, _library.slots)
	_ground = _terrain_material()
	_streamer.setup(builder, _ground, state)
	for kind: Dictionary in StumpField.KINDS.values():
		StumpField.mesh_of(kind.bark) # nạp sẵn, kẻo nhát rìu hạ cây đầu tiên phải đọc đĩa
	_streamer.near_ready.connect(ready_to_play.emit)
	_far.setup(builder, _waves, _ground)
	_backdrop.setup(generator)
	_ruins.setup(generator)
	_ocean.setup(_waves)
	_sky.setup()
	_precipitation.setup()
	add_child(_air)
	_air.setup(_waves, Vector3(generator.ruin_center.x, generator.ruin_height, generator.ruin_center.y))
	Graphics.preset_changed.connect(_on_preset_changed)
	_on_preset_changed(Graphics.preset)
	set_weather(state.weather_id, true)


func set_focus(target: Node3D) -> void:
	_focus = target


func spawn_point() -> Vector3:
	return generator.spawn_point()


## Đất ở đây đã có va chạm để đứng lên chưa.
func is_solid_at(point: Vector3) -> bool:
	return _streamer.is_solid_at(point)


func runestones() -> Array[Runestone]:
	return _ruins.runestones


## Vùng đất ở một điểm: &"island", &"swamp" (Myrkmýrr) hoặc &"desert" (Rìa Múspell, gồm cả thảo nguyên khô).
func land_at(at: Vector3) -> StringName:
	return generator.land_at(at.x, at.z)


func height_at(x: float, z: float) -> float:
	return generator.surface_height(x, z) + _streamer.soil.surface(x, z)


## Đào (depth > 0, mét ở tâm nhát xẻng) hoặc đắp (depth < 0). Trả về {"refusal": câu cho người chơi, "" nếu được; "moved": m³ đất}.
## Mesh, va chạm và height_at đổi ngay trong khung này; luật cấm nằm ở Nature.digger.
func dig(at: Vector3, radius: float, depth: float) -> Dictionary:
	var refusal := digger.refusal(at, radius, depth) if digger else ""
	if refusal != "":
		return {"refusal": refusal, "moved": 0.0}
	var changed := _streamer.dig(Vector2(at.x, at.z), radius, depth, digger.lock(at, radius) if digger else func(_v: Vector2i) -> bool: return false)
	if changed.is_empty():
		return {"refusal": Digger.LIMIT[int(depth < 0.0)], "moved": 0.0}
	var moved := 0.0
	var area := Rect2(Vector2(changed.keys()[0]), Vector2.ZERO)
	for v in changed:
		moved += changed[v]
		area = area.expand(v)
	ground_changed.emit(area.grow(1.0))
	return {"refusal": "", "moved": absf(moved)}


## Cao độ một đỉnh lưới 1 m; gần người chơi thì đọc thẳng lưới đã dựng nên rất rẻ.
func corner_at(v: Vector2i) -> float:
	return _streamer._corner(v)


## 0..1: tuyết đang phủ, đất đang ướt, và chớp đang đánh.
func snow() -> float:
	return _snow


func wetness() -> float:
	return _weather.wetness


func lightning() -> float:
	return _weather.lightning


## Chỗ này đã dọn làm nền nhà.
func is_swept(at: Vector3) -> bool:
	var coord := Vector2i((Vector2(at.x, at.z) / ChunkBuilder.SIZE).floor())
	return ClearMask.covers(_streamer.ledger.mask_of(coord), at.x - coord.x * ChunkBuilder.SIZE, at.z - coord.y * ChunkBuilder.SIZE)


## Lớp đào đắp, chỉ để đọc.
func soil() -> DugSoil:
	return _streamer.soil


func water_height_at(x: float, z: float) -> float:
	return _waves.height_at(x, z)


## Ghi vào state để lưu/đồng bộ; phần nhìn chuyển dần trong seconds giây trừ khi instant.
func set_weather(id: StringName, instant := false, seconds := WeatherBlend.TRANSITION_SEC) -> void:
	var path := WEATHER_PATH % id
	if not ResourceLoader.exists(path):
		push_error("World: không có thời tiết '%s'" % id)
		return
	state.weather_id = id
	_shown_weather = id
	_weather.set_target(load(path) as WeatherDef, instant, seconds)
	if instant:
		_apply_snow(_weather.snow)
	Events.weather_changed.emit(id)


## Dọn cây cỏ trong một khoảnh đất. Gọi sau setup() và trước khung hình đầu tiên.
func add_clearing(at: Vector3, radius: float) -> void:
	generator.clearings.append(Vector3(at.x, at.z, radius))


## San phẳng nền trong một khoảnh đất, mép thoải dần. Cùng hạn gọi như add_clearing().
func level_ground(at: Vector3, radius: float) -> void:
	generator.pads.append(Vector4(at.x, at.z, at.y, radius))


## Dọn cỏ, hoa, bụi và cây non (thứ đi xuyên qua được) lúc đang chơi; nhớ cho cả chunk nạp lại sau. Gọi trùng chỗ thì gần như miễn phí.
## Không ghi vào state: Building nạp nhà từ file lưu thì gọi lại cho từng mảnh.
func clear_plants(at: Vector3, radius: float) -> void:
	_streamer.clear_plants(at, radius)


## occupied(at: Vector2) -> bool: chỗ có nhà thì cây đã chặt không mọc lại.
func guard_regrowth(occupied: Callable) -> void:
	_streamer.ledger.occupied = occupied


## Cây, gỗ, đá đang đứng quanh một điểm (ô vuông cạnh 2 × reach), chỉ trong vùng đã nạp.
func plants_near(at: Vector3, reach: float) -> Array[PlantSpot]:
	return _streamer.plants_near(at, reach)


## Nghiêng một cây quanh gốc của nó; Basis() trả về như cũ.
func pose_plant(spot: PlantSpot, turn: Basis) -> void:
	_streamer.pose_plant(spot, turn)


## Đốn hẳn: mất hình, mất va chạm, ghi vào state.felled, cây to để lại gốc.
func fell_plant(spot: PlantSpot) -> void:
	_streamer.fell_plant(spot)


## Mesh gốc theo loài của mọi cây, đá chặt được.
func plant_slots() -> Array[ScatterSlot]:
	return _library.slots.filter(func(slot: ScatterSlot) -> bool:
		return not slot.is_fine() and (slot.def.collision_radius > 0.0 or slot.def.collision_height >= 2.5))


## Lượng mưa hiện tại 0..1 (đã trộn khi chuyển thời tiết); gameplay dùng cho trạng thái Ướt.
func rain() -> float:
	return _weather.rain


func stats() -> Dictionary:
	return _streamer.stats()


func _process(delta: float) -> void:
	if state == null:
		return
	# Máy khách co-op nhận weather_id qua state chứ không gọi set_weather.
	if state.weather_id != _shown_weather:
		set_weather(state.weather_id)
	_time += delta
	_weather.advance(delta)
	state.wind_strength = _weather.wind_strength
	var night := maxf(state.night_amount(), _weather.dusk)
	var wind := state.wind_vector()
	RenderingServer.global_shader_parameter_set(&"wind_dir", wind)
	RenderingServer.global_shader_parameter_set(&"wind_strength", _weather.wind_strength)
	RenderingServer.global_shader_parameter_set(&"wetness", _weather.wetness)
	RenderingServer.global_shader_parameter_set(&"night_amount", night)

	var camera := get_viewport().get_camera_3d()
	var eye := camera.global_position if camera else spawn_point()
	var center := _focus.global_position if is_instance_valid(_focus) else eye
	_update_snow(delta)
	_sky.blessing = blessing
	_sky.update(delta, state.time_of_day, night, _weather, wind)
	_backdrop.update(_sky.environment.sky.sky_material as ShaderMaterial, eye, _weather.fog_density)
	_ocean.update(delta, eye, state.wind_angle, _weather.wind_strength, _time)
	_precipitation.update(eye, wind, _weather, _sky.environment.fog_light_color.srgb_to_linear() * 1.3 + Color(0.03, 0.04, 0.05))
	_air.update(delta, center, DayPalette.sun_direction(state.time_of_day).y, night, _weather, wind, _sky.environment.fog_light_color.srgb_to_linear())
	_ruins.update(night)
	RenderingServer.global_shader_parameter_set(&"hero_at", center + Vector3.UP * CHEST)
	_streamer.update_regrowth(delta)
	_streamer.update_focus(center)
	_far.update(center, _streamer.covered_radius())


func _update_snow(delta: float) -> void:
	var next := move_toward(_snow, _weather.snow, delta / SNOW_SETTLE_SEC)
	if not is_equal_approx(next, _snow):
		_apply_snow(next)


func _apply_snow(cover: float) -> void:
	_snow = cover
	RenderingServer.global_shader_parameter_set(&"snow_cover", _snow)


func _on_preset_changed(_preset: StringName) -> void:
	var view: float = Graphics.value("view")
	_library.set_view_scale(view)
	_streamer.refresh(view, Graphics.value("grass"))


func _terrain_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/terrain.gdshader")
	mat.set_shader_parameter("albedo_array", preload("res://shaders/textures/terrain_albedo.png"))
	mat.set_shader_parameter("normal_array", preload("res://shaders/textures/terrain_normal.png"))
	mat.set_shader_parameter("noise_tex", preload("res://shaders/textures/noise.png"))
	mat.set_shader_parameter("rock_color", BIOMES[2].rock_color)
	mat.set_shader_parameter("shore_color", BIOMES[0].shore_color)
	mat.set_shader_parameter("ruin", Vector4(generator.ruin_center.x, generator.ruin_center.y, 11.0, 0))
	return mat
