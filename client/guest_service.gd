extends Node
# 仅负责同网的房间与这台设备的游客设置。
signal match_state_changed(snapshot: Dictionary)
signal connection_changed(connected: bool, message: String)

const PlayerProfile := preload("res://arcade/player_profile.gd")
const LanSession := preload("res://lan/session.gd")
const Wire := preload("res://lan/wire.gd")
const NICKNAME_ERROR := "昵称限 1 到 10 个汉字、字母、数字、下划线或短横线"

var profile := ""
var nickname := ""
var shelf_key := ""
var player := PlayerProfile.new()
var lan := LanSession.new()
var in_room := false
var match_connected := false
var _room_generation := 0
var _guest_path := ""


func _ready() -> void:
	add_child(lan)
	lan.updated.connect(_queue_lan)
	lan.ended.connect(_lan_ended)


func configure() -> void:
	# 改昵称和更换头像不影响同一份本机收藏。测试双端分别指定 profile。
	shelf_key = ("guest|" + profile).sha256_text()
	_guest_path = "user://guest-%s.cfg" % shelf_key.left(24)
	player.bind(shelf_key)
	var cfg := ConfigFile.new()
	if cfg.load(_guest_path) == OK:
		var saved: Variant = cfg.get_value("player", "nickname", "")
		if Wire.valid_nickname(saved):
			nickname = saved
	elif profile.is_empty() and FileAccess.file_exists("user://lan-profile.json"):
		# 兼容旧局域网源码构建。仅读取同一应用沙盒中符合新规则的昵称。
		var file := FileAccess.open("user://lan-profile.json", FileAccess.READ)
		if file and file.get_length() <= 512:
			var previous := Wire.decode(file.get_buffer(file.get_length()), 512)
			if Wire.valid_nickname(previous.get("name")):
				enter_guest(previous.name)


func enter_guest(value: String) -> String:
	var trimmed := value.strip_edges()
	if not Wire.valid_nickname(trimmed):
		return NICKNAME_ERROR
	var data := ConfigFile.new()
	data.set_value("player", "nickname", trimmed)
	if data.save(_guest_path) != OK:
		return "无法保存游客资料，请检查本机存储空间"
	nickname = trimmed
	return ""


func choose_avatar(id: String) -> String:
	return "" if player.choose(id) == OK else "头像保存失败，请重试"


func open_lan(ip: String, mode: String, game: String, pool: Array) -> String:
	if in_room or nickname.is_empty():
		return "请先设置昵称并退出当前房间"
	var face := Wire.FACES.find(player.avatar)
	var show := {"name":nickname,"icon":maxi(face,0)}
	_room_generation += 1
	var err: Error
	if ip.is_empty():
		err = lan.create(game, pool, show, mode)
	else:
		err = lan.connect_to(ip, show)
	if err == ERR_UNAVAILABLE:
		return "请连接同一 Wi-Fi，或让一台手机开启热点"
	if err == ERR_INVALID_PARAMETER:
		return "请输入同一 Wi-Fi 或热点内的房主 IP" if ip else "游戏或昵称无效"
	if err != OK:
		return "局域网连接失败，请稍后再试"
	in_room = true
	return ""


func _queue_lan() -> void:
	# 房主点击时会同步收到状态。等本次按钮回调完成再交给界面。
	_receive_lan.call_deferred(_room_generation, lan.status, lan.state)


func _receive_lan(generation: int, phase: String, snapshot: Dictionary) -> void:
	if generation != _room_generation or not in_room:
		return
	match_connected = phase == "online"
	if not snapshot.is_empty():
		# 绘制控件沿用 JSON 的数值类型（如 .find(1.0)）。对局判定仍用严格整数。
		var payload := snapshot
		var drawing: bool = snapshot.game_id == "draw" and snapshot.get("mini") is Dictionary
		if drawing:
			payload = snapshot.duplicate()
			payload.mini = snapshot.mini.duplicate()
			payload.mini.lines = []
		var ui: Dictionary = JSON.parse_string(JSON.stringify(payload))
		if drawing:
			ui.mini.lines = snapshot.mini.lines
		match_state_changed.emit(ui)
	if phase == "paused":
		connection_changed.emit(false, "连接中断，已暂停对局，保留座位 60 秒")


func _lan_ended(message: String) -> void:
	if in_room:
		_room_generation += 1
		match_connected = false
		in_room = false
		connection_changed.emit(false, message)


func leave_room() -> void:
	_room_generation += 1
	in_room = false
	match_connected = false
	lan.stop()


func send_action(action: Dictionary) -> bool:
	return in_room and match_connected and lan.send(action)
