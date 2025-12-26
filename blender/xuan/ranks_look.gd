extends SceneTree
# The army on the real board under the real light: twelve in a row, then ninety, then the low camera.
# godot --path game --fixed-fps 60 --resolution 1600x900 -s ../blender/xuan/ranks_look.gd -- <folder> [old]
const Factory := preload("res://glyph/factory.gd")
const ROWS := ["尸", "刀", "金", "木", "水", "火", "土", "口", "甲", "死", "炎", "森"]
var folder: String
var app
var old := false
var ranks

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	old = "old" in args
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
	if not old:
		var body: MeshInstance3D = unit.get_node("Chassis/Armor")
		body.mesh = ranks.mesh(text, Factory.HEIGHT[text])
		body.transform = Transform3D.IDENTITY
	unit.position = at
	app.arena.add_child(unit)

func _run() -> void:
	seed(411)
	if not old:
		ranks = load("res://glyph/ranks.gd")
		for text: String in ranks.PAINT:
			var since := Time.get_ticks_usec()
			var made: ArrayMesh = ranks.mesh(text, Factory.HEIGHT[text])
			print(text, " ", made.surface_get_array_len(0) / 3, " triangles, ", (Time.get_ticks_usec() - since) / 1000.0, " ms, ", made.get_aabb().size)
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
	for i in ROWS.size():
		_unit(ROWS[i], Vector3(-8.6 + 2.0 * (i % 6), 0, 5.6 + 2.8 * (i / 6)))
	await _pass(40)
	await _shot("few")
	for i in 78:
		_unit("尸" if i % 2 else ROWS[i * 5 / 2 % 7], Vector3(-10.5 + 1.65 * (i % 13), 0, -8.0 + 2.1 * (i / 13) + 0.5 * (i % 2)))
	await _pass(30)
	await _shot("crowd")
	app.pilot.switch_view()
	await _pass(80)
	await _shot("low")
	for hour in [4, 10]:
		app.arena.evening.set_hour(hour, 0)
		await _pass(20)
		await _shot("low_%d" % hour)
	app.pilot.switch_view()
	await _pass(80)
	await _shot("crowd_10")
	quit()
