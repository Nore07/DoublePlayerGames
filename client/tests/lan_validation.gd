extends SceneTree

const Room := preload("res://lan/room.gd")
const Wire := preload("res://lan/wire.gd")
const Catalog := preload("res://arcade/catalog.gd")

var checks := 0
var failures := 0


func check(value: bool, name: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("FAIL: ",name)


func _room(game: String) -> Room:
	var room := Room.new(game, [], {"name":"房主","icon":0})
	room.join({"name":"好友","icon":1})
	for seat in 2:
		room.act(seat, {"type":"ready", "round_id":1})
	if room.countdown:
		room.tick(3000)
	return room


func _initialize() -> void:
	seed(9981)
	for name in ["","    ","小猫\n","小猫\t","昵称超过十个字符不能使用","小猫\u202e","小猫\u2066"]:
		check(not Wire.valid_profile({"name":name,"icon":0}),"拒绝异常昵称")
	for bad in ['[]','{"i":1.25}','{"i":1e50}','{"i":[[[[[[[[[[[0]]]]]]]]]]]}','{"i":"%s"}' % "a".repeat(180)]:
		check(Wire.decode(bad.to_utf8_buffer(),512).is_empty(),"拒绝无效数据")
	check(Wire.decode(Wire.encode({"text":"测试"}),4).is_empty(),"包长限制")
	for key in Catalog.GAMES:
		var room := _room(key)
		var state := room.view(1)
		var packet := Wire.encode({"state":state})
		var decoded := Wire.decode(packet, Wire.MAX_STATE)
		check(Wire.valid_state(decoded.get("state")), key + " 正常数据")
		for field in ["seat", "round_id", "version", "game_id", "players", "avatars", "online", "ready", "winner", "finished", "countdown"]:
			var invalid := state.duplicate(true)
			invalid.erase(field)
			check(not Wire.valid_state(invalid), key + " 缺少字段 " + field)
		state.ready = [true, "false"]
		check(not Wire.valid_state(state), key + " 错误的准备状态")
		check(not room.act(0, {"type":"unknown", "round_id":1, "version":room.version}), key + " 忽略未知操作")
		check(not room.act(0, {"type":"resign", "round_id":2, "version":room.version}), key + " 忽略其他局的动作")
	var quiz := _room("quiz").view(1)
	quiz.mini.answers = [1,0]
	check(not Wire.valid_state(quiz), "揭晓前不得发送答案")
	var chat := _room("chat").view(1)
	chat.mini.confirmed = [0,1]
	check(not Wire.valid_state(chat), "翻页确认应为布尔值")
	var draw := _room("draw")
	var drawing := draw.view(1)
	drawing.mini.answer = "隐藏词"
	check(not Wire.valid_state(drawing), "猜手不接收答案字段")
	var stroke := []
	stroke.resize(48)
	stroke.fill(1000)
	var ink := {"type":"play", "op":"ink", "color":4, "points":stroke,
		"round_id":1, "step":draw.game.step, "seq":1}
	for i in 400:
		ink.seq = i + 1
		check(draw.act(0, ink), "允许有效线段")
	ink.seq = 401
	check(not draw.act(0, ink), "拒绝超量线段")
	var packet := Wire.encode({"state":draw.view(1)})
	check(packet.size() < Wire.MAX_STATE, "最大画布不超过状态报文上限")
	check(Wire.valid_state(Wire.decode(packet, Wire.MAX_STATE).get("state")), "满画布仍能恢复")
	check(not Wire.valid_text("非法\u001b输入", 12), "拒绝控制字符")
	if failures == 0:
		print("PASS · LAN validation · ",checks," checks · payload ",packet.size()," bytes")
	quit(1 if failures else 0)
