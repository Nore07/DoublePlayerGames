extends "res://arcade/playfield.gd"

const DIRS := [-1, -7, 7, 1]
const ARROWS := ["←", "↑", "↓", "→"]
const ODD_ITEMS := [8, 9, 6, 7, 4, 13, 14, 15, 12, 1, 3, 5]
const FOODS := ["面包", "生菜", "番茄", "芝士", "肉饼", "煎蛋"]
const PATH := Color("#e8c48a")
var arrows: Array[Button] = []
var selected := -1
var preview := false
var picture: AtlasTexture
var preview_button: Button
var waiting := false
var pressed_at := Vector2.ZERO
var walked := [0]
var wrong_until := 0
var touched := -1
var touch_until := 0


func setup() -> void:
	if key == "maze":
		var keys := row()
		for i in 4:
			var btn := button(keys, ARROWS[i], false, 66)
			btn.add_theme_font_size_override("font_size", 30)
			btn.pressed.connect(_direction.bind(DIRS[i]))
			arrows.append(btn)
	elif key == "puzzle":
		preview_button = button(row(), "按住查看原图")
		preview_button.button_down.connect(_preview.bind(true))
		preview_button.button_up.connect(_preview.bind(false))


func update_play(old: Dictionary) -> void:
	match key:
		"maze":
			var pos := int(g.positions[seat])
			if old.is_empty() or int(old.positions[seat]) != pos:
				if pos in walked:
					walked.resize(walked.find(pos) + 1)
				else:
					walked.append(pos)
				waiting = false
				if not old.is_empty():
					cue.emit(2 + walked.size() % 3)
			for i in 4:
				arrows[i].disabled = not active or not _can_move(pos + int(DIRS[i]))
			if g.get("lan",false):
				var avatar := "小猫" if seat == 0 else "小兔"
				message.emit("你是%s · 先到旗子获胜" % avatar, "点相邻小路、滑动或按方向键 · 超时比剩余步数")
			else:
				message.emit("带小猫走到旗子处", "点相邻小路或下方方向键 · 小兔是静止路标")
		"puzzle":
			if not picture:
				picture = Catalog.picture(int(g.picture))
			if old.is_empty() or old.tiles != g.tiles:
				waiting = false
				selected = -1
				if not old.is_empty():
					cue.emit(5 if g.scores[seat] > old.scores[seat] else 2)
			preview_button.disabled = not active
			_puzzle_hint()
		"odd":
			if old.is_empty() or old.level != g.level or old.missed != g.missed:
				waiting = false
				if not old.is_empty():
					cue.emit(5 if old.level != g.level else 0)
			if g.get("lan",false):
				var hint := "第 %d / 10 关 · 找出不同的图案" % (g.level+1) if g.level < 10 else "十关完成 · 等待好友"
				message.emit(hint,"答对 +2 分 · 点错扣 1 分 · 最低 0 分")
			else:
				message.emit("找出唯一不同的小猫", "点错的位置会显示叉号，可以再试")
		"kitchen":
			if not old.is_empty() and old.mistakes != g.mistakes:
				wrong_until = elapsed + 500
				cue.emit(0)
			elif g.filled == g.order.size() or (not old.is_empty() and g.get("lan",false) and old.served[seat] != g.served[seat]):
				cue.emit(6)
			_kitchen_hint()
	if not active:
		waiting = false
		preview = false


func _puzzle_hint() -> void:
	message.emit("再选一块交换位置" if selected >= 0 else "点两块拼图交换位置", "金色角标代表已归位 · 共 9 块")


func _preview(value: bool) -> void:
	preview = value
	preview_button.text = "松开继续拼图" if value else "按住查看原图"
	queue_redraw()


func _kitchen_hint() -> void:
	var title := "放错了，这一单重来" if wrong_until > elapsed else "照订单从左到右点食材"
	var order := "第 %d / 8 单" % (g.served[seat]+1) if g.get("lan",false) else "一份汉堡"
	message.emit(title, "%s · 已放入 %d / %d 份食材" % [order,g.filled,g.order.size()])


func tick(ms: int) -> void:
	super.tick(ms)
	if touch_until > 0 and elapsed >= touch_until:
		touched = -1
		touch_until = 0
		queue_redraw()
	if wrong_until > 0 and elapsed >= wrong_until:
		wrong_until = 0
		_kitchen_hint()
		queue_redraw()


func _can_move(target: int) -> bool:
	for link in g.links[int(g.positions[seat])]:
		if int(link) == target:
			return true
	return false


func _direction(delta: int) -> void:
	_move(int(g.positions[seat]) + delta)


func _move(target: int) -> void:
	if active and not waiting and _can_move(target):
		waiting = true
		played.emit({"index": target})


func _gui_input(event: InputEvent) -> void:
	if not active or not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p := local_point(event.position)
	if event.pressed:
		pressed_at = p
		if key != "maze":
			_tap(p)
	elif key == "maze":
		var delta := p - pressed_at
		if delta.length() >= 24:
			_direction(int(signf(delta.x)) if absf(delta.x) > absf(delta.y) else 7 * int(signf(delta.y)))
		elif Rect2(4, 4, 392, 392).has_point(p):
			_move(floori((p.y - 4) / 56) * 7 + floori((p.x - 4) / 56))
	accept_event()


