extends SceneTree
## The great enemy of every fifth round: nobody sees it before it comes, and the round ends when it is down,
## not when the time is over.
## godot --headless --fixed-fps 60 --path game -s res://core/tests/test_lords.gd

const ROUNDS := {5: "死", 10: "將", 15: "龍"}

var app: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	seed(5)
	_run.call_deferred()


func check(fine: bool, what: String) -> void:
	checks += 1
	if not fine:
		failures += 1
		push_error(what)


func _wait(frames: int) -> void:
	for i in frames:
		if app.run:
			app.run.hp = app.run.max_hp
			app.siege.keep.repair(999)
		await physics_frame


## The break before the given round, reached by the clock.
func _break(number: int) -> void:
	if app:
		paused = false
		app.queue_free()
		await process_frame
		await process_frame
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(app.SIEGE)
	app.siege.keep.grow(100000)
	app.run.endless = number > 10
	app.run.held = number - 2
	app.run.elapsed = app.run.Schedule.ends(number - 1) - 0.01
	app.waves._elapsed = app.run.elapsed
	app.run._physics_process(1.0)
	check(app.run.held == number - 1 and paused, "the break before round %d" % number)


func _shown(lord: Node) -> int:
	return lord.find_children("*", "VisualInstance3D", true, false).filter(func(part: Node3D) -> bool: return part.is_visible_in_tree()).size()


func _go() -> void:
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	app._close_shop()


func _run() -> void:
	for number: int in ROUNDS:
		await _round(number)
	print("LORDS %d checks, %d failures" % [checks, failures])
	paused = false
	app.queue_free()
	await process_frame
	quit(mini(failures, 1))


func _round(number: int) -> void:
	var glyph: String = ROUNDS[number]
	await _break(number)
	var run: Node = app.run
	var siege: Node = app.siege
	var end: float = run.Schedule.ends(number)
	var lord: Node3D = siege._guest
	check(lord != null and _shown(lord) == 0, "%s is ready, but nobody sees it in the shop" % glyph)
	_go()
	await _wait(120)
	check(siege._guest == lord and _shown(lord) == 0, "nor in the first seconds of its round")
	check(not run.bound, "and it holds nothing yet")
	siege._guest_at = run.elapsed
	await _wait(3)
	check(siege.giant == lord and _shown(lord) > 0, "%s comes" % glyph)
	check(lord.global_position.distance_to(app.pilot.global_position) > 8.0, "not in the face of the player")
	if number == 5:
		check(lord._body.scale.y < 0.5, "and it grows out of the ground")

	# The time is over.
	var told := []
	run.overran.connect(func() -> void: told.append(run.held))
	var left: float = end - 0.5 - run.elapsed
	run.elapsed += left
	app.waves._elapsed += left
	await _wait(150)
	check(run.held == number - 1 and not run.finished and not paused, "%s stands: the round goes on" % glyph)
	check(told.size() == 1 and run.notice.contains(glyph), "and the player is told why, once")
	check(run.extra() > 1.5 and run.extra() < 2.5, "the clock counts the extra time: %.1f" % run.extra())
	check(app.waves._next_beat == INF and app.siege.escort._queue.is_empty(), "nobody else comes")
	check(absf(app.waves._elapsed + run.skipped - run.elapsed) < 0.1, "both clocks agree")
	lord.max_hp = 100000
	lord.hp = 100000
	await _wait(600)
	check(run.held == number - 1 and lord.alive, "however long it takes")

	# It falls.
	var over: float = run.extra()
	lord.take_hit(1000000)
	await _wait(60)
	check(not paused and not run.finished, "its fall is shown")
	await _wait(int(siege.FALL_SECONDS * 60))
	if number == 10:
		await process_frame
		check(run.finished and run.won and run.held == 10, "the victory")
		return
	check(run.held == number and paused and app.mode == app.Mode.PREP, "then the shop")
	check(is_equal_approx(run.elapsed, end) and run.extra() == 0.0 and not run.bound, "the next round begins at its own time")
	check(-run.skipped > over and -run.skipped < over + siege.FALL_SECONDS + 1.0, "and the extra time counts as played: %.1f" % -run.skipped)
	check(absf(app.waves._elapsed + run.skipped - run.elapsed) < 0.1, "both clocks still agree")
	_go()
	await _wait(200)
	check(get_nodes_in_group("mobs").size() > 0 and run.held == number, "round %d has its enemies" % (number + 1))
	check(not run.bound and run.Schedule.ends(number + 1) - run.elapsed > run.Schedule.seconds(number + 1) - 5.0, "and its full time")
