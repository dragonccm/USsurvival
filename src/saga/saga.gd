class_name Saga
extends Node3D
## Chuỗi nhiệm vụ nối cả game: völva, gỗ đá, nhà, ba cổ rune, Hrímnir, tán cây bừng sáng.
## Lời văn và số lượng ở data/saga/*.tres; ở đây chỉ có điều kiện xong và phần thưởng.
## Mọi tiến độ nằm trong state.saga (kiểu JSON) và được soi lại từ thế giới, nên thoát hay ngã xuống lúc nào cũng nối tiếp được.

signal chapter_opened(step: SagaStep, gift: String) ## thẻ lớn giữa màn hình
signal voiced(text: String, seconds: float) ## völva nói

const DIR := "res://data/saga/%s.tres"
const ORDER: Array[StringName] = [&"volva", &"gather", &"house", &"rest", &"runes", &"altar", &"crown", &"free"]
const CHECK := 0.25
const OPENING_DELAY := 3.0 ## giây cho người chơi nhìn ngắm rồi thẻ đầu tiên mới hiện
const VOICE_PER_LETTER := 0.05
const SITE_CLEARING := 9.0
const NO_BUILD := 11.0
const GUARD_RING := Vector2(3.6, 5.2)
const CROWN_TIME := 9.0
const CROWN_SKY := &"crownlight"
const CROWN_SKY_TIME := 40.0
const HEART := &"giant_heart"
const FLOORS: Array[StringName] = [&"foundation", &"floor"]
const WALLS: Array[StringName] = [&"wall", &"wall_half", &"wall_door", &"wall_window", &"gable_low", &"gable_steep"]
const ROOFS: Array[StringName] = [&"roof_low", &"roof_steep"]
const LABELS: Dictionary[StringName, String] = {&"wood": "Gỗ", &"stone": "Đá", &"floor": "Sàn", &"wall": "Vách", &"roof": "Mái", &"hearth": "Bếp",
	&"rest": "Sưởi ấm", &"runes": "Rune"}

var shrines: Array[RuneShrine] = []
var volva := Volva.new()

var _main: Node
var _state: WorldState
var _steps: Dictionary[StringName, SagaStep] = {}
var _stone: Runestone ## bia nơi völva đứng
var _vfx: Vfx
var _wait := 0.0
var _hush := OPENING_DELAY ## chưa cho sang khúc mới tới khi hết
var _heard := false ## vừa nghe völva ở khúc này
var _rested := 0.0
var _shown: Array = [] ## tiến độ lần phát tín hiệu gần nhất
var _sky_left := 0.0
var _old_sky := &"clear"
var _glow: Tween


static func load_step(id: StringName) -> SagaStep:
	return load(DIR % id) as SagaStep


## Gọi cuối cùng trong Main._ready(), khi thế giới, trại quái và người chơi đã có, trước khung hình đầu tiên.
func setup(main: Node) -> void:
	_main = main
	_state = main.state
	_vfx = Vfx.of(self)
	for id in ORDER:
		_steps[id] = load_step(id)
	_repair()
	_raise_shrines()
	_call_volva()
	main.arena.gate = _altar_refusal
	main.arena.defeated.connect(func() -> void: _wait = 0.0)
	Events.boss_ended.connect(_on_boss_ended)
	Events.item_gained.connect(_on_item_gained)
	Events.structure_removed.connect(_on_structure_removed)
	main.creatures.camps.member_died.connect(_on_guard_died)
	if _state.weather_id == CROWN_SKY: # thoát game đúng lúc trời đang tối cho Cây
		_state.weather_id = &"clear"
	_settle_rewards()
	_dress_shrines()
	main.world.blessing = 1.0 if step() == &"free" else 0.0
	_shown = _progress()


func step() -> StringName:
	var id: Variant = _state.saga.get("step") # file hỏng: _repair() sửa ngay sau đó, HUD có thể hỏi trước
	return StringName(id) if id is String or id is StringName else &"volva"


