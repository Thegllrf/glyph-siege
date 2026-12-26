extends SceneTree
# Visual smoke run with real menu clicks, the HUD, a paused choice and both camera modes.
# Supply an empty directory after --. Never overwrite an existing capture.
var folder: String
var app: Node
var held := false

func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_review.call_deferred()

func _shot(label: String) -> void:
	for i in 4:
		if app:
			_wake()
		await RenderingServer.frame_post_draw
	var path := folder.path_join(label+".png")
	if not FileAccess.file_exists(path):
		print(label, " capture ",root.get_texture().get_image().save_png(path))

# The game pauses when its window loses the focus. The pictures should not depend on that.
func _play(frames: int) -> void:
	for i in frames:
		_wake()
		await physics_frame

func _wake() -> void:
	if app.mode == app.Mode.PAUSED and not held:
		app._action("resume")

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
	app = preload("res://core/main.tscn").instantiate()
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
	await _play(19)
	await _shot("02-battle")
	app.pilot.switch_view()
	await _play(36)
	await _shot("02-overhead")
	app.pilot.switch_view()
	await _play(45)
	app.forge.tune(3)
	await _play(380)
	await _shot("02-fire")
	app._open_shop()
	await _shot("02-shop")
	app._close_shop()
	held = true
	app._action("pause")
	await _shot("03-paused")
	held = false
	app._action("resume")
	app.siege.track.gain(60)
	await process_frame
	await _shot("04-level")
	app.siege._choose(1)
	app.rack.swap("馬")
	await _play(30)
	await _shot("04-swap")
	app.run._physics_process(45)
	await _play(22)
	await _shot("04-evolved")
	app.run._physics_process(15)
	await _shot("05-trade")
	app.siege.advance()
	await _shot("05-upgrade")
	app.siege._choose(1)
	await _shot("05-deploy")
	app.siege._choose(1)
	await _play(400)
	await _shot("06-round2")
	app.siege.release()
	await _play(40)
	await _shot("06-edict")
	app.run._physics_process(60)
	for i in 3:
		app.siege.advance()
	await _play(120)
	app.run._physics_process(8.5)
	await _play(420)
	await _shot("06-giant")
	app.pilot.switch_view()
	await _play(180)
	await _shot("06-giant-low")
	app.siege.giant.take_hit(99)
	await _play(50)
	await _shot("06-giant-fall")
	app.run._physics_process(60)
	await process_frame
	await _shot("07-won")
	quit()
