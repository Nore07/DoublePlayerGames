extends "res://arcade/playfield.gd"

const COLORS := [Color("#69dcfa"), Color("#ffa067")]
const COPPER := Color("#ffe784")
const BOARD := Rect2(40, 78, 320, 320)
const DIRS := [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
var pressed_index := -1
var pending := -1
var lit := PackedInt32Array()


func surface() -> Rect2:
	return fitted_surface(500)


func _pitch() -> float:
	return BOARD.size.x / int(g.side)


func _center(i: int) -> Vector2:
	var n := int(g.side)
	return (BOARD.position + Vector2(i % n + 0.5, i / n + 0.5) * _pitch()).round()


func _pick(p: Vector2) -> int:
	if not BOARD.has_point(p):
		return -1
	var cell := Vector2i((p - BOARD.position) / _pitch())
	var i := cell.y * int(g.side) + cell.x
	var offset := (p - _center(i)).abs()
	if int(g.owners[i]) == seat and maxf(offset.x, offset.y) <= _pitch() * 0.5 - 4:
		return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or g.phase != "play" or pending >= 0:
		return
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var i := _pick(local_point(event.position))
	if event.pressed:
		pressed_index = i
	else:
		if i == pressed_index and i >= 0:
			pending = i
			played.emit({"op": "rotate", "index": i})
		pressed_index = -1
	accept_event()
	queue_redraw()


func update_play(old: Dictionary) -> void:
	lit = PackedInt32Array(g.lit)
	if not active or g.step != old.get("step"):
		pressed_index = -1
		pending = -1
	elif pending >= 0 and g.tiles[pending] != old.tiles[pending]:
		pending = -1
	if not old.is_empty() and active:
		if g.phase == "open" and old.phase != "open":
			cue.emit(6)
		elif lit.size() > old.lit.size():
			cue.emit(4)
		elif g.tiles != old.tiles:
			cue.emit(2)
	var mine := "蓝" if seat == 0 else "橙"
	var other := "橙" if seat == 0 else "蓝"
	var hint := "第 %d 把锁 · 你转%s框，好友转%s框" % [g.number, mine, other]
	if g.phase == "open":
		hint = "电路接通 · 第 %d 把锁已打开！" % g.number
	message.emit(hint, "每点一次顺时针转 90° · 让电流从左到右")


func _badge(p: Vector2, owner: int, unit: float) -> void:
	if owner == 0:
		draw_rect(Rect2(p - Vector2.ONE * unit, Vector2.ONE * unit * 2), COLORS[owner])
	else:
		draw_circle(p, unit + 0.5, COLORS[owner])


func _power(p: Vector2) -> void:
	draw_rect(Rect2(p - Vector2(11, 20), Vector2(22, 40)), CREAM)
	draw_rect(Rect2(p - Vector2(5, 24), Vector2(10, 4)), CREAM)
	draw_rect(Rect2(p - Vector2(8, 17), Vector2(16, 34)), INK)
	for j in 4:
		draw_rect(Rect2(p + Vector2(-6, 10 - j * 8), Vector2(12, 6)), COPPER)


func _lock(p: Vector2, opened: bool, hue: Color) -> void:
	var rise := 6 if opened else 0
	var shackle := p - Vector2(9, 18 + rise)
	draw_rect(Rect2(shackle + Vector2(3, 0), Vector2(12, 4)), hue)
	for side in 2:
		draw_rect(Rect2(shackle + Vector2(14 * side, 3), Vector2(4, 13 + (rise if side == 0 else 0))), hue)
	plate(Rect2(p + Vector2(-14, -5), Vector2(28, 23)), hue)
	draw_rect(Rect2(p + Vector2(-4, 0), Vector2(8, 6)), INK)
	draw_rect(Rect2(p + Vector2(-2, 5), Vector2(4, 5)), INK)


func _tile(i: int) -> void:
	var p := _center(i)
	var step := _pitch()
	var extent := floorf(step * 0.5)
	var owner := int(g.owners[i])
	var box := Rect2(p - Vector2.ONE * extent, Vector2.ONE * extent * 2)
	if owner < 0:
		draw_rect(box.grow(-4), Color("#193833"))
		draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color("#3a5950"))
		draw_rect(Rect2(p - Vector2(4, 1), Vector2(8, 2)), INK)
		return
	var mine := owner == seat
	var hot := i in lit
	var color: Color = COLORS[owner]
	var tint := color.darkened(0.66 if mine else 0.78)
	if pressed_index == i or pending == i:
		tint = color.darkened(0.42)
	plate(box.grow(-4), tint, 4)
	draw_rect(box.grow(-4), color if mine else color.darkened(0.43), false, 3 if mine else 2)
	var width := floorf(step * 0.21)
	var mask := int(g.tiles[i])
	for j in 4:
		if not (mask & (1 << j)):
			continue
		var end: Vector2 = p + DIRS[j] * (extent + 1)
		draw_line(p, end, INK, width + 5)
		draw_line(p, end, color, width)
		if hot:
			draw_line(p, end, COPPER, roundf(width * 0.55))
	draw_rect(Rect2(p - Vector2.ONE * width / 2, Vector2.ONE * width), color)
	if hot:
		draw_circle(p, width * 0.48, COPPER)
		draw_rect(Rect2(p - Vector2.ONE * 3, Vector2.ONE * 6), Color.WHITE)
	_badge(box.position + Vector2(13, 13), owner, 4.0)


