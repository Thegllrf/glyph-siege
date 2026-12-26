extends SceneTree
## godot --headless --fixed-fps 60 --path game -s res://edict/test_edict.gd

const Edict := preload("res://edict/edict.gd")
const Tile := preload("res://edict/tile.gd")
const Drone := preload("res://wave/drone.gd")
## Any saved scene with a Node3D root will do for a real reload.
const SCENE := "res://wave/director.tscn"
const FRAME := 1.0 / 60.0

var failures := 0
var spent: Array[int] = []
var landed: Array[int] = []


class Foe extends Node3D:
	var hits: Array[int] = []
	var hp := 1
	var on_death := Callable()

	func _init(health := 1) -> void:
		hp = health
		add_to_group(&"mobs")

	func take_hit(amount: int) -> void:
		hits.append(amount)
		hp -= amount
		if hp <= 0 and is_in_group(&"mobs"):
			remove_from_group(&"mobs")
			if on_death.is_valid():
				on_death.call()


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _edict(parent: Node, charges: int) -> Edict:
	spent.clear()
	landed.clear()
	var edict := Edict.new()
	edict.charges = charges
	edict.spent.connect(func(left: int) -> void: spent.append(left))
	edict.landed.connect(func(kills: int) -> void: landed.append(kills))
	parent.add_child(edict)
	return edict


func _foe(at: Vector3, health := 1) -> Foe:
	var foe := Foe.new(health)
	root.add_child(foe)
	foe.global_position = at
	return foe


func _wait(seconds: float) -> void:
	for i in roundi(seconds / FRAME):
		await process_frame


func _finish(edict: Edict) -> int:
	var frames := 0
	while edict.visible and frames < 200:
		await process_frame
		frames += 1
	return frames


func _clear() -> void:
	for mob in get_nodes_in_group(&"mobs"):
		mob.remove_from_group(&"mobs")
	for node in root.get_children():
		if node != current_scene:
			node.queue_free()
	await process_frame


func _test() -> void:
	await _charges()
	await _hits()
	await _chain()
	await _drones()
	await _pause()
	await _reload()
	await _tile()
	await _clear()
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "Orphan nodes")
	print("Edict checks complete. Failures: ", failures)
	quit(1 if failures else 0)


func _charges() -> void:
	var edict := _edict(root, 0)
	var near := _foe(Vector3(1, 0, 0), 9)
	_check(not edict.release(Vector3.ZERO), "Released without a charge")
	await _wait(1.0)
	_check(edict.charges == 0 and spent.is_empty() and near.hits.is_empty() and not edict.visible, "Empty release did something")
	edict.charges = 2
	# The receiver of the signal must not be able to start a second one either.
	var again: Array[bool] = []
	edict.spent.connect(func(_left: int) -> void: again.append(edict.release(Vector3.ZERO)), CONNECT_ONE_SHOT)
	_check(edict.release(Vector3.ZERO), "Release with a charge")
	_check(edict.charges == 1 and spent == [1] and again == [false], "One charge is taken at once")
	await _wait(0.3)
	_check(not edict.release(Vector3(3, 0, 0)) and near.hits.is_empty(), "Second release during the wind-up")
	await _wait(0.6)
	_check(landed == [0] and not edict.release(Vector3(3, 0, 0)), "Second release during the ring")
	_check(edict.charges == 1 and edict.global_position == Vector3.ZERO, "A refused release changed the running one")
	await _finish(edict)
	_check(near.hits == [Edict.DAMAGE], "Exactly one hit")
	var nodes := get_node_count()
	_check(edict.release(Vector3(2, 0, 0)), "Release after the first has ended")
	var frames := await _finish(edict)
	_check(frames > 60 and frames * FRAME < 1.6, "Length of the sequence: %d frames" % frames)
	_check(near.hits.size() == 2 and edict.charges == 0 and spent == [1, 0], "Second use")
	_check(get_node_count() == nodes, "A use left nodes behind")
	await _clear()


func _hits() -> void:
	var edict := _edict(root, 2)
	var center := Vector3(4, 0, -3)
	var inside := _foe(center + Vector3(0, 0, 8.95))
	var tall := _foe(center + Vector3(8.9, 5, 0))
	var outside := _foe(center + Vector3(-9.05, 0, 0))
	var diagonal := _foe(center + Vector3(7, 0, 7))
	var tough := _foe(center, 4)
	var late := _foe(center + Vector3(-12, 0, 0))
	var mute := Node3D.new()
	mute.add_to_group(&"mobs")
	root.add_child(mute)
	edict.release(center)
	await _wait(0.5)
	# Positions count at the moment of the landing, around the point of the release.
	late.global_position = center
	_check(inside.hits.is_empty() and landed.is_empty(), "Hit before the landing")
	await _finish(edict)
	_check(inside.hits == [3] and tall.hits == [3] and late.hits == [3] and tough.hits == [3], "Everyone in range once")
	_check(outside.hits.is_empty() and diagonal.hits.is_empty(), "Range limit")
	_check(landed == [3], "Kills %s, the tough one survives" % [landed])
	_check(tough.is_in_group(&"mobs") and tough.hp == 1, "Damage of 3")
	# One very long frame must neither skip nor repeat the hit.
	edict.release(center)
	edict._process(5.0)
	_check(tough.hits == [3, 3] and landed == [3, 1] and not edict.visible, "Long frame")
	await _clear()


