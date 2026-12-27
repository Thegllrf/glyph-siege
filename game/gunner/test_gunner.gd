extends SceneTree
## godot --headless --path game --script res://gunner/test_gunner.gd

const Gunner := preload("res://gunner/gunner.gd")
const TICK := 1.0 / 60.0
const HERE := Vector3(0, 0, 6)

class Core extends Node3D:
	const RADIUS := 1.7

var core := Core.new()
var clock := 0.0
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _gun(at: Vector3, besieging := false, angle := 0.0, health := 3) -> Gunner:
	var gun := Gunner.new()
	root.add_child(gun)
	gun.position = at
	gun.contact.connect(func(): events.append("contact"))
	gun.strike.connect(func(amount: int): events.append("strike%d" % amount))
	gun.destroyed.connect(func(): events.append("destroyed"))
	if besieging:
		gun.besiege(core, Core.RADIUS, angle)
	gun.deploy(1.8, health)
	return gun


## Moves the player with `walk` until `done` says so, and reports whether it did.
func _run(guns: Array, player: Array, limit: float, done := Callable(), walk := Callable()) -> bool:
	for i in roundi(limit / TICK):
		if done.is_valid() and done.call():
			return true
		clock += TICK
		if walk.is_valid():
			player[0] = walk.call(player[0]).clamp(Vector3(-14, 0, -14), Vector3(14, 0, 14))
		for gun in guns:
			gun.advance(TICK, player[0])
	return not done.is_valid()


func _test() -> void:
	seed(20)
	root.add_child(core)
	_distance()
	_timing()
	_misses()
	_circles()
	_core()
	_sounds()
	await _leaving()
	await _pause()
	core.queue_free()
	for i in 3:
		await process_frame
	_check(get_nodes_in_group("mobs").is_empty() and get_nodes_in_group("gunners").is_empty(), "no stale mobs")
	_check(root.get_child_count() == 0, "every gun left the tree")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")
	print("Gunner checks complete. Failures: ", failures)
	quit(1 if failures else 0)


func _distance() -> void:
	for start: Vector3 in [Vector3(14, 0, -14), Vector3(0, 0, -3), Vector3(3, 0, 13), Vector3(-14, 0, 2), Vector3(-6, 0, 6)]:
		for player: Vector3 in [HERE, Vector3(14, 0, 14), Vector3(-13, 0, 0)]:
			if start.distance_to(player) < Gunner.ALARM:
				continue
			var gun := _gun(start)
			var last := [start]
			var settled := _run([gun], [player], 15.0, func():
				_check(gun.position.distance_to(last[0]) < 0.06, "walks, no jumps")
				last[0] = gun.position
				return gun._dig >= 1.0)
			var gap := gun.position.distance_to(player)
			_check(settled and gap > 9.9 and gap < 13.1, "digs in %.1f m away, from %s against %s" % [gap, start, player])
			_check(maxf(absf(gun.position.x), absf(gun.position.z)) < 14.0 and gun.position.length() > 2.5, "on the board and beside the core: %s" % gun.position)
			gun.free()
	# It leaves a player who comes close, but not fast enough to get away.
	var gun := _gun(Vector3(0, 0, -5))
	_check(gun.get_node("Chassis")._unit == gun, "the model does what the gun does")
	var hunter := [HERE]
	_run([gun], hunter, 3.0)
	hunter[0] = gun.position + Vector3(0, 0, 4)
	var from := gun.position
	_run([gun], hunter, 1.0)
	var pace := gun.position.distance_to(from)
	_check(gun._phase == Gunner.Phase.FLEE and pace > 1.0 and pace < 1.52, "backs off at %.2f m/s" % pace)
	_check(gun.position.distance_to(hunter[0]) > 4.9, "away from the player")
	events.clear()
	var caught := _run([gun], hunter, 12.0, func(): return gun.position.distance_to(hunter[0]) < 1.0,
		func(at: Vector3): return at.move_toward(gun.position, 7.2 * TICK))
	_check(caught, "can be hunted down")
	_check(events.is_empty() and gun._flight < 0.0, "does not fire at a player beside it")
	gun.free()


