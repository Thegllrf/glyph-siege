extends SceneTree
## Pictures of the 砲 in the running game, from both cameras. Needs a window.
## godot --path game --script res://gunner/preview.gd -- <empty folder>

const Gunner := preload("res://gunner/gunner.gd")
var folder: String
var app: Node
var guns: Array[Gunner] = []


func _initialize() -> void:
	folder = OS.get_cmdline_user_args()[0]
	_review.call_deferred()


func _shot(label: String) -> void:
	_wake()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print(label, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))


func _wake() -> void:
	if app.mode == app.Mode.PAUSED:
		app._action("resume")
	app.run.hp = 5


func _play(frames: int) -> void:
	for i in frames:
		_wake()
		await physics_frame
		for gun in guns:
			gun.advance(1.0 / 60.0, app.pilot.global_position)


func _until(gun: Gunner, age: float) -> void:
	for i in 900:
		if gun._flight >= age:
			return
		await _play(1)


func _gun(at: Vector3) -> Gunner:
	var gun := Gunner.new()
	app.arena.add_child(gun)
	gun.position = at
	gun.deploy(1.8, 99)
	app.pilot.register_foe(gun)
	guns.append(gun)
	return gun


func _review() -> void:
	seed(7)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(180)
	app.pilot.fire_interval = 1e6
	app.pilot._cooldown = 1e6
	# Only the guns, first against a player who stands still.
	app.waves.halt()
	app.waves.set_physics_process(false)
	app.pilot.position = Vector3(0, 0, 6)
	var gun := _gun(Vector3(-2.5, 0, -5.5))
	_gun(Vector3(4, 0, -5))
	_gun(Vector3(9, 0, 0))
	for view: String in ["high", "low"]:
		if app.pilot.wide == (view == "low"):
			app.pilot.switch_view()
		await _until(gun, -1.0)
		await _play(60)
		await _shot(view + "-1-dug")
		await _until(gun, 0.05)
		await _shot(view + "-2-fire")
		await _play(6)
		app.pilot.position += Vector3(3.2, 0, 0.8)
		await _until(gun, 0.62)
		await _shot(view + "-3-air")
		await _until(gun, 1.05)
		await _shot(view + "-4-close")
		await _until(gun, 1.27)
		await _shot(view + "-5-hit")
	# Ten guns in the full swarm.
	app.waves.set_physics_process(true)
	for i in 7:
		_gun(Vector3(-12 + i * 4, 0, -9 + 3 * (i % 2)))
	for i in 420:
		app.pilot.position = Vector3(4.0 * sin(i * 0.03), 0, 5.0 + 3.0 * cos(i * 0.03))
		await _play(1)
		if i == 330:
			await _shot("low-6-swarm")
			app.pilot.switch_view()
	await _shot("high-6-swarm")
	quit()
