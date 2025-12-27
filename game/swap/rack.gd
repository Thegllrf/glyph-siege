extends Node
## Changes the pilot between the mechs. They are built once and only shown and hidden later.
## The change itself counts at once, what follows is only seen: the old machine folds into the
## ground, its strokes fly into the next character and the next machine unfolds below them.

signal changed(glyph: String)
signal joined(glyph: String)

const GLYPHS := ["車", "馬", "炮", "象"]
const COOLDOWN := 1.5
const FALL := 0.16 # Seconds in which a machine folds up.
const WAIT := 0.07 # Until the next one starts to come out.
const RISE := 0.38
const SHOCK := 0.28
const WARM := 0.25 # Seconds at the start in which the light is drawn, empty, to build the pipelines.
const Body := preload("res://swap/body.gd")
const Flight := preload("res://swap/flight.gd")
const Stage := preload("res://fx/stage.gd")
const Packs := preload("res://packs/packs.gd")

var glyph := ""
var chassis: Node3D
var stage: Stage
## Seconds until the next change is possible.
var cooldown := 0.0
var rest := COOLDOWN ## Seconds between two changes. None on the title.
var pace := 1.0 ## The title shows it slower.
var ground := 0.045 ## Height of the hatch, in metres. Every warning is above it.

var _mechs := {}
var _pilot: Node3D
var _factory: Script
var _charged := false
var _moving: Array[Body] = []
var _flight := Flight.new()
var _gate := MeshInstance3D.new()
var _hatch := ShaderMaterial.new()
var _rim := ShaderMaterial.new()
var _pace := 1.0
var _rings: Array[Node3D] = [] # The lights around the pilot. They make room for the hatch.
var _open := 0.0
var _lift := 0.0
var _shock := 1.0
var _warm := WARM
var _unseen: Array[Body] = [] # These have never been drawn. The first one is, below the ground.


func _init() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = 1 # After the pilot has tilted the machines.


func setup(pilot: Node3D, factory: Script, start: String) -> void:
	_pilot = pilot
	_factory = factory
	for text in GLYPHS:
		if Packs.has(text):
			_build(text).show(text == start)
	glyph = start
	chassis = _mechs[start].unit
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * 6.0
	_hatch.shader = preload("res://swap/hatch.gdshader")
	_rim.shader = preload("res://swap/gate.gdshader")
	_rim.render_priority = -5
	_hatch.next_pass = _rim
	plane.material = _hatch
	_gate.mesh = plane
	_gate.position.y = ground
	_gate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pilot.add_child(_gate)
	pilot.add_child(_flight)
	stage = Stage.of(self)
	_flight.spray(Stage.JADE, Vector3.ZERO, 0.0, WARM, 0, Vector3.UP)
	_unseen.assign(_mechs.values().filter(func(mech: Body) -> bool: return mech.unit != chassis))


## Replaces the mech in use by the one that the main scene has already built.
func adopt(built: Node3D) -> void:
	if built == chassis:
		return
	chassis.free()
	chassis = built
	_mechs[glyph] = Body.new(glyph, built)


func _build(text: String) -> Body:
	var unit: Node3D = _factory.make(text)
	_pilot.add_child(unit)
	_mechs[text] = Body.new(text, unit)
	return _mechs[text]


## One more machine, in the browser, where they come one by one.
func join(text: String) -> void:
	if _mechs.has(text) or not is_instance_valid(chassis):
		return
	var mech := _build(text)
	mech.show(false)
	if _charged:
		mech.unit.call(&"empower")
	_unseen.append(mech)
	joined.emit(text)


## The machines by their characters. See body.gd.
func bodies() -> Dictionary:
	return _mechs


func swap(next: String) -> bool:
	if not is_instance_valid(chassis) or next == glyph or not _mechs.has(next) or cooldown > 0.0:
		return false
	if not is_inside_tree() or get_tree().paused:
		return false
	if _unseen and _unseen[0].moving:
		_hide_first()
	_unseen.clear()
	var from: Body = _mechs[glyph]
	var to: Body = _mechs[next]
	_pace = maxf(1.0, pace) if _moving else pace # Nobody waits for the end of the last one.
	if not from.moving:
		_start(from)
	if not to.moving:
		to.show(true)
		to.amount = 0.0
		for stroke in to.strokes:
			stroke.hide()
		to.drive.deployment = from.drive.deployment
		_start(to)
	to.wait = WAIT if to.amount == 0.0 else 0.0
	to.mount.rotation.x = from.mount.rotation.x
	to.step(0.0)
	_flight.begin(_moving, to)
	_find_rings()
	cooldown = rest
	glyph = next
	chassis = to.unit
	changed.emit(glyph)
	return true


