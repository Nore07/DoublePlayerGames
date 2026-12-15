extends Node

signal updated
signal ended(reason: String)

const Discovery := preload("res://lan/discovery.gd")
const Wire := preload("res://lan/wire.gd")
const Room := preload("res://lan/room.gd")
const Catalog := preload("res://arcade/catalog.gd")
const TIMEOUT := 5500
const GRACE := 60000

var port := Discovery.PORT
var local_test := false
var status := "idle"
var hosting := false
var state := {}
var peer: ENetMultiplayerPeer
var room: Room
var beacon := Discovery.new()
var address := ""
var profile := {}
var discovery_ok := true
var lag := 0
var _token := ""
var _remote := 0
var _pending := 0
var _pending_since := 0
var _hello_sent := false
var _clock := 0
var _last_packet := 0
var _last_ping := 0
var _started := 0
var _stamp := ""
var _retry_at := 0
var _expires := 0
var _seq := 0
var _input_count := 0
var _input_start := 0


func _ready() -> void:
	_clock = Time.get_ticks_msec()


func _process(_delta: float) -> void:
	pump(Time.get_ticks_msec())


func _exit_tree() -> void:
	stop()


func create(id: String, choices: Array, player: Dictionary, mode := "fast") -> Error:
	if mode not in ["fast","normal"] or (not choices.is_empty() and (id!="party" or choices.size()<2)):
		return ERR_INVALID_PARAMETER
	if not local_test and Discovery.addresses().is_empty():
		return ERR_UNAVAILABLE
	if not Wire.valid_profile(player) or (id != "party" and id not in Catalog.GAMES):
		return ERR_INVALID_PARAMETER
	var unique := {}
	for key in choices:
		if key not in Catalog.GAMES or unique.has(key):
			return ERR_INVALID_PARAMETER
		unique[key] = true
	stop()
	hosting = true
	profile = player
	peer = ENetMultiplayerPeer.new()
	peer.set_bind_ip(Discovery.LOOPBACK if local_test else "0.0.0.0")
	var err := peer.create_server(port,1)
	if err != OK:
		peer = null
		return err
	peer.peer_connected.connect(_arrived)
	peer.peer_disconnected.connect(_departed)
	room = Room.new(id,choices,player,mode)
	status = "waiting"
	discovery_ok = beacon.share(port+1,id,player,local_test) == OK
	_publish()
	return OK


func connect_to(ip: String, player: Dictionary) -> Error:
	if not Discovery.allowed(ip,local_test) or not Wire.valid_profile(player):
		return ERR_INVALID_PARAMETER
	stop()
	address = ip
	profile = player
	status = "connecting"
	_started = _clock
	var err := _dial()
	if err != OK:
		stop()
		return err
	updated.emit()
	return OK


func _dial() -> Error:
	if not Discovery.allowed(address,local_test):
		return ERR_UNAVAILABLE
	peer = ENetMultiplayerPeer.new()
	if local_test:
		peer.set_bind_ip(Discovery.LOOPBACK)
	_hello_sent = false
	_pending_since = _clock
	_remote = 1
	var err := peer.create_client(address,port)
	if err != OK:
		peer = null
	return err


func _arrived(id: int) -> void:
	var ip := peer.get_peer(id).get_remote_address().trim_prefix("::ffff:")
	if _remote or _pending or not Discovery.allowed(ip,local_test):
		peer.disconnect_peer(id)
		return
	_pending = id
	_pending_since = _clock


func _departed(id: int) -> void:
	if id == _pending:
		_pending = 0
	if id == _remote:
		_remote = 0
		_pause()


func _send(to: int, value: Dictionary) -> void:
	if peer == null or to == 0 or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return
	peer.set_target_peer(to)
	peer.put_packet(Wire.encode(value))


