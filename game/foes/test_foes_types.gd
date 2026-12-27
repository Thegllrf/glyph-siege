extends SceneTree
## godot --headless --path game --script res://foes/test_foes_types.gd

const Crossbow := preload("res://foes/crossbow.gd")
const Ram := preload("res://foes/ram.gd")
const Weapon := preload("res://shot/weapon.gd")
const TICK := 1.0 / 60.0
const PILOT_SPEED := 7.2

var core := Node3D.new()
var events: Array[String] = []
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _foe(kind: Script, at: Vector3, speed := 1.8, health := 9) -> Node3D:
	var foe: Node3D = kind.new()
	root.add_child(foe)
	foe.global_position = at
	foe.destroyed.connect(func() -> void: events.append("destroyed"))
	foe.contact.connect(func() -> void: events.append("contact"))
	foe.strike.connect(func(amount: int) -> void: events.append("strike %d" % amount))
	if kind == Ram:
		foe.blocked.connect(func() -> void: events.append("blocked"))
		foe.besiege(core, 1.7, atan2(at.z, at.x))
	else:
		foe._remain = 1.0
	foe.deploy(speed, health)
	return foe


func _goal(foe: Node3D, player: Vector3) -> Vector3:
	return core.global_position + foe.berth if foe.quarry == core else player


func _tick(foe: Node3D, seconds: float, player: Vector3) -> void:
	for i in roundi(seconds / TICK):
		if foe.alive:
			foe.advance(TICK, _goal(foe, player), player)


func _until(foe: Node3D, player: Vector3, done: Callable) -> bool:
	for i in 1800:
		if done.call():
			return true
		foe.advance(TICK, _goal(foe, player), player)
	return false


func _gap(foe: Node3D, point: Vector3) -> float:
	var offset := foe.global_position - point
	return Vector2(offset.x, offset.z).length()


