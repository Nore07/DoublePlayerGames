extends "res://lan/round.gd"

const QUESTIONS := [
	["一起出门去哪里？","海边","山顶"], ["早餐想吃什么？","面条","面包"],
	["周末怎么过？","看电影","去露营"], ["理想的天气？","晴空","小雨"],
	["夜宵想吃什么？","烤串","甜点"], ["想住进哪儿？","树屋","城堡"],
	["更想学哪一样？","画画","弹琴"], ["家里添一位伙伴？","小狗","小猫"],
	["喜欢哪段时间？","清晨","深夜"], ["旅行偏爱什么？","提前计划","随心出发"]
]
const CHATS := [
	"最近有什么小事让你笑了？", "如果明天放假，你最想做什么？",
	"我们下一次一起吃什么？", "你最想学会哪项技能？",
	"如果能瞬移，现在会去哪里？", "最近在循环听哪首歌？",
	"你想给未来的自己留一句什么话？", "有什么东西你愿意收藏十年？",
	"如果一起开家小店，你想卖什么？", "最近有什么想互相推荐的？"
]
const WORDS := ["小猫","大树","月亮","彩虹","小船","太阳","飞机","雨伞","西瓜","灯塔",
	"气球","雪人","汉堡","冰棒","书包","蘑菇","闹钟","眼镜","小鱼","兔子",
	"苹果","海龟","沙发","星星","赛车","火山","帐篷","吉他","火车","蛋糕"]

var phase := "play"
var number := 1
var deck := []
var answers := [null,null]
var guesses := [null,null]
var locked := [false,false]
var confirmed := [false,false]
var lines := []
var words := []
var answer := ""
var guess := ""
var artist := 0


func setup() -> void:
	deck = (QUESTIONS if key == "quiz" else CHATS).duplicate()
	deck.shuffle()
	_new_question()


func _new_question() -> void:
	phase = "play"
	locked = [false,false]
	confirmed = [false,false]
	answers = [null,null]
	guesses = [null,null]
	if key == "draw":
		artist = (starter + number-1) % 2
		lines.clear()
		words = WORDS.duplicate()
		words.shuffle()
		words.resize(6)
		answer = words.pick_random()
		guess = ""
		reset_clock(40000)
	else:
		reset_clock(30000 if key == "quiz" else 0)


func _reveal() -> void:
	phase = "reveal"
	if key == "quiz":
		for i in 2:
			if guesses[i] != null and guesses[i] == answers[1-i]:
				scores[i] += 1
	if key == "draw" and guess == answer:
		scores[0] += 1
		scores[1] += 1
	reset_clock(2000 if key == "draw" else 0)


func _next() -> void:
	if number < (4 if key == "draw" else 5):
		number += 1
		_new_question()
	elif key == "quiz":
		compare("五题猜中次数")
	elif key == "draw":
		finish(COOP, "共同猜对 %d / 4 题" % scores[0])
	else:
		finish(COOP, "完成五张聊天卡")


func expire() -> void:
	if phase == "play":
		_reveal()
	else:
		_next()


func play(seat: int, action: Dictionary, _lag: int) -> bool:
	var op: String = action.get("op","")
	if phase == "reveal":
		if key == "draw" or op != "next" or confirmed[seat]:
			return false
		confirmed[seat] = true
		if confirmed[0] and confirmed[1]:
			_next()
		return true
	if key == "draw":
		return _draw_action(seat, action, op)
	if locked[seat]:
		return false
	if key == "quiz":
		if not valid(action.get("answer"),1) or not valid(action.get("guess"),1):
			return false
		answers[seat] = action.answer
		guesses[seat] = action.guess
	elif op != "skip":
		var text: Variant = action.get("text")
		if not text is String or text.length() > 80 or text.strip_edges().is_empty():
			return false
		if text.contains("\n") or text.contains("\r"):
			return false
		answers[seat] = text.strip_edges()
	locked[seat] = true
	if locked[0] and locked[1]:
		_reveal()
	return true


func _draw_action(seat: int, action: Dictionary, op: String) -> bool:
	if seat != artist:
		if op != "guess" or not valid(action.get("index"),5):
			return false
		guess = words[action.index]
		_reveal()
	elif op == "clear":
		lines.clear()
	elif op == "ink":
		var points: Variant = action.get("points")
		if not valid(action.get("color"),4) or not points is Array or lines.size() >= 400:
			return false
		if points.size() < 2 or points.size() > 48 or points.size() % 2 != 0:
			return false
		for n in points:
			if not valid(n,1000):
				return false
		lines.append([action.color] + points)
	else:
		return false
	return true


func view(seat: int) -> Dictionary:
	var data := {"phase":phase,"number":number}
	if key == "draw":
		data.artist = artist
		data.lines = lines
		if artist == seat or phase == "reveal":
			data.answer = answer
		else:
			data.words = words
		if phase == "reveal":
			data.guess = guess
		return data
	data.total = 5
	data.locked = locked
	data.confirmed = confirmed
	if key == "quiz":
		var current: Array = deck[number-1]
		data.prompt = current[0]
		data.choices = current.slice(1)
	else:
		data.prompt = deck[number-1]
	if phase == "reveal":
		data.answers = answers
		data.guesses = guesses
	elif locked[seat]:
		data.mine = [answers[seat], guesses[seat]] if key == "quiz" else answers[seat]
	return data
