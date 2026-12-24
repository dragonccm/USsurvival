extends SceneTree
## Test những lỗi mất đồ, nhân đồ và kẹt trận đã từng có, trên Main thật; thân test ở guards_suite.gd (nạp muộn để dùng được autoload và kiểu tĩnh).


func _initialize() -> void:
	_begin.call_deferred()


func _begin() -> void:
	await process_frame
	var suite: GDScript = load("res://tests/guards_suite.gd")
	if suite == null or not suite.can_instantiate():
		print("  FAIL không nạp được guards_suite.gd")
		quit(1)
		return
	root.add_child(suite.new())
