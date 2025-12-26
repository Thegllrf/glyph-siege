extends SceneTree
# The army on the real board: twelve in two rows, then ninety, from both cameras, at round 1 and at round 8.
# "heavy": 弩 冲 砲, turned to four sides, then with a crowd of 60 around them.
# godot --path game --fixed-fps 60 --resolution 1600x900 -s <repo>/blender/xuan/ranks_look.gd -- <folder> [quick|heavy|giant|general|pawn]
const Factory := preload("res://glyph/factory.gd")
const ROWS := ["尸", "刀", "口", "甲", "死", "炎", "金", "木", "水", "火", "土", "森"]
var folder: String
var app

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		" triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _pass(frames: int) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")
		app.run.hp = 5

func _unit(text: String, at: Vector3) -> void:
	var unit := Factory.make(text)
	unit.position = at
	app.arena.add_child(unit)
	app.pilot.register_foe(unit)

## One that aims, one that has just shot and so on: `ticks` steps with the player as its prey.
func _heavy(path: String, at: Vector3, yaw := INF, ticks := 0) -> Node3D:
	var foe: Node3D = load(path).new()
	app.arena.add_child(foe)
	foe.position = at
	if "core" in foe:
		foe.core = app.siege.keep
	app.pilot.register_foe(foe)
	foe.deploy(1.0, 99)
	for i in ticks:
		foe.advance(1.0 / 60.0, app.pilot.global_position)
	if is_finite(yaw):
		foe.position = at
		for part in ["_rig", "_turret"]:
			if part in foe:
				foe.get(part).rotation.y = yaw
	return foe


func _both(label: String) -> void:
	await _pass(80)
	await _shot(label)
	app.pilot.switch_view()
	await _pass(80)
	await _shot(label + "_low")
	app.pilot.switch_view()


func _show_heavy(hero: Vector3) -> void:
	const PATHS := ["res://foes/crossbow.gd", "res://foes/ram.gd", "res://gunner/gunner.gd"]
	var shown: Array[Node3D] = []
	for i in 12:
		shown.append(_heavy(PATHS[i % 3], hero + Vector3((1.8 if i % 6 > 2 else -1.8) + 2.8 * (i % 6 - 2.5), 0, -4.6 + 4.8 * (i / 6)), [0.0, PI / 2, -PI / 4, PI][i / 3], 10))
	await _both("heavy")
	for i in 90: # Now they live: they walk, aim and shoot at the player.
		await _pass(1)
		for foe in shown:
			foe.advance(1.0 / 60.0, app.siege.keep.global_position if foe.quarry else app.pilot.global_position, app.pilot.global_position)
	await _shot("walk")
	app.pilot.switch_view()
	for i in 90:
		await _pass(1)
		for foe in shown:
			foe.advance(1.0 / 60.0, app.pilot.global_position)
	await _shot("walk_low")
	app.pilot.switch_view()
	for foe in shown:
		foe.queue_free()
	for i in 60:
		_unit("尸" if i % 2 else ROWS[[1, 6, 7, 8, 9, 10][i / 2 % 6]], Vector3(-10.5 + 2.1 * (i % 10) + 0.6 * (i / 10 % 2), 0, -9.0 + 2.6 * (i / 10)))
	for i in 9:
		_heavy(PATHS[i % 3], Vector3(-8.5 + 2.2 * i, 0, -7.6 + 5.2 * (i % 3) + (0.6 if i > 4 else 0.0)), INF, 60)
	await _both("mixed")
	app.arena.evening.set_hour(8, 0)
	await _both("mixed_8")


