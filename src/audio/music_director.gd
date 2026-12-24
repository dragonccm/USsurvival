class_name MusicDirector
extends Node
## Nhạc nền: đọc hoàn cảnh, chọn bài, chuyển mềm giữa hai đầu phát, chừa khoảng lặng, nhớ chỗ dở để nối lại sau trận.
## Sống ở gốc cây cảnh chứ không trong Main, nên "saga mới" (nạp lại cảnh) không cắt cụt tiếng.

const BUS := &"Music"
const TRACKS := "res://data/music"
const MOODS := "res://data/music/moods"
const LOOK_STEP := 0.25
const HURRY := 0.5 ## giây dọn đầu phát còn đang tắt dở
const ROOM_LIMIT := 1000 ## ms
const END_FADE := 5.0
const HUSH_FADE := 3.5 ## ngã xuống, hạ xong boss, rời cảnh
const HUSH_GAP := 4.0 ## rồi lặng chừng này
const OPENING_GAP := 1.5
const AFTER_FIGHT_GAP := 12.0 ## trước trận đang lặng thì sau trận lặng tiếp ít nhất chừng này
const REMEMBER := 300.0 ## giây còn nối lại bài dở
const WORTH := Vector2(8.0, 40.0) ## nghe được chừng này và còn chừng này mới đáng nhớ
const DUCK_DB := -7.0 ## khi tạm dừng
const DUCK_SPEED := 18.0 ## dB mỗi giây

static var volume := 0.8 ## 0..1, thanh trượt trong menu tạm dừng
static var settings_path := "user://audio.cfg" ## test đổi sang chỗ khác

static var _only: MusicDirector

var mood := &""
var picker := MusicMoodPicker.new()
var tracks: Dictionary[StringName, MusicTrack] = {}
var moods: Dictionary[StringName, MusicMood] = {}
var front := MusicDeck.new() ## bài đang nghe
var back := MusicDeck.new() ## bài đang tắt dần, hoặc trống
var simulated := false ## test: không nạp file, không tự chạy

var _main: Node
var _rng := RandomNumberGenerator.new()
var _since_look := 0.0
var _clock := 0.0
var _gap := OPENING_GAP
var _hush_before := 0.0 ## khoảng lặng còn lại lúc trận đánh nổ ra
var _wish: MusicTrack ## bài sắp vào, chờ nạp hoặc chờ chỗ
var _wish_at := 0.0
var _wish_fade := 1.0
var _wish_fresh := false ## vào từ một chỗ mới, kể cả khi chính bài đó đang phát
var _loading := ""
var _room_wait := 0
var _last := &""
var _marks: Dictionary[StringName, Vector2] = {} ## bài -> (giây trong bài, lúc rời đi)
var _cue_turn: Dictionary[StringName, int] = {}
var _duck := 0.0
var _verbose := DevArgs.parse().has("music") ## --music: in mỗi lần đổi tâm trạng


## Main gọi mỗi lần dựng xong cảnh.
static func attend(main: Node) -> void:
	if not is_instance_valid(_only):
		_only = MusicDirector.new()
		main.get_tree().root.add_child.call_deferred(_only) # gốc đang bận dựng cảnh
	_only.meet(main)


## Bản đang chạy, null nếu chưa có Main nào.
static func running() -> MusicDirector:
	return _only if is_instance_valid(_only) else null


static func set_volume(value: float) -> void:
	volume = clampf(value, 0.0, 1.0)
	apply_volume()
	var cfg := ConfigFile.new()
	cfg.set_value("music", "volume", volume)
	cfg.save(settings_path)


static func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) == OK:
		volume = clampf(float(cfg.get_value("music", "volume", volume)), 0.0, 1.0)
	apply_volume()


## Bình phương để nửa thanh trượt nghe chừng như nửa to.
static func apply_volume() -> void:
	var bus := AudioServer.get_bus_index(BUS)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, volume <= 0.0)
	AudioServer.set_bus_volume_linear(bus, volume * volume)


