extends "res://arcade/playfield.gd"

var entry := ""
var pads: Array[Button] = []
var erase: Button
var submit: Button
var pending := false


func setup() -> void:
	var keys := number_pad(_type, _submit)
	pads.assign(keys.slice(0, 10))
	erase = keys[10]
	submit = keys[11]


func update_play(old: Dictionary) -> void:
	if g.step != old.get("step") or not active:
		entry = ""
		pending = false
		if not old.is_empty() and active:
			cue.emit(3 if seat == int(g.turn) else 1)
	_refresh()


func _type(digit: String) -> void:
	if not active or pending or int(g.turn) != seat:
		return
	if digit.is_empty():
		entry = entry.left(maxi(0, entry.length()-1))
	elif _can_append(digit):
		entry += digit
	cue.emit(2)
	_refresh()


func _submit() -> void:
	if submit.disabled or not active or pending:
		return
	pending = true
	played.emit({"number": int(entry)})
	_refresh()


func _can_append(digit: String) -> bool:
	if entry.length() >= 2 or (entry.is_empty() and digit == "0"):
		return false
	var value := int(entry + digit)
	if value >= g.low and value <= g.high:
		return true
	return entry.is_empty() and value * 10 <= g.high and value * 10 + 9 >= g.low


func _refresh() -> void:
	var mine := int(g.turn) == seat
	var ready := mine and active and not pending
	var valid: bool = not entry.is_empty() and int(entry) >= g.low and int(entry) <= g.high
	for pad in pads:
		pad.disabled = not ready or not _can_append(pad.text)
	erase.disabled = not ready or entry.is_empty()
	submit.disabled = not ready or not valid
	var hint := "轮到你了 · 避开危险数字" if mine else "好友正在猜数"
	if not entry.is_empty() and not valid:
		hint = "再选一位 · 范围 %d 到 %d" % [g.low, g.high]
	message.emit(hint, "超时随机选数 · 猜中危险数字就输")
	queue_redraw()


func paint() -> void:
	var hit := g.has("secret")
	plate(Rect2(8, 8, 384, 381), Color("#365c4b"), 7)
	draw_rect(Rect2(16, 16, 368, 357), INK)
	for x in [26, 366]:
		for y in [25, 357]:
			draw_rect(Rect2(x, y, 8, 8), Color("#87a78c"))
	stamp("bomb", Vector2(91, 89), 142)
	caption("危险数字" if hit else "当前范围", Vector2(259, 57), 22, CORAL if hit else GREEN, 190)
	var range_text := str(int(g.secret)) if hit else "%d ~ %d" % [g.low, g.high]
	caption(range_text, Vector2(258, 105), 40, CORAL if hit else GOLD, 216)
	draw_rect(Rect2(42, 165, 316, 16), Color("#4b5053"))
	var start := (float(g.low)-1) / 99.0 * 316
	var span := (float(g.high)-float(g.low)+1) / 99.0 * 316
	draw_rect(Rect2(42 + start, 165, maxf(4, span), 16), CORAL if hit else GREEN)
	caption("1", Vector2(29, 173), 15, CREAM, 22)
	caption("99", Vector2(371, 173), 15, CREAM, 28)
	if hit:
		caption(("你" if int(g.turn) == seat else "好友") + "猜中了危险数字", Vector2(200, 233), 26, CORAL)
	else:
		var input := int(g.turn) == seat
		for i in 2:
			var rect := Rect2(132 + 72 * i, 196, 64, 65)
			plate(rect, DEEP)
			if input and i == entry.length():
				draw_rect(rect, GOLD, false, 3)
			caption(entry[i] if i < entry.length() else "–", rect.get_center(), 36, GOLD if input else GREEN)
	caption("最近猜测" if g.number > 0 else "从 1 到 99 开始", Vector2(200, 286), 17, GREEN)
	for i in g.history.size():
		var item: Array = g.history[i]
		var own := int(item[0]) == seat
		var p := Vector2(200 + (i - (g.history.size()-1) * 0.5) * 65, 327)
		plate(Rect2(p - Vector2(29, 22), Vector2(58, 53)), DEEP)
		caption(("我" if own else "友") + ("·自动" if item[2] else ""), p - Vector2(0, 10), 13, GREEN if own else SKY, 58)
		caption(str(int(item[1])), p + Vector2(0, 12), 20, CREAM, 50)
