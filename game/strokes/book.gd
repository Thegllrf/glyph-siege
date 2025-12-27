extends RefCounted
## What the player has practised: the ink that all games together brought, and the level of each stroke.
## Everything is static, like setup/options.gd. A file of its own beside the others (save/store.gd):
## a damaged one costs no records, and an older version of the game leaves it alone.
## The ink that is left is never saved. It follows from the two others, so nothing can get lost between them.

const Strokes := preload("res://strokes/strokes.gd")
const Store := preload("res://save/store.gd")
const FILE := "strokes.json"

static var folder := "user://" # Empty: nothing is read or written.
static var earned := 0
static var levels := {} # Stroke -> 0 to 5.
static var game := 0 # The last game of ten rounds that was paid, and how much it has got so far.
static var given := 0
static var plain := false # 不带加成: play without what the strokes give.
static var _loaded := false


static func load_once() -> void:
	if _loaded:
		return
	_loaded = true
	# Tests, bots and picture scripts run as the main loop (`-s`). They must not touch the player's own file.
	if folder == "user://" and Engine.get_main_loop().get_script():
		folder = ""
	var saved := Store.read_file(folder.path_join(FILE)) if folder != "" else {}
	for id: String in Strokes.ids():
		levels[id] = _whole(saved, id, Strokes.MOST)
	# Whoever has practised must have had the ink for it, whatever became of the number.
	earned = maxi(_whole(saved, "ink", 1 << 30), spent())
	plain = _whole(saved, "plain", 1) == 1
	game = _whole(saved, "game", 1 << 30)
	given = _whole(saved, "given", 1 << 30)


static func _whole(data: Dictionary, key: String, most: int) -> int:
	var value: Variant = data.get(key)
	return int(value) if value is float and value >= 0 and value <= most else 0


static func save() -> void:
	if folder == "":
		return
	var data := {"ink": earned, "plain": int(plain), "game": game, "given": given}
	data.merge(levels)
	Store.write_file(folder.path_join(FILE), data)


static func earn(amount: int, for_game := 0, in_all := 0) -> void:
	load_once()
	if amount > 0:
		if for_game:
			game = for_game
			given = in_all
		earned += amount
		save()


static func spent() -> int:
	return levels.values().reduce(func(sum: int, level: int) -> int: return sum + Strokes.spent(level), 0)


## What is left to practise with.
static func ink() -> int:
	load_once()
	return earned - spent()


static func level(id: String) -> int:
	load_once()
	return levels[id]


static func total() -> int:
	load_once()
	return levels.values().reduce(func(sum: int, each: int) -> int: return sum + each, 0)


## Every stroke is there.
static func is_whole() -> bool:
	load_once()
	return levels.values().all(func(each: int) -> bool: return each > 0)


## Of the next level, -1 at the last.
static func cost(id: String) -> int:
	return Strokes.COSTS[level(id)] if level(id) < Strokes.MOST else -1


static func can(id: String) -> bool:
	return cost(id) >= 0 and ink() >= cost(id)


static func can_any() -> bool:
	return Strokes.ids().any(can)


## What the cheapest next level costs more than there is.
static func short() -> int:
	var costs := Strokes.ids().map(cost).filter(func(each: int) -> bool: return each >= 0)
	return maxi(0, costs.min() - ink()) if costs else 0


## False if there is not enough ink or nothing left to learn.
static func practise(id: String) -> bool:
	if not can(id):
		return false
	levels[id] += 1
	save()
	return true


## One level back. The ink returns by itself.
static func undo(id: String) -> bool:
	if level(id) == 0:
		return false
	levels[id] -= 1
	save()
	return true


static func clear() -> void:
	load_once()
	for id: String in levels:
		levels[id] = 0
	save()


static func leave_out(yes: bool) -> void:
	load_once()
	plain = yes
	save()


## The levels that count in a game that starts now.
static func active() -> int:
	return 0 if plain else total()


## The sum of all strokes, with the stat keys of the items. Empty without any.
static func gifts() -> Dictionary:
	var result := {}
	if active() == 0:
		return result
	for id: String in levels:
		var part := Strokes.sum(id, levels[id])
		for key: String in part:
			result[key] = snappedf(result.get(key, 0.0) + part[key], 0.001)
	return result


## So many levels, spread evenly from the first stroke on. For bots and pictures.
static func practised(count: int) -> void:
	load_once()
	var size := levels.size()
	for i in size:
		levels[Strokes.ids()[i]] = clampi((count + size - 1 - i) / size, 0, Strokes.MOST)
	earned = maxi(earned, spent())
