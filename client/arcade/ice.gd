extends "res://arcade/playfield.gd"

const COLORS := [Color("#dc5741"), Color("#266aa7")]
const RINK := Color("#d4eddf")
var dragging := false
var origin := Vector2.ZERO
var pull := Vector2.ZERO
var shooting := false


func my_turn() -> bool:
	return active and g.phase == "play" and int(g.turn) == seat and not shooting


func update_play(old: Dictionary) -> void:
	if old.get("step") != g.step or not active:
		dragging = false
		shooting = false
		if g.phase == "replay":
			cue.emit(2)
	if g.phase == "replay":
		message.emit("冰球滑行中", "内圈 3 分 · 中圈 2 分 · 外圈 1 分")
	elif g.get("lan",false):
		var role := "轮到你发球" if my_turn() else "等待好友发球"
		message.emit("第 %d / 6 球 · %s" % [g.shot+1,role],"向下拉，松手发球 · 每人三球 · 超时跳过")
	else:
		message.emit("瞄准靶心", "在冰面上向下拉，松手发球 · 单球演示")


func tick(ms: int) -> void:
	super.tick(ms)
	if g.phase == "replay":
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not my_turn():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var p := local_point(event.position)
		if event.pressed:
			if not Rect2(0, 0, SIDE, SIDE).has_point(p):
				return
			dragging = true
			origin = p
			pull = Vector2.ZERO
		elif dragging:
			dragging = false
			_set_pull(p)
			if pull.length() >= 100 and pull.y <= -60:
				shooting = true
				played.emit({"dx": roundi(pull.x), "dy": roundi(pull.y)})
			else:
				message.emit("向下拉得再远一点", "拖得越远，发球力度越大")
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		_set_pull(local_point(event.position))
	queue_redraw()


func _set_pull(p: Vector2) -> void:
	pull = ((origin - p) * 5.0).limit_length(1000)
	pull.x = clampf(pull.x, -850, 850)
	pull.y = minf(pull.y, 0)


func _disc(owner: int, pos: Vector2) -> void:
	draw_circle(pos + Vector2(0, 2), 18, Color("#16344a"))
	draw_circle(pos, 16, COLORS[owner])
	draw_circle(pos, 11, CREAM, false, 2)
	caption("我" if owner == seat else "友", pos, 13, Color.WHITE, 32)


func paint() -> void:
	draw_rect(Rect2(0, 0, 400, 400), RINK)
	draw_rect(Rect2(3, 3, 394, 394), Color("#5da7b7"), false, 6)
	for i in 8:
		draw_line(Vector2(0, 42 + 46 * i), Vector2(400, 42 + 46 * i), Color(0.3, 0.6, 0.7, 0.16), 2)
	var center := Vector2(200, 134)
	draw_circle(center, 114, Color("#7cbed4"))
	draw_circle(center, 76, Color("#ffefd0"))
	draw_circle(center, 36, Color("#f28364"))
	for i in 3:
		var y: int = [36, 80, 134][i]
		caption(str(i + 1), Vector2(200, y), 18, INK)
	draw_line(Vector2(8, 300), Vector2(392, 300), Color("#85bcca"), 3)
	var frames: Array = g.frames
	var time := elapsed / float(g.frame_ms)
	var frame := mini(floori(time), frames.size() - 1)
	for i in g.discs.size():
		var disc: Array = g.discs[i]
		var p := Vector2(disc[1], disc[2])
		if frame >= 0:
			var a: Array = frames[frame]
			var b: Array = frames[mini(frames.size()-1, frame + 1)]
			p = Vector2(a[i * 2], a[i * 2 + 1]).lerp(Vector2(b[i * 2], b[i * 2 + 1]), fposmod(time, 1))
		_disc(int(disc[0]), p * 0.4)
	if g.phase == "play":
		var start := Vector2(g.spawn[0], g.spawn[1]) * 0.4
		var color: Color = COLORS[int(g.turn)]
		draw_circle(start, 25, color, false, 2)
		if dragging:
			var direction := pull.normalized()
			for i in range(1, 15):
				var pos := start + direction * i * 13
				if Rect2(7, 7, 386, 386).has_point(pos):
					draw_circle(pos, 3, color)
			draw_rect(Rect2(38, 384, 324, 7), Color("#96c5c9"))
			draw_rect(Rect2(38, 384, 324 * pull.length() / 1000, 7), color)
			draw_line(origin, origin - pull / 5.0, Color(0.1, 0.2, 0.2, 0.65), 3)
		elif my_turn():
			caption("下拉", Vector2(54, 344), 18, INK, 90)
			caption("↓", Vector2(54, 369), 22, INK, 90)
		_disc(int(g.turn), start)
