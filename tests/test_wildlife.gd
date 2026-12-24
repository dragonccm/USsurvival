extends SceneTree
## Test thú rừng; thân test ở wildlife_suite.gd (nạp muộn để dùng được autoload và kiểu tĩnh).


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	await process_frame
	var suite: GDScript = load("res://tests/wildlife_suite.gd")
	if suite == null or not suite.can_instantiate():
		print("  FAIL không nạp được wildlife_suite.gd")
		quit(1)
		return
	root.add_child(suite.new())