func definition() -> SagaStep:
	return _steps[step()]


## {title, text, progress: [có, cần], target: Vector3 hoặc null, parts, targets}; {} khi saga đã khép.
## parts: từng phần việc {label, have, need}; targets: mọi nơi đáng tới {at, color, label}, gần nhất đứng đầu.
func current() -> Dictionary:
	if _main == null or step() == &"free":
		return {}
	var now := definition()
	var parts := _progress()
	var have := 0
	var need := 0
	for part in parts:
		have += part.have
		need += part.need
	var places := targets()
	return {"title": now.title, "text": now.task, "progress": [have, need], "parts": parts,
		"target": places[0].at if not places.is_empty() else null, "targets": places}


func targets() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	match step():
		&"volva", &"crown":
			out.append({"at": _stone.global_position, "color": Volva.COLOR, "label": "Bia rune"})
		&"runes":
			for shrine in shrines:
				if shrine.mode != RuneShrine.Mode.EMPTY:
					out.append({"at": shrine.global_position, "color": shrine.tint, "label": ItemCatalog.name_of(shrine.rune()).trim_prefix("Rune ")})
			var here: Vector3 = _main.player.global_position
			out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.distance_squared_to(here) < b.at.distance_squared_to(here))
		&"altar":
			out.append({"at": _main.arena.global_position, "color": Color(0.45, 0.85, 1.0), "label": "Tế đàn"})
	return out


func is_after(id: StringName) -> bool:
	return ORDER.find(step()) > ORDER.find(id)


# --- Nhịp ---

func _physics_process(delta: float) -> void:
	if _main == null or _main.player.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	_tick_sky(delta)
	_hush -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK
	if step() == &"rest":
		_rested = _rested + CHECK if _is_resting_home() else 0.0
	if _hush <= 0.0 and _state.saga.seen != _state.saga.step:
		_announce("")
	volva.called = step() in [&"volva", &"crown"] and not _heard
	var now := _progress()
	if now != _shown:
		_shown = now
		Events.saga_changed.emit()
	if _hush <= 0.0 and step() != &"free" and now.all(func(part: Dictionary) -> bool: return part.have >= part.need):
		_advance()


func _progress() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var needs := definition().needs
	var have := _tally()
	for id in needs:
		out.append({"label": LABELS.get(id, ""), "have": mini(int(have.get(id, 0)), needs[id]), "need": needs[id]})
	return out


func _tally() -> Dictionary:
	match step():
		&"volva", &"crown": return {&"heard": int(_heard)}
		&"gather":
			var bag: PlayerState = _main.player.state
			return {&"wood": maxi(int(_state.saga.wood), bag.count_of(&"wood")), &"stone": maxi(int(_state.saga.stone), bag.count_of(&"stone"))}
		&"house": return count_house(_state.structures)
		&"rest": return {&"rest": floori(_rested)}
		&"runes": return {&"runes": (_state.saga.taken as Array).size()}
		# Boss gục thì trái tim còn bay một lát mới tới tay; đợi đấu trường lặng hẳn.
		&"altar": return {&"giant": int(bool(_state.saga.won) and not _main.arena.is_active())}
	return {}


static func count_house(structures: Array[Dictionary]) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {&"floor": 0, &"wall": 0, &"roof": 0, &"hearth": 0}
	for piece in structures:
		var id := StringName(piece.get("id", ""))
		out[&"floor"] += int(id in FLOORS)
		out[&"wall"] += int(id in WALLS)
		out[&"roof"] += int(id in ROOFS)
		out[&"hearth"] += int(id == &"hearth")
	return out


func _is_resting_home() -> bool:
	var player: Player = _main.player
	return player.is_alive() and player.survival.is_resting() and _main.building.is_home(player.global_position)


