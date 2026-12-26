extends SceneTree
## Element enemies, the countering hit, shells, the giant and the general inside the real siege.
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

var app: Node

## One enemy of round 3 beside the player, and nothing else.
func foe_at(kind: String, place: Vector3) -> Node3D:
	app.waves._enlist(kind, place + Vector3(9, 0, 0), false)
	var foe: Node3D = app.waves._swarm.back()
	foe.global_position = place
	return foe

func _test() -> void:
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	await process_frame
	app.start(480)
	app.pilot.fire.disconnect(app._fire) # Only the shots of this test.
	var siege = app.siege
	var waves = app.waves
	# 金 leads and counters 木, 火 does not.
	waves.begin_round(3, 40.0)
	waves._next_beat = INF
	waves._crests.clear()
	siege.escort.stop()
	for mob in get_nodes_in_group("mobs"):
		mob.take_hit(99)
	var here: Vector3 = app.pilot.global_position
	app.forge.wheel.gain(0, 10)
	check(app.weapon.element == "金", "The weapon follows the leading element")
	var foe := foe_at("木", here + Vector3(4, 0, 0))
	check(foe.element == "木" and foe._hp == 2, "An element enemy in round 3")
	foe._hp = 5
	app.weapon.damage = 4.0 # At least 5 with the counter.
	app.weapon.shoot(here, Vector3.RIGHT)
	check(not foe.alive, "The countering element saves a hit")
	check(siege.pops._marks[0].visible, "and shows it")
	# In both views: a mark near the mech stands beside the character, others stay above the enemy.
	var lens: Camera3D = app.pilot._camera
	for blend in [0.0, 1.0]:
		app.pilot._blend = blend
		app.pilot._place_camera()
		var middle := lens.unproject_position(here + Vector3.UP * siege.pops.MIDDLE)
		var metre: float = lens.unproject_position(here + Vector3(1, siege.pops.MIDDLE, 0)).x - middle.x
		for side in [-1.0, 1.0]:
			for off in [Vector3(side * .4, 0, 1.6), Vector3(side * .4, 0, -1.6), Vector3(side * 1.5, 0, .2)]:
				var mark := lens.unproject_position(siege.pops._aside(here + off + Vector3.UP * 1.3))
				check(absf(mark.x - middle.x) > metre * 2.0 and signf(mark.x - middle.x) == side, "克 beside the character, %s" % off)
			var far := here + Vector3(side * 5, 1.3, 0)
			check(siege.pops._aside(far) == far, "and otherwise where it was")
	app.forge.wheel.sell(0, true)
	app.forge.wheel.gain(3, 10)
	check(app.weapon.element == "火", "Other tokens, another element")
	app.weapon.damage = 4.0
	foe = foe_at("木", here + Vector3(4, 0, 0))
	foe._hp = 5
	app.weapon.shoot(here, Vector3.RIGHT)
	check(foe.alive and foe._hp == 1, "Another element does not")
	foe.take_hit(9)
	foe = foe_at("炎", here + Vector3(4, 0, 0))
	check(foe.element == "火" and foe._hp == 5, "炎 is an elite of fire")
	app.forge._fallen[3] = 1.0
	foe.take_hit(9)
	check(app.forge._drops.get_child_count() > 0, "It drops its token")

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

	check(siege.giant == null, "No giant in the first rounds")
	siege.track.xp = 0
	app.run.held = siege.GIANT_ROUND - 1
	siege._guest_at = app.run.elapsed
	await wait(2)
	check(siege._guest == null, "The one in waiting was sent")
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
		app.run.hp = app.run.max_hp
		await physics_frame
		if siege.keep.hp < core:
			break
	check(siege.keep.hp == core - siege.GIANT_STRIKE, "Its strike hits the core")
	siege.edict.charges = 1
	app.pilot.global_position = giant.global_position + Vector3(4, 0, 0)
	before = giant.hp
	key(KEY_SPACE)
	await wait(50)
	check(giant.hp == before - siege.edict.GIANT_DAMAGE, "The edict wounds it")
	var kills: int = app.run.kills
	siege.track.level = 1
	siege.track.xp = 0
	giant.take_hit(9999)
	check(app.run.kills == kills + 1, "It counts as a kill")
	check(siege.track.xp == siege.GIANT_WORTH + 1 or siege.track.pending > 0, "and is worth several others")

	# The general: his orders bring units, a blow beside the core hurts only the mech, his end wins.
	app.run.held = siege.BOSS_ROUND - 1
	siege._guest_at = app.run.elapsed
	await wait(2)
	var boss: Node3D = siege.giant
	check(boss != null and boss.max_hp == siege.BOSS_HEALTH and boss.pilot == app.pilot, "The general comes in the last round")
	var units := get_nodes_in_group("mobs").size()
	boss.summon.emit(Vector3(10, 0, 10))
	await wait(2)
	check(get_nodes_in_group("mobs").size() == units + 1, "His order brings a unit")
	hurt[0] = 0
	core = siege.keep.hp
	boss.swept.emit()
	check(hurt[0] == 0 and siege.keep.hp == core, "A blow into the empty hurts nobody")
	boss.take_hit(99999)
	check(not app.run.finished, "His fall is shown first")
	# The last shell is still in the air: it must not turn the victory into a defeat.
	app.run.hp = 1
	app.run.lives = 0
	app.run.shields = 0
	app.run.invulnerable = 0.0
	await wait(20)
	app.run.hurt(1)
	siege.keep.hurt(99999)
	await wait(int(siege.FALL_SECONDS * 60) + 10)
	check(app.run.finished and app.run.won, "and wins the siege")
	print("FOES ", checks, " checks, ", failures, " failures")
	quit(1 if failures else 0)
