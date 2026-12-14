extends SceneTree

const Catalog := preload("res://arcade/catalog.gd")
var Room
var errors := 0
var checks := 0


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		errors += 1
		printerr("FAIL: ", message)


func _initialize() -> void:
	Room = load("res://lan/room.gd")
	if Room == null or not Room.can_instantiate():
		quit(1)
		return
	seed(42)
	for id in Catalog.GAMES:
		var room = open(id)
		expect(room.view(1).game == id, id + " 双方开局")
		expect(not send(room, 1, {"op":"bogus"}), id + " 未知操作")
		expect(not send(room, 0, {"index":-10}), id + " 索引越界")
		expect(not room.act(0, {"op":"resign"}, "stale"), id + " 过期操作")
		expect(send(room, 0, {"op":"resign"}), id + " 提前结束")
		expect(room.phase == "result", id + " 结算")
		expect(not send(room, 1, {"op":"resign"}), id + " 禁止重复结算")
		restart(room)
		expect(room.history.is_empty() and room.total == [0,0] and room.starter == 1, id + " 重开")
	_board()
	_races()
	_clocks()
	_social()
	_party()
	if not errors:
		print("PASS · LAN rules · ", checks, " checks across ", Catalog.GAMES.size(), " games")
	quit(1 if errors else 0)


func send(room, seat: int, command: Dictionary) -> bool:
	return room.act(seat, command, room.stamp())


func open(id: String, pool := []):
	var room = Room.new(id, pool, {"name":"小猫","icon":8})
	expect(not send(room,0,{"op":"ready"}), "单人不能开始")
	room.join({"name":"小兔","icon":9})
	restart(room)
	return room


func restart(room) -> void:
	expect(send(room,1,{"op":"ready"}), "好友准备")
	expect(not send(room,1,{"op":"ready"}), "准备幂等")
	expect(send(room,0,{"op":"ready"}), "房主准备")
	expect(room.phase == "countdown", "三秒倒计时")
	room.tick(3000)
	expect(room.phase == "play", "倒计时结束")


func _board() -> void:
	var room = open("gomoku")
	expect(not send(room,1,{"row":7,"col":7}), "白棋不得先行")
	for i in 9:
		var move := {"row":7+i%2,"col":4+i/2}
		expect(send(room,i%2,move), "有效落子")
		expect(not send(room,1-i%2,move), "已占交点")
	expect(room.history[0].winner == 0, "黑胜")
	restart(room)
	expect(room.view(0).data.grid[7][7] == 0, "重开后棋盘归零")
	expect(send(room,1,{"row":0,"col":0}), "重开换先")


func _races() -> void:
	var room = open("maze")
	var links: Array = room.view(0).data.links
	var path = [0]
	var visited = {0:true}
	while path.back() != 48:
		var next := -1
		for cell in links[path.back()]:
			if not visited.has(cell):
				next = cell
				break
		if next < 0:
			path.pop_back()
		else:
			path.append(next)
			visited[next] = true
	for cell in path.slice(1):
		expect(send(room,1,{"index":cell}), "沿迷宫路径前进")
	expect(room.history[0].winner == 1, "迷宫到旗")
	room = open("puzzle")
	var start: Array = room.view(0).data.tiles.duplicate()
	expect(start == room.view(1).data.tiles and start != range(9), "相同打乱的拼图")
	for i in 9:
		var pos: int = room.view(0).data.tiles.find(i)
		if pos != i:
			expect(send(room,0,{"a":i,"b":pos}), "交换图块")
	expect(room.history[0].winner == 0, "拼图完成")
	room = open("kitchen")
	for order in 8:
		for item in room.view(1).data.order.duplicate():
			expect(send(room,1,{"index":item}), "完成食材")
	expect(room.history[0].winner == 1, "厨房八单")
	room = open("odd")
	for i in 10:
		for seat in 2:
			var target: int = room.view(seat).data.odd
			if i == 2 and seat == 1:
				var wrong := {"index":(target+1)%16}
				expect(send(room,seat,wrong) and not send(room,seat,wrong), "找茬禁止重复扣分")
			expect(send(room,seat,{"index":target}), "找到目标")
	expect(room.history[0].winner == 0, "找茬积分")
	for id in ["odd","puzzle","maze","kitchen"]:
		room = open(id)
		room.tick(50000)
		expect(room.history[0].winner == -1, id + " 超时平局")


