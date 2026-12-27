extends SceneTree
## godot --headless --path game -s res://boss/test_boss.gd

const General := preload("res://boss/general.gd")
const TICK := 1.0 / 60.0

class Core extends Node3D:
	const RADIUS := 1.7

## Sees a mark 0.3 s after it appears and then walks to the closest safe place at 7 m/s.
class Pilot extends Node3D:
	const SPEED := 7.0
	var reaction := 0.3
	var health := 5
	var hits := 0
	var lazy := false
	var goal := Vector3.INF
	var dice := RandomNumberGenerator.new()

	func think(general: General) -> void:
		if lazy:
			return
		if general.threatens(global_position, 0.2, reaction):
			goal = _refuge(general)
		elif goal == Vector3.INF or global_position.distance_to(goal) < 0.2 or general.threatens(goal, 0.3, reaction):
			goal = _somewhere(general)
		var next := global_position.move_toward(goal, SPEED * TICK)
		if general.threatens(global_position, 0.2, reaction) or not general.threatens(global_position.move_toward(goal, 0.5), 0.2, reaction):
			global_position = next

	func _somewhere(general: General) -> Vector3:
		for i in 20:
			var spot := Vector3(dice.randf_range(-13, 13), 0, dice.randf_range(-13, 13))
			var away := spot.distance_to(general.global_position)
			if away > 4.0 and away < 12.0 and not general.threatens(spot, 0.4, reaction):
				return spot
		return global_position

	func _refuge(general: General) -> Vector3:
		var best := goal if goal != Vector3.INF else global_position
		var nearest := INF
		for ring in 40:
			var far := 0.3 * (ring + 1)
			if far > nearest:
				break
			for i in 32:
				var spot := global_position + Vector3(cos(i * TAU / 32), 0, sin(i * TAU / 32)) * far
				if maxf(absf(spot.x), absf(spot.z)) <= 14.0 and not general.threatens(spot, 0.3, reaction):
					nearest = far
					best = spot
					break
		return best

var core := Core.new()
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _general(at: Vector3, pilot: Node3D = null, luck := 1) -> General:
	events.clear()
	var general := General.new()
	root.add_child(general)
	general._dice.seed = luck
	general._figure._dice.seed = luck
	general.global_position = at
	general.pilot = pilot
	for id: String in ["destroyed", "contact", "swept"]:
		general.connect(id, func() -> void: events.append(id))
	general.toppled.connect(func(_at: Vector3) -> void: events.append("toppled"))
	general.deploy(core)
	general.set_physics_process(false)
	_check(general.alive and general.is_in_group("mobs") and general.hp == general.max_hp, "deployed")
	return general