func _timing() -> void:
	events.clear()
	clock = 0.0
	var gun := _gun(Vector3(0, 0, -5.5))
	var shots: Array[float] = []
	for i in 5:
		if not _run([gun], [HERE], 9.0, func(): return gun._flight >= 0.0):
			_check(false, "fires")
			break
		shots.append(clock)
		_check(gun._raise >= 1.0 and gun._mark.visible and gun._shell.visible, "raised barrel, circle and shell together")
		_check(gun._mark_at.is_equal_approx(HERE), "aims at a player who stands still: %s" % gun._mark_at)
		var top := [0.0]
		var count := events.size()
		_run([gun], [HERE], 2.0, func():
			top[0] = maxf(top[0], gun._shell.global_position.y)
			return events.size() > count)
		_check(absf(clock - shots[-1] - Gunner.FLIGHT) < TICK * 1.6, "lands %.3f s after the circle" % (clock - shots[-1]))
		_check(top[0] > 5.0 and gun._shell.global_position.distance_to(HERE) < 0.1, "high arc that ends in the circle")
		_check(_run([gun], [HERE], 0.5, func(): return gun._flight < 0.0), "the shock fades")
		_check(not gun._mark.visible and not gun._shell.visible, "nothing stays behind")
	_check(events.size() == 5 and events.count("contact") == 5, "every shell hits a player who stands still: %s" % [events])
	for i in range(1, shots.size()):
		var pause := shots[i] - shots[i - 1]
		_check(pause > 3.98 and pause < 5.02, "%.2f s between shots" % pause)
	gun.free()


func _misses() -> void:
	# Runs straight on, in laps of several sizes, or stands and reacts after half a second.
	var walks := {
		"straight": func(at: Vector3) -> Vector3: return at + Vector3(7.2 * TICK, 0, 0),
		"slow": func(at: Vector3) -> Vector3: return at + Vector3(3.0 * TICK, 0, 0),
	}
	for lap: float in [1.5, 2.5, 4.0, 6.0]:
		walks["lap %.1f" % lap] = func(_at: Vector3) -> Vector3:
			return HERE + Vector3(cos(clock * 7.2 / lap), 0, sin(clock * 7.2 / lap)) * lap
	for label: String in walks:
		var gun := _gun(Vector3(0, 0, -5.5))
		var player := [HERE]
		var shots := 0
		events.clear()
		for i in 6:
			if label in ["straight", "slow"]:
				player[0] = Vector3(-8, 0, 6)
				gun._seen = player[0]
				_run([gun], player, 0.2, Callable(), walks[label])
				gun._reload = minf(gun._reload, 0.0)
			if _run([gun], player, 1.3 if label in ["straight", "slow"] else 12.0, func(): return gun._flight >= 0.0, walks[label]):
				shots += 1
				_run([gun], player, 1.3, Callable(), walks[label])
			_run([gun], player, 0.4, Callable(), walks[label])
		_check(shots >= 2 and events.is_empty(), "%s: %d shells, %d hits" % [label, shots, events.size()])
		gun.free()
	for angle in 8:
		var gun := _gun(Vector3(0, 0, -5.5))
		var player := [HERE]
		events.clear()
		_run([gun], player, 9.0, func(): return gun._flight >= 0.0)
		_run([gun], player, 0.5)
		var way := Vector3(7.2 * TICK, 0, 0).rotated(Vector3.UP, TAU * angle / 8.0)
		_run([gun], player, 0.9, Callable(), func(at: Vector3): return at + way)
		_check(events.is_empty(), "half a second is enough to react")
		gun.free()


func _circles() -> void:
	for moving in [false, true]:
		var guns: Array[Gunner] = []
		for i in 10:
			guns.append(_gun(Vector3(-13 + i * 2.8, 0, -6 + 2.0 * (i % 3))))
		var most := 0
		var shots := 0
		var last := -9.0
		var gap := 9.0
		var player := [HERE]
		clock = 0.0
		for i in 60 * 40:
			var fired := 0
			_run(guns, player, TICK, Callable(), (func(_at: Vector3) -> Vector3:
				return Vector3(sin(clock * 1.1) * 6.5, 0, 6 + cos(clock * 1.1) * 6.0)) if moving else Callable())
			var live: Array[Gunner] = []
			for gun in guns:
				fired += int(gun._since_shot == 0.0 or gun._flight == 0.0)
				if gun._flight >= 0.0 and gun._flight < Gunner.FLIGHT:
					live.append(gun)
			for a in live.size():
				for b in a:
					_check(live[a]._mark_at.distance_to(live[b]._mark_at) >= 4.0, "room between the circles")
			most = maxi(most, live.size())
			_check(fired <= 1, "one shot at a time")
			if fired:
				shots += 1
				gap = minf(gap, clock - last)
				last = clock
		_check(most <= 3, "%d circles at once" % most)
		if not moving:
			for a in guns.size():
				for b in a:
					_check(guns[a].position.distance_to(guns[b].position) > 2.6, "guns stand apart: %.1f m" % guns[a].position.distance_to(guns[b].position))
		_check(shots >= 20, "ten guns fired %d times" % shots)
		_check(gap >= Gunner.SALVO_GAP - TICK, "%.2f s between two shots" % gap)
		print("ten guns, player ", "moving" if moving else "standing", ": ", shots, " shots in 40 s, at most ", most, " circles, ", events.count("contact"), " hits, closest shots ", snappedf(gap, 0.01), " s")
		events.clear()
		for gun in guns:
			gun.free()


	# Three shells already on their way to one place: the fourth gun waits.
	var full: Array[Gunner] = []
	for i in 4:
		full.append(_gun(Vector3(-6 + i * 4, 0, -5)))
		full[i]._since_shot = 1.0
	for i in 3:
		_check(full[3]._is_free(HERE), "%d circles leave room for one more" % i)
		full[i]._flight = 0.5
		full[i]._mark_at = HERE + Vector3(4.5, 0, 0).rotated(Vector3.UP, TAU * i / 3.0)
	_check(not full[3]._is_free(HERE), "never more than three circles near one player")
	_check(full[3]._is_free(Vector3(0, 0, -12)), "a far target is not affected")
	for gun in full:
		gun.free()


