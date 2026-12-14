extends "res://arcade/playfield.gd"

var pads: Array[Button] = []
var local_hold := -1
var released := false
var launched := -1
var last_note := -1
var pulse_until := 0
var verdict := ""
var last_lane := -1


func setup() -> void:
	var keys := row()
	if key == "rhythm":
		for lane in 2:
			var pad := button(keys, "左拍" if lane == 0 else "右拍", lane == 1, 84)
			pad.add_theme_font_size_override("font_size", 24)
			pad.button_down.connect(_hit.bind(lane))
			pads.append(pad)
	else:
		var pad := button(keys, "按住蓄力" if key == "jump" else "抢拍", true, 82)
		pad.add_theme_font_size_override("font_size", 24)
		if key == "jump":
			pad.button_down.connect(_hold)
			pad.button_up.connect(_release)
		else:
			pad.button_down.connect(_tap_light)
		pads.append(pad)


func update_play(old: Dictionary) -> void:
	for pad in pads:
		pad.disabled = not active
	match key:
		"light":
			var used: bool = g.times[seat] != null
			pads[0].disabled = not active or used or g.phase == "reveal"
			pads[0].text = "抢跑了" if used and g.times[seat] == -1 else ("已按下" if used else "抢拍")
			var test := "第 %d / 5 轮 · 抢拍灯" % g.number if g.get("lan",false) else "反应速度测试"
			if g.get("lan",false) and g.phase == "reveal":
				pads[0].text = "本轮结束"
			message.emit(test, "绿灯亮起再按 · 每轮只有一次机会")
			if g.phase == "go" and old.get("phase") != "go":
				cue.emit(6)
		"jump":
			if not active:
				local_hold = -1
				released = false
			if not old.is_empty() and old.jumps.size() < g.jumps.size():
				launched = elapsed
				released = false
				local_hold = -1
				cue.emit(5 if int(g.jumps.back()[2]) > 0 else 0)
			var done: bool = g.jumps.size() == g.total
			pads[0].disabled = not active or done or released or launched >= 0
			pads[0].text = "全部跳完" if done else ("松手起跳" if g.held != null or local_hold >= 0 else "按住蓄力")
			var tip := "按住蓄力，瞄准金色中心"
			if g.get("lan",false):
				tip = "已跳完 · 等待好友" if done else "第 %d / 6 跳 · 按住蓄力，松手起跳" % (g.jumps.size()+1)
			message.emit(tip, "金色 +2 分 · 绿色 +1 分 · 落空不得分")
		"rhythm":
			message.emit("音符碰到金线时，按下对应的键", "共 %d 拍 · 踩准 +2 分 · 擦边 +1 分" % g.notes.size())
			if old.is_empty():
				for i in g.notes.size():
					if int(g.notes[i][0]) < elapsed - 100:
						last_note = i
			else:
				for i in g.hits.size():
					if g.hits[i] != old.hits[i]:
						verdict = ["错拍", "不错 +1", "完美 +2"][int(g.hits[i])]
						pulse_until = elapsed + 360
						break


func _hit(lane: int) -> void:
	if not active:
		return
	last_lane = lane
	var index := roundi((elapsed - 1800.0) / 600)
	if index < 0 or index >= g.notes.size() or absf(elapsed - g.notes[index][0]) > 270 or g.hits[index] >= 0:
		verdict = "看准金线"
		pulse_until = elapsed + 220
		return
	cue.emit(3 + lane * 2)
	played.emit({"lane": lane})


func _hold() -> void:
	if not active or released or local_hold >= 0 or launched >= 0:
		return
	local_hold = elapsed if g.held == null else int(g.held)
	if g.held == null:
		played.emit({"op": "hold"})
	pads[0].text = "松手起跳"


func _release() -> void:
	if not active or released or local_hold < 0:
		return
	released = true
	local_hold = -1
	played.emit({"op": "release"})


func _tap_light() -> void:
	if active and g.phase != "reveal" and g.times[seat] == null:
		pads[0].disabled = true
		played.emit({"op": "tap"})


func tick(ms: int) -> void:
	super.tick(ms)
	if key == "rhythm":
		if last_note + 1 < g.notes.size() and elapsed >= int(g.notes[last_note+1][0]):
			last_note += 1
			cue.emit(1 if last_note % 4 == 0 else 0)
		queue_redraw()
	elif key == "jump":
		if launched >= 0 and ms - launched > 560:
			launched = -1
			pads[0].disabled = not active or g.jumps.size() >= g.total
		queue_redraw()


