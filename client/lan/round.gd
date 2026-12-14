extends RefCounted

# 一个回合的权威时钟、结果和输入约束。时间只由房主推进。
const PLAYING := -2
const DRAW := -1
const COOP := 2

var key: String
var starter: int
var scores := [0, 0]
var result := PLAYING
var summary := ""
var step := 0
var ms := 0
var duration := 0


func start(game: String, first: int) -> void:
	key = game
	starter = first
	setup()


func setup() -> void:
	pass


func reset_clock(limit: int) -> void:
	step += 1
	ms = 0
	duration = limit


func tick(delta: int) -> bool:
	if result != PLAYING:
		return false
	ms += delta
	if duration > 0 and ms >= duration:
		expire()
		return true
	return false


func expire() -> void:
	compare("时间到")


func compare(reason: String) -> void:
	finish(DRAW if scores[0] == scores[1] else (0 if scores[0] > scores[1] else 1), reason)


func finish(winner: int, reason: String) -> void:
	result = winner
	summary = reason


func valid(number: Variant, high: int, low := 0) -> bool:
	return number is int and number >= low and number <= high


func play(_seat: int, _action: Dictionary, _lag: int) -> bool:
	return false


func view(_seat: int) -> Dictionary:
	return {}
