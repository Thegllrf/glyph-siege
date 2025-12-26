extends SceneTree
# Visual smoke run with real menu clicks, the HUD, a paused choice and both camera modes.
# Supply an empty directory after --. Never overwrite an existing capture.
var folder: String

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_review.call_deferred()

func _shot(label: String) -> void:
	for i in 4:
		await RenderingServer.frame_post_draw
	var path := folder.path_join(label+".png")
	if not FileAccess.file_exists(path):
		print(label, " capture ",root.get_texture().get_image().save_png(path))

func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion,true)
	for state in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = state
		root.push_input(event,true)

func _review() -> void:
	seed(411)
	var app = preload("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	print("Loaded title")
	app.sfx.muted = true
	await _shot("01-title")
	for i in [1,2,0]:
		_click(Vector2(196+196*i,355))
		var glyph: String = ["車","馬","炮"][i]
		if app.selected!=glyph:
			push_error("Cannot select "+glyph)
			quit(1)
			return
		await _shot("01-"+glyph)
	_click(Vector2(328,548))
	if app.duration!=180:
		push_error("Cannot activate long mode")
		quit(1)
		return
	for i in 19:
		await physics_frame
	await _shot("02-battle")
	app.pilot.switch_view()
	for i in 36:
		await physics_frame
	await _shot("02-overhead")
	app.pilot.switch_view()
	for i in 45:
		await physics_frame
	app.forge.tune(3)
	for i in 380:
		await physics_frame
	await _shot("02-fire")
	app._open_shop()
	await _shot("02-shop")
	app._close_shop()
	app._action("pause")
	await _shot("03-paused")
	app._action("resume")
	app.run._physics_process(45)
	for i in 22:
		await physics_frame
	await _shot("04-evolved")
	app.run._physics_process(15)
	await _shot("05-trade")
	app.siege.advance()
	await _shot("05-upgrade")
	app.siege._choose(1)
	await _shot("05-deploy")
	app.siege._choose(1)
	for i in 400:
		await physics_frame
	await _shot("06-round2")
	app.siege.release()
	for i in 40:
		await physics_frame
	await _shot("06-edict")
	app.run._physics_process(60)
	for i in 3:
		app.siege.advance()
	app.run._physics_process(60)
	await process_frame
	await _shot("07-won")
	quit()
