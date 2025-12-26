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
	app.pilot.position = Vector3(0, 0, 6)
	var gun := _gun(Vector3(-2.5, 0, -5.5))
	_gun(Vector3(4, 0, -5))
	_gun(Vector3(9, 0, 0))
	await _play(70)
	await _shot("1-low-dug")
	for step in [[0.05, "2-low-fire"], [0.55, "3-low-air"], [1.05, "4-low-close"], [1.25, "5-low-hit"]]:
		await _until(gun, step[0])
		await _shot(step[1])
	app.pilot.switch_view()
	await _play(60)
	await _shot("6-high-dug")
	for step in [[0.05, "7-high-fire"], [0.55, "8-high-air"], [1.05, "9-high-close"], [1.25, "10-high-hit"]]:
		await _until(gun, step[0])
		await _shot(step[1])
	quit()
