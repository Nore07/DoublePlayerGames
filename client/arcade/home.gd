extends Control

const Schedule := preload("res://arcade/schedule.gd")
const Notices := preload("res://ui/notices.tscn")
const Lan := preload("res://ui/lan_lobby.tscn")
const Preview := preload("res://ui/arcade_match.tscn")
const Catalog := preload("res://arcade/catalog.gd")
const GOMOKU_COVER := preload("res://art/pixel/gomoku-cover.png")

@onready var party := %Party
@onready var details := %Details
@onready var editor := %Editor
var selected_game := ""
var preview: Control
var lan: Control
var notices: Control
var groups: Array = []
var current := 0
var editing := -1
var picked: Array = []


func _ready() -> void:
	get_tree().quit_on_go_back = false
	%About.pressed.connect(_about)
	%LanTab.pressed.connect(_open_lan.bind("gomoku"))
	details.get_node("%LanGame").pressed.connect(func(): _open_lan(selected_game))
	party.get_node("%LanParty").pressed.connect(_open_lan.bind("party"))
	%BoxTab.pressed.connect(show_tab.bind(false))
	%PartyTab.pressed.connect(show_tab.bind(true))
	%GameBox.get_node("%Grid").chosen.connect(show_details)
	details.get_node("%Back").pressed.connect(show_tab.bind(false))
	details.get_node("%PreviewGame").pressed.connect(func(): start_preview([selected_game]))
	party.get_node("%Previous").pressed.connect(_cycle.bind(-1))
	party.get_node("%Next").pressed.connect(_cycle.bind(1))
	party.get_node("%CreateGroup").pressed.connect(_edit.bind(false))
	party.get_node("%EditGroup").pressed.connect(_edit.bind(true))
	party.get_node("%PreviewParty").pressed.connect(_preview_party)
	editor.get_node("%Cancel").pressed.connect(show_tab.bind(true))
	editor.get_node("%Grid").chosen.connect(_pick)
	editor.get_node("%GroupName").text_changed.connect(func(_text): _refresh_picker())
	editor.get_node("%Save").pressed.connect(_save)
	editor.get_node("%Delete").pressed.connect(_confirm_delete)
	show_tab(false)


func _preview_party() -> void:
	var pool: Array = Catalog.FAST if current == 0 else groups[current - 1].games
	start_preview(Schedule.draw_games(pool))


func start_preview(ids: Array) -> void:
	if preview or ids.is_empty():
		return
	preview = Preview.instantiate()
	add_child(preview)
	%SafeMargins.hide()
	preview.closed.connect(_close_preview)
	preview.start(ids)


func _close_preview() -> void:
	remove_child(preview)
	preview.queue_free()
	preview = null
	%SafeMargins.show()


func _about() -> void:
	notices = Notices.instantiate()
	add_child(notices)
	%SafeMargins.hide()
	notices.closed.connect(_close_about)


func _close_about() -> void:
	remove_child(notices)
	notices.queue_free()
	notices = null
	%SafeMargins.show()


func _open_lan(game: String) -> void:
	if lan or preview:
		return
	var pool: Array = Catalog.FAST if current == 0 else groups[current-1].games
	var group_name: String = "全部快节奏" if current == 0 else groups[current-1].title
	lan = Lan.instantiate()
	add_child(lan)
	%SafeMargins.hide()
	lan.closed.connect(_close_lan)
	lan.configure(game, pool, group_name)


func _close_lan() -> void:
	remove_child(lan)
	lan.queue_free()
	lan = null
	%SafeMargins.show()


