extends Control
## The mouse as the hand that aims (aim.gd): the mech aims at the place of the board, or at the enemy, under
## the pointer, and fires as long as the left button is held. Draws the crosshair instead of the pointer of the
## system. T changes between automatic and manual in a fight.
## A finger silences this layer until a real mouse moves again, then another one may steer.

const Aim := preload("res://aim/aim.gd")
const Options := preload("res://setup/options.gd")
const Reach := preload("res://aim/reach.gd")
const HORIZON := 45.0 # Metres from the camera. Above the edge of the board the pointer still gives a direction.
const BODY := Vector2(0.9, 2.0) # Half the width and the height of an enemy.
const LEAN := 1.3 # So much taller it looks from above, where its character leans back.
const INK := Color("06100fe6")
const PAPER := Color("fff4da")

var live := DisplayServer.get_name() != "headless" # The mouse was used last.
var at := Vector2(800, 450)
var on_foe := false # The pointer is on an enemy.
var _app: Node
var _reach: Node3D
var _held := false
var _click := false # Pressed since the last step, maybe already released.
var _inside := true
var _steers := false
var _kick := 0.0


func _init(app: Node) -> void:
	_app = app
	mouse_filter = MOUSE_FILTER_IGNORE
	process_physics_priority = -10 # Before the pilot.
	hide()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	at = get_viewport().get_mouse_position()
	_reach = Reach.new(_app)
	_app.arena.add_child(_reach)
	_app.weapon.discharged.connect(func(_piercing: bool) -> void: _kick = 1.0)


func _exit_tree() -> void:
	Aim.rest()
	_show_pointer(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_MOUSE_EXIT:
		_inside = false
	elif what == NOTIFICATION_WM_MOUSE_ENTER:
		_inside = true
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_held = false


## Whether the player fights and aims with the mouse right now.
func steers() -> bool:
	return Aim.manual and live and _app.mode == _app.Mode.RUNNING and not get_tree().paused


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if live: # Lets go now, not after the stick has written.
			live = false
			_held = false
			_steers = false
			Aim.rest()
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		live = true
		_inside = true
		at = event.position
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
			_held = false


# Buttons take their clicks before.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION and steers():
		_held = true
		_click = true
		get_viewport().set_input_as_handled()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T and _app.mode == _app.Mode.RUNNING:
		Options.values.aim = 1 - Options.values.aim
		Options.apply(get_viewport())
		Options.save()
		_app.run.announce("手动瞄准：鼠标指哪打哪，按住左键开火" if Aim.manual else "自动瞄准：打最近的敌人")
		_app.sfx.cue("start")
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	var now := steers()
	if now:
		var way := place(at) - _app.pilot.global_position as Vector3
		if way.length() > 0.3:
			Aim.hand = Vector2(way.x, way.z)
		Aim.far = maxf(way.length(), 0.01)
		Aim.trigger = _held or _click
	elif _steers:
		Aim.rest()
	if not now:
		_held = false
	_click = false
	_steers = now


func _process(delta: float) -> void:
	_reach.visible = Aim.manual and _app.mode != _app.Mode.RESULT # Not in the pictures of the end.
	var now := steers()
	# Over something to click the pointer comes back.
	var pointer := not now or not _held and (not _inside or get_viewport().gui_get_hovered_control() != null)
	visible = now and not pointer
	_show_pointer(pointer)
	if visible:
		_kick = move_toward(_kick, 0.0, delta * 7.0)
		queue_redraw()


func _show_pointer(on: bool) -> void:
	var goal := Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_HIDDEN
	if Input.mouse_mode != goal:
		Input.mouse_mode = goal


## The place on the board under a point of the screen. Who points at the body of an enemy means the enemy, not
## the board far behind it. The camera never turns sideways, so a body is a rectangle at its own depth.
func place(point: Vector2) -> Vector3:
	# Without the knocks of fx/shake.gd, which move only the offsets of the lens.
	var lens: Camera3D = _app.pilot.get_node("Camera")
	var view := get_viewport_rect().size
	var high := tan(deg_to_rad(lens.fov) * 0.5)
	var ray := lens.global_basis * Vector3((2.0 * point.x / view.x - 1.0) * high * view.x / view.y, (1.0 - 2.0 * point.y / view.y) * high, -1.0)
	var eye := lens.global_position
	var body := Vector2(BODY.x, BODY.y * lerpf(1.0, LEAN, _app.pilot._blend))
	var found: Node3D
	for mob: Node in get_tree().get_nodes_in_group(&"mobs"):
		if not mob is Node3D or mob.is_queued_for_deletion() or found and mob.global_position.z <= found.global_position.z:
			continue
		var spot: Vector3 = mob.global_position
		var deep := (spot.z - eye.z) / ray.z
		var girth: float = mob.GIRTH if &"GIRTH" in mob else 0.0
		var side := absf(eye.x + ray.x * deep - spot.x)
		var tall := eye.y + ray.y * deep
		if deep > 0.0 and side <= maxf(body.x, girth) and tall >= 0.0 and tall <= maxf(body.y, girth * 2.2):
			found = mob
	on_foe = found != null
	if found:
		return found.global_position * Vector3(1, 0, 1)
	var flat := Vector3(ray.x, 0.0, ray.z)
	var far := HORIZON
	if ray.y < 0.0:
		far = minf(HORIZON, eye.y / -ray.y * flat.length())
	return eye * Vector3(1, 0, 1) + flat.normalized() * far


func _draw() -> void:
	var tint: Color = _app.pilot.tint
	var gap := 11.0 + 5.0 * _kick
	for pass_ in 2: # A dark edge first, so that it is seen on snow and in fire.
		var ink := INK if pass_ == 0 else tint.lerp(PAPER, 0.25 + 0.5 * _kick)
		var more := 2.0 if pass_ == 0 else 0.0
		for i in 4:
			var way := Vector2.UP.rotated(TAU * i / 4.0)
			var wing := way.orthogonal() * (3.4 + more)
			# A stroke of the brush: broad outside, a point inside.
			draw_colored_polygon(PackedVector2Array([at + way * (gap - more * 1.6), at + way * (gap + 17.0 + more) + wing, at + way * (gap + 17.0 + more) - wing]), ink)
			var from := PI / 4.0 + TAU * i / 4.0
			draw_arc(at, 21.0 + 2.0 * _kick, from - 0.4, from + 0.4, 10, ink, 2.6 + 2.0 * more, true)
		draw_circle(at, (4.2 if on_foe else 2.6) + more, INK if pass_ == 0 else PAPER, true, -1.0, true)