func _tick(general: General, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		general._physics_process(TICK)


func _until(general: General, kind: int) -> void:
	for i in 3000:
		if general._phase == General.Phase.WARN and general._kind == kind:
			return
		general._physics_process(TICK)
	_check(false, "attack %d appears" % kind)


func _pilot(at: Vector3) -> Pilot:
	var pilot := Pilot.new()
	root.add_child(pilot)
	pilot.global_position = at
	return pilot


func _parts(general: General) -> Array[Transform3D]:
	var list: Array[Transform3D] = []
	for shard in general._figure.shards:
		list.append(shard.node.global_transform)
	return list


func _test() -> void:
	root.add_child(core)
	_shape()
	_place()
	_stages()
	_warnings()
	_answers()
	_fall()
	_fights()
	await _retire()
	await _pause()
	core.queue_free()
	for i in 3:
		await process_frame
	_check(get_nodes_in_group("mobs").is_empty(), "no stale mobs")
	_check(root.get_child_count() == 0, "every general left the tree")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")
	print("Boss checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## The strokes are the machine: all eleven are there, little else is, and it stands on its feet.
func _shape() -> void:
	var general := General.new()
	var figure := general._figure
	var strokes := 0
	var legs := 0
	var low := INF
	var volume := [0.0, 0.0]
	for piece: MeshInstance3D in figure.strokes + figure.plates:
		var role: String = figure._limbs[piece].role if figure._limbs.has(piece) else ""
		strokes += int(piece in figure.strokes and role != "tail")
		legs += int(piece in figure.strokes and role == "leg")
		low = minf(low, piece.position.y - piece.mesh.get_aabb().end.z)
		var arrays: Array = piece.mesh.surface_get_arrays(0)
		var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var marks: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
		var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		for i in range(0, order.size(), 3):
			volume[int(marks[order[i]].y >= 9.5)] += spots[order[i]].dot(spots[order[i + 1]].cross(spots[order[i + 2]]))
	_check(strokes == 12, "eleven strokes, the longest in two parts: %d" % strokes)
	_check(legs == 3, "it stands on three of them")
	_check(absf(low) < 0.12, "and on the board: %.2f" % low)
	var rest := absf(volume[1]) / (absf(volume[0]) + absf(volume[1]))
	_check(rest < 0.3, "no more than 30 %% is anything else: %.2f" % rest)
	print("Not a stroke: %d %%" % roundi(rest * 100.0))
	general.free()


## On the board and beside the core, wherever it starts and in every stage.
func _place() -> void:
	for start: Vector3 in [Vector3(12, 0, -6), Vector3(-14, 0, 14), Vector3(0, 0, -14), Vector3(0, 0, 13), Vector3(0, 0, 0.5)]:
		var pilot := _pilot(Vector3(5, 0, 6))
		var general := _general(start, pilot)
		for stage in 3:
			for i in 1500:
				var before := general.global_position
				var leaping := general._phase == General.Phase.LEAP
				general._physics_process(TICK)
				var at := general.global_position
				_check(maxf(absf(at.x) + General.FOOT.x, absf(at.z) + General.FOOT.y) < 14.01 and at.y == 0.0, "stays on the board")
				_check(at.distance_to(before) < (0.18 if leaping else 0.09), "a steady walk")
				if not leaping and general._phase != General.Phase.LEAP and (stage > 0 or i > 1200):
					_check(at.length() > Core.RADIUS + General.FOOT.x, "does not stand in the core")
			if stage == 0:
				_check(general.global_position.distance_to(general._post()) < 0.01, "reached the core, %.1f m away" % general.global_position.length())
			general.take_hit(90)
		general.free()
		pilot.free()


func _stages() -> void:
	var general := _general(Vector3(8, 0, -6))
	var seen: Array[int] = []
	general.enraged.connect(func(stage: int) -> void: seen.append(stage))
	general.take_hit(0)
	general.take_hit(-5)
	_check(general.hp == General.HEALTH, "no healing")
	# The strokes of the player shine through what covers them, which glass does not. See pilot/through.gdshader.
	for code: String in [general._figure._skin.shader.code, load("res://bone/lacquer.gdshaderinc").code]:
		_check(not "ALPHA" in code, "its lacquer is solid")
	var plates := general._figure.plates.size()
	for i in General.HEALTH - 1:
		general.take_hit(1)
		general._physics_process(TICK)
		var left := float(general.hp) / general.max_hp
		_check(general.stage == (2 if left <= 1.0 / 3.0 else (1 if left <= 2.0 / 3.0 else 0)), "stage %d at %.2f" % [general.stage, left])
	_check(seen == [1, 2] and general._figure.plates.is_empty() and plates > 12, "plates fall twice: %d" % plates)
	general.take_hit(1)
	_check(events == ["destroyed"] and not general.alive and not general.is_in_group("mobs"), "destroyed once")
	general.free()
	# A larger health is set before it is deployed. One hit can skip a stage.
	general = General.new()
	general.max_hp = 900
	root.add_child(general)
	general.deploy(core)
	_check(general.hp == 900, "its own health")
	general.take_hit(650)
	_check(general.stage == 2 and general._figure.stage == 2, "straight to the last stage")
	general.free()


## Every blow is announced long enough, and at that moment there is a safe place the pilot can still reach.
func _warnings() -> void:
	var tried := {}
	for luck in 6:
		var pilot := _pilot(Vector3.ZERO)
		pilot.dice.seed = luck
		var general := _general(Vector3(11, 0, -7), pilot, luck)
		var age := {}
		var clock := 0.0
		general._figure.wound()
		for i in 60 * 75:
			if i == 60 * 25 or i == 60 * 50:
				general.take_hit(90)
			if i % 40 == 0:
				pilot.global_position = Vector3(pilot.dice.randf_range(-14, 14), 0, pilot.dice.randf_range(-14, 14))
			var before := {}
			for blow in general._blows:
				before[blow] = blow.live and not blow.struck
			general._physics_process(TICK)
			clock += TICK
			for blow in general._blows:
				var pending: bool = blow.live and not blow.struck
				if pending and not before[blow]:
					age[blow] = clock
					_escape(general, blow, pilot.global_position)
					_check(blow.visible, "the mark is seen")
				elif before[blow] and blow.struck and blow.live:
					var warned: float = clock - age[blow]
					var kind: String = blow.get_script().resource_path.get_file()
					tried[kind] = minf(tried.get(kind, 9.0), warned)
					_check(warned >= 0.89, "%s warned for %.2f s only" % [kind, warned])
		general.free()
		pilot.free()
	print("Shortest warnings: ", tried)
	_check(tried.size() == 3, "all three attacks were used")


func _escape(general: General, blow: Node3D, from: Vector3) -> void:
	var time: float = blow.warning - blow.age - 0.3
	if blow == general._wave:
		time += from.distance_to(general.global_position) / general.Wave.SPEED * 0.8
	for ring in 60:
		for i in 48:
			var spot := from + Vector3(cos(i * TAU / 48), 0, sin(i * TAU / 48)) * 0.2 * ring
			if maxf(absf(spot.x), absf(spot.z)) <= 14.0 and not general.threatens(spot, 0.1):
				_check(0.2 * ring <= time * Pilot.SPEED, "safe place %.1f m away with %.2f s left" % [0.2 * ring, time])
				return
	_check(false, "there is a safe place")


## `contact` and `swept` against the marked area itself.
func _answers() -> void:
	var sweeps := 0
	var hits := 0
	for luck in 5:
		var pilot := _pilot(Vector3(3, 0, 3))
		pilot.dice.seed = luck + 40
		var general := _general(Vector3(4, 0, -5), pilot, luck)
		var counts := {"contact": 0, "swept": 0, "attack": -1}
		var answer := func(id: String) -> void:
			counts[id] += 1
			var blow := general._landing
			var inside: bool = blow.covers(pilot.global_position)
			if id == "contact":
				_check(blow != general._wave and blow.covers(Vector3.ZERO, Core.RADIUS), "contact only with the core in the mark")
			else:
				_check(inside, "swept only with the pilot in the blow")
			_check(not general.strikes(Vector3(90, 0, 90)), "nothing far away is hit")
			if general.strikes(pilot.global_position):
				_check(inside and counts.attack != general._step + general.stage * 100, "hurt twice by one attack")
				counts.attack = general._step + general.stage * 100
				pilot.hits += 1
		general.contact.connect(answer.bind("contact"))
		general.swept.connect(answer.bind("swept"))
		for i in 60 * 60:
			if i == 60 * 15 or i == 60 * 35:
				general.take_hit(90)
			if i % 25 == 0:
				pilot.global_position = Vector3(pilot.dice.randf_range(-9, 9), 0, pilot.dice.randf_range(-9, 9))
			general._physics_process(TICK)
			_check(not general.strikes(pilot.global_position) and not general.strikes(Vector3.ZERO), "strikes only during a blow")
		_check(counts.contact > 2, "%d contacts" % counts.contact)
		sweeps += counts.swept
		hits += pilot.hits
		general.free()
		pilot.free()
	_check(sweeps > 5 and hits > 5, "%d sweeps, %d hits" % [sweeps, hits])
	# Without a pilot it still fights for the core.
	var lonely := _general(Vector3(4, 0, -4))
	_tick(lonely, 20.0)
	var calls: Array[Vector3] = []
	lonely.summon.connect(func(at: Vector3) -> void: calls.append(at))
	lonely.take_hit(180)
	_tick(lonely, 20.0)
	_check(events.count("contact") > 4 and not events.has("swept"), "contacts without a pilot")
	_check(calls.size() >= 4, "calls for help")
	for at in calls:
		_check(maxf(absf(at.x), absf(at.z)) > 13.0 and maxf(absf(at.x), absf(at.z)) < 14.0, "at the edge of the board")
	lonely.free()
	# The core can disappear in the middle of a warning.
	var brief := Node3D.new()
	root.add_child(brief)
	var lost := _general(Vector3(3, 0, -3))
	lost.quarry = brief
	_until(lost, General.Pose.ORDER)
	brief.free()
	_tick(lost, 4.0)
	_check(lost.alive and events.is_empty() and not lost.threatens(Vector3.ZERO), "no blow without a core")
	lost.free()


func _fall() -> void:
	for at: Vector3 in [Vector3(11, 0, -13), Vector3(3.4, 0, -1.5), Vector3(-11, 0, 13)]:
		var general := _general(at)
		_tick(general, 1.2)
		general.take_hit(9999)
		general.take_hit(9999)
		_check(events == ["destroyed"] and general.hp == 0 and not general.alive, "one huge hit")
		var seconds := 0.0
		var low := 1.0
		var parts := 0
		while not general.is_queued_for_deletion() and seconds < 9.0:
			general._physics_process(TICK)
			seconds += TICK
			parts = maxi(parts, general._figure.shards.size())
			for shard in general._figure.shards:
				if shard.clock > 0.0 and shard.clock < shard._sink_at:
					var box: AABB = shard.node.global_transform * shard.node.get_aabb()
					low = minf(low, box.position.y)
					if shard.clock > shard.fall + 0.3:
						var reach := maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
						_check(reach < 14.45, "lies on the board: %.2f" % reach)
		_check(low > -0.02, "nothing falls through the board: %.2f" % low)
		_check(parts == General.Figure.Plating.parts("general").size(), "every part comes down: %d" % parts)
		_check(events == ["destroyed", "toppled"], "toppled once: %s" % str(events))
		_check(seconds > 2.6 and seconds < 3.8, "the fall takes %.1f s" % seconds)


func _fights() -> void:
	var total := 0
	var contacts := 0
	for luck in 12:
		var pilot := _pilot(Vector3(0, 0, 5))
		pilot.dice.seed = luck + 100
		var report := _fight(pilot, luck + 100)
		_check(report.won and pilot.hits <= 3, "a careful pilot lives, seed %d: %d hits" % [luck, pilot.hits])
		total += pilot.hits
		contacts += events.count("contact")
		pilot.free()
	print("Careful pilot: %d hits and %d core strikes in 12 fights" % [total, contacts])
	_check(total <= 12, "few hits")
	total = 0
	for luck in 12:
		var pilot := _pilot(Vector3(0, 0, 5))
		pilot.dice.seed = luck + 200
		pilot.reaction = 0.55
		_fight(pilot, luck + 200)
		total += pilot.hits
		pilot.free()
	print("With a reaction of 0.55 s: %d hits in 12 fights" % total)
	for spot: Vector3 in [Vector3(0, 0, 5), Vector3(-9, 0, 9), Vector3(3, 0, 0), Vector3(13, 0, -13), Vector3(-4.9, 0, -1)]:
		var pilot := _pilot(spot)
		pilot.lazy = true
		var report := _fight(pilot, 7)
		_check(not report.won, "a pilot who stands at %s loses" % spot)
		print("Standing at %s: down after %.0f s" % [spot, report.time])
		pilot.free()


## 260 health at 4.5 a second, so about a minute.
func _fight(pilot: Pilot, luck: int) -> Dictionary:
	var general := _general(Vector3(12, 0, -6), pilot, luck)
	var hurt := func() -> void:
		if general.strikes(pilot.global_position):
			pilot.hits += 1
			pilot.health -= 1
	general.contact.connect(hurt)
	general.swept.connect(hurt)
	var damage := 0.0
	var time := 0.0
	while general.alive and pilot.health > 0 and time < 120.0:
		time += TICK
		damage += 4.5 * TICK
		if damage >= 2.0:
			damage -= 2.0
			general.take_hit(2)
		general._physics_process(TICK)
		pilot.think(general)
	var won := not general.alive
	general.free()
	return {"won": won, "time": time}


func _retire() -> void:
	var warned := _general(Vector3(3, 0, -2))
	_until(warned, General.Pose.ORDER)
	_tick(warned, 0.5)
	warned.retire()
	warned.retire()
	_check(not warned.alive and not warned.is_in_group("mobs") and not warned.threatens(Vector3.ZERO) and not warned._order.visible, "retired in a warning")
	warned.take_hit(99)
	# The end of a round pauses the tree at once.
	paused = true
	var fallen := General.new()
	root.add_child(fallen)
	fallen.deploy(core)
	fallen.take_hit(999)
	fallen._physics_process(0.5)
	fallen._physics_process(0.5)
	fallen.retire()
	await create_timer(0.6).timeout
	_check(events.is_empty(), "no signal from a retired general")
	_check(not is_instance_valid(warned) and not is_instance_valid(fallen), "gone soon, even in a pause")
	paused = false
	var striking := _general(Vector3(3, 0, -2))
	striking.contact.connect(striking.retire)
	_until(striking, General.Pose.ORDER)
	_tick(striking, 1.4)
	_check(events == ["contact"] and not striking.alive and not striking.strikes(Vector3.ZERO), "retired by its own strike")
	await create_timer(0.6).timeout
	_check(not is_instance_valid(striking) and events == ["contact"], "no late signal")
	# A receiver may bring it down, or into the next stage, in the middle of its own strike.
	for damage: int in [90, 999]:
		var hit := _general(Vector3(3, 0, -2))
		hit.contact.connect(func() -> void: hit.take_hit(damage), CONNECT_ONE_SHOT)
		_until(hit, General.Pose.ORDER)
		_tick(hit, 1.5)
		_check(events[0] == "contact" and hit.alive == (damage == 90), "wounded during contact")
		hit.free()


func _pause() -> void:
	var pilot := _pilot(Vector3(2, 0, 5))
	var general := _general(Vector3(4, 0, -3), pilot)
	general.set_physics_process(true)
	for i in 3000:
		await physics_frame
		if general._phase == General.Phase.WARN:
			break
	paused = true
	await physics_frame
	var age: float = general._order.age
	for i in 90:
		await physics_frame
	_check(general._order.live and general._order.age == age and events.is_empty(), "a pause holds the blow")
	paused = false
	general.take_hit(999)
	for i in 70:
		await physics_frame
	paused = true
	await physics_frame
	var held := _parts(general)
	for i in 60:
		await physics_frame
	_check(held.size() > 20 and _parts(general) == held and events == ["destroyed"], "a pause holds the fall")
	paused = false
	for i in 260:
		await physics_frame
	_check(not is_instance_valid(general) and events == ["destroyed", "toppled"], "the fall ends after the pause")
	pilot.free()
