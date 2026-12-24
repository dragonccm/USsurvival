extends SceneTree
## Test chuỗi saga từ đầu tới cuối trên Main thật; thân test ở saga_suite.gd (nạp muộn để dùng được autoload và kiểu tĩnh).


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	await process_frame
	var suite: GDScript = load("res://tests/saga_suite.gd")
	if suite == null or not suite.can_instantiate():
		print("  FAIL không nạp được saga_suite.gd")
		quit(1)
		return
	root.add_child(suite.new())
