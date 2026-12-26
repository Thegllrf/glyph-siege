extends SceneTree
## godot --headless --path game --fixed-fps 60 --script res://specials/test_peck.gd
## 鸡 lands on the player: the view changes once, F waits, and a new run knows nothing of it.

const Rare := preload("res://specials/rare.gd")
var app: Node
var bird: Rare
var failures := 0


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error(what)


func _key(code: Key) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame


# Nobody else is there, and the player holds his fire.
func _clear() -> void:
	app = current_scene
	app.waves.set_physics_process(false)
	app.pilot.reach = func() -> float: return 0.0
	app.pilot.global_position = Vector3(-4, 0, 6)
	app.run.invulnerable = 0.0
	for mob: Node in get_nodes_in_group("mobs"):
		mob.free()


# 鸡 stands three steps away; it lands for the first time after 1.07 seconds.
func _hop(dodge: bool) -> void:
	bird = Rare.new()
	app.waves.add_child(bird)
	bird.global_position = app.pilot.global_position + Vector3(3, 0, 0)
	bird.contact.connect(app.waves._on_contact)
	app.waves.rare_arrived.emit(bird, "雨", 1)
	bird.deploy("雨", app.pilot)
	bird._enter_form("鸡")
	await _wait(0.6)
	if dodge:
		app.pilot.global_position += Vector3(-4, 0, 0)
	await _wait(0.55)


# As if it landed on the player right now.
func _strike() -> void:
	app.run.invulnerable = 0.0
	bird.pecking = true
	app.run.hurt(1)
	bird.pecking = false


func _straight(what: String) -> void:
	var lens: Camera3D = app.pilot.get_node("Camera")
	_check(lens.global_basis.x.is_equal_approx(Vector3.RIGHT) and lens.global_basis.z.z > 0.0, "Direction keys keep their meaning: " + what)


func _test() -> void:
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	seed(9)
	app.sfx.muted = true
	app.start(app.SIEGE)
	_clear()
	_check(app.pilot.wide, "A round starts with the high view")
	_straight("high")
	await _hop(true)
	_check(app.pilot.wide and app.run.hp == app.run.max_hp and not app.peck.holds(), "A miss changes nothing")
	bird.retire()
	bird.free()

	_clear()
	var before: int = app.run.hp
	await _hop(false)
	_check(app.run.hp == before - 1, "The landing takes one point")
	_check(not app.pilot.wide and app.peck.holds(), "The landing changes the view")
	_check("啄晕" in app.run.notice, "A message says so")
	_check(app.overhead, "The view that the player chose is kept")
	bird.set_physics_process(false)
	await _wait(0.2)
	_check(app.pilot._blend < 0.03, "The view swings in a quarter of a second")
	_straight("low")
	_key(KEY_F)
	_check(not app.pilot.wide, "F waits")
	_key(KEY_ESCAPE)
	var left: float = app.peck._lock
	await _wait(0.5)
	_key(KEY_F)
	_check(paused and app.peck._lock == left and not app.pilot.wide, "The time stands still in a pause")
	_key(KEY_ESCAPE)
	await _wait(2.4)
	_key(KEY_F)
	_check(app.peck.holds() and not app.pilot.wide, "F still waits after two and a half seconds")
	await _wait(0.5)
	_check(not app.peck.holds() and is_equal_approx(app.pilot.haste, 7.4), "After three seconds F is free")
	_key(KEY_F)
	_check(app.pilot.wide and app.overhead, "F changes back")
	_strike()
	_check(app.pilot.wide, "No second change within five seconds")
	await _wait(2.0)
	app.run.shields = 1
	_strike()
	_check(app.pilot.wide, "A shield keeps the view")
	app.run.invulnerable = 0.0
	app.run.hurt(1)
	_check(app.pilot.wide, "Other enemies do not change the view")
	_strike()
	_check(not app.pilot.wide and app.peck.holds(), "After five seconds it can happen again")

	_key(KEY_ESCAPE)
	_key(KEY_R)
	for i in 6:
		await process_frame
	_clear()
	_check(app.pilot.wide and not app.peck.holds(), "A new run has the chosen view and no lock")
	_key(KEY_F)
	_check(not app.pilot.wide and not app.overhead, "F works at once")
	_key(KEY_F)
	await _hop(true)
	app.run.lives = 0
	app.run.hp = 1
	_strike()
	_check(app.run.finished and app.pilot.wide and not app.peck.holds(), "Nothing happens to a player who is beaten")

	app._reload(30)
	for i in 6:
		await process_frame
	_clear()
	_check(app.duration == 30 and app.pilot.wide, "The 30 seconds start with the high view")
	await _hop(false)
	_check(not app.pilot.wide and app.peck.holds(), "It works in the 30 seconds too")
	current_scene.free()
	for i in 3:
		await process_frame
	print("Peck checks complete. Failures: ", failures)
	quit(1 if failures else 0)
