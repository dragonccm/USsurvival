extends SceneTree
## Test đấu trường, boss và hai phép học sau; thân test ở boss_suite.gd (nạp muộn để dùng được autoload và kiểu tĩnh).


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	await process_frame
	var suite: GDScript = load("res://tests/boss_suite.gd")
	if suite == null or not suite.can_instantiate():
		print("  FAIL không nạp được boss_suite.gd")
		quit(1)
		return
	root.add_child(suite.new())
