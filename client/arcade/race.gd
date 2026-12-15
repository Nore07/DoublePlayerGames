extends "res://arcade/playfield.gd"

const COLORS := [Color("#ff4a4a"), Color("#48baff")]
const ROW := 40.0
const CAR_Y := 329.0
var steering: Array[Button] = []
var last: Dictionary = {}


func setup() -> void:
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	var line := row(34)
	for i in 2:
		var pad := button(line, "←  左移" if i == 0 else "右移  →", false, 80)
		pad.add_theme_font_size_override("font_size", 24)
		pad.pressed.connect(_change.bind(i))
		steering.append(pad)


func _choice() -> int:
	return int(g.pending) if g.pending != null else int(g.lanes[seat])


func _change(i: int) -> void:
	if not active or g.is_empty() or steering[i].disabled:
		return
	played.emit({"direction": "left" if i == 0 else "right"})
	cue.emit(2)


func update_play(old: Dictionary) -> void:
	if not active:
		last = {}
	elif not old.is_empty() and old.ticks != g.ticks:
		last = old
		if g.events[seat] != "":
			cue.emit(6 if g.events[seat] == "boost" else 0)
	steering[0].disabled = not active or _choice() == 0
	steering[1].disabled = not active or _choice() == 2
	var status := "还剩 %d 格" % (g.goal - g.scores[seat])
	if g.cooldown[seat] > 0:
		status = "撞到路障 · 减速中"
	elif g.boost[seat] > 0:
		status = "冲刺中 · 还剩 %d 格" % (g.goal - g.scores[seat])
	message.emit(("你是红车" if seat == 0 else "你是蓝车") + " · " + status, "按一次移一格 · 避开路障，收集闪电")


func tick(ms: int) -> void:
	super.tick(ms)
	queue_redraw()


func _lane(index: int) -> float:
	return 102.0 + index * 98


func _car(pos: Vector2, who: int, boost: bool, own: bool) -> void:
	var car_color: Color = COLORS[who]
	var trim := CREAM if own else Color("#bdb7c4")
	var p := pos.floor()
	draw_rect(Rect2(p + Vector2(-17, -21), Vector2(36, 50)), Color(0, 0, 0, 0.35))
	for dx in [-18, 10]:
		for dy in [-17, 8]:
			draw_rect(Rect2(p + Vector2(dx, dy), Vector2(8, 14)), Color("#11152d"))
		if boost:
			var plume := 9 + posmod(elapsed / 18 + dx, 12)
			draw_rect(Rect2(p + Vector2(dx+3, 22), Vector2(6, plume)), Color("#53f8ff"))
			draw_rect(Rect2(p + Vector2(dx+5, 22), Vector2(3, 8)), Color.WHITE)
	draw_rect(Rect2(p - Vector2(15, 24), Vector2(30, 49)), INK)
	plate(Rect2(p - Vector2(13, 22), Vector2(26, 45)), car_color, 5)
	draw_rect(Rect2(p - Vector2(3, 22), Vector2(6, 41)), trim)
	draw_rect(Rect2(p - Vector2(11, 12), Vector2(22, 11)), INK)
	draw_rect(Rect2(p - Vector2(9, 10), Vector2(18, 7)), Color("#6ec6e5"))
	draw_rect(Rect2(p + Vector2(-10, 7), Vector2(20, 7)), Color("#273761"))
	for x in [-11, 6]:
		draw_rect(Rect2(p + Vector2(x, -21), Vector2(5, 4)), GOLD)
		draw_rect(Rect2(p + Vector2(x, 16), Vector2(5, 4)), Color("#ffb287"))
	if own:
		draw_rect(Rect2(p - Vector2(20, 26), Vector2(40, 53)), CREAM, false, 2)


