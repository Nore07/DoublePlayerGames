extends RefCounted

const Game := preload("res://lan/game.gd")


class Rhythm extends Game:
	const Data := preload("res://lan/content.gd")
	var sections := []
	var notes := []
	var hits := [[],[]]
	var last := [null,null]


	func setup() -> void:
		var hands: String = Data.HANDS.slice(0,2).pick_random()
		for i in 11:
			var options := []
			for part in Data.HANDS:
				var block: String = hands.right(2) + part
				if not "000" in block and not "111" in block:
					options.append(part)
			hands += options.pick_random()
		var offset := 1800
		for section in Data.SECTIONS:
			var beat: int = section[0]
			sections.append({"start":offset,"beat_ms":beat,"perfect":section[1],"good":section[2]})
			for count in section[3]:
				var slots: Array = Data.BARS[4][0] if notes.is_empty() else Data.BARS[count].pick_random()
				for slot in slots:
					notes.append([offset+slot*beat/2,int(hands[notes.size()])])
				offset += 4*beat
		hits = [filled(notes.size(),-1), filled(notes.size(),-1)]
		stage("play",18000)


	func act(seat: int, d: Dictionary, time: int) -> bool:
		if not valid(d.get("lane"),0,1):
			return false
		var index := 0
		for i in notes.size():
			if absi(time-notes[i][0]) < absi(time-notes[index][0]):
				index = i
		if d.get("index",index) != index or hits[seat][index] != -1:
			return false
		var target: int = notes[index][0]
		var timing: Dictionary = sections[0]
		for section in sections:
			if target >= section.start:
				timing = section
		var offset := time-target
		if absi(offset) > timing.good:
			return false
		var points := 0
		if d.lane == notes[index][1]:
			points = 2 if absi(offset) <= timing.perfect else 1
		hits[seat][index] = points
		scores[seat] += points
		last[seat] = [index,offset]
		return true


	func details(seat: int) -> Dictionary:
		return {"sections":sections, "notes":notes, "hits":hits[seat], "last":last[seat]}


class Jump extends Game:
	const Data := preload("res://lan/content.gd")
	var course := []
	var held := [null,null]
	var jumps := [[],[]]


	func setup() -> void:
		for i in Data.LEVELS.size():
			var level: Array = Data.LEVELS[i]
			var near := randi_range(48,62)*10
			var far := randi_range(84,96)*10
			var drift: int = [-1,1].pick_random()*(100+i*35) if i else 0
			var pair := [[near-drift,near+drift],[far+drift,far-drift]]
			pair.shuffle()
			for p in pair:
				course.append({"target":p[0], "target_end":p[1], "charge_ms":level[0], "perfect":level[1], "good":level[2]})
		stage("play",25000)


	func act(seat: int, d: Dictionary, time: int) -> bool:
		var moves: Array = jumps[seat]
		if moves.size() == course.size():
			return false
		if d.get("op") == "hold" and held[seat] == null:
			held[seat] = time
			return true
		if d.get("op") != "release" or held[seat] == null:
			return false
		var spec: Dictionary = course[moves.size()]
		var power := mini(1400,maxi(0,time-held[seat])*1400/spec.charge_ms)
		held[seat] = null
		var target: int = spec.target + floori((spec.target_end-spec.target)*power/1400.0)
		var error := absi(power-target)
		var points := 2 if error <= spec.perfect else int(error <= spec.good)
		moves.append([target,power,points])
		scores[seat] += points
		if jumps[0].size() == 8 and jumps[1].size() == 8:
			finish()
		return true


	func details(seat: int) -> Dictionary:
		var moves: Array = jumps[seat]
		var info: Dictionary = course[mini(7,moves.size())].duplicate()
		info.merge({"held":held[seat],"jumps":moves,"total":course.size()})
		if finished:
			info.windows = course.map(func(spec):return [spec.perfect,spec.good])
		return info


class Light extends Game:
	var number := 0
	var times := []


	func setup() -> void:
		number += 1
		times = [null,null]
		stage("wait",randi_range(1600,4200))


	func act(seat: int, d: Dictionary, time: int) -> bool:
		if phase == "reveal" or times[seat] != null or d.get("op") != "tap":
			return false
		times[seat] = -1 if phase == "wait" else time
		if null not in times:
			_reveal()
		return true


	func _reveal() -> void:
		for i in 2:
			if times[i] != null and times[i] >= 0:
				scores[i] += maxi(1,10-times[i]/100)
		stage("reveal",1550)


	func expire() -> void:
		if phase == "wait":
			stage("go",1600)
		elif phase == "go":
			_reveal()
		elif number == 5:
			finish()
		else:
			setup()


	func details(_seat: int) -> Dictionary:
		return {"number":number,"times":times}
