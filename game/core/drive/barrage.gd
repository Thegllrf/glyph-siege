extends Node3D
## Shells the player who holds one place for too long. With automatic fire a mech beside the
## core would otherwise win on its own.

signal locked()
signal struck(hit: bool)

const LEASH := 2.2 # Movement that counts as a new place.
const PATIENCE := 5.0
const AGAIN := 3.5
const GRACE := 7.0 # More time at the start, to read the screen.
const WARNING := 1.2
const RADIUS := 2.0
const FADE := 0.35
const WALKING := 2.0 # Whoever moves faster is not standing, also in a small circle.

var _pilot: Node3D
var _anchor := Vector3.INF
var _last := Vector3.ZERO
var _held := -GRACE
var _age := -1.0 # Of the marked shell, negative without one.
var _mark := MeshInstance3D.new()
var _skin := ShaderMaterial.new()


func setup(pilot: Node3D) -> void:
	_pilot = pilot
	_anchor = pilot.global_position
	_last = _anchor
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * RADIUS * 2.0
	_skin.shader = preload("res://giant/mark.gdshader")
	_mark.mesh = ground
	_mark.material_override = _skin
	_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mark.hide()
	add_child(_mark)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_pilot):
		return
	if _age >= 0.0:
		_fall(delta)
	var here := _pilot.global_position
	if here.distance_to(_anchor) > LEASH:
		_anchor = here
		_held = minf(_held, 0.0)
	if _held > 0.0 and here.distance_to(_last) > WALKING * delta:
		_held = maxf(0.0, _held - delta)
	else:
		_held += delta
	_last = here
	if _held >= PATIENCE and _age < 0.0:
		_held = PATIENCE - AGAIN
		_age = 0.0
		_mark.global_position = Vector3(here.x, 0.06, here.z)
		_skin.set_shader_parameter("progress", 0.0)
		_mark.show()
		locked.emit()


## Between two rounds: no shell of the last one may land in the next.
func reset() -> void:
	_age = -1.0
	_mark.hide()
	_held = minf(_held, 0.0)


func _fall(delta: float) -> void:
	var before := _age
	_age += delta
	_skin.set_shader_parameter("progress", _age / WARNING if _age < WARNING else 1.0 + (_age - WARNING) / FADE)
	if before < WARNING and _age >= WARNING:
		var offset := _pilot.global_position - _mark.global_position
		struck.emit(Vector2(offset.x, offset.z).length() <= RADIUS)
	if _age >= WARNING + FADE:
		_age = -1.0
		_mark.hide()
