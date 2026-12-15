extends "res://arcade/playfield.gd"

const NAMES := ["", "鼠", "猫", "狼", "狗", "豹", "虎", "狮", "象"]
const PALETTE := [Color("#ffae5b"), Color("#72cdfd")]
const CELL := 56
const TRAPS := [58, 60, 52, 2, 4, 10]
const DENS := [59, 3]
var selected := -1
var targets := PackedInt32Array()
var down := -1
var waiting := false


func surface() -> Rect2:
	return fitted_surface(512)


func _view(index: int) -> int:
	return index if seat == 0 else 62-index


func _center(index: int) -> Vector2:
	var pos := _view(index)
	return Vector2(32+CELL*(pos%7), 32+CELL*(pos/7))


func _index(p: Vector2) -> int:
	if not Rect2(4, 4, 7*CELL, 9*CELL).has_point(p):
		return -1
	return _view(int(p.y-4)/CELL*7 + int(p.x-4)/CELL)


func _river(index: int) -> bool:
	return index / 7 in [3, 4, 5] and index % 7 in [1, 2, 4, 5]


func _own(piece: int) -> bool:
	return (piece > 0 and seat == 0) or (piece < 0 and seat == 1)


func update_play(old: Dictionary) -> void:
	if not active or old.get("step") != g.step:
		selected = -1
		targets.clear()
		down = -1
		waiting = false
		if active and not old.is_empty():
			cue.emit(5 if old.scores != g.scores else 2)
	_hint()


func _hint() -> void:
	var team := "你执橙方" if seat == 0 else "你执蓝方"
	var task := "轮到你了" if int(g.turn) == seat else "等待好友走棋"
	var footer := "鼠 猫 狼 狗 豹 虎 狮 象 · 陆地鼠吃象"
	if selected >= 0:
		var animal := absi(int(g.board[selected]))
		task = "选中%s · %d 个落点" % [NAMES[animal], targets.size()]
		if animal == 1:
			footer = "鼠可下水，不能隔岸吃子 · 能吃陆地上的象"
		elif animal in [6, 7]:
			footer = "狮虎可直线跳河 · 河中有鼠会挡住"
		else:
			footer = "点亮点移动 · 红框可吃 · 占领对方兽穴获胜"
	message.emit("%s · %s   %d/100" % [team, task, g.ply], footer)


func _select(index: int) -> void:
	if index in targets:
		waiting = true
		played.emit({"src": selected, "dest": index})
		return
	targets.clear()
	if index >= 0 and _own(int(g.board[index])) and selected != index:
		selected = index
		for move in g.moves:
			if int(move[0]) == index:
				targets.append(int(move[1]))
		cue.emit(2)
	else:
		selected = -1
	_hint()
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or waiting or int(g.turn) != seat:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var i := _index(local_point(event.position))
		if event.pressed:
			down = i
			if i >= 0 and i != selected and _own(int(g.board[i])):
				_select(i)
				down = -2
		else:
			if i == down or (down == -2 and i in targets):
				_select(i)
			down = -1
		accept_event()


func _terrain(index: int, center: Vector2) -> void:
	var cell := Rect2(center-Vector2(27, 27), Vector2(54, 54))
	if _river(index):
		plate(cell, Color("#297faa") if index%2 else Color("#2788b9"), 3)
		for n in 2:
			var p := center + Vector2(-12 + n * 12, -10 + n * 19)
			draw_rect(Rect2(p, Vector2(15, 3)), Color("#7bd4ea"))
			draw_rect(Rect2(p-Vector2(4, 2), Vector2(5, 3)), SKY)
		return
	plate(cell, Color("#79a571") if index%2 else Color("#8db879"), 3)
	if index in DENS:
		var color: Color = PALETTE[DENS.find(index)]
		draw_rect(cell, INK)
		for dx in [-18, -5, 8]:
			draw_rect(Rect2(center + Vector2(dx, -21), Vector2(10, 8)), color)
		draw_rect(Rect2(center - Vector2(19, 13), Vector2(38, 31)), color)
		caption("穴", center + Vector2(0, 2), 22, INK, 42)
	elif index in TRAPS:
		var color: Color = PALETTE[0 if index >= 52 else 1]
		plate(cell.grow(-2), Color("#4a654b"))
		draw_rect(cell.grow(-5), color, false, 2)
		caption("陷", center, 19, color, 45)
	else:
		var src := center + Vector2(-13 + index%3*7, 11-index%4*6)
		draw_rect(Rect2(src, Vector2(3, 7)), Color("#678b55"))
		draw_rect(Rect2(src + Vector2(4, 3), Vector2(3, 4)), Color("#5b8854"))


func _piece(p: Vector2, piece: int) -> void:
	var strength := absi(piece)
	var color: Color = PALETTE[0 if piece > 0 else 1]
	var r := Rect2(p - Vector2(23, 22), Vector2(46, 45))
	draw_circle(p + Vector2(0, 1), 25, INK)
	draw_circle(p + Vector2(0, 1), 22, color.darkened(0.42))
	draw_circle(p - Vector2(0, 2), 21, color)
	draw_arc(p - Vector2(0, 2), 18, PI*1.08, PI*1.55, 5, CREAM, 2)
	caption(NAMES[strength], p - Vector2(0, 2), 24, Color("#112938"), 40)
	var tag := r.end - Vector2(8, 8)
	draw_rect(Rect2(tag-Vector2(8, 9), Vector2(17, 17)), INK)
	caption(str(strength), tag, 13, CREAM, 17)


func paint() -> void:
	draw_rect(Rect2(0, 0, 400, 512), INK)
	for i in 63:
		var center := _center(i)
		var square := Rect2(center - Vector2(26, 26), Vector2(52, 52))
		_terrain(i, center)
		if int(g.board[i]) != 0:
			_piece(center, int(g.board[i]))
		if i == selected:
			draw_rect(square, Color("#fffb89"), false, 4)
		elif i in targets:
			if g.board[i] != 0:
				draw_rect(square, Color("#e83b50"), false, 4)
			else:
				draw_circle(center, 12, INK)
				draw_circle(center, 8, Color("#fff17d"))
		elif g.last.size() == 2 and i in [int(g.last[0]), int(g.last[1])]:
			draw_rect(square, CREAM, false, 2)
