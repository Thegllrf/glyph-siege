extends SceneTree
## godot --headless --fixed-fps 60 --path game -s res://aim/test_aim.gd
const Aim := preload("res://aim/aim.gd")
const Options := preload("res://setup/options.gd")


class Target extends Node3D:
	var hits := 0

	func take_hit(_amount: int) -> void:
		hits += 1


var failures := 0
var shots: Array[Vector3] = []
var app: Node


func _initialize() -> void:
	_test.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)


func _test() -> void:
	_reading()
	_shells()
	await _playing()
	Aim.manual = false
	Aim.rest()
	print("Aim checks complete. Failures: ", failures)
	quit(1 if failures else 0)


## What the pilot does with the direction and the trigger.
func _reading() -> void:
	Aim.hand = Vector2(3, 4)
	Aim.trigger = true
	Aim.far = 5.0
	var pilot := preload("res://pilot/pilot.tscn").instantiate()
	root.add_child(pilot)
	pilot.set_physics_process(false)
	pilot.fire.connect(func(_from: Vector3, way: Vector3) -> void: shots.append(way))
	check(not Aim.trigger and Aim.hand == Vector2.ZERO and Aim.far == 0.0, "a new game begins at rest")
	check(not Aim.manual, "automatic is the default")
	Aim.hand = Vector2.RIGHT
	Aim.trigger = true
	pilot._target_and_fire(1.0)
	check(shots.is_empty(), "automatic aiming does not look at the hand")
	var foe := Node3D.new()
	foe.position = Vector3(0, 0, -5)
	root.add_child(foe)
	foe.add_to_group(&"mobs")
	pilot._target_and_fire(1.0)
	check(shots == [Vector3.FORWARD], "it takes the nearest")
	Aim.manual = true
	Aim.trigger = false
	pilot._target_and_fire(1.0)
	check(shots.size() == 1 and pilot._aim.visible, "no shot without the trigger, but the direction shows")
	Aim.trigger = true
	pilot._target_and_fire(0.01)
	check(shots.size() == 2 and shots[-1].is_equal_approx(Vector3.RIGHT), "at once, and where the hand points")
	Aim.hand = Vector2(0, 0.2)
	pilot._target_and_fire(0.1)
	check(shots.size() == 2, "the rate of fire holds")
	pilot._target_and_fire(0.27)
	check(shots.size() == 3 and shots[-1].is_equal_approx(Vector3.BACK), "the length of the hand does not count")
	Aim.hand = Vector2.ZERO
	pilot._target_and_fire(0.37)
	check(shots.size() == 4 and shots[-1].is_equal_approx(Vector3.BACK), "without a direction the last one stays")
	Aim.trigger = false
	for i in 5:
		pilot._target_and_fire(0.5)
	Aim.trigger = true
	pilot._target_and_fire(0.01)
	pilot._target_and_fire(0.01)
	check(shots.size() == 5, "a pause saves no shots up")
	pilot.free()
	foe.free()


func _target(at: Vector3, host: Node = root) -> Target:
	var foe := Target.new()
	host.add_child(foe)
	foe.global_position = at
	foe.add_to_group(&"mobs")
	return foe


func _hits(foes: Array) -> Array:
	return foes.map(func(foe: Target) -> int: return foe.hits)


