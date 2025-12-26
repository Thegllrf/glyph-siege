extends Node3D
## The last picture of a game, behind the report. A victory: the mech goes home to the core, the camera
## comes down to it and the sun rises. A defeat: the mech falls into its strokes, or the core breaks and
## the board goes dark. The game stands still meanwhile. After a victory the endless rounds can follow,
## so leave() puts everything back that was moved.

signal begun(kind: Kind) # The staging of a victory or a defeat starts. run.round_over ends it.

const Props := preload("res://finale/props.gd")
const Skies := preload("res://finale/skies.gd")
const Stage := preload("res://fx/stage.gd")
const Wreck := preload("res://finale/wreck.gd")
const Drone := preload("res://wave/drone.gd")

enum Kind { WON, MECH, CORE }
const LENGTH := 2.4 # Seconds of the staging.
const READY := 0.6 # A key pressed earlier still belongs to the fight.
const REPORT := Vector2(.2, .5) # From when to when the report appears.
const HOME := Vector3(0, 0, 3.1)
const ASIDE := .37 # The report covers the right, so the picture has its middle here, from 0 to 1 to the left.
const WINGS: Array[Vector3] = [Vector3(-2.7, 0, 2.2), Vector3(2.7, 0, 2.2), Vector3(-4.6, 0, .9), Vector3(4.6, 0, .9)]
## Where the weapon points in the last pose. The camera stands at +Z.
const POSE := {"車": Vector3(.5, 0, .9), "馬": Vector3(-.8, 0, .6), "炮": Vector3(-.94, 0, .34), "象": Vector3(-1.0, 0, 2.0)}

var kind := Kind.WON
var _app: Node3D
var _age := -1.0 # Below 0: no ending.
var _set: Node3D # Everything that only the ending shows.
var _camera: Camera3D
var _from: Transform3D
var _lens := 40.0
var _first := Vector3.ZERO # The subject at the start.
var _spot := Vector3.ZERO # Where the mech was.
var _posts := {} # Wingman -> where it was.
var _lean := 0.0
var _posed := false
var _halo: MeshInstance3D
var _column: MeshInstance3D
var _motes: MeshInstance3D
var _burst: MeshInstance3D
var _crack: MeshInstance3D
var _flash: OmniLight3D
var _lamps: Array[OmniLight3D] = []
var _wreck: Wreck


func setup(app: Node3D) -> void:
	_app = app
	process_mode = PROCESS_MODE_ALWAYS
	set_process(false)
	set_process_input(false)
	app.run.round_over.connect(leave.unbind(1))
	_rehearse()


## Draws every piece once, unseen below the board, while the game starts. Their shaders are built then,
## or the first ending of all would begin with a pause.
func _rehearse() -> void:
	var cellar := Node3D.new()
	cellar.position.y = -5.0
	cellar.add_child(Props.upright(preload("res://finale/halo.gdshader"), .1, -8))
	cellar.add_child(Props.upright(preload("res://finale/column.gdshader"), .1, 1))
	cellar.add_child(Props.flat(preload("res://finale/crack.gdshader"), .1, -6))
	cellar.add_child(Props.motes(1, {"field": Vector3.ONE * .1}))
	add_child(cellar)
	get_tree().create_timer(.2).timeout.connect(cellar.queue_free)


func begin(won: bool) -> void:
	kind = Kind.WON if won else (Kind.CORE if _app.run.core_lost else Kind.MECH)
	_age = 0.0
	_posed = false
	_spot = _app.pilot.global_position
	_lean = _mount().rotation.x
	var eye: Camera3D = _app.pilot.get_node("Camera")
	_from = eye.global_transform
	_lens = eye.fov
	_set = Node3D.new()
	add_child(_set)
	_camera = Camera3D.new()
	_camera.far = eye.far
	_set.add_child(_camera)
	_camera.make_current()
	var knock := preload("res://fx/shake.gd").new()
	_camera.add_child(knock)
	knock.enabled = _app.shake.enabled
	_flash = OmniLight3D.new()
	_flash.omni_range = 9.0
	_flash.light_energy = 0.0
	_set.add_child(_flash)
	_first = _subject()
	_wake(true)
	_litter(false)
	match kind:
		Kind.WON:
			_open_victory()
		Kind.MECH:
			_open_fall()
			knock.kick(1.0)
		Kind.CORE:
			_open_break()
			knock.kick(1.0)
	_app.run.get_node("HUD").facts = _facts()
	set_process(true)
	set_process_input(true)
	_process(0.0)
	begun.emit(kind)


