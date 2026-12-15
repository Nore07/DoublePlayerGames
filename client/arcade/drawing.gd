extends "res://arcade/playfield.gd"

const INKS := [Color("#362c31"), Color("#e75140"), Color("#3674c6"), Color("#269858"), Color("#efab30")]
var brush := 0
var drawing := false
var points: Array = []
var unsynced: Array = []
var received := 0
var palette: Array[Button] = []
var next_flush := 0
var locked := false
var reset: Button
var confirm_until := 0


func update_play(old: Dictionary) -> void:
	var artist := int(g.artist) == seat
	var reveal: bool = g.phase == "reveal"
	if old.get("step") != g.step or not active:
		drawing = false
		points.clear()
		unsynced.clear()
		received = 0
		locked = false
		reset = null
		confirm_until = 0
		clear_actions()
		palette.clear()
	if g.lines.size() > received:
		unsynced = unsynced.slice(mini(unsynced.size(), g.lines.size() - received))
	received = g.lines.size()
	if controls.get_child_count() == 0 and active and not reveal:
		if artist:
			_artist_actions()
		else:
			_guess_actions()
	if reset:
		reset.disabled = g.lines.is_empty() and unsynced.is_empty()
	var title := "第 %d / 4 题 · " % g.number
	if reveal:
		title += "猜对啦！" if g.guess == g.answer else "谜底是 " + str(g.answer)
	elif artist:
		title += "请画「%s」" % g.answer
	else:
		title += "看图猜词，只有一次机会"
	message.emit(title, "共同猜中 %d 题 · 每题交换角色" % g.scores[seat])


func _artist_actions() -> void:
	var colors := row()
	for index in INKS.size():
		var item := button(colors, "●", false, 60)
		item.add_theme_font_size_override("font_size", 29)
		for style in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
			item.add_theme_color_override(style, INKS[index])
		item.pressed.connect(_choose_brush.bind(index))
		palette.append(item)
	_choose_brush(brush)
	reset = button(row(), "清空画布", false, 56)
	reset.pressed.connect(_request_clear)


func _request_clear() -> void:
	if not active or drawing or (g.lines.is_empty() and unsynced.is_empty()):
		return
	if confirm_until == 0 or elapsed > confirm_until:
		confirm_until = elapsed + 2400
		reset.text = "再按一次清空画布"
		reset.theme_type_variation = &"ArcadeStart"
	elif elapsed >= confirm_until - 2150:
		_cancel_clear()
		points.clear()
		unsynced.clear()
		played.emit({"op": "clear"})


func _cancel_clear() -> void:
	confirm_until = 0
	if reset:
		reset.text = "清空画布"
		reset.theme_type_variation = &"ArcadeTab"


func _choose_brush(index: int) -> void:
	_cancel_clear()
	brush = index
	for i in palette.size():
		palette[i].theme_type_variation = &"ArcadeStart" if i == index else &"ArcadeTab"


func _guess_actions() -> void:
	for r in 2:
		var answers := row()
		for c in 3:
			var i := r * 3 + c
			button(answers, g.words[i], false, 58).pressed.connect(_guess.bind(i))


func _guess(i: int) -> void:
	if not locked and active:
		locked = true
		played.emit({"op": "guess", "index": i})


func _gui_input(event: InputEvent) -> void:
	if not active or int(g.artist) != seat or g.phase != "play":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not surface().has_point(event.position):
				return
			_cancel_clear()
			drawing = true
			next_flush = elapsed + 80
			_point(event.position)
		elif drawing:
			_point(event.position)
			_flush(false)
			drawing = false
		accept_event()
	elif event is InputEventMouseMotion and drawing:
		_point(event.position)


func _point(position: Vector2) -> void:
	var p := local_point(position) * 2.5
	var x := clampi(roundi(p.x), 0, 1000)
	var y := clampi(roundi(p.y), 0, 1000)
	if points.size() >= 2 and abs(x - points[-2]) + abs(y - points[-1]) < 5:
		return
	points.append_array([x, y])
	if points.size() == 48:
		_flush(true)
	queue_redraw()


func _flush(more: bool) -> void:
	if points.is_empty() or (more and points.size() < 4):
		return
	if received + unsynced.size() >= 400:
		message.emit("画布已满，请清空后继续", "画笔已达到本题上限")
		points.clear()
		drawing = false
		return
	unsynced.append([brush] + points)
	played.emit({"op": "ink", "color": brush, "points": points})
	points = [points[-2], points[-1]] if more else []
	next_flush = elapsed + 80


func tick(ms: int) -> void:
	super.tick(ms)
	if confirm_until and elapsed > confirm_until:
		_cancel_clear()
	if drawing and elapsed >= next_flush:
		_flush(true)


func _stroke(color: int, line: Array, start: int) -> void:
	var coords := PackedVector2Array()
	for i in range(start, line.size() - 1, 2):
		coords.append(Vector2(line[i], line[i+1]) * 0.4)
	if coords.size() > 1:
		draw_polyline(coords, INKS[color], 5, true)
	if coords.size():
		draw_circle(coords[0], 2.5, INKS[color])
		draw_circle(coords[-1], 2.5, INKS[color])


func paint() -> void:
	draw_rect(Rect2(0, 0, 400, 400), Color("#fff4d8"))
	for i in range(20, 400, 20):
		for j in range(20, 400, 20):
			draw_rect(Rect2(i, j, 2, 2), Color("#e2d7c0"))
	for line in g.lines:
		_stroke(int(line[0]), line, 1)
	for line in unsynced:
		_stroke(int(line[0]), line, 1)
	_stroke(brush, points, 0)
