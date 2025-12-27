extends SceneTree
## Pictures of the title with a siege that waits, of the question and the pause. Needs a window. Nothing of the player is touched.
## godot --path game --position 30,40 --resolution 1280x720 -s res://last/preview_last.gd -- <folder>
## For a phone: --resolution 1170x540, and "phone" after the folder.
const Last := preload("res://last/last.gd")
const Options := preload("res://setup/options.gd")
const Touch := preload("res://touch/touch.gd")

var app: Node
var phone := false


func _initialize() -> void:
	_run.call_deferred()


func _shot(label: String) -> void:
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(("phone-" if phone else "") + label + ".png"))


func _open() -> void:
	paused = false
	if app:
		app.queue_free()
		await process_frame
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	if phone:
		app.add_child(Touch.new())


func _run() -> void:
	phone = "phone" in OS.get_cmdline_user_args()
	Touch.on = phone
	var temp := DirAccess.create_temp("last")
	Last.Slot.folder = temp.get_current_dir()
	Options.load_once()
	Options.best = {"車": [10, 2], "馬": [7, 0], "炮": [8, 0], "象": [0, 0]}
	Options.tier = 2
	await _open()
	app._select_chassis("炮")
	app.start(480)
	for i in 7:
		app.run.elapsed = app.run.Schedule.ends(app.run.held + 1) - 0.05
		await create_timer(0.3).timeout
		while app.siege.step == app.siege.Step.LEVEL:
			app.siege._learn(0)
		app._close_shop()
	app.run.elapsed = app.run.Schedule.ends(8) - 0.05
	await create_timer(0.3).timeout
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(0)
	app._action("pause")
	await _shot("pause")
	Options.tier = 0
	app.selected = "車"
	paused = false
	change_scene_to_file("res://zaozi/zaozi.tscn")
	await create_timer(0.5).timeout
	current_scene.game.number = 3
	current_scene.game.wins = 2
	current_scene._keep()
	current_scene.ask.show()
	await _shot("zaozi-ask")
	app = current_scene
	await _open()
	await _shot("title")
	app._fresh()
	await _shot("ask")
	app.get_node("Ask")._answer("last")
	await _shot("shop")
	for name in temp.get_files():
		temp.remove(name)
	quit()