## True while a machine folds or has never been drawn. Then its parts must keep their places.
func busy() -> bool:
	return not _moving.is_empty() or not _unseen.is_empty()


## Opens the hatch under the machine that stands on it, for new parts.
func lift(seconds: float) -> void:
	_lift = seconds
	_find_rings()


## A new part has locked. The last one shakes the machine.
func lock(at: Vector3, out: Vector3, last: bool) -> void:
	_flight.spray(Stage.GOLD, at, 3.2, 0.26, 5, out)
	if last:
		_shock = 0.0
		chassis.drive.kick = maxf(chassis.drive.kick, 0.8)


func cycle(step: int) -> bool:
	return swap(GLYPHS[posmod(GLYPHS.find(glyph) + step, GLYPHS.size())])


func empower() -> void:
	_charged = true
	for mech: Body in _mechs.values():
		mech.unit.call(&"empower")


# One machine a frame, so that the first change does not wait for the graphics card.
func _show_first() -> void:
	if _unseen[0].moving:
		_hide_first()
	if _unseen:
		_unseen[0].amount = 0.0
		_unseen[0].start()
		_unseen[0].step(0.0)
		_unseen[0].show(true)
		_shine(0.0)


func _hide_first() -> void:
	_shine(null)
	_unseen[0].finish()
	_unseen[0].show(false)
	_unseen.remove_at(0)


# Its strokes shine through everything, the ground too, see pilot/through.gdshader. Null: as usual.
func _shine(strength: Variant) -> void:
	for stroke in _unseen[0].strokes:
		var through := stroke.material_overlay as ShaderMaterial
		if through:
			through.set_shader_parameter(&"strength", strength)


func _find_rings() -> void:
	_rings.clear()
	for child in _gate.get_parent().get_children():
		for part in [child] + ([] if child.name.begins_with("Glyph") else child.get_children()):
			var flat: PlaneMesh = part.mesh as PlaneMesh if part is MeshInstance3D else null
			if flat and flat.orientation == PlaneMesh.FACE_Y and part != _gate:
				_rings.append(part)


func _start(mech: Body) -> void:
	mech.start()
	mech.step(0.0)
	_moving.append(mech)


func _physics_process(delta: float) -> void:
	cooldown = maxf(0.0, cooldown - delta)


func _process(delta: float) -> void:
	if not is_instance_valid(chassis):
		return
	_warm -= delta
	if _unseen:
		_show_first()
	var time := delta * _pace
	_shock = minf(1.0, _shock + time / SHOCK)
	_lift -= delta
	if _moving:
		_change(delta, time)
	elif _lift > 0.0 or _open > 0.0:
		_slide(_lift > 0.0, delta)
	_gate.visible = not _moving.is_empty() or _open > 0.0 or _shock < 1.0 or _warm > 0.0
	_flight.visible = _gate.visible
	if not _gate.visible:
		return
	_hatch.set_shader_parameter(&"open", _open)
	_rim.set_shader_parameter(&"open", _open)
	_rim.set_shader_parameter(&"shock", _shock)


func _slide(out: bool, time: float) -> void:
	_open = move_toward(_open, float(out), time / 0.07)
	for ring in _rings:
		ring.scale = Vector3.ONE * maxf(0.001, 1.0 - _open)


func _change(delta: float, time: float) -> void:
	var now: Body = _mechs[glyph]
	var out := false
	for mech in _moving:
		if mech == now:
			mech.wait -= time
			if mech.wait < 0.0 and mech.amount < 1.0:
				var before := mech.amount
				mech.amount = minf(1.0, mech.amount + time / RISE)
				if before < Body.LIMBS.y and mech.amount >= Body.LIMBS.y: # It stands.
					_flight.spray(Stage.GOLD, _gate.global_position + Vector3.UP * 0.1, 6.5, 0.45, 12, Vector3.UP)
				if mech.amount == 1.0: # The last part has locked.
					_shock = 0.0
					mech.drive.kick = maxf(mech.drive.kick, 0.8)
		else:
			mech.mount.rotation.x = now.mount.rotation.x
			mech.amount = maxf(0.0, mech.amount - time / FALL)
		mech.drive.packed = mech.amount < 0.8
		mech.step(delta)
		out = out or mech.amount < 0.3
	_slide(out, time)
	var flying := _flight.step(time)
	for mech: Body in _moving.duplicate():
		if mech != now and mech.amount == 0.0 and not _flight.uses(mech):
			mech.finish()
			mech.show(false)
			_moving.erase(mech)
	if now.amount == 1.0 and not flying:
		now.finish()
		_moving.erase(now)
