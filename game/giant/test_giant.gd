extends SceneTree
## godot --headless --path game --script res://giant/test_giant.gd

const Giant := preload("res://giant/giant.gd")
const TICK := 1.0 / 60.0

class Core extends Node3D:
	const RADIUS := 1.7

var core := Core.new()
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func _giant(at: Vector3, quarry: Node3D = core) -> Giant:
	events.clear()
	var giant := Giant.new()
	root.add_child(giant)
	giant.global_position = at
	giant.destroyed.connect(func(): events.append("destroyed"))
	giant.contact.connect(func(): events.append("contact"))
	giant.toppled.connect(func(_at: Vector3): events.append("toppled"))
	giant.deploy(quarry)
	giant.set_physics_process(false)
	_check(giant.alive and giant.is_in_group("mobs") and giant.hp == giant.max_hp and giant.hp == Giant.HEALTH, "deployed")
	return giant


func _tick(giant: Giant, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		giant._physics_process(TICK)


func _until_warning(giant: Giant) -> void:
	for i in 3600:
		if giant._mark.visible and giant._phase == Giant.Phase.WARN:
			return
		giant._physics_process(TICK)
	_check(false, "a warning appears")


func _parts(giant: Giant) -> Array[Transform3D]:
	var list: Array[Transform3D] = []
	for debris in giant._rubble:
		list.append(debris.node.global_transform)
	return list


## The space a piece really takes, not that of a turned box around it.
func _extent(debris: Giant.Debris, every := true) -> AABB:
	var points: PackedVector3Array = debris.node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] if every else debris._hull
	var box := AABB(debris.node.global_transform * points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(debris.node.global_transform * point)
	return box


func _test() -> void:
	root.add_child(core)
	_build()
	_walk()
	_strikes()
	_small_hits()
	_one_hit()
	await _retire()
	await _pause()
	core.queue_free()
	await process_frame
	await process_frame
	_check(get_nodes_in_group("mobs").is_empty(), "no stale mobs")
	_check(root.get_child_count() == 0, "every giant left the tree")
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")
	print("Giant checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## It is its character: every stroke is a piece of its own, the covers lie on the strokes, and it stands on the board.
func _build() -> void:
	var low := 9.0
	var bare := {}
	for part in Giant.Plating.parts():
		for point: Vector3 in part.hull:
			low = minf(low, (part.at + Giant.Plating.UPRIGHT * point).y)
		if part.stage == 0:
			bare[part.name.get_slice("_", 2)] = part
	_check(absf(low) < 0.06, "stands on the board: %.2f" % low)
	_check(bare.size() == 6, "six strokes: %s" % str(bare.keys()))
	for part in Giant.Plating.parts():
		if part.stage and part.has("pivot"):
			_check(bare.values().any(func(stroke: Dictionary) -> bool: return stroke.get("pivot") == part.pivot and stroke.role == part.role), "a cover moves with its stroke")


func _walk() -> void:
	for corner: Vector3 in [Vector3(14, 0, -14), Vector3(-14, 0, 14)]:
		var giant := _giant(corner)
		var steps := 0
		while giant._phase == Giant.Phase.WALK and steps < 3000:
			var before := giant.global_position
			giant._physics_process(TICK)
			steps += 1
			_check(giant.global_position.distance_to(before) < 0.04 and is_zero_approx(giant.global_position.y), "a slow walk on the board")
		var left := giant.global_position.length()
		var pace := (corner.length() - left) / (steps * TICK)
		_check(absf(pace - Giant.SPEED) < 0.1, "walks at %.2f m/s" % pace)
		_check(left > Core.RADIUS + 0.4 and left < Core.RADIUS + Giant.FOOT.length(), "stops at the core, %.2f m away" % left)
		_tick(giant, 5.0)
		_check(is_equal_approx(giant.global_position.length(), left), "stays there")
		giant.free()
	var beside := _giant(Vector3(0, 0, 0.5))
	_tick(beside, 4.0)
	_check(events == ["contact"], "also strikes when it starts inside")
	beside.free()
	# The core can disappear in the middle of a warning.
	var brief := Node3D.new()
	root.add_child(brief)
	var lost := _giant(Vector3(0, 0, -4), brief)
	_until_warning(lost)
	brief.free()
	_tick(lost, 4.0)
	_check(lost.alive and events.is_empty() and not lost._mark.visible, "no strike without a quarry")
	lost.take_hit(99)
	_tick(lost, 6.0)
	_check(events == ["destroyed", "toppled"], "falls without a quarry")


func _strikes() -> void:
	var giant := _giant(Vector3(4.5, 0, 1))
	var warned := [0.0]
	var times: Array[float] = []
	var clock := [0.0]
	giant.contact.connect(func():
		times.append(clock[0])
		_check(warned[0] >= 0.8, "only %.2f s of warning" % warned[0])
		var mark := giant._mark.global_position
		_check(giant.strikes(mark) and giant.strikes(giant.global_position), "hits inside the mark")
		_check(giant.strikes(mark + Vector3(Giant.MARK_RADIUS - 0.05, 3, 0)), "height does not matter")
		_check(not giant.strikes(mark + Vector3(0, 0, Giant.MARK_RADIUS + 0.05)), "safe outside the mark"))
	for i in 1200:
		giant._physics_process(TICK)
		clock[0] += TICK
		if giant._phase == Giant.Phase.WARN:
			warned[0] += TICK
			_check(giant._mark.visible, "the mark stays on during the warning")
		else:
			warned[0] = 0.0
		_check(not giant.strikes(giant._mark.global_position), "strikes only during contact")
	_check(times.size() >= 5, "%d strikes" % times.size())
	for i in range(1, times.size()):
		_check(absf(times[i] - times[i - 1] - Giant.STRIKE_EVERY) < 0.05, "one strike every 3 s")
	# A receiver may bring it down in the middle of its own strike.
	giant.free()
	giant = _giant(Vector3(4.5, 0, 1))
	giant.contact.connect(func(): giant.take_hit(99), CONNECT_ONE_SHOT)
	_until_warning(giant)
	_tick(giant, 6.0)
	_check(events == ["contact", "destroyed", "toppled"] and giant.is_queued_for_deletion(), "killed during contact: %s" % str(events))


func _small_hits() -> void:
	var giant := _giant(Vector3(-6, 0, -3))
	_tick(giant, 1.0)
	giant.take_hit(0)
	giant.take_hit(-3)
	_check(giant.hp == Giant.HEALTH, "no healing")
	var all := giant._plates.size()
	var seen := [all]
	for i in Giant.HEALTH:
		_check(events.is_empty() and giant.is_in_group("mobs"), "alive until the last hit")
		giant.take_hit(1)
		_check(giant.hp == Giant.HEALTH - i - 1, "each hit counts")
		giant._physics_process(TICK)
		if giant.alive and giant._plates.size() != seen.back():
			seen.append(giant._plates.size())
			var left := float(giant.hp) / giant.max_hp
			_check(left <= (0.667 if seen.size() == 2 else 0.334) and left > (0.64 if seen.size() == 2 else 0.3), "plates fall at %.2f" % left)
	_check(seen.size() == 3 and seen[2] == 0, "two damage stages")
	_check(giant._strokes.size() == 6, "all six strokes of 死 stand to the end")
	giant.take_hit(1)
	_check(events == ["destroyed"] and not giant.alive and not giant.is_in_group("mobs"), "destroyed once")
	giant.free()


func _one_hit() -> void:
	for at: Vector3 in [Vector3(14, 0, 14), Vector3(2.4, 0, -1.5), Vector3(-14, 0, 0)]:
		var giant := _giant(at)
		_tick(giant, 1.0)
		var place := giant.global_position
		giant.take_hit(9999)
		giant.take_hit(9999)
		_check(events == ["destroyed"] and giant.hp == 0, "one huge hit")
		_check(giant._rubble.size() == Giant.Plating.parts().size(), "every part comes down")
		for i in 120:
			giant._physics_process(TICK)
			for debris in giant._rubble:
				_check(debris.clock <= 0.0 or _extent(debris, false).position.y > -0.01, "nothing falls through the board")
		_check(events == ["destroyed", "toppled"], "toppled once")
		var settled := _parts(giant)
		for debris in giant._rubble:
			var box := _extent(debris)
			_check(absf(box.position.y) < 0.03 and box.end.y < 1.7, "lies on the board: %s from %.2f to %.2f" % [debris.node.get_meta(&"part").name, box.position.y, box.end.y])
			var middle := debris.node.global_position
			_check(maxf(absf(middle.x), absf(middle.z)) < 14.0 and maxf(absf(box.position.x), absf(box.end.x)) < 14.43 and maxf(absf(box.position.z), absf(box.end.z)) < 14.43, "stays on the board")
			_check(Vector2(middle.x, middle.z).length() > Core.RADIUS, "not in the core")
			_check(middle.distance_to(place) < 7.0, "a heap, not a rolling threat: %s %.2f" % [debris.node.get_meta(&"part").name, middle.distance_to(place)])
		_tick(giant, 1.1)
		_check(_parts(giant) == settled, "lies still after 2 s")
		_tick(giant, 3.0)
		_check(events == ["destroyed", "toppled"] and giant.is_queued_for_deletion(), "sinks and is freed")


func _retire() -> void:
	var warned := _giant(Vector3(3, 0, 0))
	_until_warning(warned)
	_tick(warned, 0.5)
	warned.retire()
	warned.retire()
	_check(not warned.alive and not warned.is_in_group("mobs") and not warned._mark.visible, "retired in a warning")
	warned.take_hit(99)
	_check(events.is_empty(), "no signal from a retired giant")
	# The end of a round pauses the tree at once.
	paused = true
	var fallen := Giant.new()
	root.add_child(fallen)
	fallen.deploy(core)
	fallen.take_hit(99)
	fallen._physics_process(0.5)
	fallen.retire()
	await create_timer(0.6).timeout
	_check(not is_instance_valid(warned) and not is_instance_valid(fallen), "gone soon, even in a pause")
	paused = false
	var striking := _giant(Vector3(3, 0, 0))
	striking.contact.connect(striking.retire)
	_until_warning(striking)
	_tick(striking, 1.2)
	_check(events == ["contact"] and not striking.alive and not striking.strikes(Vector3.ZERO), "retired by its own strike")
	await create_timer(0.6).timeout
	_check(not is_instance_valid(striking) and events == ["contact"], "no late signal")


func _pause() -> void:
	var giant := _giant(Vector3(5, 0, 3))
	giant.set_physics_process(true)
	await create_timer(0.3).timeout
	giant.take_hit(99)
	for i in 40:
		await physics_frame
	paused = true
	await physics_frame
	var held := _parts(giant)
	for i in 60:
		await physics_frame
	_check(_parts(giant) == held and events == ["destroyed"], "the fall waits in a pause")
	paused = false
	for i in 360:
		await physics_frame
	_check(not is_instance_valid(giant) and events == ["destroyed", "toppled"], "the fall ends after the pause")
