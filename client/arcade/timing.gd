extends "res://arcade/playfield.gd"

var pads: Array[Button] = []


func setup() -> void:
	var pad := button(row(24), "抢拍", true, 82)
	pad.add_theme_font_size_override("font_size", 24)
	pad.button_down.connect(_tap_light)
	pads.append(pad)


func update_play(old: Dictionary) -> void:
	var used: bool = g.times[seat] != null
	pads[0].disabled = not active or used or g.phase == "reveal"
	pads[0].text = "抢跑了" if used and g.times[seat] == -1 else ("已按下" if used else "抢拍")
	message.emit("第 %d / 5 轮" % g.number, "绿灯亮起再按 · 每轮只有一次机会")
	if g.phase == "go" and old.get("phase") != "go":
		cue.emit(6)


func _tap_light() -> void:
	if active and g.phase != "reveal" and g.times[seat] == null:
		pads[0].disabled = true
		played.emit({"op": "tap"})


func paint() -> void:
	var ready: bool = g.phase == "go"
	var reveal: bool = g.phase == "reveal"
	var fail: bool = g.times[seat] == -1
	plate(Rect2(112, 12, 176, 257), Color("#39554b"), 9)
	for i in 2:
		var p := Vector2(200, 81 + 116 * i)
		var on := not reveal and (ready == (i == 1))
		var tint := Color("#91f39a") if i else Color("#ff786e")
		draw_circle(p, 57, INK)
		draw_circle(p, 48, tint if on else Color("#234236"))
		if on:
			draw_circle(p - Vector2(14, 15), 12, Color(1, 1, 1, 0.6))
			for sign_x in [-1, 1]:
				for y in [-1, 0, 1]:
					draw_line(p + Vector2(sign_x * 102, y * 26), p + Vector2(sign_x * 136, y * 41), tint, 7)
	var title := "等绿灯" if not ready else "现在按！"
	if fail:
		title = "抢跑了"
	elif g.times[seat] != null:
		title = "%d 毫秒" % int(g.times[seat])
	elif reveal:
		title = "错过了"
	caption(title, Vector2(200, 310), 34, CORAL if fail else (GREEN if ready else GOLD))
	var detail := "过早按下，本轮 0 分"
	if reveal:
		detail = "我 " + _reaction(g.times[seat]) + "     好友 " + _reaction(g.times[1-seat])
	elif g.times[seat] != null:
		detail = "等待本轮结束"
	caption(detail, Vector2(200, 363), 18)


func _reaction(value: Variant) -> String:
	if value == null:
		return "错过"
	return "抢跑" if int(value) < 0 else "%d 毫秒" % int(value)