func _end_marker() -> void:
	# Mark the open end of the live wire, including when a bend faces a bolt.
	var p := _center(int(g.start)) - Vector2(_pitch() * 0.5, 0)
	if not lit.is_empty():
		var cell := lit[-1]
		var delta := lit[-2] - cell if lit.size() >= 2 else -1
		var n := int(g.side)
		var incoming := [-n, 1, n, -1].find(delta)
		var outgoing := int(g.tiles[cell]) ^ (1 << incoming)
		var direction: Vector2 = DIRS[[1, 2, 4, 8].find(outgoing)]
		p = _center(cell) + direction * (_pitch() * 0.5 - 2)
	draw_rect(Rect2(p - Vector2(8, 8), Vector2(16, 16)), INK)
	draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), GOLD)
	draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color.WHITE)


func paint() -> void:
	var opened := int(g.scores[seat])
	var complete := opened == int(g.number)
	for owner in 2:
		var pos := Vector2(98 + owner * 204, 30)
		plate(Rect2(pos - Vector2(95, 24), Vector2(190, 50)), DEEP)
		if owner == seat:
			draw_rect(Rect2(pos - Vector2(95, 24), Vector2(190, 48)), COLORS[owner], false, 2)
		_badge(pos - Vector2(65, 1), owner, 7.0)
		var name_tag := ("我" if owner == seat else "好友") + (" · 蓝色" if owner == 0 else " · 橙色")
		caption(name_tag, pos + Vector2(12, -1), 20, COLORS[owner], 145)
	draw_rect(BOARD.grow(6), Color("#446558"))
	draw_rect(BOARD.grow(3), INK)
	var source := Vector2(16, _center(int(g.start)).y)
	var dest := Vector2(383, _center(int(g.exit)).y)
	draw_line(source, source + Vector2(26, 0), COPPER, 10)
	draw_line(dest - Vector2(25, 0), dest, COPPER if complete else Color("#667a72"), 10)
	for i in g.tiles.size():
		_tile(i)
	if not complete:
		_end_marker()
	_power(source)
	_lock(dest, complete, COPPER if complete else CREAM)
	var y := 454.0
	for j in 2:
		draw_rect(Rect2(109 + j * 110, y - 2, 72, 5), COPPER if j < opened else DEEP)
	for j in 3:
		var p := Vector2(90 + j * 110, y)
		var hue := GREEN if j < opened else (GOLD if j + 1 == int(g.number) else Color("#658679"))
		_lock(p, j < opened, hue)
