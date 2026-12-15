extends "res://arcade/playfield.gd"

const FLIGHT_MS := 530
const METER_SCALE := 0.26
const LAND := Color("#74ca76")
var pads: Array[Button] = []
var local_hold := -1
var released := false
var released_power := 0
var launched := -1
var previous_perfect := 0
var previous_good := 0


func setup() -> void:
	var pad := button(row(), "按住蓄力", true, 82)
	pad.add_theme_font_size_override("font_size", 24)
	pad.button_down.connect(_hold)
	pad.button_up.connect(_release)
	pads.append(pad)


func update_play(old: Dictionary) -> void:
	if recap:
		pads[0].disabled = true
		return
	if not active:
		local_hold = -1
		released = false
	if not old.is_empty() and g.held == null and old.jumps.size() + 1 == g.jumps.size():
		launched = elapsed
		released = false
		local_hold = -1
		previous_perfect = int(old.get("perfect", 75))
		previous_good = int(old.get("good", 175))
		cue.emit([0, 4, 6][int(g.jumps.back()[2])])
	_refresh()


func _refresh() -> void:
	var done: bool = g.jumps.size() >= int(g.total)
	var holding := local_hold >= 0 or g.held != null
	pads[0].disabled = not active or done or released or launched >= 0
	pads[0].text = "全部跳完" if done else ("松手起跳" if holding else "按住蓄力")
	var number := mini(g.jumps.size() + 1, int(g.total))
	var drift := _drift()
	var motion := "固定云台" if drift == 0 else ("云台左移" if drift < 0 else "云台右移")
	var speed: String = ["常速", "提速", "快速", "极速"][mini(3, (number - 1) / 2)] if g.total == 8 else "常速"
	var hint := "第 %d / %d 跳 · %s · %s" % [number, g.total, motion, speed]
	if launched >= 0:
		hint = "第 %d / %d 跳 · 起跳！" % [g.jumps.size(), g.total]
		pads[0].text = "起跳中"
	elif done:
		hint = "等待好友跳完"
	elif holding and local_hold < 0 and not released:
		pads[0].text = "继续蓄力 · 松手起跳"
	message.emit(hint, "金色 +2 分 · 绿色 +1 分 · 落空不得分")


func _drift() -> int:
	return int(g.get("target_end", g.target)) - int(g.target)


func _power() -> int:
	if released:
		return released_power
	var start := local_hold
	if start < 0 and g.held != null:
		start = int(g.held)
	if start < 0:
		return 0
	return clampi((elapsed - start) * 1400 / int(g.get("charge_ms", 1400)), 0, 1400)


func _target(power: int) -> int:
	# Round down on both platforms, including when the cloud moves left.
	return int(g.target) + floori(_drift() * power / 1400.0)


func _hold() -> void:
	if not active or released or local_hold >= 0 or launched >= 0 or g.jumps.size() >= g.total:
		return
	local_hold = elapsed if g.held == null else int(g.held)
	if g.held == null:
		played.emit({"op": "hold"})
	_refresh()


func _release() -> void:
	if not active or released or local_hold < 0:
		return
	released_power = _power()
	released = true
	local_hold = -1
	played.emit({"op": "release"})


func tick(ms: int) -> void:
	super.tick(ms)
	if recap:
		return
	if launched >= 0 and ms - launched >= FLIGHT_MS + 120:
		launched = -1
		_refresh()
	queue_redraw()


func _result(info: Array) -> String:
	var points := int(info[2])
	if points == 2:
		return "正中 +2"
	var early: bool = info[1] < info[0]
	if points == 1:
		return ("偏早" if early else "偏晚") + " · 落稳 +1"
	return "松早了 · 没跳到" if early else "松晚了 · 跳过了"


func _report() -> void:
	plate(Rect2(0, 0, SIDE, SIDE), DEEP, 6)
	caption("我的落点", Vector2(200, 29), 23, GOLD)
	caption("力度小", Vector2(100, 65), 16, CREAM, 94)
	caption("正中", Vector2(190, 65), 16, GREEN, 80)
	caption("力度大", Vector2(280, 65), 16, CREAM, 94)
	for i in int(g.total):
		var y := 105 + 37 * i
		caption(str(i + 1), Vector2(28, y), 18, CREAM, 40)
		draw_rect(Rect2(60, y - 8, 260, 16), INK)
		var limits: Array = g.windows[i] if g.has("windows") else [75, 175]
		var good := float(limits[1]) * 0.36
		var perfect := float(limits[0]) * 0.36
		draw_rect(Rect2(190 - good, y - 8, good * 2, 16), Color("#497f50"))
		draw_rect(Rect2(190 - perfect, y - 8, perfect * 2, 16), GOLD)
		if i >= g.jumps.size():
			caption("—", Vector2(358, y), 20, CREAM, 70)
			continue
		var info: Array = g.jumps[i]
		var tint: Color = [CORAL, GREEN, GOLD][int(info[2])]
		var error := float(info[1] - info[0])
		var offset := clampf(error * 0.36, -124, 124)
		var points := int(info[2])
		draw_rect(Rect2(185 + offset, y - 13, 10, 26), INK)
		draw_rect(Rect2(187 + offset, y - 11, 6, 22), Color.WHITE)
		caption("+%d" % points, Vector2(358, y), 19, tint, 66)


