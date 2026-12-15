extends "res://lan/game.gd"

const RADIUS := 43
const CENTRE := Vector2(500,335)
var shot := 0
var discs := []
var frames := []


func setup() -> void:
	stage("play",8000)


func _spawn() -> Array:
	for y in [880,880-4*RADIUS]:
		for offset in [0,-100,100,-200,200,-300,300,-400,400]:
			var point := Vector2(500+offset,y)
			if discs.all(func(d):return point.distance_to(Vector2(d[1],d[2])) >= 2*RADIUS):
				return [500+offset,y]
	return [500,880]


func act(seat: int, d: Dictionary, _time: int) -> bool:
	if phase != "play" or seat != (first+shot)%2 or not valid(d.get("dx"),-850,850) or not valid(d.get("dy"),-1000,-60):
		return false
	var velocity := Vector2(d.dx,d.dy)
	if velocity.length() < 100 or velocity.length() > 1001:
		return false
	discs.append([seat]+_spawn())
	_simulate(velocity*2.6)
	scores = [0,0]
	for i in discs.size():
		var disc: Array = discs[i]
		disc[1] = frames[-1][2*i]
		disc[2] = frames[-1][2*i+1]
		var distance := CENTRE.distance_to(Vector2(disc[1],disc[2]))
		scores[disc[0]] += int(distance <= 285)+int(distance <= 190)+int(distance <= 90)
	stage("replay",frames.size()*50+250)
	return true


func _simulate(velocity: Vector2) -> void:
	var positions: Array[Vector2] = []
	var speeds: Array[Vector2] = []
	for disc in discs:
		positions.append(Vector2(disc[1],disc[2]))
		speeds.append(Vector2.ZERO)
	speeds[-1] = velocity
	for n in 251:
		if n%5 == 0:
			var frame := []
			for p in positions:
				frame.append(roundi(p.x))
				frame.append(roundi(p.y))
			frames.append(frame)
			if speeds.all(func(v):return v == Vector2.ZERO):
				break
		for i in positions.size():
			positions[i] += speeds[i]*0.01
			speeds[i] = speeds[i].move_toward(Vector2.ZERO,13.5)
		for i in positions.size():
			for j in range(i+1,positions.size()):
				var delta := positions[j]-positions[i]
				var overlap := 2*RADIUS-delta.length()
				if overlap <= 0:
					continue
				var normal := delta.normalized() if not delta.is_zero_approx() else Vector2.RIGHT
				positions[i] -= normal*overlap*0.5
				positions[j] += normal*overlap*0.5
				var impulse := maxf(0,(speeds[i]-speeds[j]).dot(normal))*0.94
				speeds[i] -= normal*impulse
				speeds[j] += normal*impulse
			for axis in 2:
				var p: float = positions[i][axis]
				if p < RADIUS or p > 1000-RADIUS:
					positions[i][axis] = clampf(p,RADIUS,1000-RADIUS)
					speeds[i][axis] = absf(speeds[i][axis])*(0.8 if p<RADIUS else -0.8)


func expire() -> void:
	shot += 1
	frames = []
	if shot == 6:
		finish()
	else:
		setup()


func details(_seat: int) -> Dictionary:
	return {"discs":discs,"frames":frames,"turn":(first+shot)%2,"shot":shot,"spawn":_spawn(),"frame_ms":50}
