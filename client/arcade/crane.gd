extends "res://arcade/playfield.gd"

var pads: Array[Button] = []
var blocks: PackedInt32Array
var from := Vector2.ZERO
var moved_at := -1000
var delivered_at := -1000


func setup() -> void:
	var line := row(24)
	for i in 2:
		var pad := button(line, "", true, 70)
		pad.add_theme_font_size_override("font_size", 24)
		pad.pressed.connect(_move.bind(i))
		pads.append(pad)


func _move(i: int) -> void:
	if active and not pads[i].disabled:
		played.emit({"delta": i * 2 - 1})


func _center(cell: int) -> Vector2:
	return Vector2(41 + (cell % 7) * 53, 41 + (cell / 7) * 53)


func update_play(old: Dictionary) -> void:
	blocks = PackedInt32Array(g.blocks)
	var horizontal := int(g.horizontal) == seat
	var pos := int(g.pos)
	if not old.is_empty() and old.pos != g.pos:
		from = _center(int(old.pos))
		moved_at = elapsed
		var delivered: bool = old.target != g.target
		if delivered:
			delivered_at = elapsed
		cue.emit(6 if delivered else 2)
	for i in 2:
		var to := pos + (i * 2 - 1) * (1 if horizontal else 7)
		pads[i].text = ["←  左移", "右移  →"][i] if horizontal else ["↑  上移", "↓  下移"][i]
		pads[i].disabled = not active or to < 0 or to >= 49 or abs(to % 7 - pos % 7) > 1 or to in blocks
	message.emit("已送达 %d / 5 箱  ·  你管%s" % [g.scores[seat], "左右" if horizontal else "上下"],
		"绕开路障，移到绿旗交货 · 好友管" + ("上下" if horizontal else "左右"))


func tick(ms: int) -> void:
	super.tick(ms)
	if ms < moved_at + 180 or ms < delivered_at + 850:
		queue_redraw()


func paint() -> void:
	plate(Rect2(0, 0, 400, 400), Color("#6d4938"))
	draw_rect(Rect2(10, 10, 379, 379), INK)
	var pos := _center(int(g.pos))
	for i in 49:
		var location := _center(i)
		var box := Rect2(location - Vector2(25, 25), Vector2(50, 50))
		var c := Color("#39595a") if i % 2 == 0 else Color("#355353")
		if location.x == pos.x or location.y == pos.y:
			c = Color("#516f62")
		plate(box, c, 3)
		if i in blocks:
			plate(box.grow(-3), Color("#392f32"))
			for n in 3:
				draw_line(location + Vector2(n * 12 - 17, 8), location + Vector2(n * 12 - 7, -11), GOLD, 7)
			for y in [-15, 13]:
				draw_rect(Rect2(location + Vector2(-19, y), Vector2(38, 3)), CORAL)
		if i == int(g.target):
			plate(box, Color("#acd766"))
			sprite(10, location, 42)
	var progress := clampf((elapsed - moved_at) / 145.0, 0.0, 1.0)
	var crate := from.lerp(pos, 1.0 - (1.0 - progress) * (1.0 - progress))
	for x in [-1, 1]:
		var rail := Rect2(crate.x + x * 14 - 2, 2, 4, crate.y - 18)
		draw_rect(rail.grow(2), INK)
		draw_rect(rail, Color("#afc8cb"))
	plate(Rect2(crate.x - 24, 0, 48, 14), GOLD)
	var area := Rect2(crate - Vector2(22, 22), Vector2(44, 44))
	draw_rect(area.grow(3), Color("#302018"))
	plate(area, Color("#eda245"))
	draw_rect(area.grow(-6), Color("#a75727"))
	for dx in [-1, 1]:
		draw_line(crate + Vector2(-14 * dx, -14), crate + Vector2(14 * dx, 14), GOLD, 5)
	if elapsed - delivered_at < 750:
		var top := crate.y - 48 if crate.y > 80 else crate.y + 48
		var label := Vector2(clampf(crate.x, 58, 342), top)
		draw_rect(Rect2(label - Vector2(54, 17), Vector2(108, 34)), INK)
		caption("送达 +1", label, 21, GREEN, 104)
