extends Node3D
## The bodies of the rare enemies, made in blender/xuan/rare.py, and how they move. The rules are in
## rare.gd; nothing here decides anything. "Chassis" takes the camera tilt from pilot.register_foe.

const FORGED := preload("res://specials/rare.glb")
const PAINT := preload("res://specials/rare.gdshader")
const NODES := {"奶奶": "Granny"}
const FALL := 1.1 # Seconds from the last hit until nothing is left.

static var _kinds := {} # Character -> {"pivot": height, "pieces": [[name, mesh, place, notes]]}
static var _skin: ShaderMaterial

var glyph := ""
var gaze := Vector3.ZERO ## Where the player is, for eyes that look at him.
var _chassis := Node3D.new()
var _body := Node3D.new() # Everything that leans with the character.
var _ground := Node3D.new() # What stays upright.
var _parts := {}
var _homes := {}
var _age := 0.0
var _beat := 0.0 # Phase of the steps.
var _hit := 0.0 # 1 when hit, then falling to 0.
var _down := -1.0 # Seconds since it was beaten.
var _last := Vector3.ZERO
var _way := Vector3.ZERO # Smoothed velocity.
var _swing := Vector2.ZERO # A weight on a string: angle and speed.


static func _pieces(text: String) -> Dictionary:
	if _kinds.is_empty():
		_skin = ShaderMaterial.new()
		_skin.shader = PAINT
		var crate := FORGED.instantiate()
		for kind: String in NODES:
			var form: Node3D = crate.find_child(NODES[kind], true, false)
			var list := []
			for part: MeshInstance3D in form.find_children("*", "MeshInstance3D", true, false):
				part.mesh.surface_set_material(0, _skin)
				list.append([part.name.trim_prefix(NODES[kind] + "_"), part.mesh, part.position, part.get_meta("extras", {})])
			_kinds[kind] = {"pivot": float(form.get_meta("extras").pivot), "pieces": list}
		crate.free()
	return _kinds[text]


func _init(text: String) -> void:
	glyph = text
	name = "Glyph_" + text
	var kind := _pieces(text)
	_chassis.name = "Chassis"
	_chassis.position.y = kind.pivot
	_chassis.rotation.x = deg_to_rad(-27.0)
	add_child(_chassis)
	_chassis.add_child(_body)
	add_child(_ground)
	for piece: Array in kind.pieces:
		var view := MeshInstance3D.new()
		view.name = piece[0]
		view.mesh = piece[1]
		_parts[piece[0]] = view
	for piece: Array in kind.pieces:
		var view: MeshInstance3D = _parts[piece[0]]
		var on: String = piece[3].get("on", "")
		var above: Node3D = _parts[on] if on else (_body if piece[3].get("lean", 0) else _ground)
		var origin := Vector3.ZERO
		if on:
			origin = kind.pieces.filter(func(other: Array) -> bool: return other[0] == on)[0][2]
		elif piece[3].get("lean", 0):
			origin.y = kind.pivot
		view.position = piece[2] - origin
		_homes[piece[0]] = view.position
		above.add_child(view)


func _ready() -> void:
	_last = global_position


func set_lamps(count: float) -> void:
	_tell(&"lamps", count)


## A hit that it survives.
func hurt() -> void:
	_hit = 1.0
	_swing.y += 7.0


## Beaten or escaped: the last movement. Afterwards the body removes itself.
func leave(beaten: bool) -> void:
	_down = 0.0
	if not beaten:
		_down = FALL * 0.62


func _tell(what: StringName, value: float) -> void:
	for view: MeshInstance3D in _parts.values():
		view.set_instance_shader_parameter(what, value)


func _process(delta: float) -> void:
	_age += delta
	var here := global_position
	if delta > 0.0:
		var speed := (here - _last) / delta
		speed.y = 0.0
		_way = _way.lerp(speed.limit_length(6.0), 1.0 - exp(-9.0 * delta))
	_last = here
	if _hit > 0.0:
		_hit = maxf(0.0, _hit - delta * 4.5)
		_tell(&"flash", _hit * _hit)
	if _down >= 0.0:
		_down += delta
		if _down >= FALL:
			queue_free()
			return
	match glyph:
		"奶奶": _granny(delta)


func _part(id: String) -> MeshInstance3D:
	return _parts[id]


## A weight on a string, pushed by `force`.
func _dangle(force: float, delta: float) -> float:
	delta = minf(delta, 0.05)
	_swing.y += (force - _swing.x * 60.0 - _swing.y * 3.2) * delta
	_swing.x = clampf(_swing.x + _swing.y * delta, -1.1, 1.1)
	return _swing.x


