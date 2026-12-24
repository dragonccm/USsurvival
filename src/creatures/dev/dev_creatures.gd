extends Node3D
## Sân tập sinh vật, chụp chuỗi ảnh: --act=lineup|walk|run|chop|sweep|bow|stagger|death|rise|wolf|bars|pack|camp|night
## --who=draugr  --cam=side|front|three|far  --shots=TIỀN_TỐ --frames=N --every=GIÂY --wait=GIÂY --time=GIỜ

const CAMERAS := {
	"side": Vector3(3.4, 1.2, 0.0), "front": Vector3(0.0, 1.2, -3.4), "three": Vector3(2.3, 1.5, -2.8), "far": Vector3(7.0, 3.4, 7.0),
}
const ATTACKS := {&"chop": 0, &"sweep": 1}

var creatures := Creatures.new()

var _args := DevArgs.parse()
var _act: String = _args.get("act", "lineup")
var _who := StringName(_args.get("who", "draugr") as String)
var _state := WorldState.new()
var _dummy := DummyFighter.new()
var _subject: Creature
var _camera := Camera3D.new()
var _ground: Node


func _ready() -> void:
	_state.time_of_day = float(_args.get("time", 10.0))
	add_child(_camera)
	_camera.fov = 45.0
	_camera.make_current()
	add_child(_dummy)
	if _act in ["camp", "night"]:
		await _open_world()
	else:
		_ground = StubWorld.new(false)
		add_child(_ground)
		_light()
	add_child(creatures)
	creatures.setup(_ground, _state)
	creatures.set_focus(_dummy)
	await get_tree().physics_frame
	_direct()
	if _args.has("shots"):
		_capture()


func _process(_delta: float) -> void:
	if is_instance_valid(_subject):
		var at := _subject.get_global_transform_interpolated().origin
		_look(at, at + CAMERAS[_args.get("cam", "three")])


func _look(at: Vector3, from: Vector3) -> void:
	_camera.global_position = from
	_camera.look_at(at + Vector3.UP * 0.95)


func _direct() -> void:
	if _act in ["camp", "night"]: # _open_world đã đặt chỗ đứng và camera
		if _act == "night":
			creatures.night._wait = 0.0
		return
	var origin := Vector3(0, 2, 0)
	_dummy.global_position = Vector3(0, 2, 25) # sau lưng, ngoài tầm nhìn
	match _act:
		"lineup":
			var x := -1.6
			for id: StringName in [&"draugr", &"skeleton_archer", &"ice_wolf"]:
				var c := creatures.spawn_quiet(id, origin + Vector3(x, 0, 0)) if id != &"ice_wolf" else creatures.spawn(id, origin + Vector3(x, 0, 0), _dummy, 99.0)
				_freeze(c)
				x += 1.6
			_look(origin, origin + Vector3(1.2, 1.4, -5.2))
		"walk", "run":
			_subject = _solo(origin + Vector3(0, 0, 14))
			_march()
		"chop", "sweep":
			_subject = _solo(origin)
			_dummy.global_position = origin + Vector3(0, 0, -1.6)
			_subject.def = _subject.def.duplicate()
			_subject.def.attacks = [_subject.def.attacks[ATTACKS[StringName(_act)]]] as Array[AttackDef]
		"bow":
			_who = &"skeleton_archer"
			_subject = _solo(origin)
			_dummy.global_position = origin + Vector3(0, 0, -11)
		"stagger":
			_subject = _solo(origin)
			_subject.on_parried(_dummy)
		"death":
			_subject = _solo(origin)
			_subject.take_hit(HitInfo.create(_dummy, Combat.PLAYERS, {&"fire": 999.0}))
		"rise":
			_subject = creatures.spawn(_who, origin)
		"wolf":
			_dummy.global_position = origin
			creatures.spawn(&"ice_wolf", origin + Vector3(1.6, 0, 0.5), _dummy, 30.0)
			creatures.spawn_quiet(&"draugr", origin + Vector3(0, 0, -7))
			_look(origin + Vector3(0, 0, -2), origin + Vector3(5.5, 2.4, 3.0))
		"bars":
			_bars(origin)
		"pack":
			_dummy.global_position = origin
			for i in 5:
				creatures.spawn_quiet(&"draugr" if i < 4 else &"skeleton_archer", origin + Vector3.FORWARD.rotated(Vector3.UP, i * 1.25) * 8.0)
			_look(origin, origin + Vector3(5.5, 6.0, 6.5))


