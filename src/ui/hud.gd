class_name Hud
extends CanvasLayer
## Ghép các mảnh giao diện, giữ phím hệ thống (Esc, F3, F4). Luôn chạy, kể cả khi game tạm dừng.

const MARGIN := 40.0
const ACTIONS_MARGIN := 26.0
const PROMPT_MARGIN := 132.0 ## phía trên dãy phép
const HINT_TIME := 14.0
const HINT_FADE := 2.0

var _vitals := VitalsPanel.new()
var _buffs := BuffRow.new()
var _actions := ActionBar.new()
var _crosshair := Crosshair.new()
var _vignette := DamageVignette.new()
var _numbers := DamageNumbers.new()
var _death := DeathScreen.new()
var _sky := SkyDial.new()
var _prompt := InteractPrompt.new()
var _notices := NoticeBanner.new()
var _hint := ControlsList.new(18, false)
var _satchel := SatchelPanel.new()
var _craft := CraftPanel.new()
var _tools := ToolWheel.new()
var _build := BuildMenu.new()
var _boss := BossBar.new()
var _quest := QuestTracker.new()
var _debug := DebugOverlay.new()
var _pause := PauseMenu.new()
var _building_on := false


func _ready() -> void:
	InputBindings.ensure()
	var root := Control.new()
	root.theme = NorseStyle.theme()
	root.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_place(root, _vignette, Control.PRESET_FULL_RECT, 0.0)
	_place(root, _numbers, Control.PRESET_FULL_RECT, 0.0)
	_place(root, _crosshair, Control.PRESET_CENTER, 0.0)
	_place(root, _vitals, Control.PRESET_BOTTOM_LEFT)
	_place(root, _buffs, Control.PRESET_BOTTOM_LEFT)
	_buffs.position.y -= VitalsPanel.HEIGHT
	_place(root, _actions, Control.PRESET_CENTER_BOTTOM, ACTIONS_MARGIN)
	_place(root, _sky, Control.PRESET_TOP_RIGHT)
	_place(root, _notices, Control.PRESET_CENTER_TOP, 110.0)
	_place(root, _prompt, Control.PRESET_CENTER_BOTTOM, PROMPT_MARGIN)
	# Bốn mảnh này tự lo vị trí con bên trong, trải kín màn hình.
	for part: Control in [_quest, _boss, _build, _satchel, _craft, _tools]:
		_place(root, part, Control.PRESET_FULL_RECT, 0.0)
	_place(root, _hint, Control.PRESET_BOTTOM_RIGHT)
	_place(root, _debug, Control.PRESET_TOP_LEFT)
	_place(root, _death, Control.PRESET_FULL_RECT, 0.0)
	root.add_child(_pause)
	_pause.resumed.connect(set_paused.bind(false))
	_quest.above = _debug
	_quest.boss_bar = _boss
	_quest.satchel = _satchel
	_satchel.toggled.connect(_on_satchel)
	_show_player_parts(false)


func bind(player: Player, state: WorldState, main: Node = null) -> void:
	for part: Control in [_satchel, _build, _boss, _quest]:
		part.player = player
		part.main = main
	_craft.bind(player, main)
	_tools.bind(player)
	for part: Control in [_vitals, _buffs, _actions, _crosshair, _vignette, _numbers, _death]:
		part.player = player
	_sky.state = state
	_debug.player = player
	_show_player_parts(true)
	if main:
		main.building.mode_changed.connect(_on_building)
		_pause.new_saga.connect(main.begin_anew)
	var fade := create_tween()
	fade.tween_interval(HINT_TIME)
	fade.tween_property(_hint, "modulate:a", 0.0, HINT_FADE)


## Bảng xây nằm đúng chỗ dãy phép và bảng phím.
func _on_building(on: bool) -> void:
	_building_on = on
	_actions.visible = not on and not _satchel.is_open()
	_hint.visible = not on and not _satchel.is_open()
	_prompt.position.y += -56.0 if on else 56.0


func set_paused(paused: bool) -> void:
	get_tree().paused = paused
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if paused else Input.MOUSE_MODE_CAPTURED
	_hint.visible = not paused and not _satchel.is_open() # menu có bảng phím riêng
	if paused:
		_pause.open()
	else:
		_pause.close()


func _on_satchel(on: bool) -> void:
	_hint.visible = not on and not _building_on and not get_tree().paused
	_actions.visible = not on and not _building_on and not get_tree().paused

func toggle_debug() -> void:
	_debug.visible = not _debug.visible


func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		if _vitals.player == null: # đang nạp: tạm dừng lúc này sẽ dừng luôn việc nạp thế giới
			return
		set_paused(not get_tree().paused)
	elif event.is_action_pressed(&"debug_overlay"):
		toggle_debug()
	elif event.is_action_pressed(&"cycle_graphics"):
		Graphics.cycle_preset()
		_notices.replace("Đồ hoạ: %s" % PauseMenu.PRESET_NAMES[Graphics.preset])
	else:
		return
	get_viewport().set_input_as_handled()


func _show_player_parts(on: bool) -> void:
	for part: Control in [_vitals, _buffs, _actions, _sky, _satchel, _build, _boss, _quest, _craft, _tools]:
		part.visible = on


func _place(root: Control, part: Control, preset: Control.LayoutPreset, margin := MARGIN) -> void:
	root.add_child(part)
	part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	part.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, int(margin))
	# Nội dung dài ra thì nở về phía trong màn hình.
	part.grow_horizontal = Control.GROW_DIRECTION_BEGIN if part.anchor_left == 1.0 else (
		Control.GROW_DIRECTION_BOTH if part.anchor_left == 0.5 else Control.GROW_DIRECTION_END)
	part.grow_vertical = Control.GROW_DIRECTION_BEGIN if part.anchor_top == 1.0 else Control.GROW_DIRECTION_END