## What the four weapons do with the hand.
func _shells() -> void:
	var weapon := preload("res://shot/weapon.tscn").instantiate()
	root.add_child(weapon)
	var foes := [_target(Vector3(4, 0, 0)), _target(Vector3(9, 0, 0)), _target(Vector3(10, 0, 2)), _target(Vector3(13, 0, 0))]
	weapon.configure("炮")
	Aim.manual = true
	Aim.far = 9.0
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(foes) == [0, 1, 1, 0], "the shell flies over the first and bursts where the pointer is")
	check(weapon.mark(Vector3.ZERO, Vector3.RIGHT).center == Vector3(9, 0, 0) and weapon.mark(Vector3.ZERO, Vector3.RIGHT).radius == 2.25, "and that is what the board shows")
	Aim.far = 99.0
	check(weapon.mark(Vector3.ZERO, Vector3.LEFT).center == Vector3(-16, 0, 0), "not beyond its range")
	Aim.far = 0.5
	check(weapon.mark(Vector3.ZERO, Vector3.RIGHT).center == Vector3(2.75, 0, 0), "not closer than it can explode")
	Aim.far = 16.0
	var moved: Dictionary = weapon.mark(Vector3.ZERO, Vector3.RIGHT)
	var inside: float = moved.radius - moved.center.distance_to(Vector3(13, 0, 0))
	check(moved.center.x < 16.0 and inside > 0.2 and inside < 0.4, "a shell that would hit nobody reaches just far enough for the enemy beside: %s, %.2f" % [moved, inside])
	Aim.far = 0.0
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(foes) == [1, 1, 1, 0], "without a distance it bursts at the first, as on a stick")
	Aim.manual = false
	Aim.far = 9.0
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(foes) == [2, 1, 1, 0], "automatic aiming does not look at the distance")
	Aim.manual = true
	var crowd: Array = range(8).map(func(i: int) -> Target: return _target(Vector3(9, 0, -0.2 * i)))
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(crowd).count(1) + foes[1].hits - 1 == 5, "as many as the automatic one: the first and four more")
	for foe: Node in foes + crowd:
		foe.free()
	for glyph: String in ["車", "馬"]:
		weapon.configure(glyph)
		var lane := [_target(Vector3(5, 0, 0)), _target(Vector3(9, 0, 0.5)), _target(Vector3(5, 0, 0.6))]
		weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
		check(_hits(lane) == ([1, 1, 0] if glyph == "車" else [1, 0, 0]), glyph + " hits along the lane")
		check(is_equal_approx(weapon.mark(Vector3.ZERO, Vector3.RIGHT).wide, 0.55), glyph + " shows its lane")
		var slip := func(degrees: float) -> Vector3: return Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(degrees))
		check(weapon.guide(Vector3.ZERO, slip.call(2.0)) == slip.call(2.0), glyph + ": who hits is not helped")
		check(weapon.guide(Vector3.ZERO, slip.call(8.0)).is_equal_approx(Vector3.RIGHT), glyph + ": a near miss turns to the enemy")
		check(weapon.guide(Vector3.ZERO, slip.call(80.0)) == slip.call(80.0), glyph + ": into the air")
		for foe: Node in lane:
			foe.free()
	weapon.configure("象")
	var ring := [_target(Vector3(4.3, 0, 0)), _target(Vector3(-1.9, 0, 0)), _target(Vector3(-2.1, 0, 0)), _target(Vector3(0.6, 0, 0))]
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(ring) == [1, 1, 0, 1], "象 stamps in front of itself")
	weapon._physics_process(1.0)
	check(ring[3].position.x > 0.6 and ring[1].position.x < -1.9, "and pushes nobody towards itself")
	Aim.manual = false
	weapon.shoot(Vector3.ZERO, Vector3.RIGHT)
	check(_hits(ring) == [1, 2, 1, 2], "automatic: around itself")
	for foe: Node in ring:
		foe.free()
	weapon.free()


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		root.push_input(event, true)


func _move(at: Vector2, device := 0) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.device = device
	root.push_input(event, true)


func _button(at: Vector2, pressed: bool, device := 0) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.device = device
	root.push_input(event, true)


func _steps(count: int) -> void:
	for i in count:
		await physics_frame


## Points at a place of the board and says how far off the mech understands it.
func _astray(goal: Vector3) -> float:
	return app.sight.place(app.pilot.get_node("Camera").unproject_position(goal)).distance_to(goal)


