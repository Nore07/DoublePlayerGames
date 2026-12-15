extends "res://arcade/playfield.gd"
# Both games have a private lock-in followed by a public reveal.

const LANES := ["左", "中", "右"]
var pads: Array[Button] = []
var hands: Array[PackedInt32Array] = []
var sending := false


func setup() -> void:
	var line := row()
	for i in (3 if key == "penalty" else 7):
		if i == 4:
			line = row()
		var label := str(i + 1) if key == "auction" else str(LANES[i])
		var pad := button(line, label, false, 68)
		pad.add_theme_font_size_override("font_size", 24)
		pad.pressed.connect(_choose.bind(i))
		pads.append(pad)


func _choose(index: int) -> void:
	if not active or sending or g.phase != "play" or g.locked[seat]:
		return
	sending = true
	cue.emit(2)
	played.emit({"lane": index} if key == "penalty" else {"bid": index + 1})


func update_play(old: Dictionary) -> void:
	var reveal: bool = g.phase == "reveal"
	if key == "auction":
		hands = [PackedInt32Array(g.hands[0]), PackedInt32Array(g.hands[1])]
	if old.get("step") != g.step or not active or g.locked[seat]:
		sending = false
	if reveal and old.get("step") != g.step:
		cue.emit(5 if not old.is_empty() and g.scores[seat] > old.scores[seat] else 1)
	for i in pads.size():
		var spent: bool = key == "auction" and i + 1 not in hands[seat]
		var chosen: bool = g.mine != null and int(g.mine) == (i + 1 if key == "auction" else i)
		pads[i].disabled = not active or reveal or g.locked[seat] or spent
		pads[i].text = str(LANES[i]) if key == "penalty" else ("–" if spent and not chosen else str(i + 1))
		pads[i].theme_type_variation = &"ActiveTab" if chosen else &"ArcadeTab"
		pads[i].add_theme_color_override("font_disabled_color", GOLD if chosen else Color("#87a490"))
	var status := ""
	var tip := ""
	if key == "auction":
		tip = "点手牌出价 · 同价作废 · 超时出最小牌"
		status = "第 %d / 7 轮 · 秘密出价" % g.number
		if reveal:
			var mine := int(g.answers[seat])
			var other := int(g.answers[1 - seat])
			status = "同价 · 宝藏流拍" if mine == other else ("你" if mine > other else "好友") + "赢得 %d 分" % g.value
	else:
		tip = "选择射门方向" if int(g.kicker) == seat else "预判射门，选择扑救方向"
		status = "第 %d / 6 球 · %s" % [g.number, "你射门" if int(g.kicker) == seat else "你守门"]
		if reveal:
			var shot: Variant = g.answers[int(g.kicker)]
			status = "射门超时" if shot == null else ("扑住了！" if shot == g.answers[1-int(g.kicker)] else "球进了！")
			tip = "双方交换攻守" if int(g.number) < 6 else "比赛结束"
	if not reveal and g.locked[seat]:
		status = "已锁定 · 等待好友"
	elif not reveal and g.locked[1 - seat]:
		status += " · 好友已选"
	message.emit(status, tip)


func tick(ms: int) -> void:
	super.tick(ms)
	if key == "penalty" and g.phase == "reveal":
		queue_redraw()


func paint() -> void:
	if key == "auction":
		_auction()
	else:
		_pitch()


