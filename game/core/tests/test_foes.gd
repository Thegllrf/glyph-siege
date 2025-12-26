extends SceneTree
## Element enemies, the countering hit and the giant inside the real siege.
var checks := 0
var failures := 0

func _initialize() -> void:
	_test.call_deferred()

func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)

func key(code: Key) -> void:
	for state in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = state
		root.push_input(event, true)

func wait(frames: int) -> void:
	for i in frames:
		await physics_frame

func _test() -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	app.start(180)
	app.pilot.fire.disconnect(app._fire) # Only the shots of this test.
	var siege = app.siege
	var waves = app.waves
	check(app.forge.belt.counters, "The belt names the countered element")

	# 金 counters 木: two hits become one. 火 counters 金: it stays two.
	waves._next_beat = INF
	waves._elapsed = 70.0
	for mob in get_nodes_in_group("mobs"):
		mob.take_hit(99)
	var here: Vector3 = app.pilot.global_position
	key(KEY_Z)
	check(app.weapon.element == "金", "The weapon follows the tuned element")
	waves._kin = waves.Wuxing.ELEMENTS.find("木")
	waves._kin_owed = 1.0
	waves._deploy(here + Vector3(4, 0, 0), false, false)
	var foe: Node3D = waves._swarm.back()
	check(foe.element == "木" and foe._hp == 2, "An element enemy in round 2")
	app.weapon.shoot(here, Vector3.RIGHT)
	check(not foe.alive, "The countering element saves a hit")
	check(siege.pops._marks[0].visible, "and shows it")
	key(KEY_V)
	waves._kin_owed = 1.0
	waves._deploy(here + Vector3(4, 0, 0), false, false)
	foe = waves._swarm.back()
	app.weapon.shoot(here, Vector3.RIGHT)
	check(foe.alive and foe._hp == 1, "Another element does not")
	foe.take_hit(9)
	waves._deploy(here + Vector3(4, 0, 0), false, true)
	foe = waves._swarm.back()
	check(foe.element in ["火", "木"] and foe._hp == 6, "炎 and 森 are the elites")
	app.forge._defeats = 4
	foe.take_hit(9)
	check(app.forge._drops.get_child_count() > 0, "A drop")

	# Standing still is shelled, walking on is not.
	var hurt := [0]
	waves.player_hit.connect(func(amount: int) -> void: hurt[0] += amount)
	await wait(2)
	siege.barrage._held = siege.barrage.PATIENCE
	await wait(3)
	check(siege.barrage._mark.visible, "The place is marked")
	app.pilot.global_position += Vector3(-3, 0, 0)
	await wait(90)
	check(hurt[0] == 0 and siege.barrage._held < 2.0, "Leaving the circle avoids the shell")
	siege.barrage._held = siege.barrage.PATIENCE
	await wait(80)
	check(hurt[0] == 1, "Staying does not")

	check(siege.giant == null, "No giant before round 3")
	siege.track.xp = 0
	app.run.elapsed = 130.0
	app.run.held = 2
	await wait(2)
	var giant: Node3D = siege.giant
	check(giant != null and giant.alive and giant.quarry == siege.keep, "The giant heads for the core")
	check(giant.global_position.distance_to(app.pilot.global_position) > 8.0, "and enters away from the player")
	# Beside its centre, where a normal enemy would not be hit.
	var before: int = giant.hp
	var at: Vector3 = giant.global_position
	app.weapon.shoot(at + Vector3(1.2, 0, 8), Vector3.FORWARD)
	check(giant.hp == before - app.weapon.damage, "It is as wide as it looks")
	giant.global_position = Vector3(0, 0, -3)
	app.pilot.global_position = Vector3(9, 0, 9)
	var core: int = siege.keep.hp
	for i in 420:
		app.run.hp = 5
		await physics_frame
		if siege.keep.hp < core:
			break
	check(siege.keep.hp == core - siege.GIANT_STRIKE, "Its strike hits the core")
	siege.edict.charges = 1
	app.pilot.global_position = giant.global_position + Vector3(4, 0, 0)
	before = giant.hp
	key(KEY_G)
	await wait(50)
	check(giant.hp == before - siege.edict.GIANT_DAMAGE, "The edict wounds it")
	var kills: int = app.run.kills
	siege.track.level = 1
	siege.track.xp = 0
	giant.take_hit(99)
	check(app.run.kills == kills + 1, "It counts as a kill")
	check(siege.track.xp == siege.GIANT_WORTH + 1 or siege.track.pending > 0, "and is worth several others")
	print("FOES ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
