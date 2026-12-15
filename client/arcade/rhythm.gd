extends "res://arcade/playfield.gd"

const Sounds := preload("res://arcade/sounds.gd")
const CLASSIC := [{"start": 1800, "beat_ms": 600, "perfect": 145, "good": 270}]
const LINE := 304.0
const STRIDE := 104.0
const STAGES := ["起拍", "加速", "冲刺"]
var pads: Array[Button] = []
var metronome
var sections: Array = []
var last_beat := -100
var last_judged := -1
var last_sent := -1
var stage := -1
var pulse_until := 0
var verdict := ""
var verdict_color := CREAM
var combo := 0
var judged := 0


func setup() -> void:
	var keys := row(24)
	for lane in 2:
		var pad := button(keys, "←  左拍" if lane == 0 else "右拍  →", true, 84)
		if lane == 0:
			# Reuse the same pixel plate, with the left note's blue tint.
			for state in ["normal", "hover", "pressed"]:
				var plate_style := pad.get_theme_stylebox(state, "ArcadeStart").duplicate() as StyleBoxTexture
				plate_style.modulate_color = Color(0.55, 1.1, 2.05)
				pad.add_theme_stylebox_override(state, plate_style)
		pad.add_theme_font_size_override("font_size", 24)
		pad.button_down.connect(_hit.bind(lane))
		pads.append(pad)
	if not recap:
		metronome = Sounds.new()
		add_child(metronome)
		metronome.volume_db = -18


func surface() -> Rect2:
	return fitted_surface(268 if recap else 400)


static func best_combo(hits: Array) -> int:
	var count := 0
	var best := 0
	for hit in hits:
		count = count + 1 if hit > 0 else 0
		best = maxi(best, count)
	return best


func _section(ms: int) -> int:
	for i in range(sections.size() - 1, 0, -1):
		if ms >= sections[i].start:
			return i
	return 0


func _beat(ms: int) -> float:
	var i := _section(ms)
	return i * 12.0 + (ms - float(sections[i].start)) / float(sections[i].beat_ms)


func _bpm(i: int) -> int:
	return roundi(60000.0 / sections[i].beat_ms)


func _feedback(text: String, color: Color, duration := 270) -> void:
	verdict = text
	verdict_color = color
	pulse_until = elapsed + duration


func update_play(old: Dictionary) -> void:
	sections = g.get("sections", CLASSIC)
	for pad in pads:
		pad.disabled = not active
	if recap:
		return
	if old.is_empty():
		last_beat = floori(_beat(elapsed)) - 1
		_update_hits(false)
	else:
		_update_hits(true)
	if not active:
		last_sent = -1
	_refresh_stage()


func _refresh_stage() -> void:
	var i := _section(elapsed)
	if i == stage:
		return
	stage = i
	var name_tag: String = STAGES[stage] if sections.size() > 1 else "经典"
	message.emit("%s  ·  %d BPM  ·  %d 个音符" % [name_tag, _bpm(stage), g.notes.size()],
			"碰到金线按对应键 · 完美 +2，擦边 +1")


func _update_hits(show_feedback: bool) -> void:
	var count := 0
	var latest := -1
	for i in g.notes.size():
		var when := int(g.notes[i][0])
		var hit := int(g.hits[i])
		if hit < 0:
			var grace := 290 if last_sent == i else 0
			if elapsed <= when + int(sections[_section(when)].good) + grace:
				break
		latest = i
		count = count + 1 if hit > 0 else 0
	combo = count
	judged = latest + 1
	if latest <= last_judged:
		return
	last_judged = latest
	if not show_feedback:
		return
	match int(g.hits[latest]):
		2:
			_feedback("完美 +2", GOLD)
		1:
			var late := "擦边"
			if g.get("last") != null and int(g.last[0]) == latest:
				late = "偏早" if g.last[1] < 0 else "偏晚"
			_feedback(late + " +1", GREEN)
		0:
			_feedback("按错方向", CORAL)
		_:
			_feedback("漏拍", CORAL)


func _hit(lane: int) -> void:
	if not active or g.is_empty():
		return
	# Judge the actual chart, including the short offbeats between two beats.
	for i in g.notes.size():
		var when := int(g.notes[i][0])
		var window := int(sections[_section(when)].good)
		if elapsed < when - window:
			break
		if elapsed <= when + window:
			if i <= last_sent or g.hits[i] >= 0:
				return
			last_sent = i
			cue.emit((3 + 2 * lane) if int(g.notes[i][1]) == lane else 0)
			played.emit({"lane": lane, "index": i})
			return
	if elapsed >= pulse_until:
		_feedback("等金线", CREAM, 170)