func _auction() -> void:
	var showing: bool = g.phase == "reveal"
	var ink := Color("#311f37")
	plate(Rect2(6, 0, 388, 72), Color("#264f4a"))
	caption("好友", Vector2(41, 34), 18, SKY, 60)
	for i in 7:
		var on_hand: bool = i + 1 in hands[1 - seat]
		var center := Vector2(92 + 44 * i, 34)
		plate(Rect2(center - Vector2(19, 23), Vector2(38, 48)), SKY if on_hand else DEEP)
		caption(str(i + 1) if on_hand else "–", center, 22, INK if on_hand else Color("#718677"), 34)
	plate(Rect2(5, 91, 390, 193), ink)
	for i in 3:
		var line_color := [Color("#faac4e"), Color("#864152"), Color("#533045")]
		draw_rect(Rect2(13 + i * 4, 99 + i * 4, 374 - 8 * i, 172 - 8 * i), line_color[i], false, 2)
	var token := Catalog.icon("auction")
	draw_texture_rect(token, Rect2(154, 123, 92, 92), false)
	caption("%d 分" % g.value, Vector2(200, 234), 24, GOLD, 120)
	for i in 2:
		var who := seat if i == 0 else 1 - seat
		var center := Vector2(76 + 248 * i, 175)
		var value: Variant = g.answers[who] if showing else (g.mine if i == 0 else null)
		var face := "?" if value == null else str(int(value))
		plate(Rect2(center - Vector2(34, 45), Vector2(68, 90)), CREAM if value != null else Color("#53548d"))
		caption(face, center, 34, ink if value != null else SKY, 64)
		caption(("我" if i == 0 else "好友") if showing or not g.locked[who] else "已锁定", center + Vector2(0, 63), 17, CREAM, 86)
	caption("宝藏记录", Vector2(200, 308), 17, GREEN)
	for i in 7:
		var pos := Vector2(32 + 56 * i, 360)
		var done: bool = i < g.history.size()
		var color := DEEP
		var title := "?"
		var owner := "待拍"
		if done:
			var item: Array = g.history[i]
			title = str(int(item[0]))
			var mine: bool = item[seat+1] > item[2-seat]
			owner = "流拍" if item[1] == item[2] else ("我" if mine else "好友")
			color = Color("#4a625f") if item[1] == item[2] else (Color("#337649") if mine else Color("#87524a"))
		plate(Rect2(pos - Vector2(24, 30), Vector2(48, 65)), color)
		caption(title, pos - Vector2(0, 13), 20, GOLD, 46)
		caption(owner, pos + Vector2(0, 13), 15, CREAM, 46)


func _pitch() -> void:
	var net := Color("#dae9db")
	var dark := Color("#102f3c")
	for i in 8:
		draw_rect(Rect2(0, 50 * i, 400, 50), Color("#368751") if i % 2 else Color("#2e794a"))
	for i in 28:
		var x := i * 15
		draw_rect(Rect2(x, 0, 13, 61), dark)
		for j in 3:
			draw_rect(Rect2(x + j * 2, 7 + j * 14, 7, 7), [GOLD, SKY, CORAL, CREAM][(i + j * 3) % 4])
	draw_rect(Rect2(21, 54, 358, 152), Color("#1f4f43"))
	for i in 21:
		draw_line(Vector2(21 + i * 18, 54), Vector2(21 + i * 18, 206), Color("#648e77"), 2)
	for i in 9:
		draw_line(Vector2(21, 56 + i * 18), Vector2(379, 56 + i * 18), Color("#648e77"), 2)
	draw_polyline(PackedVector2Array([Vector2(21, 213), Vector2(21, 54), Vector2(379, 54), Vector2(379, 213)]), net, 9)
	draw_line(Vector2(0, 212), Vector2(400, 212), net, 5)
	draw_line(Vector2(0, 284), Vector2(400, 284), net, 4)
	draw_arc(Vector2(200, 275), 102, 0.1, PI-0.1, 36, net, 4)
	var shooter := int(g.kicker)
	var ball := Vector2(200, 324)
	var keeper := Vector2(200, 164)
	var progress := clampf(elapsed / 600.0, 0, 1)
	if g.phase == "reveal":
		var save: Variant = g.answers[1-shooter]
		var shot: Variant = g.answers[shooter]
		if save != null:
			keeper = keeper.lerp(Vector2(80 + 120 * int(save), 142), minf(1, progress * 1.3))
		else:
			keeper.y += 42
		if shot != null:
			ball = ball.lerp(Vector2(80 + 120 * int(shot), 136 if shot == save else 90), progress)
			ball.y -= sin(progress * PI) * 36
	else:
		for i in 3:
			var target := Vector2(80 + i * 120, 98)
			draw_circle(target, 22, GOLD if g.mine == i else dark)
			caption(LANES[i], target, 20, INK if g.mine == i else CREAM, 42)
	draw_ellipse_shadow(keeper + Vector2(0, 43))
	sprite(8 + 1 - shooter, keeper, 85)
	for side in [-1, 1]:
		plate(Rect2(keeper + Vector2(42 * side - 10, -14), Vector2(20, 24)), GOLD)
	draw_ellipse_shadow(ball + Vector2(0, 21))
	draw_circle(ball, 25, dark)
	draw_circle(ball, 22, Color.WHITE)
	draw_circle(ball, 8, dark)
	for i in 5:
		var dir := Vector2.UP.rotated(i * TAU / 5)
		draw_circle(ball + dir * 18, 5, dark)
		draw_line(ball, ball + dir * 18, dark, 2)


func draw_ellipse_shadow(pos: Vector2) -> void:
	draw_rect(Rect2(pos - Vector2(26, 3), Vector2(52, 8)), Color("#195c41"))
