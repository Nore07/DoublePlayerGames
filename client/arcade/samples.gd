extends RefCounted

# 每次预览只创建一份短示例。画面通过 played 信号交回输入。
var key: String
var data: Dictionary
var finished := ""


func _init(id: String) -> void:
	key = id
	match key:
		"maze":
			data = {"positions": [0, 31], "links": _paths()}
		"puzzle":
			data = {"picture": 0, "tiles": [1, 0, 2, 3, 5, 4, 8, 7, 6], "scores": [3, 0]}
		"odd":
			data = {"sprite": 0, "variant": 1, "odd": 10, "missed": [], "level": 0, "total": 1}
		"kitchen":
			data = {"order": [0, 4, 1, 2, 0], "filled": 0, "mistakes": 0}
		"rhythm":
			data = {"notes": [], "hits": []}
			for lane in [0, 1, 0, 0, 1, 1, 0, 1]:
				data.notes.append([1800 + 600 * data.notes.size(), lane])
				data.hits.append(-1)
		"jump":
			data = {"target": 950, "held": null, "jumps": [], "total": 1}
		"light":
			data = {"phase": "wait", "times": [null, null]}
		"ice":
			data = {"turn": 0, "phase": "play", "step": 0, "spawn": [500, 880],
				"discs": [], "frames": [], "frame_ms": 16}
		"draw":
			data = {"lines": [], "answer": "小猫"}
		"quiz", "chat":
			data = {"phase": "play",
				"prompt": "周末更想去哪儿？" if key == "quiz" else "想给未来的自己留一句什么话？",
				"choices": ["去看海", "去爬山"]}


func _paths() -> Array:
	var links := []
	for i in 49:
		links.append([])
	# 横向和纵向小径分别以连续的格子编号描述。
	for path in [[0, 1, 8, 9, 16, 17, 18, 25, 24, 23, 30, 37, 38, 39, 46, 47, 48],
			[0, 7, 14, 15, 22, 21, 28, 35, 42, 43, 44, 45], [28, 29, 36],
			[9, 2, 3, 4, 11, 12, 19, 20, 27, 34, 41, 40, 33, 32, 31],
			[3, 10], [12, 5, 6, 13], [25, 26], [32, 39]]:
		for i in range(1, path.size()):
			links[path[i - 1]].append(path[i])
			links[path[i]].append(path[i - 1])
	return links


func advance(ms: int) -> bool:
	if not finished.is_empty():
		return false
	if key == "light" and data.phase == "wait" and ms >= 1800:
		data.phase = "go"
		return true
	if key == "rhythm" and ms >= 6500:
		var score := 0
		for hit in data.hits:
			score += maxi(hit, 0)
		finished = "八拍结束 · 得分 %d / 16" % score
		return true
	return false


func act(action: Dictionary, ms: int) -> void:
	if not finished.is_empty():
		return
	match key:
		"maze":
			if action.index in data.links[data.positions[0]]:
				data.positions[0] = action.index
			if data.positions[0] == 48:
				finished = "到达终点！"
		"puzzle":
			var tile: int = data.tiles[action.a]
			data.tiles[action.a] = data.tiles[action.b]
			data.tiles[action.b] = tile
			data.scores[0] = 0
			for i in 9:
				if data.tiles[i] == i:
					data.scores[0] += 1
			if data.scores[0] == 9:
				finished = "拼好了！九块全部归位"
		"odd":
			if action.index == data.odd:
				data.level = 1
				finished = "找到了！"
			elif action.index not in data.missed:
				data.missed.append(action.index)
		"kitchen":
			if action.index == data.order[data.filled]:
				data.filled += 1
				if data.filled == data.order.size():
					finished = "订单完成！"
			else:
				data.filled = 0
				data.mistakes += 1
		"rhythm":
			var beat := roundi((ms - 1800.0) / 600)
			if beat >= 0 and beat < data.notes.size() and data.hits[beat] < 0:
				var error := absi(ms - int(data.notes[beat][0]))
				var points := 2 if error <= 90 else 1
				data.hits[beat] = points if action.lane == data.notes[beat][1] else 0
		"jump":
			if action.op == "hold":
				data.held = ms
			elif data.held != null:
				var power := clampi(ms - int(data.held), 0, 1400)
				var error := absi(power - int(data.target))
				var points := 2 if error <= 75 else (1 if error <= 175 else 0)
				data.jumps.append([data.target, power, points])
				data.held = null
				finished = "本次跳跃 · %d 分" % points
		"light":
			data.times[0] = ms - 1800 if data.phase == "go" else -1
			finished = "反应时间 %d 毫秒" % data.times[0] if data.phase == "go" else "抢跑了，再来一次吧"
		"ice":
			_slide(Vector2(action.dx, action.dy))
		"draw":
			if action.op == "clear":
				data.lines.clear()
			elif action.op == "ink":
				data.lines.append([action.color] + action.points)
		"quiz", "chat":
			data.phase = "reveal"
			data.answers = [action.answer, 1] if key == "quiz" else [action.get("text"), "记得抬头看星星。"]
			data.guesses = [action.guess, 0] if key == "quiz" else []
			finished = "查看示例回答"


func _slide(velocity: Vector2) -> void:
	# 只演示一次瞄准与滑行。每帧等量减速，触边后反弹。
	var pos := Vector2(data.spawn[0], data.spawn[1])
	for frame in 90:
		data.frames.append([pos.x, pos.y])
		pos += velocity * 0.016
		if pos.x < 50 or pos.x > 950:
			velocity.x *= -1
		if pos.y < 50 or pos.y > 950:
			velocity.y *= -1
		pos = pos.clamp(Vector2(50, 50), Vector2(950, 950))
		velocity = velocity.move_toward(Vector2.ZERO, 12.0)
	data.discs.append([0, pos.x, pos.y])
	data.step += 1
	data.phase = "replay"
	finished = "单球轨迹回放"
