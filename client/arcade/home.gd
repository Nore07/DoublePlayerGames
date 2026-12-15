extends Control

signal create_requested(game_id: String, pool: Array)
signal practice_requested(key: String, pool: Array)
signal tab_changed(party: bool)
signal confirm_delete(group: String, remove: Callable)

const Catalog := preload("res://arcade/catalog.gd")
const GOMOKU_COVER := preload("res://art/pixel/gomoku-cover.png")

@onready var party := %Party
@onready var details := %Details
@onready var editor := %Editor
@onready var box := %GameBox
var favorites: Array = []
var category := "全部游戏"
var random_pick := false
var last_roll := ""
var selected_game := ""
var profile := ""
var group_path := ""
var groups: Array = []
var current := 0
var editing := -1
var picked: Array = []


func configure(storage_key: String, party_first: bool, nickname: String) -> void:
	profile = storage_key
	group_path = "user://groups-%s.cfg" % storage_key.left(24)
	var config := ConfigFile.new()
	if config.load(group_path) == OK:
		var saved: Variant = config.get_value(profile, "groups", [])
		if saved is Array:
			for item in saved:
				if _valid_group(item):
					groups.append(item)
		current = clampi(int(config.get_value(profile, "current", 0)), 0, groups.size())
		var ids: Variant = config.get_value(profile, "favorites", [])
		if ids is Array:
			for key in ids:
				if key is String and key in Catalog.GAMES and key not in favorites:
					favorites.append(key)
	%ProfileButton.text = nickname
	%ProfileButton.accessibility_name = "我的资料 · " + %ProfileButton.text
	if %ProfileButton.text.length() > 6:
		%ProfileButton.add_theme_font_size_override("font_size", 16)
	%BoxTab.pressed.connect(show_tab.bind(false))
	%PartyTab.pressed.connect(show_tab.bind(true))
	box.get_node("%Grid").chosen.connect(show_details)
	var filters := box.get_node("%Filters") as GridContainer
	for title in Catalog.FILTERS:
		var tab := Button.new()
		tab.text = title
		tab.custom_minimum_size.y = 48
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		tab.add_theme_font_size_override("font_size", 16)
		tab.pressed.connect(_filter.bind(title))
		filters.add_child(tab)
	filters.move_child(box.get_node("%Random"), -1)
	box.get_node("%Random").pressed.connect(_roll)
	details.get_node("%Favorite").pressed.connect(_favorite)
	details.get_node("%Again").pressed.connect(_roll)
	details.get_node("%Back").pressed.connect(show_tab.bind(false))
	details.get_node("%CreateRoom").pressed.connect(func(): create_requested.emit(selected_game, []))
	details.get_node("%Practice").pressed.connect(func(): practice_requested.emit(selected_game, []))
	party.get_node("%PreviewParty").pressed.connect(func():
		practice_requested.emit("party", [] if current==0 else groups[current-1].games))
	party.get_node("%Previous").pressed.connect(_cycle.bind(-1))
	party.get_node("%Next").pressed.connect(_cycle.bind(1))
	party.get_node("%CreateGroup").pressed.connect(_edit.bind(false))
	party.get_node("%EditGroup").pressed.connect(_edit.bind(true))
	party.get_node("%CreateParty").pressed.connect(func():
		create_requested.emit("party", [] if current == 0 else groups[current-1].games))
	editor.get_node("%Cancel").pressed.connect(show_tab.bind(true))
	editor.get_node("%Grid").chosen.connect(_pick)
	editor.get_node("%GroupName").text_changed.connect(func(_text): _refresh_picker())
	editor.get_node("%Save").pressed.connect(_save)
	editor.get_node("%Delete").pressed.connect(func():
		if editing >= 0:
			confirm_delete.emit(groups[editing].title, _delete))
	show_tab(party_first)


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
	else:
		_filter(category)
	tab_changed.emit(is_party)


func _candidates() -> Array:
	if category == "全部游戏":
		return Catalog.GAMES.keys()
	return favorites if category == "我的收藏" else Catalog.FILTERS[category]


