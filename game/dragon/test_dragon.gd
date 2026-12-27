extends SceneTree
## godot --headless --path game -s res://dragon/test_dragon.gd

const Dragon := preload("res://dragon/dragon.gd")
const TICK := 1.0 / 60.0

class Core extends Node3D:
	const RADIUS := 1.7

## Sees a mark 0.3 s after it appears and then walks to the closest safe place.
class Pilot extends Node3D:
	const SPEED := 6.48 # 象, the slowest mech.
	var reaction := 0.3
	var health := 5
	var hits := 0
	var lazy := false
	var goal := Vector3.INF
	var dice := RandomNumberGenerator.new()

	func think(dragon: Dragon) -> void:
		if lazy:
			return
		if dragon.threatens(global_position, 0.2, reaction):
			goal = _refuge(dragon)
		elif goal == Vector3.INF or global_position.distance_to(goal) < 0.2 or dragon.threatens(goal, 0.3, reaction):
			goal = _somewhere(dragon)
		var next := global_position.move_toward(goal, SPEED * TICK)
		if dragon.threatens(global_position, 0.2, reaction) or not dragon.threatens(global_position.move_toward(goal, 0.5), 0.2, reaction):
			global_position = next

	func _somewhere(dragon: Dragon) -> Vector3:
		for i in 20:
			var spot := Vector3(dice.randf_range(-13, 13), 0, dice.randf_range(-13, 13))
			var away := spot.distance_to(dragon.global_position)
			if away > 4.0 and away < 12.0 and not dragon.threatens(spot, 0.4, reaction):
				return spot
		return global_position

	func _refuge(dragon: Dragon) -> Vector3:
		var best := goal if goal != Vector3.INF else global_position
		var nearest := INF
		for ring in 40:
			var far := 0.3 * (ring + 1)
			if far > nearest:
				break
			for i in 32:
				var spot := global_position + Vector3(cos(i * TAU / 32), 0, sin(i * TAU / 32)) * far
				if maxf(absf(spot.x), absf(spot.z)) <= 14.0 and not dragon.threatens(spot, 0.3, reaction):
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


func _dragon(at: Vector3, pilot: Node3D = null, luck := 1) -> Dragon:
	events.clear()
	var dragon := Dragon.new()
	root.add_child(dragon)
	dragon._dice.seed = luck
	dragon._figure._dice.seed = luck
	dragon.global_position = at
	dragon.pilot = pilot
	for id: String in ["destroyed", "contact", "swept"]:
		dragon.connect(id, func() -> void: events.append(id))
	dragon.toppled.connect(func(_at: Vector3) -> void: events.append("toppled"))
	dragon.deploy(core)
	dragon.set_physics_process(false)
	_check(dragon.alive and not dragon.is_in_group("mobs") and dragon.hp == dragon.max_hp, "deployed, but still in the air")
	return dragon


