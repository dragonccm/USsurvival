extends CharacterBody3D

enum EnemyType { REGULAR, BOSS }

const REGULAR_DAMAGE_ATTACK_LOCK := 0.7
const BOSS_ATTACK_INTERVAL := 1.0

@export_category("Enemy Type")
@export var enemy_type: EnemyType = EnemyType.REGULAR
@export_category("Enemy Stats")
@export_range(1, 10000, 1) var maximum_health: int = 60
@export_range(1, 1000, 1) var attack_strength: int = 10
@export_category("Enemy Behavior")
@export_range(0.5, 50.0, 0.1) var detection_range: float = 9.0
@export_range(0.5, 10.0, 0.1) var attack_range: float = 1.7
@export_range(0.1, 20.0, 0.1) var move_speed: float = 3.2
@export_range(0.1, 10.0, 0.1) var attack_cooldown: float = 1.2
@export_category("Coin Reward")
@export_range(0, 1000, 1) var minimum_coin_reward: int = 10
@export_range(0, 1000, 1) var maximum_coin_reward: int = 30
@export_range(0.0, 100.0, 0.5) var coin_reward_radius: float = 12.0
@export_category("Model")
@export var model_scale: float = 1.0

var health: int
var _target: CharacterBody3D
var _animation_player: AnimationPlayer
var _animation_names: Dictionary = {}
var _health_bar: ProgressBar
var _health_bar_sprite: Sprite3D
var _state: StringName = &""
var _cooldown: float = 0.0
var _damage_attack_lock_remaining: float = 0.0
var _attack_active: bool = false
var _attack_hit_applied: bool = false
var _dead: bool = false
var _gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))

func _ready() -> void:
	add_to_group("enemy")
	health = maximum_health
	$Model.scale = Vector3.ONE * model_scale
	_create_health_bar()
	_animation_player = _find_animation_player(self)
	if _animation_player == null:
		push_warning("Enemy prefab has no AnimationPlayer: " + name)
		return
	_animation_names[&"idle"] = _find_animation(["idle"])
	_animation_names[&"run"] = _find_animation(["run", "walk"])
	_animation_names[&"attack"] = _find_animation(["attack"])
	_animation_names[&"hit"] = _find_animation(["hit", "hurt", "recieve", "receive"])
	_animation_names[&"die"] = _find_animation(["death", "die"])
	for key in _animation_names:
		var clip_name: StringName = _animation_names[key]
		if clip_name != &"":
			var clip := _animation_player.get_animation(clip_name)
			if clip:
				clip.loop_mode = Animation.LOOP_LINEAR if key in [&"idle", &"run"] else Animation.LOOP_NONE
	_animation_player.animation_finished.connect(_on_animation_finished)
	_play_state(&"idle")

func _physics_process(delta: float) -> void:
	if _dead:
		return
	_cooldown = maxf(_cooldown - delta, 0.0)
	_damage_attack_lock_remaining = maxf(_damage_attack_lock_remaining - delta, 0.0)
	if not is_instance_valid(_target):
		_target = get_tree().get_first_node_in_group("player") as CharacterBody3D
	var desired := Vector3.ZERO
	var distance := INF
	if is_instance_valid(_target):
		var offset := _target.global_position - global_position
		offset.y = 0.0
		distance = offset.length()
		if distance <= detection_range and distance > 0.01:
			var direction := offset / distance
			rotation.y = lerp_angle(rotation.y, atan2(direction.x, direction.z), delta * 6.0)
			if distance <= attack_range:
				if _cooldown <= 0.0 and _damage_attack_lock_remaining <= 0.0 and not _attack_active:
					_start_attack()
			elif not _attack_active:
				desired = direction * move_speed
		else:
			_target = null
	velocity.x = move_toward(velocity.x, desired.x, move_speed * 8.0 * delta)
	velocity.z = move_toward(velocity.z, desired.z, move_speed * 8.0 * delta)
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
	else:
		velocity.y -= _gravity * delta
	move_and_slide()
	if _attack_active:
		_apply_attack_hit()
	elif _state != &"hit":
		_play_state(&"run" if Vector2(velocity.x, velocity.z).length() > 0.15 else &"idle")

func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found:
			return found
	return null

func _find_animation(terms: Array[String]) -> StringName:
	if _animation_player == null:
		return &""
	for anim_name in _animation_player.get_animation_list():
		var lower := String(anim_name).to_lower()
		for term in terms:
			if lower.contains(term):
				return anim_name
	return &""

func _play_state(state: StringName) -> void:
	if _animation_player == null or _state == state:
		return
	var clip_name: StringName = _animation_names.get(state, &"")
	if clip_name == &"":
		return
	_state = state
	_animation_player.play(clip_name, 0.12)