## The fight goes on after a victory. The shop covers the change.
func leave() -> void:
	if _age < 0.0:
		return
	_age = -1.0
	set_process(false)
	set_process_input(false)
	_set.queue_free()
	_lamps.clear()
	_app.pilot.global_position = _spot
	_app.pilot.get_node("Camera").make_current()
	for wing: Node3D in _posts:
		if is_instance_valid(wing):
			wing.position = _posts[wing]
	_posts.clear()
	_app.chassis.rotation.y = 0.0
	_mount().rotation.x = _lean
	_app.chassis.brace(_app.weapon.braces())
	_litter(true)
	_wake(false)
	_app.arena.mood(_app.run.held, 0.0)
	_show_report(1.0)


## What still moves while the game is paused. None of it can hurt or decide anything.
func _wake(on: bool) -> void:
	var now := PROCESS_MODE_ALWAYS if on else PROCESS_MODE_INHERIT
	_app.arena.evening.process_mode = now
	Stage.of(_app.arena).process_mode = now
	if kind == Kind.WON:
		_app.chassis.process_mode = now
		if _app.rack:
			_app.rack.process_mode = PROCESS_MODE_ALWAYS if on else PROCESS_MODE_PAUSABLE # A change of the mech comes to its end.
	if _app.siege:
		_app.siege.keep.process_mode = PROCESS_MODE_ALWAYS if on else PROCESS_MODE_PAUSABLE
		var giant: Variant = _app.siege.giant
		if on and is_instance_valid(giant) and not giant.alive:
			giant.process_mode = PROCESS_MODE_ALWAYS # Its rubble sinks.


func _open_victory() -> void:
	_app.waves.halt()
	_app.arena.evening.turn(Skies.DAWN, LENGTH)
	if _app.siege:
		_app.siege.escort.stop()
		_app.siege.edict.recall()
		if is_instance_valid(_app.siege.giant) and _app.siege.giant.alive:
			_app.siege.giant.retire()
		for wing: Node3D in _app.siege.wings:
			_posts[wing] = wing.position
		_halo = Props.upright(preload("res://finale/halo.gdshader"), 7.4, -8)
		_halo.position = Vector3(0, 3.1, -.6)
		_halo.material_override.set_shader_parameter(&"tint", Color("7ff0d8"))
		_set.add_child(_halo)
		_raise_column(Vector3.ZERO, Vector2(4.4, 13.0), Color("8df5dc"))
	_motes = Props.motes(150, {"way": 0, "tint": Color("ffbe5c"), "size": .034, "field": Vector3(8, 6.5, 6)})
	_motes.position = Vector3(0, 0, 2)
	_set.add_child(_motes)
	_lamp(HOME + Vector3(2.8, 3.6, -3.6), Color("ffcb82"), 7.0)
	_lamp(HOME + Vector3(1.5, 1.6, 4.6), Color("fff0d8"), .8)


## Shots and words that hang in the air, tokens on the board and the sign of the element below the mech.
func _litter(on: bool) -> void:
	_app.weapon.visible = on
	_app.pilot._aim.visible = false # It comes back with the next target.
	if _app.siege:
		_app.siege.pops.visible = on
		_app.siege.barrage.reset()
	if _app.forge:
		_app.forge._drops.visible = on
		_app.forge._aura.visible = on


func _open_fall() -> void:
	_app.arena.evening.turn(Skies.LOST, 1.8)
	_wreck = Wreck.new()
	_set.add_child(_wreck)
	_wreck.take(_app.chassis, _spot)
	_app.pilot.hide()
	_flash.position = _spot + Vector3.UP * 1.4
	_flash.light_color = Color("ffb27a")
	_throw_sparks(_spot + Vector3.UP * .5, Color("ff9a4a"))
	_let_ash_fall(_spot)
	_lamp(_spot + Vector3(-1.6, 7.0, 1.0), Color("b4d6ee"), 13.0)
	_clear_view(_spot, 2.6)


