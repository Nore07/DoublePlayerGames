extends RefCounted

const Catalog := preload("res://arcade/catalog.gd")
const FACES := ["tabby","bunny","fox","panda","penguin","frog","puppy","owl"]
const VERSION := 2
const MAX_STATE := 131072
const MAX_INPUT := 2048
const PHASES := {
	"chat":["play","reveal"], "quiz":["play","reveal"], "draw":["play","reveal"],
	"memory":["play","reveal"], "auction":["play","reveal"], "penalty":["play","reveal"],
	"ice":["play","replay"], "penguin":["play","replay"], "chase":["play","switch"],
	"light":["wait","go","reveal"], "digits":["secret","guess"], "locks":["play","open"],
	"cake":["hide","pick","taste"], "dive":["play","reveal"]
}


static func encode(value: Dictionary) -> PackedByteArray:
	return JSON.stringify(value).to_utf8_buffer()


static func decode(packet: PackedByteArray, limit: int) -> Dictionary:
	if packet.size() < 2 or packet.size() > limit or packet[0] != 123:
		return {}
	var parser := JSON.new()
	if parser.parse(packet.get_string_from_utf8()) != OK or not parser.data is Dictionary:
		return {}
	var decoded: Dictionary = parser.data
	var packet_state: Variant = decoded.get("state")
	var decimals: bool = limit == MAX_STATE and packet_state is Dictionary and packet_state.get("game_id") == "penguin"
	return decoded if _normalize(decoded,0,decimals) else {}


static func _normalize(container: Variant, depth: int, decimals: bool) -> bool:
	if depth > 8 or container.size() > 512:
		return false
	for key in container.keys() if container is Dictionary else range(container.size()):
		var value: Variant = container[key]
		if value is float:
			if not is_finite(value) or absf(value) > 9007199254740991.0:
				return false
			if value != floorf(value):
				if decimals and absf(value) <= 2000:
					continue
				return false
			container[key] = int(value)
		elif value is Dictionary or value is Array:
			if not _normalize(value,depth+1,decimals):
				return false
		elif value is String and value.length() > 160:
			return false
	return true


static func valid_profile(profile: Variant) -> bool:
	if not profile is Dictionary or profile.size() != 2:
		return false
	var nick: Variant = profile.get("name")
	return valid_nickname(nick) and _number(profile.get("icon"),7)


static func valid_nickname(value: Variant) -> bool:
	if not value is String or value.length() < 1 or value.length() > 10:
		return false
	for i in value.length():
		var c: int = value.unicode_at(i)
		if not (c in [45,95] or (48<=c and c<=57) or (65<=c and c<=90) or (97<=c and c<=122)
				or (0x3400<=c and c<=0x4dbf) or (0x4e00<=c and c<=0x9fff)):
			return false
	return true


static func valid_text(value: Variant, limit: int) -> bool:
	if not value is String or value.strip_edges().is_empty() or value.length() > limit:
		return false
	for i in value.length():
		var code: int = value.unicode_at(i)
		if code < 32 or (code >= 127 and code <= 159) or (code >= 0x2028 and code <= 0x202e) \
				or (code >= 0x2066 and code <= 0x2069):
			return false
	return true


static func _flags(values: Variant) -> bool:
	return _array(values,2) and values[0] is bool and values[1] is bool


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