## A foot swings under its hip in the direction of the walk and lifts on its way forward.
func _step(id: String, phase: float, reach: float, lift: float) -> void:
	var foot := _part(id)
	var force := clampf(_way.length() / 2.5, 0.0, 1.0)
	var swing := sin(phase) * reach * force
	var axis := Vector3.UP.cross(_way).normalized() if force > 0.02 else Vector3.RIGHT
	foot.basis = Basis(axis, swing) * Basis(Vector3.UP, clampf(_way.x * 0.28, -0.9, 0.9))
	foot.position = _homes[id] + Vector3.UP * maxf(0.0, cos(phase)) * lift * force


# Quick little steps. The stick taps on every second one, the purse swings, the trolley hops along.
func _granny(delta: float) -> void:
	var speed := _way.length()
	_beat += delta * (2.0 + speed * 5.6)
	var force := clampf(speed / 2.5, 0.0, 1.0)
	var sit := clampf(_down / 0.32, 0.0, 1.0)
	sit = sit * sit * (1.0 + 0.35 * sin(minf(_down, 0.7) * 14.0) * (1.0 - clampf(_down / 0.7, 0.0, 1.0))) if _down > 0.0 else 0.0
	_step("FootL", _beat, 0.42, 0.12)
	_step("FootR", _beat + PI, 0.42, 0.12)
	var bounce := absf(sin(_beat)) * 0.055 * force + sin(_age * 2.6) * 0.012 * (1.0 - force)
	_body.position = Vector3(sin(_beat) * 0.035 * force, bounce - 0.30 * sit, -0.12 * sit)
	_body.rotation = Vector3(0.05 * force + 0.10 * _hit - 0.16 * sit, 0.0, sin(_beat) * 0.045 * force - _way.x * 0.022)
	# She looks where the player is, and when he is close she shakes her head at him.
	var to := gaze - global_position
	var near := 1.0 - smoothstep(3.0, 5.0, to.length())
	var head := _part("Head")
	head.position = _homes.Head + Vector3.UP * (0.10 * _hit + 0.02 * sin(_beat + 0.8) * force)
	head.rotation = Vector3(0.06 + 0.10 * near - 0.12 * sit, clampf(to.x * 0.14, -0.55, 0.55) + sin(_age * 13.0) * 0.16 * near, -_body.rotation.z * 0.8 + sin(_age * 1.9) * 0.03)
	# The shawl of armour shrugs with every step.
	for side: String in ["ShawlL", "ShawlR"]:
		var e := -1.0 if side == "ShawlL" else 1.0
		_part(side).rotation.z = e * (0.035 * sin(_beat + e * 0.9) * force + 0.12 * _hit - 0.10 * sit)
	var weight := _dangle(-_way.x * 2.2 + sin(_beat * 0.5) * 9.0 * force, delta)
	_part("Purse").rotation = Vector3(0.10 * sin(_beat) * force, 0.0, weight)
	var tap := sin(_beat * 0.5)
	_part("Cane").rotation = Vector3(-0.32 * tap * force + 0.9 * sit, 0.0, 0.10 * _hit)
	_part("Cane").position.y = _homes.Cane.y + maxf(0.0, cos(_beat * 0.5)) * 0.10 * force + 0.26 * sit
	_part("Pull").rotation.x = 0.08 * sin(_beat * 0.5 + 0.6) * force
	var cart := _part("Trolley")
	var yaw := clampf(_way.x * 0.30, -1.0, 1.0) * (1.0 if _way.z >= 0.0 else -1.0)
	cart.rotation.y = lerp_angle(cart.rotation.y, yaw, 1.0 - exp(-6.0 * delta))
	cart.rotation.z = 0.05 * sin(_beat * 1.5) * force + 1.45 * smoothstep(0.05, 0.42, _down)
	cart.rotation.x = 0.10 * force * signf(_way.z + 0.01)
	cart.position.y = _homes.Trolley.y + absf(sin(_beat * 0.75)) * 0.05 * force
	for wheel: String in ["WheelL", "WheelR"]:
		_part(wheel).rotation.x += speed * delta / 0.15
	_vanish()


# The last third of the fall: it folds up into nothing.
func _vanish() -> void:
	if _down > FALL * 0.62:
		var rest := 1.0 - smoothstep(FALL * 0.62, FALL, _down)
		scale = Vector3(rest, rest * rest, rest).maxf(0.01)
		_tell(&"flash", 1.0 - rest)