func _start_attack() -> void:
	var clip_name: StringName = _animation_names.get(&"attack", &"")
	if clip_name == &"":
		return
	_attack_active = true
	_attack_hit_applied = false
	_cooldown = attack_cooldown
	_state = &"attack"
	_animation_player.play(clip_name, 0.08, 0.6)

func _apply_attack_hit() -> void:
	if _attack_hit_applied or _animation_player == null:
		return
	if _animation_player.current_animation_position < _animation_player.current_animation_length * 0.45:
		return
	_attack_hit_applied = true
	if is_instance_valid(_target) and global_position.distance_to(_target.global_position) <= attack_range + 0.35 and _target.has_method("take_damage"):
		_target.take_damage(attack_strength, self)


func is_regular_enemy() -> bool:
	return enemy_type == EnemyType.REGULAR

func _on_animation_finished(anim_name: StringName) -> void:
	if _dead and anim_name == _animation_names.get(&"die", &""):
		queue_free()
	elif _attack_active and anim_name == _animation_names.get(&"attack", &""):
		_attack_active = false
		_state = &""
		if enemy_type == EnemyType.BOSS:
			_cooldown = BOSS_ATTACK_INTERVAL
	elif anim_name == _animation_names.get(&"hit", &""):
		_state = &""

func take_damage(amount: int) -> void:
	if _dead or amount <= 0:
		return
	health = maxi(health - amount, 0)
	_update_health_bar()
	_attack_active = false
	if enemy_type == EnemyType.BOSS:
		_cooldown = BOSS_ATTACK_INTERVAL
	else:
		_cooldown = 0.0
		_damage_attack_lock_remaining = REGULAR_DAMAGE_ATTACK_LOCK
	if health == 0:
		_dead = true
		_award_coin_reward()
		if is_instance_valid(_health_bar_sprite):
			_health_bar_sprite.hide()
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		var death_clip: StringName = _animation_names.get(&"die", &"")
		if death_clip != &"":
			_state = &"die"
			_animation_player.play(death_clip, 0.08)
		else:
			queue_free()
	else:
		var hit_clip: StringName = _animation_names.get(&"hit", &"")
		if hit_clip != &"":
			_state = &"hit"
			_animation_player.play(hit_clip, 0.08)


func _award_coin_reward() -> void:
	var nearest_player: Node3D = null
	var nearest_distance := coin_reward_radius
	for candidate in get_tree().get_nodes_in_group("player"):
		var nearby_player := candidate as Node3D
		if nearby_player == null or not nearby_player.has_method("collect_coin"):
			continue
		var distance := global_position.distance_to(nearby_player.global_position)
		if distance <= nearest_distance:
			nearest_player = nearby_player
			nearest_distance = distance
	if nearest_player == null:
		return
	var low := mini(minimum_coin_reward, maximum_coin_reward)
	var high := maxi(minimum_coin_reward, maximum_coin_reward)
	var reward := randi_range(low, high)
	if reward > 0:
		nearest_player.call("collect_coin", reward)


func _create_health_bar() -> void:
	var viewport := SubViewport.new()
	viewport.name = "HealthBarViewport"
	viewport.size = Vector2i(192, 18)
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	var bar := ProgressBar.new()
	bar.name = "HealthBar"
	bar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bar.min_value = 0.0
	bar.max_value = maximum_health
	bar.value = health
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.09, 0.12, 0.95)
	background.set_corner_radius_all(5)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.82, 0.16, 0.18, 1.0)
	fill.set_corner_radius_all(5)
	bar.add_theme_stylebox_override("background", background)
	bar.add_theme_stylebox_override("fill", fill)
	viewport.add_child(bar)
	_health_bar = bar

	_health_bar_sprite = Sprite3D.new()
	_health_bar_sprite.name = "HealthBarBillboard"
	_health_bar_sprite.texture = viewport.get_texture()
	_health_bar_sprite.pixel_size = 0.008
	_health_bar_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_health_bar_sprite.shaded = false
	_health_bar_sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_health_bar_sprite.position.y = _get_model_top_height() + 0.22
	add_child(_health_bar_sprite)


func _update_health_bar() -> void:
	if is_instance_valid(_health_bar):
		_health_bar.max_value = maximum_health
		_health_bar.value = health


func _get_model_top_height() -> float:
	var top_height := 1.8
	for visual_node in $Model.find_children("*", "VisualInstance3D", true, false):
		var visual := visual_node as VisualInstance3D
		if visual == null:
			continue
		var bounds := visual.get_aabb()
		for x_weight in [0.0, 1.0]:
			for y_weight in [0.0, 1.0]:
				for z_weight in [0.0, 1.0]:
					var corner := bounds.position + Vector3(bounds.size.x * x_weight, bounds.size.y * y_weight, bounds.size.z * z_weight)
					top_height = maxf(top_height, to_local(visual.to_global(corner)).y)
	return top_height
