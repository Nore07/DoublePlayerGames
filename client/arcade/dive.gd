extends "res://arcade/playfield.gd"

var bank: Button
var further: Button
var sending := false


func setup() -> void:
	var line := row(24)
	bank = button(line, "上浮存入", false, 64)
	further = button(line, "继续下潜", true, 64)
	bank.pressed.connect(_decide.bind("bank"))
	further.pressed.connect(_decide.bind("go"))


func _decide(choice: String) -> void:
	if active and not sending and g.phase == "play" and not g.locked[seat]:
		sending = true
		bank.disabled = true
		further.disabled = true
		played.emit({"choice": choice})
		cue.emit(2)


func update_play(old: Dictionary) -> void:
	if not active or old.get("step") != g.step:
		sending = false
	if not old.is_empty() and g.phase == "reveal" and old.step != g.step:
		cue.emit(0 if g.danger and g.mine == "go" else 5)
	var blocked: bool = not active or sending or g.phase != "play" or g.locked[seat]
	bank.disabled = blocked
	further.disabled = blocked
	bank.text = "上浮存 %d 颗" % g.bag[seat] if g.bag[seat] else "已结束下潜"
	further.text = "下潜 +%d 颗" % g.reward
	var task := "上浮还是再潜一层？"
	if g.phase == "reveal":
		task = "暗流来了！" if g.danger and "go" in g.choices else "这一层风平浪静"
	elif not g.bag[seat]:
		task = "等待好友结束本次下潜"
	elif g.mine != null:
		task = "选择已锁定 · 等待好友"
	message.emit("第 %d / 3 潜 · %s" % [g.number, task], "上浮保住珍珠 · 遇到暗流会丢掉本次所得")


func tick(ms: int) -> void:
	super.tick(ms)
	queue_redraw()


func _diver(p: Vector2, who: int) -> void:
	var suit := GOLD if who == seat else Color("#eb87a1")
	var light := Color("#7dffff")
	for i in 4:
		var rise := fmod(elapsed * 0.042 + 18 * i, 72)
		if p.y - rise > 5:
			draw_arc(p + Vector2(26 + sin(rise * 0.25) * 5, 5 - rise), 2 + i, 0, TAU, 8, light, 1.5)
	for dx in [-1, 1]:
		var f := p + Vector2(dx * 13, 20 + sin(elapsed * 0.01 + dx) * 3)
		draw_rect(Rect2(f - Vector2(6, 4), Vector2(12, 9)), INK)
		draw_rect(Rect2(f - Vector2(4, 3), Vector2(9, 7)), suit)
	draw_circle(p, 24, Color("#172041"))
	draw_circle(p, 21, suit)
	draw_rect(Rect2(p + Vector2(-20, -6), Vector2(40, 16)), INK)
	draw_rect(Rect2(p + Vector2(-16, -4), Vector2(32, 11)), SKY)
	draw_rect(Rect2(p + Vector2(-14, -3), Vector2(9, 4)), CREAM)
	for dx in [-8, 8]:
		draw_rect(Rect2(p + Vector2(dx-2, 0), Vector2(4, 6)), INK)
	draw_rect(Rect2(p + Vector2(-8, 11), Vector2(16, 6)), INK)


func _status(i: int) -> String:
	if g.phase == "reveal" and g.choices[i] != null:
		if g.banked[i] > 0:
			return "存入 +%d" % g.banked[i]
		if g.danger:
			return "暗流卷走"
	if not g.bag[i]:
		return "已离场"
	if g.phase == "play" and g.locked[i]:
		return "已选好"
	return "携带 %d 颗" % g.bag[i]


func paint() -> void:
	var reveal: bool = g.phase == "reveal"
	var wave: bool = reveal and g.danger and "go" in g.choices
	var colors := ["#68e2eb", "#239cbe", "#1879ac", "#205397", "#263772", "#20274c"]
	for i in 6:
		draw_rect(Rect2(0, i * 53, 400, 54), Color(colors[i]))
	for i in 10:
		var x := i * 40
		var y := 44 + roundi(4 * sin(i * 0.9 + elapsed / 210.0))
		draw_rect(Rect2(x, y, 40, 10), Color("#b1f5e8"))
	for i in 13:
		var x := posmod(i*73 + elapsed / 26, 366) + 12
		var y := 77 + i * 17
		draw_rect(Rect2(x, y, 22, 4 if wave else 2), Color("#b6eeff") if wave else Color(1, 1, 1, 0.13))
		if wave:
			draw_rect(Rect2(x-7, y+4, 16, 4), SKY)
	for i in 4:
		var y := 126 + 48 * i
		draw_rect(Rect2(169, y-14, 62, 28), Color("#102846"))
		caption("+%d" % [3, 4, 6, 9][i], Vector2(200, y), 17, GOLD if i == int(g.depth) else SKY, 55)
		if i == int(g.depth):
			draw_rect(Rect2(169, y-14, 62, 28), GOLD, false, 2)
	stamp("dive", Vector2(202, 298), 51)
	var t := clampf(elapsed / 580.0, 0.0, 1.0)
	for i in 2:
		var own := i == seat
		var x := 85 if own else 315
		var y := 78 + 48 * int(g.depth)
		var dest := float(y)
		if reveal and g.choices[i] != null:
			dest = 32.0 if g.banked[i] else float(y + 48)
			if wave and g.choices[i] == "go":
				dest = 287.0
		elif not g.bag[i]:
			y = 32
			dest = 32.0
		var p := Vector2(x, lerpf(y, dest, t) + sin(elapsed / 290.0 + i) * 3)
		_diver(p, i)
		plate(Rect2(x-82, 321, 164, 74), DEEP)
		caption("我" if own else "好友", Vector2(x, 340), 17, GOLD if own else SKY, 160)
		caption(_status(i), Vector2(x, 369), 20, CREAM, 160)
	draw_rect(Rect2(118, 4, 164, 33), Color("#123853"))
	caption("暗流概率 %d%%" % g.risk, Vector2(200, 20), 18, CORAL if g.risk >= 45 else CREAM, 160)
