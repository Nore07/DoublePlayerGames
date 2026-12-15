extends "res://arcade/playfield.gd"

const COLORS := [Color("#ff5967"), Color("#ffa136"), Color("#fbe065"), Color("#a7e953"), Color("#b58bfc")]
const CELL := 66.0
var board: PackedInt32Array
var ice: PackedInt32Array
var hint_pair: Array = []
var selected := -1
var pressed := -1
var origin := Vector2.ZERO
var combo_at := -2000
var message_at := -2000
var last_action := 0
var waiting := -1
var preview: Control
var status: Label
var mine: Label


func setup() -> void:
	var info := row()
	preview = Control.new()
	preview.custom_minimum_size = Vector2(78, 78)
	preview.draw.connect(_preview)
	info.add_child(preview)
	status = Label.new()
	status.size_flags_horizontal = SIZE_EXPAND_FILL
	status.size_flags_vertical = SIZE_SHRINK_CENTER
	status.add_theme_font_size_override("font_size", 17)
	info.add_child(status)
	mine = Label.new()
	mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mine.size_flags_vertical = SIZE_SHRINK_CENTER
	mine.add_theme_font_size_override("font_size", 17)
	info.add_child(mine)


func update_play(old: Dictionary) -> void:
	board = PackedInt32Array(g.board)
	ice = PackedInt32Array(g.ice)
	if not active or old.get("revision") != g.revision or selected in ice:
		selected = -1
		pressed = -1
		waiting = -1
	if old.is_empty() or old.revision != g.revision or old.ice != g.ice:
		last_action = elapsed
		hint_pair = _hint()
		if not old.is_empty() and old.revision != g.revision:
			combo_at = elapsed
			var result := "+%d 分" % g.effect.points
			if int(g.effect.chain) > 1:
				result += " · %d 次连消！" % g.effect.chain
			if g.effect.reshuffled:
				result += " · 重新洗牌"
			_feedback(result, 5)
		elif not old.is_empty() and old.ice.size() < ice.size():
			_feedback("被冻住了 · 在冰块旁消除", 0)
	status.text = "好友棋盘\n冻结 %d 格" % g.opponent_ice.size()
	mine.text = "我的棋盘\n冻结 %d 格" % ice.size()
	mine.add_theme_color_override("font_color", SKY if not ice.is_empty() else GREEN)
	preview.queue_redraw()
	if elapsed - message_at > 1250:
		_instructions()


func _instructions() -> void:
	message.emit("滑动或点两个相邻水果交换", "在冰块旁消除可解冻 · 每个水果 1 分")


func _feedback(text: String, note: int) -> void:
	message_at = elapsed
	message.emit(text, "四连冻 1 格 · 五连冻 3 格 · 三次连消额外冻结")
	cue.emit(note)


func _preview() -> void:
	if g.is_empty():
		return
	var frozen := PackedInt32Array(g.opponent_ice)
	for i in 36:
		var pos := Vector2(i % 6, i / 6) * 13
		preview.draw_rect(Rect2(pos, Vector2(11, 11)), COLORS[int(g.opponent[i])])
		if i in frozen:
			preview.draw_rect(Rect2(pos, Vector2(11, 11)), SKY, false, 3)
			preview.draw_line(pos, pos + Vector2(10, 10), Color.WHITE, 2)


func tick(ms: int) -> void:
	super.tick(ms)
	if message_at >= 0 and elapsed > message_at + 1250:
		message_at = -2000
		_instructions()
	if waiting >= 0 and elapsed - waiting > 1200:
		waiting = -1
	if combo_at >= 0:
		if elapsed > combo_at + 350:
			combo_at = -2000
		queue_redraw()
	if elapsed - last_action > 4500 and selected < 0:
		queue_redraw()


func _at(p: Vector2) -> int:
	if not Rect2(2, 2, 396, 396).has_point(p):
		return -1
	return floori((p.x - 2) / CELL) + floori((p.y - 2) / CELL) * 6


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or waiting >= 0:
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var pos := local_point(event.position)
	last_action = elapsed
	if event.pressed:
		origin = pos
		pressed = _at(pos)
	elif pressed >= 0:
		var index := pressed
		pressed = -1
		var delta := pos - origin
		if delta.length() > 22:
			var step := (1 if delta.x > 0 else -1) if absf(delta.x) > absf(delta.y) else (6 if delta.y > 0 else -6)
			if _adjacent(index, index + step):
				_try_swap(index, index + step)
		elif selected == index:
			selected = -1
		elif index in ice:
			_feedback("已冻结 · 先消除旁边的水果", 0)
		elif selected < 0 or not _adjacent(selected, index):
			selected = index
			cue.emit(2)
		else:
			_try_swap(selected, index)
	accept_event()
	queue_redraw()


