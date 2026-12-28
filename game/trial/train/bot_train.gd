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
func _open() -> void:
	await super()
	for line: String in given.get("plan", "").split(";", false):
		var words := line.split(" ", false)
		for word in words.slice(1):
			app._plans[int(words[0]) - 1][word.get_slice(":", 0)] = str_to_var(word.get_slice(":", 1))
	if given.has("boss"):
		app.rules.boss = int(given.boss)


func way(here: Vector2) -> Vector2:
	if not walk in ["wait", "greedy"]:
		return super(here)
	var rules: Node3D = app.rules
	var last: String = rules.tail[-1].kind if rules.tail else ""
	var want: String = rules.wanted()
	var best := 0.0
	var to := Vector2.ZERO
	var fear := away(here, 3.6)
	for car: Object in rules.lying:
		var off := Vector2(car.spot.x, car.spot.z) - here
		var far := off.length()
		if far > SIGHT or far / 6.5 > car.left:
			continue
		var worth := 1.0
		if walk == "wait":
			worth = 8.0 if car.kind == want or car.kind == rules.WILD else 0.0 if want else 3.0 if car.kind == last or not last else 0.6
		var crowd := 0
		for mob: Node3D in get_nodes_in_group(&"mobs"):
			crowd += int(Vector2(mob.global_position.x, mob.global_position.z).distance_to(here + off) < 1.8)
		worth /= (1.5 + far) * (1.0 + crowd)
		if worth > best:
			best = worth
			to = off.normalized()
		if walk == "wait" and want and car.kind != want and car.kind != rules.WILD and far < 2.4:
			fear -= off.normalized() * 0.4
	if walk == "wait" and to == Vector2.ZERO: # Towards an enemy that carries it, as far as the gun reaches.
		for body: Node3D in rules.carriers:
			var off := Vector2(body.global_position.x, body.global_position.z) - here
			if rules.carriers[body] == (want if want else last) and off.length() < SIGHT and off.length() > 4.5:
				to = off.normalized() * 0.6
	var lord: Node3D = app.lord
	if is_instance_valid(lord) and lord.alive and lord.threatens(Vector3(here.x, 0, here.y), 0.3, 0.3):
		var out := Vector2.ZERO
		for i in 16:
			var step_ := Vector2.from_angle(TAU * i / 16) * 2.5
			if not lord.threatens(Vector3(here.x + step_.x, 0, here.y + step_.y), 0.2, 0.3):
				out += step_
		fear += out.normalized() * 2.0
	var home := -here * maxf(here.length() - Trial.EDGE + 5.0, 0.0) * 0.08
	fear = fear.limit_length(1.0) if to else fear
	return (fear + to + home).rotated(chance.randf_range(-0.25, 0.25))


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
