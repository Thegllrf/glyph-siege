extends SceneTree
## Aiming by hand with every mech in both views, the settings page and the title.
## godot --position 40,40 --path game --fixed-fps 60 -s res://aim/preview_aim.gd -- <empty folder> [車 馬 炮 象]
const Aim := preload("res://aim/aim.gd")
const Options := preload("res://setup/options.gd")

var folder: String
var app: Node


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_review.call_deferred()


func _wake() -> void:
	if app.mode == app.Mode.PAUSED: # The window lost the focus.
		app._action("resume")


func _shot(label: String) -> void:
	for i in 2:
		await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))


func _point(at: Vector2, pressed := true) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	root.push_input(move, true)
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event, true)


func _play(frames: int, at := Vector2.INF) -> void:
	for i in frames:
		_wake()
		app.run.hp = app.run.max_hp
		app.siege.keep.repair(99)
		if at.is_finite():
			_point(at)
		await physics_frame


func _review() -> void:
	var mechs := OS.get_cmdline_user_args().slice(1)
	for glyph: String in mechs if mechs else ["車", "馬", "炮", "象"]:
		seed(7)
		Options.load_once()
		Options.values.aim = 1
		app = load("res://core/main.tscn").instantiate()
		root.add_child(app)
		current_scene = app
		app.sfx.muted = true
		if glyph == "車":
			await _shot("title")
			app.menu.setup.open()
			app.menu.setup._row = 6
			await _shot("settings")
			app.menu.setup.hide()
		app._select_chassis(glyph)
		app.start(app.SIEGE)
		while app.run.held < 2:
			app.run._physics_process(99)
			while app.siege.step == 1:
				app.siege._learn(0)
			app.siege.leave()
		app.pilot.global_position = Vector3(-3, 0, 4)
		await _play(560, Vector2(1100, 300))
		for view: String in ["high", "low"]:
			if view == "low":
				app.pilot.switch_view()
				await _play(50, Vector2(1200, 420))
			for spot: Vector2 in [Vector2(1130, 330), Vector2(420, 480), Vector2(900, 800)]:
				await _play(28, spot)
				await _shot("%s-%s-%d" % [glyph, view, spot.x])
		app.queue_free()
		await process_frame
		paused = false
	quit()
