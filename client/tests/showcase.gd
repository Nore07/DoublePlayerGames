extends SceneTree

const Catalog := preload("res://arcade/catalog.gd")
var failures := 0
var lobby


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	if not ok:
		push_error(description)
		failures += 1


func _settle() -> void:
	for i in 4:
		await process_frame


func _tap(from: Vector2, to: Vector2) -> void:
	for pressed in [true, false]:
		var input := InputEventMouseButton.new()
		input.button_index = MOUSE_BUTTON_LEFT
		input.pressed = pressed
		input.position = from if pressed else to
		root.push_input(input, true)


func _click(button: Button) -> void:
	_check(button.is_visible_in_tree() and not button.disabled, "按钮应可用 · " + button.name)
	var rect := button.get_global_rect()
	_check(lobby.get_global_rect().encloses(rect), "按钮应在窗口中 · " + button.name)
	_tap(rect.get_center(), rect.get_center())
	await _settle()


func _capture(label: String) -> void:
	var folder := OS.get_environment("SHOWCASE_SCREENSHOTS")
	if not folder.is_empty() and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		_check(image.save_png(folder.path_join(label + ".png")) == OK, "保存截图 · " + label)


func _run() -> void:
	seed(20261214)
	var start: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	lobby = start.instantiate()
	root.add_child(lobby)
	await _settle()
	var grid: GridContainer = lobby.get_node("%GameBox").get_node("%Grid")
	_check(grid.get_child_count() == 12, "游戏盒应有 12 款游戏")
	await _capture("box")
	for key in Catalog.GAMES:
		await _click(grid.get_node(key))
		_check(lobby.details.visible and lobby.selected_game == key, "打开详情 · " + key)
		if key == "gomoku" or key == "rhythm":
			await _capture(key + "-detail")
		await _click(lobby.details.get_node("%PreviewGame"))
		var preview = lobby.preview
		_check(preview != null and preview.games == [key], "打开操作示例 · " + key)
		if preview == null:
			quit(1)
			return
		var arena: Rect2 = preview.field.get_global_rect()
		_check(arena.size.y >= 260, "操作区高度 · " + key)
		_check(arena.end.y <= preview.get_node("%Controls").global_position.y, "控件遮挡 · " + key)
		await _capture(key)
		await _exercise(key, preview)
		var old_id: int = preview.field.get_instance_id()
		await _click(preview.get_node("%Reset"))
		_check(preview.field.get_instance_id() != old_id, "重置操作区 · " + key)
		if key == "gomoku":
			_check(preview.board.moves == 0 and preview.board.turn == 1, "重开时清盘并由黑棋先手")
		else:
			_check(preview.sample.finished.is_empty(), "清除结算 · " + key)
		await _click(preview.get_node("%Back"))
		_check(lobby.preview == null and lobby.details.visible, "返回详情 · " + key)
		await _click(lobby.details.get_node("%Back"))
	await _party()
	if failures == 0:
		print("PASS · 12 款预览、输入、重置、返回、五局抽取与自选组 ", root.size)
	quit(1 if failures else 0)


