extends SceneTree
## 一字长蛇: what couples, what merges, what a hit takes, and that the train stays a line.
## godot --headless --fixed-fps 60 --path game -s res://trial/train/test_train.gd

const Trial := preload("res://trial/trial.gd")
const Hand := preload("res://trial/train/hand.gd")
var bad := 0
var app: Node3D
var rules: Node3D


func _initialize() -> void:
	_run.call_deferred()


func check(good: bool, what: String) -> void:
	if not good:
		bad += 1
		push_error("FAILED: " + what)


func frames(count: int) -> void:
	for i in count:
		await physics_frame


func open() -> void:
	if app:
		app.free()
	Trial.kind = "train"
	app = load("res://trial/trial.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await frames(3)
	rules = app.rules
	app.waves.set_physics_process(false) # Nobody else comes.
	for mob in get_nodes_in_group(&"mobs"):
		mob.free()


func take(kind: String) -> void:
	rules._drop(kind, app.pilot.global_position, 6.0)
	await frames(2)


func word() -> String:
	return "".join(rules.tail.map(func(car: Object) -> String: return car.kind))


func hurt() -> void:
	app.run.invulnerable = 0.0
	rules.hit(1)


func _run() -> void:
	seed(5)
	await open()
	var first: String = rules.tail[0].kind
	var other := "水" if first != "水" else "火"
	check(word() == first + first and rules.wanted() == first, "it begins with two equal ones")
	await take(other)
	check(word() == first + first + other and rules.made == 0 and rules.wanted() == "", "another one covers the pair")
	check(app.notice == rules.APART and rules.tail[0].jolt > 0.0 and rules.tail[1].jolt > 0.0, "and it is said why nothing merges")
	app.notice = ""
	await take(first)
	check(rules.made == 0, "three that are not in a row are nothing")
	await take(first)
	await take(first)
	check(app.notice != rules.APART, "once only")
	check(rules.merged.size() == 3 and rules.merged[-1].fly < 1.0, "the strip shows the three and the third flies there")
	check(rules.made == 1 and rules.greats.size() == 1 and word() == first + first + other, "three at the end become one")
	for i in 3:
		await take(first)
	check(rules.greats.size() == 1 and rules.greats[0].level == 2, "the same one again makes it stronger")

	var far: Vector3 = app.pilot.global_position
	hurt()
	check(word() == "" and rules.lying.size() == 3 and not app.run.finished, "a hit scatters the last three")
	check(app.notice == rules.LIFELINE and rules.lost.size() == 3, "the first hit says what the tail is")
	check(rules.lying.all(func(car: Object) -> bool: return car.spilt and car.left <= 5.0 and car.spot.distance_to(far) > 2.0), "they lie around for five seconds")
	hurt()
	check(rules.greats[0].level == 1, "without singles a great one breaks")
	rules.lying.clear()
	hurt()
	check(rules.greats.is_empty() and not app.run.finished, "and then it is gone")
	rules.lying.clear()
	app.notice_time = 0.0
	await frames(2)
	check(app.notice == rules.LAST and app.notice_time > 0.0, "with nothing left the last warning stands")
	await take("金")
	check(app.notice != rules.LAST, "and goes when something hangs there again")
	rules.tail.clear()
	hurt()
	check(app.run.finished and app.mode == app.Mode.RESULT, "with nothing left it is over")
	paused = false

	await open()
	rules.tail.clear()
	for i in 10:
		await take(["木", "火"][i % 2])
	check(rules.tail.size() == rules.MOST and rules.made == 0, "eight at most")
	rules.enlist("金")
	rules.enlist("土")
	await frames(120)
	var gaps: Array = []
	for i in range(1, rules._links.size()):
		gaps.append(rules._links[i].distance_to(rules._links[i - 1]))
	check(gaps.min() > 1.9, "standing still does not push the train together")
	for i in rules._links.size():
		for k in i:
			check(rules._links[i].distance_to(rules._links[k]) > 1.3, "nobody stands on another one: %d %d" % [k, i])

	rules.tail.clear()
	rules.double = "木"
	await take("木")
	await take("木")
	check(rules._level("木") == 1, "with the card two are enough")
	rules.tail.clear()
	await take("火")
	await take("火")
	await take(rules.WILD)
	check(rules._level("火") == 1, "活 stands for what is missing")

	app.run.number = 3
	app.run.left = 5.0
	await frames(2)
	check(is_instance_valid(app.lord) and app.lord.alive, "將 comes")
	app.run.left = 0.0
	await frames(10)
	check(not app.run.finished, "the time alone does not end it")
	app.lord.take_hit(9999)
	for i in 400:
		if app.run.finished:
			break
		await physics_frame
	check(app.run.finished and app.run.won, "with him the game is won")
	for size: Vector2 in [Vector2(1600, 900), Vector2(1950, 900)]:
		for i in 72:
			var place: Vector2 = Hand.edge_place(size, Vector2.from_angle(TAU * i / 72))
			check(Rect2(Vector2.ZERO, size).grow(-66).has_point(place), "the badge is in the picture")
			check(Hand.kept_free(size).all(func(box: Rect2) -> bool: return not box.grow(60).has_point(place)), "and covers nothing: %s" % place)
	print("test_train: %s" % ("ok" if bad == 0 else "%d failed" % bad))
	quit(mini(bad, 1))
