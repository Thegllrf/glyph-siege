extends SceneTree
## The short games on a phone, tried with a finger: godot --headless --fixed-fps 60 --path game -s res://touch/test_trial_thumbs.gd

const Touch := preload("res://touch/touch.gd")
const Trial := preload("res://trial/trial.gd")
const KEY := 104.0
var failures := 0
var app: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", what)


func _wait(frames: int) -> void:
	for i in frames:
		await physics_frame


func _finger(at: Vector2, down: bool, index := 0) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = down
	root.push_input(event, true)


func _drag(at: Vector2, index := 0) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	root.push_input(event, true)


## What the engine makes of a finger for the pages.
func _tap(at: Vector2) -> void:
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = down
		root.push_input(event, true)
	await _wait(2)


func _run() -> void:
	Touch.on = true
	root.size = Vector2i(1688, 780)
	for kind: String in Trial.KINDS:
		Trial.kind = kind
		change_scene_to_file("res://trial/trial.tscn")
		await _wait(5)
		app = current_scene
		await _steer()
		await _pages(kind)
		app.queue_free()
		paused = false
		await _wait(3)
	print("PASS" if failures == 0 else "FAILED")
	quit(int(failures > 0))


## One thumb anywhere drives; a second finger changes nothing; lifted, the mech stands.
func _steer() -> void:
	var from: Vector3 = app.pilot.global_position
	_finger(Vector2(500, 600), true)
	_drag(Vector2(640, 600))
	_finger(Vector2(1300, 500), true, 1)
	await _wait(30)
	var gone: Vector3 = app.pilot.global_position - from
	_check(gone.x > 1.0 and absf(gone.z) < 0.6, "the thumb to the right drives to the right: %s" % gone)
	_finger(Vector2(1300, 500), false, 1)
	_check(app.page.stick.finger == 0, "the first finger keeps the stick")
	_finger(Vector2(640, 600), false)
	await _wait(20)
	from = app.pilot.global_position
	await _wait(20)
	_check(app.pilot.global_position.distance_to(from) < 0.2, "lifted, it stands")


func _pages(kind: String) -> void:
	_finger(app.page._pause_box().get_center(), true)
	_finger(app.page._pause_box().get_center(), false)
	await _wait(2)
	_check(app.mode == app.Mode.PAUSED, "the button is the pause")
	_roomy(kind + " pause")
	app.page.since = -1000
	await _tap(app.page.doors()[0].box.get_center())
	_check(app.mode == app.Mode.RUNNING, "and the first one there goes on")
	_finger(Vector2(400, 500), true) # Still down when the cards come.
	_drag(Vector2(520, 500))
	app.run.left = 0.0
	app.run.bound = false
	await _wait(3)
	_check(app.mode == app.Mode.CARDS, "cards after a stage")
	_check(not Input.is_action_pressed(&"move_right"), "the stick is let go")
	var number: int = app.run.number
	app.page.since = Time.get_ticks_msec()
	await _tap(app.page._card_box(0).get_center())
	_check(app.mode == app.Mode.CARDS, "a finger that is busy with the fight takes no card")
	for i in app.cards.size():
		_check(Rect2(Vector2.ZERO, app.page.size).encloses(app.page._card_box(i)), "card %d is in the picture" % i)
	app.page.since = -1000
	await _tap(app.page._card_box(0).get_center())
	_check(app.mode == app.Mode.RUNNING and app.run.number == number + 1, "a tap takes one")
	app.run.finish(false)
	await _wait(2)
	_roomy(kind + " report")


## Large, apart, clear of notch and home bar.
func _roomy(what: String) -> void:
	for edge: Vector4 in [Vector4.ZERO, Vector4(136, 0, 136, 48)]:
		Touch.notch = edge
		var safe := Rect2(edge.x, 0, app.page.size.x - edge.x - edge.z, app.page.size.y - edge.w)
		var boxes: Array = app.page.doors().map(func(door: Dictionary) -> Rect2: return door.box)
		_check(boxes.size() >= 2, what + ": buttons")
		for i in boxes.size():
			_check(safe.encloses(boxes[i]) and minf(boxes[i].size.x, boxes[i].size.y) >= KEY, "%s: %s" % [what, boxes[i]])
			for j in i:
				_check(not boxes[i].intersects(boxes[j]), "%s: %d and %d" % [what, i, j])
	Touch.notch = Vector4.ZERO
