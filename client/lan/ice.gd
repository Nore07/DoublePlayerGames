extends "res://lan/round.gd"

const RADIUS := 44.0
const CENTRE := Vector2(500,335)
const STEP := 0.016

var phase := "play"
var shot := 0
var positions: Array[Vector2] = []
var owners := []
var frames := []
var spawn := Vector2(500,880)


func setup() -> void:
	duration = 15000


func turn() -> int:
	return (starter+shot) % 2


func play(seat: int, action: Dictionary, _lag: int) -> bool:
	if phase != "play" or seat != turn():
		return false
	if not valid(action.get("dx"),850,-850) or not valid(action.get("dy"),-60,-1000):
		return false
	var velocity := Vector2(action.dx,action.dy)
	if velocity.length() < 99 or velocity.length() > 1001:
		return false
	owners.append(seat)
	positions.append(spawn)
	_simulate(velocity)
	phase = "replay"
	reset_clock(frames.size()*16 + 180)
	return true


func expire() -> void:
	# 发球超时记作弃球。最后一球完成回放再结算。
	shot += 1
	if shot == 6:
		compare("六次发球 · 按球心所在环计分")
		return
	frames.clear()
	phase = "play"
	_find_spawn()
	reset_clock(15000)


func _find_spawn() -> void:
	for y in [880,770]:
		for offset in [0,110,-110,220,-220,330,-330]:
			var point := Vector2(500+offset,y)
			var free := true
			for p in positions:
				if p.distance_to(point) < RADIUS*2:
					free = false
					break
			if free:
				spawn = point
				return


func _simulate(velocity: Vector2) -> void:
	var speeds: Array[Vector2] = []
	speeds.resize(positions.size())
	speeds.fill(Vector2.ZERO)
	speeds[-1] = velocity
	for frame in 120:
		var coords := []
		for p in positions:
			coords.append(roundi(p.x))
			coords.append(roundi(p.y))
		frames.append(coords)
		if speeds.all(func(v: Vector2): return v.is_zero_approx()):
			break
		for i in positions.size():
			positions[i] += speeds[i] * STEP
			speeds[i] = speeds[i].move_toward(Vector2.ZERO,12)
		for i in positions.size():
			for j in range(i+1,positions.size()):
				var delta := positions[j]-positions[i]
				var overlap := RADIUS*2 - delta.length()
				if overlap <= 0:
					continue
				var normal := delta.normalized() if not delta.is_zero_approx() else Vector2.RIGHT
				positions[i] -= normal * overlap/2
				positions[j] += normal * overlap/2
				# 等质量圆盘，只交换沿碰撞法线的分速度。
				var hit := maxf(0,(speeds[i]-speeds[j]).dot(normal))*0.92
				speeds[i] -= normal * hit
				speeds[j] += normal * hit
		for i in positions.size():
			for axis in 2:
				var value: float = positions[i][axis]
				if value < 50 or value > 950:
					positions[i][axis] = clampf(value,50,950)
					speeds[i][axis] *= -0.85
	scores = [0,0]
	for i in positions.size():
		var r := CENTRE.distance_to(positions[i])
		scores[owners[i]] += int(r <= 285) + int(r <= 190) + int(r <= 90)


func view(_seat: int) -> Dictionary:
	var discs := []
	for i in positions.size():
		discs.append([owners[i],roundi(positions[i].x),roundi(positions[i].y)])
	return {"phase":phase, "turn":turn(), "shot":shot, "spawn":[spawn.x,spawn.y],
		"discs":discs, "frames":frames, "frame_ms":16}