func _solo(at: Vector3) -> Creature:
	var c := creatures.spawn_quiet(_who, at) if _who != &"ice_wolf" else creatures.spawn(_who, at, _dummy, 99.0)
	c.rotation.y = 0.0
	if _act not in ["walk", "run", "stagger", "death"]:
		c.senses.set_target(_dummy)
		c.brain.go(&"chase")
	return c


func _freeze(c: Creature) -> void:
	c.rotation.y = 0.0
	c.brain.go(&"patrol")
	c.brain._state.set(&"_rest", 999.0)


## Đi thẳng để soi bàn chân trên lưới 1 m.
func _march() -> void:
	var speed := _subject.def.walk_speed if _act == "walk" else _subject.def.run_speed
	while is_instance_valid(_subject):
		if _subject.brain.current != &"patrol":
			_subject.brain.go(&"patrol")
		_subject.brain._state.set(&"_rest", 999.0)
		_subject.motor.go_to(Vector3(0, 2, -100), speed)
		await get_tree().physics_frame


func _bars(origin: Vector3) -> void:
	var burn := EffectDef.new()
	burn.id = &"burn"
	burn.damage_per_second = {&"fire": 0.01}
	var chill := EffectDef.new()
	chill.id = &"chill"
	chill.modifiers = {&"move_speed": 0.6}
	for i in 3:
		var c := creatures.spawn_quiet(&"draugr" if i < 2 else &"skeleton_archer", origin + Vector3(i * 1.7 - 1.7, 0, 0))
		_freeze(c)
		c.vitals.health = c.def.max_health * [0.9, 0.55, 0.25][i]
		c.vitals.stagger = c.def.stagger_limit * [0.0, 0.5, 0.85][i]
		c.vitals._stagger_hold = 99.0
		c.view.bar.wake(99.0)
		if i > 0:
			c.vitals.status.apply(burn if i == 1 else chill)
	_look(origin, origin + Vector3(0, 1.6, -6.0))


## Cảnh thật: đứng cạnh một trại trên đảo.
func _open_world() -> void:
	_dummy.visible = false
	var world: World = (load("res://scenes/world.tscn") as PackedScene).instantiate()
	add_child(world)
	world.setup(_state)
	world.set_weather(StringName(_args.get("weather", "clear") as String), true)
	var plan := CampPlanner.plan(_state.world_seed, world.spawn_point(), GroundMap.new(world), world.generator)
	var camp := plan[int(_args.get("camp", 0))]
	var yaw := deg_to_rad(float(_args.get("yaw", 30)))
	var at: Vector3 = camp.at + Vector3(0, 0, float(_args.get("away", 15))).rotated(Vector3.UP, yaw)
	at.y = world.height_at(at.x, at.z)
	_dummy.global_position = at
	_dummy.collision_mask = 0
	world.set_focus(_dummy)
	_look(camp.at, at + Vector3.UP * 2.4)
	_ground = world
	await world.ready_to_play


func _light() -> void:
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 205, 0)
	sun.light_energy = 1.5
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.shadow_enabled = true
	add_child(sun)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.3, 0.36, 0.42)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.65, 0.8)
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	var holder := WorldEnvironment.new()
	holder.environment = environment
	add_child(holder)


func _capture() -> void:
	await get_tree().create_timer(float(_args.get("wait", 0.5))).timeout
	var strip: Image
	var frames := int(_args.get("frames", 1))
	for i in frames:
		await RenderingServer.frame_post_draw
		var shot := get_viewport().get_texture().get_image()
		if strip == null:
			strip = Image.create_empty(shot.get_width() * mini(frames, 4), shot.get_height() * ceili(frames / 4.0), false, shot.get_format())
		strip.blit_rect(shot, Rect2i(Vector2i.ZERO, shot.get_size()), Vector2i(i % 4 * shot.get_width(), i / 4 * shot.get_height()))
		if i < frames - 1:
			await get_tree().create_timer(float(_args.get("every", 0.1))).timeout
	strip.save_png(_args.shots)
	print("SHOT %s %s" % [_args.shots, creatures.stats()])
	get_tree().quit()
