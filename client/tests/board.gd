extends SceneTree

const Room := preload("res://lan/room.gd")
var failures := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _new() -> Room:
	var room := Room.new("gomoku", [], {"name":"黑棋", "icon":0})
	room.join({"name":"白棋","icon":1})
	for seat in 2:
		_expect(room.act(seat, {"type":"ready", "round_id":1}), "双方准备")
	return room


func _place(room: Room, row: int, col: int) -> bool:
	return room.act(room.game.turn, {"type":"move", "row":row, "col":col,
		"version":room.version, "round_id":room.round_id})


func _initialize() -> void:
	for step in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]:
		var room := _new()
		_expect(not _place(room, -1, 2) and not _place(room, 1, 15), "越界时不落子")
		for i in 5:
			var point: Vector2i = Vector2i(7, 7) + step * i
			_expect(_place(room, point.y, point.x), "黑棋落子")
			var before: int = room.game.turn
			_expect(not _place(room, point.y, point.x) and room.game.turn == before, "已占交点不换手")
			if i < 4:
				_expect(room.game.turn == 1, "轮到白棋")
				_expect(_place(room, 0, i), "白棋落子")
				_expect(room.game.turn == 0, "轮到黑棋")
		_expect(room.game.finished and room.game.winner == 0 and not _place(room, 2, 0), "五连后冻结棋盘")
	var white = _new()
	for i in 5:
		_place(white, 1, i * 2)
		_place(white, 14, i + 10)
	_expect(white.game.finished and white.game.winner == 1, "白棋贴边五连")
	var long_line = _new()
	for col in [0, 1, 2, 4, 5]:
		_place(long_line, 8, col)
		_place(long_line, 0, 2 * col)
	_place(long_line, 8, 3)
	_expect(long_line.game.finished and long_line.game.winner == 0, "补入中间一子形成长连")
	var full = _new()
	var moves := [[], []]
	for row in 15:
		for col in 15:
			moves[(row + col / 2) % 2].append([row, col])
	for i in 225:
		var move: Array = moves[i % 2][i / 2]
		_expect(_place(full, move[0], move[1]), "平局盘面第 %d 手" % (i + 1))
	_expect(full.game.finished and full.game.winner == null, "满盘无五连时平局")
	if failures == 0:
		print("PASS · 棋盘边界、轮换、四向五连、白胜、长连、满盘和终局锁定")
	quit(1 if failures else 0)
