extends RefCounted

const Game := preload("res://lan/game.gd")


class Snake extends Game:
	const STEP := {"left":-1,"right":1,"up":-15,"down":15}
	var bodies := [[63,62,61],[161,162,163]]
	var headings := ["right","left"]
	var pending := [null,null]
	var causes := ["",""]
	var food := []
	var ticks := 150


	func setup() -> void:
		_refill()
		stage("play",400)


	func _refill() -> void:
		var options := range(225).filter(func(i):return i not in bodies[0] and i not in bodies[1] and i not in food)
		food.append_array(sample(options,4-food.size()))


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not d.get("direction") is String or d.direction not in STEP or STEP[d.direction] == -STEP[headings[seat]]:
			return false
		pending[seat] = d.direction
		return true


	func expire() -> void:
		ticks -= 1
		var heads := []
		var trails := []
		for i in 2:
			if pending[i] != null:
				headings[i] = pending[i]
				pending[i] = null
			var p: int = bodies[i][0]
			var n: int = p + STEP[headings[i]]
			if n < 0 or n >= 225 or absi(n%15-p%15)>1:
				causes[i] = "wall"
				n = -1
			heads.append(n)
			trails.append(bodies[i] if n in food else bodies[i].slice(0,-1))
		for i in 2:
			if heads[i] == -1:
				continue
			if heads[0] == heads[1]:
				causes[i] = "head"
			elif heads[i] in trails[i]:
				causes[i] = "self"
			elif heads[i] in trails[1-i]:
				causes[i] = "body"
		if causes != ["",""]:
			finish("collision")
			winner = causes.find("") if "" in causes else null
			return
		for i in 2:
			bodies[i] = [heads[i]] + trails[i]
			if heads[i] in food:
				scores[i] += 1
				food.erase(heads[i])
		if food.size()<4:
			_refill()
		if ticks == 0 or food.is_empty():
			finish("timeout" if not ticks else "complete")


	func details(seat: int) -> Dictionary:
		return {"side":15,"bodies":bodies,"headings":headings,"pending":pending[seat],"food":food,
			"causes":causes,"ticks":ticks,"tick_ms":400}


class Crane extends Game:
	var pos := 24
	var blocks := sample([8,10,12,22,26,36,38,40],6)
	var destinations := []
	var target := 0


	func setup() -> void:
		blocks.sort()
		_target()
		stage("play",60000)


	func _target() -> void:
		var options := range(49).filter(func(i):return i not in blocks and i not in destinations and i/7 != pos/7 and i%7 != pos%7)
		target = options.pick_random()
		destinations.append(target)


	func act(seat: int, d: Dictionary, _time: int) -> bool:
		if not valid(d.get("delta"),-1,1) or d.delta == 0:
			return false
		var n: int = pos + d.delta * (1 if seat == first else 7)
		if n < 0 or n >= 49 or absi(n%7-pos%7)>1 or n in blocks:
			return false
		pos = n
		if pos == target:
			scores[0] += 1
			scores[1] += 1
			if scores[0] == 5:
				finish()
			else:
				_target()
		return true


	func details(_seat: int) -> Dictionary:
		return {"pos":pos,"blocks":blocks,"target":target,"horizontal":first,"total":5}