func _core() -> void:
	events.clear()
	var far := [Vector3(13, 0, 13)]
	var gun := _gun(Vector3(-13, 0, 2), true, PI)
	_run([gun], far, 20.0, func(): return events.size() >= 2)
	_check(events == ["strike2", "strike2"], "two damage to the core: %s" % [events])
	_check(gun.position.length() > 9.9 and gun.position.length() < 13.1, "keeps its distance to the core")
	_check(gun.quarry == core and gun._mark_at.distance_to(Vector3(-1.7, 0, 0)) < 0.01, "aims at the edge it was given")
	# The player beside the core shares the circle.
	events.clear()
	_run([gun], [Vector3(-2.5, 0, 0)], 9.0, func(): return events.size() >= 2)
	_check(events == ["strike2", "contact"], "hits both: %s" % [events])
	# A receiver ends the round in the middle of the impact.
	events.clear()
	gun.strike.connect(func(_amount: int): gun.withdraw(), CONNECT_ONE_SHOT)
	_run([gun], [Vector3(-2.5, 0, 0)], 9.0)
	_check(events == ["strike2"] and not gun._mark.visible, "nothing after the end of the round: %s" % [events])
	# The core can disappear.
	var brief := Core.new()
	root.add_child(brief)
	var lost := _gun(Vector3(-11, 0, 0))
	lost.besiege(brief, Core.RADIUS, 0.0)
	_run([lost], far, 3.0)
	brief.free()
	events.clear()
	_run([lost], far, 8.0)
	_check(events.is_empty() or events.count("contact") == events.size(), "no strike without a core: %s" % [events])
	lost.free()


func _sounds() -> void:
	var heard: Array[String] = []
	var at: Array[float] = []
	var gun := _gun(Vector3(0, 0, -5.5))
	gun.cue.connect(func(id: String) -> void:
		heard.append(id)
		at.append(clock))
	_run([gun], [HERE], 9.0, func(): return heard.size() >= 3)
	_check(heard == ["gun_shot", "gun_whistle", "gun_impact"], "sounds of one shell: %s" % [heard])
	_check(absf(at[1] - at[0] - 0.6) < 0.03 and absf(at[2] - at[0] - Gunner.FLIGHT) < 0.03, "whistle at the top, impact on landing")
	# Killed with a shell in the air: no impact.
	_run([gun], [HERE], 1.0)
	heard.clear()
	_run([gun], [HERE], 9.0, func(): return gun._flight > 0.8)
	gun.retire()
	_run([gun], [HERE], 2.0)
	_check(heard == ["gun_shot", "gun_whistle"], "silent once it is gone: %s" % [heard])
	gun.free()


func _leaving() -> void:
	for way: String in ["take_hit", "retire", "withdraw"]:
		events.clear()
		var gun := _gun(Vector3(0, 0, -5.5))
		_run([gun], [HERE], 9.0, func(): return gun._flight > 0.6)
		if way == "take_hit":
			gun.take_hit(0)
			gun.take_hit(2)
			_check(gun.alive and gun._mark.visible, "one health left")
			gun.take_hit(1)
		else:
			gun.call(way)
		_check(not gun.alive and not gun.is_in_group("mobs"), way + " takes it out of the fight")
		_check(not gun._mark.visible and not gun._shell.visible, way + " leaves no shell and no circle")
		_run([gun], [HERE], 3.0)
		_check(events == (["destroyed"] if way == "take_hit" else []), way + ": %s" % [events])
		if way == "retire":
			gun.queue_free()
		await create_timer(0.6).timeout
		_check(not is_instance_valid(gun), way + " frees it")


func _pause() -> void:
	# The owner stops calling advance during a pause. Nothing else may move the shell.
	events.clear()
	var gun := _gun(Vector3(0, 0, -5.5))
	_run([gun], [HERE], 9.0, func(): return gun._flight > 0.6)
	paused = true
	var before := [gun._flight, gun._shell.global_transform, gun.figure]
	for i in 30:
		await physics_frame
	_check(before == [gun._flight, gun._shell.global_transform, gun.figure] and events.is_empty(), "a pause holds shell and gun")
	# The round can end while the game is paused.
	gun.withdraw()
	await create_timer(0.6).timeout
	_check(not is_instance_valid(gun), "leaves during a pause")
	paused = false