static func valid_state(s: Variant) -> bool:
	if not s is Dictionary or not s.has_all(["seat","version","round_id","game_id","started","finished",
			"abandoned","winner","series","code","last_seq","players","avatars","online","ready","countdown",
			"turn_remaining_ms","catalog","end_reason"]):
		return false
	if s.seat != 1 or s.code != "LAN" or s.catalog != 5 or not s.game_id is String or s.game_id not in Catalog.GAMES:
		return false
	if not _array(s.players,2) or not s.players.all(valid_nickname) or not _array(s.avatars,2) or not s.avatars.all(func(x):return x is String and x in FACES):
		return false
	if s.online != [0,1] or not s.ready is Array or s.ready.size()>2 or not _numbers(s.ready,s.ready.size(),1):
		return false
	if not _number(s.version) or not _number(s.round_id) or not _number(s.turn_remaining_ms,120000) or not _number(s.last_seq):
		return false
	if not s.started is bool or not s.finished is bool or not s.countdown is bool or s.abandoned != false:
		return false
	if (s.winner != null and not _number(s.winner,1)) or (s.end_reason != null and not s.end_reason is String):
		return false
	if s.series != null and not _valid_series(s.series):
		return false
	if s.game_id == "gomoku":
		return _board(s)
	if not s.started or s.countdown:
		return s.has("mini") and s.mini == null
	var d: Variant = s.get("mini")
	if not d is Dictionary or not _numbers(d.get("scores"),2,100000,-1000) or not d.get("phase") is String:
		return false
	if not _number(d.get("duration_ms"),120000) or not _number(d.get("step")) or d.phase not in PHASES.get(s.game_id,["play"]):
		return false
	if not _valid_game(s.game_id,d,s.finished):
		return false
	if s.game_id=="bomb":
		return d.has("secret")== (s.finished and s.end_reason=="hit") and (not s.finished or s.end_reason in ["resignation","hit"])
	if s.game_id=="cake":
		return (d.phase!="taste" or not d.eaten[d.turn].is_empty()) and d.has("secrets")== (s.finished and s.end_reason=="wasabi")
	if s.game_id=="snake" and s.end_reason=="collision" and s.winner!=null:
		return d.causes[1-s.winner] in ["wall","body","self"]
	return true


static func _board(s: Dictionary) -> bool:
	if not _number(s.get("turn"),1) or not _number(s.get("black"),1) or not _numbers(s.get("reading_periods"),2,3):
		return false
	if not _array(s.get("board"),15) or not s.board.all(func(row): return _numbers(row,15,2)):
		return false
	if not s.has("last_move") or (s.last_move != null and not _numbers(s.last_move,3,14)):
		return false
	for field in ["offer","offer_result"]:
		if not s.has(field):
			return false
		var o: Variant = s[field]
		if o != null and (not o is Dictionary or not _number(o.get("seat"),1) or o.get("kind") not in ["undo","draw"]
				or (field=="offer_result" and not o.get("accepted") is bool)):
			return false
	return _number(s.get("offer_remaining_ms"),10000) and s.get("mode") in ["normal","fast"]


static func _valid_series(series: Variant) -> bool:
	if not series is Dictionary or not series.has_all(["custom","done","winner","next_game","index","total","scores","history"]):
		return false
	if not series.custom is bool or not series.done is bool or not _number(series.index,5,1) or series.total != 5:
		return false
	if (series.winner != null and not _number(series.winner,1)) or (series.next_game != null and series.next_game not in Catalog.GAMES):
		return false
	if not _numbers(series.scores,2,5) or not series.history is Array or series.history.size() > 5:
		return false
	for h in series.history:
		if not h is Dictionary or not h.has_all(["game_id","ranked","winner","scores","end_reason"]):
			return false
		if h.game_id not in Catalog.GAMES or not h.ranked is bool or (h.winner != null and not _number(h.winner,1)):
			return false
		if h.game_id != "gomoku" and not _numbers(h.scores,2,100000,-1000):
			return false
	return true


static func _list(items: Variant, limit: int, high: int, low := 0) -> bool:
	return items is Array and items.size()<=limit and _numbers(items,items.size(),high,low)


static func _maybe(value: Variant, high: int, low := 0) -> bool:
	return value == null or _number(value,high,low)


static func _pairs(items: Variant, limit: int, high: int, low := 0, n := 2) -> bool:
	return items is Array and items.size()<=limit and items.all(func(row):return _numbers(row,n,high,low))


static func _coords(row: Variant, size: int) -> bool:
	return _array(row,size) and row.all(func(p):return (p is float or p is int) and p>=-200 and p<=1200)


static func _text(t: Variant) -> bool:
	return valid_text(t,80)


