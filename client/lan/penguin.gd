extends "res://lan/game.gd"

const CENTER := Vector2(500,500)
var positions := [[290,500],[710,500]]
var radius := 480
var start_radius := 480
var number := 0
var aims := []
var frames := []
var out := []


func setup() -> void:
	number += 1
	start_radius = radius
	aims = [null,null]
	frames = []
	out = [false,false]
	stage("play",7000)


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if phase!="play" or aims[seat]!=null or not valid(d.get("dx"),-1000,1000) or not valid(d.get("dy"),-1000,1000):
		return false
	if Vector2(d.dx,d.dy).length() > 1001:
		return false
	aims[seat] = [d.dx,d.dy]
	if null not in aims:
		_replay()
	return true


func _replay() -> void:
	var p: Array[Vector2] = []
	var v: Array[Vector2] = []
	for i in 2:
		p.append(Vector2(positions[i][0],positions[i][1]))
		v.append(Vector2(aims[i][0],aims[i][1])*1.45 if aims[i]!=null else Vector2.ZERO)
	frames.append(positions[0]+positions[1])
	for tick_index in range(1,151):
		for i in 2:
			p[i] += v[i]*0.01
			v[i] = v[i].move_toward(Vector2.ZERO,12.5)
		var delta := p[1]-p[0]
		var overlap := 116-delta.length()
		if overlap > 0:
			var normal := delta.normalized() if not delta.is_zero_approx() else Vector2.RIGHT
			p[0] -= normal*overlap*0.5
			p[1] += normal*overlap*0.5
			var impulse := maxf(0,(v[0]-v[1]).dot(normal))*0.94
			v[0] -= normal*impulse
			v[1] += normal*impulse
		var ended := (v[0]==Vector2.ZERO and v[1]==Vector2.ZERO) or p.any(func(x):return CENTER.distance_to(x)>radius)
		if ended or tick_index%5==0:
			frames.append([p[0].x,p[0].y,p[1].x,p[1].y].map(func(x):return snappedf(x,0.01)))
		if ended:
			break
	positions = [frames.back().slice(0,2),frames.back().slice(2)]
	_check_out()
	if true not in out and number<7:
		radius -= 45
		_check_out()
	stage("replay",(frames.size()-1)*50+1000)


func _distance(i: int) -> float:
	return CENTER.distance_to(Vector2(positions[i][0],positions[i][1]))


func _check_out() -> void:
	out = [_distance(0)>radius,_distance(1)>radius]


func expire() -> void:
	if phase == "play":
		_replay()
	elif true in out:
		scores = [int(not out[0]),int(not out[1])]
		finish("splash")
	elif number == 7:
		var a := roundi(_distance(0)*10)
		var b := roundi(_distance(1)*10)
		scores = [int(a<b),int(b<a)]
		finish("center")
	else:
		setup()


func details(seat: int) -> Dictionary:
	var info := {"positions":positions,"frames":frames,"frame_ms":50,"radius":radius,"start_radius":start_radius,
		"number":number,"total":7,"out":out,"locked":aims.map(func(a):return a!=null)}
	if aims[seat]!=null:
		info.aim = aims[seat]
	return info
