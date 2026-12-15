extends "res://arcade/playfield.gd"

const PALETTE := [Color("#1d3538"), Color("#fe7354"), Color("#fdbd3b"), Color("#71dcf6"),
	Color("#ff7cab"), Color("#ba8bf8"), Color("#94dd59"), Color("#589bff"), Color("#46ebac"), Color("#828497")]
const MAIN := Rect2(10, 10, 250, 500)
const DROP_GUARD_MS := 260
var pads: Array[Button] = []
var holding := false
var start := Vector2.ZERO
var landing := false
var previous := -1
var armed := -1
var drop_after := 0
var flash_until := 0
var flash := ""


func surface() -> Rect2:
	return fitted_surface(520)


func setup() -> void:
	var line := row(12)
	var left := button(line, "←", false, 74)
	var right := button(line, "→", false, 74)
	var spin := button(line, "旋转", false, 74)
	for pad in [left, right]:
		pad.add_theme_font_size_override("font_size", 31)
	left.button_down.connect(_input_piece.bind("left"))
	right.button_down.connect(_input_piece.bind("right"))
	spin.pressed.connect(_input_piece.bind("rotate"))
	var gap := Control.new()
	gap.custom_minimum_size.x = 8
	line.add_child(gap)
	var drop := button(line, "直落", true, 74)
	drop.button_down.connect(func(): armed = int(g.revision))
	drop.pressed.connect(func():
		if armed == int(g.revision):
			_input_piece("drop")
		armed = -1)
	pads = [left, spin, right, drop]


func _can_slide(dx: int) -> bool:
	var width := int(g.width)
	for p in g.fall:
		var dest := int(p) + dx
		if dest < 0 or dest >= g.board.size() or dest / width != int(p) / width or g.board[dest] != 0:
			return false
	return true


func _input_piece(op: String) -> void:
	if not active or g.is_empty() or landing or (holding and previous != int(g.revision)):
		return
	if (op == "left" and not _can_slide(-1)) or (op == "right" and not _can_slide(1)):
		return
	if op == "drop":
		if Time.get_ticks_msec() < drop_after:
			return
		drop_after = Time.get_ticks_msec() + DROP_GUARD_MS
		landing = true
		for pad in pads:
			pad.disabled = true
	cue.emit(1 if op == "drop" else 2)
	played.emit({"op": op, "revision": int(g.revision)})


func _gui_input(event: InputEvent) -> void:
	if not active or g.is_empty() or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var p := local_point(event.position)
	if event.pressed:
		holding = MAIN.has_point(p) and not landing
		start = p
		previous = int(g.revision)
	elif holding:
		var d := p - start
		if MAIN.has_point(p) and d.length() < 12:
			_input_piece("rotate")
		elif absf(d.x) > 24 and absf(d.x) > absf(d.y) * 1.3:
			_input_piece("left" if d.x < 0 else "right")
		elif d.y >= 78 and d.y > absf(d.x) * 1.8 and MAIN.has_point(p):
			_input_piece("drop")
		holding = false
	accept_event()


func update_play(old: Dictionary) -> void:
	if not active or old.get("revision") != g.revision:
		holding = false
		landing = false
		armed = -1
		if not old.is_empty() and g.cleared > 0:
			cue.emit(6 if g.cleared > 1 else 4)
			flash = "消 %d 行" % g.cleared
			if g.cancelled > 0:
				flash += " · 降低 %d 层" % g.cancelled
			if g.sent > 0:
				flash += " · 对方升 %d 层" % g.sent
			flash_until = Time.get_ticks_msec() + 1350
	if not old.is_empty() and g.raised[seat] > old.raised[seat]:
		cue.emit(0)
		flash = "底座升高 %d 层 · 消行可降低" % (g.raised[seat] - old.raised[seat])
		flash_until = Time.get_ticks_msec() + 1350
	for pad in pads:
		pad.disabled = not active or landing
	if not landing and active:
		pads[0].disabled = not _can_slide(-1)
		pads[2].disabled = not _can_slide(1)
		pads[3].disabled = Time.get_ticks_msec() < drop_after
	_hint()


