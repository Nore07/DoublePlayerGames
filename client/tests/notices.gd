extends SceneTree

const Lobby := preload("res://ui/lobby.tscn")


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var home := Lobby.instantiate()
	root.add_child(home)
	await process_frame
	if not home.has_node("%About"):
		printerr("FAIL: 大厅缺少许可说明入口")
		quit(1)
		return
	home.get_node("%About").pressed.emit()
	await process_frame
	var panel = home.notices
	for word in ["局域网","Nore07","Adobe","TakWolf","Godot Engine contributors","Copyright","Permission"]:
		var content: String = panel.get_node("%Body").text
		if not content.contains(word):
			printerr("FAIL: 缺少许可内容 ",word)
			quit(1)
			return
		panel.get_node("%NextPage").pressed.emit()
		await process_frame
	panel.get_node("%Done").pressed.emit()
	await process_frame
	if home.notices != null or not home.get_node("%SafeMargins").visible:
		printerr("FAIL: 许可页返回")
		quit(1)
		return
	print("PASS · About · game, fonts, Godot and components")
	quit(0)