func paint() -> void:
	match key:
		"light": _light()
		"jump": _jump()
		"rhythm": _rhythm()


func _light() -> void:
	var ready: bool = g.phase == "go"
	var fail: bool = g.times[seat] == -1
	plate(Rect2(112, 12, 176, 257), Color("#39554b"), 9)
	for i in 2:
		var p := Vector2(200, 81 + 116 * i)
		var on := ready == (i == 1)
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
	if g.get("lan",false) and g.phase == "reveal" and g.times[seat] == null:
		title = "错过了"
	caption(title, Vector2(200, 310), 34, CORAL if fail else (GREEN if ready else GOLD))
	var detail := "绿灯前按下算抢跑"
	if fail:
		detail = "这一次按早了"
	elif g.times[seat] != null:
		detail = "试试能不能更快"
	if g.get("lan",false) and g.phase == "reveal":
		var other: Variant = g.times[1-seat]
		detail = "好友错过了" if other == null else ("好友抢跑了" if other == -1 else "好友 %d 毫秒" % other)
	caption(detail, Vector2(200, 363), 18)


func _jump() -> void:
	for i in 10:
		draw_rect(Rect2(0, i * 28, 400, 28), Color("#248bbc").lerp(Color("#abe4da"), i / 9.0))
	sprite(11, Vector2(55, 54), 90)
	sprite(11, Vector2(328, 104), 125)
	sprite(11, Vector2(174, 168), 60)
	var power := 0
	var hold_start := local_hold
	if hold_start < 0 and g.held != null:
		hold_start = int(g.held)
	if hold_start >= 0:
		power = clampi(elapsed - hold_start, 0, 1400)
	var target := int(g.target)
	var origin := Vector2(40, 178)
	var pos := origin
	var trail := ""
	if launched >= 0:
		var info: Array = g.jumps.back()
		target = int(info[0])
		power = int(info[1])
		var progress := clampf((elapsed - launched) / 510.0, 0, 1)
		pos.x += power * 0.22 * progress
		pos.y -= 120 * 4 * progress * (1 - progress)
		if info[2] == 0:
			pos.y += maxf(0, progress - 0.78) * 330
	if not g.jumps.is_empty():
		var last: Array = g.jumps.back()
		trail = ["差一点", "落稳了 +1", "正中 +2"][int(last[2])]
	sprite(11, origin + Vector2(0, 40), 89)
	sprite(11, origin + Vector2(target * 0.22, 40), 100)
	sprite(7, origin + Vector2(target * 0.22, -5), 40)
	sprite(9 if seat == 1 else 8, pos, 68)
	plate(Rect2(8, 299, 384, 40), Color("#395a4f"))
	var x := 18 + target * 0.26
	draw_rect(Rect2(x - 45.5, 299, 91, 36), Color("#74ca76"))
	draw_rect(Rect2(x - 19.5, 299, 39, 36), GOLD)
	var meter := 18 + power * 0.26
	draw_rect(Rect2(meter - 5, 293, 10, 50), INK)
	draw_rect(Rect2(meter - 3, 295, 6, 46), Color.WHITE)
	caption(trail if trail else "松手时决定落点", Vector2(200, 373), 21, GOLD)


func _rhythm() -> void:
	draw_rect(Rect2(4, 0, 392, 400), Color("#112a31"))
	for i in 2:
		var base := Color("#1c464e") if i == 0 else Color("#5f4637")
		plate(Rect2(9 + i * 194, 4, 188, 390), base)
	for i in 8:
		var y := fposmod(elapsed * 0.2 + i * 60, 390.0)
		draw_line(Vector2(10, y), Vector2(390, y), Color(1, 1, 1, 0.08), 2)
	draw_rect(Rect2(6, 311, 388, 58), Color(1, 0.9, 0.6, 0.14))
	draw_line(Vector2(0, 340), Vector2(400, 340), GOLD, 5)
	for i in g.notes.size():
		var note: Array = g.notes[i]
		var y := 340.0 - (float(note[0]) - elapsed) * 0.2
		if y < 17 or y > 382 or int(g.hits[i]) >= 0:
			continue
		var lane := int(note[1])
		var center := Vector2(103 + 194 * lane, y)
		plate(Rect2(center - Vector2(69, 17), Vector2(138, 34)), SKY if lane == 0 else GOLD)
		caption("←" if lane == 0 else "→", center - Vector2(0, 2), 25, INK)
	if elapsed < pulse_until:
		caption(verdict, Vector2(103 + 194 * last_lane, 265), 24, CREAM, 190)