func _back(system := false) -> void:
	if notices:
		_close_about()
	elif lan:
		lan.back()
	elif preview:
		_close_preview()
	elif editor.visible:
		show_tab(true)
	elif details.visible or party.visible:
		show_tab(false)
	elif system:
		get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready() and is_visible_in_tree():
		_back(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and is_visible_in_tree():
		_back()


func _valid_group(item: Variant) -> bool:
	if not (item is Dictionary and item.get("title") is String and item.get("games") is Array):
		return false
	if item.title.length() > 12 or item.title.is_empty() or item.games.size() < 2:
		return false
	var unique := {}
	for key in item.games:
		if key not in Catalog.GAMES or unique.has(key):
			return false
		unique[key] = true
	return true


func _display(panel: Control) -> void:
	for child in %Pages.get_children():
		child.visible = child == panel
	%Navigation.visible = panel != editor
	%Notice.hide()
	%Scroll.scroll_vertical = 0


func show_tab(is_party: bool) -> void:
	_display(party if is_party else %GameBox)
	%BoxTab.disabled = not is_party
	%PartyTab.disabled = is_party
	for tab in [%BoxTab, %PartyTab]:
		tab.theme_type_variation = &"ActiveTab" if tab.disabled else &"ArcadeTab"
	if is_party:
		_refresh_party()


func show_details(key: String) -> void:
	selected_game = key
	_display(details)
	var gomoku := key == "gomoku"
	var badge := Catalog.icon(key)
	details.get_node("%Badge").texture = badge
	details.get_node("%GameTitle").text = Catalog.title(key)
	details.get_node("%Cover").texture = GOMOKU_COVER if gomoku else badge
	details.get_node("%Tag").text = "单机 · " + Catalog.tag(key)
	details.get_node("%Description").text = Catalog.rules(key)
	details.get_node("%PreviewGame").text = "开始同屏对局" if gomoku else "体验操作"
	details.get_node("%LanGame").text = "局域网联机" if key in ["chat","draw"] else "局域网对战"
	%BoxTab.disabled = false
	%BoxTab.theme_type_variation = &"ArcadeTab"


func _refresh_party() -> void:
	var custom := current != 0
	var pool: Array = groups[current - 1].games if custom else Catalog.FAST
	party.get_node("%GroupName").text = groups[current - 1].title if custom else "全部快节奏"
	party.get_node("%Previous").visible = not groups.is_empty()
	party.get_node("%Next").visible = not groups.is_empty()
	party.get_node("%EditGroup").visible = custom
	var count := pool.size()
	var hint := "随机 5 款不重复" if count >= 5 else "先抽遍，再洗牌补足 5 局"
	party.get_node("%PoolTitle").text = "%d 款候选 · %s" % [count, hint]
	var grid := party.get_node("%Preview") as GridContainer
	grid.columns = 6 if count > 8 else 4
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	for key in pool:
		var item := VBoxContainer.new()
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		item.add_theme_constant_override("separation", 1)
		var image := TextureRect.new()
		image.texture = Catalog.icon(key)
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		image.custom_minimum_size.y = 40 if count > 8 else 51
		item.add_child(image)
		var title := Label.new()
		title.text = Catalog.title(key)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 14 if count > 8 else 15)
		item.add_child(title)
		grid.add_child(item)


func _cycle(direction: int) -> void:
	current = posmod(current + direction, groups.size() + 1)
	_refresh_party()


func _edit(existing: bool) -> void:
	editing = current - 1 if existing else -1
	picked = groups[editing].games.duplicate() if existing else []
	editor.get_node("%Title").text = "编辑游戏组" if existing else "新建游戏组"
	editor.get_node("%GroupName").text = groups[editing].title if existing else ""
	editor.get_node("%Delete").visible = existing
	editor.get_node("%Delete").text = "删除本组"
	_display(editor)
	_refresh_picker()


func _pick(key: String) -> void:
	if key in picked:
		picked.erase(key)
	else:
		picked.append(key)
	_refresh_picker()


func _refresh_picker() -> void:
	editor.get_node("%Grid").select_games(picked)
	editor.get_node("%Count").text = "已选 %d 款" % picked.size()
	editor.get_node("%Save").disabled = picked.size() < 2 or editor.get_node("%GroupName").text.strip_edges().is_empty()
	%Notice.hide()


func _save() -> void:
	var title: String = editor.get_node("%GroupName").text.strip_edges()
	var group := {"title": title, "games": picked.duplicate()}
	if not _valid_group(group):
		return
	for i in groups.size():
		if i != editing and groups[i].title == title:
			%Notice.text = "已有同名游戏组，请换一个名字"
			%Notice.show()
			return
	if editing < 0:
		groups.append(group)
		current = groups.size()
	else:
		groups[editing] = group
		current = editing + 1
	show_tab(true)


func _confirm_delete() -> void:
	if editing < 0:
		return
	var button := editor.get_node("%Delete") as Button
	if button.text != "确认删除":
		button.text = "确认删除"
		return
	groups.remove_at(editing)
	current = 0
	show_tab(true)
