extends SceneTree
# The real game: title, low and high camera, standing, moving, firing, empowered.
# godot --path game --resolution 1600x900 -s ../blender/xuan/shots.gd -- <folder> [車|馬|炮]
# The window must stay visible: macOS draws nothing for a covered one.
var folder: String
var app

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_run.call_deferred()

func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label)

func _pass(frames: int, until := Callable()) -> void:
	for i in frames:
		await physics_frame
		if paused:
			app._action("resume")
		if until.is_valid() and until.call():
			return

func _hold(action: String, on: bool) -> void:
	if on: Input.action_press(action)
	else: Input.action_release(action)

func _run() -> void:
	seed(411)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	for i in 40:
		await process_frame
	if OS.get_cmdline_user_args().size() > 1:
		app._select_chassis(OS.get_cmdline_user_args()[1])
		for i in 20:
			await process_frame
	await _shot("title")
	app.start(app.SIEGE)
	await _pass(100)
	await _shot("high_calm")
	_hold("move_right", true)
	await _pass(24)
	await _shot("high_right")
	_hold("move_right", false)
	_hold("move_up", true)
	await _pass(22)
	await _shot("high_up")
	_hold("move_up", false)
	await _pass(200, func(): return app.chassis.drive.kick > 0.8)
	await _shot("high_fire")
	app.pilot.switch_view()
	await _pass(110)
	await _shot("low_calm")
	_hold("move_left", true)
	await _pass(24)
	await _shot("low_left")
	_hold("move_left", false)
	app.chassis.empower()
	await _pass(90)
	await _shot("low_open")
	app.pilot.switch_view()
	await _pass(80)
	await _shot("high_open")
	quit()