func _open_break() -> void:
	_app.arena.evening.turn(Skies.LOST, 1.8)
	_crack = Props.flat(preload("res://finale/crack.gdshader"), 26.0, -6)
	_crack.position.y = .045
	_set.add_child(_crack)
	_raise_column(Vector3.ZERO, Vector2(4.0, 15.0), Color("ff7a4a"))
	_flash.position = Vector3.UP * 1.2
	_flash.light_color = Color("ff8a5a")
	_throw_sparks(Vector3.ZERO, Color("ff7a3c"))
	_let_ash_fall(Vector3.ZERO)
	_lamp(Vector3(-1.6, 7.0, 1.0), Color("9cc6e4"), 26.0)
	_clear_view(Vector3.ZERO, 3.3)


func _raise_column(at: Vector3, extent: Vector2, tint: Color) -> void:
	_column = Props.upright(preload("res://finale/column.gdshader"), 1.0, 1)
	_column.position = at
	_column.material_override.set_shader_parameter(&"extent", extent)
	_column.material_override.set_shader_parameter(&"tint", tint)
	_set.add_child(_column)


func _throw_sparks(at: Vector3, tint: Color) -> void:
	_burst = Props.motes(90, {"way": 2, "tint": tint, "size": .06})
	_burst.position = at
	_set.add_child(_burst)


func _let_ash_fall(at: Vector3) -> void:
	_motes = Props.motes(110, {"way": 1, "tint": Color("6f8794"), "size": .030, "field": Vector3(8, 6, 7)})
	_motes.position = Vector3(at.x, 0, at.z)
	_set.add_child(_motes)


## A point light, not a cone: the compatibility renderer builds all materials anew for the first cone.
func _lamp(at: Vector3, tint: Color, energy: float) -> void:
	var light := OmniLight3D.new()
	light.light_color = tint
	light.omni_range = 9.0
	light.set_meta(&"energy", energy)
	light.light_energy = 0.0
	_set.add_child(light)
	light.position = at
	_lamps.append(light)


## Enemies on the spot itself and those that the last view would have in front of it go, and all that
## can mark the ground: their warnings mean nothing any more. The others stay and watch.
func _clear_view(at: Vector3, room: float) -> void:
	_age = LENGTH
	_glide()
	_age = 0.0
	var view := _camera.global_transform.affine_inverse()
	var depth := -(view * at).z
	for mob: Node in get_tree().get_nodes_in_group(&"mobs"):
		if not mob.has_method(&"withdraw"):
			continue
		var head: Vector3 = mob.global_position + Vector3.UP * .8
		var plain: bool = mob is Drone and not mob.is_knife()
		if not plain or -(view * head).z < depth - .6 or Vector2(head.x - at.x, head.z - at.z).length() < room:
			mob.withdraw()
	var giant: Variant = _app.siege.giant if _app.siege else null
	if is_instance_valid(giant) and giant.alive:
		if giant.has_method(&"_cancel"):
			giant._cancel()
		else:
			giant._mark.hide()


func _input(event: InputEvent) -> void:
	if _age < READY or _age >= LENGTH or not event.is_pressed() or event.is_echo():
		return
	if event is InputEventKey or event is InputEventMouseButton:
		_age = LENGTH
		_app.arena.evening.turn(Skies.DAWN if kind == Kind.WON else Skies.LOST, 0.0)


func _process(delta: float) -> void:
	_age += delta
	if kind == Kind.WON:
		_rise()
	_glide()
	_show_report(smoothstep(REPORT.x, REPORT.y, _age))
	for light in _lamps:
		light.light_energy = light.get_meta(&"energy") * smoothstep(.5, 1.6, _age)
	if _motes:
		_motes.material_override.set_shader_parameter(&"age", _age + (3.0 if kind == Kind.WON else 0.0))
	if _burst:
		_burst.visible = _age < 2.0
		_burst.material_override.set_shader_parameter(&"age", _age)
	match kind:
		Kind.MECH:
			_wreck.advance(_age)
			_flash.light_energy = 7.0 * exp(-_age * 4.0)
		Kind.CORE:
			_crack.material_override.set_shader_parameter(&"age", _age)
			_flash.light_energy = 6.0 * exp(-_age * 3.0)
			_light_column(1.5 * exp(-_age * 3.2), exp(-_age * 4.5), _age * 1.6)


