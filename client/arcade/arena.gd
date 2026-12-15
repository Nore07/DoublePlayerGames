extends "res://arcade/playfield.gd"

const DIRECTIONS := ["left", "up", "stop", "down", "right"]
const VECTORS := [Vector2.LEFT, Vector2.UP, Vector2.ZERO, Vector2.DOWN, Vector2.RIGHT]
const PAINT := [Color("#39d4df"), Color("#ff9053")]
var pads: Array[Button] = []
var prior: Array = []
var sliding := false
var start := Vector2.ZERO
var walls := PackedInt32Array()


func setup() -> void:
	pads = direction_pad(true)
	for i in pads.size():
		if i == 2:
			pads[i].pressed.connect(_turn.bind(i))
		else:
			pads[i].button_down.connect(_turn.bind(i))


func _turn(i: int) -> void:
	if active and not g.is_empty() and g.phase == "play" and g.pending != DIRECTIONS[i]:
		played.emit({"direction": DIRECTIONS[i]})
		cue.emit(2)


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or g.phase != "play":
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			sliding = true
			start = event.position
		elif sliding:
			_swipe(event.position)
			sliding = false
		accept_event()
	elif event is InputEventMouseMotion and sliding:
		_swipe(event.position)


func _swipe(target: Vector2) -> void:
	var d := target - start
	if d.length() < 18:
		return
	sliding = false
	if absf(d.x) > absf(d.y):
		_turn(0 if d.x < 0 else 4)
	else:
		_turn(1 if d.y < 0 else 3)


func update_play(old: Dictionary) -> void:
	walls = PackedInt32Array(g.walls)
	var playing: bool = active and g.phase == "play"
	if not playing:
		sliding = false
		prior = []
	if not old.is_empty() and old.ticks != g.ticks and old.phase == g.phase and playing:
		prior = old.pos
		if key == "paint" and g.scores[seat] < old.scores[seat]:
			cue.emit(1)
	var selected: String = g.pending if g.pending != null else g.directions[seat]
	for i in 5:
		pads[i].disabled = not playing
		pads[i].theme_type_variation = &"ArcadeStart" if selected == DIRECTIONS[i] else &"ArcadeTab"
	var control := "滑动或按键转向"
	if key == "paint":
		var role := "你是蓝色" if seat == 0 else "你是橙色"
		message.emit(role + (" · 相撞了，换个方向" if g.clash else " · 覆盖好友的颜色"), control + " · 地砖多者胜")
	elif g.phase == "switch":
		message.emit("交换身份 · 准备第二轮", "双方各当一次老鼠，比存活时间")
		if not old.is_empty() and old.phase == "play":
			cue.emit(5)
	else:
		var role := "你是猫 · 去追老鼠" if int(g.cat) == seat else "你是老鼠 · 快逃"
		message.emit("第 %d 轮 · %s" % [g.leg, role], control + " · 猫 %d 步后加速" % (1 + posmod(int(g.ticks)-1, 4)))


func tick(ms: int) -> void:
	super.tick(ms)
	if not prior.is_empty():
		queue_redraw()
		if ms >= 175:
			prior = []


func _cell(index: int) -> Vector2:
	return Vector2(24 + 44 * (index % 9), 24 + 44 * (index / 9))


func _animal(center: Vector2, cat: bool) -> void:
	var fur := Color("#ffb557") if cat else Color("#bdbbe3")
	if cat:
		for dx in [-15, 6]:
			draw_rect(Rect2(center + Vector2(dx, -17), Vector2(10, 13)), INK)
			draw_rect(Rect2(center + Vector2(dx+2, -14), Vector2(6, 10)), CORAL)
	else:
		for dx in [-11, 11]:
			draw_circle(center + Vector2(dx, -8), 8, INK)
			draw_circle(center + Vector2(dx, -8), 6, Color("#fb8dae"))
	var w := 16 if cat else 13
	draw_rect(Rect2(center - Vector2(w+2, 9), Vector2(w*2+4, 23)), INK)
	draw_rect(Rect2(center - Vector2(w, 7), Vector2(w*2, 19)), fur)
	draw_rect(Rect2(center + Vector2(-8, 6), Vector2(16, 6)), CREAM)
	for dx in [-8, 5]:
		draw_rect(Rect2(center + Vector2(dx, -3), Vector2(4, 6)), INK)
		if cat:
			draw_rect(Rect2(center + Vector2(dx, -7), Vector2(4, 3)), Color("#bb5b3f"))
	draw_rect(Rect2(center + Vector2(-3, 3), Vector2(6, 4)), Color("#c33e59"))


