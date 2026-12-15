extends "res://arcade/playfield.gd"

const PALETTE := [Color("#56e4b6"), Color("#ff9b6e")]
const PITCH := 110.0
var start := Vector2.ZERO
var down := false
var hover := -1
var sending := false
var gained := PackedInt32Array()


func update_play(old: Dictionary) -> void:
	gained = PackedInt32Array(g.gained)
	down = false
	sending = false
	hover = -1
	if not old.is_empty() and old.step != g.step:
		cue.emit(5 if g.gained.size() else 2)
	var who := "你的回合" if int(g.turn) == seat else "好友的回合"
	if not g.gained.is_empty():
		who = ("你" if int(g.turn) == seat else "好友") + "围了 %d 格 · 继续连" % g.gained.size()
	message.emit(who + (" · 你是青色" if seat == 0 else " · 你是橙色"), "点虚线或拖动连点 · 围格加分并继续")


func _dot(i: int) -> Vector2:
	return Vector2(35 + PITCH * (i % 4), 35 + PITCH * (i / 4))


func _first(i: int) -> int:
	return (i / 3) * 4 + i % 3 if i < 12 else i-12


func _end(i: int) -> int:
	return _first(i) + (1 if i < 12 else 4)


func _center(i: int) -> Vector2:
	return (_dot(_first(i)) + _dot(_end(i))) / 2.0


func _target(p: Vector2) -> int:
	var best := 34.0
	var found := -1
	for i in 24:
		if int(g.edges[i]) != -1:
			continue
		var a := _dot(_first(i))
		var b := _dot(_end(i))
		var dist := p.distance_to(_center(i))
		if start.distance_to(p) > 45:
			dist = minf(maxf(start.distance_to(a), p.distance_to(b)), maxf(start.distance_to(b), p.distance_to(a)))
		if dist < best:
			best = dist
			found = i
	return found


func _gui_input(event: InputEvent) -> void:
	if not active or sending or g.is_empty() or int(g.turn) != seat:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := local_point(event.position)
		if event.pressed:
			down = true
			start = p
			hover = _target(p)
		elif down:
			down = false
			var chosen := _target(p)
			hover = -1
			if chosen >= 0:
				sending = true
				played.emit({"edge": chosen})
		queue_redraw()
		accept_event()
	elif down and event is InputEventMouseMotion:
		hover = _target(local_point(event.position))
		queue_redraw()


func paint() -> void:
	plate(Rect2(1, 1, 398, 398), Color("#427465"), 8)
	draw_rect(Rect2(9, 9, 382, 374), Color("#172e35"))
	for k in 9:
		var owner := int(g.owners[k])
		var center := _dot(k / 3 * 4 + k % 3) + Vector2(55, 55)
		var cell := Rect2(center - Vector2(48, 48), Vector2(96, 96))
		if owner >= 0:
			var hue: Color = PALETTE[owner]
			plate(cell, hue.darkened(0.58))
			if k in gained:
				draw_rect(cell.grow(-5), GOLD, false, 3)
			caption("我" if owner == seat else "友", center, 30, hue, 60)
		else:
			draw_rect(cell, Color("#1b3c3c") if k % 2 else Color("#20433f"))
	for i in 24:
		var a := _dot(_first(i))
		var b := _dot(_end(i))
		var owner := int(g.edges[i])
		if owner >= 0 or i == hover:
			var color: Color = PALETTE[owner] if owner >= 0 else GOLD
			draw_line(a, b, color, 13)
			if i == int(g.last):
				draw_line(a.lerp(b, 0.25), a.lerp(b, 0.75), CREAM, 4)
		else:
			for j in 5:
				var t := (j+1.0)/6
				draw_line(a.lerp(b,t-0.046), a.lerp(b,t+0.046), Color("#699283"), 5)
	for i in 16:
		var p := _dot(i)
		draw_rect(Rect2(p - Vector2(13, 13), Vector2(26, 26)), INK)
		plate(Rect2(p - Vector2(10, 10), Vector2(20, 21)), CREAM, 4)
