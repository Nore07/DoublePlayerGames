extends "res://arcade/playfield.gd"

const PATH := Color("#ebc78c")
const HEDGE := Color("#527f41")
const RUN_DELAY := 280
const RUN_INTERVAL := 155
var arrows: Array[Button] = []
var n := 13
var pitch := 30
var walked := PackedInt32Array()
var waiting := false
var pressed_at := Vector2.ZERO
var swiping := false
var held := -1
var repeat_at := 0
var repeated := false


func setup() -> void:
	arrows = direction_pad()
	for i in arrows.size():
		arrows[i].button_down.connect(_begin_hold.bind(i))
		arrows[i].button_up.connect(_end_hold)
		arrows[i].pressed.connect(_step.bind(i))


func _begin_hold(i: int) -> void:
	held = i
	repeated = false
	repeat_at = elapsed + RUN_DELAY


func _end_hold() -> void:
	held = -1


func _step(i: int) -> void:
	if not repeated:
		_move(_destination(i))


func _destination(i: int) -> int:
	return int(g.positions[seat]) + int([-1, -n, n, 1][i])


func _can_move(target: int) -> bool:
	for link in g.links[int(g.positions[seat])]:
		if int(link) == target:
			return true
	return false


func _move(target: int) -> void:
	if active and not waiting and _can_move(target):
		waiting = true
		played.emit({"index": target})


func update_play(old: Dictionary) -> void:
	n = int(g.get("side", 7))
	pitch = 392 / n
	var pos := int(g.positions[seat])
	var moved := not old.is_empty() and int(old.positions[seat]) != pos
	if g.has("trail"):
		walked = PackedInt32Array(g.trail)
	elif moved or old.is_empty():
		if pos in walked:
			walked.resize(walked.find(pos) + 1)
		else:
			walked.append(pos)
	if not active or old.is_empty():
		waiting = false
		held = -1
		swiping = false
	elif moved:
		waiting = false
		cue.emit(2 + walked.size() % 3)
		# A long press only crosses straight stretches. Always ask for the
		# next decision at a turn, branch or dead end.
		if held >= 0 and (g.links[pos].size() != 2 or not _can_move(_destination(held))):
			held = -1
	for i in 4:
		arrows[i].disabled = not active or not _can_move(_destination(i))
	if n == 7:
		message.emit("点路或按方向键，先到旗子获胜", "上方数字是剩余步数 · 越少越好")
	else:
		message.emit("先到旗子获胜 · 上方为已走步数", "轻点走一步 · 长按直走，岔路口停下")


func _input(event: InputEvent) -> void:
	# Touch and injected events can carry a position independently of the OS cursor.
	if held >= 0 and event is InputEventMouseMotion and not arrows[held].get_global_rect().has_point(event.position):
		held = -1
		repeated = true


func tick(ms: int) -> void:
	super.tick(ms)
	if active and held >= 0 and not waiting and ms >= repeat_at:
		var pad := arrows[held]
		if not pad.is_pressed():
			held = -1
			return
		repeated = true
		repeat_at = ms + RUN_INTERVAL
		_move(_destination(held))


func _tile_at(p: Vector2) -> int:
	var local := p - Vector2.ONE * ((SIDE - n * pitch) * 0.5)
	if not Rect2(Vector2.ZERO, Vector2.ONE * n * pitch).has_point(local):
		return -1
	return floori(local.y / pitch) * n + floori(local.x / pitch)


func _gui_input(event: InputEvent) -> void:
	if not active or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := local_point(event.position)
	if event.pressed:
		pressed_at = p
		swiping = _tile_at(p) >= 0
	elif swiping:
		swiping = false
		var delta := p - pressed_at
		if absf(delta.x) >= 24 and absf(delta.x) > absf(delta.y) * 1.3:
			_move(_destination(0 if delta.x < 0 else 3))
		elif absf(delta.y) >= 24 and absf(delta.y) > absf(delta.x) * 1.3:
			_move(_destination(1 if delta.y < 0 else 2))
		elif delta.length() < 18 and _tile_at(p) == _tile_at(pressed_at):
			_move(_tile_at(p))
	accept_event()


func _center(i: int) -> Vector2:
	var x := (SIDE - (n - 1) * pitch) * 0.5
	return Vector2(x + i % n * pitch, x + i / n * pitch)


func _road(width: int, color: Color) -> void:
	var half := Vector2.ONE * width * 0.5
	for i in g.links.size():
		var pos := _center(i)
		draw_rect(Rect2(pos - half, half * 2), color)
		for target in g.links[i]:
			if int(target) > i:
				draw_line(pos, _center(int(target)), color, width)


func _trail() -> void:
	if recap and g.has("solution"):
		var points := PackedVector2Array()
		for cell in g.solution:
			points.append(_center(int(cell)))
		draw_polyline(points, Color("#0a5863"), 8)
		draw_polyline(points, Color("#60d8fc"), 4)
		return
	for index in walked:
		var p := _center(index)
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), Color("#b67946"))


func paint() -> void:
	draw_rect(Rect2(0, 0, SIDE, SIDE), Color("#1b4631"))
	draw_rect(Rect2(3, 3, 394, 394), HEDGE)
	for i in g.links.size():
		var p := _center(i) - Vector2.ONE * (pitch * 0.5)
		draw_rect(Rect2(p + Vector2(1, 1), Vector2(5, 3)), Color("#80ae48"))
		draw_rect(Rect2(p - Vector2(3, 4), Vector2(6, 3)), Color("#356233"))
	var road := 22 if n == 13 else 44
	_road(road + 4, Color("#34552f"))
	_road(road, PATH)
	_trail()
	var goal := _center(g.links.size() - 1)
	sprite(10, goal, pitch * 0.94)
	var me := _center(int(g.positions[seat]))
	var other := _center(int(g.positions[1 - seat]))
	var edge := float(pitch - 2)
	if me == other:
		sprite(9 - seat, other + Vector2(0.18, -0.12) * edge, edge * 0.86)
		sprite(8 + seat, me + Vector2(-0.15, 0.11) * edge, edge * 0.86)
	else:
		sprite(9 - seat, other, edge * 0.91)
		sprite(8 + seat, me, edge)
	var box := Rect2(me - Vector2.ONE * edge * 0.5, Vector2.ONE * edge)
	draw_rect(box, Color("#942f1b"), false, 3)
	draw_rect(box.grow(-2), GOLD, false, 1)
