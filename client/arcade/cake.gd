extends "res://arcade/playfield.gd"

var sending := false
var pressed_index := -1
var eaten: Array[PackedInt32Array] = []


func surface() -> Rect2:
	return fitted_surface(474)


func _allowed() -> bool:
	if not active or sending or g.is_empty():
		return false
	return (g.phase == "hide" and g.mine == null) or (g.phase == "pick" and int(g.turn) == seat)


func _center(index: int) -> Vector2:
	return Vector2(76 + 124 * (index % 3), 101 + 112 * (index / 3))


func _index(point: Vector2) -> int:
	for i in int(g.count):
		if _center(i).distance_to(point) < 50:
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	if not _allowed() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var index := _index(local_point(event.position))
	if event.pressed:
		pressed_index = index if index not in eaten[seat] else -1
	else:
		if pressed_index == index and index >= 0 and index not in eaten[seat]:
			sending = true
			played.emit({"index": index})
		pressed_index = -1
	queue_redraw()
	accept_event()


func update_play(old: Dictionary) -> void:
	eaten = [PackedInt32Array(g.eaten[0]), PackedInt32Array(g.eaten[1])]
	if not active or g.step != old.get("step") or g.mine != old.get("mine"):
		pressed_index = -1
		sending = false
	var mine := int(g.turn) == seat
	var hint := ""
	if g.phase == "hide":
		hint = "点一块蛋糕藏好芥末" if g.mine == null else "已锁定 %d 号 · 等待好友" % (int(g.mine) + 1)
	elif g.phase == "taste":
		var spicy := bool(g.hit[int(g.turn)])
		hint = ("你" if mine else "好友") + ("吃到了芥末！" if spicy else "吃得很开心！")
		if not old.is_empty() and old.step != g.step:
			cue.emit(0 if spicy else 4)
	else:
		hint = "挑一块好友的蛋糕" if mine else "好友正在挑你的蛋糕"
		if mine and g.hit[1 - seat]:
			hint = "好友已中招 · 你还要吃一块"
	message.emit(hint, "每人各吃一块再判 · 同轮吃到芥末算平局")


func tick(ms: int) -> void:
	super.tick(ms)
	if g.phase == "taste":
		queue_redraw()


func _wasabi(p: Vector2, unit: float) -> void:
	var green := Color("#96e344")
	for i in 4:
		var width := float(7 - i * 2)
		var origin := p + Vector2(-width/2 + (1 if i == 3 else 0), -i-0.5) * unit
		draw_rect(Rect2(origin - Vector2.ONE * (unit * 0.35), Vector2(width + 0.7, 1.7) * unit), INK)
		draw_rect(Rect2(origin, Vector2(width, 1) * unit), green if i % 2 else Color("#58ba33"))
	draw_rect(Rect2(p - Vector2(1.7, 1.7)*unit, Vector2.ONE*unit), Color("#e6ff8b"))


func _reaction(p: Vector2, hot: bool) -> void:
	var cheeks := Color("#ff825c") if hot else Color("#ffdb7b")
	var jiggle := floorf(sin(elapsed/31.0) * 3) if hot else -absf(sin(elapsed/146.0)) * 6
	p.y += jiggle
	draw_circle(p, 39, INK)
	draw_circle(p, 35, cheeks)
	for sign_x in [-1, 1]:
		var eye := p + Vector2(sign_x * 15, -9)
		for y in [-1, 1]:
			draw_line(eye + Vector2(6 * sign_x, y * 5), eye - Vector2(4 * sign_x, 0), INK, 5)
		draw_rect(Rect2(p + Vector2(20 * sign_x-5, 0), Vector2(11, 5)), Color("#e25645"))
		if hot:
			for i in 3:
				var bubble := fmod(elapsed / 11.0 + i * 13, 35)
				draw_rect(Rect2(eye + Vector2(sign_x * bubble, 9 + bubble * 0.62), Vector2(7, 8)), SKY)
	if hot:
		draw_circle(p + Vector2(0, 10), 12, INK)
		draw_rect(Rect2(p + Vector2(-6, 13), Vector2(12, 6)), Color("#ff5777"))
		_wasabi(p + Vector2(0, 34), 5)
	else:
		draw_polyline(PackedVector2Array([p + Vector2(-10, 4), p + Vector2(-5, 11), p + Vector2(5, 11), p + Vector2(10, 4)]), INK, 4)


func paint() -> void:
	var hiding: bool = g.phase == "hide"
	var eater := int(g.turn)
	var own_tray := hiding or eater != seat
	var finished := g.has("secrets")
	var checking: int = (seat if finished else eater)
	if finished:
		own_tray = false
	var wasabi := -1
	if finished:
		wasabi = int(g.secrets[1-seat])
	elif own_tray and g.mine != null:
		wasabi = int(g.mine)
	var top := "我的蛋糕" if own_tray else "好友的蛋糕"
	plate(Rect2(0, 3, 400, 392), Color("#aa5746"), 7)
	draw_rect(Rect2(7, 9, 386, 375), Color("#f5b698"))
	for y in 12:
		for x in 12:
			if (x + y) % 2 == 0:
				draw_rect(Rect2(8 + x*32, 10 + y*31, 32, 31), Color("#ffd2a0"))
	plate(Rect2(105, 12, 190, 34), Color("#7b3451"), 3)
	caption(top, Vector2(200, 28), 19)
	for i in int(g.count):
		var p := _center(i)
		var chosen: bool = i in eaten[checking]
		var last: bool = not finished and g.phase == "taste" and i == int(g.eaten[eater].back())
		draw_circle(p + Vector2(0, 4), 50, Color("#bd795c"))
		draw_circle(p, 49, GOLD if i == pressed_index else Color("#ffe8da"))
		draw_circle(p, 42, Color("#ffd1c4"))
		draw_circle(p, 38, Color("#fff4dd"))
		if last:
			_reaction(p, bool(g.hit[eater]))
		elif not chosen:
			stamp("cake", p + Vector2(0, 2 if i == pressed_index else -4), 99)
		else:
			for n in 5:
				draw_rect(Rect2(p + Vector2(-20 + n*9, -9 + ((n * 7) % 21)), Vector2(5, 5)), Color("#c66b36"))
		if i == wasabi and not last:
			_wasabi(p + Vector2(0, 11 if chosen else 26), 8)
		if hiding and wasabi >= 0 and i != wasabi:
			draw_circle(p, 50, Color(0.27, 0.12, 0.17, 0.36))
		draw_rect(Rect2(p + Vector2(-13, 30), Vector2(26, 23)), Color("#7e3850"))
		caption(str(i+1), p + Vector2(0, 41), 16, CREAM, 25)
	if hiding:
		caption("只有你能看到自己藏的芥末", Vector2(200, 421), 19, GREEN)
		caption("超时会随机选一块" if wasabi < 0 else "好友选好后开始偷吃", Vector2(200, 452), 16)
	else:
		for who in 2:
			var p := Vector2(100 if who == seat else 300, 434)
			plate(Rect2(p - Vector2(95, 30), Vector2(190, 70)), DEEP)
			caption("我" if who == seat else "好友", p - Vector2(0, 12), 16, GREEN if who == seat else SKY)
			if g.hit[who]:
				_wasabi(p + Vector2(-53, 24), 4)
				caption("吃到芥末", p + Vector2(15, 15), 18, CORAL, 125)
			else:
				caption("安全 %d 块" % g.scores[who], p + Vector2(0, 15), 18, CREAM, 170)
