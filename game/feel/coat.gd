extends RefCounted
## The lacquer of the player's mech answers: it flares up when it is hit, wears down with the strength that is left, its light
## falters when little is left, and shines when it is mended or a blow is caught. For machines with drive.paints only.

const LOW := 1.0 / 3.0 # As feel/edge.gd.
const WORN := 1.25 # Scratches and soot without any strength.
const FADE := 5.0 # Of the flash of a blow, in a second.
const GLOW := 1.6 # Of the light after a repair.

var _unit: Node3D
var _power := 1.0
var _hurt := 0.0
var _shine := 0.0
var _worn := 0.0
var _clock := 0.0


func hit(blocked: bool) -> void:
	if blocked:
		_shine = 1.0
	else:
		_hurt = 1.0


func mend() -> void:
	_shine = 1.0


## share: of the full strength.
func follow(unit: Node3D, share: float, delta: float) -> void:
	if unit != _unit:
		if is_instance_valid(_unit):
			_paint(_unit, 0.0, 0.0, _power)
		_unit = unit
		if _skins(unit):
			_power = _skins(unit)[0].get_shader_parameter(&"power")
	_clock += delta
	_hurt = move_toward(_hurt, 0.0, FADE * delta)
	_shine = move_toward(_shine, 0.0, GLOW * delta)
	_worn = move_toward(_worn, WORN * (1.0 - share), delta)
	var falter := 0.0
	if share <= LOW: # Like a lamp with a loose wire, never faster than three times a second.
		falter = 0.65 * smoothstep(0.35, 0.8, sin(_clock * 5.1) * sin(_clock * 3.3 + 1.0))
	_paint(unit, 0.6 * _hurt * _hurt, _worn, _power * (1.0 - falter + 2.0 * _shine * _shine))


static func _skins(unit: Node3D) -> Array:
	return unit.drive.paints if is_instance_valid(unit) and &"drive" in unit else []


static func _paint(unit: Node3D, flash: float, wear: float, power: float) -> void:
	for skin: ShaderMaterial in _skins(unit):
		skin.set_shader_parameter(&"flash", flash)
		skin.set_shader_parameter(&"wear", wear)
		skin.set_shader_parameter(&"power", power)
