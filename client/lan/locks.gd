extends "res://lan/game.gd"

const UP := 1
const RIGHT := 2
const DOWN := 4
const LEFT := 8
const OPPOSITE := {UP:DOWN, RIGHT:LEFT, DOWN:UP, LEFT:RIGHT}
var number := 0
var side := 0
var tiles := []
var owners := []
var lit := []
var entry := 0
var exit := 0
var remaining := 0


func setup() -> void:
	_new_lock(75000)


func _path() -> Array:
	var row := randi_range(0,side-1)
	var path := [row*side]
	for col in range(1,side-1):
		path.append(row*side+col)
		var options := range(side).filter(func(i):return i!=row and absi(row-i)<=number)
		var dest: int = options.pick_random()
		while row != dest:
			row += 1 if row<dest else -1
			path.append(row*side+col)
	path.append(row*side+side-1)
	return path


func _rotate(mask: int) -> int:
	return ((mask<<1)&15) | (mask>>3)


func _new_lock(left: int) -> void:
	number += 1
	side = number+2
	var path := _path()
	entry = path[0]
	exit = path[-1]
	tiles = filled(side*side,0)
	owners = filled(side*side,-1)
	var direction := {-side:UP, 1:RIGHT, side:DOWN, -1:LEFT}
	var starter := (first+number-1)%2
	for i in path.size():
		var cell: int = path[i]
		var incoming: int = direction[path[i-1]-cell] if i else LEFT
		var outgoing: int = direction[path[i+1]-cell] if cell!=exit else RIGHT
		var mask := incoming | outgoing
		for _j in (1 if mask in [LEFT|RIGHT,UP|DOWN] else randi_range(1,3)):
			mask = _rotate(mask)
		tiles[cell] = mask
		owners[cell] = (starter+i)%2 if cell!=exit else 1-starter
	lit.clear()
	remaining = 0
	stage("play",left)


func _powered() -> bool:
	var offsets := {UP:-side, RIGHT:1, DOWN:side, LEFT:-1}
	var cell := entry
	var incoming := LEFT
	lit.clear()
	while cell >= 0 and cell < tiles.size() and cell not in lit and (tiles[cell]&incoming):
		lit.append(cell)
		var outgoing: int = tiles[cell]^incoming
		if outgoing == RIGHT and cell%side == side-1:
			return cell == exit
		if outgoing == LEFT and cell%side == 0:
			break
		cell += offsets[outgoing]
		incoming = OPPOSITE[outgoing]
	return false


func act(seat: int, d: Dictionary, time: int) -> bool:
	if phase!="play" or d.get("op")!="rotate" or not valid(d.get("index"),0,tiles.size()-1) or owners[d.index]!=seat:
		return false
	tiles[d.index] = _rotate(tiles[d.index])
	if _powered():
		scores = [number,number]
		if number == 3:
			finish()
		else:
			remaining = duration-time
			stage("open",900)
	return true


func expire() -> void:
	if phase == "open":
		_new_lock(remaining)
	else:
		finish("timeout")


func details(_seat: int) -> Dictionary:
	return {"number":number,"side":side,"start":entry,"exit":exit,"tiles":tiles,"owners":owners,"lit":lit,"remaining":remaining}
