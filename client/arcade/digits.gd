extends "res://arcade/playfield.gd"

var entry := ""
var pads: Array[Button] = []
var erase: Button
var submit: Button
var sending := false


func setup() -> void:
	var keys := number_pad(_type_digit, _submit)
	pads.assign(keys.slice(0, 10))
	erase = keys[10]
	submit = keys[11]


func _type_digit(value: String) -> void:
	if sending or not active or g.locked[seat]:
		return
	if value.is_empty():
		entry = entry.left(maxi(0, entry.length() - 1))
	elif entry.length() < 4:
		entry += value
	cue.emit(2)
	_refresh()


func _submit() -> void:
	if entry.length() == 4 and active and not sending and not g.locked[seat]:
		sending = true
		_refresh()
		played.emit({"digits": entry})


func update_play(old: Dictionary) -> void:
	if old.get("step") != g.step:
		entry = ""
		if not old.is_empty():
			cue.emit(4)
	if g.mine != null:
		entry = g.mine
	if not active or old.get("step") != g.step or g.locked[seat]:
		sending = false
	_refresh()


func _refresh() -> void:
	var locked: bool = g.locked[seat] or sending
	var setting: bool = g.phase == "secret"
	for pad in pads:
		pad.disabled = not active or locked or entry.length() == 4
	erase.disabled = not active or locked or entry.is_empty()
	submit.disabled = not active or locked or entry.length() != 4
	submit.text = "已锁定" if locked else ("设为谜底" if setting else "提交猜测")
	var task := "请设定四位谜底" if setting else "第 %d / %d 轮 · 猜好友的数字" % [g.number, g.total]
	message.emit("已锁定 · 等待好友" if locked else task,
		"允许重复和前导零 · 超时随机生成" if setting else "命中 = 数字和位置都对 · 超时跳过本轮")
	queue_redraw()


func paint() -> void:
	for i in 4:
		var area := Rect2(28 + 88 * i, 2, 80, 75)
		plate(area, Color("#396151"))
		draw_rect(area.grow(-7), INK)
		if not g.locked[seat] and i == entry.length():
			draw_rect(area.grow(-4), GOLD, false, 3)
		caption(entry[i] if entry.length() > i else "–", area.get_center(), 43, GOLD)
	if g.phase == "secret":
		plate(Rect2(60, 106, 280, 246), Color("#346854"), 10)
		draw_rect(Rect2(74, 120, 252, 206), INK, false, 6)
		for y in [148, 255]:
			plate(Rect2(59, y, 30, 46), Color("#83a398"))
		var pos := Vector2(200, 218)
		draw_circle(pos, 74, INK)
		draw_circle(pos, 66, Color("#739f88"))
		draw_circle(pos, 54, DEEP)
		for i in 12:
			var spoke := Vector2.UP.rotated(i * PI / 6)
			draw_line(pos + spoke * 39, pos + spoke * 51, CREAM, 4)
		var pointer := Vector2.UP.rotated(entry.length() * PI / 2.7)
		draw_line(pos, pos + pointer * 34, GOLD, 8)
		draw_circle(pos, 13, GOLD)
		caption("只有你能看到自己的谜底", Vector2(200, 378), 20, GREEN)
		return
	caption("我的谜底  %s" % g.secret, Vector2(200, 104), 21, GREEN)
	for col in 2:
		var x := 4 + col * 201
		caption("轮    猜测    命中", Vector2(x + 95, 144), 17, SKY, 190)
		for j in 6:
			var index := col * 6 + j
			var y := 176 + j * 39
			plate(Rect2(x, y - 15, 191, 36), DEEP)
			caption(str(index + 1), Vector2(x + 22, y), 16, GREEN, 40)
			if index < g.history.size():
				var guess: Array = g.history[index]
				caption("跳过" if guess[0] == null else guess[0], Vector2(x + 85, y), 20, CREAM, 86)
				if guess[0] != null:
					caption(str(int(guess[1])), Vector2(x + 158, y), 21, GOLD, 50)
