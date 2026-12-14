extends "res://arcade/playfield.gd"

const INKS := [Color("#362c31"), Color("#e75140"), Color("#3674c6"), Color("#269858"), Color("#efab30")]
var brush := 0
var drawing := false
var points: Array = []
var palette: Array[Button] = []


func update_play(_old: Dictionary) -> void:
	if palette.is_empty():
		_artist_actions()
	message.emit("画笔示例 · 请画「%s」" % g.answer, "选择下方颜色，在方格纸上拖动绘画")


func _artist_actions() -> void:
	var colors := row()
	for index in INKS.size():
		var item := button(colors, "●", false, 54)
		item.add_theme_font_size_override("font_size", 29)
		for style in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color"]:
			item.add_theme_color_override(style, INKS[index])
		item.pressed.connect(_choose_brush.bind(index))
		palette.append(item)
	_choose_brush(brush)
	button(colors, "清空", false, 54).pressed.connect(func():
		points.clear()
		drawing = false
		played.emit({"op": "clear"}))


func _choose_brush(index: int) -> void:
	brush = index
	for i in palette.size():
		palette[i].theme_type_variation = &"ArcadeStart" if i == index else &"ArcadeTab"


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if not surface().has_point(event.position):
				return
			drawing = true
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
	if g.lines.size() >= 400:
		message.emit("画布已满，请清空后继续", "画笔已达到本题上限")
		points.clear()
		drawing = false
		return
	played.emit({"op": "ink", "color": brush, "points": points})
	points = [points[-2], points[-1]] if more else []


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
	_stroke(brush, points, 0)