func _tick(dragon: Dragon, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		dragon._physics_process(TICK)


## Runs until this attack is announced.
func _until(dragon: Dragon, next: String) -> void:
	for i in 6000:
		if dragon._next == next and (dragon._phase == Dragon.Phase.WARN or next == "coil" and dragon._grip.live):
			return
		dragon._physics_process(TICK)
	_check(false, next + " appears")


func _pilot(at: Vector3) -> Pilot:
	var pilot := Pilot.new()
	root.add_child(pilot)
	pilot.global_position = at
	return pilot


func _parts(dragon: Dragon) -> Array[Transform3D]:
	var list: Array[Transform3D] = []
	for shard in dragon._figure.shards:
		list.append(shard.node.global_transform)
	return list


func _test() -> void:
	root.add_child(core)
	_shape()
	_place()
	_stages()
	_warnings()
	_answers()
	_coil()
	_fall()
	_fights()
	await _retire()
	await _pause()
	core.queue_free()
	for i in 3:
		await process_frame
	_check(get_nodes_in_group("mobs").is_empty(), "no stale mobs")
	_check(root.get_child_count() == 0, "every dragon left the tree")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")
	print("Dragon checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## The strokes are the body: all of them are there, little else is, and the character keeps its shape while it moves.
func _shape() -> void:
	var strokes := 0
	var volume := [0.0, 0.0]
	var faces := 0
	for kind: String in ["dragon", "link", "scale", "haunch", "tail"]:
		for part in Dragon.Figure.Plating.parts(kind):
			var arrays: Array = part.mesh.surface_get_arrays(0)
			var spots: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var paint: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
			var order: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			faces += order.size() / 3
			var own := [0.0, 0.0]
			for i in range(0, order.size(), 3):
				own[int(paint[order[i]].y >= 9.5)] += spots[order[i]].dot(spots[order[i + 1]].cross(spots[order[i + 2]])) / 6.0
			if kind == "dragon":
				volume[0] += absf(own[0])
				volume[1] += absf(own[1])
				strokes += int(not part.stage and absf(own[0]) > 0.01)
	# 月 has its corner in two pieces, the long hook has three.
	_check(strokes == 20, "the strokes are complete: %d pieces" % strokes)
	_check(volume[0] > 0.7 * (volume[0] + volume[1]), "%.0f%% of the body are strokes" % (100.0 * volume[0] / (volume[0] + volume[1])))
	_check(faces <= 45000, "%d triangles" % faces)
	var pilot := _pilot(Vector3(12, 0, 4))
	var dragon := _dragon(Vector3(3, 0, -3), pilot)
	var home := {}
	for i in Dragon.Figure.Plating.parts("dragon").size():
		var part: Dictionary = Dragon.Figure.Plating.parts("dragon")[i]
		home[dragon._figure._body.get_child(i)] = part.at
	var far := 0.0
	var low := 9.0
	for i in 60 * 40:
		dragon._physics_process(TICK)
		for piece: MeshInstance3D in home:
			# As the camera sees it: across and up, not towards it.
			far = maxf(far, Vector2(piece.position.x - home[piece].x, piece.position.y - home[piece].y).length())
			if i % 12 == 0 and dragon._phase != Dragon.Phase.ENTER and (piece.global_transform * piece.get_aabb()).position.y < low:
				for spot: Vector3 in piece.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
					low = minf(low, (piece.global_transform * spot).y)
	_check(far > 0.1 and far < 0.75, "the strokes stay in their places: %.2f m" % far)
	_check(low > -0.3, "and above the board: %.2f" % low)
	dragon.free()
	pilot.free()


## On the board, never faster than its dive, and its body in one piece above the board.
func _place() -> void:
	for start: Vector3 in [Vector3(12, 0, -6), Vector3(-14, 0, 14), Vector3(0, 0, -14), Vector3(0, 0, 0.5)]:
		var pilot := _pilot(Vector3(5, 0, 6))
		var dragon := _dragon(start, pilot)
		for stage in 3:
			for i in 1500:
				var before := dragon.global_position
				if i % 90 == 0:
					pilot.global_position = Vector3(pilot.dice.randf_range(-14, 14), 0, pilot.dice.randf_range(-14, 14))
				dragon._physics_process(TICK)
				var at := dragon.global_position
				_check(absf(at.x) <= Dragon.BOUND.x and absf(at.z) <= Dragon.BOUND.y and at.y == 0.0, "stays on the board")
				_check(at.distance_to(before) < Dragon.Dive.SPEED * TICK * 1.25, "%.2f m in a tick" % at.distance_to(before))
				var chain := dragon._figure.chain
				for k in chain.COUNT:
					_check(chain.spots[k + 1].is_finite() and chain.spots[k + 1].y > 0.1, "link %d is above the board" % k)
					var far: float = chain.spots[k].distance_to(chain.spots[k + 1]) / (chain.PITCH * chain.bulk(k))
					_check(k < 4 or far > 0.25 and far < 1.5, "link %d is %.2f times as long" % [k, far])
			dragon.take_hit(94)
		dragon.free()
		pilot.free()


func _stages() -> void:
	var dragon := _dragon(Vector3(8, 0, -6))
	var seen: Array[int] = []
	dragon.enraged.connect(func(stage: int) -> void: seen.append(stage))
	dragon.take_hit(0)
	dragon.take_hit(-5)
	_check(dragon.hp == Dragon.HEALTH, "no healing")
	# The strokes of the player shine through what covers them, which glass does not. See pilot/through.gdshader.
	_check(not "ALPHA" in dragon._figure.chain.skin.shader.code, "the links are solid")
	var plates := dragon._figure.plates.size()
	for i in Dragon.HEALTH - 1:
		dragon.take_hit(1)
		dragon._physics_process(TICK)
		var left := float(dragon.hp) / dragon.max_hp
		_check(dragon.stage == (2 if left <= 1.0 / 3.0 else (1 if left <= 2.0 / 3.0 else 0)), "stage %d at %.2f" % [dragon.stage, left])
	_check(seen == [1, 2] and dragon._figure.plates.is_empty() and plates == 8, "plates fall twice: %d" % plates)
	_check(dragon._figure.chain._bare.size() == dragon._figure.chain.COUNT, "and every link loses its armour")
	dragon.take_hit(1)
	_check(events == ["destroyed"] and not dragon.alive and not dragon.is_in_group("mobs"), "destroyed once")
	dragon.free()
	# A larger health is set before it is deployed. One hit can skip a stage.
	dragon = Dragon.new()
	dragon.max_hp = 900
	root.add_child(dragon)
	dragon.deploy(core)
	_check(dragon.hp == 900, "its own health")
	dragon.take_hit(650)
	_check(dragon.stage == 2 and dragon._figure.stage == 2, "straight to the last stage")
	dragon.free()


## Every blow is announced long enough, and at that moment there is a safe place the pilot can still reach.
func _warnings() -> void:
	var tried := {}
	for luck in 6:
		var pilot := _pilot(Vector3.ZERO)
		pilot.dice.seed = luck
		var dragon := _dragon(Vector3(11, 0, -7), pilot, luck)
		var age := {}
		var clock := 0.0
		for i in 60 * 90:
			if i == 60 * 20 or i == 60 * 45:
				dragon.take_hit(94)
			if i % 40 == 0 and dragon._phase != Dragon.Phase.WARN:
				pilot.global_position = Vector3(pilot.dice.randf_range(-14, 14), 0, pilot.dice.randf_range(-14, 14))
			var before := {}
			for blow in dragon._blows:
				before[blow] = blow.live and blow.age < blow.warning
			dragon._physics_process(TICK)
			clock += TICK
			for blow in dragon._blows:
				var pending: bool = blow.live and blow.age < blow.warning
				if pending and not before[blow]:
					age[blow] = clock
					_escape(dragon, blow, pilot.global_position)
					_check(blow.visible, "the mark is seen")
				elif before[blow] and not pending and blow.live:
					var warned: float = clock - age[blow]
					var kind: String = blow.get_script().resource_path.get_file()
					tried[kind] = minf(tried.get(kind, 9.0), warned)
					_check(warned >= 0.95, "%s warned for %.2f s only" % [kind, warned])
		dragon.free()
		pilot.free()
	print("Shortest warnings: ", tried)
	_check(tried.size() == 3, "all three attacks were used")


func _escape(dragon: Dragon, blow: Node3D, from: Vector3) -> void:
	var time: float = blow.warning - blow.age - 0.3
	if blow == dragon._breath: # The jet needs some time to the middle of its fan.
		time += 0.4 * Dragon.Breath.SWEEP
	for ring in 60:
		for i in 48:
			var spot := from + Vector3(cos(i * TAU / 48), 0, sin(i * TAU / 48)) * 0.2 * ring
			if maxf(absf(spot.x), absf(spot.z)) <= 14.0 and not dragon.threatens(spot, 0.1):
				_check(0.2 * ring <= time * Pilot.SPEED, "%s: safe place %.1f m away with %.2f s left" % [blow.get_script().resource_path.get_file(), 0.2 * ring, time])
				return
	_check(false, "there is a safe place")


## `contact` and `swept` against the marked area itself.
func _answers() -> void:
	var sweeps := 0
	var hits := 0
	for luck in 5:
		var pilot := _pilot(Vector3(3, 0, 3))
		pilot.dice.seed = luck + 40
		var dragon := _dragon(Vector3(4, 0, -5), pilot, luck)
		var counts := {"contact": 0, "swept": 0, "hurt": 0}
		var attack := {"hurt": false}
		dragon.cue.connect(func(id: String) -> void:
			if id == "edict_charge": # A new warning.
				attack.hurt = false)
		var answer := func(id: String) -> void:
			counts[id] += 1
			var blow := dragon._landing
			var inside: bool = blow.covers(pilot.global_position)
			if id == "contact":
				_check(blow.covers(Vector3.ZERO, Core.RADIUS), "contact only with the core in the mark")
			else:
				_check(inside, "swept only with the pilot in the blow")
			_check(not dragon.strikes(Vector3(90, 0, 90)), "nothing far away is hit")
			if dragon.strikes(pilot.global_position):
				_check(inside and not attack.hurt, "hurt twice by one attack")
				attack.hurt = true
				pilot.hits += 1
		dragon.contact.connect(answer.bind("contact"))
		dragon.swept.connect(answer.bind("swept"))
		for i in 60 * 70:
			if i == 60 * 15 or i == 60 * 40:
				dragon.take_hit(94)
			if i % 25 == 0:
				pilot.global_position = Vector3(pilot.dice.randf_range(-9, 9), 0, pilot.dice.randf_range(-9, 9))
			dragon._physics_process(TICK)
			_check(not dragon.strikes(pilot.global_position) and not dragon.strikes(Vector3.ZERO), "strikes only during a blow")
		_check(counts.contact > 2, "%d contacts" % counts.contact)
		sweeps += counts.swept
		hits += pilot.hits
		dragon.free()
		pilot.free()
	_check(sweeps > 3 and hits > 5, "%d sweeps, %d hits" % [sweeps, hits])
	# Without a pilot it still fights for the core.
	var lonely := _dragon(Vector3(4, 0, -4))
	_tick(lonely, 40.0)
	_check(events.count("contact") > 4 and not events.has("swept"), "contacts without a pilot")
	lonely.free()
	# The core can disappear in the middle of a warning.
	var brief := Node3D.new()
	root.add_child(brief)
	var lost := _dragon(Vector3(3, 0, -3))
	lost.quarry = brief
	_until(lost, "dive")
	brief.free()
	events.clear()
	_tick(lost, 4.0)
	_check(lost.alive and events.is_empty() and not lost.threatens(Vector3.ZERO), "no blow without a core")
	lost.free()


## The links of the coil can be broken one by one. Until then it squeezes the core.
func _coil() -> void:
	var pilot := _pilot(Vector3(0, 0, 9))
	var dragon := _dragon(Vector3(8, 0, 0), pilot)
	dragon.take_hit(94) # Its flight in goes on.
	_check(dragon.stage == 1 and dragon._phase == Dragon.Phase.ENTER, "hurt in the air")
	_tick(dragon, Dragon.ENTRY + 0.1)
	_check(dragon.is_in_group("mobs") and dragon._figure.position == Vector3.ZERO, "landed")
	_until(dragon, "coil")
	_check(dragon.clasps.size() == 5 and get_nodes_in_group("mobs").size() == 6, "five links to break")
	for clasp in dragon.clasps:
		var far := clasp.global_position.length()
		_check(far > Core.RADIUS + 0.3 and far < Dragon.Grip.RADIUS + 0.5, "a link lies %.1f m from the core" % far)
	events.clear()
	_tick(dragon, 2.0 * Dragon.GRIP + 0.3)
	_check(events.count("contact") >= 1, "it squeezes the core: %s" % str(events))
	var hp := dragon.hp
	var all := dragon.clasps.duplicate()
	for i in all.size():
		_check(dragon._phase == Dragon.Phase.COIL, "it holds on")
		all[i].take_hit(1)
		_check(dragon.hp == hp - 1, "a link bleeds the dragon")
		all[i].take_hit(9999)
		_check(hp - dragon.hp == ceili(dragon.max_hp * Dragon.SHARE), "but not more than it has: %d" % (hp - dragon.hp))
		_check(not all[i].is_in_group("mobs"), "a broken link is no target")
		hp = dragon.hp
	_check(dragon._phase == Dragon.Phase.STUN and dragon.clasps.is_empty() and not dragon.threatens(Vector3.ZERO), "then it lies stunned")
	events.clear()
	_tick(dragon, Dragon.STUN - 0.2)
	_check(events.is_empty() and dragon._phase == Dragon.Phase.STUN, "for a while")
	# Left alone it lets go by itself.
	_until(dragon, "coil")
	events.clear()
	for i in 60 * 20:
		dragon._physics_process(TICK)
		if dragon._phase != Dragon.Phase.COIL:
			break
	_check(events.count("contact") == Dragon.GRIPS and dragon.clasps.is_empty(), "%d squeezes at most" % events.count("contact"))
	dragon.free()
	pilot.free()


func _fall() -> void:
	for at: Vector3 in [Vector3(11, 0, -11), Vector3(3.4, 0, -1.5), Vector3(-11, 0, 11)]:
		var dragon := _dragon(at)
		_tick(dragon, 2.4)
		dragon.take_hit(9999)
		dragon.take_hit(9999)
		_check(events == ["destroyed"] and dragon.hp == 0 and not dragon.alive, "one huge hit")
		var seconds := 0.0
		var low := 1.0
		var parts := {}
		while not dragon.is_queued_for_deletion() and seconds < 9.0:
			dragon._physics_process(TICK)
			seconds += TICK
			for shard in dragon._figure.shards:
				parts[shard] = true
				if shard.clock > 0.0 and shard.clock < shard._sink_at:
					var box: AABB = shard.node.global_transform * shard.node.get_aabb()
					low = minf(low, box.position.y)
					if shard.clock > shard.fall + 0.3:
						var reach := maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
						_check(reach < 14.45, "lies on the board: %.2f" % reach)
		_check(low > -0.05, "nothing falls through the board: %.2f" % low)
		var whole := Dragon.Figure.Plating.parts("dragon").size() + Dragon.Figure.Chain.COUNT + 7
		_check(parts.size() >= whole - 7 and parts.size() <= whole + 4, "every part comes down: %d of %d" % [parts.size(), whole])
		_check(events == ["destroyed", "toppled"], "toppled once: %s" % str(events))
		_check(seconds > 3.0 and seconds < 5.0, "the fall takes %.1f s" % seconds)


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


## 280 health at 4.5 a second, so about a minute.
func _fight(pilot: Pilot, luck: int) -> Dictionary:
	var dragon := _dragon(Vector3(12, 0, -6), pilot, luck)
	var hurt := func() -> void:
		if dragon.strikes(pilot.global_position):
			pilot.hits += 1
			pilot.health -= 1
	dragon.contact.connect(hurt)
	dragon.swept.connect(hurt)
	var damage := 0.0
	var time := 0.0
	while dragon.alive and pilot.health > 0 and time < 120.0:
		time += TICK
		damage += 4.5 * TICK
		if damage >= 2.0:
			damage -= 2.0
			dragon.take_hit(2)
		dragon._physics_process(TICK)
		pilot.think(dragon)
	var won := not dragon.alive
	dragon.free()
	return {"won": won, "time": time}


func _retire() -> void:
	var warned := _dragon(Vector3(3, 0, -2))
	_until(warned, "dive")
	_tick(warned, 0.5)
	warned.retire()
	warned.retire()
	_check(not warned.alive and not warned.is_in_group("mobs") and not warned.threatens(Vector3.ZERO) and not warned._dive.visible, "retired in a warning")
	warned.take_hit(99)
	# The end of a round pauses the tree at once.
	paused = true
	var fallen := Dragon.new()
	root.add_child(fallen)
	fallen.deploy(core)
	fallen.take_hit(999)
	fallen._physics_process(0.5)
	fallen._physics_process(0.5)
	fallen.retire()
	await create_timer(0.6).timeout
	_check(events.is_empty(), "no signal from a retired dragon")
	_check(not is_instance_valid(warned) and not is_instance_valid(fallen), "gone soon, even in a pause")
	paused = false
	var striking := _dragon(Vector3(3, 0, -2))
	striking.contact.connect(striking.retire)
	_until(striking, "dive")
	_tick(striking, 1.8)
	_check(events == ["contact"] and not striking.alive and not striking.strikes(Vector3.ZERO), "retired by its own strike")
	await create_timer(0.6).timeout
	_check(not is_instance_valid(striking) and events == ["contact"], "no late signal")
	# A receiver may bring it down, or into the next stage, in the middle of its own strike.
	for damage: int in [94, 999]:
		var hit := _dragon(Vector3(3, 0, -2))
		hit.contact.connect(func() -> void: hit.take_hit(damage), CONNECT_ONE_SHOT)
		_until(hit, "dive")
		_tick(hit, 1.8)
		_check(events[0] == "contact" and hit.alive == (damage == 94), "wounded during contact")
		hit.free()


func _pause() -> void:
	var pilot := _pilot(Vector3(2, 0, 5))
	var dragon := _dragon(Vector3(4, 0, -3), pilot)
	dragon.set_physics_process(true)
	for i in 3000:
		await physics_frame
		if dragon._phase == Dragon.Phase.WARN:
			break
	paused = true
	await physics_frame
	var age: float = dragon._dive.age
	for i in 90:
		await physics_frame
	_check(dragon._dive.live and dragon._dive.age == age and events.is_empty(), "a pause holds the blow")
	paused = false
	dragon.take_hit(999)
	for i in 130:
		await physics_frame
	paused = true
	await physics_frame
	var held := _parts(dragon)
	for i in 60:
		await physics_frame
	_check(held.size() > 20 and _parts(dragon) == held and events == ["destroyed"], "a pause holds the fall")
	paused = false
	for i in 330:
		await physics_frame
	_check(not is_instance_valid(dragon) and events == ["destroyed", "toppled"], "the fall ends after the pause")
	pilot.free()
