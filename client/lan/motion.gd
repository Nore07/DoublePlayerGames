extends RefCounted

const Game := preload("res://lan/game.gd")


class Arena extends Game:
	const STEPS := {"up":-9,"down":9,"left":-1,"right":1,"stop":0}
	var walls := []
	var pos := []
	var directions := []
	var pending := []
	var ticks := 0
	var tiles := filled(81,-1)
	var clash := false
	var cat := 0
	var caught := false


	func setup() -> void:
		if key == "paint":
			for c in sample([10,11,12,19,20,21,28,29,30],2):
				walls.append_array([c,c/9*9+8-c%9,80-c,72-c/9*9+c%9])
			walls.sort()
		else:
			walls = [10,11,13,15,16,21,23,28,31,34,46,49,52,57,59,64,65,67,69,70]
			cat = first
		_leg()


	func _leg() -> void:
		pos = [43,37] if cat else [37,43]
		directions = ["stop","stop"]
		pending = [null,null]
		ticks = 120 if key == "paint" else 60
		caught = false
		stage("play",300)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if phase != "play" or not d.get("direction") is String or d.direction not in STEPS:
			return false
		pending[seat] = d.direction
		return true


	func _target(seat: int) -> int:
		var p: int = pos[seat]
		var n: int = p+STEPS[directions[seat]]
		return p if n < 0 or n >= 81 or absi(n%9-p%9)>1 or n in walls else n


	func expire() -> void:
		if phase == "switch":
			cat = 1-cat
			_leg()
			return
		ticks -= 1
		for i in 2:
			if pending[i] != null:
				directions[i] = pending[i]
				pending[i] = null
		var dest := [_target(0),_target(1)]
		clash = dest[0] == dest[1] or dest == [pos[1],pos[0]]
		if key == "paint":
			if not clash:
				for i in 2:
					if dest[i] != pos[i]:
						tiles[dest[i]] = i
				pos = dest
				scores = [tiles.count(0),tiles.count(1)]
			if not ticks:
				finish("timeout")
			return
		scores[1-cat] += 3
		caught = clash
		pos = dest
		if not caught and ticks%4 == 0:
			pos[cat] = _target(cat)
			caught = pos[0] == pos[1]
		if caught or not ticks:
			if cat == first:
				stage("switch",2200)
			else:
				finish("chase")


	func details(seat: int) -> Dictionary:
		var info := {"pos":pos,"walls":walls,"directions":directions,"pending":pending[seat],"ticks":ticks,"tick_ms":300}
		if key == "paint":
			info.merge({"tiles":tiles,"clash":clash})
		else:
			info.merge({"cat":cat,"caught":caught,"leg":1 if cat==first else 2})
		return info


class Race extends Game:
	const GOAL := 70
	var lanes := [1,1]
	var pending := [null,null]
	var boost := [0,0]
	var cooldown := [0,0]
	var events := ["",""]
	var ticks := 100
	var track := filled(GOAL+1,[-1,-1])


	func setup() -> void:
		for i in range(4,GOAL-1,3):
			var pair := sample(range(3),2)
			track[i] = [pair[0],pair[1] if i%2==0 else -1]
		stage("play",420)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if d.get("direction") not in ["left","right"]:
			return false
		var target: int = pending[seat] if pending[seat]!=null else lanes[seat]
		target += 1 if d.direction == "right" else -1
		if target < 0 or target > 2:
			return false
		pending[seat] = null if target == lanes[seat] else target
		return true


	func expire() -> void:
		ticks -= 1
		events = ["",""]
		for i in 2:
			if pending[i] != null:
				lanes[i] += 1 if pending[i] > lanes[i] else -1
				if lanes[i] == pending[i]:
					pending[i] = null
			if cooldown[i]:
				cooldown[i] -= 1
				continue
			var speed := 2 if boost[i] else 1
			boost[i] = maxi(0,boost[i]-1)
			for _step in speed:
				scores[i] += 1
				if scores[i] >= GOAL:
					break
				var segment: Array = track[scores[i]]
				if lanes[i] == segment[0]:
					events[i] = "bump"
					boost[i] = 0
					cooldown[i] = 2
					break
				if lanes[i] == segment[1]:
					events[i] = "boost"
					boost[i] = 3
		if GOAL in scores:
			finish("finish")
		elif not ticks:
			finish("timeout")


	func details(seat: int) -> Dictionary:
		var start_at: int = scores[seat]+1
		return {"lanes":lanes,"pending":pending[seat],"road":track.slice(start_at,start_at+8),"goal":GOAL,
			"events":events,"boost":boost,"cooldown":cooldown,"ticks":ticks,"tick_ms":420}