func _rise() -> void:
	var walk := smoothstep(0.0, 1.0, clampf(_age / 1.0, 0.0, 1.0))
	_app.pilot.global_position = _spot.lerp(HOME, walk)
	_app.chassis.rotation.y = -.22 * walk
	_mount().rotation.x = lerpf(_lean, -.03, walk)
	for i in _posts.size():
		var wing: Node3D = _posts.keys()[i]
		if is_instance_valid(wing):
			wing.position = _posts[wing].lerp(WINGS[i % WINGS.size()], walk)
	if _halo:
		_halo.material_override.set_shader_parameter(&"open", smoothstep(.7, 1.9, _age))
		_halo.material_override.set_shader_parameter(&"clock", _age)
		var blow := clampf((_age - .8) / 1.4, 0.0, 1.0)
		_light_column(1.5 * sin(PI * sqrt(blow)), lerpf(1.0, .5, blow), _age * .9)
	if _age > 1.0 and not _posed:
		_posed = true
		var rig: Node3D = _app.chassis
		var aim: Vector3 = POSE.get(_app.run.chassis, Vector3.BACK)
		rig.brace(true)
		rig.track(aim)
		if _app.run.chassis in ["車", "馬"]:
			rig.recoil(aim)


func _light_column(power: float, slim: float, flow: float) -> void:
	_column.visible = power > .01
	_column.material_override.set_shader_parameter(&"power", power)
	_column.material_override.set_shader_parameter(&"slim", slim)
	_column.material_override.set_shader_parameter(&"flow", flow)


## From the view of the fight down to the last one. What the picture is about goes to the left first,
## so that it is never behind the report. The camera does not stand quite still at the end.
func _glide() -> void:
	var way := smoothstep(0.0, 1.0, clampf(_age / 1.7, 0.0, 1.0))
	var sway := sin(_age * .22)
	var subject := _subject()
	var seen := _from.affine_inverse() * _first # Where the camera of the fight saw it.
	var turn := Vector2(.055, .10 + .035 * sway) # Up and to the left, in radians.
	var goal := Vector3(0, 0, -8.6)
	var lens := 36.0
	if kind != Kind.WON:
		turn = Vector2(-.52, .05 * sway)
		goal.z = -10.0 if kind == Kind.MECH else -11.5
		lens = 40.0
	var slope := tan(deg_to_rad(_lens * .5))
	var fov := lerpf(_lens, lens, way)
	var depth := lerpf(seen.z, goal.z, way)
	var view := get_viewport().get_visible_rect().size
	var aspect := view.x / view.y
	# On the screen: 0 is the middle, 1 the edge.
	var side := lerpf(seen.x / (-seen.z * slope * aspect), -ASIDE, smoothstep(0.0, .6, _age))
	var high := lerpf(seen.y / (-seen.z * slope), 0.0, way)
	var basis_ := Basis(_from.basis.get_rotation_quaternion().slerp(Quaternion.from_euler(Vector3(turn.x, turn.y, 0)), way))
	var half := -depth * tan(deg_to_rad(fov * .5))
	_camera.fov = fov
	_camera.global_transform = Transform3D(basis_, subject - basis_ * Vector3(side * half * aspect, high * half, depth))


func _subject() -> Vector3:
	match kind:
		Kind.WON:
			return _app.pilot.global_position + Vector3.UP * 1.72
		Kind.MECH:
			return _spot + Vector3.UP * .5
	return Vector3.UP * .1


func _mount() -> Node3D:
	return _app.chassis.get_node("Chassis")


func _show_report(there: float) -> void:
	for page: CanvasItem in [_app.run.get_node("HUD")] + get_tree().get_nodes_in_group(&"report"):
		page.modulate.a = there


func _facts() -> Dictionary:
	if not _app.siege:
		return {}
	return {
		"level": _app.siege.track.level, "core": _app.siege.keep.level,
		"beaten": _app.arrival.beaten, "items": _app.siege.bag.owned(),
	}
