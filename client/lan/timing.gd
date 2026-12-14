extends "res://lan/round.gd"

var notes := []
var hits := [[],[]]
var jumps := [[],[]]
var holds := [null,null]
var cooldown := [0,0]
var targets := []
var phase := "wait"
var number := 1
var times := [null,null]


func setup() -> void:
	match key:
		"rhythm":
			duration = 16200
			for i in 24:
				notes.append([1800+i*600,randi_range(0,1)])
				hits[0].append(-1)
				hits[1].append(-1)
		"jump":
			duration = 25000
			for i in 6:
				targets.append(randi_range(400,1175))
		"light":
			_wait()


func _wait() -> void:
	phase = "wait"
	times = [null,null]
	duration = randi_range(1500,3500)
	reset_clock(duration)


func _reveal() -> void:
	phase = "reveal"
	for i in 2:
		if times[i] != null and times[i] >= 0:
			scores[i] += maxi(1, 1000 - int(times[i]))
	reset_clock(1400)


func expire() -> void:
	if key != "light":
		compare("节奏结束" if key == "rhythm" else "时间到")
		return
	match phase:
		"wait":
			phase = "go"
			reset_clock(1800)
		"go":
			_reveal()
		"reveal":
			if number == 5:
				compare("五轮反应总分")
			else:
				number += 1
				_wait()


func play(seat: int, action: Dictionary, lag: int) -> bool:
	var moment := maxi(0, ms - lag)
	match key:
		"rhythm":
			if not valid(action.get("lane"),1):
				return false
			var i := roundi((moment - 1800.0)/600)
			if i < 0 or i >= notes.size() or hits[seat][i] >= 0:
				return false
			var error := absi(moment-notes[i][0])
			if error > 270:
				return false
			var points := 2 if error <= 90 else 1
			hits[seat][i] = points if action.lane == notes[i][1] else 0
			scores[seat] += hits[seat][i]
		"jump":
			var i: int = jumps[seat].size()
			if i >= 6 or ms < cooldown[seat]:
				return false
			if action.get("op") == "hold" and holds[seat] == null:
				holds[seat] = moment
			elif action.get("op") == "release" and holds[seat] != null:
				var power := clampi(moment - holds[seat],0,1400)
				var error := absi(power-targets[i])
				var points := 2 if error <= 75 else (1 if error <= 175 else 0)
				scores[seat] += points
				jumps[seat].append([targets[i],power,points])
				holds[seat] = null
				cooldown[seat] = ms + 500
				if jumps[0].size() == 6 and jumps[1].size() == 6:
					compare("双方完成六跳")
			else:
				return false
		"light":
			if action.get("op") != "tap" or phase == "reveal" or times[seat] != null:
				return false
			# 绿灯消息本身也有单程延时，反应时间扣除一个往返延时。
			times[seat] = -1 if phase == "wait" else maxi(0,ms-2*lag)
			if times[0] != null and times[1] != null:
				_reveal()
	return true


func view(seat: int) -> Dictionary:
	match key:
		"rhythm": return {"notes":notes, "hits":hits[seat]}
		"jump":
			return {"jumps":jumps[seat], "held":holds[seat], "total":6,
				"target":targets[mini(5,jumps[seat].size())]}
		"light":
			var visible := times.duplicate()
			if phase != "reveal":
				visible[1-seat] = null
			return {"number":number, "times":visible, "phase":phase}
	return {}
