extends RefCounted
# 练习时只负责填补必须由另一人提交的操作。双方轮流玩的项目直接交给下一位玩家。

const REPLIES := ["我想和朋友一起去看海。", "今天又学会了一个新游戏。", "下次想试试自己做甜点。", "最开心的是有人陪我一起玩。", "周末想去公园散步。"]


static func prepare(game) -> void:
	if game.finished:
		return
	match game.key:
		"digits":
			if game.answers[1]==null:
				game.act(1,{"digits":"%04d" % randi_range(0,9999)},game.elapsed)
		"cake":
			if game.phase=="hide" and game.secrets[1]==null:
				game.act(1,{"index":randi_range(0,8)},game.elapsed)
		"quiz":
			if game.phase=="play" and not game.locked[1]:
				game.act(1,{"answer":randi_range(0,1),"guess":randi_range(0,1)},game.elapsed)
		"chat":
			if game.phase=="play" and not game.locked[1]:
				game.act(1,{"text":REPLIES[game.number-1]},game.elapsed)
			elif game.phase=="reveal" and not game.confirmed[1]:
				game.act(1,{"op":"next"},game.elapsed)
		"penalty","auction":
			if game.phase=="play" and game.answers[1]==null:
				var choice := {"lane":randi_range(0,2)} if game.key=="penalty" else {"bid":game.hands[1].pick_random()}
				game.act(1,choice,game.elapsed)
		"penguin":
			if game.phase=="play" and game.aims[1]==null:
				game.act(1,{"dx":-randi_range(200,700),"dy":randi_range(-300,300)},game.elapsed)
		"dive":
			if game.phase=="play" and game.bag[1] and game.choices[1]==null:
				game.act(1,{"choice":"go" if randi_range(0,3)>=game.depth else "bank"},game.elapsed)
		"odd":
			if game.levels[0]==10:
				game.finish()
		"jump":
			if game.jumps[0].size()==8:
				game.finish()
		"draw":
			# 单机只练画图，不模拟识图，不给出虚假的猜题结果。
			game.artist = 0


static func advance(game) -> bool:
	if game.finished:
		return false
	if game.key=="cake" and game.phase=="pick" and game.turn==1 and game.elapsed>=720:
		var free: Array = range(9).filter(func(n):return n not in game.eaten[1])
		return game.act(1,{"index":free.pick_random()},game.elapsed)
	if game.key=="light" and game.phase=="go" and game.times[1]==null and game.elapsed>=420:
		return game.act(1,{"op":"tap"},game.elapsed)
	if game.phase!="play" or game.key not in ["snake","paint","chase"] or game.elapsed<game.duration/2 or game.pending[1]!=null:
		return false
	if game.key=="snake":
		var options := []
		var head: int = game.bodies[1][0]
		for direction in game.STEP:
			var cell: int = head+game.STEP[direction]
			if cell>=0 and cell<225 and absi(cell%15-head%15)<=1 and cell not in game.bodies[1] and cell not in game.bodies[0]:
				options.push_back(direction)
				if cell in game.food or direction==game.headings[1] and randf()<0.7:
					break
		if not options.is_empty():
			game.act(1,{"direction":options.back()},game.elapsed)
	else:
		var best := INF
		var move := "stop"
		for direction in ["left","right","up","down"]:
			var n: int = game.pos[1]+game.STEPS[direction]
			if n<0 or n>=81 or absi(n%9-game.pos[1]%9)>1 or n in game.walls:
				continue
			var score := randf()
			if game.key=="paint":
				score += 2.0 if game.tiles[n]==1 else 0.0
			else:
				var target: int = game.pos[0]
				var distance := absi(n%9-target%9) + absi(n/9-target/9)
				score += distance if game.cat==1 else -distance
			if score<best:
				best = score
				move = direction
		game.act(1,{"direction":move},game.elapsed)
	# 方向只在下个物理步显示，不必提前刷新画面。
	return false
