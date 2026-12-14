extends RefCounted


static func draw_games(pool: Array) -> Array:
	if pool.size() < 2:
		return []
	var result := []
	while result.size() < 5:
		var bag := pool.duplicate()
		bag.shuffle()
		if not result.is_empty() and bag[0] == result.back():
			bag.reverse()
		result.append_array(bag)
	return result.slice(0, 5)