func _advance() -> void:
	var done := definition()
	_state.saga.step = String(ORDER[ORDER.find(step()) + 1])
	_heard = false
	_rested = 0.0
	if step() == &"runes":
		for shrine in shrines: # trước khúc này lính gác chỉ là quái thường: gọi cả đội dậy
			_main.creatures.camps.rouse(shrine.camp_id)
		_state.saga.slain = {}
	_settle_rewards()
	_dress_shrines()
	_shown = _progress()
	_celebrate()
	if step() == &"free":
		_wake_the_tree()
	_announce(done.gift)
	Events.saga_changed.emit()
	_main.save()


func _announce(gift: String) -> void:
	_state.saga.seen = _state.saga.step
	chapter_opened.emit(definition(), gift)


## Phép thưởng của các khúc đã qua. learn() bỏ qua phép đã biết nên gọi lại bao nhiêu lần cũng được.
func _settle_rewards() -> void:
	var bag: PlayerState = _main.player.state
	if is_after(&"runes"):
		_main.player.caster.learn(&"gungnir")
		for rune in ItemCatalog.RUNES: # rune trở về tay sau trận, để còn gọi lại Hrímnir
			if bag.count_of(rune) == 0:
				bag.add_to_satchel(rune)
	if is_after(&"altar"):
		if bag.count_of(HEART) == 0: # thoát game lúc trái tim còn đang bay
			bag.add_to_satchel(HEART)
		_main.player.caster.learn(&"fimbulvetr")


func _celebrate() -> void:
	var player: Player = _main.player
	var gold := ParticleStyle.make(ParticleStyle.Tile.STAR, Color(1.0, 0.84, 0.42), Vector2(0.24, 0.04), Vector2(0.9, 1.9), {"gravity": 1.1, "drag": 1.5, "glow": 1.6})
	_vfx.burst(gold, 34, player.global_position + Vector3.UP * 0.6, Vector3.UP * 2.6, 2.6, 0.5)
	_vfx.ground_circle(player.global_position, 2.8, Color(1.0, 0.82, 0.45), 2.6)
	_vfx.lights.flash(player.aim_point(), Color(1.0, 0.82, 0.5), 5.0, 11.0, 1.4, VfxLights.Priority.BLAST)


## File lưu cũ, thiếu khoá hoặc của bản khác: đưa về dạng đúng, không bao giờ làm mất tiến độ hợp lệ.
func _repair() -> void:
	var saga := _state.saga
	if not saga.get("step") is String or not StringName(saga.step) in ORDER:
		saga.step = String(ORDER[0])
	if not saga.get("seen") is String:
		saga.seen = ""
	for key: String in ["wood", "stone"]:
		saga[key] = int(saga.get(key, 0)) if typeof(saga.get(key, 0)) in [TYPE_INT, TYPE_FLOAT] else 0
	saga.won = bool(saga.get("won", false))
	if not saga.get("slain") is Dictionary:
		saga.slain = {}
	var taken: Array = []
	for rune in ItemCatalog.RUNES:
		if saga.get("taken") is Array and String(rune) in saga.taken:
			taken.append(String(rune))
			if _main.player.state.count_of(rune) == 0:
				_main.player.state.add_to_satchel(rune)
	saga.taken = taken


# --- Völva ---

func _call_volva() -> void:
	_stone = _main.world.runestones()[0]
	_stone.speaker = _on_stone_read
	_stone.prompt = "Lắng nghe völva"
	add_child(volva)
	var ahead := Vector3(IslandGenerator.TREE_DIR.x, 0, IslandGenerator.TREE_DIR.y)
	var spot := _stone.global_position + ahead.cross(Vector3.UP) * 1.65 - ahead * 0.15
	spot.y = _main.world.height_at(spot.x, spot.z)
	volva.global_position = spot
	volva.build(_vfx)
	volva.watch(_main.player)
	volva.warm()


