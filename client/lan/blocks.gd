extends "res://lan/game.gd"
# Both seats consume the same shuffled sequence at independent speeds.
const WIDTH := 10
const HEIGHT := 20
const FLOOR := 9
const FORMS := [
	[], [[0,0],[1,0],[2,0],[3,0]], [[0,0],[1,0],[0,1],[1,1]],
	[[1,0],[0,1],[1,1],[2,1]], [[1,0],[2,0],[0,1],[1,1]], [[0,0],[1,0],[1,1],[2,1]],
	[[0,0],[0,1],[1,1],[2,1]], [[2,0],[0,1],[1,1],[2,1]]
]
var boards := [filled(200,0),filled(200,0)]
var bag := []
var kinds := [0,0]
var forms := [[],[]]
var origins := [Vector2i.ZERO,Vector2i.ZERO]
var revisions := [0,0]
var raised := [0,0]
var cancelled := [0,0]
var sent := [0,0]
var cleared := [0,0]
var overflow := [false,false]
var ticks := 120


func setup() -> void:
	for i in 2:
		_spawn(i)
	stage("play",500)


func _extent(form: Array, axis: int) -> int:
	var size := 0
	for p in form:
		size = maxi(size,p[axis]+1)
	return size


func _spawn(seat: int) -> void:
	var index: int = revisions[seat]
	if index+1>=bag.size():
		bag.append_array(sample(range(1,8),7))
	kinds[seat] = bag[index]
	forms[seat] = FORMS[kinds[seat]]
	origins[seat] = Vector2i((WIDTH-_extent(forms[seat],0))/2,0)
	if not _fits(seat,forms[seat],origins[seat]):
		overflow[seat] = true


func _fits(seat: int, form: Array, origin: Vector2i) -> bool:
	for p in form:
		var x: int = origin.x+p[0]
		var y: int = origin.y+p[1]
		if x<0 or x>=WIDTH or y<0 or y>=HEIGHT or boards[seat][WIDTH*y+x]:
			return false
	return true


func _cells(seat: int, ghost := false) -> Array:
	if overflow[seat]:
		return []
	var origin: Vector2i = origins[seat]
	while ghost and _fits(seat,forms[seat],origin+Vector2i.DOWN):
		origin.y += 1
	var cells := []
	for p in forms[seat]:
		cells.append((origin.y+p[1])*WIDTH+origin.x+p[0])
	return cells


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if d.get("revision") != revisions[seat]:
		return false
	var origin: Vector2i = origins[seat]
	var form: Array = forms[seat]
	match d.get("op"):
		"drop":
			_settle([seat])
			return true
		"left","right":
			origin.x += 1 if d.op=="right" else -1
			if _fits(seat,form,origin):
				origins[seat] = origin
				return true
		"rotate":
			var top := _extent(form,1)-1
			var rotated := form.map(func(p):return [top-p[1],p[0]])
			origin.x = mini(origin.x,WIDTH-_extent(rotated,0))
			origin.y = mini(origin.y,HEIGHT-raised[seat]-_extent(rotated,1))
			for shift: Vector2i in [Vector2i.ZERO,Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i(-2,0),Vector2i(2,0),Vector2i(0,-2)]:
				if _fits(seat,rotated,origin+shift):
					origins[seat] = origin+shift
					forms[seat] = rotated
					return true
	return false


func expire() -> void:
	ticks -= 1
	var landing := []
	for i in 2:
		if _fits(i,forms[i],origins[i]+Vector2i.DOWN):
			origins[i] += Vector2i.DOWN
		else:
			landing.append(i)
	_settle(landing)
	if not finished and not ticks:
		finish("timeout")


func _land(seat: int) -> int:
	var board: Array = boards[seat]
	for cell in _cells(seat,true):
		board[cell] = kinds[seat]
	var kept := []
	var lines := 0
	for y in HEIGHT-raised[seat]:
		var row := board.slice(y*WIDTH,y*WIDTH+WIDTH)
		if 0 in row:
			kept.append_array(row)
		else:
			lines += 1
	cleared[seat] = lines
	scores[seat] += lines
	cancelled[seat] = mini(lines,raised[seat])
	raised[seat] -= cancelled[seat]
	boards[seat] = filled((lines+cancelled[seat])*WIDTH,0) + kept + filled(raised[seat]*WIDTH,FLOOR)
	revisions[seat] += 1
	return lines-cancelled[seat]


func _lift(seat: int, layers: int, falling: bool) -> void:
	for _i in layers:
		if boards[seat].slice(0,WIDTH).any(func(n):return n!=0):
			overflow[seat] = true
		if raised[seat] == HEIGHT:
			break
		boards[seat] = boards[seat].slice(WIDTH) + filled(WIDTH,FLOOR)
		raised[seat] += 1
		if falling and not overflow[seat] and not _fits(seat,forms[seat],origins[seat]):
			if origins[seat].y == 0:
				overflow[seat] = true
			else:
				origins[seat].y -= 1


func _settle(seats: Array) -> void:
	var attacks := [0,0]
	for i in seats:
		attacks[i] = _land(i)
	for i in seats:
		sent[i] = maxi(0,attacks[i]-attacks[1-i])
		if sent[i]:
			_lift(1-i,sent[i],1-i not in seats)
	for i in seats:
		_spawn(i)
	if true in overflow:
		finish("overflow")
		winner = null if false not in overflow else int(overflow[0])


func details(seat: int) -> Dictionary:
	var preview: int = bag[revisions[seat]+1]
	return {"width":WIDTH,"height":HEIGHT,"raised":raised,"board":boards[seat],"opponent":boards[1-seat],
		"kind":kinds[seat],"fall":_cells(seat),"ghost":_cells(seat,true),"next":preview,"preview":FORMS[preview],
		"other_kind":kinds[1-seat],"other_fall":_cells(1-seat),"cancelled":cancelled[seat],"sent":sent[seat],
		"cleared":cleared[seat],"overflow":overflow,"revision":revisions[seat],"tick_ms":500,"ticks":ticks}
