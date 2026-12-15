extends "res://arcade/playfield.gd"

const DIRECTIONS := ["left", "up", "down", "right"]
const ARROWS := ["←", "↑", "↓", "→"]
const VECTORS := [Vector2.LEFT, Vector2.UP, Vector2.DOWN, Vector2.RIGHT]
const SKINS := [Color("#a7ed59"), Color("#ff805d")]
const CELL := 26.0
var pads: Array[Button] = []
var prior: Array = []
var sliding := false
var start := Vector2.ZERO


func setup() -> void:
	pads = direction_pad()
	for i in pads.size():
		pads[i].button_down.connect(_turn.bind(i))


func _turn(i: int) -> void:
	if active and not g.is_empty() and not pads[i].disabled and g.pending != DIRECTIONS[i]:
		played.emit({"direction": DIRECTIONS[i]})
		cue.emit(2)


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			sliding = true
			start = event.position
		elif sliding:
			_swipe(event.position)
			sliding = false
		accept_event()
	elif event is InputEventMouseMotion and sliding:
		_swipe(event.position)


func _swipe(target: Vector2) -> void:
	var delta := target - start
	if delta.length() < 18:
		return
	sliding = false
	if absf(delta.x) > absf(delta.y):
		_turn(0 if delta.x < 0 else 3)
	else:
		_turn(1 if delta.y < 0 else 2)


func update_play(old: Dictionary) -> void:
	if not active:
		sliding = false
	if not old.is_empty() and old.ticks != g.ticks:
		prior = old.bodies
		if old.scores[seat] < g.scores[seat]:
			cue.emit(5)
	var heading := DIRECTIONS.find(g.headings[seat])
	for i in 4:
		pads[i].disabled = not active or i == 3 - heading
		pads[i].theme_type_variation = &"ArcadeStart" if g.pending == DIRECTIONS[i] else &"ArcadeTab"
	var skin := "青蛇" if seat == 0 else "橙蛇"
	message.emit("你是%s · %s" % [skin, ARROWS[heading]], "滑动或按键转向 · 撞墙或蛇身就输")


func tick(ms: int) -> void:
	super.tick(ms)
	if not prior.is_empty():
		queue_redraw()
		if elapsed >= 145:
			prior = []


func _cell(index: int) -> Vector2:
	return Vector2(18, 18) + Vector2(index % 15, index / 15) * CELL


func paint() -> void:
	plate(Rect2(0, 0, SIDE, SIDE), Color("#6c9176"))
	for i in 225:
		draw_rect(Rect2(_cell(i) - Vector2(13, 13), Vector2(26, 26)), Color("#203b33") if i % 2 == 0 else Color("#254439"))
	for item in g.food:
		var pos := _cell(int(item))
		draw_rect(Rect2(pos + Vector2(-10, -6), Vector2(20, 14)), INK)
		draw_rect(Rect2(pos + Vector2(-8, -5), Vector2(16, 12)), GOLD)
		draw_rect(Rect2(pos + Vector2(-5, 6), Vector2(10, 3)), Color("#ec8736"))
		draw_rect(Rect2(pos + Vector2(-5, -3), Vector2(4, 4)), CREAM)
		draw_rect(Rect2(pos + Vector2(0, -10), Vector2(6, 5)), GREEN)
	for who in 2:
		var body: Array = g.bodies[who]
		var color: Color = SKINS[who]
		var next := Vector2.ZERO
		for index in range(body.size() - 1, -1, -1):
			var center := _cell(int(body[index]))
			if not prior.is_empty() and index < prior[who].size():
				var from := _cell(int(prior[who][index]))
				center = from.lerp(center, clampf(elapsed / 145.0, 0, 1))
			if index < body.size() - 1:
				draw_line(next, center, color.darkened(0.36), 16)
			next = center
			var side := 26 if index == 0 else (18 if index == body.size() - 1 else 22)
			var box := Rect2(center - Vector2.ONE * side / 2, Vector2.ONE * side)
			plate(box, color, 3)
			if index > 0:
				if who == seat:
					draw_rect(Rect2(center - Vector2(4, 4), Vector2(8, 6)), CREAM)
				continue
			var dir: Vector2 = VECTORS[DIRECTIONS.find(g.headings[who])]
			for eye in [-1, 1]:
				var location: Vector2 = center + dir * 4 + dir.orthogonal() * 6 * eye
				draw_rect(Rect2(location - Vector2(4, 4), Vector2(8, 8)), Color.WHITE)
				draw_rect(Rect2(location + dir * 2 - Vector2(2, 2), Vector2(5, 5)), INK)
			if who == seat:
				draw_rect(box.grow(1), Color.WHITE, false, 3)
				# Keep the marker inside the head so it cannot hide a nearby obstacle.
				var mark := center - dir * 6
				for sign_x in [-1, 1]:
					draw_line(mark + dir * 3, mark - dir * 2 + dir.orthogonal() * sign_x * 5, INK, 3)
				if int(g.ticks) > 146:
					caption("我", center - Vector2(0, 27), 18, CREAM, 50)
			if not g.causes[who].is_empty():
				for dy in [-1, 1]:
					var arm := Vector2(12, 12 * dy)
					draw_line(center - arm, center + arm, INK, 9)
					draw_line(center - arm, center + arm, Color("#ff473f"), 5)