func _on_stone_read() -> bool:
	var text := definition().whisper
	var seconds := maxf(4.0, text.length() * VOICE_PER_LETTER)
	volva.speak(seconds)
	voiced.emit(text, seconds)
	if step() in [&"volva", &"crown"] and not _heard:
		_heard = true
		_state.saga.seen = _state.saga.step # nói chuyện trước cả khi thẻ mở màn kịp hiện
		_hush = seconds + 0.6 # để bà nói hết câu
	return true


# --- Ba bệ rune ---

func _raise_shrines() -> void:
	var camps: Array[Dictionary] = _main.creatures.camps.camps
	var generator: IslandGenerator = _main.world.generator
	var picked := RuneSites.pick(camps, generator, _main.world.spawn_point())
	for i in picked.size():
		var shrine := RuneShrine.new()
		add_child(shrine)
		var camp := camps[picked[i]]
		shrine.camp_id = camp.id
		shrine.global_position = RuneSites.seat(generator, camp.at)
		var home: Vector3 = _main.world.spawn_point() - camp.at
		shrine.rotation.y = atan2(-home.x, -home.z) # mặt trống quay về phía người chơi tới
		shrine.build(RuneShrine.KINDS[i], _vfx)
		shrine.touched.connect(_on_shrine_touched)
		shrines.append(shrine)
		_main.world.add_clearing(camp.at, SITE_CLEARING)
		_main.building.rules.forbid(camp.at, NO_BUILD, "Đất của người chết, không ai dựng nhà ở đây")
		_main.creatures.camps.muster(camp.id, _guards(shrine, camp.at))
		for index: int in _slain(shrine):
			_main.creatures.camps.bury(camp.id, index)
	if not shrines.is_empty():
		shrines[0].warm()


## Lính đứng quanh bệ, không con nào chắn lối lên phía trước.
func _guards(shrine: RuneShrine, at: Vector3) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ids: Array = shrine.kind.guards
	for i in ids.size():
		var turn := shrine.rotation.y + TAU * (i + 0.5) / ids.size()
		var spot := at + Vector3.FORWARD.rotated(Vector3.UP, turn) * lerpf(GUARD_RING.x, GUARD_RING.y, float(i % 2))
		out.append({"id": ids[i], "at": _main.creatures.ground.at(spot)})
	return out


func _slain(shrine: RuneShrine) -> Array:
	return (_state.saga.slain.get(String(shrine.rune()), []) as Array).map(func(index: Variant) -> int: return int(index))


func _dress_shrines() -> void:
	for shrine in shrines:
		shrine.guards_left = (shrine.kind.guards as Array).size() - _slain(shrine).size()
		if String(shrine.rune()) in _state.saga.taken or is_after(&"runes"):
			shrine.mode = RuneShrine.Mode.EMPTY
		elif step() != &"runes":
			shrine.mode = RuneShrine.Mode.ASLEEP
		else:
			shrine.mode = RuneShrine.Mode.GUARDED if shrine.guards_left > 0 else RuneShrine.Mode.OPEN


func _on_guard_died(camp_id: int, index: int) -> void:
	if step() != &"runes":
		return
	for shrine in shrines:
		var fallen := _slain(shrine)
		if shrine.camp_id != camp_id or index in fallen or shrine.mode == RuneShrine.Mode.EMPTY:
			continue
		fallen.append(index)
		_state.saga.slain[String(shrine.rune())] = fallen
		_main.creatures.camps.bury(camp_id, index)
		shrine.guards_left -= 1
		if shrine.guards_left <= 0:
			shrine.unseal()
			_main.player.shake(0.5)
			Events.notice.emit("Lính gác đã về với đất. %s chờ bàn tay bạn" % ItemCatalog.name_of(shrine.rune()))


func _on_shrine_touched(shrine: RuneShrine) -> void:
	match shrine.mode:
		RuneShrine.Mode.ASLEEP:
			Events.notice.emit("Rune ngủ say dưới lớp tro. Nó chỉ thức dậy với kẻ đã có mái nhà và bếp lửa")
		RuneShrine.Mode.GUARDED:
			Events.notice.emit("Rune chưa chịu rời bệ khi lính gác còn đứng: %d" % shrine.guards_left)
		RuneShrine.Mode.OPEN:
			_take(shrine)


