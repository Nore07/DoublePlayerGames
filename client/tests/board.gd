extends SceneTree

var failures := 0


func _expect(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _initialize() -> void:
	var script = load("res://arcade/local_board.gd")
	if script == null or not script.can_instantiate():
		quit(1)
		return
	for step in [Vector2i.RIGHT, Vector2i.DOWN, Vector2i(1, 1), Vector2i(-1, 1)]:
		var game = script.new()
		_expect(not game.place(-1, 2) and not game.place(1, 15), "越界时不落子")
		for i in 5:
			var point: Vector2i = Vector2i(7, 7) + step * i
			_expect(game.place(point.y, point.x), "黑棋落子")
			var before: int = game.turn
			_expect(not game.place(point.y, point.x) and game.turn == before, "已占交点不换手")
			if i < 4:
				_expect(game.turn == 2, "轮到白棋")
				_expect(game.place(0, i), "白棋落子")
				_expect(game.turn == 1, "轮到黑棋")
		_expect(game.result == 1 and not game.place(2, 0), "五连后冻结棋盘")
	var white = script.new()
	for i in 5:
		white.place(1, i * 2)
		white.place(14, i + 10)
	_expect(white.result == 2, "白棋贴边五连")
	var long_line = script.new()
	for col in [0, 1, 2, 4, 5]:
		long_line.place(8, col)
		long_line.place(0, 2 * col)
	long_line.place(8, 3)
	_expect(long_line.result == 1, "补入中间一子形成长连")
	var full = script.new()
	var moves := [[], []]
	for row in 15:
		for col in 15:
			moves[(row + col / 2) % 2].append([row, col])
	for i in 225:
		var move: Array = moves[i % 2][i / 2]
		_expect(full.place(move[0], move[1]), "平局盘面第 %d 手" % (i + 1))
	_expect(full.result == 0, "满盘无五连时平局")
	if failures == 0:
		print("PASS · 棋盘边界、轮换、四向五连、白胜、长连、满盘和终局锁定")
	quit(1 if failures else 0)