func tick(ms: int) -> void:
	super.tick(ms)
	if recap or not active:
		return
	_refresh_stage()
	var beat := floori(_beat(elapsed))
	if beat > last_beat:
		last_beat = beat
		if beat < (24 if sections.size() == 1 else 36):
			metronome.cue(1 if posmod(beat, 4) == 0 else 0)
	_update_hits(true)
	queue_redraw()


func _report() -> void:
	var counts := [0, 0, 0]
	for hit in g.hits:
		counts[maxi(0, int(hit))] += 1
	plate(Rect2(0, 0, SIDE, 268), DEEP)
	for i in 3:
		var x := 70 + 130 * i
		var color: Color = [GOLD, GREEN, CORAL][i]
		caption(["完美", "擦边", "失误"][i], Vector2(x, 32), 20, color, 120)
		caption(str(counts[2-i]), Vector2(x, 68), 32, CREAM, 120)
	draw_rect(Rect2(16, 98, 368, 2), Color("#42705d"))
	for i in sections.size():
		var row_y := 135 + i * 47 if sections.size() > 1 else 179
		caption("%d BPM" % _bpm(i), Vector2(70, row_y), 19, CREAM, 108)
		var row_hits := []
		for j in g.notes.size():
			if _section(int(g.notes[j][0])) == i:
				row_hits.append(int(g.hits[j]))
		var step := 254.0 / row_hits.size()
		for j in row_hits.size():
			var points := int(row_hits[j])
			var x := floorf(128 + j * step)
			var tall := 25 if points == 2 else (16 if points == 1 else 7)
			var color := GOLD if points == 2 else (GREEN if points == 1 else CORAL)
			draw_rect(Rect2(x, row_y + 12 - tall, floorf(step) - 3, tall), color)


func paint() -> void:
	if recap:
		_report()
		return
	var beat := _beat(elapsed)
	draw_rect(Rect2(4, 0, 392, 400), Color("#112a31"))
	for i in 2:
		var base := Color("#1c464e") if i == 0 else Color("#5f4637")
		plate(Rect2(9 + i * 194, 4, 188, 342), base)
	# Quarter-note bars and eighth-note marks travel at the same speed as the notes.
	for i in range(floori(beat), floori(beat) + 5):
		var y := roundf(LINE - (i - beat) * STRIDE)
		if y >= 5 and y < 340:
			draw_rect(Rect2(9, y, 382, 2), Color(1, 1, 1, 0.22 if posmod(i, 4) == 0 else 0.10))
		var half := y - STRIDE * 0.5
		if half > 4 and half < 340:
			for x in [9, 377]:
				draw_rect(Rect2(x, half, 14, 3), Color(1, 1, 1, 0.35))
	var band: float = STRIDE * sections[stage].perfect / float(sections[stage].beat_ms)
	draw_rect(Rect2(8, LINE - band, 384, band * 2), Color(1, 0.9, 0.6, 0.15))
	draw_rect(Rect2(0, LINE - 2, 400, 5), GOLD)
	for i in g.notes.size():
		var note: Array = g.notes[i]
		var y := roundf(LINE - (_beat(int(note[0])) - beat) * STRIDE)
		if y < 18:
			break
		if y > 329 or int(g.hits[i]) >= 0 or i == last_sent:
			continue
		var lane := int(note[1])
		var center := Vector2(103 + 194 * lane, y)
		var color := SKY if lane == 0 else GOLD
		var rect := Rect2(center - Vector2(70, 16), Vector2(140, 32))
		draw_rect(rect.grow(2), INK)
		plate(rect, color)
		for sign_x in [-1, 1]:
			draw_rect(Rect2(center + Vector2(51 * sign_x - 3, -6), Vector2(6, 9)), color.darkened(0.25))
		caption("←" if lane == 0 else "→", center - Vector2(0, 2), 24, INK, 94)
	var feedback := elapsed < pulse_until
	var readout := verdict if feedback else ("%d / %d" % [judged, g.notes.size()])
	caption(readout, Vector2(96, 375), 22, verdict_color if feedback else CREAM, 180)
	caption("%d 连击" % combo, Vector2(300, 375), 22, GOLD if combo >= 5 else CREAM, 180)
	draw_rect(Rect2(8, 347, 384.0 * judged / g.notes.size(), 4), GOLD)