func _clocks() -> void:
	var room = open("rhythm")
	expect(not send(room,1,{"lane":1}), "节拍不可提前")
	room.tick(1800)
	var hit := {"lane":room.view(1).data.notes[0][1]}
	expect(send(room,1,hit) and not send(room,1,hit), "正中一次")
	room.tick(20000)
	expect(room.history[0].winner == 1, "节拍得分")
	room = open("jump")
	expect(not send(room,0,{"op":"release"}), "未蓄力")
	for i in 6:
		for seat in 2:
			expect(send(room,seat,{"op":"hold"}), "蓄力")
		room.tick(room.view(0).data.target)
		expect(send(room,0,{"op":"release"}), "蓄力命中")
		room.tick(240)
		expect(send(room,1,{"op":"release"}), "蓄力过头")
		room.tick(600)
	expect(room.history[0].winner == 0, "跳跳六轮")
	room = open("light")
	for i in 5:
		expect(send(room,0,{"op":"tap"}), "抢跑")
		while room.view(1).data.phase == "wait":
			room.tick(100)
		expect(send(room,1,{"op":"tap"}), "绿灯")
		room.tick(1600)
	expect(room.history[0].winner == 1, "抢拍五轮")
	room = open("ice")
	for i in 6:
		expect(not send(room,1-i%2,{"dx":0,"dy":-860}), "错误发球方")
		expect(send(room,i%2,{"dx":0,"dy":-860}), "轮流发球")
		expect(room.view(0).data.frames.size() > 1, "轨迹回放")
		room.tick(3000)
	expect(room.history.size() == 1, "冰球结算")


func _social() -> void:
	for id in ["quiz","chat"]:
		var room = open(id)
		for i in 5:
			var quiz: bool = id == "quiz"
			var a := {"answer":0,"guess":1} if quiz else {"text":"待揭晓"}
			var b := {"answer":1,"guess":1} if quiz else {"op":"skip"}
			expect(send(room,0,a) and not send(room,0,a), "提交后锁定")
			var remote: Dictionary = room.view(1).data
			expect(not remote.has("answers") and not str(remote).contains("待揭晓"), "未揭晓时保密")
			expect(send(room,1,b), "第二人提交")
			expect(room.view(0).data.has("answers"), "一起揭晓")
			for seat in 2:
				expect(send(room,seat,{"op":"next"}), "翻页确认")
		expect(room.history[0].winner == (0 if id == "quiz" else 2), "卡片结算")
	var room = open("draw")
	for i in 4:
		var painter := i % 2
		var clue: String = room.view(painter).data.answer
		var other: Dictionary = room.view(1-painter).data
		expect(not other.has("answer") and other.words.has(clue), "猜手无答案")
		var ink := {"op":"ink","color":2,"points":[100,100,350,700]}
		expect(not send(room,1-painter,ink) and send(room,painter,ink), "画手权限")
		expect(room.view(1-painter).data.lines.size() == 1, "笔画同步")
		expect(send(room,1-painter,{"op":"guess","index":other.words.find(clue)}), "猜中")
		room.tick(2200)
	expect(room.history[0].winner == 2 and room.history[0].scores[0] == 4, "合作成绩")


func _party() -> void:
	var room = open("party", ["gomoku","maze"])
	var previous := ""
	for i in 5:
		var id: String = room.view(0).game
		expect(id != previous and id in ["gomoku","maze"], "自选补抽不重复")
		previous = id
		send(room,i%2,{"op":"resign"})
		if i < 4:
			restart(room)
	expect(room.total == [2,3] and room.history.size() == 5, "五局积分")
	restart(room)
	expect(room.total == [0,0] and room.history.is_empty(), "派对重新抽取并清空")
