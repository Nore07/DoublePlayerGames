extends SceneTree

const Address := "127.0.0.1"
var Session
var Discovery
var host
var guest
var errors := 0
var port := 0
var clock_ms := 1000
var checks := 0


func _initialize() -> void:
	call_deferred("_run")


func expect(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		printerr("FAIL: ", why)


func pump(frames := 4) -> void:
	for frame in frames:
		clock_ms += 10
		host.pump(clock_ms)
		guest.pump(clock_ms)
		await process_frame


func _make():
	var link = Session.new()
	link.port = port
	link.local_test = true
	root.add_child(link)
	link.set_process(false)
	link.pump(clock_ms)
	return link


func _run() -> void:
	Session = load("res://lan/session.gd")
	Discovery = load("res://lan/discovery.gd")
	if not Session or not Discovery or not Session.can_instantiate():
		quit(1)
		return
	seed(150)
	port = randi_range(50000,59000)
	for ip in ["10.4.5.6","192.168.1.8","172.31.255.4",Address]:
		expect(Discovery.local_ip(ip), "局域网地址")
	for ip in ["","0.0.0.0","255.255.255.255","172.32.2.1","192.168.0.300","host.invalid","8.8.8.8","10.0.0.1:21"]:
		expect(not Discovery.local_ip(ip), "拒绝非本地地址")
	host = _make()
	guest = _make()
	var cat := {"name":"橘子","icon":8}
	var bunny := {"name":"白糖","icon":9}
	expect(host.create("gomoku",[],cat) == OK, "建房")
	var finder = Discovery.new()
	expect(finder.search(port+1,true) == OK, "搜索")
	for i in 40:
		finder.pump(clock_ms)
		await pump(1)
		if not finder.found.is_empty():
			break
	expect(finder.found.has(Address) and finder.found[Address].game == "gomoku", "发现房间")
	finder.stop()
	expect(guest.connect_to(Address,bunny) == OK, "开始连接")
	await pump(30)
	expect(host.status == "online" and guest.status == "online", "双方连通")
	if errors:
		quit(1)
		return
	expect(guest.state.seat == 1 and host.state.seat == 0, "区分座位")
	expect(guest.state.players == host.state.players, "昵称头像")
	var extra = _make()
	extra.connect_to(Address,cat)
	for i in 15:
		extra.pump(clock_ms)
		await pump(1)
	expect(extra.status != "online" and host.state.players[1].name == "白糖", "房满不占座")
	extra.stop()
	extra.queue_free()
	guest.send({"op":"ready"})
	host.send({"op":"ready"})
	await pump(8)
	expect(host.state.phase == "countdown" and guest.state.phase == "countdown", "双方准备")
	clock_ms += 3000
	await pump(10)
	expect(guest.state.phase == "play", "倒计时同步")
	guest.send({"row":5,"col":3})
	await pump()
	expect(host.state.data.moves == 0, "非本人回合")
	for i in 9:
		var side = host if i%2 == 0 else guest
		side.send({"row":7+i%2,"col":2+i/2})
		await pump(5)
		expect(host.state.data.grid == guest.state.data.grid and host.state.data.moves == i+1, "双方棋盘一致")
		if i == 3:
			guest.peer.close()
			await pump(8)
			expect(guest.status == "paused", "断线进入重试")
			for j in 100:
				clock_ms += 90
				await pump(1)
				if guest.status == "online":
					break
			expect(host.status == "online" and guest.status == "online", "自动重连")
			expect(host.state.data.moves == 4 and host.state.data.grid == guest.state.data.grid, "原盘面重连")
	expect(host.state.phase == "result" and guest.state.history[0].winner == 0, "双方结算")
	guest.send({"op":"ready"})
	host.send({"op":"ready"})
	await pump(8)
	clock_ms += 3000
	await pump(10)
	expect(guest.state.data.black == 1 and guest.state.data.moves == 0, "再来一局换先清盘")
	guest.stop()
	await pump(20)
	expect(host.status == "ended", "主动离开")
	host.stop()
	expect(host.create("draw",[],cat) == OK, "释放端口后重新建房")
	guest.connect_to(Address,bunny)
	await pump(30)
	host.send({"op":"ready"})
	guest.send({"op":"ready"})
	await pump(10)
	clock_ms += 3000
	await pump(6)
	expect(not guest.state.data.has("answer") and host.state.data.has("answer"), "猜词遮挡")
	for i in 15:
		host.send({"op":"ink","color":1,"points":[50,100,200,i]})
	await pump(10)
	expect(guest.state.data.lines.size() == 15 and guest.state.data.lines == host.state.data.lines, "增量笔迹")
	host.send({"op":"clear"})
	await pump()
	expect(guest.state.data.lines.is_empty(), "同步清空")
	host.stop()
	await pump(15)
	expect(guest.status == "ended", "房主解散")
	guest.stop()
	await _all_games(cat,bunny)
	await _timeout_test(cat,bunny)
	if errors == 0:
		print("PASS · LAN network · ", checks, " checks · discovery, ENet, reconnect, rematch, drawing")
	quit(1 if errors else 0)


func _command(seat: int, action: Dictionary) -> void:
	var sender = host if seat == 0 else guest
	sender.send(action)
	await pump(4)


func _advance(ms: int) -> void:
	while ms > 0:
		var delta := mini(ms,2000)
		clock_ms += delta-30
		await pump(3)
		ms -= delta
	await pump(3)


func _all_games(cat: Dictionary, bunny: Dictionary) -> void:
	var catalog = load("res://arcade/catalog.gd")
	for id in catalog.GAMES.keys()+["party"]:
		expect(host.create(id,["rhythm","kitchen"],cat) == OK,"再次建房 "+id)
		expect(guest.connect_to(Address,bunny) == OK,"再次连接 "+id)
		await pump(12)
		for i in (5 if id == "party" else 1):
			await _command(1,{"op":"ready"})
			await _command(0,{"op":"ready"})
			await _advance(3100)
			expect(host.status == "online" and guest.status == "online", "消息格式 "+id)
			if guest.status != "online":
				return
			expect(host.state.phase == "play" and guest.state.game == host.state.game,"双人开局 "+id)
			match host.state.game:
				"gomoku":
					await _command(0,{"op":"resign"})
				"maze","puzzle","odd","kitchen","rhythm","jump":
					await _advance(host.state.duration)
				"ice":
					for turn in 6:
						await _command(turn%2,{"dx":0,"dy":-880})
						expect(guest.state.data.phase == "replay","六球回放")
						await _advance(2300)
				"light":
					for n in 5:
						await _command(0,{"op":"tap"})
						await _command(1,{"op":"tap"})
						await _advance(1500)
				"chat","quiz":
					for n in 5:
						var chat: bool = host.state.game == "chat"
						await _command(0,{"text":"我的回答"} if chat else {"answer":0,"guess":1})
						expect(not guest.state.data.has("answers") and not guest.state.data.has("mine"), "单方回答保密")
						await _command(1,{"text":"另一个回答"} if chat else {"answer":1,"guess":0})
						expect(host.state.data.answers == guest.state.data.answers,"揭晓一致")
						await _command(0,{"op":"next"})
						await _command(1,{"op":"next"})
				"draw":
					for n in 4:
						var artist = host if n%2 == 0 else guest
						var viewer = guest if n%2 == 0 else host
						var index: int = viewer.state.data.words.find(artist.state.data.answer)
						expect(not viewer.state.data.has("answer") and index >= 0,"交替猜画")
						await _command(n%2,{"op":"ink","points":[1,1,900,900],"color":3})
						expect(viewer.state.data.lines.size()==1,"画笔双向同步")
						await _command(1-n%2,{"op":"guess","index":index})
						await _advance(2200)
			expect(host.state.phase == "result" and guest.state.phase == "result","两端结算 "+id)
			expect(host.state.history == guest.state.history and guest.state.history.size() == i+1,"明细一致 "+id)
		guest.stop()
		await pump(8)
		host.stop()


func _timeout_test(cat: Dictionary, bunny: Dictionary) -> void:
	expect(host.create("draw",[],cat) == OK,"测试全量恢复")
	guest.connect_to(Address,bunny)
	await pump(14)
	await _command(0,{"op":"ready"})
	await _command(1,{"op":"ready"})
	await _advance(3100)
	var stroke := []
	stroke.resize(48)
	stroke.fill(1000)
	for i in 400:
		host.room.act(0,{"op":"ink","color":0,"points":stroke},host.room.stamp())
	guest.peer.close()
	await pump(10)
	for attempt in 120:
		clock_ms += 80
		await pump(1)
		if guest.status == "online":
			break
	expect(guest.status == "online" and guest.state.data.lines.size() == 400,"断线后最大画布通过 ENet 恢复")
	guest.stop(false)
	await pump(10)
	clock_ms += 5700
	await pump(2)
	expect(host.status == "paused" and host.seconds_left() > 0, "房主保留座位")
	var ms: int = host.room.round_game.ms
	clock_ms += 30000
	await pump(2)
	expect(host.room.round_game.ms == ms, "等待重连时冻结计时")
	clock_ms += 31000
	await pump(2)
	expect(host.status == "ended" and host.peer == null and host.room == null, "超时关闭房间")
	guest.connect_to(Address,bunny)
	clock_ms += 6800
	await pump(2)
	expect(guest.status == "ended" and guest.peer == null,"连接超时释放套接字")