func _init() -> void:
	name = "MusicDirector"
	process_mode = Node.PROCESS_MODE_ALWAYS
	for file in ResourceLoader.list_directory(TRACKS):
		if file.ends_with(".tres"):
			var track := load(TRACKS.path_join(file)) as MusicTrack
			tracks[track.id] = track
	for file in ResourceLoader.list_directory(MOODS):
		var def := load(MOODS.path_join(file)) as MusicMood
		moods[def.id] = def
	for deck: MusicDeck in [front, back]:
		deck.bus = BUS
		add_child(deck)


func _ready() -> void:
	load_settings()
	set_process(not simulated)


func _exit_tree() -> void:
	if _loading != "": # luồng nạp còn dang dở thì chờ nó xong rồi hãy đi
		ResourceLoader.load_threaded_get(_loading)
		_loading = ""


## Cảnh mới: quên chuyện của saga trước, để lặng một chút rồi bắt đầu.
func meet(main: Node) -> void:
	_main = main
	picker = MusicMoodPicker.new()
	_marks.clear()
	_cue_turn.clear()
	_hush(OPENING_GAP)
	mood = &""


func _process(delta: float) -> void:
	# Nhạc theo giờ thật: khung hình bị làm chậm lúc trúng đòn không được làm chậm tiếng.
	step(delta / maxf(Engine.time_scale, 0.01), get_tree().paused)


func step(delta: float, paused := false) -> void:
	_clock += delta
	_duck = move_toward(_duck, DUCK_DB if paused else 0.0, DUCK_SPEED * delta)
	if not paused:
		_since_look += delta
		if _since_look >= LOOK_STEP:
			_look(_since_look)
			_since_look = 0.0
		_keep_time(delta)
	_serve()
	front.advance(delta, _duck)
	back.advance(delta, _duck)


func hear(facts: MusicFacts, delta: float) -> void:
	var next := picker.feed(facts, delta)
	if next != mood:
		_turn(next)


func _look(elapsed: float) -> void:
	if simulated:
		return
	if not is_instance_valid(_main) or not _main.is_inside_tree():
		if mood != &"":
			_turn(&"")
		return
	var facts := MusicSenses.look(_main)
	if facts:
		hear(facts, elapsed)


## Hết bài thì lặng; đánh nhau thì vòng về chỗ mạnh; hết lặng thì bài kế.
func _keep_time(delta: float) -> void:
	if mood == &"" or _wish: # đang nằm dưới đất thì khoảng lặng chưa tính
		return
	var def := moods[mood]
	if not front.is_on():
		_gap -= delta
		if _gap <= 0.0:
			_begin(def)
		return
	if def.fight:
		var over := front.track.body_end if front.track.body_end > 0.0 else front.track.length
		if front.at >= over - def.fade:
			_begin(def)
	elif front.at >= front.track.length - END_FADE:
		_marks.erase(front.track.id)
		front.leave(END_FADE)
		_gap = _rng.randf_range(def.gap.x, def.gap.y)
		if mood == &"epilogue":
			picker.finale_over()


func _turn(next: StringName) -> void:
	var was: MusicMood = moods.get(mood)
	var sounding := front.is_on() or _wish != null
	mood = next
	if _verbose:
		print("NHẠC %.1f: %s" % [_clock, next if next else &"lặng"])
	if next == &"":
		_hush(HUSH_GAP)
		return
	var def := moods[next]
	if def.fight:
		if was == null or not was.fight:
			_hush_before = 0.0 if sounding else maxf(_gap, AFTER_FIGHT_GAP)
		_begin(def)
	elif was == null:
		pass # vừa lặng xong: chờ hết khoảng lặng đã đặt
	elif was.fight and _hush_before > 0.0 and not def.eager:
		_wish = null
		front.leave(def.fade)
		_gap = _hush_before
	elif not was.fight and front.is_on() and front.track.id in def.tracks:
		_wish = null # bài đang nghe cũng hợp với hoàn cảnh mới
		front.trim_db = def.trim_db
	elif sounding or def.eager:
		_begin(def)