func _barrier(p: Vector2) -> void:
	for dx in [-18, 12]:
		draw_rect(Rect2(p + Vector2(dx, -10), Vector2(6, 25)), INK)
		draw_rect(Rect2(p + Vector2(dx-3, 10), Vector2(12, 6)), Color("#14162b"))
	draw_rect(Rect2(p - Vector2(29, 14), Vector2(58, 21)), INK)
	draw_rect(Rect2(p - Vector2(26, 11), Vector2(52, 15)), Color("#ff673b"))
	for i in 3:
		var x := -19 + i*17
		draw_line(p + Vector2(x + 6, -10), p + Vector2(x-2, 3), CREAM, 7)


func _bolt(p: Vector2) -> void:
	draw_circle(p, 19, Color("#204769"))
	draw_circle(p, 16, Color("#1e90b7"))
	for i in 9:
		draw_rect(Rect2(p + Vector2(-i, i-12), Vector2(9, 2)), Color("#fff88e"))
	draw_rect(Rect2(p - Vector2(9, 3), Vector2(18, 5)), GOLD)
	for i in 11:
		draw_rect(Rect2(p + Vector2(-i*0.55, i+2), Vector2(9-i*0.72, 2)), GOLD)


func paint() -> void:
	var delta := 0.0
	var t := clampf(elapsed / float(g.tick_ms), 0.0, 1.0)
	if not last.is_empty():
		delta = (g.scores[seat] - last.scores[seat]) * (1.0-t)
	var distance := float(g.scores[seat])-delta
	draw_rect(Rect2(0, 0, 400, 400), Color("#337652"))
	draw_rect(Rect2(48, 0, 304, 400), Color("#343c51"))
	var scroll := roundi(distance * ROW)
	for i in 20:
		var y := posmod(i*20 + scroll, 400)
		for x in [43, 347]:
			draw_rect(Rect2(x, y, 10, min(20, 400-y)), Color("#ff6952") if i % 2 else CREAM)
		if i % 2 == 0:
			for x in [150, 248]:
				draw_rect(Rect2(x, y, 4, min(20, 400-y)), Color("#b7c6ce"))
	for i in 8:
		var y := float(posmod(i*50 + scroll, 400))
		if y > 15 and y < 384:
			for x in [13, 387]:
				draw_rect(Rect2(x-7, y-11, 14, 25), Color("#186142"))
				draw_rect(Rect2(x-7, y-11, 14, 19), Color("#58b34c"))
	for who in 2:
		var x := 32 if who == 0 else 363
		var y := 375 - (float(g.scores[who])/float(g.goal))*350
		draw_rect(Rect2(x, 25, 5, 350), INK)
		draw_rect(Rect2(x-4, y-6, 13, 12), COLORS[who])
		draw_rect(Rect2(x-4, y-7, 13, 3), CREAM)
	var finish := CAR_Y - (float(g.goal)-distance) * ROW
	if finish > -12:
		for x in 24:
			for y in 2:
				draw_rect(Rect2(56+12*x, finish+12*y, 12, 12), INK if (x+y) % 2 else CREAM)
	for i in g.road.size():
		var y: float = CAR_Y - (i+1+delta) * ROW
		if y < 16:
			continue
		var item: Array = g.road[i]
		if item[0] >= 0:
			_barrier(Vector2(_lane(int(item[0])), y))
		if item[1] >= 0:
			_bolt(Vector2(_lane(int(item[1])), y))
	var other := 1-seat
	var gap := float(g.scores[other]-g.scores[seat])
	var sharing: bool = g.lanes[other] == g.lanes[seat] and absf(gap) < 1.5
	for who in [other, seat]:
		var y := CAR_Y - (gap * ROW if who == other else 0.0)
		if y < 31 or y > 349:
			continue
		var x := _lane(int(g.lanes[who]))
		if not last.is_empty():
			x = lerpf(_lane(int(last.lanes[who])), x, minf(1.0, t * 3))
		if sharing:
			x += -22 if who == seat else 22
		if g.cooldown[who]:
			x += sin(elapsed * 0.06) * 3
		_car(Vector2(x, y), who, g.boost[who] > 0, who == seat)
	var arrow := _lane(_choice())
	draw_colored_polygon(PackedVector2Array([Vector2(arrow, 362), Vector2(arrow-12, 378), Vector2(arrow+12, 378)]), GOLD)
