extends "res://arcade/playfield.gd"

const PICTURES := [0, 1, 2, 5, 8, 9, 12, 15]
var flipping := -1
var flip_ms := 0
var remaining := -1
var pending := -1


func update_play(old: Dictionary) -> void:
	if not old.is_empty():
		for i in 16:
			if int(g.faces[i]) >= 0 and old.faces[i] != g.faces[i]:
				flipping = i
				flip_ms = elapsed
				cue.emit(5 if int(g.owners[i]) >= 0 else 2)
	if not active or old.get("step") != g.step or (pending >= 0 and int(g.faces[pending]) >= 0):
		pending = -1
	remaining = -1
	tick(elapsed)


func tick(ms: int) -> void:
	super.tick(ms)
	if flipping >= 0:
		if elapsed - flip_ms > 180:
			flipping = -1
		queue_redraw()
	var left := ceili((int(g.left_ms) - ms) / 1000.0)
	if left != remaining:
		remaining = left
		var title := "轮到你翻牌" if int(g.turn) == seat else "好友正在翻牌"
		message.emit("没有配对 · 交换回合" if g.phase == "reveal" else title,
			"全局剩余 %d 秒 · 配对后继续翻牌" % maxi(0, left))


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or g.phase != "play" or int(g.turn) != seat or pending >= 0:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var p := local_point(event.position)
		if Rect2(0, 0, SIDE, SIDE).has_point(p):
			var index := floori(p.x / 100) + floori(p.y / 100) * 4
			if int(g.faces[index]) == -1:
				pending = index
				played.emit({"index": index})
				queue_redraw()
			accept_event()


func paint() -> void:
	for i in 16:
		var center := Vector2(50 + 100 * (i % 4), 50 + 100 * (i / 4))
		var face := int(g.faces[i])
		var owner := int(g.owners[i])
		var tint := Color("#3977a1") if int(g.turn) == seat else Color("#355b6e")
		if owner >= 0:
			tint = GREEN if owner == seat else CORAL
		elif face >= 0 or i == pending:
			tint = GOLD
		var w := 92.0
		if i == flipping:
			w *= clampf((elapsed - flip_ms) / 170.0, 0.06, 1.0)
		var area := Rect2(center - Vector2(w / 2, 46), Vector2(w, 92))
		plate(area, tint, 6)
		if w < 65:
			continue
		draw_rect(area.grow(-7), tint.lightened(0.35) if face < 0 else CREAM, false, 3)
		if face < 0:
			for direction in [-1, 1]:
				draw_rect(Rect2(center + Vector2(25 * direction - 3, -5), Vector2(6, 6)), SKY)
			caption("?", center - Vector2(0, 3), 40, CREAM, 68)
		else:
			sprite(PICTURES[face], center - Vector2(0, 4), 64)
			if owner >= 0:
				draw_rect(Rect2(center + Vector2(13, 16), Vector2(29, 24)), INK)
				caption("我" if owner == seat else "友", center + Vector2(27, 27), 17, tint, 26)