func _run() -> void:
	seed(411)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 10:
		await process_frame
	app.start(app.SIEGE)
	await _pass(20)
	app.waves.process_mode = Node.PROCESS_MODE_DISABLED
	for mob in get_nodes_in_group("mobs"):
		mob.queue_free()
	if "pawn" in OS.get_cmdline_user_args():
		await _show_pawns()
		quit()
		return
	for lord in ["giant", "general"]:
		if lord in OS.get_cmdline_user_args():
			await _show_lord({"giant": "res://giant/giant.gd", "general": "res://boss/general.gd"}[lord], {"giant": 4, "general": 9}[lord])
			quit()
			return
	var hero: Vector3 = app.pilot.global_position
	if "heavy" in OS.get_cmdline_user_args():
		await _show_heavy(hero)
		quit()
		return
	for i in ROWS.size():
		_unit(ROWS[i], hero + Vector3((1.6 if i % 6 > 2 else -1.6) + 2.6 * (i % 6 - 2.5), 0, -3.6 + 4.0 * (i / 6)))
	await _pass(80)
	await _shot("few")
	app.pilot.switch_view()
	await _pass(80)
	await _shot("few_low")
	if "quick" in OS.get_cmdline_user_args():
		quit()
		return
	for i in 78:
		_unit("尸" if i % 2 else ROWS[[1, 6, 7, 8, 9, 10][i / 2 % 6]], Vector3(-10.5 + 1.65 * (i % 13), 0, -8.0 + 2.1 * (i / 13) + 0.5 * (i % 2)))
	await _pass(30)
	await _shot("crowd_low")
	app.arena.evening.set_hour(8, 0)
	await _pass(20)
	await _shot("crowd_low_8")
	app.pilot.switch_view()
	await _pass(80)
	await _shot("crowd_8")
	quit()


## 死 or 將 with a crowd: walking, raising its arms, damaged, falling.
func _show_lord(path: String, hour: int) -> void:
	app.arena.evening.set_hour(hour, 0)
	for i in 30:
		_unit("尸" if i % 2 else ROWS[[6, 7, 8, 9, 10][i / 2 % 5]], Vector3(-10.5 + 1.9 * (i % 6), 0, -9.0 + 2.6 * (i / 6)))
	var lord: Node3D = load(path).new()
	app.arena.add_child(lord)
	lord.position = Vector3(4.6, 0, -4.2)
	app.pilot.register_foe(lord)
	if "pilot" in lord:
		lord.pilot = app.pilot
	lord.deploy(app.siege.keep)
	await _pass(110)
	await _shot("lord")
	app.pilot.switch_view()
	await _pass(90)
	await _shot("lord_low")
	for i in 600:
		await _pass(1)
		if lord._phase == lord.Phase.WARN and lord._remain < 0.45:
			break
	await _shot("lord_raise_low")
	app.pilot.switch_view()
	await _pass(20)
	for i in 600:
		await _pass(1)
		if lord._phase == lord.Phase.WARN and lord._remain < 0.45:
			break
	await _shot("lord_raise")
	lord.take_hit(int(lord.hp * 0.7))
	await _pass(70)
	await _shot("lord_torn")
	lord.take_hit(9999)
	await _pass(100)
	await _shot("lord_fall")


class Prey extends Node3D:
	var hp := 9999
	func take_hit(_amount: int) -> void:
		pass


## Four 卒 with a crowd: standing, in the moment of a shot, running.
func _show_pawns() -> void:
	var hero: Vector3 = app.pilot.global_position
	for i in 32:
		var way := Vector3.FORWARD.rotated(Vector3.UP, -PI * .62 + PI * 1.24 * (i % 16) / 15.0)
		var at := hero + way * (6.6 + 2.0 * (i / 16) + .5 * (i % 2))
		_unit("尸" if i % 2 else ROWS[[6, 7, 8, 9, 10][i / 2 % 5]], at)
		var prey := Prey.new()
		app.arena.add_child(prey)
		prey.position = at
		prey.add_to_group(&"mobs")
	for i in 4:
		app.siege._launch()
	await _pass(70)
	for view in ["", "_low"]:
		for wing in app.siege.wings:
			wing.guard = false
		await _pass(80)
		await _shot("stand" + view)
		for i in 90:
			await _pass(1)
			if app.siege.wings[0]._kick > .9:
				break
		await _shot("shoot" + view)
		for i in 26:
			for wing in app.siege.wings:
				wing._velocity.x += .5
			app.pilot.position.x += .12
			await _pass(1)
		await _shot("run" + view)
		app.pilot.position = hero
		app.pilot.switch_view()