func _hush(gap: float) -> void:
	_bookmark()
	_wish = null
	front.leave(HUSH_FADE)
	_gap = gap


func _begin(def: MusicMood) -> void:
	_bookmark()
	_wish_fade = def.fade
	if def.fight:
		_wish = tracks[_draw(def)]
		_wish_at = _next_cue(_wish)
		_wish_fresh = true
		return
	_wish_fresh = false
	var left := -INF
	_wish = null
	for id in def.tracks:
		if _marks.has(id) and _clock - _marks[id].y < REMEMBER and _marks[id].y > left:
			_wish = tracks[id]
			_wish_at = _marks[id].x
			left = _marks[id].y
	if _wish == null:
		_wish = tracks[_draw(def)]
		_wish_at = 0.0


## Bất kỳ, trừ bài vừa nghe.
func _draw(def: MusicMood) -> StringName:
	var pool := def.tracks.filter(func(id: StringName) -> bool: return id != _last)
	if pool.is_empty():
		pool = def.tracks
	return pool[_rng.randi() % pool.size()]


func _next_cue(track: MusicTrack) -> float:
	if track.cues.is_empty():
		return 0.0
	var turn: int = _cue_turn.get(track.id, 0)
	_cue_turn[track.id] = turn + 1
	return track.cues[turn % track.cues.size()]


func _bookmark() -> void:
	if front.is_on() and front.track.length - front.at > WORTH.y and front.at > WORTH.x:
		_marks[front.track.id] = Vector2(front.at, _clock)


## Đưa bài đang muốn vào đầu phát trống. Không bao giờ giữ quá hai bài trong bộ nhớ, tính cả bài đang nạp.
func _serve() -> void:
	if _wish == null:
		_drop_load()
		return
	if not _wish_fresh:
		if front.track == _wish: # vừa bảo nó tắt, giờ lại cần
			front.come(_wish_fade)
			_arrived()
			return
		if back.track == _wish:
			back.come(_wish_fade)
			front.leave(_wish_fade)
			_swap()
			_arrived()
			return
	if back.track:
		back.hurry(HURRY)
		_room_wait = Time.get_ticks_msec()
		return
	# Máy phát còn níu bài vừa tắt thêm một nhịp trộn: chờ nó buông rồi mới nạp bài mới.
	if back.is_lingering(front.stream) and Time.get_ticks_msec() - _room_wait < ROOM_LIMIT:
		return
	var sound: AudioStream
	if front.track == _wish:
		sound = front.stream
	elif not simulated:
		sound = _load(_wish.path)
		if sound == null:
			return
	back.start(_wish, sound, _wish_at, _wish_fade)
	front.leave(_wish_fade)
	_swap()
	_arrived()


func _swap() -> void:
	var old := front
	front = back
	back = old


func _arrived() -> void:
	front.trim_db = moods[mood].trim_db
	_last = _wish.id
	_wish = null


## null khi chưa xong. Nạp trên luồng phụ nên không khựng khung hình.
func _load(path: String) -> AudioStream:
	if _loading == "":
		if ResourceLoader.load_threaded_request(path) != OK:
			_give_up(path)
			return null
		_loading = path
	if _loading != path:
		_drop_load()
		return null
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return null
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = ""
			return ResourceLoader.load_threaded_get(path) as AudioStream
	_loading = ""
	_give_up(path)
	return null


## Bài nạp dở mà không cần nữa: chờ nó xong rồi bỏ.
func _drop_load() -> void:
	if _loading != "" and ResourceLoader.load_threaded_get_status(_loading) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		ResourceLoader.load_threaded_get(_loading)
		_loading = ""


func _give_up(path: String) -> void:
	push_error("Nhạc: không nạp được %s" % path)
	_wish = null
	_gap = 60.0
