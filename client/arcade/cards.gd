extends "res://arcade/playfield.gd"

var mine := -1
var guess := -1
var keyboard_height := 0


func setup() -> void:
	%Art.texture = Catalog.icon(key)
	%Submit.pressed.connect(_submit)
	%Skip.pressed.connect(_post.bind({"op": "skip"}))
	%Answer.text_changed.connect(func(_text): _enabled())
	%Answer.text_submitted.connect(func(_text): _submit())
	for i in 2:
		[%MineA, %MineB][i].pressed.connect(_choose.bind(true, i))
		[%GuessA, %GuessB][i].pressed.connect(_choose.bind(false, i))


func tick(ms: int) -> void:
	super.tick(ms)
	if key != "chat" or OS.get_name() != "Android":
		return
	var keyboard := DisplayServer.virtual_keyboard_get_height() if %Answer.has_focus() else 0
	if keyboard == keyboard_height:
		return
	keyboard_height = keyboard
	var viewport_height := get_viewport_rect().size.y
	var available := viewport_height * (1.0 - float(keyboard) / maxi(1, DisplayServer.window_get_size().y))
	%Scroll.offset_bottom = clampf(available - get_global_rect().end.y, minf(0, 112 - size.y), 0)
	if keyboard > 0:
		%Scroll.ensure_control_visible.call_deferred(%Answer)


func update_play(_old: Dictionary) -> void:
	var quiz := key == "quiz"
	var reveal: bool = g.phase == "reveal"
	%Prompt.text = g.prompt
	%Questions.visible = quiz and not reveal
	%Answer.visible = not quiz and not reveal
	%Reveal.visible = reveal
	%Skip.visible = not quiz and not reveal
	%Submit.visible = not reveal
	%Submit.text = "揭晓答案" if quiz else "查看回答"
	if reveal:
		cue.emit(5)
		%Scroll.scroll_vertical = 0
		%Answer.clear()
		if quiz:
			%Me.text = _answer_line("我", seat)
			%Friend.text = _answer_line("小兔", 1 - seat)
		else:
			%Me.text = "我  ·  " + _answer(g.answers[seat])
			%Friend.text = "小兔  ·  " + _answer(g.answers[1 - seat])
	elif quiz:
		_select_style()
	message.emit("选择并竞猜" if quiz else "写下回答或跳过", "小兔使用预设答案 · 内容仅在本次预览中显示")
	_enabled()


func _answer(value: Variant) -> String:
	return "跳过了" if value == null else str(value)


func _answer_line(title: String, who: int) -> String:
	var other := 1 - who
	var answer: String = g.choices[int(g.answers[who])]
	var prediction: String = g.choices[int(g.guesses[who])]
	var result := "猜中 +1" if g.guesses[who] == g.answers[other] else "未猜中"
	return "%s选了「%s」\n猜对方选「%s」 · %s" % [title, answer, prediction, result]


func _choose(own: bool, index: int) -> void:
	if own:
		mine = index
	else:
		guess = index
	_select_style()
	_enabled()
	cue.emit(3 if own else 4)


func _select_style() -> void:
	for i in 2:
		var a: Button = [%MineA, %MineB][i]
		var b: Button = [%GuessA, %GuessB][i]
		a.text = g.choices[i]
		b.text = g.choices[i]
		var selected := &"ArcadeStart"
		a.theme_type_variation = selected if i == mine else &"ArcadeTab"
		b.theme_type_variation = selected if i == guess else &"ArcadeTab"
		a.disabled = not active
		b.disabled = a.disabled


func _enabled() -> void:
	var filled: bool = mine >= 0 and guess >= 0 if key == "quiz" else not %Answer.text.strip_edges().is_empty()
	%Submit.disabled = not active or not filled
	%Skip.disabled = not active


func _submit() -> void:
	if %Submit.disabled:
		return
	if key == "quiz":
		_post({"answer": mine, "guess": guess})
	else:
		_post({"text": %Answer.text.strip_edges()})


func _post(data: Dictionary) -> void:
	if active:
		%Answer.release_focus()
		played.emit(data)
