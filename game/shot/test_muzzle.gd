extends SceneTree
## godot --headless --fixed-fps 60 --path game --script res://shot/test_muzzle.gd
## The real game, driving in circles with targets on all sides: every flash burns at the muzzle, and the
## gun looks along the shot as long as it burns.

const HAND := 0.10
const SPREAD := 0.21 # Of the four barrels of 馬.

var failures := 0


class Target extends Node3D:
	var rest := 0

	func take_hit(_amount: int) -> void:
		rest = 14 # Frames out of the game, so that the next target is on another side.
		remove_from_group(&"mobs")


class Record extends "res://fx/stage.gd":
	var flashes: Array[Array] = []

	func flare(role: int, at: Vector3, half: float, life: float, aim: Vector3, power := 0.0, delay := 0.0, side := 0.0) -> void:
		if role <= MUZZLE_SHELL:
			flashes.append([now + delay, now + delay + life, at])
		super(role, at, half, life, aim, power, delay, side)


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _test() -> void:
	for glyph in ["馬", "炮"]:
		await _drive(glyph)
	print("Muzzle checks complete. Failures: ", failures)
	quit(1 if failures else 0)


func _drive(glyph: String) -> void:
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	await process_frame
	app._select_chassis(glyph)
	app.start(app.SIEGE)
	var stage := Record.new()
	app.arena.add_child(stage)
	app.arena.move_child(stage, 0) # The first stage in the tree gets the shots.
	var targets: Array[Target] = []
	for i in 8:
		targets.append(Target.new())
		app.arena.add_child(targets[i])
	var aims := [Vector3.ZERO]
	app.pilot.fire.connect(func(_from: Vector3, way: Vector3) -> void: aims.append(way))
	var gap := 0.0
	var astray := 0.0
	var seen := 0
	for frame in 240:
		app.run.hp = app.run.max_hp
		var turn := frame * TAU / 100.0
		app.pilot.global_position = Vector3(sin(turn), 0, cos(turn)) * 1.9 # 7.2 metres a second.
		for mob in get_nodes_in_group(&"mobs"):
			if not mob is Target:
				mob.remove_from_group(&"mobs")
		for i in 8:
			var side := i * TAU / 8.0
			targets[i].global_position = app.pilot.global_position + Vector3(sin(side), 0, cos(side)) * (5.0 + 0.1 * (i * 3 % 8))
			targets[i].rest -= 1
			if targets[i].rest == 0 or frame == 0:
				targets[i].add_to_group(&"mobs")
		await process_frame
		var gun: Node3D = app.chassis.drive.rails[app.chassis.swinging]
		var mouth: Vector3 = app.chassis.muzzle()
		for flash in stage.flashes:
			if stage.now >= flash[0] and stage.now <= flash[1]:
				seen += 1
				gap = maxf(gap, mouth.distance_to(stage.mouth + flash[2]))
				var barrel := (mouth - gun.global_position) * Vector3(1, 0, 1)
				astray = maxf(astray, rad_to_deg(barrel.angle_to(aims[-1])))
	_check(seen > 40, "%s: only %d flashes seen" % [glyph, seen])
	_check(gap < (SPREAD if glyph == "馬" else HAND), "%s: a flash is %.2f m from the muzzle" % [glyph, gap])
	_check(astray < 2.0, "%s: the gun looks %.1f degrees past the shot" % [glyph, astray])
	print("%s: %d shots, gap %.2f m, %.1f degrees" % [glyph, aims.size() - 1, gap, astray])
	app.queue_free()
	await process_frame
