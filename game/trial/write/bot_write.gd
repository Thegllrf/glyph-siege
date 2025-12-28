extends "res://trial/bot.gd"
## Plays 边走边写. --walk=writer goes to the side that writes something, toucher walks into the nearest part from
## anywhere, look only keeps away from the enemies, random does not look at all.
## --phone: with the picture of a phone. It proves that the rules reward looking, not that they are fun.

const Book := preload("res://trial/write/book.gd")
const Touch := preload("res://touch/touch.gd")

var _bored := 0.0 # The toucher stands on a part and nothing happens.
var _until := 0.0
var _by_stage: Array[String] = []
var _stage := 1
var _hurt := 0
var _hp := 0
var _core: Array[int] = [] # Every ten seconds of the last stage.


func _initialize() -> void:
	if "--phone" in OS.get_cmdline_user_args():
		Touch.on = true
		Touch.widen(root)
	super()


func _process(delta: float) -> bool:
	if is_instance_valid(app) and app.page and app.run:
		if app.run.hp < _hp:
			_hurt += _hp - app.run.hp
		_hp = app.run.hp
		if app.run.number == app.rules.stages().size() and 60.0 - app.run.left >= 10.0 * _core.size():
			_core.append(app.keep.hp)
		if app.run.number != _stage or app.run.finished and _by_stage.size() < _stage:
			_by_stage.append("%d:%d/%d" % [app.rules.written.size(), _hurt, app.keep.hp])
			_stage = app.run.number
	return super(delta)


func way(here: Vector2) -> Vector2:
	if walk in ["look", "random", "idle"]:
		return super(here)
	var edge := here * maxf(here.length() - Trial.EDGE + 3.0, 0.0) * 0.1
	var goal := _goal(here)
	var room := away(here, 3.6)
	return (goal + room * (0.9 if goal else 1.2) - edge).rotated(chance.randf_range(-0.2, 0.2))


func _goal(here: Vector2) -> Vector2:
	return _write(here) if walk == "writer" else _grab(here)


func _grab(here: Vector2) -> Vector2:
	if time < _until:
		return _way
	var best := INF
	var to := Vector2.ZERO
	for part: Dictionary in app.rules.parts:
		var far := here.distance_to(part.at)
		if far < best:
			best = far
			to = part.at - here
	if best < 0.8:
		_bored += 0.2
		if _bored > 0.6:
			_bored = 0.0
			_until = time + 1.2
			return Vector2.from_angle(chance.randf_range(0.0, TAU))
	return to.limit_length()


## Weighs how far it is against what the character is worth now.
func _write(here: Vector2) -> Vector2:
	var rules: Node = app.rules
	var best := INF
	var goal := Vector2.INF
	var around := Vector2.INF
	if rules.hand:
		for word: RefCounted in rules.words:
			if Book.grown(word.glyph, rules.hand) and here.distance_to(word.at) - 6.0 < best:
				best = here.distance_to(word.at) - 6.0
				goal = word.at
	for part: Dictionary in rules.parts:
		if not rules.hand:
			if here.distance_to(part.at) < best and here.distance_to(part.at) / 7.0 < part.left:
				best = here.distance_to(part.at)
				goal = part.at
			continue
		var found := Book.sides(rules.hand, part.piece)
		for side: Vector2 in found:
			var spot: Vector2 = part.at + side * 2.0
			var cost := here.distance_to(spot) - _worth(found[side])
			if cost < best:
				best = cost
				goal = spot
				around = part.at
	if not goal.is_finite():
		return (Vector2(0, 5.0) - here).limit_length(1.0) * 0.5 # Near the core.
	var to := goal - here
	if around.is_finite() and here.distance_to(around) < 1.7 and to.length() > 1.4: # Not through the middle of the part.
		return (here - around).normalized().rotated(signf((here - around).angle_to(goal - around)) * 1.3)
	return to.limit_length()


func _worth(word: String) -> float:
	var run: Node = app.run
	match word:
		"杏": return 5.0 if app.keep.hp * 2 < app.keep.max_hp else 0.0
		"休": return 6.0 if run.hp * 2 <= run.max_hp else -1.0
	return 2.0


func pick(cards: Array) -> int:
	if walk == "writer":
		for i in cards.size():
			if cards[i].kind == "weapon":
				return i
	return super(cards)


func tell() -> String:
	var rules: Node = app.rules
	var c: Dictionary = rules.count
	return "%s words=%d thirds=%d stuck=%.0f%% swaps=%d sky=%d lost=%d hurt=%d stages=%s last=%s kinds=%s" % [super(), rules.written.size(), c.thirds,
		100.0 * c.stuck / maxf(1.0, c.carried), c.swaps, c.sky, c.lost, _hurt, "|".join(_by_stage), "/".join(_core), "".join(rules.written)]