func _tap(p: Vector2) -> void:
	if waiting or not Rect2(0, 0, SIDE, SIDE).has_point(p):
		return
	match key:
		"puzzle":
			var index := floori(p.x * 3 / SIDE) + 3 * floori(p.y * 3 / SIDE)
			if selected == -1:
				selected = index
				cue.emit(3)
			elif index == selected:
				selected = -1
			else:
				waiting = true
				played.emit({"a": selected, "b": index})
				selected = -1
			_puzzle_hint()
		"odd":
			var index := int(p.x / 100.0) + 4 * int(p.y / 100.0)
			if g.level < g.total and index not in g.missed.map(func(i): return int(i)):
				waiting = true
				played.emit({"index": index})
		"kitchen":
			for index in 6:
				if _ingredient_rect(index).has_point(p):
					touched = index
					touch_until = elapsed + 140
					cue.emit(2 + index % 4)
					played.emit({"index": index})
					break
	queue_redraw()


func paint() -> void:
	match key:
		"maze": _paint_maze()
		"puzzle": _paint_puzzle()
		"odd": _paint_odd()
		"kitchen": _paint_kitchen()


func _center(i: int) -> Vector2:
	return Vector2(32 + i % 7 * 56, 32 + i / 7 * 56)


func _paint_maze() -> void:
	draw_rect(Rect2(0, 0, 400, 400), Color("#315639"))
	for i in 49:
		var pos := _center(i)
		plate(Rect2(pos - Vector2(28, 28), Vector2(56, 56)), Color("#619349"))
		draw_rect(Rect2(pos.x - 22, pos.y - 25, 5, 3), Color("#a5c957"))
		draw_rect(Rect2(pos.x + 15, pos.y + 20, 6, 3), Color("#477940"))
	for i in 49:
		var pos := _center(i)
		draw_rect(Rect2(pos - Vector2(22, 22), Vector2(44, 44)), PATH)
		for target in g.links[i]:
			if int(target) > i:
				draw_line(pos, _center(int(target)), PATH, 44)
	for index in walked:
		draw_rect(Rect2(_center(index) - Vector2(4, 4), Vector2(8, 8)), Color("#bb935f"))
	sprite(10, _center(48), 45)
	var me := _center(int(g.positions[seat]))
	var other := _center(int(g.positions[1 - seat]))
	if me == other:
		# 双方同格时各占半格，用框标出自己的位置。
		var offset := Vector2(12, 3) if seat == 0 else Vector2(-12, -3)
		sprite(9 - seat, other + offset, 23)
		sprite(8 + seat, me - offset, 25)
		draw_rect(Rect2(me - offset - Vector2(14, 14), Vector2(28, 28)), Color("#bd5219"), false, 2)
		return
	else:
		sprite(9 - seat, other, 43)
		sprite(8 + seat, me, 47)
	draw_rect(Rect2(me - Vector2(24, 24), Vector2(48, 48)), Color("#bd5219"), false, 3)


func _paint_puzzle() -> void:
	if preview:
		draw_texture_rect(picture, Rect2(0, 0, SIDE, SIDE), false)
		return
	var edge := SIDE / 3
	for i in 9:
		var tile := int(g.tiles[i])
		var cell := Rect2(Vector2(i % 3, i / 3) * edge, Vector2.ONE * edge).grow(-2)
		var src := Rect2(picture.region.position + Vector2(tile % 3, tile / 3) * 207, Vector2.ONE * 207)
		draw_texture_rect_region(Catalog.PUZZLES, cell, src)
		if i == selected:
			draw_rect(cell.grow(-3), CREAM, false, 6)
		elif tile == i:
			draw_rect(Rect2(cell.position, Vector2(20, 6)), GOLD)
			draw_rect(Rect2(cell.position, Vector2(6, 20)), GOLD)


func _paint_odd() -> void:
	var sprite_id: int = ODD_ITEMS[int(g.sprite)]
	for i in 16:
		var origin := Vector2(i % 4, i / 4) * 100
		var mid := origin + Vector2.ONE * 50
		plate(Rect2(origin + Vector2.ONE * 3, Vector2.ONE * 94), Color("#386457"))
		if i in g.missed.map(func(k): return int(k)):
			caption("×", mid, 44, CORAL)
			continue
		var different := int(g.odd) == i
		var variant := int(g.variant) if different else -1
		var angle: float = [0.42, -0.5, 0.0][variant] if different else 0.0
		var area := surface()
		var scale_factor := area.size.x / SIDE
		draw_set_transform(area.position + mid * scale_factor, angle, Vector2.ONE * scale_factor)
		sprite(sprite_id, Vector2.ZERO, 61 if variant == 2 else 86, Color("#baffff") if variant == 0 else Color.WHITE)
		draw_set_transform(area.position, 0, area.size / SIDE)


func _ingredient_rect(i: int) -> Rect2:
	return Rect2(3 + (i % 3) * 134, 139 + i / 3 * 132, 126, 125)


func _paint_kitchen() -> void:
	plate(Rect2(2, 0, 396, 125), CORAL if wrong_until > elapsed else Color("#edc993"))
	caption("今日订单", Vector2(200, 22), 18, INK)
	var count: int = g.order.size()
	for i in count:
		var mid := Vector2(200 + (i - (count - 1) * 0.5) * 75, 78)
		plate(Rect2(mid - Vector2.ONE * 35, Vector2.ONE * 70), GREEN if i < int(g.filled) else CREAM)
		sprite(int(g.order[i]), mid, 63)
		if i == int(g.filled):
			draw_rect(Rect2(mid - Vector2.ONE * 34, Vector2.ONE * 68), Color("#da552c"), false, 4)
	for i in 6:
		var rect := _ingredient_rect(i)
		plate(rect, Color("#56866a") if touched != i else Color("#bca15b"), 6)
		sprite(i, rect.get_center() - Vector2(0, 14), 87)
		caption(FOODS[i], rect.get_center() + Vector2(0, 38), 17)