func _filter(title: String) -> void:
	category = title
	var options := _candidates()
	for tab in box.get_node("%Filters").get_children():
		if tab == box.get_node("%Random"):
			continue
		tab.disabled = tab.text == category
		tab.theme_type_variation = &"ActiveTab" if tab.disabled else &"ArcadeTab"
	var grid := box.get_node("%Grid") as GridContainer
	grid.columns = 3 if options.size() <= 12 else (4 if options.size() <= 20 else 5)
	for tile in grid.get_children():
		tile.visible = tile.key in options
		tile.custom_minimum_size.y = 74 if options.size() > 25 else (90 if options.size() > 16 else 112)
		tile.favorite = tile.key in favorites
		tile.queue_redraw()
	grid.size_flags_vertical = SIZE_EXPAND_FILL if options.size() > 9 else SIZE_SHRINK_BEGIN
	box.get_node("%Legend").text = "%d 款 · 闪电为快节奏" % options.size()
	box.get_node("%Empty").visible = options.is_empty()
	box.get_node("%Random").disabled = options.is_empty()


func _roll() -> void:
	var options := _candidates().duplicate()
	if options.size() > 1:
		options.erase(last_roll)
	if not options.is_empty():
		last_roll = options.pick_random()
		show_details(last_roll, true)


func _favorite() -> void:
	if selected_game in favorites:
		favorites.erase(selected_game)
	else:
		favorites.append(selected_game)
	_set_detail_buttons()
	_store_groups()


func _set_detail_buttons() -> void:
	var saved := selected_game in favorites
	var favorite := details.get_node("%Favorite") as Button
	favorite.text = "已收藏" if saved else "收藏"
	favorite.theme_type_variation = &"ArcadeStart" if saved else &"ArcadeTab"
	details.get_node("%Again").visible = random_pick and _candidates().any(func(id): return id != selected_game)


func show_details(key: String, rolled := false) -> void:
	selected_game = key
	random_pick = rolled
	_display(details)
	_set_detail_buttons()
	var gomoku := key == "gomoku"
	var badge := Catalog.icon(key)
	details.get_node("%Badge").texture = badge
	details.get_node("%GameTitle").text = Catalog.title(key)
	details.get_node("%Cover").texture = GOMOKU_COVER if gomoku else badge
	details.get_node("%Tag").text = Catalog.tag(key)
	details.get_node("%Description").text = Catalog.rules(key)
	details.get_node("%ModeSwitch").visible = gomoku
	details.get_node("%Practice").text = "同屏对弈" if key == "gomoku" else ("同屏轮流玩" if key in Catalog.HOTSEAT else "单机练习")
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
	var hint := "随机 5 款不重复" if count >= 5 else "先玩遍，再洗牌补足 5 局"
	party.get_node("%PoolTitle").text = "%d 款候选 · %s" % [count, hint]
	if count == 5:
		party.get_node("%PoolTitle").text = "共 5 款 · 随机顺序，每款玩一次"
	var shared := pool.any(func(key): return key in Catalog.SHARED)
	party.get_node("%Scoring").text = "胜一局积 1 分，平局、合作和聊天不计分。" if shared else "胜一局积 1 分，平局不加分。总分高者获胜。"
	var grid := party.get_node("%Preview") as GridContainer
	grid.columns = count if count <= 5 else (ceili(count / 2.0) if count <= 8 else 5)
	grid.add_theme_constant_override("v_separation", 3 if count > 15 else 6)
	var banner_height := 0 if count > 25 else (50 if count > 20 else 70)
	if count <= 15:
		banner_height = 108 if count > 10 else 152
	party.get_node("%Banner").visible = count <= 25 or size.y > 900
	party.get_node("%Banner").custom_minimum_size.y = minf(152, banner_height + maxf(0, size.y - 800))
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
		var icon_size := 68 if count <= 5 else 51
		if count > 8:
			icon_size = 28 if count > 20 else (35 if count > 15 else 40)
		image.custom_minimum_size.y = icon_size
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
	_store_groups()


func _edit(existing: bool) -> void:
	editing = current - 1 if existing else -1
	picked = groups[editing].games.duplicate() if existing else []
	editor.get_node("%Title").text = "编辑游戏组" if existing else "新建游戏组"
	editor.get_node("%GroupName").text = groups[editing].title if existing else ""
	editor.get_node("%Delete").visible = existing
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
	_store_groups()


func _delete() -> void:
	groups.remove_at(editing)
	current = 0
	show_tab(true)
	_store_groups()


func _store_groups() -> void:
	var config := ConfigFile.new()
	var result := config.load(group_path)
	if result == OK or result == ERR_FILE_NOT_FOUND:
		config.set_value(profile, "groups", groups)
		config.set_value(profile, "current", current)
		config.set_value(profile, "favorites", favorites)
		if config.save(group_path) == OK:
			return
	%Notice.text = "未能写入本机，这次更改只在当前页面生效"
	%Notice.show()