func _chain() -> void:
	var edict := _edict(root, 1)
	var first := _foe(Vector3(1, 0, 0))
	var freed := _foe(Vector3(2, 0, 0))
	var queued := _foe(Vector3(3, 0, 0))
	var last := _foe(Vector3(4, 0, 0))
	first.on_death = func() -> void:
		freed.free()
		queued.queue_free()
	last.on_death = func() -> void: _foe(Vector3.ZERO).name = "Newborn"
	edict.release(Vector3.ZERO)
	await _wait(Edict.LANDING + 2 * FRAME)
	# Only a unit that this hit removed is a kill, not one that a neighbour took along.
	_check(landed == [2] and last.hits == [3], "Kills after a chain: %s" % [landed])
	_check(root.get_node("Newborn").hits.is_empty(), "A unit that appears during the hit is spared")
	await _clear()


func _drones() -> void:
	var edict := _edict(root, 1)
	var down := [0]
	for i in 12:
		var drone := Drone.new()
		root.add_child(drone)
		drone.position = Vector3(i - 6, 0, 2)
		# Eight chasers, two blades and two elites, which keep one health.
		drone.deploy(i in [8, 9], 2.0, i >= 10)
		drone.destroyed.connect(func() -> void: down[0] += 1)
	edict.release(Vector3.ZERO)
	await _finish(edict)
	_check(landed == [10] and down[0] == 10 and get_node_count_in_group(&"mobs") == 2, "Real enemies: %s" % [landed])
	await _clear()


func _pause() -> void:
	# The main scene keeps running during a pause, the edict below it must not.
	var host := Node3D.new()
	host.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(host)
	var edict := _edict(host, 2)
	var foe := _foe(Vector3(1, 0, 0), 99)
	var stopper := _foe(Vector3(2, 0, 0))
	for moment: float in [0.3, 0.6, 0.9]:
		var hits := foe.hits.size()
		if not edict.visible:
			edict.release(Vector3.ZERO)
		while edict._age < moment:
			await process_frame
		var struck := foe.hits.size()
		var pose := edict._seal.transform
		var age := edict._age
		paused = true
		await _wait(1.0)
		_check(edict._age == age and edict._seal.transform == pose and foe.hits.size() == struck and edict.visible, "Pause at %.1f s" % moment)
		paused = false
		if moment == 0.6:
			await _finish(edict)
			_check(foe.hits.size() == hits + 1 and landed == [1] and not edict.visible, "It continues after a pause")
	await _finish(edict)
	_check(foe.hits.size() == 2 and landed == [1, 0], "Pause during the ring")
	# A kill can open a menu. The others are hit all the same.
	edict.charges = 1
	stopper = _foe(Vector3(-1, 0, 0))
	stopper.on_death = func() -> void: paused = true
	var behind := _foe(Vector3(-2, 0, 0))
	edict.release(Vector3.ZERO)
	while not paused:
		await process_frame
	await _wait(0.5)
	_check(behind.hits == [3] and landed == [1, 0, 2] and edict.visible, "Pause from inside the hit")
	paused = false
	await _finish(edict)
	_check(behind.hits == [3] and landed.size() == 3 and not edict.visible, "End after a pause from inside the hit")
	await _clear()


func _reload() -> void:
	change_scene_to_file(SCENE)
	await _wait(0.1)
	var nodes := get_node_count()
	for moment: float in [0.3, 0.8]:
		var edict := _edict(current_scene, 1)
		edict.release(Vector3.ZERO)
		await _wait(moment)
		_check(edict.visible, "Still running at the reload")
		reload_current_scene()
		await _wait(0.1)
		_check(not is_instance_valid(edict) and get_node_count() == nodes, "Reload at %.1f s left something" % moment)
		var hits := landed.size()
		await _wait(1.0)
		_check(landed.size() == hits, "It landed after the reload")
	var fresh := _edict(current_scene, 1)
	_check(fresh.release(Vector3.ZERO), "Release after a reload")
	await _finish(fresh)
	_check(landed == [0], "Landing after a reload")
	unload_current_scene()
	await process_frame


func _tile() -> void:
	var tile := Tile.new()
	root.add_child(tile)
	tile.show_charges(0)
	_check(not tile._known, "Tile before the first charge")
	tile.show_charges(2)
	_check(tile._known and tile._count == 2, "Tile with charges")
	tile.show_charges(0)
	_check(tile._known and tile._count == 0, "An empty tile stays, dimmed")
	_check(tile.mouse_filter == Control.MOUSE_FILTER_IGNORE and tile.visible, "The tile leaves input and visibility alone")
	await process_frame