func _painter(p: Vector2, who: int) -> void:
	var c: Color = PAINT[who]
	draw_rect(Rect2(p - Vector2(16, 16), Vector2(32, 32)), INK)
	plate(Rect2(p - Vector2(13, 13), Vector2(26, 26)), c)
	draw_rect(Rect2(p - Vector2(11, 7), Vector2(22, 12)), INK)
	for x in [-7, 4]:
		draw_rect(Rect2(p + Vector2(x, -5), Vector2(4, 7)), CREAM)
	var v: Vector2 = VECTORS[DIRECTIONS.find(g.directions[who])]
	if v != Vector2.ZERO:
		var end := p + v * 17
		draw_line(end - v.orthogonal() * 12, end + v.orthogonal() * 12, INK, 9)
		draw_line(end - v.orthogonal() * 10, end + v.orthogonal() * 10, c, 5)


func paint() -> void:
	var chase := key == "chase"
	draw_rect(Rect2(0, 0, 400, 400), INK)
	for cell in 81:
		var p := _cell(cell)
		var box := Rect2(p - Vector2(21, 21), Vector2(42, 42))
		var base := Color("#294b45") if cell % 2 == 0 else Color("#27423b")
		if chase:
			base = Color("#84634b") if cell % 2 == 0 else Color("#735842")
		elif g.tiles[cell] >= 0:
			base = PAINT[int(g.tiles[cell])].darkened(0.21)
		plate(box, base, 3)
		if cell in walls:
			plate(box, Color("#414d63"), 8)
			plate(box.grow(-5), Color("#71828d"), 5)
			draw_rect(Rect2(p - Vector2(11, 11), Vector2(5, 5)), Color("#adbeb7"))
			draw_rect(Rect2(p + Vector2(5, 5), Vector2(5, 5)), Color("#43535b"))
		elif not chase and int(g.tiles[cell]) >= 0:
			if int(g.tiles[cell]) == 0:
				draw_circle(p, 4, Color("#65eef5"))
			else:
				draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), Color("#ffd483"))
		elif chase:
			draw_rect(Rect2(p + Vector2(-13, -5), Vector2(12, 2)), Color("#ab7a57"))
			draw_rect(Rect2(p + Vector2(1, 7), Vector2(14, 2)), Color("#634735"))
	for who in [1-seat, seat]:
		var p := _cell(int(g.pos[who]))
		if not prior.is_empty():
			p = _cell(int(prior[who])).lerp(p, clampf(elapsed / 170.0, 0, 1))
		if who == seat:
			draw_rect(Rect2(p - Vector2(20, 20), Vector2(40, 40)), CREAM, false, 3)
		if chase:
			_animal(p, int(g.cat) == who)
		else:
			_painter(p, who)
		var at_start: bool = int(g.pos[who]) in [37, 43] and g.directions[who] == "stop"
		if g.phase == "play" and at_start and g.ticks > (55 if chase else 115):
			var tag := Vector2(24 if p.x < 200 else 376, 200)
			plate(Rect2(tag - Vector2(16, 16), Vector2(32, 32)), INK)
			caption("我" if who == seat else "友", tag, 19, CREAM, 32)
	if chase and g.phase == "switch":
		plate(Rect2(38, 142, 324, 120), INK)
		caption("抓到了！" if g.caught else "坚持到了最后！", Vector2(200, 172), 25, GOLD)
		caption("老鼠坚持了 %.1f 秒" % (g.scores[1-int(g.cat)] / 10.0), Vector2(200, 207), 20, CREAM)
		caption("接下来你当" + ("老鼠" if int(g.cat) == seat else "猫"), Vector2(200, 237), 18, GREEN)