func _hint() -> void:
	var text := "每消一行 · 对方升高一层"
	if g.raised[seat] > 0:
		text = "先抵消自己的 %d 层 · 多出的抬高对方" % g.raised[seat]
	message.emit(flash if not flash.is_empty() else text, "点棋盘旋转 · 左右滑动 · 向下长划直落")


func tick(ms: int) -> void:
	super.tick(ms)
	if active and not landing and pads[3].disabled and Time.get_ticks_msec() >= drop_after:
		pads[3].disabled = false
	if not flash.is_empty() and Time.get_ticks_msec() >= flash_until:
		flash = ""
		_hint()


func _gem(p: Vector2, unit: int, kind: int, ghost := false) -> void:
	var hue: Color = PALETTE[kind]
	var rect := Rect2(p + Vector2.ONE, Vector2.ONE * (unit-2))
	if ghost:
		draw_rect(rect, hue.darkened(0.64))
		draw_rect(rect, hue, false, 2)
		return
	if kind == 0:
		draw_rect(rect, hue)
		return
	plate(rect, hue, maxf(2, unit * 0.15))
	if unit >= 17:
		draw_rect(Rect2(p + Vector2(3, 3), Vector2(3, unit-10)), hue.lightened(0.4))
		draw_rect(Rect2(p + Vector2(6, 4), Vector2(unit * 0.44, 3)), hue.lightened(0.68))
		if kind == 9:
			var center := rect.get_center()
			draw_line(center - Vector2(5, 5), center + Vector2(5, 5), INK, 4)
			draw_line(center - Vector2(5, -5), center + Vector2(5, -5), INK, 4)


func _pos(i: int, unit: int, base: Vector2) -> Vector2:
	return base + Vector2(i % int(g.width), i / int(g.width)) * unit


func _board(origin: Vector2, unit: int, mine: bool) -> void:
	var board: Array = g.board if mine else g.opponent
	var kind := int(g.kind) if mine else int(g.other_kind)
	var area := Rect2(origin, Vector2(g.width, g.height) * unit)
	draw_rect(area.grow(5), Color("#567d71") if mine else Color("#406155"))
	draw_rect(area.grow(2), INK)
	for i in board.size():
		_gem(_pos(i, unit, origin), unit, int(board[i]))
	if mine:
		for i in g.ghost:
			_gem(_pos(int(i), unit, origin), unit, kind, true)
	var falling: Array = g.fall if mine else g.other_fall
	for i in falling:
		_gem(_pos(int(i), unit, origin), unit, kind)


func paint() -> void:
	_board(MAIN.position, 25, true)
	plate(Rect2(274, 5, 122, 120), DEEP)
	caption("下一块", Vector2(335, 29), 20, GOLD, 120)
	var extent := Vector2.ZERO
	for cell in g.preview:
		extent = extent.max(Vector2(cell[0], cell[1]) + Vector2.ONE)
	var corner := Vector2(335, 79) - extent * 12
	for cell in g.preview:
		_gem(corner + Vector2(cell[0], cell[1]) * 24, 24, int(g.next))
	caption("好友棋盘", Vector2(335, 151), 19, SKY, 122)
	_board(Vector2(280, 178), 11, false)
	plate(Rect2(274, 418, 122, 97), DEEP)
	caption("底座高度", Vector2(335, 438), 17, CREAM, 122)
	for i in 2:
		var amount := int(g.raised[seat if i == 0 else 1 - seat])
		var label := ("我" if i == 0 else "友") + "  %d 层" % amount
		caption(label, Vector2(335, 465 + 28 * i), 18, CORAL if amount else (GREEN if i == 0 else SKY), 120)
