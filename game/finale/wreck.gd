extends Node3D
## A mech that breaks into its parts. The strokes of its character fly farthest and come down with
## their faces up. Works on copies, so nobody else can move them.

const PULL := 8.5
const EDGE := 13.6
const OUT := 2.0 # Seconds until its lights are out.

var _parts: Array[Part] = []
var _lights := {} # Material -> its energy at the start.
var _coats := {} # Lacquer of the mech -> that of the wreck.
var _dice := RandomNumberGenerator.new()


func take(rig: Node3D, at: Vector3) -> void:
	_dice.seed = 5
	for source: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
		if not source.is_visible_in_tree() or not source.mesh or source.name.begins_with("Jet"):
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = source.mesh
		for i in source.get_blend_shape_count():
			copy.set_blend_shape_value(i, source.get_blend_shape_value(i))
		for i in source.mesh.get_surface_count():
			var skin := source.get_active_material(i)
			if skin is ShaderMaterial and skin.get_shader_parameter(&"heat") != null:
				skin = _coats.get_or_add(skin, skin.duplicate())
			copy.set_surface_override_material(i, skin)
			if skin is BaseMaterial3D and skin.emission_enabled:
				_lights[skin] = skin.emission_energy_multiplier
		add_child(copy)
		copy.global_transform = source.global_transform
		_parts.append(Part.new(copy, at, source.name.begins_with("Stroke"), _dice))


func advance(age: float) -> void:
	for part in _parts:
		part.move(age)
	for skin: ShaderMaterial in _coats.values():
		skin.set_shader_parameter(&"heat", lerpf(1.0, .06, smoothstep(.3, OUT, age)) + 1.5 * exp(-age * 7.0))
		skin.set_shader_parameter(&"flash", exp(-age * 9.0))
		skin.set_shader_parameter(&"wear", .85)
	for skin: BaseMaterial3D in _lights:
		skin.emission_energy_multiplier = _lights[skin] * lerpf(1.0, .10, smoothstep(.3, OUT, age)) + 3.0 * exp(-age * 7.0)


class Part:
	var node: MeshInstance3D
	var _middle: Vector3 # In the mesh.
	var _start: Vector3
	var _speed: Vector3
	var _turn: Quaternion
	var _flat: Quaternion
	var _size: Vector3
	var _axis: Vector3
	var _spin: float
	var _land: float
	var _low: float

	func _init(piece: MeshInstance3D, at: Vector3, stroke: bool, dice: RandomNumberGenerator) -> void:
		node = piece
		var box := piece.get_aabb()
		_middle = box.get_center()
		_start = piece.global_transform * _middle
		_turn = piece.global_basis.get_rotation_quaternion()
		_size = piece.global_basis.get_scale()
		var out := Vector3(_start.x - at.x, 0, _start.z - at.z)
		out = (out + Vector3(dice.randf_range(-.4, .4), 0, dice.randf_range(-.4, .5))).normalized()
		_speed = out * dice.randf_range(1.1, 2.6) * (1.1 if stroke else .8) + Vector3.UP * dice.randf_range(2.2, 4.6) * (1.25 if stroke else .7)
		var yaw := Quaternion(Vector3.UP, dice.randf_range(-.7, .7) if stroke else dice.randf_range(-PI, PI))
		_flat = yaw * (Quaternion(Vector3.RIGHT, -PI / 2) if stroke else Quaternion(Vector3.BACK, dice.randf_range(-.9, .9)) * Quaternion(Vector3.RIGHT, dice.randf_range(-.6, .3)))
		_axis = Vector3(dice.randf_range(-1, 1), dice.randf_range(-.4, .4), dice.randf_range(-1, 1)).normalized()
		_spin = dice.randf_range(1.2, 3.0)
		var half := box.size * _size * .5
		var lying := Basis(_flat)
		_low = minf(.80, absf(lying.x.y) * half.x + absf(lying.y.y) * half.y + absf(lying.z.y) * half.z) + .02
		_land = (_speed.y + sqrt(_speed.y * _speed.y + 2.0 * PULL * maxf(.01, _start.y - _low))) / PULL
		# Nothing leaves the board.
		_speed.x = (clampf(_start.x + _speed.x * _land, -EDGE, EDGE) - _start.x) / _land
		_speed.z = (clampf(_start.z + _speed.z * _land, -EDGE, EDGE) - _start.z) / _land

	func move(age: float) -> void:
		var t := minf(age, _land)
		var way := t / _land
		var turned := Quaternion(_axis, _spin * sin(PI * way)) * _turn.slerp(_flat, smoothstep(0.0, 1.0, way))
		var at := _start + _speed * t + Vector3.DOWN * .5 * PULL * t * t
		at.y += .10 * sin(PI * clampf((age - _land) / .22, 0.0, 1.0)) # It bounces once.
		var frame := Basis(turned).scaled_local(_size)
		node.global_transform = Transform3D(frame, at - frame * _middle)