func _take(shrine: RuneShrine) -> void:
	var id := shrine.rune()
	_state.saga.taken.append(String(id))
	_main.player.state.add_to_satchel(id)
	Events.item_gained.emit(id, 1)
	shrine.give(_main.player)
	_main.player.shake(0.35)
	Events.notice.emit(ItemCatalog.find(id).description)
	_hush = maxf(_hush, 1.6) # rune bay tới tay đã rồi mới mở khúc sau
	Events.saga_changed.emit()
	_main.save()


# --- Hrímnir ---

func _altar_refusal() -> String:
	if is_after(&"runes"):
		return ""
	var missing: Array[String] = []
	for rune in ItemCatalog.RUNES:
		if not String(rune) in _state.saga.taken:
			missing.append(ItemCatalog.name_of(rune).trim_prefix("Rune "))
	if step() == &"runes" and not missing.is_empty():
		return "Ba hốc đá còn trống. Thiếu rune %s" % ", ".join(missing)
	return "Bàn băng im lìm, ba hốc rune trống không. Völva ở đền cổ hẳn biết điều gì đó"


func _on_boss_ended(_boss: Node3D, won: bool) -> void:
	if won and step() == &"altar":
		_state.saga.won = true
		_main.save()


func _on_item_gained(id: StringName, count: int) -> void:
	if step() == &"gather" and id in [&"wood", &"stone"]:
		_state.saga[String(id)] = int(_state.saga[String(id)]) + count


## Gỡ nhà được hoàn vật liệu, và item_gained sẽ báo ngay sau đây: trừ trước để không tính là vừa thu hoạch.
func _on_structure_removed(id: StringName, _at: Vector3) -> void:
	if step() != &"gather":
		return
	var cost := PieceCatalog.find(id).cost
	for what: StringName in [&"wood", &"stone"]:
		_state.saga[String(what)] = int(_state.saga[String(what)]) - int(cost.get(what, 0))


# --- Tán cây ---

## Trời tối lại giữa ngày, ánh sáng leo từ bia rune lên thân cây, tán lá bừng cháy và ở lại mãi như thế.
func _wake_the_tree() -> void:
	_old_sky = _state.weather_id
	_sky_left = CROWN_SKY_TIME
	_main.world.set_weather(CROWN_SKY, false, 4.0)
	var foot := volva.global_position
	var star := ParticleStyle.make(ParticleStyle.Tile.STAR, Volva.COLOR, Vector2(0.34, 0.06), Vector2(1.2, 2.6), {"gravity": 2.2, "drag": 1.0, "glow": 1.7})
	_glow = create_tween()
	for i in 5:
		_glow.tween_callback(func() -> void:
			var top := foot + Vector3(randf_range(-1.5, 1.5), 40.0, randf_range(-1.5, 1.5))
			_vfx.bolt(foot, top, Color(1.0, 0.85, 0.5) if i % 2 else Volva.COLOR, 0.35, 1.8, 0.0, 0.7)
			_vfx.burst(star, 20, foot + Vector3.UP * 0.5, Vector3.UP * 6.0, 2.5, 0.8)
			_vfx.ground_circle(foot, 3.0 + i * 1.4, Volva.COLOR, 2.4)
			_main.player.shake(0.25 + i * 0.08))
		_glow.tween_interval(0.9)
	_glow.parallel().tween_property(_main.world, "blessing", 1.0, CROWN_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _tick_sky(delta: float) -> void:
	if _sky_left <= 0.0:
		return
	_sky_left -= delta
	if _sky_left <= 0.0 and _state.weather_id == CROWN_SKY:
		_main.world.set_weather(_old_sky if _old_sky != CROWN_SKY else &"clear")
