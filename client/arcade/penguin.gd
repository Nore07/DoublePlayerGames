extends "res://arcade/playfield.gd"

const CENTER := Vector2(200, 200)
const SEA := Color("#195578")
const ICE := Color("#c4f2ef")
const SCARVES := [Color("#f45343"), Color("#3c57bc")]
var start := Vector2.ZERO
var aim := Vector2.ZERO
var dragging := false
var sent := false
var stay: Button
var splash := false


func setup() -> void:
	stay = button(row(), "原地不动")
	stay.pressed.connect(_lock.bind(Vector2.ZERO))


func _lock(value: Vector2) -> void:
	if not active or sent or g.phase != "play" or g.locked[seat]:
		return
	aim = value
	sent = true
	stay.disabled = true
	cue.emit(2)
	played.emit({"dx": roundi(value.x), "dy": roundi(value.y)})


func update_play(old: Dictionary) -> void:
	if not active or g.step != old.get("step"):
		dragging = false
		aim = Vector2.ZERO
		sent = false
		splash = false
		if g.phase == "replay":
			cue.emit(4)
	if g.has("aim"):
		aim = Vector2(g.aim[0], g.aim[1])
	stay.disabled = not active or g.phase != "play" or g.locked[seat] or sent
	stay.text = "原地不动"
	var tip := "沿想去的方向拖动，松手锁定 · 越远越用力"
	var title := "第 %d / 7 轮 · 你是%s围巾" % [g.number, "红" if seat == 0 else "蓝"]
	if g.phase == "replay":
		title = "一起滑行！"
		tip = "中心点滑出浮冰就会落水"
		stay.text = "滑行中"
	elif g.locked[seat]:
		title = "已锁定 · 等待好友"
		stay.text = "已选原地不动" if aim.is_zero_approx() else "已选力度 %d%%" % roundi(aim.length() / 10)
	elif g.locked[1 - seat]:
		tip = "好友已锁定 · 拖动确定方向和力度"
	message.emit(title, tip)


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or sent or g.phase != "play" or g.locked[seat]:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var pos := local_point(event.position)
		if event.pressed:
			dragging = true
			start = pos
			aim = Vector2.ZERO
		elif dragging:
			dragging = false
			_aim(pos)
			if aim.length() >= 60:
				_lock(aim)
		accept_event()
	elif event is InputEventMouseMotion and dragging:
		_aim(local_point(event.position))
	queue_redraw()


func _aim(pos: Vector2) -> void:
	aim = ((pos - start) * 6).limit_length(1000)


func tick(ms: int) -> void:
	super.tick(ms)
	if g.phase == "replay":
		var end: int = (g.frames.size() - 1) * int(g.frame_ms)
		if elapsed > end + 300 and not splash:
			splash = true
			var out: bool = g.out[seat] or g.out[1-seat]
			cue.emit(0 if out else 3)
			var result := "一起落水！" if g.out[seat] and g.out[1-seat] else ("你落水了" if g.out[seat] else "好友落水了")
			message.emit(result if out else ("浮冰缩小" if g.number < g.total else "比一比谁更靠近中心"), "中心点滑出浮冰就会落水")
		queue_redraw()


func _penguin(center: Vector2, owner: int) -> void:
	var dark := Color("#192440")
	var p := center.round()
	var hue: Color = SCARVES[owner]
	if splash and g.out[owner]:
		for i in 8:
			var dir := Vector2.UP.rotated(TAU * i / 8)
			draw_rect(Rect2(p + dir * 23, Vector2(5, 7)), ICE)
		p.y += 8
	for sign_x in [-1, 1]:
		draw_rect(Rect2(p + Vector2(14 * sign_x - 7, 16), Vector2(14, 7)), Color("#f4a840"))
		draw_rect(Rect2(p + Vector2(19 * sign_x - 4, -2), Vector2(8, 15)), dark)
	draw_rect(Rect2(p + Vector2(-18, -14), Vector2(36, 30)), dark)
	draw_rect(Rect2(p + Vector2(-13, -20), Vector2(26, 40)), dark)
	draw_rect(Rect2(p + Vector2(-14, -10), Vector2(28, 23)), Color.WHITE)
	draw_rect(Rect2(p + Vector2(-9, -13), Vector2(18, 29)), Color.WHITE)
	for sign_x in [-1, 1]:
		draw_rect(Rect2(p + Vector2(8 * sign_x - 2, -8), Vector2(4, 6)), dark)
	draw_rect(Rect2(p + Vector2(-5, -2), Vector2(10, 5)), Color("#ffac2b"))
	draw_rect(Rect2(p + Vector2(-18, 5), Vector2(36, 6)), hue)
	draw_rect(Rect2(p + Vector2(7, 7), Vector2(7, 12)), hue)
	if owner == seat:
		var label := Vector2(clampf(p.x, 18, 382), p.y + (38 if p.y < 52 else -38))
		draw_rect(Rect2(label - Vector2(16, 12), Vector2(32, 25)), dark)
		caption("我", label, 17, CREAM, 30)


func paint() -> void:
	draw_rect(Rect2(0, 0, 400, 400), SEA)
	for i in 22:
		var ripple := Vector2(8 + (i * 59) % 352, 8 + (i * 107) % 388)
		draw_rect(Rect2(ripple, Vector2(25, 3)), Color("#3b8eb2"))
		draw_rect(Rect2(ripple + Vector2(18, -4), Vector2(16, 3)), Color("#307d9e"))
	var frames: Array = g.frames
	var time := elapsed / float(g.frame_ms)
	var frame := mini(floori(time), frames.size() - 1)
	var shrink := clampf((elapsed - (frames.size() - 1) * g.frame_ms) / 300.0, 0, 1)
	var radius := lerpf(g.start_radius, g.radius, shrink) * 0.4
	draw_circle(CENTER + Vector2(0, 6), radius, Color("#60abd5"))
	draw_circle(CENTER, radius, Color.WHITE)
	draw_circle(CENTER, radius - 5, ICE)
	if g.phase == "play" and int(g.number) < int(g.total):
		for i in 36:
			draw_arc(CENTER, radius - 18, i * TAU / 36, (i + 0.52) * TAU / 36, 6, Color("#65b5ce"), 3)
	for i in 2:
		draw_line(CENTER - Vector2.RIGHT.rotated(PI * i / 2) * 10, CENTER + Vector2.RIGHT.rotated(PI * i / 2) * 10, Color("#489bb5"), 3)
	for i in 2:
		var p := Vector2(g.positions[i][0], g.positions[i][1])
		if frame >= 0:
			var a: Array = frames[frame]
			var b: Array = frames[mini(frame + 1, frames.size() - 1)]
			p = Vector2(a[i*2], a[i*2+1]).lerp(Vector2(b[i*2], b[i*2+1]), fposmod(time, 1))
		p *= 0.4
		if i == seat and (dragging or g.locked[i]) and g.phase == "play" and not aim.is_zero_approx():
			var dir := aim.normalized()
			var end := p + dir * (30 + aim.length() * 0.095)
			draw_line(p, end, SCARVES[i], 6)
			for s in [-1, 1]:
				draw_line(end, end - dir.rotated(s * 0.55) * 18, SCARVES[i], 6)
		_penguin(p, i)
	if dragging:
		draw_rect(Rect2(50, 378, 300, 14), INK)
		draw_rect(Rect2(53, 381, 294 * aim.length() / 1000, 8), GOLD)
