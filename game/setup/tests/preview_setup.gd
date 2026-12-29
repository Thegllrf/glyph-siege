extends SceneTree
## Pictures of the title, the settings page and the pause menu:
## godot --path game --resolution 1280x720 -s res://setup/tests/preview_setup.gd -- <folder>
const Options := preload("res://setup/options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _shot(label: String) -> void:
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var window := DisplayServer.window_get_size()
	if picture.get_size() != window:
		picture.resize(window.x, window.y, Image.INTERPOLATE_BILINEAR)
	picture.save_png(OS.get_cmdline_user_args()[0].path_join("%s-%d.png" % [label, window.y]))


func _run() -> void:
	Options.load_once()
	Options.best = {"車": [7, 0], "馬": [10, 2], "炮": [0, 0]}
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	await _shot("1-title")
	app.menu.setup.open()
	await _shot("2-setup")
	Options.values = {"music": 60, "sound": 0, "quality": 2, "full": 0, "shake": 0, "numbers": 1, "aim": 0, "tongue": -1}
	app.menu.setup._row = 2
	app.menu.setup.queue_redraw()
	await _shot("3-setup")
	app.menu.setup.hide()
	app.start(app.SIEGE)
	await create_timer(1.0).timeout
	app._action("resume")
	app._action("pause")
	await _shot("4-pause")
	app._action("resume")
	app.run.hurt(99)
	await _shot("5-report")
	quit()
