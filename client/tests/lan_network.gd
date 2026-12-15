extends SceneTree

const Catalog = preload("res://arcade/catalog.gd")
const Discovery = preload("res://lan/discovery.gd")
const Session = preload("res://lan/session.gd")
const Wire = preload("res://lan/wire.gd")
const A := {"name":"糖豆","icon":2}
const B := {"name":"奶糖兔","icon":5}
const LOCAL := "127.0.0.1"
var port := 0
var host
var friend
var now := 1000


func _initialize() -> void:
	call_deferred("_run")


func _make():
	var link = Session.new()
	link.port = port
	link.local_test = true
	root.add_child(link)
	link.set_process(false)
	link.pump(now)
	return link


func _pump(count := 6) -> void:
	for i in count:
		now += 10
		host.pump(now)
		friend.pump(now)
		await process_frame


func _send(player, data: Dictionary) -> void:
	var state: Dictionary = player.state
	data.merge({"round_id":state.round_id, "version":state.version})
	if data.type == "play":
		data.merge({"seq":state.last_seq+1,"step":state.mini.step})
	assert(player.send(data))
	await _pump()


func _connect(key: String) -> void:
	assert(host.create(key,[],A,"fast")==OK)
	assert(friend.connect_to(LOCAL,B)==OK)
	await _pump(18)
	assert(host.status=="online" and friend.status=="online",key)
	assert(host.state.players==["糖豆","奶糖兔"] and host.state.players==friend.state.players)
	assert(host.state.avatars==["fox","frog"] and host.state.seat==0 and friend.state.seat==1)


func _start() -> void:
	await _send(host,{"type":"ready"})
	assert(friend.state.ready==[0])
	await _send(friend,{"type":"ready"})
	if host.state.game_id!="gomoku":
		assert(host.state.countdown and friend.state.countdown)
		now += 3000
		await _pump()
	assert(host.state.started and friend.state.started and not friend.state.countdown)


func _run() -> void:
	port = randi_range(48000,59000)
	seed(5300)
	host = _make()
	friend = _make()
	for addr in ["8.8.8.8","0.0.0.0","172.32.1.2","127.0.0.1","::1","host.invalid","192.168.0.01","192.168.1.1:80","10.0.0.256","255.255.255.255"]:
		assert(not Discovery.local_ip(addr))
		if addr!=LOCAL:
			assert(friend.connect_to(addr,B)==ERR_INVALID_PARAMETER)
	for addr in ["192.168.3.1","10.3.2.1","172.31.6.8","169.254.2.1"]:
		assert(Discovery.local_ip(addr))
	assert(Discovery.bridge_links("192.168.43.1/24,10.0.0.5/20,198.51.100.7/24,172.16.1.1/0,") == {"192.168.43.1":24,"10.0.0.5":20})
	assert(Discovery.bridge_links("foo/bad,10.0.0.1/25x") == {})
	assert(Discovery.same_link("192.168.42.99",{"192.168.42.1":24}))
	assert(not Discovery.same_link("192.168.41.99",{"192.168.42.1":24}))
	assert(not Discovery.same_link("192.168.42.255",{"192.168.42.1":24}))
	assert(Discovery.broadcasts({"192.168.42.1":24,"10.0.12.14":22, "10.1.1.1":32}) == ["192.168.42.255","10.0.15.255"])
	assert(Discovery.same_link("10.4.5.8",{"10.4.12.2":16}))
	assert(not Wire.valid_profile({"name":"abc","icon":0,"token":"hidden"}))
	assert(host.create("party",["maze"],A,"normal")!=OK)
	assert(host.create("gomoku",[],A,"normal")==OK)
	var finder = Discovery.new()
	assert(finder.search(port+1,true)==OK)
	for i in 35:
		finder.pump(now)
		await _pump(1)
		if finder.found.has(LOCAL):
			break
	assert(finder.found[LOCAL].owner == A)
	finder.stop()
	assert(friend.connect_to(LOCAL,B)==OK)
	await _pump(16)
	var third = _make()
	third.connect_to(LOCAL,A)
	for i in 12:
		third.pump(now)
		await _pump(1)
	assert(third.status!="online" and host.state.players[1]==B.name)
	third.stop(false)
	third.queue_free()
	await _start()
	await _send(friend,{"type":"move","row":5,"col":4})
	assert(host.state.last_move==null)
	for i in 9:
		await _send(host if i%2==0 else friend,{"type":"move","row":7+i%2,"col":2+i/2})
		assert(host.state.board==friend.state.board and host.state.last_move==[i%2,7+i%2,2+i/2])
		if i==3:
			friend.peer.close()
			await _pump(4)
			assert(friend.status=="paused" and friend.state.online==[1])
			for j in 120:
				now += 90
				await _pump(1)
				if friend.status=="online":
					break
			assert(host.status=="online" and friend.status=="online")
			assert(host.state.board==friend.state.board and host.state.last_move==[1,8,3])
	assert(host.state.finished and friend.state.winner==0)
	await _start()
	assert(friend.state.black==1 and friend.state.last_move==null)
	friend.stop()
	await _pump(15)
	assert(host.status=="ended" and host.profile.is_empty() and friend.address.is_empty())
	host.stop(false)
	await _connect("draw")
	await _start()
	assert(not friend.state.mini.has("answer") and not host.state.mini.has("words"))
	for j in 10:
		await _send(host,{"type":"play","op":"ink","points":[0,0,j,10],"color":1})
	assert(friend.state.mini.lines.size()==10 and host.state.mini.lines==friend.state.mini.lines)
	await _send(host,{"type":"play","op":"clear"})
	assert(friend.state.mini.lines==[])
	host.stop()
	await _pump(15)
	assert(friend.status=="ended")
	friend.stop(false)
	for id in Catalog.GAMES:
		await _connect(id)
		await _start()
		if id=="penguin":
			await _send(friend,{"type":"play","dx":-405,"dy":323})
			assert(not host.state.mini.has("aim"))
			await _send(host,{"type":"play","dx":341,"dy":314})
			assert(friend.state.mini.frames.size()>1 and friend.state.mini.phase=="replay")
		await _send(host,{"type":"resign"})
		assert(host.state.finished and friend.state.finished and host.state.winner==friend.state.winner,id)
		friend.stop(false)
		host.stop(false)
	await _connect("party")
	await _start()
	friend.peer.close()
	await _pump(4)
	now += 62000
	await _pump()
	assert(friend.status=="ended")
	host.stop(false)
	friend.stop(false)
	print("PASS: local discovery, ENet, LAN-only inputs, privacy, both seats, reconnect, rematch, leave, timeout, 30 games")
	quit()
