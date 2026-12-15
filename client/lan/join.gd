extends ColorRect

signal submitted(code: String)
signal cancelled

var pending := false

const Discovery := preload("res://lan/discovery.gd")
const Catalog := preload("res://arcade/catalog.gd")
var finder := Discovery.new()
var port := Discovery.PORT
var local_test := false
var started := 0
var searching := false


func _ready() -> void:
	%Cancel.pressed.connect(func(): cancelled.emit())
	%Join.pressed.connect(_submit)
	%RoomCode.text_submitted.connect(func(_text): _submit())
	%RoomCode.text_changed.connect(_changed)
	%Card.custom_minimum_size.x = minf(376, size.x - 32)
	started = Time.get_ticks_msec()
	searching = finder.search(port+1,local_test) == OK
	if not searching:
		%Searching.text = "自动搜索不可用，请手动输入地址"
	elif not local_test and Discovery.addresses().is_empty():
		%Searching.text = "尚未检测到局域网，请先连接 Wi-Fi"


func _exit_tree() -> void:
	finder.stop()


func fit_keyboard(covered: int) -> void:
	%Rooms.visible = covered <= 0
	%Description.visible = size.y-covered > 380
	var bottom := -clampi(covered, 0, maxi(0, int(size.y) - 260))
	if %Center.offset_bottom != bottom:
		%Center.offset_bottom = bottom


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if finder.pump(now):
		_list_rooms()
	if searching and finder.found.is_empty() and now-started >= 4500:
		%Searching.text = "还在搜索…请确认好友已开房"


func _list_rooms() -> void:
	for row in %List.get_children():
		%List.remove_child(row)
		row.queue_free()
	%Searching.visible = finder.found.is_empty()
	%Scroll.visible = not finder.found.is_empty()
	%Scroll.custom_minimum_size.y = mini(2, finder.found.size()) * 74
	for ip in finder.found:
		var room: Dictionary = finder.found[ip]
		var row := Button.new()
		var title := "五局派对" if room.game == "party" else Catalog.title(room.game)
		row.text = "%s · %s\n%s" % [room.owner.name, title, ip]
		row.custom_minimum_size.y = 68
		row.clip_text = true
		row.add_theme_font_size_override("font_size",16)
		row.theme_type_variation = &"ArcadeTab"
		row.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		row.pressed.connect(_pick.bind(ip))
		%List.add_child(row)


func _pick(ip: String) -> void:
	%RoomCode.text = ip
	_submit()


func _changed(value: String) -> void:
	%Join.disabled = pending or value.strip_edges().is_empty()
	_feedback("")


func _submit() -> void:
	if pending:
		return
	var ip: String = %RoomCode.text.strip_edges()
	if not Discovery.allowed(ip,local_test):
		_feedback("请输入同一 Wi-Fi 或热点内的房主 IP")
		return
	pending = true
	%Join.disabled = true
	%RoomCode.editable = false
	%Join.text = "加入中…"
	submitted.emit(ip)



func retry(message: String) -> void:
	pending = false
	%RoomCode.editable = true
	%Cancel.disabled = false
	%Join.text = "加入房间"
	_changed(%RoomCode.text)
	_feedback(message)
	%RoomCode.grab_focus()
	%RoomCode.select_all()


func _feedback(message: String) -> void:
	%Feedback.text = message
	%Feedback.visible = not message.is_empty()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if not pending:
			cancelled.emit()


func _gui_input(event: InputEvent) -> void:
	if not pending and event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if not %Card.get_global_rect().has_point(event.global_position):
			accept_event()
			cancelled.emit()
