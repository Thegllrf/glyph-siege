extends "res://trial/bot.gd"
## Bots for 一字长蛇. --walk=wait goes for the one that fits and around all others, greedy takes everything, flee only runs
## away, random does not look at all.
## godot --headless --fixed-fps 60 --path game -s res://trial/train/bot_train.gd -- --walk=wait --chassis=車 --seed=1

const SIGHT := 14.0 # Metres: what a person sees of the board.

var _marks: Array[String] = [] # Great ones made, their levels and the hits at the end of each stage.
var _stage := 1
var _seen := 0


func _initialize() -> void:
	super()
	Trial.kind = "train"
	if not given.has("walk"):
		walk = "wait"


## For tuning: --plan="2 speed:3.0 crowd:50;3 health:[5,5,6,9]" changes the stages, --boss=500 the health of 將.
## --phone=1: the wide picture and the sizes of the phone. --parade=1: what the browser build draws beforehand.
func _open() -> void:
	load("res://touch/touch.gd").on = given.has("phone")
	await super()
	if given.has("parade"):
		await process_frame
		app.rules.parade()
	for line: String in given.get("plan", "").split(";", false):
		var words := line.split(" ", false)
		for word in words.slice(1):
			app._plans[int(words[0]) - 1][word.get_slice(":", 0)] = str_to_var(word.get_slice(":", 1))
	if given.has("boss"):
		app.rules.boss = int(given.boss)


func way(here: Vector2) -> Vector2:
	if walk in ["random", "idle"]:
		return super(here)
	return _dodge(here, _wish(here) if walk != "flee" else Vector2.ZERO).rotated(chance.randf_range(-0.2, 0.2))


## Where it wants to go, and how much: 1 is the one that it waits for.
func _wish(here: Vector2) -> Vector2:
	var rules: Node3D = app.rules
	var last: String = rules.tail[-1].kind if rules.tail else ""
	var want: String = rules.wanted()
	var best := 0.0
	var to := Vector2.ZERO
	for car: Object in rules.lying:
		var off := Vector2(car.spot.x, car.spot.z) - here
		var far := off.length()
		if far > SIGHT or far / 6.5 > car.left:
			continue
		var worth := 0.7
		if walk == "wait":
			worth = 1.0 if car.kind == want or car.kind == rules.WILD else 0.0 if want else 0.8 if car.kind == last or not last else 0.25
		var near := worth / (2.0 + far)
		if near > best:
			best = near
			to = off.normalized() * worth
	if walk == "wait" and to == Vector2.ZERO: # Towards an enemy that carries it, as far as the gun reaches.
		for body: Node3D in rules.carriers:
			var off := Vector2(body.global_position.x, body.global_position.z) - here
			if rules.carriers[body] == (want if want else last) and off.length() < SIGHT and off.length() > 5.0:
				to = off.normalized() * 0.5
	return to


## Looks a second ahead in sixteen directions, as a person does who plays well: where is room, and does it lead there?
func _dodge(here: Vector2, wish: Vector2) -> Vector2:
	var foes: Array[Vector2] = []
	for mob: Node3D in get_nodes_in_group(&"mobs"):
		var at := Vector2(mob.global_position.x, mob.global_position.z)
		if at.distance_to(here) < 11.0:
			foes.append(at)
	var lord: Node3D = app.lord if is_instance_valid(app.lord) and app.lord.alive else null
	var best := Vector2.ZERO
	var least := INF
	for i in 17:
		var course := Vector2.from_angle(TAU * i / 16) if i < 16 else Vector2.ZERO
		var cost := -3.0 * course.dot(wish) - 0.3 * course.dot(_way)
		for ahead: float in [0.3, 0.7, 1.2]:
			var at := here + course * 7.0 * ahead
			if maxf(absf(at.x), absf(at.y)) > Trial.EDGE:
				cost += 1.5
				at = at.clampf(-Trial.EDGE, Trial.EDGE)
			cost += maxf(0.0, maxf(absf(at.x), absf(at.y)) - 13.0) * 0.12 # An edge is half a trap.
			for foe in foes:
				var off := at - foe
				var room := off.length() - 3.0 * ahead * 0.6 # It comes closer too.
				cost += 4.0 * maxf(0.0, 1.0 - maxf(room, 0.0) / 1.7) + 0.25 * maxf(0.0, 1.0 - maxf(room, 0.0) / 5.0)
			if walk == "wait" and app.rules.wanted(): # Around what would cover the pair.
				for car: Object in app.rules.lying:
					if car.kind != app.rules.wanted() and car.kind != app.rules.WILD and at.distance_to(Vector2(car.spot.x, car.spot.z)) < 1.7:
						cost += 0.8
			if lord and lord.threatens(Vector3(at.x, 0, at.y), 0.4, 0.3):
				cost += 4.0
		if cost < least:
			least = cost
			best = course
	return best


func _process(delta: float) -> bool:
	if is_instance_valid(app) and app.page and (app.run.number > _stage or app.run.finished and _stage < 9):
		_marks.append("%d/%d/%d," % [app.rules.made, _levels(), app.rules.told.hits])
		_stage = 9 if app.run.finished else app.run.number
	if is_instance_valid(app) and app.page and app.rules.told.hits > _seen:
		_seen = app.rules.told.hits
		if given.has("tell"):
			var here: Vector3 = app.pilot.global_position
			print("HIT %.1f close=%d around=%d all=%d tail=%d levels=%d at=%s lord=%s" % [app.run.clock, app.strikes.near(here, 1.5).size(), app.strikes.near(here, 5.0).size(),
				get_nodes_in_group(&"mobs").size(), app.rules.tail.size(), _levels(), here.round(), app.lord.hp if is_instance_valid(app.lord) else 0])
	return super(delta)


func _levels() -> int:
	return app.rules.greats.reduce(func(sum: int, car: Object) -> int: return sum + car.level, 0)


func tell() -> String:
	var rules: Node3D = app.rules
	var told: Dictionary = rules.told
	return "%s at=%s made=%d first=%.1f longest=%d hits=%d broken=%d picked=%d pushed=%d tail=%d greats=%d levels=%d lord=%s missing=%s" % [super(), "".join(_marks), rules.made, told.first, rules.longest,
		told.hits, told.broken, told.picked, told.pushed, rules.tail.size(), rules.greats.size(),
		_levels(),
		"%d" % app.lord.hp if is_instance_valid(app.lord) else "-", rules.missing]