func _sky() -> void:
	for i in 10:
		draw_rect(Rect2(0, i * 27, 400, 27), Color("#248bbc").lerp(Color("#abe4da"), i / 9.0))
	sprite(11, Vector2(46, 79), 74)
	sprite(11, Vector2(326, 87), 106)
	sprite(11, Vector2(169, 105), 46)
	for i in int(g.total):
		var p := Vector2(200 + (i - (g.total - 1) * 0.5) * 43, 27)
		var current: bool = i == g.jumps.size()
		var box := Rect2(p - Vector2(15, 15), Vector2(30, 30))
		plate(box, Color("#17678a"), 3)
		if current:
			draw_rect(box, CREAM, false, 3)
		if i < g.jumps.size():
			var score := int(g.jumps[i][2])
			if score == 2:
				sprite(7, p - Vector2(0, 1), 25)
			else:
				caption("1" if score else "×", p - Vector2(0, 1), 18, GREEN if score else CORAL, 30)


func _meter(target: int, power: int, good: int, perfect: int) -> void:
	plate(Rect2(8, 291, 384, 44), Color("#395a4f"))
	var x := 18 + target * METER_SCALE
	draw_rect(Rect2(x - good * METER_SCALE, 291, 2 * good * METER_SCALE, 40), LAND)
	draw_rect(Rect2(x - perfect * METER_SCALE, 291, 2 * perfect * METER_SCALE, 40), GOLD)
	draw_rect(Rect2(x - 1, 291, 2, 40), Color("#b26628"))
	for y in [282, 335]:
		draw_rect(Rect2(x - 2, y, 4, 6), GOLD)
	if launched < 0 and _drift() != 0 and g.jumps.size() < g.total:
		_arrow(x + signi(_drift()) * 29, 280, signi(_drift()), GOLD)
	var meter := 18 + power * METER_SCALE
	draw_rect(Rect2(meter - 2, 288, 4, 46), INK)
	draw_rect(Rect2(meter - 1, 288, 2, 46), Color.WHITE)
	for y in [285, 329]:
		draw_rect(Rect2(meter - 5, y, 10, 9), INK)
		draw_rect(Rect2(meter - 3, y + 2, 6, 5), Color.WHITE)


func _arrow(x: float, y: float, direction: int, tint := INK) -> void:
	var center := Vector2(x, y)
	var arrow := Vector2(12 * direction, 0)
	draw_line(center - arrow, center + arrow, tint, 4)
	for dy in [-1, 1]:
		draw_line(center + arrow, center + Vector2(4 * direction, dy * 8), tint, 4)


static func _distance(strength: int) -> float:
	# Give the nearest moving cloud a gap from the launch cloud. The
	# jumper and star use the same projection, including on a miss.
	return 48.0 + strength * 0.19


func paint() -> void:
	if recap:
		_report()
		return
	_sky()
	var power := _power()
	var target := _target(power)
	var perfect := int(g.get("perfect", 75))
	var good := int(g.get("good", 175))
	var origin := Vector2(40, 177)
	var pos := origin
	var status := "指针对准金色中心时松手"
	var tint := CREAM
	if not g.jumps.is_empty():
		var last: Array = g.jumps.back()
		status = _result(last)
		tint = [CORAL, GREEN, GOLD][int(last[2])]
	if launched >= 0:
		var info: Array = g.jumps.back()
		target = int(info[0])
		power = int(info[1])
		perfect = previous_perfect
		good = previous_good
		var progress := clampf((elapsed - launched) / float(FLIGHT_MS), 0, 1)
		pos.x += _distance(power) * progress
		pos.y -= (83 + power * 0.028) * 4 * progress * (1 - progress)
		if info[2] == 0:
			pos.y += maxf(0, progress - 0.76) * 380
	elif local_hold >= 0 or g.held != null:
		status = "对准金色中心松手" if _drift() == 0 else "看准移动的金色中心"
		tint = CREAM
	var pad_center := origin + Vector2(_distance(target), 0)
	sprite(11, origin + Vector2(0, 39), 86)
	sprite(11, pad_center + Vector2(0, 39), 84)
	sprite(7, pad_center - Vector2(0, 7), 37)
	if launched < 0 and _drift() != 0 and g.jumps.size() < g.total:
		_arrow(pad_center.x, 132, signi(_drift()))
	if pos.y <= 228:
		sprite(8 + seat, pos, 62)
	_meter(target, power, good, perfect)
	caption(status, Vector2(200, 373), 21, tint)
