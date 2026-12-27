extends SceneTree
## The phone, tried with fingers: godot --headless --fixed-fps 60 --path game -s res://touch/test_touch.gd

const Touch := preload("res://touch/touch.gd")
const Aim := preload("res://aim/aim.gd")
var failures := 0
var app: Node
var layer: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _run() -> void:
	_check(not Touch.on, "off on a computer")
	_check(Touch.edges() == Vector4.ZERO, "no notch without a page")
	root.size = Vector2i(1688, 780)
	app = load("res://core/main.tscn").instantiate()
	root.add_child(app)
	layer = Touch.new()
	app.add_child(layer)
	await _wait(3)
	_check(absf(root.get_visible_rect().size.x - 1947.7) < 1.0, "the picture is as wide as the phone, %s" % root.get_visible_rect().size)
	_check(app.menu.size.is_equal_approx(Touch.FRAME) and absf(app.menu.global_position.x - 173.8) < 1.0, "a page keeps its shape in the middle")
	_check(layer.sides.visible and layer.pad == null, "nothing to steer on the title")
	app.start(480)
	app.waves.set_physics_process(false)
	await _wait(3)
	var pad: Control = layer.pad
	_check(pad.visible and not layer.sides.visible, "the fight has the thumbs")
	_check(not app.tiles.is_visible_in_tree() and not app.siege.bar.is_visible_in_tree() and not app.forge.belt.is_visible_in_tree(), "the small widgets are gone")
	_check(app.radar.is_visible_in_tree(), "the radar is still there")
	for wide in [667 * 2, 1688, 1830]:
		root.size = Vector2i(wide, 375 * 2 if wide < 1400 else 780)
		if not app.siege.bag.count("type"):
			app.siege.bag.add("type")
		await _wait(2)
		var boxes: Array = pad._boxes.values()
		var screen := Rect2(Vector2.ZERO, pad.size)
		for i in boxes.size():
			_check(screen.encloses(boxes[i]) and minf(boxes[i].size.x, boxes[i].size.y) >= pad.KEY, "button %d on %d" % [i, wide])
			for j in i:
				_check(not boxes[i].intersects(boxes[j]), "buttons %d and %d on %d" % [i, j, wide])
	root.size = Vector2i(1688, 780)
	await _wait(2)
	await _steer(pad)
	await _strike(pad)
	await _aim(pad)
	await _leave(pad)
	app.queue_free()
	paused = false
	await _wait(2)
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


func _steer(pad: Control) -> void:
	var start: Vector3 = app.pilot.global_position
	_finger(4, Vector2(400, 600), true)
	await _wait(3)
	_check(app.pilot.global_position == start, "the thumb alone does not move it")
	_drag(4, Vector2(470, 600))
	await _wait(2)
	var slow := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	_check(slow.x > 0.2 and slow.x < 0.95 and slow.y == 0.0, "half way is slower, %s" % slow)
	_drag(4, Vector2(700, 600))
	await _wait(10)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").is_equal_approx(Vector2.RIGHT), "full speed")
	_check(app.pilot.global_position.x > start.x and is_equal_approx(app.pilot.global_position.z, start.z), "to the right")
	_drag(4, Vector2(640, 600))
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").x > 0.0, "the stick has followed the thumb")
	_drag(4, Vector2(500, 600))
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down").x < 0.0, "and turns after a short way")


## The left thumb is still down.
func _strike(pad: Control) -> void:
	var before: int = app.siege.edict.charges
	_finger(7, pad._boxes.strike.get_center(), true)
	await _wait(2)
	_finger(7, pad._boxes.strike.get_center(), false)
	await _wait(2)
	_check(before == 1 and app.siege.edict.charges == 0, "a second finger releases the strike")
	_check(Input.is_action_pressed("move_left"), "while the first one goes on steering")
	_finger(4, Vector2(500, 600), false)
	await _wait(2)
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO, "lifted: it stands")
	var wide: bool = app.pilot.wide
	_tap(pad._boxes.view.get_center())
	await _wait(2)
	_check(app.pilot.wide != wide, "the other view")


func _aim(pad: Control) -> void:
	_finger(2, Vector2(1300, 500), true)
	_drag(2, Vector2(1300, 400))
	await _wait(1)
	_check(pad._aim.finger < 0, "no right stick while the mech aims by itself")
	_finger(2, Vector2(1300, 400), false)
	Aim.manual = true
	_finger(2, Vector2(1300, 500), true)
	_drag(2, Vector2(1300, 480))
	await _wait(1)
	_check(Aim.hand.y < 0.0 and not Aim.trigger, "a little: it only aims")
	_drag(2, Vector2(1300, 400))
	await _wait(1)
	_check(Aim.hand.is_equal_approx(Vector2.UP * Aim.hand.length()) and Aim.trigger, "more: it fires")
	_finger(2, Vector2(1300, 400), false)
	await _wait(1)
	_check(Aim.hand == Vector2.ZERO and not Aim.trigger, "lifted: it stops")
	Aim.manual = false


func _leave(pad: Control) -> void:
	_finger(4, Vector2(400, 600), true)
	_drag(4, Vector2(600, 600))
	await _wait(2)
	_tap(pad._boxes.items.get_center())
	await _wait(3)
	_check(app.mode == app.Mode.WORKSHOP and not pad.visible, "the page with the items")
	_check(Input.get_vector("move_left", "move_right", "move_up", "move_down") == Vector2.ZERO, "a finger left on the glass does not steer on")
	_finger(4, Vector2(600, 600), false)
	app._close_shop()
	await _wait(3)
	_check(pad.visible and app.mode == app.Mode.RUNNING, "back to the fight")
	_tap(pad._boxes.pause.get_center())
	await _wait(3)
	_check(app.mode == app.Mode.PAUSED and layer.sides.visible, "pause")
	OS.delay_msec(320) # The menu ignores the second tap of a double one.
	var button: Button = app.menu.find_children("*", "Button", true, false).filter(func(each: Button) -> bool: return each.is_visible_in_tree() and each.name == "resume")[0]
	_tap(button.get_global_rect().get_center())
	await _wait(4)
	_check(app.mode == app.Mode.RUNNING, "a finger presses the buttons of a page")


func _tap(at: Vector2) -> void:
	_finger(9, at, true)
	_finger(9, at, false)


func _finger(index: int, at: Vector2, down: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = root.get_final_transform() * at
	event.pressed = down
	Input.parse_input_event(event)


func _drag(index: int, at: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = root.get_final_transform() * at
	Input.parse_input_event(event)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame
		await process_frame
