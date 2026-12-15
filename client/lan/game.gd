extends RefCounted
# Host-side clock and score sheet. Only the room can advance time.
const Catalog := preload("res://arcade/catalog.gd")

var key := ""
var first := 0
var scores := [0, 0]
var winner: Variant = null
var end_reason: Variant = null
var finished := false
var step := 0
var phase := "play"
var duration := 0
var elapsed := 0


func start(id: String, starter: int) -> void:
	key = id
	first = starter
	setup()


func setup() -> void:
	pass


func stage(name: String, limit: int) -> void:
	phase = name
	step += 1
	duration = limit
	elapsed = 0


func tick(delta: int) -> bool:
	if finished:
		return false
	elapsed += delta
	if duration <= 0 or elapsed < duration:
		return false
	expire()
	elapsed = 0
	return true


func expire() -> void:
	finish("timeout")


func finish(reason := "complete") -> void:
	finished = true
	end_reason = reason
	if key not in Catalog.SHARED and scores[0] != scores[1]:
		winner = int(scores[1] > scores[0])


func act(_seat: int, _data: Dictionary, _time: int) -> bool:
	return false


func details(_seat: int) -> Dictionary:
	return {}


func view(seat: int) -> Dictionary:
	var info := details(seat)
	info.merge({"phase":phase, "step":step, "duration_ms":duration, "scores":scores})
	return info


static func valid(value: Variant, low: int, high: int) -> bool:
	return value is int and value >= low and value <= high


static func sample(source: Array, count: int) -> Array:
	var bag := source.duplicate()
	bag.shuffle()
	return bag.slice(0, count)


static func filled(n: int, value: Variant) -> Array:
	var result := []
	result.resize(n)
	result.fill(value)
	return result