func _exercise(key: String, view) -> void:
	var field = view.field
	var center: Vector2 = field.get_global_rect().get_center()
	var unit: float = minf(field.size.x, field.size.y) / 400.0
	match key:
		"maze":
			await _click(field.arrows[3])
			_check(field.g.positions[0] == 1, "向右移动")
		"puzzle":
			for x in [-130, 0]:
				var p := center + Vector2(x, -130) * unit
				_tap(p, p)
			_check(field.g.tiles[0] == 0 and field.g.tiles[1] == 1, "交换图块")
		"odd":
			var p := center + Vector2.ONE * 50 * unit
			_tap(p, p)
			_check(not field.active, "找到目标")
		"kitchen":
			var p := center + Vector2(-133, 5) * unit
			_tap(p, p)
			_check(field.g.filled == 1, "选择食材")
		"rhythm":
			view.elapsed = 1800
			field.tick(1800)
			await _click(field.pads[0])
			_check(field.g.hits[0] == 2, "左拍正中")
		"jump":
			await _click(field.pads[0])
			_check(field.g.jumps.size() == 1, "按下松开完成一跳")
		"light":
			await _click(field.pads[0])
			_check(not field.active, "抢拍后锁定")
		"ice":
			_tap(center, center + Vector2(0, 130) * unit)
			_check(field.g.phase == "replay" and not field.g.frames.is_empty(), "发球回放")
		"draw":
			_tap(center, center + Vector2(45, 30))
			_check(field.g.lines.size() == 1, "留下笔迹")
			await _click(view.get_node("%Controls").get_child(0).get_child(-1))
			_check(field.g.lines.is_empty(), "清空笔迹")
		"quiz", "chat":
			_check(field.get_node("%Submit").disabled, "不能为空")
			if key == "quiz":
				await _click(field.get_node("%MineA"))
				await _click(field.get_node("%GuessB"))
			else:
				field.get_node("%Answer").text = "去看星星"
				field.get_node("%Answer").text_changed.emit("去看星星")
			await _click(field.get_node("%Submit"))
			_check(field.get_node("%Reveal").visible, "揭晓答案 · " + key)
		"gomoku":
			var step := unit * 400 * 0.868 / 14
			for delta in [Vector2.ZERO, Vector2.UP, Vector2.LEFT, Vector2.RIGHT, Vector2(1, 1), Vector2(-1, 1)]:
				var p: Vector2 = center + delta * step
				_tap(p, p)
			_check(view.board.moves == 6 and view.board.grid[7][7] == 1, "棋盘交点")
			await _capture("board")
			for delta in [Vector2(-2, 0), Vector2(0, -2), Vector2(-3, 0), Vector2(1, -2), Vector2(-4, 0)]:
				var p: Vector2 = center + delta * step
				_tap(p, p)
			_tap(center + Vector2(0, step), center + Vector2(0, step))
			_check(view.board.moves == 11 and not field.active, "连五后不再落子")
			_check(view.get_node("%Hint").text == "黑棋获胜！", "界面显示胜方")


func _party() -> void:
	await _click(lobby.get_node("%PartyTab"))
	await _capture("party")
	await _click(lobby.party.get_node("%PreviewParty"))
	var remaining := Catalog.FAST.duplicate()
	for id in lobby.preview.games:
		_check(id in remaining, "默认五局不重复")
		remaining.erase(id)
	await _click(lobby.preview.get_node("%Back"))
	await _click(lobby.party.get_node("%CreateGroup"))
	var editor = lobby.editor
	editor.get_node("%GroupName").text = "午后"
	for id in ["quiz", "gomoku"]:
		_check(editor.get_node("%Save").disabled, "不足两款时禁用保存")
		await _click(editor.get_node("%Grid").get_node(id))
	await _click(editor.get_node("%Save"))
	_check(lobby.current == 1, "保存后选用")
	await _click(lobby.party.get_node("%PreviewParty"))
	var ids: Array = lobby.preview.games
	_check(ids.size() == 5, "组内补足五局")
	for i in ids.size():
		_check(ids[i] in ["quiz", "gomoku"] and (i == 0 or ids[i] != ids[i-1]), "补抽不连选")
		_check(lobby.preview.index == i, "切换场景")
		await _click(lobby.preview.get_node("%Next"))
	_check(lobby.preview == null and lobby.party.visible, "结束后返回派对")
	await _click(lobby.party.get_node("%EditGroup"))
	await _click(editor.get_node("%Delete"))
	_check(lobby.groups.size() == 1, "首次点击只提示")
	await _click(editor.get_node("%Delete"))
	_check(lobby.groups.is_empty() and lobby.current == 0, "确认后回到默认组")
