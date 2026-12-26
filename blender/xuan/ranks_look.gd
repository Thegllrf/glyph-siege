extends SceneTree
# The army on the real board: twelve in two rows, then ninety, from both cameras, at round 1 and at round 8.
# godot --path game --fixed-fps 60 --resolution 1600x900 -s <repo>/blender/xuan/ranks_look.gd -- <folder> [quick]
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
	var hero: Vector3 = app.pilot.global_position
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
