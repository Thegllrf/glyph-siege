extends SceneTree
# A real fight with the new machines: main scene, real director, real HUD.
# godot --path game --fixed-fps 60 --resolution 1920x1080 -s ../blender/art2-c/battle.gd -- <folder> [low]
var folder: String
var app

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _pass(frames: int) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")
		app.run.hp = 8

func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

func _run() -> void:
	seed(77)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS # Otherwise the game draws 1600 x 900.
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 30:
		await process_frame
	app._select_chassis("車")
	app.start(app.SIEGE)
	await _pass(30)
	app.arena.mood(5, 0.0)
	var waves = app.waves
	for ring in 3:
		for i in 18:
			var angle := TAU * i / 18.0 + ring * 0.2
			waves._enlist("尸", app.pilot.global_position + Vector3(cos(angle), 0, sin(angle)) * (7.0 + ring * 2.2), false)
	if "boss" in OS.get_cmdline_user_args():
		app.run.held = 4 # The fifth round brings 死.
		app.siege._send_giant()
		app.pilot.global_position = Vector3(4, app.pilot.global_position.y, 2)
	if "low" in OS.get_cmdline_user_args():
		app.pilot.switch_view()
	for i in 7:
		await _pass(28)
		await _shot("battle%d" % i)
	quit()