## The real game with a mouse.
func _playing() -> void:
	Options.load_once()
	Options.values.aim = 0
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	current_scene = app
	app.sfx.muted = true
	app.start(app.SIEGE)
	app.waves.set_physics_process(false)
	app.siege.barrage.set_physics_process(false)
	await _steps(2)
	for mob: Node in get_nodes_in_group(&"mobs"):
		mob.free()
	var sight: Control = app.sight
	var fired: Array[Vector3] = []
	app.pilot.fire.connect(func(_from: Vector3, way: Vector3) -> void: fired.append(way))
	_move(Vector2(1200, 300))
	_button(Vector2(1200, 300), true)
	await _steps(40)
	check(fired.is_empty() and not sight.visible, "in automatic aiming the mouse does nothing")
	_button(Vector2(1200, 300), false)

	_key(KEY_T)
	check(Aim.manual and Options.values.aim == 1 and "手动" in app.run.notice, "T changes to manual and says so")
	await _steps(30)
	check(fired.is_empty() and Aim.hand != Vector2.ZERO, "it aims but does not fire")
	for wide: bool in [true, false]:
		app.pilot.wide = wide
		await _steps(8) # In the middle of the swing.
		for goal: Vector3 in [Vector3(5, 0, -3), Vector3(-9, 0, 1), Vector3(0, 0, 5)]:
			check(_astray(goal) < 0.02, "the pointer means the place under it, %s, high %s" % [goal, wide])
		await _steps(50)
		for goal: Vector3 in [Vector3(5, 0, -3), Vector3(-9, 0, 1), Vector3(0, 0, 5)]:
			check(_astray(goal) < 0.02, "and after the swing, %s, high %s" % [goal, wide])
		var foe := _target(Vector3(4, 0, -4), app.arena)
		var lens: Camera3D = app.pilot.get_node("Camera")
		check(sight.place(lens.unproject_position(Vector3(4.2, 1.2, -4))) == Vector3(4, 0, -4) and sight.on_foe, "on the body of an enemy it means the enemy")
		var second := _target(Vector3(4.4, 0, -2.6), app.arena)
		check(sight.place(lens.unproject_position(Vector3(4.4, 0.4, -2.6))) == Vector3(4.4, 0, -2.6), "the one in front")
		foe.free()
		second.free()
	var sky: Vector3 = sight.place(Vector2(1300, 60)) - app.pilot.global_position
	check(sky.x > 0.0 and sky.z < -16.0, "above the horizon it still gives a direction")

	_button(Vector2(1200, 600), true)
	await _steps(30)
	var count := fired.size()
	check(count in [2, 3], "it fires while the button is held: %d" % count)
	var goal: Vector3 = (sight.place(Vector2(1200, 600)) - app.pilot.global_position).normalized()
	check(fired[-1].angle_to(goal) < 0.01, "at the pointer")
	_move(Vector2(300, 600))
	await _steps(1)
	await process_frame
	check(app.pilot.aimed().x < 0.0 and Aim.hand.x < 0.0, "a new direction counts in the next step")
	_button(Vector2(300, 600), false)
	await _steps(30)
	count = fired.size()
	await _steps(30)
	check(fired.size() == count, "and stops when it is released")
	_button(Vector2(300, 600), true)
	_button(Vector2(300, 600), false)
	await _steps(3)
	check(fired.size() == count + 1, "a quick click is one shot")

	_button(Vector2(300, 600), true)
	await _steps(20)
	check(sight.visible, "the crosshair is there in the fight")
	_key(KEY_ESCAPE)
	await _steps(2)
	await process_frame
	check(not Aim.trigger and not sight.visible, "a pause ends the fire and gives the pointer back")
	_key(KEY_ESCAPE)
	count = fired.size()
	await _steps(30)
	check(fired.size() == count and sight.visible, "after it the button has to be pressed again")
	_button(Vector2(300, 600), false)

	var button := Button.new()
	button.position = Vector2(700, 300)
	button.size = Vector2(200, 100)
	app.overlay.add_child(button)
	_move(Vector2(800, 350))
	_button(Vector2(800, 350), true)
	await _steps(30)
	await process_frame
	check(fired.size() == count and not sight.visible, "a click on a button does not fire, and the pointer is back over it")
	_button(Vector2(800, 350), false)
	button.free()

	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = Vector2(400, 400)
	root.push_input(touch, true)
	_button(Vector2(400, 400), true, InputEvent.DEVICE_ID_EMULATION)
	Aim.hand = Vector2.UP
	await _steps(3)
	await process_frame
	check(Aim.hand == Vector2.UP and not Aim.trigger and not sight.visible, "a finger silences the mouse, the stick may write")
	_move(Vector2(500, 500))
	await _steps(2)
	check(Aim.hand != Vector2.UP, "until the mouse moves again")

	await process_frame
	check(sight._reach.visible, "the board shows the reach")
	_key(KEY_T)
	check(not Aim.manual and Options.values.aim == 0 and "自动" in app.run.notice, "T changes back")
	await _steps(2)
	await process_frame
	check(Aim.hand == Vector2.ZERO and not sight._reach.visible, "nothing is left over")
	app.queue_free()
	await process_frame
	paused = false
	await process_frame
