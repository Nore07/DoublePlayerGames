extends "res://lan/game.gd"

const SIDE := 13
const END := 168
var links := []
var distance := []
var positions := [0,0]
var moves := [0,0]
var trails := [[0],[0]]


func setup() -> void:
	for i in END+1:
		links.append([])
	_carve()
	distance = _distances(END)
	stage("play",60000)


func _adjacent(i: int) -> Array:
	var cells := []
	for n: int in [i-SIDE,i+SIDE,i-1,i+1]:
		if n >= 0 and n <= END and absi(n%SIDE-i%SIDE) <= 1:
			cells.append(n)
	return cells


func _distances(source: int) -> Array:
	var dist := filled(END+1,-1)
	dist[source] = 0
	var queue := [source]
	var index := 0
	while index < queue.size():
		var p: int = queue[index]
		index += 1
		for next in links[p]:
			if dist[next] < 0:
				dist[next] = dist[p]+1
				queue.append(next)
	return dist


func _connect(a: int, b: int) -> void:
	links[a].append(b)
	links[b].append(a)


# Start with independent paths on either side of the diagonal.
func _route() -> Array:
	for _attempt in 20:
		var path := [0,1]
		var seen := {0:true,1:true}
		while path.size() > 1:
			var current: int = path.back()
			if current == END-SIDE:
				if path.size() >= 34 and path.size() <= 52:
					return path + [END]
				break
			var options := _adjacent(current).filter(func(i):return i%SIDE > i/SIDE and i not in seen)
			if options.is_empty():
				path.pop_back()
			else:
				var n: int = options.pick_random()
				path.append(n)
				seen[n] = true
	var fallback := [0,1]
	for x in range(2,SIDE-1,2):
		var depth := randi_range(1,mini(2,x-1))
		for y in depth+1:
			fallback.append(x+y*SIDE)
		for y in range(depth,-1,-1):
			fallback.append(x+1+y*SIDE)
	return fallback + range(SIDE-1,END+1,SIDE)


func _carve() -> void:
	var outer := _route()
	var inner := _route().map(func(i):return (i%SIDE)*SIDE+i/SIDE)
	for path in [outer,inner]:
		for i in path.size()-1:
			_connect(path[i],path[i+1])
	var frontier := outer + inner.slice(1,-1)
	while not frontier.is_empty():
		var index := randi_range(0,frontier.size()-1)
		var cell: int = frontier[index]
		for _i in randi_range(2,6):
			var choices := _adjacent(cell).filter(func(p):return links[p].is_empty())
			if choices.is_empty():
				break
			var n: int = choices.pick_random()
			_connect(cell,n)
			frontier.append(n)
			cell = n
		if cell == frontier[index]:
			frontier.remove_at(index)
	# Add loops only if both directions still leave a long enough solution.
	var walls := []
	for a in END:
		for b in _adjacent(a):
			if b > a and b not in links[a]:
				walls.append([a,b])
	walls.shuffle()
	var minimum := mini(34+2*randi_range(0,5),mini(outer.size(),inner.size())-1)
	var openings := 0
	var from_start := _distances(0)
	var from_end := _distances(END)
	for wall in walls:
		var a: int = wall[0]
		var b: int = wall[1]
		if 1+mini(from_start[a]+from_end[b],from_start[b]+from_end[a]) < minimum:
			continue
		if absi(from_start[a]-from_start[b]) < 5 and absi(from_end[a]-from_end[b]) < 5:
			continue
		_connect(a,b)
		openings += 1
		if openings == 10:
			break
		from_start = _distances(0)
		from_end = _distances(END)


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if not valid(d.get("index"),0,END) or d.index not in links[positions[seat]]:
		return false
	positions[seat] = d.index
	moves[seat] += 1
	var trail: Array = trails[seat]
	if d.index in trail:
		trail.resize(trail.find(d.index)+1)
	else:
		trail.append(d.index)
	scores[seat] = distance[0]-distance[d.index]
	if d.index == END:
		finish()
	return true


func details(seat: int) -> Dictionary:
	var info := {"side":SIDE,"moves":moves,"links":links,"positions":positions,
		"left":[distance[positions[0]],distance[positions[1]]],"trail":trails[seat]}
	if finished:
		var solution := [0]
		while solution.back() != END:
			var p: int = solution.back()
			for n in links[p]:
				if distance[n] < distance[p]:
					solution.append(n)
					break
		info.solution = solution
	return info
