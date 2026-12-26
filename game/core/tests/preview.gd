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
		app.run.hp = app.run.max_hp # The mech stands still and has to live for the pictures.
		app.siege.keep.repair(99)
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
	for glyph: String in ["馬","炮","象","車"]:
		while Time.get_ticks_msec()-app.menu.shown_at <= 300: # The title ignores clicks at first.
			await process_frame
		_click(app.menu.get_node(glyph).get_global_rect().get_center())
		if app.selected!=glyph:
			push_error("Cannot select "+glyph)
			quit(1)
			return
		await _shot("01-"+glyph)
	_click(app.menu.get_node("long").get_global_rect().get_center())
	if app.duration!=app.SIEGE:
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
	await _shot("02-overview")
	app._close_shop()
	held = true
	app._action("pause")
	await _shot("03-paused")
	held = false
	app._action("resume")
	app.siege.bag.add("type")
	app.rack.swap("馬")
	await _play(30)
	await _shot("03-swap")
	app.siege.track.gain(60)
	app.run._physics_process(99)
	await _shot("04-level")
	while app.siege.step == app.siege.Step.LEVEL:
		app.siege._learn(1)
	app.forge.stock.assign([9, 6, 8, 4, 7])
	app.siege._show()
	await _settle(30)
	await _shot("04-shop")
	for i in 5:
		app.siege._sell(i, true)
	app.siege._buy(0)
	app.siege._buy(2)
	app.siege._lock(1)
	await _settle(30)
	await _shot("04-shop-bought")
	app.siege.leave()
	app.pilot.switch_view()
	await _play(700)
	await _shot("05-round2")
	app.siege.release()
	await _play(40)
	await _shot("05-edict")
	for number in [4, 5, 8]:
		while app.run.held < number - 1:
			_skip()
		await _play(900)
		await _shot("06-round%d" % number)
		if number == 5:
			app.pilot.switch_view()
			await _play(60)
			await _shot("06-giant-low")
			app.pilot.switch_view()
			if is_instance_valid(app.siege.giant):
				app.siege.giant.take_hit(9999)
			await _play(50)
			await _shot("06-giant-fall")
	while app.run.held < 9:
		_skip()
	await _play(900)
	await _shot("07-boss")
	app.pilot.switch_view()
	await _play(200)
	await _shot("07-boss-low")
	app.siege.giant.take_hit(9999)
	await _play(60)
	await _shot("07-boss-fall")
	await _settle(200)
	await _shot("08-won")
	quit()

func _settle(frames: int) -> void:
	for i in frames:
		await process_frame

## Ends the round and leaves its break with one purchase.
func _skip() -> void:
	app.run._physics_process(99)
	while app.siege.step == 1:
		app.siege._learn(0)
	app.forge.credit(400)
	for i in 4:
		app.siege._buy(i)
	app.siege.leave()
