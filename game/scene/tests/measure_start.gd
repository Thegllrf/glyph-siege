extends SceneTree
## How long a start takes on a battlefield: the title until it stands, then the siege until its fourth picture.
## Needs a window. A fresh HOME gives the time without cached shaders, as after an installation:
## HOME=$(mktemp -d) godot --path game --resolution 1600x900 -s res://scene/tests/measure_start.gd -- field=1

const Options := preload("res://setup/options.gd")


func _initialize() -> void:
	_run.call_deferred()


func _pictures(count: int) -> void:
	for i in count:
		await process_frame
		await RenderingServer.frame_post_draw


func _run() -> void:
	var field := 0
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("field="):
			field = int(arg.get_slice("=", 1))
	Options.load_once()
	Options.tier = field
	var since := Time.get_ticks_msec()
	var app: Node = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	await _pictures(4)
	var title := Time.get_ticks_msec() - since
	await _pictures(60)
	since = Time.get_ticks_msec()
	app.start(app.SIEGE)
	await _pictures(4)
	print("START field %d: title %d ms, siege %d ms" % [field, title, Time.get_ticks_msec() - since])
	quit()
