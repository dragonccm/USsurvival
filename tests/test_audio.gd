extends SceneTree
## Test nhạc nền: tools/dev/gd.sh -s res://tests/test_audio.gd; thân test ở audio_suite.gd (nạp muộn để dùng được autoload và kiểu tĩnh).


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	await process_frame
	var suite: GDScript = load("res://tests/audio_suite.gd")
	if suite == null or not suite.can_instantiate():
		print("  FAIL không nạp được audio_suite.gd")
		quit(1)
		return
	root.add_child(suite.new())
