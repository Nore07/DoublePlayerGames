extends SceneTree

const Catalog := preload("res://arcade/catalog.gd")


func _initialize() -> void:
	if Catalog.GAMES.size() != 30 or Catalog.FAST.size() != 21:
		printerr("FAIL: expected 30 games and 21 quick games, got ", Catalog.GAMES.size(), " and ", Catalog.FAST.size())
		quit(1)
		return
	var seen := {}
	for key in Catalog.GAMES:
		var title: String = Catalog.title(key)
		if title.is_empty() or title in seen or Catalog.icon(key) == null:
			printerr("FAIL: missing title or icon for ", key)
			quit(1)
			return
		seen[title] = true
	seen.clear()
	for key in Catalog.FAST:
		if key in seen or not Catalog.GAMES.has(key):
			printerr("FAIL: duplicate or unknown game in quick pool")
			quit(1)
			return
		seen[key] = true
	print("PASS: 30 games, 30 icons and 21 unique quick games")
	quit(0)
