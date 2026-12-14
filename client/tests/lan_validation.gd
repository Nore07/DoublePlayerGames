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
	var room := Room.new(game,[],{"name":"房主","icon":8})
	room.join({"name":"好友","icon":9})
	room.act(0,{"op":"ready"},room.stamp())
	room.act(1,{"op":"ready"},room.stamp())
	room.tick(3000)
	return room


func _initialize() -> void:
	seed(9981)
	for name in ["","    ","小猫\n","小猫\t","昵称超过十个字符不能使用","小猫\u202e","小猫\u2066"]:
		check(not Wire.valid_profile({"name":name,"icon":8}),"拒绝异常昵称")
	for bad in ['[]','{"i":1.25}','{"i":1e50}','{"i":[[[[[[[[[[[0]]]]]]]]]]]}','{"i":"%s"}' % "a".repeat(180)]:
		check(Wire.decode(bad.to_utf8_buffer(),512).is_empty(),"拒绝无效数据")
	check(Wire.decode(Wire.encode({"text":"测试"}),4).is_empty(),"包长限制")
	for key in Catalog.GAMES:
		var room := _room(key)
		var state := room.view(1)
		var decoded := Wire.decode(Wire.encode(state),Wire.MAX_STATE)
		check(Wire.valid_state(decoded),key+" 正常数据")
		for field in state:
			var invalid := state.duplicate(true)
			invalid.erase(field)
			check(not Wire.valid_state(invalid),key+" 缺少字段 "+field)
		state.ready = [true, "false"]
		check(not Wire.valid_state(state),key+" 错误的准备状态")
		state = room.view(1)
		state.phase = "result"
		check(not Wire.valid_state(state),key+" 缺少结算")
		state = room.view(1)
		state.stamp = "play/888/999"
		check(not Wire.valid_state(state),key+" 阶段和局号不一致")
	var cards := _room("quiz")
	var quiz := cards.view(1)
	quiz.data.confirmed = [0,1]
	check(not Wire.valid_state(quiz),"翻页确认应为布尔值")
	quiz = cards.view(1)
	quiz.data.answers = [1,0]
	check(not Wire.valid_state(quiz),"揭晓前不得发送答案")
	var draw := _room("draw")
	var drawing := draw.view(1)
	drawing.data.answer = "隐藏词"
	check(not Wire.valid_state(drawing),"猜手不接收答案字段")
	var stroke := []
	stroke.resize(48)
	stroke.fill(1000)
	for i in 400:
		draw.act(0,{"op":"ink","color":4,"points":stroke},draw.stamp())
	check(not draw.act(0,{"op":"ink","color":4,"points":stroke},draw.stamp()),"拒绝超量线段")
	var packet := Wire.encode(draw.view(1))
	check(packet.size() < Wire.MAX_STATE,"最大画布不超过状态报文上限")
	check(Wire.valid_state(Wire.decode(packet,Wire.MAX_STATE)),"满画布仍能恢复")
	var chat := _room("chat")
	check(not chat.act(0,{"text":"错误\u001b输入"},chat.stamp()),"拒绝控制字符")
	check(not chat.act(0,{"text":"文字","op":"unknown"},chat.stamp()),"忽略未知操作")
	for key in ["gomoku","maze","puzzle","odd","jump","light","rhythm","ice","draw","chat","quiz","kitchen"]:
		var room := _room(key)
		check(not room.act(0,{"op":"unknown","index":0,"row":0,"col":1,"a":0,"b":1,"dx":0,"dy":-100,"text":"a","answer":1,"guess":1},room.stamp()),key+" 仅允许本游戏的操作")
	if failures == 0:
		print("PASS · LAN validation · ",checks," checks · payload ",packet.size()," bytes")
	quit(1 if failures else 0)