static func _cards(id: String, d: Dictionary) -> bool:
	if not _number(d.get("number"),5,1) or d.get("total")!=5 or not _text(d.get("prompt")) or not _flags(d.get("locked")):
		return false
	if id=="chat":
		if not _flags(d.get("confirmed")) or not d.has("mine") or (d.mine!=null and not _text(d.mine)):
			return false
		if d.phase == "play":
			return not d.has("answers")
		return d.phase=="reveal" and _array(d.get("answers"),2) and d.answers.all(func(a):return a==null or _text(a))
	if not _array(d.get("choices"),2) or not d.choices.all(_text):
		return false
	if d.phase == "play":
		return not d.has("answers") and not d.has("guesses") and (not d.locked[1] or _numbers(d.get("mine"),2,1))
	return d.phase=="reveal" and _array(d.get("answers"),2) and _array(d.get("guesses"),2) and \
		(d.answers+d.guesses).all(func(a):return _maybe(a,1))


static func _valid_game(id: String, d: Dictionary, finished: bool) -> bool:
	if id in ["snake","race","blocks","paint","chase"] and (not _number(d.get("ticks"),150) or not _number(d.get("tick_ms"),500,1)):
		return false
	match id:
		"maze":
			return d.get("side")==13 and _numbers(d.get("positions"),2,168) and _numbers(d.get("moves"),2,100000) \
				and _numbers(d.get("left"),2,168) and _maze_links(d.get("links")) \
				and _list(d.get("trail"),169,168) and (not finished or _list(d.get("solution"),169,168))
		"puzzle":
			return _numbers(d.get("tiles"),9,8) and _number(d.get("picture"),3)
		"odd":
			return _number(d.get("level"),10) and d.get("total")==10 and _number(d.get("odd"),15) and _number(d.get("sprite"),11) \
				and _number(d.get("variant"),2) and _list(d.get("missed"),16,15)
		"kitchen":
			return _list(d.get("order"),5,5) and d.order.size()>=3 and _numbers(d.get("served"),2,8) and d.get("total")==8 \
				and _number(d.get("filled"),d.order.size()-1) and _number(d.get("mistakes"))
		"rhythm":
			return _array(d.get("notes"),48) and d.notes.all(func(a):return _array(a,2) and _number(a[0],18000) and _number(a[1],1)) \
				and _numbers(d.get("hits"),48,2,-1) and d.has("last") and (d.last==null or (_array(d.last,2) \
				and _number(d.last[0],47) and _number(d.last[1],120,-120))) and _array(d.get("sections"),3) \
				and d.sections.all(func(a):return a is Dictionary and _number(a.get("start"),18000) and _number(a.get("beat_ms"),600,1) \
					and _number(a.get("perfect"),120,1) and _number(a.get("good"),120,1))
		"jump":
			return d.get("total")==8 and _number(d.get("target"),1400) and _number(d.get("target_end"),1400) \
				and _number(d.get("charge_ms"),1400,1) and _number(d.get("perfect"),150,1) and _number(d.get("good"),150,1) \
				and d.has("held") and _maybe(d.held,25000) and _pairs(d.get("jumps"),8,1400,0,3) \
				and (not finished or (_array(d.get("windows"),8) and _pairs(d.windows,8,150,1)))
		"light":
			return _number(d.get("number"),5,1) and _array(d.get("times"),2) and d.times.all(func(t):return _maybe(t,1600,-1))
		"ice":
			return _number(d.get("turn"),1) and _number(d.get("shot"),6) and _numbers(d.get("spawn"),2,1000) \
				and _pairs(d.get("discs"),6,1000,0,3) and d.discs.all(func(a):return a[0]<=1) and d.get("frame_ms")==50 \
				and _pairs(d.get("frames"),51,1000,0,2*d.discs.size())
		"chat","quiz":
			return _cards(id,d)
		"draw":
			if not _number(d.get("artist"),1) or not _number(d.get("number"),4,1) or d.get("total")!=4 \
					or not d.get("lines") is Array or d.lines.size()>400 or not d.lines.all(valid_line):
				return false
			if d.artist==0 and (not _array(d.get("words"),6) or not d.words.all(_text)):
				return false
			if d.phase == "reveal":
				return _text(d.get("answer")) and d.has("guess") and (d.guess==null or _text(d.guess))
			return d.phase=="play" and (_text(d.get("answer")) if d.artist==1 else not d.has("answer"))
		"digits":
			return d.has_all(["secret","mine"]) and _flags(d.get("locked")) and _number(d.get("number"),12) \
				and d.get("total")==12 and d.get("history") is Array and d.history.size()<=12 \
				and d.history.all(func(a):return _array(a,2) and _digits(a[0]) and _number(a[1],4)) and _digits(d.mine) and _digits(d.secret)
		"memory":
			return _number(d.get("turn"),1) and _numbers(d.get("faces"),16,7,-1) and _numbers(d.get("owners"),16,1,-1) and _number(d.get("left_ms"),60000)
		"penalty","auction":
			var shot := id=="penalty"
			var limit := 6 if shot else 7
			if not d.has("mine") or not _flags(d.get("locked")) or not _number(d.get("number"),limit,1) or d.get("total")!=limit:
				return false
			if d.phase=="reveal":
				if not _array(d.get("answers"),2) or not d.answers.all(func(a):return _maybe(a,2) if shot else _number(a,7,1)):
					return false
			elif d.has("answers"):
				return false
			if shot:
				return _maybe(d.mine,2) and _number(d.get("kicker"),1)
			return _maybe(d.mine,7,1) and _number(d.get("value"),7,1) and _array(d.get("hands"),2) \
				and d.hands.all(func(row):return _list(row,7,7,1)) and _pairs(d.get("history"),7,7,1,3)
		"snake":
			return _array(d.get("bodies"),2) and d.bodies.all(func(body):return _list(body,225,224) and body.size()>=3) \
				and _moves(d,"headings") and _list(d.get("food"),4,224) and _array(d.get("causes"),2) \
				and d.causes.all(func(s):return s in ["","wall","head","self","body"]) and d.get("side")==15
		"crane":
			return _number(d.get("pos"),48) and _numbers(d.get("blocks"),6,48) and _number(d.get("target"),48) \
				and _number(d.get("horizontal"),1) and d.get("total")==5
		"penguin":
			return _array(d.get("positions"),2) and d.positions.all(func(p):return _coords(p,2)) and d.get("frames") is Array \
				and d.frames.size()<=31 and d.frames.all(func(p):return _coords(p,4)) and d.get("frame_ms")==50 \
				and _number(d.get("radius"),480,200) and _number(d.get("start_radius"),480,200) and d.get("total")==7 \
				and _number(d.get("number"),7,1) and _flags(d.get("out")) and _flags(d.get("locked")) \
				and (not d.has("aim") or _numbers(d.aim,2,1000,-1000))
		"fruit":
			return _numbers(d.get("board"),36,4) and _numbers(d.get("opponent"),36,4) and _list(d.get("ice"),36,35) \
				and _list(d.get("opponent_ice"),36,35) and _number(d.get("revision")) and d.get("effect") is Dictionary \
				and (d.effect.is_empty() or (_list(d.effect.get("pops"),36,35) and _number(d.effect.get("chain"),32) \
				and _number(d.effect.get("points"),1152) and d.effect.get("reshuffled") is bool))

		"bomb":
			return _number(d.get("low"),99,1) and _number(d.get("high"),99,d.low) and _number(d.get("turn"),1) \
				and _number(d.get("number"),99) and d.get("history") is Array and d.history.size()<=5 \
				and d.history.all(func(a):return _array(a,3) and _number(a[0],1) and _number(a[1],99,1) and a[2] is bool) \
				and (not d.has("secret") or (finished and _number(d.secret,d.high,d.low)))
		"dots":
			return _number(d.get("turn"),1) and _numbers(d.get("edges"),24,1,-1) and _numbers(d.get("owners"),9,1,-1) \
				and _number(d.get("last"),23,-1) and _list(d.get("gained"),2,8)
		"cake":
			return d.get("count")==9 and d.has("mine") and _maybe(d.mine,8) and _flags(d.get("locked")) and _flags(d.get("hit")) \
				and _array(d.get("eaten"),2) and d.eaten.all(func(a):return _list(a,9,8)) and _number(d.get("turn"),1) \
				and (not d.has("secrets") or (finished and _numbers(d.secrets,2,8)))
		"dive":
			if not _number(d.get("number"),3,1) or not _number(d.get("depth"),3) or not _number(d.get("risk"),100) \
					or not _number(d.get("reward"),9) or not _numbers(d.get("bag"),2,24) or not _flags(d.get("locked")) \
					or not d.has("mine") or d.mine not in [null,"go","bank"]:
				return false
			if d.phase=="play":
				return not d.has("choices")
			return d.phase=="reveal" and _array(d.get("choices"),2) and d.choices.all(func(c):return c in [null,"go","bank"]) \
				and d.get("danger") is bool and _numbers(d.get("banked"),2,24)
		"paint","chase":
			if not _numbers(d.get("pos"),2,80) or not _list(d.get("walls"),20,80) or not _moves(d,"directions"):
				return false
			if id=="paint":
				return d.get("clash") is bool and _numbers(d.get("tiles"),81,1,-1)
			return _number(d.get("cat"),1) and d.get("caught") is bool and _number(d.get("leg"),2,1)
		"race":
			return _numbers(d.get("lanes"),2,2) and d.has("pending") and _maybe(d.pending,2) and _pairs(d.get("road"),8,2,-1) \
				and d.get("goal")==70 and _array(d.get("events"),2) and d.events.all(func(e):return e in ["","bump","boost"]) \
				and _numbers(d.get("boost"),2,3) and _numbers(d.get("cooldown"),2,2)
		"blocks":
			return d.get("width")==10 and d.get("height")==20 and _numbers(d.get("board"),200,9) and _numbers(d.get("opponent"),200,9) \
				and _number(d.get("kind"),7,1) and _number(d.get("next"),7,1) and _number(d.get("other_kind"),7,1) \
				and _list(d.get("fall"),4,199) and _list(d.get("ghost"),4,199) and _list(d.get("other_fall"),4,199) \
				and _array(d.get("preview"),4) and _pairs(d.preview,4,3) and _numbers(d.get("raised"),2,20) \
				and _number(d.get("cancelled"),4) and _number(d.get("cleared"),4) and _number(d.get("sent"),4) \
				and _number(d.get("revision")) and _flags(d.get("overflow"))
		"locks":
			if not _number(d.get("number"),3,1) or d.get("side")!=d.number+2:
				return false
			var size: int = d.side*d.side
			return _number(d.get("start"),size-1) and _number(d.get("exit"),size-1) and _numbers(d.get("tiles"),size,15) \
				and _numbers(d.get("owners"),size,1,-1) and _list(d.get("lit"),size,size-1) and _number(d.get("remaining"),120000)
		"jungle":
			return _number(d.get("turn"),1) and _number(d.get("ply"),100) and _numbers(d.get("board"),63,8,-8) \
				and _pairs(d.get("moves"),64,62) and (d.get("last")==[] or _numbers(d.get("last"),2,62))
	return false


static func _maze_links(links: Variant) -> bool:
	if not _array(links,169) or not links.all(func(row):return _list(row,4,168) and not row.is_empty()):
		return false
	for i in 169:
		for n in links[i]:
			if i not in links[n] or absi(i/13-n/13)+absi(i%13-n%13)!=1:
				return false
	return true


static func _digits(code: Variant) -> bool:
	if code==null:
		return true
	return code is String and code.length()==4 and code.is_valid_int() and code[0] not in ["-","+"]


static func _moves(d: Dictionary, key: String) -> bool:
	var dirs := ["up","down","left","right","stop"]
	return _array(d.get(key),2) and d[key][0] in dirs and d[key][1] in dirs \
		and d.has("pending") and (d.pending==null or d.pending in dirs)