func _test() -> void:
	root.add_child(core)
	_mounts()
	_surface()
	_distance()
	_shot()
	_dodge()
	_volley()
	_bolt_ends()
	_armour()
	_ramming()
	_sounds()
	_cost()
	await _weapon()
	await _pause()
	core.queue_free()
	for i in 60: # The last ones still sink into the board.
		await process_frame
	_check(get_nodes_in_group(&"mobs").is_empty(), "no stale mobs")
	_check(root.get_child_count() == 0, "everything left the tree: %d" % root.get_child_count())
	_check(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT) == 0, "no orphan nodes")
	print("Foe type checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## The mount of the machine finds its unit whether it hangs in it or one step below, and wheels roll as far as it goes.
func _mounts() -> void:
	const Trooper := preload("res://foes/trooper.gd")
	const Gunner := preload("res://gunner/gunner.gd")
	for kind: Script in [Crossbow, Ram, Gunner]:
		var foe: Node3D = kind.new()
		root.add_child(foe)
		_check(foe._mount._unit == foe and foe._mount.act.w == -1.0, "%s does not lead its machine" % kind.resource_path)
		foe.free()
	for deep: bool in [false, true]:
		var unit := Crossbow.new()
		root.add_child(unit)
		var host: Node3D = unit
		if deep:
			host = Node3D.new()
			unit.add_child(host)
		var mount := Trooper.new()
		var body := MeshInstance3D.new()
		body.name = "Armor"
		body.mesh = ArrayMesh.new()
		body.mesh.set_meta(&"wheels", true)
		mount.add_child(body)
		host.add_child(mount)
		_check(mount._unit == unit, "The mount does not find its unit")
		mount._process(TICK)
		mount._process(TICK)
		_check(mount.path == 0.0, "The wheels turn although it stands")
		for step: Vector3 in [Vector3.BACK, Vector3.BACK * 0.5, Vector3.RIGHT]:
			unit.position += step
			mount._process(TICK)
		_check(absf(mount.path - 1.5) < 0.001, "The wheels rolled %.3f m on a way of 1.5 m" % mount.path)
		unit.position += Vector3.FORWARD * 2.0
		mount._process(TICK)
		_check(absf(mount.path + 0.5) < 0.001, "The wheels do not turn back")
		unit.free()


func _surface() -> void:
	for kind: Script in [Crossbow, Ram]:
		var foe := _foe(kind, Vector3(9, 0, 9))
		_check(foe.alive and foe.is_in_group(&"mobs") and foe.element == "", "deployed")
		_check(foe.get_node("Chassis") is Node3D, "register_foe finds the chassis")
		_check(foe.get_node("Chassis")._unit == foe and foe.get_node("Chassis").act.w < 0.0, "the model does what the unit does, and is born first")
		foe.steering = Vector3.RIGHT
		foe.besiege(core, 1.7, 0.0)
		_check(foe.quarry == core and foe.berth.is_equal_approx(Vector3(1.36, 0, 0)), "takes a place at the core")
		var skins := {}
		for view: MeshInstance3D in foe.find_children("*", "MeshInstance3D", true, false):
			if view.name != &"Skirt":
				skins[view.material_override] = true
		_check(skins.size() == (3 if kind == Crossbow else 2), "one material for the machine and one for each thing it uses")
		foe.free()


func _distance() -> void:
	for start: Vector3 in [Vector3(13, 0, 5), Vector3(-1.5, 0, 4), Vector3(0, 0, -13)]:
		var player := Vector3(-3, 0, 5)
		var foe := _foe(Crossbow, start)
		_tick(foe, 10.0, player)
		var gap := _gap(foe, player)
		_check(gap > Crossbow.NEAR - 0.3 and gap < Crossbow.FAR + 0.3, "keeps %.1f m away" % gap)
		foe.free()
	# In a corner it cannot retreat and still stays on the board.
	var trapped := _foe(Crossbow, Vector3(13, 0, 13))
	_tick(trapped, 6.0, Vector3(11, 0, 11))
	_check(absf(trapped.position.x) <= 14.0 and absf(trapped.position.z) <= 14.0, "stays on the board")
	trapped.free()


func _shot() -> void:
	events.clear()
	var player := Vector3(6, 0, 6)
	var foe := _foe(Crossbow, Vector3(-2, 0, 6))
	_check(_until(foe, player, func() -> bool: return foe._line.visible), "aims")
	var here := foe.global_position
	var shown := 0
	var still := 0
	var last := Transform3D.IDENTITY
	while foe._line.visible:
		still = still + 1 if foe._line.global_transform.basis.z.normalized().is_equal_approx(last.basis.z.normalized()) else 0
		last = foe._line.global_transform
		# Walks while it is aimed at, so that a line that follows can be told from one that is locked.
		player.z += PILOT_SPEED * TICK
		foe.advance(TICK, player, player)
		shown += 1
		_check(events.is_empty(), "nothing hits during the warning")
	_check(absf(shown * TICK - Crossbow.AIM_TIME) < 0.03, "the line shows for %.2f s" % (shown * TICK))
	_check(absf(still * TICK - Crossbow.LOCK_TIME) < 0.05, "and stands still for %.2f s" % (still * TICK))
	_check(foe.global_position.is_equal_approx(here), "stands while it aims")
	_check(foe._flying and foe._bolt.visible, "shoots")
	# The bolt flies along the line that was shown.
	var from := last.origin
	var along := last.basis.z.normalized()
	var speed := 0.0
	for i in 40:
		var before: Vector3 = foe._bolt.global_position
		foe.advance(TICK, player, Vector3(6, 0, -13))
		speed = before.distance_to(foe._bolt.global_position) / TICK
		var aside: Vector3 = foe._bolt.global_position - from
		aside.y = 0
		_check(aside.cross(along).length() < 0.05, "the bolt keeps to the line")
	_check(absf(speed - Crossbow.BOLT_SPEED) < 0.1, "at %.1f m/s" % speed)
	foe.free()
	# Someone who does not move is hit once per bolt.
	events.clear()
	foe = _foe(Crossbow, Vector3(-2, 0, 6))
	_tick(foe, 1.0 + 0.8 + 1.1, Vector3(6, 0, 6))
	_check(events == ["contact"], "hits a standing player once: %s" % str(events))
	_check(not foe._flying, "and the bolt is gone")
	foe.free()


## A pilot at full speed, in every direction but along the line, is never hit.
func _dodge() -> void:
	events.clear()
	var shots := 0
	for i in 16:
		var angle := TAU * i / 16
		var walk := Vector3(cos(angle), 0, sin(angle))
		if absf(walk.x) > 0.95:
			continue
		var player := Vector3(6, 0, 0.5)
		var foe := _foe(Crossbow, Vector3(-2, 0, 0.5))
		foe._remain = 0.0
		foe.advance(TICK, player, player)
		for k in 200:
			player += walk * PILOT_SPEED * TICK
			player = player.clamp(Vector3(-14, 0, -14), Vector3(14, 0, 14))
			var before: bool = foe._flying
			foe.advance(TICK, player, player)
			shots += int(foe._flying and not before)
		foe.free()
	_check(shots >= 14, "%d shots" % shots)
	_check(events.is_empty(), "a moving player avoids the bolt: %s" % str(events))


func _volley() -> void:
	var pack: Array[Node3D] = []
	var player := Vector3(0, 0, 3)
	for i in 12:
		var foe := _foe(Crossbow, player + Vector3(cos(i * 0.5236), 0, sin(i * 0.5236)) * 8.0)
		foe._remain = 0.0
		pack.append(foe)
	var shots: Array[int] = []
	var by := {}
	for i in 1800:
		for foe in pack:
			var before: bool = foe._flying
			foe.advance(TICK, player, player)
			if foe._flying and not before:
				shots.append(i)
				by[foe] = true
	_check(shots.size() > 40 and by.size() == 12, "%d shots by %d" % [shots.size(), by.size()])
	for i in range(1, shots.size()):
		_check((shots[i] - shots[i - 1]) * TICK > 0.35, "never in the same instant")
	for foe in pack:
		foe.free()
	events.clear()


func _launch(at: Vector3, aim_at: Vector3) -> Node3D:
	events.clear()
	var foe := _foe(Crossbow, at)
	foe.core = core
	_check(_until(foe, aim_at, func() -> bool: return foe._flying), "a bolt in the air")
	events.clear()
	return foe


func _bolt_ends() -> void:
	var away := Vector3(-13, 0, -13)
	var foe := _launch(Vector3(3, 0, 8), Vector3(11, 0, 8))
	var steps := 0
	while foe._flying and steps < 600:
		foe.advance(TICK, away, away)
		_check(absf(foe._bolt.global_position.x) <= 14.2, "inside the board")
		steps += 1
	_check(events.is_empty() and not foe._bolt.visible, "ends at the edge")
	foe.free()
	# The core stands between them: the line stops there and the bolt costs it 1.
	foe = _launch(Vector3(-5, 0, 0), Vector3(5, 0, 0))
	_check(_until(foe, away, func() -> bool: return not foe._flying), "ends")
	_check(events == ["strike 1"], "on the core: %s" % str(events))
	foe._remain = 0.0
	foe.position = Vector3(-5, 0, 0)
	_until(foe, Vector3(5, 0, 0), func() -> bool: return foe._line.visible)
	var tip: Vector3 = foe._line.global_position + foe._line.global_basis.z * 0.5
	_check(absf(_flat_length(tip) - 1.7) < 0.1, "the line ends at the core too, %.2f" % _flat_length(tip))
	foe.free()
	# Besieging it aims at the core itself, from its usual distance.
	events.clear()
	foe = _foe(Crossbow, Vector3(12, 0, 3))
	foe.besiege(core, 1.7, 0.2)
	_tick(foe, 14.0, away)
	_check(events.size() >= 2 and events.count("strike 1") == events.size(), "shoots the core: %s" % str(events))
	_check(_gap(foe, core.global_position) > 6.7, "from afar")
	foe.free()
	# Neither a dead nor a retired crossbow leaves a bolt or a line behind.
	for way: String in ["kill", "retire", "withdraw"]:
		foe = _launch(Vector3(-2, 0, 8), Vector3(6, 0, 8))
		match way:
			"kill": foe.take_hit(99)
			"retire": foe.retire()
			"withdraw": foe.withdraw()
		var stop: Vector3 = foe._bolt.global_position
		foe.advance(TICK, stop, stop)
		_check(not foe._flying and not foe._bolt.visible and not foe._line.visible, "nothing flies after " + way)
		_check(events == (["destroyed"] if way == "kill" else []), "%s: %s" % [way, str(events)])
		if way == "retire":
			foe.free()
	# The receiver of a hit may remove the shooter.
	foe = _launch(Vector3(-2, 0, 8), Vector3(6, 0, 8))
	foe.contact.connect(foe.withdraw)
	_tick(foe, 2.0, Vector3(6, 0, 8))
	_check(events == ["contact"], "withdrawn by its own hit")


func _flat_length(v: Vector3) -> float:
	return Vector2(v.x, v.z).length()


func _armour() -> void:
	var foe := _foe(Ram, Vector3(9, 0, 0), 1.2, 40)
	foe.take_hit(3)
	_check(foe._hp == 37, "no armour before the first step")
	# It walks to the core, so the front is -X.
	for case: Array in [[Vector3(4, 0, 0), 1], [Vector3(6, 0, 4.5), 1], [Vector3(9, 0, 7), 3], [Vector3(9, 0, -7), 3], [Vector3(13, 0, 1), 3], [Vector3(8, 0, 4), 3]]:
		events.clear()
		foe.advance(TICK, core.position + foe.berth, case[0])
		foe._guard_left = 0.0
		foe._guard.hide()
		_tick(foe, 0.15, case[0])
		var before: int = foe._hp
		foe.take_hit(3)
		_check(before - foe._hp == case[1], "%d damage from %s" % [before - foe._hp, case[0]])
		var parried: bool = case[1] == 1
		_check(events == (["blocked"] if parried else []), "signal")
		_check(foe._guard.visible == parried and (foe.figure.z > 0.0) == not parried, "a blocked hit looks different")
	foe.take_hit(0)
	_check(foe._hp == 40 - 3 - 2 - 12, "no damage, no effect")
	_tick(foe, 0.5, Vector3(4, 0, 0))
	_check(not foe._guard.visible and foe.figure.z <= 0.0, "both effects end")
	foe.take_hit(99)
	_check(foe.alive, "the front takes 1 of any hit")
	_tick(foe, TICK, Vector3(13, 0, 0))
	events.clear()
	foe.take_hit(99)
	foe.take_hit(99)
	_check(not foe.alive and events == ["destroyed"] and not foe.is_in_group(&"mobs"), "falls once")


func _ramming() -> void:
	events.clear()
	var away := Vector3(-13, 0, 13)
	var foe := _foe(Ram, Vector3(14, 0, -6), 1.2)
	var blows: Array[int] = []
	foe.strike.connect(func(_amount: int) -> void: blows.append(-1))
	var closest := INF
	var farthest := 0.0
	for i in 60 * 24:
		foe.advance(TICK, _goal(foe, away), away)
		if blows.has(-1):
			blows[blows.find(-1)] = i
			_check(_gap(foe, core.position) < 1.7 + Ram.NOSE + 0.15, "at the core")
			farthest = 0.0
		if not blows.is_empty():
			farthest = maxf(farthest, _gap(foe, core.position))
			closest = minf(closest, _gap(foe, core.position))
			if blows.size() > 1 and i == blows[-1]:
				_check(blows[-1] - blows[-2] > 120, "it backs off in between")
	_check(blows.size() >= 3 and events.count("strike 5") == events.size(), "%d blows: %s" % [blows.size(), str(events)])
	_check(closest > 1.7 and farthest > 1.7 + Ram.NOSE + 1.5, "from %.1f to %.1f m" % [closest, farthest])
	print("The ram strikes every %.1f s" % ((blows[-1] - blows[0]) * TICK / (blows.size() - 1)))
	# Whoever stands in its way is hit, but not on every step.
	events.clear()
	foe.free()
	foe = _foe(Ram, Vector3(9, 0, 0), 1.2)
	for i in 120:
		foe.advance(TICK, _goal(foe, away), foe.global_position + Vector3(0.5, 0, 0))
	_check(events == ["contact", "contact"], "twice in two seconds: %s" % str(events))
	foe.free()
	# Without a core it hunts what it is given.
	events.clear()
	foe = Ram.new()
	root.add_child(foe)
	foe.deploy(1.5, 5)
	foe.position = Vector3(5, 0, 5)
	_tick(foe, 1.0, Vector3(-5, 0, 5))
	_check(foe.position.x < 3.7, "walks to the player")
	foe.free()
	# The quarry may go away in the middle of a run-up.
	var brief := Node3D.new()
	root.add_child(brief)
	foe = _foe(Ram, Vector3(4.5, 0, 0))
	foe.besiege(brief, 1.7, 0.0)
	_tick(foe, 0.3, away)
	brief.free()
	events.clear()
	for i in 300:
		foe.advance(TICK, away, away)
	_check(foe.alive and events.is_empty(), "no strike without a core")
	foe.free()


func _sounds() -> void:
	var known := preload("res://audio/synth.gd").cue_ids()
	var heard: Array[String] = []
	var note := func(id: String) -> void:
		_check(id in known, "unknown cue " + id)
		heard.append(id)
	var bow := _foe(Crossbow, Vector3(0, 0, -8))
	bow.cue.connect(note)
	var player := Vector3(0, 0, 0.5)
	_check(_until(bow, player, func() -> bool: return heard.size() == 1), "a crossbow draws")
	_tick(bow, Crossbow.AIM_TIME + 0.05, player)
	_check(heard == ["bow_draw", "bow_shot"], "then it shoots: %s" % [heard])
	bow.free()
	heard.clear()
	var ram := _foe(Ram, Vector3(0, 0, -8))
	ram.cue.connect(note)
	events.clear()
	var ahead := Vector3(0, 0, 9)
	_check(_until(ram, ahead, func() -> bool: return "strike 5" in events) and heard == ["ram_charge"], "a ram sounds its horn once before the blow: %s" % [heard])
	ram._yaw = 0.0
	ram.take_hit(3)
	_check(heard == ["ram_charge", "ram_clang"], "a hit on the armour rings: %s" % [heard])
	ram.free()
	events.clear()


func _cost() -> void:
	var pack: Array[Node3D] = []
	for i in 24:
		var foe := _foe(Crossbow if i % 2 else Ram, Vector3(cos(i * 0.26), 0, sin(i * 0.26)) * 9.0)
		pack.append(foe)
	var nodes := Performance.get_monitor(Performance.OBJECT_COUNT)
	var since := Time.get_ticks_usec()
	for i in 600:
		for foe in pack:
			foe.advance(TICK, _goal(foe, Vector3(0, 0, 4)), Vector3(0, 0, 4))
	var spent := (Time.get_ticks_usec() - since) / 600.0
	print("12 + 12 enemies: %.0f us per step" % spent)
	_check(Performance.get_monitor(Performance.OBJECT_COUNT) == nodes, "ten seconds create no objects")
	for foe in pack:
		foe.free()
	events.clear()


## The real weapon: found by group, as wide as it looks, and the armour counts.
func _weapon() -> void:
	var arena := Node3D.new() # The effects of the weapon live in it, too.
	root.add_child(arena)
	var weapon := Weapon.new()
	arena.add_child(weapon)
	weapon.damage = 3
	var foe := _foe(Ram, Vector3(9, 0, 0), 1.2, 9)
	var player := Vector3(4, 0, 0.75)
	foe.advance(TICK, core.position, player)
	weapon.shoot(player, Vector3.RIGHT)
	_check(foe._hp == 8, "blocked at the front, %d left" % foe._hp)
	player = Vector3(9, 0, 8)
	foe.advance(TICK, core.position, player)
	weapon.shoot(player, Vector3.FORWARD)
	_check(foe._hp == 5, "hurt from the side, %d left" % foe._hp)
	arena.queue_free()
	foe.queue_free()
	await process_frame


func _pause() -> void:
	var foe := _launch(Vector3(-2, 0, 8), Vector3(6, 0, 8))
	var ram := _foe(Ram, Vector3(9, 0, 0), 1.2)
	paused = true
	var at: Vector3 = foe._bolt.global_position
	for i in 10:
		await physics_frame
	_check(foe._bolt.global_position == at and foe._bolt.visible, "a pause holds the bolt")
	foe.withdraw()
	ram.withdraw()
	_check(not foe._bolt.visible and not foe.is_in_group(&"mobs"), "the end of the round takes it away")
	for i in 40:
		await physics_frame
	_check(not is_instance_valid(foe) and not is_instance_valid(ram), "gone while the game is paused")
	_check(events.is_empty(), "without a kill: %s" % str(events))
	paused = false
