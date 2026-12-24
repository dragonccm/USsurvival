class_name PauseMenu
extends Control
## Menu tạm dừng: tiếp tục, mức đồ hoạ, độ nhạy chuột, rung camera, nhạc nền, saga mới, thoát.

signal resumed
signal new_saga ## đã xác nhận

const PRESET_NAMES := {&"low": "Thấp", &"medium": "Vừa", &"high": "Cao"}

var _plate: MarginContainer
var _resume: Button
var _presets: Dictionary[StringName, Button] = {}
var _sensitivity: HSlider
var _shake: HSlider
var _music: HSlider
var _column: VBoxContainer
var _confirm: VBoxContainer ## thay chỗ cột chính khi hỏi lại
var _refuse: Button


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.02, 0.028, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var controls := ControlsList.new(20, true)
	add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(Hud.MARGIN))
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_plate = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		_plate.add_theme_constant_override("margin_" + side, 44)
	_plate.draw.connect(func() -> void: NorseStyle.draw_plate(_plate, Rect2(Vector2.ZERO, _plate.size)))
	center.add_child(_plate)
	_column = _build_column()
	_plate.add_child(_column)
	_confirm = _build_confirm()
	_plate.add_child(_confirm)
	Graphics.preset_changed.connect(_show_preset)
	_show_preset(Graphics.preset)


func open() -> void:
	visible = true
	_ask(false)
	_sensitivity.value = LocalInput.mouse_sensitivity
	_shake.value = LocalInput.camera_shake
	_music.value = MusicDirector.volume
	_resume.grab_focus() # tay cầm điều hướng được ngay


func close() -> void:
	visible = false


func _build_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 520
	column.add_theme_constant_override("separation", 18)

	var title := NorseStyle.label(46, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT)
	title.text = "Tạm dừng"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_braid())

	_resume = _button("Tiếp tục", func() -> void: resumed.emit())
	column.add_child(_resume)

	var presets := HBoxContainer.new()
	presets.add_theme_constant_override("separation", 8)
	for id: StringName in Graphics.PRESETS:
		var button := _button(PRESET_NAMES[id], Graphics.set_preset.bind(id))
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		presets.add_child(button)
		_presets[id] = button
	column.add_child(_row("Đồ hoạ", presets))

	_sensitivity = _slider(0.2, 3.0, LocalInput.mouse_sensitivity, LocalInput.set_mouse_sensitivity)
	column.add_child(_row("Độ nhạy chuột", _with_value(_sensitivity)))
	_shake = _slider(0.0, 1.0, LocalInput.camera_shake, LocalInput.set_camera_shake)
	column.add_child(_row("Rung camera", _with_value(_shake)))
	_music = _slider(0.0, 1.0, MusicDirector.volume, MusicDirector.set_volume)
	column.add_child(_row("Nhạc nền", _with_value(_music)))

	column.add_child(_button("Bắt đầu saga mới", _ask.bind(true)))
	column.add_child(_button("Thoát game", func() -> void: get_tree().quit()))
	return column


func _build_confirm() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 520
	column.add_theme_constant_override("separation", 18)
	var title := NorseStyle.label(40, NorseStyle.GOLD_BRIGHT, NorseStyle.TITLE_FONT)
	title.text = "Bắt đầu saga mới?"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	column.add_child(_braid())
	var text := NorseStyle.label(22, NorseStyle.BONE)
	text.text = "Nhà cửa, đồ đạc và saga đang chơi sẽ khép lại. Bản lưu cũ vẫn được giữ trong thư mục lưu với đuôi .old (rồi .old2, .old3...)."
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(text)
	_refuse = _button("Không, quay lại", _ask.bind(false))
	column.add_child(_refuse)
	column.add_child(_button("Phải, viết lại từ đầu", func() -> void: new_saga.emit()))
	return column


## Hỏi lại trước khi bỏ saga; nút an toàn được chọn sẵn.
func _ask(on: bool) -> void:
	_column.visible = not on
	_confirm.visible = on
	(_refuse if on else _resume).grab_focus()


func _row(caption: String, content: Control) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := NorseStyle.label(24, NorseStyle.BONE)
	label.text = caption
	label.custom_minimum_size.x = 190
	row.add_child(label)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(content)
	return row


func _slider(low: float, high: float, value: float, action: Callable) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(action)
	return slider


## Thanh trượt kèm con số hiện tại ở bên phải.
func _with_value(slider: HSlider) -> HBoxContainer:
	var text := NorseStyle.label(22, NorseStyle.GOLD_BRIGHT)
	text.custom_minimum_size.x = 58
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	text.text = "%.2f" % slider.value
	slider.value_changed.connect(func(value: float) -> void: text.text = "%.2f" % value)
	var row := HBoxContainer.new()
	row.add_child(slider)
	row.add_child(text)
	return row


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.pressed.connect(action)
	return button


func _braid() -> Control:
	var strip := Control.new()
	strip.custom_minimum_size.y = 22
	strip.draw.connect(func() -> void:
		NorseStyle.draw_braid(strip, strip.size * 0.5, 190, 8.0, NorseStyle.GOLD))
	return strip


func _show_preset(current: StringName) -> void:
	for id in _presets:
		_presets[id].set_pressed_no_signal(id == current)