func _accept(id: int, msg: Dictionary) -> void:
	if id != _pending or msg.get("type") != "hello":
		return
	if msg.get("version") != Wire.VERSION or not Wire.valid_profile(msg.get("profile")):
		_reject(id, "请使用相同版本的局域网客户端")
		return
	if msg.get("token") != _token:
		_reject(id,"房间已被占用或已结束")
		return
	if not _token.is_empty() and msg.profile != room.players[1]:
		_reject(id,"座位信息不匹配")
		return
	if _token.is_empty():
		_token = Crypto.new().generate_random_bytes(24).hex_encode()
		room.join(msg.profile)
	else:
		# 重连后的首帧必须重新校准倒计时，即使暂停时没有人行动。
		room.version += 1
	_pending = 0
	_remote = id
	_last_packet = _clock
	_last_ping = 0
	_seq = 0
	_input_count = 0
	_expires = 0
	status = "online"
	beacon.stop()
	_send(id,{"type":"welcome","token":_token,"version":Wire.VERSION})
	_publish()


func _reject(id: int, reason: String) -> void:
	_send(id,{"type":"bye","reason":reason})
	peer.host.flush()
	_pending = 0
	peer.disconnect_peer(id)


func _publish(ink: Array = []) -> void:
	state = room.view(0)
	_stamp = room.stamp()
	if status == "online":
		if ink.is_empty():
			_send(_remote,{"type":"state","state":room.view(1,lag),"lag":lag,"stamp":_stamp})
		else:
			_send(_remote,{"type":"ink","stamp":_stamp,"line":ink,"version":room.version,
				"seq":room.last_seq[1],"left":state.turn_remaining_ms})
	updated.emit()


func send(action: Dictionary) -> bool:
	if status != "online" or state.is_empty():
		return false
	if hosting:
		var normalized := Wire.decode(Wire.encode(action),Wire.MAX_INPUT)
		if normalized.is_empty():
			return false
		_apply(0,normalized,_stamp)
	else:
		_seq += 1
		_send(1,{"type":"input","seq":_seq,"stamp":_stamp,"action":action})
	return true


func _apply(seat: int, action: Dictionary, stamp: String) -> void:
	if stamp != room.stamp() or not room.act(seat,action,lag if seat == 1 else 0):
		if seat == 1:
			_send(_remote,{"type":"state","state":room.view(1,lag),"lag":lag,"stamp":room.stamp()})
		else:
			updated.emit()
		return
	if room.current() == "draw" and action.get("op") == "ink" and action.get("type") == "play":
		_publish(room.game.lines.back())
	else:
		_publish()


func _receive(id: int, message: Dictionary) -> void:
	if hosting and id == _pending:
		_accept(id,message)
		return
	if id != _remote or message.is_empty():
		return
	var kind: Variant = message.get("type")
	if kind == "bye":
		_end("好友已离开房间" if hosting else "房间已关闭或无法加入，请核对版本和地址")
		return
	if not hosting and kind == "welcome" and status in ["connecting","paused"]:
		var key: Variant = message.get("token")
		if message.get("version") == Wire.VERSION and key is String and key.length() == 48:
			if _token.is_empty() or _token == key:
				_token = key
				_seq = 0
				_last_packet = _clock
				# 收到完整状态前仍冻结输入。
		return
	if not hosting and kind == "state" and not _token.is_empty():
		if not Wire.valid_state(message.get("state")) or not message.get("lag") is int or not message.get("stamp") is String:
			_end("收到不兼容的房间数据")
			return
		if not state.is_empty() and (message.state.version < state.version or
				(message.state.round_id == state.round_id and state.game_id != message.state.game_id)):
			_end("房间对局不一致，请重新加入")
			return
		_stamp = message.stamp
		lag = clampi(message.lag,0,120)
		_expires = 0
		status = "online"
		state = message.state
		_last_packet = _clock
		updated.emit()
		return
	if status != "online":
		return
	_last_packet = _clock
	if hosting:
		if kind == "pong" and message.get("at") == _last_ping:
			lag = clampi((_clock-_last_ping)/2,0,120)
		elif kind == "input" and message.get("seq") == _seq+1:
			if _clock - _input_start >= 1000:
				_input_start = _clock
				_input_count = 0
			_input_count += 1
			if _input_count > 100 or not message.get("action") is Dictionary or not message.get("stamp") is String:
				_end("操作过于频繁或格式错误，房间已关闭")
				return
			_seq += 1
			_apply(1,message.action,message.stamp)
	elif kind == "ping" and message.get("at") is int:
		_send(1,{"type":"pong","at":message.at})
	elif kind == "ink" and state.game_id == "draw" and state.mini is Dictionary and state.mini.phase == "play":
		if message.get("stamp") != _stamp or not Wire.valid_line(message.get("line")) or state.mini.lines.size()>=400 \
				or message.get("version") != state.version+1 or not message.get("seq") is int or not message.get("left") is int:
			_end("画布已不同步，请重新开房")
			return
		state = state.duplicate(true)
		state.mini.lines.append(message.line)
		state.version = message.version
		state.last_seq = message.seq
		state.turn_remaining_ms = clampi(message.left,0,40000)
		updated.emit()


