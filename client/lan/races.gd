extends "res://lan/round.gd"

var links := []
var distance := []
var positions := [0,0]
var picture := 0
var boards := []
var levels := [0,0]
var missed := [[],[]]
var differences := []
var served := [0,0]
var filled := [0,0]
var mistakes := [0,0]
var orders := []


func setup() -> void:
	match key:
		"maze":
			duration = 40000
			_generate_maze()
		"puzzle":
			duration = 40000
			picture = randi_range(0,3)
			var tiles := range(9)
			while _correct(tiles) > 2:
				tiles.shuffle()
			boards = [tiles, tiles.duplicate()]
			scores = [_correct(tiles), _correct(tiles)]
		"odd":
			duration = 25000
			for i in 10:
				differences.append([randi_range(0,11),randi_range(0,2),randi_range(0,15)])
		"kitchen":
			duration = 35000
			for i in 8:
				var food := []
				for n in (3 + i / 3):
					food.append(randi_range(0,5))
				orders.append(food)


func _generate_maze() -> void:
	# 从终点生成一棵随机树，到终点的唯一距离可在开局时算好。
	for i in 49:
		links.append([])
		distance.append(-1)
	distance[48] = 0
	var stack := [48]
	while not stack.is_empty():
		var here: int = stack.back()
		var options := []
		for target in [here-7,here+7,here-1,here+1]:
			if target < 0 or target >= 49 or distance[target] >= 0:
				continue
			if absi(here % 7 - target % 7) <= 1:
				options.append(target)
		if options.is_empty():
			stack.pop_back()
			continue
		var next: int = options.pick_random()
		links[here].append(next)
		links[next].append(here)
		distance[next] = distance[here]+1
		stack.append(next)
	scores = [distance[0],distance[0]]


func _correct(tiles: Array) -> int:
	var count := 0
	for i in tiles.size():
		if tiles[i] == i:
			count += 1
	return count


func play(seat: int, action: Dictionary, _lag: int) -> bool:
	var idx: Variant = action.get("index")
	match key:
		"maze":
			if not valid(idx,48) or idx not in links[positions[seat]]:
				return false
			positions[seat] = idx
			scores[seat] = distance[idx]
			if idx == 48:
				finish(seat, "先到旗子 · 数字为剩余步数")
		"puzzle":
			if not valid(action.get("a"),8) or not valid(action.get("b"),8) or action.a == action.b:
				return false
			var tiles: Array = boards[seat]
			var old: int = tiles[action.a]
			tiles[action.a] = tiles[action.b]
			tiles[action.b] = old
			scores[seat] = _correct(tiles)
			if scores[seat] == 9:
				finish(seat, "九块拼图全部归位")
		"odd":
			if not valid(idx,15) or levels[seat] == 10 or idx in missed[seat]:
				return false
			if idx == differences[levels[seat]][2]:
				levels[seat] += 1
				scores[seat] += 2
				missed[seat].clear()
			else:
				missed[seat].append(idx)
				scores[seat] = maxi(0,scores[seat]-1)
			if levels == [10,10]:
				compare("完成十关")
		"kitchen":
			if not valid(idx,5):
				return false
			var order: Array = orders[served[seat]]
			if idx == order[filled[seat]]:
				filled[seat] += 1
				scores[seat] += 1
				if filled[seat] == order.size():
					filled[seat] = 0
					served[seat] += 1
					if served[seat] == 8:
						finish(seat, "先完成八单")
			else:
				mistakes[seat] += 1
				scores[seat] -= filled[seat]
				filled[seat] = 0
	return true


func expire() -> void:
	if key == "maze":
		finish(DRAW if scores[0] == scores[1] else (0 if scores[0] < scores[1] else 1), "时间到 · 剩余步数少者胜")
	else:
		compare("时间到 · 比较进度与得分")


func view(seat: int) -> Dictionary:
	match key:
		"maze": return {"positions":positions, "links":links}
		"puzzle": return {"picture":picture, "tiles":boards[seat]}
		"odd":
			var diff: Array = differences[mini(9,levels[seat])]
			return {"level":levels[seat], "total":10, "sprite":diff[0], "variant":diff[1],
				"odd":diff[2], "missed":missed[seat]}
		"kitchen":
			return {"order":orders[mini(7,served[seat])], "served":served,
				"filled":filled[seat], "mistakes":mistakes[seat]}
	return {}