func _try_swap(a: int, b: int) -> void:
	selected = -1
	if a in ice or b in ice:
		_feedback("已冻结 · 先消除旁边的水果", 0)
	elif _matches(a, b):
		waiting = elapsed
		played.emit({"a": a, "b": b, "revision": int(g.revision)})
	else:
		_feedback("要连成至少三个相同水果", 1)


func _adjacent(a: int, b: int) -> bool:
	return b >= 0 and b < 36 and absi(a % 6 - b % 6) + absi(a / 6 - b / 6) == 1


# Local hint only. The server checks the revision and resolves every cascade.
func _matches(a: int, b: int) -> bool:
	if board[a] == board[b]:
		return false
	for cell: int in [a, b]:
		var other := b if cell == a else a
		for axis: int in [1, 6]:
			var count := 1
			for step: int in [-axis, axis]:
				var n := cell + step
				while _adjacent(n - step, n) and n != other and board[n] == board[other]:
					count += 1
					n += step
			if count >= 3:
				return true
	return false


func _hint() -> Array:
	for i in 36:
		for j: int in [i + 1, i + 6]:
			if _adjacent(i, j) and i not in ice and j not in ice and _matches(i, j):
				return [i, j]
	return []


func _center(i: int) -> Vector2:
	return Vector2(35, 35) + Vector2(i % 6, i / 6) * CELL


func paint() -> void:
	for i in 36:
		var center := _center(i)
		var area := Rect2(center - Vector2(31, 31), Vector2(62, 62))
		var show_hint := selected < 0 and elapsed - last_action > 4500 and i in hint_pair
		var down := selected == i or pressed == i
		plate(area, Color("#936436") if down else (Color("#437f98") if i in ice else Color("#2d5246")))
		_fruit(center, board[i])
		if i in ice:
			draw_rect(area.grow(-2), Color("#76d7f880"))
			draw_rect(area.grow(-2), SKY, false, 4)
			for k in [0, 10]:
				draw_line(area.position + Vector2(6 + k, 25), area.position + Vector2(23 + k, 8), Color.WHITE, 3)
		if show_hint or down:
			draw_rect(area.grow(-1), GOLD if down else GREEN, false, 4 if down else 2 + sin(elapsed / 160.0))
		if elapsed - combo_at < 350 and float(i) in g.effect.pops:
			var t := clampf((elapsed - combo_at) / 350.0, 0, 1)
			for j in 6:
				var v := Vector2.UP.rotated(j * TAU / 6)
				draw_line(center + 23 * t * v, center + (8 + 22 * t) * v, Color(1, 1, 0.7, 1 - t), 4)


func _fruit(p: Vector2, kind: int) -> void:
	var color: Color = COLORS[kind]
	var dark := color.darkened(0.42)
	match kind:
		0:
			for y in 5:
				var w := 21 - y * 3
				draw_rect(Rect2(p + Vector2(-w, -13 + 7 * y), Vector2(2*w, 8)), dark)
				draw_rect(Rect2(p + Vector2(-w, -13 + 7 * y), Vector2(2*w - 4, 6)), color)
			for i in 3:
				draw_rect(Rect2(p + Vector2(-12 + 9*i, -7 + (i % 2) * 9), Vector2(4, 5)), CREAM)
		1:
			draw_circle(p + Vector2(0, 3), 21, dark)
			draw_circle(p + Vector2(-2, 0), 19, color)
			draw_rect(Rect2(p + Vector2(-13, -8), Vector2(7, 6)), CREAM)
		2:
			draw_rect(Rect2(p + Vector2(-23, -8), Vector2(46, 21)), dark)
			draw_rect(Rect2(p + Vector2(-17, -14), Vector2(34, 33)), dark)
			draw_rect(Rect2(p + Vector2(-16, -14), Vector2(32, 28)), color)
			draw_rect(Rect2(p + Vector2(-23, -8), Vector2(41, 18)), color)
			draw_rect(Rect2(p + Vector2(-12, -7), Vector2(13, 4)), Color.WHITE)
			return
		3:
			for i in 2:
				var pos := p + Vector2(0, 7 - i * 14)
				draw_circle(pos, 18 - i * 6, dark)
				draw_circle(pos - Vector2(2, 3), 16 - i * 5, color)
			draw_rect(Rect2(p + Vector2(-10, 0), Vector2(5, 9)), CREAM)
		4:
			for y in 3:
				for x in 3 - y:
					var pos := p + Vector2(x * 14 - 14 + y * 7, -9 + y * 12)
					draw_circle(pos, 9, dark)
					draw_circle(pos - Vector2(1, 2), 7, color)
					draw_rect(Rect2(pos - Vector2(4, 5), Vector2(4, 3)), CREAM)
	draw_rect(Rect2(p + Vector2(-2, -23), Vector2(5, 10)), Color("#78482a"))
	draw_rect(Rect2(p + Vector2(2, -23), Vector2(12, 6)), Color("#78cf55"))
