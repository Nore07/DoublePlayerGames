extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const VERSION := 1
const MAX_STATE := 131072
const MAX_INPUT := 2048


static func encode(value: Dictionary) -> PackedByteArray:
	return JSON.stringify(value).to_utf8_buffer()


static func decode(packet: PackedByteArray, limit: int) -> Dictionary:
	if packet.size() < 2 or packet.size() > limit or packet[0] != 123:
		return {}
	var parser := JSON.new()
	if parser.parse(packet.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {}
	var decoded: Dictionary = parser.data
	return decoded if _normalize(decoded,0) else {}


static func _normalize(container: Variant, depth: int) -> bool:
	if depth > 8 or container.size() > 512:
		return false
	for key in container.keys() if container is Dictionary else range(container.size()):
		var value: Variant = container[key]
		if value is float:
			if not is_finite(value) or absf(value) > 9007199254740991.0 or value != floorf(value):
				return false
			container[key] = int(value)
		elif value is Dictionary or value is Array:
			if not _normalize(value,depth+1):
				return false
		elif value is String and value.length() > 160:
			return false
	return true


static func valid_profile(profile: Variant) -> bool:
	if not profile is Dictionary or profile.size() != 2:
		return false
	var nick: Variant = profile.get("name")
	if not nick is String or nick.strip_edges().is_empty() or nick.length() > 10:
		return false
	for i in nick.length():
		if nick.unicode_at(i) < 32 or nick.unicode_at(i) in range(0x202a,0x202f):
			return false
	return _number(profile.get("icon"),15)


static func _number(value: Variant, high := 1000000000, low := 0) -> bool:
	return value is int and low <= value and value <= high


static func _array(items: Variant, size: int) -> bool:
	return items is Array and items.size() == size


static func _numbers(items: Variant, size: int, high: int, low := 0) -> bool:
	if not _array(items,size):
		return false
	for value in items:
		if not _number(value,high,low):
			return false
	return true


static func valid_line(line: Variant) -> bool:
	return line is Array and line.size() >= 3 and line.size() <= 49 and line.size()%2 == 1 \
		and _number(line[0],4) and _numbers(line,line.size(),1000)


static func valid_state(state: Variant) -> bool:
	if not state is Dictionary or not state.has_all(["seat","players","party","phase","game","stamp",
			"number","starter","index","history","ready","total","remaining","ms","duration","data"]):
		return false
	if state.seat != 1 or not _array(state.players,2) or not state.players.all(valid_profile):
		return false
	if not state.party is bool or not Catalog.GAMES.has(state.game) or not state.stamp is String:
		return false
	if not _number(state.index,5,1) or not _number(state.starter,1) or not _number(state.number):
		return false
	if not _array(state.ready,2) or not _numbers(state.total,2,5) or not state.history is Array or state.history.size() > 5:
		return false
	if not _number(state.remaining,3000) or not _number(state.ms) or not _number(state.duration):
		return false
	for item in state.history:
		if not item is Dictionary or not Catalog.GAMES.has(item.get("game")) or not _number(item.get("winner"),2,-1):
			return false
		if not _numbers(item.get("scores"),2,100000) or not item.get("summary") is String:
			return false
	if state.phase == "result" and state.history.is_empty():
		return false
	if state.phase in ["waiting","countdown"]:
		return true
	if state.phase not in ["play","result"] or not state.data is Dictionary:
		return false
	var d: Dictionary = state.data
	if not _number(d.get("step")) or not _numbers(d.get("scores"),2,100000) or d.get("lan") != true:
		return false
	match state.game:
		"gomoku":
			if not _number(d.get("turn"),1) or not _number(d.get("moves"),225) or not _number(d.get("black"),1):
				return false
			if not d.has("last") or (d.last != null and not _numbers(d.last,3,14)):
				return false
			return _array(d.get("grid"),15) and d.grid.all(func(row): return _numbers(row,15,2))
		"maze":
			return _numbers(d.get("positions"),2,48) and _array(d.get("links"),49) and d.links.all(
				func(path): return path is Array and path.size() <= 4 and _numbers(path,path.size(),48))
		"puzzle":
			return _numbers(d.get("tiles"),9,8) and _number(d.get("picture"),3)
		"odd":
			return _number(d.get("level"),10) and d.get("total") == 10 and _number(d.get("odd"),15) \
				and _number(d.get("sprite"),11) and _number(d.get("variant"),2) and d.get("missed") is Array \
				and _numbers(d.missed,d.missed.size(),15)
		"kitchen":
			return _number(d.get("filled"),5) and _number(d.get("mistakes")) and _numbers(d.get("served"),2,8) \
				and d.get("order") is Array and d.order.size() <= 5 and _numbers(d.order,d.order.size(),5)
		"rhythm":
			return _numbers(d.get("hits"),24,2,-1) and _array(d.get("notes"),24) and d.notes.all(
				func(n): return _numbers(n,2,20000) and n[1] <= 1)
		"jump":
			return d.get("total") == 6 and _number(d.get("target"),1400) and d.has("held") \
				and (d.held == null or _number(d.held)) and d.get("jumps") is Array and d.jumps.size() <= 6 \
				and d.jumps.all(func(j): return _numbers(j,3,1400) and j[2] <= 2)
		"light":
			return _array(d.get("times"),2) and _number(d.get("number"),5) and d.get("phase") in ["wait","go","reveal"] \
				and d.times.all(func(t): return t == null or _number(t,5000,-1))
		"ice":
			return _valid_ice(d)
		"draw":
			if not _number(d.get("artist"),1) or not _number(d.get("number"),4) or not d.get("lines") is Array:
				return false
			if d.lines.size() > 400 or not d.lines.all(valid_line):
				return false
			if d.get("phase") == "reveal":
				return d.get("answer") is String and d.get("guess") is String
			if d.get("phase") != "play":
				return false
			return d.get("answer") is String if d.artist == 1 else _array(d.get("words"),6) and d.words.all(func(s): return s is String)
		"quiz","chat":
			return _valid_card(d,state.game == "quiz")
	return false


static func _valid_ice(d: Dictionary) -> bool:
	if not _number(d.get("turn"),1) or not _number(d.get("shot"),6) or d.get("phase") not in ["play","replay"]:
		return false
	if not _numbers(d.get("spawn"),2,1000) or not d.get("discs") is Array or d.discs.size() > 6:
		return false
	if not d.discs.all(func(p): return _numbers(p,3,1000) and p[0] <= 1):
		return false
	return d.get("frame_ms") == 16 and d.get("frames") is Array and d.frames.size() <= 120 \
		and d.frames.all(func(frame): return _numbers(frame,2*d.discs.size(),1000))


static func _valid_card(d: Dictionary, quiz: bool) -> bool:
	if not _number(d.get("number"),5) or not d.get("prompt") is String or d.get("total") != 5:
		return false
	if not _array(d.get("locked"),2) or not _array(d.get("confirmed"),2):
		return false
	if quiz and (not _array(d.get("choices"),2) or not d.choices.all(func(s): return s is String)):
		return false
	if d.get("phase") == "play":
		return true
	if d.get("phase") != "reveal" or not _array(d.get("answers"),2):
		return false
	if not quiz:
		return d.answers.all(func(a): return a == null or a is String)
	if not _array(d.get("guesses"),2):
		return false
	for i in 2:
		if d.answers[i] != null and (not _number(d.answers[i],1) or not _number(d.guesses[i],1)):
			return false
	return true
