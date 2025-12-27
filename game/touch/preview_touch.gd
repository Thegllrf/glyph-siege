extends SceneTree
## Pictures of every page as a phone shows it. Needs a window:
## godot --path game --resolution 1688x780 -s res://touch/preview_touch.gd -- <folder>

const Touch := preload("res://touch/touch.gd")
var app: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(5)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.add_child(Touch.new())
	app.sfx.muted = true
	await _shot("1-title", 40)
	app.menu.setup.open()
	await _shot("2-settings")
	app.menu.setup.hide()
	app.start(480)
	await _shot("3-fight", 300)
	app.siege.bag.add("type")
	app._action("pause")
	await _shot("4-pause")
	app._action("resume")
	app._open_shop()
	await _shot("5-items")
	app._close_shop()
	app.siege.track.gain(60)
	app.forge.credit(400)
	for i in 5:
		app.forge.wheel.gain(i, [12, 3, 0, 5, 1][i])
	app.run.elapsed = app.run.Schedule.ends(1) - 0.05
	await _shot("6-levels", 40)
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	for i in 2:
		app.siege._buy(i)
	await _shot("7-shop")
	app._close_shop()
	await _shot("8-round", 100)
	app.run.hp = 0
	app.run._finish(false)
	await _shot("9-result", 260)
	quit()


func _shot(label: String, frames := 20) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))
