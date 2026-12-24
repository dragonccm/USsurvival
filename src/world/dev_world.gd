extends Node3D
## Bệ thử World: chụp ảnh và đo hiệu năng từ dòng lệnh, không cần người chơi.
## --shot=path --time=H --weather=id --pos=x,y,z --look=x,y,z --preset=medium --bench=SECONDS --seed=N --hold=SEC
## --series=dir/a.png:H:weather[:pos[:look]];... chụp nhiều cảnh trong một lần chạy.

const EYE := 1.75
const BENCH_SPEED := 7.6
const BENCH_WARMUP := 2.0

var _args: Dictionary = {}
var _state := WorldState.new()
var _is_ready := false
var _clock := 0.0
var _frames: PackedFloat32Array = []
var _gpu := 0.0
var _cpu := 0.0
var _draws := 0
var _primitives := 0
var _path_angle := 0.0
var _shots: Array[PackedStringArray] = []

@onready var _world: World = $World
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var pair := arg.trim_prefix("--").split("=", true, 1)
		_args[pair[0]] = pair[1] if pair.size() > 1 else ""
	_state.world_seed = int(_args.get("seed", "1337"))
	_state.time_of_day = float(_args.get("time", "8.5"))
	Graphics.set_preset(StringName(_args.get("preset", "medium")), false)
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	_world.ready_to_play.connect(func() -> void: _is_ready = true)
	var start := Time.get_ticks_msec()
	_world.setup(_state)
	print("setup_ms=%d" % (Time.get_ticks_msec() - start))
	_world.set_weather(StringName(_args.get("weather", "clear")), true)
	_place_camera()
	if _args.has("shot"):
		_shots.append(PackedStringArray([_args.shot]))
	for item in (_args.get("series", "") as String).split(";", false):
		_shots.append(item.split(":"))
	_stage(0)


## Đặt giờ, thời tiết và camera cho cảnh thứ i.
func _stage(i: int) -> void:
	_clock = 0.0
	if i >= _shots.size() or _shots[i].size() < 2:
		return
	var shot := _shots[i]
	_state.time_of_day = float(shot[1])
	_world.set_weather(StringName(shot[2]), true)
	for k in range(3, shot.size()):
		_args["pos" if k == 3 else "look"] = shot[k]
	_place_camera()


func _place_camera() -> void:
	var ahead := Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
	var spawn := _world.spawn_point()
	var pos := _vector("pos", spawn + Vector3.UP * EYE)
	# y nhỏ hơn mặt đất nghĩa là "đứng trên mặt đất tại x,z".
	pos.y = maxf(pos.y, maxf(_world.height_at(pos.x, pos.z), 0.0) + EYE)
	_camera.position = pos
	_camera.look_at(_vector("look", pos + ahead * 20.0 + Vector3.UP * 5.0))


func _vector(key: String, fallback: Vector3) -> Vector3:
	if not _args.has(key):
		return fallback
	var p: PackedFloat64Array = (_args[key] as String).split_floats(",")
	return Vector3(p[0], p[1], p[2])


func _process(delta: float) -> void:
	if not _is_ready:
		return
	_clock += delta
	if _args.has("bench"):
		_bench(delta)
	elif not _shots.is_empty() and _clock > float(_args.get("hold", "0.7")) and _world.stats().pending == 0:
		_is_ready = false
		await RenderingServer.frame_post_draw
		var path := _shots[0][0]
		var err := get_viewport().get_texture().get_image().save_png(path)
		print("shot=%s err=%d stats=%s" % [path, err, _world.stats()])
		_print_counters()
		_shots.pop_front()
		if _shots.is_empty():
			get_tree().quit(err)
		_stage(0)
		_is_ready = true


## Chạy vòng quanh đảo với tốc độ nước rút, nhìn theo hướng đi: vừa vẽ vừa nạp chunk.
func _bench(delta: float) -> void:
	var radius := 185.0
	_path_angle += BENCH_SPEED * delta / radius
	var a := _path_angle + 2.2
	var at := Vector3(cos(a) * radius, 0, sin(a) * radius)
	at.y = maxf(_world.height_at(at.x, at.z), 0.5) + 2.4
	_camera.position = _camera.position.lerp(at, minf(delta * 6.0, 1.0)) if _clock > 0.2 else at
	_camera.look_at(_camera.position + Vector3(-sin(a), -0.06, cos(a)))
	if _clock < BENCH_WARMUP:
		return
	var vp := get_viewport().get_viewport_rid()
	_frames.append(delta * 1000.0)
	_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
	_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_draws = maxi(_draws, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	_primitives = maxi(_primitives, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if _clock > BENCH_WARMUP + float(_args.bench):
		_is_ready = false
		_report()
		get_tree().quit()


func _report() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var n := sorted.size()
	var total := 0.0
	for f in sorted:
		total += f
	var worst := 0.0
	var tail := maxi(n / 100, 1)
	for i in tail:
		worst += sorted[n - 1 - i]
	print("fps_avg=%.1f fps_1%%low=%.1f frame_max_ms=%.2f median_ms=%.2f gpu_ms=%.2f cpu_render_ms=%.2f frames=%d" % [
		1000.0 * n / total, 1000.0 * tail / worst, sorted[n - 1], sorted[n / 2], _gpu / n, _cpu / n, n])
	print("draws_max=%d primitives_max=%d stats=%s" % [_draws, _primitives, _world.stats()])
	_print_counters()


func _print_counters() -> void:
	print("draws=%d primitives=%d vram_mb=%.0f gpu_ms=%.2f" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
