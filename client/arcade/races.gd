extends "res://arcade/playfield.gd"

const ODD_ITEMS := [8, 9, 6, 7, 4, 13, 14, 15, 12, 1, 3, 5]
const FOODS := ["面包", "生菜", "番茄", "芝士", "肉饼", "煎蛋"]
var selected := -1
var preview := false
var picture: AtlasTexture
var preview_button: Button
var waiting := false
var wrong_until := 0
var touched := -1
var touch_until := 0


func setup() -> void:
	if key == "puzzle":
		preview_button = button(row(), "按住查看原图")
		preview_button.button_down.connect(_preview.bind(true))
		preview_button.button_up.connect(_preview.bind(false))


func update_play(old: Dictionary) -> void:
	match key:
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
			message.emit("已找到全部不同，等待好友" if g.level == g.total else
				"第 %d / %d 关 · 找出不同的一个" % [g.level + 1, g.total],
				"点对 +2 分，点错 −1 分")
		"kitchen":
			if not old.is_empty() and old.mistakes != g.mistakes:
				wrong_until = elapsed + 500
				cue.emit(0)
			elif not old.is_empty() and old.served[seat] != g.served[seat]:
				cue.emit(6)
			_kitchen_hint()
	if not active:
		waiting = false
		preview = false


func _puzzle_hint() -> void:
	message.emit("再选一块交换位置" if selected >= 0 else "点两块拼图交换位置", "金色角标代表已归位 · 先拼完 9 块获胜")


func _preview(value: bool) -> void:
	preview = value
	preview_button.text = "松开继续拼图" if value else "按住查看原图"
	queue_redraw()


func _kitchen_hint() -> void:
	var title := "第 %d / 8 单 · 从左到右点食材" % (int(g.served[seat]) + 1)
	message.emit("放错了，这一单重来" if wrong_until > elapsed else title, "先交完 8 单获胜 · 已交 %d 单" % g.served[seat])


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


func _gui_input(event: InputEvent) -> void:
	if active and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_tap(local_point(event.position))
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
		"puzzle": _paint_puzzle()
		"odd": _paint_odd()
		"kitchen": _paint_kitchen()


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
	caption("订单  %d / 8" % (int(g.served[seat]) + 1), Vector2(200, 22), 18, INK)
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