func pump(now: int) -> void:
	var delta := maxi(0,now-_clock)
	_clock = now
	if status in ["idle","ended"]:
		return
	if status == "paused" and _clock >= _expires:
		_end("重连超时，请重新创建房间")
		return
	if status == "connecting" and _clock - _started > 6500:
		_end("连接超时，请检查热点、房主 IP 和房间人数")
		return
	if hosting and status == "waiting":
		beacon.pump(now)
	if status == "online":
		if _clock - _last_packet > TIMEOUT:
			_pause()
		elif hosting:
			if room.tick(delta):
				_publish()
			if now - _last_ping >= 900:
				_last_ping = now
				_send(_remote,{"type":"ping","at":now})
	if peer == null:
		if not hosting and status == "paused" and now >= _retry_at:
			_retry_at = now+1200
			_dial()
		return
	if peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED:
		peer.poll()
	if peer == null:
		return
	if not hosting:
		var connection := peer.get_connection_status()
		if connection == MultiplayerPeer.CONNECTION_DISCONNECTED:
			if status == "online":
				_pause()
			elif status == "paused":
				_reset_dial()
			else:
				_end("无法加入，请确认房间未满、地址正确")
			return
		if not _hello_sent and connection == MultiplayerPeer.CONNECTION_CONNECTED:
			_hello_sent = true
			_send(1,{"type":"hello","version":Wire.VERSION,"profile":profile,"token":_token})
		if status == "paused" and now-_pending_since > 2800:
			_reset_dial()
			return
	elif _pending and now-_pending_since > 3200:
		_reject(_pending,"握手超时")
	for i in mini(64,peer.get_available_packet_count()):
		if not peer:
			break
		var sender := peer.get_packet_peer()
		var message := Wire.decode(peer.get_packet(),Wire.MAX_INPUT if hosting else Wire.MAX_STATE)
		_receive(sender,message)


func _pause() -> void:
	if status != "online":
		return
	status = "paused"
	_expires = _clock + GRACE
	if hosting:
		room.version += 1
		state = room.view(0)
		if _remote:
			var old := _remote
			_remote = 0
			peer.disconnect_peer(old,true)
	else:
		_reset_dial()
		state = state.duplicate()
	state.online = [state.seat]
	updated.emit()


func _reset_dial() -> void:
	if peer:
		peer.close()
	peer = null
	_retry_at = _clock+750


func seconds_left() -> int:
	return maxi(0,ceili((_expires-_clock)/1000.0))


func _end(reason: String) -> void:
	stop(false)
	status = "ended"
	ended.emit(reason)


# 等可靠消息被对端确认再关闭。直接 close 会让对端先收到断开事件并丢弃离房消息。
static func _drain(connection: ENetMultiplayerPeer, id: int, tree: SceneTree) -> void:
	var endpoint := connection.get_peer(id)
	if not endpoint:
		connection.close()
		return
	endpoint.peer_disconnect_later()
	connection.host.flush()
	var until := Time.get_ticks_msec()+650
	while Time.get_ticks_msec() < until and connection.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
		if endpoint.get_state() == ENetPacketPeer.STATE_DISCONNECTED:
			break
		await tree.process_frame
		connection.poll()
	connection.close()


func stop(notify := true) -> void:
	if peer:
		if hosting:
			peer.peer_connected.disconnect(_arrived)
			peer.peer_disconnected.disconnect(_departed)
		if notify and status == "online" and _remote and is_inside_tree() and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED:
			_send(_remote,{"type":"bye"})
			_drain(peer,_remote,get_tree())
		else:
			peer.close()
	peer = null
	room = null
	beacon.stop()
	status = "idle"
	hosting = false
	state = {}
	profile = {}
	address = ""
	_stamp = ""
	_token = ""
	_pending = 0
	_remote = 0
	_seq = 0
	_expires = 0
	lag = 0
